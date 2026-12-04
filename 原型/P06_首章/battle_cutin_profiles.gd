extends RefCounted

# Each actor takes one optional art resource. Use eye_crop for a 3.5:1 image,
# or rgba for a transparent bust. An empty path uses the actor's silhouette.
const PLACEHOLDER := {"path": "", "mode": "eye_crop"}
const ACTORS := {
	"H01": {
		"name": "洛恩", "side": "player", "accent": Color("d8a96b"), "silhouette": "guard",
		"moves": {"H01-A": "合壁", "H01-B": "截锋"},
		"lines": {"H01-A": "都往后靠！", "H01-B": "给我打住！"},
	},
	"H02": {
		"name": "米拉", "side": "player", "accent": Color("d7c993"), "silhouette": "hood",
		"moves": {"H02-A": "破影箭", "H02-B": "贯林箭"},
	},
	"H03": {
		"name": "莉安", "side": "player", "accent": Color("a6cf9e"), "silhouette": "hood",
		"moves": {"H03-A": "回暖", "H03-B": "归队之光"},
		"lines": {"H03-A": "忍一下。", "H03-B": "别闭眼。"},
	},
	"H04": {
		"name": "薇拉", "side": "player", "accent": Color("bbc393"), "silhouette": "hood",
		"moves": {"H04-A": "荆矢", "H04-B": "回哨"},
	},
	"H05": {
		"name": "赫铎", "side": "player", "accent": Color("ddb08d"), "silhouette": "guard",
		"moves": {"H05-A": "断棱", "H05-B": "百炼架势"},
	},
	"H06": {
		"name": "赛琳", "side": "player", "accent": Color("adc9ed"), "silhouette": "star",
		"moves": {"H06-A": "定星", "H06-B": "坠星"},
		"lines": {"H06-A": "别动。", "H06-B": "落点到了。"},
	},
	"H07": {
		"name": "陆衡", "side": "player", "accent": Color("d9be8b"), "silhouette": "guard",
		"moves": {"CMD-A": "指定突破", "CMD-B": "齐发号令"},
	},
	"H08": {
		"name": "陶岑", "side": "player", "accent": Color("b9c1a3"), "silhouette": "guard",
		"moves": {"H08-A": "牵引接应", "H08-B": "搭手护持"},
	},
	"H09": {
		"name": "闻笺", "side": "player", "accent": Color("d1b9e4"), "silhouette": "star",
		"moves": {"H09-A": "并签", "H09-B": "断契击"},
	},
	"H10": {
		"name": "阮钧", "side": "player", "accent": Color("deb69a"), "silhouette": "guard",
		"moves": {"H10-A": "震地落锤", "H10-B": "封口锤"},
	},
	"H11": {
		"name": "祁岚", "side": "player", "accent": Color("b4c8cd"), "silhouette": "hood",
		"moves": {"H11-A": "遁影追命", "H11-B": "飞刃闪身"},
	},
	"H12": {
		"name": "殷砚", "side": "player", "accent": Color("efac89"), "silhouette": "star",
		"moves": {"H12-A": "定炉法阵", "H12-B": "流星火雨"},
	},
	"MG01": {
		"name": "阿铎", "side": "enemy", "accent": Color("e6b68f"), "silhouette": "crown",
		"portrait": {"path": "res://assets/fortress/ado_hud.png", "mode": "eye_crop"},
		"moves": {"MG01-A": "断誓横阵", "MG01-B": "留守壁垒", "MG01-C": "归队点名"},
		"lines": {"MG01-A": "先过我这面盾再说！", "MG01-B": "盾还在，墙还没塌。", "MG01-C": "号令已经吹完。"},
	},
	"MG02": {
		"name": "猎迹将·赛芙", "side": "enemy", "accent": Color("d8afca"), "silhouette": "hood",
		"moves": {"MG02-A": "假路连射", "MG02-B": "镜后追问", "MG02-C": "遮伤披缚"},
	},
	"MG03": {
		"name": "缄忆将·伊蕾", "side": "enemy", "accent": Color("bbcbe8"), "silhouette": "hood",
		"moves": {"MG03-A": "失名诵读", "MG03-B": "空页守护", "MG03-C": "抹名针"},
	},
	"MG04": {
		"name": "铸律将·赫岚", "side": "enemy", "accent": Color("edb79b"), "silhouette": "guard",
		"moves": {"MG04-A": "重铸裁线", "MG04-B": "铸律封壳", "MG04-C": "回程反接"},
	},
	"DEMON": {
		"name": "初生魔王", "side": "enemy", "accent": Color("e6a59b"), "silhouette": "crown",
		"moves": {"DEMON-A": "临摹号令", "DEMON-B": "样本回声", "DEMON-C": "未解之问", "DEMON-D": "见证崩流"},
	},
}


static func for_release(actor: Dictionary, move: String) -> Dictionary:
	var kind := str(actor.get("kind", ""))
	var profile: Dictionary = ACTORS.get(kind, {})
	if profile.is_empty() or actor.get("side") != profile.side or not profile.moves.has(move):
		return {}
	return {
		"kind": kind, "character": profile.name, "side": profile.side, "move": move,
		"skill": profile.moves[move], "line": profile.get("lines", {}).get(move, ""), "accent": profile.accent,
		"silhouette": profile.silhouette, "portrait": profile.get("portrait", PLACEHOLDER),
	}
