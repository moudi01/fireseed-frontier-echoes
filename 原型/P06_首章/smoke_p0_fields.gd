extends RefCounted

const MirrorCourt = preload("res://mirror_court_board.gd")
const SaltCrossing = preload("res://salt_crossing_board.gd")
const ForgeCrossing = preload("res://forge_crossing_board.gd")
const CitadelRing = preload("res://citadel_ring_board.gd")
const DualFlank = preload("res://dual_flank_regional_art.gd")

const WARMUP_FRAMES := 30
const SAMPLE_FRAMES := 120
const COVER := ["LOW_OBSTACLE", "HIGH_OBSTACLE"]
const FALLBACK_ART := {
	"RG03": MirrorCourt.FIELD_ART,
	"RG05": ForgeCrossing.FIELD_ART,
	"RG06": "res://assets/dual_flank/rg06_mist_edge_ink.png",
	"RG08": "res://assets/dual_flank/rg08_ash_road_ink.png",
}


static func run(smoke) -> bool:
	var app: Control = smoke.app
	var phase: String = app.view.get("phase", "")
	var contact: bool = phase == "EXPLORE" and app.view.get("route", {}).get("contact_pending", false)
	if not contact and phase != "BATTLE":
		smoke.failure = "Regional evidence needs a genuine battle or placement contact"
		return false
	if app.client.busy or app.client.blocked or app._playback_running:
		smoke.failure = "Regional evidence needs a stable, paused snapshot"
		return false

	var root := ProjectSettings.globalize_path(str(app.data_dir))
	if not root.is_absolute_path():
		smoke.failure = "Regional evidence needs an absolute data directory"
		return false
	var save_path := root.path_join("runs").path_join(str(app.case_name)).path_join("save.json")
	var saved: Variant = JSON.parse_string(FileAccess.get_file_as_string(save_path))
	if not saved is Dictionary:
		smoke.failure = "Regional evidence could not read the loaded save"
		return false
	var before := _receipt(app, save_path)
	var region := str(app.view.get("region", ""))
	var site := str(app.view.get("site", ""))
	var board: Control = app.board
	var stage: Control = board.stage
	var map: Dictionary = board.map_data
	var battle: Dictionary = saved.get("battle") if saved.get("battle") is Dictionary else {}
	var board_id: String = battle.get("board_id", "")
	if contact:
		var bound: Variant = saved.get("regions", {}).get(region, {}).get("space")
		if bound is Dictionary:
			board_id = bound.get("boards", {}).get(site, {}).get("board_id", "")
	var encounter: String = "" if contact else battle.get("encounter_id", "")
	var occupied_cells: Array = map.get("battle_cells", []) if contact else battle.get("board_cells", [])
	var expected := _field_spec(region, site, board_id, encounter)
	var report := {
		"baseline": "--p0-baseline" in OS.get_cmdline_user_args(),
		"region": region, "site": site, "phase": "CONTACT" if contact else phase,
		"board": board_id, "projected_board": map.get("board_id", ""), "encounter": encounter,
		"terrain_source": "contact projection from saved board binding" if contact else "saved battle.board_cells",
		"start": before, "screenshot": "",
	}
	smoke.side_checks["p0_fields"] = report
	var fixture_errors: Array[String] = []
	var visual_errors: Array[String] = []
	if board_id.is_empty() or occupied_cells.is_empty() or expected.is_empty():
		fixture_errors.append("No supported authoritative board or grid for this fixture")
	if str(saved.get("region", "")) != region or str(saved.get("site", "")) != site:
		fixture_errors.append("Loaded snapshot does not match the saved region and site")
	for option in OS.get_cmdline_user_args():
		if option.begins_with("--p0-region=") and option.get_slice("=", 1) != region:
			fixture_errors.append("Fixture region differs from the expected region")
		if option.begins_with("--p0-field=") and option.get_slice("=", 1) != expected.get("mode"):
			fixture_errors.append("Fixture does not exercise the expected visual route")

	var render_error := await _measure(app, stage, root, report)
	if not render_error.is_empty():
		fixture_errors.append(render_error)
	_check_field(board, stage, expected, occupied_cells, report, visual_errors)
	_check_badges(board, app.view, contact, report, visual_errors)
	var after := _receipt(app, save_path)
	if before.version < 0 or before.digest.is_empty() or before.primary_sha256.is_empty() or before != after:
		fixture_errors.append("State version, receipt digest, or primary save differs across review")
	report["end"] = after
	report["fixture_errors"] = fixture_errors
	report["visual_errors"] = visual_errors
	var failures := fixture_errors if report.baseline else fixture_errors + visual_errors
	if not failures.is_empty():
		smoke.failure = " | ".join(failures)
	return failures.is_empty()


static func _receipt(app: Control, save_path: String) -> Dictionary:
	var frame: Dictionary = app.client.frame
	return {"version": int(frame.get("state_version", -1)), "digest": str(frame.get("state_digest", "")),
		"primary_sha256": FileAccess.get_sha256(save_path)}


static func _field_spec(region: String, site: String, board_id: String, encounter: String) -> Dictionary:
	if board_id == CitadelRing.BOARD_ID and encounter in ["BATTLE-DEMON", "BATTLE-ADMIN"]:
		return {"mode": "specialized", "art": CitadelRing.FIELD_ART, "prefix": "citadel",
			"terrain": COVER + ["HIGH_GROUND"]}
	if board_id == ForgeCrossing.BOARD_ID and not ForgeCrossing.field_art_path(region, site).is_empty():
		return {"mode": "specialized", "art": ForgeCrossing.FIELD_ART, "prefix": "forge",
			"terrain": COVER + ["HIGH_GROUND"]}
	if board_id == SaltCrossing.BOARD_ID and not SaltCrossing.field_art_path(region, site).is_empty():
		return {"mode": "specialized", "art": SaltCrossing.FIELD_ART, "prefix": "salt",
			"terrain": ["LOW_OBSTACLE", "HIGH_GROUND"]}
	if board_id == MirrorCourt.BOARD_ID and not MirrorCourt.field_art_path(region, site).is_empty():
		return {"mode": "specialized", "art": MirrorCourt.FIELD_ART, "prefix": "mirror", "terrain": COVER}
	if region == "RG04" and site != "G" and board_id in ["SALT_CROSSING", "DRY_ISLAND", "MIRROR_COURT", "OPEN"]:
		return {"mode": "specialized", "art": "res://assets/salt_crossing/rg04_lakeshore_ink.png"}
	var regional := DualFlank.field_art_path(region, board_id)
	if not regional.is_empty():
		return {"mode": "specialized", "art": regional}
	if FALLBACK_ART.has(region):
		return {"mode": "ordinary", "art": FALLBACK_ART[region], "prefix": "ordinary", "terrain": COVER}
	return {}


static func _check_field(board: Control, stage: Control, expected: Dictionary, cells: Array,
		report: Dictionary, errors: Array[String]) -> void:
	var texture: Texture2D = board._field_art
	var art_path := texture.resource_path if texture != null else ""
	var ordinary: bool = board.get("_ordinary_field") == true
	report["art"] = {"expected": expected.get("art", ""), "actual": art_path,
		"expected_mode": expected.get("mode", ""), "ordinary_fallback": ordinary}
	if art_path.is_empty() or not ResourceLoader.exists(art_path, "Texture2D") or art_path != expected.get("art"):
		errors.append("The expected regional field texture did not render")
	if ordinary != (expected.get("mode") == "ordinary"):
		errors.append("Ordinary and specialized field precedence differs from the saved board binding")

	var grid := _terrain_index(cells)
	var drawn := _terrain_index(board._layout_cells)
	report["grid_cells"] = {"authoritative": grid.size(), "drawn": drawn.size()}
	if grid.is_empty() or grid != drawn:
		errors.append("The displayed cell coordinates or terrain differ from the authoritative board")
	var kept: Array[Dictionary] = []
	var expected_props := {}
	var scenery: Dictionary = stage.scenery
	var placements: Dictionary = stage._scenery_placements
	var prefix: String = expected.get("prefix", "")
	if expected.get("mode") == "ordinary" and scenery.is_empty():
		errors.append("Ordinary regional field has no 3D scenery")
	for cell: Vector2i in grid:
		var terrain: String = grid[cell]
		if terrain in COVER or terrain == "HIGH_GROUND":
			kept.append({"q": cell.x, "r": cell.y, "terrain": terrain})
		if terrain not in expected.get("terrain", []):
			continue
		var id := "%s-cover-%d-%d" % [prefix, cell.x, cell.y]
		expected_props[id] = true
		var node: Node3D = scenery.get(id)
		var pixel: Vector2 = board.coordinate_map.get(cell, Vector2.INF)
		var row: Dictionary = placements.get(id, {})
		if (node == null or pixel == Vector2.INF or not node.visible
				or not pixel.is_equal_approx(row.get("pixel", Vector2.INF))
				or stage.camera.unproject_position(node.global_position).distance_to(pixel) > 1.0):
			errors.append("Cover at %d,%d does not render at its authoritative cell" % [cell.x, cell.y])
		kept[-1]["prop"] = id
		kept[-1]["asset"] = row.get("asset", "")
	for prop_id: String in scenery:
		if prop_id.contains("-cover-") and not expected_props.has(prop_id):
			errors.append("Cover prop %s has no matching authoritative terrain cell" % prop_id)
	if not prefix.is_empty() and scenery.is_empty():
		errors.append("Expected visible board scenery")
	if expected.get("mode") == "ordinary" and expected_props.is_empty() and not scenery.has("ordinary-edge"):
		errors.append("Open field is missing its off-grid scenery")
	report["terrain"] = kept
	report["scenery"] = scenery.keys()


static func _terrain_index(rows: Array) -> Dictionary:
	var index := {}
	for row: Dictionary in rows:
		index[Vector2i(int(row.q), int(row.r))] = row.get("terrain_id", "")
	return index


static func _check_badges(board: Control, view: Dictionary, contact: bool,
		report: Dictionary, errors: Array[String]) -> void:
	var badge_ids := {}
	var rows: Array = view.get("party", []) if contact else view.get("battle_view", {}).get("actors", [])
	var badges: Array[Dictionary] = []
	for actor: Dictionary in rows:
		if actor.get("side", "player") != "player" or not actor.get("deployed", true):
			continue
		var id: String = actor.get("id", actor.get("instance_id", ""))
		var badge: String = actor.get("badge", "")
		var kind: String = actor.get("kind", actor.get("unit_id", ""))
		var marker: Dictionary = board._unit_markers.get(id, {})
		var visible: String = marker.get("label_style", {}).get("badge", "")
		badges.append({"id": id, "kind": kind, "badge": badge, "board_label": visible})
		if (badge.is_empty() or badge == "队" or badge == "药0001" or badge_ids.has(badge)
				or not visible.begins_with(badge)):
			errors.append("Player badge %s (%s) is missing, generic, or duplicated" % [badge, id])
		badge_ids[badge] = id
	report["badges"] = badges
	if badges.is_empty():
		errors.append("No deployed allied badges in this fixture")


static func _measure(app: Control, stage: Control, root: String, report: Dictionary) -> String:
	if DisplayServer.get_name() == "headless" or stage.viewport_3d == null:
		return "Regional render samples need a GPU window and active board viewport"
	var viewport: SubViewport = stage.viewport_3d
	var rid := viewport.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(rid, true)
	for _frame in WARMUP_FRAMES:
		await RenderingServer.frame_post_draw

	var samples: Array[Array] = []
	var frame_intervals: Array[int] = []
	var board_draw_calls: Array[int] = []
	var total_draw_calls: Array[int] = []
	var prior := Time.get_ticks_usec()
	for _frame in SAMPLE_FRAMES:
		await RenderingServer.frame_post_draw
		var now := Time.get_ticks_usec()
		var elapsed := now - prior
		var board_count := viewport.get_render_info(
			Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME)
		var total_count := int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
		samples.append([elapsed, board_count, total_count,
			RenderingServer.viewport_get_measured_render_time_cpu(rid),
			RenderingServer.viewport_get_measured_render_time_gpu(rid)])
		frame_intervals.append(elapsed)
		board_draw_calls.append(board_count)
		total_draw_calls.append(total_count)
		prior = now
	RenderingServer.viewport_set_measure_render_time(rid, false)
	frame_intervals.sort()
	board_draw_calls.sort()
	total_draw_calls.sort()
	var median := ceili(SAMPLE_FRAMES * 0.5) - 1
	var p95 := ceili(SAMPLE_FRAMES * 0.95) - 1
	report["performance"] = {
		"warmup_frames": WARMUP_FRAMES, "sample_frames": SAMPLE_FRAMES,
		"columns": ["frame_usec", "board_draw_calls", "total_draw_calls", "board_cpu_ms", "board_gpu_ms"],
		"samples": samples, "board_update_mode": viewport.render_target_update_mode,
		"adapter": RenderingServer.get_video_adapter_name(),
		"p50_frame_usec": frame_intervals[median], "p95_frame_usec": frame_intervals[p95],
		"p50_board_draw_calls": board_draw_calls[median], "p50_total_draw_calls": total_draw_calls[median],
		"viewport_px": [viewport.size.x, viewport.size.y],
	}
	var image := app.get_viewport().get_texture().get_image()
	var path := root.path_join(str(app.case_name) + ".p0-regional-fields.png")
	if image == null or image.is_empty() or image.save_png(path) != OK:
		return "Could not save the rendered regional viewport"
	report["screenshot"] = path
	return ""
