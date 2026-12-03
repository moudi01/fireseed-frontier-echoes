extends RefCounted


static func run(smoke) -> bool:
	if smoke.mode == "p0-finale-copy":
		return await _finale_copy(smoke)
	if smoke.mode == "p0-departure-copy":
		return await _departure_copy(smoke)
	return await _town_tabs(smoke, "--p0-baseline" in OS.get_cmdline_user_args())


static func _town_tabs(smoke, baseline: bool) -> bool:
	var app = smoke.app
	if app.view.get("phase") != "TOWN" or not app.view.get("commissioned", false) or app._town_guide_applies():
		return _fail(smoke, "Town tab checks need an unlocked town roster")
	var window: Window = smoke.get_window()
	if DisplayServer.get_name() == "headless":
		window.notify_mouse_entered()
	var starting_size := window.size
	var starting_large: bool = app.settings["大字"]
	var frame: Dictionary = app.client.frame.duplicate(true)
	var receipts: int = app.client.views_in_receipts
	var matrix := []
	smoke.mouse = true
	if baseline:
		app._activate_town_shortcut("muster")
	elif not app._town_drawer_open:
		if not await smoke._click_town_shortcut("muster"):
			return false
	elif app.town_tab != "roster" and not await smoke._press("town-roster"):
		return false
	var drawer: Control = app._town_ui.drawer
	if not await smoke._wait_until(func(): return app.town_tab == "roster" and drawer.is_visible_in_tree(), 2000):
		return _fail(smoke, "The muster shortcut did not open the roster drawer")
	var tween: Tween = app._town_ui._drawer_tween
	if is_instance_valid(tween) and tween.is_running():
		await tween.finished

	for resolution: Vector2i in [Vector2i(1280, 800), Vector2i(1600, 900)]:
		window.size = resolution
		for large: bool in [false, true]:
			app.settings["大字"] = large
			app._render()
			await smoke.get_tree().process_frame
			await smoke.get_tree().process_frame
			if window.size != resolution:
				return _fail(smoke, "Window did not adopt %s (actual %s)" % [resolution, window.size])
			var layout := _tab_layout(app, resolution, large)
			layout["screenshot"] = await _capture(smoke, "town-%dx%d-%s" % [resolution.x, resolution.y, "large" if large else "regular"])
			matrix.append(layout)
			if layout.tabs.size() < 7:
				return _fail(smoke, "Expected at least seven roster tabs: %s" % layout)
			if baseline:
				continue
			if not layout.clipped.is_empty() or not layout.wrong_font.is_empty() or layout.rows < 2:
				return _fail(smoke, "Roster tabs did not fit at the selected size: %s" % layout)
			if not await _activate_tabs(smoke, layout.tabs):
				return false

	if baseline and not matrix.any(func(layout: Dictionary): return not layout.clipped.is_empty()):
		return _fail(smoke, "The baseline did not reproduce any clipped roster tabs: %s" % matrix)
	if not baseline:
		await _tap(smoke, KEY_ESCAPE)
		if not await smoke._wait_until(func(): return not drawer.is_visible_in_tree(), 2000):
			return _fail(smoke, "Escape did not close the roster drawer")
		if not await smoke._click_town_shortcut("muster"):
			return false
		if not app._town_drawer_open or app.town_tab != "roster":
			return _fail(smoke, "The muster shortcut did not reopen the roster drawer")
	app.settings["大字"] = starting_large
	window.size = starting_size
	app._render()
	if app.client.frame != frame or app.client.views_in_receipts != receipts:
		return _fail(smoke, "Browsing the town tabs changed authority state or sent a command")
	smoke.side_checks["p0_town_tabs"] = {"baseline": baseline, "matrix": matrix, "version": frame.state_version}
	return true


static func _tab_layout(app, resolution: Vector2i, large: bool) -> Dictionary:
	var drawer: Control = app._town_ui.drawer
	var close: Button = app._town_ui._close_popup
	var tabs: Array[String] = []
	var clipped: Array[String] = []
	var wrong_font: Array[String] = []
	var rows := {}
	for id: String in app._town_buttons:
		var button: Button = app._town_buttons[id]
		if not button.is_visible_in_tree():
			continue
		tabs.append(id)
		var bounds := button.get_global_rect()
		rows[roundi(bounds.position.y)] = true
		var visible_bounds := drawer.get_global_rect()
		var parent := button.get_parent_control()
		while parent != null and parent != drawer:
			if parent.clip_contents:
				visible_bounds = visible_bounds.intersection(parent.get_global_rect())
			parent = parent.get_parent_control()
		if not visible_bounds.encloses(bounds) or close.get_global_rect().intersects(bounds):
			clipped.append(id)
		if button.get_theme_font_size("font_size") != (21 if large else 17):
			wrong_font.append(id)
	return {"resolution": [resolution.x, resolution.y], "large": large, "rows": rows.size(),
		"tabs": tabs, "clipped": clipped, "wrong_font": wrong_font}


static func _activate_tabs(smoke, tabs: Array[String]) -> bool:
	var app = smoke.app
	for id: String in tabs:
		if id == "roster":
			continue
		if not await smoke._press("town-" + id):
			return false
		if app.town_tab != id:
			return _fail(smoke, "Click did not activate town tab: " + id)
		if not await smoke._press("town-roster"):
			return false
		if app.town_tab != "roster":
			return _fail(smoke, "Click did not return from town tab: " + id)
		await smoke.get_tree().process_frame

	var first: Button = app._town_buttons[tabs[0]]
	var first_row := first.get_global_rect().position.y
	first.grab_focus()
	for _step in tabs.size():
		await _tap(smoke, KEY_TAB)
		var focus: Control = app.get_viewport().gui_get_focus_owner()
		var id: Variant = app._town_buttons.find_key(focus)
		if id == null or focus.get_global_rect().position.y <= first_row:
			continue
		await _tap(smoke, KEY_ENTER)
		if app.town_tab != id:
			return _fail(smoke, "Enter did not activate the focused second-row tab: " + str(id))
		return await smoke._press("town-roster")
	return _fail(smoke, "Tab did not move keyboard focus onto the next roster row")


static func _finale_copy(smoke) -> bool:
	var app = smoke.app
	if "--p0-large" in OS.get_cmdline_user_args() and not app.settings["大字"]:
		return _fail(smoke, "Large type preference was not loaded")
	var finale: Dictionary = app.view.get("finale", {})
	var stage: String = finale.get("stage", "")
	var route: String = finale.get("route", "")
	if app.view.get("phase") != "BATTLE" or stage not in ["DEMON", "ADMIN"] or route not in ["A", "B"]:
		return _fail(smoke, "Finale copy checks need a live route A or B finale checkpoint")
	var caption: String = finale.get("battle_caption", "")
	var hud: Label = app._battle_rescue
	var shot := await _capture(smoke, "finale-" + route + "-" + stage.to_lower())
	if "--p0-baseline" in OS.get_cmdline_user_args():
		smoke.side_checks["p0_finale_copy"] = {"stage": stage, "route": route, "baseline": true,
			"caption": hud.text, "subtitle": app.subtitles.text, "screenshot": shot}
		return true
	if caption.is_empty() or not hud.is_visible_in_tree() or hud.text != caption:
		return _fail(smoke, "The live finale HUD did not render its projected caption: %s" % caption)
	var visible_copy := hud.text
	for label: Label in [app.notice, app.subtitles]:
		if label.is_visible_in_tree():
			visible_copy += "\n" + label.text
	for token: String in ["HERO-H", "即C", "未启动拍"]:
		if visible_copy.contains(token):
			return _fail(smoke, "The finale HUD exposes its raw receipt: %s (%s)" % [token, visible_copy])

	var countdown: Variant = finale.get("countdown")
	var executor := ""
	if stage == "DEMON":
		if not caption.contains("击败初生魔王") or caption.contains("格式化") or caption.contains("执行者"):
			return _fail(smoke, "The first finale fight did not show its own objective: " + caption)
	else:
		var status := "格式化未启动" if countdown == null else "格式化倒计时 · %d 拍" % int(countdown)
		if not caption.contains("击败管理员") or not caption.contains(status):
			return _fail(smoke, "Administrator HUD did not show the authoritative countdown: " + caption)
		if route == "A" and (caption.contains("接入") or caption.contains("执行者")):
			return _fail(smoke, "Route A showed the Route B interface objective: " + caption)
		if route == "B":
			var required := int(finale.get("interface_required", 0))
			var progress := int(finale.get("interface_progress", -1))
			executor = caption.get_slice("\n执行者：", 1).strip_edges()
			var party: Array = app.view.get("party", [])
			var actors: Array = app.view.get("battle_view", {}).get("actors", [])
			var names: Array = party + actors.filter(func(actor: Dictionary): return actor.get("side") == "player")
			if required <= 0 or progress < 0 or not caption.contains("接入 %d/%d" % [progress, required]) \
					or executor.is_empty() or not names.any(func(member: Dictionary):
						return executor in [member.get("name", ""), member.get("display_name", "")]):
				return _fail(smoke, "Route B did not show progress and a real party member as executor: " + caption)
	smoke.side_checks["p0_finale_copy"] = {"stage": stage, "route": route, "countdown": countdown,
		"executor": executor, "caption": hud.text, "version": app.client.frame.state_version,
		"large": app.settings["大字"], "screenshot": shot}
	return true


static func _departure_copy(smoke) -> bool:
	var app = smoke.app
	if "--p0-large" in OS.get_cmdline_user_args() and not app.settings["大字"]:
		return _fail(smoke, "Large type preference was not loaded")
	var version: int = app.client.frame.state_version
	if not await smoke._ado_tab("expedition") or not await smoke._press("depart CONFIRM", false):
		return false
	var label: Label = app._confirmation_text
	var text: String = label.text
	if text.contains("R01") or not text.contains("仓库补给。") or not text.contains("\n消耗 "):
		return _fail(smoke, "Departure confirmation exposes a route code or ambiguous supply line: " + text)
	var shot := await _capture(smoke, "departure")
	if not await smoke._press("cancel") or app.client.frame.state_version != version:
		return _fail(smoke, "Cancelling departure changed campaign state")
	smoke.side_checks["p0_departure_copy"] = {"text": text, "screenshot": shot, "version": version,
		"large": app.settings["大字"], "font_size": label.get_theme_font_size("font_size"), "bounds": str(label.get_global_rect())}
	return true


static func _capture(smoke, mark: String) -> String:
	if DisplayServer.get_name() == "headless":
		return ""
	for _frame in 35:
		await smoke.get_tree().process_frame
	await RenderingServer.frame_post_draw
	var path: String = smoke.app.data_dir.path_join(mark + ".png")
	var result: int = smoke.app.get_viewport().get_texture().get_image().save_png(path)
	if result != OK:
		smoke.failure = "Could not save GPU viewport evidence: " + path
	return path


static func _tap(smoke, key: int) -> void:
	smoke._key(key, true)
	smoke._key(key, false)
	await smoke.get_tree().process_frame


static func _fail(smoke, message: String) -> bool:
	smoke.failure = message
	return false
