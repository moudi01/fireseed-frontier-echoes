extends RefCounted

const AdoStory := preload("res://ado_story.gd")
const SevStory := preload("res://sev_story.gd")
const ChapterCopy := preload("res://first_chapter_copy.gd")
const IDS := ["MG01", "MG02", "MG03", "MG04"]
const STAGES := ["record", "witness", "collect"]
const RESOURCES := {"copper": "铜", "fiber": "木纤", "herb": "草药", "iron": "铁料"}
const QUESTS := {
	"MG01": {
		"title": "裂口铜哨 · 寄存委托", "item": "裂口铜哨",
		"steps": ["寄存登记", "秦姨证词", "修缮取回"],
		"launch": ["前往修钟匠铺 ▸", "寻访秦姨 ▸", "选择取回方式 ▸"],
		"action": ["查阅寄存登记", "核对证词", "修缮并取回铜哨"],
		"scenes": [
			["修钟匠铺", "修钟匠", "跟我去趟修钟匠铺。柜台上留着旧巡逻名册和裂口铜哨的寄存单。",
				"名册和寄存单都在这儿。你看寄存单上这幅拓印，哨口的缺口也记下了。"],
			["秦姨住处", "秦姨", "寄存单对上了。再问问秦姨，她手里还有那张旧照片。",
				"你看这张旧照片。%s以前吹集合哨叫厨房开饭，哨口的缺口那时就有了。"],
			["修钟匠铺", "修钟匠", "登记和证词都核实了。同一枚铜哨，可以托修钟匠代领，也可以自己跑一趟。",
				"两条路都是 %s。托我代领，当天就交到你手上。亲自去的话，我把柜号和去路标给你。"],
		],
	},
	"MG02": {
		"title": "缝补红围巾 · 认领委托", "item": "缝补红围巾",
		"steps": ["认领登记", "核对针脚", "缴料取回"],
		"launch": ["前往秦姨处 ▸", "核实围巾针脚 ▸", "选择取回方式 ▸"],
		"action": ["查阅认领单", "核实证词", "取回红围巾"],
		"scenes": [
			["秦姨住处", "秦姨", "那条缝补过的红围巾有一张认领单，先找秦姨翻一翻。",
				"认领单上有保管人的签名和缝补的顺序。你沿边看，这些针脚都对得上。"],
			["秦姨住处", "受援镇民", "把旧衣认领单带上，请秦姨和曾受援的镇民一起认一认围巾的针脚。",
				"这道针脚是后来补的，我认得。来，把这几处跟认领单逐项对上。"],
			["秦姨住处", "秦姨", "秦姨已核实针脚，可以托她代领，也可以到旧织坊取回。",
				"单子和针脚都核过了。交%s，就可以领走这条围巾。"],
		],
	},
	"MG03": {
		"title": "缺页药簿 · 证物委托", "item": "缺页药簿",
		"steps": ["医舍登记", "核对页码", "缴料取回"],
		"launch": ["前往医舍 ▸", "核对药簿证词 ▸", "选择取回方式 ▸"],
		"action": ["查阅寄存记录", "核实证词", "取回缺页药簿"],
		"scenes": [
			["医舍", "医舍保管人", "医舍的誊药委托附着一份寄存记录，先从那里找缺页。",
				"你把寄存记录和捐赠条目摆到一起。看，缺的几页刚好能在这儿接上。"],
			["医舍", "医舍保管人", "请捐药的镇民也来一趟，两边当面把页码核清楚。",
				"我和捐药的镇民都核过了。怕黑、空腹禁药、还有捎信的嘱托，确实出自同一本药簿。"],
			["医舍", "医舍保管人", "页码和证词都对上了，回医舍就能领到那本旧簿。",
				"交%s，就可以领走这本药簿。缺的页码已经核实过了。"],
		],
	},
	"MG04": {
		"title": "刻名扳手 · 证物委托", "item": "刻名扳手",
		"steps": ["归还登记", "核对交接", "缴料取回"],
		"launch": ["前往秦姨处 ▸", "寻访最后保管人 ▸", "选择取回方式 ▸"],
		"action": ["查阅工具归还单", "核实证词", "取回刻名扳手"],
		"scenes": [
			["秦姨住处", "秦姨", "秦姨手里留着工具归还单，可以用它核一核扳手上的刻名。",
				"归还单就在这儿。刻名和借用日期，都跟那把扳手对得上。"],
			["秦姨住处", "最后保管人", "请最后保管人也看看借用单，交接的细节只有他能确认。",
				"刻名和交接日期都对。这道修补痕我也认得，就是交到我手里的那一把。"],
			["秦姨住处", "最后保管人", "工具归还单已经核实，可以向最后保管人取回原物。",
				"交%s，就把这把刻名扳手交给你。"],
		],
	},
}


static func evidence(quest_id: String, view: Dictionary) -> Dictionary:
	match quest_id:
		"MG01": return view.get("whistle", {})
		"MG02": return view.get("scarf", {})
		_: return view.get("later_evidence", {}).get(quest_id, {})


static func cost(quest_id: String, entry: Dictionary) -> Dictionary:
	match quest_id:
		"MG01": return {"copper": int(entry.get("price", 0))}
		"MG02": return {"fiber": int(entry.get("price", 0))}
		_: return entry.get("cost", {})


static func cost_text(fee: Dictionary) -> String:
	var parts: PackedStringArray = []
	for resource in fee:
		if int(fee[resource]) > 0:
			parts.append("%d %s" % [int(fee[resource]), RESOURCES.get(resource, resource)])
	return "、".join(parts)


static func collection_text(entry: Dictionary, quest_id: String) -> String:
	var receipt: Dictionary = entry.get("collection", {})
	if receipt.is_empty():
		return "已取回原物 · 已入任务物品"
	var fee: Dictionary = {"copper": receipt.copper} if quest_id == "MG01" else receipt.get("paid", {})
	var verb := "修缮取回" if quest_id == "MG01" else "取回"
	if receipt.get("source") == "field":
		return "第 %d 日从%s取回 · 定位时已付 %s" % [int(receipt.day), entry.field.site_name, cost_text(fee)]
	return "第 %d 日%s%s" % [int(receipt.day), verb, " · 支付 " + cost_text(fee) if not fee.is_empty() else ""]


static func build_scene(quest_id: String, stage: String, view: Dictionary, replay := false) -> Dictionary:
	var entry := evidence(quest_id, view)
	if not QUESTS.has(quest_id) or entry.is_empty() or entry.get("stage") != stage:
		return {}
	var script: Dictionary = QUESTS[quest_id]
	var archived: bool = view.get("chapter", {}).get("archived", false)
	var lines: Array[Dictionary] = []
	var choices: Array[Dictionary] = []
	var after_lines: Array[Dictionary] = []
	if replay:
		if stage not in ["done", "field"]:
			return {}
		for past: String in ["record", "witness"]:
			if not str(entry.get(past, "")).is_empty():
				lines.append_array(_stage_lines(quest_id, past, entry, archived))
		if entry.get("collection", {}).get("source") == "field":
			var text := "%s已取走。" % script.item
			if quest_id == "MG01":
				text = "寄存柜已经空了。铜哨已收进任务物品。"
			elif quest_id == "MG02":
				text = "缝补红围巾已经取走，旧织坊的柜子空了。"
			lines.append(_line(entry.field.region_name + " · " + entry.field.site_name, "沈砚", text + collection_text(entry, quest_id)))
		elif stage == "done" and not entry.get("collection", {}).is_empty():
			lines.append_array(_stage_lines(quest_id, "collect", entry, archived))
			lines.append_array(_handoff(quest_id, archived))
			if quest_id == "MG01":
				lines.append(_line("断誓堡垒 · 旧岗亭", "沈砚", "寄存柜已经空了。修钟匠代领的那枚铜哨，已经交到我们手里。"))
			elif quest_id == "MG02":
				lines.append(_line("回声林海 · 旧织坊", "沈砚", "缝补红围巾已经取走，旧织坊的柜子空了。"))
		else:
			var text: String = entry.get("field_location", "这件原物已登记为现场自取。")
			if stage == "done":
				text = "这件原物已经从现场取回，记入了任务物品。"
			lines.append(_line("暮汀 · 旧档案", "沈砚", text))
	elif stage == "field":
		var field: Dictionary = entry.field
		var registration: Dictionary = field.registration
		var home: Array = script.scenes[2]
		var site: String = field.region_name + " · " + field.site_name
		var fee := registration.duplicate()
		fee.erase("day")
		lines.append(_line("暮汀 · " + str(home[0]), home[1], "%s 第 %d 日已付 %s，取回地点已经登记。" % [
			_field_directions(quest_id, field), int(registration.day), cost_text(fee)]))
		if not field.last_attempt.is_empty():
			lines.append(_line(site, "沈砚", "上次调查未取到%s。原物仍在%s，重试无需再付定位费。" % [script.item, field.site_name]))
		if quest_id == "MG01":
			lines.append(_line(site, "沈砚", AdoStory.UI["TIP.WHISTLE_FIELD"]))
		elif quest_id == "MG02":
			lines.append(_line(site, "沈砚", SevStory.UI["TIP.SCARF_FIELD"]))
		lines.append(_line(site, "沈砚", _investigation_quote(field.quote, script.item)))
		choices.append(_choice("带队前往" + str(field.site_name), "recover", ["start", quest_id, "CONFIRM"], true, field.start_blocker))
		choices.append(_choice("暂且搁置"))
	elif stage in STAGES:
		lines = _stage_lines(quest_id, stage, entry, archived)
		var label: String = script.action[STAGES.find(stage)]
		var args := [quest_id, stage]
		var hint := ""
		if stage == "collect":
			label += " · " + cost_text(cost(quest_id, entry))
			args.append("CONFIRM")
			var missing: Dictionary
			match quest_id:
				"MG01":
					var copper := int(view.get("resources", {}).get("copper", view.get("town_roster", {}).get("copper", 0)))
					missing = {"copper": int(entry.price) - copper}
				"MG02": missing = {"fiber": int(entry.short)}
				_: missing = entry.get("short", {})
			var short_text := cost_text(missing)
			if not short_text.is_empty():
				hint = "还缺 " + short_text
			after_lines = _handoff(quest_id, archived)
		choices.append(_choice(label, "quest", args, true, hint))
		if stage == "collect":
			match quest_id:
				"MG01": choices[0].label = AdoStory.UI["BTN.WHISTLE_CLAIM"] % int(entry.price) + " · 城镇代领"
				"MG02": choices[0].label = SevStory.UI["BTN.SCARF_CLAIM"] + " · " + cost_text(cost(quest_id, entry))
				_: choices[0].label = "城镇代领 · " + label
			var field: Dictionary = entry.field
			var home: Array = script.scenes[2]
			lines.append(_line("暮汀 · " + str(home[0]), home[1], _field_directions(quest_id, field) + "\n" + _investigation_quote(field.quote, script.item)))
			choices.append(_choice("现场自取 · 付 %s 锁定%s" % [cost_text(cost(quest_id, entry)), field.site_name], "clue",
				["locate", quest_id, "CONFIRM"], false, field.locate_blocker))
		choices.append(_choice("暂且搁置"))
	else:
		return {}
	return {"title": script.title, "lines": lines, "choices": choices, "after_lines": after_lines}


static func _field_directions(quest_id: String, field: Dictionary) -> String:
	if quest_id == "MG04":
		return "按归还单去%s的%s，刻名扳手仍在柜内。" % [field.region_name, field.site_name]
	return field.statement


static func _investigation_quote(quote: Dictionary, item: String) -> String:
	return "出发需 %d 份补给，调查 %d 战、%d 个行动日，预计第 %d 日归城结算。胜利带回%s，撤退或败战可再来。" % [
		int(quote.supply), int(quote.battles), int(quote.days), int(quote.settles_on), item]


static func _stage_lines(quest_id: String, stage: String, entry: Dictionary, archived: bool) -> Array[Dictionary]:
	var scene: Array = QUESTS[quest_id].scenes[STAGES.find(stage)]
	var location := "暮汀 · " + str(scene[0])
	var speaker: String = scene[1]
	var text: String = scene[3]
	if stage == "collect":
		var receipt: Dictionary = entry.get("collection", {})
		var fee: Dictionary = cost(quest_id, entry)
		if not receipt.is_empty():
			fee = {"copper": receipt.copper} if quest_id == "MG01" else receipt.get("paid", fee)
		text = text % cost_text(fee)
	elif quest_id == "MG01" and stage == "witness":
		text = text % ("阿铎" if archived else "持哨人")
	var lines: Array[Dictionary] = [_line(location, "沈砚", scene[2])]
	if quest_id == "MG01" and stage in ["record", "collect"]:
		var quote := ChapterCopy.CLOCKMAKER_NO_TESTIMONY if stage == "record" else ChapterCopy.CLOCKMAKER_VERIFIED
		lines.append(_line(location, speaker, _clockmaker_quote(quote, archived)))
	if quest_id == "MG02" and stage == "record":
		lines.append(_line(location, speaker, "赛芙那丫头嫌林子里风硬，围巾挂破了三次都是我替她补的。"))
		lines.append(_line(location, speaker, "最后一次寄存在回声林海的旧织坊里，说等探完路自己来取——结果这一等，针脚都快落灰了。"))
	elif quest_id == "MG02" and stage == "witness":
		lines.append(_line(location, "秦姨", "朝内的三处针脚是我补的。你看看认领单，再听听当时在场的人怎么说。"))
	lines.append(_line(location, speaker, text))
	return lines


static func _handoff(quest_id: String, archived: bool) -> Array[Dictionary]:
	var scene: Array = QUESTS[quest_id].scenes[2]
	var location := "暮汀 · " + str(scene[0])
	var text := "收好了。交到你手里的，就是登记过的那件原物。"
	if quest_id == "MG01":
		text = _clockmaker_quote(ChapterCopy.CLOCKMAKER_ACQUIRED, archived)
	return [_line(location, scene[1], text),
		_line(location, "沈砚", "%s收进任务物品了。" % QUESTS[quest_id].item)]


static func _clockmaker_quote(text: String, archived: bool) -> String:
	var quote := text.get_slice("「", 1).trim_suffix("」")
	return quote if archived else quote.replace("阿铎", "持哨人")


static func _line(location: String, speaker: String, text: String) -> Dictionary:
	return {"location": location, "speaker": speaker, "portrait": "", "text": text}


static func _choice(label: String, command := "close", args: Array = [], primary := false, hint := "") -> Dictionary:
	return {"label": label, "command": command, "args": args, "enabled": hint.is_empty(),
		"primary": primary, "hint": hint}
