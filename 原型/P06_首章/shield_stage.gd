extends Control

signal geometry_ready
signal window_visibility_changed(hidden: bool)

const Profiles = preload("res://actor_profiles.gd")
const Actor = Profiles.Actor
const Melee = Profiles.Melee
const Bow = Profiles.Bow
const Crossbow = Profiles.Crossbow
const Targeted = Profiles.Targeted
const Spear = Profiles.Spear
const Hero = Profiles.Hero
const Mimic = Profiles.Mimic
const DualSac = Profiles.DualSac
const Echo = Profiles.Echo
const Wasp = Profiles.Wasp
const RingGuard = Profiles.RingGuard
const SkeletonEnemy = Profiles.SkeletonEnemy
const Ado = Profiles.Ado
const Mg02 = Profiles.Mg02
const Mg03 = Profiles.Mg03
const Mg04 = Profiles.Mg04
const Demon = Profiles.Demon
const Admin = Profiles.Admin
const En02 = Profiles.En02
const GoblinCrossbow = Profiles.GoblinCrossbow
const EnemyCast = Profiles.EnemyCast
static var GENERAL_CAST_MOVES: Dictionary = Profiles.GENERAL_CAST_MOVES


const MirrorCourtKit = preload("res://mirror_court_kit.gd")
const SaltCrossingKit = preload("res://salt_crossing_kit.gd")
const ForgeCrossingKit = preload("res://forge_crossing_kit.gd")
const CitadelRingKit = preload("res://citadel_ring_kit.gd")
const FortressKit = preload("res://fortress_kit.gd")
const TownKit = preload("res://town_kit.gd")
const BattleRenderProfile = preload("res://battle_render_profile.gd")
const BattleHitFlash = preload("res://battle_hit_flash.gdshader")
signal explore_pose(center: Vector2)
signal explore_arrived
signal explore_pipeline_ready

const COMMANDER_EXPLORE_MODEL := "res://assets/heroes/H07_Runtime.glb"
const COMMANDER_DEDICATED_MODEL := "res://assets/commander/Commander_Runtime.glb"
const COMMANDER_EXPLORE_ID := "__explore_commander__"
const MODEL_PATH: String = Profiles.STANDARD.S01.model
const ADO_PATH := Profiles.ADO_MODEL
const FORTRESS := Profiles.FORTRESS
const ADO_ASSET := Profiles.ADO_ASSET
const GRAY_OAK := "res://assets/gray_oak/"
const SMALL_ARROW_NOSE := 0.22
const STING_NOSE := 0.16
const CONCURRENT_MODEL_LOADS := 4
const SIDE_PITCH := PI * 44.0 / 180.0
const SIDE_TURN := -PI / 3.0
const SIDE_UNIT_SCALE := 1.20
const MAP_UNIT_SCALE := 1.52
const FACINGS := [Vector2(1, 0), Vector2(0.5, 0.8660254), Vector2(-0.5, 0.8660254),
	Vector2(-1, 0), Vector2(-0.5, -0.8660254), Vector2(0.5, -0.8660254)]

var enabled := true
var show_spear := true
var reduced := false
var battle_id := ""
var actors: Dictionary = {}
var seen: Dictionary = {}
var audit := {"clips": {}, "contacts": 0, "absorptions": 0, "events": 0, "peak_models": 0,
	"melee_peak": 0, "melee_skill_releases": 0, "melee_skill_misses": 0,
	"bow_peak": 0, "bow_shots": {}, "bow_flights": 0, "bow_flight_meshes_created": 0,
	"aid_peak": 0, "aid_actions": {}, "aid_contacts": 0, "aid_flights": 0,
	"crossbow_peak": 0, "crossbow_shots": {}, "crossbow_flights": 0,
	"mist_peak": 0, "mist_casts": {}, "mist_delays": {}, "mist_flights": 0,
	"spear_peak": 0, "spear_windups": 0, "spear_releases": 0, "spear_hits": 0,
	"spear_misses": 0, "spear_cancels": 0, "spear_blocks": 0,
	"enemy_spear_peak": 0, "enemy_spear_windups": 0, "enemy_spear_releases": {},
	"enemy_spear_hits": 0, "enemy_spear_misses": 0, "enemy_spear_downs": 0,
	"mimic_peak": 0, "mimic_windups": 0, "mimic_releases": 0, "mimic_downs": 0,
	"mimic_prepared_before_battle": false,
	"echo_peak": 0, "echo_windups": 0, "echo_releases": {}, "echo_downs": 0,
	"wasp_peak": 0, "sting_windups": 0, "sting_releases": {}, "sting_flights": 0, "wasp_downs": 0,
	"ado_seen": false, "ado_phases": [], "ado_releases": 0, "ado_downs": 0,
	"ado_windups": {}, "ado_moves": {}, "ado_shields": 0, "ado_cues": [], "field_props": {},
	"sev_shots": {},
	"ado_prepared_before_battle": false, "viewport_resizes_in_battle": 0, "scenery_updates": 0,
	"bone_arrows": {}, "bone_arrow_flights": 0, "goblin_bolts": {},
	"hero_peak": 0, "hero_kinds": {}, "hero_skills": {}}
var marks: Dictionary = {}
var ado_traces: Dictionary = {}
var cells: Dictionary = {}
var viewport_3d: SubViewport
var camera: Camera3D
var _ground_origin := Vector3.ZERO
var _ground_x := Vector3.ZERO
var _ground_y := Vector3.ZERO
var _ground_facings: Array[float] = []
var model: PackedScene
var actor_travels: Dictionary = {}
var aid_capsules: Dictionary = {}
var mist_visual: SphereMesh
var sting_visual: CylinderMesh
var small_arrow_visual: CylinderMesh
var flying_projectiles: Array[MeshInstance3D] = []
var spare_projectiles: Array[MeshInstance3D] = []
var projectile_tweens: Dictionary = {}
var spear_model: PackedScene
var _optional_model_available: Dictionary = {}
var spear_warmed := false
var skeletons_warmed := false
var gray_oak_warmed := false
var _warmed_creatures := {}
var mimic_warmed: bool:
	get: return _warmed_creatures.has("EN01")
var echo_warmed: bool:
	get: return _warmed_creatures.has("EN06")
var wasp_warmed: bool:
	get: return _warmed_creatures.has("EN03")
var scenery: Dictionary = {}
var _scenery_placements: Dictionary = {}
var _scenery_projection_dirty := true
var scene_assets: Dictionary = {}
var _scene_load_queue: Array[String] = []
var _scene_loads: Dictionary = {}
var _scenes_ready_to_present: Array[String] = []
var _actor_attachment_frames: Dictionary = {}
var _actor_attachment_pending := false
var profile_assets := false
var asset_load_timings: Array[Dictionary] = []
var model_dispatch_timings: Array[Dictionary] = []
var actor_attachment_timings: Array[Dictionary] = []
var contact_timings: Array[Dictionary] = []
var scenery_timings: Array[Dictionary] = []
var travel_library: AnimationLibrary
var is_ready := false
var focused_pause := false
var window_hidden := false
var battle_vfx_contacts: Dictionary = {}
var battle_render_profile_active := false
var _environment: Environment
var _key_light: DirectionalLight3D
var _rim_light: DirectionalLight3D
var _hit_flash_material: ShaderMaterial
var _hit_holds: Dictionary = {}
var timers: Array[Tween] = []
var warmup_pawn: Node3D
var ado_prepared: Node3D
var ado_preview: SubViewport
var ado_preview_drawn := false
var _explore_active := false
var _explore_tween: Tween
var _explore_idle_tween: Tween
var _explore_track := PackedVector2Array()
var _explore_pending_track := PackedVector2Array()
var _explore_pending_axis := Vector2.ZERO
var _explore_track_duration := 0.16
var _explore_pipeline_emitted := false
var _explore_hold_active := false
var _explore_travel := 0.0
var _explore_axis := Vector2.ZERO
var explore_commander_asset := ""
var _explore_facing := 0
var _explore_scale := 1.0
var _explore_origin := Vector2.ZERO
var _camera_home := Vector3.ZERO

var side_view := false
var deployment_handoffs := 0
var contact_occluders: Array[String] = []


static func project_ground(point: Vector2, sideways: bool) -> Vector2:
	if not sideways:
		return point
	var turned := point.rotated(SIDE_TURN)
	return Vector2(turned.x, turned.y * sin(SIDE_PITCH))


static func project_axial(q: float, r: float, sideways := true) -> Vector2:
	return project_ground(Vector2(sqrt(3.0) * (q + r * 0.5), 1.5 * r), sideways)


static func unit_scale(sideways: bool) -> float:
	return SIDE_UNIT_SCALE if sideways else MAP_UNIT_SCALE


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	if not enabled:
		return
	viewport_3d = SubViewport.new()
	viewport_3d.own_world_3d = true
	viewport_3d.transparent_bg = true
	viewport_3d.render_target_update_mode = SubViewport.UPDATE_DISABLED
	viewport_3d.gui_disable_input = true
	add_child(viewport_3d)
	var display := TextureRect.new()
	display.mouse_filter = MOUSE_FILTER_IGNORE
	display.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	display.texture = viewport_3d.get_texture()
	display.show_behind_parent = true
	add_child(display)
	display.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var fill := WorldEnvironment.new()
	_environment = Environment.new()
	_environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	fill.environment = _environment
	viewport_3d.add_child(fill)
	_key_light = DirectionalLight3D.new()
	_rim_light = DirectionalLight3D.new()
	BattleRenderProfile.configure(_environment, _key_light, _rim_light, false)
	viewport_3d.add_child(_key_light)
	viewport_3d.add_child(_rim_light)
	_hit_flash_material = ShaderMaterial.new()
	_hit_flash_material.shader = BattleHitFlash
	camera = Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	viewport_3d.add_child(camera)
	camera.position = Vector3(0, 13, 10)
	camera.look_at(Vector3.ZERO)
	_update_ground_projection()
	is_ready = true
	visible = false
	if DisplayServer.get_name() == "headless":
		_prepare_shield(_load_scene(MODEL_PATH))
	else:
		_load_scene(MODEL_PATH, true)


func _prepare_shield(source: PackedScene) -> void:
	if source == null:
		return
	var profile: Dictionary = Profiles.STANDARD.S01
	travel_library = Actor.in_place_travel(source, profile.clips.travel, profile.get("require_root_track", true))
	if travel_library == null:
		push_error("P06 shield has no advance Root position track")
		return
	model = source


func _warmup() -> void:
	# Compile the compatibility skin/material variant while the sidecar opens.
	# Rendering a tiny hidden viewport avoids a cold first draw in combat.
	var pawn := _warm_sample(viewport_3d, "S01", model, Vector3(0, -0.65, 0), -0.6)
	if pawn != null:
		_draw_warmup(pawn, 2.6)


func _warm_sample(parent: Node, kind: String, source: PackedScene, point: Vector3, yaw := 0.0) -> Node3D:
	var pawn := _mount_actor(parent, kind, source)
	if pawn != null:
		pawn.snap(point, yaw, false, true)
	return pawn


func _draw_warmup(pawn: Node3D, extent: float) -> void:
	warmup_pawn = pawn
	hide()
	camera.size = extent
	viewport_3d.size = Vector2i(96, 96)
	_schedule_board_draw()


func _finish_warmup() -> void:
	warmup_pawn.hide()
	warmup_pawn.queue_free()
	warmup_pawn = null
	audit.mimic_prepared_before_battle = mimic_warmed
	geometry_ready.emit()


func prepare_mimic() -> void:
	_preview_creatures({"EN01": Vector3(0, -0.3, 0)}, 2.8)


func prepare_creature(kind: String) -> void:
	var id := "EN03" if kind == "EN03" else "EN06"
	_preview_creatures({id: Vector3(0, -0.45, 0)}, 2.6)


func _preview_creatures(positions: Dictionary, extent: float) -> void:
	if not is_ready or not battle_id.is_empty() or DisplayServer.get_name() == "headless":
		return
	if _warmed_creatures.has_all(positions.keys()):
		return
	var preview := _actor_preview(96, extent)
	for kind: String in positions:
		var source := _load_scene(Profiles.entries[kind].model, true)
		if _warm_sample(preview, kind, source, positions[kind]) == null:
			preview.queue_free()
			return
	if positions.has("EN03"):
		var dart := MeshInstance3D.new()
		dart.mesh = _sting_mesh()
		dart.position = Vector3(0.52, 0.23, 0.0)
		preview.add_child(dart)
	_warmed_creatures.merge(positions)
	preview.render_target_update_mode = SubViewport.UPDATE_ONCE
	RenderingServer.frame_post_draw.connect(func() -> void:
		if positions.has("EN01"):
			audit.mimic_prepared_before_battle = true
		preview.queue_free()
	, CONNECT_ONE_SHOT)


func prepare_gray_oak() -> void:
	if not is_ready or gray_oak_warmed or warmup_pawn != null or not battle_id.is_empty():
		return
	if DisplayServer.get_name() == "headless":
		gray_oak_warmed = true
		return
	var wall := _scene("SM_Wall_Short.glb")
	if wall == null:
		return
	var source := _load_scene(Profiles.entries["EN01"].model, true) if not mimic_warmed else null
	if not mimic_warmed and source == null:
		return
	gray_oak_warmed = true
	var warmup := Node3D.new()
	viewport_3d.add_child(warmup)
	if not mimic_warmed:
		if _warm_sample(warmup, "EN01", source, Vector3.ZERO) != null:
			_warmed_creatures["EN01"] = Vector3.ZERO
	var sample := wall.instantiate() as Node3D
	warmup.add_child(sample)
	sample.position = Vector3(0.55, 0, -0.35)
	_draw_warmup(warmup, 2.8)


func prepare_skeletons() -> void:
	_preview_creatures({"EN21": Vector3(-0.55, -0.42, 0), "EN22": Vector3(0.55, -0.42, 0)}, 3.3)
	skeletons_warmed = _warmed_creatures.has_all(Profiles.SKELETON_KINDS)


func _scene(asset: String) -> PackedScene:
	return _load_scene(GRAY_OAK + asset, true)


func _load_scene(path: String, background := false) -> PackedScene:
	if scene_assets.has(path):
		if DisplayServer.get_name() != "headless" and path in _scenes_ready_to_present:
			return null
		return scene_assets[path]
	# A foreground request must not synchronously wait for an already queued read.
	# All GPU scenes use the dispatcher; headless checks retain synchronous semantics.
	if DisplayServer.get_name() != "headless":
		if not _scene_loads.has(path) and path not in _scene_load_queue:
			_scene_load_queue.append(path)
			_wake_model_dispatch()
		return null
	var started := Time.get_ticks_usec() if profile_assets else 0
	var source := load(path) as PackedScene
	scene_assets[path] = source
	if profile_assets:
		asset_load_timings.append({"path": path, "started_usec": started,
			"load_usec": Time.get_ticks_usec() - started, "background": false})
	return source


func _poll_scene_loads() -> void:
	if _scene_loads.is_empty():
		return
	for path: String in _scene_loads.keys():
		var status := ResourceLoader.load_threaded_get_status(path)
		if status == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			continue
		var source: PackedScene
		if status == ResourceLoader.THREAD_LOAD_LOADED:
			source = ResourceLoader.load_threaded_get(path) as PackedScene
		if source == null:
			push_warning("P06 model could not be loaded: " + path)
		scene_assets[path] = source
		if profile_assets:
			var started: int = _scene_loads[path]
			asset_load_timings.append({"path": path, "started_usec": started,
				"load_usec": Time.get_ticks_usec() - started, "background": true, "loaded": source != null})
		_scene_loads.erase(path)
		if source != null:
			_scenes_ready_to_present.append(path)


func _start_queued_loads() -> void:
	while _scene_loads.size() < CONCURRENT_MODEL_LOADS and not _scene_load_queue.is_empty():
		var path: String = _scene_load_queue.pop_front()
		if ResourceLoader.load_threaded_request(path, "PackedScene") == OK:
			_scene_loads[path] = Time.get_ticks_usec() if profile_assets else 0
		else:
			scene_assets[path] = null
			push_warning("P06 could not queue model: " + path)


func set_scenery(placements: Dictionary) -> void:
	if not is_ready or warmup_pawn != null:
		return
	var changed := false
	for id in scenery.keys():
		if not placements.has(id) or placements[id].asset != _scenery_placements[id].asset:
			scenery[id].hide()
			scenery[id].queue_free()
			scenery.erase(id)
			_scenery_placements.erase(id)
			changed = true
	for id in placements:
		var row: Dictionary = placements[id]
		if not _scenery_projection_dirty and row == _scenery_placements.get(id):
			continue
		if not scenery.has(id):
			var started := Time.get_ticks_usec() if profile_assets else 0
			var part: Node3D
			if row.asset == "explore-material-cache":
				part = _explore_material_cache()
			elif TownKit.supports(row.asset):
				var source := _load_scene(TownKit.TOWN_ASSET_PATHS[row.asset], true)
				if source != null:
					part = TownKit.piece(row.asset, source)
			elif row.asset.begins_with("fortress-") or row.asset.begins_with("town-"):
				part = FortressKit.piece(row.asset)
			elif MirrorCourtKit.supports(row.asset):
				part = MirrorCourtKit.piece(row.asset)
			elif SaltCrossingKit.supports(row.asset):
				part = SaltCrossingKit.piece(row.asset)
			elif ForgeCrossingKit.supports(row.asset):
				part = ForgeCrossingKit.piece(row.asset)
			elif CitadelRingKit.supports(row.asset):
				part = CitadelRingKit.piece(row.asset)
			else:
				var resource := _scene(row.asset)
				if resource != null:
					part = resource.instantiate()
			if part == null:
				continue
			scenery[id] = part
			viewport_3d.add_child(part)
			if profile_assets:
				scenery_timings.append({"id": id, "asset": row.asset, "started_usec": started,
					"build_usec": Time.get_ticks_usec() - started})
		var prop: Node3D = scenery[id]
		prop.position = _world(row.pixel)
		prop.scale = Vector3.ONE * float(row.scale)
		prop.rotation.y = float(row.yaw)
		if prop is MultiMeshInstance3D:
			prop.material_override = FortressKit.backdrop_material() if row.get("backdrop", false) else null
		_scenery_placements[id] = row.duplicate()
		audit.field_props[id] = row.asset
		changed = true
	_scenery_projection_dirty = false
	if changed:
		audit.scenery_updates += 1
	_update_scene_visibility(changed)


func _explore_material_cache() -> Node3D:
	var crate := Node3D.new()
	var tones := {}
	for ink: String in ["6d5036", "93704a", "413e35", "b38b50"]:
		var material := StandardMaterial3D.new()
		material.albedo_color = Color(ink)
		material.roughness = 0.9
		tones[ink] = material
	var parts := [
		[Vector3(0, .27, 0), Vector3(1.20, .54, .78), "6d5036"],
		[Vector3(0, .56, 0), Vector3(1.23, .10, .80), "93704a"],
		[Vector3(0, .13, .40), Vector3(1.18, .065, .045), "93704a"],
		[Vector3(0, .39, .40), Vector3(1.18, .061, .045), "93704a"],
		[Vector3(0, .48, .423), Vector3(.13, .13, .045), "b38b50"],
	]
	for x: float in [-0.43, 0.43]:
		parts.append([Vector3(x, .33, .414), Vector3(.092, .59, .045), "413e35"])
		parts.append([Vector3(x, .624, 0), Vector3(.092, .037, .81), "413e35"])
	for part: Array in parts:
		var plank := BoxMesh.new()
		plank.size = part[1]
		plank.material = tones[part[2]]
		var model_part := MeshInstance3D.new()
		model_part.position = part[0] + Vector3(0.48, 0.0, -0.44)
		model_part.mesh = plank
		crate.add_child(model_part)
	return crate


func _update_scene_visibility(redraw: bool) -> void:
	var show_stage := not battle_id.is_empty() or not actors.is_empty() or not scenery.is_empty()
	if visible != show_stage:
		visible = show_stage
		redraw = true
	if redraw:
		_schedule_board_draw()


func prepare_spear() -> void:
	if not show_spear or not is_ready or spear_warmed or warmup_pawn != null or not battle_id.is_empty():
		return
	if not _load_spear():
		return
	spear_warmed = true
	if DisplayServer.get_name() == "headless":
		return
	var pawn := _warm_sample(viewport_3d, "M01", spear_model, Vector3(0, -0.65, 0), -0.6)
	if pawn != null:
		_draw_warmup(pawn, 2.6)


func _load_spear() -> bool:
	if spear_model == null:
		spear_model = _load_scene(Profiles.SPEAR_MODEL, true)
	return spear_model != null


func prefetch_ado() -> void:
	if is_ready and DisplayServer.get_name() != "headless":
		_load_scene(ADO_PATH, true)


func prefetch_contact_models(kinds: Array) -> void:
	if not is_ready or DisplayServer.get_name() == "headless":
		return
	for kind in kinds:
		if not (kind is String):
			continue
		var profile: Dictionary = Profiles.entries.get(kind, {})
		if profile.get("prefetch", false) and _profile_available(kind, profile):
			_load_scene(profile.model, true)


func _profile_available(kind: String, profile: Dictionary) -> bool:
	if profile.get("spear_setting", false) and not show_spear:
		return false
	if not profile.get("optional", false):
		return true
	if not _optional_model_available.has(kind):
		_optional_model_available[kind] = ResourceLoader.exists(profile.model)
	return _optional_model_available[kind]


func is_model_pending(kind: String, enemy := false) -> bool:
	if not enabled or not is_ready:
		return false
	return _supports_enemy(kind) if enemy else _supports_deployment(kind)


func _ado_visual_pending() -> bool:
	return ADO_PATH in _scene_load_queue or _scene_loads.has(ADO_PATH) or ADO_PATH in _scenes_ready_to_present \
		or (ado_prepared != null and (not ado_preview_drawn or focused_pause or window_hidden))


func _has_model_work() -> bool:
	return not _scene_load_queue.is_empty() or not _scene_loads.is_empty() \
		or (not focused_pause and not window_hidden \
			and (_actor_attachment_pending or not _scenes_ready_to_present.is_empty()))


func _wake_model_dispatch() -> void:
	if _has_model_work() and not get_tree().process_frame.is_connected(_dispatch_models):
		get_tree().process_frame.connect(_dispatch_models)


func _dispatch_models() -> void:
	# Background reads do not need the animation process to be running.
	var started := Time.get_ticks_usec() if profile_assets else 0
	_poll_scene_loads()
	_start_queued_loads()
	var polled := Time.get_ticks_usec() if profile_assets else 0
	var path := ""
	var prepared := polled
	var refresh := false
	if not focused_pause and not window_hidden and _actor_attachment_pending:
		_actor_attachment_pending = false
		refresh = true
	elif not focused_pause and not window_hidden and not _scenes_ready_to_present.is_empty():
		path = _scenes_ready_to_present.pop_front()
		if path == MODEL_PATH:
			_prepare_shield(scene_assets[path])
			if model != null and cells.is_empty() and warmup_pawn == null:
				_warmup()
		elif path == ADO_PATH:
			_prepare_ado_view(scene_assets[path])
		if profile_assets:
			prepared = Time.get_ticks_usec()
		refresh = path != ADO_PATH or ado_prepared == null
	if refresh and (_explore_active or not cells.is_empty()):
		geometry_ready.emit()
	if profile_assets:
		model_dispatch_timings.append({"path": path, "started_usec": started, "dispatch_usec": polled - started,
			"prepare_usec": prepared - polled, "geometry_usec": Time.get_ticks_usec() - prepared})
	if not _has_model_work():
		get_tree().process_frame.disconnect(_dispatch_models)


func stop_background_loading() -> Vector2i:
	var outstanding := Vector2i(_scene_loads.size(), _scene_load_queue.size())
	if get_tree().process_frame.is_connected(_dispatch_models):
		get_tree().process_frame.disconnect(_dispatch_models)
	_scene_load_queue.clear()
	_scenes_ready_to_present.clear()
	_actor_attachment_pending = false
	return outstanding


func _actor_preview(edge: int, extent: float) -> SubViewport:
	var preview := SubViewport.new()
	preview.own_world_3d = true
	preview.size = Vector2i(edge, edge)
	preview.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(preview)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-54, -37, 0)
	preview.add_child(light)
	var lens := Camera3D.new()
	lens.projection = Camera3D.PROJECTION_ORTHOGONAL
	lens.size = extent
	preview.add_child(lens)
	lens.position = Vector3(0, 13, 10)
	lens.look_at(Vector3.ZERO)
	return preview


func _prepare_ado_view(resource: PackedScene) -> void:
	ado_preview = _actor_preview(80, 3.3)
	ado_prepared = _warm_sample(ado_preview, "MG01", resource, Vector3(0, -0.72, 0), -0.6)
	if ado_prepared == null:
		ado_preview.queue_free()
		ado_preview = null
		return
	ado_preview.add_child(FortressKit.piece("fortress-rubble"))
	_schedule_ado_preview_draw()


func _schedule_ado_preview_draw() -> void:
	if ado_preview == null or ado_preview_drawn:
		return
	ado_preview.render_target_update_mode = SubViewport.UPDATE_DISABLED if window_hidden else SubViewport.UPDATE_ONCE
	var connected := RenderingServer.frame_post_draw.is_connected(_ado_preview_finished)
	if window_hidden and connected:
		RenderingServer.frame_post_draw.disconnect(_ado_preview_finished)
	elif not window_hidden and not connected:
		RenderingServer.frame_post_draw.connect(_ado_preview_finished, CONNECT_ONE_SHOT)


func _ado_preview_finished() -> void:
	ado_preview_drawn = ado_prepared != null
	if ado_preview_drawn and not focused_pause and not window_hidden:
		geometry_ready.emit()


func _take_ado() -> Node3D:
	var pawn := ado_prepared
	if pawn != null:
		audit.ado_prepared_before_battle = ado_preview_drawn
		pawn.reparent(viewport_3d, false)
		ado_prepared = null
		ado_preview.queue_free()
		ado_preview = null
	return pawn


func set_geometry(points: Dictionary, radius: float, sideways := false) -> void:
	cells = points
	if not is_ready or warmup_pawn != null or size.x < 2 or size.y < 2:
		return
	var requested := Vector2i(size.round())
	var extent := size.y / maxf(radius * unit_scale(sideways), 1.0)
	if viewport_3d.size == requested and is_equal_approx(camera.size, extent) and side_view == sideways:
		return
	if not battle_id.is_empty():
		audit.viewport_resizes_in_battle += 1
	viewport_3d.size = requested
	camera.size = extent
	side_view = sideways
	# The exploration map can cover many more cells than a battle. Keep
	# ground-plane samples inside the near plane at the wider ortho extent.
	var eye := Vector3(0, sin(SIDE_PITCH), cos(SIDE_PITCH)) * 16.5 if side_view else Vector3(0, 13, 10)
	camera.position = eye * maxf(1.0, extent / 18.0)
	_camera_home = camera.position
	camera.look_at(Vector3.ZERO)
	_update_ground_projection()
	_scenery_projection_dirty = true
	for token in actors.values():
		var point := _world(_at(token.row.pos))
		var facing := _facing(int(token.row.facing))
		var down := float(token.row.hp) <= 0
		if down and not battle_id.is_empty() and token.node is Actor:
			# The results panel can resize the viewport while a defeat clip is playing.
			token.node.position = point
			token.node.destination = point
			token.node.heading = facing
		else:
			token.node.snap(point, facing, down, reduced or battle_id.is_empty())
		_sync_pose(token.node, token.row, true)
	_schedule_board_draw()


func _schedule_board_draw() -> void:
	if not is_ready:
		return
	if warmup_pawn != null:
		viewport_3d.render_target_update_mode = SubViewport.UPDATE_DISABLED if window_hidden else SubViewport.UPDATE_ONCE
		var connected := RenderingServer.frame_post_draw.is_connected(_finish_warmup)
		if window_hidden and connected:
			RenderingServer.frame_post_draw.disconnect(_finish_warmup)
		elif not window_hidden and not connected:
			RenderingServer.frame_post_draw.connect(_finish_warmup, CONNECT_ONE_SHOT)
	elif not visible or window_hidden:
		viewport_3d.render_target_update_mode = SubViewport.UPDATE_DISABLED
	elif (not battle_id.is_empty() or explore_in_stride()) and not focused_pause:
		viewport_3d.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	else:
		viewport_3d.render_target_update_mode = SubViewport.UPDATE_ONCE
		if focused_pause and not RenderingServer.frame_post_draw.is_connected(_freeze_paused_board):
			RenderingServer.frame_post_draw.connect(_freeze_paused_board, CONNECT_ONE_SHOT)


func _freeze_paused_board() -> void:
	if focused_pause and warmup_pawn == null:
		viewport_3d.render_target_update_mode = SubViewport.UPDATE_DISABLED


func set_window_hidden(value: bool) -> void:
	if value != window_hidden:
		window_hidden = value
		window_visibility_changed.emit(value)
		_schedule_board_draw()
		_schedule_ado_preview_draw()
		if not window_hidden:
			_wake_model_dispatch()
			geometry_ready.emit()


func set_paused(value: bool) -> void:
	if value == focused_pause:
		return
	focused_pause = value
	process_mode = Node.PROCESS_MODE_DISABLED if value else Node.PROCESS_MODE_INHERIT
	for timer in timers:
		if timer.is_valid():
			if value:
				timer.pause()
			else:
				timer.play()
	if not focused_pause:
		_wake_model_dispatch()
	_schedule_board_draw()


func _project_floor(pixel: Vector2) -> Vector3:
	var origin := camera.project_ray_origin(pixel)
	var ray := camera.project_ray_normal(pixel)
	return origin - ray * (origin.y / ray.y)


func _update_ground_projection() -> void:
	# An orthographic ray intersects the flat board affinely in screen coordinates.
	var extent := Vector2(viewport_3d.size)
	_ground_origin = _project_floor(Vector2.ZERO)
	_ground_x = (_project_floor(Vector2(extent.x, 0)) - _ground_origin) / extent.x
	_ground_y = (_project_floor(Vector2(0, extent.y)) - _ground_origin) / extent.y
	_ground_facings.clear()
	for direction in FACINGS:
		var offset := project_ground(direction, side_view)
		_ground_facings.append(_yaw(_ground_x * offset.x + _ground_y * offset.y))


func _world(pixel: Vector2) -> Vector3:
	return _ground_origin + _ground_x * pixel.x + _ground_y * pixel.y


func _at(pos: Array) -> Vector2:
	return cells.get(Vector2i(int(pos[0]), int(pos[1])), size / 2.0)


func _facing(direction: int) -> float:
	return _ground_facings[posmod(direction, 6)]


func _yaw(direction: Vector3) -> float:
	return atan2(direction.x, direction.z)


func clear_battle() -> void:
	set_battle_hit_holds([])
	set_battle_render_active(false)
	battle_vfx_contacts.clear()
	if battle_id.is_empty():
		return
	for timer in timers:
		if timer.is_valid():
			timer.kill()
	timers.clear()
	for token in actors.values():
		token.node.hide()
		token.node.queue_free()
	actors.clear()
	seen.clear()
	marks.clear()
	ado_traces.clear()
	for flight: Tween in projectile_tweens.values():
		if flight.is_valid():
			flight.kill()
	projectile_tweens.clear()
	for projectile in flying_projectiles:
		projectile.hide()
		spare_projectiles.append(projectile)
	flying_projectiles.clear()
	battle_id = ""
	viewport_3d.render_target_update_mode = SubViewport.UPDATE_ONCE
	visible = false
	queue_redraw()


func apply(snapshot: Dictionary, restore: bool, deployment: Array = [], enemies: Array = []) -> void:
	battle_vfx_contacts = {}
	if not is_ready or warmup_pawn != null:
		return
	if snapshot.is_empty():
		clear_battle()
		_apply_deployment(deployment, enemies)
		return
	if cells.is_empty():
		return
	if battle_id != snapshot.id:
		if battle_id.is_empty():
			_keep_actors(snapshot.actors.map(func(row): return row.id))
			deployment_handoffs += actors.values().filter(func(token): return token.row.side == "player").size()
		else:
			clear_battle()
		battle_id = snapshot.id
		restore = true
		visible = true
		_schedule_board_draw()
	var by_id := {}
	var relocated := {}
	var spears := 0
	var enemy_spears := 0
	var mimics := 0
	var melee_count := 0
	var bow_count := 0
	var targeted_counts := {}
	var crossbow_count := 0
	var hero_count := 0
	var echoes := 0
	var wasps := 0
	for row in snapshot.actors:
		by_id[row.id] = row
		if _supports_deployment(row.kind) and row.side == "player" and row.pos is Array:
			_update_actor(row, restore, false, relocated)
			if row.kind == "M01" and actors.has(row.id):
				spears += 1
			elif row.kind == "S02" and actors.has(row.id):
				melee_count += 1
			elif row.kind == "S03" and actors.has(row.id):
				bow_count += 1
			elif Profiles.TARGETED.has(row.kind) and actors.has(row.id):
				var key: String = Profiles.TARGETED[row.kind].effect + "_peak"
				targeted_counts[key] = int(targeted_counts.get(key, 0)) + 1
			elif row.kind == "M03" and actors.has(row.id):
				crossbow_count += 1
			elif row.kind in Profiles.HERO_KINDS and actors.has(row.id):
				hero_count += 1
				audit.hero_kinds[row.kind] = int(audit.hero_kinds.get(row.kind, 0)) + 1
		elif _supports_enemy(row.kind) and row.side == "enemy" and row.pos is Array:
			_update_actor(row, restore, false, relocated)
			if row.kind == "EN01" and actors.has(row.id):
				mimics += 1
			elif row.kind == "EN06" and actors.has(row.id):
				echoes += 1
			elif row.kind == "EN03" and actors.has(row.id):
				wasps += 1
			elif row.kind == "EN17" and actors.has(row.id):
				enemy_spears += 1
			elif row.kind == "MG01" and actors.has(row.id):
				audit.ado_seen = true
				var phase := int(row.boss_phase)
				if phase not in audit.ado_phases:
					audit.ado_phases.append(phase)
	audit.peak_models = maxi(int(audit.peak_models), actors.size())
	audit.melee_peak = maxi(int(audit.melee_peak), melee_count)
	audit.bow_peak = maxi(int(audit.bow_peak), bow_count)
	for key in targeted_counts:
		audit[key] = maxi(int(audit.get(key, 0)), int(targeted_counts[key]))
	audit.crossbow_peak = maxi(int(audit.crossbow_peak), crossbow_count)
	audit.hero_peak = maxi(int(audit.hero_peak), hero_count)
	audit.spear_peak = maxi(int(audit.spear_peak), spears)
	audit.enemy_spear_peak = maxi(int(audit.enemy_spear_peak), enemy_spears)
	audit.mimic_peak = maxi(int(audit.mimic_peak), mimics)
	audit.echo_peak = maxi(int(audit.echo_peak), echoes)
	audit.wasp_peak = maxi(int(audit.wasp_peak), wasps)
	var events: Array[Dictionary] = []
	for row in snapshot.events:
		if not row.get("event_id", "") in seen:
			seen[row.event_id] = true
			if not restore:
				events.append(row)
	audit.events += events.size()
	if not events.is_empty():
		_animate(events, by_id, snapshot.get("finished", false), relocated)
	elif not restore and not relocated.is_empty():
		_apply_relocations(relocated, {}, {})
	for row in snapshot.actors:
		var pawn: Variant = actors.get(row.id, {}).get("node")
		if pawn is Melee and not pawn.gap_cast.is_empty() and float(row.hp) > 0 \
				and pawn.gap_cast != row.get("melee_pending", {}).get("id", ""):
			pawn.cancel_gap(reduced)
		if _uses_general_casts(pawn) and not pawn.active_cast.is_empty() and float(row.hp) > 0 \
				and pawn.active_cast != row.get("boss_pending", {}).get("id", ""):
			pawn.apply_boss_event("cancel", pawn.active_move, pawn.active_cast, pawn.heading, reduced)
		if pawn is Admin and row.kind == "ADMIN" and float(row.hp) > 0:
			pawn.apply_state_pose(str(row.get("admin_pose", "")), pawn.heading, reduced, restore)
		if pawn is En02 and float(row.hp) > 0:
			pawn.apply_shell_seam(row.has("shell_seam"), reduced, restore)
		if pawn is Bow and not pawn.bow_cast.is_empty() and float(row.hp) > 0 \
				and pawn.bow_cast != row.get("bow_pending", {}).get("id", ""):
			_cancel_bow(pawn)
		if pawn is Spear and pawn.enemy and not pawn.cast_id.is_empty() and float(row.hp) > 0 \
				and pawn.cast_id != row.get("spear_pending", {}).get("id", ""):
			pawn.resolve(pawn.cast_id, true)
		if pawn is SkeletonEnemy and pawn.archer and not pawn.cast_id.is_empty() and float(row.hp) > 0 \
				and pawn.cast_id != row.get("bone_pending", {}).get("id", ""):
			pawn.cancel_bow(reduced)
		if pawn is Targeted and not pawn.cast_id.is_empty() and float(row.hp) > 0:
			var pending: Dictionary = row.get(pawn.pending_field, {})
			if pawn.cast_id != pending.get("id", ""):
				pawn.cancel_cast(reduced)
		if pawn is Hero and not pawn.cast_id.is_empty() and float(row.hp) > 0 \
				and pawn.cast_id != row.get("hero_pending", {}).get("id", ""):
			pawn.cancel_skill(reduced)
	if focused_pause and (restore or not events.is_empty() or not relocated.is_empty()):
		_schedule_board_draw()


func _supports_deployment(kind: String) -> bool:
	var profile: Dictionary = Profiles.entries.get(kind, {})
	return profile.get("side") == "player" and _profile_available(kind, profile)


func explore_walking() -> bool:
	return _explore_tween != null and _explore_tween.is_running()


func _explore_idle_grace() -> bool:
	return _explore_idle_tween != null and _explore_idle_tween.is_running()


func explore_in_stride() -> bool:
	return explore_walking() or _explore_idle_grace()


func set_explore_hold(holding: bool) -> void:
	_explore_hold_active = holding
	if not holding and _explore_idle_grace() and not explore_walking():
		if is_instance_valid(_explore_idle_tween):
			_explore_idle_tween.kill()
		_enter_explore_idle()


func clear_explore_party() -> void:
	if not _explore_active:
		return
	if is_instance_valid(_explore_tween):
		_explore_tween.kill()
	_explore_tween = null
	if is_instance_valid(_explore_idle_tween):
		_explore_idle_tween.kill()
	_explore_idle_tween = null
	explore_commander_asset = ""
	_explore_axis = Vector2.ZERO
	_explore_pending_axis = Vector2.ZERO
	_explore_track.clear()
	_explore_pending_track.clear()
	_explore_pipeline_emitted = false
	_explore_hold_active = false
	_explore_active = false
	_keep_actors([])
	if is_instance_valid(camera):
		camera.position = _camera_home
	_schedule_board_draw()


func set_explore_camera(center: Vector2, scale_at: float) -> void:
	if is_instance_valid(camera) and _explore_active:
		camera.position = _camera_home + _ground_x * center.x * scale_at + _ground_y * center.y * scale_at
		_schedule_board_draw()


func apply_explore(position: Vector2, facing: int, path: PackedVector2Array,
		scale_at: float, origin: Vector2, animate: bool, axis: Vector2) -> void:
	var entering := not _explore_active
	if entering:
		clear_battle()
		_keep_actors([])
		_explore_active = true
	_explore_facing = facing
	_explore_scale = scale_at
	_explore_origin = origin
	if is_ready and warmup_pawn == null and not actors.has(COMMANDER_EXPLORE_ID):
		_attach_explore_commander()
	if entering or _explore_track.is_empty() or (reduced and explore_walking()):
		_explore_pending_track.clear()
		_explore_axis = Vector2.ZERO
		_set_explore_track(PackedVector2Array([position]))
	elif animate and path.size() >= 2:
		if reduced:
			_explore_pending_track.clear()
			_explore_axis = axis
			_set_explore_track(PackedVector2Array([position]))
		elif explore_walking() and _explore_pending_track.is_empty() and _explore_track.size() >= 2 \
				and _explore_track[-1].is_equal_approx(path[0]):
			_explore_pending_track = path
			_explore_pending_axis = axis
		elif explore_walking() and not _explore_pending_track.is_empty() \
				and _explore_pending_track[-1].is_equal_approx(path[0]):
			for index in range(1, path.size()):
				_explore_pending_track.append(path[index])
			_explore_pending_axis = axis
		else:
			_explore_pending_track.clear()
			_explore_axis = axis
			_set_explore_track(path)
	elif not explore_walking() and not _explore_track[-1].is_equal_approx(position):
		_explore_pending_track.clear()
		_explore_axis = Vector2.ZERO
		_set_explore_track(PackedVector2Array([position]))
	else:
		_sample_explore_track(_explore_travel)
	_update_scene_visibility(true)


func _attach_explore_commander() -> void:
	var profile: Dictionary = Profiles.entries["H07"]
	for path: String in [COMMANDER_DEDICATED_MODEL, COMMANDER_EXPLORE_MODEL]:
		if not ResourceLoader.exists(path, "PackedScene"):
			continue
		var source := _load_scene(path, true)
		if source == null:
			if not scene_assets.has(path):
				return
			continue
		var pawn := Hero.new()
		if not pawn.assemble_board(source, null, "H07", profile):
			pawn.free()
			continue
		viewport_3d.add_child(pawn)
		pawn.scale = Vector3.ONE * 1.12
		pawn.snap(_world(_explore_origin), _facing(_explore_facing), false, reduced)
		actors[COMMANDER_EXPLORE_ID] = {"node": pawn, "row": {"id": COMMANDER_EXPLORE_ID,
			"kind": "H07", "side": "player", "pos": [0, 0], "facing": _explore_facing, "hp": 1}}
		explore_commander_asset = path
		return


func _set_explore_track(track: PackedVector2Array) -> void:
	if is_instance_valid(_explore_tween):
		_explore_tween.kill()
	_explore_tween = null
	if is_instance_valid(_explore_idle_tween):
		_explore_idle_tween.kill()
	_explore_idle_tween = null
	_explore_pipeline_emitted = false
	_explore_track = track
	_sample_explore_track(0.0)
	var count := track.size() - 1
	if count <= 0:
		_finish_explore_track()
		return
	_explore_track_duration = minf(1.65, count * 0.16)
	_explore_tween = create_tween().bind_node(self)
	_explore_tween.tween_method(_sample_explore_track, 0.0, float(count), _explore_track_duration)
	_explore_tween.finished.connect(_finish_explore_track)
	_schedule_board_draw()


func _sample_explore_track(progress: float) -> void:
	_explore_travel = progress
	var foot := explore_ground_foot()
	var pawn: Hero = actors.get(COMMANDER_EXPLORE_ID, {}).get("node")
	if pawn != null:
		var direction := _explore_track_direction(progress).normalized()
		if not _explore_axis.is_zero_approx():
			direction = direction.lerp(_explore_axis, 0.86).normalized()
		var yaw := _yaw(_ground_x * direction.x + _ground_y * direction.y)
		pawn.position = _world(_explore_origin + foot * _explore_scale)
		pawn.destination = pawn.position
		pawn.heading = yaw
		pawn.rotation.y = lerp_angle(pawn.rotation.y, yaw, 0.26) if _explore_track.size() > 1 else yaw
		if explore_in_stride():
			var clip := "board/" + pawn.move_clip
			if pawn.player.current_animation != clip or not pawn.player.is_playing():
				pawn.player.play(clip, 0.10, 1.65)
	explore_pose.emit(foot)
	if not _explore_pipeline_emitted and _explore_pending_track.is_empty() \
			and _explore_hold_active and _explore_track.size() >= 2 and explore_walking():
		var count := float(_explore_track.size() - 1)
		var remaining_time := maxf(0.0, (count - progress) / count) * _explore_track_duration
		if progress >= count - 0.22 or remaining_time <= 0.05:
			_explore_pipeline_emitted = true
			explore_pipeline_ready.emit()


func explore_ground_foot() -> Vector2:
	if _explore_track.size() <= 1:
		return Vector2.ZERO if _explore_track.is_empty() else _explore_track[0]
	var segment := mini(floori(_explore_travel), _explore_track.size() - 2)
	return _explore_track[segment].lerp(_explore_track[segment + 1], _explore_travel - segment)


func _explore_track_direction(progress: float) -> Vector2:
	if _explore_track.size() == 1:
		return project_ground(FACINGS[posmod(_explore_facing, 6)] * sqrt(3.0), true)
	var segment := clampi(floori(progress), 0, _explore_track.size() - 2)
	return _explore_track[segment + 1] - _explore_track[segment]


func _finish_explore_track() -> void:
	if not _explore_pending_track.is_empty():
		var next_track := _explore_pending_track
		_explore_pending_track = PackedVector2Array()
		_explore_axis = _explore_pending_axis
		_explore_pending_axis = Vector2.ZERO
		_set_explore_track(next_track)
		return
	_explore_tween = null
	var pawn: Hero = actors.get(COMMANDER_EXPLORE_ID, {}).get("node")
	if pawn != null:
		if reduced:
			pawn.snap(pawn.position, pawn.heading, false, true)
		elif _explore_hold_active:
			if is_instance_valid(_explore_idle_tween):
				_explore_idle_tween.kill()
			_explore_idle_tween = create_tween().bind_node(self)
			_explore_idle_tween.tween_interval(0.12)
			_explore_idle_tween.tween_callback(_enter_explore_idle)
		else:
			_enter_explore_idle()
	_schedule_board_draw()
	explore_arrived.emit()


func _enter_explore_idle() -> void:
	_explore_idle_tween = null
	if explore_walking():
		return
	var pawn: Hero = actors.get(COMMANDER_EXPLORE_ID, {}).get("node")
	if pawn != null:
		if reduced:
			pawn.snap(pawn.position, pawn.heading, false, true)
		else:
			pawn.player.play(pawn.guard_clip, 0.10)
	_schedule_board_draw()


func _supports_enemy(kind: String) -> bool:
	var profile: Dictionary = Profiles.entries.get(kind, {})
	return profile.get("side") == "enemy" and _profile_available(kind, profile)


func _apply_deployment(rows: Array, enemies: Array) -> void:
	var visible_ids: Array = []
	var changed := false
	for member in rows:
		if not member.deployed or not member.deployable or int(member.injury_days) > 0:
			continue
		if not _supports_deployment(member.unit_id):
			continue
		var pos := Vector2i(int(member.position[0]), int(member.position[1]))
		if not cells.has(pos):
			continue
		var id: String = member.instance_id
		visible_ids.append(id)
		var row := {"id": id, "kind": member.unit_id, "side": "player", "pos": member.position,
			"facing": member.facing, "hp": member.hp}
		if not actors.has(id) or actors[id].row != row:
			_update_actor(row, true, true)
			changed = actors.has(id) or changed
	for enemy in enemies:
		var pos := Vector2i(int(enemy.position[0]), int(enemy.position[1]))
		if not _supports_enemy(enemy.kind) or not cells.has(pos):
			continue
		if enemy.kind == "MG01" and _ado_visual_pending():
			continue
		var id: String = enemy.id
		visible_ids.append(id)
		var row := {"id": id, "kind": enemy.kind, "side": "enemy", "pos": enemy.position,
			"facing": enemy.facing, "hp": enemy.hp}
		if not actors.has(id) or actors[id].row != row:
			_update_actor(row, true, true)
			changed = actors.has(id) or changed
	var removed := _keep_actors(visible_ids)
	_update_scene_visibility(changed or removed)


func _keep_actors(ids: Array) -> bool:
	var removed := false
	for id in actors.keys():
		if id not in ids:
			actors[id].node.hide()
			actors[id].node.queue_free()
			actors.erase(id)
			removed = true
	return removed


func inspect_contact_enemy(id: String) -> void:
	var was_hidden := not contact_occluders.is_empty()
	for hidden_id in contact_occluders:
		if actors.has(hidden_id):
			actors[hidden_id].node.show()
	contact_occluders.clear()
	if battle_id.is_empty() and actors.has(id):
		var behind := _contact_model_bounds(id)
		var selected_y := foot_pixel(id).y
		for other: String in actors:
			if actors[other].row.side != "enemy" or foot_pixel(other).y <= selected_y:
				continue
			if behind.intersects(_contact_model_bounds(other)):
				actors[other].node.hide()
				contact_occluders.append(other)
	if was_hidden or not contact_occluders.is_empty():
		_schedule_board_draw()


func _contact_model_bounds(id: String) -> Rect2:
	var token: Dictionary = actors[id]
	var actor: Node3D = token.node
	var height_in_world: float = Profiles.entries[token.row.kind].get("contact_height", 1.8)
	var foot := camera.unproject_position(actor.global_position)
	var head := camera.unproject_position(actor.global_position + Vector3.UP * height_in_world)
	var height := foot.y - head.y
	var half_width := clampf(height * 0.30, 11.0, 38.0)
	return Rect2(head - Vector2(half_width, 0), Vector2(half_width * 2.0, height))


func pick_actor(point: Vector2, allies_only := false) -> String:
	if not is_ready:
		return ""
	var picked := ""
	var foremost := -INF
	for id in actors:
		if float(actors[id].row.hp) <= 0 or not actors[id].node.visible \
				or (allies_only and actors[id].row.side == "enemy"):
			continue
		var root: Vector3 = actors[id].node.global_position
		var foot := camera.unproject_position(root)
		var head := camera.unproject_position(root + Vector3.UP * 1.60)
		var height := foot.y - head.y
		var half_width := clampf(height * 0.23, 9.0, 25.0)
		var bounds := Rect2(head - Vector2(half_width, 0), Vector2(half_width * 2.0, height + 4.0))
		if bounds.has_point(point) and foot.y > foremost:
			picked = id
			foremost = foot.y
	return picked


func foot_pixel(id: String) -> Vector2:
	return camera.unproject_position(actors[id].node.global_position)


func head_pixel(id: String) -> Vector2:
	if not is_ready or not actors.has(id):
		return Vector2.INF
	var token: Dictionary = actors[id]
	var pawn: Node3D = token.node
	var height: float = 0.52 if float(token.row.get("hp", 0)) <= 0 else \
		Profiles.entries[token.row.kind].get("head_height", 1.70)
	return camera.unproject_position(pawn.global_position + Vector3.UP * height)


func battle_actor_center(id: String) -> Vector2:
	if not actors.has(id):
		return Vector2.INF
	return foot_pixel(id).lerp(head_pixel(id), 0.62)


func set_battle_render_active(active: bool) -> void:
	if _environment == null or active == battle_render_profile_active:
		return
	battle_render_profile_active = active
	BattleRenderProfile.configure(_environment, _key_light, _rim_light, active)
	_schedule_board_draw()


func set_battle_hit_holds(ids: Array[String]) -> void:
	for id: String in _hit_holds.keys():
		if not ids.has(id):
			var hold: Dictionary = _hit_holds[id]
			if is_instance_valid(hold.player):
				hold.player.speed_scale = hold.speed
			if is_instance_valid(hold.mesh) and hold.mesh.material_overlay == _hit_flash_material:
				hold.mesh.material_overlay = null
			_hit_holds.erase(id)
	for id: String in ids:
		if _hit_holds.has(id) or not actors.has(id):
			continue
		var token: Dictionary = actors[id]
		var pawn: Node3D = token.node
		var player: AnimationPlayer = pawn.player
		# Only the rendered skeleton holds. Board movement, event clocks and tweens keep running.
		var speed := player.speed_scale if player != null else 1.0
		if player != null:
			player.speed_scale = 0.0
		if not token.has("hit_flash_mesh"):
			token["hit_flash_mesh"] = _select_hit_flash_mesh(pawn)
		var mesh: MeshInstance3D = token.hit_flash_mesh
		if is_instance_valid(mesh) and mesh.material_overlay == null:
			mesh.material_overlay = _hit_flash_material
		_hit_holds[id] = {"player": player, "speed": speed, "mesh": mesh}


static func _select_hit_flash_mesh(pawn: Node3D) -> MeshInstance3D:
	var largest := 0.0
	var selected: MeshInstance3D
	for mesh: MeshInstance3D in pawn.find_children("*", "MeshInstance3D", true, false):
		if mesh.mesh == null or mesh.mesh.get_surface_count() > 4 or not mesh.is_visible_in_tree():
			continue
		var extent := mesh.get_aabb().size * mesh.global_basis.get_scale()
		var area := extent.length_squared()
		if area > largest:
			largest = area
			selected = mesh
	return selected


func _update_actor(row: Dictionary, restore: bool, preview := false, relocated := {}) -> void:
	var attachment_timing: Dictionary = {}
	if not actors.has(row.id):
		if row.kind == "MG01" and _ado_visual_pending():
			return
		var prepared: Node3D = _take_ado() if row.kind == "MG01" else null
		if prepared != null:
			actors[row.id] = {"node": prepared, "row": row}
			restore = true
	if not actors.has(row.id):
		var profile: Dictionary = Profiles.entries.get(row.kind, {})
		if profile.is_empty():
			return
		var profile_attachment: bool = profile_assets
		var started := Time.get_ticks_usec() if profile_attachment else 0
		var assembly: String = profile.get("assembly", "standard")
		var scene: PackedScene = model if profile.model == MODEL_PATH else \
			_load_scene(profile.model, profile.get("background", profile.get("prefetch", false)))
		if scene == null:
			return
		# A loaded infantry scene can supply several deployed actors in the same refresh.
		var stagger: bool = profile.get("stagger", false) and DisplayServer.get_name() != "headless"
		var frame := Engine.get_process_frames() if stagger else -1
		if stagger and (focused_pause or window_hidden or frame == _actor_attachment_frames.get(row.kind, -1)):
			_actor_attachment_pending = true
			_wake_model_dispatch()
			return
		if profile.get("prefetch_travel", false) and not actor_travels.has(row.kind):
			var travel := Actor.in_place_travel(scene, profile.clips.travel, profile.get("require_root_track", true))
			if travel == null:
				push_error("P06 in-place travel is missing for " + str(row.kind))
				return
			actor_travels[row.kind] = travel
		var assembling := Time.get_ticks_usec() if profile_attachment else 0
		var pawn := _mount_actor(viewport_3d, row.kind, scene)
		if pawn == null:
			push_error("P06 animation import is incomplete: " + str(row.kind))
			return
		if assembly in ["melee", "bow", "hero"] and not actor_travels.has(row.kind):
			actor_travels[row.kind] = pawn.player.get_animation_library("board")
		if stagger:
			_actor_attachment_frames[row.kind] = frame
		if profile_attachment:
			var attached := Time.get_ticks_usec()
			attachment_timing = {"id": row.id, "kind": row.kind, "frame": frame, "attached_usec": attached,
				"prepare_usec": assembling - started, "assemble_usec": attached - assembling}
		if pawn is Actor or pawn is Spear or pawn is RingGuard or pawn is SkeletonEnemy:
			pawn.clip_started.connect(_count_clip)
		actors[row.id] = {"node": pawn, "row": row}
		restore = true
	var token: Dictionary = actors[row.id]
	var prev_pos: Variant = token.row.get("pos")
	token.row = row
	if restore:
		token.node.snap(_world(_at(row.pos)), _facing(int(row.facing)), float(row.hp) <= 0, reduced or preview)
	else:
		token.node.destination = _world(_at(row.pos))
		token.node.heading = _facing(int(row.facing))
		if prev_pos != row.pos:
			relocated[row.id] = true
	_sync_pose(token.node, row, restore)
	if not attachment_timing.is_empty():
		attachment_timing["pose_usec"] = Time.get_ticks_usec() - int(attachment_timing.attached_usec)
		actor_attachment_timings.append(attachment_timing)


func _mount_actor(parent: Node, kind: String, scene: PackedScene) -> Node3D:
	if scene == null:
		return null
	var profile: Dictionary = Profiles.entries[kind]
	var constructor: Script = profile.script
	var pawn: Node3D = constructor.new()
	parent.add_child(pawn)
	var library: AnimationLibrary = travel_library if kind == "S01" and scene == model else actor_travels.get(kind)
	if pawn.assemble_board(scene, library, kind, profile):
		return pawn
	pawn.queue_free()
	return null


# The stage owns board coordinates, effects and auditing. Actor subclasses inherit
# their family's presentation callbacks unless they specialize one operation.
var _families := {
	Actor: {"strike": _strike},
	Melee: {"pending": "melee_pending", "pose": _prepare_gap, "skill": _gap_skill},
	Bow: {"pending": "bow_pending", "pose": _prepare_bow, "skill": _bow_skill, "strike": _shoot_bow},
	Targeted: {"pose": _restore_targeted, "skill": _targeted_skill, "strike": _shoot_targeted},
	Hero: {"pending": "hero_pending", "pose": _prepare_hero_skill, "skill": _hero_skill, "strike": _strike_hero},
	Spear: {"pending": "spear_pending", "pose": _restore_spear},
	Mimic: {"pose": _sync_winding.bind("mimic_pending", "mimic_windups"), "creature_attack": _pulse_mimic},
	Echo: {"pose": _sync_winding.bind("echo_pending", "echo_windups"), "creature_attack": _pulse_echo},
	Wasp: {"pose": _sync_winding.bind("sting_pending", "sting_windups"), "creature_attack": _fire_sting},
	RingGuard: {"pose": _sync_guard, "creature_attack": _strike_guard},
	SkeletonEnemy: {"pose": _sync_skeleton, "creature_attack": _strike_skeleton},
	DualSac: {"pose": _sync_dual_sac, "creature_attack": _release_root},
	Ado: {"pose": _sync_ado, "creature_attack": _strike_ado},
	EnemyCast: {"pending": "boss_pending", "pose": _prepare_general_cast, "strike": _strike_caster},
	En02: {"pending": "boss_pending", "pose": _prepare_general_cast, "strike": _strike_charger},
}
var _resolved_families := {}


func _family(pawn: Node3D) -> Dictionary:
	var script: Script = pawn.get_script()
	if not _resolved_families.has(script):
		var callbacks := {}
		var ancestor := script
		while ancestor != null:
			callbacks.merge(_families.get(ancestor, {}))
			ancestor = ancestor.get_base_script()
		_resolved_families[script] = callbacks
	return _resolved_families[script]


func _sync_pose(pawn: Node3D, row: Dictionary, restore: bool) -> void:
	var family := _family(pawn)
	if not family.has("pose"):
		return
	if family.has("pending") and (not restore or not row.get(family.pending) is Dictionary):
		return
	family.pose.call(pawn, row, restore)


func _restore_targeted(pawn: Node3D, row: Dictionary, restore: bool) -> void:
	if restore and row.get(pawn.pending_field) is Dictionary:
		_prepare_targeted(pawn, row[pawn.pending_field], true)


func _restore_spear(pawn: Node3D, row: Dictionary, restore: bool) -> void:
	var pending: Dictionary = row.spear_pending
	_lock_spear(pawn, row, str(pending.id), pending.get("cells", []), pending.get("origin"), restore)


func _sync_winding(pawn: Node3D, row: Dictionary, restore: bool, field: String, counter: String) -> void:
	var winding := row.has(field) and float(row.hp) > 0
	if winding and not pawn.winding and not restore:
		audit[counter] += 1
	pawn.set_winding(winding)


func _sync_guard(pawn: Node3D, row: Dictionary, restore: bool) -> void:
	pawn.observe_protection(row.get("guard_active", false), restore, reduced)


func _sync_skeleton(pawn: Node3D, row: Dictionary, restore: bool) -> void:
	if pawn.archer:
		var draw: Dictionary = row.get("bone_pending", {})
		if not draw.is_empty() and (restore or pawn.cast_id == draw.id):
			_draw_bone_bow(pawn, row, draw, restore)
	else:
		pawn.observe_guard(row.get("guard_active", false), restore, reduced)


func _sync_dual_sac(pawn: Node3D, row: Dictionary, restore: bool) -> void:
	var locked: Dictionary = row.get("dual_sac_pending", {})
	pawn.show_state(locked, row.get("dual_sac_rooted", false), _intent_facing(locked.get("facing"), int(row.facing)), restore)


func _sync_ado(pawn: Node3D, row: Dictionary, restore: bool) -> void:
	var action: Dictionary = row.get("boss_pending", {})
	pawn.show_state(action, _intent_facing(action.get("facing"), int(row.facing)), row.get("memory_pose", false), restore)


func _prepare_gap(pawn: Node3D, row: Dictionary, restore: bool) -> void:
	var pending: Dictionary = row.melee_pending
	var cells_locked: Array = pending.get("cells", [])
	var vector: Vector3 = Vector3.ZERO if cells_locked.is_empty() else _world(_at(cells_locked[0])) - pawn.destination
	var yaw := _intent_facing(pending.get("facing"), int(row.facing)) if vector.length_squared() < 0.0001 else _yaw(vector)
	pawn.prepare_gap(str(pending.id), yaw, reduced, restore)


func _prepare_bow(pawn: Node3D, row: Dictionary, restore: bool) -> void:
	var pending: Dictionary = row.bow_pending
	var locked: Array = pending.get("cells", [])
	var yaw: float = _intent_facing(pending.get("facing"), int(row.facing)) \
		if locked.is_empty() else pawn.aim_bearing(_world(_at(locked[-1])), true)
	if pawn is Mg02:
		pawn.apply_boss_event("prepare", str(pending.id), yaw, reduced, restore)
	else:
		pawn.prepare_arrow(str(pending.id), yaw, reduced, restore)


func _uses_general_casts(pawn: Variant) -> bool:
	return pawn is EnemyCast or pawn is En02


func _prepare_general_cast(pawn: Node3D, row: Dictionary, restore: bool) -> void:
	var pending: Dictionary = row.boss_pending
	var facing := _intent_facing(pending.get("facing"), int(row.facing))
	var yaw := _general_cast_yaw(pawn, str(pending.move_id), pending.get("cells", []), facing)
	pawn.apply_boss_event("prepare", str(pending.move_id), str(pending.id), yaw, reduced, restore)


func _general_cast_yaw(pawn: Node3D, move_id: String, cells: Array, fallback: float) -> float:
	if move_id not in ["EN19-A", "EN20-A"] or cells.is_empty():
		return fallback
	var direction: Vector3 = _world(_at(cells[0])) - pawn.destination
	return fallback if direction.length_squared() < 0.0001 else _yaw(direction)


func _cancel_bow(pawn: Bow) -> void:
	if pawn is Mg02:
		pawn.apply_boss_event("cancel", pawn.bow_cast, pawn.heading, reduced)
	else:
		pawn.cancel_arrow(reduced)


func _prepare_targeted(pawn: Node3D, pending: Dictionary, restore: bool) -> void:
	var locked: Array = pending.get("cells", [])
	var point: Vector3 = pawn.destination if locked.is_empty() else _world(_at(locked[0]))
	pawn.prepare_cast(str(pending.id), point, reduced, restore)


func _prepare_hero_skill(pawn: Node3D, row: Dictionary, restore: bool) -> void:
	var pending: Dictionary = row.hero_pending
	var locked: Array = pending.get("cells", [])
	var vector: Vector3 = Vector3.ZERO if locked.is_empty() else _world(_at(locked[0])) - pawn.destination
	var yaw := _intent_facing(pending.get("facing"), int(row.facing)) if vector.length_squared() < 0.0001 else _yaw(vector)
	pawn.prepare_skill(str(pending.get("id", "")), str(pending.get("move_id", "")), yaw, reduced, restore)


func _intent_facing(value: Variant, fallback: int) -> float:
	return _facing(fallback if value == null else int(value))


func _lock_spear(pawn: Node3D, row: Dictionary, id: String, locked: Array, base: Variant, restore: bool) -> void:
	var origin := _world(_at(base if base is Array else row.pos))
	var direction := Vector3.ZERO if locked.is_empty() else _world(_at(locked[0])) - origin
	var yaw := _facing(int(row.facing)) if direction.length_squared() < 0.0001 else _yaw(direction)
	pawn.windup(id, origin, yaw, locked, restore)


func _draw_bone_bow(pawn: Node3D, row: Dictionary, draw: Dictionary, restore: bool) -> void:
	var base: Array = draw.origin if draw.origin is Array else row.pos
	var yaw := _intent_facing(draw.get("facing"), int(row.facing))
	pawn.draw_bow(draw.id, _world(_at(base)), yaw, restore, reduced)


func _apply_relocations(relocated: Dictionary, moved: Dictionary, downs: Dictionary) -> void:
	for id: String in relocated:
		if moved.has(id) or downs.has(id) or not actors.has(id):
			continue
		var token: Dictionary = actors[id]
		if float(token.row.get("hp", 0)) <= 0:
			continue
		var mover: Node3D = token.node
		if reduced:
			mover.snap(mover.destination, mover.heading, false, true)
		else:
			mover.travel(mover.destination, mover.heading)


class BattleBeat:
	var rows: Dictionary
	var downs := {}
	var contacts := {}
	var hits := {}
	var misses := {}
	var aid_impacts := {}
	var mist_impacts := {}
	var mist_contacts := {}
	var bolt_hits := {}
	var charges := {}
	var side_steps := {}
	var pushed := {}


func _index_beat(events: Array[Dictionary], rows: Dictionary) -> BattleBeat:
	var beat := BattleBeat.new()
	beat.rows = rows
	for event in events:
		var kind: String = rows.get(event.get("actor", ""), {}).get("kind", "")
		var profile: Dictionary = Profiles.TARGETED.get(kind, {})
		var move_id := str(event.get("move", ""))
		match event.type:
			"down":
				beat.downs[event.actor] = event.duplicate()
			"charge_move":
				if kind == "EN02":
					beat.charges[event.action_id] = event
			"push":
				if move_id == "EN07-A":
					beat.pushed[event.target] = true
			"side_step":
				if move_id == "EL04-B":
					beat.side_steps[event.action_id] = event
			"hit":
				var key := _attack_key(event)
				if not beat.hits.has(key):
					beat.hits[key] = []
				beat.hits[key].append(event.target)
				if event.get("action") == "EN20-A":
					beat.bolt_hits[key] = true
				if profile.get("effect") == "aid":
					beat.aid_impacts[key] = event
				elif profile.get("effect") == "mist" and event.get("action") == profile.move:
					beat.mist_impacts[key] = event.target
			"skill_miss", "heal":
				var key := _attack_key(event)
				if event.type == "skill_miss":
					beat.misses[key] = move_id
				if profile.get("effect") == "aid" and move_id == profile.move:
					beat.aid_impacts[key] = event
	return beat


func _animate(events: Array[Dictionary], by_id: Dictionary, finished: bool, relocated := {}) -> void:
	var beat := _index_beat(events, by_id)
	_move_actors(events, beat, relocated)
	_play_creature_attacks(events, beat)
	_play_creature_cues(events, beat)
	for event in events:
		_play_weapon_event(event, beat)
	var spear_marks := _spear_events(events, by_id, beat.downs, beat.contacts, finished)
	battle_vfx_contacts = beat.contacts
	var guards := _play_guard_events(events, beat)
	var reactions := _mark_hits(events, beat, spear_marks, guards)
	_mark_cast_delays(events, beat)
	_play_reactions(beat, reactions)


func _move_actors(events: Array[Dictionary], beat: BattleBeat, relocated: Dictionary) -> void:
	var moved := {}
	for charge in beat.charges.values():
		moved[charge.actor] = true
	for step in beat.side_steps.values():
		if actors.get(step.actor, {}).get("node") is EnemyCast:
			moved[step.actor] = true
	for event in events:
		if event.type == "move" and actors.has(event.actor) and not beat.downs.has(event.actor) and not beat.pushed.has(event.actor):
			moved[event.actor] = true
			var mover = actors[event.actor].node
			if reduced:
				mover.snap(mover.destination, mover.heading, false, true)
			else:
				mover.travel(_world(_at(event.position)), mover.heading)
	if not relocated.is_empty():
		_apply_relocations(relocated, moved, beat.downs)


func _play_creature_attacks(events: Array[Dictionary], beat: BattleBeat) -> void:
	for event in events:
		if event.type not in ["basic_start", "release"] or beat.downs.has(event.actor):
			continue
		var pawn: Node3D = actors.get(event.actor, {}).get("node")
		if pawn == null:
			continue
		var family := _family(pawn)
		if family.has("creature_attack"):
			family.creature_attack.call(pawn, event, beat)


func _pulse_echo(pawn: Node3D, event: Dictionary, _beat: BattleBeat) -> void:
	if event.type == "basic_start":
		pawn.pulse()
	elif event.get("move") == "EN06-A":
		pawn.release_echo()
		audit.echo_releases[event.action_id] = {"actor": event.actor, "cells": event.get("cells", [])}


func _fire_sting(pawn: Node3D, event: Dictionary, beat: BattleBeat) -> void:
	if event.type == "basic_start":
		pawn.pulse()
	elif event.get("move") == "EN03-A":
		var key := _attack_key(event)
		beat.contacts[key] = _sting_shot(pawn, event, beat.misses.get(key) == "EN03-A")


func _pulse_mimic(pawn: Node3D, event: Dictionary, _beat: BattleBeat) -> void:
	pawn.pulse()
	if event.type == "release":
		audit.mimic_releases += 1


func _release_root(pawn: Node3D, event: Dictionary, beat: BattleBeat) -> void:
	if event.type == "release" and event.get("move") == "EL02-A":
		pawn.release_root(_intent_facing(event.get("facing"), int(beat.rows[event.actor].facing)))


func _strike_guard(pawn: Node3D, event: Dictionary, _beat: BattleBeat) -> void:
	if event.type == "basic_start":
		pawn.strike()


func _strike_skeleton(pawn: Node3D, event: Dictionary, beat: BattleBeat) -> void:
	if pawn.archer and (event.type == "basic_start" or event.get("move") == "EN22-A"):
		var key := _attack_key(event)
		beat.contacts[key] = _bone_arrow_shot(pawn, event, beat.rows, beat.hits.get(key, []), beat.misses.get(key) == "EN22-A")
	elif not pawn.archer and event.type == "basic_start":
		pawn.swing()


func _strike_ado(pawn: Node3D, event: Dictionary, beat: BattleBeat) -> void:
	pawn.attack(str(event.get("move", "")), _intent_facing(event.get("facing"), int(beat.rows[event.actor].facing)))


func _play_creature_cues(events: Array[Dictionary], beat: BattleBeat) -> void:
	for event in events:
		var id: String = event.get("actor", "")
		if beat.rows.get(id, {}).get("kind") == "MG01":
			_ado_effect(event, beat.rows[id])
		elif not beat.downs.has(id):
			var skeleton_enemy = actors.get(id, {}).get("node")
			if skeleton_enemy is SkeletonEnemy and event.type == "private_shield":
				skeleton_enemy.raise_blade()
			elif skeleton_enemy is SkeletonEnemy and event.type == "windup" and event.get("move") == "EN22-A":
				var row: Dictionary = beat.rows[id]
				var draw: Dictionary = row.get("bone_pending", {})
				if draw.get("id") == event.action_id:
					_draw_bone_bow(skeleton_enemy, row, draw, false)


func _play_weapon_event(event: Dictionary, beat: BattleBeat) -> void:
	if event.type in ["hero_interrupt", "hero_stun_cancel"]:
		_interrupt_cast(event)
	var id: String = event.get("actor", "")
	var row: Dictionary = beat.rows.get(id, {})
	var pawn: Node3D = actors.get(id, {}).get("node")
	var move_id := str(event.get("move", ""))
	var kind: String = row.get("kind", "")
	var general: bool = move_id in GENERAL_CAST_MOVES.get(kind, []) or (kind == "DEMON" and Demon.supports_move(move_id))
	var sev: bool = pawn is Mg02 and move_id in Mg02.MG02_MOVES
	if (general or sev) and event.type == "boss_private_shield" and not beat.downs.has(id):
		_mark(id, row.pos, "护盾 +%d" % int(event.amount), true)
	if general:
		if event.type == "windup" and _uses_general_casts(pawn) and row.get("boss_pending", {}).get("id") == event.action_id:
			_prepare_general_cast(pawn, row, false)
		elif event.type == "skill_miss" and move_id not in ["EN05-A", "EN19-A", "EN20-A"]:
			_mark(id, row.pos, "放空", false)
	if pawn == null:
		return
	var family := _family(pawn)
	var skill := general
	if family.has("skill"):
		skill = family.skill.call(pawn, event, row)
	if family.has("strike") and (event.type == "basic_start" or (event.type == "release" and skill)):
		family.strike.call(pawn, event, beat, skill)


func _interrupt_cast(event: Dictionary) -> void:
	var id: String = event.target if event.type == "hero_interrupt" else event.actor
	var pawn: Node3D = actors.get(id, {}).get("node")
	var cast_id: String = event.get("cast_id", "")
	if pawn is Mg02 and pawn.bow_cast == cast_id:
		_cancel_bow(pawn)
	elif _uses_general_casts(pawn) and not cast_id.is_empty() and pawn.active_cast == cast_id:
		pawn.apply_boss_event("cancel", pawn.active_move, cast_id, pawn.heading, reduced)


func _gap_skill(pawn: Node3D, event: Dictionary, row: Dictionary) -> bool:
	if event.get("move") != "S02-A":
		return false
	match event.type:
		"windup":
			if row.get("melee_pending", {}).get("id") == event.action_id:
				_prepare_gap(pawn, row, false)
		"release":
			audit.melee_skill_releases += 1
		"skill_miss":
			audit.melee_skill_misses += 1
			_mark(event.actor, row.pos, "放空", false)
	return true


func _bow_skill(pawn: Node3D, event: Dictionary, row: Dictionary) -> bool:
	var move_id := str(event.get("move", ""))
	if move_id not in ["S03-A", "M03-A"] and not (pawn is Mg02 and move_id in Mg02.MG02_MOVES):
		return false
	if event.type == "windup" and row.get("bow_pending", {}).get("id") == event.action_id:
		_prepare_bow(pawn, row, false)
	elif event.type == "skill_miss" and move_id == "M03-A":
		_mark(event.actor, row.pos, "放空", false)
	return true


func _targeted_skill(pawn: Node3D, event: Dictionary, row: Dictionary) -> bool:
	if event.get("move") != Profiles.TARGETED[row.kind].move:
		return false
	var pending: Dictionary = row.get(pawn.pending_field, {})
	if event.type == "windup" and pending.get("id") == event.action_id:
		_prepare_targeted(pawn, pending, false)
	elif event.type == "skill_miss" and pawn.effect == "mist":
		_mark(event.actor, row.pos, "放空", false)
	return true


func _hero_skill(pawn: Node3D, event: Dictionary, row: Dictionary) -> bool:
	var move_id := str(event.get("move", ""))
	if not (move_id.begins_with("H") or move_id.begins_with("CMD-")):
		return false
	if event.type == "windup" and row.get("hero_pending", {}).get("id") == event.action_id:
		_prepare_hero_skill(pawn, row, false)
	elif event.type == "skill_miss":
		_mark(event.actor, row.pos, "放空", false)
	return true


func _shoot_bow(pawn: Node3D, event: Dictionary, beat: BattleBeat, skill: bool) -> void:
	var key := _attack_key(event)
	if pawn is Mg02 and skill and event.get("move") != "MG02-A":
		var locked: Array = event.get("cells", [])
		var row: Dictionary = beat.rows[event.actor]
		var bearing: float = _intent_facing(event.get("facing"), int(row.facing)) if locked.is_empty() \
			else pawn.aim_bearing(_world(_at(locked[-1])), true)
		beat.contacts[key] = pawn.apply_boss_event("release", event.action_id, bearing, reduced)
	else:
		beat.contacts[key] = _bow_shot(pawn, event, beat.rows, beat.hits.get(key, []), skill)


func _shoot_targeted(pawn: Node3D, event: Dictionary, beat: BattleBeat, skill: bool) -> void:
	var key := _attack_key(event)
	if pawn.effect == "aid":
		beat.contacts[key] = _aid_shot(pawn, event, beat.rows, beat.aid_impacts.get(key, {}), skill)
	elif skill and pawn.effect == "mist":
		var hit: String = beat.mist_impacts.get(key, "")
		beat.contacts[key] = _mist_shot(pawn, event, beat.rows, hit)
		beat.mist_contacts[str(event.actor) + "/" + hit] = beat.contacts[key]
	else:
		_strike(pawn, event, beat, false)


func _strike_hero(pawn: Node3D, event: Dictionary, beat: BattleBeat, skill: bool) -> void:
	if not skill or event.type != "release":
		_strike(pawn, event, beat, false)
		return
	if beat.downs.has(event.actor):
		return
	var target: Dictionary = beat.rows.get(event.get("target"), {})
	var locked: Array = event.get("cells", [])
	var grid: Array = target.get("pos", [])
	if grid.is_empty() and not locked.is_empty():
		grid = locked[0]
	var fallback := _intent_facing(event.get("facing"), int(beat.rows[event.actor].facing))
	var yaw := _aim_cell(pawn, grid, fallback)
	var key := _attack_key(event)
	var move_id: String = event.move
	beat.contacts[key] = pawn.release_skill(str(event.get("action_id", "")), move_id, yaw, _emit_attack_contact, reduced)
	audit.hero_skills[str(event.get("action_id", key))] = {"actor": event.actor, "kind": pawn.hero_kind, "move": move_id}


func _aim_cell(pawn: Node3D, grid: Array, fallback: float) -> float:
	var direction: Vector3 = Vector3.ZERO if grid.is_empty() else _world(_at(grid)) - pawn.destination
	return fallback if direction.length_squared() < 0.0001 else _yaw(direction)


func _attack_yaw(pawn: Node3D, event: Dictionary, beat: BattleBeat) -> float:
	var targets: Array = beat.hits.get(_attack_key(event), [])
	var target_id: Variant = targets.back() if pawn is Melee and not targets.is_empty() else event.get("target")
	var target: Dictionary = beat.rows.get(target_id, {})
	return _aim_cell(pawn, target.get("pos", []), pawn.heading)


func _strike(pawn: Node3D, event: Dictionary, beat: BattleBeat, skill: bool) -> void:
	if beat.downs.has(event.actor):
		return
	var key := _attack_key(event)
	var yaw := _attack_yaw(pawn, event, beat)
	var contact := _emit_attack_contact if not pawn is Melee or beat.hits.has(key) else Callable()
	if skill:
		beat.contacts[key] = pawn.release_gap(event.action_id, yaw, contact, reduced)
	elif not reduced:
		beat.contacts[key] = pawn.attack(yaw, contact)


func _strike_charger(pawn: Node3D, event: Dictionary, beat: BattleBeat, skill: bool) -> void:
	if beat.downs.has(event.actor):
		return
	if skill:
		var movement: Dictionary = beat.charges.get(event.action_id, {})
		var landing: Vector3 = pawn.position if movement.is_empty() else _world(_at(movement.position))
		var yaw := _intent_facing(event.get("facing"), int(beat.rows[event.actor].facing))
		beat.contacts[_attack_key(event)] = pawn.release_charge(yaw, landing, reduced)
	elif pawn.active_cast.is_empty() and not pawn.shell_seam:
		_strike(pawn, event, beat, false)


func _strike_caster(pawn: Node3D, event: Dictionary, beat: BattleBeat, skill: bool) -> void:
	if beat.downs.has(event.actor):
		return
	var key := _attack_key(event)
	var cast_id := str(event.get("action_id", ""))
	var move_id := str(event.get("move", ""))
	var yaw := _attack_yaw(pawn, event, beat)
	if skill:
		var facing := _intent_facing(event.get("facing"), int(beat.rows[event.actor].facing))
		yaw = _general_cast_yaw(pawn, move_id, event.get("cells", []), facing)
	if move_id == "EL04-B":
		if beat.side_steps.has(cast_id):
			var landing := _world(_at(beat.side_steps[cast_id].position))
			var sideways: Vector3 = landing - pawn.position
			var step_yaw := yaw if sideways.length_squared() < 0.0001 else _yaw(sideways)
			beat.contacts[key] = pawn.release_side_step(move_id, cast_id, step_yaw, landing, reduced)
		else:
			pawn.apply_boss_event("cancel", move_id, cast_id, yaw, reduced)
		return
	beat.contacts[key] = pawn.apply_boss_event("release" if skill else "attack", move_id, cast_id, yaw, reduced)
	if pawn is GoblinCrossbow and beat.bolt_hits.has(key):
		beat.contacts[key] = _goblin_bolt(pawn, event, beat.contacts[key])


func _play_guard_events(events: Array[Dictionary], beat: BattleBeat) -> Dictionary:
	var guards := {}
	for event in events:
		if event.type not in ["shared_shield", "guard_redirect"] or beat.downs.has(event.actor):
			continue
		var guard = actors.get(event.actor, {}).get("node")
		if not guard is RingGuard:
			continue
		if event.type == "shared_shield":
			guard.raise_shield()
		else:
			guards[event.actor] = true
			var lag := float(beat.contacts.get(str(event.attacker) + "/" + str(event.action_id), 0.0))
			if lag > 0.0:
				_defer(lag, guard.brace)
			else:
				guard.brace()
	return guards


func _mark_hits(events: Array[Dictionary], beat: BattleBeat, spear_marks: Dictionary, guards: Dictionary) -> Dictionary:
	var reactions := {}
	for event in events:
		if event.type != "hit" or not beat.rows.has(event.target):
			continue
		var lag := float(beat.contacts.get(_attack_key(event), 0.0))
		var damaged := int(event.get("actual_hp_damage", 0))
		var absorbed := int(event.get("absorbed", 0))
		if (damaged > 0 or absorbed > 0) and (actors.has(event.actor) or actors.has(event.target)):
			var label := "护盾吸收" if damaged == 0 else "−%d" % damaged
			if event.get("action") == "M01-A" and spear_marks.has(str(event.actor) + "/" + str(event.target)):
				label += " · 受阻"
			if lag > 0:
				_defer(lag, _mark.bind(event.target, beat.rows[event.target].pos, label, damaged == 0))
			else:
				_mark(event.target, beat.rows[event.target].pos, label, damaged == 0)
		if beat.downs.has(event.target):
			beat.downs[event.target]["lag"] = maxf(float(beat.downs[event.target].get("lag", 0.0)), lag)
		elif actors.has(event.target) and actors[event.target].node is Actor and damaged > 0:
			var clip := Actor.BLOCK if event.get("front_guard", false) else Actor.HIT
			if not reactions.has(event.target) or clip == Actor.BLOCK:
				reactions[event.target] = {"clip": clip, "lag": lag}
		elif damaged > 0 and not guards.has(event.target) and actors.has(event.target) \
				and (actors[event.target].node is Mimic or actors[event.target].node is DualSac \
					or actors[event.target].node is Ado or actors[event.target].node is RingGuard):
			var reaction: Callable = actors[event.target].node.impact
			if lag > 0.0:
				_defer(lag, reaction)
			else:
				reaction.call()
	return reactions


func _mark_cast_delays(events: Array[Dictionary], beat: BattleBeat) -> void:
	for event in events:
		if event.type == "cast_delayed" and beat.rows.has(event.target):
			audit.mist_delays[event.cast_id] = {"actor": event.actor, "target": event.target,
				"release_tick": event.release_tick}
			var delay := float(beat.mist_contacts.get(str(event.actor) + "/" + str(event.target), 0.0))
			var show_delay := _mark.bind(event.target, beat.rows[event.target].pos, "延咒", false)
			if delay > 0.0:
				_defer(delay, show_delay)
			else:
				show_delay.call()


func _play_reactions(beat: BattleBeat, reactions: Dictionary) -> void:
	for id in reactions:
		var pawn: Node3D = actors[id].node
		var lag: float = reactions[id].lag
		if _uses_general_casts(pawn):
			var hit: Callable = pawn.apply_boss_event.bind("hit", "", "", pawn.heading, reduced)
			if lag > 0.0:
				_defer(lag, hit)
			else:
				hit.call()
		else:
			pawn.react(reactions[id].clip, lag, reduced)
	for id in beat.downs:
		if actors.has(id):
			var pawn = actors[id].node
			var delay := float(beat.downs[id].get("lag", 0.0))
			if _uses_general_casts(pawn):
				pawn.active_cast = ""
				pawn.active_move = ""
			if pawn is Actor:
				pawn.react(Actor.DOWN, delay, reduced)
			else:
				if pawn is Echo:
					audit.echo_downs += 1
				elif pawn is Wasp:
					audit.wasp_downs += 1
				elif pawn is Mimic:
					audit.mimic_downs += 1
				elif pawn is Ado:
					audit.ado_downs += 1
				elif pawn is Spear and pawn.enemy:
					audit.enemy_spear_downs += 1
				var down: Callable = pawn.snap.bind(pawn.destination, pawn.heading, true, reduced)
				if delay > 0.0:
					_defer(delay, down)
				else:
					down.call()


func _bow_shot(pawn: Node3D, event: Dictionary, by_id: Dictionary, hit_targets: Array, piercing: bool) -> float:
	var locked: Array = event.get("cells", [])
	var crossbow := pawn is Crossbow
	var target: Variant = hit_targets[0] if not hit_targets.is_empty() else event.get("target")
	var use_locked_end := piercing and not locked.is_empty() and (not crossbow or hit_targets.is_empty())
	var grid: Variant = locked[-1] if use_locked_end else by_id.get(target, {}).get("pos")
	var has_endpoint: bool = grid is Array and cells.has(Vector2i(int(grid[0]), int(grid[1])))
	var landing: Vector3 = _world(_at(grid)) + Vector3.UP * 1.0 if has_endpoint else pawn.destination
	var bearing: float = pawn.aim_bearing(landing, piercing)
	var sev := pawn is Mg02
	var release_lag: float = pawn.apply_boss_event("release" if piercing else "attack",
		event.action_id, bearing, reduced) if sev else pawn.fire(bearing, piercing, reduced)
	var shots: Dictionary = audit.sev_shots if sev else (audit.crossbow_shots if crossbow else audit.bow_shots)
	shots[event.action_id] = {"actor": event.actor, "target": target, "hits": hit_targets, "cells": locked}
	if not has_endpoint:
		return release_lag
	var start: Vector3 = pawn.arrow_origin()
	var delta := landing - start
	var direction := Vector2(delta.x, delta.z).normalized()
	shots[event.action_id]["aim_dot"] = direction.dot(pawn.release_axis())
	if reduced or (crossbow and piercing and hit_targets.is_empty()):
		return release_lag
	var duration := clampf(start.distance_to(landing) / 21.0, 0.06, 0.20)
	var launch := _launch_bolt.bind(pawn.arrow_mesh, start, landing, duration, piercing) if crossbow \
		else _launch_arrow.bind(pawn.arrow_mesh, start, landing, duration)
	if release_lag > 0:
		_defer(release_lag, launch)
	else:
		launch.call()
	return release_lag + duration


func _launch_bolt(mesh: Mesh, start: Vector3, landing: Vector3, duration: float, start_at_tip: bool) -> void:
	var nose := mesh.get_aabb().end.z
	var direction := (landing - start).normalized()
	if direction.length_squared() < 0.9 or nose <= 0.0:
		return
	audit.crossbow_flights += 1
	_launch_projectile(mesh, start - direction * (nose if start_at_tip else 0.0), landing, duration, nose, false)


func _launch_arrow(mesh: Mesh, start: Vector3, landing: Vector3, duration: float) -> void:
	var axis := (landing - start).normalized()
	if axis.length_squared() < 0.9 or absf(axis.y) > 0.98:
		return
	if spare_projectiles.is_empty():
		audit.bow_flight_meshes_created += 1
	audit.bow_flights += 1
	_launch_projectile(mesh, start, landing, duration, 0.49, false)


func _bone_arrow_shot(pawn: Node3D, event: Dictionary, by_id: Dictionary, hits: Array, missed: bool) -> float:
	var locked: bool = event.get("move") == "EN22-A"
	var path: Array = event.get("cells", [])
	var target: Dictionary = by_id.get(event.get("target", ""), {})
	var grid: Array = target.get("pos", [])
	var blocker: String = event.get("blocked_by", "")
	var aim: float = pawn.rotation.y
	if locked:
		grid = event.get("flight_stop", [])
		if not hits.is_empty() and blocker.is_empty():
			grid = by_id[hits.back()].pos
	elif not grid.is_empty():
		var direction: Vector3 = _world(_at(grid)) - pawn.destination
		if direction.length_squared() > 0.0001:
			aim = _yaw(direction)
	var delay: float = pawn.release_arrow(event.action_id, aim, locked, reduced)
	if delay < 0.0 or grid.is_empty():
		return maxf(delay, 0.0)
	var landing := _world(_at(grid)) + Vector3.UP * (0.12 if missed and blocker.is_empty() else 0.95)
	if not blocker.is_empty():
		var line: Vector3 = landing - pawn.destination
		landing -= Vector3(line.x, 0.0, line.z).normalized() * 0.23
	var duration := 0.0 if reduced else clampf(pawn.position.distance_to(landing) / 23.0, 0.08, 0.20)
	if locked:
		audit.bone_arrows[event.action_id] = {"cells": path, "landing": grid, "hits": hits, "miss": missed, "blocked_by": blocker}
	if not reduced:
		var locked_origin: Vector3 = pawn.arrow_origin() if locked else Vector3.INF
		_defer(delay, _launch_bone_arrow.bind(pawn, locked_origin, landing, duration))
	if missed:
		var marker := _mark.bind(str(event.action_id), grid, "放空" if blocker.is_empty() else "受阻", false)
		if reduced:
			marker.call()
		else:
			_defer(delay + duration, marker)
	return delay + duration


func _launch_bone_arrow(pawn: Node3D, locked_origin: Vector3, landing: Vector3, duration: float) -> void:
	if not is_instance_valid(pawn):
		return
	var start: Vector3 = pawn.arrow_origin() if locked_origin == Vector3.INF else locked_origin
	audit.bone_arrow_flights += 1
	_launch_projectile(_small_arrow(), start, landing, duration, SMALL_ARROW_NOSE, true)


func _small_arrow() -> CylinderMesh:
	if small_arrow_visual == null:
		var material := StandardMaterial3D.new()
		material.albedo_color = Color("e8d6a1")
		small_arrow_visual = CylinderMesh.new()
		small_arrow_visual.top_radius = 0.0
		small_arrow_visual.bottom_radius = 0.034
		small_arrow_visual.height = SMALL_ARROW_NOSE * 2.0
		small_arrow_visual.radial_segments = 8
		small_arrow_visual.rings = 1
		small_arrow_visual.material = material
	return small_arrow_visual


func _goblin_bolt(pawn: Node3D, event: Dictionary, release_delay: float) -> float:
	var cells: Array = event.get("cells", [])
	if reduced or cells.size() != 1 or pawn.bolt_origin() == Vector3.INF:
		return release_delay
	var landing := _world(_at(cells[0])) + Vector3.UP * 0.85
	var duration := clampf(pawn.destination.distance_to(landing) / 23.0, 0.08, 0.20)
	var delay: float = pawn.bolt_delay(release_delay)
	_defer(delay, _launch_goblin_bolt.bind(pawn, event.action_id, cells[0], landing, duration))
	return delay + duration


func _launch_goblin_bolt(pawn: Node3D, cast_id: String, cell: Array, landing: Vector3, duration: float) -> void:
	if not is_instance_valid(pawn):
		return
	var start: Vector3 = pawn.bolt_origin()
	if start == Vector3.INF:
		return
	audit.goblin_bolts[cast_id] = {"cell": cell, "start": [start.x, start.y, start.z], "flight_seconds": duration}
	_launch_projectile(_small_arrow(), start, landing, duration, SMALL_ARROW_NOSE, true)


func _launch_projectile(mesh: Mesh, start: Vector3, landing: Vector3, duration: float, nose: float, local_y: bool) -> void:
	var axis := (landing - start).normalized()
	if axis.length_squared() < 0.9:
		return
	var shaft: MeshInstance3D
	if spare_projectiles.is_empty():
		shaft = MeshInstance3D.new()
		shaft.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		viewport_3d.add_child(shaft)
	else:
		shaft = spare_projectiles.pop_back()
	if shaft.mesh != mesh:
		shaft.mesh = mesh
	var up := Vector3.FORWARD if absf(axis.y) > 0.98 else Vector3.UP
	shaft.look_at_from_position(start - axis * (nose if local_y else 0.0), landing, up, true)
	if local_y:
		shaft.rotate_object_local(Vector3.RIGHT, PI / 2.0)
	shaft.show()
	flying_projectiles.append(shaft)
	var flight := shaft.create_tween()
	projectile_tweens[shaft] = flight
	flight.tween_property(shaft, "position", landing - axis * nose, duration)
	flight.tween_callback(func() -> void:
		projectile_tweens.erase(shaft)
		flying_projectiles.erase(shaft)
		shaft.hide()
		spare_projectiles.append(shaft)
	)


func _sting_mesh() -> CylinderMesh:
	if sting_visual == null:
		var material := StandardMaterial3D.new()
		material.albedo_color = Color("ffcb77")
		sting_visual = CylinderMesh.new()
		sting_visual.top_radius = 0.0
		sting_visual.bottom_radius = 0.055
		sting_visual.height = STING_NOSE * 2.0
		sting_visual.radial_segments = 6
		sting_visual.rings = 1
		sting_visual.cap_top = false
		sting_visual.material = material
	return sting_visual


func _sting_shot(pawn: Node3D, event: Dictionary, missed: bool) -> float:
	pawn.release_sting()
	var lock: Array = event.get("cells", [])
	var delivery := {"actor": event.actor, "cells": lock, "missed": missed}
	audit.sting_releases[event.action_id] = delivery
	if lock.size() != 1:
		return 0.0
	var grid: Array = lock[0]
	if not cells.has(Vector2i(int(grid[0]), int(grid[1]))):
		return 0.0
	var landing := _world(_at(grid)) + Vector3.UP * (0.10 if missed else 0.86)
	var start: Vector3 = pawn.sting_origin()
	var duration := 0.0
	if not reduced and start.distance_squared_to(landing) > 0.0001:
		duration = clampf(start.distance_to(landing) / 18.0, 0.12, 0.22)
		audit.sting_flights += 1
		_launch_projectile(_sting_mesh(), start, landing, duration, STING_NOSE, true)
	delivery["travel_seconds"] = duration
	if missed:
		var show_miss := _mark.bind(str(event.action_id), grid, "放空", false)
		if duration > 0.0:
			_defer(duration, show_miss)
		else:
			show_miss.call()
	return duration


func _aid_shot(pawn: Node3D, event: Dictionary, by_id: Dictionary, impact: Dictionary, medical: bool) -> float:
	var target: Variant = impact.get("target", event.get("target"))
	var grid: Variant = by_id.get(target, {}).get("pos")
	var valid := grid is Array and cells.has(Vector2i(int(grid[0]), int(grid[1])))
	var landing: Vector3 = _world(_at(grid)) + Vector3.UP * 0.92 if valid else pawn.destination
	var delay: float = pawn.release_cast(landing, reduced)
	var outcome: String = impact.get("type", "")
	var healed := int(impact.get("effective", 0))
	var report := {"actor": event.actor, "target": target, "medical": medical,
		"outcome": outcome, "effective": healed}
	audit.aid_actions[event.action_id] = report
	if outcome == "skill_miss":
		_mark(event.actor, by_id[event.actor].pos, "放空", false)
		return delay
	if not valid or (medical and outcome != "heal"):
		return delay
	var start: Vector3 = pawn.cast_origin()
	var direction := Vector2(landing.x - start.x, landing.z - start.z).normalized()
	if target != event.actor:
		report["aim_dot"] = direction.dot(pawn.cast_axis())
	if not reduced:
		var duration := clampf(start.distance_to(landing) / 18.0, 0.07, 0.22)
		var capsule := _aid_capsule(medical)
		_defer(delay, func() -> void:
			audit.aid_flights += 1
			_launch_projectile(capsule, start, landing, duration, 0.065, true)
		)
		delay += duration
	if healed > 0:
		var show_contact := func() -> void:
			audit.aid_contacts += 1
			_mark(target, grid, "", false, true)
		if delay > 0.0:
			_defer(delay, show_contact)
		else:
			show_contact.call()
	return delay


func _aid_capsule(medical: bool) -> Mesh:
	if not aid_capsules.has(medical):
		var material := StandardMaterial3D.new()
		material.albedo_color = Color("7ef0c1") if medical else Color("ffc18b")
		var capsule := SphereMesh.new()
		capsule.material = material
		capsule.radius = 0.022
		capsule.height = 0.13
		capsule.radial_segments = 10
		capsule.rings = 6
		aid_capsules[medical] = capsule
	return aid_capsules[medical]


func _mist_shot(pawn: Node3D, event: Dictionary, by_id: Dictionary, hit: String) -> float:
	var target: Variant = event.get("target") if hit.is_empty() else hit
	var grid: Variant = by_id.get(target, {}).get("pos")
	var valid := grid is Array and cells.has(Vector2i(int(grid[0]), int(grid[1])))
	var landing: Vector3 = _world(_at(grid)) + Vector3.UP * 1.0 if valid else pawn.destination
	var delay: float = pawn.release_cast(landing, reduced)
	var report := {"actor": event.actor, "target": target, "hit": hit}
	audit.mist_casts[event.action_id] = report
	if not valid or hit.is_empty():
		return delay
	var start: Vector3 = pawn.cast_origin()
	var direction := Vector2(landing.x - start.x, landing.z - start.z).normalized()
	report["aim_dot"] = direction.dot(pawn.cast_axis())
	if reduced:
		return delay
	if mist_visual == null:
		var material := StandardMaterial3D.new()
		material.albedo_color = Color("c3a7e6")
		mist_visual = SphereMesh.new()
		mist_visual.material = material
		mist_visual.radius = 0.068
		mist_visual.height = 0.136
		mist_visual.radial_segments = 10
		mist_visual.rings = 6
	var duration := clampf(start.distance_to(landing) / 15.0, 0.08, 0.24)
	_defer(delay, func() -> void:
		audit.mist_flights += 1
		_launch_projectile(mist_visual, start, landing, duration, 0.0, false)
	)
	return delay + duration


func _ado_effect(event: Dictionary, actor: Dictionary) -> void:
	var move_id := str(event.get("move", ""))
	match event.type:
		"windup":
			audit.ado_windups[move_id] = int(audit.ado_windups.get(move_id, 0)) + 1
		"boss_private_shield":
			audit.ado_shields += 1
		"release":
			audit.ado_releases += 1
			audit.ado_moves[move_id] = int(audit.ado_moves.get(move_id, 0)) + 1
			var key: String = event.event_id
			var cells_to_mark: Array = event.get("cells", [])
			audit.ado_cues.append({"move": move_id, "cells": cells_to_mark, "tick": event.tick})
			if cells_to_mark.is_empty():
				return
			ado_traces[key] = {"move": move_id, "origin": actor.pos, "cells": cells_to_mark}
			queue_redraw()
			_defer(0.31, func():
				ado_traces.erase(key)
				queue_redraw())


func _spear_events(events: Array[Dictionary], by_id: Dictionary, downs: Dictionary, contacts: Dictionary, finished: bool) -> Dictionary:
	var blocks := {}
	var release_point := {}
	for event in events:
		var id: String = event.target if event.type == "hero_interrupt" else event.get("actor", "")
		var pawn = actors.get(id, {}).get("node")
		if not pawn is Spear:
			continue
		match event.type:
			"windup":
				if not finished and not downs.has(id):
					var row: Dictionary = by_id[id]
					_lock_spear(pawn, row, event.action_id, event.cells, row.get("spear_pending", {}).get("origin"), false)
					if pawn.enemy:
						audit.enemy_spear_windups += 1
					else:
						audit.spear_windups += 1
			"release":
				var cells: Array = pawn.lock_cells.duplicate()
				var contact: float = pawn.resolve(event.action_id, false)
				if contact >= 0.0:
					contacts[_attack_key(event)] = contact
					release_point[_attack_key(event)] = cells.back() if not cells.is_empty() else by_id[id].pos
					if pawn.enemy:
						audit.enemy_spear_releases[event.action_id] = {"actor": id, "cells": cells}
					else:
						audit.spear_releases += 1
			"hero_stun_cancel", "hero_interrupt":
				if pawn.resolve(str(event.get("cast_id", "")), true) >= 0.0:
					audit.spear_cancels += 1
			"skill_miss":
				var key := _attack_key(event)
				if release_point.has(key):
					if pawn.enemy:
						audit.enemy_spear_misses += 1
					else:
						audit.spear_misses += 1
					var feedback := _mark.bind(id, release_point[key], "放空", false)
					if contacts[key] > 0.0:
						_defer(contacts[key], feedback)
					else:
						feedback.call()
			"hit":
				if event.get("action") == "M01-A":
					audit.spear_hits += 1
				elif event.get("action") == "EN17-A":
					audit.enemy_spear_hits += 1
			"movement_block":
				blocks[id + "/" + str(event.target)] = event.until
	for event in events:
		if event.type == "hit" and event.get("action") == "M01-A" and blocks.has(str(event.actor) + "/" + str(event.target)):
			audit.spear_blocks += 1
	return blocks


func _attack_key(event: Dictionary) -> String:
	return str(event.actor) + "/" + str(event.get("action_id", ""))


func _emit_attack_contact() -> void:
	audit.contacts += 1


func _count_clip(clip: String) -> void:
	audit.clips[clip] = int(audit.clips.get(clip, 0)) + 1


func _defer(seconds: float, callback: Callable) -> void:
	timers = timers.filter(func(timer: Tween) -> bool: return timer.is_valid())
	var timer := create_tween()
	timer.tween_interval(seconds)
	timer.tween_callback(callback)
	if focused_pause:
		timer.pause()
	timers.append(timer)


func _mark(id: String, pos: Array, label: String, absorbed: bool, healed := false) -> void:
	if absorbed:
		audit.absorptions += 1
	var stamp := Time.get_ticks_usec()
	var color := Color("7ef0c1") if healed else Color("a9d8e1") if absorbed else Color("ffc092")
	if label == "延咒":
		color = Color("ddbeff")
	marks[id] = {"pos": pos, "label": label, "color": color, "stamp": stamp}
	queue_redraw()
	_defer(0.42, func() -> void:
		if marks.get(id, {}).get("stamp") == stamp:
			marks.erase(id)
			queue_redraw()
	)


func _draw() -> void:
	for trace in ado_traces.values():
		_draw_ado_trace(trace)
	var mark_font := get_theme_default_font()
	for id: String in marks:
		var mark: Dictionary = marks[id]
		var color: Color = mark.color
		draw_circle(_at(mark.pos), 19, color, false, 2, true)
		var label: String = mark.label
		if mark_font != null and (label == "放空" or label.ends_with("受阻")):
			var text := "受阻" if label.ends_with("受阻") else label
			var anchor := head_pixel(id)
			if anchor == Vector2.INF:
				anchor = _at(mark.pos) + Vector2(0.0, -38.0)
			var text_size := mark_font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16)
			var pill := Rect2(anchor - Vector2(text_size.x * 0.5 + 6.0, text_size.y + 8.0),
				Vector2(text_size.x + 12.0, text_size.y + 4.0))
			pill.position = pill.position.clamp(Vector2(10.0, 10.0), (size - pill.size - Vector2(10.0, 10.0)).max(Vector2(10.0, 10.0)))
			draw_rect(pill, Color(0.08, 0.12, 0.11, 0.88))
			draw_rect(pill, Color(color, 0.75), false, 1.0)
			var baseline := pill.position.y + (pill.size.y + mark_font.get_ascent(16) - mark_font.get_descent(16)) * 0.5
			draw_string(mark_font, Vector2(pill.position.x + 6.0, baseline), text,
				HORIZONTAL_ALIGNMENT_LEFT, -1, 16, color)


func _draw_ado_trace(trace: Dictionary) -> void:
	var color := Color("e6a467") if trace.move == "MG01-A" else Color("cab3d3")
	var origin := _at(trace.origin)
	for grid in trace.cells:
		var point := _at(grid)
		draw_arc(point, 13, 0, TAU, 20, color, 2.0, true)
		if reduced:
			continue
		if trace.move == "MG01-C":
			var axis := (point - origin).normalized()
			draw_line(point - axis * 11, point + axis * 11, color, 2.2, true)
		else:
			draw_arc(point, 16, PI * 0.1, PI * 0.85, 15, color, 2.5, true)
