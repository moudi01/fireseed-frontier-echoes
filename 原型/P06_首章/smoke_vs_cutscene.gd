extends RefCounted

const Catalog := preload("res://cutscene_catalog.gd")
const Dialog := preload("res://smoke_dialog_checks.gd")
const Player := preload("res://cutscene_player.gd")
const Plates := preload("res://cutscene_plates.gd")
const Transition := preload("res://scene_transition.gd")


static func run(smoke) -> bool:
	var app = smoke.app
	smoke.get_window().notify_mouse_entered()
	if "--cutscene-receipt" in OS.get_cmdline_user_args():
		return await _receipt(smoke)
	if not app.view.hunt.reported and not await _receipt(smoke):
		return false
	app.settings["大字"] = "--p0-large" in OS.get_cmdline_user_args()
	app._town_tab("journal")
	var initial := Dialog._authority(app)
	var ids := {}
	for entry: Dictionary in Catalog.TABLE.data:
		if ids.has(entry.id) or not app.command_buttons.has("cutscene-" + entry.id):
			return _fail(smoke, "Missing journal entry or duplicate ID: " + entry.id)
		ids[entry.id] = true
		for key in ["title", "chapter_label", "location_label", "replay_key"]:
			if str(entry.get(key, "")).is_empty():
				return _fail(smoke, "Missing metadata: " + key)
		if Catalog.unlocked(entry.replay_key, {}, false):
			return _fail(smoke, "Replay unlocked without story evidence")
		var script := Catalog.sequence(entry.id, app.view)
		if script.is_empty():
			return _fail(smoke, "Unresolved dialogue source: " + entry.id)
		for beat: Dictionary in script.beats:
			if not Transition.Kind.has(beat.transition) or not ResourceLoader.exists(beat.fallback) \
					or beat.lines.is_empty() or beat.plate.is_empty():
				return _fail(smoke, "Invalid beat in " + entry.id)
			for rect: Array in [beat.shot_from, beat.shot_to]:
				if rect.size() != 4 or rect[2] <= 0 or rect[3] <= 0 or rect[0] < 0 or rect[1] < 0 \
						or rect[0] + rect[2] > 1.001 or rect[1] + rect[3] > 1.001:
					return _fail(smoke, "Invalid normalized shot: " + entry.id)
	# Exercise the live journal, including its rebuilt focus target on close.
	var key := "cutscene-ado-report"
	var origin: Button = app.command_buttons[key]
	origin.grab_focus()
	await Dialog._tap(smoke, KEY_ENTER)
	if not app._cutscene_active():
		return _fail(smoke, "Journal did not open the selected sequence")
	var player: Player = app._cutscene
	var beats: Array = player.sequence.beats
	if not await smoke._wait_until(func(): return player._plate != player._backdrop, 4000) \
			or player.plates.threaded_requests < 2:
		return _fail(smoke, "Bundled fallback textures did not arrive asynchronously")
	if not _fits(player) or player.subtitle.text != beats[0].lines[0]:
		return _fail(smoke, "First subtitle or layout mismatch")
	if not await smoke._wait_until(func(): return player.elapsed > 0.05, 2000):
		return _fail(smoke, "Normal cut never settled into the pan")
	await Dialog._tap(smoke, KEY_ESCAPE)
	var paused_time := player.elapsed
	var paused_shot := player.shot()
	await smoke.get_tree().create_timer(0.12).timeout
	if not player.suspended or player.elapsed != paused_time or player.shot() != paused_shot:
		return _fail(smoke, "Pan continued under settings")
	await Dialog._tap(smoke, KEY_ESCAPE)
	if not player.buttons.next.has_focus() or not await smoke._wait_until(func(): return player.shot() != paused_shot, 1000):
		return _fail(smoke, "Esc did not resume the interrupted pan and button focus")
	await Dialog._tap(smoke, KEY_SPACE)
	if player.line_index != 1:
		return _fail(smoke, "Space did not advance one line")
	await Dialog._tap(smoke, KEY_LEFT)
	await Dialog._tap(smoke, KEY_H)
	if player.line_index != 0 or not player.history.visible or not beats[0].lines[1] in player.history.text \
			or beats[1].lines[0] in player.history.text:
		return _fail(smoke, "History lost a seen line or exposed a future line")
	var timer := player.elapsed
	await Dialog._tap(smoke, KEY_ESCAPE)
	if not app.settings_open or not player.suspended or not await smoke._wait_focus("volume"):
		return _fail(smoke, "Esc did not transfer focus to unified settings")
	await smoke.get_tree().create_timer(0.15).timeout
	if timer != player.elapsed or not player.history.visible:
		return _fail(smoke, "Settings advanced the suspended presentation")
	app._toggle("低动态")
	await Dialog._tap(smoke, KEY_ESCAPE)
	if app.settings_open or player.suspended or not player.buttons.history.has_focus() or not player.reduced:
		return _fail(smoke, "Closing settings lost focus, position or reduced motion")
	await Dialog._tap(smoke, KEY_H)
	player.buttons.next.grab_focus()
	await Dialog._tap(smoke, KEY_ENTER)
	var point: Vector2 = smoke.get_viewport().get_final_transform() * (player.size * Vector2(0.50, 0.25))
	smoke._mouse(point, true)
	smoke._mouse(point, false)
	Input.flush_buffered_events()
	await smoke.get_tree().process_frame
	if player.beat_index != 1 or player.line_index != 0 or not player.transition._reduced \
			or player.fade_length != Transition.duration(Transition.Kind.FLASH, true):
		return _fail(smoke, "Click did not enter the reduced FLASH blend")
	var still := player.shot()
	await smoke.get_tree().create_timer(0.40).timeout
	if player.shot() != still or not _fits(player) or app._soundscape.debug_state().requested != "ado":
		return _fail(smoke, "Reduced pan, second subtitle layout or beat audio failed")
	var played: int = app._soundscape.debug_state().played.get("scene_flash", 0)
	if not played:
		return _fail(smoke, "Beat cue did not reach P06Soundscape")
	await Dialog._tap(smoke, KEY_SPACE)
	await Dialog._tap(smoke, KEY_SPACE)
	if player.visible or not await smoke._wait_focus(key):
		return _fail(smoke, "Natural completion did not restore journal focus")
	app.settings["静音"] = true
	app._apply_volume()
	app.command_buttons[key].pressed.emit()
	player.advance()
	player.advance()
	if player.subtitle.text != beats[1].lines[0] or not beats[1].cue_label in player.speaker.text \
			or not beats[1].speaker in player.speaker.text or not "2 / 2" in player.header.text \
			or app._soundscape.debug_state().played.get("scene_flash", 0) != played:
		return _fail(smoke, "Muted replay lost visual information or emitted audio")
	var completions := [0]
	var count_finish := func(): completions[0] += 1
	player.finished.connect(count_finish)
	await Dialog._tap(smoke, KEY_S)
	player.finish()
	player.finished.disconnect(count_finish)
	if completions[0] != 1 or player.visible or player.transition.visible or player.is_processing() \
			or app._soundscape.debug_state().requested != "town" or not await smoke._wait_focus(key):
		return _fail(smoke, "Skipping mid-transition left stale playback, audio or focus")
	# Walk all shipped lines at this viewport/font size, including archive copy.
	for entry: Dictionary in Catalog.TABLE.data:
		app.command_buttons["cutscene-" + entry.id].pressed.emit()
		while player.visible:
			await smoke.get_tree().process_frame
			if not _fits(player):
				return _fail(smoke, "Clipped subtitle or navigation: " + entry.id)
			player.advance()
	if not await _slots_and_auto(smoke, player) or not Dialog._unchanged(app, initial):
		return _fail(smoke, "Hot-swap, automatic hold or read-only replay failed")
	smoke.side_checks["cutscene"] = {"ids": ids.keys(), "window": str(smoke.get_window().size),
		"large": app.settings["大字"], "audio_flash_count": played, "authority": initial,
		"catalog": true, "all_lines_fit": true, "focus_restored": true, "read_only": true,
		"reduced_motion": true, "muted_captions": true, "external_and_fallback": true}
	return true


static func _receipt(smoke) -> bool:
	var app = smoke.app
	var chapter: bool = not app.view.chapter.archived
	var id := "chapter-archive" if chapter else "ado-report"
	var key := "quest archive CONFIRM" if chapter else "quest report MG01 CONFIRM"
	var version: int = app.client.frame.state_version
	if app._cutscene_active() or not await smoke._press(key) or not app._cutscene_active():
		return _fail(smoke, "A newly committed milestone did not open " + id)
	var expected := Dialog._authority(app)
	if expected.version != version + 1 or app._cutscene.sequence.id != id:
		return _fail(smoke, "Expected exactly one milestone commit")
	app._cutscene.finish()
	app._town_tab("journal")
	if not app.command_buttons.has("cutscene-" + id):
		return _fail(smoke, "Completed milestone did not unlock replay")
	app.command_buttons["cutscene-" + id].pressed.emit()
	app._cutscene.finish()
	smoke.side_checks["receipt"] = {"id": id, "authority": expected}
	return Dialog._unchanged(app, expected)


static func _fits(player: Player) -> bool:
	var frame := player.get_global_rect().grow(1)
	for label: Label in [player.header, player.speaker]:
		if not frame.encloses(label.get_global_rect()) or label.get_minimum_size().x > label.size.x + 1:
			return false
	var last_right := 0.0
	for button: Button in player.buttons.values():
		if not frame.encloses(button.get_global_rect()) or button.get_combined_minimum_size().x > button.size.x + 1:
			return false
		if button.global_position.x < last_right or button.global_position.y < player.subtitle.get_global_rect().end.y:
			return false
		last_right = button.get_global_rect().end.x
	return frame.encloses(player.subtitle.get_global_rect()) \
		and player.subtitle.get_content_height() <= player.subtitle.size.y + 1


static func _slots_and_auto(smoke, player: Player) -> bool:
	var root: String = smoke.app.data_dir.path_join("cutscenes")
	var dir := root.path_join("probe")
	DirAccess.make_dir_recursive_absolute(dir)
	var image := Image.create_empty(12, 8, false, Image.FORMAT_RGB8)
	image.fill(Color.GOLD)
	if image.save_png(dir.path_join("shot.png")) != OK:
		return false
	var first := {"plate": "shot.png", "portrait_slot": "shot.png", "lines": ["A"], "speaker": "A",
		"fallback": "res://assets/town/north_gate_registry.webp", "wait_for_input": true}
	var last := {"plate": "absent.webp", "lines": ["B"], "speaker": "B", "fade_duration": 0.0,
		"wait_for_input": false, "auto_hold": 0.12}
	player.play({"id": "probe", "chapter_label": "A", "location_label": "B", "title": "C",
		"beats": [first, last]}, smoke.app._soundscape, "town", smoke.app.settings, root)
	# No frame was yielded. No image decode or imported texture was joined by play().
	if player._plate != player._backdrop or player.plates._workers.is_empty() or player.plates._resources.is_empty():
		return false
	if not await smoke._wait_until(func(): return player._plate.get_size() == Vector2(12, 8) \
			and player.portrait.texture == player._plate, 4000):
		return false
	var sync := Plates.new()
	player.add_child(sync)
	sync.request(PackedStringArray([first.fallback]), true)
	var loaded := sync.first(PackedStringArray([first.fallback])) != null
	sync.retire()
	player.advance()
	return loaded and player._plate == player._backdrop and await smoke._wait_until(func(): return not player.visible, 1500)


static func _fail(smoke, message: String) -> bool:
	if smoke.failure.is_empty():
		smoke.failure = message
	return false
