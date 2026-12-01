extends RefCounted


static func run(smoke) -> bool:
	if DisplayServer.get_name() == "headless":
		smoke.failure = "town-drawers requires a game window for mouse hover and 3D landmark glow checks. Run without --headless."
		return false
	var app = smoke.app
	if not app._town_guide_enabled or not app._town_guide_applies():
		smoke.failure = "Town drawers need the first visit of a fresh campaign with its guide enabled"
		return false
	# Follow the locked first visit until free navigation becomes available on return.
	await smoke._check_town_onboarding()
	if not smoke.failure.is_empty() or not await smoke._commands(["return CONFIRM", "town"]):
		return false
	if app.view.get("phase") != "TOWN" or app._town_guide_applies() or not app._town_guide_enabled:
		smoke.failure = "Returning from the first trip did not release the guided input lock"
		return false
	if app._town_drawer_open:
		smoke._key(KEY_ESCAPE, true)
		smoke._key(KEY_ESCAPE, false)
	if not await smoke._wait_until(func(): return not app._town_ui.drawer.is_visible_in_tree(), 2000):
		smoke.failure = "Could not close the return drawer to inspect the plaza"
		return false
	var board = app.board
	var buildings := ["muster", "store", "commission"]
	if not await smoke._wait_until(func(): return board.stage.scenery.has_all(buildings), 5000):
		smoke.failure = "The returned plaza did not instantiate all three building models"
		return false
	var guide: String = app._town_guide_target()
	if guide.is_empty() or not _glow_on(board, guide, "guide_bounds"):
		smoke.failure = "The plaza guide glow missed its suggested building: " + guide
		return false
	var frame: Dictionary = app.client.frame.duplicate(true)
	# Mouse preview must give the glow back to the current keyboard selection.
	var focused: Variant = board._town_buttons.find_key(app.get_viewport().gui_get_focus_owner())
	if focused == null or focused == "muster":
		smoke.failure = "Expected a separate keyboard-selected landmark before previewing muster"
		return false
	smoke._mouse_motion(smoke._button_point(board._town_buttons.muster), Vector2.ZERO, false)
	Input.flush_buffered_events()
	await smoke.get_tree().process_frame
	if not _glow_on(board, "muster", "hover_bounds") or not _glow_on(board, guide, "guide_bounds"):
		smoke.failure = "Hovering muster did not preserve the independent plaza guide and preview"
		return false
	smoke._mouse_motion(Vector2(4, 4), Vector2.ZERO, false)
	Input.flush_buffered_events()
	await smoke.get_tree().process_frame
	if not board._town_buttons[focused].has_focus() or not _glow_on(board, focused, "hover_bounds"):
		smoke.failure = "Leaving a hovered building did not restore the keyboard landmark"
		return false
	var keyboard_landmarks := []
	for step in 48:
		smoke._key(KEY_TAB, true)
		smoke._key(KEY_TAB, false)
		await smoke.get_tree().process_frame
		var key: Variant = board._town_buttons.find_key(app.get_viewport().gui_get_focus_owner())
		if key == null:
			continue
		if not _glow_on(board, key, "hover_bounds"):
			smoke.failure = "Keyboard focus and landmark glow disagreed for " + str(key)
			return false
		if key not in keyboard_landmarks:
			keyboard_landmarks.append(key)
		if keyboard_landmarks.size() >= 2 and key == focused:
			break
	if keyboard_landmarks.size() < 2 or not board._town_buttons[focused].has_focus() or app.client.frame != frame:
		smoke.failure = "Keyboard traversal did not return to its initial landmark without changing the campaign"
		return false
	var tabs := ["roster", "supplies", "commission"]
	var controls := ["tutorial start", "buy_supply 1", "commission-muster"]
	var hover_before_selection := {}
	for i in buildings.size():
		var id: String = buildings[i]
		var button: Button = board._town_buttons[id]
		var point: Vector2 = smoke._button_point(button)
		smoke._mouse_motion(point, Vector2.ZERO, false)
		Input.flush_buffered_events()
		await smoke.get_tree().process_frame
		var focus = app.get_viewport().gui_get_focus_owner()
		var focused_building: Variant = board._town_buttons.find_key(focus)
		var glow_target := ""
		for building: String in board._town_buttons:
			if _glow_on(board, building, "hover_bounds"):
				glow_target = building
				break
		hover_before_selection[id] = {"focused_building": focused_building, "glow_target": glow_target}
		if not button.is_hovered():
			smoke.failure = "The plaza button did not receive mouse hover: " + id
			return false
		# A mouse press transfers selection from the keyboard-focused building.
		smoke._mouse(point, true)
		if not await smoke._wait_until(func(): return button.is_hovered() and _glow_on(board, id, "hover_bounds"), 1500):
			smoke.failure = "Wrong plaza hover for %s (hover=%s, focus=%s, bounds=%s)" % [id,
				button.is_hovered(), app.get_viewport().gui_get_focus_owner(),
				board._town_glow.material.get_shader_parameter("hover_bounds")]
			return false
		smoke._mouse(point, false)
		await smoke.get_tree().process_frame
		var action: Button = app.command_buttons.get(controls[i])
		if not app._town_drawer_open or not app._town_ui.drawer_open or app.town_tab != tabs[i] \
				or not is_instance_valid(action) or not action.is_visible_in_tree() \
				or not app._town_ui.drawer.is_ancestor_of(action):
			smoke.failure = "Building did not switch to its populated drawer: %s (tab %s)" % [id, app.town_tab]
			return false
		if board._town_glow.material.get_shader_parameter("guide_bounds") != Vector4.ZERO:
			smoke.failure = "Stale plaza guide remained behind the drawer: " + id
			return false
		if app.client.frame != frame:
			smoke.failure = "Browsing the building drawers changed the campaign: " + id
			return false
	smoke.side_checks["town_drawers"] = {"first_visit_guided": true, "guide_building": guide,
		"selected_buildings": buildings, "hover_before_selection": hover_before_selection,
		"drawer_tabs": tabs, "version": frame.state_version, "restored_keyboard_glow": focused, "keyboard_landmarks": keyboard_landmarks}
	# Finish checking the other buildings even if one retained the old keyboard highlight.
	for id in buildings:
		var observed: Dictionary = hover_before_selection[id]
		if observed.glow_target != id:
			smoke.failure = "Hovering %s highlighted '%s' (keyboard focus: %s)" % [
				id, observed.glow_target, observed.focused_building]
			return false
	return true


# Compare the actual shader mask with the camera projection of each rendered building.
static func _glow_on(board, id: String, parameter: String) -> bool:
	var glow: TextureRect = board._town_glow
	var stage = board.stage
	if not is_instance_valid(glow) or not glow.is_visible_in_tree() or not stage.scenery.has(id) \
			or glow.material.get_shader_parameter("scenery_texture") != stage.viewport_3d.get_texture():
		return false
	var bounds: Vector4 = glow.material.get_shader_parameter(parameter)
	var half_size := Vector2(bounds.z, bounds.w)
	var mask := Rect2(Vector2(bounds.x, bounds.y) - half_size, 2.0 * half_size)
	for key in stage.scenery:
		var landmark: Node3D = stage.scenery[key]
		var foot: Vector2 = stage.camera.unproject_position(landmark.global_position) / Vector2(stage.viewport_3d.size)
		if mask.has_point(foot) != (key == id):
			return false
	return stage.scenery[id].is_visible_in_tree()
