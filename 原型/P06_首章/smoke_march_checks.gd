extends RefCounted

const FIRST_DESTINATION := Vector2i(0, 5)
const TURN_BACK := Vector2i(0, 2)
const CONTACT_PATH := [Vector2i(0, 7), Vector2i(0, 12), Vector2i(0, 17), Vector2i(0, 18)]


static func run(smoke) -> bool:
	var app = smoke.app
	if DisplayServer.get_name() == "headless" or not smoke.mouse:
		return _fail(smoke, "March UI requires a Windows game window with --mouse")
	if app.view.get("phase") != "TOWN" or app.view.get("commissioned", true) or app.settings["低动态"]:
		return _fail(smoke, "March UI needs a fresh campaign with full movement animation")
	# The shared smoke runner normally suppresses expedition guides and narrative.
	app._explore_guide_enabled = true
	app._explore_auto_narrative_enabled = true
	if not await smoke._press("opening") or not await smoke._open_town_commission() \
			or not await smoke._commands(["quest commission CONFIRM", "tutorial recommend CONFIRM", "tutorial start"]):
		return false
	if not await smoke._dismiss_explore_narrative() \
			or not await smoke._wait_until(func(): return not app._explore_event_active(), 3000):
		return _fail(smoke, "The expedition departure dialogue did not close")
	if not await smoke._wait_ready():
		return false
	var ui = app._explore_ui
	if not app._explore_walk_mode or app.view.get("site") != "I" or ui == null \
			or not ui._guide_card.is_visible_in_tree() or ui._guide_step != "explore-move":
		return _fail(smoke, "The entrance did not present the movement guide")
	var skip := "--march-skip-before-battle" in OS.get_cmdline_user_args()
	if skip:
		var version: int = app.client.frame.state_version
		if not await _click_button(smoke, ui._guide_skip) or not app._explore_guide_skipped \
				or ui._guide_card.is_visible_in_tree() or app.client.frame.state_version != version:
			return _fail(smoke, "The expedition skip did not dismiss the movement guide locally")
	if not await _check_turn(smoke):
		return false
	if not _check_walk_guide(smoke, skip) or not await _check_drawer(smoke) or not _check_walk_guide(smoke, skip):
		return false
	for cell: Vector2i in CONTACT_PATH:
		var version: int = app.client.frame.state_version
		if not _click_cell(smoke, cell) or not await _wait_for_walk(smoke, version + 1, cell):
			return false
		if skip and ui._guide_card.is_visible_in_tree():
			return _fail(smoke, "The skipped expedition guide returned while marching")
	return await _check_battle_guide(smoke, skip)


static func _check_walk_guide(smoke, skip: bool) -> bool:
	var ui = smoke.app._explore_ui
	if skip and ui._guide_card.is_visible_in_tree():
		return _fail(smoke, "The skipped guide returned in the walking view")
	if not skip and (not ui._guide_card.is_visible_in_tree() or ui._guide_step != "explore-map"):
		return _fail(smoke, "The route map guide did not appear in the walking view")
	return true


static func _check_turn(smoke) -> bool:
	var app = smoke.app
	var initial_version: int = app.client.frame.state_version
	var stage = app.board.stage
	if not _click_cell(smoke, FIRST_DESTINATION):
		return false
	if not await smoke._wait_until(func(): return app.client.frame.state_version == initial_version + 1 \
			and not app.client.busy and stage.explore_walking() and stage._explore_travel > 0.0, 3000):
		return _fail(smoke, "The first ground click did not start a committed march")
	if _position(app) != FIRST_DESTINATION or not _click_cell(smoke, TURN_BACK):
		return _fail(smoke, "The march did not accept a different ground target mid-stride")
	if not stage.explore_walking() or app.client.busy or app.client.frame.state_version != initial_version + 1 \
			or app._explore_queue != "<walk>" or app._explore_queued_cell != TURN_BACK:
		return _fail(smoke, "The second ground click was not queued during the first march")
	_record_walk(smoke, initial_version + 1, FIRST_DESTINATION)
	if not await _wait_for_walk(smoke, initial_version + 2, TURN_BACK):
		return false
	var path: Array = app.model.map.last_walk
	if path.size() < 2 or app.board.cell_index(path.front()) != FIRST_DESTINATION \
			or app.board.cell_index(path.back()) != TURN_BACK \
			or not stage.explore_ground_foot().is_equal_approx(app.board._grid(TURN_BACK.x, TURN_BACK.y)):
		return _fail(smoke, "The reroute did not move the visible commander back from the first destination")
	smoke.side_checks["march_reroute"] = {"first_cell": [FIRST_DESTINATION.x, FIRST_DESTINATION.y],
		"second_cell": [TURN_BACK.x, TURN_BACK.y], "second_path": path, "version": initial_version + 2}
	return true


static func _check_drawer(smoke) -> bool:
	var app = smoke.app
	var ui = app._explore_ui
	var window: Window = app.get_window()
	var version: int = app.client.frame.state_version
	if not await smoke._press("explore-team") \
			or not await smoke._wait_until(func(): return _drawer_fits(app), 2500):
		return _fail(smoke, "The team drawer did not open within the expedition viewport")
	var original_size := window.size
	var original_transform := window.get_final_transform()
	var original_view: Vector2 = ui.size
	var original_panel: Rect2 = ui._panel.get_global_rect()
	var resized := Vector2i(1024, 720) if original_size != Vector2i(1024, 720) else Vector2i(1280, 800)
	window.size = resized
	var laid_out: bool = await smoke._wait_until(func(): return window.size == resized and _drawer_fits(app) \
			and ui._panel.get_global_rect() != original_panel, 3500)
	var resized_panel: Rect2 = ui._panel.get_global_rect()
	var closed := false
	if laid_out:
		closed = await smoke._press("explore-close") and await smoke._wait_until(func():
			return app._explore_panel.is_empty() and not ui._panel.is_visible_in_tree(), 2500)
	window.size = original_size
	if not await smoke._wait_until(func(): return window.size == original_size and ui.size == original_view \
			and window.get_final_transform() == original_transform, 3000):
		return _fail(smoke, "The game window did not restore its starting size")
	if not laid_out or not closed or app.client.frame.state_version != version or _position(app) != TURN_BACK:
		return _fail(smoke, "Resize did not preserve the drawer, its clickable close control and the march position")
	smoke.side_checks["march_drawer_resize"] = {"window_before": [original_size.x, original_size.y],
		"window_after": [resized.x, resized.y], "drawer_height_before": original_panel.size.y,
		"drawer_height_after": resized_panel.size.y, "unchanged_version": version}
	return true


static func _drawer_fits(app) -> bool:
	var ui = app._explore_ui
	var panel: Rect2 = ui._panel.get_global_rect()
	var viewport: Rect2 = ui.get_global_rect()
	var close_rect: Rect2 = ui._close.get_global_rect()
	var drawer: Rect2 = ui.drawer.get_global_rect()
	return app._explore_panel == "team" and ui._panel_title.text == "随行小队" \
		and ui.drawer.is_visible_in_tree() and ui._close.is_visible_in_tree() \
		and is_equal_approx(ui._drawer_progress, 1.0) and drawer.has_area() and close_rect.has_area() \
		and absf(panel.end.x - viewport.end.x) <= 1.0 and viewport.grow(1.0).encloses(panel) \
		and panel.encloses(drawer) and panel.encloses(close_rect) \
		and app._side_panel.get_parent() == ui.drawer and app.actions.is_visible_in_tree()


static func _check_battle_guide(smoke, skip: bool) -> bool:
	var app = smoke.app
	var spotlight = app._explore_spotlight
	if app.view.get("site") != "A" or not app._contact_shell():
		return _fail(smoke, "Marching along the forest road did not reach its first real contact")
	if skip:
		if not app._explore_guide_skipped or spotlight._step != "" or spotlight._root.is_visible_in_tree():
			return _fail(smoke, "The deployment spotlight returned after the player skipped the expedition guide")
	elif spotlight._step != "contact-deploy-4a" or not await _click_button(smoke, spotlight.next_button) \
			or spotlight._step != "contact-deploy-4b":
		return _fail(smoke, "The first contact did not advance its deployment spotlight")
	if not skip and not await smoke._wait_until(func():
		var fight: Button = app.command_buttons.get("fight")
		return is_instance_valid(fight) and spotlight._visible_target_rect().has_area() \
			and spotlight._gate.opening.has_point(spotlight._visible_target_rect().get_center()), 2500):
		return _fail(smoke, "The deployment spotlight never opened its click target over the Fight button")
	if not await smoke._command("fight"):
		return false
	var battle: Variant = app.view.get("battle_view")
	if app.view.get("phase") != "BATTLE" or not battle is Dictionary or battle.get("encounter") != "INTRO-EN01" \
			or int(battle.get("tick", -1)) != 0 or not app._battle_controls.is_visible_in_tree() \
			or app.model.get("active") != null:
		return _fail(smoke, "The guide check did not reach the live forest-road battle at tick zero")
	var visible_on_entry := _battle_card_visible(app)
	var version: int = app.client.frame.state_version
	if skip:
		if visible_on_entry or not app._explore_guide_skipped:
			return _fail(smoke, "Skipping the expedition guide left a battle guide card visible")
	elif not visible_on_entry or app._explore_guide_active_step != "battle-controls" \
			or not app._battle_guide_speaker.text.contains("战斗操控") \
			or not app._battle_guide_body.text.contains("空格") \
			or not await _click_button(smoke, app._battle_guide_ack) or not app._explore_guide_battle_done:
		return _fail(smoke, "The battle guide was absent or did not accept its acknowledgement")
	if _battle_card_visible(app) or app.client.frame.state_version != version:
		return _fail(smoke, "Dismissing the battle guide did not stay local to the UI")
	if not await smoke._command("step"):
		return false
	if _battle_card_visible(app) or int(app.view.get("battle_view", {}).get("tick", -1)) != 1:
		return _fail(smoke, "Advancing one battle beat restored a dismissed guide or failed to play")
	smoke.side_checks["march_battle_guide"] = {"encounter": battle.encounter, "skipped_in_explore": skip,
		"visible_at_start": visible_on_entry, "visible_after_step": false, "tick": 1}
	return true


static func _battle_card_visible(app) -> bool:
	return is_instance_valid(app._battle_guide_card) and app._battle_guide_card.is_visible_in_tree()


static func _click_cell(smoke, cell: Vector2i) -> bool:
	var board = smoke.app.board
	var point: Vector2 = smoke._board_pixel(board._explore_point(cell))
	smoke._mouse_motion(point, Vector2.ZERO, false)
	Input.flush_buffered_events()
	if board.get_viewport().gui_get_hovered_control() != board or board._explore_trail.size() < 2 \
			or board._explore_trail.back() != cell:
		return _fail(smoke, "The forest-road ground cell %s did not expose its walk preview" % cell)
	smoke._mouse(point, true)
	smoke._mouse(point, false)
	Input.flush_buffered_events()
	return true


static func _click_button(smoke, button: Button) -> bool:
	await smoke.get_tree().process_frame
	if not is_instance_valid(button) or not button.is_visible_in_tree() or button.disabled:
		return _fail(smoke, "The requested guide button is not available")
	var point: Vector2 = smoke._button_point(button)
	smoke._mouse_motion(point, Vector2.ZERO, false)
	Input.flush_buffered_events()
	if button.get_viewport().gui_get_hovered_control() != button:
		return _fail(smoke, "Mouse missed guide button: " + button.text)
	smoke._mouse(point, true)
	smoke._mouse(point, false)
	Input.flush_buffered_events()
	await smoke.get_tree().process_frame
	return true


static func _wait_for_walk(smoke, version: int, cell: Vector2i) -> bool:
	var app = smoke.app
	if not await smoke._wait_until(func(): return app.client.frame.state_version >= version, 4500):
		return _fail(smoke, "No committed march to %s" % cell)
	if not await smoke._wait_ready():
		return false
	if app.client.frame.state_version != version or _position(app) != cell:
		return _fail(smoke, "Expected exactly one march to %s at version %d, reached %s at version %d" % [
			cell, version, _position(app), app.client.frame.state_version])
	_record_walk(smoke, version, cell)
	return true


static func _record_walk(smoke, version: int, cell: Vector2i) -> void:
	var app = smoke.app
	smoke.steps.append({"command": "walkto %d %d" % [cell.x, cell.y], "version": version,
		"digest": app.client.frame.state_digest, "phase": app.view.get("phase"), "site": app.view.get("site")})


static func _position(app) -> Vector2i:
	var map: Variant = app.model.get("map")
	var position: Variant = map.get("position") if map is Dictionary else null
	return app.board.cell_index(position) if position is Array and position.size() == 2 else app.board.NO_CELL


static func _fail(smoke, reason: String) -> bool:
	if smoke.failure.is_empty():
		smoke.failure = reason
	return false
