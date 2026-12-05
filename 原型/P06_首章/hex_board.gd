extends Control
signal town_shortcuts_ready

signal cell_selected(cell: Vector2i)
signal deployment_dropped(id: String, cell: Vector2i)
signal deployment_rejected(message: String)
signal deployment_selected(id: String)
signal deployment_withdrawn(id: String)
signal deployment_drop_zone_left
signal battle_actor_selected(id: String)
signal route_site_selected(id: String)
signal explore_walk_requested(cell: Vector2i)
signal explore_interact_requested(site_id: String)
signal explore_arrived
signal explore_pipeline_ready

const ExplorePresentation = preload("res://explore_presentation.gd")
signal terminal_finished
signal overlook_requested()

const OVERLOOK_INSPECTION := "overlook-inspection"
signal town_shortcut_selected(key: String)
signal town_background_pressed

const ShieldStage = preload("res://shield_stage.gd")
const BattleVfx = preload("res://battle_vfx.gd")
const BattleCutin = preload("res://battle_cutin.gd")
const TownGround = preload("res://town_ground.gd")
const TownMark := preload("res://town_mark.gd")
const TownGlow := preload("res://town_landmark_glow.gdshader")
const OverlookGround = preload("res://overlook_ground.gd")
const WetlandBoard = preload("res://wetland_board.gd")
const MirrorCourt = preload("res://mirror_court_board.gd")
const SaltCrossing = preload("res://salt_crossing_board.gd")
const ForgeCrossing = preload("res://forge_crossing_board.gd")
const CitadelRing = preload("res://citadel_ring_board.gd")
const DualFlankRegional = preload("res://dual_flank_regional_art.gd")
const MIRROR_COVER_PROPS := {"LOW_OBSTACLE": "mirror-plinth", "HIGH_OBSTACLE": "mirror-stele"}
const SALT_TERRAIN_PROPS := {"LOW_OBSTACLE": "salt-bollard", "HIGH_GROUND": "salt-dais"}
const RG04_LAKESHORE_ART := "res://assets/salt_crossing/rg04_lakeshore_ink.png"
const RG04_LAKESHORE_BOARDS := ["SALT_CROSSING", "DRY_ISLAND", "MIRROR_COURT", "OPEN"]
const FORGE_TERRAIN_PROPS := {
	"HIGH_OBSTACLE": "forge-pillar", "LOW_OBSTACLE": "forge-anvil", "HIGH_GROUND": "forge-gantry",
}
const ORDINARY_FIELDS := {
	"RG03": {
		"art": MirrorCourt.FIELD_ART, "horizon": 0.37, "floor": Rect2(0.28, 0.38, 0.46, 0.40),
		"cover": MIRROR_COVER_PROPS, "edge": "mirror-lantern",
	},
	"RG05": {
		"art": ForgeCrossing.FIELD_ART, "horizon": 0.36, "floor": Rect2(0.28, 0.37, 0.46, 0.41),
		"cover": {"HIGH_OBSTACLE": "forge-pillar", "LOW_OBSTACLE": "forge-anvil"}, "edge": "forge-anvil",
	},
	"RG06": {
		"art": "res://assets/dual_flank/rg06_mist_edge_ink.png", "horizon": 0.29, "floor": Rect2(0.38, 0.29, 0.25, 0.11),
		"cover": {"HIGH_OBSTACLE": "fortress-rubble", "LOW_OBSTACLE": "mirror-plinth"}, "edge": "SM_RG01_PatrolStone.glb",
	},
	"RG08": {
		"art": "res://assets/dual_flank/rg08_ash_road_ink.png", "horizon": 0.29, "floor": Rect2(0.38, 0.29, 0.25, 0.11),
		"cover": {"HIGH_OBSTACLE": "forge-pillar", "LOW_OBSTACLE": "forge-anvil"}, "edge": "fortress-rubble",
	},
}
const FORTRESS_COURT_ART := {
	"B1": "res://assets/fortress/watch_ink_court.png",
	"B2": "res://assets/fortress/flank_ink_court.png",
	"G": "res://assets/fortress/keep_ink_court.png",
	"L": "res://assets/fortress/trench_ink_court.png",
}
const GRAY_OAK_FIELD_ART := {
	"A": "res://assets/gray_oak/approach_ink_field.png",
	"G": "res://assets/gray_oak/rootmouth_ink_field.png",
}
const GRAY_OAK_ROUTE_FIELDS := {
	"B1": "res://assets/gray_oak/shallow_bay_ink.png",
	"B2": "res://assets/gray_oak/north_gap_ink.png",
	"G": "res://assets/gray_oak/watchtower_gate_ink.png",
}
const TOWN_YARD_ART := "res://assets/town/muster_yard_ink.png"
const TRANSFER_YARD_ART := "res://assets/town/transfer_yard_ink.png"
const WETLAND_FIELD_ART := {
	"B1": "res://assets/wetland/dry_island_ink.png",
	"B2": "res://assets/wetland/tidal_yard_ink.png",
	"G": "res://assets/wetland/north_levee_ink.png",
}
const REGION_ROUTE_ART := {
	"RG01": "res://assets/gray_oak/route_ink_map.png",
	"RG02": "res://assets/fortress/route_ink_map.png",
	"RG07": "res://assets/wetland/route_ink_map.png",
}
var map_data: Dictionary = {}
var slice: Dictionary = {}
var danger: Dictionary = {}
var font: Font
var coordinate_map: Dictionary = {}
var selected_id := ""
var battle_focus_id := ""
var contact_enemy_id := ""
var _contact_dock_ratio := 0.0
var impacts: Dictionary = {}
var impact_font_size := 15
var show_models := true
var show_spear := true
var stage: Control
var battle_vfx: BattleVfx
var cutin: BattleCutin
var skill_cutins := true:
	set(value):
		skill_cutins = value
		_update_battle_effects_mode()
var _battle_effects_visible := false
var _scale := 24.0
var _center := Vector2.ZERO
var _presentation: Dictionary = {}
var _layout_cells: Array = []
var _layout_size := Vector2(-1, -1)
var _layout_sideways := false
var _layout_town_yard := false
var _layout_deployment := false
var _overlook_width := 0.0
var _overlook_art: Texture2D
var _terrain: Control
var _units: Control
var _unit_labels: Node2D
var _overlay: Control
var _contact_badges: Dictionary = {}
var _danger_cells: Dictionary = {}
var _danger_areas: Array[Dictionary] = []
var _drawn_warning_keys: Array[Dictionary] = []
var _drawn_weak_points: Array[Dictionary] = []
var _drawn_impacts: Array[Dictionary] = []
const AnnotationLayout := preload("res://battle_annotation_layout.gd")
var _pressed_battle_actor := ""
var _field_art: Texture2D
var _mirror_court := false
var _salt_crossing := false
var _rg04_lakeshore := false
var _forge_crossing := false
var _citadel_ring := false
var _ordinary_field := false
var _route_art: Texture2D
var _prepared_field_art := ""
var _art_pending: Dictionary = {}
var _art_cache: Dictionary = {}
var field_art_timings: Array[Dictionary] = []
var _unit_markers: Dictionary = {}
var unit_marker_draws := 0
var unit_label_draws := 0
var _badge_widths := {14: {}, 15: {}, 19: {}}
var _show_deployment := false
var deployment_open := false:
	set(value):
		deployment_open = value
		if not value:
			cancel_deployment_drag()
var deployment_target: Callable
var town_inspection := false
var reserve_zone: PanelContainer
var _reserve_label: Label
var _reserve_style: StyleBoxFlat
var _drop_cell := Vector2i(999, 999)
var _drop_allowed := false
var _battle_hover_cell := Vector2i(999, 999)
var _deploy_hover_cell := Vector2i(999, 999)
var _drag_label: Label
var _deployment_drag: Variant = null
var _discard_drag_release := false
var _pointer := Vector2.ZERO
var _terrain_state: Array = []
var _battle_mode := false
var _gray_oak_field := false
var _sideways := false
var _town := true
var _town_yard := false
var _town_landmarks: Dictionary = {}
var _town_shortcuts: Dictionary = {}
var _town_buttons: Dictionary = {}
var _town_full_bleed := false
var _town_large := false
var _town_mark_font: Font
var _town_glow: TextureRect
var _last_battle_map: Dictionary = {}
var _last_live_battle := ""
var _terminal_version := -1
var _version := -1
var _hold: Tween
var _motion_reduced := false
var _restore_pose := false
var _geometry_refresh_pending := false
var _paused := false
const NO_CELL := Vector2i(999, 999)
const EXPLORE_RADIUS := 32
const EXPLORE_SURFACE := preload("res://explore_terrain.gdshader")
const EXPLORE_ATMOSPHERE := preload("res://explore_atmosphere.gdshader")
const EXPLORE_PAINT := "res://assets/gray_oak/approach_ink_field.png"
const EXPLORE_LANDMARKS := {
	"I": "SM_RG01_PatrolStone.glb", "A": "SM_Fence_TiltedEnd.glb",
	"B_MATERIAL": "explore-material-cache", "G": "SM_Root_Forked.glb", "X": "SM_RG01_PatrolStone.glb",
}
const EXPLORE_GROUND := {
	"GROUND": Color("826747"), "SHALLOW_WATER": Color("365455"),
	"LOW_OBSTACLE": Color("5b5340"), "HIGH_OBSTACLE": Color("39443b"),
	"HIGH_GROUND": Color("897555"), "ROAD": Color("897150"),
}

var _explore_enabled := false
var _explore_walk_mode := false
var _explore_event_active := false
var _explore_accept_input := false
var _camera_world_pos := Vector2.ZERO
var _explore_lead := Vector2.ZERO
var _explore_origin := Vector2.ZERO
var _explore_region := ""
var _explore_steps := -1
var _explore_rows: Array = []
var _explore_cells: Dictionary = {}
var _explore_lit: Dictionary = {}
var _explore_trail: Array[Vector2i] = []
var _explore_hover := NO_CELL
var _explore_hover_site := ""
var _explore_hover_dirty := true
var _explore_marks: Dictionary = {}
var _explore_click := false
var _explore_pointer := Vector2.ZERO
var _explore_pointer_inside := false
var _explore_surface: ShaderMaterial
var _soil_brush: GradientTexture2D
var _forest_brush: GradientTexture2D
var _foot_brush: GradientTexture2D
var _explore_fringe: Array[Vector2] = []
var _explore_fog: Array[Vector2] = []
var _explore_trees: Array[Dictionary] = []
var _explore_next_axis := Vector2.ZERO
var _lantern_brush: GradientTexture2D
var _explore_atmo_rect: ColorRect
var _explore_atmo_mat: ShaderMaterial
var _explore_clock := 0.0
var _explore_dust: Array[Dictionary] = []
var _explore_dust_origin := Vector2.INF

var _route_input := false
var _route_hover := ""
var _route_press := ""

const TEXT := Color("e9dbc0")
const MUTED := Color("b7a284")
const ACCENT := Color("e7bd75")
const DANGER := Color("f6a073")
const StaticCanvasBatch = preload("res://static_canvas_batch.gd")

const WATER_TERRAIN_STYLES := {
	"SHALLOW_WATER": {"surface": Color("82947e"), "ripple": Color("d2c5a0"), "label": "浅水"},
	"DEEP_WATER": {"surface": Color("405e6b"), "ripple": Color("8aa3a5"), "label": "深水"},
	"FIXED_BRIDGE": {"surface": Color("a3815f"), "label": "木桥"},
}
const HEX_VERTICES := [Vector2i(0, 2), Vector2i(-1, 1), Vector2i(-1, -1),
	Vector2i(0, -2), Vector2i(1, -1), Vector2i(1, 1)]
const HEX_NEIGHBORS := [Vector2i(-1, 1), Vector2i(-1, 0), Vector2i(0, -1),
	Vector2i(1, -1), Vector2i(1, 0), Vector2i(0, 1)]
const TOWN_SHORTCUT_HEIGHTS := {"commission": 2.0, "muster": 1.72, "store": 1.72, "departure-gate": 1.92}
const GRAY_OAK_LANDMARKS := {
	"B_SUPPORT": "SM_RG01_SupportLedger.glb",
	"C": "SM_RG01_RestBench.glb",
	"D": "SM_RG01_PatrolStone.glb"
}
const GRAY_OAK_FOOTPRINTS := {
	"battle-wall": Vector2(1.08, 0.20), "battle-fence": Vector2(1.02, 0.16), "battle-root": Vector2(0.80, 0.18)
}
const GRAY_OAK_PROP_POINTS := {
	"A": {"wall": Vector2(0.19, 0.32), "fence": Vector2(0.62, 0.32), "root": Vector2(0.91, 0.35)},
	"G": {"wall": Vector2(0.19, 0.39), "fence": Vector2(0.61, 0.39), "root": Vector2(0.90, 0.41)},
}
const SITE_LABELS := {"I": "入口", "A": "林道", "B_SUPPORT": "护运", "B_MATERIAL": "材料",
	"C": "歇脚", "D": "远眺", "G": "根口", "X": "归路"}
const FORTRESS_LANDMARKS := {
	"I": "fortress-camp", "B1": "fortress-watch", "S": "fortress-aid",
	"B2": "fortress-palisade", "G": "fortress-gate", "X": "fortress-exit",
	"A": "fortress-ledger-post", "B": "fortress-padding-shed", "C": "fortress-recovery-wall",
	"D": "fortress-shift-door", "L": "fortress-ditch-rampart"
}
const FORTRESS_LABEL_OFFSETS := {"B": Vector2(10, 19), "D": Vector2(-76, -17)}
const FORTRESS_BROKEN_RAMPART: Array[Vector2] = [
	Vector2(0.017, 0.204), Vector2(0.093, 0.196), Vector2(0.111, 0.144), Vector2(0.139, 0.144),
	Vector2(0.150, 0.120), Vector2(0.178, 0.126), Vector2(0.188, 0.160), Vector2(0.211, 0.163),
	Vector2(0.227, 0.202), Vector2(0.298, 0.204), Vector2(0.321, 0.223), Vector2(0.411, 0.237),
	Vector2(0.541, 0.232), Vector2(0.573, 0.211), Vector2(0.612, 0.202), Vector2(0.651, 0.174),
	Vector2(0.691, 0.180), Vector2(0.709, 0.139), Vector2(0.730, 0.171), Vector2(0.763, 0.170),
	Vector2(0.777, 0.200), Vector2(0.811, 0.192), Vector2(0.884, 0.233), Vector2(0.983, 0.223),
	Vector2(0.983, 0.343), Vector2(0.017, 0.343),
]
const GRAY_OAK_CANOPIES := [
	[Vector2(0, 0.33), Vector2(0.09, 0.26), Vector2(0.16, 0.32), Vector2(0.23, 0.38),
		Vector2(0.31, 0.33), Vector2(0.38, 0.41), Vector2(0.47, 0.50), Vector2(0.57, 0.46),
		Vector2(0.66, 0.40), Vector2(0.73, 0.42), Vector2(0.84, 0.27), Vector2(0.91, 0.30), Vector2(1, 0.40)],
	[Vector2(0, 0.58), Vector2(0.059, 0.43), Vector2(0.12, 0.48), Vector2(0.18, 0.40),
		Vector2(0.23, 0.53), Vector2(0.31, 0.58), Vector2(0.39, 0.70), Vector2(0.50, 0.77),
		Vector2(0.62, 0.71), Vector2(0.69, 0.59), Vector2(0.77, 0.52), Vector2(0.86, 0.54),
		Vector2(0.93, 0.45), Vector2(1, 0.52)],
]
const EXPLORE_TREE_PROFILES := [Vector2(1.26, 0.80), Vector2(0.98, 1.06), Vector2(0.78, 1.36)]
const GRAY_OAK_SILHOUETTE := [
	Vector2(-0.13, 0), Vector2(-0.16, -0.32), Vector2(-0.31, -0.47), Vector2(-0.57, -0.51),
	Vector2(-0.73, -0.66), Vector2(-0.62, -0.82), Vector2(-0.45, -0.83), Vector2(-0.34, -0.95),
	Vector2(-0.13, -0.92), Vector2(0.08, -1.0), Vector2(0.28, -0.89), Vector2(0.49, -0.87),
	Vector2(0.69, -0.72), Vector2(0.65, -0.56), Vector2(0.41, -0.49), Vector2(0.22, -0.50),
	Vector2(0.07, -0.33), Vector2(0.12, 0),
]
const EXPLORE_TREE_SILHOUETTES := [
	GRAY_OAK_SILHOUETTE,
	[
		Vector2(-0.10, 0), Vector2(-0.13, -0.28), Vector2(-0.42, -0.38), Vector2(-0.52, -0.56),
		Vector2(-0.38, -0.68), Vector2(-0.44, -0.82), Vector2(-0.22, -0.94), Vector2(0.02, -1.05),
		Vector2(0.24, -0.91), Vector2(0.42, -0.78), Vector2(0.35, -0.64), Vector2(0.50, -0.51),
		Vector2(0.36, -0.35), Vector2(0.11, -0.26), Vector2(0.10, 0),
	],
	[
		Vector2(-0.15, 0), Vector2(-0.19, -0.30), Vector2(-0.55, -0.39), Vector2(-0.82, -0.55),
		Vector2(-0.76, -0.74), Vector2(-0.48, -0.86), Vector2(-0.18, -0.88), Vector2(0.12, -0.93),
		Vector2(0.46, -0.84), Vector2(0.78, -0.69), Vector2(0.80, -0.51), Vector2(0.51, -0.38),
		Vector2(0.18, -0.31), Vector2(0.14, 0),
	],
]


func update_board(presentation: Dictionary, member_id: String, version: int, reduced: bool, paused: bool,
	show_deployment: bool) -> void:
	if version != _version:
		cancel_deployment_drag()
		_pressed_battle_actor = ""
	_presentation = presentation
	selected_id = member_id
	_version = version
	_show_deployment = show_deployment
	_restore_pose = _restore_pose or _motion_reduced != reduced
	_motion_reduced = reduced
	var pause_changed := _paused != paused
	_paused = paused
	stage.reduced = reduced
	stage.set_paused(paused)
	if pause_changed and _hold != null and _hold.is_valid():
		if paused:
			_hold.pause()
		else:
			_hold.play()
	_refresh()


func _ready() -> void:
	_terrain = Control.new()
	_terrain.name = "Terrain"
	_terrain.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_terrain.show_behind_parent = true
	add_child(_terrain)
	_terrain.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_terrain.draw.connect(_draw_terrain)
	_units = Control.new()
	_units.name = "UnitMarkers"
	_units.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_units)
	stage = ShieldStage.new()
	stage.enabled = show_models
	stage.show_spear = show_spear
	add_child(stage)
	stage.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	stage.geometry_ready.connect(_queue_geometry_refresh)
	stage.explore_pose.connect(_update_explore_camera)
	stage.explore_arrived.connect(func() -> void: explore_arrived.emit())
	stage.explore_pipeline_ready.connect(func() -> void: explore_pipeline_ready.emit())
	stage.window_visibility_changed.connect(_battle_window_visibility_changed)
	battle_vfx = BattleVfx.new()
	battle_vfx.name = "BattleVfx"
	battle_vfx.configure(_battle_vfx_point, stage.battle_actor_center, stage.set_battle_hit_holds)
	add_child(battle_vfx)
	cutin = BattleCutin.new()
	cutin.name = "BattleCutin"
	add_child(cutin)
	cutin.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_soil_brush = _explore_radial(Color.WHITE, Color("ffffff00"), true)
	_foot_brush = _explore_radial(Color("17150ed4"), Color("17150e00"))
	_forest_brush = _explore_radial(Color("14251cd6"), Color("14251c00"))
	_lantern_brush = _explore_radial(Color("efab5852"), Color("efab5800"))
	set_process(false)
	_unit_labels = Node2D.new()
	_unit_labels.name = "UnitLabels"
	add_child(_unit_labels)
	_explore_atmo_rect = ColorRect.new()
	_explore_atmo_rect.name = "ExploreAtmosphere"
	_explore_atmo_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_explore_atmo_mat = ShaderMaterial.new()
	_explore_atmo_mat.shader = EXPLORE_ATMOSPHERE
	_explore_atmo_rect.material = _explore_atmo_mat
	add_child(_explore_atmo_rect)
	_explore_atmo_rect.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_explore_atmo_rect.hide()
	_overlay = Control.new()
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_overlay)
	_overlay.draw.connect(_draw_overlay)
	_build_reserve_zone()
	for id: String in TOWN_SHORTCUT_HEIGHTS:
		var button := TownMark.new()
		button.pressed.connect(_select_town_shortcut.bind(id))
		button.mouse_entered.connect(_update_town_glow)
		button.mouse_exited.connect(_update_town_glow)
		button.focus_entered.connect(_update_town_glow)
		button.focus_exited.connect(_update_town_glow)
		button.hide()
		_town_buttons[id] = button
		add_child(button)
	mouse_exited.connect(_clear_drop_hint)
	mouse_exited.connect(_clear_route_hover)
	mouse_exited.connect(_clear_explore_hover)
	mouse_exited.connect(_clear_battle_pointer)
	resized.connect(_refresh)
	RenderingServer.frame_pre_draw.connect(_align_unit_markers)


func _queue_geometry_refresh() -> void:
	if not _geometry_refresh_pending:
		_geometry_refresh_pending = true
		_refresh_geometry.call_deferred()


func _refresh_geometry() -> void:
	if _geometry_refresh_pending:
		_refresh()


func _refresh() -> void:
	_geometry_refresh_pending = false
	if not is_inside_tree() or stage == null or not stage.is_inside_tree() \
			or (stage.camera != null and not stage.camera.is_inside_tree()):
		return
	if stage.window_hidden:
		_restore_pose = true
		return
	slice = _presentation.get("slice", {})
	var frame: Variant = slice.get("battle_view")
	var snapshot: Dictionary = frame if frame is Dictionary else {}
	var phase: String = slice.get("phase", "")
	var profile_contact: bool = stage.profile_assets
	var started := Time.get_ticks_usec() if profile_contact else 0
	var projected: Dictionary = _presentation.get("map") if _presentation.get("map") is Dictionary else {}
	if phase == "BATTLE" and projected.is_empty() and not slice.get("rescue_board", []).is_empty():
		projected = {"battle_cells": slice.rescue_board}
	var demon_aftermath: bool = phase == "FINAL_REGROUP" and snapshot.get("encounter") == "BATTLE-DEMON"
	var show_demon_down: bool = not _motion_reduced and not _paused and show_models and stage.actors.has("DEMON-STORY-1")
	if phase == "BATTLE" and not snapshot.is_empty():
		_last_live_battle = snapshot.id
		_last_battle_map = projected
		_terminal_version = -1
	elif not snapshot.is_empty() and snapshot.get("finished", false) and _last_live_battle == snapshot.id:
		_last_live_battle = ""
		if stage.is_ready and (not demon_aftermath or show_demon_down):
			_terminal_version = _version
			if _hold != null and _hold.is_valid():
				_hold.kill()
			_hold = create_tween()
			_hold.tween_interval(0.45 if _motion_reduced else 1.95)
			_hold.tween_callback(_end_terminal)
			if _paused:
				_hold.pause()
	if demon_aftermath and _terminal_version >= 0 and (_terminal_version != _version or not show_demon_down):
		if _hold != null and _hold.is_valid():
			_hold.kill()
		_hold = null
		_terminal_version = -1
	var terminal := _terminal_version >= 0 and _terminal_version == _version
	map_data = _last_battle_map if terminal else projected
	if slice.get("region") == "RG02" and (phase == "EXPLORE" or \
			(phase == "BATTLE" and snapshot.get("encounter") == "BATTLE-MG01")):
		stage.prefetch_ado()
	if stage.battle_id.is_empty():
		var upcoming: Array = snapshot.get("actors", []) if phase == "BATTLE" else map_data.get("enemy_preview", [])
		if phase == "EXPLORE" and slice.get("tutorial_area", false):
			stage.prepare_gray_oak()
		elif not stage.mimic_warmed and upcoming.any(func(actor): return actor.get("kind") == "EN01"):
			stage.prepare_mimic()
		if not stage.echo_warmed and upcoming.any(func(actor): return actor.get("kind") == "EN06"):
			stage.prepare_creature("EN06")
		if not stage.wasp_warmed and upcoming.any(func(actor): return actor.get("kind") == "EN03"):
			stage.prepare_creature("EN03")
		if not stage.skeletons_warmed and upcoming.any(func(actor): return actor.get("kind") in ["EN21", "EN22"]):
			stage.prepare_skeletons()
	if phase == "TOWN":
		for member in slice.get("party", []):
			if member.unit_id == "M01":
				stage.prepare_spear()
				break
	var layout_started := Time.get_ticks_usec() if profile_contact else 0
	danger = _presentation.get("danger") if _presentation.get("danger") is Dictionary else {}
	if terminal:
		slice = slice.duplicate()
		slice["actors"] = snapshot.actors
	_town = map_data.is_empty()
	_town_yard = _town and phase in ["TOWN", "RETURNED", "FAILED", "FIN_C"]
	_battle_mode = terminal or phase == "BATTLE" or slice.get("route", {}).get("contact_pending", false)
	_ordinary_field = false
	if _explore_enabled and phase == "EXPLORE" and not _battle_mode and map_data.has("position"):
		_present_battle_effects({})
		_refresh_explore(projected)
		return
	if _explore_walk_mode:
		_explore_walk_mode = false
		_explore_region = ""
		_explore_rows.clear()
		_explore_cells.clear()
		_explore_fringe.clear()
		_explore_fog.clear()
		_explore_trees.clear()
		_explore_next_axis = Vector2.ZERO
		_explore_marks.clear()
		_explore_dust.clear()
		_explore_dust_origin = Vector2.INF
		if is_instance_valid(_explore_atmo_rect):
			_explore_atmo_rect.hide()
		_terrain.material = null
		_clear_explore_hover()
		_layout_size = Vector2(-1, -1)
		stage.clear_explore_party()
		set_process(false)
	_gray_oak_field = _battle_mode and not _town and slice.get("tutorial_return", false)
	var route_path: String = REGION_ROUTE_ART.get(slice.get("region"), "")
	if _route_art != null and (_town or _route_art.resource_path != route_path):
		_route_art = null
	var current_site := str(slice.get("site", ""))
	_rg04_lakeshore = _battle_mode and not _town and slice.get("region") == "RG04" \
		and current_site != "G" and map_data.get("board_id") in RG04_LAKESHORE_BOARDS
	_mirror_court = _battle_mode and not _town and map_data.get("board_id") == MirrorCourt.BOARD_ID \
		and not MirrorCourt.field_art_path(str(slice.get("region", "")), current_site).is_empty()
	_salt_crossing = _battle_mode and not _town and map_data.get("board_id") == SaltCrossing.BOARD_ID \
		and not SaltCrossing.field_art_path(str(slice.get("region", "")), current_site).is_empty()
	_forge_crossing = _battle_mode and not _town and map_data.get("board_id") == ForgeCrossing.BOARD_ID \
		and not ForgeCrossing.field_art_path(str(slice.get("region", "")), current_site).is_empty()
	_citadel_ring = snapshot.get("encounter") in ["BATTLE-DEMON", "BATTLE-ADMIN"] \
		and CitadelRing.is_active({"phase": "BATTLE" if terminal else phase, "map": map_data})
	var art_path := _field_art_path(current_site) if _battle_mode and not _town else ""
	var ordinary_path := _ordinary_field_art(current_site) if _battle_mode and not _town and art_path.is_empty() else ""
	_ordinary_field = not ordinary_path.is_empty()
	if _ordinary_field:
		art_path = ordinary_path
	if _town_yard:
		art_path = TOWN_YARD_ART
	elif not _town and not _battle_mode and phase == "EXPLORE":
		art_path = route_path
	if art_path != (_field_art.resource_path if _field_art != null else ""):
		var prepared_art := _load_site_art(art_path)
		if _art_pending.has(art_path):
			return
		_field_art = prepared_art
		if not route_path.is_empty() and art_path == route_path:
			# Keep the current region's chart across its contact and battle views.
			_route_art = _field_art
	_sideways = _battle_mode or _town_yard
	_layout()
	var overlook_path := OverlookGround.art_path(_root_cleared()) if _overlook_width > 53.0 else ""
	if overlook_path != (_overlook_art.resource_path if _overlook_art != null else ""):
		var prepared_overlook := _load_site_art(overlook_path)
		if _art_pending.has(overlook_path):
			return
		_overlook_art = prepared_overlook
	_layout_danger_cells()
	if _route_input:
		_set_route_hover(_route_at(get_local_mouse_position()))
	elif slice.get("phase") != "BATTLE" or not slice.get("battle_memory", {}).is_empty():
		_clear_battle_pointer()
	if not _show_deployment:
		_deploy_hover_cell = Vector2i(999, 999)
	var terrain_state := [size, _town, _battle_mode, _sideways, art_path, slice.get("region"), slice.get("site"),
		phase == "MISSING_SEARCH", _show_deployment, town_inspection, _gray_oak_field, _layout_cells, _deployment_cells(),
		_overlook_width, overlook_path, impact_font_size, _mirror_court, _salt_crossing, _forge_crossing, _citadel_ring,
		_rg04_lakeshore, _ordinary_field, map_data.get("forge_anchors", [])]
	var terrain_changed := terrain_state != _terrain_state
	var same_ado_field: bool = not terrain_changed and phase == "BATTLE" \
		and snapshot.get("encounter") == "BATTLE-MG01" and snapshot.id == stage.battle_id
	stage.set_geometry(coordinate_map, _scale, _sideways)
	var deployment: Array = slice.get("party", []) if _show_deployment else []
	var enemies: Array = map_data.get("enemy_preview", []) if _show_deployment else []
	_layout_contact_badges(enemies)
	if contact_enemy_id.is_empty() and not stage.contact_occluders.is_empty():
		stage.inspect_contact_enemy("")
	var actors_started := Time.get_ticks_usec() if profile_contact else 0
	var shown_battle := snapshot if phase == "BATTLE" or terminal else {}
	stage.apply(shown_battle, _restore_pose, deployment, enemies)
	_present_battle_effects(shown_battle)
	if not contact_enemy_id.is_empty():
		stage.inspect_contact_enemy(contact_enemy_id)
	reserve_zone.visible = _show_deployment and not _town_full_bleed and _contact_dock_ratio == 0.0
	if reserve_zone.visible:
		var spent := 0
		var reserves := 0
		for member in deployment:
			if member.deployed:
				spent += int(member.cost)
			else:
				reserves += 1
		_reserve_label.text = "部署 %d/%d  ·  预备 %d 人\n拖到这里撤下" % [spent, int(slice.budget.battle), reserves]
	var scenery_started := Time.get_ticks_usec() if profile_contact else 0
	if not same_ado_field:
		if _town_yard:
			_town_landmarks = _town_scenery()
			stage.set_scenery(_town_landmarks)
		elif (_mirror_court or _salt_crossing or _forge_crossing or _citadel_ring) and _field_art != null:
			var previous_props: Array = stage.scenery.keys()
			var props := MIRROR_COVER_PROPS
			var prefix := "mirror"
			if _citadel_ring:
				props = CitadelRing.TERRAIN_PROPS
				prefix = "citadel"
			elif _forge_crossing:
				props = FORGE_TERRAIN_PROPS
				prefix = "forge"
			elif _salt_crossing:
				props = SALT_TERRAIN_PROPS
				prefix = "salt"
			stage.set_scenery(_court_scenery(props, prefix) if show_models else {})
			terrain_changed = terrain_changed or previous_props != stage.scenery.keys()
		elif _rg04_lakeshore:
			stage.set_scenery({})
		elif _ordinary_field:
			var previous_props: Array = stage.scenery.keys()
			stage.set_scenery(_ordinary_field_scenery())
			terrain_changed = terrain_changed or previous_props != stage.scenery.keys()
		elif slice.get("region", "") == "RG02":
			stage.set_scenery(_fortress_scenery())
		else:
			stage.set_scenery(_gray_oak_scenery())
	var markers_started := Time.get_ticks_usec() if profile_contact else 0
	if _town_yard or not _town_shortcuts.is_empty():
		_position_town_shortcuts()
	_restore_pose = false
	if terrain_changed:
		_terrain_state = terrain_state
		_terrain.queue_redraw()
	queue_redraw()
	_sync_unit_markers()
	_overlay.queue_redraw()
	if profile_contact:
		stage.contact_timings.append({"version": _version, "started_usec": started,
			"prepare_usec": layout_started - started, "layout_usec": actors_started - layout_started,
			"actors_usec": scenery_started - actors_started, "scenery_usec": markers_started - scenery_started,
			"markers_usec": Time.get_ticks_usec() - markers_started,
			"models": stage.actors.size(), "markers": _unit_markers.size(),
			"scenery_updates": stage.audit.scenery_updates})


func _align_unit_markers() -> void:
	if stage.battle_id.is_empty() or stage.window_hidden:
		return
	for id in _unit_markers:
		var marker: Dictionary = _unit_markers[id]
		if marker.root == null or not stage.actors.has(id):
			continue
		var position_3d: Vector3 = stage.actors[id].node.global_position
		if marker.root != position_3d:
			marker.root = position_3d
			marker.node.position = stage.foot_pixel(id)
			marker.label.position = marker.node.position


func _end_terminal() -> void:
	_hold = null
	_terminal_version = -1
	_refresh()
	terminal_finished.emit()


func reset_battle_presentation() -> void:
	if _hold != null and _hold.is_valid():
		_hold.kill()
	_hold = null
	_last_live_battle = ""
	_last_battle_map = {}
	_terminal_version = -1
	_present_battle_effects({})
	stage.clear_battle()


func _battle_window_visibility_changed(hidden: bool) -> void:
	_restore_pose = _restore_pose or hidden
	_update_battle_effects_mode()


func _update_battle_effects_mode() -> void:
	if battle_vfx == null or cutin == null:
		return
	battle_vfx.set_presentation_mode(_motion_reduced, _paused, stage.window_hidden)
	cutin.set_enabled(skill_cutins and _battle_effects_visible and not _motion_reduced and not _paused and not stage.window_hidden)


func _present_battle_effects(snapshot: Dictionary) -> void:
	var live := not snapshot.is_empty()
	if _battle_effects_visible and not live:
		cutin.reset()
	_battle_effects_visible = live
	_update_battle_effects_mode()
	stage.set_battle_render_active(live)
	battle_vfx.set_board_scale(_scale)
	battle_vfx.consume(snapshot, _restore_pose, stage.battle_vfx_contacts)
	if live:
		cutin.font = font
		cutin.observe(snapshot, not _restore_pose and not _paused and not stage.window_hidden)


func _battle_vfx_point(cell: Vector2) -> Vector2:
	return _grid(cell.x, cell.y) * _scale + _center


func set_explore_event_active(active: bool) -> void:
	if _explore_event_active == active:
		return
	_explore_event_active = active
	_overlay.queue_redraw()


func set_explore_mode(enabled: bool, accepts_input: bool) -> void:
	_explore_enabled = enabled
	_explore_accept_input = accepts_input
	if not accepts_input:
		_clear_explore_hover()


func set_contact_dock_width(ratio: float) -> void:
	if is_equal_approx(ratio, _contact_dock_ratio):
		return
	_contact_dock_ratio = ratio
	_layout_size = Vector2(-1, -1)
	_terrain_state.clear()


func present_contact_approach(field: Dictionary) -> void:
	# Preserve the ground camera until the last authoritative walk reaches the encounter.
	map_data = field
	_refresh_explore(field)


func _refresh_explore(field: Dictionary) -> void:
	var region := str(slice.get("region", ""))
	var arrival := not _explore_walk_mode or region != _explore_region
	_explore_walk_mode = true
	_explore_region = region
	_sideways = true
	_overlook_width = 0
	reserve_zone.hide()
	_field_art = null
	_contact_badges.clear()
	_scale = clampf(minf(size.x / 24.0, size.y / 14.5), 34.0, 52.0)
	_explore_origin = Vector2(size.x * 0.48, size.y * 0.57)
	var position: Array = field.position
	var here := _grid(float(position[0]), float(position[1]))
	var next_steps := int(field.get("steps", 0))
	var animate := not arrival and next_steps > _explore_steps
	if arrival:
		stage.clear_explore_party()
		if _explore_surface == null:
			_explore_surface = ShaderMaterial.new()
			_explore_surface.shader = EXPLORE_SURFACE
			_explore_surface.set_shader_parameter("field_paint", _load_site_art(EXPLORE_PAINT))
		_terrain.material = _explore_surface
		if is_instance_valid(_explore_atmo_rect):
			_explore_atmo_rect.show()
		_camera_world_pos = here
		_explore_lead = here
		_explore_dust.clear()
		_explore_dust_origin = here
	_explore_steps = next_steps
	var rows: Array = field.get("cells", [])
	if arrival or rows != _explore_rows:
		_explore_rows = rows.duplicate()
		_explore_cells.clear()
		for row: Dictionary in rows:
			_explore_cells[Vector2i(int(row.q), int(row.r))] = row
		_rebuild_explore_fringe()
		_explore_hover_dirty = true
	if animate:
		_explore_hover_dirty = true
	_explore_lit.clear()
	for cell: Array in slice.get("route", {}).get("lit_cells", []):
		_explore_lit[cell_index(cell)] = true
	var path := PackedVector2Array()
	for cell: Array in field.get("last_walk", []):
		path.append(_grid(float(cell[0]), float(cell[1])))
	stage.set_geometry({}, _scale, true)
	stage.apply_explore(here, int(field.get("facing", 0)), path, _scale, _explore_origin, animate, _explore_next_axis)
	if animate:
		_explore_next_axis = Vector2.ZERO
	stage.set_scenery(_explore_scenery())
	_sync_unit_markers()
	_update_explore_camera(_explore_lead)
	set_process(true)


func _update_explore_camera(leader: Vector2) -> void:
	var previous := _explore_lead
	_explore_lead = leader
	if not _motion_reduced and stage.explore_walking():
		if not _explore_dust_origin.is_finite():
			_explore_dust_origin = leader
		elif leader.distance_to(_explore_dust_origin) >= 0.72:
			var step_dir := (leader - previous).normalized() if leader.distance_to(previous) > 0.001 else Vector2.RIGHT
			_spawn_explore_dust(leader, step_dir)
			_explore_dust_origin = leader
	else:
		_explore_dust_origin = leader
	if _motion_reduced or not stage.explore_in_stride():
		_camera_world_pos = leader
	_refresh_explore_projection()


func _spawn_explore_dust(world_foot: Vector2, step_dir: Vector2) -> void:
	var side := step_dir.orthogonal()
	for i in 3:
		var h := _explore_noise(world_foot * 11.3 + Vector2(float(i) * 5.7, _explore_clock * 3.1))
		var spread := (float(i) - 1.0) * 0.14 + (h - 0.5) * 0.08
		_explore_dust.append({
			"world": world_foot - step_dir * 0.10 + side * spread,
			"vel": (-step_dir * (0.28 + h * 0.25) + side * spread * 1.4 + Vector2(0.0, -0.35)),
			"age": 0.0,
			"life": 0.30 + h * 0.14,
			"size": 0.085 + h * 0.065,
		})
	if _explore_dust.size() > 24:
		_explore_dust = _explore_dust.slice(_explore_dust.size() - 24)


func _process(delta: float) -> void:
	if not _explore_walk_mode or _paused or stage.window_hidden:
		return
	var redraw_path := false
	if not _motion_reduced:
		_explore_clock = fmod(_explore_clock + delta, 3600.0)
		if _explore_atmo_mat != null:
			_explore_atmo_mat.set_shader_parameter("clock", _explore_clock)
			_explore_atmo_mat.set_shader_parameter("reduced_motion", 0.0)
	elif _explore_atmo_mat != null:
		_explore_atmo_mat.set_shader_parameter("reduced_motion", 1.0)
	if not _explore_dust.is_empty():
		var alive: Array[Dictionary] = []
		for puff: Dictionary in _explore_dust:
			puff.age = float(puff.age) + delta
			if float(puff.age) < float(puff.life):
				puff.world = Vector2(puff.world) + Vector2(puff.vel) * delta
				alive.append(puff)
		_explore_dust = alive
		redraw_path = true
	if not _camera_world_pos.is_equal_approx(_explore_lead):
		_camera_world_pos = _camera_world_pos.lerp(_explore_lead, 1.0 - exp(-delta * 16.0))
		if _camera_world_pos.distance_squared_to(_explore_lead) < 0.00001:
			_camera_world_pos = _explore_lead
		_refresh_explore_projection()
	elif redraw_path:
		queue_redraw()
	if _explore_accept_input and _explore_pointer_inside and not stage.explore_walking():
		_update_explore_hover(_explore_pointer)


func _refresh_explore_projection() -> void:
	_center = _explore_origin - _camera_world_pos * _scale
	stage.set_explore_camera(_camera_world_pos, _scale)
	var party_px := _explore_lead * _scale + _center
	if _explore_surface != null:
		_explore_surface.set_shader_parameter("ground_origin", _center)
		_explore_surface.set_shader_parameter("field_size", size.max(Vector2.ONE))
		_explore_surface.set_shader_parameter("party_screen", party_px)
	if _explore_atmo_mat != null:
		_explore_atmo_mat.set_shader_parameter("field_size", size.max(Vector2.ONE))
		_explore_atmo_mat.set_shader_parameter("party_screen", party_px)
		_explore_atmo_mat.set_shader_parameter("world_offset", _center)
		_explore_atmo_mat.set_shader_parameter("reduced_motion", 1.0 if _motion_reduced else 0.0)
	_terrain.queue_redraw()
	queue_redraw()
	_overlay.queue_redraw()


func _explore_scenery() -> Dictionary:
	var props := {}
	if not show_models:
		return props
	var fortress := _explore_region == "RG02"
	for entry: Dictionary in map_data.get("objects", []):
		if not entry.get("visible", false):
			continue
		var asset: String = FORTRESS_LANDMARKS.get(entry.id, "") if fortress else GRAY_OAK_LANDMARKS.get(entry.id, EXPLORE_LANDMARKS.get(entry.id, ""))
		if asset.is_empty():
			asset = "SM_RG01_PatrolStone.glb"
		var at := _explore_origin + _grid(entry.position[0], entry.position[1]) * _scale
		# Set the prop on the far edge of its hex so the party can approach the marker.
		var offset := Vector2(0.34, -0.29) if asset == "explore-material-cache" else Vector2(0.0, -0.27)
		props[entry.id] = _field_prop(asset, at + offset * _scale, 0.24, 0.88)
	return props


func _explore_radial(center: Color, edge: Color, joined := false) -> GradientTexture2D:
	var stops := Gradient.new()
	stops.offsets = PackedFloat32Array([0.0, 0.58, 0.82, 1.0] if joined else [0.0, 0.37, 0.72, 1.0])
	stops.colors = PackedColorArray([center, center.lerp(edge, 0.03 if joined else 0.16),
		center.lerp(edge, 0.51 if joined else 0.66), edge])
	var brush := GradientTexture2D.new()
	brush.gradient = stops
	brush.width = 64
	brush.height = 64
	brush.fill = GradientTexture2D.FILL_RADIAL
	brush.fill_from = Vector2(0.5, 0.5)
	brush.fill_to = Vector2(1.0, 0.5)
	return brush


func _rebuild_explore_fringe() -> void:
	_explore_fringe.clear()
	_explore_fog.clear()
	_explore_trees.clear()
	var fog_edges := {}
	var canopies := {}
	for cell: Vector2i in _explore_cells:
		var row: Dictionary = _explore_cells[cell]
		if not row.visible or not row.walkable:
			continue
		var base := _grid(cell.x, cell.y)
		for offset: Vector2i in HEX_NEIGHBORS:
			var beside := cell + offset
			var edge: Dictionary = _explore_cells.get(beside, {})
			var outward := _grid(offset.x, offset.y)
			if edge.get("walkable", false):
				if not edge.visible:
					fog_edges[beside] = base + outward * 0.64
				continue
			var noise := _explore_noise(Vector2(beside))
			_explore_fringe.append(base + outward * (0.55 + 0.10 * noise)
				+ outward.orthogonal() * (noise - 0.48) * 0.32)
			# Push the downhill trunks farther out so their crowns leave the lane readable.
			var stem := cell + (3 if outward.y > 0.1 else 2) * offset
			if not canopies.has(stem) and not _explore_cells.get(stem, {}).get("walkable", false) \
					and _explore_noise(Vector2(stem)) > 0.49:
				var seed := Vector2(stem)
				var shape := _explore_noise(seed + Vector2(19.7, -8.4))
				var offset_x := _explore_noise(seed + Vector2(-2.1, 16.2)) - 0.5
				var offset_y := _explore_noise(seed + Vector2(8.6, 3.7)) - 0.5
				var foot := _grid(stem.x, stem.y) + Vector2(offset_x * 1.36, offset_y * 0.94)
				canopies[stem] = {"foot": foot, "noise": shape,
					"profile": EXPLORE_TREE_PROFILES[int(shape * EXPLORE_TREE_PROFILES.size())]}
	_explore_fog.assign(fog_edges.values())
	_explore_trees.assign(canopies.values())
	_explore_trees.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.foot.y < b.foot.y)


static func _explore_noise(p: Vector2) -> float:
	return fposmod(sin(p.dot(Vector2(13.137, 71.731))) * 43758.5453, 1.0)


func _draw_explore_ground() -> void:
	var screen := Rect2(Vector2.ZERO, size)
	_terrain.draw_rect(screen, Color("19251d"))
	var area := screen.grow(_scale * 3.4)
	for on_screen: bool in [false, true]:
		for cell: Vector2i in _explore_cells:
			var row: Dictionary = _explore_cells[cell]
			if bool(row.visible) != on_screen:
				continue
			var at := _explore_point(cell)
			if not area.has_point(at):
				continue
			var noise := _explore_noise(Vector2(cell))
			var tint: Color = EXPLORE_GROUND.get(row.terrain_id, Color("766750"))
			if not row.walkable:
				tint = Color("344234").lerp(tint, 0.43)
			tint = tint.lerp(Color("a69364"), noise * 0.07)
			if _explore_lit.has(cell):
				tint = tint.lerp(Color("ca8e4a"), 0.30)
			var shaping := Vector2((noise - 0.5) * 0.24, (noise - 0.5) * 0.15)
			var feather := Vector2(1.31 + 0.11 * noise, 0.94 + 0.11 * noise)
			if on_screen:
				_explore_stain(_terrain, _soil_brush, at + shaping * _scale, feather * _scale, tint)
			elif row.walkable:
				_explore_stain(_terrain, _soil_brush, at, feather * 1.27 * _scale,
					Color(tint.lerp(Color("25382b"), 0.72), 0.66))

	for point: Vector2 in _explore_fringe:
		var at := point * _scale + _center
		if area.has_point(at):
			_draw_explore_shoulder(at, _explore_noise(point))
	for cell: Vector2i in _explore_cells:
		var row: Dictionary = _explore_cells[cell]
		var at := _explore_point(cell)
		if row.visible and area.has_point(at):
			_explore_ground_marks(row, at, cell)
	for point: Vector2 in _explore_fog:
		var at := point * _scale + _center
		if area.has_point(at):
			_explore_stain(_terrain, _forest_brush, at, Vector2(2.65, 1.52) * _scale, Color("deebdb88"))
	_draw_explore_canopies(_terrain, false)
	for entry: Dictionary in map_data.get("objects", []):
		if entry.get("lamp") is Dictionary and entry.get("visible", false):
			_explore_stain(_terrain, _lantern_brush, _point(entry.position), Vector2(3.0, 1.9) * _scale)


func _explore_stain(canvas: CanvasItem, brush: Texture2D, at: Vector2, radii: Vector2, tint := Color.WHITE) -> void:
	canvas.draw_texture_rect(brush, Rect2(at - radii, radii * 2.0), false, tint)


func _draw_explore_shoulder(at: Vector2, noise: float) -> void:
	var px := _scale
	var jitter := Vector2((fposmod(noise * 7.13, 1.0) - 0.5) * 0.34, (fposmod(noise * 13.37, 1.0) - 0.5) * 0.22) * px
	var base := at + jitter
	_explore_stain(_terrain, _soil_brush, base, Vector2(0.68 + noise * 0.28, 0.42 + noise * 0.18) * px,
		Color("344631c0").lerp(Color("5d573ec4"), noise))
	if noise < 0.34:
		# Scattered mossy pebble straddling road edge
		var r := lerpf(0.10, 0.19, noise * 2.8) * px
		var stone := PackedVector2Array([
			base + Vector2(-r, r * 0.2), base + Vector2(-r * 0.4, -r * 0.65),
			base + Vector2(r * 0.55, -r * 0.55), base + Vector2(r * 0.95, r * 0.15),
			base + Vector2(r * 0.2, r * 0.48),
		])
		_terrain.draw_colored_polygon(stone, Color("575948aa"))
		_terrain.draw_polyline(PackedVector2Array([stone[0], stone[1], stone[2]]), Color("8c8c6c78"), 1.0, true)
	elif noise < 0.66:
		# Low dark shrub tuft
		var sr := lerpf(0.16, 0.28, (noise - 0.34) * 3.0) * px
		_explore_stain(_terrain, _soil_brush, base + Vector2(0.0, -sr * 0.15), Vector2(sr * 1.35, sr * 0.72), Color("2b3d2bc6"))
		_explore_stain(_terrain, _soil_brush, base + Vector2(-sr * 0.3, -sr * 0.32), Vector2(sr * 0.72, sr * 0.45), Color("4f5d3e8f"))
	else:
		# Irregular grass blades
		for index in 2:
			var p := base + Vector2((fposmod(noise * 5.17 + index * 0.619, 1.0) - 0.5) * 0.52,
				(fposmod(noise * 9.1 + index * 0.412, 1.0) - 0.45) * 0.24) * px
			var lift := (0.07 + 0.11 * fposmod(noise + index * 0.43, 1.0)) * px
			var lean_x := lerpf(-0.55, 0.55, fposmod(noise * 11.7 + index * 0.5, 1.0))
			_terrain.draw_line(p, p + Vector2(lift * lean_x, -lift), Color("8f895978"), 1.1, true)


func _explore_ground_marks(row: Dictionary, at: Vector2, cell: Vector2i) -> void:
	var seed := Vector2(cell)
	var noise := _explore_noise(seed + Vector2(27.1, 4.3))
	var px := _scale
	var displaced := at + Vector2(noise - 0.55, 0.42 - noise * 0.69) * px * 0.53
	if row.terrain_id == "SHALLOW_WATER":
		for index in 3:
			var start := displaced + Vector2(noise * 0.30 - 0.42, (index - 1) * 0.16) * px
			_terrain.draw_line(start, start + Vector2(0.27 + noise * 0.43, 0) * px, Color("92b2a157"), 1.15, true)
	elif row.terrain_id in ["LOW_OBSTACLE", "HIGH_OBSTACLE"]:
		if noise < 0.58:
			return
		var height := 0.38 if row.terrain_id == "HIGH_OBSTACLE" else 0.21
		var rock := PackedVector2Array([Vector2(-0.30, 0.11), Vector2(-0.54, -0.09), Vector2(-0.14, -height),
			Vector2(0.23, -height * 0.78), Vector2(0.47, 0.02), Vector2(0.18, 0.21)])
		for index in rock.size():
			rock[index] = displaced + rock[index] * px * (0.83 + 0.35 * noise)
		_terrain.draw_colored_polygon(rock, Color("424638a8"))
		_terrain.draw_colored_polygon(PackedVector2Array([rock[0], rock[1], rock[2], rock[3], displaced]),
			Color("82836a72"))
	elif row.walkable and noise < 0.33:
		var scatter := Vector2(_explore_noise(seed + Vector2(-6.3, 4.1)),
			_explore_noise(seed + Vector2(10.7, 9.9)))
		var center := at + (scatter - Vector2(0.5, 0.5)) * px * 0.9
		var shape := _explore_noise(seed + Vector2(5.6, -18.4))
		var variation := _explore_noise(seed + Vector2(-15.6, -7.8))
		var extent := px * lerpf(0.06, 0.18, variation)
		var tilt := lerpf(-0.72, 0.72, scatter.x)
		if shape < 0.44:
			for index in 3:
				var root := center + Vector2((index - 1) * extent * 0.36, 0.0)
				var tip := Vector2.UP.rotated(tilt + (index - 1) * 0.37) * extent * (1.0 - absi(index - 1) * 0.25)
				_terrain.draw_line(root, root + tip, Color("9c9b687f"), 1.0, true)
		elif shape < 0.73:
			var stone := PackedVector2Array()
			for vertex in [Vector2(-0.68, 0.12), Vector2(-0.24, -0.42), Vector2(0.31, -0.41),
					Vector2(0.66, 0.08), Vector2(0.25, 0.27), Vector2(-0.41, 0.29)]:
				stone.append(center + vertex.rotated(tilt) * extent)
			_terrain.draw_colored_polygon(stone, Color("aba2878c"))
			_terrain.draw_polyline(PackedVector2Array([stone[0], stone[1], stone[2]]),
				Color("d1c09d78"), 1.0, true)
		else:
			for index in 2:
				var pivot := center + Vector2(index * 0.8, index * 0.42).rotated(tilt) * extent
				_terrain.draw_line(pivot, pivot + Vector2(0.60, -0.11).rotated(tilt + index * 0.3) * extent,
					Color("b8915a92"), 1.2, true)


func _draw_explore_canopies(canvas: CanvasItem, foreground: bool) -> void:
	var area := Rect2(Vector2.ZERO, size).grow(_scale * 4.0)
	var foot := _explore_lead * _scale + _center
	var body := Rect2(foot - Vector2(0.33, 1.53) * _scale, Vector2(0.66, 1.62) * _scale)
	for tree: Dictionary in _explore_trees:
		var at: Vector2 = tree.foot * _scale + _center
		if not area.has_point(at) or (at.y > foot.y + _scale * 0.25) != foreground:
			continue
		var noise: float = tree.noise
		var profile: Vector2 = tree.profile
		var height := _scale * lerpf(2.55, 3.2, noise) * profile.x
		var width := profile.y
		var canopy := Rect2(at - Vector2(0.71 * width, 1.04) * height,
			Vector2(1.42 * width, 1.10) * height)
		var fade := 0.22 if foreground and canopy.intersects(body) else 1.0
		_draw_forest_silhouette(canvas, at, height, width, noise, fade)


func _draw_forest_silhouette(canvas: CanvasItem, at: Vector2, height: float, width: float,
		noise: float, alpha: float) -> void:
	var lean := Vector2((noise - 0.52) * -0.27, 0.0) * height
	var trunk_alpha := alpha * 0.35 if alpha < 0.99 else alpha
	_explore_stain(canvas, _forest_brush, at, Vector2(0.72 * width, 0.29) * height, Color(1, 1, 1, trunk_alpha))
	var trunk := PackedVector2Array([at + Vector2(-7, 3), at + Vector2(-3, -20),
		at + Vector2(-0.04, -0.77) * height + lean, at + Vector2(0.03, -0.78) * height + lean,
		at + Vector2(6, -16), at + Vector2(17, 5)])
	canvas.draw_colored_polygon(trunk, Color(Color("3b382a"), trunk_alpha))
	if alpha >= 0.99:
		canvas.draw_line(at + Vector2(-2, 3), at + Vector2(-0.02, -0.67) * height + lean,
			Color(Color("85704a"), 0.52), 2.0, true)
	var silhouette: Array = EXPLORE_TREE_SILHOUETTES[int(fposmod(noise * 9.3, 1.0) * EXPLORE_TREE_SILHOUETTES.size())]
	# Three overlapping paint layers preserve the requested opacity for the whole crown.
	var crown_alpha := 1.0 - pow(1.0 - alpha, 1.0 / 3.0)
	for layer in 3:
		var crown := PackedVector2Array()
		var spread := 0.77 - layer * 0.135
		var lift := Vector2(0.08 * (layer - 1) + noise * 0.12, -0.14 - 0.062 * layer) * height
		for vertex: Vector2 in silhouette:
			crown.append(at + Vector2(vertex.x * spread * width, vertex.y * spread) * height + lift + lean)
		var tint := Color("26362c").lerp(Color("696b46"), (0.07 + noise * 0.16) + layer * 0.13)
		canvas.draw_colored_polygon(crown, Color(tint, crown_alpha))
		_explore_stain(canvas, _soil_brush,
			at + Vector2(-0.16, -0.59 - 0.067 * layer) * height + lift * 0.43 + lean,
			Vector2(0.32 * width, 0.16) * height * spread, Color(tint.lightened(0.18), 0.26 * alpha))


func _draw_explore_path() -> void:
	var foot := _explore_lead * _scale + _center
	_explore_stain(self, _foot_brush, foot + Vector2(0.0, 2.0), Vector2(0.42, 0.21) * _scale)
	draw_set_transform(foot, 0.0, Vector2(1.0, 0.53))
	draw_circle(Vector2.ZERO, _scale * 0.35, Color("f4ce883c"), false, 3.0, true)
	draw_circle(Vector2.ZERO, _scale * 0.35, Color("f4d395a6"), false, 1.2, true)
	draw_set_transform(Vector2.ZERO)
	for puff: Dictionary in _explore_dust:
		var t := clampf(float(puff.age) / maxf(0.01, float(puff.life)), 0.0, 1.0)
		var pos: Vector2 = Vector2(puff.world) * _scale + _center
		var rad := float(puff.size) * _scale * (1.0 + t * 0.9)
		var dust_alpha := (1.0 - t) * (1.0 - t) * 0.52
		draw_circle(pos, rad, Color(0.86, 0.73, 0.54, dust_alpha), true, -1.0, true)
	if not stage.actors.has(ShieldStage.COMMANDER_EXPLORE_ID):
		draw_circle(foot - Vector2(0, _scale * 0.19), _scale * 0.15, Color("ddc18c"), true, -1, true)
	if stage.explore_walking() or _explore_trail.size() < 2:
		return
	for index in range(1, _explore_trail.size()):
		var start := _explore_point(_explore_trail[index - 1])
		var end := _explore_point(_explore_trail[index])
		draw_dashed_line(start, end, Color("3a2619b8"), 5.0, 8.0, false, true)
		draw_dashed_line(start, end, Color("f9cf8d"), 2.2, 8.0, false, true)
	var last := _explore_point(_explore_trail[-1])
	var ring := _hex(last, _scale * 0.44)
	draw_colored_polygon(ring, Color("eebe6b35"))
	ring.append(ring[0])
	draw_polyline(ring, Color("ffdfa2"), 2.0, true)


func _draw_explore_landmarks() -> void:
	_explore_marks.clear()
	if _explore_event_active:
		return
	var ui := font if font != null else get_theme_default_font()
	var px := 19 if impact_font_size > 15 else 16
	var route: Dictionary = slice.get("route", {})
	for entry: Dictionary in map_data.get("objects", []):
		var here := _point(entry.position)
		var distance := _explore_distance(cell_index(map_data.position), cell_index(entry.position))
		if not Rect2(Vector2.ZERO, size).grow(48.0).has_point(here):
			continue
		var can_use := _explore_targetable(entry)
		var site_type := ExplorePresentation.resolve_site_type(entry, route)
		var state_info := ExplorePresentation.resolve_site_state(entry, route)
		var state := str(state_info.get("state", "pending"))
		var tag := str(state_info.get("tag", ""))
		var highlight := bool(state_info.get("highlight", false))
		var title: String = route.get("site_names", {}).get(entry.id, entry.get("name", entry.id))
		if can_use:
			if entry.id == "I":
				title = "[E] 入口 · 返城"
			elif state == "done":
				title = "[E] 查看 · " + title
			else:
				title = "[E] 交互 · " + title
		else:
			title += " · %d 格" % distance
		if state == "done" and not tag.is_empty():
			title += " (%s)" % tag
		elif state == "partial" and not tag.is_empty():
			title += " · %s" % tag
		var warm := Color("ffdda6") if can_use else (
			Color("a3c4bc") if state == "done" else Color("c2b49a"))
		var icon_pad := 20.0
		var mark_size := Vector2(ui.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x + 22.0 + icon_pad, 32.0 if px > 16 else 30.0)
		var height := 1.77 if here.distance_to(_explore_lead * _scale + _center) < _scale * 1.70 else 1.05
		var mark := Rect2((here - Vector2(mark_size.x * 0.5, _scale * height + mark_size.y)).round(), mark_size)
		var bg := Color("261b12f5") if _explore_hover_site == entry.id else (
			Color("15120ed9") if state == "done" else Color("18130ee3"))
		var border := Color("bc8d57") if can_use else (
			Color("526d68") if state == "done" else Color("695847"))
		_overlay.draw_rect(mark, bg)
		_overlay.draw_rect(mark, border, false, 1.0)
		_overlay.draw_line(Vector2(mark.get_center().x, mark.end.y), here - Vector2(0, 9), Color(warm, 0.36), 1.0, true)
		_overlay.draw_circle(here, 4.0, warm, false, 1.3, true)
		ExplorePresentation.draw_site_icon(_overlay, Vector2(mark.position.x + 15.0, mark.get_center().y),
			6.0, site_type, state, highlight)
		_overlay.draw_string(ui, mark.position + Vector2(11.0 + icon_pad, (mark_size.y - ui.get_height(px)) * 0.5 + ui.get_ascent(px)).round(),
			title, HORIZONTAL_ALIGNMENT_LEFT, -1, px, warm)
		if can_use:
			_explore_marks[entry.id] = [mark, Rect2(here - Vector2(18, 35), Vector2(36, 43))]


func _explore_targetable(entry: Dictionary) -> bool:
	return bool(entry.get("near", false)) and bool(entry.get("visible", false)) \
		and (entry.has("command") or entry.id in slice.get("route", {}).get("nearby", []))


func explore_interaction() -> String:
	var nearest := ""
	var distance := 999
	for entry: Dictionary in map_data.get("objects", []):
		if _explore_targetable(entry):
			var candidate := _explore_distance(cell_index(map_data.position), cell_index(entry.position))
			if candidate < distance:
				nearest = entry.id
				distance = candidate
	return nearest


func _explore_gui_input(event: InputEvent) -> void:
	if not _explore_accept_input:
		return
	if event is InputEventMouseMotion:
		_explore_pointer = event.position
		_explore_pointer_inside = true
		_update_explore_hover(event.position)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_update_explore_hover(event.position)
		if event.pressed:
			_explore_click = true
		elif _explore_click:
			_explore_click = false
			if not _explore_hover_site.is_empty():
				explore_interact_requested.emit(_explore_hover_site)
			elif _explore_trail.size() > 1:
				var goal := _explore_trail[-1]
				_explore_trail.clear()
				queue_redraw()
				explore_walk_requested.emit(goal)
		accept_event()


func _update_explore_hover(point: Vector2) -> void:
	var id := ""
	for key: String in _explore_marks:
		if _explore_marks[key].any(func(rect: Rect2) -> bool: return rect.has_point(point)):
			id = key
			break
	var cell := _explore_cell_at(point) if id.is_empty() else NO_CELL
	if _explore_hover_dirty or cell != _explore_hover or id != _explore_hover_site:
		_explore_hover_dirty = false
		_explore_hover = cell
		_explore_hover_site = id
		_explore_trail = explore_path_to(cell)
		mouse_default_cursor_shape = CURSOR_POINTING_HAND if not id.is_empty() or _explore_trail.size() > 1 else CURSOR_ARROW
		queue_redraw()
		_overlay.queue_redraw()


func _clear_explore_hover() -> void:
	_explore_click = false
	_explore_pointer_inside = false
	_explore_hover_dirty = true
	_explore_hover = NO_CELL
	_explore_hover_site = ""
	_explore_trail.clear()
	if _explore_walk_mode:
		mouse_default_cursor_shape = CURSOR_ARROW
		queue_redraw()
		_overlay.queue_redraw()


func _explore_cell_at(point: Vector2) -> Vector2i:
	var ground := (point - _center) / _scale
	ground.y /= sin(ShieldStage.SIDE_PITCH)
	ground = ground.rotated(-ShieldStage.SIDE_TURN)
	var r := ground.y / 1.5
	var q := ground.x / 1.73205 - r * 0.5
	var candidate := Vector2i(roundi(q), roundi(r))
	for cell: Vector2i in [candidate] + HEX_NEIGHBORS.map(func(offset: Vector2i) -> Vector2i: return candidate + offset):
		if _explore_cells.has(cell) and _explore_cells[cell].get("walkable", false) \
				and Geometry2D.is_point_in_polygon(point, _hex(_explore_point(cell), _scale * 1.006)):
			return cell
	# Clicking into fog or roadside trees clamps to the furthest discovered walkable cell in that direction.
	var origin_px := _explore_lead * _scale + _center
	var to_click := point - origin_px
	var click_dist := to_click.length()
	if click_dist < _scale * 0.7:
		return NO_CELL
	var dir := to_click / click_dist
	var best := NO_CELL
	var best_score := -INF
	for cell: Vector2i in _explore_cells:
		var row: Dictionary = _explore_cells[cell]
		if not row.get("walkable", false):
			continue
		var delta := _explore_point(cell) - origin_px
		var dist := delta.length()
		if dist < _scale * 0.5 or dist > click_dist + _scale * 1.5:
			continue
		var align := delta.dot(dir) / dist
		if align < 0.86:
			continue
		var perp := absf(delta.cross(dir))
		if perp > _scale * 2.2:
			continue
		var score := dist * align - perp * 0.8
		if score > best_score:
			best_score = score
			best = cell
	return best


func _explore_point(cell: Vector2i) -> Vector2:
	return _grid(cell.x, cell.y) * _scale + _center


func explore_player_world_x() -> float:
	var position: Array = map_data.get("position", [0, 0])
	return _grid(position[0], position[1]).x


func set_explore_step_axis(axis: Vector2) -> void:
	_explore_next_axis = axis


func explore_step(direction: Vector2, anchor_x := NAN) -> Vector2i:
	return _explore_step_from(cell_index(map_data.position), direction, anchor_x)


func explore_lookahead(direction: Vector2, anchor_x := NAN, max_steps := 4) -> Vector2i:
	var origin := cell_index(map_data.position)
	if max_steps <= 1:
		return _explore_step_from(origin, direction, anchor_x)
	var stop_anchors: Array[Vector2i] = []
	for entry: Dictionary in map_data.get("objects", []):
		if not entry.get("visible", false) or not entry.has("position"):
			continue
		var anchor_pos := cell_index(entry.position)
		if _explore_distance(origin, anchor_pos) > 2:
			stop_anchors.append(anchor_pos)
	var current := origin
	var visited := {origin: true}
	var steps_taken := 0
	for step_index in range(1, max_steps + 1):
		var next := _explore_step_from(current, direction, anchor_x)
		if next == NO_CELL or visited.has(next):
			break
		var next_row: Dictionary = _explore_cells.get(next, {})
		if step_index > 1 and not next_row.get("visible", false):
			break
		var step_vec := _grid(next.x - current.x, next.y - current.y).normalized()
		if step_index > 1 and step_vec.dot(direction) < 0.55:
			break
		visited[next] = true
		current = next
		steps_taken = step_index
		var near_anchor := false
		for anchor_pos: Vector2i in stop_anchors:
			if _explore_distance(current, anchor_pos) <= 2:
				near_anchor = true
				break
		if near_anchor:
			break
	if steps_taken == 0:
		return NO_CELL
	if steps_taken > 1 and explore_path_to(current).size() != steps_taken + 1:
		return _explore_step_from(origin, direction, anchor_x)
	return current


func _explore_step_from(here: Vector2i, direction: Vector2, anchor_x := NAN) -> Vector2i:
	var best := NO_CELL
	var best_alignment := -1.0
	var best_error := INF
	var vertical := absf(direction.x) < 0.1 and absf(direction.y) > 0.5 and not is_nan(anchor_x)
	for offset: Vector2i in HEX_NEIGHBORS:
		var target := here + offset
		if not _explore_cells.get(target, {}).get("walkable", false):
			continue
		var alignment := _grid(offset.x, offset.y).normalized().dot(direction)
		if alignment <= 0.4:
			continue
		var error := absf(_grid(target.x, target.y).x - anchor_x) if vertical else 0.0
		if error < best_error - 0.0001 or (is_equal_approx(error, best_error) and alignment > best_alignment):
			best = target
			best_alignment = alignment
			best_error = error
	return best


static func _explore_distance(a: Vector2i, b: Vector2i) -> int:
	var d := a - b
	return maxi(absi(d.x), maxi(absi(d.y), absi(d.x + d.y)))


func explore_path_to(target: Vector2i) -> Array[Vector2i]:
	var path: Array[Vector2i] = []
	if not _explore_cells.get(target, {}).get("walkable", false):
		return path
	var origin := cell_index(map_data.position)
	var frontier: Array[Vector2i] = [origin]
	var scores := {origin: 0}
	var parent := {}
	while not frontier.is_empty():
		# Same axial distance and equal-cost tie break as the authoritative route finder.
		frontier.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
			var from_a: int = scores[a]
			var from_b: int = scores[b]
			var total_a := from_a + _explore_distance(a, target)
			var total_b := from_b + _explore_distance(b, target)
			if total_a != total_b:
				return total_a < total_b
			if from_a != from_b:
				return from_a < from_b
			return a.x < b.x or (a.x == b.x and a.y < b.y))
		var current: Vector2i = frontier.pop_front()
		if current == target:
			path.append(current)
			while parent.has(current):
				current = parent[current]
				path.append(current)
			path.reverse()
			return path.slice(0, EXPLORE_RADIUS + 1)
		var cost: int = scores[current] + 1
		for offset: Vector2i in HEX_NEIGHBORS:
			var next := current + offset
			if _explore_cells.get(next, {}).get("walkable", false) and cost < int(scores.get(next, 999999)):
				parent[next] = current
				scores[next] = cost
				if not frontier.has(next):
					frontier.append(next)
	return path


func _layout() -> void:
	var rows: Array = []
	if slice.get("phase") != "MISSING_SEARCH":
		rows = slice.get("town_board_cells", []) if _town else map_data.get("battle_cells" if _battle_mode else "cells", [])
	var at_overlook: bool = not _town and not _battle_mode and slice.get("phase") == "EXPLORE" \
		and slice.get("tutorial_area", false) and slice.get("site") == "D"
	var overlook_width := size.x * 0.42 if at_overlook else 0.0
	if size == _layout_size and rows == _layout_cells and _layout_sideways == _sideways \
			and _layout_town_yard == _town_yard and _layout_deployment == _show_deployment \
			and _overlook_width == overlook_width:
		return
	coordinate_map.clear()
	_layout_size = size
	_layout_sideways = _sideways
	_layout_town_yard = _town_yard
	_layout_deployment = _show_deployment
	_layout_cells = rows
	_overlook_width = overlook_width
	if _layout_cells.is_empty():
		return
	var low := Vector2(INF, INF)
	var high := Vector2(-INF, -INF)
	for row in _layout_cells:
		var point := _grid(float(row["q"]), float(row["r"]))
		low = low.min(point)
		high = high.max(point)
	var span := high - low
	var middle := Vector2.ZERO
	if _sideways:
		var field_width := size.x * (1.0 - _contact_dock_ratio)
		var available_width := field_width - (44.0 if _contact_dock_ratio > 0.0 else 16.0)
		var top_y := size.y * (0.36 if _town_yard else 0.13)
		if _town_yard and _town_full_bleed and _show_deployment:
			top_y = size.y * 0.53
		elif _contact_dock_ratio > 0.0:
			top_y = maxf(100.0, top_y)
		var bot_pad := 58.0 if _show_deployment else 10.0
		var bot_y := maxf(top_y + 40.0, size.y - bot_pad)
		var sin_pitch := sin(ShieldStage.SIDE_PITCH)
		_scale = maxf(1.0, minf(60.0, minf(available_width / (span.x + 1.73205), (bot_y - top_y) / (span.y + 2.0 * sin_pitch))))
		var board_h := (span.y + 2.0 * sin_pitch) * _scale
		var free_y := 0.0 if _town_yard else maxf(0.0, (bot_y - top_y) - board_h)
		var center_x := 0.42 if _town_yard and _town_full_bleed and _show_deployment else 0.5
		middle = Vector2(field_width * center_x, (top_y + bot_y) * 0.5 + free_y * 0.25)
	else:
		var available_width := size.x - _overlook_width - (108.0 if at_overlook else 130.0)
		_scale = maxf(1.0, minf(37.0, minf(available_width / (span.x + 3), (size.y - 126) / (span.y + 3))))
		middle = Vector2((size.x + _overlook_width) * 0.5, (size.y - 38) * 0.5)
	_center = middle - (low + high) * 0.5 * _scale
	for row in _layout_cells:
		var cell := Vector2i(int(row["q"]), int(row["r"]))
		coordinate_map[cell] = _point([cell.x, cell.y])


func _overlook_bounds() -> Rect2:
	var width := maxf(0.0, minf(_overlook_width - 53.0, (size.y - 98.0) * OverlookGround.FRAME.aspect()))
	var extent := Vector2(width, width / OverlookGround.FRAME.aspect())
	return Rect2(Vector2((_overlook_width - width) * 0.5, (size.y - 43.0 - extent.y) * 0.5), extent)


func _root_cleared() -> bool:
	return "G" in slice.get("route", {}).get("cleared", [])


func _town_scenery() -> Dictionary:
	if coordinate_map.is_empty():
		return {}
	var prop_scale := minf(0.87, minf(size.x / 930.0, size.y / 670.0)) * (ShieldStage.MAP_UNIT_SCALE / ShieldStage.SIDE_UNIT_SCALE)
	if _town_full_bleed:
		# Keep the facilities at the same screen scale when the grid settles below them.
		prop_scale *= minf(60.0, size.y / 12.0) / _scale
		return {
			"commission": _field_prop("town-muster", size * Vector2(0.194, 0.55), 0.22, prop_scale * 1.12),
			"muster": _field_prop("town-store", size * Vector2(0.365, 0.505), 0.10, prop_scale),
			"store": _field_prop("town-store", size * Vector2(0.540, 0.515), -0.18, prop_scale),
			"departure-gate": _field_prop("town-gate", size * Vector2(0.80, 0.46), -0.22, prop_scale * 0.90),
		}
	if _field_art != null:
		var frame := _field_art_rect()
		return {
			"muster": _field_prop("town-muster", frame.position + Vector2(0.26, 0.44) * frame.size, 0.19, prop_scale),
			"store": _field_prop("town-store", frame.position + Vector2(0.51, 0.39) * frame.size, 0.08, prop_scale),
			"departure-gate": _field_prop("town-gate", frame.position + Vector2(0.77, 0.40) * frame.size, -0.13, prop_scale),
		}
	var rear := _backdrop_y() + 16.0
	return {
		"muster": _field_prop("town-muster", Vector2(size.x * 0.26, rear + 14), 0.19, prop_scale),
		"store": _field_prop("town-store", Vector2(size.x * 0.51, rear - 36), 0.08, prop_scale),
		"departure-gate": _field_prop("town-gate", Vector2(size.x * 0.77, rear), -0.13, prop_scale),
		"town-house": _field_prop("town-house", Vector2(size.x * 0.35, rear - 48), 0.24, prop_scale * 0.74, true),
		"town-fence-left": _field_prop("town-fence", Vector2(size.x * 0.14, rear - 7), 0.24, prop_scale * 0.78, true),
		"town-fence-right": _field_prop("town-fence", Vector2(size.x * 0.86, rear - 11), -0.21, prop_scale * 0.76, true),
	}


func set_town_presentation(active: bool, title_font: Font, large: bool) -> void:
	if active != _town_full_bleed:
		_layout_size = Vector2(-1, -1)
		_terrain_state.clear()
	_town_full_bleed = active
	_town_mark_font = title_font
	_town_large = large


func set_town_shortcuts(shortcuts: Dictionary) -> void:
	if shortcuts == _town_shortcuts and shortcuts.is_empty():
		return
	_town_shortcuts = shortcuts
	_position_town_shortcuts()


func _position_town_shortcuts() -> void:
	var appeared := false
	for id in _town_buttons:
		var button: TownMark = _town_buttons[id]
		var entry: Dictionary = _town_shortcuts.get(id, {})
		var landmark: Dictionary = _town_landmarks.get(id, {})
		var was_visible := button.visible
		button.visible = _town_yard and not entry.is_empty() and not landmark.is_empty()
		appeared = appeared or (button.visible and not was_visible)
		if not button.visible:
			continue
		button.present(entry, _town_mark_font if _town_mark_font != null else font, _town_large, _motion_reduced)
		var anchor: Vector2 = landmark.pixel
		var unit: float = landmark.scale * _scale * ShieldStage.unit_scale(_sideways)
		var height: float = TOWN_SHORTCUT_HEIGHTS[id] * unit * cos(ShieldStage.SIDE_PITCH)
		var plaque_gap := 31.0 if entry.get("guide", false) else 12.0
		var head := anchor.y - height - unit * 0.78 - plaque_gap
		var width := minf(size.x * 0.17, maxf(115.0, unit * 3.15))
		button.size = Vector2(width, anchor.y - head + unit * 0.64)
		button.position = Vector2(clampf(anchor.x - width / 2.0, 16.0, size.x - width - 16.0), maxf(18.0, head))
	_update_town_glow()
	if appeared:
		town_shortcuts_ready.emit()


func _select_town_shortcut(id: String) -> void:
	if _town_yard and _town_shortcuts.has(id) and not _town_buttons[id].show_lock_hint():
		town_shortcut_selected.emit(_town_shortcuts[id].key)


func _update_town_glow() -> void:
	if not _town_full_bleed or _town_shortcuts.is_empty() or stage.viewport_3d == null:
		if _town_glow != null:
			_town_glow.hide()
		return
	if _town_glow == null:
		_town_glow = TextureRect.new()
		_town_glow.mouse_filter = MOUSE_FILTER_IGNORE
		_town_glow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_town_glow.texture = stage.viewport_3d.get_texture()
		var glow := ShaderMaterial.new()
		glow.shader = TownGlow
		glow.set_shader_parameter("scenery_texture", _town_glow.texture)
		_town_glow.material = glow
		add_child(_town_glow)
		move_child(_town_glow, stage.get_index() + 1)
		_town_glow.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var guide := Vector4.ZERO
	var hovered := Vector4.ZERO
	var focused := Vector4.ZERO
	for id: String in _town_shortcuts:
		var button: TownMark = _town_buttons[id]
		if not button.visible or button.disabled or not _town_shortcuts[id].get("locked", "").is_empty():
			continue
		var foot: Vector2 = _town_landmarks[id].pixel
		var half := Vector2(button.size.x * 0.60, button.size.y * 0.58)
		var center := (foot - Vector2(0.0, half.y * 0.53)) / size
		half /= size
		var bounds := Vector4(center.x, center.y, half.x, half.y)
		if _town_shortcuts[id].get("guide", false):
			guide = bounds
		if button.is_hovered():
			hovered = bounds
		if button.has_focus():
			focused = bounds
	if hovered == Vector4.ZERO:
		hovered = focused
	_town_glow.visible = guide != Vector4.ZERO or hovered != Vector4.ZERO
	_town_glow.material.set_shader_parameter("guide_bounds", guide)
	_town_glow.material.set_shader_parameter("hover_bounds", hovered)
	_town_glow.material.set_shader_parameter("reduced_motion", _motion_reduced)


func _gray_oak_scenery() -> Dictionary:
	if _gray_oak_field:
		return _gray_oak_battle_props()
	if _town or coordinate_map.is_empty() or not slice.get("tutorial_area", false):
		return {}
	var props := {}
	for entry in map_data.get("objects", []):
		if not GRAY_OAK_LANDMARKS.has(entry.id) or not entry.get("visible", false):
			continue
		var pin := _point(entry.position)
		var pixel := Vector2(clampf(pin.x - 27, 28, size.x - 28), clampf(pin.y + 1, 25, size.y - 60))
		props[entry.id] = _field_prop(GRAY_OAK_LANDMARKS[entry.id], pixel, 0.18, maxf(1.0, 26.0 / (_scale * 1.52)))
	return props


func _gray_oak_battle_props() -> Dictionary:
	if coordinate_map.is_empty():
		return {}
	var back := _backdrop_y()
	var wall := Vector2(size.x * 0.21, back)
	var fence := Vector2(size.x * 0.70, back + 8)
	var root := Vector2(size.x * 0.86, back + 28)
	var points: Dictionary = GRAY_OAK_PROP_POINTS.get(slice.get("site"), {})
	if _field_art != null and not points.is_empty():
		var frame := _field_art_rect()
		wall = frame.position + Vector2(points.wall) * frame.size
		fence = frame.position + Vector2(points.fence) * frame.size
		root = frame.position + Vector2(points.root) * frame.size
	return {
		"battle-wall": _field_prop("SM_Wall_Short.glb", wall, 0.17, 1.20),
		"battle-fence": _field_prop("SM_Fence_TiltedEnd.glb", fence, -0.27, 1.20),
		"battle-root": _field_prop("SM_Root_Forked.glb", root, 0.17, 1.20),
	}


func _fortress_scenery() -> Dictionary:
	if _town or coordinate_map.is_empty():
		return {}
	var pieces := {}
	if not _battle_mode:
		for entry in map_data.get("objects", []):
			if not FORTRESS_LANDMARKS.has(entry.id):
				continue
			var offset := Vector2(-33, 6)
			if entry.id in ["A", "B"]:
				offset = Vector2(25, 29) if entry.id == "A" else Vector2(24, -9)
			var pixel := (_point(entry.position) + offset).clamp(Vector2(30, 43), size - Vector2(30, 52))
			var pixels_per_unit := 16.0 if entry.id == "G" else 18.0
			pieces[entry.id] = _field_prop(FORTRESS_LANDMARKS[entry.id], pixel, 0.24, pixels_per_unit / (_scale * 1.52))
		return pieces
	for row in _layout_cells:
		if row.get("terrain_id") == "HIGH_OBSTACLE":
			var grid := Vector2i(int(row.q), int(row.r))
			pieces["masonry-%d-%d" % [grid.x, grid.y]] = _field_prop("fortress-rubble", coordinate_map[grid], 0.2 * grid.y, 0.98)
	return pieces


func _backdrop_y() -> float:
	var top := INF
	for point: Vector2 in coordinate_map.values():
		top = minf(top, point.y)
	return maxf(size.y * 0.22, top - _scale * 0.95)


func _field_prop(asset: String, pixel: Vector2, yaw: float, visual_scale := 1.0, backdrop := false) -> Dictionary:
	return {"asset": asset, "pixel": pixel, "yaw": yaw, "scale": visual_scale, "backdrop": backdrop}


func _grid(q: float, r: float) -> Vector2:
	return ShieldStage.project_axial(q, r, _sideways)


func _point(value: Array) -> Vector2:
	return _grid(float(value[0]), float(value[1])) * _scale + _center


static func cell_index(point: Array) -> Vector2i:
	return Vector2i(int(point[0]), int(point[1]))


func _label(at: Vector2, message: String, color: Color, size_px := 15) -> void:
	if font != null:
		draw_string(font, at, message, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, color)


func _hex(pos: Vector2, radius: float) -> PackedVector2Array:
	var shape := PackedVector2Array()
	for i in range(6):
		var angle := TAU * (float(i) / 6.0 + 0.25)
		shape.append(pos + ShieldStage.project_ground(Vector2(cos(angle), sin(angle)), _sideways) * radius)
	return shape


func _deployment_cells() -> Array:
	if _town:
		return slice.get("town_deploy_cells", [])
	return map_data.get("deploy_cells", []) if slice.get("route", {}).get("contact_pending", false) \
		and slice.get("phase") == "EXPLORE" else []


func _draw_terrain() -> void:
	if _explore_walk_mode:
		_draw_explore_ground()
		return
	var rect := Rect2(Vector2.ZERO, size)
	var fortress: bool = not _town and slice.get("region") == "RG02"
	var backdrop := Color("231c17") if _contact_dock_ratio > 0.0 else (Color("252522") if fortress else Color("221a13"))
	_terrain.draw_rect(rect, backdrop)
	if slice.get("phase") == "MISSING_SEARCH":
		return
	if _field_art != null:
		if _ordinary_field:
			_draw_ordinary_field()
		else:
			_terrain.draw_texture_rect(_field_art, _field_art_rect(), false)
		if _town_yard:
			TownGround.paint_landmark_lighting(_terrain, _town_landmarks, _scale, show_models)
	elif fortress and _battle_mode:
		_draw_fortress_court()
	elif _gray_oak_field and not coordinate_map.is_empty():
		_draw_gray_oak_field()
	elif _town_yard:
		TownGround.paint(_terrain, size, _town_landmarks, _scale, show_models)
	if _gray_oak_field and show_models:
		_draw_gray_oak_prop_shadows()
	if _contact_dock_ratio == 0.0 and _field_art == null and not _gray_oak_field and not _town_yard \
			and not (fortress and _battle_mode):
		for y in range(32, int(size.y), 36):
			for x in range(24, int(size.x), 40):
				_terrain.draw_circle(Vector2(x, y), 1.0, Color("3b382f") if fortress else Color("49382b"))
	if _overlook_width > 53.0:
		OverlookGround.paint(_terrain, _overlook_bounds(), _root_cleared(), font, _overlook_art, impact_font_size > 15)
	if _contact_dock_ratio == 0.0 and not (_town_yard and _town_full_bleed):
		var painted_field := _field_art != null and not _has_route_art()
		_terrain.draw_rect(rect.grow(-4 if painted_field else -14), Color("554a38"), false, 1)
	if _battle_mode:
		if _field_art != null and (slice.get("region") == "RG07" or _field_art.resource_path == GRAY_OAK_ROUTE_FIELDS.B1):
			_draw_water_and_bridges()
		if _citadel_ring and _field_art != null:
			var terrain := _terrain_without_props({"HIGH_GROUND": [], "LOW_OBSTACLE": [], "HIGH_OBSTACLE": []}, "citadel")
			CitadelRing.draw_terrain(_terrain, coordinate_map, terrain, _scale, _sideways)
		elif _rg04_lakeshore:
			_draw_water_and_bridges()
			_draw_lakeshore_terrain()
		elif _mirror_court and _field_art != null:
			_draw_mirror_terrain()
		elif _salt_crossing:
			var terrain := _terrain_without_props({"HIGH_GROUND": [], "LOW_OBSTACLE": [], "SHALLOW_WATER": []}, "salt")
			SaltCrossing.draw_terrain(_terrain, coordinate_map, terrain, _scale, _sideways)
		elif _forge_crossing:
			var terrain := _terrain_without_props({"HIGH_GROUND": [], "LOW_OBSTACLE": [], "HIGH_OBSTACLE": []}, "forge")
			ForgeCrossing.draw_terrain(_terrain, coordinate_map, terrain, _scale, _sideways, map_data.get("forge_anchors", []))
		elif _ordinary_field:
			_draw_water_and_bridges()
			var terrain := _terrain_without_props({"HIGH_GROUND": [], "LOW_OBSTACLE": [], "HIGH_OBSTACLE": []}, "ordinary")
			MirrorCourt.draw_terrain(_terrain, coordinate_map, terrain, _scale, _sideways)
		else:
			_draw_ground_obstacles(fortress)
	if _show_deployment and not town_inspection:
		_draw_deployment_grid(fortress)
		if _contact_dock_ratio == 0.0 and not (_town_yard and _town_full_bleed):
			_draw_board_legend("┅ 部署格     拖动队员调整阵位")
	elif not _town and not _battle_mode and slice.get("phase") == "EXPLORE":
		_draw_board_legend("◆ 当前位置     ◉ 可点击的站点", impact_font_size)


func _field_art_path(site: String) -> String:
	if _citadel_ring:
		return CitadelRing.field_art_path()
	if _forge_crossing:
		var forge_art := ForgeCrossing.field_art_path(str(slice.get("region", "")), site)
		return forge_art if not forge_art.is_empty() and ResourceLoader.exists(forge_art, "Texture2D") else ""
	if _salt_crossing:
		var salt_art := SaltCrossing.field_art_path(str(slice.get("region", "")), site)
		return salt_art if not salt_art.is_empty() and ResourceLoader.exists(salt_art, "Texture2D") else ""
	if _mirror_court:
		var mirror_art := MirrorCourt.field_art_path(str(slice.get("region", "")), site)
		return mirror_art if not mirror_art.is_empty() and ResourceLoader.exists(mirror_art, "Texture2D") else ""
	if _rg04_lakeshore and site != "G":
		return RG04_LAKESHORE_ART if ResourceLoader.exists(RG04_LAKESHORE_ART, "Texture2D") else ""
	var regional := DualFlankRegional.field_art_path(str(slice.get("region", "")), str(map_data.get("board_id", "")))
	if not regional.is_empty() and ResourceLoader.exists(regional, "Texture2D"):
		return regional
	if site == "RESCUE":
		return TRANSFER_YARD_ART
	if slice.get("region") == "RG02":
		return FORTRESS_COURT_ART.get(site, "")
	if slice.get("region") == "RG07":
		return WETLAND_FIELD_ART.get(site, "")
	if slice.get("region") == "RG01" and site == "B1":
		return GRAY_OAK_ROUTE_FIELDS.B1
	if slice.get("tutorial_return", false):
		return GRAY_OAK_FIELD_ART.get(site, "")
	return GRAY_OAK_ROUTE_FIELDS.get(site, "") if slice.get("region") == "RG01" else ""


func prepare_field_art(site: String) -> void:
	if site in slice.get("route", {}).get("cleared", []):
		return
	var path := _field_art_path(site)
	if path.is_empty():
		path = _ordinary_field_art(site)
	if site == "D" and slice.get("tutorial_area", false):
		path = OverlookGround.art_path(_root_cleared())
	if not path.is_empty() and _prepared_field_art.is_empty() \
			and ResourceLoader.load_threaded_request(path, "Texture2D") == OK:
		_prepared_field_art = path


func _ordinary_field_art(site: String) -> String:
	if site == "RESCUE" or slice.get("original_investigation", {}).get("state") == "battle":
		return ""
	var settings: Dictionary = ORDINARY_FIELDS.get(slice.get("region", ""), {})
	var path: String = settings.get("art", "")
	return path if not path.is_empty() and ResourceLoader.exists(path, "Texture2D") else ""


func _ordinary_field_backdrop_bottom() -> float:
	var top := size.y * 0.34
	for point: Vector2 in coordinate_map.values():
		top = minf(top, point.y - _scale)
	return maxf(5.0, top)


func _draw_ordinary_field() -> void:
	var rect := Rect2(Vector2(4, 4), size - Vector2(8, 8))
	var settings: Dictionary = ORDINARY_FIELDS[slice.region]
	var art_size := _field_art.get_size()
	var floor: Rect2 = settings.floor
	var horizon := _ordinary_field_backdrop_bottom()
	# Compress the painted scenery above the grid. Sample only clear ground under the playable cells.
	_terrain.draw_texture_rect_region(_field_art,
		Rect2(rect.position, Vector2(rect.size.x, horizon - rect.position.y)),
		Rect2(Vector2.ZERO, Vector2(art_size.x, art_size.y * float(settings.horizon))))
	_terrain.draw_texture_rect_region(_field_art,
		Rect2(Vector2(rect.position.x, horizon), Vector2(rect.size.x, rect.end.y - horizon)),
		Rect2(floor.position * art_size, floor.size * art_size))


func _ordinary_field_scenery() -> Dictionary:
	if not show_models or coordinate_map.is_empty():
		return {}
	var settings: Dictionary = ORDINARY_FIELDS[slice.region]
	var props := _court_scenery(settings.cover, "ordinary")
	if props.is_empty():
		# Open fields have no cover. Keep the single decorative piece clear of the playable grid.
		var field_width := size.x * (1.0 - _contact_dock_ratio)
		var edge := Vector2(field_width * 0.23, _ordinary_field_backdrop_bottom() - 4.0)
		props["ordinary-edge"] = _field_prop(settings.edge, edge, 0.18, 0.65)
	return props


func finish_field_art_prefetch() -> void:
	if not _prepared_field_art.is_empty():
		var started := Time.get_ticks_usec() if stage.profile_assets else 0
		ResourceLoader.load_threaded_get(_prepared_field_art)
		_record_field_art_load(_prepared_field_art, "unused-prefetch", started)
		_prepared_field_art = ""


func _load_site_art(path: String) -> Texture2D:
	if path.is_empty():
		return null
	if _art_cache.has(path):
		return _art_cache[path]
	if DisplayServer.get_name() != "headless":
		if not _art_pending.has(path):
			var requested := path == _prepared_field_art \
				or ResourceLoader.load_threaded_request(path, "Texture2D") == OK
			if not requested:
				_art_cache[path] = null
				push_warning("P06 could not queue field art: " + path)
				return null
			_art_pending[path] = Time.get_ticks_usec()
			if not get_tree().process_frame.is_connected(_poll_site_art):
				get_tree().process_frame.connect(_poll_site_art)
		return null
	var started := Time.get_ticks_usec() if stage.profile_assets else 0
	var texture: Texture2D
	if path == _prepared_field_art:
		_prepared_field_art = ""
		texture = ResourceLoader.load_threaded_get(path) as Texture2D
		_record_field_art_load(path, "prefetched", started)
	else:
		var cached := started > 0 and ResourceLoader.has_cached(path)
		texture = load(path) as Texture2D
		_record_field_art_load(path, "cached" if cached else "synchronous", started)
	return texture


func is_art_loading() -> bool:
	return not _art_pending.is_empty()


func _poll_site_art() -> void:
	var changed := false
	for path: String in _art_pending.keys():
		var status := ResourceLoader.load_threaded_get_status(path)
		if status == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			continue
		var started := Time.get_ticks_usec()
		_art_cache[path] = ResourceLoader.load_threaded_get(path) if status == ResourceLoader.THREAD_LOAD_LOADED else null
		_record_field_art_load(path, "background-ready", started)
		if stage.profile_assets:
			field_art_timings[-1]["request_to_ready_usec"] = started - int(_art_pending[path])
		if path == _prepared_field_art:
			_prepared_field_art = ""
		_art_pending.erase(path)
		changed = true
	if _art_pending.is_empty():
		get_tree().process_frame.disconnect(_poll_site_art)
	if changed:
		_queue_geometry_refresh()


func _record_field_art_load(path: String, source: String, started: int) -> void:
	if started > 0:
		field_art_timings.append({"path": path, "source": source, "site": slice.get("site"),
			"region": slice.get("region"), "phase": slice.get("phase"), "version": _version,
			"usec": Time.get_ticks_usec() - started})


func _has_route_art() -> bool:
	return _field_art != null and _field_art.resource_path == REGION_ROUTE_ART.get(slice.get("region"), "")


func _field_art_rect() -> Rect2:
	if _has_route_art():
		return Rect2(Vector2(14, 14), size - Vector2(28, 28))
	if _town_yard and _town_full_bleed:
		var art_size := _field_art.get_size()
		var fitted := art_size * maxf(size.x / art_size.x, size.y / art_size.y)
		return Rect2((size - fitted) * Vector2(0.5, 0.24), fitted)
	if _contact_dock_ratio > 0.0:
		var art_size := _field_art.get_size()
		var fitted := art_size * maxf(size.x / art_size.x, size.y / art_size.y)
		return Rect2((size - fitted) * 0.5, fitted)
	return Rect2(Vector2(4, 4), size - Vector2(8, 48 if _show_deployment else 8))


func _draw_board_legend(text: String, font_px := 15) -> void:
	if font != null:
		_terrain.draw_line(Vector2(28, size.y - 43), Vector2(size.x - 28, size.y - 43), Color("554a38"), 1)
		_terrain.draw_string(font, Vector2(30, size.y - 22), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_px, TEXT)


func _court_scenery(assets: Dictionary, prefix: String) -> Dictionary:
	var props := {}
	for row in _layout_cells:
		var asset: String = assets.get(row.get("terrain_id"), "")
		var grid := Vector2i(int(row.q), int(row.r))
		if not asset.is_empty() and coordinate_map.has(grid):
			props[_court_prop_id(prefix, grid)] = _field_prop(asset, coordinate_map[grid], 0.0)
	return props


func _court_prop_id(prefix: String, grid: Vector2i) -> String:
	return "%s-cover-%d-%d" % [prefix, grid.x, grid.y]


func _draw_lakeshore_terrain() -> void:
	var terrain := {"HIGH_GROUND": [], "LOW_OBSTACLE": [], "HIGH_OBSTACLE": []}
	for row: Dictionary in _layout_cells:
		var tag: String = row.get("terrain_id", "")
		if terrain.has(tag):
			terrain[tag].append(Vector2i(int(row.q), int(row.r)))
	MirrorCourt.draw_terrain(_terrain, coordinate_map, terrain, _scale, _sideways)


func _draw_mirror_terrain() -> void:
	var terrain := _terrain_without_props({"HIGH_GROUND": [], "LOW_OBSTACLE": [], "HIGH_OBSTACLE": []}, "mirror")
	MirrorCourt.draw_terrain(_terrain, coordinate_map, terrain, _scale, _sideways)


func _terrain_without_props(terrain: Dictionary, prefix: String) -> Dictionary:
	# Explicit groups prevent standalone preview coordinates from entering the live board.
	for row in _layout_cells:
		var tag: String = row.get("terrain_id", "")
		var grid := Vector2i(int(row.q), int(row.r))
		if terrain.has(tag) and not stage.scenery.has(_court_prop_id(prefix, grid)):
			terrain[tag].append(grid)
	return terrain


func _draw_ground_obstacles(fortress: bool) -> void:
	var wetland_art: bool = _field_art != null and (slice.get("region") == "RG07" or _field_art.resource_path == GRAY_OAK_ROUTE_FIELDS.B1)
	for row in _layout_cells:
		var terrain: String = row.get("terrain_id", "")
		var high := terrain == "HIGH_OBSTACLE"
		if not high and terrain != "LOW_OBSTACLE":
			continue
		if high and fortress and show_models:
			continue
		var at: Vector2 = coordinate_map[Vector2i(int(row.q), int(row.r))]
		if wetland_art:
			WetlandBoard.draw_wetland_obstacle(_terrain, at, _scale, high, int(row.q) * 3 + int(row.r))
			continue
		var extent := Vector2(0.82, 0.34) * _scale if high else Vector2(0.65, 0.20) * _scale
		TownGround.flagstone(_terrain, at + Vector2(0, 3), extent * 1.3, Color("231e19", 0.80))
		if high and _field_art != null and _field_art.resource_path == GRAY_OAK_ROUTE_FIELDS.G:
			_draw_watchtower_rubble(at, extent)
			continue
		TownGround.flagstone(_terrain, at, extent, Color("867564") if high else Color("726658"))


func _draw_watchtower_rubble(at: Vector2, extent: Vector2) -> void:
	TownGround.flagstone(_terrain, at, extent * Vector2(1.12, 1.22), Color("574c3d"))
	TownGround.flagstone(_terrain, at + extent * Vector2(-0.23, -0.14), extent * 0.59, Color("988970"))
	TownGround.flagstone(_terrain, at + extent * Vector2(0.13, -0.42), extent * 0.66, Color("ad9b7d"))
	TownGround.flagstone(_terrain, at + extent * Vector2(0.34, 0.13), extent * 0.38, Color("82745d"))
	TownGround.flagstone(_terrain, at + extent * Vector2(-0.02, 0.25), extent * 0.42, Color("8c7b62"))


func _water_and_bridge_cells() -> Dictionary:
	var terrain_cells := {}
	for row: Dictionary in _layout_cells:
		var terrain: String = row.get("terrain_id", "")
		if WATER_TERRAIN_STYLES.has(terrain):
			if not terrain_cells.has(terrain):
				terrain_cells[terrain] = {}
			terrain_cells[terrain][Vector2i(int(row.q), int(row.r))] = true
	return terrain_cells


func _draw_water_and_bridges() -> void:
	var batch := StaticCanvasBatch.new(_terrain)
	var terrain_cells := _water_and_bridge_cells()
	WetlandBoard.draw_water_and_bridges(
		batch, coordinate_map, terrain_cells, _warning_boundary, _grid,
		_scale, _sideways, font, impact_font_size, size, _show_deployment, TEXT
	)
	batch.flush()


func _draw_deployment_grid(fortress: bool) -> void:
	var batch := StaticCanvasBatch.new(_terrain)
	var deployment := _deployment_cells().map(cell_index)
	for row in _layout_cells:
		var cell := Vector2i(int(row["q"]), int(row["r"]))
		var xy: Vector2 = coordinate_map[cell]
		var shape := _hex(xy, _scale * 0.94)
		var can_deploy := cell in deployment
		if can_deploy:
			batch.draw_colored_polygon(shape, Color("32675e", 0.52))
		shape.append(shape[0])
		if can_deploy:
			batch.draw_polyline(shape, Color(0.05, 0.08, 0.07, 0.55), 2.8, true)
			batch.draw_polyline(shape, Color("c2ecd7"), 1.6, true)
		else:
			var edge := Color("8b745c", 0.72) if _field_art != null else Color("b29c78", 0.48) if fortress else Color("b6b197", 0.48)
			batch.draw_polyline(shape, edge, 1.1, true)
	batch.flush()


func _actor_cell(id: String) -> Vector2i:
	if id.is_empty():
		return Vector2i(999, 999)
	var actors: Array = slice.get("actors", [])
	if actors.is_empty():
		actors = slice.get("party", [])
	for actor: Dictionary in actors:
		var actor_id: String = actor.get("instance_id", actor.get("id", ""))
		if actor_id == id:
			if not actor.get("deployed", true):
				return Vector2i(999, 999)
			var grid: Variant = actor.get("pos", actor.get("position"))
			if grid is Array and grid.size() == 2:
				return cell_index(grid)
			return Vector2i(999, 999)
	return Vector2i(999, 999)


func _is_enemy_actor(id: String) -> bool:
	for actor: Dictionary in slice.get("actors", []):
		if actor.get("id", "") == id:
			return actor.get("side") == "enemy"
	return false


func _draw_hex_highlight(canvas: CanvasItem, cell: Vector2i, fill: Color, rim: Color, rim_width := 2.4, halo_alpha := 0.82) -> void:
	if not coordinate_map.has(cell):
		return
	var shape := _hex(coordinate_map[cell], _scale * 0.94)
	if fill.a > 0.0:
		canvas.draw_colored_polygon(shape, fill)
	shape.append(shape[0])
	canvas.draw_polyline(shape, Color(0.05, 0.07, 0.06, halo_alpha), rim_width + 2.8, true)
	canvas.draw_polyline(shape, rim, rim_width, true)


func _draw() -> void:
	if _explore_walk_mode:
		_draw_explore_path()
		return
	if slice.get("phase") == "MISSING_SEARCH":
		return
	if _layout_cells.is_empty():
		_draw_waiting()
		return
	if not _town and not _battle_mode:
		_draw_route()
	if _battle_mode and not _show_deployment and slice.get("battle_memory", {}).is_empty():
		var focused_cell := _actor_cell(battle_focus_id)
		if coordinate_map.has(_battle_hover_cell) and _battle_hover_cell != focused_cell:
			var hover_rim := Color("ffd4a8") if _danger_cells.has(_battle_hover_cell) else Color("d6efe0")
			_draw_hex_highlight(self, _battle_hover_cell, Color(hover_rim, 0.11), Color(hover_rim, 0.85), 2.0, 0.65)
		if coordinate_map.has(focused_cell):
			var focus_rim := Color("ffc48c") if _is_enemy_actor(battle_focus_id) else Color("ffe49e")
			_draw_hex_highlight(self, focused_cell, Color(focus_rim, 0.18), focus_rim, 2.7, 0.88)
	elif _show_deployment:
		var selected_cell := _actor_cell(selected_id)
		if coordinate_map.has(_deploy_hover_cell) and _deploy_hover_cell != selected_cell and _deployment_drag == null:
			_draw_hex_highlight(self, _deploy_hover_cell, Color("b9ebd1", 0.14), Color("daf7e7"), 2.1, 0.72)
		if coordinate_map.has(selected_cell):
			_draw_hex_highlight(self, selected_cell, Color("ffe49e", 0.18), Color("ffe49e"), 2.6, 0.85)
	_draw_danger_ranges(self, false)
	var memory: Dictionary = slice.get("battle_memory", {})
	if memory.is_empty():
		memory = slice.get("hunt", {}).get("memory", {})
	if memory.get("id") == "MG01-W1":
		_draw_whistle()


func _draw_overlay() -> void:
	if _explore_walk_mode:
		_draw_explore_canopies(_overlay, true)
		_draw_explore_landmarks()
		return
	_draw_danger_ranges(_overlay, true)
	_draw_locked_edges()
	_draw_law_target()
	_draw_support_targets()
	_draw_movement_previews()
	_draw_warning_keys()
	_draw_weak_points()
	_drawn_impacts.clear()
	if _battle_mode and not impacts.is_empty() and slice.get("battle_memory", {}).is_empty():
		_draw_combat_impacts()
	if slice.get("phase") == "BATTLE" and slice.get("battle_memory", {}).is_empty() and get_viewport().gui_get_hovered_control() == self:
		_update_battle_cursor(get_local_mouse_position())
	if not _contact_badges.is_empty():
		_draw_contact_badges()
	if _show_deployment and coordinate_map.has(_drop_cell):
		var edge := Color("c6f8df") if _drop_allowed else Color("ff9e78")
		_draw_hex_highlight(_overlay, _drop_cell, Color(edge, 0.30), edge, 2.8, 0.88)


func select_contact_enemy(id: String) -> void:
	contact_enemy_id = id if id != contact_enemy_id and _contact_badges.has(id) else ""
	stage.inspect_contact_enemy(contact_enemy_id)
	_overlay.queue_redraw()


func _layout_contact_badges(enemies: Array) -> void:
	_contact_badges.clear()
	if not enemies.is_empty():
		var plaque := Vector2(40, 22)
		var margin := Vector2(18.0, 96.0 if _contact_dock_ratio > 0.0 else 20.0)
		var field_extent := Vector2(size.x * (1.0 - _contact_dock_ratio), size.y)
		var frame := Rect2(margin, (field_extent - margin - Vector2(18, 45)).max(Vector2.ZERO))
		var occupied: Array[Rect2] = []
		for enemy in enemies:
			var cell := cell_index(enemy.position)
			if not coordinate_map.has(cell):
				continue
			var tile: Vector2 = coordinate_map[cell]
			var x := tile.x + 21.0
			if x + plaque.x > frame.end.x:
				x = tile.x - 21.0 - plaque.x
			var position := Vector2(x, tile.y - plaque.y * 0.5)
			position = position.clamp(frame.position, (frame.end - plaque).max(frame.position))
			var rect := Rect2(position, plaque)
			for offset in [0.0, 26.0, -26.0, 52.0, -52.0]:
				var option := Rect2(position + Vector2(0.0, offset), plaque)
				if frame.encloses(option) and not occupied.any(func(previous: Rect2) -> bool: return previous.intersects(option.grow(2))):
					rect = option
					break
			occupied.append(rect)
			_contact_badges[enemy.id] = {"tile": tile, "box": rect, "label": enemy.badge}
	if not _contact_badges.has(contact_enemy_id):
		contact_enemy_id = ""


func _draw_contact_badges() -> void:
	if _contact_badges.has(contact_enemy_id):
		var enemy_cell := _cell_at(_contact_badges[contact_enemy_id].tile)
		_draw_hex_highlight(_overlay, enemy_cell, Color(1.0, 0.70, 0.40, 0.22), Color("ffe1ab"), 2.7, 0.85)
	for id in _contact_badges:
		var row: Dictionary = _contact_badges[id]
		var rect: Rect2 = row.box
		var tile: Vector2 = row.tile
		var active: bool = id == contact_enemy_id
		var ink := Color("ffe1ab") if active else DANGER
		var end_x := rect.position.x if tile.x <= rect.get_center().x else rect.end.x
		_overlay.draw_line(tile, Vector2(end_x, rect.get_center().y), ink, 1.5, true)
		_overlay.draw_circle(tile, 2.3, ink)
		_overlay.draw_rect(rect, Color("594333") if active else Color("241f1d"))
		_overlay.draw_rect(rect, ink, false, 1.3)
		if font != null:
			_overlay.draw_string(font, rect.position + Vector2(8, 16), row.label,
				HORIZONTAL_ALIGNMENT_LEFT, -1, 14, ink)


func _draw_fortress_court() -> void:
	_draw_fortress_backdrop()
	var outline := PackedVector2Array()
	for anchor in [Vector2(0.095, 0.33), Vector2(0.19, 0.235), Vector2(0.80, 0.235),
		Vector2(0.92, 0.37), Vector2(0.974, 0.68), Vector2(0.87, 0.86),
		Vector2(0.13, 0.86), Vector2(0.031, 0.71)]:
		outline.append(anchor * size)
	var shadow := PackedVector2Array()
	for point in outline:
		shadow.append(point + Vector2(0, 8))
	_terrain.draw_colored_polygon(shadow, Color("1b1c19"))
	_terrain.draw_colored_polygon(outline, Color("393329"))
	outline.append(outline[0])
	_terrain.draw_polyline(outline, Color("655741"), 2.0, true)


func _draw_fortress_backdrop() -> void:
	var sky := Color("303532")
	var horizon := Color("414537")
	var left := 14.0
	var right := size.x - left
	var upper := maxf(left, size.y * 0.176)
	var lower := maxf(upper, size.y * 0.40)
	var clear := Color(horizon, 0.0)
	_terrain.draw_polygon(PackedVector2Array([Vector2(left, left), Vector2(right, left),
		Vector2(right, upper), Vector2(left, upper)]), PackedColorArray([sky, sky, horizon, horizon]))
	_terrain.draw_polygon(PackedVector2Array([Vector2(left, upper), Vector2(right, upper),
		Vector2(right, lower), Vector2(left, lower)]), PackedColorArray([horizon, horizon, clear, clear]))
	TownGround.land(_terrain, size, Color("303930"), FORTRESS_BROKEN_RAMPART)
	TownGround.land(_terrain, size, Color("353d33"), [
		Vector2(0.017, 0.262), Vector2(0.22, 0.254), Vector2(0.44, 0.287), Vector2(0.62, 0.276),
		Vector2(0.79, 0.255), Vector2(0.983, 0.271), Vector2(0.983, 0.339), Vector2(0.017, 0.339)])
	var fade_start := size.y * 0.260
	var fade_end := size.y * 0.337
	var base := Color("252522")
	_terrain.draw_polygon(PackedVector2Array([Vector2(left, fade_start), Vector2(right, fade_start),
		Vector2(right, fade_end), Vector2(left, fade_end)]), PackedColorArray([Color(base, 0.0), Color(base, 0.0), base, base]))
	_terrain.draw_rect(Rect2(left, fade_end, right - left, lower - fade_end), base)


func _draw_gray_oak_field() -> void:
	var upper := _backdrop_y() - _scale * 0.50
	var front := -INF
	for point: Vector2 in coordinate_map.values():
		front = maxf(front, point.y)
	var lower := minf(size.y - 53.0, front + _scale * 0.90)
	var span := Vector2(size.x, lower - upper)
	var origin := Vector2(0, upper)
	_draw_gray_oak_backdrop(upper)
	var edge := PackedVector2Array()
	for point: Vector2 in [Vector2(0.035, 0.66), Vector2(0.064, 0.36), Vector2(0.15, 0.08),
		Vector2(0.29, 0.01), Vector2(0.46, 0.08), Vector2(0.64, 0.0), Vector2(0.84, 0.06),
		Vector2(0.93, 0.23), Vector2(0.967, 0.48), Vector2(0.945, 0.80),
		Vector2(0.80, 0.94), Vector2(0.62, 0.99), Vector2(0.40, 0.94), Vector2(0.21, 1.0), Vector2(0.072, 0.87)]:
		edge.append(origin + point * span)
	_terrain.draw_colored_polygon(edge, Color("374033"))
	edge.append(edge[0])
	_terrain.draw_polyline(edge, Color("4c5340"), 1.5, true)

	var trail := PackedVector2Array()
	for point: Vector2 in [Vector2(0.079, 0.57), Vector2(0.26, 0.47), Vector2(0.45, 0.51),
		Vector2(0.67, 0.41), Vector2(0.88, 0.22), Vector2(0.92, 0.32), Vector2(0.76, 0.53),
		Vector2(0.53, 0.74), Vector2(0.30, 0.66), Vector2(0.067, 0.80)]:
		trail.append(origin + point * span)
	_terrain.draw_colored_polygon(trail, Color("554b36"))


func _draw_gray_oak_prop_shadows() -> void:
	var props := _gray_oak_battle_props()
	for id in props:
		var center: Vector2 = props[id].pixel
		var footprint: Vector2 = GRAY_OAK_FOOTPRINTS[id] * _scale
		var contact := PackedVector2Array()
		for i in range(16):
			var angle := TAU * float(i) / 16.0
			contact.append(center + Vector2(cos(angle), sin(angle)) * footprint)
		_terrain.draw_colored_polygon(contact, Color(0.06, 0.10, 0.08, 0.44))


func _draw_gray_oak_backdrop(upper: float) -> void:
	var inset := Vector2(14, 14)
	var band := Vector2(size.x - 2.0 * inset.x, upper - inset.y)
	if band.x < 2.0 or band.y < 2.0:
		return
	var sky := Color("233130")
	var horizon := Color("424e43")
	var bottom := Color(horizon, 0.0)
	for strip in [0, 1]:
		var start := 0.0 if strip == 0 else 0.74
		var end := 0.74 if strip == 0 else 1.30
		var top_color := sky if strip == 0 else horizon
		var end_color := horizon if strip == 0 else bottom
		_terrain.draw_polygon(PackedVector2Array([inset + Vector2(0, band.y * start),
			inset + Vector2(band.x, band.y * start), inset + Vector2(band.x, band.y * end),
			inset + Vector2(0, band.y * end)]), PackedColorArray([top_color, top_color, end_color, end_color]))
	var shades := [Color("3c4839"), Color("303d30")]
	for i in GRAY_OAK_CANOPIES.size():
		var points := PackedVector2Array()
		var colors := PackedColorArray()
		var shade: Color = shades[i]
		for crest: Vector2 in GRAY_OAK_CANOPIES[i]:
			points.append(inset + band * crest)
			colors.append(shade)
		for edge in [1.0, 0.0]:
			points.append(inset + band * Vector2(edge, 1.21))
			colors.append(Color(shade, 0.0))
		_terrain.draw_polygon(points, colors)
	for side in [-1.0, 1.0]:
		var base := inset + band * Vector2(0.5 + side * 0.386, 1.10)
		var measure := band * Vector2(0.088 * side, 0.76 if side < 0.0 else 0.61)
		var canopy := PackedVector2Array()
		var colors := PackedColorArray()
		for point: Vector2 in GRAY_OAK_SILHOUETTE:
			canopy.append(base + point * measure)
			colors.append(Color(shades[1], clampf(-point.y * 3.5, 0.0, 1.0)))
		_terrain.draw_polygon(canopy, colors)


func _draw_waiting() -> void:
	var origin := size / 2.0 - Vector2(0, 20)
	for radius in [100.0, 73.0, 49.0]:
		draw_arc(origin, radius, 0, TAU, 72, Color("465540"), 1)
	draw_circle(origin, 12, ACCENT)
	draw_line(origin - Vector2(0, 112), origin + Vector2(0, 112), Color("746449"), 1)
	draw_line(origin - Vector2(112, 0), origin + Vector2(112, 0), Color("746449"), 1)
	_label(origin + Vector2(-47, 132), "暮汀 · 入夜", MUTED)


func _draw_whistle() -> void:
	var origin := Vector2(30, 35)
	draw_style_box(_whistle_plate(), Rect2(origin, Vector2(130, 94)))
	var grip := origin + Vector2(32, 54)
	var tip := origin + Vector2(97, 33)
	var span := (tip - grip).normalized()
	var edge := span.orthogonal()
	draw_arc(grip - span * 6, 8, 0, TAU, 20, Color("bc995c"), 2.7, true)
	draw_colored_polygon(PackedVector2Array([grip + edge * 9, tip + edge * 8, tip + span * 3 - edge * 6,
		tip - span * 12 - edge * 8, grip - edge * 9]), Color("b79358"))
	draw_line(grip - edge * 5, tip - span * 13 - edge * 5, Color("e0bc79"), 3.0, true)
	draw_line(grip + span * 22, grip + span * 33, Color("42362a"), 6.0, true)
	draw_polyline(PackedVector2Array([tip - edge * 7, tip - span * 9 - edge * 1, tip - span * 3 + edge * 5]),
		Color("46392b"), 2.5, true)
	_label(origin + Vector2(27, 78), "裂口铜哨", TEXT, 15)


func _whistle_plate() -> StyleBoxFlat:
	var plate := StyleBoxFlat.new()
	plate.bg_color = Color("222722")
	plate.border_color = Color("826d4a")
	plate.set_border_width_all(1)
	plate.set_corner_radius_all(6)
	return plate


func _draw_route() -> void:
	var route: Dictionary = slice.get("route", {})
	var commands: Dictionary = route.get("map_actions", {}) if _route_input else {}
	var here: Variant = slice.get("site")
	var anchors := {}
	for entry in map_data.get("objects", []):
		anchors[entry["id"]] = entry["position"]
		if entry.get("lamp") is Dictionary and entry.get("visible", false):
			var at := _point(entry.position)
			TownGround.flagstone(self, at, Vector2(3.6, 2.7) * _scale, Color("ae804a", 0.15))
			TownGround.flagstone(self, at, Vector2(2.3, 1.65) * _scale, Color("b98a4e", 0.20))
	for link in route.get("links", []):
		if anchors.has(link[0]) and anchors.has(link[1]):
			var a := _point(anchors[link[0]])
			var b := _point(anchors[link[1]])
			var next: String = link[1] if link[0] == here else link[0] if link[1] == here else ""
			if commands.has(next):
				draw_line(a, b, Color("89ad95"), 3.0, true)
			else:
				draw_dashed_line(a, b, Color("988359"), 2.0, 6.0)
	for entry in map_data.get("objects", []):
		var position := _point(entry["position"])
		var reachable := commands.has(entry.id)
		var hover: bool = entry.id == _route_hover
		var edge := Color("b3e6cf") if reachable else Color("92cbb5") if entry.get("cleared", false) else ACCENT
		if reachable:
			draw_circle(position, 14, Color(edge, 0.32 if hover else 0.18), true, -1, true)
		draw_circle(position, 8, Color("111d1e"))
		draw_circle(position, 8, edge, false, 2, true)
		if font != null:
			var label := _route_label(entry)
			var box := _route_label_box(entry.id, position, label)
			if _has_route_art():
				var backing := Color(0.09, 0.08, 0.067, 0.82) if slice.get("region") == "RG02" \
					else Color(0.06, 0.085, 0.07, 0.82)
				draw_rect(box.grow(2.0), backing)
			_label(box.position + Vector2(0, font.get_ascent(impact_font_size)), label,
				edge if hover else TEXT, impact_font_size)
	var player := _point(map_data["position"])
	draw_circle(player, 14, Color("645738"))
	draw_colored_polygon(PackedVector2Array([player+Vector2(0,-9),player+Vector2(7,0),player+Vector2(0,9),player+Vector2(-7,0)]), ACCENT)


func _route_label(entry: Dictionary) -> String:
	if not slice.get("tutorial_area", false):
		return str(entry.get("name", entry.id))
	if entry.id == "D" and slice.get("observation") is Dictionary:
		return "远眺 · 已记录"
	return SITE_LABELS.get(entry.id, entry.id)


func _route_label_box(id: String, anchor: Vector2, label: String) -> Rect2:
	var offset := Vector2(10, -9)
	if slice.get("region") == "RG02":
		offset = FORTRESS_LABEL_OFFSETS.get(id, offset)
	var extent := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, impact_font_size)
	var at := anchor + offset - Vector2(0, font.get_ascent(impact_font_size))
	if at.x + extent.x > size.x - 18:
		at.x = anchor.x - extent.x - 14
	at = at.clamp(Vector2(_overlook_width + 16.0, 16), Vector2(size.x - extent.x - 16, size.y - extent.y - 44))
	return Rect2(at, extent)


func _sync_unit_markers() -> void:
	var actors: Array = slice.get("actors", [])
	if actors.is_empty():
		actors = slice.get("party", [])
	if _show_deployment:
		actors = actors + map_data.get("enemy_preview", [])
	if _layout_cells.is_empty() or (not _town and not _battle_mode) or (_town_yard and not _show_deployment):
		actors = []
	var living_cells := {}
	for actor: Dictionary in actors:
		if float(actor.get("hp", 0)) <= 0 or not actor.get("deployed", true):
			continue
		var grid: Variant = actor.get("pos", actor.get("position"))
		if grid is Array and grid.size() == 2:
			living_cells[cell_index(grid)] = true
	var entries: Array[Dictionary] = []
	for index in range(actors.size()):
		var actor: Dictionary = actors[index]
		var id: String = actor.get("instance_id", actor.get("id", ""))
		var modelled: bool = stage.actors.has(id)
		var down := float(actor.get("hp", 0)) <= 0
		if (down and not modelled) or not actor.get("deployed", true):
			continue
		var grid: Variant = actor.get("pos", actor.get("position"))
		if not grid is Array or grid.size() != 2:
			continue
		var cell := cell_index(grid)
		if not coordinate_map.has(cell):
			continue
		var pos_px: Vector2 = stage.foot_pixel(id) if modelled else _point(grid)
		var sort_y: float = coordinate_map[cell].y
		entries.append({"index": index, "actor": actor, "id": id, "modelled": modelled,
			"down": down, "cell": cell, "pos_px": pos_px, "sort_y": sort_y})
	entries.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if a.down != b.down:
			return a.down
		if not is_equal_approx(float(a.sort_y), float(b.sort_y)):
			return float(a.sort_y) < float(b.sort_y)
		return int(a.index) < int(b.index)
	)
	var retained := {}
	var focus := battle_focus_id if slice.get("phase") == "BATTLE" else selected_id
	var radius := clampf(_scale * 0.37, 12.0, 16.0) if _sideways else minf(17.0, _scale * 0.53)
	for entry: Dictionary in entries:
		var actor: Dictionary = entry.actor
		var id: String = entry.id
		var modelled: bool = entry.modelled
		var down: bool = entry.down
		var cell: Vector2i = entry.cell
		var marker: Dictionary = _unit_markers.get(id, {})
		if marker.is_empty():
			var item := Node2D.new()
			var label := Node2D.new()
			marker = {"node": item, "label": label, "appearance": {}, "label_style": {}, "label_box": Rect2(), "label_extent": Rect2()}
			_unit_markers[id] = marker
			label.set_meta("actor_id", id)
			_units.add_child(item)
			_unit_labels.add_child(label)
			item.draw.connect(_draw_unit_marker.bind(id))
			label.draw.connect(_draw_unit_label.bind(id))
		var item: Node2D = marker.node
		var target_index := retained.size()
		if item.get_index() != target_index:
			_units.move_child(item, target_index)
		if marker.label.get_index() != target_index:
			_unit_labels.move_child(marker.label, target_index)
		retained[id] = true
		var health := clampf(float(actor.hp) / maxf(1.0, float(actor.max_hp)), 0.0, 1.0) if not down and actor.has("max_hp") else -1.0
		var enemy: bool = actor.get("side") == "enemy"
		var kind: String = str(actor.get("kind", actor.get("unit_id", "")))
		var loading_model: bool = not modelled and not down and stage.is_model_pending(kind, enemy)
		var appearance := {"modelled": modelled, "loading": loading_model, "down": down, "enemy": enemy, "sideways": _sideways,
			"focused": id == focus, "barrier": not down and int(actor.get("private_shield", actor.get("boss_barrier", 0))) > 0,
			"shared_shield": not down and actor.has("shared_protection"), "radius": radius}
		var badge: String = "" if _show_deployment and enemy else str(actor.get("badge", ""))
		if badge.is_empty() and not enemy:
			badge = _ally_badge(actor, int(entry.index) + 1)
		if actor.has("concealment"):
			badge += " 雾"
		if actor.has("pin_until"):
			badge += " 限移"
		var label_style := {"enemy": enemy, "modelled": modelled or loading_model, "down": down, "sideways": _sideways,
			"co_located": down and living_cells.has(cell), "radius": radius, "badge": badge,
			"health": health, "badge_font_size": impact_font_size if (modelled or loading_model) else 14}
		if marker.appearance != appearance:
			marker.appearance = appearance
			item.queue_redraw()
		if marker.label_style != label_style:
			marker.label_style = label_style
			marker.label.queue_redraw()
		marker.root = stage.actors[id].node.global_position if modelled else null
		item.position = entry.pos_px
		marker.label.position = item.position
	for id in _unit_markers.keys():
		if not retained.has(id):
			var item: Node2D = _unit_markers[id].node
			_units.remove_child(item)
			item.queue_free()
			var label: Node2D = _unit_markers[id].label
			_unit_labels.remove_child(label)
			label.queue_free()
			_unit_markers.erase(id)


const ALLY_BADGE_SHORT := {"S01": "盾", "S02": "战", "S03": "弓", "M01": "枪", "M02": "药", "M03": "弩", "M04": "雾"}


static func _ally_badge(actor: Dictionary, fallback_index: int) -> String:
	var kind := str(actor.get("unit_id", actor.get("kind", "")))
	var id := str(actor.get("instance_id", actor.get("id", "")))
	var suffix := id.get_slice("-", id.get_slice_count("-") - 1) if id.contains("-") else ""
	if ALLY_BADGE_SHORT.has(kind):
		return ALLY_BADGE_SHORT[kind] + suffix
	var label := str(actor.get("display_name", actor.get("name", ""))).strip_edges()
	if not label.is_empty():
		var parts := label.split(" ", false)
		if parts.size() >= 2 and parts[-1].length() <= 2:
			return parts[0].left(1) + parts[-1]
		return label.left(2)
	return str(fallback_index)


static func _enemy_base(point: Vector2, radius: float) -> PackedVector2Array:
	return _enemy_diamond(point, radius, radius)


static func _enemy_diamond(point: Vector2, rx: float, ry: float) -> PackedVector2Array:
	return PackedVector2Array([point + Vector2(0, -ry), point + Vector2(rx, 0),
		point + Vector2(0, ry), point + Vector2(-rx, 0)])


static func _ellipse_points(center: Vector2, rx: float, ry: float, steps := 24) -> PackedVector2Array:
	var points := PackedVector2Array()
	for i in range(steps):
		var angle := TAU * float(i) / float(steps)
		points.append(center + Vector2(cos(angle) * rx, sin(angle) * ry))
	return points


func _draw_unit_marker(id: String) -> void:
	unit_marker_draws += 1
	var marker: Dictionary = _unit_markers[id]
	var item: Node2D = marker.node
	var style: Dictionary = marker.appearance
	var radius: float = style.radius
	var sideways: bool = style.get("sideways", false)
	var ry := radius * 0.64 if sideways else radius
	var rx := radius * 1.05 if sideways else radius
	var ink := DANGER if style.enemy else Color("b3bc8c")
	var rim := Color(0.54, 0.56, 0.55, 0.42) if style.down else ink
	if style.modelled or style.get("loading", false):
		var loading_only: bool = not style.modelled and style.get("loading", false)
		if sideways:
			var shadow_center := Vector2(0.5, 2.0)
			var shadow_alpha := 0.12 if loading_only else (0.10 if style.down else 0.18)
			item.draw_colored_polygon(_ellipse_points(shadow_center, rx * 1.48, ry * 1.45, 20),
				Color(0.05, 0.04, 0.03, shadow_alpha))
			if not loading_only:
				item.draw_colored_polygon(_ellipse_points(shadow_center, rx * 1.15, ry * 1.15, 20),
					Color(0.04, 0.03, 0.02, 0.15 if style.down else 0.30))
		var base := Color(0.10, 0.14, 0.14, 0.42) if loading_only else (Color(0.14, 0.15, 0.15, 0.28) if style.down else Color(0.08, 0.12, 0.12, 0.68))
		var poly := _enemy_diamond(Vector2.ZERO, rx, ry) if style.enemy else _ellipse_points(Vector2.ZERO, rx, ry, 24)
		item.draw_colored_polygon(poly, base)
		poly.append(poly[0])
		if not style.down and not loading_only:
			item.draw_polyline(poly, Color(0.06, 0.06, 0.05, 0.72), 3.2, true)
		item.draw_polyline(poly, Color(rim, 0.55) if loading_only else rim, 1.1 if (style.down or loading_only) else 1.7, true)
	elif style.enemy:
		item.draw_colored_polygon(_enemy_diamond(Vector2.ZERO, rx, ry), ink)
	else:
		item.draw_colored_polygon(_ellipse_points(Vector2.ZERO, rx, ry, 24), ink)
	if style.focused:
		for direction in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			var corner := Vector2(direction.x * (rx + 4.0), direction.y * (ry + 4.0))
			var arm := PackedVector2Array([corner - Vector2(direction.x * 7.5, 0), corner,
				corner - Vector2(0, direction.y * 6.5)])
			item.draw_polyline(arm, Color(0.05, 0.06, 0.05, 0.85), 3.8, true)
			item.draw_polyline(arm, Color("ffe29c"), 2.1, true)
	if style.barrier:
		var arc := PackedVector2Array()
		for i in range(17):
			var angle := lerpf(-PI * 0.92, PI * 0.92, float(i) / 16.0)
			arc.append(Vector2(cos(angle) * (rx + 5.0), sin(angle) * (ry + 4.0)))
		item.draw_polyline(arc, Color("d2c7ad"), 2.8, true)
	if style.shared_shield:
		for start in [-PI * 0.17, PI * 0.83]:
			var arc := PackedVector2Array()
			for i in range(7):
				var angle := lerpf(start, start + PI * 0.34, float(i) / 6.0)
				arc.append(Vector2(cos(angle) * (rx + 7.0), sin(angle) * (ry + 5.5)))
			item.draw_polyline(arc, Color("edbe84"), 2.4, true)


func _draw_unit_label(id: String) -> void:
	unit_label_draws += 1
	var marker: Dictionary = _unit_markers[id]
	var item: Node2D = marker.label
	var style: Dictionary = marker.label_style
	var radius: float = style.radius
	var sideways: bool = style.get("sideways", false)
	var down: bool = style.get("down", false)
	marker.label_box = Rect2()
	marker.label_extent = Rect2()
	if style.get("co_located", false):
		return
	var foot_gap := (radius * 0.64 + 1.5) if sideways else (radius + 1.0)
	var gauge_y := foot_gap + (14.0 if style.modelled else 4.0)
	var extent := Rect2()
	if font != null and not style.badge.is_empty():
		var token: String = style.badge
		var px: int = style.badge_font_size
		if not _badge_widths.has(px):
			_badge_widths[px] = {}
		var widths: Dictionary = _badge_widths[px]
		if not widths.has(token):
			widths[token] = font.get_string_size(token, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		var width: float = widths[token]
		var baseline := Vector2(-width * 0.5, 5)
		var color := Color("21190f")
		if style.modelled:
			var plate := Rect2(baseline.x - 4.0, foot_gap, ceilf(width) + 8.0, px + 4.0)
			marker.label_box = plate
			extent = plate
			if down:
				item.draw_rect(plate, Color(0.15, 0.15, 0.15, 0.42))
				item.draw_rect(plate, Color(0.56, 0.58, 0.57, 0.30), false, 1.0)
				color = Color(0.70, 0.65, 0.63, 0.56) if style.enemy else Color(0.63, 0.70, 0.68, 0.56)
			else:
				item.draw_rect(plate, Color(0.14, 0.11, 0.09, 0.90))
				var rim := Color("f6a073", 0.48) if style.enemy else Color("b3bc8c", 0.42)
				item.draw_rect(plate, rim, false, 1.0)
				color = Color("ffd6bd") if style.enemy else Color("e8dbbc")
			baseline.y = plate.get_center().y + (font.get_ascent(px) - font.get_descent(px)) * 0.5
			gauge_y = plate.end.y + 2.0
		else:
			extent = Rect2(-radius, -radius, radius * 2.0, radius * 2.0)
		item.draw_string(font, baseline, token, HORIZONTAL_ALIGNMENT_LEFT, -1, px, color)
	if down and style.modelled:
		var width := clampf(radius * 2.35, 26.0, 38.0)
		var gauge := Rect2(-width * 0.5, gauge_y, width, 3.5)
		item.draw_rect(gauge.grow(1.0), Color(0.08, 0.10, 0.10, 0.32))
		item.draw_rect(gauge, Color(0.34, 0.36, 0.36, 0.38))
		extent = extent.merge(gauge.grow(1.0)) if extent.has_area() else gauge.grow(1.0)
	elif style.health >= 0.0:
		var width := clampf(radius * 2.55, 28.0, 42.0)
		var gauge := Rect2(-width * 0.5, gauge_y, width, 5.0)
		item.draw_rect(gauge.grow(1.0), Color("1c140e"))
		item.draw_rect(gauge, Color("554738"))
		item.draw_rect(Rect2(gauge.position, Vector2(width * style.health, gauge.size.y)), DANGER if style.enemy else Color("b3bc8c"))
		extent = extent.merge(gauge.grow(1.0)) if extent.has_area() else gauge.grow(1.0)
	marker.label_extent = extent


static func impact_text(row: Dictionary) -> String:
	var parts: PackedStringArray = []
	if row.get("salt_arc_missed", false):
		parts.append("盐弧落空")
	if row.get("conceal_revealed", false):
		parts.append("攻击显形")
	var missed: String = row.get("goblin_miss", "")
	if not missed.is_empty():
		parts.append("侧袭落空" if missed == "EN19-A" else "钉脚弩落空")
	if row.has("sweep_push"):
		parts.append("被推移" if row.sweep_push else "未推移")
	if row.get("side_step_blocked", false):
		parts.append("侧步受阻")
	if row.has("ward"):
		parts.append("代受")
	if int(row.get("damage", 0)) > 0:
		parts.append("−%d" % int(row.damage))
	if int(row.get("healed", 0)) > 0:
		parts.append("回复 %d" % int(row.healed))
	if int(row.get("absorbed", 0)) > 0:
		parts.append("抵消 %d" % int(row.absorbed))
	if int(row.get("shared_shield", 0)) > 0:
		parts.append("共享盾 +%d" % int(row.shared_shield))
	if int(row.get("bone_guard", 0)) > 0:
		parts.append("架刀 +%d" % int(row.bone_guard))
	if row.has("delay_until"):
		parts.append("延至第 %d 拍" % int(row.delay_until))
	if row.get("down", false):
		parts.append("倒地")
	return "  ".join(parts)


func _annotation_obstacles() -> Array[Rect2]:
	var avoid: Array[Rect2] = []
	for marker: Dictionary in _unit_markers.values():
		var extent: Rect2 = marker.get("label_extent", marker.label_box)
		if extent.has_area():
			avoid.append(Rect2(marker.label.position + extent.position, extent.size).grow(4.0))
	return avoid


func _annotation_bounds() -> Rect2:
	return Rect2(Vector2(9, 9), (size - Vector2(18, 26)).max(Vector2.ZERO))


func _draw_combat_impacts() -> void:
	if font == null:
		return
	var cards: Array[Dictionary] = []
	for actor in slice.get("actors", []):
		var impact: Dictionary = impacts.get(actor.id, {})
		if impact.is_empty() or not coordinate_map.has(cell_index(actor.pos)):
			continue
		var priority := 5 if actor.id == battle_focus_id else 3 if impact.get("down", false) else 1
		if priority == 1 and (int(impact.get("choir_healed", 0)) > 0 or impact.get("salt_arc_missed", false)
				or impact.get("conceal_revealed", false) or impact.has("goblin_miss")
				or impact.has("sweep_push") or impact.get("side_step_blocked", false)):
			priority = 4
		var protection := impact.has("ward") or impact.has("shared_shield") or impact.has("bone_guard")
		var support: bool = protection or int(impact.get("healed", 0)) > 0 or int(impact.get("absorbed", 0)) > 0
		var delayed := impact.has("delay_until")
		if priority == 1:
			priority = 3 if delayed or protection else 2 if support else 1
		var ink := DANGER if impact.get("down", false) or not support else Color("b3e6cf")
		if delayed and not impact.get("down", false):
			ink = Color("ddbeff")
		var anchor: Vector2 = stage.head_pixel(actor.id)
		if anchor == Vector2.INF:
			anchor = _point(actor.pos) - Vector2(0.0, _scale * 0.6)
		anchor = anchor.clamp(Vector2(20.0, 24.0), (size - Vector2(20.0, 50.0)).max(Vector2(20.0, 24.0)))
		cards.append({"priority": priority, "anchor": anchor, "ink": ink,
			"text": "%s  %s" % [actor.badge, impact_text(impact)]})
	cards.sort_custom(func(a, b): return a.priority > b.priority)
	var avoid := _annotation_obstacles()
	for badge: Dictionary in _drawn_weak_points:
		avoid.append(badge.box.grow(4.0))
	for key: Dictionary in _drawn_warning_keys:
		avoid.append(key.box.grow(4.0))
	var occupied: Array[Rect2] = []
	for card in cards:
		if occupied.size() == 3:
			break
		var text: String = card.text
		var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, impact_font_size).x + 14.0
		var height := float(impact_font_size + 10)
		var anchor: Vector2 = card.anchor
		var preferred: Array[Vector2] = [Vector2(-width * 0.5, -height - 10.0),
			Vector2(12.0, -height - 8.0), Vector2(-width - 12.0, -height - 8.0)]
		var chosen := AnnotationLayout.place(Vector2(width, height), anchor, _annotation_bounds(), avoid, preferred)
		if not chosen.has_area():
			continue
		var edge: Color = card.ink
		var pin := anchor.clamp(chosen.position, chosen.end)
		_overlay.draw_line(anchor, pin, Color(edge, 0.72), 1.3, true)
		_overlay.draw_rect(chosen, Color(0.07, 0.12, 0.12, 0.94))
		_overlay.draw_rect(chosen, Color(edge, 0.80), false, 1.3)
		_overlay.draw_string(font, chosen.position + Vector2(7, height - 7), text,
			HORIZONTAL_ALIGNMENT_LEFT, -1, impact_font_size, edge)
		occupied.append(chosen)
		avoid.append(chosen.grow(4.0))
		_drawn_impacts.append({"box": chosen, "text": text, "anchor": anchor})


static func _choir_support(intent: Dictionary) -> bool:
	return intent.get("move_id") == "EN15-A" and intent.get("kind") == "heal"


static func conceal_support(intent: Dictionary) -> bool:
	return intent.get("move_id") == "EN08-A" and intent.get("kind") == "conceal"


static func side_step_intent(intent: Dictionary) -> bool:
	return intent.get("move_id") == "EL04-B"


static func warning_numbers(current: Dictionary) -> Dictionary:
	var numbers := {}
	for action in current.get("actions", []):
		if action.get("side") == "enemy" and not _choir_support(action) and not conceal_support(action) \
				and not side_step_intent(action) and not action.get("locked_cells", []).is_empty():
			numbers[action.action_id] = numbers.size() + 1
	return numbers if numbers.size() > 1 else {}


func _layout_danger_cells() -> void:
	_drawn_warning_keys.clear()
	_danger_cells.clear()
	_danger_areas.clear()
	var numbers := warning_numbers(danger)
	for action in danger.get("actions", []):
		if action["side"] != "enemy" or _choir_support(action) or conceal_support(action) or side_step_intent(action):
			continue
		var cells := {}
		var roll_call: bool = action.get("move_id") == "MG01-C"
		for pair in action.get("locked_cells", []):
			var cell := cell_index(pair)
			if not coordinate_map.has(cell):
				continue
			cells[cell] = true
			if not _danger_cells.has(cell):
				_danger_cells[cell] = {"sources": {}, "roll_call": false}
			var mark: Dictionary = _danger_cells[cell]
			mark.sources[action.actor_id] = true
			mark.roll_call = mark.roll_call or roll_call
		if not cells.is_empty():
			_danger_areas.append({"id": action.action_id, "source": action.actor_id, "cells": cells,
				"roll_call": roll_call, "salt_arc": action.get("move_id") == "EN05-A",
				"due": int(action.get("due", danger.tick)), "paths": _warning_boundary(cells),
				"number": numbers.get(action.action_id, 0)})


func _warning_boundary(cells: Dictionary) -> Array[PackedVector2Array]:
	# Integer lattice coordinates let adjacent hexes share identical vertices.
	var edges := {}
	for cell: Vector2i in cells:
		var center := Vector2i(2 * cell.x + cell.y, 3 * cell.y)
		for i in range(6):
			if not cells.has(cell + HEX_NEIGHBORS[i]):
				edges[center + HEX_VERTICES[i]] = center + HEX_VERTICES[(i + 1) % 6]
	var paths: Array[PackedVector2Array] = []
	while not edges.is_empty():
		var first: Vector2i = edges.keys().front()
		var at := first
		var path := PackedVector2Array()
		while true:
			var world := Vector2(float(at.x) * sqrt(3.0) * 0.5, float(at.y) * 0.5)
			path.append(_center + ShieldStage.project_ground(world, _sideways) * _scale)
			var next: Vector2i = edges[at]
			edges.erase(at)
			at = next
			if at == first:
				break
		paths.append(path)
	return paths


func _draw_danger_ranges(canvas: CanvasItem, foreground: bool) -> void:
	for area in _danger_areas:
		var focused: bool = area.source == battle_focus_id
		var urgent: bool = area.due - int(danger.tick) <= 1
		var shadow := Color("432930") if area.roll_call else Color("54291f")
		var ink := Color("e0b8dc") if area.roll_call else Color("ef9e6e")
		if area.salt_arc:
			shadow = Color("253749")
			ink = Color("afe4ef")
		if focused or urgent:
			ink = ink.lerp(Color("fff0c9"), 0.52)
		var width := 3.0 if focused or urgent else 2.2
		for path: PackedVector2Array in area.paths:
			if foreground:
				# Only short strokes on the near rim go over occupied spaces.
				for i in path.size():
					var start := path[i]
					var end := path[(i + 1) % path.size()]
					var edge := (end - start).normalized()
					var near := -edge.x > 0.45
					if not near and not focused:
						continue
					var a := start.lerp(end, 0.23)
					var b := start.lerp(end, 0.77)
					canvas.draw_line(a, b, shadow if near else Color(shadow, 0.80), width + 3.0 if near else 3.6, true)
					canvas.draw_line(a, b, ink if near else Color(ink, 0.90), width if near else 1.65, true)
				continue
			var outline := PackedVector2Array()
			var bevel := minf(4.5, _scale * 0.12)
			for i in path.size():
				var at := path[i]
				outline.append(at.move_toward(path[posmod(i - 1, path.size())], bevel))
				outline.append(at.move_toward(path[(i + 1) % path.size()], bevel))
			outline.append(outline[0])
			canvas.draw_polyline(outline, shadow, width + 3.0, true)
			canvas.draw_polyline(outline, ink, width, true)


func _draw_locked_edges() -> void:
	var due := -1
	for action: Dictionary in danger.get("actions", []):
		if action.get("move_id") == "EN18-A" and action.has("edge"):
			_draw_locked_edge(action.edge, false)
			var at := int(action.due)
			due = at if due < 0 else mini(due, at)
	var closed: Variant = danger.get("closed_edge")
	if closed is Dictionary:
		_draw_locked_edge(closed.edge, true)
		_draw_edge_status("封锁边 · 禁行中")
	elif due >= 0:
		var remaining := maxi(0, due - int(danger.tick))
		_draw_edge_status("封锁边 · %d 拍后" % remaining if remaining > 0 else "封锁边 · 本拍生效")


func _draw_edge_status(text: String) -> void:
	if font == null:
		return
	var ink := Color("ffe6a9")
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, impact_font_size).x + 20.0
	var card := Rect2(13.0, 13.0, width, impact_font_size + 13.0)
	_overlay.draw_rect(card, Color("3e2924", 0.94))
	_overlay.draw_rect(card, ink, false, 1.5)
	_overlay.draw_string(font, card.position + Vector2(10.0, impact_font_size + 4.0),
		text, HORIZONTAL_ALIGNMENT_LEFT, -1, impact_font_size, ink)


func _draw_locked_edge(edge: Array, closed: bool) -> void:
	if edge.size() != 2:
		return
	var a := cell_index(edge[0])
	var b := cell_index(edge[1])
	var side := HEX_NEIGHBORS.find(b - a)
	if side < 0 or not coordinate_map.has(a) or not coordinate_map.has(b):
		return
	var midpoint := Vector2i(2 * a.x + a.y, 3 * a.y)
	var ends := PackedVector2Array()
	for i: int in [side, (side + 1) % 6]:
		var lattice: Vector2i = midpoint + HEX_VERTICES[i]
		var world := Vector2(float(lattice.x) * sqrt(3.0) * 0.5, float(lattice.y) * 0.5)
		ends.append(_center + ShieldStage.project_ground(world, _sideways) * _scale)
	var dark := Color("3e2924")
	var ink := Color("ffe6a9")
	if closed:
		_overlay.draw_line(ends[0], ends[1], dark, 9.0, true)
		_overlay.draw_line(ends[0], ends[1], ink, 3.0, true)
		var cap := (ends[1] - ends[0]).orthogonal().normalized() * 5.0
		for end: Vector2 in ends:
			_overlay.draw_line(end - cap, end + cap, dark, 6.0, true)
			_overlay.draw_line(end - cap, end + cap, ink, 2.0, true)
	else:
		_overlay.draw_dashed_line(ends[0], ends[1], dark, 7.0, 6.0)
		_overlay.draw_dashed_line(ends[0], ends[1], ink, 3.0, 6.0)


func _draw_support_targets() -> void:
	for action: Dictionary in danger.get("actions", []):
		var choir := _choir_support(action)
		if not choir and not conceal_support(action):
			continue
		var ink := Color("9fe7c6") if choir else Color("d9c4fa")
		for raw_cell in action.get("locked_cells", []):
			var cell := cell_index(raw_cell)
			if not coordinate_map.has(cell):
				continue
			_draw_hex_highlight(_overlay, cell, Color(ink, 0.10), ink, 2.8)
			var point: Vector2 = coordinate_map[cell] + Vector2(_scale * 0.6, -_scale * 0.24)
			if choir:
				_overlay.draw_circle(point, 8.0, Color("20443c"), true, -1.0, true)
				_overlay.draw_line(point - Vector2(4.0, 0.0), point + Vector2(4.0, 0.0), ink, 2.0, true)
				_overlay.draw_line(point - Vector2(0.0, 4.0), point + Vector2(0.0, 4.0), ink, 2.0, true)
			else:
				var diamond := _enemy_base(point, 8.0)
				_overlay.draw_colored_polygon(diamond, Color("383048"))
				diamond.append(diamond[0])
				_overlay.draw_polyline(diamond, ink, 1.8, true)


func _draw_movement_previews() -> void:
	for action: Dictionary in danger.get("actions", []):
		if action.get("side") != "enemy":
			continue
		if side_step_intent(action) and not action.get("locked_cells", []).is_empty():
			_draw_movement_arrow(action.get("origin"), action.locked_cells[0], Color("b7d7ef"), false)
		for plan: Dictionary in action.get("push_destinations", []):
			_draw_movement_arrow(plan.get("from"), plan.get("to"), Color("ffe6ac"), true)


func _draw_movement_arrow(origin: Variant, destination: Variant, ink: Color, dashed: bool) -> void:
	if not origin is Array or origin.size() != 2 or not destination is Array or destination.size() != 2:
		return
	var first := cell_index(origin)
	var last := cell_index(destination)
	if not coordinate_map.has(first) or not coordinate_map.has(last) or first == last:
		return
	var start: Vector2 = coordinate_map[first]
	var stop: Vector2 = coordinate_map[last]
	var tail := start.lerp(stop, 0.23)
	var tip := start.lerp(stop, 0.77)
	var back := (tail - tip).normalized() * clampf(_scale * 0.30, 6.0, 10.0)
	_overlay.draw_line(tail, tip, Color("252d32"), 4.8, true)
	if dashed:
		_overlay.draw_dashed_line(tail, tip, ink, 2.4, 5.0)
	else:
		_overlay.draw_line(tail, tip, ink, 2.4, true)
	for angle: float in [-0.55, 0.55]:
		_overlay.draw_line(tip, tip + back.rotated(angle), ink, 2.4, true)


func _draw_weak_points() -> void:
	_drawn_weak_points.clear()
	if font == null:
		return
	for actor: Dictionary in slice.get("actors", []):
		var seam: Dictionary = actor.get("shell_seam", {})
		var gland: Dictionary = actor.get("salt_gland", {})
		if seam.is_empty() and gland.is_empty():
			continue
		var cell := cell_index(actor.pos)
		if not coordinate_map.has(cell):
			continue
		var text := "壳缝 · 侧后物理" if seam.get("requires_side_or_rear", false) else "壳缝"
		var ink := Color("ffe6a9")
		if not gland.is_empty():
			var defense := "侧后魔防" if gland.requires_side_or_rear else "魔防"
			text = "盐腺 · %s %s" % [defense, str(int(gland.magic_defense_modifier)).replace("-", "−")]
			ink = Color("afe4ef")
		var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, impact_font_size).x + 16.0
		var point: Vector2 = coordinate_map[cell]
		var avoid := _annotation_obstacles()
		for key: Dictionary in _drawn_warning_keys:
			avoid.append(key.box.grow(4.0))
		for other: Dictionary in _drawn_weak_points:
			avoid.append(other.box.grow(4.0))
		var preferred: Array[Vector2] = [Vector2(-width * 0.5, -58.0)]
		var badge := AnnotationLayout.place(Vector2(width, impact_font_size + 9.0), point, _annotation_bounds(), avoid, preferred)
		if not badge.has_area():
			continue
		var label_pos := badge.position
		_drawn_weak_points.append({"id": actor.id, "box": badge, "text": text})
		_overlay.draw_line(point, point.clamp(badge.position, badge.end), Color(ink, 0.65), 1.2, true)
		_overlay.draw_rect(badge, Color("3e2924", 0.94))
		_overlay.draw_rect(badge, ink, false, 1.5)
		_overlay.draw_string(font, label_pos + Vector2(8.0, impact_font_size + 2.0),
			text, HORIZONTAL_ALIGNMENT_LEFT, -1, impact_font_size, ink)


func _draw_law_target() -> void:
	if font == null:
		return
	for law: Dictionary in danger.get("laws", []):
		var cell := _actor_cell(law.target)
		if not coordinate_map.has(cell):
			continue
		var ink := Color("f7d4ef")
		_draw_hex_highlight(_overlay, cell, Color(ink, 0.10), ink, 3.2)
		var targets: Array = slice.get("actors", []).filter(func(actor: Dictionary) -> bool:
			return actor.get("id") == law.target)
		var name := str(targets[0].get("display_name", law.target)) if not targets.is_empty() else str(law.target)
		var title := "法令点名 · %s · %d 拍 · 反制 %d/%d" % [name, maxi(0, int(law.due) - int(danger.tick)),
			int(law.progress), int(law.threshold)]
		var width := font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, impact_font_size).x + 20.0
		var card := Rect2((size.x - width) * 0.5, 13.0, width, impact_font_size + 13.0)
		_overlay.draw_rect(card, Color("291d2c", 0.94))
		_overlay.draw_rect(card, ink, false, 1.5)
		_overlay.draw_string(font, card.position + Vector2(10.0, impact_font_size + 4.0),
			title, HORIZONTAL_ALIGNMENT_LEFT, -1, impact_font_size, ink)


func _warning_key_layout() -> Array[Dictionary]:
	var keys: Array[Dictionary] = []
	if font == null or _danger_areas.size() < 2:
		return keys
	var bounds := _annotation_bounds()
	var height := float(impact_font_size + 7)
	var label_rects: Array[Rect2] = []
	var body_rects: Array[Rect2] = []
	for marker: Dictionary in _unit_markers.values():
		var foot: Vector2 = marker.node.position
		var unit_extent: Rect2 = marker.get("label_extent", marker.label_box)
		if unit_extent.has_area():
			label_rects.append(Rect2(marker.label.position + unit_extent.position, unit_extent.size).grow(3.0))
		if marker.appearance.modelled and not marker.appearance.down:
			var half_w := maxf(14.0, _scale * 0.44)
			var top := _scale * 1.45
			body_rects.append(Rect2(foot - Vector2(half_w, top), Vector2(half_w * 2.0, top)))
	for area: Dictionary in _danger_areas:
		var label := str(area.number)
		var label_size := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, impact_font_size)
		var extent := Vector2(maxf(height, label_size.x + 10.0), height)
		var best := -INF
		var placement := {}
		for path: PackedVector2Array in area.paths:
			var count := path.size()
			var signed_area := 0.0
			for i in count:
				var p0 := path[i]
				var p1 := path[(i + 1) % count]
				signed_area += p0.x * p1.y - p1.x * p0.y
			var winding := 1.0 if signed_area >= 0.0 else -1.0
			for i in count:
				var start := path[i]
				var end := path[(i + 1) % count]
				var outward := (end - start).normalized().orthogonal() * winding
				var prev := path[posmod(i - 1, count)]
				var prev_out := (start - prev).normalized().orthogonal() * winding
				var bisector := outward + prev_out
				bisector = bisector.normalized() if bisector.length_squared() > 0.01 else outward
				var anchors := [
					{"pos": (start + end) * 0.5, "dir": outward, "bonus": 2.0},
					{"pos": start, "dir": bisector, "bonus": 0.0},
				]
				for item: Dictionary in anchors:
					var anchor: Vector2 = item.pos
					var dir: Vector2 = item.dir
					for distance: float in [height * 0.78, height * 1.32, height * 1.95, height * 2.60]:
						var box := Rect2(anchor + dir * distance - extent * 0.5, extent)
						if not bounds.encloses(box) or keys.any(func(key: Dictionary) -> bool: return box.grow(4).intersects(key.box)):
							continue
						var score := -22.0 * dir.y - distance * 0.75 + float(item.bonus)
						if label_rects.any(func(rect: Rect2) -> bool: return box.intersects(rect)):
							continue
						if body_rects.any(func(rect: Rect2) -> bool: return box.intersects(rect)):
							score -= 180.0
						var box_center := box.get_center()
						for other_area: Dictionary in _danger_areas:
							if other_area.id == area.id:
								continue
							for other_path: PackedVector2Array in other_area.paths:
								if Geometry2D.is_point_in_polygon(box_center, other_path):
									score -= 45.0
									break
						if score > best:
							best = score
							placement = {"id": area.id, "source": area.source, "number": area.number,
								"box": box, "anchor": anchor, "label": label, "text_width": label_size.x}
		if placement.is_empty() and not area.paths.is_empty():
			var anchor: Vector2 = area.paths[0][0]
			var obstacles: Array[Rect2] = label_rects.duplicate()
			for key: Dictionary in keys:
				obstacles.append(key.box.grow(4.0))
			var box := AnnotationLayout.place(extent, anchor, bounds, obstacles)
			if box.has_area():
				placement = {"id": area.id, "source": area.source, "number": area.number,
					"box": box, "anchor": anchor, "label": label, "text_width": label_size.x}
		if not placement.is_empty():
			keys.append(placement)
	return keys


func _draw_warning_keys() -> void:
	_drawn_warning_keys = _warning_key_layout()
	for key: Dictionary in _drawn_warning_keys:
		var box: Rect2 = key.box
		var focused: bool = key.source == battle_focus_id
		var edge := Color("ffe2a6") if focused else Color("e6bd91")
		var dark := Color("33251e")
		_overlay.draw_line(key.anchor, box.get_center(), dark, 3.2, true)
		_overlay.draw_line(key.anchor, box.get_center(), edge, 1.2, true)
		_overlay.draw_rect(box, edge if focused else dark)
		_overlay.draw_rect(box, dark if focused else edge, false, 1.2)
		var baseline := (box.size.y + font.get_ascent(impact_font_size) - font.get_descent(impact_font_size)) * 0.5
		_overlay.draw_string(font, box.position + Vector2((box.size.x - key.text_width) * 0.5, baseline),
			key.label, HORIZONTAL_ALIGNMENT_LEFT, -1, impact_font_size, dark if focused else TEXT)


func _gui_input(event: InputEvent) -> void:
	if _explore_walk_mode:
		_explore_gui_input(event)
		return
	if _route_input and not _town and not _battle_mode:
		if event is InputEventMouseMotion:
			_set_route_hover(_route_at(event.position))
		elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
			var site := _route_at(event.position)
			if event.pressed:
				_route_press = site
			else:
				var requested := _route_press
				_route_press = ""
				if not requested.is_empty() and requested == site and not get_viewport().gui_is_dragging():
					if site == OVERLOOK_INSPECTION:
						overlook_requested.emit()
					else:
						route_site_selected.emit(site)
			accept_event()
		return
	if slice.get("phase") == "BATTLE" and slice.get("battle_memory", {}).is_empty():
		if event is InputEventMouseMotion:
			_update_battle_cursor(event.position)
			var next_cell := _cell_at(event.position)
			if next_cell != _battle_hover_cell:
				_battle_hover_cell = next_cell
				queue_redraw()
		elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
			var target := _battle_actor_at(event.position)
			if event.pressed:
				_pressed_battle_actor = target
			else:
				var selected := _pressed_battle_actor
				_pressed_battle_actor = ""
				if not selected.is_empty() and selected == target and not get_viewport().gui_is_dragging():
					battle_actor_selected.emit(selected)
			accept_event()
		return
	if _show_deployment and event is InputEventMouseMotion and _deployment_drag == null:
		var candidate := _cell_at(event.position)
		var next_deploy := candidate if candidate in _deployment_cells().map(cell_index) else Vector2i(999, 999)
		if next_deploy != _deploy_hover_cell:
			_deploy_hover_cell = next_deploy
			queue_redraw()
	if event is InputEventMouseButton and not event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if not get_viewport().gui_is_dragging():
			if deployment_open or town_inspection:
				var member := _deployment_member(event.position)
				if not member.is_empty():
					deployment_selected.emit(member)
					accept_event()
					return
			var cell := _cell_at(event.position)
			var field_cell := not _town_full_bleed and coordinate_map.has(cell)
			var town_cell := _town_full_bleed and deployment_open and cell in _deployment_cells().map(cell_index)
			if field_cell or town_cell:
				cell_selected.emit(cell)
				accept_event()
			elif _town_yard and _town_full_bleed:
				town_background_pressed.emit()
				accept_event()


func set_route_input(enabled: bool) -> void:
	if _route_input == enabled:
		return
	_route_input = enabled
	if not enabled:
		_clear_route_hover()
		queue_redraw()


func _route_at(point: Vector2) -> String:
	if _overlook_width > 53.0 and _overlook_bounds().has_point(point):
		return OVERLOOK_INSPECTION
	if _town or _battle_mode:
		return ""
	var commands: Dictionary = slice.get("route", {}).get("map_actions", {})
	var pin_distance := 20.0 * 20.0
	var label_distance := INF
	var pin := ""
	var label := ""
	for entry in map_data.get("objects", []):
		if not commands.has(entry.id):
			continue
		var anchor := _point(entry.position)
		var distance := point.distance_squared_to(anchor)
		if distance < pin_distance:
			pin = entry.id
			pin_distance = distance
		elif font != null and distance < label_distance \
				and _route_label_box(entry.id, anchor, _route_label(entry)).grow(3.0).has_point(point):
			label = entry.id
			label_distance = distance
	return label if pin.is_empty() else pin


func _clear_route_hover() -> void:
	_route_press = ""
	_set_route_hover("")


func _clear_battle_pointer() -> void:
	_pressed_battle_actor = ""
	if _battle_hover_cell != Vector2i(999, 999):
		_battle_hover_cell = Vector2i(999, 999)
		queue_redraw()
	if _route_hover.is_empty():
		mouse_default_cursor_shape = CURSOR_ARROW


func _update_battle_cursor(point: Vector2) -> void:
	mouse_default_cursor_shape = CURSOR_ARROW if _battle_annotation_at(point).is_empty() else CURSOR_POINTING_HAND


func _set_route_hover(id: String) -> void:
	if _route_hover != id:
		_route_hover = id
		mouse_default_cursor_shape = CURSOR_ARROW if id.is_empty() else CURSOR_POINTING_HAND
		queue_redraw()


func _input(event: InputEvent) -> void:
	if _deployment_drag != null and event.is_action_pressed("ui_cancel") and cancel_deployment_drag():
		get_viewport().set_input_as_handled()
		return
	if _discard_drag_release and event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_discard_drag_release = false
		if not event.pressed:
			get_viewport().set_input_as_handled()
			return
	if deployment_open and event is InputEventMouse:
		# Resolve the drop from the same input event as the dragged preview.
		_pointer = make_input_local(event).position
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
			var viewport := get_viewport()
			var drag: Variant = viewport.gui_get_drag_data()
			if _is_deployment_drag(drag) and viewport.gui_get_hovered_control() == self:
				# Godot discards rejected hover targets before it processes the release.
				var destination: Dictionary = deployment_target.call(drag.deploy_member, _cell_at(_pointer))
				if destination.get("report_budget_rejection", false):
					deployment_rejected.emit(destination.error)


func _cell_at(point: Vector2) -> Vector2i:
	for cell: Vector2i in coordinate_map:
		var center: Vector2 = coordinate_map[cell]
		if point.distance_squared_to(center) < _scale * _scale \
			and Geometry2D.is_point_in_polygon(point, _hex(center, _scale * 0.96)):
			return cell
	return Vector2i(999, 999)


func _get_drag_data(point: Vector2) -> Variant:
	if not deployment_open:
		return null
	var id := _deployment_member(point)
	return null if id.is_empty() else begin_deployment_drag(point, id, "board")


func _deployment_member(point: Vector2) -> String:
	var id: String = stage.pick_actor(point, true)
	if not id.is_empty():
		return id
	var cell := _cell_at(point)
	for member in slice.get("party", []):
		if member.deployed and cell_index(member.position) == cell:
			return member.instance_id
	return ""


func _battle_annotation_at(point: Vector2) -> String:
	for key: Dictionary in _drawn_warning_keys:
		if key.box.has_point(point):
			return key.source
	for down_pass in [false, true]:
		for index in range(_unit_labels.get_child_count() - 1, -1, -1):
			var label := _unit_labels.get_child(index) as Node2D
			var id: String = label.get_meta("actor_id")
			var marker: Dictionary = _unit_markers[id]
			if bool(marker.label_style.get("down", false)) != down_pass:
				continue
			if marker.label_box.has_point(point - label.position):
				return id
	return ""


func _battle_actor_at(point: Vector2) -> String:
	var id := _battle_annotation_at(point)
	if not id.is_empty():
		return id
	id = stage.pick_actor(point)
	if not id.is_empty():
		return id
	var cell := _cell_at(point)
	for actor in slice.get("actors", []):
		if actor.pos is Array and cell_index(actor.pos) == cell and float(actor.hp) > 0:
			return actor.id
	return ""


func focus_battle_actor(id: String) -> void:
	if battle_focus_id == id:
		return
	battle_focus_id = id
	_sync_unit_markers()
	if _battle_mode or not _danger_areas.is_empty():
		queue_redraw()
	if not impacts.is_empty() or not _danger_cells.is_empty():
		_overlay.queue_redraw()


func begin_deployment_drag(_local: Vector2, id: String, origin := "party") -> Variant:
	if not deployment_open:
		return null
	var members: Array = slice.get("town_roster", {}).get("home", []) if origin == "home" else slice.get("party", [])
	for member in members:
		if member.instance_id != id:
			continue
		if not _town_full_bleed and (not member.deployable or int(member.injury_days) > 0):
			return null
		var preview := PanelContainer.new()
		preview.position = Vector2(14, 17)
		preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var style := _whistle_plate()
		for edge in [SIDE_LEFT, SIDE_RIGHT]:
			style.set_content_margin(edge, 10)
		for edge in [SIDE_TOP, SIDE_BOTTOM]:
			style.set_content_margin(edge, 6)
		preview.add_theme_stylebox_override("panel", style)
		_drag_label = Label.new()
		_drag_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_drag_label.add_theme_font_override("font", font)
		_drag_label.add_theme_font_size_override("font_size", 16)
		_drag_label.text = member.get("display_name", "队员")
		preview.add_child(_drag_label)
		set_drag_preview(preview)
		_deployment_drag = {"deploy_member": id, "caption": _drag_label.text, "origin": origin}
		return _deployment_drag
	return null


func _is_deployment_drag(data: Variant) -> bool:
	return deployment_open and data is Dictionary and is_same(data, _deployment_drag)


func preview_roster_drop(data: Variant, hint: String) -> bool:
	if not _is_deployment_drag(data):
		return false
	_clear_drop_hint()
	if is_instance_valid(_drag_label):
		_drag_label.text = data.caption + " · " + hint
	return true


func take_roster_drop(data: Variant) -> bool:
	if not _is_deployment_drag(data):
		return false
	_deployment_drag = null
	return true


func cancel_deployment_drag() -> bool:
	if _deployment_drag == null:
		return false
	var viewport := get_viewport()
	var active := viewport.gui_is_dragging() and is_same(viewport.gui_get_drag_data(), _deployment_drag)
	if active:
		_discard_drag_release = true
		viewport.gui_cancel_drag()
	else:
		_finish_deployment_drag()
	return active


func _can_drop_data(_position: Vector2, data: Variant) -> bool:
	if not _is_deployment_drag(data):
		return false
	deployment_drop_zone_left.emit()
	_drop_cell = _cell_at(_pointer)
	var destination: Dictionary = deployment_target.call(data.deploy_member, _drop_cell)
	_drop_allowed = not destination.has("error")
	if is_instance_valid(_drag_label):
		_drag_label.text = data.caption + " · " + (destination.get("hint", "可部署") if _drop_allowed else destination.error)
	_overlay.queue_redraw()
	return _drop_allowed


func _drop_data(_position: Vector2, data: Variant) -> void:
	if _is_deployment_drag(data):
		# Submitting the drop closes deployment until its own receipt arrives.
		_deployment_drag = null
		deployment_dropped.emit(data.deploy_member, _cell_at(_pointer))


func _clear_drop_hint() -> void:
	_drop_cell = Vector2i(999, 999)
	_drop_allowed = false
	if _deploy_hover_cell != Vector2i(999, 999):
		_deploy_hover_cell = Vector2i(999, 999)
		queue_redraw()
	if _overlay != null:
		_overlay.queue_redraw()


func _build_reserve_zone() -> void:
	reserve_zone = PanelContainer.new()
	reserve_zone.name = "ReserveDrop"
	reserve_zone.position = Vector2(30, 24)
	reserve_zone.hide()
	_reserve_style = _whistle_plate()
	_reserve_style.bg_color = Color("2d261fee")
	_reserve_style.set_corner_radius_all(2)
	for edge in [SIDE_LEFT, SIDE_RIGHT]:
		_reserve_style.set_content_margin(edge, 13)
	for edge in [SIDE_TOP, SIDE_BOTTOM]:
		_reserve_style.set_content_margin(edge, 8)
	reserve_zone.add_theme_stylebox_override("panel", _reserve_style)
	_reserve_label = Label.new()
	_reserve_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_reserve_label.add_theme_font_size_override("font_size", 17)
	_reserve_label.add_theme_color_override("font_color", TEXT)
	reserve_zone.add_child(_reserve_label)
	reserve_zone.set_drag_forwarding(Callable(), _can_put_in_reserve, _put_in_reserve)
	reserve_zone.mouse_exited.connect(_clear_reserve_hint)
	add_child(reserve_zone)


func _can_put_in_reserve(_position: Vector2, data: Variant) -> bool:
	if not _is_deployment_drag(data):
		return false
	for member in slice.get("party", []):
		if member.instance_id == data.deploy_member and member.deployed:
			_clear_drop_hint()
			_reserve_style.border_color = Color("a4e0c4")
			if is_instance_valid(_drag_label):
				_drag_label.text = data.caption + " · 撤下部署"
			return true
	return false


func _put_in_reserve(_position: Vector2, data: Variant) -> void:
	if _is_deployment_drag(data):
		_deployment_drag = null
		deployment_withdrawn.emit(data.deploy_member)


func _clear_reserve_hint() -> void:
	if _reserve_style != null:
		_reserve_style.border_color = Color("826d4a")


func _notification(what: int) -> void:
	if what == NOTIFICATION_DRAG_END:
		_finish_deployment_drag()


func _finish_deployment_drag() -> void:
	_deployment_drag = null
	_clear_drop_hint()
	_clear_reserve_hint()
	_drag_label = null
	deployment_drop_zone_left.emit()
