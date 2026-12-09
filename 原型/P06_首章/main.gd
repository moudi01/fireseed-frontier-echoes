extends Control

const Pipe = preload("res://pipe_client.gd")
const SlotCatalog = preload("res://slot_catalog.gd")
const ENTRY_META := &"p06_player_entry"
const PRODUCT_TITLE := "火种计划 · 边境回响"
const FIRST_EXPEDITION_REFERENCE := """出发
在暮汀接受委任后，确认补给、出征和战斗 Cost，安排上阵队员与站位，再从北门出发。

林道首战
沿灰栎边道走到林道接敌。先查看实际敌阵和蓝色部署格，再开战。途中获得物先记入本趟行囊。

远眺点 D
抵达远眺点，选择「观察并记录」。走过地点或只看远眺图都不会留下侦路记录。

根口目标战
到根口查看当前敌阵、布阵与预警，赢下第二战。可先查看战后的实际记录和行囊。

安全归城与交档
两战胜利并记录 D 点观察后，沿归路安全归城，才会交付侦路调查。城内在「旧档案」找许苇核对旧日志，再交存调查与旧名册。"""
const Board = preload("res://hex_board.gd")
const ArchivePage = preload("res://archive_page.gd")
const MemoryPauseCard = preload("res://memory_pause_card.gd")
const Cutscenes := preload("res://cutscene_catalog.gd")
const CutscenePlayer := preload("res://cutscene_player.gd")
const OpeningArt = preload("res://opening_art.gd")
const OpeningDialogue := preload("res://opening_dialogue.gd")
const SceneTransition := preload("res://scene_transition.gd")
const TownPresentation := preload("res://town_presentation.gd")
const ExplorePresentation := preload("res://explore_presentation.gd")
const ExploreEventScripts := preload("res://explore_event_scripts.gd")
const EXPLORE_KEYS := {
	KEY_W: Vector2.UP, KEY_UP: Vector2.UP, KEY_S: Vector2.DOWN, KEY_DOWN: Vector2.DOWN,
	KEY_A: Vector2.LEFT, KEY_LEFT: Vector2.LEFT, KEY_D: Vector2.RIGHT, KEY_RIGHT: Vector2.RIGHT,
}
const TownEventDialogue := preload("res://town_event_dialogue.gd")
const TownQuestScripts := preload("res://town_quest_scripts.gd")
const TownRosterRow := preload("res://town_roster_row.gd")
const TownSpotlight := preload("res://town_spotlight.gd")
const TownText := preload("res://town_text.gd")
const DialogueInk := preload("res://dialogue_ink.gdshader")
const SearchChart = preload("res://search_chart.gd")
const CombatTile = preload("res://combat_tile.gd")
const CombatLog = preload("res://combat_log.gd")
const ADO_HUD_PORTRAIT = preload("res://assets/fortress/ado_hud.png")
const INK := Color("e9dbc0")
const MUTED := Color("beac93")
const GOLD := Color("e7bd75")
const ALERT := Color("f7ac8e")
const PLACES := {"I": "入口", "A": "林道接敌", "B_SUPPORT": "护运站", "B_MATERIAL": "材料匣", "C": "歇脚点", "D": "远眺点", "G": "根口", "X": "归路"}
const STANCES := {"advance": "推进", "hold": "固守", "flank": "包抄", "evade": "避险"}
const PANEL_LARGE_TEXT := {15: 20, 16: 22, 17: 23, 18: 24, 19: 26, 23: 30, 24: 31, 26: 33}
const GEAR_SLOTS := {"weapon": "武器", "armor": "护甲"}
const GEAR_STATS := {"hp": "生命上限", "physical_attack": "物攻", "magic_attack": "魔攻",
	"healing_power": "治疗强度", "physical_defense": "物防", "magic_defense": "魔防"}
const MemoryCopy := preload("res://memory_copy.gd")
const SevStory := preload("res://sev_story.gd")
const AdoStory := preload("res://ado_story.gd")
const ADO_MOVE_NAMES := {"MG01-A": "断誓横阵", "MG01-B": "留守壁垒", "MG01-C": "归队点名"}
const ADO_CHAPTER_REPORT_RECEIPT := "fact-ST-201,CH2_COMPLETE"
const ADO_REPORT_COPY := {
	"UI.S201.HUD.RETURN_WIN": {
		"short": "已击败守誓将·阿铎，请通过「旧档案」提交前线报告。",
		"details": "已击败断誓堡垒守誓将·阿铎并安全归城。通过「旧档案」提交首份报告可领应召印×1与《守誓回斩》%s",
	},
	"UI.S201.HUD.GOAL_REPORT": "当前目标：通过「旧档案」提交断誓堡垒报告",
	"UI.S201.HUD.GOAL_RECALL": "可选追忆：补齐铜哨与证词，在「旧档案」追忆阿铎",
	"UI.S201.BTN.SUBMIT_REPORT": "交存守誓将·阿铎讨伐报告",
	"UI.S201.DLG.FIRST_REWARD": "断誓堡垒首份报告已交存：获应召印×1、《守誓回斩》×1（解锁20铜补购）。%s",
	"UI.S201.TIP.REPORT_REPLAY": "断誓堡垒报告已交存，当前仅作回看，不再发放奖励。",
	"UI.S201.ERR.RECALL_MISSING": "无法开启追忆（缺：%s）。请先补齐后再来。",
}
const ADO_CUES := {
	"MG01-A": preload("res://assets/fortress/audio/mg01-a.wav"),
	"MG01-B": preload("res://assets/fortress/audio/mg01-b.wav"),
	"MG01-C": preload("res://assets/fortress/audio/mg01-c.wav"),
	"whistle": preload("res://assets/fortress/audio/whistle.wav"),
}
const WARNING_CUE := preload("res://assets/fortress/audio/warning.wav")
const Soundscape = preload("res://p06_audio.gd")
const REASONS := {"SAFE_RETURN": "安全归城", "COMBAT_RETREAT": "追击后撤退", "DEFEAT": "战斗败北", "VICTORY": "胜利", "RETREAT": "撤退",
	"RESCUE_SUCCESS": "成功救回队员", "SEARCH_RETURN": "调查记录已带回", "LOCATION_CONFIRMED": "转运点已确认", "SEARCH_EXPIRED": "调查归城时已超过搜救期限"}
const WARNING_LEVEL_DB := -9.0
const CARGO_NAMES := {"copper": "铜", "crystal": "结晶", "iron": "铁料", "fiber": "木纤", "herb": "草药",
	"supply": "补给", "crystal_shard": "晶屑"}
const BOOK_STAGES := {"B": "基础", "I": "进阶", "E": "专精", "X": "专属"}
const BATTLE_PACES := ["慢速", "常速", "快速"]
const BATTLE_DELAYS := [Vector2(0.58, 0.96), Vector2(0.30, 0.68), Vector2(0.18, 0.56)]
const MEMORY_REPLY_SECONDS := 4.5

var client: Node
var board: Control
var actions: VBoxContainer
var area_title: Label
var warning: Label
var warning_footer: ScrollContainer
var _warning_plate: PanelContainer
var _frame: PanelContainer
var _side_panel: PanelContainer
var _explore_ui: ExplorePresentation
var _explore_walk_mode := false
var _explore_full_bleed := false
var _explore_panel := ""
var _explore_contact_wait := false
var _explore_contact_veil: ColorRect
var _explore_contact_tween: Tween
var _explore_waiting_site := ""
var _explore_queue := ""
var _explore_queued_site := ""
var _explore_queued_cell := Vector2i(999, 999)
var _explore_held: Array[int] = []
var _explore_vertical_anchor_x := NAN
var _explore_tap_direction := Vector2.ZERO
var _explore_tap_anchor := NAN
var _explore_aspect: Window.ContentScaleAspect
var _explore_event: TownEventDialogue
var _explore_event_scene: Dictionary = {}
var _explore_event_request: Dictionary = {}
var _explore_narrative_request: Dictionary = {}
var _ado_field_story := ""
var _explore_seen_narrative := {}
var _explore_postbattle_handoff_pending := ""
var _explore_postbattle_handoff_done := {}
var _last_rendered_phase := ""
var _explore_event_at := ""
var _explore_auto_narrative_enabled := true
var _explore_guide_enabled := true
var _explore_guide_skipped := false
var _explore_guide_map_done := false
var _explore_guide_interacted := false
var _explore_guide_contact_step := 0
var _explore_guide_battle_done := false
var _explore_guide_plan_dismissed := false
var _explore_guide_overlook_dismissed := false
var _explore_guide_active_step := ""
var _explore_spotlight: TownSpotlight
var _battle_guide_layer: CanvasLayer
var _battle_guide_card: Panel
var _battle_guide_speaker: Label
var _battle_guide_body: Label
var _battle_guide_ack: Button
var _battle_guide_skip: Button
var _contact_party_panel: Control
var _contact_fight_button: Button
var _explore_hold_chain := false
var _explore_hold_started_ms := 0
var _explore_last_walkto := false
var _explore_rendered_site := ""
var _explore_rendered_region := ""
var _town_ui: TownPresentation
var _town_event: TownEventDialogue
var _town_event_quest := ""
var _town_event_pending: Dictionary = {}
var _town_spotlight: TownSpotlight
var _town_guide_target_button: Button
var _town_guide_enabled := true
var _dismissed_town_guide_key := ""
var _town_guide_key := ""
var _town_guide_day := -1
var _town_guide_new_blocker := false
var _town_full_bleed := false
var _town_drawer_open := false
var _town_last_building := "muster"
var _town_restore_aspect := Window.CONTENT_SCALE_ASPECT_KEEP
var _town_panel_style: StyleBoxFlat
var _frame_stack: VBoxContainer
var _map_column: VBoxContainer
var _body: HBoxContainer
var _town_notes_scroll: ScrollContainer
var _town_notes: VBoxContainer
var _town_notice_timer: Timer
var _timed_town_notice := ""
var _town_prep_header: VBoxContainer
var _town_departure: VBoxContainer
var _field_style := false
var _field_frame: StyleBoxFlat
var _field_panel: StyleBoxFlat
var _standard_frame: StyleBoxFlat
var _standard_panel: StyleBoxFlat
var _field_toolbar: PanelContainer
var _battle_controls: HBoxContainer
var _subtitle_row: HBoxContainer
var _field_title_font: Font
var location: Label
const ChapterCopy := preload("res://first_chapter_copy.gd")

var _chapter_goal: Label
var _resource_bar: VBoxContainer
var _resource_totals: Label
var _material_totals: Label
var save_info: Label
var notice: Label
var _navigation_committed := false
var subtitles: Label
var _receipt_plate: PanelContainer
var _field_receipt_style: StyleBoxFlat
var _receipt_text: Label
var dialogue_next: Button
var dialogue_skip: Button
var audio: AudioStreamPlayer
var case_name := "rg01"
var _cutscene: CutscenePlayer
var _pending_cutscenes: Array[String] = []
var _cutscene_return_key := ""
var data_dir: String
var bundle: String
var model: Dictionary = {}
var view: Dictionary = {}
var selected_id := ""
var selected_cell := Vector2i(-999, -999)
var selected_facing := 0
var deployment_cells_open := false
var confirmation: Dictionary = {}
var seen_warnings: Dictionary = {}
var sound_count := 0
var ado_cues_seen: Dictionary = {}
var ado_sounds: Dictionary = {}
var ado_sound_counts: Dictionary = {}
var _receipt_sounds: Array[String] = []
var _soundscape: Node
var _audio_revision := -1
var _input_receipt_cue := ""
var save_version := -1
const DEFAULT_SETTINGS := {"音效": true, "音乐": true, "静音": false, "大字": false, "低动态": false,
	"战斗数字": true, "技能特写演出": true}
const DEFAULT_VOLUME := 100
var settings := DEFAULT_SETTINGS.duplicate()
var volume := DEFAULT_VOLUME
var settings_open := false
var _settings_overlay: SettingsOverlay
var _battle_menu: FieldQuickMenu
var _battle_menu_open := false
var _settings_focus_entered := false
var _settings_volume_dirty := false
var opened := false
var captions_open := false
var _asked_about_old_company := false
var town_tab := "chapter"
var _journal_read_key := ""
var _town_recruit_id := ""
var _town_inspection_section := ""
var _town_roster_drop_styles: Dictionary = {}
var _town_notice_error := ""
var _ordinary_route_profile := ""
var construction_project := ""
var finale_preview_open := false
var finale_executor_open := false
var finale_terms_open := false
var research_member_id := ""
var outfit_selection: Array[String] = []
var outfit_editing := false
var chapter_history_open := false
var _first_expedition_open := false
var _first_expedition_scroll := 0
var _archive_list_scroll := 0
var _archive_record_id := ""
var _clue_book_open := false
var _archive_page: ArchivePage
var remembrance_history_open := false
var remembrance_history_general := "MG01"
var field_gear_open := false
var field_books_open := false
var field_items_open := false
var _protection_panel := ""
var _protection_archive_open := false
var _letter_open := false
var _letter_history_open := false
var _letter_sources: Array[String] = []
var _letter_target := ""
var pouch_item := ""
var pouch_targets: Array[String] = []
var town_book_mode := "library"
var town_library_book := ""
var town_book_task := ""
var bookstore_stage := "B"
var bookstore_book := ""
var tactics_member_id := ""
var _book_swap_key := ""
var books_open := false
var _previewed_book: Dictionary = {}
var scarf_open := false
var _general_evidence_open := ""
var caption_index := 0
var _opening_art: OpeningArt
var _opening_dialogue: OpeningDialogue
var _opening_intro_active := false
var _opening_intro_finished := false
var _opening_history_open := false
var _opening_seen := 0
var _opening_cut_kind := SceneTransition.Kind.EMBER
var _opening_cut_sound_played := false
var _opening_full_bleed := false
var _opening_restore_aspect := Window.CONTENT_SCALE_ASPECT_KEEP
var _search_chart: SearchChart
var _overlook_open := false
var _overlook_mat := ColorRect.new()
var _overlook_picture := TextureRect.new()
var initial_snapshot := true
var command_buttons: Dictionary = {}
var ui_font: Font
var focus_key := ""
var profile_panels := false
var panel_timings: Array[Dictionary] = []
var _action_scroll: ScrollContainer
var _town_tab_bar: VBoxContainer
var _town_navigation: HFlowContainer
var _town_buttons: Dictionary = {}
var _combat_actions: VBoxContainer
var _general_actions: VBoxContainer
var _confirmation_actions: VBoxContainer
var _combat_buttons: Dictionary = {}
var _general_buttons: Dictionary = {}
var _confirmation_buttons: Dictionary = {}
var _confirmation_text: Label
var _battle_heading: Label
var _battle_plans: Label
var _battle_rescue: Label
var _battle_roster: VBoxContainer
var _enemy_heading: Label
var _ally_heading: Label
var _leaders: VBoxContainer
var _foes: GridContainer
var _allies: GridContainer
var _battle_rows: Dictionary = {}
var _battle_log_open := false
var _live_battle_log: CombatLog
var _battle_detail: Label
var _battle_inspected := ""
var _combatants: Dictionary = {}
var _live_impacts: Dictionary = {}
var _battle_timer: Timer
var _playback_battle := ""
var _playback_running := false
var _default_playback := true
var _committed_memory_window := ""
var _ado_first_report_receipt := ""
var _ado_recall_completed := false
var _sev_recall_completed := false
var _sev_first_report_receipt := ""
var _chapter_completion_story := ""
var _ado_combat_story: AdoStory
var _memory_reply := ""
var _new_warning := false
var _battle_pace := 1
var _window_was_minimized := false
var _close_after_save := false
var _returning_to_menu := false
var _main_menu := false
var _selecting_slot := false
var _slot_rows: Array[Dictionary] = []
var _selected_slot := ""
var _incompatible_slot := ""
const PlayerMenuPresentation := preload("res://player_menu_presentation.gd")
const SettingsOverlay := preload("res://settings_overlay.gd")
const FieldQuickMenu := preload("res://field_quick_menu.gd")
var _menu_presentation: PlayerMenuPresentation
var _menu_buttons: Dictionary = {}
var _menu_focus_entered := false
var _rejected_menu_save := ""
var _ending_archive_open := false
var _closing := false
var _restore_after_reconnect := false
var _logged_location: Array = []


var startup_timings := {}


func _ready() -> void:
	var ready_started := Time.get_ticks_usec()
	get_tree().auto_accept_quit = false
	if OS.has_feature("windows") and OS.has_feature("template"):
		get_window().title = PRODUCT_TITLE
	var base: String
	if OS.has_feature("template"):
		base = OS.get_executable_path().get_base_dir()
	else:
		base = ProjectSettings.globalize_path("res://build")
	bundle = base.path_join("sidecar")
	data_dir = base.path_join("data")
	var direct := false
	var smoke_mode := ""
	for item in OS.get_cmdline_user_args():
		if item.begins_with("--case="):
			case_name = item.trim_prefix("--case=")
			direct = true
		elif item.begins_with("--sidecar="):
			bundle = item.trim_prefix("--sidecar=")
		elif item.begins_with("--data="):
			data_dir = item.trim_prefix("--data=")
		elif item.begins_with("--smoke="):
			smoke_mode = item.trim_prefix("--smoke=")
			_default_playback = "--auto-combat-check" in OS.get_cmdline_user_args()
			direct = smoke_mode != "player-entry"
	var slot_mode := "legacy"
	if get_tree().has_meta(ENTRY_META):
		var selection: Dictionary = get_tree().get_meta(ENTRY_META)
		get_tree().remove_meta(ENTRY_META)
		slot_mode = selection.mode
		direct = true
		case_name = selection.name
		smoke_mode = ""
	_main_menu = not direct
	if direct and not SlotCatalog.valid_name(case_name):
		push_error("Invalid P06 session name")
		get_tree().quit(2)
		return
	var build_id := FileAccess.get_file_as_string(bundle.path_join("release-id.txt")).strip_edges() \
		if FileAccess.file_exists(bundle.path_join("release-id.txt")) else "unlabelled"
	print("P06 start build=%s pid=%d case=%s" % [build_id, OS.get_process_id(), "menu" if _main_menu else case_name])
	_load_settings()
	startup_timings["settings_usec"] = Time.get_ticks_usec() - ready_started
	if not _main_menu and DisplayServer.get_name() != "headless":
		# The stage connects its asset dispatcher when the board enters the tree.
		get_tree().process_frame.connect(_sync_window_minimize)
	var build_started := Time.get_ticks_usec()
	_build()
	startup_timings["ui_build_usec"] = Time.get_ticks_usec() - build_started
	if _main_menu:
		_build_player_menu()
		_render()
		if smoke_mode == "player-entry":
			var runner: Node = load("res://smoke.gd").new()
			add_child(runner)
			runner.start.call_deferred(self, smoke_mode)
		return
	_battle_timer = Timer.new()
	_battle_timer.one_shot = true
	add_child(_battle_timer)
	_battle_timer.timeout.connect(_advance_automatically)
	get_window().focus_entered.connect(_resume_visible_presentation)
	get_window().focus_exited.connect(_suspend_window_input)
	client = Pipe.new()
	add_child(client)
	_build_combat_actions()
	client.refreshed.connect(_refresh)
	client.notice.connect(_notice)
	client.busy_changed.connect(_busy)
	client.contact_model_hint.connect(board.stage.prefetch_contact_models)
	if slot_mode == "new":
		_start_opening_intro()
	client.boot(bundle, data_dir, case_name, slot_mode)
	startup_timings["ready_usec"] = Time.get_ticks_usec() - ready_started
	if not smoke_mode.is_empty():
		_explore_auto_narrative_enabled = false
		_explore_guide_enabled = false
		var test_script: Script = load("res://smoke.gd")
		if test_script == null or not test_script.can_instantiate():
			get_tree().quit(2)
			return
		var runner: Node = test_script.new()
		add_child(runner)
		runner.start(self, smoke_mode)


func _box(fill: String, edge: String, radius: int, padding: float) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(fill)
	style.border_color = Color(edge)
	style.set_border_width_all(1)
	style.set_corner_radius_all(radius)
	for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		style.set_content_margin(side, padding)
	return style


func _build_field_style() -> void:
	_field_frame = _box("1c1713", "3c3329", 0, 17)
	_field_panel = _box("241c17", "49382b", 4, 12)
	theme.set_type_variation("FieldButton", "Button")
	theme.set_stylebox("normal", "FieldButton", _box("332b22", "594b39", 2, 8))
	theme.set_stylebox("hover", "FieldButton", _box("4a3d2d", "947b58", 2, 8))
	theme.set_stylebox("pressed", "FieldButton", _box("544329", "c09c63", 2, 8))
	theme.set_stylebox("disabled", "FieldButton", _box("2b251f", "413830", 2, 8))
	theme.set_color("font_color", "FieldButton", Color("efe3ce"))
	for state in ["font_hover_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color"]:
		theme.set_color(state, "FieldButton", Color("fff6e5"))
	theme.set_color("font_disabled_color", "FieldButton", Color("9c8e7a"))
	theme.set_color("font_outline_color", "FieldButton", Color("0b080580"))
	theme.set_constant("outline_size", "FieldButton", 1)
	theme.set_type_variation("FieldPrimary", "FieldButton")
	theme.set_stylebox("normal", "FieldPrimary", _box("d8b982", "f1d499", 2, 9))
	theme.set_stylebox("hover", "FieldPrimary", _box("eed3a1", "ffebb9", 2, 9))
	theme.set_stylebox("pressed", "FieldPrimary", _box("c19c62", "f1d499", 2, 9))
	var focus := _box("00000000", "f4d492", 2, 8)
	focus.set_border_width_all(2)
	theme.set_stylebox("focus", "FieldButton", focus)
	var primary_focus := focus.duplicate() as StyleBoxFlat
	primary_focus.border_color = Color("72502d")
	primary_focus.set_border_width_all(3)
	theme.set_stylebox("focus", "FieldPrimary", primary_focus)
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
		theme.set_color(state, "FieldPrimary", Color("2b2118"))
	theme.set_constant("outline_size", "FieldPrimary", 0)
	theme.set_type_variation("FieldUnit", "FieldButton")
	var folio := _box("262119", "4e4132", 0, 6)
	folio.set_border_width_all(0)
	folio.set_border_width(SIDE_BOTTOM, 1)
	theme.set_stylebox("normal", "FieldUnit", folio)
	for type in ["CombatTile", "CombatLeader"]:
		theme.set_type_variation(type, "FieldButton")
		var leader: bool = type == "CombatLeader"
		theme.set_stylebox("normal", type, _box("38241c" if leader else "2e251d", "8a5940" if leader else "524033", 4, 3))
		theme.set_stylebox("hover", type, _box("443124", "a18154", 4, 3))
		theme.set_stylebox("pressed", type, _box("3b3327", "e3b878", 4, 3))
		theme.set_stylebox("hover_pressed", type, _box("443625", "e3b878", 4, 3))
	theme.set_type_variation("FieldScroll", "VScrollBar")
	var scroll_track := _box("00000000", "00000000", 1, 0)
	scroll_track.set_content_margin(SIDE_LEFT, 2)
	scroll_track.set_content_margin(SIDE_RIGHT, 2)
	theme.set_stylebox("scroll", "FieldScroll", scroll_track)
	theme.set_stylebox("scroll_focus", "FieldScroll", scroll_track)
	for state in ["grabber", "grabber_highlight", "grabber_pressed"]:
		var grip := _box("8a6e50" if state == "grabber" else "c09d6c", "00000000", 1, 0)
		grip.set_content_margin(SIDE_LEFT, 2)
		grip.set_content_margin(SIDE_RIGHT, 2)
		theme.set_stylebox(state, "FieldScroll", grip)


func _apply_field_style(active: bool) -> void:
	if _field_style == active:
		return
	_field_style = active
	_frame.add_theme_stylebox_override("panel", _field_frame if active else _standard_frame)
	_side_panel.add_theme_stylebox_override("panel", _field_panel if active else _standard_panel)
	_action_scroll.get_v_scroll_bar().theme_type_variation = &"FieldScroll" if active else &""
	if active:
		area_title.add_theme_font_override("font", _field_title_font)
	else:
		area_title.remove_theme_font_override("font")
	location.add_theme_color_override("font_color", Color("c2ae91") if active else MUTED)
	for key in _confirmation_buttons:
		var button: Button = _confirmation_buttons[key]
		button.theme_type_variation = ("FieldPrimary" if key == "confirm" else "FieldButton") if active else &""
	for button in [dialogue_next, dialogue_skip]:
		button.theme_type_variation = &"FieldButton" if active else &""


func _build() -> void:
	var font_started := Time.get_ticks_usec()
	var system_font := SystemFont.new()
	system_font.font_names = PackedStringArray(["Microsoft YaHei UI", "Noto Sans CJK SC", "PingFang SC"])
	ui_font = system_font
	var title_font := SystemFont.new()
	title_font.font_names = PackedStringArray(["Noto Serif CJK SC", "Source Han Serif SC", "SimSun", "KaiTi"])
	title_font.hinting = TextServer.HINTING_LIGHT
	title_font.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_AUTO
	_field_title_font = title_font
	startup_timings["font_setup_usec"] = Time.get_ticks_usec() - font_started
	theme = Theme.new()
	theme.default_font = ui_font
	theme.default_font_size = 16
	for pixels: int in PANEL_LARGE_TEXT:
		theme.set_type_variation("PanelText%d" % pixels, &"Label")
	_set_panel_text_size(settings["大字"])
	theme.set_stylebox("normal", "Button", _box("30271e", "594635", 7, 10))
	theme.set_stylebox("hover", "Button", _box("493a2c", "9b7954", 7, 10))
	theme.set_stylebox("pressed", "Button", _box("4d3a28", "bf925b", 7, 10))
	theme.set_stylebox("hover_pressed", "Button", _box("59422e", "c49d6a", 7, 10))
	theme.set_stylebox("focus", "Button", _box("00000000", "e7bd75", 7, 10))
	theme.set_stylebox("disabled", "Button", _box("272019", "44372b", 7, 10))
	for group in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
		theme.set_color(group, "Button", INK)
	theme.set_color("font_disabled_color", "Button", Color("9c8e7a"))
	_build_field_style()

	_frame = PanelContainer.new()
	_frame.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_standard_frame = _box("1b1510", "443526", 0, 25)
	_frame.add_theme_stylebox_override("panel", _standard_frame)
	add_child(_frame)
	var stack := VBoxContainer.new()
	_frame_stack = stack
	stack.add_theme_constant_override("separation", 12)
	_frame.add_child(stack)

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 16)
	stack.add_child(header)
	var title := VBoxContainer.new()
	title.custom_minimum_size.x = 285.0
	header.add_child(title)
	area_title = _label(title, "火种计划  /  灰栎边道", INK, 31)
	area_title.autowrap_mode = TextServer.AUTOWRAP_OFF
	location = _label(title, "暮汀", MUTED, 17)
	_chapter_goal = _label(title, "", MUTED, 15)
	_resource_bar = VBoxContainer.new()
	_resource_bar.size_flags_horizontal = SIZE_EXPAND_FILL
	_resource_bar.size_flags_vertical = SIZE_SHRINK_CENTER
	_resource_bar.add_theme_constant_override("separation", 3)
	header.add_child(_resource_bar)
	_resource_totals = _label(_resource_bar, "", GOLD, 17)
	_resource_totals.theme_type_variation = &"PanelText17"
	_resource_totals.remove_theme_font_size_override("font_size")
	_material_totals = _label(_resource_bar, "", MUTED, 15)
	_material_totals.theme_type_variation = &"PanelText15"
	_material_totals.remove_theme_font_size_override("font_size")
	save_info = _label(header, "正在打开存档", GOLD, 15)
	save_info.autowrap_mode = TextServer.AUTOWRAP_OFF
	save_info.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	save_info.custom_minimum_size.x = 168

	var body := HBoxContainer.new()
	_body = body
	body.size_flags_vertical = SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 15)
	stack.add_child(body)
	var map_column := VBoxContainer.new()
	_map_column = map_column
	map_column.size_flags_horizontal = SIZE_EXPAND_FILL
	map_column.add_theme_constant_override("separation", 4)
	body.add_child(map_column)
	board = Board.new()
	board.town_shortcuts_ready.connect(_focus_loaded_town_guide, CONNECT_DEFERRED)
	board.font = ui_font
	board.show_models = not _main_menu and "--pieces" not in OS.get_cmdline_user_args()
	board.show_spear = "--spear-pieces" not in OS.get_cmdline_user_args()
	board.custom_minimum_size = Vector2(370, 330)
	board.size_flags_vertical = SIZE_EXPAND_FILL
	board.cell_selected.connect(_board_cell)
	board.deployment_dropped.connect(_deploy_drop)
	board.deployment_rejected.connect(_show_deployment_rejection, CONNECT_DEFERRED)
	board.deployment_selected.connect(_choose_member.bind(true))
	board.deployment_drop_zone_left.connect(_clear_roster_drop_highlight)
	board.deployment_withdrawn.connect(_deploy_to_reserve)
	board.battle_actor_selected.connect(_inspect_battle_actor)
	board.route_site_selected.connect(_route_site)
	board.explore_walk_requested.connect(_request_explore_walk)
	board.explore_interact_requested.connect(_request_explore_interaction)
	board.explore_arrived.connect(_on_explore_arrived)
	board.explore_pipeline_ready.connect(_on_explore_pipeline_ready)
	board.terminal_finished.connect(_resume_after_terminal, CONNECT_DEFERRED)
	board.overlook_requested.connect(func() -> void: _activate_board_action("overlook-inspect"))
	board.town_shortcut_selected.connect(_activate_town_shortcut)
	board.town_background_pressed.connect(_town_board_background)
	board.deployment_target = _deployment_target
	map_column.add_child(board)
	_search_chart = SearchChart.new()
	board.add_child(_search_chart)
	_search_chart.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_search_chart.clue_selected.connect(func(clue: String) -> void:
		_activate_board_action("rescue investigate inspect " + clue))
	_overlook_mat.color = Color("20170f")
	_overlook_mat.hide()
	board.add_child(_overlook_mat)
	_overlook_mat.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overlook_picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_overlook_picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_overlook_picture.mouse_filter = MOUSE_FILTER_IGNORE
	_overlook_mat.add_child(_overlook_picture)
	_overlook_picture.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 12)
	_archive_page = ArchivePage.new()
	board.add_child(_archive_page)
	_archive_page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_opening_art = OpeningArt.new()
	_opening_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_opening_art.hide()
	board.add_child(_opening_art)
	_opening_art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_warning_plate = PanelContainer.new()
	var warning_style := _box("2d211a", "74513a", 2, 2)
	warning_style.set_border_width(SIDE_LEFT, 3)
	warning_style.set_content_margin(SIDE_LEFT, 11)
	_warning_plate.add_theme_stylebox_override("panel", warning_style)
	_warning_plate.hide()
	map_column.add_child(_warning_plate)
	warning_footer = ScrollContainer.new()
	warning_footer.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	warning_footer.custom_minimum_size.y = 56.0
	_warning_plate.add_child(warning_footer)
	warning = _label(warning_footer, "", Color("ffcd9c"), 17)
	warning.size_flags_horizontal = SIZE_EXPAND_FILL
	warning.size_flags_vertical = SIZE_EXPAND_FILL
	warning.mouse_filter = Control.MOUSE_FILTER_PASS
	warning.custom_minimum_size.y = 28.0
	warning.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	warning.add_theme_constant_override("line_spacing", 2)
	warning.visible = false

	_side_panel = PanelContainer.new()
	_side_panel.custom_minimum_size.x = 365
	_standard_panel = _box("241c15", "564233", 9, 13)
	_side_panel.add_theme_stylebox_override("panel", _standard_panel)
	body.add_child(_side_panel)
	var side_stack := VBoxContainer.new()
	side_stack.add_theme_constant_override("separation", 10)
	_side_panel.add_child(side_stack)
	_town_tab_bar = VBoxContainer.new()
	_town_tab_bar.add_theme_constant_override("separation", 0)
	side_stack.add_child(_town_tab_bar)
	var tab_margin := MarginContainer.new()
	tab_margin.add_theme_constant_override("margin_right", 44)
	_town_tab_bar.add_child(tab_margin)
	_town_navigation = HFlowContainer.new()
	_town_navigation.alignment = FlowContainer.ALIGNMENT_CENTER
	_town_navigation.add_theme_constant_override("h_separation", 10)
	_town_navigation.add_theme_constant_override("v_separation", 4)
	tab_margin.add_child(_town_navigation)
	_town_rule(_town_tab_bar, Color("8a735740"))
	_build_town_tabs()
	_town_prep_header = VBoxContainer.new()
	_town_prep_header.add_theme_constant_override("separation", 5)
	_town_prep_header.hide()
	side_stack.add_child(_town_prep_header)
	_action_scroll = ScrollContainer.new()
	_action_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_action_scroll.follow_focus = true
	_action_scroll.size_flags_vertical = SIZE_EXPAND_FILL
	side_stack.add_child(_action_scroll)
	_town_notes_scroll = ScrollContainer.new()
	_town_notes_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_town_notes_scroll.get_v_scroll_bar().theme_type_variation = &"FieldScroll"
	_town_notes_scroll.hide()
	side_stack.add_child(_town_notes_scroll)
	_town_notes = VBoxContainer.new()
	_town_notes.size_flags_horizontal = SIZE_EXPAND_FILL
	_town_notes_scroll.add_child(_town_notes)
	_town_notice_timer = Timer.new()
	_town_notice_timer.one_shot = true
	_town_notice_timer.timeout.connect(_expire_town_notice)
	add_child(_town_notice_timer)
	_town_departure = VBoxContainer.new()
	_town_departure.add_theme_constant_override("separation", 4)
	_town_departure.hide()
	side_stack.add_child(_town_departure)
	var pages := VBoxContainer.new()
	pages.size_flags_horizontal = SIZE_EXPAND_FILL
	pages.size_flags_vertical = SIZE_EXPAND_FILL
	_action_scroll.add_child(pages)
	pages.minimum_size_changed.connect(_refresh_action_scroll_bounds)
	_general_actions = VBoxContainer.new()
	_general_actions.size_flags_vertical = SIZE_EXPAND_FILL
	_combat_actions = VBoxContainer.new()
	_confirmation_actions = VBoxContainer.new()
	for page in [_general_actions, _combat_actions, _confirmation_actions]:
		page.add_theme_constant_override("separation", 6)
		pages.add_child(page)
	_combat_actions.hide()
	_confirmation_actions.hide()
	actions = _confirmation_actions
	command_buttons = _confirmation_buttons
	_label(actions, "确认操作", GOLD, 23)
	_confirmation_text = _label(actions, "", INK, 19)
	_confirmation_actions.add_theme_constant_override("separation", 14)
	var confirmation_row := HBoxContainer.new()
	confirmation_row.add_theme_constant_override("separation", 14)
	confirmation_row.size_flags_horizontal = SIZE_EXPAND_FILL
	_confirmation_actions.add_child(confirmation_row)
	_button("取消", "cancel", _cancel_confirmation, true, confirmation_row)
	_button("确认", "confirm", _confirm, true, confirmation_row)
	_button("设置", "settings", _show_settings)
	_button("退出游戏", "quit", _quit)
	actions = _general_actions
	command_buttons = _general_buttons

	_field_toolbar = PanelContainer.new()
	_field_toolbar.custom_minimum_size.y = 49.0
	_field_toolbar.add_theme_stylebox_override("panel", _box("2b2119", "644b34", 3, 5))
	_field_toolbar.hide()
	stack.add_child(_field_toolbar)
	_battle_controls = HBoxContainer.new()
	_battle_controls.add_theme_constant_override("separation", 8)
	_field_toolbar.add_child(_battle_controls)
	_subtitle_row = HBoxContainer.new()
	_subtitle_row.mouse_filter = MOUSE_FILTER_IGNORE
	_subtitle_row.add_theme_constant_override("separation", 10)
	stack.add_child(_subtitle_row)
	subtitles = _label(_subtitle_row, "", INK, 18)
	subtitles.size_flags_horizontal = SIZE_EXPAND_FILL
	subtitles.custom_minimum_size.y = 32
	subtitles.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_receipt_plate = PanelContainer.new()
	_receipt_plate.mouse_filter = MOUSE_FILTER_IGNORE
	_receipt_plate.size_flags_horizontal = SIZE_EXPAND_FILL
	_field_receipt_style = _box("271e17", "664d36", 4, 7)
	_receipt_plate.add_theme_stylebox_override("panel", _field_receipt_style)
	_subtitle_row.add_child(_receipt_plate)
	_receipt_text = _label(_receipt_plate, "", MUTED, 16)
	_receipt_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_receipt_text.theme_type_variation = &"PanelText16"
	_receipt_text.remove_theme_font_size_override("font_size")
	_receipt_plate.hide()
	dialogue_next = _button("下一句", "dialogue next", _advance_dialogue.bind("next"), false, _subtitle_row)
	dialogue_skip = _button("跳过对白", "dialogue skip", _advance_dialogue.bind("skip"), false, _subtitle_row)
	for button in [dialogue_next, dialogue_skip]:
		button.autowrap_mode = TextServer.AUTOWRAP_OFF
		button.size_flags_vertical = SIZE_SHRINK_CENTER
		button.hide()
	notice = _label(stack, "正在连接旁载运行时…", MUTED, 15)
	audio = AudioStreamPlayer.new()
	audio.stream = WARNING_CUE
	add_child(audio)
	for key in ADO_CUES:
		var voice := AudioStreamPlayer.new()
		voice.stream = ADO_CUES[key]
		add_child(voice)
		ado_sounds[key] = voice
	_soundscape = get_node("/root/P06Soundscape")
	_soundscape.register_priority(audio)
	for voice in ado_sounds.values():
		_soundscape.register_priority(voice)
	_apply_volume()


func _set_panel_text_size(large: bool) -> void:
	for pixels: int in PANEL_LARGE_TEXT:
		theme.set_font_size("font_size", "PanelText%d" % pixels, PANEL_LARGE_TEXT[pixels] if large else pixels)


func _label(parent: Control, text: String, color: Color, pixels: int) -> Label:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_color_override("font_color", color)
	if _town_full_bleed and pixels >= 24:
		label.add_theme_font_override("font", _field_title_font)
	if pixels in PANEL_LARGE_TEXT and (_confirmation_actions != null and parent == _confirmation_actions
			or _general_actions != null and (parent == _general_actions or _general_actions.is_ancestor_of(parent))):
		label.theme_type_variation = "PanelText%d" % pixels
	else:
		label.add_theme_font_size_override("font_size", pixels)
	parent.add_child(label)
	return label


func _new_button(text: String, key: String, fn: Callable, enabled: bool, control: Button = null) -> Button:
	var entry := control if control != null else Button.new()
	entry.text = text
	entry.alignment = HORIZONTAL_ALIGNMENT_LEFT
	entry.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	entry.disabled = not enabled
	entry.focus_mode = Control.FOCUS_ALL
	if _field_style or actions == _combat_actions:
		var primary := key in ["fight", "combat-playback", "quest commission CONFIRM", "tutorial recommend CONFIRM"] \
			or (_town_full_bleed and key.begins_with("tutorial start"))
		entry.theme_type_variation = "FieldPrimary" if primary else "FieldButton"
		if entry.theme_type_variation == &"FieldPrimary":
			entry.alignment = HORIZONTAL_ALIGNMENT_CENTER
	entry.focus_entered.connect(func() -> void: focus_key = key)
	entry.pressed.connect(fn)
	return entry


func _button(text: String, key: String, fn: Callable, enabled := true, parent: Container = null) -> Button:
	var entry := _new_button(text, key, fn, enabled)
	(actions if parent == null else parent).add_child(entry)
	command_buttons[key] = entry
	return entry


func _input_action(text: String, command: String, args: Array, consequence := "", allowed := true,
		parent: Container = null, focus_after := "") -> Button:
	var key := " ".join([command] + args)
	var control := _button(text, key, func() -> void:
		if consequence.is_empty():
			if client.submit(command, args):
				if command == "move" and not args.is_empty():
					board.prepare_field_art(str(args[0]))
				if not focus_after.is_empty():
					focus_key = focus_after
		else:
			confirmation = {"command": command, "args": args, "text": consequence, "back": key}
			focus_key = "cancel"
			_render()
		, allowed and not client.busy and not client.blocked, parent)
	if parent is HBoxContainer or parent is GridContainer or parent == _town_departure:
		control.autowrap_mode = TextServer.AUTOWRAP_OFF
	return control


func _refresh(row: Dictionary) -> void:
	_book_swap_key = ""
	if _restore_after_reconnect:
		board.reset_battle_presentation()
		_live_impacts = {}
		_restore_after_reconnect = false
		print("P06 reconnected version=%d" % int(row.state_version))
	var previous: Variant = view.get("settlement")
	var previous_battle: Variant = view.get("battle_view")
	var previous_chapter: Dictionary = view.get("chapter", {})
	var previous_view: Dictionary = view
	var prior_recall: Dictionary = view.get("town_memory", {})
	var returned_report := _pending_hunt_report(view, true)
	var ado_report_was_delivered: bool = view.get("hunt", {}).get("reported", false)
	var ado_was_awake: bool = view.get("hunt", {}).get("awakened", false)
	var sev_before: Dictionary = view.get("sev_hunt", {})
	var previous_battle_memory: Dictionary = view.get("battle_memory", {})
	var was_commissioned: bool = view.get("commissioned", false)
	var previous_phase: String = view.get("phase", "")
	var was_merger_pending: bool = view.get("finale", {}).get("merger", {}).get("pending", false)
	var was_seal_pending: bool = view.get("finale", {}).get("agla", {}).get("seal_pending", false)
	var returned_scouting: bool = view.get("scouting", {}).get("delivered_here", false)
	var previous_party: Array = view.get("party", [])
	var previous_map: Variant = model.get("map")
	model = row.get("presentation", {})
	view = model.get("slice", {})
	_ado_recall_completed = row.get("status") == "COMMITTED" and prior_recall.get("general_id") == "MG01" \
		and not ado_was_awake and view.get("hunt", {}).get("awakened", false)
	_sev_recall_completed = row.get("status") == "COMMITTED" and prior_recall.get("general_id") == "MG02" \
		and not sev_before.get("awakened", false) and view.get("sev_hunt", {}).get("awakened", false)
	if not _is_sev_report_receipt(model.get("active")):
		_sev_first_report_receipt = ""
	if not _is_ado_report_receipt(model.get("active")):
		_ado_first_report_receipt = ""
	if previous_phase != view.get("phase", "") or not view.get("protection_cases", {}).get("field", []).any(
			func(case: Dictionary) -> bool:
				return case.get("at_scene", false) and not case.has("transit") and not case.has("receipt") \
					and _protection_panel.begins_with(str(case.id).to_lower() + "-")):
		_protection_panel = ""
	if view.get("phase") != "TOWN":
		_protection_archive_open = false
		_letter_open = false
	var letter: Dictionary = view.get("letter_thread", {})
	if "assemble" not in letter.get("actions", []):
		_letter_sources.clear()
	if letter.get("commission_targets", []).is_empty():
		_letter_target = ""
	if _navigation_committed:
		_show_navigation_receipt(previous_map)
		_navigation_committed = false
	var battle: Variant = view.get("battle_view")
	var phase: String = view.get("phase", "")
	if phase != "EXPLORE":
		_ado_field_story = ""
	elif not view.get("memory_expedition", "").is_empty() and row.get("status") == "COMMITTED":
		var id: String = view.memory_expedition
		if previous_phase == "TOWN":
			_ado_field_story = MemoryCopy.stage(id) + ".HUNT_DEPART"
		elif previous_phase == "BATTLE" and battle is Dictionary and battle.encounter == "BATTLE-" + id and battle.result == "VICTORY":
			_ado_field_story = id + (".POST_WIN_AWAKEN" if _hunt_by_id(id).awakened else ".POST_WIN_NORMAL")
	var merger_pending: bool = view.get("finale", {}).get("merger", {}).get("pending", false)
	if phase != "FINAL_CHOICE" or was_merger_pending != merger_pending:
		finale_terms_open = false
	if phase == "FINAL_CHOICE" and (previous_phase != phase or was_merger_pending != merger_pending):
		focus_key = "finale cancel" if merger_pending else "finale-terms"
	_memory_reply = ""
	if not _committed_memory_window.is_empty():
		var receipt: Dictionary = _hunt_by_id(_committed_memory_window.get_slice("-", 0)).get("memory_reply", {}) if phase == "TOWN" else (
			battle.get("memory_reply", {}) if battle is Dictionary else {})
		if receipt.get("id") == _committed_memory_window:
			var id := _committed_memory_window.get_slice("-", 0)
			if MemoryCopy.supported(id):
				var first := _committed_memory_window.ends_with("-W1")
				if receipt.get("skipped", false):
					_memory_reply = MemoryCopy.pages(id + (".W1_SKIP" if first else ".W2_SKIP"))[0]
				else:
					_memory_reply = MemoryCopy.pages(id + (".W1_70" if first else ".W2_35"))[1]
			else:
				var line: Dictionary = receipt.line
				_memory_reply = "%s   %s" % [line.speaker, line.text]
		_committed_memory_window = ""
	if phase not in ["TOWN", "EXPLORE"]:
		tactics_member_id = ""
	if phase != "TOWN" or view.get("chapter", {}).get("books", []).is_empty():
		books_open = false
		_previewed_book = {}
	if phase != "TOWN":
		_town_drawer_open = false
		_ordinary_route_profile = ""
	if phase != "EXPLORE":
		field_gear_open = false
		field_books_open = false
		if field_items_open:
			field_items_open = false
			pouch_item = ""
			pouch_targets.clear()
	var in_battle := phase == "BATTLE" and battle is Dictionary
	var context := [phase, view.get("region", ""), view.get("site", ""),
		battle.get("encounter", "") if in_battle else ""]
	if context != _logged_location:
		_logged_location = context
		print("P06 state version=%d phase=%s region=%s site=%s encounter=%s tick=%d" % [
			int(row.state_version), context[0], context[1], context[2], context[3],
			int(battle.tick) if in_battle else -1])
	if not battle is Dictionary or not previous_battle is Dictionary or previous_battle.id != battle.id:
		_live_impacts = {}
	elif int(battle.tick) > int(previous_battle.tick):
		_live_impacts = battle.get("impacts", {}) if row.get("status") == "COMMITTED" else {}
	_combatants.clear()
	if battle is Dictionary:
		for actor in battle.actors:
			_combatants[actor.id] = actor
	var live_id: String = battle.id if in_battle else ""
	if live_id != _playback_battle:
		_playback_battle = live_id
		_playback_running = _default_playback and not live_id.is_empty() and not initial_snapshot
		_battle_inspected = ""
		_battle_log_open = false
		board.focus_battle_actor("")
	if _field_contact():
		if _explore_panel != "menu":
			_explore_panel = ""
		field_items_open = false
		_reset_explore_input()
		if not selected_id.is_empty():
			_sync_town_selection(previous_party)
	if phase == "TOWN":
		if _uses_compact_town_roster() and not selected_id.is_empty():
			_sync_town_selection(previous_party)
		if view.get("commissioned", false) and (initial_snapshot or previous_phase != "TOWN"):
			_town_drawer_open = not _town_guide_applies()
		var seal_pending: bool = view.get("finale", {}).get("agla", {}).get("seal_pending", false)
		if seal_pending and not was_seal_pending:
			town_tab = "finale"
			focus_key = "finale cancel"
		var chapter: Dictionary = view.get("chapter", {})
		var report := _pending_hunt_report(view) if initial_snapshot else returned_report
		if previous_phase == "FIN_C" and not view.get("finale", {}).get("retry_history", {}).is_empty():
			town_tab = "finale"
			_ending_archive_open = false
			focus_key = "finale-roster"
		elif previous is Dictionary and previous.get("result") in ["DEFEAT", "RESCUE_SUCCESS", "SEARCH_RETURN", "LOCATION_CONFIRMED", "SEARCH_EXPIRED"] and not view.get("rescue", {}).is_empty():
			town_tab = "rescue"
			focus_key = "rescue-roster"
		elif not report.is_empty() and (initial_snapshot or previous_phase == "RETURNED"):
			town_tab = "chapter"
			focus_key = "quest report %s CONFIRM" % report.id
			notice.text = ""
		elif (initial_snapshot or returned_scouting) and not chapter.is_empty() and not chapter.archived:
			town_tab = "chapter"
			focus_key = "quest archive CONFIRM" if chapter.reviewed else "quest review CONFIRM"
		elif not previous_chapter.is_empty() and row.get("status") == "COMMITTED":
			if not previous_chapter.archived and chapter.get("archived", false):
				var budget: Dictionary = chapter.archive_budget
				notice.text = ChapterCopy.text("UI.S07.DLG.ST104_REWARD", [
					int(chapter.archive_seals), str(chapter.archive_item), int(budget.expedition), int(budget.battle)])
				focus_key = "town-expedition"
			elif not previous_chapter.reviewed and chapter.get("reviewed", false):
				focus_key = "quest archive CONFIRM"
			elif previous_chapter.book_selected.is_empty() and not chapter.get("book_selected", {}).is_empty():
				notice.text = "「%s」已放入书库。" % chapter.book_selected.name
				focus_key = "chapter-history"
		var ado: Dictionary = view.get("hunt", {})
		if not initial_snapshot and row.get("status") == "COMMITTED" \
				and not ado_report_was_delivered and ado.get("reported", false):
			_ado_first_report_receipt = _ado_first_report_reward(ado)
		var sev: Dictionary = view.get("sev_hunt", {})
		if not initial_snapshot and row.get("status") == "COMMITTED" and not sev_before.get("reported", false) and sev.get("reported", false):
			var next_hint := "两份讨伐报告已齐。" if ado.reported else _chapter_missing_report(ado, "断誓堡垒")
			_sev_first_report_receipt = SevStory.UI["DLG.FIRST_REWARD"].format({"next_hint": next_hint})
		if not initial_snapshot and row.get("status") == "COMMITTED" and ado.get("reported", false) and sev.get("reported", false) \
				and (not sev_before.get("reported", false) or not ado_report_was_delivered):
			_chapter_completion_story = "CH2.COMPLETE_" + ("BOTH_AWAKEN" if ado.awakened and sev.awakened else (
				"MG01_ONLY" if ado.awakened else "MG02_ONLY" if sev.awakened else "NONE_AWAKEN"))
	if row.get("files", {}).get("save.json") != null:
		save_version = int(view.get("save_version", 0))
	if int(row["state_version"]) > 0 or view.get("commissioned", false):
		opened = true
	if initial_snapshot and notice.text in ["正在连接旁载运行时…", "正在重新连接并核对存档…"]:
		notice.text = ChapterCopy.text("UI.S01.HUD.RESUME_OK") if int(row.state_version) > 0 else ""
	if not was_commissioned and row.get("status") == "COMMITTED" and not view.get("commission_receipt", {}).is_empty():
		notice.text = "委任已接受。" + _commission_grant_text(view.commission_receipt)
		town_tab = "roster"
		focus_key = "tutorial recommend CONFIRM"
		if _town_guide_applies():
			_town_drawer_open = false
	if phase == "TOWN":
		var recall: Dictionary = view.get("town_memory", {})
		if recall.get("id") != prior_recall.get("id"):
			town_tab = "chapter"
			if recall.is_empty():
				var general_id: String = prior_recall.general_id
				focus_key = _remembrance_key(general_id) if _hunt_by_id(general_id).awakened else "remember " + general_id
			else:
				focus_key = "remember %s %s" % [recall.choice, recall.id] if recall.enabled else "remember close"
	elif phase == "BATTLE":
		var memory: Dictionary = view.get("battle_memory", {})
		if not memory.is_empty() and memory.get("id") != previous_battle_memory.get("id"):
			focus_key = "memory %s %s" % [memory.choice if memory.enabled else "skip", memory.id]
	_receipt_sounds.clear()
	_set_danger()
	_set_ado_audio()
	var revision := int(row.get("state_version", -1))
	var fresh_commit: bool = not initial_snapshot and row.get("status") == "COMMITTED" and revision > _audio_revision
	_audio_revision = maxi(_audio_revision, revision)
	var playback_open := _audio_receipts_visible()
	_soundscape.observe_battle(battle, fresh_commit and playback_open and (in_battle or previous_phase == "BATTLE"),
		settings["低动态"])
	if fresh_commit and playback_open and not _input_receipt_cue.is_empty():
		_soundscape.ui(_input_receipt_cue)
	_input_receipt_cue = ""
	if fresh_commit and phase == "TOWN":
		for entry: Dictionary in Cutscenes.TABLE.data:
			if entry.replay_key != "opening" and Cutscenes.unlocked(entry.replay_key, view, opened) \
					and not Cutscenes.unlocked(entry.replay_key, previous_view, opened):
				_pending_cutscenes.append(entry.id)
	initial_snapshot = false


func _set_danger() -> void:
	var current: Variant = model.get("danger")
	var support_lines: Array[String] = []
	var lines: Array[String] = []
	var location_details: Array[String] = []
	var unsounded := false
	if current is Dictionary:
		var numbers := Board.warning_numbers(current)
		for intent in current.get("actions", []):
			if intent.get("side") != "enemy":
				continue
			var key := "%s/%s" % [current["battle_id"], intent["action_id"]]
			if not seen_warnings.has(key):
				seen_warnings[key] = true
				unsounded = true
			var locked: Array = intent.get("locked_cells", [])
			var target: Variant = intent.get("target")
			var where := "%d 格范围" % locked.size() if not locked.is_empty() else "攻击起手"
			if target != null and locked.is_empty():
				where = "自身" if target == intent.actor_id else "目标 " + _combatant_name(str(target))
			var move_id: String = intent.get("move_id", "预警")
			var choir: bool = move_id == "EN15-A" and intent.get("kind") == "heal"
			var conceal := Board.conceal_support(intent)
			var sidestep := Board.side_step_intent(intent)
			var marker := "[%d]" % numbers[intent.action_id] if numbers.has(intent.action_id) else "△"
			if move_id == "MG01-A":
				where = "正面两格重斩锁定"
			elif move_id == "MG01-B":
				where = "举盾凝聚36点私盾"
			elif move_id == "MG01-C":
				var lock: Dictionary = _combatants.get(intent.actor_id, {}).get("boss_pending", {})
				where = ("无历史，改锁中轴" if lock.get("no_history", false) else "沿历史正轴锁格") + " · 至多4格、2人"
			elif move_id == "MG02-A":
				where = "复现前两次普攻格 · %d 格" % locked.size()
			elif move_id == "MG02-B":
				where = "公开侧线法术锁定 · 至多2人 · 可延咒一次"
			elif move_id == "MG02-C":
				where = "凝聚28点个人护盾 · 持续3拍"
			elif choir:
				where = "锁定 %d 个治疗目标" % intent.get("locked_targets", []).size()
				marker = "+"
			elif conceal:
				where = "锁定 %d 个结雾目标" % intent.get("locked_targets", []).size()
				marker = "◇"
			elif sidestep:
				where = "侧步落点"
				marker = "→"
			elif move_id == "EN07-A":
				where = "%d 个攻击格 · 箭头示推挤落点" % locked.size()
			elif move_id == "EN19-A":
				where = "锁定 1 格 · 侧后起手"
			elif move_id == "EN20-A":
				where = "锁定 1 格 · 射线可挡"
			var move_name := _combat_move(move_id)
			var remaining := maxi(0, int(intent.get("due", current["tick"])) - int(current["tick"]))
			var timer := "%d 拍后" % remaining if remaining > 0 else "本拍释放"
			var line := "%s  %s   ·   %s   ·   %s   ·   %s" % [marker, move_name, timer, _combatant_name(intent.actor_id), where]
			if choir or conceal or sidestep:
				support_lines.append(line)
			else:
				lines.append(line)
			if not locked.is_empty():
				var cells: Array[String] = []
				for point in locked:
					cells.append("%d,%d" % [int(point[0]), int(point[1])])
				location_details.append("%s · %s" % [move_name, " / ".join(cells)])
	lines = support_lines + lines
	warning.text = "\n".join(lines)
	warning.tooltip_text = "\n".join(location_details)
	warning.visible = not lines.is_empty()
	_warning_plate.self_modulate.a = 1.0 if warning.visible else 0.0
	_new_warning = unsounded
	if lines.is_empty():
		audio.stop()
	elif unsounded and not initial_snapshot and _effects_enabled():
		_receipt_sounds.append("warning")


func _set_ado_audio() -> void:
	var battle: Variant = view.get("battle_view")
	if battle is Dictionary and battle.get("encounter") == "BATTLE-MG01":
		for event in battle.events:
			var key: String = event.get("move", "")
			if event.type == "release" and ADO_MOVE_NAMES.has(key):
				_play_ado_cue(key, event.event_id)
	var whistle: String = view.get("whistle_cue", "")
	if not whistle.is_empty():
		_play_ado_cue("whistle", whistle)


func _play_ado_cue(key: String, event_id: String) -> void:
	if ado_cues_seen.has(event_id):
		return
	ado_cues_seen[event_id] = true
	if not initial_snapshot and _effects_enabled():
		_receipt_sounds.append(key)


func _effects_enabled() -> bool:
	return volume > 0 and not settings["静音"] and settings["音效"]


func _flush_receipt_sounds() -> void:
	if _receipt_sounds.is_empty() or client.busy or client.blocked or settings_open or captions_open \
			or not confirmation.is_empty() or _window_was_minimized or not _window_allows_playback():
		return
	if _effects_enabled():
		for key in _receipt_sounds:
			if key == "warning" and _soundscape.allow_priority(key, audio):
				audio.play()
				sound_count += 1
			elif ado_sounds.has(key) and _soundscape.allow_priority(key, ado_sounds[key]):
				ado_sounds[key].play()
				ado_sound_counts[key] = int(ado_sound_counts.get(key, 0)) + 1
	_receipt_sounds.clear()


func _notice(message: String, command := "", args: Array = []) -> void:
	if command == _town_event_pending.get("command") and args == _town_event_pending.get("args"):
		notice.text = ""
		return
	var plain := message.strip_edges()
	_town_notice_error = plain if command.is_empty() else ""
	_input_receipt_cue = ""
	if command in ["place", "deploy_at"] or (command == "finale" and not args.is_empty() and args[0] == "place"):
		_input_receipt_cue = "place"
	elif not command.is_empty() and command not in ["step", "walkto", "move", "interact", "memory", "remember", "dialogue"]:
		_input_receipt_cue = "confirm"
	_navigation_committed = command in ["move", "walkto", "interact"]
	if command == "fight":
		_explore_guide_contact_step = 2
	_explore_last_walkto = command == "walkto"
	if not initial_snapshot and command in ["memory", "remember"] and args.size() == 2 \
			and (args[0] in ["evidence", "retain"] or (command == "memory" and args[0] == "skip" and MemoryCopy.supported(str(args[1]).get_slice("-", 0)))):
		_committed_memory_window = args[1]
	var tutorial_action: String = args[0] if command == "tutorial" and not args.is_empty() else ""
	var book_setup: bool = command == "book" and not args.is_empty() \
		and args[0] in ["learn", "equip", "queue", "auto", "main"]
	if command in ["place", "deploy_at", "deploy", "squad"]:
		notice.text = ""
		_town_notice_error = ""
	elif _navigation_committed or command in ["dialogue", "plan", "memory", "remember"] \
			or tutorial_action in ["plan", "support", "materials", "cache"] or book_setup:
		notice.text = ""
	elif tutorial_action == "observe":
		notice.text = "远眺记录已保存。"
	elif tutorial_action == "start":
		notice.text = ""
	elif command == "book" and args == ["claim"]:
		notice.text = "战利书已放入行囊。"
	elif command == "book" and args == ["drop"]:
		notice.text = "已放弃此处战利书。"
	elif command == "book" and not args.is_empty() and args[0] == "buy":
		notice.text = "购买的技能书已入库。"
	elif command == "book" and args.size() == 2 and args[0] == "target":
		notice.text = "已清除技能书定向。" if args[1] == "clear" else "技能书定向已保存，将在出发时锁定。"
		focus_key = "bookstore" if bookstore_book.is_empty() else "bookstore-book-" + bookstore_book
	elif command == "book" and args.size() == 3 and args[0] == "task":
		notice.text = "研习委托已接取。"
		focus_key = "book-research"
	elif command == "book" and args.size() == 4 and args[0] == "choice" and str(args[1]).begins_with("SB-T"):
		notice.text = "研习奖励已放入书库。"
		focus_key = "book-research"
	elif command == "choose" and args == ["BOOK"]:
		notice.text = "手册已放入行囊。"
	elif command == "finale" and args == ["retry", "CONFIRM"]:
		notice.text = "已恢复终战前整备，失败记录已保留。"
	elif command == "finale" and args in [["choice", "KEEP_SELF"], ["fight", "CONFIRM"]]:
		notice.text = ""
	elif command == "facility":
		match args[0]:
			"build": notice.text = "已付款开工，后续行动结算推进施工。"
			"cancel": notice.text = "施工已撤销，退款已入库。"
			"pause": notice.text = "施工已暂停。"
			"resume": notice.text = "施工已恢复。"
		focus_key = "construction-project-" + ("hospital" if construction_project.is_empty() else construction_project)
	elif command == "service":
		notice.text = "补训已付款。该成员留城，下次行动结算获得 1 经验。"
		focus_key = "rest CONFIRM"
	elif command == "outfit":
		notice.text = "防御整备已付款，等待下次出发。" if args[0] == "buy" else "已保存新的整备对象。"
		outfit_selection.clear()
		outfit_editing = false
		focus_key = "outfit-edit"
	elif command in ["craft", "stash", "take", "use", "discard"]:
		var messages := {"craft": "已制作 1 份，放入携行袋。", "stash": "已存入暮汀物品库。",
			"take": "已取出 1 份，放入携行袋。", "use": "已使用 1 份随身道具。", "discard": "已丢弃 1 份随身道具。"}
		notice.text = messages[command]
		pouch_targets.clear()
		focus_key = "pouch-list"
	elif command == "route":
		_ordinary_route_profile = ""
		focus_key = "ordinary-route-picker"
		notice.text = "已选定路线 %s。" % args[0]
	elif command == "supply":
		notice.text = "已取消材料委托。" if args[1] == "off" else "已登记材料委托。常规远征出发时锁定领取地点。"
	elif command == "quest" and args == ["commission", "CONFIRM"]:
		notice.text = "委任记录已核对。"
	elif command == "quest" and args == ["MG01", "record"]:
		notice.text = "已查阅铜哨寄存登记。"
	elif command == "quest" and args == ["MG01", "witness"]:
		notice.text = "已核实铜哨证词。"
	elif command == "quest" and args == ["MG01", "collect", "CONFIRM"]:
		notice.text = "裂口铜哨已入任务物品。"
	elif message.begins_with("进入逐拍战斗") or message.begins_with("战斗推进完成。未分胜负可继续"):
		notice.text = ""
	elif message.begins_with("搜救所·失联调查"):
		notice.text = ""
	elif plain in ["已完成。", "已完成", "OK"]:
		notice.text = ""
		_town_notice_error = ""
	else:
		notice.text = message.trim_prefix("战斗推进完成。未分胜负可继续；")


func _show_navigation_receipt(previous_map: Variant) -> void:
	var site: Variant = view.get("site")
	var current_map: Variant = model.get("map")
	if _field_contact() or _explore_walk_mode:
		notice.text = ""
	elif site is String and not site.is_empty():
		notice.text = "已到达%s。" % _site_name(site, "现场")
	elif previous_map is Dictionary and current_map is Dictionary and current_map.steps == previous_map.steps:
		notice.text = "队伍停在原处。"
	else:
		notice.text = "队伍已沿道路前进。"


func _busy(value: bool) -> void:
	if value:
		_battle_timer.stop()
		board.deployment_open = false
		board.set_route_input(false)
		board.set_town_shortcuts({})
		if not settings_open and not _opening_intro_active:
			for key in command_buttons:
				command_buttons[key].disabled = key != "combat-playback" and not key.begins_with("battle-unit-") \
					and (key != "battle-log" or view.get("phase") != "BATTLE")
		save_info.text = "正在处理"
	elif _close_after_save:
		_quit.call_deferred()
	else:
		_finish_town_event_request()
		_finish_explore_event_request()
		_finish_explore_narrative_request()
		if _explore_walk_mode:
			_finish_explore_request()
			if _explore_contact_wait:
				_explore_last_walkto = false
				return
		_render()
		if _explore_walk_mode:
			_explore_last_walkto = false
			_drive_explore_walk.call_deferred()
		board.finish_field_art_prefetch()


func _display_location() -> String:
	var phase: String = view.get("phase", "TOWN")
	var finale: Dictionary = view.get("finale", {})
	if phase == "BATTLE" and not finale.is_empty():
		return "%s   /   连续战斗第 %d 拍" % [_finale_battle_title(finale.stage), int(view.battle_view.tick)]
	if phase == "FIN_C" and finale.get("ending", {}).get("cause") in ["PROFIT_ASSIMILATION", "BATTLE_DEFEAT", "FORMATTING_FAILED"]:
		return "本轮结束"
	if phase in ["FINAL_CHOICE", "FINAL_REGROUP", "FINISHED"]:
		return {"FINAL_CHOICE": "终战入口 · 身份选择", "FINAL_REGROUP": "终战 · 幸存者重整", "FINISHED": "本轮结束"}[phase]
	if phase in ["TOWN", "RETURNED", "FAILED", "FIN_C"]:
		return "暮汀   /   行动日 %d   /   补给 %d" % [int(view.get("day", 0)), int(view.get("supply", 0))]
	if phase == "MISSING_SEARCH":
		return "失联调查   /   计划第 %d 日归城" % int(view.rescue.active.returns_on)
	var investigation: Dictionary = view.get("original_investigation", {})
	if phase == "BATTLE" and investigation.get("state") == "battle":
		return "%s   /   战斗第 %d 拍" % [investigation.site_name, int(view.battle_view.tick)]
	var site := str(view.get("site", ""))
	var label := "巡队转运点" if site == "RESCUE" else _site_name(site, "已探索道路")
	if phase == "EXPLORE" and view.get("route", {}).get("contact_pending", false):
		return label + "   /   布阵"
	var danger: Variant = model.get("danger")
	if danger is Dictionary:
		return "%s   /   战斗第 %d 拍" % [label, int(danger["tick"])]
	return str(view.get("region_name", "侦路")) + "   /   " + label if not view.get("tutorial_area", false) else "侦路   /   " + label


func _site_name(site: String, fallback: String) -> String:
	if view.get("tutorial_area", false):
		return PLACES.get(site, fallback)
	return view.get("route", {}).get("site_names", {}).get(site, fallback)


func _clear_actions(page: VBoxContainer, buttons: Dictionary) -> void:
	_clear_panel_children(page)
	buttons.clear()


func _clear_panel_children(page: Control) -> void:
	for node in page.get_children():
		page.remove_child(node)
		node.queue_free()


func _build_player_menu() -> void:
	_frame.hide()
	var window := get_window()
	var previous_aspect := window.content_scale_aspect
	window.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
	_menu_presentation = PlayerMenuPresentation.new()
	_menu_presentation.tree_exiting.connect(func() -> void: window.content_scale_aspect = previous_aspect)
	var release_path := bundle.path_join("release-id.txt")
	var build_id := FileAccess.get_file_as_string(release_path).strip_edges() if FileAccess.file_exists(release_path) else ""
	_menu_presentation.compose(_field_title_font, build_id.trim_prefix("windows-"))
	add_child(_menu_presentation)
	_menu_presentation.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	notice = _menu_presentation.notice


func _render_player_menu() -> void:
	_configure_soundscape(_window_allows_playback())
	_soundscape.scene("menu")
	theme.default_font_size = 24 if settings["大字"] else 16
	_set_panel_text_size(settings["大字"])
	_menu_presentation.show_page(_selecting_slot, settings["大字"], settings["低动态"])
	_menu_presentation.set_settings_cover(settings_open, settings["低动态"])
	if settings_open:
		_present_settings(false)
		return
	actions = _menu_presentation.actions
	command_buttons = _menu_buttons
	_clear_actions(actions, command_buttons)
	if not _incompatible_slot.is_empty():
		_rejected_menu_save = _incompatible_slot
	if _selecting_slot:
		_slot_actions()
	else:
		var latest := _latest_menu_save()
		var resume := _button("继续远征", "continue-run", _switch_player_scene.bind("existing", latest), not latest.is_empty())
		resume.tooltip_text = ChapterCopy.text("UI.S01.EMPTY.SAVE_SLOT") if latest.is_empty() else latest
		_button(ChapterCopy.text("UI.S01.BTN.NEW_GAME"), "new-cycle", _start_new_cycle)
		_button("选择存档", "choose-slot", _show_slots)
		_button("设置", "settings", _show_settings)
		_button("退出游戏", "quit", _quit)
	if not notice.text.is_empty():
		_label(actions, notice.text, ALERT, 16)
	_menu_focus_entered = false
	var enabled: Array[Button] = []
	for entry: Button in command_buttons.values():
		_menu_presentation.style_button(entry)
		if not entry.disabled:
			enabled.append(entry)
			entry.focus_entered.connect(_play_menu_focus)
	for index in range(enabled.size()):
		var entry := enabled[index]
		entry.focus_neighbor_top = entry.get_path_to(enabled[posmod(index - 1, enabled.size())])
		entry.focus_neighbor_bottom = entry.get_path_to(enabled[(index + 1) % enabled.size()])
		entry.focus_previous = entry.focus_neighbor_top
		entry.focus_next = entry.focus_neighbor_bottom
	var focused := command_buttons.get(focus_key) as Button
	if not enabled.is_empty():
		(focused if focused in enabled else enabled[0]).grab_focus.call_deferred()


func _latest_menu_save() -> String:
	for row: Dictionary in SlotCatalog.list_slots(data_dir):
		if (row.primary or row.backup) and row.name != _rejected_menu_save:
			return row.name
	return ""


func _play_menu_focus() -> void:
	if _menu_focus_entered and _window_allows_playback():
		_configure_soundscape(true)
		_soundscape.ui("paper_focus")
	_menu_focus_entered = true


func _show_player_menu_after_session() -> void:
	_suspend_window_input()
	board.reset_battle_presentation()
	_battle_menu_open = false
	_present_battle_menu()
	_soundscape.scene("menu")
	_archive_page.dismiss()
	if get_tree().process_frame.is_connected(_sync_window_minimize):
		get_tree().process_frame.disconnect(_sync_window_minimize)
	get_window().focus_entered.disconnect(_resume_visible_presentation)
	get_window().focus_exited.disconnect(_suspend_window_input)
	var failed_slot := case_name if is_instance_valid(client) and client.save_version_incompatible else ""
	if is_instance_valid(client):
		var closing_client := client
		client = null
		remove_child(closing_client)
		closing_client.queue_free()
	model = {}
	view = {}
	opened = false
	captions_open = false
	_hide_opening()
	_mount_explore(false)
	_mount_town(false)
	_town_drawer_open = false
	_dismiss_settings(true)
	confirmation = {}
	_main_menu = true
	_closing = false
	_close_after_save = false
	_returning_to_menu = false
	_first_expedition_open = false
	focus_key = ""
	_build_player_menu()
	print("P06 player entry pid=%d case=menu" % OS.get_process_id())
	if not failed_slot.is_empty():
		_incompatible_slot = failed_slot
		_selected_slot = failed_slot
		_show_slots()
	else:
		_render()


func _show_slots() -> void:
	_selecting_slot = true
	_slot_rows = SlotCatalog.list_slots(data_dir)
	if not _slot_rows.any(func(row: Dictionary) -> bool: return row.name == _selected_slot):
		_selected_slot = _slot_rows[0].name if not _slot_rows.is_empty() else ""
	focus_key = "slot-" + _selected_slot if not _selected_slot.is_empty() else "slot-back"
	_render()


func _close_slots() -> void:
	_selecting_slot = false
	_incompatible_slot = ""
	focus_key = "choose-slot"
	_render()


func _select_slot(name: String) -> void:
	_selected_slot = name
	focus_key = "open-slot"
	_render()


func _slot_actions() -> void:
	_label(actions, "选择存档", GOLD, 24)
	if _slot_rows.is_empty():
		_label(actions, ChapterCopy.text("UI.S01.EMPTY.SAVE_SLOT"), MUTED, 16)
		_button("返回主菜单", "slot-back", _close_slots)
		return
	for row: Dictionary in _slot_rows:
		var title := str(row.get("title", row.name))
		var mark := " · 已选" if row.name == _selected_slot else ""
		var entry := _button(title + mark, "slot-" + row.name, _select_slot.bind(row.name))
		entry.tooltip_text = row.name
		if row.name == _selected_slot:
			var status := "主档与备份正常" if row.primary and row.backup else ("主档正常" if row.primary else (
				"主档缺失，可从备份恢复" if row.backup else "主档缺失，可查看存档目录"))
			var detail := str(row.get("detail", ""))
			var meta_parts: PackedStringArray = []
			if not detail.is_empty():
				meta_parts.append(detail)
			meta_parts.append(status)
			_label(actions, " · ".join(meta_parts), MUTED, 15)
			var incompatible: bool = row.name == _incompatible_slot
			var variant := "incompatible" if incompatible else ""
			_button(ChapterCopy.text("UI.S01.BTN.CONTINUE", [], variant), "open-slot",
				_switch_player_scene.bind("existing", row.name), not incompatible)
			if incompatible:
				_button(ChapterCopy.text("UI.S01.BTN.NEW_GAME"), "new-cycle", _start_new_cycle)
	_button("返回主菜单", "slot-back", _close_slots)


func _start_new_cycle() -> void:
	_switch_player_scene("new", SlotCatalog.new_name())


func _switch_player_scene(mode: String, name := "") -> void:
	if get_tree().current_scene != self:
		_closing = false
		_returning_to_menu = false
		notice.text = "无法切换游戏页面。"
		return
	# The audio autoload keeps live looping voices across scene reloads.
	_soundscape.observe_battle(null, false, false)
	if mode == "new":
		_soundscape.scene("prologue")
	get_tree().set_meta(ENTRY_META, {"mode": mode, "name": name})
	var result := get_tree().reload_current_scene()
	if result != OK:
		get_tree().remove_meta(ENTRY_META)
		_closing = false
		_returning_to_menu = false
		notice.text = "无法切换游戏页面，请重试。"
		_render()


func _refresh_action_scroll_bounds() -> void:
	# ScrollContainer measures its children when calculating its minimum size.
	_action_scroll.get_minimum_size()
	_action_scroll.queue_sort()
	if _explore_walk_mode and not _explore_panel.is_empty() and _explore_panel != "map":
		_fit_explore_drawer.call_deferred(_explore_panel)


func _render() -> void:
	if not _pending_cutscenes.is_empty() and not _cutscene_active() and not client.busy and not settings_open:
		_play_cutscene(_pending_cutscenes.pop_front())
	if _cutscene_active():
		_cutscene.configure(settings, settings_open)
		if settings_open:
			_present_settings(false)
		else:
			command_buttons = _cutscene.buttons
		return
	board.skill_cutins = settings["技能特写演出"]
	board.cutin.large_text = settings["大字"]
	if _explore_contact_wait and not client.blocked:
		return
	if not _main_menu and _can_fast_render_explore_walk():
		_render_explore_walk_fast()
		return
	if _main_menu:
		_render_player_menu()
		return
	if _opening_intro_active:
		if not client.blocked and (not _opening_intro_finished or initial_snapshot):
			return
		_opening_intro_active = false
	var opening_lines: Array = view.get("opening_lines", [])
	if not client.blocked and (not opened or captions_open) and not opening_lines.is_empty():
		_mount_explore(false)
		_mount_town(false)
		_render_opening(opening_lines)
		return
	_hide_opening()
	var started := Time.get_ticks_usec() if profile_panels else 0
	var previous_actions := actions
	var phase: String = view.get("phase", "")
	if phase != "BATTLE":
		_battle_menu_open = false
	if _last_rendered_phase == "BATTLE" and phase == "EXPLORE" and _has_pending_postbattle_reward():
		_explore_postbattle_handoff_pending = _explore_location_key()
	if not phase.is_empty():
		_last_rendered_phase = phase
	var snapshot: Variant = view.get("battle_view")
	var show_confirmation: bool = not client.blocked and not settings_open and not confirmation.is_empty()
	var reading_first_expedition: bool = _first_expedition_open and not client.blocked and not settings_open \
		and not show_confirmation
	var show_combat: bool = opened and not client.blocked and not captions_open and not settings_open \
		and confirmation.is_empty() and phase == "BATTLE" and snapshot is Dictionary \
		and view.get("battle_memory", {}).is_empty()
	var finishing: bool = opened and not client.blocked and _is_battle_finishing()
	var field: bool = opened and (phase == "BATTLE" or finishing or view.get("route", {}).get("contact_pending", false))
	var field_shell := _can_mount_explore() and not reading_first_expedition
	_explore_walk_mode = field_shell and not _field_contact()
	if not field_shell:
		_mount_explore(false)
	_mount_town(opened and phase == "TOWN" and not client.blocked and not reading_first_expedition)
	if field_shell:
		_mount_explore(true)
	_apply_field_style(field or _town_full_bleed or _explore_full_bleed)
	if _town_full_bleed:
		_side_panel.add_theme_stylebox_override("panel", _town_panel_style)
	elif _explore_full_bleed:
		_side_panel.add_theme_stylebox_override("panel", _box("00000000", "00000000", 0, 8))
	var large_recommendation: bool = show_confirmation and settings["大字"] \
		and confirmation.get("command") == "tutorial" and confirmation.get("args") == ["recommend", "CONFIRM"]
	_side_panel.custom_minimum_size.x = 0.0 if (_town_full_bleed or _explore_full_bleed) else (400.0 if large_recommendation else (350.0 if field else 365.0))
	if show_confirmation:
		actions = _confirmation_actions
		command_buttons = _confirmation_buttons.duplicate()
		for key: String in ["settings", "quit"]:
			_confirmation_buttons[key].visible = not (_town_full_bleed or _explore_full_bleed)
			if _town_full_bleed or _explore_full_bleed:
				command_buttons.erase(key)
	elif show_combat:
		actions = _combat_actions
		command_buttons = _combat_buttons
	else:
		actions = _general_actions
		command_buttons = _general_buttons
		_clear_actions(actions, command_buttons)
	_hide_town_tabs()
	for section in [_town_prep_header, _town_departure]:
		section.hide()
		_clear_panel_children(section)
	var font_size := 24 if settings["大字"] else 16
	if theme.default_font_size != font_size:
		theme.default_font_size = font_size
		_set_panel_text_size(settings["大字"])
		subtitles.add_theme_font_size_override("font_size", 27 if settings["大字"] else 18)
		warning.add_theme_font_size_override("font_size", 25 if settings["大字"] else 17)
		warning_footer.custom_minimum_size.y = 79.0 if settings["大字"] else 56.0
	var region := str(view.get("region_name", ""))
	if phase in ["TOWN", "RETURNED", "FAILED", "FIN_C"]:
		region = "暮汀"
	elif phase in ["FINAL_CHOICE", "FINAL_REGROUP", "FINISHED"] or not view.get("finale", {}).is_empty():
		region = "终战"
	elif phase == "MISSING_SEARCH":
		region = str(view.rescue.active.get("origin_region", ""))
		if region.is_empty():
			region = "失联调查"
	elif phase == "BATTLE" and view.get("original_investigation", {}).get("state") == "battle":
		region = view.original_investigation.region_name
	elif view.get("site") == "RESCUE":
		region = "巡队转运点"
	elif region.is_empty():
		region = "灰栎边道"
	area_title.text = region if field else "火种计划  /  " + region
	location.text = _display_location()
	_chapter_goal.text = _chapter_goal_text() if opened and not client.blocked else ""
	_chapter_goal.visible = not _chapter_goal.text.is_empty()
	_render_resources(opened)
	save_info.text = "结果待核实" if client.blocked else "正在处理" if client.busy else "已保存 · 版本 %d" % save_version if save_version >= 0 else "存档尚未确认"
	save_info.visible = not field or client.blocked
	_warning_plate.visible = field and phase == "BATTLE"
	_field_toolbar.visible = field and not _explore_full_bleed
	_battle_controls.visible = show_combat
	if phase != "EXPLORE" or not view.get("tutorial_area", false) or view.get("site") != "D":
		_overlook_open = false
	board.set_explore_mode(_explore_walk_mode, _explore_controls_available() and _explore_panel.is_empty())
	board.set_route_input(not _explore_walk_mode and not finishing and opened and phase == "EXPLORE" and not _overlook_open and not field_items_open and not _show_deployment() and not captions_open \
		and not settings_open and confirmation.is_empty() and not client.busy and not client.blocked)
	board.impacts = _live_impacts if settings["战斗数字"] and not settings_open and not captions_open and confirmation.is_empty() else {}
	board.impact_font_size = 19 if settings["大字"] else 15
	board.set_contact_dock_width(ExplorePresentation.CONTACT_DOCK_RATIO if _contact_shell() else 0.0)
	var board_started := Time.get_ticks_usec() if profile_panels else 0
	board.set_town_presentation(_town_full_bleed, _field_title_font, settings["大字"])
	board.town_inspection = _town_full_bleed and not _town_event_active() and not _town_drawer_open and not settings_open and not client.busy \
		and not _town_guide_applies() and view.get("party", []).any(func(member: Dictionary) -> bool: return member.deployed)
	board.update_board(model if opened else {}, selected_id, save_version, settings["低动态"], settings_open or _battle_menu_open,
		_show_deployment() or board.town_inspection)
	if finishing and not _is_battle_finishing():
		_resume_after_terminal.call_deferred()
	_search_chart.present(view.get("rescue", {}) if opened and phase == "MISSING_SEARCH" else {}, settings["大字"],
		not settings_open and confirmation.is_empty() and not client.busy and not client.blocked)
	_overlook_mat.visible = not _explore_walk_mode and _overlook_open and not client.blocked and not settings_open and confirmation.is_empty()
	_overlook_picture.texture = board._overlook_art if _overlook_mat.visible else null
	var reading_town_archive: bool = opened and phase == "TOWN" and (chapter_history_open or books_open) \
		and not settings_open and not client.blocked \
		and (confirmation.is_empty() or books_open) and view.get("town_memory", {}).is_empty()
	if not (reading_first_expedition or reading_town_archive):
		_archive_page.dismiss()
	board.deployment_open = not _town_event_active() and _can_edit_deployment() and phase != "FINAL_REGROUP" and not _town_guide_applies()

	var actions_started := Time.get_ticks_usec() if profile_panels else 0
	if show_combat:
		_update_combat_actions(snapshot)
	elif client.blocked:
		if client.save_version_incompatible:
			var hint := ChapterCopy.text("UI.S01.HUD.RESUME_OK", [], "incompatible")
			_label(actions, hint.replace("，", "，\n"), ALERT, 19)
		var opening_failed: bool = model.is_empty() and not client.can_reconnect
		var title := "无法打开试玩会话" if opening_failed else (
			"运行时连接中断" if client.can_reconnect else "存档状态待核实")
		if not client.save_version_incompatible:
			_label(actions, title, GOLD, 23)
		if client.can_reconnect:
			_button("重新连接", "reconnect", _reconnect_runtime, not client.busy)
		if DirAccess.dir_exists_absolute(data_dir):
			_button("打开会话目录", "session-folder", _open_session_directory)
		if not client.runtime_log.is_empty() and FileAccess.file_exists(client.runtime_log):
			_button("打开运行时日志", "runtime-log", _open_runtime_log)
		if not client.can_reconnect and not client.save_version_incompatible \
				and FileAccess.file_exists(data_dir.path_join("runs").path_join(case_name).path_join("save.json.bak")):
			var package_root := OS.get_executable_path().get_base_dir()
			if data_dir == package_root.path_join("data") and FileAccess.file_exists(package_root.path_join("恢复存档.cmd")):
				_label(actions, "请打开发布包里的 恢复存档.cmd，原槽名为 %s。若写档中断，选择「未决写档恢复」并确认。恢复可能丢失备份之后的进度。工具会创建新槽并保留原件。" % case_name, MUTED, 16)
				_label(actions, "主档损坏或丢失时可选「原位置恢复」（--recover %s）。搬移后只剩备份时可选「导入」。" % case_name, MUTED, 16)
			else:
				_label(actions, "主档损坏时，试玩入口的 --recover 可从校验后的备份新建会话。", MUTED, 16)
		focus_key = "reconnect" if client.can_reconnect else "return-menu"
	elif show_confirmation:
		if books_open and confirmation.get("command") == "book":
			for book: Dictionary in view.chapter.books:
				if book.id == confirmation.args[2]:
					_preview_chapter_book(book)
					break
		_confirmation_text.text = confirmation["text"]
		var retry: bool = confirmation.command == "finale" and confirmation.args == ["retry", "CONFIRM"]
		var commission: bool = _town_full_bleed and confirmation.command == "quest" and confirmation.args == ["commission", "CONFIRM"]
		command_buttons["confirm"].text = "确认接受" if commission else ("确认恢复整备" if retry else "确认")
		_style_town_action(command_buttons["cancel"], "TownQuick", 16, 40.0)
		_style_town_action(command_buttons["confirm"], "TownDepart", 16, 40.0)
		command_buttons["confirm"].size_flags_stretch_ratio = 1.3
		for control in command_buttons.values():
			control.disabled = client.busy
	elif finishing:
		if not settings_open:
			_finished_battle(snapshot, true)
	elif reading_first_expedition:
		_archive_page.show_document("first-expedition", "首章 · 只读参考", "首次远征", FIRST_EXPEDITION_REFERENCE, settings["大字"])
		_button("返回", "first-expedition-back", _toggle_first_expedition)
	elif not settings_open:
		var show_finished: bool = opened and not captions_open and phase in ["EXPLORE", "RETURNED", "FAILED", "TOWN"] \
			and snapshot is Dictionary and snapshot.get("finished", false) and not _show_deployment() \
			and not chapter_history_open and not remembrance_history_open and not books_open and not _overlook_open \
			and view.get("town_memory", {}).is_empty()
		var spatial_field: bool = phase == "EXPLORE" and model.get("map") is Dictionary \
			and str(model.map.get("version", "")).begins_with("SPACE-")
		if show_finished and phase != "TOWN" and not spatial_field:
			_finished_battle(snapshot)
		if phase == "TOWN":
			_town_actions()
			if show_finished and town_tab in ["chapter", "roster"]:
				_finished_battle(snapshot)
		elif phase in ["RETURNED", "FAILED"]:
			_settlement_actions()
		elif phase == "EXPLORE":
			if _explore_full_bleed:
				_explore_panel_actions()
			else:
				_explore_actions()
		elif phase == "BATTLE":
			var memory: Dictionary = view.get("battle_memory", {})
			if MemoryCopy.supported(memory.get("general_id", "")):
				_ado_memory_actions(memory)
			elif not memory.is_empty():
				_memory_actions(memory, "memory")
		elif phase == "MISSING_SEARCH":
			_search_actions()
		elif phase == "FINAL_CHOICE":
			_finale_identity(view.finale)
		elif phase == "FINAL_REGROUP":
			_finale_regroup(view.finale)
		elif phase == "FINISHED":
			_finale_ending(view.finale)
		elif phase == "FIN_C":
			var ending: Dictionary = view.get("finale", {}).get("ending", {})
			if _ending_archive_open or ending.get("cause") not in [null, "HUMANITY_EXTINCT"]:
				_finale_ending(view.finale)
			else:
				_label(actions, "本轮结束 · 名册已无可救回人员", ALERT, 23)
				_rescue_office(false)
				if not ending.is_empty():
					_button("查看本轮档案", "ending-archive", _toggle_ending_archive)
		if opened and not captions_open:
			if phase in ["FINISHED", "FIN_C"] and view.get("complete", false):
				_button("回查首次远征", "first-expedition", _toggle_first_expedition)
			if not (_town_full_bleed or _explore_full_bleed) and not view.get("opening_lines", []).is_empty():
				_button("回看开场字幕", "opening-replay", _replay_opening)
	if not show_combat and not show_confirmation and not finishing:
		if not (_town_full_bleed or _explore_full_bleed):
			if not settings_open and not client.blocked:
				_button("设置", "settings", _show_settings)
			if not settings_open:
				var menu_caption := "改选存档" if client.save_version_incompatible else "返回主菜单"
				_button(menu_caption, "return-menu", _return_to_menu)
			_button("退出游戏", "quit", _quit)
		if phase == "EXPLORE" and _show_deployment() and not client.busy and not client.blocked:
			_prepare_contact_battle_rows()
	_field_toolbar.self_modulate.a = 1.0 if show_combat else 0.0
	var switch_started := Time.get_ticks_usec() if profile_panels else 0
	# Populate the incoming page before asking the shared scroll container to lay it out.
	if previous_actions != actions:
		previous_actions.hide()
		actions.show()
	var footer_started := Time.get_ticks_usec() if profile_panels else 0
	_render_subtitle()
	var reading_records: bool = reading_first_expedition or (not client.blocked and not settings_open and not captions_open \
		and (chapter_history_open or remembrance_history_open or books_open))
	notice.visible = not reading_records and not client.save_version_incompatible \
		and (not field or not notice.text.is_empty())
	_subtitle_row.visible = not _explore_full_bleed and not finishing and not reading_records and (subtitles.visible or _receipt_plate.visible or dialogue_next.visible)
	_render_town_shortcuts()
	var guided := false
	if _town_full_bleed:
		guided = _town_guide_applies() and not settings_open and not _town_event_active()
		_present_town(guided)
	if _explore_full_bleed:
		_present_explore(show_confirmation)
	if phase == "TOWN":
		_reset_explore_guide_state()
	_present_battle_guide(show_combat)
	_present_battle_menu()
	if settings_open:
		_present_settings(field and not opening_lines.is_empty())
	elif (_town_event_active() or _explore_event_active()) and confirmation.is_empty():
		command_buttons.clear()
	elif guided:
		if _town_guide_target_button != null:
			_grab_visible_focus.call_deferred(_town_guide_target_button)
	elif _town_full_bleed and not _town_drawer_open:
		if command_buttons.has(focus_key) and not command_buttons[focus_key].disabled \
				and not _side_panel.is_ancestor_of(command_buttons[focus_key]):
			_grab_visible_focus.call_deferred(command_buttons[focus_key])
		else:
			var target := _town_guide_target()
			var guide_button: Button = board._town_buttons.get(_town_last_building if target.is_empty() else target)
			if guide_button != null:
				_grab_visible_focus.call_deferred(guide_button)
	elif command_buttons.has(focus_key) and not command_buttons[focus_key].disabled:
		if command_buttons[focus_key].visible:
			_grab_visible_focus.call_deferred(command_buttons[focus_key])
		elif command_buttons.has("combat-playback"):
			_grab_visible_focus.call_deferred(command_buttons["combat-playback"])
	else:
		for control in command_buttons.values():
			if not control.disabled and control.visible:
				_grab_visible_focus.call_deferred(control)
				break
	_resume_visible_presentation()
	if profile_panels:
		panel_timings.append({"version": int(client.frame.get("state_version", -1)),
			"started_usec": started, "layout_usec": board_started - started,
			"board_usec": actions_started - board_started, "actions_usec": switch_started - actions_started,
			"page_switch_usec": footer_started - switch_started,
			"footer_usec": Time.get_ticks_usec() - footer_started, "confirmation": show_confirmation})


func _focus_loaded_town_guide() -> void:
	if _town_full_bleed and _town_guide_applies() and is_instance_valid(_town_guide_target_button):
		_grab_visible_focus(_town_guide_target_button)


func _grab_visible_focus(control: Variant) -> void:
	if _cutscene_active():
		return
	if not settings_open and is_instance_valid(control) and control is Button and control.is_visible_in_tree() \
			and not control.disabled and control.get_focus_mode_with_override() != Control.FOCUS_NONE:
		control.grab_focus()


func _chapter_goal_text() -> String:
	if view.get("phase") == "TOWN":
		if not view.get("commissioned", false):
			return ChapterCopy.text("UI.S02.HUD.GOAL_ST101")
		if not view.get("complete", false):
			return ChapterCopy.text("UI.S02.HUD.GOAL_ST101_READY")
		var chapter: Dictionary = view.get("chapter", {})
		if not chapter.is_empty() and not chapter.archived:
			return ChapterCopy.text("UI.S02.HUD.GOAL_ST104" if chapter.reviewed else "UI.S02.HUD.GOAL_ST103")
		var ado: Dictionary = view.get("hunt", {})
		if not ado.is_empty() and view.get("town_memory", {}).is_empty():
			var sev: Dictionary = view.get("sev_hunt", {})
			if sev.get("report_ready", false) and not sev.reported and not (ado.report_ready and not ado.reported):
				return SevStory.UI["HUD.GOAL_REPORT"]
			if sev.get("reported", false) and not ado.report_ready:
				return SevStory.UI["HUD.GOAL_DONE"]
			if not ado.defeated and not sev.get("report_ready", false):
				return AdoStory.UI["HUD.GOAL_UNLOCKED"]
			if ado.report_ready and not ado.reported:
				return ADO_REPORT_COPY["UI.S201.HUD.GOAL_REPORT"]
			if ado.reported and ado.awakened and not sev.get("report_ready", false) and not sev.get("reported", false):
				return AdoStory.UI["HUD.GOAL_DONE"]
			if ado.reported and not ado.awakened and not sev.get("report_ready", false) and not sev.get("reported", false):
				return "可选追忆：在「旧档案」追忆阿铎" if ado.evidence else ADO_REPORT_COPY["UI.S201.HUD.GOAL_RECALL"]
	elif view.get("phase") == "BATTLE":
		var snapshot: Dictionary = view.battle_view
		if snapshot.encounter in ["BATTLE-MG01", "BATTLE-MG02"]:
			var memory: Dictionary = view.get("battle_memory", {})
			for index in range(snapshot.events.size() - 1, -1, -1):
				var note: Dictionary = snapshot.events[index]
				if note.type == "boss_phase" and (memory.is_empty() or int(memory.number) + 1 == int(note.phase)):
					return MemoryCopy.phase_notice(snapshot.encounter.trim_prefix("BATTLE-"), int(note.phase))
	elif view.get("phase") == "EXPLORE":
		var scouting: Dictionary = view.get("scouting", {})
		if not scouting.is_empty():
			return ChapterCopy.text("UI.S02.HUD.GOAL_ST102", [
				int(scouting.battles), "已记录" if scouting.observed else "待记录"])
	return ""


func _render_resources(visible_on_screen: bool) -> void:
	var resources: Dictionary = view.get("resources", {})
	_resource_bar.visible = visible_on_screen and not resources.is_empty()
	if not _resource_bar.visible:
		return
	var budget: Dictionary = view.budget
	if _chapter_goal.visible and not view.get("chapter", {}).get("archived", false):
		_resource_totals.text = "铜币 %d　结晶 %d　补给 %d　第 %d 日" % [
			int(resources.copper), int(resources.crystal), int(view.supply), int(view.day)]
	else:
		_resource_totals.text = "铜币 %d　结晶 %d　出征 Cost %d/%d　战斗 Cost %d/%d" % [
			int(resources.copper), int(resources.crystal), int(resources.expedition_used), int(budget.expedition),
			int(resources.battle_used), int(budget.battle)]
	var carried: Dictionary = resources.get("carried", {})
	var show_carried: bool = str(view.get("phase", "")) in ["EXPLORE", "BATTLE"]
	var materials := PackedStringArray()
	for material: String in resources.warehouse:
		var stored := int(resources.warehouse[material])
		var held := int(carried.get(material, 0)) if show_carried else 0
		if held > 0:
			materials.append("%s %d(+%d)" % [CARGO_NAMES[material], stored, held])
		else:
			materials.append("%s %d" % [CARGO_NAMES[material], stored])
	_material_totals.text = "　".join(materials)


func _render_town_shortcuts() -> void:
	var entries := {}
	if _town_full_bleed and not _town_event_active() and not settings_open and confirmation.is_empty() and not client.busy \
			and not chapter_history_open and not books_open and view.get("town_memory", {}).is_empty():
		var commissioned: bool = view.get("commissioned", false)
		var complete: bool = view.get("complete", false)
		var guide := "" if _town_drawer_open else _town_guide_target()
		if _town_guide_applies() and not _town_drawer_open and commissioned \
				and _town_intro_record().is_empty() and int(view.get("supply", 0)) > 0:
			guide = "muster"
		elif _town_guide_applies() and not _town_intro_record().is_empty():
			guide = ""
		var locked := "" if commissioned else "请先在委任处登记"
		entries = {
			"commission": {"key": "commission", "label": "旧档案" if complete else "暮汀委任", "guide": guide == "commission"},
			"muster": {"key": "muster", "label": "队伍整备", "locked": locked, "guide": guide == "muster"},
			"store": {"key": "store", "label": "远征补给", "locked": locked, "guide": guide == "store"},
		}
		if commissioned:
			var unavailable := not _town_tutorial_ready() or int(view.supply) < 1
			if complete:
				unavailable = int(view.supply) < int(view.get("departure_cost", 1))
			entries["departure-gate"] = {"key": "departure-gate", "label": "北门出发",
				"disabled": unavailable, "readable": true, "guide": guide == "departure-gate"}
	board.set_town_shortcuts(entries)


func _activate_town_shortcut(key: String) -> void:
	if not _town_full_bleed or _town_event_active() or client.busy or client.blocked or settings_open or not confirmation.is_empty():
		return
	_town_last_building = key
	var commissioned: bool = view.get("commissioned", false)
	var complete: bool = view.get("complete", false)
	if not commissioned and key != "commission":
		return
	if key == _town_guide_target():
		_dismissed_town_guide_key = key
	_town_drawer_open = true
	match key:
		"commission":
			_town_tab("chapter" if complete else "commission")
			if not commissioned:
				_focus_town_action("quest commission CONFIRM")
		"muster":
			_town_tab("roster")
			if not complete and not _town_tutorial_ready():
				_focus_town_action("tutorial recommend CONFIRM")
		"store":
			_town_tab("expedition" if _town_has_expeditions() else "supplies")
		"departure-gate":
			var route := "expedition" if complete else "roster"
			_town_tab(route)
			var command := "depart CONFIRM" if complete else " ".join(["tutorial"] + _tutorial_departure_args())
			_activate_board_action(command)


func _focus_town_action(key: String) -> void:
	var button: Button = command_buttons.get(key)
	if button != null:
		_grab_visible_focus.call_deferred(button)


func _town_tutorial_ready() -> bool:
	return view.get("preparation", {}).get("deployment_error", "").is_empty() \
		and view.get("party", []).any(func(member: Dictionary) -> bool:
			return member.deployed and member.deployable)


func _town_guide_target() -> String:
	if not view.get("commissioned", false):
		return "commission"
	if view.get("complete", false):
		return ""
	if not _town_tutorial_ready():
		return "muster"
	return "store" if int(view.get("supply", 0)) < 1 else "departure-gate"


func _town_guide_applies() -> bool:
	if not _town_guide_enabled or view.get("phase") != "TOWN" or view.get("complete", false) \
			or int(view.get("day", 0)) != 0 or not view.get("last_trip", {}).is_empty():
		return false
	if not view.get("commissioned", false):
		return true
	var party: Array = view.get("party", [])
	if not _town_tutorial_ready() and not _can_recommend_town_party(party):
		return false
	return int(view.get("supply", 0)) > 0 or int(view.get("town_roster", {}).get("copper", 0)) \
		>= int(view.get("preparation", {}).get("supply_price", 1))


func _can_recommend_town_party(party: Array) -> bool:
	return not party.is_empty() and not party.any(func(member: Dictionary) -> bool:
		return int(member.injury_days) > 0)


func _town_intro_record() -> Dictionary:
	var record: Variant = model.get("active")
	return record if record is Dictionary and record.get("id") == "commission" else {}


func _present_town_spotlight(active: bool) -> void:
	_town_guide_target_button = null
	if not active:
		_town_spotlight.set_continue("", false)
		_town_spotlight.present("", null, "", "", true, false)
		return
	var stage_key := ""
	var speaker := "沈砚"
	var line := ""
	var caption := ""
	var prompt := "点击此处"
	var action := ""
	var building := ""
	var commissioned: bool = view.get("commissioned", false)
	var record := _town_intro_record()
	if not confirmation.is_empty():
		stage_key = "confirm-" + str(confirmation.get("back", ""))
		action = "confirm"
		if not commissioned:
			line = "核对委任内容，确认后就能领到队伍与补给。"
		elif confirmation.get("args", []).has("recommend"):
			line = "确认采用建议部署，队员就会各自就位。"
		else:
			line = "核对本次行动的消耗，然后确认。"
	elif not record.is_empty():
		stage_key = "commission-dialogue"
		var text: Dictionary = record.get("line", {})
		speaker = str(text.get("speaker", speaker))
		line = str(text.get("text", ""))
		caption = "完成阅读" if int(record.get("cursor", 0)) + 1 >= int(record.get("line_count", 1)) else "下一句"
		prompt = ""
	elif not commissioned:
		stage_key = "commission-action" if _town_drawer_open else "commission-building"
		action = "quest commission CONFIRM" if _town_drawer_open else ""
		building = "" if _town_drawer_open else "commission"
		line = "点击亮处的「接受委任」，登记领取队伍与补给。" if _town_drawer_open else \
			"先点击亮处的委任处登记。接下侦路委任后，就能领到队伍与补给。"
	elif int(view.get("supply", 0)) < 1:
		stage_key = "supply-action" if _town_drawer_open else "supply-building"
		action = "buy_supply 1" if _town_drawer_open else ""
		building = "" if _town_drawer_open else "store"
		line = "首趟侦路需要一份补给，先在远征补给处备好。"
	elif not _town_drawer_open:
		stage_key = "muster-building"
		building = "muster"
		line = "人手和补给已经登记。点击队伍整备，安排这趟出征的人选。"
	elif not _town_tutorial_ready():
		stage_key = "recommend"
		action = "tutorial recommend CONFIRM"
		line = "初次布阵可以采用建议部署。队员会直接站到合适的位置。"
	else:
		stage_key = "depart"
		action = " ".join(["tutorial"] + _tutorial_departure_args())
		line = "队员已经就位。点亮处出发，去灰栎边道查看情况。"
	var busy: bool = client.busy
	_town_spotlight.set_continue(caption, not busy)
	if not caption.is_empty():
		command_buttons["dialogue next"] = _town_spotlight.next_button
		command_buttons.erase("dialogue skip")
		_town_guide_target_button = _town_spotlight.next_button
	elif not building.is_empty():
		_town_guide_target_button = board._town_buttons.get(building)
	else:
		_town_guide_target_button = command_buttons.get(action)
	_town_spotlight.set_readable_caption(board._town_buttons.get("departure-gate"))
	_town_spotlight.present(stage_key, _town_guide_target_button, line, speaker, settings["低动态"], settings["大字"], prompt)


func _clear_town_notice() -> void:
	_ado_first_report_receipt = ""
	_ado_recall_completed = false
	_sev_first_report_receipt = ""
	_sev_recall_completed = false
	_chapter_completion_story = ""
	if notice.text.strip_edges() != _town_notice_error:
		notice.text = ""


func _town_board_background() -> void:
	if _uses_compact_town_roster() and _can_edit_deployment() and not selected_id.is_empty():
		_clear_town_selection()
	else:
		_close_town_drawer()


func _close_town_drawer() -> void:
	if not _town_full_bleed or not _town_drawer_open or settings_open or client.busy \
			or not confirmation.is_empty() or not view.get("town_memory", {}).is_empty():
		return
	_town_drawer_open = false
	_clear_town_notice()
	focus_key = {"tasks": "open-town-tasks", "journal": "journal"}.get(town_tab, "")
	_render()


func _is_battle_finishing() -> bool:
	var last_battle: Variant = view.get("battle_view")
	return last_battle is Dictionary and last_battle.get("finished", false) \
		and (board._last_live_battle == last_battle.id or board._terminal_version == int(client.frame.get("state_version", -2)))


func _resume_after_terminal() -> void:
	if _is_battle_finishing():
		return
	if view.get("phase") == "EXPLORE" and notice.text.begins_with("战斗结束"):
		notice.text = ""
	_render()
	if _explore_walk_mode:
		_refresh_explore_handoff()
	if _explore_walk_mode and not settings["低动态"] and not settings_open:
		var veil := _explore_veil()
		veil.modulate.a = 0.42
		veil.show()
		var reveal := create_tween().set_trans(Tween.TRANS_SINE)
		reveal.tween_property(veil, "modulate:a", 0.0, 0.16)
		reveal.finished.connect(veil.hide)


func _refresh_explore_handoff() -> void:
	# Wait for the reparented viewport to reach the renderer before refreshing its idle texture.
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
	if _explore_walk_mode:
		board._queue_geometry_refresh()


func _can_mount_explore() -> bool:
	var field: Variant = model.get("map")
	return opened and not client.blocked and view.get("phase") == "EXPLORE" and not _is_battle_finishing() \
		and field is Dictionary and str(field.get("version", "")).begins_with("SPACE-")


func _field_contact() -> bool:
	return view.get("phase") == "EXPLORE" and view.get("route", {}).get("contact_pending", false)


func _contact_shell() -> bool:
	return _explore_full_bleed and _field_contact()


func _mount_explore(active: bool) -> void:
	if active == _explore_full_bleed:
		return
	_explore_full_bleed = active
	if active:
		if _explore_ui == null:
			_explore_ui = ExplorePresentation.new()
			add_child(_explore_ui)
			_explore_ui.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
			_explore_ui.compose(_field_title_font, ui_font)
			_explore_ui.action_requested.connect(_explore_hud_action)
			_explore_ui.route_requested.connect(_request_explore_shortcut)
			_explore_ui.guide_action.connect(_on_explore_guide_action)
			board.stage.explore_pose.connect(_explore_ui.follow_commander)
			_explore_spotlight = TownSpotlight.new()
			add_child(_explore_spotlight)
			_explore_spotlight.compose(_field_title_font)
			_explore_spotlight.next_requested.connect(_advance_contact_spotlight)
			_explore_spotlight.skip_requested.connect(_skip_explore_guide)
			_explore_event = TownEventDialogue.new()
			add_child(_explore_event)
			_explore_event.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
			_explore_event.compose(_field_title_font, ui_font)
			_explore_event.choice_selected.connect(_select_explore_event_choice)
			_explore_event.advance_requested.connect(_advance_explore_narrative)
			_explore_event.closed.connect(_close_explore_event)
		_explore_aspect = get_window().content_scale_aspect
		get_window().content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
		board.reparent(_explore_ui.world, false)
		board.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		_side_panel.reparent(_explore_ui.drawer, false)
		_side_panel.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		_subtitle_row.reparent(_explore_ui.narrative_slot, false)
		_receipt_plate.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
		_receipt_text.add_theme_color_override("font_color", INK)
		_frame.hide()
		_explore_ui.show()
	else:
		_reset_explore_event()
		_explore_walk_mode = false
		_explore_panel = ""
		_explore_waiting_site = ""
		_explore_queue = ""
		_explore_contact_wait = false
		_reset_explore_input()
		board.set_explore_mode(false, false)
		board.reparent(_map_column, false)
		_map_column.move_child(board, 0)
		_side_panel.reparent(_body, false)
		_side_panel.add_theme_stylebox_override("panel", _field_panel if _field_style else _standard_panel)
		_subtitle_row.reparent(_frame_stack, false)
		_receipt_plate.add_theme_stylebox_override("panel", _field_receipt_style)
		_receipt_text.add_theme_color_override("font_color", MUTED)
		for button in [dialogue_next, dialogue_skip]:
			button.theme_type_variation = &"FieldButton" if _field_style else &""
			button.remove_theme_font_size_override("font_size")
			button.alignment = HORIZONTAL_ALIGNMENT_LEFT
			button.custom_minimum_size.y = 0
		get_window().content_scale_aspect = _explore_aspect
		_explore_ui.show_panel("", "", true)
		_explore_ui.present_toast("")
		_explore_ui.present_guide("", "", "")
		_hide_explore_spotlight()
		_explore_ui.hide()
		_frame.show()


func _explore_goal_text() -> String:
	var scouting: Dictionary = view.get("scouting", {})
	if not scouting.is_empty():
		return "目标：两战 %d/2 · 远眺%s  ▸" % [int(scouting.battles), "已记录" if scouting.observed else "待记录"]
	var goal := _chapter_goal_text()
	return "目标：%s  ▸" % (goal.trim_prefix("当前目标：") if not goal.is_empty() else "继续远征")


func _explore_display_site(route: Dictionary) -> String:
	var raw_site := str(view.get("site", ""))
	if not raw_site.is_empty() and raw_site != "<null>":
		return _site_name(raw_site, "林间道路")
	var field: Variant = model.get("map")
	if field is Dictionary and field.has("position"):
		var here: Array = field.position
		var best_id := ""
		var best_dist := 3
		for entry: Dictionary in field.get("objects", []):
			if not entry.get("near", false) or not entry.get("visible", false) or entry.has("command"):
				continue
			var pos: Array = entry.get("position", [])
			if pos.size() == 2:
				var dq := int(pos[0]) - int(here[0])
				var dr := int(pos[1]) - int(here[1])
				var dist := maxi(absi(dq), maxi(absi(dr), absi(dq + dr)))
				if dist < best_dist:
					best_dist = dist
					best_id = str(entry.id)
		if not best_id.is_empty():
			return _site_name(best_id, "林间道路")
	return "林间道路"


func _present_explore(confirming: bool) -> void:
	var route: Dictionary = view.get("route", {}).duplicate()
	route["observed"] = view.get("observation") is Dictionary
	var store: Dictionary = view.get("resources", {})
	var site := _explore_display_site(route)
	var panel := "confirm" if confirming else _explore_panel
	if panel.is_empty() and _contact_shell():
		panel = "contact"
	if not confirming:
		_try_open_explore_narrative(false)
	_explore_rendered_site = str(view.get("site", ""))
	_explore_rendered_region = str(view.get("region", ""))
	var titles := {"map": "区域路线图", "items": "随身道具", "team": "随行小队",
		"log": "行程日志", "goal": "远征目标", "menu": "远征菜单", "confirm": "确认操作",
		"contact": site + " · 战前布阵"}
	_explore_ui.set_event_active(_explore_event_active())
	board.set_explore_event_active(_explore_event_active())
	_explore_ui.present({
		"location": str(view.get("region_name", "灰栎边道")) + " · " + site,
		"goal": _explore_goal_text().trim_suffix("  ▸") if _contact_shell() else _explore_goal_text(),
		"battle_cost": "战斗 Cost %d/%d" % [int(store.get("battle_used", 0)), int(view.get("budget", {}).get("battle", 0))],
		"resources": "铜币 %d   结晶 %d   补给 %d   第 %d 日" % [int(store.get("copper", 0)),
			int(store.get("crystal", 0)), int(view.get("supply", 0)), int(view.get("day", 0))],
		"materials": _material_totals.text,
		"items": "道具 %d/4" % int(view.get("consumables", {}).get("slots", 0)),
	}, model.get("map", {}), route, Board.REGION_ROUTE_ART.get(view.get("region"), ""),
		settings["大字"], settings["低动态"], client.busy or settings_open or _explore_event_active())
	_explore_ui.show_panel(panel, titles.get(panel, ""), false, actions.get_combined_minimum_size().y)
	if not panel.is_empty() and panel not in ["map", "confirm", "contact"]:
		_fit_explore_drawer.call_deferred(panel)
	var show_docks := panel != "map" and not settings_open and not confirming and not _explore_event_active()
	_explore_ui.show_docks(false)
	_explore_ui.present_toast(notice.text if show_docks else "")
	_present_explore_guide(confirming)
	for button in [dialogue_next, dialogue_skip]:
		_style_town_action(button, "TownQuick", 15, 30)
		button.size_flags_horizontal = SIZE_SHRINK_END
	if not settings_open:
		for key: String in _explore_ui.buttons:
			var button: Button = _explore_ui.buttons[key]
			if button.is_visible_in_tree():
				command_buttons[key] = button


func _reset_explore_guide_state() -> void:
	_explore_guide_skipped = false
	_explore_guide_map_done = false
	_explore_guide_interacted = false
	_explore_guide_contact_step = 0
	_explore_guide_battle_done = false
	_explore_guide_plan_dismissed = false
	_explore_guide_overlook_dismissed = false
	_explore_guide_active_step = ""
	_explore_postbattle_handoff_pending = ""
	_explore_postbattle_handoff_done.clear()
	_last_rendered_phase = ""
	_hide_explore_spotlight()


func _hide_explore_spotlight() -> void:
	if is_instance_valid(_explore_spotlight):
		_explore_spotlight.set_continue("", false)
		_explore_spotlight.set_skip("")
		_explore_spotlight.present("", null, "", "", true, false)


func _is_contact_plan_guide_active() -> bool:
	if not _explore_guide_enabled or _explore_guide_skipped or _explore_guide_plan_dismissed:
		return false
	if not view.get("tutorial_area", false) or not _contact_shell():
		return false
	var cleared: Array = view.get("route", {}).get("cleared", [])
	return "A" in cleared and not view.get("owned_plans", []).is_empty() \
		and view.get("equipped_plans", []).is_empty()


func _compute_explore_guide_step() -> String:
	if not _explore_guide_enabled or _explore_guide_skipped or not view.get("tutorial_area", false):
		return ""
	if client.blocked or settings_open or captions_open or not confirmation.is_empty() \
			or _explore_event_active() or _is_battle_finishing():
		return ""
	var route: Dictionary = view.get("route", {})
	var cleared: Array = route.get("cleared", [])
	if _contact_shell():
		if not _explore_panel.is_empty():
			return ""
		if "A" not in cleared and str(view.get("site", "")) == "A" and _explore_guide_contact_step < 2:
			return "contact-deploy-4a" if _explore_guide_contact_step == 0 else "contact-deploy-4b"
		if _is_contact_plan_guide_active():
			return "contact-plan"
		return ""
	if not _explore_walk_mode or not _explore_panel.is_empty():
		return ""
	var field: Dictionary = model.get("map", {}) if model.get("map") is Dictionary else {}
	var steps := int(field.get("steps", 0))
	var observed: bool = view.get("observation") is Dictionary
	if "A" in cleared and "G" in cleared and not observed and not _explore_guide_overlook_dismissed:
		return "explore-overlook"
	if steps == 0 and cleared.is_empty() and str(view.get("site", "")) == "I":
		return "explore-move"
	if not _explore_guide_interacted:
		var states: Dictionary = route.get("site_states", {})
		for near_id: String in route.get("nearby", []):
			if near_id == "I":
				continue
			var st := str(states.get(near_id, {}).get("state", "pending"))
			if st in ["pending", "partial"]:
				return "explore-interact"
	if not _explore_guide_map_done and (steps >= 2 or field.get("objects", []).size() >= 2):
		return "explore-map"
	return ""


func _present_explore_guide(confirming: bool) -> void:
	if confirming:
		_explore_guide_active_step = ""
		_explore_ui.present_guide("", "", "")
		_hide_explore_spotlight()
		return
	var step := _compute_explore_guide_step()
	_explore_guide_active_step = step
	if step == "contact-deploy-4a" or step == "contact-deploy-4b":
		_explore_ui.present_guide("", "", "")
		var target: Control = _contact_party_panel if step == "contact-deploy-4a" else _contact_fight_button
		if not is_instance_valid(target):
			_hide_explore_spotlight()
			return
		var prompt := "调整随队站位" if step == "contact-deploy-4a" else "点击此处开战"
		var speaker := "沈砚 · 战前布阵 (1/2)" if step == "contact-deploy-4a" else "沈砚 · 战前布阵 (2/2)"
		var copy := "拖动队员到左侧高亮格调整站位，拖回名册转为预备；抽屉右上角显示当前战斗 Cost。" if step == "contact-deploy-4a" else \
			"敌我位置确认无误后，直接点击右侧「确认开战」进入战斗。"
		_explore_spotlight.set_continue("下一步 ▸" if step == "contact-deploy-4a" else "", not client.busy)
		_explore_spotlight.set_skip("跳过远征引导")
		_explore_spotlight.present(step, target, copy, speaker, settings["低动态"], settings["大字"], prompt)
		return
	_hide_explore_spotlight()
	match step:
		"explore-move":
			_explore_ui.present_guide(step, "沈砚 · 探索移动",
				"用 WASD / 方向键 或 点击地面 沿林道前进。左上角随时可查看本趟目标。", false, false)
		"explore-map":
			_explore_ui.present_guide(step, "沈砚 · 路线图",
				"按 [M] 或点右上 展开 可查看路线图，不同图标对应战斗、物资与远眺点，并会标记是否已交互。", true, true)
		"explore-interact":
			_explore_ui.present_guide(step, "沈砚 · 现场交互",
				"走近站点后，按 [E] 或直接点击地上标牌即可交互。", false, false)
		"contact-plan":
			_explore_ui.present_guide(step, "沈砚 · 战前方案",
				"刚才林道战后记下的战术方案，可在右侧「战前方案」点击采用生效。", true, false)
		"explore-overlook":
			_explore_ui.present_guide(step, "沈砚 · 防漏提醒",
				"两战已胜，记得先去 远眺点 执行「观察并记录」，再从 归路 安全返城。", true, false)
		_:
			_explore_ui.present_guide("", "", "")


func _advance_contact_spotlight() -> void:
	if _explore_guide_active_step == "contact-deploy-4a":
		_explore_guide_contact_step = 1
	else:
		_explore_guide_contact_step = 2
	_render()


func _skip_explore_guide() -> void:
	_explore_guide_skipped = true
	_explore_guide_active_step = ""
	_hide_explore_spotlight()
	if is_instance_valid(_explore_ui):
		_explore_ui.present_guide("", "", "")
	if is_instance_valid(_battle_guide_card):
		_battle_guide_card.hide()
	_render()
	_schedule_battle()


func _on_explore_guide_action(action: String) -> void:
	if action == "skip":
		_skip_explore_guide()
		return
	match _explore_guide_active_step:
		"explore-map": _explore_guide_map_done = true
		"contact-plan": _explore_guide_plan_dismissed = true
		"explore-overlook": _explore_guide_overlook_dismissed = true
		"battle-controls": _explore_guide_battle_done = true
	_render()


func _ensure_battle_guide_card() -> void:
	if _battle_guide_layer != null:
		return
	_battle_guide_layer = CanvasLayer.new()
	_battle_guide_layer.layer = 6
	add_child(_battle_guide_layer)
	var root_box := Control.new()
	root_box.mouse_filter = MOUSE_FILTER_IGNORE
	_battle_guide_layer.add_child(root_box)
	root_box.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_battle_guide_card = Panel.new()
	_battle_guide_card.mouse_filter = MOUSE_FILTER_PASS
	var plate := StyleBoxFlat.new()
	plate.bg_color = Color("221912f2")
	plate.border_color = Color("c69a5c")
	plate.set_border_width_all(1)
	plate.border_width_left = 4
	plate.set_corner_radius_all(5)
	plate.shadow_size = 7
	plate.shadow_color = Color("0b0806a3")
	_battle_guide_card.add_theme_stylebox_override("panel", plate)
	root_box.add_child(_battle_guide_card)
	var stack := VBoxContainer.new()
	stack.mouse_filter = MOUSE_FILTER_IGNORE
	stack.add_theme_constant_override("separation", 6)
	_battle_guide_card.add_child(stack)
	stack.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	stack.offset_left = 15.0
	stack.offset_right = -14.0
	stack.offset_top = 10.0
	stack.offset_bottom = -10.0
	var top := HBoxContainer.new()
	top.mouse_filter = MOUSE_FILTER_IGNORE
	top.add_theme_constant_override("separation", 8)
	stack.add_child(top)
	_battle_guide_speaker = Label.new()
	_battle_guide_speaker.mouse_filter = MOUSE_FILTER_IGNORE
	_battle_guide_speaker.size_flags_horizontal = SIZE_EXPAND_FILL
	_battle_guide_speaker.add_theme_font_override("font", _field_title_font if _field_title_font != null else ui_font)
	_battle_guide_speaker.add_theme_color_override("font_color", Color("e8c488"))
	top.add_child(_battle_guide_speaker)
	_battle_guide_ack = Button.new()
	_battle_guide_ack.text = "知道了"
	_battle_guide_ack.theme_type_variation = &"TownQuick"
	_battle_guide_ack.focus_mode = FOCUS_NONE
	_battle_guide_ack.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	_battle_guide_ack.add_theme_font_override("font", ui_font)
	_battle_guide_ack.pressed.connect(func() -> void:
		_explore_guide_battle_done = true
		_present_battle_guide(true)
		_schedule_battle()
	)
	top.add_child(_battle_guide_ack)
	_battle_guide_skip = Button.new()
	_battle_guide_skip.text = "跳过远征引导"
	_battle_guide_skip.theme_type_variation = &"TownPill"
	_battle_guide_skip.focus_mode = FOCUS_NONE
	_battle_guide_skip.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	_battle_guide_skip.add_theme_font_override("font", ui_font)
	_battle_guide_skip.modulate = Color("d8cab8")
	_battle_guide_skip.pressed.connect(_skip_explore_guide)
	top.add_child(_battle_guide_skip)
	_battle_guide_body = Label.new()
	_battle_guide_body.mouse_filter = MOUSE_FILTER_IGNORE
	_battle_guide_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_battle_guide_body.add_theme_font_override("font", ui_font)
	_battle_guide_body.add_theme_color_override("font_color", Color("f2e5cd"))
	_battle_guide_body.add_theme_constant_override("line_spacing", 3)
	stack.add_child(_battle_guide_body)
	_battle_guide_card.hide()
	resized.connect(_layout_battle_guide_card)


func _present_battle_guide(show_combat: bool) -> void:
	var snapshot: Variant = view.get("battle_view")
	var active: bool = show_combat and _explore_guide_enabled and not _explore_guide_skipped \
		and not _explore_guide_battle_done and view.get("tutorial_area", false) \
		and snapshot is Dictionary and str(snapshot.get("encounter", "")) == "INTRO-EN01" \
		and not snapshot.get("finished", false) \
		and model.get("active") == null
	if not active:
		if _explore_guide_active_step == "battle-controls":
			_explore_guide_active_step = ""
		if is_instance_valid(_battle_guide_card):
			_battle_guide_card.hide()
		return
	_ensure_battle_guide_card()
	_explore_guide_active_step = "battle-controls"
	_battle_guide_speaker.text = "◆  沈砚 · 战斗操控"
	_battle_guide_body.text = "战斗会按拍自动推进：按 [空格] 可暂停/继续，点击场上单位查看属性与意图；左下可调倍速，右下可查看战报或撤退。"
	_battle_guide_card.show()
	_layout_battle_guide_card()
	_layout_battle_guide_card.call_deferred()


func _layout_battle_guide_card() -> void:
	if not is_instance_valid(_battle_guide_card) or not _battle_guide_card.visible:
		return
	var view_size := get_viewport_rect().size
	var unit := clampf(minf(view_size.x / 1280.0, view_size.y / 760.0), 0.55, 1.4)
	var large: bool = settings["大字"]
	var board_rect := board.get_global_rect() if is_instance_valid(board) and board.size.x > 100.0 \
		else Rect2(Vector2(18.0, 82.0), Vector2(view_size.x - _side_panel.size.x - 36.0, view_size.y - 160.0))
	var max_w := maxf(300.0, board_rect.size.x - 28.0)
	var width := clampf((620.0 if large else 530.0) * unit, 300.0, max_w)
	var speaker_px := maxi(13, roundi((18.0 if large else 15.0) * unit))
	var body_px := maxi(13, roundi((18.0 if large else 14.0) * unit))
	var btn_px := maxi(12, roundi((15.0 if large else 13.0) * unit))
	_battle_guide_speaker.add_theme_font_size_override("font_size", speaker_px)
	_battle_guide_body.add_theme_font_size_override("font_size", body_px)
	for btn: Button in [_battle_guide_ack, _battle_guide_skip]:
		btn.add_theme_font_size_override("font_size", btn_px)
		btn.custom_minimum_size.y = maxf(24.0, roundf((30.0 if large else 25.0) * unit))
	var inner_w := maxf(180.0, width - 32.0)
	var text_h := ui_font.get_multiline_string_size(_battle_guide_body.text, HORIZONTAL_ALIGNMENT_LEFT, inner_w, body_px,
		-1, TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE).y
	var header_h := maxf((_field_title_font if _field_title_font != null else ui_font).get_height(speaker_px),
		_battle_guide_skip.custom_minimum_size.y)
	var height := ceilf(header_h + text_h + 30.0)
	var left_x := maxf(board_rect.position.x + 14.0, 22.0 * unit)
	var top_y := maxf(board_rect.position.y + 12.0, 86.0 * unit)
	_battle_guide_card.position = Vector2(left_x, top_y).round()
	_battle_guide_card.size = Vector2(width, height).round()


func _fit_explore_drawer(panel: String) -> void:
	if _explore_walk_mode and _explore_panel == panel and confirmation.is_empty() and not settings_open:
		_explore_ui.resize_content(actions.get_combined_minimum_size().y)


func _explore_controls_available() -> bool:
	return _explore_walk_mode and not client.blocked and not _explore_contact_wait and not _explore_event_active() \
		and not settings_open and not captions_open and confirmation.is_empty() and not _closing and not _returning_to_menu


func _explore_hud_action(key: String) -> void:
	if not _explore_full_bleed or client.busy or _explore_contact_wait or _explore_event_active():
		return
	if key == "explore-close" and not confirmation.is_empty():
		_cancel_confirmation()
		return
	if not _explore_walk_mode and (not _contact_shell() or settings_open or captions_open or not confirmation.is_empty()):
		return
	if not _contact_shell() and not _explore_controls_available():
		return
	if _contact_shell() and key not in ["settings", "explore-menu", "explore-close"]:
		return
	_dismiss_explore_notice()
	if key == "settings":
		_show_settings()
		return
	var mode: String = {"field-items": "items", "explore-team": "team", "explore-log": "log",
		"explore-goal": "goal", "explore-map": "map", "explore-menu": "menu"}.get(key, "")
	_explore_panel = "" if mode == _explore_panel else mode
	if _explore_panel == "map":
		_explore_guide_map_done = true
	_explore_queue = ""
	_reset_explore_input()
	field_items_open = _explore_panel == "items"
	if not field_items_open:
		pouch_item = ""
		pouch_targets.clear()
	_overlook_open = false
	focus_key = "explore-close" if not _explore_panel.is_empty() else key
	_render()
	_action_scroll.set_deferred("scroll_vertical", 0)


func _explore_panel_actions() -> void:
	if _contact_shell() and _explore_panel.is_empty():
		_contact_deployment_actions()
		return
	match _explore_panel:
		"items":
			_consumables_actions(false)
			if view.get("route", {}).get("medical", false):
				_input_action("使用额外救护 · 剩余 %d 份" % int(view.medical), "medical", [],
					"消耗 1 份随队救护，恢复受伤的站立队员。")
		"team":
			_explore_roster_cards()
			_town_rule(actions)
			_plan_actions()
			_field_equipment()
			_field_skill_books()
		"log":
			_explore_log()
		"goal":
			_label(actions, _explore_goal_text().trim_suffix("  ▸"), GOLD, 18)
			if not view.get("memory_expedition", "").is_empty():
				_ado_passage(actions, MemoryCopy.pages(MemoryCopy.stage(view.memory_expedition) + ".HUNT_DEPART"))
			if view.get("tutorial_area", false):
				_label(actions, ChapterCopy.text("UI.S04.HUD.TUT01_GUIDE"), MUTED, 16)
			var contract: Dictionary = view.get("material_goal", {})
			if not contract.is_empty():
				_label(actions, "材料委托 · %s" % _service_cost(contract.materials), INK, 16)
		"menu":
			_button("返回布阵" if _contact_shell() else "继续行军", "explore-resume", _explore_hud_action.bind("explore-close"))
			_button("设置", "settings", _show_settings)
			_button("返回主菜单", "return-menu", _return_to_menu)


func _explore_log() -> void:
	var snapshot: Variant = view.get("battle_view")
	var recent_battle: bool = snapshot is Dictionary and snapshot.get("finished", false)
	if recent_battle:
		_finished_battle(snapshot, true)
		_town_rule(actions)
	_label(actions, "行动记录", GOLD, 17)
	var history: Array = model.get("history", [])
	if history.is_empty():
		_label(actions, "本次行军暂无已记录内容。", MUTED, 16)
	var shown_logs := 0
	for index in range(history.size() - 1, -1, -1):
		if shown_logs >= 12:
			break
		var entry: Dictionary = history[index]
		var title := str(entry.get("title", "")).strip_edges()
		if title.is_empty() or title.contains("领取材料或留在原处") or title.contains("暂留原处"):
			continue
		_label(actions, "第 %d 日 · %s" % [int(entry.day), title], MUTED, 16)
		shown_logs += 1
	var trip: Dictionary = view.get("last_trip", {})
	if not trip.is_empty():
		_town_rule(actions)
		_label(actions, "上趟结算", GOLD, 18)
		_summary(trip)


func _contact_deployment_actions() -> void:
	var field: Dictionary = model.get("map", {})
	var enemies: Array = field.get("enemy_preview", [])
	if view.get("region") in ["RG02", "RG03"] and not view.get("party", []).any(func(member: Dictionary) -> bool:
			return member.deployed and member.hp > 0 and not str(member.unit_id).begins_with("PET-")):
		_label(actions, SevStory.FOREST_AMBIENCE if view.region == "RG03" else AdoStory.FORTRESS_AMBIENCE, MUTED, 17)
	var id: String = view.get("memory_expedition", "")
	if not id.is_empty() and enemies.any(func(enemy: Dictionary) -> bool: return enemy.kind == id):
		_label(actions, MemoryCopy.ui(id, "HUD.BOSS_PREVIEW"), GOLD, 16)
		_ado_passage(actions, MemoryCopy.pages(MemoryCopy.stage(id) + ".PRE_BATTLE_SENSE"))
	if not enemies.is_empty():
		var outlook := HFlowContainer.new()
		outlook.add_theme_constant_override("h_separation", 6)
		outlook.add_theme_constant_override("v_separation", 4)
		actions.add_child(outlook)
		var count := _label(outlook, "来敌 %d 人" % enemies.size(), GOLD, 15)
		count.autowrap_mode = TextServer.AUTOWRAP_OFF
		count.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		var group := ButtonGroup.new()
		group.allow_unpress = true
		for enemy: Dictionary in enemies:
			var chip := _button("%s %s" % [enemy.badge, enemy.name], "inspect-enemy-" + enemy.id,
				_select_contact_enemy.bind(enemy.id), not client.busy, outlook)
			_style_inspection_action(chip, "TownPill")
			chip.tooltip_text = "定位并查看" + str(enemy.name) + "情报"
			chip.toggle_mode = true
			chip.button_group = group
			chip.set_pressed_no_signal(board.contact_enemy_id == enemy.id)
		_contact_enemy_card(enemies)
		_town_rule(actions)

	var party: Array = view.get("party", [])
	var member := _selected_town_member(party)
	if not member.is_empty():
		_town_selected_deployment(member, field.get("deploy_cells", []), false, actions)
		if view.get("skill_books", {}).get("members", {}).has(member.instance_id):
			_town_rule(actions)
			_label(actions, "技能与自动战斗", GOLD, 16)
			_skill_book_actions(member.instance_id, actions)
	_town_roster_drop_styles.clear()
	_town_roster_zone(party, false, true)
	_plan_actions()

	var blocker := str(view.get("route", {}).get("deployment_error", ""))
	var empty := int(view.get("resources", {}).get("battle_used", 0)) == 0
	if empty:
		_label(actions, "至少上阵一名可参战队员。", ALERT, 15)
	elif not blocker.is_empty():
		_label(actions, blocker, ALERT, 15)
	_town_departure.show()
	_town_rule(_town_departure)
	var footer := _explore_action_row(_town_departure)
	_style_town_action(_input_action("返回道路", "retreat", [], "", true, footer), "TownQuick", 16, 42)
	var fight := _input_action("确认开战", "fight", [], "", blocker.is_empty() and not empty, footer)
	_style_town_action(fight, "TownDepart", 16, 42)
	fight.size_flags_stretch_ratio = 1.3
	_contact_fight_button = fight


func _select_contact_enemy(id: String) -> void:
	board.select_contact_enemy(id)
	_render()


func _contact_enemy_card(enemies: Array) -> void:
	if board.contact_enemy_id.is_empty():
		return
	var target := {}
	for enemy: Dictionary in enemies:
		if str(enemy.get("id", "")) == board.contact_enemy_id:
			target = enemy
			break
	if target.is_empty():
		return
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", _box("2a1c14d9", "c68c5399", 5, 10))
	actions.add_child(card)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	card.add_child(box)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	box.add_child(head)
	var title := _label(head, "%s · %s" % [str(target.get("badge", "敌")), str(target.get("name", ""))], GOLD, 16)
	title.size_flags_horizontal = SIZE_EXPAND_FILL
	var close := _button("×", "inspect-enemy-close", _select_contact_enemy.bind(""), true, head)
	_style_inspection_action(close, "TownPill")
	var stats: Dictionary = target.get("stats", {})
	var atk_type := str(target.get("attack_type", "physical")).to_lower()
	var is_mag := atk_type in ["mag", "magic", "magical"]
	var atk_val := int(stats.get("magic_attack", stats.get("matk", 0))) if is_mag \
		else int(stats.get("physical_attack", stats.get("patk", stats.get("atk", 0))))
	var atk_label := ("法攻 %d" if is_mag else "物攻 %d") % atk_val
	var pdef := int(stats.get("physical_defense", stats.get("pdef", 0)))
	var mdef := int(stats.get("magic_defense", stats.get("mdef", 0)))
	var summary := "生命 %d · %s · 物防/法防 %d/%d · 射程 %d" % [
		int(target.get("hp", stats.get("hp", 0))), atk_label,
		pdef, mdef, int(target.get("range", 1))]
	_label(box, summary, INK, 14)
	var moves: Array = target.get("moves", [])
	if not moves.is_empty():
		var move_parts: PackedStringArray = []
		for mv: Dictionary in moves:
			var mname := str(mv.get("name", ""))
			if not mname.is_empty():
				move_parts.append("%s（蓄力%d拍 · 射程%d）" % [mname, int(mv.get("windup", 0)), int(mv.get("range", 1))])
		if not move_parts.is_empty():
			_label(box, "招式：" + " / ".join(move_parts), MUTED, 13)


func _explore_action_row(parent: Container) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.size_flags_horizontal = SIZE_EXPAND_FILL
	parent.add_child(row)
	return row


func _explore_roster_cards() -> void:
	var deployed_list: Array[Dictionary] = []
	var reserve_list: Array[Dictionary] = []
	for member: Dictionary in view.get("party", []):
		if bool(member.get("deployed", false)):
			deployed_list.append(member)
		else:
			reserve_list.append(member)
	for section: Array in [["已上阵", deployed_list], ["预备队员", reserve_list]]:
		var members: Array = section[1]
		if members.is_empty():
			continue
		_label(actions, "%s (%d)" % [section[0], members.size()], GOLD if section[0] == "已上阵" else MUTED, 15)
		var grid := GridContainer.new()
		grid.columns = 2
		grid.size_flags_horizontal = SIZE_EXPAND_FILL
		grid.add_theme_constant_override("h_separation", 8)
		grid.add_theme_constant_override("v_separation", 6)
		actions.add_child(grid)
		for member: Dictionary in members:
			var row := TownRosterRow.new()
			grid.add_child(row)
			row.present(member, _name(member), false, settings["大字"], ui_font, false, false)


func _dismiss_explore_notice() -> void:
	notice.text = ""
	_explore_ui.present_toast("")


func _explore_has_site_panel() -> bool:
	var route: Dictionary = view.get("route", {})
	if route.get("safe_return", false) or route.get("camp", false) or route.get("station", false) \
			or route.get("medical", false) or not route.get("next_regions", []).is_empty():
		return true
	if not view.get("handbook_event", {}).is_empty() or not view.get("field_book_rewards", {}).get("offer", {}).is_empty():
		return true
	if not view.get("letter_thread", {}).is_empty() or not view.get("protection_cases", {}).get("field", []).is_empty():
		return true
	var site := str(view.get("site", ""))
	return (view.get("tutorial_area", false) and site in ["I", "A", "B_SUPPORT", "B_MATERIAL", "C", "D", "G"]) \
		or ExploreEventScripts.matches_site_narrative(site, model.get("active"))


func _explore_is_site_target(site: String) -> bool:
	return site in view.get("route", {}).get("nearby", [])


func _request_explore_interaction(site: String) -> void:
	if site.is_empty() or not _explore_controls_available() or not _explore_panel.is_empty():
		return
	if client.busy or board.stage.explore_walking():
		_explore_queued_site = site
		_explore_queue = "<interact>"
		return
	if _explore_is_site_target(site):
		_reset_explore_input()
		if site == view.get("site"):
			_open_explore_site_panel()
		else:
			_explore_waiting_site = site
			if not client.submit("interact", [site]):
				_explore_waiting_site = ""
		return
	for entry: Dictionary in model.get("map", {}).get("objects", []):
		if entry.id == site and entry.get("near", false) and entry.get("visible", false) and entry.has("command"):
			var command: String = entry.command
			if command in ["rub 1", "rub 2"]:
				_explore_waiting_site = entry.get("site", "")
				if not client.submit("rub", [command.get_slice(" ", 1)]):
					_explore_waiting_site = ""
			return


func _explore_event_active() -> bool:
	return not _explore_event_scene.is_empty()


func _explore_location_key() -> String:
	return "%s/%s" % [view.get("region", ""), view.get("site", "")]


func _explore_narrative_key(id: String) -> String:
	return "%s/%s" % [_explore_location_key(), id]


func _is_seen_explore_narrative(active: Dictionary) -> bool:
	var id := str(active.get("id", ""))
	return _explore_full_bleed and (not id.is_empty()) \
		and (_explore_seen_narrative.has(_explore_narrative_key(id)) or _explore_seen_narrative.has(id))


func _can_fast_render_explore_walk() -> bool:
	if not _explore_last_walkto or not _explore_walk_mode or not _can_mount_explore() or _field_contact():
		return false
	if not _explore_panel.is_empty() or _explore_event_active() or settings_open or captions_open \
			or not confirmation.is_empty() or _first_expedition_open or client.blocked or _is_battle_finishing():
		return false
	if str(view.get("site", "")) != _explore_rendered_site or str(view.get("region", "")) != _explore_rendered_region:
		return false
	if theme.default_font_size != (24 if settings["大字"] else 16):
		return false
	if not notice.text.strip_edges().is_empty():
		return false
	var active: Variant = model.get("active")
	if ExploreEventScripts.is_auto_narrative(active) and not _is_seen_explore_narrative(active):
		return false
	if _explore_guide_enabled and not _explore_guide_skipped and view.get("tutorial_area", false):
		if _compute_explore_guide_step() != _explore_guide_active_step:
			return false
	return true


func _render_explore_walk_fast() -> void:
	_explore_last_walkto = false
	board.set_explore_mode(true, _explore_controls_available() and _explore_panel.is_empty())
	board.update_board(model, selected_id, save_version, settings["低动态"], false, false)
	var route: Dictionary = view.get("route", {}).duplicate()
	route["observed"] = view.get("observation") is Dictionary
	var store: Dictionary = view.get("resources", {})
	var site := _explore_display_site(route)
	_explore_ui.present({
		"location": str(view.get("region_name", "灰栎边道")) + " · " + site,
		"goal": _explore_goal_text(),
		"battle_cost": "战斗 Cost %d/%d" % [int(store.get("battle_used", 0)), int(view.get("budget", {}).get("battle", 0))],
		"resources": "铜币 %d   结晶 %d   补给 %d   第 %d 日" % [int(store.get("copper", 0)),
			int(store.get("crystal", 0)), int(view.get("supply", 0)), int(view.get("day", 0))],
		"materials": _material_totals.text,
		"items": "道具 %d/4" % int(view.get("consumables", {}).get("slots", 0)),
	}, model.get("map", {}), route, Board.REGION_ROUTE_ART.get(view.get("region"), ""),
		settings["大字"], settings["低动态"], client.busy)


func _try_open_explore_narrative(render_now := false) -> bool:
	if not _explore_auto_narrative_enabled or not _explore_walk_mode or not _explore_controls_available() or not _explore_panel.is_empty() \
			or client.busy or _explore_event_active() or not _explore_narrative_request.is_empty() \
			or board.stage.explore_walking():
		return false
	if not _ado_field_story.is_empty():
		var lines: Array[Dictionary] = []
		for page: String in MemoryCopy.pages(_ado_field_story):
			lines.append({"location": view.region_name, "speaker": "", "text": page})
		_ado_field_story = ""
		_explore_event_scene = {"title": "回声林海讨伐" if view.memory_expedition == "MG02" else "断誓堡垒讨伐", "lines": lines, "choices": []}
		_explore_event_at = _explore_location_key()
		_dismiss_explore_notice()
		_reset_explore_input()
		_explore_queue = ""
		_explore_event.play(_explore_event_scene, settings["大字"], settings["低动态"])
		if render_now:
			_render()
		return true
	var active: Variant = model.get("active")
	if not ExploreEventScripts.is_auto_narrative(active) or _is_seen_explore_narrative(active):
		var loc_key := _explore_location_key()
		var active_id := str(active.get("id", "")) if active is Dictionary else ""
		if not _explore_postbattle_handoff_done.has(loc_key) and _has_pending_postbattle_reward() \
				and _explore_has_site_panel() \
				and (_is_postbattle_narrative(active_id) or _explore_postbattle_handoff_pending == loc_key):
			_explore_postbattle_handoff_done[loc_key] = true
			_explore_postbattle_handoff_pending = ""
			_open_explore_site_panel(render_now)
			return true
		return false
	var scene := ExploreEventScripts.build_narrative_scene(active, view, view.get("party", []))
	if scene.is_empty():
		return false
	_dismiss_explore_notice()
	_reset_explore_input()
	_explore_queue = ""
	_explore_event_scene = scene
	_explore_event_at = _explore_location_key()
	_explore_event.play(scene, settings["大字"], settings["低动态"])
	if render_now:
		_render()
	return true


func _advance_explore_narrative() -> void:
	if not _explore_event_active() or not _explore_event_scene.get("auto_narrative", false) \
			or client.busy or client.blocked or not _explore_narrative_request.is_empty():
		return
	var narrative_id := str(_explore_event_scene.get("narrative_id", ""))
	if narrative_id.is_empty():
		_explore_event.dismiss()
		return
	_explore_narrative_request = {
		"id": narrative_id,
		"cursor": int(_explore_event_scene.get("narrative_cursor", 0)),
		"version": int(client.frame.get("state_version", -1)),
	}
	_explore_event.set_working(true)
	if not client.submit("dialogue", ["next"]) and not client.busy:
		_finish_explore_narrative_request()


func _finish_explore_narrative_request() -> void:
	if _explore_narrative_request.is_empty():
		return
	var request := _explore_narrative_request
	_explore_narrative_request = {}
	if client.blocked or not _explore_event_active() or not _explore_event_scene.get("auto_narrative", false):
		return
	var active: Variant = model.get("active")
	var req_id := str(request.get("id", ""))
	if active is Dictionary and str(active.get("id", "")) == req_id:
		var new_cursor := int(active.get("cursor", 0))
		var total := maxi(1, int(active.get("line_count", 1)))
		if new_cursor > int(request.get("cursor", -1)):
			var next_line := ExploreEventScripts.build_narrative_line(active, view, view.get("party", []))
			var has_more := new_cursor + 1 < total
			_explore_event_scene["narrative_cursor"] = new_cursor
			_explore_event_scene["narrative_count"] = total
			_explore_event_scene["has_more"] = has_more
			_explore_event.append_line(next_line, has_more, new_cursor, total)
			return
	_explore_seen_narrative[_explore_narrative_key(req_id)] = true
	_explore_seen_narrative[req_id] = true
	_explore_event.set_working(false)
	_explore_event.dismiss()


func _open_explore_site_panel(render_now := true) -> void:
	if not _explore_controls_available() or client.busy or not _explore_has_site_panel():
		return
	var site := str(view.get("site", ""))
	if not site.is_empty() and site != "I":
		_explore_guide_interacted = true
	var active: Variant = model.get("active")
	var scene := ExploreEventScripts.build_site_scene(site, view, active, view.get("party", []), board)
	if scene.is_empty():
		return
	_add_explore_site_choices(scene, site)
	if ExploreEventScripts.matches_site_narrative(site, active):
		_explore_seen_narrative[_explore_narrative_key(active.id)] = true
	_dismiss_explore_notice()
	_reset_explore_input()
	_explore_queue = ""
	_explore_panel = ""
	_explore_event_scene = scene
	_explore_event_at = _explore_location_key()
	_explore_event.play(scene, settings["大字"], settings["低动态"])
	if render_now:
		_render()


func _add_explore_site_choices(scene: Dictionary, site: String) -> void:
	var choices: Array = scene.choices
	for choice: Dictionary in choices:
		if choice.command == "return":
			var risk := _field_return_consequence(site)
			var letters: Dictionary = view.get("letter_thread", {})
			var cases: Array = view.get("protection_cases", {}).get("field", [])
			var carried: Dictionary = view.get("field_book_rewards", {}).get("carried", {})
			var due: Array = view.get("rescue", {}).get("due", [])
			var simple_entrance: bool = site == "I" and letters.get("current_status", "") not in ["ACTIVE", "SIGNED"] \
				and cases.is_empty() and carried.is_empty() and due.is_empty()
			choice["confirm_text"] = "" if simple_entrance else risk
	for case: Dictionary in view.get("protection_cases", {}).get("field", []):
		_add_explore_protection_choices(choices, case)


func _add_explore_protection_choices(choices: Array, case: Dictionary) -> void:
	if case.has("receipt") or case.get("loaded", false):
		return
	var blocker := str(case.get("blocker", ""))
	var route_text := " → ".join(case.get("path_names", []))
	if case.has("protect"):
		var label := "装载两桶封水" if case.get("action") == "load" else str(case.action_label)
		var detail := "占用本趟 2 份材料回收额度。安全归城交给%s后才记收据。" % case.receiver if case.get("action") == "load" \
			else "由现场接收人或见证者签发回执，队伍可继续远征。"
		_add_explore_choice(choices, label, case.protect, detail, blocker)
	if case.has("receive"):
		_add_explore_choice(choices, "完成接收站交接", case.receive, "沿已清道路把%s交给%s。\n%s" %
			[case.subject, case.receiver, route_text], blocker)
	if case.has("return"):
		var label := "全队提前归城送医" if case.get("action") == "return" else "全队提前归城交接"
		var detail := "结束本趟远征，将%s交给%s，第 %d 日结算。\n%s" % [
			case.subject, case.receiver, int(case.return_day), route_text]
		_add_explore_choice(choices, label, case["return"], _day_consequence(detail), blocker)
	if case.get("action") == "escort" and not case.has("transit") and blocker.is_empty():
		for member: Dictionary in case.get("leaders", []):
			var detail := "%s离队护送%s，出征 Cost %d 仍计入本趟。在%s交接，结算时护送者回留城名册。\n%s" % [
				_name(member), case.subject, int(member.cost), case.receiver, route_text]
			_add_explore_choice(choices, "派出护送 · %s（出征 Cost %d）" % [_name(member), int(member.cost)], member.escort, detail)
		for member: Dictionary in case.get("deployed", []):
			_add_explore_choice(choices, "转为预备 · " + _name(member), ["deploy", member.instance_id, "off"], "")
	var trade: Dictionary = case.get("trade", {})
	for quote: Dictionary in trade.get("quotes", []):
		_add_explore_choice(choices, "选择 %s · %s" % [quote.name, quote.selection],
			["event", "EV07", "trade", quote.selection, "CONFIRM"], trade.warning + "\n" + quote.description)


func _add_explore_choice(choices: Array, label: String, request: Array, detail: String, blocker := "") -> void:
	if not request.is_empty():
		choices.append({"label": label, "command": request[0], "args": request.slice(1),
			"primary": false, "enabled": blocker.is_empty(), "hint": blocker, "confirm_text": detail})


func _select_explore_event_choice(action: Dictionary) -> void:
	if action.get("back_to_event", false):
		_explore_event.show_error("", _explore_event_scene)
		return
	if action.get("close_only", false) or action.get("command") == "close":
		_explore_event.dismiss()
		return
	if client.busy or client.blocked or not action.get("enabled", true) or not _explore_event_request.is_empty():
		return
	if _explore_event_at != _explore_location_key() or view.get("phase") != "EXPLORE" or _field_contact():
		_explore_event.dismiss()
		return
	var confirmation_text: String = action.get("confirm_text", "")
	if not confirmation_text.is_empty():
		var confirmed := action.duplicate()
		confirmed.erase("confirm_text")
		confirmed.erase("subtitle")
		confirmed["primary"] = true
		var base_label := str(confirmed.get("label", ""))
		if not base_label.begins_with("确认"):
			var verb := "确认登记 · " if action.get("command") == "tutorial" and not action.get("args", []).is_empty() and str(action.args[0]) == "plan" else "确认 · "
			confirmed["label"] = verb + base_label
		var original: Dictionary = _explore_event_scene.lines.back()
		var line := original.duplicate()
		line.text = confirmation_text
		_explore_event.play({"title": _explore_event_scene.title, "lines": [line], "choices": [
			{"label": "返回选择", "command": "close", "args": [], "primary": false, "enabled": true,
				"hint": "", "back_to_event": true},
			confirmed
		]}, settings["大字"], settings["低动态"])
		return
	var carried_before: Dictionary = view.get("resources", {}).get("carried", {}).duplicate()
	_explore_event_request = {"action": action, "version": int(client.frame.state_version), "carried_before": carried_before}
	_explore_event.set_working(true)
	if not client.submit(action.command, action.args) and not client.busy:
		_finish_explore_event_request()


func _finish_explore_event_request() -> void:
	if _explore_event_request.is_empty():
		return
	var request := _explore_event_request
	_explore_event_request = {}
	if client.blocked or view.get("phase") != "EXPLORE" or _field_contact() or _explore_location_key() != _explore_event_at:
		_reset_explore_event()
		return
	if int(client.frame.get("state_version", -1)) <= int(request.version):
		var message := notice.text if not notice.text.is_empty() else "当前条件不允许，核对后可再次选择。"
		_dismiss_explore_notice()
		_explore_event.show_error(message, _explore_event_scene)
		return
	var carried_before: Dictionary = request.get("carried_before", {})
	var carried_after: Dictionary = view.get("resources", {}).get("carried", {})
	var gained_parts: PackedStringArray = []
	for mat_key: String in ["iron", "fiber", "herb", "crystal_shard"]:
		var delta := int(carried_after.get(mat_key, 0)) - int(carried_before.get(mat_key, 0))
		if delta > 0:
			gained_parts.append("%s +%d" % [CARGO_NAMES.get(mat_key, mat_key), delta])
	_dismiss_explore_notice()
	var action: Dictionary = request.action
	if action.command == "tutorial" and action.args == ["observe"] and view.get("observation") is Dictionary:
		var after := ExploreEventScripts.observation_after(_explore_event_scene, view, view.get("party", []))
		if not after.is_empty():
			_explore_event.play(after, settings["大字"], settings["低动态"])
			return
	_explore_event.set_working(false)
	_explore_event.dismiss()
	if not gained_parts.is_empty():
		notice.text = "已收入随行包裹：%s（安全归城后入库）" % "、".join(gained_parts)
		if is_instance_valid(_explore_ui):
			_explore_ui.present_toast(notice.text)


func _reset_explore_event() -> void:
	_explore_event_scene = {}
	_explore_event_request = {}
	_explore_narrative_request = {}
	_explore_event_at = ""
	if is_instance_valid(_explore_event):
		_explore_event.reset()


func _has_pending_postbattle_reward() -> bool:
	var site := str(view.get("site", ""))
	if site.is_empty() or site == "<null>":
		return false
	var cleared: Array = view.get("route", {}).get("cleared", [])
	if site not in cleared:
		return false
	if view.get("tutorial_area", false):
		var notes: Dictionary = view.get("choice_notes", {})
		if site == "A" and not view.get("plan_offers", []).is_empty() and str(notes.get("plan", "")).is_empty():
			return true
		if site == "G" and not view.get("gear_offers", []).is_empty() and str(notes.get("cache", "")).is_empty():
			return true
	if not view.get("field_book_rewards", {}).get("offer", {}).is_empty():
		return true
	return false


func _is_postbattle_narrative(narrative_id: String) -> bool:
	if narrative_id.is_empty():
		return false
	if narrative_id.ends_with("-first_win") or narrative_id.ends_with("-root_win"):
		return true
	var site := str(view.get("site", ""))
	var cleared: Array = view.get("route", {}).get("cleared", [])
	return not site.is_empty() and site in cleared \
		and ExploreEventScripts.matches_site_narrative(site, {"id": narrative_id})


func _close_explore_event() -> void:
	var was_auto: bool = _explore_event_scene.get("auto_narrative", false)
	var narrative_id := str(_explore_event_scene.get("narrative_id", ""))
	_reset_explore_event()
	if was_auto and not narrative_id.is_empty():
		_explore_seen_narrative[_explore_narrative_key(narrative_id)] = true
		_explore_seen_narrative[narrative_id] = true
		var loc_key := _explore_location_key()
		var want_handoff := _is_postbattle_narrative(narrative_id) \
			and _has_pending_postbattle_reward() \
			and not _explore_postbattle_handoff_done.has(loc_key)
		if want_handoff:
			_explore_postbattle_handoff_done[loc_key] = true
		var active: Variant = model.get("active")
		if active is Dictionary and str(active.get("id", "")) == narrative_id and not client.busy and not client.blocked:
			if want_handoff:
				_explore_postbattle_handoff_pending = loc_key
			client.submit("dialogue", ["skip"])
			return
		if want_handoff and _explore_has_site_panel():
			_open_explore_site_panel.call_deferred(true)
			return
	_render()


func _request_explore_walk(cell: Vector2i, axis := Vector2.ZERO, allow_pipeline := false) -> void:
	if not _explore_controls_available() or not _explore_panel.is_empty() or cell == Board.NO_CELL:
		return
	_dismiss_explore_notice()
	if client.busy or (board.stage.explore_walking() and not allow_pipeline):
		_explore_queued_cell = cell
		_explore_queue = "<walk>"
	elif board.explore_path_to(cell).size() >= 2:
		board.set_explore_step_axis(axis)
		client.submit("walkto", [str(cell.x), str(cell.y)])


func _on_explore_pipeline_ready() -> void:
	if not _explore_controls_available() or not _explore_panel.is_empty() or client.busy or _explore_held.is_empty():
		return
	var still_held: Array[int] = []
	for key: int in _explore_held:
		if Input.is_physical_key_pressed(key):
			still_held.append(key)
	if still_held.size() != _explore_held.size():
		_explore_held = still_held
		if _explore_held.is_empty():
			_explore_hold_chain = false
			_explore_hold_started_ms = 0
			_explore_tap_direction = Vector2.ZERO
			_explore_tap_anchor = NAN
			if _explore_queue == "<walk>":
				_explore_queue = ""
				_explore_queued_cell = Board.NO_CELL
			if is_instance_valid(board) and is_instance_valid(board.stage):
				board.stage.set_explore_hold(false)
			return
	var direction := _explore_input_direction()
	if direction.is_zero_approx():
		return
	var anchor := _explore_vertical_anchor_x
	var axis := direction if _explore_is_vertical(direction) else Vector2.ZERO
	_explore_hold_chain = true
	var target: Vector2i = board.explore_step(direction, anchor)
	if target != Board.NO_CELL:
		_request_explore_walk(target, axis, true)


func _request_explore_shortcut(site: String) -> void:
	if not _explore_controls_available() or client.busy or board.stage.explore_walking() \
			or view.get("route", {}).get("map_actions", {}).get(site) != "move":
		return
	_explore_panel = ""
	_explore_queue = ""
	_reset_explore_input()
	_dismiss_explore_notice()
	board.set_explore_step_axis(Vector2.ZERO)
	# Atlas shortcuts travel only. A deliberate site interaction starts the dialogue.
	board.prepare_field_art(site)
	if client.submit("move", [site]):
		_explore_ui.show_panel("", "")


func _finish_explore_request() -> void:
	var site := _explore_waiting_site
	_explore_waiting_site = ""
	var map: Dictionary = model.get("map") if model.get("map") is Dictionary else {}
	if view.get("phase") == "EXPLORE" and view.get("route", {}).get("contact_pending", false) \
			and not client.blocked and not settings["低动态"] and map.get("last_walk", []).size() >= 2 \
			and int(map.get("steps", 0)) > int(board.map_data.get("steps", 0)):
		_explore_contact_wait = true
		_reset_explore_input()
		_explore_queue = ""
		board.set_explore_mode(true, false)
		board.present_contact_approach(map)
		return
	var handoff_key := _explore_postbattle_handoff_pending
	_explore_postbattle_handoff_pending = ""
	if not site.is_empty() and view.get("site") == site and _explore_has_site_panel():
		_open_explore_site_panel(false)
	elif not handoff_key.is_empty() and handoff_key == _explore_location_key() \
			and _has_pending_postbattle_reward() and _explore_has_site_panel():
		_open_explore_site_panel(false)
	else:
		_try_open_explore_narrative(false)


func _on_explore_arrived() -> void:
	if _explore_contact_wait:
		_finish_explore_contact.call_deferred()
	elif not _try_open_explore_narrative(true):
		_drive_explore_walk.call_deferred()


func _explore_veil() -> ColorRect:
	if _explore_contact_veil == null:
		_explore_contact_veil = ColorRect.new()
		_explore_contact_veil.color = Color("211912")
		_explore_contact_veil.mouse_filter = MOUSE_FILTER_IGNORE
		_explore_contact_veil.z_index = 10
		add_child(_explore_contact_veil)
		_explore_contact_veil.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	return _explore_contact_veil


func _finish_explore_contact() -> void:
	if not _explore_contact_wait or is_instance_valid(_explore_contact_tween):
		return
	var veil := _explore_veil()
	veil.show()
	veil.modulate.a = 0
	_explore_contact_tween = create_tween().set_trans(Tween.TRANS_SINE)
	_explore_contact_tween.tween_property(veil, "modulate:a", 0.86, 0.10)
	_explore_contact_tween.tween_callback(_show_explore_contact_board)
	_explore_contact_tween.tween_property(veil, "modulate:a", 0.0, 0.16)
	_explore_contact_tween.finished.connect(func() -> void:
		_explore_contact_tween = null
		veil.hide()
	)


func _show_explore_contact_board() -> void:
	if _explore_contact_wait:
		_explore_contact_wait = false
		_render()
		board.finish_field_art_prefetch()


func _drive_explore_walk() -> void:
	if not _explore_controls_available() or not _explore_panel.is_empty() or client.busy or board.stage.explore_walking():
		return
	var queued := _explore_queue
	_explore_queue = ""
	if queued == "<walk>":
		_request_explore_walk(_explore_queued_cell)
	elif queued == "<interact>":
		_request_explore_interaction(_explore_queued_site)
	else:
		var holding := not _explore_held.is_empty()
		var direction := _explore_input_direction()
		var anchor := _explore_vertical_anchor_x
		if direction.is_zero_approx() and not holding:
			direction = _explore_tap_direction
			anchor = _explore_tap_anchor
		_explore_tap_direction = Vector2.ZERO
		if not direction.is_zero_approx():
			var axis := direction if _explore_is_vertical(direction) else Vector2.ZERO
			if holding:
				_explore_hold_chain = true
			var target: Vector2i = board.explore_step(direction, anchor)
			_request_explore_walk(target, axis)


func _explore_input_direction() -> Vector2:
	var keys := {}
	for key: int in _explore_held:
		keys[EXPLORE_KEYS[key]] = true
	var direction := Vector2.ZERO
	for axis: Vector2 in keys:
		direction += axis
	return direction.normalized()


func _explore_is_vertical(direction: Vector2) -> bool:
	return absf(direction.x) < 0.1 and absf(direction.y) > 0.5


func _refresh_explore_axis(previous: Vector2, direction: Vector2) -> void:
	if not _explore_is_vertical(direction):
		_explore_vertical_anchor_x = NAN
	elif not _explore_is_vertical(previous) or previous.y * direction.y < 0 or is_nan(_explore_vertical_anchor_x):
		_explore_vertical_anchor_x = board.explore_player_world_x()


func _reset_explore_input() -> void:
	_explore_held.clear()
	_explore_hold_chain = false
	_explore_hold_started_ms = 0
	_explore_tap_direction = Vector2.ZERO
	_explore_tap_anchor = NAN
	_explore_vertical_anchor_x = NAN
	if is_instance_valid(board) and is_instance_valid(board.stage):
		board.stage.set_explore_hold(false)


func _handle_explore_key(event: InputEventKey) -> bool:
	if not _explore_walk_mode or settings_open or not confirmation.is_empty():
		return false
	var key := int(event.physical_keycode if event.physical_keycode != 0 else event.keycode)
	if EXPLORE_KEYS.has(key):
		var previous := _explore_input_direction()
		if not event.pressed:
			_explore_held.erase(key)
			var held := _explore_input_direction()
			if _explore_held.is_empty():
				_explore_hold_chain = false
				_explore_hold_started_ms = 0
				_explore_tap_direction = Vector2.ZERO
				_explore_tap_anchor = NAN
				if _explore_queue == "<walk>":
					_explore_queue = ""
					_explore_queued_cell = Board.NO_CELL
			if is_instance_valid(board) and is_instance_valid(board.stage):
				board.stage.set_explore_hold(not _explore_held.is_empty())
			_refresh_explore_axis(previous, held)
			if not held.is_zero_approx():
				_drive_explore_walk.call_deferred()
			return _explore_panel.is_empty()
		if not _explore_controls_available() or not _explore_panel.is_empty():
			return false
		if not event.is_echo() and not _explore_held.has(key):
			var was_empty := _explore_held.is_empty()
			_explore_held.append(key)
			if was_empty:
				_explore_hold_chain = false
				_explore_hold_started_ms = Time.get_ticks_msec()
			if is_instance_valid(board) and is_instance_valid(board.stage):
				board.stage.set_explore_hold(true)
			var direction := _explore_input_direction()
			_refresh_explore_axis(previous, direction)
			_explore_tap_direction = direction
			_explore_tap_anchor = _explore_vertical_anchor_x
			_drive_explore_walk.call_deferred()
		return true
	if key == KEY_M and _explore_controls_available():
		if event.pressed and not event.is_echo() and not client.busy:
			_explore_hud_action("explore-map")
		return true
	if key in [KEY_E, KEY_ENTER, KEY_KP_ENTER] and _explore_controls_available() and _explore_panel.is_empty():
		var site: String = board.explore_interaction()
		var focused := get_viewport().gui_get_focus_owner()
		if key != KEY_E and (site.is_empty() or focused in [dialogue_next, dialogue_skip]):
			return false
		if event.pressed and not event.is_echo():
			_request_explore_interaction(site)
		return true
	return false


func _mount_town(active: bool) -> void:
	if active == _town_full_bleed:
		return
	_town_full_bleed = active
	var window := get_window()
	if active:
		if _town_ui == null:
			_town_ui = TownPresentation.new()
			add_child(_town_ui)
			_town_ui.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
			_town_ui.compose(_field_title_font, ui_font)
			_town_ui.action_requested.connect(_town_hud_action)
			_town_panel_style = _box("00000000", "00000000", 0, TownPresentation.DRAWER_CONTENT_MARGIN)
			_town_spotlight = TownSpotlight.new()
			add_child(_town_spotlight)
			_town_spotlight.compose(_field_title_font)
			_town_spotlight.next_requested.connect(_advance_dialogue.bind("next"))
			_town_event = TownEventDialogue.new()
			add_child(_town_event)
			_town_event.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
			_town_event.compose(_field_title_font, ui_font)
			_town_event.choice_selected.connect(_select_town_event_choice)
			_town_event.closed.connect(_close_town_event)
		_town_restore_aspect = window.content_scale_aspect
		window.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
		board.reparent(_town_ui.world, false)
		board.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		_side_panel.reparent(_town_ui.drawer, false)
		_side_panel.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		_subtitle_row.reparent(_town_ui.narrative_slot, false)
		_receipt_plate.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
		_receipt_text.add_theme_color_override("font_color", INK)
		notice.reparent(_town_notes, false)
		_frame.hide()
		_town_ui.show()
		_town_ui.set_drawer(_town_drawer_open, true)
	else:
		_town_guide_target_button = null
		_town_guide_day = -1
		_town_guide_new_blocker = false
		_town_spotlight.present("", null, "", "", true, false)
		_town_event.reset()
		_town_event_quest = ""
		_town_event_pending.clear()
		_town_ui.reset()
		_town_ui.hide()
		board.reparent(_map_column, false)
		_map_column.move_child(board, 0)
		_side_panel.reparent(_body, false)
		_side_panel.add_theme_stylebox_override("panel", _field_panel if _field_style else _standard_panel)
		_town_notes_scroll.hide()
		_town_notice_timer.stop()
		_timed_town_notice = ""
		_subtitle_row.reparent(_frame_stack, false)
		_receipt_plate.add_theme_stylebox_override("panel", _field_receipt_style)
		_receipt_text.add_theme_color_override("font_color", MUTED)
		notice.reparent(_frame_stack, false)
		notice.add_theme_font_size_override("font_size", 15)
		notice.add_theme_color_override("font_color", MUTED)
		for button in [dialogue_next, dialogue_skip]:
			button.theme_type_variation = &"FieldButton" if _field_style else &""
			button.remove_theme_font_size_override("font_size")
			button.alignment = HORIZONTAL_ALIGNMENT_LEFT
			button.custom_minimum_size.y = 0.0
		window.content_scale_aspect = _town_restore_aspect
		_frame.show()


func _town_guide_line(day: int) -> String:
	var target := _town_guide_target()
	if target != _town_guide_key:
		_town_guide_new_blocker = day > 0 and day == _town_guide_day \
			and not _town_guide_key.is_empty() and target in ["muster", "store"]
		_dismissed_town_guide_key = _town_guide_key
		_town_guide_key = target
	elif day != _town_guide_day:
		_town_guide_new_blocker = false
	_town_guide_day = day
	if target.is_empty() or target == _dismissed_town_guide_key or (day > 0 and not _town_guide_new_blocker):
		return ""
	match target:
		"commission": return "先到左侧的委任处登记吧。城墙可以晚修一截，回来的路不能再少一条。"
		"muster": return "到队伍整备处确认人手和站位。拿不准，就先看看建议部署。"
		"store": return "这一趟要带一份补给。先到远征补给处备好再走。"
		"departure-gate": return "人和补给都齐了。从北门出发，去灰栎边道。"
	return ""


func _present_town(guided: bool) -> void:
	var resources: Dictionary = view.get("resources", {})
	var purse := "铜币 %d    结晶 %d    补给 %d" % [
		int(resources.get("copper", 0)), int(resources.get("crystal", 0)), int(view.get("supply", 0))]
	var day := int(view.get("day", 0))
	var goal := _chapter_goal.text
	if goal.is_empty():
		goal = "查看任务与委托"
	var guide := _town_guide_line(day)
	var available: bool = not settings_open and not client.busy
	var confirming := not confirmation.is_empty()
	_town_event.z_index = -1 if confirming else 0
	_town_event.mouse_behavior_recursive = MOUSE_BEHAVIOR_DISABLED if confirming else MOUSE_BEHAVIOR_INHERITED
	_town_event.focus_behavior_recursive = FOCUS_BEHAVIOR_DISABLED if confirming else FOCUS_BEHAVIOR_INHERITED
	var tasks_popup := town_tab in ["tasks", "journal"] and not confirming
	var journal_key := _town_journal_key()
	if town_tab == "journal" and _town_drawer_open:
		_journal_read_key = journal_key
	var compact_popup: bool = not confirmation.is_empty() or not view.get("commissioned", false) \
		or town_tab == "commission" or (town_tab == "supplies" and not _town_has_expeditions())
	var formation := not compact_popup and town_tab == "roster"
	_town_ui.set_popup_mode(formation, compact_popup, tasks_popup, confirming)
	_town_ui.set_tutorial_active(guided)
	_town_ui.set_event_active(_town_event_active() and not confirming)
	_town_ui.present(day, goal, purse, _material_totals.text,
		"沈砚" if not guide.is_empty() else "", guide, settings["大字"], settings["低动态"], available,
		not journal_key.is_empty() and journal_key != _journal_read_key, _town_evidence_waiting())
	_town_ui.set_drawer(_town_drawer_open)
	_style_town_action(dialogue_next, "TownQuick", 14, 32.0)
	_style_town_action(dialogue_skip, "TownPill", 13, 30.0)
	for button in [dialogue_next, dialogue_skip]:
		button.size_flags_horizontal = SIZE_SHRINK_END
		button.size_flags_vertical = SIZE_SHRINK_CENTER
	_town_ui.set_narrative_visible(not _town_event_active() and not guided and not confirming \
		and not settings_open and _subtitle_row.visible)
	_present_town_notice(not guided and not confirming and not settings_open and _town_drawer_open)
	TownText.apply(_side_panel, _field_title_font)
	if available and not guided and (not _town_event_active() or confirming):
		if confirmation.is_empty():
			for key: String in _town_ui.buttons:
				var button: Button = _town_ui.buttons[key]
				if button.visible:
					command_buttons[key] = button
		else:
			command_buttons["settings"] = _town_ui.buttons["settings"]
			for key: String in ["opening-replay", "journal", "return-menu"]:
				_town_ui.buttons[key].disabled = true
	_present_town_spotlight(guided)


func _present_town_notice(available: bool) -> void:
	notice.visible = notice.visible and not notice.text.strip_edges().is_empty()
	_town_notes_scroll.visible = available and notice.visible
	var error := notice.text.strip_edges() == _town_notice_error and not _town_notice_error.is_empty()
	notice.add_theme_font_size_override("font_size", 16 if settings["大字"] else 14)
	notice.add_theme_color_override("font_color", ALERT if error else MUTED)
	_town_notes_scroll.custom_minimum_size.y = minf(46.0 if settings["大字"] else 36.0, _town_ui.drawer.size.y * 0.26)
	var transient := notice.text if _town_notes_scroll.visible and not error else ""
	if transient != _timed_town_notice:
		_timed_town_notice = transient
		if transient.is_empty():
			_town_notice_timer.stop()
		else:
			_town_notice_timer.start(3.0)


func _expire_town_notice() -> void:
	if _town_full_bleed and not _timed_town_notice.is_empty() and notice.text == _timed_town_notice:
		if get_viewport().gui_is_dragging():
			_town_notice_timer.start(0.25)
			return
		notice.text = ""
		notice.hide()
		_town_notes_scroll.hide()
	_timed_town_notice = ""


func _town_hud_action(key: String) -> void:
	if _town_event_active() and confirmation.is_empty():
		return
	match key:
		"opening-replay": _replay_opening()
		"settings": _show_settings()
		"journal":
			_town_drawer_open = true
			_town_tab("journal")
		"return-menu": _return_to_menu()
		"dismiss-town-guide":
			_dismissed_town_guide_key = _town_guide_target()
			_render()
		"open-town-tasks":
			if not _town_drawer_open and not _town_guide_applies() and not client.busy and not settings_open:
				_town_drawer_open = true
				_town_tab("tasks")
		"close-town-popup":
			if confirmation.is_empty():
				_close_town_drawer()
			else:
				_cancel_confirmation()


func _reconnect_runtime() -> void:
	if client.reconnect():
		_playback_running = false
		initial_snapshot = true
		_restore_after_reconnect = true
		notice.text = "正在重新连接并核对存档…"


func _open_session_directory() -> void:
	if OS.shell_open(data_dir) != OK:
		notice.text = "无法打开会话目录。\n" + data_dir


func _open_runtime_log() -> void:
	if OS.shell_open(client.runtime_log) != OK:
		notice.text = "无法打开运行时日志。\n" + client.runtime_log


func _render_subtitle() -> void:
	var lines: Array = view.get("opening_lines", [])
	var line: Variant = null
	var active: Variant = null
	if (not opened or captions_open) and not lines.is_empty():
		line = lines[caption_index]
	else:
		active = model.get("active")
		if active is Dictionary and (_explore_full_bleed or active.get("id") == "opening" or chapter_history_open or remembrance_history_open or _clue_book_open \
				or _town_event_active() or _explore_event_active() or _is_town_event_receipt(active)
				or _is_inline_field_receipt(active) or _is_seen_explore_narrative(active)):
			active = null
		if active is Dictionary:
			line = active["line"]
			if view.get("phase") == "TOWN" and notice.text == line["text"]:
				notice.text = ""
			if _is_ado_report_receipt(active):
				line = line.duplicate()
				if _ado_first_report_receipt.is_empty():
					line["text"] = ADO_REPORT_COPY["UI.S201.TIP.REPORT_REPLAY"]
					if active.id == ADO_CHAPTER_REPORT_RECEIPT:
						line["text"] += "第二章两份报告已齐。"
				else:
					line["text"] = _ado_first_report_receipt
			elif _is_sev_report_receipt(active):
				line = line.duplicate()
				line["text"] = SevStory.UI["TIP.REPORT_REPLAY"] if _sev_first_report_receipt.is_empty() else _sev_first_report_receipt
	var can_read: bool = opened and not captions_open and active is Dictionary and not settings_open \
		and confirmation.is_empty() and not client.blocked \
		and view.get("battle_memory", {}).is_empty() and view.get("town_memory", {}).is_empty()
	var show_memory_reply: bool = not _memory_reply.is_empty() and not captions_open and not settings_open \
		and confirmation.is_empty() and not client.blocked and not remembrance_history_open
	if show_memory_reply:
		can_read = false
	dialogue_next.visible = can_read
	dialogue_skip.visible = can_read
	var is_receipt: bool = line is Dictionary and line.get("receipt", false)
	var progress := ""
	if can_read:
		var cursor := int(active.cursor) + 1
		var count := int(active.line_count)
		progress = "%d/%d   " % [cursor, count]
		dialogue_next.text = "完成阅读" if cursor == count else ("继续" if is_receipt else "下一句")
		dialogue_skip.text = "略过记录" if is_receipt else "跳过对白"
		dialogue_next.disabled = client.busy
		dialogue_skip.disabled = client.busy
		command_buttons["dialogue next"] = dialogue_next
		command_buttons["dialogue skip"] = dialogue_skip
	else:
		command_buttons.erase("dialogue next")
		command_buttons.erase("dialogue skip")
	_receipt_plate.visible = is_receipt and can_read
	_receipt_text.text = progress + "行程记录　" + str(line.text) if _receipt_plate.visible else ""
	subtitles.text = _memory_reply if show_memory_reply else (
		progress + "%s   %s" % [line.speaker, line.text] if line is Dictionary and not is_receipt else "")
	subtitles.visible = not subtitles.text.is_empty()


func _is_inline_field_receipt(active: Dictionary) -> bool:
	var id: String = active.get("id", "")
	if not _explore_full_bleed or not id.begins_with("trip-"):
		return false
	var kind := id.get_slice("-", 2)
	if _contact_shell():
		return kind in ["contact", "root"]
	return ExploreEventScripts.matches_site_narrative(str(view.get("site", "")), active) \
		and int(active.get("line_count", 0)) == 1 and active.get("line", {}).get("receipt", false)


func _advance_dialogue(action: String) -> void:
	client.submit("dialogue", [action])


func _is_town_event_receipt(active: Dictionary) -> bool:
	# The authored scene already presents this receipt. Preserve it in the save and keep other dialogue intact.
	if view.get("phase") != "TOWN" or int(active.get("line_count", 0)) != 1 \
			or not active.get("line", {}).get("receipt", false):
		return false
	var id: String = active.get("id", "")
	return id.get_slice_count("-") == 3 and id.get_slice("-", 0) == "quest" \
		and id.get_slice("-", 1) in TownQuestScripts.IDS and id.get_slice("-", 2) in TownQuestScripts.STAGES


func _town_event_active() -> bool:
	return not _town_event_quest.is_empty()


func _town_evidence_scene(quest_id: String, stage: String, replay := false) -> Dictionary:
	var scene := TownQuestScripts.build_scene(quest_id, stage, view, replay)
	for choice: Dictionary in scene.get("choices", []):
		if choice.command == "recover" and not choice.enabled:
			var team_hint := _rescue_team_hint(choice.hint)
			if not team_hint.is_empty():
				choice.hint = "队伍整备 · " + team_hint
	return scene


func _open_town_event(quest_id: String) -> void:
	if _town_event_active() or client.busy or client.blocked or settings_open or not confirmation.is_empty():
		return
	var stage: String = TownQuestScripts.evidence(quest_id, view).get("stage", "")
	var replay := stage == "done"
	var scene := _town_evidence_scene(quest_id, stage, replay)
	if scene.is_empty():
		return
	_town_event_quest = quest_id
	_town_drawer_open = false
	_clear_town_notice()
	_town_event.play(scene, settings["大字"], settings["低动态"])
	_render()


func _select_town_event_choice(action: Dictionary) -> void:
	if action.command == "close":
		_town_event.dismiss()
		return
	if not _town_event_pending.is_empty() or client.busy or client.blocked or not action.enabled:
		return
	var stage: String = TownQuestScripts.evidence(_town_event_quest, view).get("stage", "")
	var scene := _town_evidence_scene(_town_event_quest, stage)
	if not scene.get("choices", []).any(func(choice: Dictionary) -> bool:
		return choice.command == action.command and choice.args == action.args and choice.enabled):
		_town_event.show_error("条件已变化，请核对后再选择。", scene)
		return
	_town_event_pending = {"command": action.command, "args": action.args, "stage": stage, "version": int(client.frame.state_version),
		"title": scene.title, "after_lines": scene.after_lines if action.command == "quest" else []}
	_town_event.set_working(true)
	if not client.submit(action.command, action.args) and not client.busy and not _town_event_pending.is_empty():
		_finish_town_event_request()


func _finish_town_event_request() -> void:
	if _town_event_pending.is_empty():
		return
	var request := _town_event_pending
	_town_event_pending = {}
	var stage: String = TownQuestScripts.evidence(_town_event_quest, view).get("stage", "")
	var advanced: bool
	match request.command:
		"recover": advanced = view.get("phase") == "BATTLE" and view.get("original_investigation", {}).get("state") == "battle"
		"clue": advanced = stage == "field"
		_: advanced = stage == {"record": "witness", "witness": "collect", "collect": "done"}.get(request.stage)
	if int(client.frame.get("state_version", -1)) <= request.version or not advanced:
		var message := _town_notice_error if not _town_notice_error.is_empty() else "委托未推进，请核对条件后重试。"
		var scene := _town_evidence_scene(_town_event_quest, request.stage)
		_clear_town_notice()
		_town_event.show_error(message, scene)
		return
	if request.after_lines.is_empty():
		_town_event.set_working(false)
		_town_event.dismiss()
	else:
		_town_event.play({"title": request.title, "lines": request.after_lines, "choices": []}, settings["大字"], settings["低动态"])


func _close_town_event() -> void:
	var quest_id := _town_event_quest
	_town_event_quest = ""
	_town_drawer_open = true
	focus_key = _town_event_key(quest_id)
	_render()

func _show_opening_layer() -> void:
	if _opening_dialogue == null:
		_opening_dialogue = OpeningDialogue.new()
		add_child(_opening_dialogue)
		_opening_dialogue.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		_opening_dialogue.compose(_field_title_font, _opening_art)
		_opening_dialogue.action_requested.connect(_opening_action)
		_opening_dialogue.focus_changed.connect(_on_opening_focus)
		_opening_art.cut_pose.connect(_on_opening_cut_pose)
	if not _opening_full_bleed:
		var window := get_window()
		_opening_restore_aspect = window.content_scale_aspect
		window.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
		_opening_full_bleed = true
	_frame.hide()
	_opening_dialogue.show()


func _hide_opening() -> void:
	if not _opening_full_bleed:
		return
	_opening_full_bleed = false
	_opening_history_open = false
	_opening_art.present("")
	_opening_dialogue.hide()
	get_window().content_scale_aspect = _opening_restore_aspect
	_frame.show()


func _start_opening_intro() -> void:
	_configure_soundscape(_window_allows_playback())
	_soundscape.scene("prologue")
	_opening_intro_active = true
	_opening_intro_finished = false
	_show_opening_layer()
	_opening_dialogue.show_intro(settings["低动态"])
	command_buttons = _opening_dialogue.buttons
	get_tree().create_timer(1.45).timeout.connect(_finish_opening_intro)


func _finish_opening_intro() -> void:
	if not _opening_intro_active or _opening_intro_finished:
		return
	_opening_intro_finished = true
	_render()


func _render_opening(lines: Array) -> void:
	_show_opening_layer()
	caption_index = clampi(caption_index, 0, lines.size() - 1)
	_opening_seen = maxi(_opening_seen, caption_index)
	_opening_art.set_motion(settings["低动态"], settings_open or _opening_history_open)
	_opening_art.present(str(lines[caption_index].get("id", "TD001")))
	_opening_dialogue.present(lines, caption_index, null, captions_open,
		_opening_history_open, _opening_seen, settings["大字"])
	_render_subtitle()
	command_buttons = _opening_dialogue.buttons
	if settings_open:
		_present_settings(false)
	else:
		var selected := command_buttons.get(focus_key) as Button
		if selected == null or selected.disabled:
			var entry := "opening-history-close" if _opening_history_open else (
				"subtitle-next" if caption_index < lines.size() - 1 else (
					"opening" if captions_open else "opening-reopen-record"))
			selected = command_buttons.get(entry)
		if selected != null and not selected.has_focus():
			_grab_visible_focus.call_deferred(selected)
	board.set_route_input(false)
	board.set_town_shortcuts({})
	board.deployment_open = false
	board.update_board(model if opened else {}, selected_id, save_version, settings["低动态"], true, false)
	_resume_visible_presentation()


func _on_opening_focus(key: String) -> void:
	if not settings_open:
		focus_key = key


func _opening_action(key: String) -> void:
	if _opening_art.is_cutting() and (key in ["opening-reopen-record", "opening-ask"]
			or (key == "opening" and not captions_open and caption_index == view.get("opening_lines", []).size() - 1)):
		_opening_art.finish_cut()
		return
	match key:
		"intro-continue":
			_finish_opening_intro()
		"subtitle-next":
			_turn_caption(1)
		"subtitle-prev":
			_turn_caption(-1)
		"dialogue-background":
			_advance_opening()
		"opening", "opening-skip":
			_open_town()
		"opening-reopen-record", "opening-ask":
			_open_town(true)
		"opening-history", "opening-history-close":
			_opening_art.finish_cut()
			_opening_history_open = key == "opening-history"
			focus_key = "opening-history-close" if _opening_history_open else "opening-history"
			_render()
		"settings":
			_show_settings()


func _turn_caption(offset: int) -> void:
	if _opening_art.is_cutting():
		_opening_art.finish_cut()
		return
	var lines: Array = view.get("opening_lines", [])
	var last := lines.size() - 1
	if last < 0:
		return
	var next_index := clampi(caption_index + offset, 0, last)
	if next_index == caption_index:
		return
	var previous := _opening_art.snapshot()
	var from: Dictionary = lines[caption_index]
	var target: Dictionary = lines[next_index]
	_opening_cut_kind = _scene_cut_kind(target)
	_opening_cut_sound_played = false
	_opening_dialogue.begin_cut(from, target)
	caption_index = next_index
	focus_key = "subtitle-next" if caption_index < last else ("opening" if captions_open else "opening-reopen-record")
	_render()
	_opening_art.start_cut(previous, _opening_cut_kind)


func _scene_cut_kind(line: Dictionary) -> int:
	var fallback := "ink" if line.get("id") == "TD002" else "ember"
	match line.get("scene_cut", fallback):
		"ink": return SceneTransition.Kind.INK
		"flash": return SceneTransition.Kind.FLASH
	return SceneTransition.Kind.EMBER


func _advance_opening() -> void:
	if _opening_art.is_cutting():
		_opening_art.finish_cut()
	elif command_buttons.has("subtitle-next"):
		_turn_caption(1)
	elif captions_open:
		_open_town()


func _on_opening_cut_pose(pose: Dictionary, finished: bool) -> void:
	_opening_dialogue.show_cut_pose(pose, finished)
	if pose.get("play_cue", false) and not _opening_cut_sound_played:
		_opening_cut_sound_played = true
		if _window_allows_playback():
			_configure_soundscape(true)
			_soundscape.ui("scene_ink" if _opening_cut_kind == SceneTransition.Kind.INK else "scene_flash")


func _build_town_tabs() -> void:
	theme.set_type_variation("TownTab", "Button")
	for state: String in ["normal", "hover", "pressed", "focus", "disabled"]:
		var style := _box("00000000", "00000000", 0, 3)
		style.set_border_width_all(0)
		if state in ["disabled", "pressed"]:
			style.set_border_width(SIDE_BOTTOM, 2)
			style.border_color = Color("c8563f")
		elif state == "focus":
			style.bg_color = Color("5e432b38")
			style.set_border_width_all(1)
			style.border_color = Color("d8b27c70")
			style.set_corner_radius_all(3)
		theme.set_stylebox(state, "TownTab", style)
	theme.set_font("font", "TownTab", ui_font)
	theme.set_color("font_color", "TownTab", Color("b8a48a"))
	theme.set_color("font_hover_color", "TownTab", Color("fff7e6"))
	for state in ["font_disabled_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		theme.set_color(state, "TownTab", Color("f5e6cc"))
	_build_town_preparation_styles()
	var tabs := {
		"chapter": ["旧档案", "旧档案"],
		"roster": ["队伍", "队伍与装备"],
		"skills": ["技能", "技能书"],
		"expedition": ["远征", "远征与补给"],
		"supplies": ["补给", "护运补给"],
		"construction": ["施工", "城镇施工"],
		"items": ["道具", "随身道具"],
		"research": ["遗迹研究", "遗迹研究"],
		"finale": ["终战整备", "终战整备"],
		"logistics": ["后勤", "后勤服务"],
		"rescue": ["搜救所", "搜救所"],
	}
	for tab: String in tabs:
		var entry := _new_button(tabs[tab][0], "town-" + tab, _town_tab.bind(tab), true)
		entry.theme_type_variation = &"TownTab"
		entry.autowrap_mode = TextServer.AUTOWRAP_OFF
		entry.alignment = HORIZONTAL_ALIGNMENT_CENTER
		entry.size_flags_horizontal = SIZE_FILL
		entry.tooltip_text = tabs[tab][1]
		_town_navigation.add_child(entry)
		_town_buttons[tab] = entry
	_hide_town_tabs()


func _hide_town_tabs() -> void:
	_town_tab_bar.hide()


func _show_town_tabs(available: Dictionary) -> void:
	_town_tab_bar.show()
	for tab: String in _town_buttons:
		var entry: Button = _town_buttons[tab]
		entry.visible = available[tab]
		if entry.visible:
			entry.disabled = tab == town_tab
			entry.add_theme_font_size_override("font_size", 21 if settings["大字"] else 17)
			entry.custom_minimum_size = Vector2(104, 38) if settings["大字"] else Vector2(88, 32)
			command_buttons["town-" + tab] = entry


func _build_town_preparation_styles() -> void:
	for type: String in ["TownQuick", "TownPill", "TownPosition", "TownDepart"]:
		theme.set_type_variation(type, "Button")
		theme.set_font("font", type, ui_font)
		theme.set_color("font_color", type, Color("e6ddd0"))
		theme.set_color("font_hover_color", type, Color("fff7e6"))
		theme.set_color("font_pressed_color", type, Color("fff7e6"))
		theme.set_color("font_disabled_color", type, Color("a99a85"))
		var radius := 12 if type == "TownPill" else 2
		for state: String in ["normal", "hover", "pressed", "focus", "disabled"]:
			var fill: String = {"normal": "34271a69", "hover": "493728b7", "pressed": "593d2b", "focus": "00000000",
				"disabled": "2a21184f"}[state]
			var edge: String = {"normal": "806c514d", "hover": "a18461a0", "pressed": "ae845f", "focus": "d1a763",
				"disabled": "7664482e"}[state]
			theme.set_stylebox(state, type, _box(fill, edge, radius, 4))
		theme.set_stylebox("hover_pressed", type, theme.get_stylebox("pressed", type))
		theme.set_color("font_hover_pressed_color", type, Color("fff7e6"))
		theme.set_color("font_focus_color", type, Color("fff7e6"))
	theme.set_color("font_color", "TownPosition", Color("cab491"))
	for state in ["font_focus_color", "font_hover_pressed_color"]:
		theme.set_color(state, "TownDepart", Color("1d1916"))
	for state: String in ["normal", "hover", "pressed", "hover_pressed"]:
		var palette: Array = {
			"normal": ["ead7b5", "d7b98c"],
			"hover": ["f5e5c9", "e7c999"],
			"pressed": ["d7b888", "cdaa77"],
			"hover_pressed": ["d7b888", "cdaa77"],
		}[state]
		var ink := Gradient.new()
		ink.colors = PackedColorArray([Color(palette[0]), Color(palette[1])])
		var parchment := GradientTexture2D.new()
		parchment.gradient = ink
		parchment.width = 2
		parchment.height = 48
		parchment.fill_to = Vector2(0, 1)
		var style := StyleBoxTexture.new()
		style.texture = parchment
		style.set_content_margin_all(5.0)
		theme.set_stylebox(state, "TownDepart", style)
		theme.set_color("font_" + ("color" if state == "normal" else state + "_color"), "TownDepart", Color("1d1916"))
	theme.set_type_variation("TownProject", "Button")
	theme.set_font("font", "TownProject", ui_font)
	for state: String in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
		var active := state in ["pressed", "hover_pressed"]
		var item := _box("e1c8a0" if active else ("7e5d3835" if state == "hover" else "00000000"),
			"c9975f" if state == "focus" else "9980646e", 0, 8)
		item.set_border_width_all(0)
		item.set_border_width(SIDE_BOTTOM, 1)
		item.set_content_margin(SIDE_LEFT, 29)
		item.set_content_margin(SIDE_RIGHT, 128)
		theme.set_stylebox(state, "TownProject", item)
	for state: String in ["font_color", "font_focus_color", "font_hover_color"]:
		theme.set_color(state, "TownProject", Color("e6ddd0"))
	for state: String in ["font_pressed_color", "font_hover_pressed_color"]:
		theme.set_color(state, "TownProject", Color("251a13"))


func _style_town_action(control: Button, type: String, pixels: int, height: float) -> void:
	control.theme_type_variation = type
	control.add_theme_font_size_override("font_size", pixels + (4 if settings["大字"] else 0))
	control.custom_minimum_size.y = height + (5.0 if settings["大字"] else 0.0)
	control.size_flags_horizontal = SIZE_EXPAND_FILL
	control.alignment = HORIZONTAL_ALIGNMENT_CENTER
	control.autowrap_mode = TextServer.AUTOWRAP_OFF


func _town_has_expeditions() -> bool:
	return not view.get("ordinary_routes", []).is_empty() or view.get("chapter", {}).get("archived", false)


func _town_actions() -> void:
	var recall: Dictionary = view.get("town_memory", {})
	if not recall.is_empty():
		_memory_actions(recall, "remember")
		return
	if _clue_book_open and town_tab in ["tasks", "chapter"]:
		_town_clue_book()
		return
	if town_tab == "tasks":
		_town_task_overview()
		return
	if town_tab == "journal":
		_town_journal()
		return
	if town_tab == "recruit" and view.get("commissioned", false):
		_town_recruit_actions()
		return
	if not view.get("commissioned", false):
		_town_commission_card(false)
		return
	if books_open:
		_chapter_book_choices()
		return
	if chapter_history_open or remembrance_history_open:
		_chapter_actions()
		return
	var complete: bool = view.get("complete", false)
	var can_expedition := _town_has_expeditions()
	var has_records: bool = not view.get("rescue", {}).is_empty()
	var has_books: bool = not view.get("skill_books", {}).is_empty() or not view.get("book_market", {}).get("offers", {}).is_empty()
	var research: Dictionary = view.get("research", {})
	var finale: Dictionary = view.get("finale", {})
	var logistics: Dictionary = view.get("town_services", {})
	if not complete and town_tab == "chapter":
		town_tab = "roster"
	if town_tab == "commission":
		_town_commission_card(true)
		return
	_show_town_tabs({"chapter": complete, "roster": true, "skills": has_books,
		"expedition": can_expedition, "supplies": not can_expedition, "construction": true, "items": true,
		"research": not research.is_empty(), "finale": not finale.is_empty(),
		"logistics": not logistics.is_empty(), "rescue": has_records})
	if town_tab == "supplies" and not can_expedition:
		_town_supply_card()
		return
	if town_tab == "rescue" and has_records:
		_rescue_office()
		return
	if town_tab == "skills" and has_books:
		_skill_book_room()
		return
	if town_tab == "construction":
		_construction_actions()
		return
	if town_tab == "research" and not research.is_empty():
		_research_actions(research)
		return
	if town_tab == "finale" and not finale.is_empty():
		_finale_preparation(finale)
		return
	if town_tab == "items":
		_consumables_actions(true)
		return
	if town_tab == "logistics" and not logistics.is_empty():
		_logistics_actions(logistics)
		return
	if town_tab == "chapter" and complete:
		_chapter_actions()
		return
	if town_tab == "expedition" and can_expedition:
		_expedition_actions()
		return
	_town_prep_header.show()
	_town_preparation_title()
	var party: Array = view.get("party", [])
	if not complete:
		_tutorial_preparation(party, has_records, true)
	else:
		var budget: Dictionary = view.get("budget", {})
		var resources: Dictionary = view.get("resources", {})
		_label(_town_prep_header, "出征 Cost %d/%d · 战斗 Cost %d/%d" % [
			int(resources.get("expedition_used", 0)), int(budget.get("expedition", 0)),
			int(resources.get("battle_used", 0)), int(budget.get("battle", 0))], MUTED, 15)
		if not view.get("chapter", {}).get("archived", false):
			_style_town_action(_rest_action(_town_prep_header), "TownQuick", 15, 31.0)
	var treasury: Dictionary = view.get("town_roster", {})
	var cells: Array = view.get("town_deploy_cells", [])
	_compact_town_members(party, treasury.get("home", []), cells)


func _uses_compact_town_roster() -> bool:
	return _town_full_bleed and town_tab == "roster"


func _toggle_clue_book() -> void:
	_clue_book_open = not _clue_book_open
	focus_key = "clue-book"
	_render()
	_action_scroll.set_deferred("scroll_vertical", 0)


func _town_clue_book() -> void:
	_label(actions, "线索册", GOLD, 24)
	_button("返回当前任务" if town_tab == "tasks" else "返回旧档案", "clue-book", _toggle_clue_book)
	for id: String in TownQuestScripts.IDS:
		var entry := TownQuestScripts.evidence(id, view)
		if entry.is_empty() or entry.get("stage") == "record":
			continue
		_town_rule(actions)
		_label(actions, TownQuestScripts.QUESTS[id].item, GOLD, 17)
		for key: String in ["record", "witness"]:
			var words: String = entry.get(key, "")
			if not words.is_empty():
				_label(actions, words, INK, 16)
		if entry.get("stage") == "done":
			_label(actions, TownQuestScripts.collection_text(entry, id), MUTED, 16)
		elif entry.get("stage") == "field":
			_label(actions, "待取回 · " + str(entry.get("field", {}).get("site_name", "现场已定位")), MUTED, 16)
	var carving: Dictionary = view.get("sev_hunt", {}).get("bark_carving", {})
	if not carving.is_empty():
		_town_rule(actions)
		_label(actions, "树皮日期刻痕", GOLD, 18)
		var source := "旧档案追忆" if carving.source == "remembrance" else "回声林海 · 林庭驻地"
		_label(actions, "第 %d 日收录 · %s" % [int(carving.day), source], MUTED, 16)
		_label(actions, SevStory.UI["CH2.TIP.BARK_CARVING"], INK, 16)


func _town_task_overview() -> void:
	_hide_town_tabs()
	_town_prep_header.show()
	_town_card_title("当前任务与委托", _town_prep_header)
	if not view.get("scarf", {}).is_empty():
		_button("查看线索册", "clue-book", _toggle_clue_book)
	_label(actions, "主线目标", GOLD, 19)
	var goal := _chapter_goal_text().trim_prefix("当前目标：")
	if not goal.is_empty():
		_label(actions, goal, INK, 17)
	if view.get("complete", false):
		_town_task_chapter()
	else:
		_town_task_departure()
	var has_evidence := _town_evidence_cards()
	if not _town_active_tasks() and not has_evidence:
		_label(actions, "当前无其他进行中的支线委托", MUTED, 16)


func _town_task_departure() -> void:
	var commissioned: bool = view.get("commissioned", false)
	var ready := commissioned and _town_tutorial_ready()
	var supply := int(view.get("supply", 0))
	var steps := [
		[commissioned, "委任登记"],
		[ready, "队伍就位"],
		[supply >= 1, "仓库补给 · %d / 1 份" % supply],
		[false, "北门出发"],
	]
	var checklist := GridContainer.new()
	checklist.columns = 2
	checklist.add_theme_constant_override("h_separation", 18)
	checklist.add_theme_constant_override("v_separation", 5)
	actions.add_child(checklist)
	for step: Array in steps:
		var line := _label(checklist, ("✓  " if step[0] else "○  ") + step[1], INK if step[0] else MUTED, 16)
		line.size_flags_horizontal = SIZE_EXPAND_FILL
	if not commissioned:
		_town_task_row("接受侦路委任", "到暮汀委任处登记，领取首趟整备所需的队员和补给。",
			"前往委任处", "tasks-commission", _activate_town_shortcut.bind("commission"))
	elif not ready:
		_town_task_row("整备侦路小队", "安排可出征的队员上阵，再确认阵位。",
			"前往队伍整备", "tasks-roster", _activate_town_shortcut.bind("muster"))
	elif supply < 1:
		_town_task_row("备齐远征补给", "首趟侦路在出发时会扣除 1 份仓库补给。",
			"前往远征补给", "tasks-supplies", _activate_town_shortcut.bind("store"))
	else:
		_town_task_row("出发侦察灰栎边道", "完成沿途两场遭遇，在远眺点记录地势，再安全归城。",
			"前往北门出发", "tasks-departure", _activate_town_shortcut.bind("departure-gate"))


func _town_task_chapter() -> void:
	var chapter: Dictionary = view.get("chapter", {})
	if not chapter.get("archived", false):
		var reviewed: bool = chapter.get("reviewed", false)
		var detail := "旧日志已核对。将侦路调查与旧名册一并交存。" if reviewed else "侦路调查已交回。请许苇将远眺记录与旧日志核对。"
		var command := "quest archive CONFIRM" if reviewed else "quest review CONFIRM"
		_town_task_row("首章归档", detail, "前往旧档案", "tasks-archive", _town_tab.bind("chapter", command))
		return
	_label(actions, "✓  首章调查与旧名册已交存", MUTED, 16)
	_town_rule(actions)
	for key: String in ["hunt", "sev_hunt"]:
		var hunt: Dictionary = view.get(key, {})
		if not hunt.is_empty():
			_town_task_hunt(hunt)


func _town_task_hunt(hunt: Dictionary) -> void:
	var id: String = hunt.id
	var title: String = hunt.name
	if hunt.report_ready and not hunt.reported:
		_town_task_row(title + " · 讨伐汇报", "胜利报告已安全带回暮汀，等待交存。",
			"前往旧档案", "tasks-report-" + id, _town_tab.bind("chapter", "quest report %s CONFIRM" % id))
	elif not hunt.defeated:
		var detail := "已安排讨伐。胜利后，安全带回报告。" if hunt.selected else "可在远征中安排讨伐，胜利后安全带回报告。"
		_town_task_row(title + " · 讨伐", detail,
			"前往远征", "tasks-hunt-" + id, _town_tab.bind("expedition", "" if hunt.selected else "challenge " + id))
	elif not hunt.reported:
		_town_task_row(title + " · 讨伐汇报", "已有胜利记录，尚无可交存的安全归城报告。",
			"前往旧档案", "tasks-report-" + id, _town_tab.bind("chapter"))
	elif hunt.awakened:
		_label(actions, "✓  %s · 追忆已完成" % title, MUTED, 16)
	else:
		var records: Array = hunt.get("memory_records", [])
		var submitted := records.filter(func(record: Dictionary) -> bool: return record.committed).size()
		var details := "报告已交存 · 暂无可续接的追忆段落" if records.is_empty() else (
			"报告已交存 · 追忆已提交 %d/%d 段" % [submitted, records.size()])
		if not hunt.evidence:
			var missing := PackedStringArray()
			if not hunt.get("has_item", false):
				missing.append(str(hunt.item))
			if not hunt.get("has_testimony", false):
				missing.append("证词")
			details = "报告已交存 · 追忆尚缺 " + "、".join(missing)
		_town_task_row(title + " · 追忆", details, "前往旧档案", "tasks-memory-" + id,
			_town_tab.bind("chapter", "remember " + id if hunt.evidence and not records.is_empty() else ""))


func _town_active_tasks() -> bool:
	var count := actions.get_child_count()
	for batch: Dictionary in _active_rescue_batches(view.get("rescue", {}).get("batches", [])):
		var remaining := int(batch.deadline) - int(view.get("day", 0))
		if remaining < 0:
			continue
		var status := "待接应" if batch.known else "失联"
		var time_left := "今日截止" if remaining == 0 else "最迟第 %d 日 · 剩余 %d 日" % [int(batch.deadline), remaining]
		_town_task_row("%s · %s %d 人" % [batch.id, status, batch.members.size()], time_left,
			"前往搜救所", "tasks-rescue-" + batch.id, _town_tab.bind("rescue"), ALERT)
	for task: Dictionary in view.get("book_research", []):
		if (not task.accepted and not task.claimable) or not task.selected.is_empty():
			continue
		var progress := "可领奖" if task.claimable else "合格胜利 %d/3" % int(task.banked)
		_town_task_row(task.name, progress, "前往技能", "tasks-study-" + task.id,
			_town_tab.bind("skills", task.id, "research"))
	var market: Dictionary = view.get("book_market", {})
	var book: Dictionary = market.get("target", {})
	if not book.is_empty():
		_town_task_row("技能书定向 · " + str(book.name), "进度 %d/2" % int(market.get("progress", 0)),
			"前往采购", "tasks-book-target", _town_tab.bind("skills", book.id, "market"))
	var material: Dictionary = view.get("material_goal", {})
	var target: Variant = material.get("current")
	if target != null and not str(target).is_empty():
		var detail := str(target)
		for option: Dictionary in material.get("options", []):
			if option.id == target:
				detail = _service_cost(option.materials)
				break
		_town_task_row("材料委托", detail, "前往道具", "tasks-material", _town_tab.bind("items"))
	for project: Dictionary in view.get("construction", {}).get("projects", []):
		if not project.get("order", {}).is_empty() or project.has("legacy_remaining"):
			_town_task_row(project.name, _construction_status(project), "前往施工",
				"tasks-build-" + project.key, _town_tab.bind("construction", project.key))
	if actions.get_child_count() == count:
		return false
	var heading := _label(actions, "已接取委托与进行中事项", GOLD, 19)
	actions.move_child(heading, count)
	return true


func _town_task_row(title: String, status: String, caption: String, key: String, activate: Callable,
		status_color := MUTED) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	actions.add_child(row)
	var words := VBoxContainer.new()
	words.size_flags_horizontal = SIZE_EXPAND_FILL
	words.add_theme_constant_override("separation", 2)
	row.add_child(words)
	_label(words, title, INK, 17)
	_label(words, status, status_color, 16)
	var go := _button(caption, key, activate, true, row)
	_style_town_action(go, "TownQuick", 15, 34.0)
	go.custom_minimum_size.x = 150 if settings["大字"] else 124
	go.size_flags_horizontal = SIZE_FILL
	go.size_flags_vertical = SIZE_SHRINK_CENTER
	_town_rule(actions)


func _town_card_title(text: String, parent: Container = null) -> void:
	var header := actions if parent == null else parent
	var title := _label(header, text, GOLD, 28 if settings["大字"] else 24)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_town_rule(header)


func _town_card_action(control: Button) -> void:
	_town_departure.show()
	_style_town_action(control, "TownDepart", 17, 40.0)
	control.custom_minimum_size.x = 240
	control.size_flags_horizontal = SIZE_SHRINK_CENTER


func _town_card_body() -> VBoxContainer:
	var body := VBoxContainer.new()
	body.alignment = BoxContainer.ALIGNMENT_CENTER
	body.add_theme_constant_override("separation", 12)
	body.size_flags_vertical = SIZE_EXPAND_FILL
	actions.add_child(body)
	return body


func _commission_line(parent: VBoxContainer, speaker: String, text: String) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	parent.add_child(row)
	var name := _label(row, speaker, Color("dfbf8e"), 17)
	name.autowrap_mode = TextServer.AUTOWRAP_OFF
	name.custom_minimum_size.x = 48 if settings["大字"] else 40
	var line := _label(row, text, INK, 17)
	line.size_flags_horizontal = SIZE_EXPAND_FILL
	line.add_theme_constant_override("line_spacing", 5)


func _town_commission_card(registered: bool) -> void:
	_hide_town_tabs()
	_town_card_title("暮汀委任")
	var body := _town_card_body()
	if registered:
		_commission_line(body, "沈砚", "灰栎边道侦路委任已登记。")
		var receipt: Dictionary = view.get("commission_receipt", {})
		if not receipt.is_empty():
			_label(body, _commission_grant_text(receipt), MUTED, 16)
		_town_card_action(_button("前往队伍整备", "commission-muster", _town_tab.bind("roster"), true, _town_departure))
		return
	if _asked_about_old_company:
		_commission_line(body, "沈砚", "旧队档案缺了几页。等你把灰栎边道的调查带回来，我请许苇把余下的旧日志给你看。")
	_commission_line(body, "沈砚", "城墙可以晚修一截，回来的路不能再少一条。")
	_commission_line(body, "秦姨", "报名的人有名字，回来的时候照着名字点。")
	_town_card_action(_input_action(ChapterCopy.text("UI.S02.BTN.ACCEPT_COMMISSION"), "quest", ["commission", "CONFIRM"],
		"接受灰栎边道侦路委任\n" + ChapterCopy.text("UI.S02.TIP.ACCEPT_COMMISSION"), true, _town_departure))


func _town_supply_card() -> void:
	_town_card_title("远征补给")
	var body := _town_card_body()
	var metrics := HBoxContainer.new()
	metrics.add_theme_constant_override("separation", 12)
	body.add_child(metrics)
	var amounts := {"仓库补给": int(view.get("supply", 0)), "当前铜币": int(view.get("resources", {}).get("copper", 0))}
	for caption: String in amounts:
		var card := PanelContainer.new()
		card.size_flags_horizontal = SIZE_EXPAND_FILL
		card.add_theme_stylebox_override("panel", _box("47342265", "9980646e", 3, 10))
		metrics.add_child(card)
		var stack := VBoxContainer.new()
		card.add_child(stack)
		_label(stack, caption, MUTED, 15).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_label(stack, str(amounts[caption]), GOLD, 26).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var rule := _label(body, "首趟侦路需要 1 份补给，出发时从仓库扣除。", INK, 16)
	rule.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_town_card_action(_buy_supply(_town_departure))


func _town_preparation_title() -> void:
	var title := _label(_town_prep_header, "队伍整备" if view.get("complete", false) else "出发前整备", Color.WHITE, 30 if settings["大字"] else 24)
	title.add_theme_font_override("font", _field_title_font)
	title.add_theme_color_override("font_shadow_color", Color("0a0806b3"))
	title.add_theme_constant_override("shadow_offset_y", 2)
	title.add_theme_constant_override("shadow_outline_size", 4)
	var ink := ShaderMaterial.new()
	ink.shader = DialogueInk
	ink.set_shader_parameter("ink_top", Color("f2e9d6"))
	ink.set_shader_parameter("ink_bottom", Color("c6b292"))
	ink.set_shader_parameter("line_height", _field_title_font.get_height(title.get_theme_font_size("font_size")))
	title.material = ink


func _tutorial_preparation(party: Array, has_records: bool, compact: bool) -> void:
	var budget: Dictionary = view.budget
	var totals := ChapterCopy.text("UI.S03.HUD.COST_SUMMARY", [int(view.resources.expedition_used), int(budget.expedition),
		int(view.resources.battle_used), int(budget.battle)])
	if compact:
		_label(_town_prep_header, totals, Color("9b9082"), 17 if settings["大字"] else 13)
	else:
		_label(actions, totals, MUTED, 16)
		var selected_budget := _deployment_budget_hint(selected_id)
		if not selected_budget.is_empty():
			_label(actions, selected_budget.replace("，", "，\n"), ALERT, 16)
	var quick: HBoxContainer
	if compact:
		quick = HBoxContainer.new()
		quick.add_theme_constant_override("separation", 6)
		_town_prep_header.add_child(quick)
	var can_recommend := _can_recommend_town_party(party)
	var recommendation := ChapterCopy.text("UI.S03.DLG.AUTO_DEPLOY").replace("，", "，\n")
	var recommend := _input_action("建议部署" if compact else ChapterCopy.text("UI.S03.BTN.AUTO_DEPLOY"),
		"tutorial", ["recommend", "CONFIRM"], recommendation, can_recommend, quick)
	if compact:
		recommend.tooltip_text = ChapterCopy.text("UI.S03.BTN.AUTO_DEPLOY")
		_style_town_action(recommend, "TownQuick", 15, 31.0)
		_style_town_action(_rest_action(quick), "TownQuick", 15, 31.0)
	var has_supply := int(view.supply) >= 1
	var blocker: String = view.preparation.get("deployment_error", "")
	var recovery_hint := _rescue_team_hint(blocker) if has_records else ""
	var no_ready_deployment := not party.any(func(member: Dictionary) -> bool:
		return member.deployed and member.deployable)
	if (blocker.is_empty() and no_ready_deployment) or (int(view.resources.battle_used) == 0 \
			and (blocker.begins_with("出征Cost不合法") or blocker == "部署Cost不合法")):
		blocker = ChapterCopy.text("UI.S03.ERR.DEPLOY_EMPTY")
	var hint := recovery_hint if not recovery_hint.is_empty() else blocker
	if not has_supply:
		hint = ChapterCopy.text("UI.S03.ERR.SUPPLY_SHORT", [1, int(view.supply)])
		_buy_supply()
	var departure := _input_action("出发 · 消耗 1 补给", "tutorial", _tutorial_departure_args(),
		_day_consequence(ChapterCopy.text("UI.S03.DLG.DEPART_LOCK")), has_supply and blocker.is_empty(),
		_town_departure if compact else null)
	departure.tooltip_text = hint if not hint.is_empty() else ChapterCopy.text("UI.S03.TIP.TUT01_ROUTE")
	if compact:
		_town_departure.show()
		_style_town_action(departure, "TownDepart", 17, 40.0)
		var help_text := hint if not hint.is_empty() else "出发后锁定本次阵容与站位。"
		_label(_town_departure, help_text, Color("bc9882") if not hint.is_empty() else Color("a69682"),
			15 if settings["大字"] else 12)
	elif not hint.is_empty():
		_label(actions, hint, ALERT, 16)


func _town_journal_key() -> String:
	var trip: Dictionary = view.get("last_trip", {})
	if trip.is_empty():
		return ""
	return str(trip.get("settlement_id", "%d/%s" % [int(trip.get("day", 0)), trip.get("result", "")]))


func _town_journal() -> void:
	_hide_town_tabs()
	_town_prep_header.show()
	_town_card_title("远征日志", _town_prep_header)
	for entry: Dictionary in Cutscenes.TABLE.data:
		if Cutscenes.unlocked(entry.replay_key, view, opened):
			_button("回看 · " + entry.title, "cutscene-" + entry.id, _play_cutscene.bind(entry.id))
	var trip: Dictionary = view.get("last_trip", {})
	if trip.is_empty():
		_label(actions, "暂无远征记录", MUTED, 17)
	else:
		var result := str(trip.result)
		_label(actions, "上趟结算 · 第 %d 日 · %s" % [int(trip.get("day", view.day)), REASONS.get(result, result)], GOLD, 18)
		_summary(trip)
		_preparation_rescue_status(trip)
	var records: Array = view.get("trip_records", []).duplicate()
	if records.size() > 1:
		_town_rule(actions)
		_label(actions, "历次行动", GOLD, 18)
		records.pop_back()
		records.reverse()
		for record: Dictionary in records:
			_label(actions, "第 %d 日 · %s · %d 场战斗" % [int(record.day), REASONS.get(record.result, record.result),
				int(record.battles)], MUTED, 16)


func _preparation_rescue_status(trip: Dictionary) -> void:
	var batches: Array = view.get("rescue", {}).get("batches", [])
	var capture: Variant = trip.get("capture_batch")
	var related: Dictionary = {}
	for batch: Dictionary in batches:
		if capture is Dictionary and batch.id == capture.get("id"):
			related = batch
			if not batch.recovered.is_empty():
				_label(actions, "本批已救回 %d 人" % batch.recovered.size(), INK, 16)
			if not batch.lost.is_empty():
				_label(actions, "本批到期失救 %d 人" % batch.lost.size(), ALERT, 16)
			break
	var active := _active_rescue_batches(batches)
	if not active.is_empty():
		var urgent: Dictionary = related if not related.get("members", []).is_empty() else active[0]
		var status := "待救回" if urgent.known else "失联待查"
		var batch_label := "搜救所 · %s" % urgent.id if active.size() > 1 else "搜救所"
		_label(actions, "%s · %s %d 人 · 最迟第 %d 日救回" % [
			batch_label, status, urgent.members.size(), int(urgent.deadline)], ALERT, 16)
		if active.size() > 1:
			_label(actions, "另有 %d 批待处理" % (active.size() - 1), MUTED, 16)
	if not active.is_empty() or not related.is_empty():
		_button("前往搜救所", "last-trip-rescue", _town_tab.bind("rescue"))


func _town_recruit_actions() -> void:
	_hide_town_tabs()
	var columns := _town_columns()
	var catalog := columns[0]
	var detail := columns[1]
	var copper := int(view.get("town_roster", {}).get("copper", 0))
	var back := _button("‹ 返回队伍", "town-recruit-back", _town_tab.bind("roster"), true, catalog)
	_style_town_action(back, "TownQuick", 15, 34.0)
	back.size_flags_horizontal = SIZE_SHRINK_BEGIN
	_town_column_title(catalog, "招募", "库存 %d 铜" % copper)
	_town_rule(catalog)
	var list := _town_project_list(catalog)
	var recruits: Array = view.get("preparation", {}).get("recruits", [])
	if recruits.is_empty():
		_label(detail, "暂无可招募的兵种", MUTED, 16)
		return
	var chosen: Dictionary = recruits[0]
	for recruit: Dictionary in recruits:
		if recruit.id == _town_recruit_id:
			chosen = recruit
	_town_recruit_id = chosen.id
	for recruit: Dictionary in recruits:
		_town_project_row(list, recruit.name, "%d 铜" % int(recruit.price), "town-recruit-" + recruit.id,
			_select_town_recruit.bind(recruit.id), recruit.id == _town_recruit_id)
	var roles := {"M01": "持枪护卫 · 中近程牵制", "M02": "治疗支援 · 优先照护伤员",
		"M03": "远程输出 · 弩矢对敌", "M04": "术法支援 · 远程控场"}
	_label(detail, chosen.name, GOLD, 26)
	_label(detail, roles.get(chosen.id, "远征佣兵"), INK, 17)
	_label(detail, "1级 · 出征 Cost %d · 战斗 Cost %d · 射程 %d 格" % [int(chosen.cost), int(chosen.cost), int(chosen.range)], INK, 16)
	var stats := PackedStringArray()
	for stat: String in GEAR_STATS:
		if not chosen.stats.has(stat):
			continue
		var bounds: Array = chosen.stats[stat]
		var low := int(bounds[0])
		var high := int(bounds[1])
		if low == 0 and high == 0:
			continue
		var value := str(low) if low == high else "%d–%d" % [low, high]
		stats.append("%s %s" % [GEAR_STATS[stat], value])
	_label(detail, "基础属性 · " + "  /  ".join(stats), MUTED, 16)
	_town_rule(detail)
	_label(detail, "新成员加入留城名册，可从名册编入随队。", MUTED, 16)
	var price := int(chosen.price)
	var enlist := _input_action("招募 · %d 铜" % price, "recruit", [chosen.id],
		"支付 %d 铜招募%s。新人 1级，入留城名册，出征 Cost %d。" % [price, chosen.name, int(chosen.cost)],
		copper >= price, detail)
	_style_town_action(enlist, "TownDepart", 16, 40.0)
	if copper < price:
		_label(detail, "还差 %d 铜。" % (price - copper), ALERT, 16)


func _select_town_recruit(id: String) -> void:
	_town_recruit_id = id
	focus_key = "town-recruit-" + id
	_render()


func _town_tab(tab: String, selection := "", section := "") -> void:
	_clue_book_open = false
	if tab != town_tab:
		_soundscape.ui("tab")
		_clear_town_notice()
	_town_inspection_section = ""
	_book_swap_key = ""
	books_open = false
	_previewed_book = {}
	chapter_history_open = false
	remembrance_history_open = false
	construction_project = selection if tab == "construction" else ""
	_protection_archive_open = false
	_letter_open = false
	_letter_history_open = false
	_letter_sources.clear()
	_letter_target = ""
	finale_preview_open = false
	finale_executor_open = false
	research_member_id = ""
	outfit_selection.clear()
	outfit_editing = false
	pouch_item = ""
	pouch_targets.clear()
	town_book_mode = "library"
	town_library_book = ""
	town_book_task = ""
	bookstore_book = ""
	_ordinary_route_profile = ""
	town_tab = tab
	focus_key = ""
	match tab:
		"tasks":
			focus_key = selection
		"chapter":
			var chapter: Dictionary = view.get("chapter", {})
			if not selection.is_empty():
				focus_key = selection
			elif not chapter.is_empty():
				if chapter.archived:
					focus_key = "chapter-history"
				else:
					focus_key = "quest archive CONFIRM" if chapter.reviewed else "quest review CONFIRM"
		"construction":
			focus_key = "construction-project-" + ("hospital" if selection.is_empty() else selection)
		"skills":
			if section == "research":
				town_book_mode = section
				town_book_task = selection
				focus_key = "book-research-task-" + selection
			elif section == "market":
				town_book_mode = section
				bookstore_book = selection
				var offer: Dictionary = view.get("book_market", {}).get("offers", {}).get(selection, {})
				bookstore_stage = offer.get("stage", bookstore_stage)
				focus_key = "bookstore-book-" + selection
		"expedition":
			focus_key = selection
		"rescue":
			focus_key = "rescue-roster"
	_action_scroll.set_deferred("scroll_vertical", 0)
	_render()
	if focus_key.is_empty():
		for control: Control in command_buttons.values():
			if control is Button and (actions.is_ancestor_of(control) or _town_departure.is_ancestor_of(control)) \
					and control.visible and not control.disabled:
				_grab_visible_focus.call_deferred(control)
				break


func _chapter_actions() -> void:
	if _letter_open:
		_letter_actions(view.letter_thread)
		return
	if _protection_archive_open:
		_protection_archive()
		return
	if remembrance_history_open:
		var hunt := _hunt_by_id(remembrance_history_general)
		_label(actions, "%s · 已提交的追忆对白" % hunt.name, GOLD, 24)
		_button("返回旧档案", _remembrance_key(hunt.id), _toggle_remembrance_history.bind(hunt.id))
		var records: Array = hunt.memory_records
		if MemoryCopy.supported(hunt.id):
			if hunt.id == "MG01" or hunt.awakened:
				_label(actions, MemoryCopy.ui(hunt.id, "TIP.RECALL_REPLAY"), MUTED, 16)
			if hunt.awakened:
				_ado_passage(actions, MemoryCopy.pages(hunt.id + ".RECALL_REPLAY"))
		for index in records.size():
			var record: Dictionary = records[index]
			if record.committed:
				_label(actions, "第 %d 段" % (index + 1), INK, 17)
				if MemoryCopy.supported(hunt.id):
					for text: String in MemoryCopy.pages(hunt.id + (".W1_70" if index == 0 else ".W2_35")):
						_label(actions, text, MUTED, 16)
				else:
					for line in record.lines:
						_label(actions, "%s  %s" % [line.speaker, line.text], MUTED, 16)
		return
	var chapter: Dictionary = view.get("chapter", {})
	if chapter_history_open:
		_chapter_history(chapter)
		return
	_label(actions, "暮汀 · 旧档案", GOLD, 24)
	if not _chapter_completion_story.is_empty():
		_label(actions, SevStory.UI["CH2.DLG.COMPLETE"], GOLD, 18)
		var result := AdoStory.new()
		result.name = &"ChapterResult"
		actions.add_child(result)
		result.present(SevStory.STORY[_chapter_completion_story], settings["大字"])
		_button("收起章节结案", "chapter-result-close", _close_chapter_result)
		_town_rule(actions)
	if not chapter.get("reviewed", false):
		_label(actions, "调查已交回 · 待核对旧日志", MUTED, 16)
		_input_action(ChapterCopy.text("UI.S07.BTN.CHECK_LOG"), "quest", ["review", "CONFIRM"],
			"请许苇将远眺记录与旧日志核对。\n" + chapter.observation)
	elif not chapter.get("archived", false):
		_label(actions, ChapterCopy.text("UI.S07.TIP.ST103_REPLAY"), MUTED, 16)
		_label(actions, chapter.review_exchange, MUTED, 16)
		var next_budget: Dictionary = chapter.archive_budget
		_input_action(ChapterCopy.text("UI.S07.BTN.SUBMIT_ARCHIVE"), "quest", ["archive", "CONFIRM"],
			"完成首章\n出征 Cost %d → %d\n战斗 Cost %d → %d\n应召印 ×%d\n基础技能书自选权益 ×1\n任务物品「%s」" % [
				int(view.budget.expedition), int(next_budget.expedition), int(view.budget.battle), int(next_budget.battle),
				int(chapter.archive_seals), chapter.archive_item])
	else:
		_label(actions, "首章已交档 · 应召印库存 %d 枚" % int(chapter.seals), INK, 17)
		_label(actions, ChapterCopy.text("UI.S02.HUD.GOAL_ST104_DONE"), MUTED, 16)
	_button("查阅交档记录", "chapter-history", _toggle_chapter_history)
	_button("回查首次远征", "first-expedition", _toggle_first_expedition)
	var cases: Dictionary = view.get("protection_cases", {})
	if not cases.get("reports", []).is_empty() or not cases.get("followups", []).is_empty():
		_button("查看庇护案件", "protection-archive", _toggle_protection_archive)
	if not view.get("letter_thread", {}).is_empty():
		_button("查看未署名的回信", "letter-open", _toggle_letter)
	if chapter.archived:
		_label(actions, "阿铎 · 裂口铜哨", GOLD, 17)
		var whistle: Dictionary = view.whistle
		var stage := str(whistle.get("stage", ""))
		if stage == "record":
			_label(actions, chapter.whistle_clue, MUTED, 16)
		var dialogue := ChapterCopy.clockmaker_line(stage)
		if not dialogue.is_empty():
			_label(actions, dialogue, INK, 16)
			_label(actions, ChapterCopy.whistle_tip(stage, int(whistle.price)), MUTED, 16)
		var current_budget: Dictionary = view.budget
		_label(actions, "当前出征 Cost %d · 战斗 Cost %d" % [
			int(current_budget.expedition), int(current_budget.battle)], MUTED, 16)
		var selected: Dictionary = chapter.get("book_selected", {})
		if not selected.is_empty():
			_label(actions, _chapter_book_text(selected), MUTED, 16)
		elif not chapter.get("books", []).is_empty():
			_button("自选一本基础技能书", "chapter-books", _toggle_books)
		if int(chapter.seals) > 0:
			_input_action("应召一名英雄 · 1 枚应召印", "summon", [chapter.summon_id, "CONFIRM"],
				"使用一枚应召印，应召一名尚未获得的英雄。")
		var ado: Dictionary = view.get("hunt", {})
		var sev: Dictionary = view.get("sev_hunt", {})
		if ado.get("reported", false) != sev.get("reported", false):
			var progress := _chapter_missing_report(ado, "断誓堡垒") if sev.reported else _chapter_missing_report(sev, "回声林海")
			_label(actions, progress, MUTED, 16)
		if not sev.is_empty():
			_button("查看线索册", "clue-book", _toggle_clue_book)
		if not sev.get("bark_carving", {}).is_empty():
			_label(actions, SevStory.UI["CH2.TIP.BARK_CARVING"], INK, 16)
		for hunt: Dictionary in view.get("hunts", []):
			if hunt.defeated:
				if hunt.has("memory_records"):
					_hunt_archive(hunt)
				else:
					_hunt_report(hunt)
			if hunt.id == "MG02":
				if not hunt.defeated:
					_label(actions, "击败猎迹将并安全归城后，才能交存这份报告。", MUTED, 16)
				_scarf_section(view.scarf)
	if not view.get("whistle", {}).is_empty():
		_button("查看铜哨寄存委托", "tasks-whistle", _town_tab.bind("tasks", _town_event_key("MG01")))
	for original: Dictionary in view.get("later_evidence", {}).values():
		_general_evidence_section(original)


func _close_chapter_result() -> void:
	_chapter_completion_story = ""
	_render()


func _chapter_history(chapter: Dictionary) -> void:
	_label(actions, "交档记录", GOLD, 24)
	_button("返回旧档案", "chapter-history", _toggle_chapter_history)
	var records: Array = chapter.history.duplicate(true)
	for record: Dictionary in records:
		if record.get("commission", false):
			record.text = _commission_grant_text(view.commission_receipt)
		if record.id == "ST-104":
			var budget: Dictionary = chapter.archive_budget
			var details := PackedStringArray([record.text,
				"交档后出征 Cost %d · 战斗 Cost %d" % [int(budget.expedition), int(budget.battle)],
				"首交发放应召印 ×%d" % int(chapter.archive_seals)])
			if chapter.choice_granted:
				details.append("登记基础技能书自选权益 ×1")
			if not chapter.book_selected.is_empty():
				details.append(_chapter_book_text(chapter.book_selected))
			details.append(ChapterCopy.text("UI.S07.TIP.REPLAY_NO_DUP"))
			record.text = "\n".join(details)
	if records.is_empty():
		return
	if _archive_record_id.is_empty():
		_archive_record_id = records.back().id
	for hunt: Dictionary in view.get("hunts", []):
		if hunt.reported:
			var id := "report" if hunt.id == "MG01" else "report-" + str(hunt.id)
			records.append({"id": id, "title": "%s讨伐报告" % hunt.name, "day": hunt.report_delivery_day,
				"text": "\n".join(_hunt_report_lines(hunt))})
	var collection: Dictionary = view.get("whistle", {}).get("collection", {})
	if not collection.is_empty():
		records.append({"id": "whistle", "title": "裂口铜哨", "day": collection.day,
			"text": _whistle_receipt_text(collection)})
	for record: Dictionary in records:
		var id: String = record.id
		var button := _button(record.title, "archive-" + id, _choose_archive_record.bind(id))
		if id == _archive_record_id:
			var active := _box("413124", "d7ae69", 3, 8)
			button.add_theme_stylebox_override("normal", active)
			button.add_theme_stylebox_override("hover", active)
			button.add_theme_color_override("font_color", GOLD)
			_archive_page.show_record(record, settings["大字"])


func _choose_archive_record(id: String) -> void:
	_archive_record_id = id
	focus_key = "archive-" + id
	_render()


func _chapter_book_text(book: Dictionary) -> String:
	var receipt := "已领技能书 · " + str(book.name)
	if book.claimed_day != null:
		receipt += " · 第 %d 日" % int(book.claimed_day)
	return receipt + "\n书库现存 %d 本" % int(book.count)


func _commission_grant_text(receipt: Dictionary) -> String:
	var text := "初次登记 %d 名队员。" % int(receipt.members)
	var resources: Dictionary = receipt.resources
	if resources.has_all(["copper", "crystal", "supply"]):
		text += "配发 %d 铜、%d 结晶和 %d 补给。" % [
			int(resources.copper), int(resources.crystal), int(resources.supply)]
	return text


func _toggle_first_expedition() -> void:
	if not _first_expedition_open:
		_first_expedition_scroll = _action_scroll.scroll_vertical
	_first_expedition_open = not _first_expedition_open
	focus_key = "first-expedition-back" if _first_expedition_open else "first-expedition"
	_render()
	_action_scroll.set_deferred("scroll_vertical", 0 if _first_expedition_open else _first_expedition_scroll)


func _toggle_chapter_history() -> void:
	_ado_first_report_receipt = ""
	_ado_recall_completed = false
	_sev_first_report_receipt = ""
	_sev_recall_completed = false
	_chapter_completion_story = ""
	if not chapter_history_open:
		_archive_list_scroll = _action_scroll.scroll_vertical
		_archive_record_id = ""
	chapter_history_open = not chapter_history_open
	focus_key = "chapter-history"
	_render()
	_action_scroll.set_deferred("scroll_vertical", 0 if chapter_history_open else _archive_list_scroll)


func _toggle_books() -> void:
	books_open = not books_open
	if books_open:
		_archive_list_scroll = _action_scroll.scroll_vertical
		_previewed_book = view.chapter.books[0]
		focus_key = "book choice ST-104 %s CONFIRM" % _previewed_book.id
	else:
		_previewed_book = {}
		focus_key = "chapter-books"
	_render()
	_action_scroll.set_deferred("scroll_vertical", 0 if books_open else _archive_list_scroll)


func _chapter_book_choices() -> void:
	_label(actions, "自选一本基础技能书", GOLD, 24)
	_button("返回旧档案", "chapter-books", _toggle_books)
	for book: Dictionary in view.chapter.books:
		var entry := _input_action(book.name, "book", ["choice", "ST-104", book.id, "CONFIRM"],
			"领取「%s」，使用本次首章自选权益。入库后可在暮汀学习。\n%s\n%s" % [
				book.name, book.timing, book.summary])
		entry.focus_entered.connect(_preview_chapter_book.bind(book))
		entry.gui_input.connect(_point_at_chapter_book.bind(entry))
	_preview_chapter_book(_previewed_book)


func _point_at_chapter_book(event: InputEvent, entry: Button) -> void:
	if event is InputEventMouseMotion and event.relative != Vector2.ZERO and not entry.has_focus():
		entry.grab_focus()


func _preview_chapter_book(book: Dictionary) -> void:
	if not books_open or book.is_empty() or settings_open or captions_open or client.blocked:
		return
	_previewed_book = book
	_archive_page.show_document(book.id, "首章自选 · 基础技能书", book.name,
		"%s\n\n%s" % [book.timing, book.summary], settings["大字"])
	_archive_page.show_readers(book.get("learners", []), book.get("known", []), settings["大字"])


func _town_event_key(id: String) -> String:
	return "town-event-" + id


func _town_evidence_waiting() -> bool:
	for id: String in TownQuestScripts.IDS:
		var stage: String = TownQuestScripts.evidence(id, view).get("stage", "")
		if stage in TownQuestScripts.STAGES or stage == "field":
			return true
	return false


func _town_evidence_cards() -> bool:
	var shown := false
	for id: String in TownQuestScripts.IDS:
		var entry := TownQuestScripts.evidence(id, view)
		if entry.is_empty():
			continue
		if not shown:
			_label(actions, "城镇支线 / 证物委托", GOLD, 19)
			shown = true
		if id == "MG01":
			_whistle_task_card(entry)
		else:
			_evidence_task_card(id, entry)
	return shown


func _whistle_task_card(whistle: Dictionary) -> void:
	_evidence_task_card("MG01", whistle)


func _evidence_task_card(id: String, entry: Dictionary) -> void:
	var script: Dictionary = TownQuestScripts.QUESTS[id]
	var stage: String = entry.stage
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", _box("39291d94", "806346", 4, 12))
	actions.add_child(card)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 7)
	card.add_child(body)
	var heading := _evidence_card_row(body)
	var title := _label(heading, script.title, INK, 18)
	title.size_flags_horizontal = SIZE_EXPAND_FILL
	title.size_flags_vertical = SIZE_SHRINK_CENTER
	title.autowrap_mode = TextServer.AUTOWRAP_OFF
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	var badge := PanelContainer.new()
	badge.size_flags_vertical = SIZE_SHRINK_CENTER
	var badge_style := _box("3b3024", "735b40", 6, 2)
	badge_style.set_content_margin(SIDE_LEFT, 8)
	badge_style.set_content_margin(SIDE_RIGHT, 8)
	badge.add_theme_stylebox_override("panel", badge_style)
	heading.add_child(badge)
	var status := "已完成" if stage == "done" else ("现场自取" if stage == "field" else "进行中")
	_label(badge, status, GOLD, 14).autowrap_mode = TextServer.AUTOWRAP_OFF

	var steps := _evidence_card_row(body)
	var completed := [not str(entry.get("record", "")).is_empty(),
		not str(entry.get("witness", "")).is_empty(), stage == "done"]
	for index in script.steps.size():
		if index > 0:
			_label(steps, "─", MUTED, 14).autowrap_mode = TextServer.AUTOWRAP_OFF
		var step := _label(steps, ("✓ " if completed[index] else "○ ") + script.steps[index],
			GOLD if completed[index] else MUTED, 14)
		step.autowrap_mode = TextServer.AUTOWRAP_OFF

	var footer := _evidence_card_row(body)
	var hint := "前往证人处核实证词" if stage == "witness" else "查看登记，核对原物"
	match stage:
		"collect": hint = "已核实证词 · 取回需 " + TownQuestScripts.cost_text(TownQuestScripts.cost(id, entry))
		"done": hint = TownQuestScripts.collection_text(entry, id)
		"field": hint = "已定位%s · 可带队调查" % entry.field.site_name
	if id == "MG02":
		hint = _scarf_next_hint(entry)
	var note := _label(footer, hint, MUTED, 14)
	note.autowrap_mode = TextServer.AUTOWRAP_OFF
	note.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	note.tooltip_text = hint
	note.size_flags_horizontal = SIZE_EXPAND_FILL
	note.size_flags_vertical = SIZE_SHRINK_CENTER
	_evidence_scene_button(id, stage, footer)
	if id == "MG01":
		_label(body, AdoStory.UI["TIP.WHISTLE_SHARED"], MUTED, 16)
	elif id == "MG02":
		_label(body, SevStory.UI["TIP.SCARF_SHARED"], MUTED, 16)


func _scarf_next_hint(entry: Dictionary) -> String:
	match entry.stage:
		"witness": return "请秦姨核实围巾的针脚。"
		"collect": return "可付 %d 木纤代领，或付同价定位旧织坊。" % int(entry.price)
		"field": return "旧织坊已经定位，带 %d 份补给前往调查。" % int(entry.field.quote.supply)
		"done": return "红围巾已进线索册，可在赛芙的记忆中出示。"
		_: return SevStory.UI["TIP.SCARF_NEXT"]


func _evidence_card_row(parent: Container) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	parent.add_child(row)
	return row


func _evidence_scene_button(id: String, stage: String, parent: Container) -> void:
	var index := TownQuestScripts.STAGES.find(stage)
	var label: String = TownQuestScripts.QUESTS[id].launch[index] if index >= 0 else "回看经过"
	if stage == "field":
		label = "前往%s ▸" % TownQuestScripts.evidence(id, view).field.site_name
	var entry := _button(label, _town_event_key(id), _open_town_event.bind(id), not client.busy and not client.blocked, parent)
	_style_town_action(entry, "TownQuick", 14, 32.0)
	entry.size_flags_horizontal = SIZE_SHRINK_END


func _whistle_receipt_text(collection: Dictionary) -> String:
	if collection.get("source") == "field":
		return "裂口铜哨 · 第 %d 日从旧岗亭取回 · 定位时已付 %d 铜；寄存柜已空。" % [int(collection.day), int(collection.copper)]
	return "裂口铜哨 · 第 %d 日修缮取回 · 支付 %d 铜" % [int(collection.day), int(collection.copper)]


func _scarf_section(scarf: Dictionary) -> void:
	_button("收起围巾委托" if scarf_open else view.sev_hunt.name + " · " + str(scarf.name), "scarf-section", _toggle_scarf)
	if not scarf_open:
		return
	_evidence_task_card("MG02", scarf)

func _toggle_scarf() -> void:
	scarf_open = not scarf_open
	focus_key = "scarf-section"
	_render()


func _general_evidence_section(original: Dictionary) -> void:
	var opened_here: bool = _general_evidence_open == original.id
	var title := "%s · %s" % [original.general, original.item]
	_button("收起" + title if opened_here else title, "general-evidence-" + original.id,
		_toggle_general_evidence.bind(original.id))
	if not opened_here:
		return
	_evidence_task_card(original.id, original)

func _toggle_general_evidence(general_id: String) -> void:
	_general_evidence_open = "" if _general_evidence_open == general_id else general_id
	focus_key = "general-evidence-" + general_id
	_render()


func _hunt_reward(hunt: Dictionary) -> String:
	return "「%s」×1 · 应召印 ×%d" % [hunt.report_book.name, int(hunt.report_seals)]


func _is_ado_report_receipt(active: Variant) -> bool:
	return active is Dictionary and active.get("line_count", 0) == 1 \
		and active.get("line", {}).get("receipt", false) \
		and active.get("id", "") in ["fact-ST-201", ADO_CHAPTER_REPORT_RECEIPT]


func _is_sev_report_receipt(active: Variant) -> bool:
	return active is Dictionary and active.get("line_count", 0) == 1 \
		and active.get("line", {}).get("receipt", false) \
		and active.get("id", "") in ["fact-ST-202", "fact-ST-202,CH2_COMPLETE"]


func _chapter_missing_report(hunt: Dictionary, region: String) -> String:
	var hint: String = SevStory.UI["CH2.HUD.PROGRESS"] if region == "回声林海" else "还缺断誓堡垒报告。"
	return hint + ("可到「旧档案」交存。" if hunt.get("report_ready", false) else "")


func _ado_first_report_reward(ado: Dictionary) -> String:
	var next_hint := "还缺回声林海报告完成第二章。"
	if view.get("sev_hunt", {}).get("reported", false):
		var budget: Dictionary = view.budget
		next_hint = "第二章两份报告已齐，预算升至%d/%d。" % [int(budget.expedition), int(budget.battle)]
	elif not ado.awakened:
		next_hint = "还缺回声林海报告；阿铎旧忆可经「旧档案」追忆。"
	return ADO_REPORT_COPY["UI.S201.DLG.FIRST_REWARD"] % next_hint


func _hunt_report_lines(hunt: Dictionary) -> PackedStringArray:
	var lines := PackedStringArray()
	if hunt.report_ready and hunt.victory_day != null:
		lines.append("第 %d 日胜利 · 第 %d 日安全归城" % [int(hunt.victory_day), int(hunt.report_return_day)])
	if hunt.reported:
		lines.append("报告已交存 · 首交奖励\n" + _hunt_reward(hunt))
		lines.append("第 %d 日交存" % int(hunt.report_delivery_day))
		lines.append("「%s」现存 %d 本" % [hunt.report_book.name, int(hunt.report_book.count)])
		if hunt.id == "MG01" and _ado_first_report_receipt.is_empty():
			lines.append(ADO_REPORT_COPY["UI.S201.TIP.REPORT_REPLAY"])
			lines.append(AdoStory.STORY["ST201.REPORT_REPLAY_AWAKEN" if hunt.awakened else "ST201.REPORT_REPLAY_NORMAL"][0])
		elif hunt.id == "MG02" and _sev_first_report_receipt.is_empty():
			lines.append(SevStory.UI["TIP.REPORT_REPLAY"])
			lines.append(SevStory.STORY["ST202.REPORT_REPLAY_AWAKEN" if hunt.awakened else "ST202.REPORT_REPLAY_NORMAL"][0])
	return lines


func _pending_hunt_report(slice: Dictionary, this_return := false) -> Dictionary:
	for hunt: Dictionary in slice.get("hunts", []):
		if hunt.report_ready and not hunt.reported \
				and (not this_return or hunt.report_this_return):
			return hunt
	return {}


func _hunt_report(hunt: Dictionary) -> void:
	var title := "%s讨伐报告" % hunt.name
	_label(actions, title, GOLD, 17)
	for line in _hunt_report_lines(hunt):
		_label(actions, line, MUTED, 16)
	if hunt.reported:
		return
	if hunt.report_ready:
		var caption := str(ADO_REPORT_COPY["UI.S201.BTN.SUBMIT_REPORT"]) if hunt.id == "MG01" else (SevStory.UI["BTN.SUBMIT_REPORT"] if hunt.id == "MG02" else "交存" + title)
		_input_action(caption, "quest", ["report", hunt.id, "CONFIRM"],
			"交存安全归城的胜利报告\n首交奖励\n" + _hunt_reward(hunt))
	else:
		_label(actions, "已记录胜利，报告等待安全归城。", MUTED, 16)


func _hunt_by_id(general_id: String) -> Dictionary:
	for hunt: Dictionary in view.get("hunts", []):
		if hunt.id == general_id:
			return hunt
	return {}


func _remembrance_key(general_id: String) -> String:
	return "remembrance-history" if general_id == "MG01" else "remembrance-history-" + general_id


func _hunt_archive(hunt: Dictionary) -> void:
	_hunt_report(hunt)
	_label(actions, "%s · 追忆" % hunt.name, GOLD, 17)
	var records: Array = hunt.memory_records
	if hunt.id == "MG02" and hunt.reported and not hunt.awakened:
		_label(actions, SevStory.UI["HUD.GOAL_RECALL"], MUTED, 16)
	if (hunt.id == "MG01" and _ado_recall_completed) or (hunt.id == "MG02" and _sev_recall_completed):
		_label(actions, MemoryCopy.ui(hunt.id, "DLG.RECALL_DONE"), GOLD, 17)
		_ado_passage(actions, MemoryCopy.pages(hunt.id + ".POST_WIN_AWAKEN") + MemoryCopy.pages(hunt.id + ".RECALL_COMPLETE"))
	if hunt.id == "MG01" and not _ado_first_report_receipt.is_empty():
		_ado_passage(actions, AdoStory.STORY["ST201.REPORT_FIRST_AWAKEN" if hunt.awakened else "ST201.REPORT_FIRST_UNAWAKEN"])
	if hunt.id == "MG02" and not _sev_first_report_receipt.is_empty():
		_ado_passage(actions, SevStory.STORY["ST202.REPORT_FIRST_AWAKEN" if hunt.awakened else "ST202.REPORT_FIRST_UNAWAKEN"])
	if hunt.awakened:
		_label(actions, "%s已保留记忆" % hunt.name, INK, 16)
	elif hunt.evidence and not records.is_empty():
		var first: Dictionary = records[0]
		var item: String = {"MG01": "铜哨", "MG02": "红围巾"}.get(hunt.id, hunt.item)
		var caption: String = MemoryCopy.ui(hunt.id, "BTN.RECALL_START") if MemoryCopy.supported(hunt.id) else "凭%s和证词开始追忆" % item
		if first.committed:
			caption = "继续追忆 · 第 2 段"
		elif first.skipped:
			caption = "继续追忆 · 补做第 1 段"
		_input_action(caption, "remember", [hunt.id])
	else:
		var missing: PackedStringArray = []
		if not hunt.has_item:
			missing.append(hunt.item)
		if not hunt.has_testimony:
			var testimony := {"MG01": "铜哨证词", "MG02": "秦姨证词",
				"MG03": "医舍核实的证词", "MG04": "工具保管人核实的证词"}
			missing.append(testimony[hunt.id])
		if hunt.id == "MG01" and not missing.is_empty():
			_label(actions, ADO_REPORT_COPY["UI.S201.ERR.RECALL_MISSING"] % "与".join(missing), MUTED, 16)
		elif hunt.id == "MG02":
			_label(actions, SevStory.UI["ERR.RECALL_MISSING"].format({"missing": "和".join(missing)}), MUTED, 16)
		else:
			_label(actions, "追忆尚缺" + "、".join(missing) + "。", MUTED, 16)
	if records.any(func(record: Dictionary) -> bool: return record.committed):
		_button("回看已提交的追忆对白", _remembrance_key(hunt.id), _toggle_remembrance_history.bind(hunt.id))


func _toggle_remembrance_history(general_id: String) -> void:
	_ado_first_report_receipt = ""
	_ado_recall_completed = false
	_sev_first_report_receipt = ""
	_sev_recall_completed = false
	_chapter_completion_story = ""
	remembrance_history_open = not remembrance_history_open
	remembrance_history_general = general_id
	_memory_reply = ""
	focus_key = _remembrance_key(general_id)
	if remembrance_history_open:
		_action_scroll.scroll_vertical = 0
	_render()
	if remembrance_history_open:
		_action_scroll.set_deferred("scroll_vertical", 0)


func _day_consequence(text: String) -> String:
	var due: Array = view.get("rescue", {}).get("due", [])
	return _with_expiry_warning(text, due)


func _tutorial_departure_args() -> Array:
	return ["start", "CONFIRM"] if not view.get("rescue", {}).get("due", []).is_empty() else ["start"]


func _with_expiry_warning(text: String, due: Array) -> String:
	if due.is_empty():
		return text
	var labels := {}
	for batch in view.get("rescue", {}).get("batches", []):
		for member in batch.members:
			labels[member.instance_id] = _name(member)
	var names := due.map(func(id): return labels.get(id, id))
	return text + "\n第 %d 日结算时，救援将超期\n%s" % [int(view.day) + 1, "、".join(names)]


func _buy_supply(parent: Container = null) -> Button:
	var price := int(view.preparation.supply_price)
	return _input_action("采购 1 份补给 · %d 铜" % price, "buy_supply", ["1"], "支付 %d 铜。" % price,
		int(view.town_roster.copper) >= price, parent)


func _rest_action(parent: Container = null) -> Button:
	return _input_action("休整一日", "rest", ["CONFIRM"],
		_day_consequence("推进至第 %d 日，结算随队和留城队员的旧伤，并减轻侵蚀。" % (int(view.day) + 1)),
		true, parent)


func _select_construction(project: String) -> void:
	focus_key = "construction-project-" + project
	construction_project = project
	_render()


func _select_research_member(id: String) -> void:
	research_member_id = id
	focus_key = "research correlate %s CONFIRM" % id
	_render()


func _research_rewards(reward: Dictionary) -> void:
	var selected: Dictionary = reward.get("selected", {})
	if not selected.is_empty():
		_label(actions, "进阶技能书「%s」已领取" % selected.name, INK, 17)
		return
	if reward.get("choices", []).is_empty():
		return
	_label(actions, "自选一本进阶技能书", GOLD, 17)
	for book: Dictionary in reward.choices:
		_input_action(book.name, "book", ["choice", "ST-303", book.id, "CONFIRM"],
			"领取「%s」。\n%s\n%s" % [book.name, book.timing, book.summary])


func _research_actions(research: Dictionary) -> void:
	_label(actions, "遗迹观测站 · %d级" % int(research.level), GOLD, 24)
	_label(actions, "研究材料 · %s" % "、".join(research.fragments), INK, 17)
	if research.delivered:
		_label(actions, "ST-303 已交付 · 第三章完成", INK, 17)
		_label(actions, "出征 Cost %d · 战斗 Cost %d" % [int(view.budget.expedition), int(view.budget.battle)], MUTED, 16)
		_agla_research_actions(research.agla)
		_research_rewards(research.reward)
		return
	if not research.blocker.is_empty():
		_label(actions, research.blocker, MUTED, 16)
		if int(research.level) < int(research.required_level):
			_button("查看观测站施工", "research-construction", _town_tab.bind("construction", "lamp_store"))
		return
	match research.action:
		"analyze":
			_input_action("解析旧终端", "research", ["analyze", "CONFIRM"], "请许苇解析封存档案并取得旧终端解析片。")
		"correlate":
			_label(actions, "选择一名随队队员核对终端记录", INK, 17)
			var selected: Dictionary = {}
			for member: Dictionary in research.members:
				if member.id == research_member_id:
					selected = member
				_button(member.name, "research-member-" + member.id,
					_select_research_member.bind(member.id), member.id != research_member_id)
			if not selected.is_empty():
				_input_action("核对%s的记录" % selected.name, "research", ["correlate", selected.id, "CONFIRM"],
					"核对%s与旧终端的记录编号。" % selected.name)
		"test":
			_input_action("验证空闲链路", "research", ["test", "CONFIRM"], "在空闲链路验证实验控制与生命支持能否独立运行。")
		"deliver":
			_input_action("交付研究结果", "research", ["deliver", "CONFIRM"],
				"将隔离验证结果与四将讨伐报告交存，完成第三章。")


func _agla_research_actions(agla: Dictionary) -> void:
	_label(actions, agla.name, GOLD, 19)
	var assembly: Dictionary = agla.assembly
	if not assembly.is_empty():
		_label(actions, "第 %d 日已合成 · 三枚片段的来源已登记" % int(assembly.day), INK, 16)
		_label(actions, "合成已支付 " + _service_cost(assembly.paid.materials) + "、%d 铜" % int(assembly.paid.copper), MUTED, 16)
		_button("查看 Agla 携带状态", "agla-finale", _town_tab.bind("finale"))
		return
	var cost: String = _service_cost(agla.cost)
	_label(actions, "合成费用 " + cost + " · 0 行动日", INK, 16)
	var available := _service_cost(agla.funds)
	if not available.is_empty():
		_label(actions, "现有 " + available, MUTED, 16)
	if not agla.missing.is_empty():
		_label(actions, "尚缺 " + "、".join(agla.missing), ALERT, 16)
	if agla.needs_workshop:
		_button("查看工坊升级", "agla-workshop", _town_tab.bind("construction", "armory"))
	if agla.needs_materials:
		_button("查看材料委托", "agla-materials", _town_tab.bind("items"))
	if agla.needs_memories:
		_button("查看原物与追忆", "agla-memories", _town_tab.bind("chapter"))
	_input_action("合成 Agla", "agla", ["craft", "CONFIRM"],
		"支付%s，合成唯一的 Agla，默认随队携带。保留片段来源和觉醒记录，不消耗行动日。" % cost,
		agla.missing.is_empty())


func _toggle_finale_preview() -> void:
	finale_preview_open = not finale_preview_open
	focus_key = "finale-preview"
	_render()


func _toggle_finale_executor() -> void:
	finale_executor_open = not finale_executor_open
	focus_key = "finale-executor"
	_render()


func _finale_executor_actions(executor: Dictionary) -> void:
	var selected: Dictionary = executor.selected
	if selected.is_empty():
		_label(actions, "原执行者已无法上场" if executor.stale else "暂无可上场的执行者", ALERT, 16)
	else:
		_label(actions, "%s · %s" % ["已指定接入执行者" if executor.explicit else "默认接入执行者", selected.name], INK, 17)
	if executor.options.is_empty():
		return
	_button("收起执行者名单" if finale_executor_open else "选择接入执行者", "finale-executor", _toggle_finale_executor)
	if finale_executor_open:
		_label(actions, "管理员战接入时，实际进入接入格的人类可以接任。", MUTED, 16)
		for member: Dictionary in executor.options:
			var is_selected: bool = executor.explicit and member.id == selected.get("id", "")
			_input_action(("已指定 · " if is_selected else "指定 · ") + member.name, "finale", ["executor", member.id],
				"", not is_selected, null, "finale-executor")


func _finale_preparation(finale: Dictionary) -> void:
	_label(actions, "终战整备", GOLD, 24)
	var history: Dictionary = finale.get("retry_history", {})
	if not history.is_empty():
		var cause := "格式化失败" if history.cause == "FORMATTING_FAILED" else "终战败北"
		_label(actions, "已保留 %d 次失败记录 · 最近一次为第 %d 日%s" % [int(history.count), int(history.day), cause], MUTED, 16)
	var agla: Dictionary = finale.agla
	var carrier := ("携带 Agla" if finale.agla_carried else "Agla 已封存") if agla.assembled else "Agla 未合成"
	_label(actions, "路线 %s · %s" % [finale.route, carrier], INK, 17)
	if finale.agla_carried:
		_label(actions, "携带 Agla 时，管理员战需要完成接入。", MUTED, 16)
	var budget: Dictionary = finale.budget
	_label(actions, "整备后出征 Cost %d · 战斗 Cost %d" % [int(budget.expedition), int(budget.battle)], MUTED, 16)
	if agla.seal_pending:
		_label(actions, "封存提议待确认。封存后预选路线 A，只接管虚拟世界，肉身继续沉睡。随后需重新确认终战整备。", ALERT, 16)
		_input_action("取消封存提议", "finale", ["cancel"])
		_input_action("确认封存 Agla", "finale", ["seal", "CONFIRM"])
		return
	if agla.assembled:
		if agla.sealed:
			_input_action("恢复携带 Agla", "finale", ["carry", "CONFIRM"],
				"恢复携带并预选路线 B，随后重新确认终战整备。")
		else:
			_input_action("查看 Agla 封存后果", "finale", ["seal"])
	else:
		_button("查看 Agla 合成条件", "finale-agla-research", _town_tab.bind("research"))
	if finale.has("executor"):
		_finale_executor_actions(finale.executor)
	_button("查看随队成员与装备", "finale-roster", _town_tab.bind("roster"))
	var worn: Dictionary = view.get("equipment", {}).get("worn", {})
	for member: Dictionary in view.party:
		if member.deployed:
			var items: Array = worn.get(member.instance_id, [])
			var loadout := " · " + "、".join(items.map(func(item: Dictionary): return item.name)) if not items.is_empty() else ""
			_label(actions, "%s · 生命 %d/%d%s" % [_name(member), int(member.hp), int(member.max_hp), loadout], MUTED, 16)
	_button("收起敌阵预览" if finale_preview_open else "查看两战敌阵", "finale-preview", _toggle_finale_preview)
	if finale_preview_open:
		for fight: Dictionary in finale.previews:
			_label(actions, fight.title, GOLD, 17)
			for unit: Dictionary in fight.units:
				var skills: PackedStringArray = []
				for move: Dictionary in unit.moves:
					var description := "%s · 蓄势 %d 拍" % [move.name, int(move.windup)]
					if int(move.range) > 0 and int(move.range) < 99:
						description += " · 射程 %d" % int(move.range)
					skills.append(description)
				_label(actions, "%s · 生命 %d
%s" % [unit.name, int(unit.hp), "、".join(skills)], MUTED, 16)
		_label(actions, "管理员生命降至 25% 时启动格式化倒计时。", MUTED, 16)
	if finale.preparation_stale:
		_label(actions, "携带状态已改变，请重新确认整备。", MUTED, 16)
	if not finale.blocker.is_empty():
		_label(actions, finale.blocker, ALERT, 16)
	if finale.prepared:
		_input_action("单向进入终战", "finale", ["enter", "CONFIRM"], finale.risk, finale.blocker.is_empty())
	else:
		_input_action("确认终战整备", "finale", ["prepare", "CONFIRM"], finale.risk, finale.blocker.is_empty())


func _finale_battle_title(stage: String) -> String:
	return "初生魔王" if stage == "DEMON" else "管理员"


func _toggle_finale_terms() -> void:
	finale_terms_open = not finale_terms_open
	focus_key = "finale-terms"
	_render()


func _finale_identity(finale: Dictionary) -> void:
	_label(actions, "决定是否保留独立人格", GOLD, 24)
	for line: String in finale.identity:
		_label(actions, line, INK, 17)
	var merger: Dictionary = finale.merger
	if merger.pending:
		_label(actions, "归并提议待确认", GOLD, 19)
		_label(actions, merger.terms, ALERT, 17)
		_input_action("取消归并提议", "finale", ["cancel"])
		_input_action("确认归并并结束本轮", "finale", ["merge", "CONFIRM"])
		return
	_button("收起归并条款" if finale_terms_open else "查看归并条款", "finale-terms", _toggle_finale_terms)
	_input_action("保留独立人格", "finale", ["choice", "KEEP_SELF"], "独立人格仍由你掌握。确认后迎战初生魔王。")
	if finale_terms_open:
		_label(actions, merger.terms.trim_prefix("确认归并："), INK, 17)
		_input_action("选择归并 · 进入确认", "finale", ["choice", "ACCEPT_MERGER"])


func _finale_regroup(finale: Dictionary) -> void:
	_label(actions, "重整幸存者", GOLD, 24)
	_label(actions, "连续战斗第 %d 拍 · 生命、技能次数和时钟延续" % int(finale.reports[0].tick), INK, 17)
	for member: Dictionary in view.party:
		var id: String = member.instance_id
		var available: bool = member.deployable and int(member.injury_days) == 0
		var status := ("上阵" if member.deployed else "预备") if available else "失能"
		_button("%s · %s · 生命 %d/%d" % [_name(member), status, int(member.hp), int(member.max_hp)],
			"member-" + id, _choose_member.bind(id), available)
		if finale.fatigue.has(id):
			var receipt: Dictionary = finale.fatigue[id]
			_label(actions, "后备损耗 · %d → 生命 %d" % [int(receipt.before), int(receipt.after)], MUTED, 16)
		if id == selected_id and available:
			_input_action("撤下部署" if member.deployed else "加入部署", "finale",
				["deploy", id, "off" if member.deployed else "on"])
			_deployment_cells(id, view.town_deploy_cells)
	if not finale.blocker.is_empty():
		_label(actions, finale.blocker, ALERT, 16)
	_input_action("迎战管理员", "finale", ["fight", "CONFIRM"], "沿用当前幸存者与阵位，连续进入第二场终战。",
		finale.blocker.is_empty())


func _finale_ending(finale: Dictionary) -> void:
	var ending: Dictionary = finale.get("ending", {})
	if ending.is_empty():
		return
	_label(actions, ending.title, GOLD, 24)
	_label(actions, ending.text, INK, 17)
	var retry: Dictionary = finale.get("retry", {})
	if retry.has("blocker"):
		_label(actions, retry.blocker, MUTED, 16)
	elif retry.has("day"):
		_input_action("查看终战重试", "finale", ["retry", "CONFIRM"],
			"将回到第 %d 日、进入终战前的整备。此次终战中的进度会回到检查点，失败结局保留在本槽的重试记录中。" % int(retry.day))
	_button("收起本轮档案" if _ending_archive_open else "查看本轮档案", "ending-archive", _toggle_ending_archive)
	var letters: Dictionary = view.get("letter_thread", {})
	if letters.get("complete", false):
		_letter_history(letters)
	if _ending_archive_open and not finale.reports.is_empty():
		_label(actions, "终战记录", GOLD, 17)
		for report: Dictionary in finale.reports:
			var stage := "DEMON" if report.encounter_id == "BATTLE-DEMON" else "ADMIN"
			_label(actions, "%s · %s · 第 %d 拍" % [
				_finale_battle_title(stage), REASONS.get(report.result, report.result), int(report.tick)], MUTED, 16)


func _toggle_ending_archive() -> void:
	_ending_archive_open = not _ending_archive_open
	_letter_history_open = false
	focus_key = "ending-archive"
	_render()


func _construction_status(project: Dictionary) -> String:
	var order: Dictionary = project.get("order", {})
	if not order.is_empty():
		return "%d级 %s · %d/%d" % [int(order.target), "暂停" if order.paused else "在建", int(order.progress), int(order.required)]
	if project.has("legacy_remaining"):
		return "1级 在建 · 还需 %d 次结算" % int(project.legacy_remaining)
	if int(project.level) > 0:
		if project.has("quote"):
			return "%d级 · 查看 %d级 报价" % [int(project.level), int(project.quote.target)]
		return "%d级 已竣工" % int(project.level)
	var quote: Dictionary = project.quote
	return "%d 铜 · %d 公共结晶" % [int(quote.paid.copper), int(quote.paid.crystal)] if quote.blocker.is_empty() else quote.blocker


func _town_columns() -> Array[VBoxContainer]:
	var layout := HBoxContainer.new()
	layout.add_theme_constant_override("separation", 22)
	layout.size_flags_vertical = SIZE_EXPAND_FILL
	actions.add_child(layout)
	var catalog := _town_scroll_column(layout, 1.35, 8)
	var divider := VSeparator.new()
	var line := StyleBoxLine.new()
	line.color = Color("a3896059")
	line.vertical = true
	line.thickness = 1
	divider.add_theme_stylebox_override("separator", line)
	layout.add_child(divider)
	return [catalog, _town_scroll_column(layout, 1.0, 12)]


func _town_scroll_column(parent: HBoxContainer, stretch: float, spacing: int) -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	scroll.size_flags_horizontal = SIZE_EXPAND_FILL
	scroll.size_flags_stretch_ratio = stretch
	scroll.get_v_scroll_bar().theme_type_variation = &"FieldScroll"
	parent.add_child(scroll)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", spacing)
	column.size_flags_horizontal = SIZE_EXPAND_FILL
	scroll.add_child(column)
	return column


func _town_column_title(parent: VBoxContainer, title: String, summary: String) -> void:
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 8)
	parent.add_child(header)
	var heading := _label(header, title, INK, 24)
	heading.size_flags_horizontal = SIZE_EXPAND_FILL
	heading.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var status := _label(header, summary, Color("cbb89e"), 16)
	status.autowrap_mode = TextServer.AUTOWRAP_OFF
	status.vertical_alignment = VERTICAL_ALIGNMENT_CENTER


func _town_project_list(parent: VBoxContainer) -> VBoxContainer:
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 0)
	parent.add_child(list)
	return list


func _town_project_row(parent: VBoxContainer, title: String, status: String, key: String,
		on_select: Callable, picked: bool) -> void:
	var row := _button(title, key, on_select, true, parent)
	_style_town_action(row, "TownProject", 17, 43.0)
	row.alignment = HORIZONTAL_ALIGNMENT_LEFT
	row.clip_text = true
	row.toggle_mode = true
	row.set_pressed_no_signal(picked)
	if picked:
		var gem := ColorRect.new()
		gem.mouse_filter = Control.MOUSE_FILTER_IGNORE
		gem.color = Color("b24533")
		gem.rotation = PI * 0.25
		row.add_child(gem)
		gem.set_anchors_and_offsets_preset(PRESET_CENTER_LEFT)
		gem.offset_left = 17
		gem.offset_top = -6
		gem.offset_right = 25
		gem.offset_bottom = 2
	var amount := _label(row, status, Color("58402a") if picked else Color("cabb9f"), 14 if not settings["大字"] else 17)
	amount.mouse_filter = Control.MOUSE_FILTER_IGNORE
	amount.autowrap_mode = TextServer.AUTOWRAP_OFF
	amount.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	amount.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	amount.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	amount.set_anchors_and_offsets_preset(PRESET_RIGHT_WIDE)
	amount.offset_left = -127
	amount.offset_right = -9
	row.tooltip_text = title + (" · " + status if not status.is_empty() else "")


func _town_pill(parent: HBoxContainer, title: String, key: String, callback: Callable, selected: bool,
		enabled := true) -> Button:
	var pill := _button(title, key, callback, enabled, parent)
	_style_town_action(pill, "TownPill", 15, 33.0)
	pill.size_flags_horizontal = SIZE_FILL
	pill.custom_minimum_size.x = 58 if settings["大字"] else 50
	pill.toggle_mode = true
	pill.set_pressed_no_signal(selected)
	return pill


func _construction_actions() -> void:
	var work: Dictionary = view.construction
	var columns := _town_columns()
	var catalog := columns[0]
	var detail := columns[1]
	_town_column_title(catalog, "暮汀 · 城镇施工", "施工位 %d/%d" % [int(work.occupied), int(work.workers)])
	_town_rule(catalog)
	var list := _town_project_list(catalog)
	var preview: Dictionary = {}
	for project: Dictionary in work.projects:
		if preview.is_empty() or project.key == construction_project:
			preview = project
	for project: Dictionary in work.projects:
		_town_project_row(list, project.name, _construction_status(project), "construction-project-" + project.key,
			_select_construction.bind(project.key), project.key == preview.key)
	if not preview.is_empty():
		_construction_detail(preview, work.order_id, detail)
	if int(work.occupied) > 0:
		_style_town_action(_rest_action(catalog), "TownQuick", 15, 33.0)


func _construction_detail(project: Dictionary, next_id: String, detail: VBoxContainer) -> void:
	var title := _label(detail, project.name, INK, 36 if not settings["大字"] else 42)
	title.add_theme_font_override("font", _field_title_font)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var seal := Control.new()
	seal.mouse_filter = Control.MOUSE_FILTER_IGNORE
	seal.custom_minimum_size.y = 96
	detail.add_child(seal)
	seal.draw.connect(_draw_construction_seal.bind(seal, str(project.key)))
	_label(detail, project.effect, INK, 17)
	_town_rule(detail)
	var order: Dictionary = project.get("order", {})
	if not order.is_empty():
		_label(detail, _construction_status(project), GOLD, 17)
		if order.rush:
			_label(detail, "已支付赶工费用，须等本次行动结算后调整。", MUTED, 16)
			return
		var refund: Dictionary = order.refund
		_input_action("撤销施工", "facility", ["cancel", order.id, "CONFIRM"],
			"撤销%s施工。退回 %d 铜和 %d 公共结晶。" % [project.name, int(refund.copper), int(refund.crystal)], true, detail)
		if order.pause:
			_input_action("暂停施工", "facility", ["pause", order.id, "CONFIRM"],
				"保留%s已付费用和进度，释放施工位。" % project.name, true, detail)
		if order.resume:
			_input_action("恢复施工", "facility", ["resume", order.id, "CONFIRM"],
				"恢复%s施工，占用一个自然施工位。" % project.name, true, detail)
	elif project.has("quote"):
		var quote: Dictionary = project.quote
		var copper := int(quote.paid.copper)
		var crystal := int(quote.paid.crystal)
		var required := int(quote.required)
		var target := int(quote.target)
		_label(detail, "%d级 工期 · %d 次行动结算" % [target, required], Color("b4a18b"), 15)
		if not quote.blocker.is_empty():
			var blocker := str(quote.blocker)
			if project.key == "armory" and not view.get("chapter", {}).get("archived", false):
				blocker = ChapterCopy.text("UI.S02.ERR.FACILITY_LOCKED", [str(project.name), blocker])
			_label(detail, blocker, ALERT, 16)
		_label(detail, "所需 · %d 铜 · %d 公共结晶" % [copper, crystal], GOLD, 17)
		var build := _input_action("开始施工", "facility", ["build", project.key, str(target), next_id, "CONFIRM"],
			"建设%s %d级。支付 %d 铜和 %d 公共结晶。\n开工不耗日，%d 次后续行动结算后竣工。" % [project.name, target, copper, crystal, required],
			quote.blocker.is_empty(), detail)
		_style_town_action(build, "TownDepart", 18, 41.0)
	if int(project.level) > 0 and project.key in ["barracks", "armory"]:
		_button("办理后勤服务", "construction-logistics", _town_tab.bind("logistics"), true, detail)
		if project.key == "armory":
			_button("制作随身道具", "construction-items", _town_tab.bind("items"), true, detail)
			if view.get("research", {}).get("delivered", false):
				_button("查看 Agla 合成条件", "construction-agla", _town_tab.bind("research"), true, detail)
	if project.key == "lamp_store" and not view.get("research", {}).is_empty():
		_button("查看遗迹研究", "construction-research", _town_tab.bind("research"), true, detail)


func _draw_construction_seal(canvas: Control, project: String) -> void:
	var center := canvas.size * 0.5
	var bronze := Color("9e7b4c79")
	for radius in [34.0, 39.0]:
		canvas.draw_arc(center, radius, 0.0, TAU, 64, bronze, 1.0, true)
	var points := PackedVector2Array([Vector2(0, -33), Vector2(33, 0), Vector2(0, 33), Vector2(-33, 0), Vector2(0, -33)])
	for i in points.size():
		points[i] += center
	canvas.draw_polyline(points, bronze, 1.0, true)
	if project == "hospital":
		canvas.draw_line(center + Vector2(-15, 0), center + Vector2(15, 0), bronze, 3.0, true)
		canvas.draw_line(center + Vector2(0, -15), center + Vector2(0, 15), bronze, 3.0, true)
	else:
		canvas.draw_circle(center, 11, bronze, false, 1.4, true)
		canvas.draw_line(center + Vector2(-18, 11), center + Vector2(18, -11), bronze, 1.4, true)


func _service_cost(cost: Dictionary) -> String:
	var labels := {"copper": "铜", "crystal": "公共结晶", "supply": "补给",
		"fiber": "木纤", "herb": "草药", "iron": "铁料", "crystal_shard": "晶屑"}
	var parts: PackedStringArray = []
	for resource in labels:
		if int(cost.get(resource, 0)) > 0:
			parts.append("%d %s" % [int(cost[resource]), labels[resource]])
	return "、".join(parts)


func _toggle_field_items() -> void:
	field_items_open = not field_items_open
	pouch_item = ""
	pouch_targets.clear()
	focus_key = "field-items"
	_render()


func _select_pouch_item(id: String) -> void:
	if view.get("phase") == "TOWN":
		focus_key = "pouch-item-" + id
	else:
		focus_key = "pouch-item-" + pouch_item if id.is_empty() else "pouch-list"
	pouch_item = id
	pouch_targets.clear()
	_render()


func _toggle_pouch_target(id: String) -> void:
	if pouch_targets.has(id):
		pouch_targets.erase(id)
	else:
		pouch_targets.append(id)
	focus_key = "pouch-target-" + id
	_render()


func _consumables_actions(town: bool) -> void:
	var bag: Dictionary = view.get("consumables", {})
	var slots := int(bag.get("slots", 0))
	var reserved := int(bag.get("reserved", 0))
	var items: Array = bag.get("items", [])
	if town:
		_town_consumables(bag, slots, reserved, items)
		return
	if not _explore_walk_mode:
		_label(actions, "随身道具", GOLD, 24)
	_label(actions, "携行占用 %d/4 · 准备占位 %d" % [slots, reserved], INK, 17)
	if slots >= 4:
		_label(actions, "携行袋已满。", MUTED, 16)
	for item: Dictionary in items:
		if item.id == pouch_item:
			_button("返回道具列表", "pouch-list", _select_pouch_item.bind(""))
			_consumable_detail(item, false, slots, actions)
			return
	if items.is_empty():
		_label(actions, ChapterCopy.text("UI.S03.EMPTY.BAG_SLOT"), MUTED, 16)
	for item: Dictionary in items:
		_button(item.name + " · " + _pouch_counts(item), "pouch-item-" + item.id, _select_pouch_item.bind(item.id))


func _pouch_counts(item: Dictionary) -> String:
	var counts: PackedStringArray = []
	if int(item.carried) > 0:
		counts.append("携带 %d" % int(item.carried))
	if int(item.stored) > 0:
		counts.append("库中 %d" % int(item.stored))
	if item.has("recipe") and counts.is_empty():
		counts.append("工坊配方")
	return " / ".join(counts)


func _town_consumables(bag: Dictionary, slots: int, reserved: int, items: Array) -> void:
	var columns := _town_columns()
	var catalog := columns[0]
	var detail := columns[1]
	_town_column_title(catalog, "随身道具", "携行占用 %d/4" % slots)
	_label(catalog, "准备占位 %d%s" % [reserved, " · 携行袋已满" if slots >= 4 else ""], MUTED, 15)
	if int(bag.get("workshop", 0)) == 0:
		_label(catalog, "一级工坊竣工后开放制作。", MUTED, 15)
	_town_rule(catalog)
	var list := _town_project_list(catalog)
	var selected: Dictionary = {}
	for item: Dictionary in items:
		if selected.is_empty() or item.id == pouch_item:
			selected = item
	if selected.is_empty():
		_label(list, ChapterCopy.text("UI.S03.EMPTY.BAG_SLOT"), MUTED, 16)
		_label(detail, "暂无可查看的道具。", MUTED, 16)
	else:
		if pouch_item != selected.id:
			pouch_item = selected.id
			pouch_targets.clear()
		for item: Dictionary in items:
			_town_project_row(list, item.name, _pouch_counts(item), "pouch-item-" + item.id,
				_select_pouch_item.bind(item.id), item.id == selected.id)
		_consumable_detail(selected, true, slots, detail)
	_material_commission_actions(catalog)


func _material_commission_actions(parent: VBoxContainer = null) -> void:
	var goal: Dictionary = view.get("material_goal", {})
	if goal.get("options", []).is_empty():
		return
	if parent != null:
		_town_rule(parent)
	_label(actions if parent == null else parent, "材料委托", GOLD, 18)
	for option in goal.options:
		var amount := _service_cost(option.materials)
		var active: bool = option.id == goal.current
		_input_action(("已登记 · " if active else "定向 · ") + amount, "supply", ["commission", option.id],
			"在符合条件的常规远征中锁定材料地点。\n地区 · %s\n到场领取 %s，安全归城后入库。" % [
				"、".join(option.regions), amount], not active, parent)
	if goal.current != null:
		_input_action("取消材料委托", "supply", ["commission", "off"], "", true, parent)


func _consumable_detail(item: Dictionary, town: bool, slots: int, panel: VBoxContainer) -> void:
	_label(panel, item.name, GOLD, 24 if town else 19)
	_label(panel, item.effect, INK, 16)
	_label(panel, "携带 %d · 库中 %d" % [int(item.carried), int(item.stored)] if town else "携带 %d" % int(item.carried), MUTED, 16)
	if town:
		_town_rule(panel)
	if town and item.has("recipe"):
		var cost := _service_cost(item.recipe.costs)
		if not item.recipe.short.is_empty():
			_label(panel, "仓库还缺 " + _service_cost(item.recipe.short), ALERT, 16)
		_input_action("制作 1 份 · " + cost, "craft", [item.id],
			"支付 %s，制作 1 份%s并放入携行袋。\n携行占用 %d/4 → %d/4，制作不推进行动日。" % [
				cost, item.name, slots, slots + 1], slots < 4 and item.recipe.short.is_empty(), panel)
	if town and int(item.stored) > 0:
		_input_action("取出 1 份", "take", [item.id], "", slots < 4, panel)
	if int(item.carried) == 0:
		return
	if town:
		_input_action("存入物品库 1 份", "stash", [item.id], "", true, panel)
	else:
		_input_action("丢弃 1 份", "discard", [item.id], "丢弃 1 份%s，腾出 1 个携行格。" % item.name, true, panel)
	if not item.use_blocker.is_empty():
		_label(panel, item.use_blocker, MUTED, 16)
		return
	_use_consumable(item, slots, panel)


func _use_consumable(item: Dictionary, slots: int, panel: VBoxContainer) -> void:
	var cap := int(item.target_cap)
	var effect: String = item.effect
	if not item.healing:
		effect += "\n使用后保留 1 个准备占位，至本趟结算。"
	if cap == 0:
		_input_action("使用 1 份", "use", [item.id], effect, true, panel)
		return
	_label(panel, "选择对象 · %d/%d" % [pouch_targets.size(), cap], MUTED, 16)
	var preview: PackedStringArray = []
	for target in item.targets:
		var selected := pouch_targets.has(target.id)
		var description: String = target.name
		if item.healing:
			description += " · 生命 %d/%d · 回复 %d" % [int(target.hp), int(target.max_hp), int(target.heals)]
			if int(target.overflow) > 0:
				description += " · 溢出 %d" % int(target.overflow)
		var button := _button(description, "pouch-target-" + target.id, _toggle_pouch_target.bind(target.id),
			selected or pouch_targets.size() < cap, panel)
		button.toggle_mode = true
		button.set_pressed_no_signal(selected)
		if selected:
			preview.append(description)
	var keys := ",".join(pouch_targets)
	if item.healing:
		effect = "携行占用 %d/4 → %d/4。" % [slots, slots - 1]
	_input_action("使用 1 份", "use", [item.id, keys], "使用 1 份%s。\n%s\n%s" % [
		item.name, "\n".join(preview), effect], not keys.is_empty() and keys.length() <= 256, panel)


func _service_surcharge(extra: Dictionary) -> String:
	return "\n已含第二项服务附加费 %s，并用 1 点准备额。" % _service_cost(extra) if not extra.is_empty() else ""


func _logistics_actions(logistics: Dictionary) -> void:
	_label(actions, "暮汀 · 后勤服务", GOLD, 24)
	_label(actions, "本行动已用 %d/2 项 · 库存 %s" % [int(logistics.used), _service_cost(logistics.funds)], MUTED, 16)
	if not logistics.training.is_empty():
		_training_actions(logistics.training, logistics.order_id, int(logistics.day_due))
	if not logistics.defense.is_empty():
		_defense_actions(logistics.defense, logistics.order_id)
	if not logistics.training.get("pending", []).is_empty():
		_rest_action()


func _training_actions(training: Dictionary, order_id: String, day_due: int) -> void:
	_label(actions, "营房补训", GOLD, 18)
	for member in training.settled:
		_label(actions, "%s · 已获得 %d 经验" % [member.name, int(member.xp)], INK, 16)
	if not training.pending.is_empty():
		for member in training.pending:
			_label(actions, "%s · 留城 · 第 %d 日结算 +%d 经验" % [member.name, day_due, int(member.xp)], INK, 16)
		return
	if training.options.is_empty():
		_label(actions, "可安排有出战记录的留城成员补训，等级受带教者与章卡限制。", MUTED, 16)
	for option in training.options:
		if not option.blocker.is_empty():
			_label(actions, "%s · %s" % [option.name, option.blocker], MUTED, 16)
			continue
		var cost := _service_cost(option.paid)
		_input_action("补训 %s · %s" % [option.name, cost], "service", ["training", option.id + ":1", order_id, "CONFIRM"],
			"支付 %s。%s 本次须留城，第 %d 日行动结算时获得 1 经验。" % [cost, option.name, day_due] + _service_surcharge(option.extra))


func _defense_actions(defense: Dictionary, order_id: String) -> void:
	_label(actions, "工坊整备", GOLD, 18)
	if defense.spec.mode == "medicine":
		_label(actions, "强化药箱已付款，等待下次出发。", INK, 16)
		return
	var amount := int(defense.spec.amount)
	var cap := int(defense.spec.target_cap)
	if defense.ready and not outfit_editing:
		var names: PackedStringArray = []
		for member in defense.targets:
			names.append(member.name if member.travels else member.name + "（留城）")
		_label(actions, "待出发 · 物防、魔防各 +%d\n%s" % [amount, "、".join(names)], INK, 16)
		_button("改选整备对象", "outfit-edit", _edit_outfit, not defense.options.is_empty())
		return
	var blocker: String = defense.get("blocker", "")
	if not blocker.is_empty():
		_label(actions, blocker, MUTED, 16)
		return
	if defense.options.is_empty():
		_label(actions, "整备需要至少一名健康的随行成员。", MUTED, 16)
		return
	_label(actions, "选 %d/%d 人 · 下趟每场出战时物防、魔防各 +%d" % [outfit_selection.size(), cap, amount], INK, 16)
	for member in defense.options:
		var selected := outfit_selection.has(member.id)
		var control := _button(member.name + (" · 上阵" if member.deployed else " · 预备"), "outfit-unit-" + member.id,
			_toggle_outfit_target.bind(member.id), selected or outfit_selection.size() < cap)
		control.toggle_mode = true
		control.set_pressed_no_signal(selected)
	var keys := ",".join(outfit_selection)
	if defense.ready:
		_input_action("保存整备对象", "outfit", ["targets", keys], "", not keys.is_empty())
		_button("取消改选", "outfit-edit-cancel", _cancel_outfit_edit)
	else:
		var cost := _service_cost(defense.paid)
		var targets: Array = defense.options.filter(func(member): return outfit_selection.has(member.id))
		var names := "、".join(targets.map(func(member): return member.name))
		_input_action("购买防御整备 · " + cost, "outfit", ["buy", "defense", keys, order_id, "CONFIRM"],
			"支付 %s。绑定下次出发。\n%s出战时，物防、魔防各 +%d。出发前可免费改选。" % [cost, names, amount]
			+ _service_surcharge(defense.extra), not keys.is_empty())


func _edit_outfit() -> void:
	outfit_editing = true
	var defense: Dictionary = view.town_services.defense
	var available: Array = defense.options.map(func(member): return member.id)
	outfit_selection.assign(defense.targets.map(func(member): return member.id).filter(func(id): return available.has(id)))
	focus_key = "outfit-edit-cancel"
	_render()


func _cancel_outfit_edit() -> void:
	outfit_editing = false
	outfit_selection.clear()
	focus_key = "outfit-edit"
	_render()


func _toggle_outfit_target(id: String) -> void:
	if outfit_selection.has(id):
		outfit_selection.erase(id)
	else:
		outfit_selection.append(id)
	focus_key = "outfit-unit-" + id
	_render()


func _set_ordinary_route_profile(profile: String) -> void:
	_ordinary_route_profile = profile
	focus_key = "ordinary-route-picker" if profile.is_empty() else "ordinary-route-profile-" + profile
	_render()
	_action_scroll.set_deferred("scroll_vertical", 0)


func _ordinary_route_title(route: Dictionary) -> String:
	return "%s · %s → %s" % [route.id, route.start, route.target]


func _ordinary_route_via(route: Dictionary) -> String:
	var path: Array = route.path
	return "" if path.size() < 3 else "计划经 " + " → ".join(path.slice(1, path.size() - 1))


func _style_route_tab(entry: Button) -> void:
	entry.theme_type_variation = &"TownTab"
	entry.size_flags_horizontal = SIZE_EXPAND_FILL
	entry.autowrap_mode = TextServer.AUTOWRAP_OFF
	entry.alignment = HORIZONTAL_ALIGNMENT_CENTER
	entry.add_theme_font_size_override("font_size", 19 if settings["大字"] else 16)
	entry.custom_minimum_size.y = 35.0 if settings["大字"] else 30.0


func _ordinary_route_actions(routes: Array) -> void:
	var profiles := {}
	for route in routes:
		profiles[route.profile] = route.cost
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	actions.add_child(row)
	_style_route_tab(_button("返回", "ordinary-route-picker", _set_ordinary_route_profile.bind(""), true, row))
	var names := {"SHORT": "短途", "MEDIUM": "中途", "LONG": "长途"}
	for profile: String in names:
		if not profiles.has(profile):
			continue
		var entry := _button("%s %d 份" % [names[profile], int(profiles[profile])],
			"ordinary-route-profile-" + profile, _set_ordinary_route_profile.bind(profile), true, row)
		_style_route_tab(entry)
		entry.toggle_mode = true
		entry.set_pressed_no_signal(profile == _ordinary_route_profile)
	for route in routes:
		if route.profile != _ordinary_route_profile:
			continue
		var title := ("当前  " if route.selected else "") + _ordinary_route_title(route)
		var via := _ordinary_route_via(route)
		if not via.is_empty():
			title += "\n" + via
		var entry := _input_action(title, "route", [route.id], "", not route.selected)
		entry.add_theme_font_size_override("font_size", 21 if settings["大字"] else 16)
	_label(actions, "费用从仓库补给扣除。实走分支以出发后锁定的远征清单为准。", MUTED, 16)

func _expedition_actions() -> void:
	var routes: Array = view.get("ordinary_routes", [])
	if not _ordinary_route_profile.is_empty() and routes.any(func(route): return route.profile == _ordinary_route_profile):
		_ordinary_route_actions(routes)
		return
	var ordinary: Dictionary = {}
	for route in routes:
		if route.selected:
			ordinary = route
			break
	var hunts: Array = view.get("hunts", [])
	var selected: Dictionary = {}
	for hunt in hunts:
		if hunt.selected:
			selected = hunt
			break
	var prep: Dictionary = view.preparation
	var letters: Dictionary = view.get("letter_thread", {})
	var extra := int(letters.get("departure_extra", 0))
	var cost := int(view.departure_cost) + extra
	var supply := int(view.supply)
	var copper := int(view.town_roster.copper)
	_label(actions, "远征与补给", GOLD, 24)
	var ordinary_title := "常规短途" if ordinary.is_empty() else _ordinary_route_title(ordinary)
	if selected.is_empty():
		_label(actions, "当前路线 · %s" % ordinary_title, INK, 17)
	if not routes.is_empty():
		var starting_profile: String = routes[0].profile if ordinary.is_empty() else ordinary.profile
		_button("选择普通路线", "ordinary-route-picker", _set_ordinary_route_profile.bind(starting_profile))
	if selected.is_empty():
		if view.get("complete", false) and not view.get("chapter", {}).get("archived", false):
			var locked := _input_action(AdoStory.UI["BTN.HUNT_MG01"], "challenge", ["MG01"], "", false)
			locked.tooltip_text = "请先在「旧档案」交存首章档案，再开启断誓堡垒讨伐。"
		for hunt in hunts:
			if not hunt.defeated:
				_input_action(MemoryCopy.ui(hunt.id, "BTN.HUNT_" + str(hunt.id)) if MemoryCopy.supported(hunt.id) else "选定%s讨伐" % hunt.name, "challenge", [hunt.id])
	else:
		_label(actions, "讨伐%s · %s" % [selected.name, " → ".join(selected.route)], INK, 18)
		if selected.id == "MG02":
			_label(actions, SevStory.UI["HUD.GOAL_UNLOCKED"], MUTED, 16)
		if selected.has("evidence") and not selected.evidence:
			var item := "铜哨" if selected.id == "MG01" else "红围巾"
			_label(actions, "可出征。带上旧档案的%s与证词，可在战中出示。" % item, MUTED, 16)
		_input_action("取消讨伐安排", "challenge", ["cancel"])
	var blocker := str(prep.deployment_error)
	if supply < cost:
		_label(actions, "出发需 %d 份补给，现有 %d 份。" % [cost, supply], ALERT, 16)
	if not blocker.is_empty():
		_label(actions, blocker + "。可回队伍与装备调整。", ALERT, 16)
	var departure: String
	if selected.get("id") == "MG01":
		departure = AdoStory.UI["DLG.HUNT_DEPART"] % cost
	elif selected.get("id") == "MG02":
		departure = SevStory.UI["DLG.HUNT_DEPART"].format({"supply": cost})
	elif not selected.is_empty():
		departure = "前往%s讨伐，消耗 %d 份仓库补给。" % [selected.name, cost]
	else:
		var route_summary := "按常规短途路线出发。" if ordinary.is_empty() else \
			"远征路线 · %s → %s" % [ordinary.start, ordinary.target]
		departure = "%s\n消耗 %d 份仓库补给。" % [route_summary, cost]
	if letters.has("departure_matches"):
		if letters.departure_matches:
			departure += "\n本趟登记回信委托，接应点在%s。" % letters.target
			if extra > 0:
				departure += " 含委托补给 %d 份，提前归城或败退不退回。" % extra
			_label(actions, "回信委托 · %s · 随出发扣 %d 补给" % [letters.target, extra], MUTED, 16)
		else:
			_label(actions, "本路线不到委托地区%s，本趟不会登记委托。" % letters.target, MUTED, 16)
	if selected.is_empty() and not ordinary.is_empty():
		var via := _ordinary_route_via(ordinary)
		if not via.is_empty():
			departure += "\n" + via + "，实走分支以锁定的清单为准。"
	var market: Dictionary = view.get("book_market", {})
	if market.has("departure_cap"):
		departure += "\n本趟普通技能书额度 · %d 本" % int(market.departure_cap)
	if not market.get("target", {}).is_empty():
		departure += "\n出发时锁定技能书定向「%s」 · %d/2" % [market.target.name, int(market.progress)]
		if int(market.progress) >= 2:
			departure += "\n本趟首次领取的普通书将替换为目标书。"
	var defense: Dictionary = view.get("town_services", {}).get("defense", {})
	if defense.get("ready", false) and defense.spec.mode == "defense":
		var targets: Array = defense.targets.filter(func(member): return member.travels)
		if not targets.is_empty():
			departure += "\n防御整备 · %s · 出战时物防、魔防各 +%d" % [
				"、".join(targets.map(func(member): return member.name)), int(defense.spec.amount)]
	var material: Dictionary = view.get("material_goal", {})
	if selected.is_empty():
		for option in material.get("options", []):
			if option.id == material.current:
				departure += "\n材料委托 · " + _service_cost(option.materials)
				break
	_input_action("出发 · 消耗 %d 补给" % cost, "depart", ["CONFIRM"],
		_day_consequence(departure), supply >= cost and blocker.is_empty())
	_label(actions, "库存 %d 铜 · %d 补给 · 携带救护 %d 份" % [copper, supply, int(view.medical)], INK, 17)
	_buy_supply()
	var packed := int(view.medical)
	if packed < int(prep.medical_cap):
		_input_action("打包 1 份额外救护", "pack_medical", [str(packed + 1)], "从仓库划转 1 份补给供途中救护。", supply > 0)
	if packed > 0:
		_input_action("放回 1 份额外救护", "pack_medical", [str(packed - 1)])
	_rest_action()
	_input_action("城镇维护一日", "maintain", ["CONFIRM"], _day_consequence("推进 1 个行动日，按现有资产结算维护补差。"))
	_plan_actions()


func _plan_actions() -> void:
	var owned: Array = view.get("owned_plans", [])
	if owned.is_empty():
		return
	var equipped: Array = view.get("equipped_plans", [])
	var large: bool = settings["大字"]
	var highlight := _is_contact_plan_guide_active()
	var host: Container = actions
	if highlight:
		var frame := PanelContainer.new()
		frame.name = "PlanSection"
		var style := _box("352616f2", "e5b363", 5, 9)
		style.border_width_left = 4
		frame.add_theme_stylebox_override("panel", style)
		actions.add_child(frame)
		var inner := VBoxContainer.new()
		inner.add_theme_constant_override("separation", 6)
		frame.add_child(inner)
		host = inner
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	host.add_child(head)
	var title_lbl := _label(head, "战前方案 · 已采用 %d/3" % equipped.size(), GOLD, 17)
	title_lbl.size_flags_horizontal = SIZE_EXPAND_FILL
	if highlight:
		var badge := _label(head, "◆ 推荐采用", Color("ffd682"), 14 if large else 12)
		badge.autowrap_mode = TextServer.AUTOWRAP_OFF
		badge.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	for plan in owned:
		var enabled := equipped.has(plan.id)
		var next := equipped.duplicate()
		if enabled:
			next.erase(plan.id)
		else:
			next.append(plan.id)
		if next.is_empty():
			next.append("clear")
		var btn := _input_action("", "plan", next, "", next.size() <= 3, host)
		_decorate_plan_card(btn, plan, enabled, large)
	if equipped.size() > 1:
		_input_action("撤下战前方案", "plan", ["clear"], "", true, host)


func _decorate_plan_card(btn: Button, plan: Dictionary, enabled: bool, large: bool) -> void:
	var plan_name := str(plan.get("name", ""))
	var rule := str(plan.get("rule", "")).strip_edges()
	btn.text = ""
	btn.tooltip_text = plan_name if rule.is_empty() else "%s\n%s" % [plan_name, rule]
	btn.size_flags_horizontal = SIZE_EXPAND_FILL
	var normal := _plan_card_style(Color("3a2d20") if enabled else Color("1f1813"),
		Color("c79e5c") if enabled else Color("544639"), 3 if enabled else 1)
	var hover := _plan_card_style(Color("473626") if enabled else Color("2d231a"),
		Color("e3bd7a") if enabled else Color("a8895e"), 3 if enabled else 1)
	var pressed := _plan_card_style(Color("523e2a") if enabled else Color("36291e"),
		Color("f0ce8c"), 3 if enabled else 1)
	var disabled := _plan_card_style(Color("191410cc"), Color("3e342b"), 1)
	var focus_box := StyleBoxFlat.new()
	focus_box.draw_center = false
	focus_box.border_color = Color("d9b376")
	focus_box.set_border_width_all(2)
	focus_box.set_corner_radius_all(4)
	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", pressed)
	btn.add_theme_stylebox_override("hover_pressed", pressed)
	btn.add_theme_stylebox_override("focus", focus_box)
	btn.add_theme_stylebox_override("disabled", disabled)
	var stack := VBoxContainer.new()
	stack.mouse_filter = MOUSE_FILTER_IGNORE
	stack.add_theme_constant_override("separation", 4)
	btn.add_child(stack)
	stack.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	stack.offset_left = 12.0
	stack.offset_right = -10.0
	stack.offset_top = 7.0
	stack.offset_bottom = -7.0
	var row := HBoxContainer.new()
	row.mouse_filter = MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 8)
	stack.add_child(row)
	var name_lbl := Label.new()
	name_lbl.mouse_filter = MOUSE_FILTER_IGNORE
	name_lbl.size_flags_horizontal = SIZE_EXPAND_FILL
	name_lbl.text = plan_name
	name_lbl.add_theme_font_override("font", _field_title_font if _field_title_font != null else ui_font)
	name_lbl.add_theme_font_size_override("font_size", 19 if large else 16)
	name_lbl.add_theme_color_override("font_color", Color("f4e6ce") if enabled else Color("ddd0bc"))
	row.add_child(name_lbl)
	var pill := PanelContainer.new()
	pill.mouse_filter = MOUSE_FILTER_IGNORE
	pill.size_flags_vertical = SIZE_SHRINK_CENTER
	var pill_box := StyleBoxFlat.new()
	pill_box.bg_color = Color("c79e5c") if enabled else Color("2e261f")
	pill_box.border_color = Color("e5c384") if enabled else Color("584a3d")
	pill_box.set_border_width_all(1)
	pill_box.set_corner_radius_all(4)
	pill_box.content_margin_left = 7.0
	pill_box.content_margin_right = 7.0
	pill_box.content_margin_top = 1.0
	pill_box.content_margin_bottom = 1.0
	pill.add_theme_stylebox_override("panel", pill_box)
	row.add_child(pill)
	var state_lbl := Label.new()
	state_lbl.mouse_filter = MOUSE_FILTER_IGNORE
	state_lbl.text = "已采用" if enabled else "点击采用"
	state_lbl.add_theme_font_override("font", ui_font)
	state_lbl.add_theme_font_size_override("font_size", 14 if large else 12)
	state_lbl.add_theme_color_override("font_color", Color("1d150e") if enabled else Color("a89b8b"))
	pill.add_child(state_lbl)
	var rule_lbl := Label.new()
	rule_lbl.mouse_filter = MOUSE_FILTER_IGNORE
	rule_lbl.text = rule
	rule_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rule_lbl.add_theme_font_override("font", ui_font)
	rule_lbl.add_theme_font_size_override("font_size", 15 if large else 13)
	rule_lbl.add_theme_color_override("font_color", Color("d8c8ae") if enabled else Color("a89b89"))
	rule_lbl.add_theme_constant_override("line_spacing", 2)
	stack.add_child(rule_lbl)
	var extra_lines := 1 if rule.length() > (18 if large else 24) else 0
	btn.custom_minimum_size.y = (86.0 if large else 68.0) + float(extra_lines) * (20.0 if large else 17.0)


static func _plan_card_style(fill: Color, border: Color, left_width: int) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = border
	box.set_border_width_all(1)
	box.border_width_left = left_width
	box.set_corner_radius_all(4)
	return box


func _ado_passage(parent: Container, pages: PackedStringArray) -> void:
	var story := AdoStory.new()
	parent.add_child(story)
	story.present(pages, settings["大字"])


func _ado_memory_actions(memory: Dictionary) -> void:
	var card := MemoryPauseCard.new()
	var id: String = memory.general_id
	card.name = &"SevMemoryPause" if id == "MG02" else &"AdoMemoryPause"
	actions.add_child(card)
	card.present(memory, view.get("actors", []), ADO_HUD_PORTRAIT if id == "MG01" else null)
	var first: bool = memory.choice == "evidence"
	var primary_text := MemoryCopy.ui(id, "BTN.W1_SHOW" if first else "BTN.W2_CONFIRM")
	var primary := _input_action(primary_text, "memory", [memory.choice, memory.id], "", memory.enabled, card.choices)
	if memory.enabled:
		primary.theme_type_variation = &"FieldPrimary"
	else:
		primary.focus_mode = Control.FOCUS_NONE
		primary.tooltip_text = "前段已跳过，当前不可确认；请先跳过，战后可在「旧档案」追忆补做。"
	var skip := _input_action(MemoryCopy.ui(id, "BTN.W1_SKIP" if first else "BTN.W2_SKIP"), "memory", ["skip", memory.id], "", true, card.choices)
	skip.tooltip_text = "跳过将按普通击败结算，战后可在「旧档案」经追忆补唤醒。"
	for button: Button in [primary, skip]:
		button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		button.custom_minimum_size.y = 46


func _memory_actions(memory: Dictionary, command: String) -> void:
	var recall := command == "remember"
	_label(actions, "%s · %s" % [memory.general, "追忆" if recall else "战斗暂停"], GOLD, 24)
	_label(actions, "第 %d / 2 段" % int(memory.number), MUTED, 16)
	var id: String = memory.general_id
	if memory.enabled and recall and MemoryCopy.supported(id):
		var first: bool = memory.choice == "evidence"
		var pages: Array = MemoryCopy.pages(id + ".RECALL_INTRO").duplicate() if first else []
		pages.append(MemoryCopy.pages(id + (".W1_70" if first else ".W2_35"))[0])
		_ado_passage(actions, pages)
		_input_action(MemoryCopy.ui(id, "BTN.W1_SHOW" if first else "BTN.W2_CONFIRM"), command, [memory.choice, memory.id])
	elif memory.enabled:
		var lead: Dictionary = memory.lead
		var choice := "出示%s与证词" % memory.item
		if memory.choice == "evidence":
			_label(actions, "%s  %s" % [lead.speaker, lead.text], INK, 19)
		else:
			choice = "%s  %s" % [lead.speaker, lead.text]
		_input_action(choice, command, [memory.choice, memory.id])
	else:
		_label(actions, "请先暂离追忆，再进入并补做第 1 段。" if recall else "第 1 段尚未提交。胜利后可在暮汀补做。", MUTED, 16)
	_input_action("跳过这段记忆", command, ["skip", memory.id])
	if recall:
		_input_action("暂离追忆", "remember", ["close"])


func _settlement_actions() -> void:
	var scouting: Dictionary = view.get("scouting", {})
	var scouting_delivered: bool = scouting.get("delivered_here", false)
	var settlement: Dictionary = view.get("settlement", {})
	var tutorial_result := str(settlement.get("result", "")) if not scouting.is_empty() else ""
	var recovery: Dictionary = view.get("original_investigation", {})
	var expedition_id: String = view.get("memory_expedition", "")
	var heading := "侦路调查已交付" if scouting_delivered else "远征结算"
	if tutorial_result == "SAFE_RETURN":
		heading = ChapterCopy.text("UI.S06.TTL.RETURN_SAFE", [int(view.day)])
	elif tutorial_result == "DEFEAT":
		heading = ChapterCopy.text("UI.S06.TTL.RETURN_DEFEAT")
	if not recovery.is_empty():
		heading = recovery.site_name + " · 调查结算"
	_label(actions, heading, GOLD, 24)
	if not recovery.is_empty():
		var item: String = TownQuestScripts.QUESTS[recovery.target].item
		var empty := "药箱夹层已空" if recovery.target == "MG03" else "原柜已空"
		var outcome := "胜利归城。%s已登记，%s。" % [item, empty] if recovery.recovered else "未能取回%s。原物仍在%s，回暮汀可重试，无需再付定位费。" % [item.trim_prefix("裂口"), recovery.site_name]
		_label(actions, "第 %d 日结算 · 本次消耗 %d 份补给\n%s" % [int(recovery.settles_on), int(recovery.supply_paid), outcome], INK, 17)
	if not expedition_id.is_empty():
		var expedition := _hunt_by_id(expedition_id)
		var stage := MemoryCopy.stage(expedition_id)
		if expedition.get("report_this_return", false):
			_ado_passage(actions, MemoryCopy.pages(stage + (".RETURN_WIN_AWAKEN" if expedition.awakened else ".RETURN_WIN_UNAWAKEN")))
		else:
			_label(actions, MemoryCopy.ui(expedition_id, "HUD.RETURN_FAIL"), GOLD, 17)
			_ado_passage(actions, MemoryCopy.pages(stage + ".RETURN_ABORT"))
	_summary()
	for case: Dictionary in view.get("protection_cases", {}).get("reports", []):
		_protection_report(case)
	var hunt := _pending_hunt_report(view, true)
	if view.get("phase") == "RETURNED" and not hunt.is_empty():
		var prompt := "%s讨伐报告可在暮汀旧档案交存。" % hunt.name
		var tooltip := ""
		if hunt.id == "MG01":
			var copy: Dictionary = ADO_REPORT_COPY["UI.S201.HUD.RETURN_WIN"]
			var reminder := "。" if hunt.awakened else "；若旧忆未明，日后可补追忆。"
			prompt = copy.details % reminder
			tooltip = copy.short
		elif hunt.id == "MG02":
			prompt = SevStory.UI["HUD.RETURN_WIN"]
		_label(actions, prompt, INK, 17)
		var archive := _input_action("返回暮汀旧档案", "town", [])
		archive.tooltip_text = tooltip
	elif scouting_delivered:
		_label(actions, ChapterCopy.text("UI.S06.HUD.ST102_COMPLETE"), INK, 17)
		_input_action("返回暮汀旧档案", "town", [])
	elif view.get("phase") in ["RETURNED", "FAILED"]:
		_input_action("返回暮汀整备", "town", [])


func _rescue_office(can_act := true) -> void:
	var rescue: Dictionary = view.get("rescue", {})
	_label(actions, "搜救所", GOLD, 24)
	if can_act:
		_button("返回队伍整备", "rescue-roster", _town_tab.bind("roster"))
	var batches: Array = rescue.get("batches", [])
	for batch: Dictionary in _active_rescue_batches(batches):
		_rescue_batch(batch, int(rescue.cost), can_act)
	for batch: Dictionary in batches:
		if not batch.recovered.is_empty():
			_label(actions, "%s · 已救回" % batch.id, INK, 16)
			for member in batch.recovered:
				_label(actions, _name(member), MUTED, 16)
		if not batch.lost.is_empty():
			_label(actions, "%s · 第 %d 日到期，人员已永久损失" % [batch.id, int(batch.deadline)], ALERT, 16)
			for member in batch.lost:
				_label(actions, _name(member), MUTED, 16)
	if can_act:
		_label(actions, "仓库补给 %d" % int(view.supply), MUTED, 16)
		_buy_supply()
		_rest_action()


func _active_rescue_batches(batches: Array) -> Array:
	var active := batches.filter(func(batch: Dictionary) -> bool: return not batch.members.is_empty())
	active.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return int(a.deadline) < int(b.deadline) if a.deadline != b.deadline else a.id < b.id)
	return active


func _rescue_batch(batch: Dictionary, cost: int, can_act: bool) -> void:
	var deadline := int(batch.deadline)
	_label(actions, "%s · %s" % [batch.id, "转运点已确认" if batch.known else "失联 · 去向待查"], GOLD, 18)
	_label(actions, "第 %d 日登记 · 最迟第 %d 日救回" % [int(batch.day), deadline], INK, 16)
	if not str(batch.origin_region).is_empty():
		_label(actions, "最后出现于 %s · %s" % [batch.origin_region, batch.origin_site_name], MUTED, 16)
	if can_act:
		_rescue_departure(batch, cost)
	var names := PackedStringArray()
	for member in batch.members:
		var gear_names: Array = member.get("equipment_names", [])
		var gear := "（原装备 %s）" % "、".join(gear_names) if not gear_names.is_empty() else ""
		names.append(_name(member) + gear)
	_label(actions, ("待救回  " if batch.known else "失联  ") + "、".join(names), MUTED, 16)


func _rescue_departure(batch: Dictionary, cost: int) -> void:
	var supply_ok := int(view.supply) >= cost
	var blocker: String = view.rescue.deployment_error
	if not blocker.is_empty():
		var hint := _rescue_team_hint(blocker)
		_label(actions, blocker + "。请先调整救援小队。" if hint.is_empty() else hint, ALERT, 16)
	if not supply_ok:
		_label(actions, "需要 %d 份仓库补给。" % cost, ALERT, 16)
	var ready := supply_ok and blocker.is_empty()
	var tomorrow := int(view.day) + 1
	var deadline := int(batch.deadline)
	if batch.known:
		var detail := "%s 救援需一战，计划第 %d 日归城。" % [batch.id, tomorrow]
		_input_action("出发救援 · %d 补给" % cost, "rescue", [batch.id, "CONFIRM"],
			_with_expiry_warning(detail, batch.other_due), ready and tomorrow <= deadline)
	else:
		_label(actions, "已核对行进痕迹" if "tracks" in batch.steps else "待核对行进痕迹", MUTED, 16)
		if not batch.can_finish_in_time:
			_label(actions, "调查后最早第 %d 日可救回，已赶不上原期限。" % (tomorrow + 1), ALERT, 16)
		var detail := "%s 调查无战斗，计划第 %d 日归城。随后最早第 %d 日可救回。" % [batch.id, tomorrow, tomorrow + 1]
		if not batch.can_finish_in_time:
			detail += "\n最早救回日已超过第 %d 日期限。" % deadline
		_input_action("出发调查 · %d 补给" % cost, "rescue", ["investigate", "start", batch.id, "CONFIRM"], _day_consequence(detail), ready)


func _rescue_team_hint(blocker: String) -> String:
	var party: Array = view.get("party", [])
	if blocker.begins_with("出征Cost不合法") and party.is_empty():
		var treasury: Dictionary = view.town_roster
		var training: Array = view.get("town_services", {}).get("training", {}).get("pending", [])
		var reasons := {}
		for member: Dictionary in treasury.home:
			var reason := _home_join_blocker(member, training)
			if reason.is_empty():
				return "尚未安排随队队员。请在留城名册选择可用队员，设为「随队」。"
			reasons[reason] = true
		var hint := "名册暂无可出征队员。" if treasury.home.is_empty() else (
			"留城队员暂不能随队（%s）。" % "、".join(reasons.keys()))
		if int(treasury.copper) >= int(treasury.spear_price):
			return hint + "请先招募队员，再设为「随队」。"
		return hint + "招募需 %d 铜，现有 %d 铜。" % [int(treasury.spear_price), int(treasury.copper)]
	if blocker == "部署Cost不合法" and not party.any(func(member: Dictionary) -> bool: return member.deployed):
		if party.any(func(member: Dictionary) -> bool:
				return member.deployable and int(member.cost) <= int(view.budget.battle)):
			return "随队队员尚未部署。请选择队员，再点「加入部署」。"
		return "随队队员当前无法上阵。请在队伍页查看队员状态。"
	return ""


func _home_join_blocker(member: Dictionary, training: Array) -> String:
	if training.any(func(row: Dictionary) -> bool: return row.id == member.instance_id):
		return "等待补训结算"
	if int(member.injury_days) > 0:
		return "伤势未恢复"
	if int(member.hp) <= 0:
		return "人员失能"
	if int(view.resources.expedition_used) + int(member.cost) > int(view.budget.expedition):
		return "出征 Cost 剩余 %d，需要 %d。" % [
			maxi(0, int(view.budget.expedition) - int(view.resources.expedition_used)), int(member.cost)]
	return ""


func _search_actions() -> void:
	var active: Dictionary = view.rescue.active
	for batch in view.rescue.batches:
		if batch.id != active.id:
			continue
		_label(actions, "失联调查 · " + batch.id, GOLD, 24)
		var px := 21 if settings["大字"] else 16
		_label(actions, "计划第 %d 日归城 · 最迟第 %d 日救回" % [int(active.returns_on), int(batch.deadline)], INK, px)
		var names: Array = batch.members.map(func(member: Dictionary) -> String: return _name(member))
		_label(actions, "待救回  " + "、".join(names), INK, px)
		_label(actions, "最后出现于 %s · %s" % [batch.origin_region, batch.origin_site_name], MUTED, px)
		if "tracks" not in batch.steps:
			_input_action("核对行进痕迹", "rescue", ["investigate", "inspect", "tracks"])
		elif "marker" not in batch.steps:
			_label(actions, "行进痕迹已记录", MUTED, 16)
			_input_action("沿交接标记查找转运点", "rescue", ["investigate", "inspect", "marker"])
		else:
			_label(actions, "两项线索已齐，回城交存后确认转运点。", INK, 16)
		var detail := "结束本次调查，结算至第 %d 日。已核对的线索会保留。" % int(active.returns_on)
		_input_action("返回暮汀交存调查", "rescue", ["investigate", "return", "CONFIRM"], _with_expiry_warning(detail, active.due))
		break


func _toggle_overlook() -> void:
	_overlook_open = not _overlook_open
	focus_key = "tutorial observe" if _overlook_open and not view.get("observation") is Dictionary else (
		"overlook-back" if _overlook_open else "overlook-inspect")
	_render()


func _explore_actions() -> void:
	if _overlook_open:
		_label(actions, "望向根口", GOLD, 24)
		_label(actions, "根口已清理" if board._root_cleared() else "旧路上有两团枝影", INK, 17)
		_overlook_observation_actions()
		_button("返回路线图", "overlook-back", _toggle_overlook)
		return
	var site := str(view.get("site", ""))
	var route: Dictionary = view.get("route", {})
	if not _explore_walk_mode:
		_label(actions, _site_name(site, "道路与现场"), GOLD, 24)
	if field_items_open:
		_button("返回路线", "field-items", _toggle_field_items)
		_consumables_actions(false)
		return
	var bag: Dictionary = view.get("consumables", {})
	if not _explore_walk_mode and not bag.is_empty():
		_button("随身道具 · %d/4" % int(bag.slots), "field-items", _toggle_field_items)
	var scouting: Dictionary = view.get("scouting", {})
	var return_to_overlook: bool = site == "X" and int(scouting.get("battles", 0)) == 2 \
		and not scouting.observed and "G" in route.get("neighbors", [])
	if not scouting.is_empty() and (not _explore_walk_mode or return_to_overlook):
		var guide := ChapterCopy.text("UI.S04.HUD.TUT01_GUIDE")
		if scouting.ready:
			guide = "两战已胜，远眺已记录。可前往归路。"
		elif return_to_overlook:
			guide = "漏做远眺记录，可经根口返回补记。"
		_label(actions, guide, MUTED, 16)
	if "G" in route.get("cleared", []):
		var hunt := _hunt_pending_return(view.region)
		if not hunt.is_empty():
			var battle_name := "主堡" if hunt.id == "MG01" else str(hunt.name)
			_label(actions, "%s战已结束。可经%s归城，也可沿原路返回入口。安全归城后可交存报告。" % [
				battle_name, route.site_names.get("X", "本区出口")], INK, 16)
	if view.get("tutorial_area", false):
		var choices: Dictionary = view.get("choice_notes", {})
		var choice_key := {"A": "plan", "B_SUPPORT": "support", "B_MATERIAL": "materials", "G": "cache"}.get(site, "") as String
		if choices.has(choice_key):
			_label(actions, choices[choice_key], MUTED, 16)
		else:
			_site_actions(site)
	var letters: Dictionary = view.get("letter_thread", {})
	_letter_field_actions(letters)
	for case: Dictionary in view.get("protection_cases", {}).get("field", []):
		_protection_field_actions(case)
	if not _explore_walk_mode or not view.get("field_book_rewards", {}).get("offer", {}).is_empty():
		_field_book_spoils()
	_field_handbook_event()
	for task in view.get("book_research", []):
		if int(task.pending) > 0:
			_label(actions, "%s · %d 场待归城入账" % [task.name, int(task.pending)], MUTED, 16)
	var material: Dictionary = view.get("material_goal", {})
	if not material.is_empty():
		var where: String = material.region if material.region_id != view.region else _site_name(material.site, material.region)
		var status: String = "已领取，待归城入库" if material.picked else ("本站已选择其他结果" if material.closed else "待领取")
		_label(actions, "材料委托 · %s · %s · %s" % [_service_cost(material.materials), where, status], MUTED, 16)
	if not _explore_walk_mode:
		_plan_actions()
		_field_equipment()
		_field_skill_books()
	if _explore_walk_mode and site == "C" and view.get("tutorial_area", false):
		_label(actions, "这里可以暂歇。远眺点还在前面。", MUTED, 16)
	if route.get("station", false):
		_input_action("使用本区救护箱", "station", [], "消耗本站一次救护，恢复受伤的站立队员。")
	if route.get("camp", false):
		_input_action("使用边界营地", "camp", [], "使用本处一次营地恢复站立队员并减轻侵蚀。")
	if route.get("medical", false):
		_input_action("使用额外救护 · 剩余 %d 份" % int(view.medical), "medical", [], "消耗 1 份随队救护，恢复受伤的站立队员。")
	for entry in route.get("next_regions", []):
		_input_action("跨区前往 " + entry.name, "next", [entry.id, "CONFIRM"], "离开本区，前往%s。" % entry.name)
	if route.get("safe_return", false):
		var return_label := ChapterCopy.text("UI.S04.BTN.EARLY_RETURN") if not scouting.is_empty() and site == "I" else "确认归城"
		_input_action(return_label, "return", ["CONFIRM"], _field_return_consequence(site))
	for place in route.get("neighbors", []):
		var caption := "经根口返回远眺点" if return_to_overlook and place == "G" else "前往 " + _site_name(place, place)
		_input_action(caption, "move", [place])
	if site == "<null>" or site.is_empty():
		for place in route.get("nearby", []):
			_input_action("交互 " + _site_name(place, place), "interact", [place])
		var map_data: Dictionary = model.get("map", {})
		for node in map_data.get("objects", []):
			if node.get("id") != "I":
				continue
			var pos: Array = node["position"]
			_input_action("沿已知道路返回入口", "walkto", [str(int(pos[0])), str(int(pos[1]))])


func _field_return_consequence(site: String) -> String:
	var scouting: Dictionary = view.get("scouting", {})
	var route: Dictionary = view.get("route", {})
	var missed_overlook: bool = site == "X" and int(scouting.get("battles", 0)) == 2 \
		and not scouting.get("observed", false) and "G" in route.get("neighbors", [])
	var consequence := _return_consequence(scouting, missed_overlook)
	var letters: Dictionary = view.get("letter_thread", {})
	if letters.get("current_status") == "SIGNED":
		consequence += "\n本趟签收的回信委托凭据将随队安全带回。"
	elif letters.get("current_status") == "ACTIVE":
		consequence += "\n回信委托尚未实际交接，本趟提前归城不会完成委托。"
	for case: Dictionary in view.get("protection_cases", {}).get("field", []):
		if case.has("transit") or case.get("loaded", false):
			consequence += "\n安全归城时由%s接收%s。" % [case.receiver, case.subject]
	var carried := _cargo_amounts(view.get("field_book_rewards", {}).get("carried", {}))
	if not carried.is_empty():
		consequence += "\n随队技能书将入库\n" + carried
	return _day_consequence(consequence)


func _toggle_letter() -> void:
	_letter_open = not _letter_open
	_letter_history_open = false
	focus_key = "letter-open"
	_render()


func _toggle_letter_history() -> void:
	_letter_history_open = not _letter_history_open
	focus_key = "letter-history"
	_render()


func _letter_history(letters: Dictionary) -> void:
	_button("收起回信记录" if _letter_history_open else "回看已收到的回信", "letter-history", _toggle_letter_history)
	if _letter_history_open:
		for row: Dictionary in letters.history:
			_label(actions, row.text, INK, 16)


func _letter_actions(letters: Dictionary) -> void:
	_label(actions, "暮汀 · 未署名的回信", GOLD, 24)
	_button("返回旧档案", "letter-open", _toggle_letter)
	_letter_history(letters)
	if _letter_history_open:
		return
	_label(actions, letters.text, INK, 17)
	var available: Array = letters.actions
	if "inquire" in available:
		_input_action("询问当班收信员", "thread", ["inquire", "CONFIRM"], "与当班收信员核对已收到的来信。")
	elif "assemble" in available:
		_letter_assemble(letters.letters)
	elif not letters.commission_targets.is_empty():
		_letter_commission(letters)
	elif letters.commission is Dictionary:
		var progress := "凭据已安全带回" if letters.errand_complete else "待交接并安全归城"
		_label(actions, "%s · %s · %s" % [letters.mode, letters.target, progress], MUTED, 16)
		if not letters.errand_complete and letters.previous_status in ["FAILED", "INCOMPLETE"]:
			_label(actions, "上趟没有安全带回凭据。可再走能到达接应地区的路线。", ALERT, 16)
	if "follow" in available:
		_input_action("跟进后续回信", "thread", ["follow", "CONFIRM"], "提交已安全带回的凭据，与现有回信一并核对。")
	if "answer" in available:
		_input_action("收取最后一封回信", "thread", ["answer", "CONFIRM"], "用研究交档与十处接收人的回执完成最后一封回信。")


func _select_letter_source(id: String) -> void:
	if id in _letter_sources:
		_letter_sources.erase(id)
	elif _letter_sources.size() < 3:
		_letter_sources.append(id)
	focus_key = "letter-source-" + id
	_render()


func _letter_assemble(letters: Array) -> void:
	_label(actions, "选中 %d/3 封 · 至少两种交接方式" % _letter_sources.size(), MUTED, 16)
	var kinds := {}
	for row: Dictionary in letters:
		var selected: bool = row.id in _letter_sources
		if selected:
			kinds[row.kind] = true
		_button("%s%s · %s" % ["已选 · " if selected else "", row.name, row.kind], "letter-source-" + row.id,
			_select_letter_source.bind(row.id), selected or _letter_sources.size() < 3)
	var ids := _letter_sources.duplicate()
	ids.sort()
	_input_action("核对三封回信", "thread", ["assemble", ",".join(ids), "CONFIRM"],
		"提交选定的三份真实回执。核对完成后，后续接应只能从这三处选择。", ids.size() == 3 and kinds.size() >= 2)


func _select_letter_target(id: String) -> void:
	_letter_target = "" if _letter_target == id else id
	focus_key = "letter-target-" + id
	_render()


func _letter_commission(letters: Dictionary) -> void:
	_label(actions, "从已对证的三处接应中选一处。登记后只办理一种方式。", MUTED, 16)
	for target: Dictionary in letters.commission_targets:
		var letter: Dictionary = {}
		for row: Dictionary in letters.letters:
			if row.id == target.event:
				letter = row
				break
		var picked: bool = _letter_target == target.event
		_button("%s%s · %s" % ["已选 · " if picked else "", letter.name, target.region_name],
			"letter-target-" + target.event, _select_letter_target.bind(target.event))
		if picked:
			for mode: Dictionary in letters.modes:
				var detail := "走可达%s的路线，在补给接应点交接。出发时加扣 %d 补给，早返、改走别支或败退不退。" % [target.region_name, int(mode.supply)]
				if mode.id == "TRACE":
					detail = "打赢%s本趟的门战，再到该区出口领取现场凭据。不额外扣补给。" % target.region_name
				_input_action("登记 · " + mode.name, "thread", ["commission", mode.id, target.event, "CONFIRM"],
					detail + " 凭据须同趟安全带回。登记后不能改选。")


func _letter_field_actions(letters: Dictionary) -> void:
	match letters.get("current_status", ""):
		"ACTIVE":
			var site := "出口" if letters.site == "X" else "补给接应点"
			_label(actions, "回信委托 · %s · %s" % [letters.target, site], GOLD, 18)
			var blocker: String = letters.get("delivery_blocker", "")
			if not blocker.is_empty():
				_label(actions, blocker, ALERT, 16)
			if letters.get("can_deliver", false):
				_input_action("完成委托交接", "thread", ["deliver", "CONFIRM"],
					"在当前接应点完成交接。实际凭据须同趟安全归城，才可跟进回信。")
		"SIGNED":
			_label(actions, "已签收回信委托凭据 · 同趟安全归城后完成", MUTED, 16)


func _toggle_protection_panel(key: String) -> void:
	_protection_panel = "" if _protection_panel == key else key
	focus_key = key
	_render()


func _toggle_protection_archive() -> void:
	_protection_archive_open = not _protection_archive_open
	focus_key = "protection-archive"
	_render()


func _protection_archive() -> void:
	var cases: Dictionary = view.get("protection_cases", {})
	_label(actions, "暮汀 · 庇护案件", GOLD, 24)
	_button("返回旧档案", "protection-archive", _toggle_protection_archive)
	for case: Dictionary in cases.get("followups", []):
		_label(actions, case.name + " · 待处理", INK, 17)
		_label(actions, case.custody, MUTED, 16)
		_protection_command("重访原案 · " + case.name, case.visit, _day_consequence(
			"回到原接洽处办理%s。此次不扣出发补给，归城结算 1 日，没有普通战斗奖励。" % case.subject))
	for case: Dictionary in cases.get("reports", []):
		_protection_report(case)


func _protection_report(case: Dictionary) -> void:
	var status := "已保全" if case.state == "PROTECTED" else "已交割"
	_label(actions, "%s · %s" % [case.name, status], GOLD, 18)
	_label(actions, case.custody, INK, 16)
	if not str(case.reward).is_empty():
		_label(actions, case.reward, MUTED, 16)
	var credit: Dictionary = case.get("credit", {})
	if not credit.is_empty():
		var redeemed := "已兑现" if credit.redeemed else "待城镇结算兑现"
		_label(actions, "%s · %s" % [redeemed, credit.reward], MUTED, 16)
		if not str(credit.waiting_reason).is_empty():
			_label(actions, credit.waiting_reason, ALERT, 16)


func _protection_command(title: String, request: Array, consequence: String, allowed := true) -> void:
	_input_action(title, request[0], request.slice(1), consequence, allowed)


func _protection_field_actions(case: Dictionary) -> void:
	if case.has("receipt"):
		_protection_report(case)
		return
	_label(actions, case.name, GOLD, 19)
	var blocker: String = case.get("blocker", "")
	if not blocker.is_empty():
		_label(actions, blocker, ALERT, 16)
	var description: String = case.get("description", "")
	if not description.is_empty() and not case.has("transit"):
		_label(actions, description, INK, 16)
	if case.get("loaded", false):
		_label(actions, case.custody, INK, 16)
		_label(actions, "占用 2 份本趟材料回收额度。可继续远征，安全归城并交货后才算保全。", MUTED, 16)
		return
	if case.has("protect"):
		if case.action == "load":
			_label(actions, "剩余材料回收额度 %d 份" % int(case.free), MUTED, 16)
			_protection_command("装载两桶封水", case.protect,
				"占用本趟 2 份材料回收额度。仍可继续探索，安全归城交给%s后才记收据。" % case.receiver,
				blocker.is_empty())
		else:
			_protection_command(case.action_label, case.protect,
				"确认「%s」。由现场接收人或见证者签发原案回执，队伍可继续远征。" % case.action_label,
				blocker.is_empty())
		return
	if case.has("return") or case.has("transit"):
		_protection_transfer_actions(case, blocker.is_empty())


func _protection_transfer_actions(case: Dictionary, clear: bool) -> void:
	var path: Array = case.get("path_names", [])
	var path_text := "交接路线  " + " → ".join(path) if not path.is_empty() else ""
	var leaders: Array = case.get("leaders", [])
	var deployed: Array = case.get("deployed", [])
	var can_dispatch := clear and (not leaders.is_empty() or not deployed.is_empty())
	var escort_key := str(case.id).to_lower() + "-escort"
	var trade_key := str(case.id).to_lower() + "-trade"
	if case.has("transit"):
		var transit: Dictionary = case.transit
		_label(actions, "%s在护送途中，%s尚未接收。出征 Cost %d 仍计入本趟。" %
			[transit.leader, case.receiver, int(transit.cost)], INK, 16)
		_protection_command("完成接收站交接", case.receive,
			"沿已清道路把%s交给%s，完成后余队可以继续远征。\n%s" %
			[case.subject, case.receiver, path_text], clear)
	elif case.action == "escort":
		if can_dispatch:
			_button("收起护送名单" if _protection_panel == escort_key else "选择护送队员",
				escort_key, _toggle_protection_panel.bind(escort_key))
		elif clear:
			_label(actions, "派出后余队需至少留一名可行动人类，可选择全队提前归城。", MUTED, 16)
	if case.has("return"):
		var detail := "结束本趟远征，将%s交给%s，第 %d 日结算。\n%s" % [
			case.subject, case.receiver, int(case.return_day), path_text]
		var label := "全队提前归城送医" if case.action == "return" else "全队提前归城交接"
		_protection_command(label, case["return"], _day_consequence(detail), clear)
	var trade: Dictionary = case.get("trade", {})
	if not trade.is_empty():
		_button("收起管事报价" if _protection_panel == trade_key else "查看管事报价",
			trade_key, _toggle_protection_panel.bind(trade_key))
	if _protection_panel == escort_key and can_dispatch:
		_protection_leader_actions(case, leaders, deployed, path_text)
	elif _protection_panel == trade_key and not trade.is_empty():
		_ev07_trade_actions(trade)


func _protection_leader_actions(case: Dictionary, leaders: Array, deployed: Array, path_text: String) -> void:
	for member: Dictionary in leaders:
		_protection_command("派出护送 · %s（出征 Cost %d）" % [_name(member), int(member.cost)], member.escort,
			"%s离队护送%s，出征 Cost %d 仍计入本趟。\n抵达%s后确认交接，远征结算时护送者回留城名册。\n%s" %
			[_name(member), case.subject, int(member.cost), case.receiver, path_text])
	if not deployed.is_empty():
		_label(actions, "也可从已部署队员中撤下一人，再指派护送。", MUTED, 16)
	for member: Dictionary in deployed:
		_input_action("转为预备 · " + _name(member), "deploy", [member.instance_id, "off"])


func _ev07_trade_actions(trade: Dictionary) -> void:
	_label(actions, trade.warning, ALERT, 16)
	for quote: Dictionary in trade.quotes:
		var caption := "选择 %s · %s" % [quote.name, quote.selection]
		var control := _input_action(caption, "event", ["EV07", "trade", quote.selection, "CONFIRM"],
			trade.warning + "\n本次所选装备\n" + quote.description)
		control.tooltip_text = quote.description


func _hunt_pending_return(region: String) -> Dictionary:
	for hunt: Dictionary in view.get("hunts", []):
		if hunt.report_pending_return and (region.is_empty() or hunt.region == region):
			return hunt
	return {}


func _return_consequence(scouting: Dictionary, return_to_overlook: bool) -> String:
	if scouting.is_empty():
		var hunt := _hunt_pending_return(view.region)
		if hunt.is_empty():
			hunt = _hunt_pending_return("")
		if not hunt.is_empty():
			return "安全归城后，可在暮汀旧档案交存%s讨伐报告。" % hunt.name
		return "结束本趟远征并按实际结果归城。"
	if scouting.ready:
		return ChapterCopy.text("UI.S04.DLG.EXIT_X_READY")
	if return_to_overlook:
		return ChapterCopy.text("UI.S04.DLG.EXIT_X_MISSING_D")
	var missing := _scouting_missing(scouting)
	if missing.is_empty():
		return "可以安全归城。当前存档无法交付侦路调查。"
	return "可以提前归城。本趟还缺%s。补给不退，下次须重做两战与观察。" % missing


func _scouting_missing(scouting: Dictionary) -> String:
	var names := {"INTRO-EN01": "林道战胜利", "TUT01-ROOT": "根口战胜利"}
	var missing: PackedStringArray = []
	for encounter in scouting.get("missing_battles", []):
		missing.append(names[encounter])
	if not scouting.get("observed", false):
		missing.append("远眺点观察记录")
	return "、".join(missing)


func _site_actions(site: String) -> void:
	match site:
		"A":
			for plan in view.get("plan_offers", []):
				_input_action("登记 · " + plan.name, "tutorial", ["plan", plan.id],
					"登记「%s」后可在战前方案中采用。\n%s" % [plan.name, plan.rule])
			if not view.get("plan_offers", []).is_empty():
				_input_action("放弃登记方案", "tutorial", ["plan", "PASS"], "结束本站的方案选择。")
		"B_SUPPORT":
			for member in view.get("party", []):
				if float(member.get("hp", 0)) > 0:
					_input_action("请求支援 · " + _name(member), "tutorial", ["support", member["instance_id"]], "为此队员确认本次支援。")
			_input_action("放弃支援", "tutorial", ["support", "PASS"], "结束本站的支援选择。")
		"B_MATERIAL":
			_input_action(ChapterCopy.text("UI.S04.BTN.NODE_INTERACT"), "tutorial", ["materials"],
				"确认领取材料匣中的物资。")
			_input_action("放弃材料", "tutorial", ["materials", "PASS"], "结束本站的材料选择。")
		"D":
			if board._overlook_art != null:
				_button("放大远眺图", "overlook-inspect", _toggle_overlook)
			_overlook_observation_actions()
		"G":
			if not view.get("gear_offers", []).is_empty():
				if view.get("gear_claims", 0) > 0:
					for item in view["gear_offers"]:
						var compatible: bool = item in view.get("gear_compatible", [])
						var detail := "队伍中有适配兵种" if compatible else "队伍中暂无适配兵种"
						var gear: String = view.get("gear_offer_names", {}).get(item, item)
						_input_action("领取装备 · " + gear + "  /  " + detail, "tutorial", ["cache", item],
							"消耗一次领取额度，装备收入行囊。%s。" % detail)
				else:
					_label(actions, "本趟装备领取额度已用完。", MUTED, 16)
				_input_action("放弃装备", "tutorial", ["cache", "PASS"], "结束本场战后的装备选择。")


func _overlook_observation_actions() -> void:
	if view.get("observation") is Dictionary:
		_label(actions, view["observation"]["observed"], INK, 16)
		var scouting: Dictionary = view.get("scouting", {})
		if not view.get("complete", false) and not scouting.is_empty():
			if scouting.ready:
				_label(actions, "两战和远眺记录已齐。安全归城后，请许苇在旧档案核对。", MUTED, 16)
			elif not scouting.missing_battles.is_empty():
				_label(actions, "本趟还缺%s。补齐后安全归城，再请许苇核对旧日志。" % _scouting_missing(scouting), MUTED, 16)
	else:
		_label(actions, ChapterCopy.text("UI.S04.TIP.OVERLOOK_VIEW_ONLY"), MUTED, 16)
		_input_action(ChapterCopy.text("UI.S04.BTN.OBSERVE_D"), "tutorial", ["observe"])


func _build_combat_actions() -> void:
	actions = _combat_actions
	command_buttons = _combat_buttons
	_battle_heading = _label(actions, "", GOLD, 24)
	_ado_combat_story = AdoStory.new()
	actions.add_child(_ado_combat_story)
	_ado_combat_story.hide()
	_battle_plans = _label(actions, "", MUTED, 16)
	_battle_rescue = _label(actions, "", INK, 16)
	var playback := _button("继续战斗", "combat-playback", _toggle_playback, true, _battle_controls)
	playback.tooltip_text = "空格 · 暂停或继续战斗"
	playback.custom_minimum_size.x = 154.0
	_input_action("下一拍", "step", [], "", true, _battle_controls)
	var pace := _button(_pace_label(), "combat-pace", _cycle_battle_pace, true, _battle_controls)
	pace.tooltip_text = "点击切换慢速、常速和快速"
	var spacer := Control.new()
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	spacer.size_flags_horizontal = SIZE_EXPAND_FILL
	_battle_controls.add_child(spacer)
	_button("战报", "battle-log", _toggle_battle_log, true, _battle_controls)
	_button("撤退", "flee CONFIRM", _request_retreat, true, _battle_controls)
	_button("设置", "settings", _show_settings, true, _battle_controls)
	for button: Button in command_buttons.values():
		button.autowrap_mode = TextServer.AUTOWRAP_OFF
		button.alignment = HORIZONTAL_ALIGNMENT_CENTER
		button.custom_minimum_size.y = 37.0
	_live_battle_log = CombatLog.new()
	actions.add_child(_live_battle_log)
	_battle_roster = VBoxContainer.new()
	_battle_roster.add_theme_constant_override("separation", 7)
	actions.add_child(_battle_roster)
	_enemy_heading = _label(_battle_roster, "敌阵", Color("e7a17b"), 19)
	_leaders = VBoxContainer.new()
	_battle_roster.add_child(_leaders)
	_foes = _add_unit_grid(_battle_roster)
	_ally_heading = _label(_battle_roster, "我方", Color("dcc39c"), 19)
	_allies = _add_unit_grid(_battle_roster)
	_battle_detail = _label(_battle_roster, "", GOLD, 15)
	for detail in [_battle_plans, _battle_rescue, _live_battle_log, _battle_detail]:
		detail.hide()
	actions = _general_actions
	command_buttons = _general_buttons


func _add_unit_grid(parent: Container) -> GridContainer:
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	parent.add_child(grid)
	return grid


func _request_retreat() -> void:
	var withdrawal := ChapterCopy.text("UI.S05.DLG.MID_RETREAT")
	var carried := _cargo_amounts(view.get("field_book_rewards", {}).get("carried", {}))
	if not carried.is_empty():
		withdrawal += "\n随队技能书\n" + carried
	confirmation = {"command": "flee", "args": ["CONFIRM"], "text": _day_consequence(withdrawal), "back": "flee CONFIRM"}
	focus_key = "cancel"
	_render()


func _prepare_contact_battle_rows() -> void:
	var roster: Array = []
	for member in view.get("party", []):
		if member.deployed and member.deployable:
			roster.append({"id": member.instance_id, "kind": member.unit_id, "side": "player"})
	roster.append_array(model.get("map", {}).get("enemy_preview", []))
	_sync_battle_rows(roster)


func _sync_battle_rows(roster: Array) -> void:
	var ids := roster.map(func(actor): return actor.id)
	if ids == _battle_rows.keys():
		return
	for id in _battle_rows:
		if id not in ids:
			_combat_buttons.erase("battle-unit-" + id)
			var tile: Button = _battle_rows[id]
			tile.get_parent().remove_child(tile)
			tile.queue_free()
	var rows := {}
	var positions := {_leaders: 0, _foes: 0, _allies: 0}
	for actor: Dictionary in roster:
		var id: String = actor.id
		var leader: bool = actor.get("kind") == "MG01" and actor.side == "enemy"
		var parent: Container = _leaders if leader else (_foes if actor.side == "enemy" else _allies)
		var tile: CombatTile = _battle_rows.get(id)
		if tile == null:
			tile = CombatTile.new()
			_new_button("", "battle-unit-" + id, _inspect_battle_actor.bind(id), true, tile)
			tile.setup(ADO_HUD_PORTRAIT if leader else null)
			parent.add_child(tile)
		if tile.get_index() != positions[parent]:
			parent.move_child(tile, positions[parent])
		positions[parent] += 1
		rows[id] = tile
	for group: Container in positions:
		group.visible = positions[group] > 0
	_battle_rows = rows


func _update_combat_actions(snapshot: Dictionary) -> void:
	var target: Dictionary = view.get("rescue", {}).get("target", {})
	var finale: Dictionary = view.get("finale", {})
	_battle_heading.text = "战报" if _battle_log_open else ("转运点救援" if not target.is_empty() else "")
	if not _battle_log_open and view.get("original_investigation", {}).get("state") == "battle":
		_battle_heading.text = "%s · %s调查" % [view.original_investigation.region_name, view.original_investigation.site_name]
	if not _battle_log_open and not finale.is_empty():
		_battle_heading.text = _finale_battle_title(finale.stage)
	var pages := PackedStringArray()
	if not _battle_log_open and view.get("region") in ["RG02", "RG03"] and int(snapshot.tick) == 0 \
			and not snapshot.actors.any(func(actor: Dictionary) -> bool:
				return actor.side == "player" and actor.hp > 0 and not str(actor.kind).begins_with("PET-")):
		pages.append(SevStory.FOREST_AMBIENCE if view.region == "RG03" else AdoStory.FORTRESS_AMBIENCE)
	var general := str(snapshot.encounter).trim_prefix("BATTLE-")
	if not _battle_log_open and MemoryCopy.supported(general):
		if int(snapshot.tick) == 0:
			pages.append_array(PackedStringArray(MemoryCopy.pages(general + ".TAUNT_START")))
		for note: Dictionary in snapshot.events:
			if note.type == "boss_memory_unavailable" and note.get("boss") == general:
				pages.append(MemoryCopy.ui(general, "TIP.WINDOW_LOCKED"))

	_ado_combat_story.present(pages, settings["大字"])
	command_buttons["flee CONFIRM"].visible = finale.is_empty()
	_battle_heading.visible = not _battle_heading.text.is_empty()
	var plans: Array = snapshot.get("plan_names", [])
	_battle_plans.visible = not plans.is_empty()
	if _battle_plans.visible:
		_battle_plans.text = "生效方案 · " + "、".join(plans)
	var finale_caption := str(finale.get("battle_caption", ""))
	_battle_rescue.visible = not target.is_empty() or not finale_caption.is_empty()
	if not finale_caption.is_empty():
		_battle_rescue.text = finale_caption
	elif not target.is_empty():
		_battle_rescue.text = "%s · %d 人 · 最迟第 %d 日" % [target.batch_id, target.member_ids.size(), int(target.deadline)]
		_battle_rescue.text += "\n待救回  " + "、".join(target.get("member_names", target.member_ids))
	if _battle_rescue.visible:
		var px := 21 if settings["大字"] else 16
		if _battle_rescue.get_theme_font_size("font_size") != px:
			_battle_rescue.add_theme_font_size_override("font_size", px)
	_live_battle_log.visible = _battle_log_open
	_battle_roster.visible = not _battle_log_open
	command_buttons["battle-log"].text = "关闭战报" if _battle_log_open else "战报"
	if _battle_log_open:
		for id in _battle_rows:
			command_buttons.erase("battle-unit-" + id)
		_live_battle_log.update_entries(_combat_log(snapshot), 20 if settings["大字"] else 16)
	else:
		var roster: Array = view.get("actors", [])
		_sync_battle_rows(roster)
		var total := 0
		var standing := 0
		for actor in roster:
			var tile: CombatTile = _battle_rows[actor.id]
			command_buttons["battle-unit-" + actor.id] = tile
			tile.update_actor(actor, _battle_health(actor), settings["大字"])
			if actor.side == "player":
				total += 1
				standing += int(int(actor.hp) > 0)
		_enemy_heading.visible = _leaders.visible or _foes.visible
		_ally_heading.visible = total > 0
		_ally_heading.text = "我方  %d / %d" % [standing, total]
		_update_battle_focus()
	for key in command_buttons:
		command_buttons[key].disabled = client.busy and key in ["step", "flee CONFIRM", "combat-pace"]
	command_buttons["combat-playback"].text = "Ⅱ  暂停" if _playback_running else "▶  继续战斗"
	command_buttons["step"].visible = not _playback_running
	command_buttons["combat-pace"].text = _pace_label()
	command_buttons["combat-playback"].tooltip_text = ChapterCopy.text("UI.S05.HUD.BATTLE_CTRL", [int(snapshot.tick)])


func _can_toggle_playback() -> bool:
	return client != null and not client.blocked and not _close_after_save and opened and not _playback_battle.is_empty() \
		and view.get("battle_memory", {}).is_empty() and not _battle_menu_open and not settings_open and not captions_open and confirmation.is_empty()


func _toggle_playback() -> void:
	if not _can_toggle_playback():
		return
	_playback_running = not _playback_running
	if _explore_guide_active_step == "battle-controls":
		_explore_guide_battle_done = true
		_present_battle_guide(true)
	focus_key = "combat-playback"
	command_buttons["combat-playback"].text = "暂停战斗 · 空格" if _playback_running else "继续战斗 · 空格"
	command_buttons["step"].visible = not _playback_running
	command_buttons["combat-playback"].grab_focus()
	_schedule_battle()


func _schedule_battle() -> void:
	if not _playback_running or not _can_toggle_playback() or client.busy \
		or not _window_allows_playback() or _explore_guide_active_step == "battle-controls":
		_battle_timer.stop()
	elif _battle_timer.is_stopped():
		var delay: Vector2 = BATTLE_DELAYS[_battle_pace]
		var seconds := delay.y if _new_warning else delay.x
		_battle_timer.start(MEMORY_REPLY_SECONDS if not _memory_reply.is_empty() else seconds)


func _sync_window_minimize() -> void:
	var minimized := _window_minimized()
	if minimized != _window_was_minimized:
		_window_was_minimized = minimized
		if minimized:
			_suspend_window_input()
		board.stage.set_window_hidden(minimized)
		_resume_visible_presentation()


func _suspend_window_input() -> void:
	_battle_timer.stop()
	_reset_explore_input()
	board.cancel_deployment_drag()
	_configure_soundscape(false)


func _audio_receipts_visible() -> bool:
	return not settings_open and not captions_open and confirmation.is_empty() and not client.blocked \
		and _window_allows_playback()


func _audio_scene() -> String:
	if _cutscene_active():
		return _cutscene.audio_scene
	if _main_menu:
		return "menu"
	if client.blocked:
		return ""
	if not opened or captions_open or _opening_intro_active:
		return "prologue"
	var phase: String = view.get("phase", "")
	if phase in ["TOWN", "RETURNED", "FAILED"]:
		return "town"
	if phase == "BATTLE" and view.get("battle_view", {}).get("encounter") == "BATTLE-MG01":
		return "ado"
	if phase in ["EXPLORE", "BATTLE", "MISSING_SEARCH", "FINAL_CHOICE", "FINAL_REGROUP"]:
		return "fortress" if view.get("region") == "RG02" and str(view.get("site")) != "RESCUE" else "wild"
	return ""


func _configure_soundscape(focused: bool) -> void:
	_soundscape.configure(volume, settings["音乐"], settings["音效"], settings["静音"], focused)


func _resume_visible_presentation() -> void:
	_configure_soundscape(_window_allows_playback())
	_soundscape.scene(_audio_scene())
	_flush_receipt_sounds()
	if not client.busy and _audio_receipts_visible():
		_soundscape.flush_combat(board.stage.battle_vfx_contacts)
		_soundscape.cutin(board.cutin.current())
	_schedule_battle()


func _window_minimized() -> bool:
	return DisplayServer.window_get_mode(get_window().get_window_id()) == DisplayServer.WINDOW_MODE_MINIMIZED


func _window_allows_playback() -> bool:
	return DisplayServer.get_name() == "headless" or (get_window().has_focus() and not _window_minimized())


func _pace_label() -> String:
	return "节奏 · " + BATTLE_PACES[_battle_pace]


func _cycle_battle_pace() -> void:
	if not _can_toggle_playback() or client.busy:
		return
	_battle_pace = posmod(_battle_pace + 1, BATTLE_PACES.size())
	focus_key = "combat-pace"
	_battle_timer.stop()
	_save_settings()


func _advance_automatically() -> void:
	if _playback_running and _can_toggle_playback() and not client.busy and _window_allows_playback():
		client.submit("step", [])


func _battle_health(actor: Dictionary) -> String:
	var phase := " · 阶段 %d" % int(actor.boss_phase) if actor.has("boss_phase") else ""
	var health := "倒地" if int(actor.hp) <= 0 else "生命 %d/%d" % [int(actor.hp), int(actor.max_hp)]
	var other_shield := int(actor.get("private_shield", 0)) - int(actor.get("boss_barrier", 0))
	var protection := " · 自身盾 %d" % other_shield if other_shield > 0 else ""
	if actor.has("shared_protection"):
		protection += " · 共享盾"
	if actor.has("pin_until"):
		protection += " · 第 %d 拍限移" % int(actor.pin_until)
	var concealment: Dictionary = actor.get("concealment", {})
	var veil := " · " + _concealment_text(concealment) if not concealment.is_empty() else ""
	return "%s   %s%s%s%s" % [_combatant_name(actor.id), health, phase, protection, veil]


static func _concealment_text(concealment: Dictionary) -> String:
	return "结雾至第 %d 拍 · %d 格外新选目标受限\n起攻时显形" % [int(concealment.expires), int(concealment.distance)]


func _combatant_name(id: String) -> String:
	var actor: Dictionary = _combatants.get(id, {})
	return ("%s %s" % [actor.get("badge", ""), actor.get("display_name", "单位")]).strip_edges() if not actor.is_empty() else "单位"


func _combat_move(id: String) -> String:
	var snapshot: Variant = view.get("battle_view")
	var fallback := "普攻" if id == "BASIC" else "招式"
	if snapshot is Dictionary:
		return snapshot.get("move_names", {}).get(id, ADO_MOVE_NAMES.get(id, fallback))
	return ADO_MOVE_NAMES.get(id, fallback)


func _inspect_battle_actor(id: String) -> void:
	if _playback_battle.is_empty() or settings_open or captions_open or not confirmation.is_empty():
		return
	if not view.get("battle_memory", {}).is_empty() or not _combatants.has(id):
		return
	_battle_inspected = id
	if _explore_guide_active_step == "battle-controls":
		_explore_guide_battle_done = true
		_present_battle_guide(true)
	focus_key = "battle-unit-" + id
	if _battle_log_open:
		_battle_log_open = false
		_render()
	else:
		_update_battle_focus()
		if command_buttons.has(focus_key):
			command_buttons[focus_key].grab_focus()


func _update_battle_focus() -> void:
	for id in _battle_rows:
		_battle_rows[id].set_pressed_no_signal(id == _battle_inspected)
	board.focus_battle_actor(_battle_inspected)
	var actor: Dictionary = _combatants.get(_battle_inspected, {})
	_battle_detail.visible = not actor.is_empty()
	if actor.is_empty():
		return
	_battle_detail.text = _combatant_name(actor.id)
	_battle_detail.tooltip_text = ""
	if actor.get("pos") is Array:
		var cell := Board.cell_index(actor.pos)
		_battle_detail.tooltip_text = "位置 %d,%d" % [cell.x, cell.y]
	var own_shield := int(actor.get("private_shield", 0))
	if own_shield > 0:
		_battle_detail.text += "\n自身护盾 %d" % own_shield
	if int(actor.get("town_defense_bonus", 0)) > 0:
		_battle_detail.text += "\n工坊整备 · 物防、魔防各 +%d" % int(actor.town_defense_bonus)
	for pool in actor.get("shared_protection", []):
		_battle_detail.text += "\n共享盾池 %d · %s · 至第 %d 拍" % [
			int(pool.amount), _combatant_name(pool.owner), int(pool.expires)]
	if actor.has("concealment"):
		_battle_detail.text += "\n" + _concealment_text(actor.concealment)
	if actor.has("pin_until"):
		_battle_detail.text += "\n钉脚弩 · 第 %d 拍仅限制移动" % int(actor.pin_until)
	var battle: Dictionary = view.battle_view
	var impact: Dictionary = battle.get("impacts", {}).get(actor.id, {})
	if not impact.is_empty():
		_battle_detail.text += "\n第 %d 拍 · %s" % [int(battle.tick), Board.impact_text(impact)]
	_battle_detail.visible = _battle_detail.text.contains("\n")


func _toggle_battle_log() -> void:
	_battle_log_open = not _battle_log_open
	_action_scroll.scroll_vertical = 0
	focus_key = "battle-log"
	_render()


func _finished_battle(snapshot: Dictionary, compact := false) -> void:
	var result: String = REASONS.get(snapshot.result, "已结束")
	var allies := 0
	var standing := 0
	for actor in snapshot.actors:
		if actor.side == "player":
			allies += 1
			if float(actor.hp) > 0:
				standing += 1
	var id: String = view.get("memory_expedition", "")
	if not id.is_empty() and snapshot.encounter == "BATTLE-" + id and snapshot.result == "VICTORY":
		var awake: bool = _hunt_by_id(id).get("awakened", false)
		if not awake:
			_label(actions, MemoryCopy.ui(id, "HUD.DEFEAT_NO_AWAKEN"), GOLD, 17)
		_ado_passage(actions, MemoryCopy.pages(id + (".POST_WIN_AWAKEN" if awake else ".POST_WIN_NORMAL")))
	var title := "最近一战 · %s · %d 拍" % [result, int(snapshot.tick)]
	var status := "我方站立 %d/%d" % [standing, allies]
	if compact:
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", _box("30241c", "776044", 4, 12))
		actions.add_child(card)
		var row := _explore_action_row(card)
		var text := VBoxContainer.new()
		text.size_flags_horizontal = SIZE_EXPAND_FILL
		text.add_theme_constant_override("separation", 2)
		row.add_child(text)
		_label(text, title, GOLD, 17)
		_label(text, status, MUTED, 15)
		var report := _button("收起战报" if _battle_log_open else "查看战报 ▸", "battle-log", _toggle_battle_log, true, row)
		_style_town_action(report, "TownQuick", 14, 34)
		report.size_flags_horizontal = SIZE_SHRINK_END
		report.size_flags_vertical = SIZE_SHRINK_CENTER
	else:
		_label(actions, title + "\n" + status, GOLD, 17)
		_button("收起战报" if _battle_log_open else "查看战报", "battle-log", _toggle_battle_log)
	if _battle_log_open:
		var log := CombatLog.new()
		log.divider = Color("8f704c")
		actions.add_child(log)
		log.update_entries(_combat_log(snapshot), 20 if settings["大字"] else 16)


func _combat_log(snapshot: Dictionary) -> Array[Dictionary]:
	var entries: Array[Dictionary] = []
	for event in snapshot.get("recent", []):
		var actor := _combatant_name(event.get("actor", ""))
		var move := _combat_move(event.get("move", ""))
		var detail := ""
		match event.type:
			"release":
				detail = actor + " 施展" + move
			"heal":
				detail = "%s 使 %s 回复 %d 生命" % [actor, _combatant_name(event.target), int(event.effective)]
			"cast_delayed":
				detail = "%s 将 %s 的施法延至第 %d 拍" % [actor, _combatant_name(event.target), int(event.release_tick)]
			"guard_redirect":
				detail = "%s 为 %s 代受攻击" % [actor, _combatant_name(event.ward)]
			"shared_shield":
				var recipients: PackedStringArray = []
				for id in event.members:
					recipients.append(_combatant_name(id))
				detail = "%s 为 %s 提供 %d 点共享护盾，持续至第 %d 拍" % [actor,
					"、".join(recipients), int(event.amount), int(event.expires)]
			"skill_miss":
				detail = actor + " 的" + move + "落空"
			"down":
				detail = actor + " 倒地"
			"boss_phase":
				if snapshot.encounter == "BATTLE-MG01":
					detail = "守誓将换阵：防线压迫升级（70%）" if int(event.phase) == 2 else "守誓将死守：全线强攻将至（35%）"
				elif snapshot.encounter == "BATTLE-MG02":
					detail = MemoryCopy.phase_notice("MG02", int(event.phase))
				else:
					detail = "%s 进入第 %d 阶段" % [actor, int(event.phase)]
			"boss_private_shield":
				detail = "%s 获得 %s 护盾" % [actor, str(event.amount).trim_suffix(".0")]
				if event.get("move") in ["MG01-B", "MG02-C"]:
					detail += "（持续 %d 拍）" % (int(event.expires) - int(event.tick) + 1)
			"private_shield":
				detail = "%s 架刀获得 %d 点自身护盾，持续至第 %d 拍" % [actor, int(event.amount), int(event.expires)]
			"conceal_ready":
				detail = "%s 为 %s 结雾，持续至第 %d 拍" % [actor, _combatant_name(event.target), int(event.expires)]
			"conceal_miss":
				detail = "%s 的结雾未能覆盖 %s" % [actor, _combatant_name(event.target)]
			"conceal_revealed":
				detail = actor + (" 开始攻击，结雾解除" if event.get("reason") == "attack" else " 显形")
			"concealment_expired":
				detail = actor + " 的结雾消散"
			"side_step":
				detail = "%s 完成侧步" % actor
			"side_step_skipped":
				detail = "%s 无可用落点，跳过侧步" % actor
			"move_blocked":
				detail = "%s 的侧步受阻" % actor
			"push":
				detail = "%s 将 %s 推至 %d,%d" % [
					actor, _combatant_name(event.target), int(event.position[0]), int(event.position[1])]
			"push_blocked":
				detail = "%s 的扫喙未能推移 %s" % [actor, _combatant_name(event.target)]
			"movement_block":
				detail = "%s 的钉脚弩限制 %s 第 %d 拍移动" % [
					actor, _combatant_name(event.target), int(event.until)]
			"boss_memory_unavailable":
				if MemoryCopy.supported(event.get("boss", "")):
					detail = MemoryCopy.ui(event.boss, "TIP.WINDOW_LOCKED")
			"boss_memory_choice":
				detail = "已记录%s的记忆选择" % _hunt_by_id(event.get("boss", "")).get("name", "首领")
			"hit":
				detail = "%s 命中 %s，伤害 %s，吸收 %s" % [actor, _combatant_name(event.get("target", "")),
					str(event.get("actual_hp_damage", 0)).trim_suffix(".0"), str(event.get("absorbed", 0)).trim_suffix(".0")]
		if not detail.is_empty():
			entries.append({"tick": int(event.tick), "detail": detail})
	return entries


func _name(member: Dictionary) -> String:
	return str(member.get("display_name", "队员"))


func _recovery_actions(member: Dictionary, parent: Container = null, show_progress := true) -> void:
	var panel := actions if parent == null else parent
	var prep: Dictionary = view.get("preparation", {})
	if prep.is_empty():
		return
	var copper := int(view.town_roster.copper)
	var id: String = member.instance_id
	var cost := int(member.get("heal_cost", 0))
	var injured := int(member.injury_days) > 0
	if cost > 0:
		var detail := "支付 %d 铜，恢复该队员的生命。" % cost
		if injured:
			detail += "旧伤仍需结算休整。"
		_input_action("恢复生命 · %d 铜" % cost, "heal", [id], detail, copper >= cost, parent)
	if injured:
		_label(panel, "旧伤剩余 %d 日" % int(member.injury_days), ALERT, 16)
		_input_action("安排伤护 · 1 补给", "care", [id], "下一行动日额外缩短 1 日旧伤。", int(view.supply) > 0 and prep.care_scheduled == null, parent)
	var xp := int(member.get("next_xp", 0))
	if show_progress and xp > 0:
		_label(panel, "经验 %d/%d" % [int(member.xp), xp], MUTED, 15)
		var price := int(prep.level_price)
		if int(member.xp) >= xp:
			_input_action("升级 · %d 铜" % price, "level_up", [id], "消耗 %d 经验及 %d 铜。" % [xp, price], copper >= price)


func _field_equipment() -> void:
	var gear: Dictionary = view.get("equipment", {})
	if gear.get("inventory", []).is_empty() and gear.get("worn", {}).is_empty():
		return
	_button("收起行囊装备" if field_gear_open else "查看行囊装备", "field-gear", _toggle_field_gear)
	if not field_gear_open:
		return
	var any_member := false
	for member in view.get("party", []):
		if not _can_manage_gear(member):
			continue
		any_member = true
		var id: String = member.instance_id
		_button("装备 · " + _name(member), "gear-member-" + id, _choose_member.bind(id), id != selected_id)
		if selected_id == id:
			_equipment_actions(member)
	if not any_member:
		_label(actions, "当前随队没有适配行囊装备的成员。", MUTED, 16)


func _field_book_spoils() -> void:
	var rewards: Dictionary = view.get("field_book_rewards", {})
	if rewards.has("cap"):
		_label(actions, "普通技能书 · 本趟已领 %d/%d" % [int(rewards.used), int(rewards.cap)], MUTED, 16)
	var target: Dictionary = rewards.get("target", {})
	if not target.is_empty():
		var detail := "定向「%s」 · %d/2" % [target.name, int(target.progress)]
		if target.carried:
			detail += " · 目标书已在行囊"
		elif target.guaranteed:
			detail += " · 首次领取替换为目标书"
		_label(actions, detail, MUTED, 16)
	var carried := _cargo_amounts(rewards.get("carried", {}))
	if not carried.is_empty():
		_label(actions, "行囊技能书 · 待归城入库\n" + carried, MUTED, 16)
	var offer: Dictionary = rewards.get("offer", {})
	if offer.is_empty():
		return
	var book: Dictionary = offer.book
	var source := "定向战利书" if target.get("guaranteed", false) and offer.can_claim else "战利书"
	_label(actions, "%s · 「%s」" % [source, book.name], GOLD, 17)
	if offer.can_claim:
		_label(actions, "离开此处会放弃这本书。", MUTED, 16)
		_input_action("领取到行囊", "book", ["claim"],
			"领取「%s」，使用 1 个本趟技能书额度。安全带回后入库。\n%s\n%s" % [book.name, book.timing, book.summary])
	else:
		_label(actions, "本趟技能书领取额度已用完。", MUTED, 16)
	_input_action("放弃此处战利书", "book", ["drop"], "放弃「%s」，结束这处的战利书领取。" % book.name)


func _field_handbook_event() -> void:
	var event: Dictionary = view.get("handbook_event", {})
	if event.is_empty():
		return
	_label(actions, event.name, GOLD, 18)
	if event.has("resolved"):
		_label(actions, "本站已处理 · " + event.resolved, INK, 16)
		return
	_label(actions, event.description, MUTED, 16)
	_label(actions, "本站只能选一项。可以暂离后回访。", MUTED, 16)
	if event.has("book"):
		var book: Dictionary = event.book
		var guaranteed: bool = view.get("field_book_rewards", {}).get("target", {}).get("guaranteed", false) and event.can_claim
		var name := ("领取定向手册 · " if guaranteed else "领取手册 · ") + str(book.name)
		_input_action(name, "choose", ["BOOK"],
			"将「%s」加入行囊，安全带回后入库。占 1 个技能书额度，结束本站其他选项。\n%s\n%s" % [
				book.name, book.timing, book.summary], event.can_claim)
	var shown_blockers: Array[String] = []
	var shown_costs: Array[String] = []
	for option in event.choices:
		var args: Array = option.get("args", [option.id])
		if option.has("confirmation"):
			var detail := str(option.confirmation)
			var blocker := str(option.blocker)
			if option.has("quote"):
				var quote: Dictionary = option.quote
				var cost := _regional_service_cost(quote.copper, quote.carried)
				if not cost.is_empty():
					detail += "\n费用 · " + cost
					if not cost in shown_costs:
						shown_costs.append(cost)
						_label(actions, "费用 · " + cost, MUTED, 16)
				var missing := _regional_service_cost(quote.copper_missing, quote.missing)
				if not missing.is_empty():
					blocker += ("\n" if not blocker.is_empty() else "") + "仍缺 · " + missing
			if not blocker.is_empty() and not blocker in shown_blockers:
				shown_blockers.append(blocker)
				_label(actions, blocker, ALERT, 16)
			_input_action(option.label, "choose", args, detail, option.allowed)
			continue
		var materials: bool = option.kind == "materials"
		var description := "将一件装备放入行囊。"
		if materials:
			var amount := ("当地材料 ×%d" % int(option.units)) if option.fixed.is_empty() else _cargo_amounts(option.fixed)
			description = "将%s加入行囊，安全带回后入库。" % amount
		if int(option.erosion) > 0:
			description += "随队人员侵蚀 +%d。" % int(option.erosion)
		if not option.allowed:
			_label(actions, "本趟%s额度不足。" % ("材料" if materials else "装备"), ALERT, 16)
		_input_action(option.label, "choose", args,
			description + "结束本站其他选项。", option.allowed)


func _regional_service_cost(copper: int, carried: Dictionary) -> String:
	var rows: PackedStringArray = []
	if copper > 0:
		rows.append("入库铜 ×%d" % copper)
	if not carried.is_empty():
		rows.append("随身 " + _cargo_amounts(carried))
	return " / ".join(rows)


func _toggle_field_gear() -> void:
	field_gear_open = not field_gear_open
	_render()


func _available_gear(member: Dictionary) -> Array:
	var kind: String = "H01" if member.unit_id == "CMD" else member.unit_id
	var inventory: Array = view.get("equipment", {}).get("inventory", [])
	return inventory.filter(func(item: Dictionary) -> bool: return kind in item.allowed)


func _can_manage_gear(member: Dictionary) -> bool:
	return not member.equipment.is_empty() or not _available_gear(member).is_empty()


func _gear_stat_change(worn: Dictionary, replacement: Dictionary, cost: String) -> String:
	var before: Dictionary = worn.get("stats", {}).get(cost, {})
	var after: Dictionary = replacement.get("stats", {}).get(cost, {})
	var changes: PackedStringArray = []
	for key in GEAR_STATS:
		var delta := int(after.get(key, 0)) - int(before.get(key, 0))
		if delta != 0:
			changes.append("%s %s%d" % [GEAR_STATS[key], "+" if delta > 0 else "", delta])
	return "、".join(changes)


func _equipment_actions(member: Dictionary, parent: VBoxContainer = null) -> void:
	var panel := actions if parent == null else parent
	var gear: Dictionary = view.get("equipment", {})
	if gear.is_empty():
		return
	var id: String = member.instance_id
	var cost := str(int(member.cost))
	var source: String = gear.location
	var worn_by_slot := {}
	for item in gear.worn.get(id, []):
		worn_by_slot[item.slot] = item
		var title: String = GEAR_SLOTS[item.slot] + " · " + item.name
		var stats := _gear_stat_change({}, item, cost)
		if not stats.is_empty():
			title += "\n" + stats
		if not item.effects.is_empty():
			title += " · " + "、".join(item.effects)
		_label(panel, title, MUTED, 16)
		var removal := _gear_stat_change(item, {}, cost)
		var detail := "将「%s」放回%s。" % [item.name, source]
		if not removal.is_empty():
			detail += "\n属性变化 · " + removal
		if not item.effects.is_empty():
			detail += "\n卸下词条 · " + "、".join(item.effects)
		_input_action("卸下" + GEAR_SLOTS[item.slot], "unequip", [id, item.slot], detail, true, parent)
	for item in _available_gear(member):
		var worn: Dictionary = worn_by_slot.get(item.slot, {})
		var detail := "为%s穿戴「%s」。\n槽位 · %s" % [_name(member), item.name, GEAR_SLOTS[item.slot]]
		if not worn.is_empty():
			detail += "\n放回%s · %s" % [source, worn.name]
		var change := _gear_stat_change(worn, item, cost)
		if not change.is_empty():
			detail += "\n属性变化 · " + change
		var removed: Array = worn.get("effects", []).filter(func(effect): return effect not in item.effects)
		if not removed.is_empty():
			detail += "\n卸下词条 · " + "、".join(removed)
		if not item.effects.is_empty():
			detail += "\n穿戴词条 · " + "、".join(item.effects)
		var label := "加工中 · " if item.locked else "穿戴 · " if worn.is_empty() else "更换 · "
		_input_action(label + str(item.name), "equip", [id, item.id], detail, not item.locked, parent)


func _skill_book_room() -> void:
	var books: Dictionary = view.get("skill_books", {})
	var market: Dictionary = view.get("book_market", {})
	var research: Array = view.get("book_research", [])
	var has_offers: bool = not market.get("offers", {}).is_empty()
	if town_book_mode == "market" and not has_offers or town_book_mode == "research" and research.is_empty():
		town_book_mode = "library"
	var columns := _town_columns()
	var catalog := columns[0]
	var detail := columns[1]
	var title: String = {"library": "暮汀 · 技能书库", "market": "暮汀 · 技能书采购", "research": "暮汀 · 研习委托"}[town_book_mode]
	var copper := int(view.get("town_roster", {}).get("copper", 0))
	_town_column_title(catalog, title, "库存 %d 铜" % copper)
	var segments := HBoxContainer.new()
	segments.add_theme_constant_override("separation", 8)
	catalog.add_child(segments)
	_town_pill(segments, "书库", "book-library", _set_town_book_mode.bind("library", "book-library"),
		town_book_mode == "library").tooltip_text = "返回书库"
	_town_pill(segments, "采购", "bookstore", _set_town_book_mode.bind("market", "bookstore"),
		town_book_mode == "market", has_offers).tooltip_text = "采购与出征定向"
	var ready := research.any(func(task: Dictionary) -> bool: return task.claimable)
	_town_pill(segments, "研习", "book-research", _set_town_book_mode.bind("research", "book-research"),
		town_book_mode == "research", not research.is_empty()).tooltip_text = "有研习奖励可领取" if ready else "研习委托"
	match town_book_mode:
		"market": _bookstore_actions(market, copper, catalog, detail)
		"research": _book_research_actions(research, catalog, detail)
		_: _town_book_library(books, catalog, detail)


func _set_town_book_mode(mode: String, key: String) -> void:
	town_book_mode = mode
	focus_key = key
	_render()


func _town_book_library(library: Dictionary, catalog: VBoxContainer, detail: VBoxContainer) -> void:
	var definitions: Dictionary = library.get("catalog", {})
	var stock: Dictionary = library.get("stock", {})
	var members: Dictionary = library.get("members", {})
	var owned := stock.keys()
	for reader: Dictionary in members.values():
		for id: String in reader.learned:
			if not owned.has(id):
				owned.append(id)
	_town_rule(catalog)
	if not owned.is_empty():
		if not owned.has(town_library_book):
			town_library_book = owned[0]
		var list := _town_project_list(catalog)
		for id: String in owned:
			var book: Dictionary = definitions[id]
			var count := int(stock.get(id, 0))
			_town_project_row(list, book.name, "库存 %d 本" % count if count > 0 else "已习得",
				"library-book-" + id, _select_library_book.bind(id), id == town_library_book)
		var book: Dictionary = definitions[town_library_book]
		_label(detail, book.name, GOLD, 24)
		_label(detail, book.timing, Color("dfbf8e"), 16)
		_label(detail, book.summary, INK, 16)
	else:
		_label(catalog, "书库暂无藏书。", MUTED, 16)
	if members.is_empty():
		_label(detail, "可由符合能力要求的佣兵或英雄学习。", MUTED, 16)
		return
	_town_rule(catalog)
	_label(catalog, "研读者", GOLD, 17)
	var readers := _town_project_list(catalog)
	for id: String in members:
		_town_project_row(readers, members[id].name, "", "book-member-" + id, _choose_member.bind(id), id == selected_id)
	if members.has(selected_id):
		_town_rule(detail)
		_label(detail, str(members[selected_id].name) + " · 技能与书槽", GOLD, 17)
		_skill_book_actions(selected_id, detail)
	else:
		_label(detail, "选择研读者查看学习条件、书槽和自动战斗设置。", MUTED, 16)


func _select_library_book(id: String) -> void:
	town_library_book = id
	focus_key = "library-book-" + id
	_render()


func _book_research_actions(tasks: Array, catalog: VBoxContainer, detail: VBoxContainer) -> void:
	var selected: Dictionary = {}
	for task: Dictionary in tasks:
		if selected.is_empty() or task.id == town_book_task:
			selected = task
	town_book_task = selected.id
	_town_rule(catalog)
	var list := _town_project_list(catalog)
	for task: Dictionary in tasks:
		var status := "已领奖" if not task.selected.is_empty() else ("可领奖" if task.claimable else
			("%d/3 场" % int(task.banked) if task.accepted else "待接取"))
		_town_project_row(list, task.name, status, "book-research-task-" + task.id,
			_select_book_task.bind(task.id), task.id == town_book_task)
	_label(detail, selected.name, GOLD, 24)
	_label(detail, "接取后开始记录合格胜利。每场最多计一次，安全归城才入账。", MUTED, 16)
	_town_rule(detail)
	if not selected.selected.is_empty():
		_label(detail, "已领奖 · " + str(selected.selected.name), INK, 16)
		return
	if selected.claimable:
		_label(detail, "已达成 · 自选奖励 1 本", INK, 16)
		for book in selected.candidates:
			_input_action("领取 · " + str(book.name), "book", ["choice", selected.id, book.id, "CONFIRM"],
				"将 1 本「%s」放入暮汀书库。每项研习可自选一次。\n%s\n%s" % [book.name, book.timing, book.summary],
				true, detail)
		return
	_label(detail, selected.description, INK, 16)
	if selected.accepted:
		_label(detail, "已入账 · %d/3 场" % int(selected.banked), GOLD, 16)
	else:
		var rewards: Array = selected.candidates.map(func(book: Dictionary): return book.name)
		_label(detail, "达成后从%s中选 1 本。" % "、".join(rewards), MUTED, 16)
		_input_action("接取 · " + str(selected.name), "book", ["task", "accept", selected.id], "", true, detail)


func _select_book_task(id: String) -> void:
	town_book_task = id
	focus_key = "book-research-task-" + id
	_render()


func _bookstore_actions(market: Dictionary, copper: int, catalog: VBoxContainer, detail: VBoxContainer) -> void:
	var stages := HBoxContainer.new()
	stages.add_theme_constant_override("separation", 8)
	catalog.add_child(stages)
	var offers: Array = market.offers.values()
	var available: Array[String] = []
	for stage: String in BOOK_STAGES:
		if offers.any(func(book: Dictionary) -> bool: return book.stage == stage):
			available.append(stage)
	if not available.has(bookstore_stage):
		bookstore_stage = available[0]
	for stage: String in available:
		_town_pill(stages, BOOK_STAGES[stage], "bookstore-stage-" + stage, _bookstore_filter.bind(stage),
			stage == bookstore_stage)
	var target: Dictionary = market.target
	var target_text := "出征定向 · 未指定" if target.is_empty() else "出征定向 · %s · %d/2" % [target.name, int(market.progress)]
	_label(catalog, target_text, MUTED, 15)
	_town_rule(catalog)
	var list := _town_project_list(catalog)
	var filtered := offers.filter(func(book: Dictionary) -> bool: return book.stage == bookstore_stage)
	var picked: Dictionary = market.offers.get(bookstore_book, {})
	if picked.is_empty() or picked.stage != bookstore_stage:
		picked = filtered[0]
	bookstore_book = picked.id
	for book: Dictionary in filtered:
		_town_project_row(list, book.name, "%d 铜 · %d 本" % [int(book.price), int(book.stock)],
			"bookstore-book-" + book.id, _bookstore_select.bind(book.id), book.id == bookstore_book)
	_bookstore_detail(picked, market, copper, detail)


func _bookstore_detail(book: Dictionary, market: Dictionary, copper: int, detail: VBoxContainer) -> void:
	_label(detail, book.name, GOLD, 24)
	_label(detail, "%d 铜 · 当前库存 %d 本" % [int(book.price), int(book.stock)], Color("dfbf8e"), 16)
	_label(detail, book.timing + "\n" + book.summary, INK, 16).add_theme_constant_override("line_spacing", 5)
	_town_rule(detail)
	if book.buyers.is_empty():
		_label(detail, "采购需要一名适配且尚未学过此书的佣兵或英雄。", MUTED, 16)
	elif copper < int(book.price):
		_label(detail, "采购还差 %d 铜。" % (int(book.price) - copper), ALERT, 16)
	for id: String in book.buyers:
		var buyer: String = market.buyers[id]
		_input_action("为%s采购 · %d 铜" % [buyer, int(book.price)], "book", ["buy", id, book.id],
			"支付 %d 铜，将 1 本「%s」放入暮汀书库。采购后可在书库另行学习。" % [int(book.price), book.name],
			copper >= int(book.price), detail)
	var target: Dictionary = market.target
	if book.stage != "X" and book.id != target.get("id"):
		var description := "将「%s」设为技能书掉落目标。出发时锁定，安全带回其他普通书可累计进度。\n到 2/2 后，下趟首次领取普通书会替换为目标书，目标书入库后清零。" % book.name
		if not target.is_empty():
			description += "\n更换目标会清除已有的 %d/2 进度。" % int(market.progress)
		_input_action("设为出征定向", "book", ["target", book.id], description, true, detail)
	if not target.is_empty():
		_input_action("清除定向", "book", ["target", "clear"], "清除当前目标和 %d/2 定向进度。" % int(market.progress), true, detail)


func _bookstore_filter(stage: String) -> void:
	bookstore_stage = stage
	focus_key = "bookstore-stage-" + stage
	_render()


func _bookstore_select(id: String) -> void:
	focus_key = "bookstore-book-" + id
	bookstore_book = id
	_render()


func _field_skill_books() -> void:
	if view.get("skill_books", {}).get("members", {}).is_empty():
		return
	_button("收起技能书" if field_books_open else "调整技能书", "field-skills", _toggle_field_skills)
	if field_books_open:
		_book_members()


func _toggle_field_skills() -> void:
	_book_swap_key = ""
	field_books_open = not field_books_open
	_render()


func _book_members() -> void:
	var members: Dictionary = view.get("skill_books", {}).get("members", {})
	for id in members:
		var row: Dictionary = members[id]
		_button(row.name, "book-member-" + id, _choose_member.bind(id), id != selected_id)
		if id == selected_id:
			_skill_book_actions(id, actions)


func _skill_book_actions(id: String, panel: VBoxContainer) -> void:
	var library: Dictionary = view.get("skill_books", {})
	var member: Dictionary = library.get("members", {}).get(id, {})
	if member.is_empty():
		return
	var catalog: Dictionary = library.catalog
	var equipped: Array = member.equipped
	for i in range(2):
		var name: String = catalog[equipped[i]].name if i < equipped.size() else "空"
		_label(panel, "书槽 %d · %s" % [i + 1, name], MUTED, 16)
	for study in member.study:
		var book: Dictionary = catalog[study.id]
		var label: String = "学习 · " + book.name
		if not study.blocked.is_empty():
			label = book.name + " · " + study.blocked
		_input_action(label, "book", ["learn", id, study.id],
			"消耗 1 本「%s」供%s学习。\n%s\n%s" % [book.name, member.name, book.timing, book.summary],
			study.blocked.is_empty(), panel)
	for bid in member.learned:
		var book: Dictionary = catalog[bid]
		var already := equipped.has(bid)
		if not already and equipped.size() == 2:
			_book_swap_actions(id, book, equipped, catalog, panel)
			continue
		var next := equipped.duplicate()
		if already:
			next.erase(bid)
		else:
			next.append(bid)
		var args := ["equip", id] + (["clear"] if next.is_empty() else next)
		_input_action(("卸下 · " if already else "装入 · ") + book.name, "book", args, "", next.size() <= 2, panel)
		command_buttons["book " + " ".join(args)].tooltip_text = "%s\n%s" % [book.timing, book.summary]
	if not member.moves.is_empty():
		var open := tactics_member_id == id
		_button("收起自动战斗设置" if open else "自动战斗设置", "skill-tactics-" + id, _toggle_tactics.bind(id), true, panel)
		if open:
			_tactics_actions(id, member, panel)


func _book_swap_actions(id: String, book: Dictionary, equipped: Array, catalog: Dictionary, panel: VBoxContainer) -> void:
	var key := "book-swap-%s-%s" % [id, book.id]
	if _book_swap_key != key:
		var first_slot := "book equip %s %s %s" % [id, book.id, equipped[1]]
		var choose := _button("换入 · " + str(book.name), key, _begin_book_swap.bind(key, first_slot), true, panel)
		choose.tooltip_text = "%s\n%s" % [book.timing, book.summary]
		return
	panel.add_child(HSeparator.new())
	_label(panel, "换入 · " + str(book.name), GOLD, 18)
	for slot in equipped.size():
		var next := equipped.duplicate()
		next[slot] = book.id
		var replaced: String = equipped[slot]
		_input_action("替换书槽 %d · %s" % [slot + 1, catalog[replaced].name], "book", ["equip", id] + next,
			"", true, panel, "book-swap-%s-%s" % [id, replaced])
	_button("取消换入", "book-swap-cancel", _cancel_book_swap, true, panel)


func _begin_book_swap(key: String, first_slot: String) -> void:
	_book_swap_key = key
	focus_key = first_slot
	_render()
	var button: Button = command_buttons.get("book-swap-cancel")
	if button == null:
		return
	var scroll := button.get_parent().get_parent() as ScrollContainer
	(scroll if scroll != null else _action_scroll).ensure_control_visible.call_deferred(button)


func _cancel_book_swap() -> void:
	_soundscape.ui("cancel")
	focus_key = _book_swap_key
	_book_swap_key = ""
	_render()


func _toggle_tactics(id: String) -> void:
	tactics_member_id = "" if tactics_member_id == id else id
	_render()


func _tactics_actions(id: String, member: Dictionary, panel: VBoxContainer) -> void:
	var moves: Array = member.moves
	var order := moves.map(func(move: Dictionary): return move.id)
	var main_names := {"AUTO": "自动", "BASIC": "普攻距离"}
	_label(panel, "自动施放顺序", GOLD, 17)
	for i in range(moves.size()):
		var move: Dictionary = moves[i]
		main_names[move.id] = move.name
		var row := HBoxContainer.new()
		panel.add_child(row)
		var name := _label(row, "%d  %s" % [i + 1, move.name], INK if move.enabled else MUTED, 16)
		name.size_flags_horizontal = SIZE_EXPAND_FILL
		var switch_to := "off" if move.enabled else "on"
		var switch_back := "on" if move.enabled else "off"
		if i > 0:
			var next := order.duplicate()
			next.remove_at(i)
			next.insert(i - 1, move.id)
			_input_action("上移", "book", ["queue", id] + next, "", true, row,
				"book auto %s %s %s" % [id, move.id, switch_to])
		_input_action("停用" if move.enabled else "启用", "book",
			["auto", id, move.id, switch_to], "", true, row,
			"book auto %s %s %s" % [id, move.id, switch_back])
	_label(panel, "主要接敌方式 · " + str(main_names.get(member.main, "自动")), GOLD, 17)
	for mode in ["AUTO", "BASIC"] + member.main_choices:
		var next_focus := "AUTO" if mode == "BASIC" else "BASIC"
		_input_action("接敌 · " + main_names[mode], "book", ["main", id, mode], "", member.main != mode, panel,
			"book main %s %s" % [id, next_focus])


func _member_actions(cells: Array) -> void:
	var party: Array = view.get("party", [])
	var selected: Dictionary = {}
	for member: Dictionary in party:
		if member.instance_id == selected_id:
			selected = member
			break
	if not selected.is_empty():
		_deployment_member_button(selected)
		_selected_deployment(selected, cells)
		_label(actions, "随队名册", GOLD, 17)
	if not cells.is_empty():
		_label(actions, "拖到空格上阵，拖动已上阵队员可换位", MUTED, 16)
	for member: Dictionary in party:
		if member.instance_id != selected_id:
			_deployment_member_button(member)
	if selected.is_empty():
		return
	if view.get("phase") == "EXPLORE" and view.get("skill_books", {}).get("members", {}).has(selected_id):
		actions.add_child(HSeparator.new())
		_label(actions, "技能与自动战斗", GOLD, 17)
		_skill_book_actions(selected_id, actions)
	_equipment_actions(selected)
	if view.get("phase") == "TOWN" and not view.get("town_roster", {}).is_empty():
		_recovery_actions(selected)
		_input_action("留城 · " + _name(selected), "squad", [selected_id, "off"])


func _compact_town_members(party: Array, home: Array, cells: Array) -> void:
	_town_roster_drop_styles.clear()
	var selected := _selected_town_member(party + home)
	if not selected.is_empty():
		_town_selected_deployment(selected, cells, home.any(func(member: Dictionary) -> bool: return member.instance_id == selected_id))
	_town_roster_zone(party, false)
	_town_roster_zone(home, true)


func _town_roster_zone(members: Array, home: bool, contact := false) -> void:
	var zone := "home" if home else "party"
	var panel := PanelContainer.new()
	panel.name = "HomeRoster" if home else "PartyRoster"
	if contact and not home:
		_contact_party_panel = panel
	panel.mouse_filter = MOUSE_FILTER_PASS
	var large: bool = settings["大字"]
	if members.is_empty():
		panel.custom_minimum_size.y = 96.0 if large else 86.0
	elif home:
		panel.custom_minimum_size.y = 155.0 if large else 140.0
	else:
		panel.custom_minimum_size.y = 142.0 if large else 128.0
	panel.size_flags_vertical = SIZE_FILL if contact or (home and members.is_empty()) else SIZE_EXPAND_FILL
	panel.size_flags_stretch_ratio = 0.7 if home else 1.5
	var style := _box("261e18db", "75614c", 4, 9)
	panel.add_theme_stylebox_override("panel", style)
	_town_roster_drop_styles[zone] = style
	actions.add_child(panel)
	var can_drop := _can_drop_to_home if home else _can_drop_to_party
	var drop := _drop_to_home if home else _drop_to_party
	panel.set_drag_forwarding(Callable(), can_drop, drop)
	panel.mouse_exited.connect(_clear_roster_drop_highlight)
	var contents := VBoxContainer.new()
	contents.mouse_filter = MOUSE_FILTER_IGNORE
	contents.add_theme_constant_override("separation", 6)
	panel.add_child(contents)
	var heading := HBoxContainer.new()
	heading.mouse_filter = MOUSE_FILTER_IGNORE
	contents.add_child(heading)
	var title := _label(heading, "留城名册" if home else "随队名册", GOLD, 17)
	title.size_flags_horizontal = SIZE_EXPAND_FILL
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	if home:
		var recruit := _button("招募 ▸", "town-recruit-open", _town_tab.bind("recruit"), true, heading)
		_style_town_action(recruit, "TownQuick", 14, 28.0)
		recruit.size_flags_horizontal = SIZE_SHRINK_END
		recruit.custom_minimum_size.x = 82.0
	var hint := "拖到此处留在主城" if home else "拖入以编队或转为预备 · 拖至棋盘上阵"
	if contact:
		hint = "拖至棋盘上阵 · 拖回名册转为预备"
	_label(contents, hint, MUTED, 14 if large else 12)
	var cards_parent: Container = contents
	if not contact:
		var scroll := ScrollContainer.new()
		scroll.mouse_filter = MOUSE_FILTER_PASS
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		scroll.size_flags_vertical = SIZE_EXPAND_FILL
		scroll.follow_focus = true
		scroll.get_v_scroll_bar().theme_type_variation = &"FieldScroll"
		scroll.set_drag_forwarding(Callable(), can_drop, drop)
		contents.add_child(scroll)
		var list := VBoxContainer.new()
		list.mouse_filter = MOUSE_FILTER_IGNORE
		list.size_flags_horizontal = SIZE_EXPAND_FILL
		list.add_theme_constant_override("separation", 6)
		scroll.add_child(list)
		cards_parent = list
	if home:
		_add_roster_grid(cards_parent, members, home, zone, can_drop, drop)
	else:
		var deployed_members: Array = []
		var reserve_members: Array = []
		for member: Dictionary in members:
			if bool(member.get("deployed", false)):
				deployed_members.append(member)
			else:
				reserve_members.append(member)
		_add_roster_group_header(cards_parent, "已上阵 (%d)" % deployed_members.size(), true, large)
		if deployed_members.is_empty():
			_label(cards_parent, "暂无上阵队员（可将下方队员拖至棋盘）", MUTED, 13 if large else 12)
		else:
			_add_roster_grid(cards_parent, deployed_members, false, zone, can_drop, drop)
		_add_roster_group_header(cards_parent, "预备队员 (%d)" % reserve_members.size(), false, large)
		if reserve_members.is_empty():
			_label(cards_parent, "全部随队队员均已上阵", Color("8a7e70"), 13 if large else 12)
		else:
			_add_roster_grid(cards_parent, reserve_members, false, zone, can_drop, drop)


func _add_roster_group_header(parent: Container, text: String, deployed_group: bool, large: bool) -> void:
	var bar := HBoxContainer.new()
	bar.mouse_filter = MOUSE_FILTER_IGNORE
	bar.add_theme_constant_override("separation", 7)
	parent.add_child(bar)
	var dot := ColorRect.new()
	dot.mouse_filter = MOUSE_FILTER_IGNORE
	dot.custom_minimum_size = Vector2(4.0, 12.0 if large else 10.0)
	dot.size_flags_vertical = SIZE_SHRINK_CENTER
	dot.color = Color("c79e5c") if deployed_group else Color("5c5044")
	bar.add_child(dot)
	var lbl := _label(bar, text, Color("e6cb99") if deployed_group else Color("9a8c7b"), 14 if large else 12)
	lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var rule := ColorRect.new()
	rule.mouse_filter = MOUSE_FILTER_IGNORE
	rule.custom_minimum_size.y = 1.0
	rule.size_flags_horizontal = SIZE_EXPAND_FILL
	rule.size_flags_vertical = SIZE_SHRINK_CENTER
	rule.color = Color("8c745366") if deployed_group else Color("4c403466")
	bar.add_child(rule)


func _add_roster_grid(parent: Container, members: Array, home: bool, zone: String, can_drop: Callable, drop: Callable) -> void:
	var grid := GridContainer.new()
	grid.columns = 2
	grid.mouse_filter = MOUSE_FILTER_IGNORE
	grid.size_flags_horizontal = SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 6)
	parent.add_child(grid)
	for member: Dictionary in members:
		var id: String = member.instance_id
		var unit_name := _name(member)
		var row := TownRosterRow.new()
		_new_button(unit_name, "member-" + id, _choose_member.bind(id), true, row)
		grid.add_child(row)
		row.present(member, unit_name, id == selected_id, settings["大字"], ui_font, home)
		row.set_drag_forwarding(board.begin_deployment_drag.bind(id, zone), can_drop, drop)
		command_buttons["member-" + id] = row
	if members.size() == 1:
		var spacer := Control.new()
		spacer.mouse_filter = MOUSE_FILTER_IGNORE
		spacer.size_flags_horizontal = SIZE_EXPAND_FILL
		grid.add_child(spacer)


func _clear_roster_drop_highlight() -> void:
	for style: StyleBoxFlat in _town_roster_drop_styles.values():
		style.border_color = Color("75614c")


func _town_roster_drag(data: Variant) -> String:
	if not (_uses_compact_town_roster() or _contact_shell()) or not _can_edit_deployment() or not data is Dictionary:
		return ""
	return str(data.get("deploy_member", ""))


func _highlight_roster_drop(zone: String, data: Variant, hint: String, allowed: bool) -> bool:
	if not board.preview_roster_drop(data, hint):
		return false
	_clear_roster_drop_highlight()
	if allowed and _town_roster_drop_styles.has(zone):
		_town_roster_drop_styles[zone].border_color = Color("9acdb4" if zone == "party" else "e0af76")
	return allowed


func _can_drop_to_party(_position: Vector2, data: Variant) -> bool:
	var id := _town_roster_drag(data)
	if id.is_empty():
		return false
	var member := _town_member(id, view.get("party", []))
	if not member.is_empty():
		return _highlight_roster_drop("party", data,
			"松手下阵为预备" if member.deployed else "当前已在随队预备", member.deployed)
	if _contact_shell():
		return false
	var home := _town_member(id, view.get("town_roster", {}).get("home", []))
	if home.is_empty():
		return false
	var blocker := _town_home_blocker(home)
	return _highlight_roster_drop("party", data, "松手编入随队" if blocker.is_empty() else blocker, blocker.is_empty())


func _drop_to_party(position: Vector2, data: Variant) -> void:
	if not _can_drop_to_party(position, data) or not board.take_roster_drop(data):
		return
	var id: String = data.deploy_member
	if _town_member(id, view.get("party", [])).is_empty():
		_submit_roster_drop(id, "squad", "on")
	else:
		_deploy_to_reserve(id)


func _can_drop_to_home(_position: Vector2, data: Variant) -> bool:
	var id := _town_roster_drag(data)
	if id.is_empty():
		return false
	var allowed := not _town_member(id, view.get("party", [])).is_empty()
	return _highlight_roster_drop("home", data, "松手留在主城" if allowed else "当前已在留城名册", allowed)


func _drop_to_home(position: Vector2, data: Variant) -> void:
	if _can_drop_to_home(position, data) and board.take_roster_drop(data):
		_submit_roster_drop(data.deploy_member, "squad", "off")


func _submit_roster_drop(id: String, command: String, destination: String) -> void:
	selected_id = id
	selected_cell = Vector2i(-999, -999)
	deployment_cells_open = false
	_town_inspection_section = ""
	focus_key = "inspection-close"
	client.submit(command, [id, destination])


func _town_member(id: String, members: Array) -> Dictionary:
	for member: Dictionary in members:
		if member.instance_id == id:
			return member
	return {}


func _town_home_blocker(member: Dictionary) -> String:
	return _home_join_blocker(member, view.get("town_services", {}).get("training", {}).get("pending", []))


func _selected_town_member(party: Array) -> Dictionary:
	return _town_member(selected_id, party)


func _sync_town_selection(previous_party: Array) -> void:
	var current := _selected_town_member(view.get("party", []))
	if current.is_empty():
		return
	var previous := _selected_town_member(previous_party)
	if [current.deployed, current.position, current.facing] == \
			[previous.get("deployed"), previous.get("position"), previous.get("facing")]:
		return
	selected_cell = Board.cell_index(current.position) if current.deployed else Vector2i(-999, -999)
	selected_facing = int(current.facing)
	deployment_cells_open = false


func _town_selected_deployment(member: Dictionary, cells: Array, home: bool, parent: Container = null) -> void:
	var pane := PanelContainer.new()
	pane.add_theme_stylebox_override("panel", _box("211913ee", "85664e", 4, 7))
	(_town_prep_header if parent == null else parent).add_child(pane)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 5)
	pane.add_child(body)
	var id: String = member.instance_id
	var large: bool = settings["大字"]
	var has_slot := not home and cells.any(func(point): return Board.cell_index(point) == selected_cell)
	var placed := bool(member.deployed) and has_slot and Board.cell_index(member.position) == selected_cell
	var overview := HBoxContainer.new()
	overview.add_theme_constant_override("separation", 5)
	body.add_child(overview)
	overview.add_child(TownRosterRow.selected_identity(member, _name(member), large, ui_font))
	var xp := int(member.get("next_xp", 0))
	var xp_text := "%d级 · 经验 %d/%d" % [int(member.level), int(member.xp), xp] if xp > 0 else "%d级 · 满级" % int(member.level)
	var progress := _label(overview, xp_text, GOLD, 14 if large else 12)
	progress.autowrap_mode = TextServer.AUTOWRAP_OFF
	progress.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	if not _contact_shell() and xp > 0 and int(member.xp) >= xp:
		var price := int(view.get("preparation", {}).get("level_price", 0))
		var level := _input_action("升级 · %d 铜" % price, "level_up", [id], "消耗 %d 经验及 %d 铜。" % [xp, price],
			int(view.town_roster.copper) >= price, overview)
		_style_inspection_action(level, "TownPill")
	if not home:
		var position_text := "阵位 %d,%d" % [selected_cell.x, selected_cell.y] if has_slot else "选择阵位"
		var position_button := _button("收起阵位" if deployment_cells_open else position_text, "deployment-cells",
			_toggle_deployment_cells, true, overview)
		_style_inspection_action(position_button, "TownPosition")
		position_button.tooltip_text = "选择阵位"
	var close := _button("×", "inspection-close", _clear_town_selection, true, overview)
	_style_inspection_action(close, "TownQuick")
	close.custom_minimum_size.x = 28
	close.tooltip_text = "关闭士兵检视"

	var attributes := HBoxContainer.new()
	attributes.add_theme_constant_override("separation", 5)
	body.add_child(attributes)
	var stats := _label(attributes, _town_member_stats(member), INK, 14 if large else 13)
	stats.size_flags_horizontal = SIZE_EXPAND_FILL
	stats.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	if not _contact_shell() and _can_manage_gear(member):
		_inspection_section_button(attributes, "装备", "gear")
	if not _contact_shell() and (int(member.get("heal_cost", 0)) > 0 or int(member.get("injury_days", 0)) > 0):
		_inspection_section_button(attributes, "伤护", "care")
	if not home and view.get("complete", false):
		_inspection_section_button(attributes, "姿态", "stance")

	var edits := HBoxContainer.new()
	edits.add_theme_constant_override("separation", 5)
	body.add_child(edits)
	if home:
		var blocker := _town_home_blocker(member)
		var join := _input_action("编入随队", "squad", [id, "on"], "", blocker.is_empty(), edits)
		_style_inspection_action(join)
		join.tooltip_text = blocker
		if not blocker.is_empty():
			_label(body, blocker, ALERT, 14)
	else:
		_town_inspection_deployment(body, edits, member, has_slot, placed)

	_town_inspection_details(body, member)
	if deployment_cells_open and not home:
		_deployment_cell_grid(cells, true)


func _town_member_stats(member: Dictionary) -> String:
	var stats: Dictionary = member.get("stats", {})
	var values := PackedStringArray(["生命 %d/%d" % [int(member.hp), int(member.max_hp)], "出征 Cost %d · 战斗 Cost %d" % [int(member.cost), int(member.cost)]])
	for key: String in ["physical_attack", "magic_attack", "healing_power"]:
		if int(stats.get(key, 0)) > 0:
			values.append("%s %d" % [GEAR_STATS[key], int(stats[key])])
	if stats.has("physical_defense"):
		values.append("防 %d/%d" % [int(stats.physical_defense), int(stats.magic_defense)])
	if int(member.get("range", 0)) > 0:
		values.append("射程 %d" % int(member.range))
	if int(member.get("injury_days", 0)) > 0:
		values.append("旧伤 %d 日" % int(member.injury_days))
	return " · ".join(values)


func _style_inspection_action(control: Button, type := "TownPill") -> void:
	_style_town_action(control, type, 13, 27.0)
	control.size_flags_horizontal = SIZE_FILL
	control.size_flags_vertical = SIZE_SHRINK_CENTER


func _inspection_section_button(parent: HBoxContainer, title: String, section: String) -> void:
	var control := _button(title + (" ▾" if _town_inspection_section == section else " ▸"), "inspect-" + section,
		_toggle_town_inspection_section.bind(section), true, parent)
	_style_inspection_action(control, "TownQuick")


func _toggle_town_inspection_section(section: String) -> void:
	_town_inspection_section = "" if _town_inspection_section == section else section
	focus_key = "inspect-" + section
	_render()


func _town_inspection_deployment(body: VBoxContainer, edits: HBoxContainer, member: Dictionary,
		has_slot: bool, placed: bool) -> void:
	var id: String = member.instance_id
	var can_deploy: bool = member.deployable and int(member.injury_days) == 0
	for entry: Array in [["↺ 左转", "facing-left", -1], ["右转 ↻", "facing", 1]]:
		var turn := _button(entry[0], entry[1], _rotate_town_facing.bind(entry[2], entry[1]), has_slot and can_deploy, edits)
		_style_inspection_action(turn)
		turn.tooltip_text = "当前朝向 %d" % selected_facing
	if has_slot and not placed:
		var target := _deployment_target(id, selected_cell)
		var position := _input_action("确认阵位", "place", [id, str(selected_cell.x), str(selected_cell.y), str(selected_facing)],
			"", can_deploy and not target.has("error") and not target.has("swap"), edits)
		_style_inspection_action(position, "TownQuick")
		position.tooltip_text = target.get("error", "")
	var budget_hint := _deployment_budget_hint(id)
	var reserve := _input_action("撤下" if member.deployed else "上阵", "deploy", [id, "off" if member.deployed else "on"], "",
		member.deployed or (can_deploy and budget_hint.is_empty()), edits)
	_style_inspection_action(reserve)
	reserve.tooltip_text = budget_hint
	if not _contact_shell():
		var leave := _input_action("留城", "squad", [id, "off"], "", true, edits)
		_style_inspection_action(leave)
	if not budget_hint.is_empty():
		_label(body, budget_hint, ALERT, 14)


func _town_inspection_details(parent: VBoxContainer, member: Dictionary) -> void:
	var section := _town_inspection_section
	if section.is_empty():
		return
	var list := VBoxContainer.new()
	if section == "gear":
		var scroll := ScrollContainer.new()
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		scroll.follow_focus = true
		scroll.custom_minimum_size.y = 126
		parent.add_child(scroll)
		list.size_flags_horizontal = SIZE_EXPAND_FILL
		scroll.add_child(list)
		_equipment_actions(member, list)
	else:
		parent.add_child(list)
		if section == "care":
			_recovery_actions(member, list, false)
		elif section == "stance":
			var posture := GridContainer.new()
			posture.columns = 4
			list.add_child(posture)
			for stance: String in STANCES:
				var control := _input_action(STANCES[stance], "stance", [member.instance_id, stance],
					"", member.stance != stance, posture)
				_style_inspection_action(control)


func _town_rule(parent: Container, color := Color("a389604d")) -> void:
	var rule := HSeparator.new()
	var line := StyleBoxLine.new()
	line.color = color
	line.thickness = 1
	rule.add_theme_stylebox_override("separator", line)
	parent.add_child(rule)


func _deployment_member_button(member: Dictionary) -> void:
	var id: String = member.instance_id
	var title := ("◆ " if member.deployed else "◇ ") + _name(member)
	if int(member.injury_days) > 0:
		title += " · 旧伤 %d 日" % int(member.injury_days)
	var entry := _button(title, "member-" + id, _choose_member.bind(id))
	entry.set_drag_forwarding(board.begin_deployment_drag.bind(id), Callable(), Callable())


func _deployment_budget_hint(member_id: String) -> String:
	var in_town: bool = view.get("phase") == "TOWN"
	if member_id.is_empty() or not (in_town or not view.get("scouting", {}).is_empty()):
		return ""
	var used := int(view.resources.battle_used)
	var cap := int(view.budget.battle)
	for member: Dictionary in view.party:
		if member.instance_id != member_id or member.deployed \
				or not member.deployable or int(member.injury_days) > 0:
			continue
		var cost := int(member.cost)
		if used + cost <= cap:
			return ""
		var id := "UI.S03.HUD.COST_SUMMARY" if in_town else "UI.S05.HUD.DEPLOY_HINT"
		if used >= cap:
			return ChapterCopy.text(id, [used, cap], "full")
		return ChapterCopy.text(id, [cap - used, cost], "insufficient")
	return ""


func _selected_deployment(member: Dictionary, cells: Array) -> void:
	var advanced: bool = view.get("complete", false)
	if advanced:
		_label(actions, "%d级 · 生命 %d/%d" % [int(member.level), int(member.hp), int(member.max_hp)], MUTED, 15)
	var can_deploy: bool = member.deployable and int(member.injury_days) == 0
	var budget_hint := _deployment_budget_hint(member.instance_id)
	var deploy_button := _input_action("撤下部署" if member.deployed else "加入部署", "deploy",
		[member.instance_id, "off" if member.deployed else "on"], "",
		member.deployed or (can_deploy and budget_hint.is_empty()))
	if not budget_hint.is_empty():
		deploy_button.tooltip_text = budget_hint
	if advanced:
		_label(actions, "战术姿态 · " + str(STANCES[member.stance]), GOLD, 17)
		var posture := GridContainer.new()
		posture.columns = 4
		actions.add_child(posture)
		for stance: String in STANCES:
			var control := _input_action(STANCES[stance], "stance", [member.instance_id, stance],
				"", member.stance != stance, posture)
			control.size_flags_horizontal = SIZE_EXPAND_FILL
			control.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_deployment_cells(member.instance_id, cells)


func _deployment_cells(id: String, cells: Array) -> void:
	if cells.is_empty():
		return
	var selected := cells.any(func(point): return Board.cell_index(point) == selected_cell)
	var caption := "收起阵位" if deployment_cells_open else "选择阵位"
	if selected:
		caption += " · %d,%d" % [selected_cell.x, selected_cell.y]
	_button(caption, "deployment-cells", _toggle_deployment_cells)
	if selected:
		if view.get("phase") == "FINAL_REGROUP":
			_input_action("确认阵位", "finale", ["place", id, str(selected_cell.x), str(selected_cell.y)])
		else:
			_button("旋转朝向 · %d" % selected_facing, "facing", _rotate_facing)
			_input_action("确认阵位", "place", [id, str(selected_cell.x), str(selected_cell.y), str(selected_facing)])
	if not deployment_cells_open:
		return
	_deployment_cell_grid(cells)


func _deployment_cell_grid(cells: Array, compact := false) -> void:
	var grid := GridContainer.new()
	grid.columns = 3
	actions.add_child(grid)
	for cell in cells:
		var pos := Board.cell_index(cell)
		var slot := _button("%d,%d" % [pos.x, pos.y], "cell-%d-%d" % [pos.x, pos.y],
			_board_cell.bind(pos), true, grid)
		slot.alignment = HORIZONTAL_ALIGNMENT_CENTER
		slot.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if compact:
			_style_town_action(slot, "TownPill", 13, 27.0)


func _summary(archived_trip := {}) -> void:
	var archived: bool = not archived_trip.is_empty()
	var summary: Variant = archived_trip if archived else view.get("settlement")
	if summary is Dictionary:
		var result: String = summary.get("result", "归城")
		var battles := "%d 场战斗" % int(summary.get("battles", 0))
		_label(actions, battles if archived else REASONS.get(result, result) + " · " + battles, INK, 19)
		for pair in [["入库", "banked"], ["入库材料", "materials"], ["入库技能书", "banked_book_names"]]:
			var text := _cargo_amounts(summary.get(pair[1], {}))
			if not text.is_empty():
				_label(actions, pair[0] + "  " + text, MUTED, 16)
		var progress: Dictionary = summary.get("book_target_progress", {})
		if not progress.is_empty():
			_label(actions, "定向「%s」 · %d/2 → %d/2" % [progress.name, int(progress.before), int(progress.after)], INK, 16)
			if progress.target_banked:
				_label(actions, "目标书已入库，定向进度清零。", MUTED, 16)
			elif progress.target_lost:
				_label(actions, "目标书未带回，定向进度保留。", MUTED, 16)
			elif int(progress.after) == 2 and int(progress.before) < 2:
				_label(actions, "下趟首次领取普通书将替换为目标书。", MUTED, 16)
		for task in summary.get("book_research_settlement", []):
			var detail := "本趟入账 %d 场" % int(task.count) if task.banked else "本趟 %d 场未入账" % int(task.count)
			_label(actions, "%s · %s" % [task.name, detail], INK if task.banked else ALERT, 16)
			if task.reward_ready:
				_label(actions, "可在暮汀「技能书 → 研习委托」领取奖励。", MUTED, 16)
		for gear in summary.get("returned_gear_names", []):
			_label(actions, "带回装备  %s%s" % [gear, "" if archived else " · 尚未穿戴"], MUTED, 16)
		var consumables: Array = summary.get("returned_consumable_names", [])
		if not consumables.is_empty():
			_label(actions, "带回携行道具  " + "、".join(consumables), MUTED, 16)
		var lost: Dictionary = summary.get("lost_cargo", {})
		for pair in [["损失物资", lost.get("pending", {})], ["损失材料", lost.get("materials", {})],
				["损失技能书", summary.get("lost_book_names", {})]]:
			var text := _cargo_amounts(pair[1])
			if not text.is_empty():
				_label(actions, pair[0] + "  " + text, ALERT, 16)
		for pair in [["损失行囊装备", "lost_gear_names"], ["损失携行道具", "lost_consumable_names"]]:
			var names: Array = summary.get(pair[1], [])
			if not names.is_empty():
				_label(actions, pair[0] + "  " + "、".join(names), ALERT, 16)
		if int(lost.get("medical", 0)) > 0:
			_label(actions, "损失随队救护 ×%d" % int(lost.medical), ALERT, 16)
		if not archived:
			for member in view.get("party", []):
				if int(member.get("injury_days", 0)) > 0:
					_label(actions, "%s  休整 %d 日" % [_name(member), int(member["injury_days"])], MUTED, 16)
		for key in ["missing_ids", "captured_ids", "rescued_ids"]:
			var ids: Array = summary.get(key, [])
			if ids.is_empty():
				continue
			var label: String = {"missing_ids": "失联", "captured_ids": "被俘", "rescued_ids": "已救回"}[key]
			if archived and key != "rescued_ids":
				label = "结算时" + label
			var names := ids.map(func(id): return summary.get("member_labels", {}).get(id, "队员"))
			_label(actions, "%s  %s" % [label, "、".join(names)], INK if key == "rescued_ids" else ALERT, 16)
		var expired: Array = summary.get("expired_rescue_names", [])
		if not expired.is_empty():
			_label(actions, "本次结算救援超期 · " + "、".join(expired), ALERT, 16)
		if not archived and summary.has("capture_batch"):
			_label(actions, "最迟第 %d 日救回 · 回城后前往搜救所" % int(summary.capture_batch.deadline), MUTED, 16)
		if summary.has("rescued_injury_days"):
			_label(actions, "救回人员留城休养 %d 日" % int(summary.rescued_injury_days), MUTED, 16)

	if not archived:
		_first_chapter_settlement_copy()


func _first_chapter_settlement_copy() -> void:
	var scouting: Dictionary = view.get("scouting", {})
	if scouting.is_empty() or scouting.delivered_here or view.get("complete", false):
		return
	var result := str(view.get("settlement", {}).get("result", ""))
	match result:
		"DEFEAT":
			_label(actions, "侦路未完成。请在搜救所查看失联队员。", MUTED, 16)
		"COMBAT_RETREAT":
			_label(actions, ChapterCopy.text("UI.S06.HUD.ST102_MID_RETREAT"), MUTED, 16)
		"SAFE_RETURN":
			var key := "UI.S06.HUD.ST102_INCOMPLETE"
			if int(scouting.battles) == 2 and not scouting.observed:
				key = "UI.S06.HUD.ST102_MISS_OBS"
			elif view.get("site") == "I":
				key = "UI.S06.HUD.ST102_EARLY_RETURN"
			_label(actions, ChapterCopy.text(key), MUTED, 16)
	var missing := _scouting_missing(scouting)
	if not missing.is_empty():
		_label(actions, "本趟未完成：%s。" % missing, MUTED, 16)


func _cargo_amounts(rows: Dictionary) -> String:
	var items: PackedStringArray = []
	for id in rows:
		var count := int(rows[id])
		if count != 0:
			items.append("%s ×%d" % [CARGO_NAMES.get(id, id), count])
	return "  /  ".join(items)


func _choose_member(id: String, from_board := false) -> void:
	_book_swap_key = ""
	_town_inspection_section = ""
	selected_id = id
	if _show_deployment():
		focus_key = "member-" + id
	selected_cell = Vector2i(-999, -999)
	deployment_cells_open = false
	var members: Array = view.get("party", []) + view.get("town_roster", {}).get("home", [])
	var member := _town_member(id, members)
	if not member.is_empty():
		selected_facing = int(member.facing)
		if (_town_full_bleed or _contact_shell()) and member.deployed:
			selected_cell = Board.cell_index(member.position)
	if _contact_shell():
		_action_scroll.set_deferred("scroll_vertical", 0)
		focus_key = "inspection-close" if from_board else "member-" + id
	if from_board and _town_full_bleed:
		_town_drawer_open = true
		_town_last_building = "muster"
		_action_scroll.set_deferred("scroll_vertical", 0)
		if town_tab != "roster":
			_town_tab("roster")
			return
		focus_key = "inspection-close"
	_render()


func _clear_town_selection() -> void:
	selected_id = ""
	selected_cell = Vector2i(-999, -999)
	_town_inspection_section = ""
	deployment_cells_open = false
	focus_key = ""
	_render()


func _rotate_town_facing(direction: int, key: String) -> void:
	var member := _selected_town_member(view.get("party", []))
	if member.is_empty() or not _can_edit_deployment():
		return
	focus_key = key
	var facing := posmod(selected_facing + direction, 6)
	if member.deployed and Board.cell_index(member.position) == selected_cell:
		client.submit("place", [selected_id, str(selected_cell.x), str(selected_cell.y), str(facing)])
	else:
		selected_facing = facing
		_render()


func _rotate_facing() -> void:
	selected_facing = (selected_facing + 1) % 6
	_render()


func _toggle_deployment_cells() -> void:
	deployment_cells_open = not deployment_cells_open
	focus_key = "deployment-cells"
	_render()
	if deployment_cells_open and (_uses_compact_town_roster() or _contact_shell()):
		_action_scroll.set_deferred("scroll_vertical", 0)


func _board_cell(cell: Vector2i) -> void:
	if selected_id.is_empty() or not _can_edit_deployment():
		return
	selected_cell = cell
	deployment_cells_open = false
	focus_key = "finale place %s %d %d" % [selected_id, cell.x, cell.y] if view.get("phase") == "FINAL_REGROUP" else "facing"
	_render()


func _route_site(site: String) -> void:
	var action: String = view.get("route", {}).get("map_actions", {}).get(site, "")
	if not action.is_empty():
		_activate_board_action(action + " " + site)


func _activate_board_action(key: String) -> void:
	if client.busy or client.blocked or settings_open or captions_open or not confirmation.is_empty():
		return
	var entry: Variant = command_buttons.get(key)
	if entry is Button and not entry.disabled:
		focus_key = key
		entry.pressed.emit()


func _can_edit_deployment() -> bool:
	return _show_deployment() and not field_items_open and not client.busy and not client.blocked and not settings_open and confirmation.is_empty() \
		and (not _contact_shell() or _explore_panel.is_empty())


func _show_deployment() -> bool:
	if not opened or captions_open:
		return false
	if view.get("phase") == "FINAL_REGROUP":
		return true
	if view.get("phase") == "TOWN":
		if _town_full_bleed and (not _town_drawer_open or town_tab != "roster"):
			return false
		return view.get("commissioned", false) \
			and town_tab not in ["skills", "construction", "logistics", "items"] \
			and (not view.get("complete", false) or town_tab == "roster") \
			and view.get("town_memory", {}).is_empty()
	return view.get("phase") == "EXPLORE" and view.get("route", {}).get("contact_pending", false)


func _deployment_target(id: String, cell: Vector2i) -> Dictionary:
	if not _can_edit_deployment():
		return {"error": "当前不能部署"}
	var slots: Array = view.get("town_deploy_cells", []) if view.get("phase") == "TOWN" else model.get("map", {}).get("deploy_cells", [])
	if not slots.any(func(point): return Board.cell_index(point) == cell):
		return {"error": "请放在己方部署格"}
	var spent := 0
	var member: Dictionary = {}
	var occupants: Array = []
	for row in view.get("party", []):
		if row.instance_id == id:
			member = row
		elif row.deployed and Board.cell_index(row.position) == cell:
			occupants.append(row)
		if row.deployed:
			spent += int(row.cost)
	var joining := false
	if member.is_empty() and view.get("phase") == "TOWN":
		member = _town_member(id, view.get("town_roster", {}).get("home", []))
		if not member.is_empty():
			joining = true
			var blocker := _town_home_blocker(member)
			if not blocker.is_empty():
				return {"error": blocker, "report_budget_rejection": true}
	if member.is_empty() or not member.deployable or int(member.injury_days) > 0:
		return {"error": "队员当前无法上阵", "report_budget_rejection": joining}
	if not occupants.is_empty():
		if not member.deployed:
			return {"error": "留城队员需放在空格" if joining else "预备队员需放在空格",
				"report_budget_rejection": joining}
		var origin := Board.cell_index(member.position)
		if occupants.size() != 1 or origin == cell or not slots.any(func(point): return Board.cell_index(point) == origin):
			return {"error": "原阵位无法交换"}
		for row in view.get("party", []):
			if row.instance_id != id and row.deployed and Board.cell_index(row.position) == origin:
				return {"error": "原阵位已有重叠队员"}
		var other: Dictionary = occupants[0]
		if not other.deployable or int(other.injury_days) > 0:
			return {"error": "对方当前无法上阵"}
		return {"swap": other.instance_id, "hint": "交换 " + _name(other)}
	if not member.deployed and spent + int(member.cost) > int(view.budget.battle):
		if joining:
			return {"error": "战斗 Cost 剩余 %d，%s 需要 %d。" % [
				maxi(0, int(view.budget.battle) - spent), _name(member), int(member.cost)],
				"report_budget_rejection": true}
		var budget_hint := _deployment_budget_hint(id)
		if not budget_hint.is_empty():
			return {"error": budget_hint, "report_budget_rejection": true}
		return {"error": "超过战斗 Cost"}
	if member.deployed and Board.cell_index(member.position) == cell \
			and (selected_id != id or selected_facing == int(member.facing)):
		return {"unchanged": true, "hint": "原阵位"}
	return {"hint": "松手编入随队并上阵"} if joining else {}


func _deploy_drop(id: String, cell: Vector2i) -> void:
	var destination := _deployment_target(id, cell)
	if destination.has("error"):
		_show_deployment_rejection(destination.error)
		return
	if destination.get("unchanged", false):
		return
	var members: Array = view.get("party", []) + view.get("town_roster", {}).get("home", [])
	var member := _town_member(id, members)
	if member.is_empty():
		return
	var facing := selected_facing if selected_id == id else int(member.facing)
	var args := [id, str(cell.x), str(cell.y), str(facing)]
	if destination.has("swap"):
		args.append(destination.swap)
	selected_id = id
	selected_facing = facing
	selected_cell = cell if not (_town_full_bleed or _contact_shell()) else (
		Board.cell_index(member.position) if member.deployed else Vector2i(-999, -999))
	deployment_cells_open = false
	_town_inspection_section = ""
	focus_key = "inspection-close" if _town_full_bleed or _contact_shell() else "member-" + id
	client.submit("deploy_at", args)


func _show_deployment_rejection(message: String) -> void:
	if _can_edit_deployment():
		_notice(message)
		_render()


func _deploy_to_reserve(id: String) -> void:
	if not _can_edit_deployment():
		return
	for member in view.party:
		if member.instance_id == id and member.deployed:
			selected_id = id
			selected_facing = int(member.facing)
			selected_cell = Vector2i(-999, -999)
			deployment_cells_open = false
			focus_key = "member-" + id
			client.submit("deploy", [id, "off"])
			return


func _confirm() -> void:
	var action := confirmation
	confirmation = {}
	focus_key = action["back"]
	client.submit(action["command"], action["args"])


func _cancel_confirmation() -> void:
	if not confirmation.is_empty():
		_soundscape.ui("cancel")
	focus_key = confirmation.get("back", "")
	confirmation = {}
	_render()


func _open_town(ask_about_old_company: bool = false) -> void:
	opened = true
	if captions_open:
		focus_key = "opening-replay"
	elif not view.get("commissioned", false):
		_asked_about_old_company = ask_about_old_company
		focus_key = ""
	captions_open = false
	_render()


func _cutscene_active() -> bool:
	return _cutscene != null and _cutscene.visible


func _play_cutscene(id: String) -> void:
	var entry := Cutscenes.sequence(id, view)
	if entry.is_empty() or not Cutscenes.unlocked(entry.replay_key, view, opened):
		return
	if _cutscene == null:
		var layer := CanvasLayer.new()
		layer.layer = 8
		add_child(layer)
		_cutscene = CutscenePlayer.new()
		layer.add_child(_cutscene)
		_cutscene.settings_requested.connect(_show_settings)
		_cutscene.finished.connect(_finish_cutscene)
	_cutscene_return_key = focus_key
	_cutscene.play(entry, _soundscape, _audio_scene(), settings)
	command_buttons = _cutscene.buttons


func _finish_cutscene() -> void:
	focus_key = _cutscene_return_key
	_render()


func _replay_opening() -> void:
	caption_index = 0
	_opening_history_open = false
	captions_open = true
	focus_key = "subtitle-next"
	_render()


func _open_battle_menu() -> void:
	if client.busy or client.blocked or not confirmation.is_empty():
		return
	_battle_menu_open = true
	_battle_timer.stop()
	focus_key = "field-resume"
	_render()


func _close_battle_menu() -> void:
	_battle_menu_open = false
	focus_key = "combat-playback"
	_render()


func _present_battle_menu() -> void:
	if _battle_menu_open and _battle_menu == null:
		var layer := CanvasLayer.new()
		layer.layer = 9
		add_child(layer)
		_battle_menu = FieldQuickMenu.new()
		layer.add_child(_battle_menu)
		_battle_menu.compose(_field_title_font)
		_battle_menu.resume_requested.connect(_close_battle_menu)
		_battle_menu.settings_requested.connect(_show_settings)
		_battle_menu.return_menu_requested.connect(_return_to_menu)
	if _battle_menu != null:
		_battle_menu.present(_battle_menu_open and not settings_open, settings["大字"])
	if _battle_menu_open and not settings_open:
		command_buttons = _battle_menu.buttons


func _present_settings(can_replay: bool) -> void:
	if _settings_overlay == null:
		var layer := CanvasLayer.new()
		layer.layer = 10
		add_child(layer)
		_settings_overlay = SettingsOverlay.new()
		layer.add_child(_settings_overlay)
		_settings_overlay.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		_settings_overlay.compose(_field_title_font, DEFAULT_SETTINGS, DEFAULT_VOLUME)
		_settings_overlay.focus_changed.connect(_on_settings_focus)
		_settings_overlay.option_toggled.connect(_toggle)
		_settings_overlay.volume_changed.connect(_preview_settings_volume)
		_settings_overlay.volume_committed.connect(_commit_settings_volume)
		_settings_overlay.reset_requested.connect(_reset_settings)
		_settings_overlay.close_requested.connect(_close_settings)
		_settings_overlay.return_menu_requested.connect(_return_to_menu)
		_settings_overlay.replay_requested.connect(_replay_from_settings)
	_settings_overlay.present(settings, volume, not _main_menu, can_replay)
	command_buttons = _settings_overlay.buttons


func _show_settings() -> void:
	if settings_open:
		return
	if _opening_full_bleed:
		_opening_art.finish_cut()
	settings_open = true
	_settings_focus_entered = false
	focus_key = "volume"
	_render()


func _dismiss_settings(immediate := false) -> void:
	if _settings_volume_dirty:
		_write_settings()
	settings_open = false
	if _settings_overlay != null:
		_settings_overlay.dismiss(immediate or settings["低动态"])


func _close_settings() -> void:
	_dismiss_settings()
	focus_key = "field-settings" if _battle_menu_open else ("cancel" if not confirmation.is_empty() else "settings")
	_render()


func _on_settings_focus(key: String) -> void:
	if not settings_open:
		return
	focus_key = key
	if _settings_focus_entered and _window_allows_playback():
		_configure_soundscape(true)
		_soundscape.ui("settings_focus")
	_settings_focus_entered = true


func _replay_from_settings() -> void:
	_dismiss_settings()
	_replay_opening()


func _toggle(key: String) -> void:
	settings[key] = not settings[key]
	_apply_volume()
	_save_settings()


func _reset_settings() -> void:
	settings = DEFAULT_SETTINGS.duplicate()
	volume = DEFAULT_VOLUME
	_apply_volume()
	_save_settings()


func _preview_settings_volume(value: int) -> void:
	var adjusted := clampi(value, 0, 100)
	if adjusted == volume:
		return
	volume = adjusted
	_settings_volume_dirty = true
	_apply_volume()


func _commit_settings_volume() -> void:
	if _settings_volume_dirty:
		_save_settings()


func _apply_volume() -> void:
	# Master gain is applied once by the soundscape buses, including priority WAVs.
	audio.volume_db = WARNING_LEVEL_DB
	for voice in ado_sounds.values():
		voice.volume_db = WARNING_LEVEL_DB + 2.0
	_configure_soundscape(_window_allows_playback())


func _write_settings() -> void:
	var file := ConfigFile.new()
	for entry in settings.keys():
		file.set_value("presentation", entry, settings[entry])
	file.set_value("presentation", "volume", volume)
	file.set_value("presentation", "battle_pace", _battle_pace)
	if DirAccess.make_dir_recursive_absolute(data_dir) != OK or file.save(data_dir.path_join("display.cfg")) != OK:
		notice.text = "本次显示设置已生效，设置文件未能保存。"
	else:
		_settings_volume_dirty = false


func _save_settings() -> void:
	_write_settings()
	_render()


func _load_settings() -> void:
	var file := ConfigFile.new()
	if file.load(data_dir.path_join("display.cfg")) == OK:
		for key in settings.keys():
			var found: Variant = file.get_value("presentation", key, settings[key])
			if found is bool:
				settings[key] = found
		var stored_volume: Variant = file.get_value("presentation", "volume", DEFAULT_VOLUME)
		if stored_volume is int and stored_volume >= 0 and stored_volume <= 100:
			volume = stored_volume
		var stored_pace: Variant = file.get_value("presentation", "battle_pace", 1)
		if stored_pace is int and stored_pace >= 0 and stored_pace < BATTLE_PACES.size():
			_battle_pace = stored_pace


func _input(event: InputEvent) -> void:
	if _cutscene_active():
		if not settings_open and event is InputEventKey and _cutscene.handle_key(event):
			get_viewport().set_input_as_handled()
		return
	if _battle_menu_open and not settings_open:
		return
	if _explore_event_active():
		if _explore_event.handle_key(event):
			get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and _handle_explore_key(event):
		get_viewport().set_input_as_handled()
		return
	if _town_event_active() and not settings_open and confirmation.is_empty():
		if _town_event.handle_key(event):
			get_viewport().set_input_as_handled()
		return
	if _handle_town_guide_key(event):
		get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and _handle_opening_key(event):
		get_viewport().set_input_as_handled()
		return
	if _archive_page != null and _archive_page.visible and event is InputEventKey and event.pressed \
			and event.keycode in [KEY_PAGEUP, KEY_PAGEDOWN]:
		var direction := -1 if event.keycode == KEY_PAGEUP else 1
		_archive_page.scroll.scroll_vertical += direction * int(_archive_page.scroll.size.y * 0.85)
		get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.keycode == KEY_SPACE:
		# The battle playback key must not choose a focused memory response.
		if actions != null and actions.is_visible_in_tree() and actions.has_node(^"AdoMemoryPause"):
			get_viewport().set_input_as_handled()
			return
		if event.pressed and _can_toggle_playback():
			if not event.is_echo():
				_toggle_playback()
			get_viewport().set_input_as_handled()
			return
	if event is InputEventKey and event.is_echo() and (event.is_action("ui_accept") or event.is_action("ui_cancel")):
		get_viewport().set_input_as_handled()
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.double_click \
			and (not _opening_full_bleed or settings_open):
		get_viewport().set_input_as_handled()


func _handle_town_guide_key(event: InputEvent) -> bool:
	if not (event is InputEventKey or event is InputEventJoypadButton) or not _town_full_bleed \
			or settings_open or not _town_guide_applies():
		return false
	if not event.is_pressed() or event.is_echo():
		return true
	if event.is_action_pressed("ui_cancel"):
		if not confirmation.is_empty():
			_cancel_confirmation()
		elif _town_drawer_open:
			_close_town_drawer()
		else:
			_show_settings()
	elif event.is_action_pressed("ui_accept") and not client.busy \
			and is_instance_valid(_town_guide_target_button) and _town_guide_target_button.is_visible_in_tree() \
			and not _town_guide_target_button.disabled:
		_town_guide_target_button.pressed.emit()
	else:
		_town_spotlight.pulse()
	return true


func _handle_opening_key(event: InputEventKey) -> bool:
	if not _opening_full_bleed or settings_open or not event.pressed or event.is_echo():
		return false
	if _opening_intro_active:
		if event.is_action_pressed("ui_accept"):
			_finish_opening_intro()
			return true
		return false
	if event.keycode == KEY_H:
		_opening_action("opening-history-close" if _opening_history_open else "opening-history")
		return true
	if _opening_history_open:
		return false
	if event.keycode == KEY_LEFT:
		if caption_index > 0:
			_turn_caption(-1)
		return true
	if event.keycode == KEY_SPACE:
		_advance_opening()
		return true
	return false


func _unhandled_key_input(event: InputEvent) -> void:
	if _cutscene_active() and not settings_open:
		get_viewport().set_input_as_handled()
		return
	if not event.is_action_pressed("ui_cancel"):
		return
	if settings_open:
		_close_settings()
	elif _battle_menu_open:
		_close_battle_menu()
	elif _opening_intro_active:
		_finish_opening_intro()
	elif _opening_full_bleed:
		if _opening_history_open:
			_opening_action("opening-history-close")
		else:
			_show_settings()
	elif _main_menu and _selecting_slot:
		_close_slots()
	elif _main_menu:
		return
	elif not confirmation.is_empty():
		_cancel_confirmation()
	elif not _book_swap_key.is_empty() and command_buttons.has("book-swap-cancel"):
		_cancel_book_swap()
	elif _explore_full_bleed:
		if _explore_panel.is_empty():
			_explore_hud_action("explore-menu")
		else:
			_explore_hud_action("explore-close")
	elif view.get("phase") == "BATTLE" and view.get("battle_memory", {}).is_empty():
		_open_battle_menu()
	elif _first_expedition_open and command_buttons.has("first-expedition-back"):
		_toggle_first_expedition()
	elif finale_terms_open and command_buttons.has("finale-terms"):
		_toggle_finale_terms()
	elif finale_executor_open and command_buttons.has("finale-executor"):
		_toggle_finale_executor()
	elif not _protection_panel.is_empty() and command_buttons.has(_protection_panel):
		_toggle_protection_panel(_protection_panel)
	elif _protection_archive_open and command_buttons.has("protection-archive"):
		_toggle_protection_archive()
	elif _letter_history_open and command_buttons.has("letter-history"):
		_toggle_letter_history()
	elif _ending_archive_open and command_buttons.has("ending-archive"):
		_toggle_ending_archive()
	elif _letter_open and command_buttons.has("letter-open"):
		_toggle_letter()
	elif not _ordinary_route_profile.is_empty() and command_buttons.has("ordinary-route-picker"):
		_set_ordinary_route_profile("")
	elif books_open and not captions_open and not client.blocked:
		_toggle_books()
	elif _overlook_mat.visible:
		_toggle_overlook()
	elif chapter_history_open and not captions_open and not client.blocked:
		_toggle_chapter_history()
	elif _town_full_bleed:
		if _town_drawer_open:
			_close_town_drawer()
		else:
			_show_settings()
	else:
		return
	get_viewport().set_input_as_handled()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		_returning_to_menu = false
		_quit()


func _return_to_menu() -> void:
	_pending_cutscenes.clear()
	if _cutscene_active():
		_cutscene.finish()
	_returning_to_menu = true
	_quit()


func _quit() -> void:
	if _closing:
		return
	var cancelled_snapshot := false
	if client != null and client.busy:
		cancelled_snapshot = client.cancel_snapshot_for_close()
		if not cancelled_snapshot:
			_close_after_save = true
			notice.text = "等待操作保存后返回主菜单。" if _returning_to_menu else "等待正在提交的操作完成后再退出。"
			notice.show()
			return
	if _settings_volume_dirty:
		_write_settings()
	_closing = true
	if _battle_timer != null:
		_battle_timer.stop()
	var models := Vector2i.ZERO
	if board != null and board.stage != null:
		models = board.stage.stop_background_loading()
	if client != null:
		var has_pending: bool = not client.pending.is_empty()
		var reason := "window_closed"
		if cancelled_snapshot:
			reason = "snapshot_cancelled"
		elif has_pending:
			reason = "pending_preserved"
		elif _close_after_save:
			reason = "after_receipt"
		print("P06 exit version=%d queued=%s pending=%s reason=%s active_models=%d queued_models=%d destination=%s" % [
			int(client.frame.get("state_version", -1)), _close_after_save, has_pending, reason, models.x, models.y,
			"menu" if _returning_to_menu else "desktop"])
	if _returning_to_menu:
		_show_player_menu_after_session.call_deferred()
	else:
		await _soundscape.shutdown()
		get_tree().quit()
