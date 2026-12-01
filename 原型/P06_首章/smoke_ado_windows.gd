extends RefCounted

const Copy := preload("res://memory_copy.gd")
const Sev := preload("res://sev_story.gd")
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
		"battle-resume":
			if not await _window(smoke, 2, true) or not app.subtitles.text.is_empty() or app.command_buttons.has("memory evidence MG01-W1"):
				return _fail(smoke, "A reopened committed first choice showed the wrong line or window")
		"double-confirm", "double-skip":
			return await _double(smoke, path == "double-confirm")
		"depart":
			if not await _archive(smoke) or not await smoke._command("quest archive CONFIRM") or not await smoke._press("town-expedition"):
				return false
			if not await smoke._command("challenge MG01") or not await smoke._press("depart CONFIRM", false) \
					or not smoke._panel_has(Story.UI["DLG.HUNT_DEPART"] % int(app.view.departure_cost)):
				return _fail(smoke, "The confirmed route was missing its supply quote")
			var supply: int = app.view.supply
			var cost: int = app.view.departure_cost
			app._explore_auto_narrative_enabled = true
			if not await smoke._press("confirm"):
				return false
			if app.view.region != "RG07" or int(app.view.supply) != supply - cost or not await _field_story(smoke, "ST201.HUNT_DEPART"):
				return _fail(smoke, "The departure did not land in the marsh with its one-time arrival text")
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
		"roll-call", "roll-call-fallback":
			var expected := "无历史，改锁中轴" if path == "roll-call-fallback" else "沿历史正轴锁格"
			if expected not in app.warning.text or "至多4格、2人" not in app.warning.text:
				return _fail(smoke, "The published target axis disagreed with the pending cast")
			smoke.side_checks["roll_call"] = app.warning.text
			await smoke._capture("declared-axis")
		"pet":
			if not smoke._panel_has(Story.FORTRESS_AMBIENCE):
				return _fail(smoke, "The fortress did not show the regional narration for the pet-only deployment")
			await smoke._capture("fortress-environment")
		"city-pause":
			if not await _archive(smoke) or app.view.town_memory.get("id") != "MG01-W2":
				return _fail(smoke, "The city pause check requires a committed first window")
			var seals: int = app.view.chapter.seals
			var books: int = app.view.hunt.report_book.count
			if not await smoke._command("remember close") or not app.view.town_memory.is_empty() \
					or not await smoke._command("remember MG01") or app.view.town_memory.get("id") != "MG01-W2" \
					or int(app.view.chapter.seals) != seals or int(app.view.hunt.report_book.count) != books:
				return _fail(smoke, "Leaving the second window did not reopen at the committed checkpoint")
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
			var version: int = app.client.frame.state_version
			if smoke._panel_has(app.ADO_REPORT_COPY["UI.S201.TIP.REPORT_REPLAY"]) or not smoke._panel_has(Story.STORY["ST201.REPORT_FIRST_UNAWAKEN"][0]):
				return _fail(smoke, "Read-only replay appeared on first delivery")
			await smoke._capture("first-report")
			if not await smoke._return_from_tasks("chapter") or not smoke._panel_has(app.ADO_REPORT_COPY["UI.S201.TIP.REPORT_REPLAY"]) \
					or smoke._panel_has(Story.STORY["ST201.REPORT_FIRST_UNAWAKEN"][0]) or app.client.frame.state_version != version \
					or int(app.view.hunt.report_book.count) != books + 1 or int(app.view.chapter.seals) != seals + 1:
				return _fail(smoke, "Reopening the archive reoffered the first delivery or changed its reward")
			await smoke._capture("report-review")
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


static func _window(smoke, number: int, enabled: bool, id := "MG01") -> bool:
	var app: Control = smoke.app
	var memory: Dictionary = app.view.get("battle_memory", {})
	if int(memory.get("number", 0)) != number or bool(memory.get("enabled", false)) != enabled:
		return _fail(smoke, "Wrong window or eligibility: " + str(memory))
	var button: Button = app.command_buttons.get("memory %s %s" % [memory.choice, memory.id])
	var skip: Button = app.command_buttons.get("memory skip " + str(memory.id))
	if button == null or skip == null or button.disabled == enabled or skip.disabled \
			or button.text != Copy.ui(id, "BTN.W1_SHOW" if number == 1 else "BTN.W2_CONFIRM"):
		return _fail(smoke, "The short confirm and skip controls did not reflect eligibility")
	var card: Control = app.actions.get_node_or_null("SevMemoryPause" if id == "MG02" else "AdoMemoryPause")
	if card == null or not card.is_visible_in_tree():
		return _fail(smoke, "The memory card was not visible")
	await smoke.get_tree().process_frame
	var passages := []
	for child: Label in card.find_children("*", "Label", true, false):
		if child.has_meta("source_copy"):
			var lines := child.text.split("\n")
			var px := child.get_theme_font_size("font_size")
			var font := child.get_theme_font("font")
			if "".join(lines) != child.get_meta("source_copy") or child.get_line_count() != lines.size():
				return _fail(smoke, "The shaped lines lost copy or wrapped again: " + child.text)
			for line in lines:
				if card.CLOSING_PUNCTUATION.contains(line.left(1)) or card.OPENING_PUNCTUATION.contains(line.right(1)) \
						or font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > child.size.x:
					return _fail(smoke, "The actual window has a punctuated or overflowing line: " + line)
			passages.append({"font_px": px, "width": child.size.x, "lines": lines})
		if child.get_line_count() != child.get_visible_line_count() or child.size.x > app._action_scroll.size.x + 1:
			return _fail(smoke, "Window text clipped: " + child.text)
	smoke.side_checks["window_" + str(number)] = {"enabled": enabled, "tick": app.view.battle_view.tick, "confirm": button.text, "passages": passages}
	await smoke._capture("window-" + str(number))
	return true


static func _double(smoke, confirm: bool) -> bool:
	var app: Control = smoke.app
	if not await _window(smoke, 1, true):
		return false
	var before: Dictionary = app.view.battle_view.duplicate(true)
	if app._chapter_goal.text != Story.UI["HUD.PHASE_SHIFT"] % 70:
		return _fail(smoke, "The first queued window did not expose the 70% phase banner")
	if not await smoke._command("memory %s MG01-W1" % ("evidence" if confirm else "skip")) or not await _window(smoke, 2, confirm):
		return false
	var current: Dictionary = app.view.battle_view
	if app._chapter_goal.text != Story.UI["HUD.PHASE_SHIFT"] % 35:
		return _fail(smoke, "The second queued window did not expose the 35% phase banner")
	if current.tick != before.tick or current.actors != before.actors:
		return _fail(smoke, "An actor or the combat clock moved between queued windows")
	if not await smoke._command("memory %s MG01-W2" % ("retain" if confirm else "skip")):
		return false
	if not app.view.get("battle_memory", {}).is_empty() or app.view.battle_view.tick != before.tick:
		return _fail(smoke, "Resolving the second queued choice advanced the combat clock")
	return true


static func _fight(smoke, path: String, id := "MG01") -> bool:
	var app: Control = smoke.app
	if app.view.phase == "EXPLORE":
		if not await smoke._command("fight"):
			return false
	app._explore_auto_narrative_enabled = true
	var windows := 0
	var unavailable := false
	var warnings := {}
	var thresholds := {}

	for beat in 200:
		if app.view.phase != "BATTLE":
			break
		for intent: Dictionary in app.model.get("danger", {}).get("actions", []):
			var move_id := str(intent.get("move_id", ""))
			if move_id.begins_with(id + "-") and not warnings.has(move_id):
				warnings[move_id] = app.warning.text
		if app._chapter_goal.visible:
			thresholds[app._chapter_goal.text] = app.view.battle_view.tick
		var memory: Dictionary = app.view.get("battle_memory", {})
		for note: Dictionary in app.view.battle_view.events:
			if note.type == "boss_memory_unavailable" and note.get("boss") == id:
				var wanted := Copy.phase_notice(id, 2 if str(note.window).ends_with("-W1") else 3)
				if app._chapter_goal.text != wanted or app._ado_combat_story._body.text != Copy.ui(id, "TIP.WINDOW_LOCKED") \
						or not app._chapter_goal.is_visible_in_tree() or not app._ado_combat_story._body.is_visible_in_tree():
					return _fail(smoke, "The same tick did not visibly show both its phase and missing evidence")
				await smoke._capture("missing-" + str(note.window))
		if not memory.is_empty():
			windows += 1
			var enabled := path == "eligible" or windows == 1
			if path == "unqualified" or not await _window(smoke, windows, enabled, id):
				return _fail(smoke, "Unexpected combat memory order or eligibility")
			var choice := str(memory.choice) if path == "eligible" else "skip"
			if not await smoke._command("memory %s %s" % [choice, memory.id]):
				return false
		else:
			if smoke._panel_has(Copy.ui(id, "TIP.WINDOW_LOCKED")):
				unavailable = true
			if not await smoke._command("step"):
				return false
	var hunt: Dictionary = app._hunt_by_id(id)
	if not hunt.defeated or hunt.awakened != (path == "eligible") \
			or windows != (0 if path == "unqualified" else 2) or (path == "unqualified" and not unavailable):
		return _fail(smoke, "Victory, awakening, or ineligible-window feedback disagreed with the choices")
	smoke.side_checks["ordinary_windows"] = windows
	smoke.side_checks["saw_unavailable"] = unavailable
	smoke.side_checks["warnings"] = warnings
	smoke.side_checks["phase_banners"] = thresholds
	if not await _field_story(smoke, id + (".POST_WIN_AWAKEN" if path == "eligible" else ".POST_WIN_NORMAL")):
		return false
	app._explore_auto_narrative_enabled = false
	if not await smoke._commands(["move X", "return CONFIRM"]):
		return false
	var returned := Copy.stage(id) + (".RETURN_WIN_AWAKEN" if path == "eligible" else ".RETURN_WIN_UNAWAKEN")
	if not smoke._panel_has(Copy.pages(returned)[0]) or not await smoke._command("town") or not await _archive(smoke):
		return _fail(smoke, "The successful return lost the completed fight or its archive destination")
	var seals: int = app.view.chapter.seals
	var books: int = app._hunt_by_id(id).report_book.count
	if not await smoke._command("quest report %s CONFIRM" % id):
		return false
	var first := Copy.stage(id) + (".REPORT_FIRST_AWAKEN" if path == "eligible" else ".REPORT_FIRST_UNAWAKEN")
	var replay: String = Sev.UI["TIP.REPORT_REPLAY"] if id == "MG02" else app.ADO_REPORT_COPY["UI.S201.TIP.REPORT_REPLAY"]
	if int(app.view.chapter.seals) != seals + 1 or int(app._hunt_by_id(id).report_book.count) != books + 1 \
			or not smoke._panel_has(Copy.pages(first)[0]) or smoke._panel_has(replay):
		return _fail(smoke, "The first report did not show its own outcome and award exactly one book and seal")
	await smoke._capture("first-archive-delivery")
	return true


static func _field_story(smoke, key: String) -> bool:
	var app: Control = smoke.app
	var title := "回声林海讨伐" if Sev.STORY.has(key) else "断誓堡垒讨伐"
	if not await smoke._wait_until(func(): return app._explore_event_active() and app._explore_event_scene.title == title, 12000):
		return _fail(smoke, "Missing exploration dialogue: " + key)
	var lines: Array = app._explore_event_scene.lines
	if lines.map(func(line: Dictionary): return line.text) != Copy.pages(key):
		return _fail(smoke, "Unexpected exploration dialogue for " + key)
	var version: int = app.client.frame.state_version
	await smoke._capture(key.to_lower())
	if not await smoke._dismiss_explore_narrative() or int(app.client.frame.state_version) != version:
		return _fail(smoke, "Reading the expedition text changed the campaign")
	return true


static func _fail(smoke, message: String) -> bool:
	if smoke.failure.is_empty():
		smoke.failure = message
	return false
