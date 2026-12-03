extends RefCounted

const DialogChecks := preload("res://smoke_dialog_checks.gd")
const Capture := preload("res://smoke_p0_blockers.gd")


static func run(smoke) -> bool:
	if DisplayServer.get_name() == "headless":
		smoke.get_window().notify_mouse_entered()
	var app = smoke.app
	if smoke.mode == "vs-menu-contrast":
		return await _menu_contrast(smoke, "--vs-baseline" in OS.get_cmdline_user_args())
	if smoke.mode == "vs-battle-return-menu":
		return await _battle_return_menu(smoke)
	var authority := DialogChecks._authority(app)
	var baseline := "--vs-baseline" in OS.get_cmdline_user_args()
	var passed := false
	match smoke.mode:
		"vs-field-menu": passed = await _field_menu(smoke, baseline)
		"vs-town-copy": passed = await _town_copy(smoke, baseline)
		"vs-battle-labels": passed = await _battle_labels(smoke, baseline)
	if passed and not DialogChecks._unchanged(app, authority):
		return _fail(smoke, "Read-only UI changed campaign state or submitted a command")
	return passed


static func _field_menu(smoke, baseline: bool) -> bool:
	var app = smoke.app
	var battle: bool = app.view.get("phase") == "BATTLE"
	if not battle and not app._explore_full_bleed:
		return _fail(smoke, "Menu probe needs exploration/contact or battle")
	smoke.mouse = false
	var paused_version: int = app.save_version
	await Capture._tap(smoke, KEY_ESCAPE)
	await smoke.get_tree().process_frame
	var id := "field-settings" if battle else "settings"
	var available: bool = app.command_buttons.has(id) and app.command_buttons[id].is_visible_in_tree()
	smoke.side_checks["menu"] = {"battle": battle, "settings_entry": available,
		"capture": await Capture._capture(smoke, "quick-menu")}
	if baseline:
		return true
	if not available or not app._battle_timer.is_stopped():
		return _fail(smoke, "Esc menu lacks Settings or allowed the battle timer to run")
	if not await smoke._press(id) or not app.settings_open or not await smoke._wait_focus("volume"):
		return _fail(smoke, "Keyboard did not open settings at the volume row")
	var initial_volume: int = app.volume
	var initial_large: bool = app.settings["大字"]
	await Capture._tap(smoke, KEY_LEFT)
	if app.volume != maxi(0, initial_volume - 5):
		return _fail(smoke, "Keyboard volume adjustment failed")
	await Capture._tap(smoke, KEY_RIGHT)
	for _row in 4:
		await Capture._tap(smoke, KEY_DOWN)
	if not await smoke._wait_focus("大字"):
		return _fail(smoke, "Down navigation did not reach Large Text")
	await Capture._tap(smoke, KEY_ENTER)
	if app.settings["大字"] == initial_large:
		return _fail(smoke, "Enter did not toggle Large Text")
	await Capture._tap(smoke, KEY_ENTER)
	smoke.side_checks["settings_capture"] = await Capture._capture(smoke, "settings-keycaps")
	if not _keycaps_fit(app):
		return _fail(smoke, "The four settings keycaps are missing, overlapping or clipped")
	if not await smoke._press("settings-help"):
		return false
	var reader = app._settings_overlay._help_reader
	if reader == null or not reader.visible or reader._body.editable or reader.Sections.size() != 6:
		return _fail(smoke, "The six-chapter help reader is unavailable or editable")
	# Operate the real OptionButton with keyboard input; inspect each resulting body.
	for index in 6:
		if index > 0:
			await Capture._tap(smoke, KEY_SPACE)
			await Capture._tap(smoke, KEY_DOWN)
			await Capture._tap(smoke, KEY_ENTER)
		if reader._section.selected != index or reader._body.text != reader.Sections[index][1]:
			return _fail(smoke, "Keyboard help chapter selection failed at %d" % index)
	smoke.side_checks["help_capture"] = await Capture._capture(smoke, "help-reader")
	await Capture._tap(smoke, KEY_ESCAPE)
	if reader.visible or not app.settings_open or not await smoke._wait_focus("settings-help"):
		return _fail(smoke, "First Esc did not restore the Help button in settings")
	await Capture._tap(smoke, KEY_ESCAPE)
	if app.settings_open or not await smoke._wait_focus(id):
		return _fail(smoke, "Second Esc did not return to the original Settings menu item")
	if app.save_version != paused_version:
		return _fail(smoke, "Settings or help advanced combat")
	await Capture._tap(smoke, KEY_ESCAPE)
	if (battle and app._battle_menu_open) or (not battle and not app._explore_panel.is_empty()):
		return _fail(smoke, "Third Esc did not return to the field")
	if battle:
		# The player's running/paused choice survives the modal. Opening a menu
		# never changes it or submits a step. Check a running choice while modal.
		app._playback_running = true
		app._open_battle_menu()
		await smoke.get_tree().create_timer(0.8).timeout
		if not app._playback_running or not app._battle_timer.is_stopped() or app.save_version != paused_version:
			return _fail(smoke, "The quick menu did not suspend a running battle without changing its choice")
		app._playback_running = false
		app._close_battle_menu()
	smoke.side_checks["keyboard_layers"] = {"help_chapters": 6, "restored_menu_focus": id,
		"volume": app.volume, "large": app.settings["大字"], "version": paused_version}
	return true


static func _town_copy(smoke, baseline: bool) -> bool:
	var app = smoke.app
	if app.view.get("phase") != "TOWN":
		return _fail(smoke, "Town typography probe needs a town save")
	# Render the real commissioned tutorial shade before opening the roster.
	app._town_guide_enabled = true
	app._town_drawer_open = false
	app._render()
	smoke.side_checks["town_shade"] = await Capture._capture(smoke, "town-shade")
	app._town_guide_enabled = false
	app._render()
	app._activate_town_shortcut("muster")
	await smoke.get_tree().process_frame
	var party: Array = app.view.get("party", [])
	if party.is_empty():
		return _fail(smoke, "Town typography probe has no members")
	app._choose_member(party[0].instance_id)
	await smoke.get_tree().process_frame
	var text := _visible_text(app._town_prep_header)
	if not baseline and (text.contains("Lv") or text.contains("HP ") or not text.contains("1级")
			or not text.contains("出征 Cost") or not text.contains("战斗 Cost")):
		return _fail(smoke, "Inspection copy is inconsistent: " + text)
	var clipped: Array[String] = []
	_find_clipped_labels(app._town_prep_header, app._town_ui.drawer.get_global_rect(), clipped)
	if not baseline and not clipped.is_empty():
		return _fail(smoke, "Inspection text exceeds its panel: %s" % clipped)
	smoke.side_checks["inspection"] = {"text": text, "clipped": clipped,
		"capture": await Capture._capture(smoke, "town-inspection")}
	return true


static func _visible_text(node: Node) -> String:
	var text := ""
	if node is Control and not node.is_visible_in_tree():
		return text
	if node is Label or node is Button:
		text += node.text + "\n"
	for child in node.get_children():
		text += _visible_text(child)
	return text


static func _find_clipped_labels(node: Node, bounds: Rect2, clipped: Array[String]) -> void:
	if node is Control and not node.is_visible_in_tree():
		return
	if node is Label and not bounds.grow(1.0).encloses(node.get_global_rect()):
		clipped.append(node.text)
	for child in node.get_children():
		_find_clipped_labels(child, bounds, clipped)


static func _battle_labels(smoke, baseline: bool) -> bool:
	var app = smoke.app
	if app.view.get("phase") != "BATTLE":
		return _fail(smoke, "Battle label probe needs an active battle save")
	var board = app.board
	var snapshot: Dictionary = app.view.battle_view
	# The last real authority receipt carries the impacts. Re-display those
	# recorded numbers without submitting a step or editing any saved state.
	board.impacts = snapshot.get("impacts", {})
	var samples := []
	for frame in 120:
		board._overlay.queue_redraw()
		await RenderingServer.frame_post_draw
		if frame % 12 != 0:
			continue
		var obstacles: Array[Rect2] = []
		for marker: Dictionary in board._unit_markers.values():
			var extent: Rect2 = marker.get("label_extent", marker.label_box)
			if extent.has_area():
				obstacles.append(Rect2(marker.label.position + extent.position, extent.size))
		var annotations: Array = board._drawn_warning_keys.duplicate()
		if baseline:
			# Observe the accepted pre-fix weak-point geometry with the same data.
			for actor: Dictionary in board.slice.get("actors", []):
				var seam: Dictionary = actor.get("shell_seam", {})
				var gland: Dictionary = actor.get("salt_gland", {})
				if seam.is_empty() and gland.is_empty():
					continue
				var text := "壳缝 · 侧后物理" if seam.get("requires_side_or_rear", false) else "壳缝"
				if not gland.is_empty():
					text = "盐腺 · %s %s" % ["侧后魔防" if gland.requires_side_or_rear else "魔防", str(int(gland.magic_defense_modifier)).replace("-", "−")]
				var width: float = board.font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, board.impact_font_size).x + 16.0
				var point: Vector2 = board.coordinate_map[board.cell_index(actor.pos)]
				annotations.append({"box": Rect2(Vector2(clampf(point.x - width * 0.5, 7.0, board.size.x - width - 7.0), maxf(7.0, point.y - 58.0)), Vector2(width, board.impact_font_size + 9.0))})
		if not baseline:
			annotations.append_array(board._drawn_weak_points)
			annotations.append_array(board._drawn_impacts)
		var collisions := 0
		for index in annotations.size():
			var box: Rect2 = annotations[index].box
			for obstacle: Rect2 in obstacles:
				if box.intersects(obstacle):
					collisions += 1
			for other in range(index):
				if box.intersects(annotations[other].box):
					collisions += 1
		var sample := {"frame": frame, "unit_labels": obstacles.size(), "warnings": board._drawn_warning_keys.size(),
			"warning_areas": board._danger_areas.size(), "collisions": collisions,
			"weak_points": 0 if baseline else board._drawn_weak_points.size(),
			"impacts": 0 if baseline else board._drawn_impacts.size()}
		samples.append(sample)
		if not baseline and (collisions > 0 or board._drawn_warning_keys.size() != board._danger_areas.size() and board._danger_areas.size() > 1):
			return _fail(smoke, "Battle annotations collided or lost a warning: %s" % sample)
	smoke.side_checks["battle_labels"] = {"samples": samples, "tick": snapshot.tick,
		"impact_source": snapshot.get("impacts", {}), "pace": app._battle_pace,
		"capture": await Capture._capture(smoke, "battle-labels")}
	return true


static func _menu_contrast(smoke, baseline: bool) -> bool:
	var app = smoke.app
	var menu = app._menu_presentation
	if not app._main_menu or menu == null:
		return _fail(smoke, "Title contrast probe needs the default player menu")
	var ink: Color = menu._seal_text.get_theme_color("font_color")
	if not baseline and ink != Color("eee7d6"):
		return _fail(smoke, "The vermilion seal did not use the approved paper-white text")
	smoke.side_checks["seal"] = {"color": ink.to_html(), "capture": await Capture._capture(smoke, "title-seal")}
	app._show_settings()
	smoke.side_checks["keycaps"] = await Capture._capture(smoke, "title-settings")
	if not baseline and not _keycaps_fit(app):
		return _fail(smoke, "The title settings keycaps did not fit")
	await Capture._tap(smoke, KEY_ESCAPE)
	if app.settings_open or not app._main_menu or not await smoke._wait_focus("settings"):
		return _fail(smoke, "Esc from title settings lost the menu focus")
	if DirAccess.dir_exists_absolute(app.data_dir.path_join("runs")):
		return _fail(smoke, "Title browsing created a campaign")
	return true


static func _keycaps_fit(app) -> bool:
	var overlay = app._settings_overlay
	if overlay._drawn_hint_boxes.size() != 4:
		return false
	var bounds: Rect2 = app.get_viewport().get_visible_rect()
	for index in 4:
		var box: Rect2 = overlay._drawn_hint_boxes[index]
		if not bounds.encloses(overlay._hints.get_global_transform() * box):
			return false
		for other in range(index):
			if box.intersects(overlay._drawn_hint_boxes[other]):
				return false
	return true


static func _battle_return_menu(smoke) -> bool:
	var app = smoke.app
	if app.view.get("phase") != "BATTLE":
		return _fail(smoke, "Return-menu probe needs an active battle save")
	var files := _saved_files(app)
	await Capture._tap(smoke, KEY_ESCAPE)
	await Capture._tap(smoke, KEY_DOWN)
	await Capture._tap(smoke, KEY_DOWN)
	if not await smoke._wait_focus("field-return-menu"):
		return _fail(smoke, "Keyboard could not select Return to Main Menu")
	await Capture._tap(smoke, KEY_ENTER)
	if not await smoke._wait_until(func(): return app._main_menu, 5000):
		return _fail(smoke, "Return to Main Menu did not finish closing the session")
	if app._battle_menu_open or app._battle_menu.visible or not await smoke._wait_focus("continue-run"):
		return _fail(smoke, "The field menu still covers or steals focus from the main menu")
	if _saved_files(app) != files:
		return _fail(smoke, "Returning through the field menu wrote a campaign file")
	smoke.side_checks["return_to_main"] = {"zero_writes": true,
		"capture": await Capture._capture(smoke, "battle-return-main")}
	return true


static func _saved_files(app) -> Dictionary:
	var files := {}
	var path: String = app.data_dir.path_join("runs").path_join(app.case_name)
	for name: String in ["save.json", "save.json.bak", "ledger.json", "save.json.finale_retry.json"]:
		var file := path.path_join(name)
		files[name] = FileAccess.get_sha256(file) if FileAccess.file_exists(file) else ""
	return files


static func _fail(smoke, message: String) -> bool:
	smoke.failure = message
	return false
