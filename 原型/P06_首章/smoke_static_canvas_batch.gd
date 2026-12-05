extends SceneTree

const StaticCanvasBatch = preload("res://static_canvas_batch.gd")
const CANVAS_SIZE := Vector2i(112, 96)
const BACKGROUND := Color("242d31")
# Compatibility uses half-precision colors for native draw_line primitives.
const MAX_CHANNEL_DELTA := 2


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	if DisplayServer.get_name() == "headless":
		push_error("Static canvas batch pixel comparison requires a rendering window.")
		quit(2)
		return
	var failed := false
	for factor: float in [1.0, 1.5]:
		var native := _create_viewport(factor, false)
		var batched := _create_viewport(factor, true)
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		var result := _compare(native.get_texture().get_image(), batched.get_texture().get_image(), factor)
		print(JSON.stringify(result))
		failed = failed or not result.passed
		native.queue_free()
		batched.queue_free()
	quit(1 if failed else 0)


func _create_viewport(factor: float, batched: bool) -> SubViewport:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(Vector2(CANVAS_SIZE) * factor)
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var canvas := Node2D.new()
	canvas.scale = Vector2.ONE * factor
	canvas.draw.connect(func() -> void:
		canvas.draw_rect(Rect2(Vector2.ZERO, Vector2(CANVAS_SIZE)), BACKGROUND)
		if batched:
			var batch := StaticCanvasBatch.new(canvas)
			_draw_primitives(batch)
			batch.flush()
		else:
			_draw_primitives(canvas)
	)
	viewport.add_child(canvas)
	root.add_child(viewport)
	return viewport


func _draw_primitives(drawer) -> void:
	drawer.draw_colored_polygon(PackedVector2Array([
		Vector2(12.3, 12.17), Vector2(79.57, 15.67), Vector2(70.4, 57.8),
		Vector2(27.57, 64.19), Vector2(14.3, 51.17),
	]), Color("cd743cc4"))
	drawer.draw_polyline(PackedVector2Array([
		Vector2(15.23, 25.12), Vector2(15.23, 25.12), Vector2(36.87, 30.28),
		Vector2(44.11, 22.18), Vector2(60.48, 37.62), Vector2(60.48, 37.62),
	]), Color("e8d9b6ab"), 1.1, true)
	drawer.draw_polyline(PackedVector2Array([
		Vector2(27.24, 48.14), Vector2(27.24, 48.14), Vector2(33.61, 19.78),
		Vector2(76.61, 39.94), Vector2(60.42, 63.53), Vector2(27.24, 48.14),
	]), Color("3eb8abc0"), 2.2, true)
	drawer.draw_line(Vector2(12.44, 45.32), Vector2(82.29, 31.16), Color("7842bec4"), 3.6, true)
	drawer.draw_rect(Rect2(38.52, 25.46, 31.39, 28.82), Color("f5d791c2"), false, 1.2)
	drawer.draw_line(Vector2(29.94, 35.73), Vector2(78.22, 45.11), Color("303d9acb"), 4.6, true)
	drawer.draw_circle(Vector2(50.62, 39.84), 7.65, Color("82c446a7"), true, -1.0, true)
	drawer.draw_circle(Vector2(42.44, 44.67), 1.05, Color("472732a5"))
	drawer.draw_circle(Vector2(62.18, 47.37), 1.85, Color("f1ca8eaf"), true, -1.0, true)
	drawer.draw_string(ThemeDB.fallback_font, Vector2(39.2, 54.6), "AA",
		HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color("e3eacbba"))
	drawer.draw_line(Vector2(41.79, 51.49), Vector2(73.83, 46.33), Color("35b6a9ad"), 1.35, true)
	var point := Vector2(89.37, 72.31)
	drawer.draw_polyline(PackedVector2Array([point, point, point]), Color.WHITE, 3.6, true)
	drawer.draw_line(point, point, Color.WHITE, 2.8, true)
	drawer.draw_line(Vector2(13.12, 73.39), Vector2(89.34, 80.11), Color("e0aa70b7"))


func _compare(native: Image, batched: Image, factor: float) -> Dictionary:
	if (native == null or batched == null or native.is_empty() or batched.is_empty()
			or native.get_size() != batched.get_size()):
		return {"scale": factor, "passed": false, "reason": "Viewport readback failed."}
	native.convert(Image.FORMAT_RGBA8)
	batched.convert(Image.FORMAT_RGBA8)
	var probe := Vector2i(Vector2(20, 21) * factor)
	if native.get_pixelv(probe) == native.get_pixel(1, 1):
		return {"scale": factor, "passed": false, "reason": "Native primitive sample is empty."}

	var baseline := native.get_data()
	var candidate := batched.get_data()
	var size := native.get_size()
	var changed := 0
	var outside_tolerance := 0
	var largest_delta := 0
	var first_outlier := Vector2i(-1, -1)
	for y in size.y:
		for x in size.x:
			var offset := (y * size.x + x) * 4
			var delta := 0
			for channel in 4:
				delta = maxi(delta, absi(baseline[offset + channel] - candidate[offset + channel]))
			largest_delta = maxi(largest_delta, delta)
			if delta > 0:
				changed += 1
			if delta > MAX_CHANNEL_DELTA:
				if outside_tolerance == 0:
					first_outlier = Vector2i(x, y)
				outside_tolerance += 1

	return {"scale": factor, "passed": outside_tolerance == 0, "changed_pixels": changed,
		"largest_channel_delta": largest_delta, "pixels_outside_tolerance": outside_tolerance,
		"first_outlier_xy": [first_outlier.x, first_outlier.y]}
