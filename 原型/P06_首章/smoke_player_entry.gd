extends Node

# A root-owned observer survives the same scene reloads used by real players.
# Run twice in separate processes against the same --data directory.
const Catalog = preload("res://slot_catalog.gd")
const SAVE_FILES := ["save.json", "save.json.bak", "ledger.json", "save.json.finale_retry.json"]
var app: Control:
	get: return get_tree().current_scene as Control
var data := ""
var phase := "fresh"
var large := false
var failure := ""
var result := {"scenario": "player-entry", "inputs": [], "checks": {}, "frame_intervals_usec": {}}


func start(initial: Control) -> void:
	data = initial.data_dir
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--entry-phase="): phase = arg.trim_prefix("--entry-phase=")
	large = "--entry-large" in OS.get_cmdline_user_args()
	_run.call_deferred()


func _check(ok: bool, message: String) -> bool:
	if not ok and failure.is_empty():
		failure = message
		push_error("player-entry: " + message)
	return ok


func _wait(test: Callable, seconds := 15.0) -> bool:
	var deadline := Time.get_ticks_msec() + int(seconds * 1000)
	while not test.call() and Time.get_ticks_msec() < deadline:
		await get_tree().process_frame
	return _check(test.call(), "Timed out in " + str(result.inputs.back() if not result.inputs.is_empty() else phase))


func _tap(code: int, window: Window = null) -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.pressed = pressed
		if window == null: Input.parse_input_event(event)
		else: window.push_input(event)
	Input.flush_buffered_events()
	await get_tree().process_frame


func _click(button: Control) -> bool:
	var parent := button.get_parent()
	while parent is Control:
		if parent is ScrollContainer: parent.ensure_control_visible(button)
		parent = parent.get_parent()
	await get_tree().create_timer(0.3).timeout
	if not _check(is_instance_valid(button) and button.is_visible_in_tree(), "Invisible input target"):
		return false
	if not _check(button.get_viewport_rect().grow(1).encloses(button.get_global_rect()), "Input target clipped by window: " + str(button)):
		return false
	var point: Vector2 = button.get_viewport().get_final_transform() * button.get_global_rect().get_center()
	var motion := InputEventMouseMotion.new()
	motion.position = point
	motion.global_position = point
	Input.parse_input_event(motion)
	Input.flush_buffered_events()
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = point
		event.global_position = point
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		Input.parse_input_event(event)
	Input.flush_buffered_events()
	await get_tree().process_frame
	return true


func _press(key: String, keyboard := false) -> bool:
	await get_tree().process_frame
	var button: Button = app.command_buttons.get(key)
	if not _check(button != null and not button.disabled and button.is_visible_in_tree(), "Unavailable: " + key):
		return false
	result.inputs.append({"key": key, "input": "keyboard" if keyboard else "mouse"})
	if keyboard:
		for attempt in app.command_buttons.size() + 16:
			if get_tree().root.gui_get_focus_owner() == button: break
			await _tap(KEY_TAB)
		if not _check(get_tree().root.gui_get_focus_owner() == button, "Tab cannot reach " + key): return false
		await _tap(KEY_ENTER)
	else:
		if not await _click(button): return false
	await get_tree().create_timer(0.35).timeout
	return true


func _hashes() -> Dictionary:
	var hashes := {}
	for slot in Catalog.list_slots(data):
		for file in SAVE_FILES:
			var path: String = data.path_join("runs").path_join(slot.name).path_join(file)
			if FileAccess.file_exists(path): hashes[slot.name + "/" + file] = FileAccess.get_sha256(path)
	return hashes


func _authority() -> Dictionary:
	return {"version": app.client.frame.state_version, "digest": app.client.frame.state_digest, "hashes": _hashes()}


func _menu() -> bool:
	return is_instance_valid(app) and app._main_menu and app.client == null and app.command_buttons.has("choose-slot")


func _ready_game() -> bool:
	return is_instance_valid(app) and not app._main_menu and is_instance_valid(app.client) \
		and not app.client.busy and not app.client.blocked and not app.view.is_empty()


func _sample(mark: String) -> bool:
	await get_tree().create_timer(0.4).timeout
	if app.settings_open:
		for button: Button in app._settings_overlay.buttons.values():
			if button.is_visible_in_tree() and not button.disabled:
				if not _check(app.get_viewport_rect().grow(1).encloses(button.get_global_rect()), "Settings control clipped: " + button.text): return false
	var frames := []
	var prior := Time.get_ticks_usec()
	for index in 180:
		await get_tree().process_frame
		var now := Time.get_ticks_usec()
		frames.append(now - prior)
		prior = now
	result.frame_intervals_usec[mark] = frames
	if "--entry-background" in OS.get_cmdline_user_args():
		await RenderingServer.frame_post_draw
		var viewport: Viewport = get_tree().root
		if mark == "help": viewport = app._settings_overlay._help_reader
		var pixels := viewport.get_texture().get_image()
		if not _check(pixels != null and not pixels.is_empty(), "GPU readback is empty"): return false
		var path := data.path_join(phase + "-" + mark + ".png")
		if not _check(pixels.save_png(path) == OK, "GPU readback could not be saved"): return false
		result.checks["render_capture_" + mark] = {"path": path, "width": pixels.get_width(), "height": pixels.get_height(), "method": "GPU viewport readback on a private Win32 desktop"}
	if "--entry-capture" in OS.get_cmdline_user_args():
		_write("capture-request.json", {"mark": phase + "-" + mark, "pid": OS.get_process_id()})
		if not await _wait(func() -> bool: return FileAccess.file_exists(data.path_join("capture-ack")), 30): return false
		DirAccess.remove_absolute(data.path_join("capture-ack"))
		DirAccess.remove_absolute(data.path_join("capture-request.json"))
	return failure.is_empty()


func _read_help() -> bool:
	var before := _hashes()
	var cfg := FileAccess.get_sha256(data.path_join("display.cfg"))
	if not await _press("settings-help", true): return false
	var reader = app._settings_overlay._help_reader
	if not _check(reader != null and reader.visible and not reader._body.editable, "Help is not a read-only modal"): return false
	for index in reader.Sections.size():
		reader._section.select(index)
		reader._section.item_selected.emit(index)
		if not _check(not reader._body.text.is_empty(), "Empty help section"): return false
	if not await _sample("help"): return false
	reader.get_ok_button().pressed.emit()
	if not await _wait(func() -> bool: return not reader.visible): return false
	if not _check(app.settings_open and get_tree().root.gui_get_focus_owner() == app.command_buttons["settings-help"], "Help did not restore settings focus"): return false
	if not _check(before == _hashes() and cfg == FileAccess.get_sha256(data.path_join("display.cfg")), "Help wrote campaign/settings"): return false
	result.checks["help"] = {"sections": reader.Sections.size(), "zero_writes": true, "return_focus": true}
	return true


func _settings(fresh: bool) -> bool:
	var before := _hashes()
	if not await _press("settings", true): return false
	if not _check(app.settings_open and get_tree().root.gui_get_focus_owner() == app.command_buttons["volume"], "Settings focus missing"): return false
	if fresh:
		for index in 13: await _tap(KEY_LEFT)
		if large and not await _press("大字", true): return false
		if not await _press("低动态") or not await _press("战斗数字") or not await _press("战斗数字"): return false
	if not _check(app.volume == 35 and app.settings["大字"] == large and app.settings["低动态"], "Settings did not persist"): return false
	if not await _sample("settings"): return false
	if not await _read_help(): return false
	if not await _press("settings-licenses", true): return false
	var reader = app._settings_overlay._reader
	if not _check(reader.visible and not reader._body.editable, "License reader missing"): return false
	for index in reader.Documents.size():
		reader._section.select(index)
		reader._section.item_selected.emit(index)
		var path: String = OS.get_executable_path().get_base_dir().path_join(reader.Documents[index][1])
		if not _check(reader._body.text == FileAccess.get_file_as_string(path).replace("\r\n", "\n"), "Installed license mismatch"): return false
	reader.get_ok_button().pressed.emit()
	if not await _wait(func() -> bool: return not reader.visible): return false
	if not _check(get_tree().root.gui_get_focus_owner() == app.command_buttons["settings-licenses"], "License focus missing"): return false
	await _tap(KEY_ESCAPE)
	if not await _wait(func() -> bool: return not app.settings_open): return false
	result.checks["settings"] = {"volume": app.volume, "large": large, "licenses": reader.Documents.size(), "zero_campaign_writes": before == _hashes()}
	return _check(before == _hashes(), "Settings changed campaign")


func _new() -> bool:
	if not await _press("new-cycle", true) or not await _wait(_ready_game): return false
	return _check(app.case_name.begins_with("run-") and app.client.frame.state_version == 0 \
		and app.view.phase == "TOWN" and not app.view.get("commissioned", false) \
		and not app._ending_archive_open and not app._first_expedition_open and app.confirmation.is_empty(), "New cycle retained old state")


func _fresh() -> bool:
	if not _check(Catalog.list_slots(data).is_empty() and app.command_buttons["continue-run"].disabled, "Fresh data is not empty"): return false
	if not await _sample("menu"): return false
	if not await _press("choose-slot", true): return false
	if not _check(app._slot_rows.is_empty(), "Empty slot list has entries"): return false
	await _tap(KEY_ESCAPE)
	if not await _settings(true) or not await _new(): return false
	var slot: String = app.case_name
	# Skip through the player's opening control; keep both tutorial guides enabled.
	if not await _wait(func() -> bool: return app._opening_full_bleed and app.command_buttons.has("opening"), 25): return false
	if not await _press("opening") or not await _wait(func() -> bool: return app._town_full_bleed): return false
	var guide_steps := []
	for index in 24:
		if app.view.phase == "EXPLORE": break
		if not await _wait(func() -> bool: return app._town_guide_target_button != null): return false
		guide_steps.append(app._town_spotlight._step)
		if not await _click(app._town_guide_target_button) or not await _wait(_ready_game): return false
		await get_tree().create_timer(0.4).timeout
	if not _check(app.view.phase == "EXPLORE" and app.view.commissioned, "Town tutorial did not depart"): return false
	if not await _sample("explore"): return false
	# Closing the departure dialogue legitimately commits its archived cursor.
	# Freeze the cold-resume checkpoint after this explicit player action.
	if app._explore_event_active():
		await _tap(KEY_ESCAPE)
		if not await _wait(_ready_game): return false
		await get_tree().create_timer(0.4).timeout
		print("P06 entry departure closed scene=", app._explore_event_scene, " active=", app.model.get("active"), " version=", app.client.frame.state_version)
		if not await _wait(func() -> bool: return not app._explore_event_active()): return false
	result.checks["tutorial"] = guide_steps
	var authority := _authority()
	_write("checkpoint.json", {"slot": slot, "authority": authority, "phase": app.view.phase, "site": app.view.site, "pid": OS.get_process_id()})
	# Close through the same notification as the window X; no test-only game command.
	_write_report(true)
	app.notification(NOTIFICATION_WM_CLOSE_REQUEST)
	return true


func _open_slot(slot: String) -> bool:
	if not await _press("choose-slot", true) or not await _press("slot-" + slot, true) or not await _press("open-slot", true): return false
	return await _wait(_ready_game)


func _go_menu() -> bool:
	if app._explore_event_active():
		result.inputs.append({"key": "narrative-close", "input": "keyboard Escape"})
		await _tap(KEY_ESCAPE)
		if not await _wait(func() -> bool: return _ready_game() and not app._explore_event_active()): return false
	if not app.command_buttons.has("return-menu"):
		result.inputs.append({"key": "open-session-menu", "input": "keyboard Escape"})
		await _tap(KEY_ESCAPE)
		if not await _wait(func() -> bool: return app.command_buttons.has("return-menu")): return false
	# The session has two more footer controls than the main-menu settings page.
	if not await _press("settings", true): return false
	if not await _sample("session-settings") or not await _read_help(): return false
	await _tap(KEY_ESCAPE)
	if not await _press("return-menu", true): return false
	return await _wait(_menu)


func _resume() -> bool:
	var checkpoint: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(data.path_join("checkpoint.json")))
	var before := _hashes()
	if not await _settings(false) or not await _press("continue-run", true) or not await _wait(_ready_game): return false
	if not _check(OS.get_process_id() != int(checkpoint.pid) and app.case_name == checkpoint.slot \
		and _authority() == checkpoint.authority and app.view.phase == checkpoint.phase and app.view.site == checkpoint.site, "Cold resume changed saved state"): return false
	if not await _sample("continued-explore"): return false
	if not await _go_menu() or not await _open_slot(checkpoint.slot): return false
	if not _check(app.case_name == checkpoint.slot and _authority() == checkpoint.authority \
		and app.view.phase == checkpoint.phase and app.view.site == checkpoint.site \
		and before == _hashes(), "Selected-slot resume changed campaign or opened the wrong slot"): return false
	result.checks["cold_resume"] = {"authority": _authority(), "different_pid": true, "selected_slot_zero_writes": true}
	if not await _go_menu() or not await _new(): return false
	if not _check(app.case_name != checkpoint.slot and Catalog.list_slots(data).size() == 2, "New cycle overwrote its predecessor"): return false
	for key in before:
		if not _check(_hashes().get(key) == before[key], "New cycle modified " + key): return false
	result.checks["new_cycle"] = {"slot": app.case_name, "version": app.client.frame.state_version, "old_files": before, "old_files_unchanged": true}
	return true


func _ending() -> bool:
	var before := _hashes()
	if not await _settings(false) or not await _open_slot("ending"): return false
	if not _check(app.view.phase in ["FINISHED", "FIN_C"], "Ending fixture is not a completed campaign"): return false
	var authority := _authority()
	if not await _press("ending-archive", true): return false
	if not _check(app._ending_archive_open, "Ending archive did not open"): return false
	var visible_text := ""
	for node in app.actions.get_children():
		if node is Label and node.is_visible_in_tree(): visible_text += node.text + "\n"
	if not _check(visible_text.contains(app.view.finale.ending.title), "Ending title not displayed"): return false
	for report in app.view.finale.reports:
		if not _check(visible_text.contains("第 %d 拍" % int(report.tick)), "Ending report not displayed"): return false
	if not await _sample("ending-archive"): return false
	if not await _press("ending-archive", true) or not await _press("first-expedition", true): return false
	if not _check(app._archive_page.visible and app._archive_page.body.text == app.FIRST_EXPEDITION_REFERENCE, "Tutorial reference missing"): return false
	if not await _sample("tutorial-reference"): return false
	await _tap(KEY_ESCAPE)
	if not _check(not app._first_expedition_open and authority == _authority(), "Tutorial/archive read wrote ending"): return false
	if not await _go_menu(): return false
	if not _check(before == _hashes(), "Ending read or menu return changed file set"): return false
	if not await _new(): return false
	for key in before:
		if not _check(_hashes().get(key) == before[key], "New cycle altered ending " + key): return false
	result.checks["ending"] = {"authority": authority, "zero_writes": true, "new_slot": app.case_name, "new_version": app.client.frame.state_version}
	return true


func _write(name: String, value: Dictionary) -> void:
	var path := data.path_join(name)
	var file := FileAccess.open(path + ".tmp", FileAccess.WRITE)
	file.store_string(JSON.stringify(value, "  "))
	file.close()
	DirAccess.rename_absolute(path + ".tmp", path)


func _write_report(passed: bool) -> void:
	result["passed"] = passed and failure.is_empty()
	result["failure"] = failure
	result["phase"] = phase
	result["window_px"] = [get_window().size.x, get_window().size.y]
	result["pid"] = OS.get_process_id()
	result["video_adapter"] = RenderingServer.get_video_adapter_name()
	result["graphics_api"] = RenderingServer.get_video_adapter_api_version()
	result["background"] = "--entry-background" in OS.get_cmdline_user_args()
	result["hashes"] = _hashes()
	_write("player-entry-" + phase + ".json", result)
	print("P06 player-entry ", phase, " ", "PASS" if passed else failure)


func _run() -> void:
	if not await _wait(_menu):
		_write_report(false)
		get_tree().quit(1)
		return
	var passed := false
	match phase:
		"fresh": passed = await _fresh()
		"resume": passed = await _resume()
		"ending": passed = await _ending()
		_: _check(false, "Unknown entry phase")
	passed = passed and failure.is_empty()
	if phase == "fresh" and passed: return
	_write_report(passed)
	if passed and _ready_game(): app.notification(NOTIFICATION_WM_CLOSE_REQUEST)
	else: get_tree().quit(0 if passed else 1)
