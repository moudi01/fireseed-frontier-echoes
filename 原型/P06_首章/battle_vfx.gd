extends Node2D

const MAX_EFFECTS := 18
const REDUCED_MAX_EFFECTS := 8
const HIT_HOLD_SECONDS := 0.042
const ARROW_ACTORS := ["S03", "M03", "H02", "H04", "EN03", "EN20", "EN22", "MG02"]
const MAGIC_ACTORS := ["M02", "M07", "H06", "H09", "H12", "EN06", "EN15", "EN24", "ADMIN"]
const ARROW_MOVES := ["S03-A", "M03-A", "EN03-A", "EN20-A", "EN22-A", "MG02-A", "H02-B", "H04-A", "H04-B", "H11-B"]
const MAGIC_MOVES := ["M04-A", "EN05-A", "EN06-A", "EN16-A", "EN18-A", "H06-A", "H06-B", "H09-A", "H09-B", "H12-B"]
const SLASH_MOVES := ["S02-A", "M01-A", "EN01-A", "EN07-A", "EN17-A", "EN19-A", "EL02-A",
	"MG01-A", "MG01-C", "H01-B", "H05-A", "H10-A", "H10-B", "H11-A"]
const EFFECT_PRIORITY := {"lock": 0, "charge": 1, "slash": 1, "arrow": 1, "magic": 1,
	"hit": 2, "shield_create": 2, "shield_absorb": 2, "heal": 2}
const STEEL := Color("ffe1a0")
const EMBER := Color("ffaf64")
const ARCANE := Color("c3afff")
const WARD := Color("8fe6ff")
const MEND := Color("87e8af")

var _battle_id := ""
var _tick := -1
var _reduced := false
var _paused := false
var _hidden := false
var _seen: Dictionary = {}
var _counts: Dictionary = {}
var _peak_active := 0
var _effects: Array[Dictionary] = []
var _holds: Array[String] = []
var _grid_point: Callable
var _actor_center: Callable
var _hold_actors: Callable
var _scale := 32.0
var _mesh := ArrayMesh.new()
var _vertices := PackedVector2Array()
var _colors := PackedColorArray()


func configure(grid_point: Callable, actor_center: Callable, hold_actors: Callable) -> void:
	_grid_point = grid_point
	_actor_center = actor_center
	_hold_actors = hold_actors


func _ready() -> void:
	set_process(false)


func set_presentation_mode(reduced: bool, paused: bool, hidden: bool) -> void:
	if reduced != _reduced or (paused and not _paused) or (hidden and not _hidden):
		_clear_effects()
	_reduced = reduced
	_paused = paused
	_hidden = hidden


func set_board_scale(value: float) -> void:
	_scale = clampf(value, 20.0, 58.0)


func reset() -> void:
	_battle_id = ""
	_tick = -1
	_seen.clear()
	_counts.clear()
	_peak_active = 0
	_clear_effects()


func _clear_effects() -> void:
	_effects.clear()
	_set_holds([])
	_mesh.clear_surfaces()
	queue_redraw()
	set_process(false)


func consume(snapshot: Dictionary, restore: bool, contacts: Dictionary = {}) -> void:
	var id := str(snapshot.get("id", ""))
	var tick := int(snapshot.get("tick", -1))
	if id.is_empty():
		if not _battle_id.is_empty():
			reset()
		return
	if id != _battle_id:
		# The first view can contain a persisted tick from an opened save.
		reset()
		_battle_id = id
		restore = true
	if tick <= _tick:
		return
	_tick = tick
	var events: Array[Dictionary] = []
	for event: Dictionary in snapshot.get("events", []):
		var event_id := str(event.get("event_id", ""))
		if event_id.is_empty() or _seen.has(event_id) or int(event.get("tick", -1)) != tick:
			continue
		_seen[event_id] = true
		events.append(event)
	if restore or _paused or _hidden or events.is_empty():
		return
	var actors := {}
	for row: Dictionary in snapshot.get("actors", []):
		actors[row.id] = row
	var targets_by_action := {}
	var misses := {}
	for event: Dictionary in events:
		var key := _action_key(event)
		if event.type == "hit" and (int(event.get("actual_hp_damage", 0)) > 0 or int(event.get("absorbed", 0)) > 0):
			if not targets_by_action.has(key):
				targets_by_action[key] = event.target
		elif event.type == "skill_miss":
			misses[key] = true
	var attack_contacts := {}
	for event: Dictionary in events:
		if event.type != "basic_start" and event.type != "release":
			continue
		var key := _action_key(event)
		if attack_contacts.has(key):
			continue
		var source: Dictionary = actors.get(event.get("actor", ""), {})
		var target: Dictionary = actors.get(event.get("target", ""), {})
		var hit: Dictionary = actors.get(targets_by_action.get(key, ""), {})
		var lag := clampf(float(contacts.get(key, 0.0)), 0.0, 1.0)
		var contact := _attack(event, source, hit, _cell(target.get("pos")), lag, misses.has(key))
		if contact >= 0.0:
			attack_contacts[key] = contact
	for event: Dictionary in events:
		var key := _action_key(event)
		var lag := clampf(float(attack_contacts.get(key, contacts.get(key, 0.0))), 0.0, 1.0)
		var source: Dictionary = actors.get(event.get("actor", ""), {})
		var target: Dictionary = actors.get(event.get("target", ""), {})
		var origin := _cell(source.get("pos"))
		var landing := _cell(target.get("pos"))
		var seed := absi(str(event.event_id).hash())
		match event.type:
			"hit":
				if int(event.get("actual_hp_damage", 0)) > 0:
					_enqueue("hit", origin, landing, lag, 0.20, str(event.target), seed)
				if int(event.get("absorbed", 0)) > 0:
					_enqueue("shield_absorb", origin, landing, lag, 0.27, "", seed)
			"shared_shield":
				if int(event.get("amount", 0)) > 0:
					for member in event.get("members", []):
						_enqueue("shield_create", origin, _cell(actors.get(member, {}).get("pos")), 0.0, 0.38, "", seed)
			"private_shield", "boss_private_shield":
				if int(event.get("amount", 0)) > 0:
					_enqueue("shield_create", origin, landing if not target.is_empty() else origin, 0.0, 0.38, "", seed)
			"heal":
				if int(event.get("effective", 0)) > 0:
					_enqueue("heal", origin, landing, maxf(lag - 0.23, 0.0), 0.40, "", seed)
			"windup":
				var cue := "charge" if event.get("move") == "EN02-A" else "lock"
				_enqueue(cue, origin, origin, 0.0, 0.38, "", seed)
			"charge_move":
				if source.get("kind") == "EN02":
					_enqueue("charge", _cell(event.get("origin")), _cell(event.get("position")), 0.0, 0.24, "", seed)
	if not _effects.is_empty():
		set_process(true)


static func _cell(value: Variant) -> Vector2:
	if value is Array and value.size() == 2:
		return Vector2(float(value[0]), float(value[1]))
	return Vector2.INF


static func _action_key(event: Dictionary) -> String:
	return str(event.get("actor", "")) + "/" + str(event.get("action_id", ""))


func _attack(event: Dictionary, source: Dictionary, hit: Dictionary, landing: Vector2, lag: float, missed: bool) -> float:
	var origin := _cell(source.get("pos"))
	if origin == Vector2.INF or (event.type == "release" and hit.is_empty() and not missed):
		return -1.0
	var type := ""
	var move := str(event.get("move", ""))
	if event.type == "basic_start":
		var kind: String = source.kind
		type = "arrow" if kind in ARROW_ACTORS else "magic" if kind in MAGIC_ACTORS else "slash"
	elif move in ARROW_MOVES:
		type = "arrow"
	elif move in MAGIC_MOVES:
		type = "magic"
	elif move in SLASH_MOVES:
		type = "slash"
	if type.is_empty():
		return -1.0
	var locked: Array = event.get("cells", [])
	var stop := _cell(event.get("flight_stop"))
	if stop != Vector2.INF:
		landing = stop
	elif not hit.is_empty():
		landing = _cell(hit.get("pos"))
	elif not locked.is_empty() and (missed or landing == Vector2.INF):
		landing = _cell(locked[-1] if type == "arrow" else locked[0])
	if landing == Vector2.INF:
		return -1.0
	if type == "slash":
		_enqueue(type, origin, landing, maxf(lag - 0.045, 0.0), 0.16, "", 0)
	else:
		var flight := clampf(origin.distance_to(landing) * 0.037, 0.07, 0.20)
		_enqueue(type, origin, landing, maxf(lag - flight, 0.0), flight, "", 0)
		if not _reduced:
			lag = maxf(lag, flight)
	return lag


func _enqueue(type: String, origin: Vector2, landing: Vector2, delay: float, duration: float,
		actor: String, seed: int) -> void:
	if landing == Vector2.INF:
		return
	if _reduced:
		duration = 0.14
	var max_effects := REDUCED_MAX_EFFECTS if _reduced else MAX_EFFECTS
	if _effects.size() == max_effects:
		var candidate := -1
		var priority: int = EFFECT_PRIORITY[type]
		for index in range(_effects.size()):
			var current_priority: int = EFFECT_PRIORITY[_effects[index].type]
			if current_priority <= priority:
				candidate = index
				priority = current_priority - 1
		if candidate < 0:
			return
		_effects.remove_at(candidate)
	_counts[type] = int(_counts.get(type, 0)) + 1
	_effects.append({"type": type, "from": origin if origin != Vector2.INF else landing, "to": landing,
		"age": -delay, "duration": duration, "actor": actor, "seed": seed})
	_peak_active = maxi(_peak_active, _effects.size())


func _process(delta: float) -> void:
	_vertices.clear()
	_colors.clear()
	var holds: Array[String] = []
	for index in range(_effects.size() - 1, -1, -1):
		var effect := _effects[index]
		effect.age = float(effect.age) + delta
		if float(effect.age) >= float(effect.duration):
			_effects.remove_at(index)
			continue
		if float(effect.age) < 0.0:
			continue
		if not _reduced and effect.type == "hit" and float(effect.age) < HIT_HOLD_SECONDS \
				and holds.size() < 2 and not holds.has(effect.actor):
			holds.append(effect.actor)
		if _grid_point.is_valid():
			_emit_geometry(effect)
	_set_holds(holds)
	var had_mesh := _mesh.get_surface_count() > 0
	if had_mesh:
		_mesh.clear_surfaces()
	if not _vertices.is_empty():
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = _vertices
		arrays[Mesh.ARRAY_COLOR] = _colors
		_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	if had_mesh or not _vertices.is_empty():
		queue_redraw()
	if _effects.is_empty():
		set_process(false)


func _set_holds(holds: Array[String]) -> void:
	if _holds != holds:
		_holds = holds
		if _hold_actors.is_valid():
			_hold_actors.call(holds)


func _draw() -> void:
	if _mesh.get_surface_count() > 0:
		draw_mesh(_mesh, null)


func _emit_geometry(effect: Dictionary) -> void:
	var from: Vector2 = _grid_point.call(effect.from)
	var to: Vector2 = _grid_point.call(effect.to)
	var t := float(effect.age) / float(effect.duration)
	var opacity := 1.0 - smoothstep(0.26, 1.0, t)
	var lift := Vector2.UP * _scale * 0.49
	if _reduced:
		_emit_reduced(effect.type, from + lift, to + lift, opacity)
		return
	match effect.type:
		"slash":
			var axis := (to - from).normalized()
			var center := from.lerp(to, 0.46) + lift * 0.90
			var dimension := Vector2(_scale * 0.66, _scale * 0.40)
			var angle := -0.92 + t * 1.58
			_arc(center, dimension, angle - 0.98, angle + 0.53, axis.angle(), 4.8, Color(EMBER, opacity * 0.79), 9, true)
			_arc(center, dimension * 1.04, angle - 0.84, angle + 0.49, axis.angle(), 1.4, Color(STEEL, opacity), 9, true)
		"arrow", "magic":
			_flight(from + lift, to + lift, t, effect.type == "magic")
		"hit":
			var center := to + lift
			if _actor_center.is_valid():
				var tracked: Vector2 = _actor_center.call(effect.actor)
				if tracked != Vector2.INF:
					center = tracked
			_spread_hit(center, from + lift, t, opacity, int(effect.seed))
		"shield_create", "shield_absorb":
			var absorb: bool = effect.type == "shield_absorb"
			var radius := _scale * (0.38 + t * 0.38)
			var center := to + lift * (0.92 if absorb else 0.67 + t * 0.56)
			var extent := Vector2(radius, radius * (0.84 if absorb else 0.64))
			_arc(center, extent, 0.0, TAU, 0.0, 2.1, Color(WARD, opacity * 0.81), 16)
			_arc(center, extent * 0.78, -2.7, 0.92, 0.0, 1.2, Color(WARD, opacity * 0.44), 9, true)
		"heal":
			_heal(from + lift, to + lift, t, opacity)
		"lock", "charge":
			var charge: bool = effect.type == "charge"
			var center := from.lerp(to, t)
			var radius := _scale * (0.50 + t * 0.14)
			var ink := EMBER if charge else STEEL
			_arc(center, Vector2(radius, radius * 0.47), 0.0, TAU, 0.0, 2.0, Color(ink, opacity * 0.56), 14)
			_arc(center + Vector2.UP * _scale * t * 0.33, Vector2(radius, radius * 0.40), -0.30, 2.75, 0.0,
				1.35, Color(ink, opacity * 0.67), 8, true)


func _emit_reduced(type: String, from: Vector2, to: Vector2, opacity: float) -> void:
	if type == "arrow" or type == "magic" or (type == "heal" and from.distance_to(to) > 3.0):
		var ink := ARCANE if type == "magic" else MEND if type == "heal" else STEEL
		_segment(from.lerp(to, 0.76), to, 1.5, Color(ink, opacity * 0.62), Color(ink, opacity * 0.62))
		return
	var center := to
	var color := STEEL
	match type:
		"slash":
			_arc(from.lerp(to, 0.62), Vector2(_scale * 0.46, _scale * 0.30), -0.8, 0.8,
				(to - from).angle(), 2.0, Color(STEEL, opacity * 0.60), 7, true)
			return
		"hit":
			_glint(to, 4.0, Color(Color.WHITE, opacity * 0.74))
			return
		"shield_create", "shield_absorb":
			color = WARD
		"heal":
			color = MEND
		"lock", "charge":
			center += Vector2.DOWN * _scale * 0.42
	_arc(center, Vector2(_scale * 0.44, _scale * 0.29), 0.0, TAU, 0.0, 1.65, Color(color, opacity * 0.60), 12)


func _flight(from: Vector2, to: Vector2, t: float, magic: bool) -> void:
	var ink := ARCANE if magic else STEEL
	var height := clampf(from.distance_to(to) * (0.19 if magic else 0.10), 4.0, _scale * (0.75 if magic else 0.32))
	var prev := _flight_at(from, to, maxf(0.0, t - 0.48), height)
	var head := _flight_at(from, to, t, height)
	var alpha := 0.88 * (1.0 - smoothstep(0.83, 1.0, t))
	for index in range(1, 7):
		var part := float(index) / 6.0
		var next := _flight_at(from, to, maxf(0.0, t - (1.0 - part) * 0.48), height)
		_segment(prev, next, lerpf(1.7, 4.2 if magic else 2.5, part), Color(ink, alpha * part * 0.55), Color(ink, alpha * part))
		prev = next
	if magic:
		_glint(head, _scale * 0.15, Color(ink, alpha))
	else:
		var axis := (head - _flight_at(from, to, maxf(0.0, t - 0.05), height)).normalized()
		var tip := head + axis * 4.0
		var base := head - axis * 4.0
		_triangle(tip, base + axis.orthogonal() * 2.5, base - axis.orthogonal() * 2.5,
			Color(STEEL, alpha), Color(EMBER, alpha), Color(EMBER, alpha))


static func _flight_at(from: Vector2, to: Vector2, t: float, height: float) -> Vector2:
	return from.lerp(to, t) + Vector2.UP * (4.0 * height * t * (1.0 - t))


func _spread_hit(center: Vector2, origin: Vector2, t: float, opacity: float, seed: int) -> void:
	var hold := HIT_HOLD_SECONDS / 0.20
	var bounce := clampf((t - hold) / (1.0 - hold), 0.0, 1.0)
	_glint(center, _scale * lerpf(0.26, 0.11, bounce), Color(Color.WHITE, opacity * (1.0 - bounce)))
	var angle := (center - origin).angle()
	for index in range(6):
		var spread := (float((seed + index * 13) % 23) / 22.0 - 0.5) * 3.7
		var axis := Vector2.from_angle(angle + spread)
		var radius := _scale * (0.21 + bounce * (0.4 + float(index % 3) * 0.12))
		var point := center + axis * radius
		_segment(point, point + axis * (_scale * (0.20 - bounce * 0.09)), 1.65, Color(EMBER, 0.0), Color(STEEL, opacity))


func _heal(from: Vector2, to: Vector2, t: float, opacity: float) -> void:
	if from.distance_to(to) > 4.0 and t < 0.68:
		var progress := t / 0.68
		var prev := _flight_at(from, to, maxf(progress - 0.53, 0.0), _scale * 0.42)
		for index in range(1, 8):
			var part := float(index) / 7.0
			var next := _flight_at(from, to, maxf(progress - (1.0 - part) * 0.53, 0.0), _scale * 0.42)
			_segment(prev, next, 2.8, Color(MEND, opacity * part * 0.4), Color(MEND, opacity * part))
			prev = next
	if t > 0.34 or from.distance_to(to) <= 4.0:
		for index in range(3):
			var part := float(index) - 1.0
			var at := to + Vector2(part * _scale * 0.24, _scale * (0.36 - t * 0.65))
			_segment(at, at + Vector2(-part * 2.5, -_scale * 0.34), 2.2, Color(MEND, 0.0), Color(MEND, opacity * 0.86))
			_glint(at + Vector2(-part * 2.5, -_scale * 0.34), 2.4, Color(MEND, opacity * 0.92))


func _arc(center: Vector2, extent: Vector2, start: float, end: float, rotation: float,
		width: float, ink: Color, steps: int, tapered := false) -> void:
	var before := center + (Vector2.from_angle(start) * extent).rotated(rotation)
	for index in range(1, steps + 1):
		var t := float(index) / float(steps)
		var at := center + (Vector2.from_angle(lerpf(start, end, t)) * extent).rotated(rotation)
		var gain := 0.18 + 0.82 * sin(t * PI) if tapered else 1.0
		var color := Color(ink, ink.a * gain)
		_segment(before, at, width * gain, color, color)
		before = at


func _glint(at: Vector2, radius: float, ink: Color) -> void:
	var transparent := Color(ink, 0.0)
	var left := at - Vector2(radius, 0.0)
	var right := at + Vector2(radius, 0.0)
	var top := at - Vector2(0.0, radius * 1.3)
	var bottom := at + Vector2(0.0, radius * 1.3)
	_triangle(at, left, top, ink, transparent, transparent)
	_triangle(at, top, right, ink, transparent, transparent)
	_triangle(at, right, bottom, ink, transparent, transparent)
	_triangle(at, bottom, left, ink, transparent, transparent)


func _segment(start: Vector2, end: Vector2, width: float, head: Color, tail: Color) -> void:
	var side := (end - start).normalized().orthogonal() * width * 0.5
	_triangle(start - side, start + side, end + side, head, head, tail)
	_triangle(start - side, end + side, end - side, head, tail, tail)


func _triangle(a: Vector2, b: Vector2, c: Vector2, a_ink: Color, b_ink: Color, c_ink: Color) -> void:
	_vertices.append(a)
	_vertices.append(b)
	_vertices.append(c)
	_colors.append(a_ink)
	_colors.append(b_ink)
	_colors.append(c_ink)


func debug_state() -> Dictionary:
	return {"battle_id": _battle_id, "tick": _tick, "counts": _counts.duplicate(),
		"active": _effects.map(func(effect: Dictionary) -> String: return effect.type),
		"peak_active": _peak_active, "reduced": _reduced, "paused": _paused, "has_hold": not _holds.is_empty(),
		"batch_count": _mesh.get_surface_count()}
