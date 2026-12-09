extends Node

signal cue_played(cue: String)

const Synth = preload("res://p06_audio_synth.gd")
const Loop = preload("res://p06_audio_loop.gd")
const Catalog = preload("res://p06_audio_tracks.tres")
const VFX = preload("res://battle_vfx.gd")
const BowVisual = preload("res://bow_actor.gd")
const CrossbowVisual = preload("res://crossbow_actor.gd")
const PROJECTILE_UNITS := {"S03": "arrow", "M03": "bolt", "EN20": "bolt", "EN22": "arrow", "H02": "arrow", "H04": "arrow"}
const PROJECTILE_MOVES := {"S03-A": "arrow", "M03-A": "bolt", "EN22-A": "arrow"}
const SPEAR_UNITS := ["M01", "EN17"]
const SPEAR_MOVES := ["M01-A", "EN17-A"]
const COMBAT_VOICES := 10
const UI_VOICES := 3
const EFFECT_DB := -13.0
const UI_DB := -17.0
const MUSIC_DB := -11.0
const AMBIENCE_DB := -15.0
const MAX_SCHEDULED := 24
const COMBAT_PER_FRAME := 4
const UI_PER_FRAME := 2
const PRIORITY_BUS := &"P06Priority"
const ROOT_BUS := &"P06Mix"
const GATE_SECONDS := 0.035

var _effects: Dictionary = {}
var _music: Dictionary = {}
var _ambience: Dictionary = {}
var _combat_voices: Array[AudioStreamPlayer] = []
var _ui_voices: Array[AudioStreamPlayer] = []
var _bgm: Node
var _environment: Node
var _generation := Thread.new()
var _requested_scene := ""
var _music_scene := ""
var _music_allowed := false
var _effects_allowed := false
var _focused := false
var _volume := 0.0
var _bus_gains := {"P06Music": 0.0, "P06Ambience": 0.0, "P06Effects": 0.0, "P06UI": 0.0, "P06Priority": 0.0}
var _sources := {}
var _seen_battle := ""
var _seen_combat_tick := -1
var _seen_events: Dictionary = {}
var _batch: Dictionary = {}
var _scheduled: Array[Dictionary] = []
var _frame := -1
var _frame_combat := 0
var _frame_ui := 0
var _last_cue := {}
var _priority_frame := {}
var _priority_voices: Array[AudioStreamPlayer] = []
var _cutin_id := ""
var _played := {}
var _dropped := 0
var _peak_scheduled := 0
# A caller may set a private override directory before adding the node in tests/tools.
var external_root := ""


var startup_timings := {}


func _ready() -> void:
	var started := Time.get_ticks_usec()
	_setup_buses()
	for cue: String in Synth.EFFECTS:
		_effects[cue] = Synth.stream(Synth.effect_bytes(cue), Synth.EFFECT_RATE)
	for index in COMBAT_VOICES:
		_combat_voices.append(_voice(&"P06Effects", EFFECT_DB))
	for index in UI_VOICES:
		_ui_voices.append(_voice(&"P06UI", UI_DB))
	_bgm = Loop.new()
	add_child(_bgm)
	_bgm.setup(&"P06Music", MUSIC_DB)
	_environment = Loop.new()
	add_child(_environment)
	_environment.setup(&"P06Ambience", AMBIENCE_DB)
	if external_root.is_empty():
		external_root = OS.get_executable_path().get_base_dir().path_join("audio")
	# The first menu frame does not wait for all regional fallback clips.
	startup_timings["voices_and_effects_usec"] = Time.get_ticks_usec() - started
	_music["menu"] = Synth.stream(Synth._music_bytes("menu"), Synth.MUSIC_RATE, true)
	_ambience["menu"] = Synth.stream(Synth._ambience_bytes("menu"), Synth.MUSIC_RATE, true)
	if _generation.start(Synth.soundscape_bytes) != OK:
		_install_music(Synth.soundscape_bytes())
	startup_timings["ready_usec"] = Time.get_ticks_usec() - started


func _setup_buses() -> void:
	for bus: StringName in [ROOT_BUS, &"P06Music", &"P06Ambience", &"P06Effects", &"P06UI", PRIORITY_BUS]:
		if AudioServer.get_bus_index(bus) >= 0:
			continue
		AudioServer.add_bus()
		var index := AudioServer.bus_count - 1
		AudioServer.set_bus_name(index, bus)
		AudioServer.set_bus_send(index, &"Master" if bus == ROOT_BUS else ROOT_BUS)
		AudioServer.set_bus_volume_db(index, 0.0 if bus == ROOT_BUS else -80.0)
		if bus == ROOT_BUS:
			var limiter := AudioEffectHardLimiter.new()
			limiter.ceiling_db = -1.0
			limiter.release = 0.10
			AudioServer.add_bus_effect(index, limiter)


func _exit_tree() -> void:
	if _generation.is_started():
		_generation.wait_to_finish()


func shutdown() -> void:
	# Let the final fade and mixer release finish while the tree is still running.
	configure(0, false, false, true, false)
	await get_tree().create_timer(GATE_SECONDS + 0.02).timeout
	set_process(false)
	_bgm.stop_all()
	_environment.stop_all()
	for voice in _combat_voices + _ui_voices + _priority_voices:
		if is_instance_valid(voice):
			voice.stream_paused = false
			voice.stop()
	await get_tree().create_timer(0.04).timeout


func _voice(bus: StringName, level: float) -> AudioStreamPlayer:
	var voice := AudioStreamPlayer.new()
	voice.bus = bus
	voice.volume_db = level
	add_child(voice)
	return voice


func configure(volume: int, music: bool, effects: bool, muted: bool, focused: bool) -> void:
	_focused = focused
	_volume = clampf(float(volume) / 100.0, 0.0, 1.0) if not muted else 0.0
	_music_allowed = music
	_effects_allowed = effects
	if not _can_effect():
		_batch.clear()
		_scheduled.clear()


func _window_live() -> bool:
	return _focused and (DisplayServer.get_name() == "headless" or
		(get_window().has_focus() and get_window().mode != Window.MODE_MINIMIZED))


func _can_effect() -> bool:
	return _effects_allowed and _volume > 0.0 and _window_live()


func scene(name: String) -> void:
	if _requested_scene == name:
		return
	_requested_scene = name
	_start_music_scene()


func _install_music(clips: Dictionary) -> void:
	for name: String in clips.bgm:
		if not _music.has(name):
			_music[name] = Synth.stream(clips.bgm[name], Synth.MUSIC_RATE, true)
			_ambience[name] = Synth.stream(clips.ambience[name], Synth.MUSIC_RATE, true)
	_start_music_scene()


func _start_music_scene() -> void:
	var fallback_scene := str(Catalog.scenes.get(_requested_scene, {}).get("fallback", _requested_scene))
	if not _requested_scene.is_empty() and not _music.has(fallback_scene):
		return
	_music_scene = _requested_scene
	for layer: String in ["bgm", "ambience"]:
		var loop: Node = _bgm if layer == "bgm" else _environment
		if _music_scene.is_empty() or not Catalog.scenes.has(_music_scene):
			loop.request("", null)
			continue
		var key := _music_scene + "/" + layer
		if not _sources.has(key):
			var resolved: Dictionary = Catalog.resolve(_music_scene, layer, external_root)
			if not resolved.has("stream"):
				var fallback: String = resolved.get("fallback", _music_scene)
				resolved["stream"] = (_music if layer == "bgm" else _ambience).get(fallback)
				resolved["source"] = "synth:" + fallback
			_sources[key] = resolved
		var resolved: Dictionary = _sources[key]
		loop.request(key, resolved.stream, float(resolved.get("gain_db", 0.0)))


func _process(delta: float) -> void:
	if _generation.is_started() and not _generation.is_alive():
		_install_music(_generation.wait_to_finish())
	var live := _window_live()
	for bus: String in _bus_gains:
		var enabled := _music_allowed if bus == "P06Music" else _effects_allowed
		var target := _volume if enabled and live else 0.0
		_bus_gains[bus] = move_toward(float(_bus_gains[bus]), target, delta / GATE_SECONDS)
		AudioServer.set_bus_volume_db(AudioServer.get_bus_index(bus), linear_to_db(maxf(_bus_gains[bus], 0.0001)))
	_bgm.advance(delta, float(_bus_gains.P06Music) > 0.0)
	_environment.advance(delta, float(_bus_gains.P06Ambience) > 0.0)
	if float(_bus_gains.P06Priority) == 0.0:
		for voice in _priority_voices:
			if is_instance_valid(voice):
				voice.stop()
	if not _can_effect():
		_batch.clear()
		_scheduled.clear()
		if float(_bus_gains.P06Effects) == 0.0:
			for voice in _combat_voices + _ui_voices:
				voice.stop()
		return
	var now := Time.get_ticks_msec()
	var waiting: Array[Dictionary] = []
	for entry in _scheduled:
		if now >= int(entry.due):
			_play(entry.cue, _combat_voices)
		else:
			waiting.append(entry)
	_scheduled = waiting


func ui(cue: String, owner_id := 0) -> void:
	_play(cue, _ui_voices, owner_id)


func stop_ui(owner_id: int) -> void:
	for voice in _ui_voices:
		if voice.get_meta(&"cue_owner", 0) == owner_id:
			voice.stop()


func _play(cue: String, voices: Array[AudioStreamPlayer], owner_id := 0) -> bool:
	if not _can_effect() or not _effects.has(cue):
		return false
	var frame := Engine.get_process_frames()
	if frame != _frame:
		_frame = frame
		_frame_combat = 0
		_frame_ui = 0
	var is_ui := voices == _ui_voices
	var now := Time.get_ticks_msec()
	if now - int(_last_cue.get(cue, -1000)) < 60 or (is_ui and _frame_ui >= UI_PER_FRAME) or (not is_ui and _frame_combat >= COMBAT_PER_FRAME):
		_dropped += 1
		return false
	for voice in voices:
		if not voice.playing:
			if is_ui:
				voice.set_meta(&"cue_owner", owner_id)
			voice.stream = _effects[cue]
			voice.play()
			_last_cue[cue] = now
			if is_ui:
				_frame_ui += 1
			else:
				_frame_combat += 1
			_played[cue] = int(_played.get(cue, 0)) + 1
			cue_played.emit(cue)
			return true
	_dropped += 1
	return false


func register_priority(voice: AudioStreamPlayer) -> void:
	_priority_voices = _priority_voices.filter(func(item): return is_instance_valid(item))
	_priority_voices.append(voice)
	voice.bus = PRIORITY_BUS


func allow_priority(cue: String, voice: AudioStreamPlayer) -> bool:
	if not _can_effect() or voice.playing:
		return false
	var frame := Engine.get_process_frames()
	if int(_priority_frame.get(cue, -1)) == frame:
		return false
	_priority_frame[cue] = frame
	return true


func cutin(profile: Dictionary) -> void:
	if profile.is_empty():
		return
	var key := _seen_battle + "/" + str(profile.get("actor")) + "/" + str(profile.get("tick"))
	if key == _cutin_id:
		return
	_cutin_id = key
	# Boss release already has its dedicated foreground cue.
	if profile.get("kind") != "MG01":
		ui("cutin")


func observe_battle(battle: Variant, fresh_commit: bool, reduced_motion: bool) -> void:
	_batch.clear()
	if not battle is Dictionary:
		_seen_battle = ""
		_seen_combat_tick = -1
		_seen_events.clear()
		_scheduled.clear()
		return
	var tick := int(battle.tick)
	if battle.id != _seen_battle:
		_scheduled.clear()
		_seen_battle = battle.id
		_seen_combat_tick = -1
		_seen_events.clear()
	if tick < _seen_combat_tick:
		return
	if tick > _seen_combat_tick:
		_seen_combat_tick = tick
		_seen_events.clear()
	var actors: Dictionary = {}
	for actor: Dictionary in battle.actors:
		actors[actor.id] = actor
	var contacts: Dictionary = {}
	for event: Dictionary in battle.events:
		var id: String = event.get("event_id", "")
		if id.is_empty() or _seen_events.has(id) or int(event.get("tick", tick)) != tick:
			continue
		_seen_events[id] = true
		if fresh_commit and _can_effect():
			_route_event(event, actors, contacts)
	if reduced_motion:
		for cue: String in _batch:
			_batch[cue].delay = mini(int(_batch[cue].delay), 36)
			_batch[cue].reduced = true


func _enqueue(cue: String, delay: int, event: Dictionary = {}, offset := 0) -> void:
	_batch[cue] = {"delay": delay, "key": str(event.get("actor", "")) + "/" + str(event.get("action_id", "")), "offset": offset}


func debug_state() -> Dictionary:
	return {"requested": _requested_scene, "scene": _music_scene, "ready": _music.size() == Catalog.scenes.size(),
		"bgm": _bgm.debug_state(), "ambience": _environment.debug_state(), "bus_gains": _bus_gains.duplicate(),
		"scheduled": _scheduled.duplicate(true), "batch": _batch.duplicate(true), "played": _played.duplicate(),
		"dropped": _dropped, "peak_scheduled": _peak_scheduled, "sources": _source_names()}


func _source_names() -> Dictionary:
	var names := {}
	for key: String in _sources:
		names[key] = _sources[key].source
	return names


func _projectile_release_ms(actor: String, basic: bool) -> int:
	if actor == "S03" and basic:
		return roundi(1000.0 * (BowVisual.BASIC_RELEASE - BowVisual.BASIC_START) / BowVisual.SHOT_SPEED)
	if actor == "M03":
		var release_time: float = CrossbowVisual.BASIC_RELEASE_TIME - 0.50 if basic else CrossbowVisual.BREACH_RELEASE_TIME
		return roundi(1000.0 * release_time / CrossbowVisual.BOLT_RECOVERY_SPEED)
	return 0


func _contact_ms(source: Dictionary, target: Dictionary, ranged: bool, basic: bool) -> int:
	if not ranged or source.is_empty() or target.is_empty():
		return 85
	var q: int = int(source.pos[0]) - int(target.pos[0])
	var r: int = int(source.pos[1]) - int(target.pos[1])
	var steps := maxi(maxi(absi(q), absi(r)), absi(q + r))
	return _projectile_release_ms(source.kind, basic) + clampi(steps * 40, 60, 200)


func _route_event(event: Dictionary, actors: Dictionary, contacts: Dictionary) -> void:
	var source: Dictionary = actors.get(event.get("actor", ""), {})
	var actor: String = source.get("kind", "")
	match event.type:
		"basic_start", "release":
			var basic: bool = event.type == "basic_start"
			var move: String = event.get("move", "")
			if move.begins_with("MG01-"):
				return # Dedicated MG01-A/B/C starts on the same release as Cut-in.
			var projectile: String = PROJECTILE_UNITS.get(actor, "") if basic else PROJECTILE_MOVES.get(move, "")
			if not projectile.is_empty() or (basic and actor in VFX.ARROW_ACTORS) or move in VFX.ARROW_MOVES:
				var target: Dictionary = actors.get(event.get("target", ""), {})
				var flight := 0.1
				if source.has("pos") and target.has("pos"):
					flight = clampf(Vector2(source.pos[0], source.pos[1]).distance_to(Vector2(target.pos[0], target.pos[1])) * 0.037, 0.07, 0.20)
				_enqueue(projectile if not projectile.is_empty() else "arrow", _projectile_release_ms(actor, basic), event, -roundi(flight * 1000.0))
			elif (basic and actor in VFX.MAGIC_ACTORS) or move in VFX.MAGIC_MOVES:
				_enqueue("magic", 0, event, -100)
			elif actor in SPEAR_UNITS or move in SPEAR_MOVES:
				_enqueue("stab", 0, event, -45)
			elif (basic and not actor.is_empty() and actor not in ["M02", "M04"]) or move in VFX.SLASH_MOVES:
				_enqueue("slash", 0, event, -45)
		"guard_redirect":
			var contact_event := event.duplicate()
			contact_event.actor = event.get("attacker", "")
			_enqueue("guard", 85, contact_event)
		"hit":
			if int(event.get("actual_hp_damage", 0)) <= 0 and int(event.get("absorbed", 0)) <= 0:
				return
			var action: String = event.get("action", "")
			var ranged := PROJECTILE_MOVES.has(action) or (action == "BASIC" and actor in VFX.ARROW_ACTORS)
			var lag := _contact_ms(source, actors.get(event.target, {}), ranged, action == "BASIC")
			contacts[event.target] = lag
			_enqueue("guard" if event.get("front_guard", false) or int(event.get("absorbed", 0)) > 0 else "arrow_hit" if ranged else "hit", lag, event)
		"down":
			_enqueue("down", int(contacts.get(event.actor, 85)) + 36)
		"heal":
			if int(event.get("effective", 0)) > 0:
				_enqueue("heal", 0, event, -230)
		"shared_shield", "private_shield", "boss_private_shield":
			if int(event.get("amount", 0)) > 0:
				_enqueue("shield", 0)


func flush_combat(contacts: Dictionary = {}) -> void:
	if not _can_effect():
		_batch.clear()
		return
	var now := Time.get_ticks_msec()
	# Distinct important feedback is admitted before ordinary attack transients.
	var order := ["heal", "shield", "guard", "down", "hit", "arrow_hit", "magic", "slash", "stab", "arrow", "bolt"]
	for cue: String in order:
		if not _batch.has(cue):
			continue
		var entry: Dictionary = _batch[cue]
		var delay: int = entry.delay
		if contacts.has(entry.key):
			delay = maxi(0, roundi(float(contacts[entry.key]) * 1000.0) + int(entry.offset))
		if entry.get("reduced", false):
			delay = mini(delay, 36)
		if _scheduled.size() < MAX_SCHEDULED:
			_scheduled.append({"cue": cue, "due": now + delay, "delay": delay, "key": entry.key})
		else:
			_dropped += 1
	_peak_scheduled = maxi(_peak_scheduled, _scheduled.size())
	_batch.clear()
