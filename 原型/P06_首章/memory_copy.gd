extends RefCounted

const Ado := preload("res://ado_story.gd")
const Sev := preload("res://sev_story.gd")


static func supported(id: String) -> bool:
	return id in ["MG01", "MG02"]


static func pages(key: String) -> Array:
	return Sev.STORY[key] if Sev.STORY.has(key) else Ado.STORY[key]


static func stage(id: String) -> String:
	return "ST202" if id == "MG02" else "ST201"


static func ui(id: String, key: String) -> String:
	return Sev.UI[key] if id == "MG02" else Ado.UI[key]


static func phase_notice(id: String, phase: int) -> String:
	if id == "MG02":
		return Sev.UI["HUD.PHASE_SHIFT"] if phase == 2 else "猎迹将死追：林海箭网收紧（35%）"
	return Ado.UI["HUD.PHASE_SHIFT"] % (70 if phase == 2 else 35)
