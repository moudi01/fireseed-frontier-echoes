extends Control

const Profiles := preload("res://battle_cutin_profiles.gd")
const COOLDOWN_BEATS := 15
const DISPLAY_SECONDS := 0.72
const ENTER_SECONDS := 0.14
const EXIT_SECONDS := 0.16
const BANNER_SIZE := Vector2(510.0, 132.0)
const PANEL := [Vector2(30, 2), Vector2(506, 2), Vector2(474, 128), Vector2(0, 128)]
const HEAD := [Vector2(43, 125), Vector2(59, 108), Vector2(82, 100), Vector2(82, 88),
	Vector2(67, 74), Vector2(62, 53), Vector2(68, 34), Vector2(88, 24), Vector2(110, 28),
	Vector2(121, 43), Vector2(118, 59), Vector2(127, 71), Vector2(119, 74), Vector2(115, 89),
	Vector2(102, 94), Vector2(101, 101), Vector2(123, 110), Vector2(132, 125)]
const CRESTS := {
	"guard": [Vector2(56, 55), Vector2(69, 29), Vector2(95, 20), Vector2(114, 28),
		Vector2(124, 52), Vector2(94, 46), Vector2(68, 59)],
	"hood": [Vector2(47, 122), Vector2(55, 65), Vector2(70, 31), Vector2(101, 18),
		Vector2(123, 43), Vector2(97, 34), Vector2(78, 51), Vector2(74, 76), Vector2(89, 103)],
	"star": [Vector2(53, 121), Vector2(59, 59), Vector2(69, 33), Vector2(86, 25),
		Vector2(113, 29), Vector2(125, 45), Vector2(94, 39), Vector2(80, 58), Vector2(83, 110)],
	"crown": [Vector2(54, 52), Vector2(55, 23), Vector2(78, 42), Vector2(95, 13),
		Vector2(109, 39), Vector2(131, 20), Vector2(120, 59), Vector2(89, 46)],
}

var font: Font
var large_text := false:
	set(value):
		if large_text != value:
			large_text = value
			_banner.queue_redraw()

var _banner := Node2D.new()
var _enabled := true
var _battle_id := ""
var _tick := -1
var _last_shown := {}
var _active := {}
var _started_usec := 0
var _portrait: Texture2D
var _textures := {}


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	clip_contents = true
	add_child(_banner)
	_banner.draw.connect(_draw_banner)
	resized.connect(_position_banner)
	clear()


func set_enabled(enabled: bool) -> void:
	_enabled = enabled
	if not enabled:
		clear()


func current() -> Dictionary:
	return _active.duplicate(true)


func clear() -> void:
	_active.clear()
	_portrait = null
	hide()
	set_process(false)


func reset() -> void:
	clear()
	_battle_id = ""
	_tick = -1
	_last_shown.clear()


func observe(snapshot: Dictionary, live_delivery: bool) -> void:
	var battle_id := str(snapshot.get("id", ""))
	if battle_id.is_empty():
		return
	var tick := int(snapshot.get("tick", -1))
	if _battle_id != battle_id:
		reset()
		_battle_id = battle_id
		_tick = tick
		return
	if tick <= _tick:
		return
	# Consume every fresh beat, including beats skipped under settings or during a banner.
	_tick = tick
	if not live_delivery or not _enabled:
		return
	if not _active.is_empty():
		if _age() < DISPLAY_SECONDS:
			return
		clear()
	var actors := {}
	for actor: Dictionary in snapshot.get("actors", []):
		actors[actor.id] = actor
	for event: Dictionary in snapshot.get("events", []):
		if event.get("type") != "release" or int(event.get("tick", tick)) != tick:
			continue
		var id := str(event.get("actor", ""))
		if id.is_empty() or (_last_shown.has(id) and tick - int(_last_shown[id]) < COOLDOWN_BEATS):
			continue
		var profile := Profiles.for_release(actors.get(id, {}), str(event.get("move", "")))
		if profile.is_empty():
			continue
		_last_shown[id] = tick
		profile["actor"] = id
		profile["tick"] = tick
		_present(profile)
		break


func _present(profile: Dictionary) -> void:
	_active = profile
	var path: String = profile.portrait.path
	if not path.is_empty() and not _textures.has(path):
		_textures[path] = load(path) as Texture2D if ResourceLoader.exists(path, "Texture2D") else null
	_portrait = _textures.get(path)
	_started_usec = Time.get_ticks_usec()
	_position_banner()
	_banner.queue_redraw()
	show()
	set_process(true)


func _age() -> float:
	return float(Time.get_ticks_usec() - _started_usec) / 1000000.0


func _process(_delta: float) -> void:
	if _age() >= DISPLAY_SECONDS:
		clear()
	else:
		_position_banner()


func _position_banner() -> void:
	if _active.is_empty():
		return
	var age := _age()
	var ingress := 1.0 - pow(1.0 - clampf(age / ENTER_SECONDS, 0.0, 1.0), 3.0)
	var egress := clampf((age - DISPLAY_SECONDS + EXIT_SECONDS) / EXIT_SECONDS, 0.0, 1.0)
	var unit := minf(1.0, size.x * 0.49 / BANNER_SIZE.x)
	var right: bool = _active.side == "enemy"
	var inset := clampf(size.x * 0.025, 9.0, 24.0)
	var edge := size.x - BANNER_SIZE.x * unit - inset if right else inset
	var slide := ((1.0 - ingress) * 106.0 + egress * egress * 58.0) * unit
	_banner.position = Vector2(edge + (slide if right else -slide), inset)
	_banner.scale = Vector2.ONE * unit
	_banner.modulate.a = ingress * (1.0 - egress)


func _draw_banner() -> void:
	if _active.is_empty():
		return
	var ink: Color = _active.accent
	var right: bool = _active.side == "enemy"
	var shadow := PackedVector2Array([Vector2(35, 6), Vector2(510, 6), Vector2(480, 132), Vector2(3, 132)])
	_banner.draw_colored_polygon(shadow, Color("080c0ddd"))
	var tinted := Color("101718").lerp(ink, 0.25)
	_banner.draw_polygon(PackedVector2Array(PANEL),
		PackedColorArray([tinted, Color("12191c"), Color("101517"), tinted.darkened(0.32)]))
	if _portrait == null:
		_banner.draw_set_transform(Vector2(324.0, 0.0) if right else Vector2.ZERO)
		_draw_silhouette(ink)
		_banner.draw_set_transform(Vector2.ZERO)
	elif _active.portrait.mode == "rgba":
		var image_size := _portrait.get_size()
		var fitted := image_size * minf(118.0 / image_size.x, 124.0 / image_size.y)
		var foot := Vector2(410.0 if right else 84.0, 126.0)
		_banner.draw_texture_rect(_portrait, Rect2(foot - Vector2(fitted.x * 0.5, fitted.y), fitted), false)
	else:
		_draw_eye_crop(right)
	_banner.draw_polyline(PackedVector2Array([PANEL[3], PANEL[0], PANEL[1]]), ink.darkened(0.23), 1.1, true)
	_banner.draw_polyline(PackedVector2Array([PANEL[1], PANEL[2], PANEL[3]]), ink.darkened(0.52), 1.0, true)
	_banner.draw_colored_polygon(PackedVector2Array([Vector2(30, 2), Vector2(38, 2), Vector2(8, 128), PANEL[3]]), ink)
	var text_x := 49.0 if right else 165.0
	var separator_x := 319.0 if right else 144.0
	_banner.draw_line(Vector2(separator_x, 102), Vector2(separator_x + 7.0, 69), ink.darkened(0.27), 1.4, true)
	var face := font if font != null else get_theme_default_font()
	var has_line: bool = not _active.line.is_empty()
	_banner.draw_string(face, Vector2(text_x, 35.0 if has_line else 49.0), _active.character, HORIZONTAL_ALIGNMENT_LEFT, -1,
		28 if large_text else 23, ink.lightened(0.18))
	_banner.draw_string(face, Vector2(text_x - 3.0, 79.0 if has_line else 93.0), _active.skill, HORIZONTAL_ALIGNMENT_LEFT, -1,
		43 if large_text else 38, Color("fff1da"))
	if has_line:
		_banner.draw_string(face, Vector2(text_x, 110), _active.line, HORIZONTAL_ALIGNMENT_LEFT, -1,
			26 if large_text else 22, Color("e4d9c5"))


func _draw_eye_crop(right: bool) -> void:
	var image_size := _portrait.get_size()
	var cover := maxf(BANNER_SIZE.x / image_size.x, BANNER_SIZE.y / image_size.y)
	var scaled := image_size * cover
	var offset := (scaled - BANNER_SIZE) * 0.5
	var uv := PackedVector2Array()
	for corner in PANEL:
		uv.append((corner + offset) / scaled)
	var bright := Color("ffffffeb")
	var dark := Color("ffffff12")
	var colors := PackedColorArray([dark, bright, bright, dark] if right else [bright, dark, dark, bright])
	_banner.draw_polygon(PackedVector2Array(PANEL), colors, uv, _portrait)


func _draw_silhouette(ink: Color) -> void:
	_banner.draw_colored_polygon(PackedVector2Array([Vector2(55, 112), Vector2(90, 17), Vector2(148, 17),
		Vector2(112, 112)]), Color(ink, 0.13))
	_banner.draw_colored_polygon(PackedVector2Array(HEAD), Color("141c22"))
	_banner.draw_colored_polygon(PackedVector2Array(CRESTS[_active.silhouette]), ink.darkened(0.64))
	_banner.draw_line(Vector2(99, 59), Vector2(116, 58), ink.lightened(0.15), 1.7, true)
