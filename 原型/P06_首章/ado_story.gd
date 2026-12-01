extends VBoxContainer

# Shared ST-201 copy. Keys match the approved DLG.* and UI.S201.* entries.
const STORY := {
	"ST201.HUNT_DEPART": [
		"苇灯湿地的泥水刚漫过靴底，北面已经看得见断誓堡垒塌了一半的石垛。风从破箭口里钻出来，带着铁锈和陈年硝烟味。",
		"你摸了摸怀里的旧名册抄页——这趟的终点，就在那堵墙后面。",
	],
	"ST201.PRE_BATTLE_SENSE": [
		"铁闸内侧的风忽然收紧。重盾砸进青砖的闷响还在回荡，一道漆黑高大的身影已堵死内院通道。",
		"举盾前，他的左手拇指无意识地摩挲了两下腰间空荡荡的铜哨挂环，随后缓缓抬头盯住队伍后方的你。",
	],
	"MG01.TAUNT_START": [
		"阿铎：「盾还在，墙还没塌，可吹哨的混蛋早跑没影了！躲在后头指手画脚的家伙——今天别想再留着我们垫背！」",
	],
	"MG01.W1_70": [
		"阿铎：「号令已经吹完，为什么只有你走回北门？」",
		"你（扬手亮出裂口铜哨）：「号令不是让你等死。哨口出征前就吹裂了——那道缺口把回撤的第二声截断了。」",
	],
	"MG01.W1_SKIP": [
		"你把铜哨收回怀里，抬手稳住前排阵线。阿铎冷哼一声，重盾横拍地面，战阵再度合拢。",
	],
	"MG01.W2_35": [
		"你：「这一段我没有完整记忆。你可以不信我，先确认这声破音和门后的名单。」",
		"阿铎（呼吸一滞，指节发白）：「……我记得那半声了。可我替你守过的路，不会因此变得没有死人。」",
	],
	"MG01.W2_SKIP": [
		"阿铎眼底闪过一丝迟疑，随即被铁甲般的戾气盖过：「少拿半截旧话拖延——先过我这面盾再说！」",
	],
	"MG01.POST_WIN_AWAKEN": [
		"你走到单膝跪地的阿铎身前，将裂口铜哨放在盾沿，抬手指向铁闸内侧。「看门后。」青石泥浆里嵌着一串干涸靴印，脚尖全朝敌阵。",
		"「老队长借你吹裂的哨子吹完撤退令，把哨塞回旧岗亭编号格，自己没有走。」",
		"阿铎抓起铜哨用力一吹，沙哑破音在空堡里回荡。他闭上眼，漆黑戾气如潮褪去；再睁眼时目光清明，直勾勾钉在你脸上。",
		"「哨子是真的，门后的反向脚印也是真的。……可当年吹哨断后的人，已经死在那儿了。顶着他一身习惯来替他平反的——你到底是谁？」",
	],
	"MG01.POST_WIN_NORMAL": [
		"重盾脱手倾倒，黑影在穿堂风里缓缓散开。最后一缕残响消逝前，阿铎的手指仍虚虚勾在腰间空挂环上，像在等一件没递到眼前的旧物。",
		"内院通路空了出来——先带队安全归城通过「旧档案」提交报告，日后补齐铜哨与证词再回来追忆。",
	],
	"ST201.RETURN_WIN_AWAKEN": [
		"暮汀北门的油灯迎面亮起。阿铎最后那句质问仍压在耳边，像一块怎么也捂不热的冷铁。你收好断誓堡垒的战报，去「旧档案」交存。",
	],
	"ST201.RETURN_WIN_UNAWAKEN": [
		"队伍带着泥尘跨进暮汀北门。断誓堡垒的守誓将已经击退，只是他临散前反复摩挲的那个空挂环始终没能解开。",
		"先通过「旧档案」交存前线报告，日后再找齐裂口铜哨与证词补做追忆。",
	],
	"ST201.RETURN_ABORT": [
		"灰雾重新合拢在北门外。断誓堡垒的铁闸依然紧闭，主堡驻地里的重盾还未真正倒下——先整备伤员与补给，改日再战。",
	],
	"ST201.REPORT_FIRST_AWAKEN": [
		"沈砚接过断誓堡垒战报，盯着纸末关于门后反向脚印与裂口铜哨的记录，许久才落印入档：「冤案洗清了，阿铎也认出了旧哨。」",
		"「按规矩，这枚应召印和《守誓回斩》交给你收好。他问你的那句话……先记在心里，等另一处的消息回来再说。」",
	],
	"ST201.REPORT_FIRST_UNAWAKEN": [
		"沈砚核完断誓堡垒战报，在册页上盖下首交印：「主堡驻地已经打通，这枚应召印和《守誓回斩》照旧发给你。」",
		"「不过阿铎临散前的旧结还没解开——等凑齐裂口铜哨和镇民证词，记得在「旧档案」追忆处把当年的话对清楚。」",
	],
	"ST201.REPORT_REPLAY_AWAKEN": [
		"沈砚翻开归档的断誓堡垒卷宗：「阿铎那桩旧案与首交奖励都已结清，随时可以翻看记录。」",
	],
	"ST201.REPORT_REPLAY_NORMAL": [
		"沈砚点了点卷宗边角：「首交报告与奖励已经结清。若想解开阿铎的旧结，补齐裂口铜哨与证词后在「旧档案」追忆即可。」",
	],
	"MG01.RECALL_INTRO": [
		"你把裂口铜哨和核实过的证词单一同摆在案前。灯影微微一晃，断誓堡垒的穿堂风仿佛再度掠过耳畔。",
		"那个始终按着空挂环的身影，在残响里重新抬起了头。",
	],
	"MG01.RECALL_COMPLETE": [
		"残响彻底散去，铜哨静静躺在灯下。阿铎终于记起了门后的真相，也把那句悬而未决的质问留给了你。",
		"旧忆已明，这次他不再被错改的怨恨困在残墙里。",
	],
	"MG01.RECALL_REPLAY": [
		"灯下的裂口铜哨已经不再发颤。断誓堡垒那段旧誓与反向脚印都已核清，此处仅保留回看记录。",
	],
}
const FORTRESS_AMBIENCE := "残墙背阴处还结着霜，铁闸被风推得吱呀一响，像一声没叹完的气。"
const UI := {
	"HUD.GOAL_UNLOCKED": "当前目标：整备出发，前往断誓堡垒讨伐守誓将",
	"HUD.GOAL_DONE": "断誓堡垒已交档：还缺回声林海报告完成第二章",
	"BTN.HUNT_MG01": "讨伐断誓堡垒",
	"DLG.HUNT_DEPART": "前往「苇灯湿地→断誓堡垒」将扣 %d 份补给，锁定队伍与携行。终点将迎战守誓将·阿铎，是否确认出发？",
	"BTN.WHISTLE_CLAIM": "领取裂口铜哨（%d 铜）",
	"TIP.WHISTLE_FIELD": "旧岗亭内藏有裂口铜哨，在此战胜守卫并安全归城即可取回。",
	"TIP.WHISTLE_SHARED": "裂口铜哨为任务原物，不可出售或消耗；城镇代领与旧岗亭取回共用同一来源。",
	"HUD.BOSS_PREVIEW": "守誓将·阿铎｜三阶段换招｜护卫：甲环卫、锁矛行军者",
	"HUD.PHASE_SHIFT": "守誓将换阵（%d%%）：招式切换，请留意新预警",
	"DLG.W1_PROMPT": "战斗已暂停（不刷冷却与护盾，不可换阵）。阿铎质问你为何独返北门，是否出示裂口铜哨回应？",
	"BTN.W1_SHOW": "出示裂口铜哨",
	"BTN.W1_SKIP": "跳过，继续战斗",
	"DLG.W2_PROMPT": "战斗已暂停。阿铎执念出现松动，是否如实说明记忆断裂，将哨声与名单交由他自行确认？",
	"BTN.W2_CONFIRM": "交由他确认",
	"BTN.W2_SKIP": "跳过，继续战斗",
	"TIP.WINDOW_LOCKED": "未齐备铜哨与证词，暂无法唤醒；战后可经「旧档案」追忆。",
	"HUD.DEFEAT_NO_AWAKEN": "已击败守誓将，旧忆未明；归城交报告后可经「旧档案」追忆。",
	"HUD.RETURN_FAIL": "断誓堡垒讨伐未完成，守誓将仍盘踞主堡，请整备后再战。",
	"BTN.RECALL_START": "凭铜哨和证词开始追忆",
	"DLG.RECALL_DONE": "阿铎旧忆已明，断誓堡垒的旧誓已经解开。本次追忆不刷新战斗，也不重复发放首交奖励。",
	"TIP.RECALL_REPLAY": "当前仅作回看。已提交的追忆记录会保留。",
}

var _pages := PackedStringArray()
var _page := 0
var _body := Label.new()
var _controls := HBoxContainer.new()
var _previous := Button.new()
var _counter := Label.new()
var _next := Button.new()


func _init() -> void:
	add_theme_constant_override("separation", 4)
	_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body.add_theme_color_override("font_color", Color("e9dbc0"))
	add_child(_body)
	add_child(_controls)
	_previous.text = "上一段"
	_next.text = "下一段"
	for control: Control in [_previous, _counter, _next]:
		_controls.add_child(control)
	_previous.pressed.connect(_turn.bind(-1))
	_next.pressed.connect(_turn.bind(1))


func present(pages: PackedStringArray, large: bool) -> void:
	if pages != _pages:
		_pages = pages
		_page = 0
	visible = not pages.is_empty()
	if visible:
		_body.add_theme_font_size_override("font_size", 22 if large else 17)
		_turn(0)


func _turn(offset: int) -> void:
	_page = clampi(_page + offset, 0, _pages.size() - 1)
	_body.text = _pages[_page]
	_controls.visible = _pages.size() > 1
	_counter.text = "%d / %d" % [_page + 1, _pages.size()]
	_previous.disabled = _page == 0
	_next.disabled = _page == _pages.size() - 1
