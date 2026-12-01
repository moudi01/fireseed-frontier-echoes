extends RefCounted

const Story := preload("res://ado_story.gd")


static func run(smoke) -> bool:
	var path := ""
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--ado-path="):
			path = arg.trim_prefix("--ado-path=")
	var app: Control = smoke.app
	smoke.side_checks["viewport"] = [app.get_window().size.x, app.get_window().size.y]
	smoke.side_checks["large"] = app.settings["大字"]
	match path:
		"double-confirm", "double-skip":
			return await _double(smoke, path == "double-confirm")
		"eligible", "skip", "unqualified":
			return await _fight(smoke, path)
		"abort", "retreat", "defeat":
			if path == "abort" and not await smoke._command("return CONFIRM"):
				return false
			if path == "retreat" and not await smoke._command("flee CONFIRM"):
				return false
			if path == "defeat":
				for beat in 100:
					if app.view.phase != "BATTLE":
						break
					if not await smoke._command("step"):
						return false
			if not await smoke._wait_until(func(): return app.command_buttons.has("town") and not app._is_battle_finishing(), 10000):
				return _fail(smoke, "The return did not expose the town action")
			if app.view.hunt.defeated or app.view.hunt.awakened or app.view.hunt.report_ready \
					or not smoke._panel_has(Story.UI["HUD.RETURN_FAIL"]) or not smoke._panel_has(Story.STORY["ST201.RETURN_ABORT"][0]):
				return _fail(smoke, "An interrupted expedition did not show its unsuccessful return")
			smoke.side_checks["result"] = app.view.settlement.result
			await smoke._capture("aborted")
		"pet":
			if not smoke._panel_has(Story.FORTRESS_AMBIENCE):
				return _fail(smoke, "The fortress did not show the regional narration for the pet-only deployment")
			await smoke._capture("fortress-environment")
		"city-start", "city-resume":
			if not await _archive(smoke):
				return false
			await smoke._check_ado_remembrance(path == "city-resume")
			if not smoke.failure.is_empty():
				return false
		"city-completed":
			if not await _archive(smoke) or not app.view.hunt.awakened or app.command_buttons.has("remember MG01"):
				return _fail(smoke, "The reopened completed archive did not offer read-only history")
			var version: int = app.client.frame.state_version
			if not await smoke._press("remembrance-history") or not smoke._panel_has(Story.STORY["MG01.RECALL_REPLAY"][0]) \
					or not smoke._panel_has(Story.STORY["MG01.W2_35"][1]) or int(app.client.frame.state_version) != version:
				return _fail(smoke, "The completed transcript did not reopen without a write")
			await smoke._capture("reopened-transcript")
		"report":
			if not await _archive(smoke):
				return false
			var books: int = app.view.hunt.report_book.count
			var seals: int = app.view.chapter.seals
			if not await smoke._command("quest report MG01 CONFIRM"):
				return false
			if int(app.view.hunt.report_book.count) != books + 1 or int(app.view.chapter.seals) != seals + 1 or not app.view.hunt.reported:
				return _fail(smoke, "The first report did not award its seal and book exactly once")
			await smoke._capture("first-report")
		_:
			return _fail(smoke, "Unknown fortress validation path: " + path)
	return true


static func _archive(smoke) -> bool:
	var app: Control = smoke.app
	if app._town_drawer_open and app.town_tab == "chapter":
		return true
	if app._town_drawer_open:
		return await smoke._return_from_tasks("chapter")
	return await smoke._click_town_shortcut("commission")


static func _window(smoke, number: int, enabled: bool) -> bool:
	var app: Control = smoke.app
	var memory: Dictionary = app.view.get("battle_memory", {})
	if int(memory.get("number", 0)) != number or bool(memory.get("enabled", false)) != enabled:
		return _fail(smoke, "Wrong window or eligibility: " + str(memory))
	var button: Button = app.command_buttons.get("memory %s %s" % [memory.choice, memory.id])
	var skip: Button = app.command_buttons.get("memory skip " + str(memory.id))
	if button == null or skip == null or button.disabled == enabled or skip.disabled \
			or button.text != Story.UI["BTN.W1_SHOW" if number == 1 else "BTN.W2_CONFIRM"]:
		return _fail(smoke, "The short confirm and skip controls did not reflect eligibility")
	var card: Control = app.actions.get_node_or_null("AdoMemoryPause")
	if card == null or not card.is_visible_in_tree():
		return _fail(smoke, "The memory card was not visible")
	await smoke.get_tree().process_frame
	for child: Label in card.find_children("*", "Label", true, false):
		if child.get_line_count() != child.get_visible_line_count() or child.size.x > app._action_scroll.size.x + 1:
			return _fail(smoke, "Window text clipped: " + child.text)
	smoke.side_checks["window_" + str(number)] = {"enabled": enabled, "tick": app.view.battle_view.tick, "confirm": button.text}
	await smoke._capture("window-" + str(number))
	return true


static func _double(smoke, confirm: bool) -> bool:
	var app: Control = smoke.app
	if not await _window(smoke, 1, true):
		return false
	var before: Dictionary = app.view.battle_view.duplicate(true)
	if not await smoke._command("memory %s MG01-W1" % ("evidence" if confirm else "skip")) or not await _window(smoke, 2, confirm):
		return false
	var current: Dictionary = app.view.battle_view
	if current.tick != before.tick or current.actors != before.actors:
		return _fail(smoke, "An actor or the combat clock moved between queued windows")
	if not await smoke._command("memory %s MG01-W2" % ("retain" if confirm else "skip")):
		return false
	if not app.view.get("battle_memory", {}).is_empty() or app.view.battle_view.tick != before.tick:
		return _fail(smoke, "Resolving the second queued choice advanced the combat clock")
	return true


static func _fight(smoke, path: String) -> bool:
	var app: Control = smoke.app
	if app.view.phase == "EXPLORE":
		if not await smoke._command("fight"):
			return false
	var windows := 0
	var unavailable := false
	for beat in 200:
		if app.view.phase != "BATTLE":
			break
		var memory: Dictionary = app.view.get("battle_memory", {})
		if not memory.is_empty():
			windows += 1
			var enabled := path == "eligible" or windows == 1
			if path == "unqualified" or not await _window(smoke, windows, enabled):
				return _fail(smoke, "Unexpected combat memory order or eligibility")
			var choice := str(memory.choice) if path == "eligible" else "skip"
			if not await smoke._command("memory %s %s" % [choice, memory.id]):
				return false
		else:
			if smoke._panel_has(Story.UI["TIP.WINDOW_LOCKED"]):
				unavailable = true
			if not await smoke._command("step"):
				return false
	if not app.view.hunt.defeated or app.view.hunt.awakened != (path == "eligible") \
			or windows != (0 if path == "unqualified" else 2) or (path == "unqualified" and not unavailable):
		return _fail(smoke, "Victory, awakening, or ineligible-window feedback disagreed with the choices")
	smoke.side_checks["ordinary_windows"] = windows
	smoke.side_checks["saw_unavailable"] = unavailable
	return true


static func _fail(smoke, message: String) -> bool:
	if smoke.failure.is_empty():
		smoke.failure = message
	return false
