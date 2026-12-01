extends RefCounted

const Shared := preload("res://smoke_ado_windows.gd")
const Sev := preload("res://sev_story.gd")


static func run(smoke) -> bool:
	var path := ""
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--sev-path="):
			path = arg.trim_prefix("--sev-path=")
	var app: Control = smoke.app
	smoke.side_checks["large"] = app.settings["大字"]
	smoke.side_checks["viewport"] = [app.get_window().size.x, app.get_window().size.y]
	if path.begins_with("pair-"):
		return await _reports(smoke, path.trim_prefix("pair-"))
	if path.begins_with("scarf-"):
		return await _scarf(smoke, path.trim_prefix("scarf-"))
	match path:
		"eligible", "skip", "unqualified":
			return await Shared._fight(smoke, path, "MG02")
		"w1", "w2", "w2-locked":
			var phase := 2 if path == "w1" else 3
			if not app._chapter_goal.is_visible_in_tree() or app._chapter_goal.text != app.MemoryCopy.phase_notice("MG02", phase):
				return Shared._fail(smoke, "The queued window had no visible matching phase")
			return await Shared._window(smoke, 1 if path == "w1" else 2, path != "w2-locked", "MG02")
		"depart":
			if not await Shared._archive(smoke) or not await smoke._press("town-expedition") or not await smoke._command("challenge MG02"):
				return false
			if not await smoke._press("depart CONFIRM", false) or not smoke._panel_has(Sev.UI["DLG.HUNT_DEPART"].format({"supply": int(app.view.departure_cost)})):
				return Shared._fail(smoke, "The forest departure quote was missing")
			app._explore_auto_narrative_enabled = true
			return await smoke._press("confirm") and await Shared._field_story(smoke, "ST202.HUNT_DEPART")
		"pet":
			if not smoke._panel_has(Sev.FOREST_AMBIENCE):
				return Shared._fail(smoke, "No human speaker was deployed and the forest fallback was missing")
		"early", "retreat", "defeat":
			if path == "early" and not await smoke._command("return CONFIRM"):
				return false
			if path == "retreat" and not await smoke._command("flee CONFIRM"):
				return false
			while path == "defeat" and app.view.phase == "BATTLE":
				if not await smoke._command("step"):
					return false
			if not await smoke._wait_until(func(): return not app._is_battle_finishing() and app.command_buttons.has("town"), 10000):
				return false
			if app.view.sev_hunt.defeated or not smoke._panel_has(Sev.UI["HUD.RETURN_FAIL"]) or not smoke._panel_has(Sev.STORY["ST202.RETURN_ABORT"][0]):
				return Shared._fail(smoke, "An interrupted forest hunt showed the wrong settlement")
			smoke.side_checks["result"] = app.view.settlement.result
		"recall-start", "recall-resume", "recall-complete":
			return await _recall(smoke, path)
		"clues":
			if not await Shared._archive(smoke) or not await smoke._press("clue-book"):
				return false
			var awake: bool = app.view.sev_hunt.awakened
			var found: Array = app.actions.find_children("*", "Label", true, false).filter(func(label: Label): return label.text == Sev.UI["CH2.TIP.BARK_CARVING"])
			var carving: Dictionary = app.view.sev_hunt.get("bark_carving", {})
			if awake and (carving.is_empty() or not smoke._panel_has("第 %d 日收录" % int(carving.day))):
				return Shared._fail(smoke, "The dated clue lacked its original source receipt")
			smoke.side_checks["carving"] = carving
			if not smoke._panel_has("线索册") or found.size() != int(awake):
				return Shared._fail(smoke, "The clue book did not follow Sev's actual awakening")
		"warning":
			smoke.side_checks["warning"] = app.warning.text
			smoke.side_checks["log"] = app._combat_log(app.view.battle_view) if app.has_method("_combat_log") else []
		_: return Shared._fail(smoke, "Unexpected Sev smoke path: " + path)
	await smoke._capture(path)
	return true


static func _reports(smoke, first: String) -> bool:
	var app: Control = smoke.app
	if not await Shared._archive(smoke):
		return false
	var second := "MG01" if first == "MG02" else "MG02"
	var seals: int = app.view.chapter.seals
	var already: bool = app._hunt_by_id(first).reported
	if not already:
		if not await smoke._command("quest report %s CONFIRM" % first):
			return false
		if app.view.budget.milestone == "CH2_COMPLETE" or not app._chapter_completion_story.is_empty():
			return Shared._fail(smoke, "The first report opened the next chapter early")
		if not await smoke._return_from_tasks("chapter"):
			return false
	if not await smoke._command("quest report %s CONFIRM" % second):
		return false
	var ado: Dictionary = app.view.hunt
	var sev: Dictionary = app.view.sev_hunt
	var ending := "CH2.COMPLETE_" + ("BOTH_AWAKEN" if ado.awakened and sev.awakened else (
		"MG01_ONLY" if ado.awakened else "MG02_ONLY" if sev.awakened else "NONE_AWAKEN"))
	if not ado.reported or not sev.reported or int(app.view.chapter.seals) != seals + (1 if already else 2) \
			or int(app.view.budget.expedition) != 16 or int(app.view.budget.battle) != 12 or int(ado.report_book.count) != 1 or int(sev.report_book.count) != 1 \
			or not smoke._panel_has(Sev.UI["CH2.DLG.COMPLETE"]) or not smoke._panel_has(Sev.STORY[ending][0]) \
			or bool(sev.awakened) != bool(smoke._panel_has(Sev.UI["CH2.TIP.BARK_CARVING"])):
		return Shared._fail(smoke, "The second report did not reflect both actual awakenings and the two grants: " + ending)
	smoke.side_checks["chapter"] = {"key": ending, "first": first, "budget": app.view.budget, "seals": app.view.chapter.seals, "books": [ado.report_book, sev.report_book]}
	var result = app.actions.get_node_or_null("ChapterResult")
	if result == null:
		return Shared._fail(smoke, "The first chapter completion did not show a readable narrative")
	await smoke.get_tree().process_frame
	for control: Control in [result._body, result._next]:
		var bounds := control.get_global_rect()
		if not app._action_scroll.get_global_rect().encloses(bounds) or (app._receipt_plate.is_visible_in_tree() and app._receipt_plate.get_global_rect().intersects(bounds)):
			return Shared._fail(smoke, "The receipt covered the chapter narrative or its page controls")
	if not smoke._panel_has("当前出征预算 16 Cost · 战斗预算 12 Cost"):
		return Shared._fail(smoke, "The archive still advertised the previous budget")
	await smoke._capture("second-report")
	if not await smoke._command("dialogue next") or not smoke._panel_has(Sev.STORY[ending][0]):
		return Shared._fail(smoke, "Dismissing the short delivery receipt also discarded the chapter")
	result = app.actions.get_node("ChapterResult")
	var point: Vector2 = smoke._button_point(result._next)
	smoke._mouse_motion(point, Vector2.ZERO, false)
	smoke._mouse(point, true)
	smoke._mouse(point, false)
	await smoke.get_tree().process_frame
	if not smoke._panel_has(Sev.STORY[ending][1]):
		return Shared._fail(smoke, "The ending variant could not be read after the receipt was dismissed")
	var version: int = app.client.frame.state_version
	return await smoke._press("chapter-result-close") and not smoke._panel_has(Sev.UI["CH2.DLG.COMPLETE"]) and app.client.frame.state_version == version


static func _recall(smoke, path: String) -> bool:
	var app: Control = smoke.app
	if not await Shared._archive(smoke):
		return false
	var book: int = app.view.sev_hunt.report_book.count
	var seal: int = app.view.chapter.seals
	if path == "recall-start":
		if not await smoke._command("remember MG02") or not smoke._panel_has(Sev.STORY["MG02.RECALL_INTRO"][0]) or not await smoke._command("remember evidence MG02-W1"):
			return false
		if not await smoke._command("remember close") or not await smoke._command("remember MG02"):
			return false
		return app.view.town_memory.id == "MG02-W2" and not app.view.sev_hunt.awakened
	if path == "recall-resume":
		if app.view.town_memory.id != "MG02-W2" or not await smoke._command("remember retain MG02-W2") \
				or not smoke._panel_has(Sev.UI["DLG.RECALL_DONE"]) or not smoke._panel_has(Sev.UI["CH2.TIP.BARK_CARVING"]):
			return Shared._fail(smoke, "Reopened remembrance did not grant the date clue on completion")
		await smoke._capture("recall-done")
	else:
		if not app._chapter_completion_story.is_empty() or smoke._panel_has(Sev.UI["DLG.RECALL_DONE"]):
			return Shared._fail(smoke, "Reopening the archive repeated a first-time scene")
	var version: int = app.client.frame.state_version
	if not await smoke._press("remembrance-history-MG02") or not smoke._panel_has(Sev.STORY["MG02.RECALL_REPLAY"][0]) or not smoke._panel_has(Sev.STORY["MG02.W2_35"][1]):
		return Shared._fail(smoke, "Sev's recorded transcript was missing")
	return app.client.frame.state_version == version and app.view.chapter.seals == seal and app.view.sev_hunt.report_book.count == book


static func _scarf(smoke, route: String) -> bool:
	var app: Control = smoke.app
	var version: int = app.client.frame.state_version
	var day: int = app.view.day
	var supply: int = app.view.supply
	if route == "battle":
		return app.area_title.text == "回声林海" and app.location.text.begins_with("旧织坊   /   战斗第 ") and app._battle_heading.text == "回声林海 · 旧织坊调查"
	if route in ["won", "retreated"] and app.view.phase == "RETURNED":
		if not smoke._panel_has("旧织坊 · 调查结算") or not await smoke._command("town"):
			return false
	if not await smoke._open_whistle_tasks():
		return false
	if route in ["won", "town-reopen"]:
		if not await smoke._open_evidence_dialogue("MG02"):
			return false
		return app.view.scarf.stage == "done" and app.view.sev_hunt.evidence and app._town_event._scene.choices.is_empty() \
			and "缝补红围巾已经取走，旧织坊的柜子空了。" in str(app._town_event._scene.lines)
	if not await smoke._reach_evidence_choices("MG02"):
		return false
	if route in ["town", "field"]:
		var quote: Dictionary = app.view.scarf.field.quote
		var lines := str(app._town_event._scene.lines)
		if not app._town_event.buttons.has_all(["choice-quest MG02 collect CONFIRM", "choice-clue locate MG02 CONFIRM"]) \
				or "旧织坊" not in lines or ("%d 份补给" % int(quote.supply)) not in lines:
			return Shared._fail(smoke, "Missing two mutually exclusive choices and live supply price")
		if not await smoke._press("choice-close") or not await smoke._wait_evidence_close() or app.client.frame.state_version != version:
			return false
		if route == "town":
			return await smoke._command("quest MG02 collect CONFIRM") and app.view.scarf.stage == "done" and app.view.day == day \
				and int(app.view.scarf.collection.paid.fiber) == 2 and app.view.supply == supply
		if not await smoke._reach_evidence_choices("MG02") or not await smoke._command("choice-clue locate MG02 CONFIRM") or not await smoke._wait_evidence_close():
			return false
		if app.view.scarf.stage != "field" or not app.view.scarf.collection.is_empty() or app.view.scarf.field.registration.fiber != 2 or app.view.supply != supply:
			return Shared._fail(smoke, "Location was not distinct from obtaining the scarf")
		if not await smoke._reach_evidence_choices("MG02"):
			return false
	if app._town_event.buttons.has("choice-quest MG02 collect CONFIRM"):
		return Shared._fail(smoke, "A located original was offered for a second collection")
	return await smoke._command("choice-recover start MG02 CONFIRM") and app.view.original_investigation.site_id == "ORIGINAL-MG02"
