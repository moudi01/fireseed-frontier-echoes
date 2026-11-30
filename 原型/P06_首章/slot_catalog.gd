extends RefCounted

static var _names := RegEx.create_from_string("^[A-Za-z0-9_-]{1,80}$")


static func valid_name(name: String) -> bool:
	return _names.search(name) != null


static func list_slots(data_dir: String) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	var directory := DirAccess.open(data_dir.path_join("runs"))
	if directory == null:
		return rows
	for name in directory.get_directories():
		if not valid_name(name) or directory.is_link(name):
			continue
		var path := directory.get_current_dir().path_join(name)
		var save := path.path_join("save.json")
		var primary := FileAccess.file_exists(save)
		var backup := FileAccess.file_exists(save + ".bak")
		if primary or backup or FileAccess.file_exists(path.path_join("ledger.json")):
			var source := save if primary else save + ".bak"
			var latest := FileAccess.get_modified_time(source) if FileAccess.file_exists(source) else 0
			var meta := _read_summary(source)
			rows.append({
				"name": name, "primary": primary, "backup": backup, "modified": latest,
				"title": _slot_title(name, meta), "detail": _slot_detail(meta, latest),
			})
	rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return a.name < b.name if a.modified == b.modified else a.modified > b.modified)
	return rows


static func _read_summary(path: String) -> Dictionary:
	if path.is_empty() or not FileAccess.file_exists(path):
		return {}
	var raw := FileAccess.get_file_as_string(path)
	if raw.is_empty():
		return {}
	var parsed: Variant = JSON.parse_string(raw)
	if not parsed is Dictionary:
		return {}
	var state: Dictionary = parsed
	return {
		"day": int(state.get("day", 0)),
		"phase": str(state.get("phase", "")),
		"region": str(state.get("region", "")),
		"site": str(state.get("site", "")),
	}


static func _slot_title(name: String, meta: Dictionary) -> String:
	if meta.is_empty():
		return _short_slot_id(name)
	var day := int(meta.get("day", 0))
	var phase := str(meta.get("phase", ""))
	var region := _region_label(str(meta.get("region", "")))
	var place := "暮汀"
	match phase:
		"TOWN": place = "暮汀"
		"EXPLORE": place = region if not region.is_empty() else "野外远征"
		"BATTLE": place = (region + " · 战斗中") if not region.is_empty() else "战斗中"
		"RETURNED": place = "归城结算"
		"FAILED": place = "远征受挫"
		"MISSING_SEARCH": place = "搜救行动"
		"FINAL_CHOICE", "FINAL_REGROUP": place = "终局整备"
		"FINISHED", "FIN_C": place = "结局档案"
		_: place = region if not region.is_empty() else "暮汀"
	return "第 %d 日 · %s" % [day, place]


static func _slot_detail(meta: Dictionary, modified: int) -> String:
	var parts: PackedStringArray = []
	if modified > 0:
		var dt := Time.get_datetime_dict_from_unix_time(modified)
		parts.append("%04d-%02d-%02d %02d:%02d" % [dt.year, dt.month, dt.day, dt.hour, dt.minute])
	var phase_label := str({
		"TOWN": "城镇整备", "EXPLORE": "野外探索", "BATTLE": "战斗中",
		"RETURNED": "远征结算", "FAILED": "远征撤离", "MISSING_SEARCH": "搜救行动",
	}.get(str(meta.get("phase", "")), ""))
	if not phase_label.is_empty():
		parts.append(phase_label)
	return " · ".join(parts)


static func _short_slot_id(name: String) -> String:
	if name.length() <= 18:
		return name
	return name.left(12) + "…" + name.right(4)


static func _region_label(region_id: String) -> String:
	return {
		"RG01": "灰栎边道", "RG02": "短暂堡垒", "RG03": "湿林古径",
		"RG04": "潮泽浅湾", "RG05": "铁堰旧道", "RG06": "双翼断崖",
		"RG07": "镜庭旧廊", "RG08": "盐渡高台", "RG09": "炉渡旧桥",
	}.get(region_id, "")


static func new_name() -> String:
	var date := Time.get_date_string_from_system().replace("-", "")
	return "run-%s-%s" % [date, Crypto.new().generate_random_bytes(12).hex_encode()]
