extends SceneTree
## Runs against the editor project or an untouched exported PCK; no save edits.

const Audio = preload("res://p06_audio.gd")
const Synth = preload("res://p06_audio_synth.gd")
var failures: Array[String] = []
var report := {"failure": "", "checks": [], "mode": ""}
var output := ""


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	report.checks.append({"name": message, "pass": ok})
	if not ok:
		failures.append(message)


func _run() -> void:
	var mode := "component"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--audio-mode="):
			mode = arg.trim_prefix("--audio-mode=")
		if arg.begins_with("--audio-report="):
			output = arg.trim_prefix("--audio-report=")
	report.mode = mode
	# Capture before Master: exercise real mixing without playing test overloads aloud.
	AudioServer.set_bus_volume_db(0, -80.0)
	if mode == "component":
		await _components()
	elif mode == "settings-cold":
		await _settings(true)
	elif mode == "settings":
		await _settings(false)
	elif mode == "live":
		await _live()
	else:
		_check(false, "Unknown audio mode")
	if root.has_node("P06Soundscape"):
		await root.get_node("P06Soundscape").shutdown()
	report.failure = "; ".join(failures)
	if not output.is_empty():
		var file := FileAccess.open(output, FileAccess.WRITE)
		file.store_string(JSON.stringify(report, "\t"))
		file.close()
	print("VS_AUDIO ", report.failure if not failures.is_empty() else "PASS", " checks=", report.checks.size())
	quit(0 if failures.is_empty() else 1)


func _settle(seconds := 0.10) -> void:
	await create_timer(seconds).timeout


func _components() -> void:
	var service: Node = root.get_node("P06Soundscape")
	service.configure(100, true, true, false, true)
	service.scene("menu")
	_check(service.debug_state().bgm.wanted == "menu/bgm", "Menu starts before regional generation finishes")
	for frame in 1200:
		if service.debug_state().ready:
			break
		await process_frame
	_check(service.debug_state().ready, "All six fallback scenes generated")
	await _settle(0.72)
	var capture := AudioEffectCapture.new()
	capture.buffer_length = 2.0
	var mix := AudioServer.get_bus_index(Audio.ROOT_BUS)
	AudioServer.add_bus_effect(mix, capture)
	var transition_samples := PackedVector2Array()
	for scene in ["prologue", "town", "wild", "fortress", "ado", "menu"]:
		var before: Array = service.debug_state().bgm.slots
		service.scene(scene)
		var after: Array = service.debug_state().bgm.slots
		for i in before.size():
			_check(float(before[i].gain) == float(after[i].gain), "Scene request preserves voice gain: " + scene)
		await _settle(0.72)
		transition_samples.append_array(capture.get_buffer(capture.get_frames_available()))
		for bytes: PackedByteArray in [service._music[scene].data, service._ambience[scene].data]:
			_check(absf(float(bytes.decode_s16(0) - bytes.decode_s16(bytes.size() - 2))) / 32767.0 < 0.01, "Synth loop join has bounded sample discontinuity: " + scene)
		var state: Dictionary = service.debug_state()
		_check(state.bgm.wanted == scene + "/bgm" and state.ambience.wanted == scene + "/ambience", "Dual scene mapping: " + scene)
	var largest_step := 0.0
	var audible_peak := 0.0
	for index in range(1, transition_samples.size()):
		largest_step = maxf(largest_step, (transition_samples[index] - transition_samples[index - 1]).abs().x)
		audible_peak = maxf(audible_peak, absf(transition_samples[index].x))
	report["crossfade_pcm"] = {"samples": transition_samples.size(), "max_adjacent_step": largest_step, "peak": audible_peak}
	_check(transition_samples.size() > 10000 and audible_peak > 0.005 and largest_step < 0.03, "Actual scene crossfades have no large sample jumps")
	AudioServer.remove_bus_effect(mix, 1)
	for scene in ["town", "wild", "fortress", "menu", "ado", "prologue", "ado"]:
		service.scene(scene)
		await _settle(0.02)
	await _settle(0.75)
	var state: Dictionary = service.debug_state()
	var active := 0
	for slot: Dictionary in state.bgm.slots:
		if not slot.key.is_empty():
			active += 1
	_check(active == 1 and state.bgm.wanted == "ado/bgm", "Rapid switches settle with bounded voices and no backlog")
	for spec in [[0, true, true, false, true], [50, false, true, false, true], [50, true, false, false, true], [50, true, true, true, true], [50, true, true, false, false], [25, true, true, false, true]]:
		service.configure(spec[0], spec[1], spec[2], spec[3], spec[4])
		await _settle()
		state = service.debug_state()
		var bgm := float(spec[0]) / 100.0 if spec[1] and not spec[3] and spec[4] else 0.0
		var effects := float(spec[0]) / 100.0 if spec[2] and not spec[3] and spec[4] else 0.0
		_check(is_equal_approx(state.bus_gains.P06Music, bgm) and is_equal_approx(state.bus_gains.P06Ambience, effects)
			and is_equal_approx(state.bus_gains.P06Priority, effects), "Independent music/effects/master/mute/focus: " + str(spec))
	service.configure(100, true, true, false, true)
	await _settle()
	await _events(service)
	await _limiter(service)
	# Existing zero-length/missing candidates must fall back quietly.
	var catalog = load("res://p06_audio_tracks.tres")
	var resolved: Dictionary = catalog.resolve("town", "bgm", output.get_base_dir().path_join("missing"))
	_check(resolved.get("fallback") == "town", "Missing formal track falls back without loader errors")
	# A real WAV beside the EXE (private directory here) requires no source change.
	var directory := output.get_base_dir().path_join("external-audio")
	DirAccess.make_dir_recursive_absolute(directory)
	var wave := Synth.stream(Synth.effect_bytes("heal"), Synth.EFFECT_RATE)
	wave.save_to_wav(directory.path_join("town_bgm.wav"))
	resolved = catalog.resolve("town", "bgm", directory)
	_check(resolved.has("stream") and resolved.stream.loop_mode == AudioStreamWAV.LOOP_FORWARD, "External WAV override loops without import or code changes")
	report["component_state"] = service.debug_state()
	_check(AudioServer.get_bus_index(Audio.ROOT_BUS) >= 0, "Autoload buses remain until mixer shutdown")


func _events(service: Node) -> void:
	var actor := {"id": "s", "kind": "S03", "pos": [0, 0]}
	var target := {"id": "t", "kind": "EN01", "pos": [2, 0]}
	var snapshot := {"id": "component", "tick": 2, "actors": [actor, target], "events": [
		{"event_id": "release", "tick": 2, "type": "basic_start", "actor": "s", "target": "t", "action_id": "shot"},
		{"event_id": "hit", "tick": 2, "type": "hit", "actor": "s", "target": "t", "action_id": "shot", "action": "BASIC", "actual_hp_damage": 1},
		{"event_id": "heal", "tick": 2, "type": "heal", "actor": "s", "target": "t", "action_id": "mend", "effective": 1},
		{"event_id": "zero", "tick": 2, "type": "heal", "effective": 0},
		{"event_id": "old", "tick": 1, "type": "down", "actor": "t"}]}
	service.observe_battle(snapshot, true, false)
	service.flush_combat({"s/shot": 0.274, "s/mend": 0.23})
	var scheduled: Array = service.debug_state().scheduled
	var delays := {}
	for entry: Dictionary in scheduled:
		delays[entry.cue] = entry.delay
	_check(delays.get("arrow") == 200 and delays.get("arrow_hit") == 274 and delays.get("heal") == 0 and not delays.has("down"), "Audio launch/contact/heal share VFX contact map; historical events ignored")
	service.observe_battle(snapshot, true, false)
	_check(service.debug_state().batch.is_empty(), "Repeated same-tick delivery does not replay cues")
	service.observe_battle(null, false, false)
	service.observe_battle(snapshot, false, false)
	_check(service.debug_state().batch.is_empty(), "Cold snapshot consumes events silently")
	service.observe_battle(null, false, false)
	service.observe_battle(snapshot, true, true)
	service.flush_combat({"s/shot": 0.274})
	for entry: Dictionary in service.debug_state().scheduled:
		_check(int(entry.delay) <= 36, "Reduced motion sound delay bounded with VFX")
	service.configure(100, true, true, true, true)
	_check(service.debug_state().scheduled.is_empty(), "Muting discards queued transients")
	service.configure(100, true, true, false, true)
	await _settle()
	var played_before: Dictionary = service.debug_state().played
	for burst in 50:
		for cue: String in Synth.EFFECTS:
			service.ui(cue)
			service._play(cue, service._combat_voices)
	service.ui("unknown")
	var played_after: Dictionary = service.debug_state().played
	var admitted := 0
	for cue: String in played_after:
		admitted += int(played_after[cue]) - int(played_before.get(cue, 0))
	_check(admitted <= Audio.COMBAT_PER_FRAME + Audio.UI_PER_FRAME and service.debug_state().dropped > 0, "Same-frame burst is throttled; unknown cues produce no errors")
	service.observe_battle(null, false, false)
	for tick in 100:
		snapshot.tick = tick
		snapshot.events = [{"event_id": str(tick), "type": "hit", "actor": "s", "target": "t", "action_id": str(tick), "actual_hp_damage": 1}]
		service.observe_battle(snapshot, true, false)
		service.flush_combat({"s/" + str(tick): 0.5})
	_check(service.debug_state().peak_scheduled <= Audio.MAX_SCHEDULED, "Scheduled burst queue remains bounded")
	service.observe_battle(null, false, false)
	await _settle(0.5)


func _limiter(service: Node) -> void:
	var bus := AudioServer.get_bus_index(Audio.ROOT_BUS)
	var before := AudioEffectCapture.new()
	var after := AudioEffectCapture.new()
	AudioServer.add_bus_effect(bus, before, 0)
	AudioServer.add_bus_effect(bus, after)
	var bytes := PackedByteArray()
	bytes.resize(22050 * 2)
	for i in 22050:
		bytes.encode_s16(i * 2, roundi(0.95 * 32767.0 * sin(TAU * 1000.0 * i / 22050.0)))
	var voices: Array[AudioStreamPlayer] = []
	for index in 8:
		var voice := AudioStreamPlayer.new()
		voice.bus = Audio.PRIORITY_BUS
		voice.stream = Synth.stream(bytes, 22050, true)
		service.add_child(voice)
		voice.play()
		voices.append(voice)
	await _settle(0.4)
	var input := before.get_buffer(before.get_frames_available())
	var samples := after.get_buffer(after.get_frames_available())
	var pre_peak := 0.0
	var peak := 0.0
	for frame in input:
		pre_peak = maxf(pre_peak, maxf(absf(frame.x), absf(frame.y)))
	for frame in samples:
		peak = maxf(peak, maxf(absf(frame.x), absf(frame.y)))
	report["limiter"] = {"input_peak": pre_peak, "output_peak": peak, "samples": samples.size(), "driver": AudioServer.get_driver_name(), "ceiling_db": -1.0}
	_check(input.size() > 1000 and pre_peak > 2.0 and peak > 0.1 and peak <= db_to_linear(-1.0) + 0.001, "Actual mixer overload is limited to -1 dBFS")
	for voice in voices:
		voice.queue_free()
	AudioServer.remove_bus_effect(bus, 2)
	AudioServer.remove_bus_effect(bus, 0)


func _app() -> Node:
	var app = load("res://main.tscn").instantiate()
	root.add_child(app)
	current_scene = app
	return app


func _idle(app: Node) -> bool:
	for frame in 2400:
		if app.client != null and app.opened and not app.client.busy:
			return true
		await process_frame
	return false


func _settings(cold: bool) -> void:
	var app := _app()
	await _settle(0.2)
	_check(app._main_menu and app._soundscape.debug_state().requested == "menu", "Real player entry starts menu music")
	if cold:
		_check(app.volume == 37 and not app.settings["音乐"] and app.settings["音效"] and app.settings["静音"], "Cold process reloads all audio preferences")
	else:
		app._toggle("音乐")
		app._toggle("静音")
		app._preview_settings_volume(37)
		app._commit_settings_volume()
		_check(app.volume == 37 and not app.settings["音乐"] and app.settings["静音"], "Settings UI handlers save audio preferences")
	_check(app.audio.volume_db == app.WARNING_LEVEL_DB, "Priority master gain is applied once")
	await _settle()
	_check(app._soundscape.debug_state().bus_gains.P06Music == 0.0 and app._soundscape.debug_state().bus_gains.P06Ambience == 0.0, "Muted persisted entry has no audible loop")
	if not cold:
		var service_id: int = app._soundscape.get_instance_id()
		app._switch_player_scene("new", "audio-new")
		await process_frame
		await process_frame
		app = current_scene
		_check(app._soundscape.get_instance_id() == service_id and app._soundscape.debug_state().requested == "prologue", "Menu to prologue reload preserves live audio service")
		for frame in 2400:
			if not app.client.frame.is_empty() and not app.client.busy:
				break
			await process_frame
		_check(not app.client.frame.is_empty() and not app.client.busy, "New game sidecar opens after audio-preserving reload")
	app.queue_free()
	await process_frame


func _live() -> void:
	var app := _app()
	if not await _idle(app):
		_check(false, "Live seed opens")
		return
	app._town_guide_enabled = false
	app._explore_guide_enabled = false
	app._explore_auto_narrative_enabled = false
	var service: Node = app._soundscape
	var original: Dictionary = app.view.duplicate(true)
	var version: int = app.client.frame.state_version
	var digest: String = app.client.frame.state_digest
	app.settings["静音"] = true
	app._apply_volume()
	app._render()
	await _settle()
	_check(app.view == original and app.client.frame.state_version == version and app.client.frame.state_digest == digest, "Muting leaves authoritative view, warning cells and subtitles unchanged")
	app.settings["静音"] = false
	app._apply_volume()
	var releases := {}
	var seen := {}
	var matching_contacts := 0
	for step in 60:
		if app.view.get("phase") != "BATTLE":
			break
		var memory: Dictionary = app.view.get("battle_memory", {})
		var command := "step" if memory.is_empty() else "memory"
		var args: Array = [] if memory.is_empty() else ["skip", str(memory.id)]
		if not app.client.submit(command, args) or not await _idle(app) or app.client.frame.status != "COMMITTED":
			_check(false, "Live battle commits without errors")
			break
		app._resume_visible_presentation()
		var battle: Dictionary = app.view.get("battle_view", {})
		for event: Dictionary in battle.get("events", []):
			if event.type == "release" and str(event.get("move", "")).begins_with("MG01-") and not seen.has(event.event_id):
				seen[event.event_id] = true
				releases[event.move] = int(releases.get(event.move, 0)) + 1
		for entry: Dictionary in service.debug_state().scheduled:
			if entry.cue in ["hit", "arrow_hit", "guard"] and app.board.stage.battle_vfx_contacts.has(entry.key):
				matching_contacts += 1
		await _settle(0.42)
		report["last_cutin"] = app.board.cutin.current()
		if releases.size() == 3:
			break
	_check(releases.size() == 3, "Live Ado battle releases all three signature moves")
	_check(app.ado_sound_counts == releases, "Dedicated Ado audio counts equal live release events")
	_check(matching_contacts > 0, "Real battle audio uses current visual contact timings")
	report["ado_releases"] = releases
	report["ado_sound_counts"] = app.ado_sound_counts.duplicate()
	report["audio_state"] = service.debug_state()
	app.queue_free()
	await process_frame
