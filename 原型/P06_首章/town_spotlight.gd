extends CanvasLayer

signal next_requested
signal skip_requested

const SPOTLIGHT_SHADER := preload("res://town_spotlight.gdshader")
const TextFinish := preload("res://town_text.gd")
const MOVE_TIME := 0.24
const PULSE_TIME := 0.18
const GOLD := Color("e4b878")
const COPY_INK := Color("eed8b2")


class PointerGate extends Control:
	signal blocked_press

	var opening := Rect2()
	var extra_openings: Array[Rect2] = []

	func _has_point(point: Vector2) -> bool:
		if not Rect2(Vector2.ZERO, size).has_point(point):
			return false
		if opening.has_point(point):
			return false
		for rect: Rect2 in extra_openings:
			if rect.has_point(point):
				return false
		return true

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			blocked_press.emit()
		elif event is InputEventScreenTouch and event.pressed:
			blocked_press.emit()
		accept_event()


var next_button: Button
var skip_button: Button

var _root: Control
var _gate: PointerGate
var _shade: ColorRect
var _rim: ColorRect
var _shade_material: ShaderMaterial
var _rim_material: ShaderMaterial
var _backdrop: TextureRect
var _marks: Control
var _dialogue: Control
var _prompt: Label
var _speaker: Label
var _copy: Label
var _serif: Font
var _step := ""
var _target: Control
var _caption_target: Control
var _allow_continue := false
var _reduced := false
var _large := false
var _start_box := Rect2()
var _start_shape := 0.0
var _slide := MOVE_TIME
var _box := Rect2()
var _shape := 0.0
var _halo_box := Rect2()
var _clock := 0.0
var _pulse_left := 0.0
var _ring_strength := 0.9
var _arrow_tip := Vector2.ZERO
var _arrow_start := Vector2.ZERO
var _rule_y := 0.0
var _speaker_mark := Vector2.ZERO


func compose(serif: Font) -> void:
	if _root != null:
		return
	layer = 8
	_root = Control.new()
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_serif = serif if serif != null else _root.get_theme_default_font()
	_shade = ColorRect.new()
	_shade_material = _spotlight_material(false)
	_shade.material = _shade_material
	_add_full(_root, _shade)

	_gate = PointerGate.new()
	_add_full(_root, _gate)
	_gate.mouse_filter = Control.MOUSE_FILTER_STOP
	_gate.mouse_force_pass_scroll_events = false
	_gate.blocked_press.connect(pulse)

	_backdrop = TextureRect.new()
	_backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_backdrop.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_backdrop.texture = _dialogue_gradient()
	_root.add_child(_backdrop)

	_rim = ColorRect.new()
	_rim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rim_material = _spotlight_material(true)
	_rim.material = _rim_material
	_root.add_child(_rim)
	_marks = Control.new()
	_add_full(_root, _marks)
	_marks.draw.connect(_draw_marks)
	_prompt = _label(_marks, Color("ffe0a1"))
	_prompt.clip_text = true
	_prompt.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS

	_dialogue = Control.new()
	_add_full(_root, _dialogue)
	_dialogue.draw.connect(_draw_dialogue)
	_speaker = _label(_dialogue, Color("ce9f7c"))
	_copy = _label(_dialogue, COPY_INK)
	_copy.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	next_button = Button.new()
	next_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	next_button.add_theme_font_override("font", _serif)
	next_button.add_theme_color_override("font_color", COPY_INK)
	next_button.add_theme_color_override("font_hover_color", Color("fff0ce"))
	next_button.add_theme_color_override("font_pressed_color", Color("fff0ce"))
	next_button.add_theme_color_override("font_disabled_color", Color("ac987f"))
	next_button.add_theme_stylebox_override("normal", _button_face(Color("281c15"), Color("806044")))
	next_button.add_theme_stylebox_override("hover", _button_face(Color("3e2a1d"), GOLD))
	next_button.add_theme_stylebox_override("pressed", _button_face(Color("4b3021"), GOLD))
	next_button.add_theme_stylebox_override("disabled", _button_face(Color("211914"), Color("564437")))
	next_button.pressed.connect(func() -> void: next_requested.emit())
	_dialogue.add_child(next_button)
	skip_button = Button.new()
	skip_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	skip_button.add_theme_font_override("font", _serif)
	skip_button.add_theme_color_override("font_color", Color("c9b79f"))
	skip_button.add_theme_color_override("font_hover_color", Color("fff0ce"))
	skip_button.add_theme_color_override("font_pressed_color", Color("fff0ce"))
	skip_button.add_theme_stylebox_override("normal", _button_face(Color("1e1611e6"), Color("6c5640")))
	skip_button.add_theme_stylebox_override("hover", _button_face(Color("322419"), GOLD))
	skip_button.add_theme_stylebox_override("pressed", _button_face(Color("422c1f"), GOLD))
	skip_button.pressed.connect(func() -> void: skip_requested.emit())
	skip_button.hide()
	_dialogue.add_child(skip_button)
	TextFinish.apply(_prompt, _serif)
	TextFinish.apply(_dialogue, _serif)
	_root.resized.connect(_resize)
	_root.hide()
	set_continue("", false)
	set_skip("")
	set_process(false)


func present(step: String, target: Control, copy: String, speaker: String, reduced: bool, large: bool,
		prompt: String = "点击此处") -> void:
	if _root == null:
		compose(null)
	if step.is_empty():
		_step = ""
		_target = null
		_box = Rect2()
		_halo_box = Rect2()
		_pulse_left = 0.0
		_gate.opening = Rect2()
		_gate.extra_openings.clear()
		_root.hide()
		set_process(false)
		return

	var new_step := step != _step
	var layout_changed := _speaker.text != speaker or _copy.text != copy or _large != large
	if new_step:
		_start_box = _box
		_start_shape = _shape
		_slide = 0.0 if _start_box.has_area() and not reduced else MOVE_TIME
		_pulse_left = 0.0
	if reduced:
		_slide = MOVE_TIME
		_pulse_left = 0.0
	_step = step
	_target = target
	var world_target := step.ends_with("-building") or step == "commission-dialogue"
	var light_modal := step.begins_with("confirm-") or step == "commission-action" or step.begins_with("contact-deploy-")
	_shade_material.set_shader_parameter("shade_strength", 0.68 if world_target else (0.38 if light_modal else 0.48))
	_large = large
	_reduced = reduced
	_prompt.text = prompt
	_speaker.text = speaker
	_copy.text = copy
	_sync_continue()
	_root.show()
	if layout_changed or new_step:
		_layout_dialogue()
	_track(0.0)
	set_process(true)


func set_continue(caption: String, available: bool) -> void:
	if _root == null:
		compose(null)
	var layout_changed := next_button.text != caption
	_allow_continue = available
	next_button.text = caption
	next_button.visible = not caption.is_empty()
	_sync_continue()
	if layout_changed:
		_layout_dialogue()
	if not _step.is_empty():
		_track(0.0)


func set_skip(caption: String) -> void:
	if _root == null:
		compose(null)
	var layout_changed := skip_button.text != caption or skip_button.visible != (not caption.is_empty())
	skip_button.text = caption
	skip_button.visible = not caption.is_empty()
	skip_button.mouse_filter = Control.MOUSE_FILTER_STOP if skip_button.visible else Control.MOUSE_FILTER_IGNORE
	if layout_changed:
		_layout_dialogue()
	if not _step.is_empty():
		_track(0.0)


func pulse() -> void:
	if not _reduced and not _step.is_empty() and _halo_box.has_area():
		_pulse_left = PULSE_TIME


func _process(delta: float) -> void:
	_track(delta)


func _resize() -> void:
	if not _step.is_empty():
		_layout_dialogue()
		_track(0.0)


func _sync_continue() -> void:
	next_button.disabled = not _allow_continue
	var active := _allow_continue and next_button.visible and (_target == next_button or skip_button.visible)
	next_button.mouse_filter = Control.MOUSE_FILTER_STOP if active else Control.MOUSE_FILTER_IGNORE


func set_readable_caption(target: Control) -> void:
	_caption_target = target


func _track(delta: float) -> void:
	var caption := Rect2()
	if is_instance_valid(_caption_target) and _caption_target.is_visible_in_tree():
		caption = _caption_target.caption_rect()
		caption.position += _caption_target.get_global_rect().position
	_shade_material.set_shader_parameter("caption_rect", Vector4(caption.position.x, caption.position.y, caption.size.x, caption.size.y))
	var target_rect := _visible_target_rect()
	var has_target := target_rect.has_area()
	var has_hole := has_target or _halo_box.has_area()
	_shade_material.set_shader_parameter("has_target", has_hole)
	_shade_material.set_shader_parameter("surface_size", _root.size)
	_rim.visible = has_hole
	_marks.visible = has_hole
	if not has_target:
		# Keep the rendered hole while a newly mounted control is waiting for layout.
		_gate.opening = Rect2()
		return

	var ellipse := _step.ends_with("-building")
	var destination := target_rect.grow_individual(6.0, 4.0, 6.0, 4.0) if target_rect.size.y < 60.0 else target_rect.grow(6.0)
	if ellipse:
		var half := target_rect.size * 0.65 + Vector2(13.0, 13.0)
		destination = Rect2(target_rect.get_center() - half, half * 2.0)
	else:
		destination = destination.intersection(Rect2(Vector2(4.0, 4.0), (_root.size - Vector2(8.0, 8.0)).max(Vector2.ZERO)))
	_slide = minf(MOVE_TIME, _slide + delta)
	var blend := smoothstep(0.0, MOVE_TIME, _slide)
	_box = Rect2(_start_box.position.lerp(destination.position, blend), _start_box.size.lerp(destination.size, blend))
	_shape = lerpf(_start_shape, 1.0 if ellipse else 0.0, blend)

	var scale := 1.0
	var drift := 0.0
	_ring_strength = 0.90
	if not _reduced:
		_clock = fmod(_clock + delta, 1.8)
		_ring_strength = 0.825 + 0.175 * sin(TAU * _clock / 1.8)
		drift = 5.0 * sin(TAU * _clock / 0.9)
		_pulse_left = maxf(0.0, _pulse_left - delta)
		scale += 0.06 * sin(PI * _pulse_left / PULSE_TIME)
	var half_size := _box.size * 0.5 * scale
	_halo_box = Rect2(_box.get_center() - half_size, half_size * 2.0)
	_gate.opening = target_rect.intersection(_halo_box) if _target != next_button or _allow_continue else Rect2()
	_gate.extra_openings.clear()
	if next_button.visible and _allow_continue:
		_gate.extra_openings.append(Rect2(next_button.position, next_button.size))
	if skip_button.visible:
		_gate.extra_openings.append(Rect2(skip_button.position, skip_button.size))
	var ring_surface := _halo_box.grow(20.0)
	_place(_rim, ring_surface)
	_set_hole(_shade_material, _halo_box.get_center(), half_size)
	_set_hole(_rim_material, ring_surface.size * 0.5, half_size)
	_rim_material.set_shader_parameter("surface_size", ring_surface.size)
	_rim_material.set_shader_parameter("ring_strength", _ring_strength)
	_layout_arrow(drift)
	_marks.queue_redraw()


func _visible_target_rect() -> Rect2:
	if not is_instance_valid(_target) or _target.is_queued_for_deletion() or not _target.is_visible_in_tree():
		return Rect2()
	var to_gate := _gate.get_global_transform_with_canvas().affine_inverse()
	var bounds := to_gate * _target.get_canvas_transform() * _target.get_global_rect()
	bounds = bounds.intersection(Rect2(Vector2.ZERO, _gate.size))
	var ancestor := _target.get_parent()
	while ancestor is CanvasItem:
		if ancestor is Control and ancestor.clip_contents:
			var parent_clip: Control = ancestor
			var clip := to_gate * parent_clip.get_canvas_transform() * parent_clip.get_global_rect()
			bounds = bounds.intersection(clip)
		ancestor = ancestor.get_parent()
	return bounds


func _layout_dialogue() -> void:
	var view := _root.size
	if view.x < 1.0 or view.y < 1.0:
		return
	var has_speaker := not _speaker.text.is_empty()
	var has_copy := not _copy.text.is_empty()
	var has_dialogue := has_speaker or has_copy
	_backdrop.visible = has_dialogue or next_button.visible
	_dialogue.visible = _backdrop.visible
	var speaker_px := 28 if _large else 24
	var body_px := 29 if _large else 24
	var button_px := 22 if _large else 18
	var right_dock_step := _step in ["recommend", "depart", "contact-deploy-4a", "contact-deploy-4b"]
	var zone_width := (view.x * 0.58) if right_dock_step else view.x
	var body_width := minf(950.0, zone_width - minf(94.0, zone_width * 0.15))
	if right_dock_step:
		body_width = maxf(260.0, zone_width - 72.0)
	else:
		body_width = minf(body_width, maxf(view.x * 0.68, view.x - 140.0) if view.x < 850.0 else view.x * 0.66)
	var body_left := 42.0 if right_dock_step else (view.x - body_width) * 0.5
	_speaker.add_theme_font_size_override("font_size", speaker_px)
	_copy.add_theme_font_size_override("font_size", body_px)
	next_button.add_theme_font_size_override("font_size", button_px)
	skip_button.add_theme_font_size_override("font_size", maxi(14, button_px - 2))
	var button_height := 46.0 if _large else 42.0
	var button_width := maxf(122.0, next_button.get_minimum_size().x)
	var bottom := view.y - 20.0
	var right_margin := 24.0 if right_dock_step else minf(74.0, view.x * 0.058)
	var next_x := zone_width - button_width - right_margin
	_place(next_button, Rect2(next_x, bottom - button_height, button_width, button_height))
	if skip_button.visible:
		var skip_w := maxf(110.0, skip_button.get_minimum_size().x)
		var skip_x := (next_x - skip_w - 12.0) if next_button.visible else (zone_width - skip_w - right_margin)
		_place(skip_button, Rect2(skip_x, bottom - button_height, skip_w, button_height))
	# The button has its own reserved row, including when no caption is present.
	var has_controls := next_button.visible or skip_button.visible
	var body_bottom := bottom - ((button_height + 24.0) if has_controls else 18.0)
	var wrapped := _serif.get_multiline_string_size(_copy.text, HORIZONTAL_ALIGNMENT_LEFT, body_width,
		body_px, -1, TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE).y
	var body_height := maxf(ceilf(wrapped) + 4.0, float(body_px) + 6.0) if has_copy else 0.0
	var body_top := body_bottom - body_height
	var speaker_height := float(speaker_px) + 8.0 if has_speaker else 0.0
	var speaker_top := body_top - speaker_height - 3.0
	_speaker_mark = Vector2(body_left - 17.0, speaker_top + speaker_height * 0.5)
	_rule_y = speaker_top - 14.0
	var shade_top := maxf(0.0, _rule_y - 37.0) if has_dialogue else bottom - button_height - 18.0
	_place(_backdrop, Rect2(0.0, shade_top, zone_width, view.y - shade_top))
	_place(_speaker, Rect2(body_left, speaker_top, body_width, speaker_height))
	_place(_copy, Rect2(body_left, body_top, body_width, body_height))
	_dialogue.queue_redraw()


func _layout_arrow(drift: float) -> void:
	var view := _root.size
	var center := _halo_box.get_center()
	var half := _halo_box.size * 0.5
	var side := 1.0 if center.x < view.x * 0.55 else -1.0
	var height := -1.0 if _halo_box.position.y > 96.0 else 1.0
	if _step.begins_with("confirm-"):
		side = 1.0
		height = 1.0
	elif _step == "contact-deploy-4a":
		side = -1.0
		height = -1.0
	var corner := Vector2(0.72, 0.72).lerp(Vector2(0.91, 1.0), 1.0 - _shape)
	if _step == "contact-deploy-4a":
		_arrow_tip = Vector2(_halo_box.position.x - 4.0, _halo_box.position.y + minf(56.0, half.y)) + Vector2(0.0, drift)
	elif _step.begins_with("confirm-"):
		_arrow_tip = Vector2(center.x, _halo_box.end.y + 4.0 + drift)
	else:
		_arrow_tip = center + half * corner * Vector2(side, height) + Vector2(3.0 * side, drift)
	var span := 101.0 if _shape > 0.5 else 66.0
	_arrow_start = _arrow_tip + Vector2(span * side, (44.0 if _step.begins_with("confirm-") else 53.0) * height)
	_arrow_start.x = clampf(_arrow_start.x, 18.0, maxf(18.0, view.x - 18.0))
	var pixels := 28 if _large else 24
	_prompt.add_theme_font_size_override("font_size", pixels)
	var label_width := minf(_serif.get_string_size(_prompt.text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, pixels).x + 4.0,
		view.x * 0.36)
	var x := _arrow_start.x + 11.0 if side > 0.0 else _arrow_start.x - 11.0 - label_width
	_place(_prompt, Rect2(clampf(x, 12.0, maxf(12.0, view.x - label_width - 12.0)),
		clampf(_arrow_start.y - 15.0, 6.0, maxf(6.0, view.y - 44.0)), label_width, 38.0))


func _draw_marks() -> void:
	var center := _halo_box.get_center()
	var half := _halo_box.size * 0.5
	var trim := Color(GOLD, _ring_strength)
	_diamond(_marks, center - Vector2(0.0, half.y + 2.0), 5.0, trim, false)
	_diamond(_marks, center + Vector2(0.0, half.y + 2.0), 5.0, trim, false)
	if _shape > 0.55:
		_diamond(_marks, center - Vector2(half.x + 2.0, 0.0), 3.5, trim, false)
		_diamond(_marks, center + Vector2(half.x + 2.0, 0.0), 3.5, trim, false)

	var aim := (_arrow_tip - _arrow_start).normalized()
	var offset := aim.orthogonal()
	var neck := _arrow_tip - aim * 20.0
	var arch := Vector2(0.0, 14.0 if _step.begins_with("confirm-") else -19.0)
	var first := _arrow_start + (_arrow_tip - _arrow_start) * 0.30 + arch
	var second := neck + (_arrow_start - neck) * 0.22 + arch * 0.35
	var shaft := PackedVector2Array()
	for index in range(13):
		shaft.append(_arrow_start.bezier_interpolate(first, second, neck, float(index) / 12.0))
	var edge := Color("573223")
	_marks.draw_polyline(shaft, edge, 13.0, true)
	_marks.draw_polyline(shaft, GOLD, 7.0, true)
	_marks.draw_colored_polygon(PackedVector2Array([_arrow_tip, neck + offset * 15.0,
		neck - aim * 3.0, neck - offset * 15.0]), edge)
	_marks.draw_colored_polygon(PackedVector2Array([_arrow_tip - aim * 5.0, neck + offset * 10.0,
		neck - aim * 1.0, neck - offset * 10.0]), Color("f4c983"))


func _draw_dialogue() -> void:
	if _copy.text.is_empty() and _speaker.text.is_empty():
		return
	var right_dock_step := _step in ["recommend", "depart", "contact-deploy-4a", "contact-deploy-4b"]
	var zone_width := (_dialogue.size.x * 0.58) if right_dock_step else _dialogue.size.x
	var middle := zone_width * 0.5
	var length := minf(220.0, zone_width * 0.32 if right_dock_step else _dialogue.size.x * 0.17)
	var left := Vector2(middle - length, _rule_y)
	var right := Vector2(middle + length, _rule_y)
	var gem := Vector2(middle, _rule_y - 2.0)
	var line := Color(0.72, 0.57, 0.41, 0.64)
	_dialogue.draw_polyline(PackedVector2Array([left + Vector2(0.0, 5.0), left + Vector2(4.0, 0.0),
		gem - Vector2(28.0, -2.0), gem - Vector2(13.0, 6.0)]), line, 1.0, true)
	_dialogue.draw_polyline(PackedVector2Array([right + Vector2(0.0, 5.0), right - Vector2(4.0, 0.0),
		gem + Vector2(28.0, 2.0), gem + Vector2(13.0, -6.0)]), line, 1.0, true)
	_diamond(_dialogue, gem, 10.0, Color("886448"), false)
	_diamond(_dialogue, gem, 6.0, Color("ac5c39"), true)
	_diamond(_dialogue, gem, 2.8, Color("ed9961"), true)
	if not _speaker.text.is_empty():
		_diamond(_dialogue, _speaker_mark, 5.2, Color("a2694f"), false)
		_diamond(_dialogue, _speaker_mark, 2.6, Color("b55d3c"), true)


func _set_hole(surface: ShaderMaterial, center: Vector2, half_size: Vector2) -> void:
	surface.set_shader_parameter("center", center)
	surface.set_shader_parameter("half_extent", half_size)
	surface.set_shader_parameter("ellipse_weight", _shape)


func _label(parent: Control, ink: Color) -> Label:
	var label := Label.new()
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_override("font", _serif)
	label.add_theme_color_override("font_color", ink)
	label.add_theme_color_override("font_shadow_color", Color("070403"))
	label.add_theme_constant_override("shadow_offset_y", 2)
	parent.add_child(label)
	return label


static func _spotlight_material(ring_only: bool) -> ShaderMaterial:
	var shader := ShaderMaterial.new()
	shader.shader = SPOTLIGHT_SHADER
	shader.set_shader_parameter("ring_only", ring_only)
	return shader


static func _dialogue_gradient() -> GradientTexture2D:
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 0.27, 0.52, 1.0])
	gradient.colors = PackedColorArray([Color(0.059, 0.039, 0.029, 0.0), Color(0.059, 0.039, 0.029, 0.39),
		Color(0.047, 0.032, 0.024, 0.86), Color(0.036, 0.026, 0.020, 0.97)])
	var texture := GradientTexture2D.new()
	texture.width = 2
	texture.height = 192
	texture.fill_to = Vector2(0.0, 1.0)
	texture.gradient = gradient
	return texture


static func _button_face(fill: Color, border: Color) -> StyleBoxFlat:
	var face := StyleBoxFlat.new()
	face.bg_color = fill
	face.border_color = border
	face.set_border_width_all(1)
	face.set_corner_radius_all(3)
	face.content_margin_left = 14.0
	face.content_margin_right = 14.0
	return face


static func _add_full(parent: Control, child: Control) -> void:
	child.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(child)
	child.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


static func _place(control: Control, rect: Rect2) -> void:
	control.position = rect.position
	control.size = rect.size


static func _diamond(surface: Control, center: Vector2, radius: float, ink: Color, filled: bool) -> void:
	var points := PackedVector2Array([center - Vector2(0.0, radius), center + Vector2(radius, 0.0),
		center + Vector2(0.0, radius), center - Vector2(radius, 0.0)])
	if filled:
		surface.draw_colored_polygon(points, ink)
	else:
		points.append(points[0])
		surface.draw_polyline(points, ink, 1.0, true)
