extends RefCounted


# Exercise the actual quest drawer, battle and settlement controls across cold starts.
static func run(smoke) -> bool:
	var general := ""
	var route := ""
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--original="):
			general = arg.trim_prefix("--original=")
		elif arg.begins_with("--recovery-check="):
			route = arg.trim_prefix("--recovery-check=")
	var sites := {"MG03": "旧药站", "MG04": "停用工具柜"}
	if not sites.has(general):
		return _fail(smoke, "Choose MG03 or MG04")
	var app: Control = smoke.app
	var day := int(app.view.day)
	var supply := int(app.view.supply)
	var version := int(app.client.frame.state_version)
	var source := "herb" if general == "MG03" else "iron"
	var stock := int(app.view.resources.warehouse[source])
	var site: String = sites[general]
	var entry: Dictionary = app.view.later_evidence[general]
	smoke.side_checks["original"] = {"id": general, "check": route, "day": day, "supply": supply, "material": stock}
	if route in ["locate", "town"]:
		if entry.stage != "collect" or not await smoke._open_whistle_tasks() or not await smoke._reach_evidence_choices(general):
			return _fail(smoke, "Start with testimony and an uncollected original")
		var quote: Dictionary = entry.field.quote
		var buttons: Dictionary = app._town_event.buttons
		var lines := str(app._town_event._scene.lines)
		if not buttons.has_all(["choice-quest %s collect CONFIRM" % general, "choice-clue locate %s CONFIRM" % general]) \
				or not _directions_match(entry, lines) or ("%d 份补给" % int(quote.supply)) not in lines or "1 战、1 个行动日" not in lines:
			return _fail(smoke, "Both paths and the live trip quote must be visible")
		if not await smoke._press("choice-close") or not await smoke._wait_evidence_close() or int(app.client.frame.state_version) != version:
			return _fail(smoke, "Cancel must keep the save unchanged")
		if route == "town":
			if not await smoke._command("quest %s collect CONFIRM" % general):
				return false
		elif not await smoke._reach_evidence_choices(general) or not await smoke._command("choice-clue locate %s CONFIRM" % general) or not await smoke._wait_evidence_close():
			return false
		entry = app.view.later_evidence[general]
		if int(app.view.resources.warehouse[source]) != stock - 2 or int(app.view.supply) != supply or int(app.view.day) != day:
			return _fail(smoke, "The chosen acquisition route must pay exactly the two original materials")
		if route == "town":
			return (entry.stage == "done" and entry.collection.source == "town") or _fail(smoke, "Missing town collection receipt")
		if entry.stage != "field" or not entry.collection.is_empty() or not await smoke._reach_evidence_choices(general):
			return _fail(smoke, "Registration must leave the original at the field site")
		var button: Button = app._town_event.buttons["choice-recover start %s CONFIRM" % general]
		if not _directions_match(entry, str(app._town_event._scene.lines)) or app._town_event.buttons.has("choice-quest %s collect CONFIRM" % general) or button.disabled == entry.field.can_start:
			return _fail(smoke, "The registered trip did not reflect the available deployment and supply")
		return true
	if route == "start":
		if entry.stage != "field" or not await smoke._open_whistle_tasks() or not await smoke._reach_evidence_choices(general) \
				or not await smoke._command("choice-recover start %s CONFIRM" % general):
			return false
		var active: Dictionary = app.view.original_investigation
		if active.site_id != "ORIGINAL-" + general or app.area_title.text != active.region_name \
				or not app.location.text.begins_with(site + "   /   战斗第 ") or app._battle_heading.text != active.region_name + " · " + site + "调查" \
				or int(app.view.supply) != supply - int(entry.field.quote.supply) or int(app.view.resources.warehouse[source]) != stock:
			return _fail(smoke, "The fixed investigation did not use the location and quoted supply")
		return true
	if route in ["retreat", "win"]:
		if not app.location.text.begins_with(site + "   /   战斗第 "):
			return _fail(smoke, "Cold battle start lost the original location")
		if route == "retreat":
			if not await smoke._command("flee CONFIRM"):
				return false
		else:
			for beat in 160:
				if app.view.phase != "BATTLE":
					break
				if not await smoke._command("step"):
					return false
		var result: Dictionary = app.view.original_investigation
		if result.result != ("RECOVERY_SUCCESS" if route == "win" else "COMBAT_RETREAT") or int(app.view.day) != day + 1 \
				or int(app.view.resources.warehouse[source]) != stock or int(app.view.supply) != supply:
			return _fail(smoke, "The investigation settled with the wrong cost, time or outcome")
		if not await smoke._wait_until(func(): return not app._is_battle_finishing() and app.command_buttons.has("town"), 8000):
			return _fail(smoke, "Settlement did not regain the controls")
		if not smoke._panel_has(site + " · 调查结算") or not await smoke._command("town"):
			return false
		entry = app.view.later_evidence[general]
		if route == "retreat":
			return (entry.stage == "field" and entry.collection.is_empty()) or _fail(smoke, "Retreat lost the registered location")
		return (entry.stage == "done" and entry.collection.source == "field") or _fail(smoke, "Field victory lost the collection")
	if route == "revisit":
		if entry.stage != "done" or not await smoke._open_whistle_tasks() or not await smoke._open_evidence_dialogue(general):
			return false
		if not app._town_event._scene.choices.is_empty() or site not in str(app._town_event._scene.lines):
			return _fail(smoke, "The completed field receipt must name the original site without offering another reward")
		return int(app.client.frame.state_version) == version
	return _fail(smoke, "Choose locate, town, start, retreat, win or revisit")


static func _directions_match(entry: Dictionary, lines: String) -> bool:
	return entry.field.region_name in lines and entry.field.site_name in lines and "脉炉工场" not in lines


static func _fail(smoke, message: String) -> bool:
	if smoke.failure.is_empty():
		smoke.failure = message
	return false
