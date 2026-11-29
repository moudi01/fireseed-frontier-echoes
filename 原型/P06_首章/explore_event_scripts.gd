extends RefCounted

const OverlookGround := preload("res://overlook_ground.gd")

const TUTORIAL_PLACES := {
	"I": "入口", "A": "林道接敌", "B_SUPPORT": "护运站", "B_MATERIAL": "材料匣",
	"C": "歇脚点", "D": "远眺点", "G": "根口", "X": "归路",
}
const SITE_RECORDS := {
	"I": ["depart"], "A": ["first_win"], "B_SUPPORT": ["support"], "B_MATERIAL": ["materials"],
	"C": ["rest"], "D": ["observe", "observation"], "G": ["root_win"],
}
const TUTORIAL_CHOICES := {"A": "plan", "B_SUPPORT": "support", "B_MATERIAL": "materials", "G": "cache"}
const SCOUTING_BATTLES := {"INTRO-EN01": "林道战", "TUT01-ROOT": "根口战"}
const CARGO_NAMES := {"iron": "铁料", "fiber": "木纤", "herb": "草药", "crystal": "结晶",
	"copper": "铜", "supply": "补给", "crystal_shard": "晶屑"}


static func matches_site_narrative(site: String, active_narrative: Variant) -> bool:
	if not active_narrative is Dictionary:
		return false
	var id := str(active_narrative.get("id", ""))
	return id.get_slice_count("-") == 3 and id.get_slice("-", 0) == "trip" \
		and id.get_slice("-", 2) in SITE_RECORDS.get(site, [])


static func build_site_scene(site: String, view: Dictionary, active_narrative: Variant,
		party: Array, board: Control) -> Dictionary:
	if site.is_empty() or site == "<null>" or view.get("route", {}).get("contact_pending", false):
		return {}
	var route: Dictionary = view.get("route", {})
	var tutorial: bool = view.get("tutorial_area", false)
	var name := str(route.get("site_names", {}).get(site, TUTORIAL_PLACES.get(site, "沿途现场") if tutorial else "沿途现场"))
	var region := str(view.get("region_name", ""))
	var location := name if region.is_empty() else region + " · " + name
	var speaker := _party_speaker(party)
	var lines: Array[Dictionary] = []
	var choices: Array[Dictionary] = []
	var scene := {"title": name, "lines": lines, "choices": choices}
	var native_line := _native_site_line(site, active_narrative, location, party)
	if not native_line.is_empty():
		lines.append(native_line)

	if tutorial:
		_tutorial_site(site, view, party, location, speaker, lines, choices)
		if site == "D":
			var cleared: bool = "G" in route.get("cleared", [])
			if not route.has("cleared") and is_instance_valid(board) and board.has_method("_root_cleared"):
				cleared = board.call("_root_cleared")
			var path := OverlookGround.art_path(cleared)
			if ResourceLoader.exists(path, "Texture2D"):
				scene["illustration"] = load(path) as Texture2D

	_location_actions(site, view, choices)
	_book_choices(view.get("field_book_rewards", {}), choices)
	var event: Dictionary = view.get("handbook_event", {})
	if not event.is_empty():
		_handbook_choices(event, view.get("field_book_rewards", {}), choices)
		if lines.size() < 2:
			var news := _field_line(site, route, event, false) if event.has("resolved") else str(event.get("description", ""))
			if not news.is_empty():
				lines.append(_line(location, speaker, news))
	_letter_choices(view.get("letter_thread", {}), choices)
	var cases: Array = view.get("protection_cases", {}).get("field", [])
	if choices.is_empty() and lines.is_empty() and cases.is_empty():
		return {}
	if lines.is_empty():
		lines.append(_line(location, speaker, _field_line(site, route, event, not cases.is_empty())))
	if not choices.any(func(choice: Dictionary) -> bool: return choice.get("close_only", false) or choice.get("focus_default", false)):
		choices.append(_choice("继续赶路"))
	return scene


static func observation_after(scene: Dictionary, view: Dictionary, party: Array) -> Dictionary:
	var observation: Variant = view.get("observation")
	if not observation is Dictionary or str(observation.get("observed", "")).is_empty():
		return {}
	var original: Dictionary = scene.lines[0]
	var location: String = original.location
	var speaker := _party_speaker(party)
	var lines: Array[Dictionary] = [_line(location, speaker, observation.observed)]
	var next := _observation_next(view)
	if not next.is_empty():
		lines.append(_line(location, speaker, next))
	return {"title": scene.title, "illustration": scene.get("illustration"), "lines": lines, "choices": []}


static func _tutorial_site(site: String, view: Dictionary, party: Array, location: String, speaker: Dictionary,
		lines: Array[Dictionary], choices: Array[Dictionary]) -> void:
	var route: Dictionary = view.get("route", {})
	var cleared: Array = route.get("cleared", [])
	var notes: Dictionary = view.get("choice_notes", {})
	var choice_key := str(TUTORIAL_CHOICES.get(site, ""))
	var settled := str(notes.get(choice_key, ""))
	match site:
		"I":
			var scouting: Dictionary = view.get("scouting", {})
			var early: bool = not scouting.is_empty() and not scouting.get("ready", false)
			var line := "沿原路就能回暮汀。带上这趟的收获，我们可以从这里回去。"
			if early:
				line = "侦路还没做完。现在返城，补给不退。下趟得重新打两场，再到远眺点记一次。"
			lines.append(_line(location, speaker, line))
		"A":
			if "A" not in cleared:
				return
			if settled.is_empty():
				lines.append(_line(location, speaker, "前路清开了。刚才那一战有些打法值得记下，你来定一条。"))
				for plan: Dictionary in view.get("plan_offers", []):
					choices.append(_choice("登记 · " + str(plan.name), "tutorial", ["plan", plan.id],
						false, "", "登记「%s」后，可在战前采用。\n%s" % [plan.name, plan.rule]))
				if not choices.is_empty():
					choices.append(_choice("放弃登记方案", "tutorial", ["plan", "PASS"]))
			else:
				lines.append(_line(location, speaker, settled))
		"B_SUPPORT":
			if lines.is_empty():
				lines.append(_line(location, {"name": "护运站留言"}, "需要护持，就在这里登记。材料匣在另一边，不领也能继续。"))
			if not settled.is_empty():
				lines.append(_line(location, speaker, settled))
			else:
				lines.append(_line(location, speaker, "还有人站得稳。要护持谁，你点个名。" if "G" not in cleared
					else "根口已经清过了。这次登记只点亮护运站的提灯。"))
				for member: Dictionary in party:
					if float(member.get("hp", 0)) > 0.0:
						choices.append(_choice("支援 · " + _member_name(member), "tutorial", ["support", member.instance_id]))
				var decline := _choice("暂不需要支援", "tutorial", ["support", "PASS"],
					false, "", "本趟将不再领取护运站支援。")
				decline["focus_default"] = true
				choices.append(decline)
		"B_MATERIAL":
			if settled.is_empty():
				lines.append(_line(location, speaker, "旧路边的补给箱还贴着封条。里面有能用的军需，留在这里，回头也能来取。"))
				choices.append(_choice("暂留原处"))
				choices.append(_choice("领取材料", "tutorial", ["materials"], true))
			else:
				lines.append(_line(location, speaker, settled))
		"C":
			if lines.is_empty():
				lines.append(_line(location, speaker, "到这里先歇一会儿。要不要继续，由我们看清以后再定。"))
			lines.append(_line(location, speaker, "停一停不会让伤口自己好。歇够了就往远眺点走。"))
		"D":
			var observation: Variant = view.get("observation")
			if observation is Dictionary:
				lines.append(_line(location, speaker, str(observation.get("observed", "现场已记录。"))))
				var next := _observation_next(view)
				if not next.is_empty():
					lines.append(_line(location, speaker, next))
			else:
				var text := "从这里能顺着旧路望到根口。枝影在动，先记下它们的走向。"
				if "G" in cleared:
					text = "根口的枝影散了，旧路看得更清楚。把眼前的地势记下来。"
				lines.append(_line(location, speaker, text))
				choices.append(_choice("稍后再记"))
				choices.append(_choice("观察并记录", "tutorial", ["observe"], true))
		"G":
			if "G" not in cleared:
				return
			if not settled.is_empty():
				lines.append(_line(location, speaker, settled))
			elif not view.get("gear_offers", []).is_empty():
				var available := int(view.get("gear_claims", 0)) > 0
				var news := "前方就是归路。旧巡路队的箱子里留了装备，可以挑一件带走。"
				if not available:
					news = "前方就是归路。箱里还有装备，但本趟的领取额度已经用完。"
				lines.append(_line(location, speaker, news))
				for item: String in view.get("gear_offers", []):
					var name := str(view.get("gear_offer_names", {}).get(item, item))
					var fit := "有适配兵种" if item in view.get("gear_compatible", []) else "暂无适配兵种"
					choices.append(_choice("领取 · " + name, "tutorial", ["cache", item], false,
						"" if available else "本趟装备领取额度已用完。",
						"消耗一次领取额度，将「%s」收入行囊。队伍中%s。" % [name, fit], available))
				choices.append(_choice("放弃装备", "tutorial", ["cache", "PASS"]))
			else:
				lines.append(_line(location, speaker, "这里已经清过了。沿着旧路往前，就是归路。"))
		"X":
			if route.get("safe_return", false) and not view.get("scouting", {}).get("ready", false):
				lines.append(_line(location, speaker, "归路就在前面。侦路单还没写齐，先别急着走。"))


static func _location_actions(site: String, view: Dictionary, choices: Array[Dictionary]) -> void:
	var route: Dictionary = view.get("route", {})
	if route.get("station", false):
		choices.append(_choice("使用本区救护箱", "station", [], false, "",
			"使用本站的一次救护，恢复受伤的站立队员。"))
	if route.get("camp", false):
		choices.append(_choice("使用边界营地", "camp", [], false, "",
			"使用本处的一次营地，恢复站立队员并减轻侵蚀。"))
	if route.get("medical", false):
		choices.append(_choice("使用随队救护 · 剩余 %d 份" % int(view.get("medical", 0)), "medical", [], false, "",
			"消耗 1 份随队救护，恢复受伤的站立队员。"))
	for entry: Dictionary in route.get("next_regions", []):
		choices.append(_choice("跨区前往 " + str(entry.name), "next", [entry.id, "CONFIRM"], false, "",
			"离开本区，前往%s。" % entry.name))
	if route.get("safe_return", false):
		var scouting: Dictionary = view.get("scouting", {})
		var early: bool = not scouting.is_empty() and not scouting.get("ready", false)
		choices.append(_choice("留在此处"))
		var label := "提前返城" if early else "安全归城"
		var confirmation := "结束本趟远征并带回已有收获。"
		if early:
			confirmation = "侦路目标尚未达成。提前返城将结束本趟探索，补给不退，下次须重新完成两战与远眺记录。"
		if site == "X" and early and not scouting.get("observed", false) and "G" in route.get("neighbors", []):
			choices.append(_choice("经根口返回远眺点", "move", ["G"]))
		choices.append(_choice(label, "return", ["CONFIRM"], true, "", confirmation))


static func _book_choices(rewards: Dictionary, choices: Array[Dictionary]) -> void:
	var offer: Dictionary = rewards.get("offer", {})
	if offer.is_empty():
		return
	var book: Dictionary = offer.book
	var available: bool = offer.can_claim
	var source := "定向战利书" if available and rewards.get("target", {}).get("guaranteed", false) else "战利书"
	choices.append(_choice("领取%s · %s" % [source, book.name], "book", ["claim"], false,
		"" if available else "本趟技能书领取额度已用完。",
		"领取「%s」，使用 1 个本趟技能书额度。安全带回后入库，离开此处将放弃该书。\n%s\n%s" % [
			book.name, book.timing, book.summary], available))
	choices.append(_choice("放弃此处战利书", "book", ["drop"], false, "",
		"放弃「%s」，结束此处的战利书领取。" % book.name))


static func _handbook_choices(event: Dictionary, rewards: Dictionary, choices: Array[Dictionary]) -> void:
	if event.has("resolved"):
		return
	if event.has("book"):
		var book: Dictionary = event.book
		var available: bool = event.can_claim
		var prefix := "领取定向手册" if available and rewards.get("target", {}).get("guaranteed", false) else "领取手册"
		choices.append(_choice(prefix + " · " + str(book.name), "choose", ["BOOK"], false,
			"" if available else "本趟技能书领取额度已用完。",
			"将「%s」加入行囊，安全带回后入库。占 1 个技能书额度，结束本站其他选项。\n%s\n%s" % [
				book.name, book.timing, book.summary], available))
	for option: Dictionary in event.get("choices", []):
		var args: Array = option.get("args", [option.get("id", "")])
		var allowed: bool = option.get("allowed", false)
		var hint := str(option.get("blocker", ""))
		var detail := str(option.get("confirmation", ""))
		if option.has("quote"):
			var quote: Dictionary = option.quote
			var cost := _service_cost(int(quote.copper), quote.carried)
			var missing := _service_cost(int(quote.copper_missing), quote.missing)
			if not cost.is_empty():
				detail += "\n费用 · " + cost
			if not missing.is_empty():
				hint += ("\n" if not hint.is_empty() else "") + "仍缺 · " + missing
		if not option.has("confirmation"):
			var materials: bool = option.get("kind") == "materials"
			detail = "将一件装备放入行囊。"
			if materials:
				var fixed: Dictionary = option.get("fixed", {})
				var amount := _cargo(fixed) if not fixed.is_empty() else "当地材料 ×%d" % int(option.get("units", 0))
				detail = "将%s加入行囊，安全带回后入库。" % amount
			if int(option.get("erosion", 0)) > 0:
				detail += "随队人员侵蚀 +%d。" % int(option.erosion)
			detail += "结束本站其他选项。"
			if not allowed and hint.is_empty():
				hint = "本趟%s额度不足。" % ("材料" if materials else "装备")
		choices.append(_choice(str(option.label), "choose", args, false, hint, detail, allowed))


static func _letter_choices(letter: Dictionary, choices: Array[Dictionary]) -> void:
	if letter.get("current_status") != "ACTIVE":
		return
	var available: bool = letter.get("can_deliver", false)
	var blocker := str(letter.get("delivery_blocker", ""))
	if available or not blocker.is_empty():
		choices.append(_choice("完成委托交接", "thread", ["deliver", "CONFIRM"], false, blocker,
			"在当前接应点完成交接。实际凭据须同趟安全归城，才可跟进回信。", available))


static func _field_line(site: String, route: Dictionary, event: Dictionary, has_protection: bool) -> String:
	if event.has("resolved"):
		return "这里的事项已经办妥，记录上写的是「%s」。" % event.resolved
	if site == "I":
		return "原路通往暮汀。要在这儿停停，还是带着收获回城？"
	if route.get("camp", false):
		return "边界营地就在这里。可以先照料伤员，再决定去哪里。"
	if route.get("station", false):
		return "这儿留着一个救护箱。先给还站着的伤员看看。"
	if has_protection:
		return "人就在这儿。先问清情况，再决定怎么走。"
	return "到地方了。看看眼下还有什么要处理。"


static func _observation_next(view: Dictionary) -> String:
	var scouting: Dictionary = view.get("scouting", {})
	if scouting.is_empty() or view.get("complete", false):
		return ""
	if scouting.get("ready", false):
		return "两战和远眺记录齐了。安全归城后，请许苇在旧档案核对。"
	var missing: PackedStringArray = []
	for encounter: String in scouting.get("missing_battles", []):
		if SCOUTING_BATTLES.has(encounter):
			missing.append(SCOUTING_BATTLES[encounter])
	if missing.is_empty():
		return ""
	return "本趟还缺%s。补齐再回城，请许苇核对旧日志。" % "、".join(missing)


static func _native_site_line(site: String, active: Variant, location: String, party: Array) -> Dictionary:
	if not matches_site_narrative(site, active):
		return {}
	var line: Dictionary = active.get("line", {})
	var speaker := str(line.get("speaker", ""))
	var text := str(line.get("text", "")).strip_edges()
	if line.get("receipt", false) or text.is_empty() or speaker.is_empty() \
			or speaker == "行程记录" or speaker.begins_with("现场见闻"):
		return {}
	var id := speaker.trim_prefix("队员 ")
	for member: Dictionary in party:
		if id == str(member.get("instance_id", "")) or speaker == _member_name(member):
			return _line(location, {"name": _member_name(member), "portrait": member.get("portrait", "")}, text)
	return _line(location, {"name": speaker}, text)


static func _party_speaker(party: Array) -> Dictionary:
	for deployed: bool in [true, false]:
		for member: Dictionary in party:
			if bool(member.get("deployed", false)) == deployed and float(member.get("hp", 0)) > 0.0 \
					and not str(member.get("unit_id", "")).begins_with("PET"):
				return {"name": _member_name(member), "portrait": member.get("portrait", "")}
	return {"name": "指挥官"}


static func _member_name(member: Dictionary) -> String:
	return str(member.get("display_name", member.get("name", "随行队员")))


static func _service_cost(copper: int, carried: Dictionary) -> String:
	var costs: PackedStringArray = []
	if copper > 0:
		costs.append("入库铜 ×%d" % copper)
	if not carried.is_empty():
		costs.append("随身 " + _cargo(carried))
	return " / ".join(costs)


static func _cargo(carried: Dictionary) -> String:
	var rows: PackedStringArray = []
	for name in carried:
		if int(carried[name]) != 0:
			rows.append("%s ×%d" % [CARGO_NAMES.get(name, name), int(carried[name])])
	return "、".join(rows)


static func _line(location: String, speaker: Dictionary, text: String) -> Dictionary:
	return {"location": location, "speaker": speaker.name, "portrait": speaker.get("portrait", ""), "text": text}


static func _choice(label: String, command := "close", args: Array = [], primary := false,
		hint := "", confirm_text := "", enabled := true) -> Dictionary:
	return {"label": label, "command": command, "args": args, "enabled": enabled,
		"primary": primary, "hint": hint, "close_only": command == "close", "confirm_text": confirm_text}
