extends RefCounted

const OPENING_CUES := ["TD001", "TD002", "TD003", "TD032"]
const REOPEN_SETTINGS := "--settings-dialog-reopen"


static func run(smoke) -> bool:
	if DisplayServer.get_name() == "headless":
		smoke.get_window().notify_mouse_entered()
	if smoke.mode == "opening-flow":
		return await _opening_flow(smoke)
	return await _settings_dialog(smoke, REOPEN_SETTINGS in OS.get_cmdline_user_args())


static func _settings_dialog(smoke, reopening: bool) -> bool:
	var app = smoke.app
	var authority := _authority(app)
	var expected: Dictionary = app.DEFAULT_SETTINGS.duplicate()
	var path: String = app.data_dir.path_join("display.cfg")
	var startup_volume: int = app.volume
	if reopening:
		if not _matches_first_settings_process(smoke, authority):
			return false
		expected["音效"] = false
		if app.settings != expected or app.volume != 0 or not _saved_settings(path, expected, 0):
			return _fail(smoke, "Cold startup did not restore zero volume and the sound toggle")
		await _tap(smoke, KEY_ESCAPE)
	else:
		if FileAccess.file_exists(path) or app.settings != expected or app.volume != app.DEFAULT_VOLUME:
			return _fail(smoke, "Settings setup needs a fresh data directory and the declared defaults")
		if not await _click(smoke, "settings"):
			return false
	if not app.settings_open or not await smoke._wait_focus("volume"):
		return _fail(smoke, "Opening settings did not focus the volume row")
	var reset: Button = app.command_buttons["settings-reset"]
	var track: HSlider = app._settings_overlay._track
	if reopening:
		if track.value != 0 or reset.disabled:
			return _fail(smoke, "The reopened dialog did not display the saved override")
		if not await _click(smoke, "settings-reset"):
			return false
		if app.settings != app.DEFAULT_SETTINGS or app.volume != app.DEFAULT_VOLUME \
				or track.value != app.DEFAULT_VOLUME or not reset.disabled \
				or not _saved_settings(path, app.DEFAULT_SETTINGS, app.DEFAULT_VOLUME):
			return _fail(smoke, "Restore Defaults did not replace the zero-volume and sound overrides")
	else:
		if not reset.disabled or track.value != app.DEFAULT_VOLUME:
			return _fail(smoke, "Fresh settings did not display disabled Restore Defaults and default volume")
		await _tap(smoke, KEY_LEFT)
		if app.volume != 95 or track.value != 95 or not _saved_settings(path, expected, 95):
			return _fail(smoke, "Left on the volume row did not persist a five-point decrease")
		await _tap(smoke, KEY_RIGHT)
		if app.volume != 100 or track.value != 100 or not reset.disabled:
			return _fail(smoke, "Right on the volume row did not restore default volume")
		await _tap(smoke, KEY_ENTER)
		if app.volume != 75 or track.value != 75:
			return _fail(smoke, "Enter on the volume row did not move to its next preset")
		await _tap(smoke, KEY_DOWN)
		if not await smoke._wait_focus("音效"):
			return _fail(smoke, "Down from volume did not focus Sound Effects")
		await _tap(smoke, KEY_LEFT)
		await _tap(smoke, KEY_RIGHT)
		if app.volume != 75 or not await smoke._wait_focus("音效"):
			return _fail(smoke, "Horizontal navigation outside the volume row changed volume or focus")
		await _tap(smoke, KEY_ENTER)
		expected["音效"] = false
		if app.settings != expected or not _saved_settings(path, expected, 75):
			return _fail(smoke, "Enter on Sound Effects did not persist its toggle")
		await _tap(smoke, KEY_UP)
		if not await smoke._wait_focus("volume"):
			return _fail(smoke, "Up from Sound Effects did not return to volume")
		if not await _drag_volume_to_zero(smoke, track, path) or not _saved_settings(path, expected, 0):
			return _fail(smoke, "Releasing the slider did not persist zero volume")
		if reset.disabled:
			return _fail(smoke, "Restore Defaults stayed disabled with saved overrides")
	if not await _license_reader(smoke):
		return false
	await _tap(smoke, KEY_ESCAPE)
	if not await _settings_dismissed(smoke) or not _opening_line(app, 0):
		return _fail(smoke, "Escape from settings did not return to the same opening line")
	if not _unchanged(app, authority):
		return _fail(smoke, "Display settings changed the campaign save or submitted a command")
	smoke.side_checks["settings_dialog"] = {
		"phase": "cold-reopen-and-reset" if reopening else "keyboard-and-slider",
		"startup_volume": startup_volume, "volume": app.volume,
		"sound_effects": app.settings["音效"], "authority": authority,
		"matched_first_process": reopening,
	}
	return true


static func _license_reader(smoke) -> bool:
	var app = smoke.app
	var settings_file: String = app.data_dir.path_join("display.cfg")
	var before := FileAccess.get_sha256(settings_file)
	if not await _click(smoke, "settings-licenses"):
		return false
	var reader = app._settings_overlay._reader
	if reader == null or not reader.visible or reader._body.editable:
		return _fail(smoke, "The settings license button did not open a read-only reader")
	var installed := OS.get_executable_path().get_base_dir()
	var documents := 0
	for index in reader.Documents.size():
		reader._section.select(index)
		reader._section.item_selected.emit(index)
		var relative: String = reader.Documents[index][1]
		var file := installed.path_join(relative)
		if reader._location.text != relative or reader._body.text.is_empty():
			return _fail(smoke, "Empty or misidentified license document: " + relative)
		if FileAccess.file_exists(file):
			var expected := FileAccess.get_file_as_string(file).replace("\r\n", "\n")
			if reader._body.text != expected:
				return _fail(smoke, "License reader does not match the installed file: " + relative)
			documents += 1
		elif not OS.has_feature("editor") or not reader._body.text.contains("未能读取随包文件"):
			return _fail(smoke, "Missing license document: " + relative)
	reader.get_ok_button().pressed.emit()
	if not await smoke._wait_focus("settings-licenses") or reader.visible or not app.settings_open \
			or FileAccess.get_sha256(settings_file) != before:
		return _fail(smoke, "Leaving the license reader changed settings or lost keyboard focus")
	smoke.side_checks["license_documents"] = documents
	return true


static func _matches_first_settings_process(smoke, authority: Dictionary) -> bool:
	var app = smoke.app
	var path: String = app.data_dir.path_join(app.case_name + ".settings-dialog.json")
	if not FileAccess.file_exists(path):
		return _fail(smoke, "Cold startup requires the first settings-dialog report for the same case")
	var report: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not report is Dictionary or report.get("scenario") != "settings-dialog" \
			or report.get("passed") != true or report.get("steps") != []:
		return _fail(smoke, "The first settings-dialog report did not record a successful read-only phase")
	var evidence: Variant = report.get("side_controls")
	var first: Variant = evidence.get("settings_dialog") if evidence is Dictionary else null
	if not first is Dictionary or first.get("phase") != "keyboard-and-slider" \
			or first.get("volume") != 0 or first.get("sound_effects") != false:
		return _fail(smoke, "The first settings-dialog report did not record the slider commit")
	var saved: Variant = first.get("authority")
	if not saved is Dictionary or saved.get("version") != authority.version \
			or saved.get("digest") != authority.digest or report.get("state_digest") != authority.digest \
			or saved.get("file_hashes") != authority.file_hashes:
		return _fail(smoke, "Cold settings startup changed the campaign since the first process")
	return true


static func _drag_volume_to_zero(smoke, track: HSlider, path: String) -> bool:
	var app = smoke.app
	var rect := track.get_global_rect()
	var transform := track.get_viewport().get_final_transform()
	var start := transform * (rect.position + rect.size * Vector2(0.73, 0.5))
	var end := transform * (rect.position + rect.size * Vector2(0.02, 0.5))
	var before := FileAccess.get_sha256(path)
	if not _hover(smoke, track, start):
		return _fail(smoke, "The volume slider did not receive the mouse")
	smoke._mouse(start, true)
	smoke._mouse_motion(end, end - start, true)
	Input.flush_buffered_events()
	await smoke.get_tree().process_frame
	var previewed: bool = track.value == 0 and app.volume == 0 and app._settings_volume_dirty \
		and FileAccess.get_sha256(path) == before
	smoke._mouse(end, false)
	Input.flush_buffered_events()
	await smoke.get_tree().process_frame
	if not previewed or app._settings_volume_dirty:
		return _fail(smoke, "The held slider did not preview zero without saving before release")
	return true


static func _opening_flow(smoke) -> bool:
	var app = smoke.app
	var authority := _authority(app)
	var lines: Array = app.view.get("opening_lines", [])
	if lines.map(func(line: Dictionary) -> String: return line.id) != OPENING_CUES \
			or not _opening_line(app, 0) or app.settings["大字"]:
		return _fail(smoke, "Opening flow needs the initial north-gate line at standard text size")
	await smoke.get_tree().process_frame
	var reader: Control = app._opening_dialogue
	var body: Label = reader._body
	var normal_px := body.get_theme_font_size("font_size")
	if not _reader_fits(app, ["subtitle-next"]):
		return _fail(smoke, "The standard opening reader clipped the first line or its next button")
	await _tap(smoke, KEY_ESCAPE)
	if not app.settings_open:
		return _fail(smoke, "Escape did not open settings over the first opening line")
	if not await _click(smoke, "大字"):
		return false
	await _tap(smoke, KEY_ESCAPE)
	if not await _settings_dismissed(smoke) or not app.settings["大字"] or not _opening_line(app, 0) \
			or body.get_theme_font_size("font_size") <= normal_px:
		return _fail(smoke, "Large text did not resize the displayed opening line in place")
	var large_px := body.get_theme_font_size("font_size")
	for index in OPENING_CUES.size():
		var action_keys := ["subtitle-next"] if index < OPENING_CUES.size() - 1 else [
			"opening-reopen-record", "opening-ask", "opening",
		]
		if not await _settled_line(smoke, index) or not _reader_fits(app, action_keys):
			return _fail(smoke, "Large opening text or actions were clipped at " + OPENING_CUES[index])
		if index == 0:
			await _tap(smoke, KEY_SPACE)
		elif index == 1:
			if not await _click(smoke, "subtitle-next"):
				return false
		elif index == 2:
			if not await smoke._wait_focus("subtitle-next"):
				return _fail(smoke, "Opening did not focus Next before its final line")
			await _tap(smoke, KEY_ENTER)
	if app.command_buttons.has("subtitle-next"):
		return _fail(smoke, "The final opening line still offered a next line")
	await _tap(smoke, KEY_LEFT)
	if not await _settled_line(smoke, OPENING_CUES.size() - 2):
		return false
	if not await _click(smoke, "opening", "跳过开场"):
		return false
	if not app._town_full_bleed or app._opening_full_bleed or reader.visible \
			or not _unchanged(app, authority):
		return _fail(smoke, "Skipping the opening did not reach town with its original campaign save")
	if not await smoke._open_town_commission() or not await smoke._commands([
		"quest commission CONFIRM", "tutorial recommend CONFIRM", "tutorial start", "move A",
	]):
		return false
	var contact := _authority(app)
	if not app.view.get("route", {}).get("contact_pending", false):
		return _fail(smoke, "Replay setup did not reach the first paused encounter")
	if not await smoke._press("settings") or not await _click(smoke, "opening-replay"):
		return false
	if not await _settings_dismissed(smoke) or not app.captions_open or not await _settled_line(smoke, 0) \
			or body.get_theme_font_size("font_size") != large_px \
			or not _reader_fits(app, ["subtitle-next"]):
		return _fail(smoke, "Replay from encounter settings did not restart at the first large-text line")
	await _tap(smoke, KEY_SPACE)
	if not await _settled_line(smoke, 1) or not await _click(smoke, "opening", "返回"):
		return false
	if app.captions_open or app._opening_full_bleed or app.settings_open \
			or not app.command_buttons.has("fight") or not _unchanged(app, contact):
		return _fail(smoke, "Returning from replay did not restore the same paused encounter")
	smoke.side_checks["opening_flow"] = {
		"cues": OPENING_CUES, "standard_font_px": normal_px, "large_font_px": large_px,
		"skip_authority": authority, "replay_authority": contact,
	}
	return true


static func _settled_line(smoke, index: int) -> bool:
	var app = smoke.app
	if not await smoke._wait_until(func() -> bool: return not app._opening_art.is_cutting(), 2000):
		return _fail(smoke, "Opening transition did not settle at " + OPENING_CUES[index])
	await smoke.get_tree().process_frame
	if not _opening_line(app, index):
		return _fail(smoke, "Opening did not display the expected line " + OPENING_CUES[index])
	return true


static func _opening_line(app, index: int) -> bool:
	var reader: Control = app._opening_dialogue
	var lines: Array = app.view.get("opening_lines", [])
	if reader == null or index >= lines.size():
		return false
	var line: Dictionary = lines[index]
	return app.caption_index == index and app._opening_full_bleed and reader._body.is_visible_in_tree() \
		and reader._speaker.is_visible_in_tree() and reader._body.text == line.text \
		and reader._speaker.text == line.speaker and app._opening_art._cue == line.id


static func _reader_fits(app, action_keys: Array) -> bool:
	var reader: Control = app._opening_dialogue
	var body: Label = reader._body
	var scroll: ScrollContainer = reader._body_scroll
	var bounds := reader.get_global_rect().grow(1.0)
	var text_area := scroll.get_global_rect()
	var lines := body.get_line_count()
	if lines < 1 or lines != body.get_visible_line_count() or not bounds.encloses(text_area) \
			or body.size.x > scroll.size.x + 1.0:
		return false
	if body.size.y > scroll.size.y + 1.0 and not scroll.get_v_scroll_bar().is_visible_in_tree():
		return false
	var areas: Array[Rect2] = [text_area]
	for key: String in action_keys:
		var button: Button = app.command_buttons.get(key)
		if button == null or not button.is_visible_in_tree() or button.disabled:
			return false
		var area := button.get_global_rect()
		if not bounds.encloses(area) or areas.any(func(other: Rect2) -> bool: return area.intersects(other)):
			return false
		areas.append(area)
	return true


static func _settings_dismissed(smoke) -> bool:
	var app = smoke.app
	return await smoke._wait_until(func() -> bool:
		return not app.settings_open and not app._settings_overlay.is_visible_in_tree(), 1000)


static func _tap(smoke, key: int) -> void:
	smoke._key(key, true)
	smoke._key(key, false)
	Input.flush_buffered_events()
	await smoke.get_tree().process_frame


static func _click(smoke, key: String, caption := "") -> bool:
	await smoke.get_tree().process_frame
	var button: Button = smoke.app.command_buttons.get(key)
	if button == null or button.disabled or not button.is_visible_in_tree() \
			or (not caption.is_empty() and button.text != caption):
		return _fail(smoke, "Unavailable dialog button: " + key)
	var point: Vector2 = smoke._button_point(button)
	if not _hover(smoke, button, point):
		return _fail(smoke, "Mouse missed dialog button: " + key)
	smoke._mouse(point, true)
	smoke._mouse(point, false)
	Input.flush_buffered_events()
	await smoke.get_tree().process_frame
	return true


static func _hover(smoke, control: Control, point: Vector2) -> bool:
	smoke._mouse_motion(point, Vector2.ZERO, false)
	Input.flush_buffered_events()
	return control.get_viewport().gui_get_hovered_control() == control


static func _saved_settings(path: String, values: Dictionary, volume: int) -> bool:
	var file := ConfigFile.new()
	if file.load(path) != OK or file.get_value("presentation", "volume", -1) != volume:
		return false
	for key: String in values:
		if not file.has_section_key("presentation", key) or file.get_value("presentation", key) != values[key]:
			return false
	return true


static func _authority(app) -> Dictionary:
	var slot: String = app.data_dir.path_join("runs").path_join(app.case_name)
	var hashes := {}
	for name: String in ["save.json", "save.json.bak", "ledger.json"]:
		var path := slot.path_join(name)
		hashes[name] = FileAccess.get_sha256(path) if FileAccess.file_exists(path) else ""
	return {
		"version": app.client.frame.state_version,
		"digest": app.client.frame.state_digest,
		"file_hashes": hashes,
	}


static func _unchanged(app, expected: Dictionary) -> bool:
	return not expected.file_hashes["save.json"].is_empty() and not app.client.busy \
		and app.client.pending.is_empty() and _authority(app) == expected


static func _fail(smoke, message: String) -> bool:
	if smoke.failure.is_empty():
		smoke.failure = message
	return false
