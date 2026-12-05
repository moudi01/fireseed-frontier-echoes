extends SceneTree

const WARMUP_FRAMES := 90
const BURST_STEPS := 4
const COLD_FRAME_COUNT := 16
const READY_TIMEOUT_MS := 15000
const SLOT_FILES := ["save.json", "save.json.bak", "ledger.json", "save.json.finale_retry.json"]
const COLUMNS := ["frame_usec", "board_draw_calls", "total_draw_calls", "board_cpu_ms",
	"board_gpu_ms", "root_cpu_ms", "root_gpu_ms", "board_update_mode", "board_update_requested",
	"board_visible", "scene"]

var _app
var _board: SubViewport
var _board_display: TextureRect
var _board_rid: RID
var _root_rid: RID
var _data: String
var _report := {"failure": "", "cold": {"initial_frames": [], "signed_scene_frames": []}}
var _startup_usec: int
var _last_draw_usec: int
var _board_update_requested := false
var _board_has_scene_before_draw := false
var _pre_draw_usec := 0


func _initialize() -> void:
	_startup_usec = Time.get_ticks_usec()
	_last_draw_usec = _startup_usec
	_run.call_deferred()


func _run() -> void:
	var args := _options()
	_data = args.get("data", "")
	if _data.is_empty():
		push_error("VS performance observer requires --data")
		quit(2)
		return
	var fixture = JSON.parse_string(FileAccess.get_file_as_string(_data.path_join("fixture.json")))
	if not fixture is Dictionary:
		_finish("Missing or invalid fixture.json")
		return
	var count := int(args.get("perf-frames", "600"))
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var adapter := RenderingServer.get_video_adapter_name()
	var adapter_type := RenderingServer.get_video_adapter_type()
	var renderer := RenderingServer.get_current_rendering_method()
	_report.merge({"adapter": adapter, "adapter_type": adapter_type,
		"adapter_vendor": RenderingServer.get_video_adapter_vendor(),
		"graphics_api": RenderingServer.get_video_adapter_api_version(), "renderer": renderer,
		"display_server": DisplayServer.get_name(), "godot": Engine.get_version_info(),
		"max_fps": Engine.max_fps, "vsync": DisplayServer.window_get_vsync_mode(),
		"window_px": [root.size.x, root.size.y], "warmup_frames": WARMUP_FRAMES})
	if DisplayServer.get_name() == "headless" or adapter.is_empty() \
			or adapter_type == RenderingDevice.DEVICE_TYPE_CPU:
		_finish("A hardware GPU window is required")
		return
	if count <= 0:
		_finish("Sample count must be positive")
		return

	var cold: Dictionary = _report.cold
	cold["observer_initialize_usec"] = _startup_usec
	cold["load_begin_usec"] = Time.get_ticks_usec()
	var packed: PackedScene = load(ProjectSettings.get_setting("application/run/main_scene", "res://main.tscn"))
	cold["load_end_usec"] = Time.get_ticks_usec()
	if packed == null:
		_finish("Could not load the real project main scene")
		return
	_app = packed.instantiate()
	cold["instantiate_end_usec"] = Time.get_ticks_usec()
	# Set before ready, so an automatic tutorial panel cannot replace the board during measurement.
	_app._town_guide_enabled = false
	_app._explore_auto_narrative_enabled = false
	_app._explore_guide_enabled = false
	cold["ready_begin_usec"] = Time.get_ticks_usec()
	root.add_child(_app)
	cold["ready_end_usec"] = Time.get_ticks_usec()
	# Resolve the same UI fonts explicitly so their first metric lookup is timed.
	# This work remains inside the initial app interval; it is never subtracted.
	var font_started := Time.get_ticks_usec()
	_app.ui_font.get_string_size("正在连接旁载运行时… 暮汀", HORIZONTAL_ALIGNMENT_LEFT, -1, 16)
	_app._field_title_font.get_string_size("暮汀 边境回响", HORIZONTAL_ALIGNMENT_LEFT, -1, 28)
	cold["font_first_measure_usec"] = Time.get_ticks_usec() - font_started
	_app.board.stage.profile_assets = true
	_app.profile_panels = true
	_app.client.profile_receipts = true
	_board = _app.board.stage.viewport_3d
	if _board == null:
		_finish("The real board SubViewport is missing")
		return
	for child: Node in _app.board.stage.get_children():
		if child is TextureRect and child.texture == _board.get_texture():
			_board_display = child
			break
	if _board_display == null:
		_finish("The board SubViewport is not attached to its display texture")
		return
	_root_rid = root.get_viewport_rid()
	_board_rid = _board.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(_root_rid, true)
	RenderingServer.viewport_set_measure_render_time(_board_rid, true)
	RenderingServer.frame_pre_draw.connect(_before_draw)
	var startup_error := await _wait_first_scene(fixture)
	if not startup_error.is_empty():
		_finish(startup_error)
		return

	_report["scene"] = _scene()
	_report["board_px"] = [_board.size.x, _board.size.y]
	_report["before"] = _authority()
	for _frame in WARMUP_FRAMES:
		await RenderingServer.frame_post_draw
	_report["after_warmup"] = _authority()
	_report["geometry"] = _geometry()
	_report["regular"] = await _sample(count, false)
	_report["after_regular"] = _authority()
	if _report.before != _report.after_warmup or _report.before != _report.after_regular:
		_finish("Warmup or steady sampling changed saved authority or playback")
		return
	if fixture.get("burst", false):
		_report["burst"] = await _sample(count, true)
		_report["after_burst"] = _authority()
		if not _report.burst.failure.is_empty():
			_finish(_report.burst.failure)
			return
	if args.has("perf-readback"):
		var image := root.get_texture().get_image()
		if image == null or image.is_empty() or image.save_png(_data.path_join("gpu-viewport.png")) != OK:
			_finish("GPU viewport readback failed")
			return
		_report["capture_source"] = "private-desktop GPU viewport readback after timing samples"
		_report["after_readback"] = _authority()
	if args.has("perf-scenery-breakdown"):
		_report["scenery_geometry"] = _scenery_geometry()
	_finish()


func _options() -> Dictionary:
	var values := {}
	for argument in OS.get_cmdline_user_args():
		var parts := argument.trim_prefix("--").split("=", true, 1)
		values[parts[0]] = parts[1] if parts.size() == 2 else true
	return values


func _wait_first_scene(fixture: Dictionary) -> String:
	var cold: Dictionary = _report.cold
	var deadline := Time.get_ticks_msec() + READY_TIMEOUT_MS
	var signed := false
	var drawn_actors: Array = []
	while Time.get_ticks_msec() < deadline:
		await RenderingServer.frame_post_draw
		var now := Time.get_ticks_usec()
		var row := _frame(now)
		if cold.initial_frames.is_empty():
			cold["first_post_draw_usec"] = now
			cold["first_post_draw_unix_sec"] = Time.get_unix_time_from_system()
		if cold.initial_frames.size() < COLD_FRAME_COUNT:
			cold.initial_frames.append(row)
		if _app.client.blocked:
			return "The authority could not open the signed fixture: " + _app.notice.text
		if not signed and not _app.client.busy and not _app.client.frame.is_empty():
			var frame: Dictionary = _app.client.frame
			if frame.get("status") != "SNAPSHOT" or str(frame.get("state_digest", "")).length() != 64 \
					or int(frame.get("state_version", -1)) < 0 or not _app.client.pending.is_empty():
				return "No verified initial authority snapshot"
			var local_files: Dictionary = _authority().saved_files
			var receipt_files: Dictionary = frame.get("files", {})
			if not local_files.has("save.json") or receipt_files.get("save.json") != local_files["save.json"]:
				return "The signed snapshot did not verify the copied primary save"
			for name: String in ["save.json.bak", "save.json.finale_retry.json"]:
				if receipt_files.get(name) != local_files.get(name):
					return "The signed snapshot did not verify " + name
			var actual := _scene()
			for field: String in ["phase", "region", "site", "encounter", "battle_board_id"]:
				if fixture.has(field) and fixture[field] != actual[field]:
					return "Fixture %s expected %s=%s, got %s" % [fixture.id, field, fixture[field], actual[field]]
			cold["first_snapshot_post_draw_usec"] = now
			signed = true
		if signed:
			cold.signed_scene_frames.append(row)
			if _board_has_scene_before_draw and row[8] and row[9] and row[1] > 0:
				drawn_actors = _app.board.stage.actors.keys()
				if not cold.has("first_board_post_draw_usec"):
					cold["first_board_post_draw_usec"] = now
					cold["first_board_post_draw_unix_sec"] = Time.get_unix_time_from_system()
					cold["first_board_row"] = row
					cold["first_board_scene_content"] = {"scenery": _app.board.stage.scenery.size(),
						"actors": drawn_actors.size()}
			if cold.has("first_board_post_draw_usec") and not cold.has("models_settled_post_draw_usec"):
				var status := _model_status(drawn_actors)
				cold["model_status"] = status
				if status.complete:
					cold["models_settled_post_draw_usec"] = now
			if cold.has("models_settled_post_draw_usec") and cold.signed_scene_frames.size() >= COLD_FRAME_COUNT:
				return ""
	return "Timed out waiting for a rendered signed board and its staged models: " + str(cold.get("model_status", {}))


func _model_status(drawn_actors: Array) -> Dictionary:
	var stage = _app.board.stage
	var expected := []
	match _phase():
		"EXPLORE":
			expected.append(stage.COMMANDER_EXPLORE_ID)
		"BATTLE":
			for row: Dictionary in _battle().get("actors", []):
				if row.pos is Array and stage.is_model_pending(row.kind, row.side == "enemy"):
					expected.append(row.id)
		"CONTACT":
			for row: Dictionary in _app.view.get("party", []):
				if row.deployed and row.deployable and int(row.injury_days) == 0 \
						and row.position is Array and stage.is_model_pending(row.unit_id):
					expected.append(row.instance_id)
			for row: Dictionary in _app.model.map.get("enemy_preview", []):
				if stage.is_model_pending(row.kind, true):
					expected.append(row.id)
	var missing := expected.filter(func(id): return id not in drawn_actors)
	var art_pending: bool = _app.board.is_art_loading() if _app.board.has_method("is_art_loading") else false
	var ui = _app._explore_ui
	if ui != null and ui.has_method("is_map_art_loading"):
		art_pending = art_pending or ui.is_map_art_loading()
	var pending: bool = stage._has_model_work() or stage.warmup_pawn != null or art_pending
	var has_models: bool = not stage.scenery.is_empty() if _phase() == "TOWN" else not expected.is_empty()
	return {"complete": not pending and missing.is_empty() and has_models,
		"background_work_pending": pending, "expected_actor_count": expected.size(),
		"drawn_actor_count": drawn_actors.size(), "missing_actor_ids": missing}


func _before_draw() -> void:
	_pre_draw_usec = Time.get_ticks_usec()
	_board_update_requested = _board.render_target_update_mode != SubViewport.UPDATE_DISABLED
	if not _report.cold.has("models_settled_post_draw_usec"):
		_board_has_scene_before_draw = _app.opened and not _app._explore_contact_wait \
			and _app.board.stage.warmup_pawn == null and _board.size.x > 96 and _board.size.y > 96


func _frame(now: int) -> Array:
	var elapsed := now - _last_draw_usec
	_last_draw_usec = now
	if not _report.cold.has("models_settled_post_draw_usec"):
		if not _report.cold.has("render_sync_usec"):
			_report.cold["render_sync_usec"] = []
		_report.cold.render_sync_usec.append(now - _pre_draw_usec)
	return [elapsed,
		_board.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME),
		int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)),
		RenderingServer.viewport_get_measured_render_time_cpu(_board_rid),
		RenderingServer.viewport_get_measured_render_time_gpu(_board_rid),
		RenderingServer.viewport_get_measured_render_time_cpu(_root_rid),
		RenderingServer.viewport_get_measured_render_time_gpu(_root_rid),
		_board.render_target_update_mode, _board_update_requested,
		_board_display.is_visible_in_tree(), _phase()]


func _sample(count: int, burst: bool) -> Dictionary:
	var samples := []
	var receipts := []
	var events := {}
	var report := {"columns": COLUMNS, "samples": samples, "receipts": receipts, "events": events, "failure": ""}
	var step_pending := false
	var version := int(_app.client.frame.state_version)
	var tick := int(_battle().get("tick", -1))
	var battle_id := str(_battle().get("id", ""))
	var next_step := 0
	var step_frame := 0
	# Use the same authority-driven pacing as smoke_battle_vfx, without its old-VFX baseline mode.
	# Time from a rendered anchor so even the first interval has two compositor timestamps.
	await RenderingServer.frame_post_draw
	_last_draw_usec = Time.get_ticks_usec()
	for frame_index in count:
		await RenderingServer.frame_post_draw
		var now := Time.get_ticks_usec()
		samples.append(_frame(now))
		if not burst or not report.failure.is_empty():
			continue
		if _app.client.blocked:
			report.failure = "Authority blocked during burst"
			continue
		if step_pending and not _app.client.busy:
			var row: Dictionary = _app.client.frame
			var battle := _battle()
			var next_tick := int(battle.get("tick", -1))
			if int(row.state_version) != version + 1 or str(battle.get("id", "")) != battle_id \
					or next_tick != tick + 1 or _phase() != "BATTLE":
				report.failure = "A real step failed to advance exactly one version and one beat in the same battle"
				continue
			version += 1
			tick = next_tick
			step_pending = false
			receipts.append({"version": version, "digest": row.state_digest, "tick": tick, "phase": _phase(),
				"battle_id": battle_id, "region": _app.view.region, "site": _app.view.site,
				"command": "step", "args": [], "submitted_frame": step_frame, "receipt_frame": frame_index + 1})
			for event: Dictionary in battle.get("events", []):
				if int(event.get("tick", -1)) == tick:
					var kind := str(event.get("type", ""))
					events[kind] = int(events.get(kind, 0)) + 1
			var delay: Vector2 = _app.BATTLE_DELAYS[_app._battle_pace]
			next_step = now + int((delay.y if _app._new_warning else delay.x) * 1000000.0)
		if not step_pending and receipts.size() < BURST_STEPS and _phase() == "BATTLE" \
				and now >= next_step and not _app.client.busy \
				and _app.view.get("battle_memory", {}).is_empty():
			step_frame = frame_index + 1
			step_pending = _app.client.submit("step", [])
			if not step_pending:
				report.failure = "The game rejected a real step before sending it"
	if burst and report.failure.is_empty() and (step_pending or receipts.size() != BURST_STEPS):
		report.failure = "Fewer than four real signed steps completed inside the sampled burst"
	return report


func _phase() -> String:
	var phase: String = _app.view.get("phase", "")
	return "CONTACT" if phase == "EXPLORE" and _app.view.get("route", {}).get("contact_pending", false) else phase


func _scene() -> Dictionary:
	var map = _app.model.get("map")
	return {"phase": _phase(), "region": _app.view.get("region"), "site": _app.view.get("site"),
		"encounter": _battle().get("encounter"),
		"battle_board_id": map.get("board_id") if map is Dictionary else null}


func _battle() -> Dictionary:
	var value = _app.view.get("battle_view")
	return value if value is Dictionary else {}


func _authority() -> Dictionary:
	var slot := _data.path_join("runs").path_join(_app.case_name)
	var hashes := {}
	for name: String in SLOT_FILES:
		var path := slot.path_join(name)
		if FileAccess.file_exists(path):
			hashes[name] = FileAccess.get_sha256(path)
	return {"state_version": _app.client.frame.state_version, "state_digest": _app.client.frame.state_digest,
		"saved_files": hashes, "pending": _app.client.pending.duplicate(true),
		"timer_stopped": _app._battle_timer.is_stopped(), "playback_running": _app._playback_running}


func _geometry() -> Dictionary:
	var board = _app.board
	var cells: Array = board.coordinate_map.keys()
	cells.sort_custom(func(a: Vector2i, b: Vector2i): return a.x < b.x or (a.x == b.x and a.y < b.y))
	var coordinates := []
	for cell: Vector2i in cells:
		var point: Vector2 = board.coordinate_map[cell]
		coordinates.append([cell.x, cell.y, point.x, point.y])
	var scenery: Array = board.stage.scenery.keys()
	scenery.sort()
	return {"layout_cells_sha256": JSON.stringify(board._layout_cells, "", true, true).sha256_text(),
		"layout_cells_count": board._layout_cells.size(), "coordinate_map_q_r_x_y": coordinates,
		"battle_board_id": board.map_data.get("board_id"), "stage_scenery_ids": scenery,
		"sideways": board._sideways, "scale": board._scale}


func _scenery_geometry() -> Dictionary:
	var stage = _app.board.stage
	var result := {}
	for id: String in stage.scenery:
		var nodes: Array = [stage.scenery[id]]
		var counts := {"mesh_nodes": 0, "multimesh_nodes": 0, "mesh_surfaces": 0, "multimesh_instances": 0}
		while not nodes.is_empty():
			var node: Node = nodes.pop_back()
			nodes.append_array(node.get_children())
			if node is MeshInstance3D and node.mesh != null and node.is_visible_in_tree():
				counts.mesh_nodes += 1
				counts.mesh_surfaces += node.mesh.get_surface_count()
			elif node is MultiMeshInstance3D and node.multimesh != null \
					and node.multimesh.mesh != null and node.is_visible_in_tree():
				counts.multimesh_nodes += 1
				counts.mesh_surfaces += node.multimesh.mesh.get_surface_count()
				var visible: int = node.multimesh.visible_instance_count
				counts.multimesh_instances += node.multimesh.instance_count if visible < 0 else visible
		result[id] = counts
	return {"source": "visible stage scene nodes after timing samples; not GPU draw counts", "pieces": result}


func _finish(failure := "") -> void:
	_report.failure = failure
	if _app != null:
		var stage = _app.board.stage
		_report["startup_profile"] = {"main": _app.get("startup_timings"),
			"audio": root.get_node("P06Soundscape").get("startup_timings"),
			"textures": _app.board.field_art_timings, "assets": stage.asset_load_timings,
			"scenery": stage.get("scenery_timings"), "attachments": stage.actor_attachment_timings,
			"board_refresh": stage.contact_timings, "panels": _app.panel_timings,
			"receipts": _app.client.receipt_timings,
			"render_sync_note": "pre_draw to post_draw includes renderer sync, shader/driver work and font drawing; not a shader-only GPU timer",
			"pipeline_counters_applicable": RenderingServer.get_current_rendering_method() != "gl_compatibility"}
	if _board_rid.is_valid():
		RenderingServer.frame_pre_draw.disconnect(_before_draw)
		RenderingServer.viewport_set_measure_render_time(_root_rid, false)
		RenderingServer.viewport_set_measure_render_time(_board_rid, false)
	var file := FileAccess.open(_data.path_join("observer.json"), FileAccess.WRITE)
	if file == null:
		push_error("Could not save VS performance measurements")
		quit(2)
		return
	file.store_string(JSON.stringify(_report))
	file.close()
	quit(0 if failure.is_empty() else 1)
