extends RefCounted

# Run town and field from separate copies of the same testimony-only campaign.
# Reopen the field slot in fresh processes for retry, victory, and archive.
static func run(smoke) -> bool:
	var route := ""
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--whistle-route="):
			route = arg.trim_prefix("--whistle-route=")
	var app: Control = smoke.app
	var version := int(app.client.frame.state_version)
	var day := int(app.view.day)
	var supply := int(app.view.supply)
	match route:
		"town", "field":
			if app.view.get("whistle", {}).get("stage") != "collect":
				return _fail(smoke, "Use a town save with testimony but no original")
			if not await smoke._open_whistle_tasks() or not await smoke._reach_evidence_choices("MG01"):
				return false
			var field: Dictionary = app.view.whistle.field
			var fee: int = app.view.whistle.price
			var copper: int = app.view.resources.copper
			var quote: Dictionary = field.quote
			var lines := str(app._town_event._scene.lines)
			if "动身前记得把哨子带上" in lines:
				return _fail(smoke, "The clockmaker asked the party to bring an uncollected whistle")
			if not app._town_event.buttons.has_all(["choice-quest MG01 collect CONFIRM", "choice-clue locate MG01 CONFIRM"]) \
					or not ("旧岗亭" in lines and ("%d 份补给" % int(quote.supply)) in lines and ("第 %d 日" % (day + 1)) in lines):
				return _fail(smoke, "Both recovery paths and the live trip quote must be visible")
			if not await smoke._press("choice-close") or not await smoke._wait_evidence_close():
				return false
			if int(app.client.frame.state_version) != version or int(app.view.resources.copper) != copper or int(app.view.supply) != supply:
				return _fail(smoke, "Browsing or declining changed the save")
			if route == "town":
				if not await smoke._command("quest MG01 collect CONFIRM"):
					return false
				if int(app.view.day) != day or int(app.view.supply) != supply or int(app.view.resources.copper) != copper - fee:
					return _fail(smoke, "Town collection charged the wrong amount or advanced the day")
				return await _revisit(smoke, "town")
			if not await smoke._reach_evidence_choices("MG01") or not await smoke._command("choice-clue locate MG01 CONFIRM") \
					or not await smoke._wait_evidence_close():
				return false
			if app.view.whistle.stage != "field" or int(app.view.resources.copper) != copper - fee or int(app.view.supply) != supply \
					or int(app.view.day) != day or not app.view.whistle.collection.is_empty():
				return _fail(smoke, "Location registration must charge once and leave the original in its cabinet")
			if app.view.get("chapter", {}).get("archived", false):
				if not await smoke._return_from_tasks("chapter") or not smoke._panel_has("裂口铜哨还在旧岗亭") \
						or not await smoke._open_whistle_tasks():
					return _fail(smoke, "The archive did not identify the registered, uncollected whistle")
			return await _depart(smoke, supply, day)
		"regroup":
			if not app.view.party.is_empty() or app.view.get("whistle", {}).get("field", {}).get("last_attempt", {}).get("result") != "DEFEAT":
				return _fail(smoke, "Use the defeated field investigation slot with a reserve member in town")
			var member: String = app.view.town_roster.home[0].instance_id
			if not await _regroup_hint(smoke, "留城名册") or not await smoke._command("squad " + member + " on") \
					or not await _regroup_hint(smoke, "加入部署"):
				return false
			if not app.command_buttons.has("deploy " + member + " on") and not await smoke._press("member-" + member):
				return false
			if not await smoke._command("deploy " + member + " on") or not await smoke._open_whistle_tasks():
				return false
			return await _depart(smoke, supply, day)
		"retry", "victory":
			var active: Dictionary = app.view.get("whistle_recovery", {})
			if active.get("state") != "battle" or active.site_id != "ORIGINAL-MG01" or app.view.battle_view.encounter != "GR02E" \
					or not _guard_post_is_visible(app):
				return _fail(smoke, "The reopened battle did not show the fixed guard post")
			if route == "retry":
				if not await smoke._command("flee CONFIRM"):
					return false
			else:
				for beat in 120:
					if app.view.phase != "BATTLE":
						break
					if not await smoke._command("step"):
						return false
			var won := route == "victory"
			var result: Dictionary = app.view.whistle_recovery
			if app.view.phase != "RETURNED" or result.recovered != won or result.result != ("RECOVERY_SUCCESS" if won else "COMBAT_RETREAT") \
					or int(app.view.day) != day + 1 or int(app.view.supply) != supply:
				return _fail(smoke, "Recovery did not settle once on the quoted day")
			if not await smoke._wait_until(func(): return not app._is_battle_finishing() and app.command_buttons.has("town"), 8000):
				return _fail(smoke, "The battle result never handed off to the settlement")
			if not smoke._panel_has("旧岗亭 · 调查结算") or not await smoke._command("town") or not await smoke._open_whistle_tasks():
				return _fail(smoke, "The settlement did not return to the town task")
			if won:
				return await _revisit(smoke, "field")
			if app.view.whistle.stage != "field" or app.view.whistle.field.last_attempt.result != "COMBAT_RETREAT":
				return _fail(smoke, "Retreat lost the registered location")
			return await _depart(smoke, supply, day + 1)
		"archive":
			if not await smoke._open_whistle_tasks():
				return false
			return await _revisit(smoke, "field")
	return _fail(smoke, "Specify --whistle-route=town, field, retry, victory, archive, or regroup")


static func _regroup_hint(smoke, expected: String) -> bool:
	var app: Control = smoke.app
	if not await smoke._open_whistle_tasks() or not await smoke._reach_evidence_choices("MG01"):
		return false
	var depart: Button = app._town_event.buttons.get("choice-recover start MG01 CONFIRM")
	if depart == null or not depart.disabled or not expected in app._town_event._hint.text or "护送" in app._town_event._hint.text:
		return _fail(smoke, "The locked guard-post departure did not explain the next roster action: " + app._town_event._hint.text)
	return await smoke._press("choice-close") and await smoke._wait_evidence_close() and await smoke._return_from_tasks("roster")


static func _depart(smoke, supply: int, day: int) -> bool:
	var app: Control = smoke.app
	var charge := int(app.view.whistle.field.quote.supply)
	var copper := int(app.view.resources.copper)
	if not await smoke._reach_evidence_choices("MG01"):
		return false
	if app._town_event.buttons.has("choice-quest MG01 collect CONFIRM") or not await smoke._command("choice-recover start MG01 CONFIRM"):
		return _fail(smoke, "The registered object must only be available at the guard post")
	var active: Dictionary = app.view.whistle_recovery
	if app.view.phase != "BATTLE" or active.site_id != "ORIGINAL-MG01" or not _guard_post_is_visible(app) or int(app.view.supply) != supply - charge \
			or int(app.view.resources.copper) != copper or int(active.settles_on) != day + 1:
		return _fail(smoke, "Departure did not use the fixed location and quoted supply")
	smoke.side_checks["investigation"] = active
	return true


static func _guard_post_is_visible(app: Control) -> bool:
	return app.area_title.text == "断誓堡垒" and app.location.text.begins_with("旧岗亭   /   战斗第 ") \
		and app._battle_heading.text == "断誓堡垒 · 旧岗亭调查"


static func _revisit(smoke, source: String) -> bool:
	var app: Control = smoke.app
	var version := int(app.client.frame.state_version)
	if app.view.whistle.stage != "done" or app.view.whistle.collection.source != source or not app.view.hunt.evidence:
		return _fail(smoke, "The ending did not preserve the collection and memory evidence")
	if not await smoke._open_evidence_dialogue("MG01"):
		return false
	var scene: Dictionary = app._town_event._scene
	if not scene.choices.is_empty() or not ("寄存柜已经空了" in str(scene.lines)):
		return _fail(smoke, "The completed cabinet should be empty and read-only")
	while app._town_event_active() and not app._town_event._closing:
		if not await smoke._press("next"):
			return false
	if not await smoke._wait_evidence_close() or int(app.client.frame.state_version) != version:
		return _fail(smoke, "Revisiting the cabinet changed the save")
	smoke.side_checks["collection"] = app.view.whistle.collection
	return true


static func _fail(smoke, reason: String) -> bool:
	if smoke.failure.is_empty():
		smoke.failure = reason
	return false
