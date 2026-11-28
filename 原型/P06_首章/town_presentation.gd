extends Control

signal action_requested(key: String)

const SHADE := preload("res://town_hud_shade.gdshader")
const INK := preload("res://dialogue_ink.gdshader")
const IVORY := Color("f2e5cd")
const WARM := Color("e5c89c")
const MUTED := Color("d3ba96")
const BRONZE := Color("ad8e69")
const COAL := Color("150d09cc")

var world: Control
var drawer: Control
var buttons: Dictionary = {}
var drawer_open := false

var _serif: Font
var _header: Control
var _header_shade: ColorRect
var _date: Label
var _location: Label
var _goal: Label
var _resources: Label
var _materials: Label
var _header_rule: Control
var _drawer_layer: Control
var _drawer_shade: ColorRect
var _drawer_rule: Control
var _drawer_tween: Tween
var _drawer_amount := 0.0
var _guide_layer: Control
var _guide_shade: ColorRect
var _guide_rule: Control
var _speaker: Label
var _guide: Label
var _guide_tween: Tween
var _guide_amount := 0.0
var _hints: Control
var _drawer_rect := Rect2()
var _guide_top := 0.0
var _heading_y := 0.0
var _heading_length := 0.0
var _unit := 1.0
var _large := false
var _reduced := false
var _input_available := true


func compose(serif: Font) -> void:
	_serif = serif if serif != null else get_theme_default_font()
	mouse_filter = MOUSE_FILTER_IGNORE
	clip_contents = true

	world = _region(self)

	_guide_layer = _region(self)
	_guide_shade = _wash(_guide_layer, 1)
	_guide_rule = _region(_guide_layer)
	_guide_rule.draw.connect(_draw_guide_rule)
	_speaker = _label(_guide_layer, "", Color("e4ae7d"))
	_guide = _label(_guide_layer, "", IVORY, true)

	_drawer_layer = _region(self)
	_drawer_shade = _wash(_drawer_layer, 2)
	_drawer_rule = _region(_drawer_layer)
	_drawer_rule.draw.connect(_draw_drawer_rule)
	drawer = _region(_drawer_layer)
	drawer.clip_contents = true

	_header = _region(self, true)
	_header_shade = _wash(_header, 0)
	_header_rule = _region(_header, true)
	_header_rule.draw.connect(_draw_header)
	_date = _label(_header, "", WARM)
	_location = _label(_header, "暮汀", Color.WHITE)
	var ink := ShaderMaterial.new()
	ink.shader = INK
	ink.set_shader_parameter("ink_top", Color("f3ead8"))
	ink.set_shader_parameter("ink_bottom", Color("b9a383"))
	_location.material = ink
	_goal = _label(_header, "", WARM, true)
	_resources = _label(_header, "", IVORY, true)
	_resources.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_materials = _label(_header, "", MUTED, true)
	_materials.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_add_action("opening-replay", "回看")
	_add_action("settings", "设置")
	_add_action("return-menu", "菜单")
	var order: Array = buttons.values()
	for index in order.size():
		var button: Button = order[index]
		button.focus_neighbor_left = button.get_path_to(order[posmod(index - 1, order.size())])
		button.focus_neighbor_right = button.get_path_to(order[(index + 1) % order.size()])

	_hints = _region(self, true)
	_hints.draw.connect(_draw_input_hints)
	resized.connect(_layout)
	_set_drawer_input(false)
	_layout()
	_apply_drawer(0.0)


func present(day: int, goal: String, resources: String, materials: String, speaker: String,
		guide: String, large: bool, reduced: bool, input_available: bool) -> void:
	_date.text = "暮汀 · 第 %d 日" % day
	_goal.text = goal.trim_prefix("当前") if goal.begins_with("当前目标") else goal
	if not _goal.text.is_empty() and not _goal.text.begins_with("目标"):
		_goal.text = "目标：" + _goal.text
	_resources.text = resources
	_materials.text = materials
	_speaker.text = speaker
	_guide.text = guide
	_large = large
	_input_available = input_available
	if _reduced != reduced:
		_reduced = reduced
		_apply_drawer(_drawer_amount)
		_apply_guide(_guide_amount)
	for button: Button in buttons.values():
		button.visible = input_available
		button.disabled = not input_available
	_layout()


func set_drawer(open: bool, immediate := false) -> void:
	if drawer_open == open and not immediate:
		return
	drawer_open = open
	if is_instance_valid(_drawer_tween):
		_drawer_tween.kill()
	if is_instance_valid(_guide_tween):
		_guide_tween.kill()
	_set_drawer_input(open)
	if open:
		_drawer_layer.show()
		drawer.show()
	_hints.queue_redraw()

	var target := 1.0 if open else 0.0
	if immediate:
		_apply_drawer(target)
		_apply_guide(target)
		return
	var duration := 0.10 if _reduced else (0.22 if open else 0.16)
	_drawer_tween = create_tween()
	_drawer_tween.tween_method(_apply_drawer, _drawer_amount, target, duration).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_guide_tween = create_tween()
	_guide_tween.tween_method(_apply_guide, _guide_amount, target, 0.12).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func reset() -> void:
	set_drawer(false, true)


func _set_drawer_input(active: bool) -> void:
	drawer.mouse_filter = MOUSE_FILTER_STOP if active else MOUSE_FILTER_IGNORE
	drawer.mouse_behavior_recursive = MOUSE_BEHAVIOR_INHERITED if active else MOUSE_BEHAVIOR_DISABLED
	drawer.focus_behavior_recursive = FOCUS_BEHAVIOR_INHERITED if active else FOCUS_BEHAVIOR_DISABLED


func _apply_drawer(amount: float) -> void:
	_drawer_amount = amount
	var world_shift := 0.0 if _reduced else size.x * 0.035 * amount
	world.position = Vector2(-world_shift, 0.0)
	var enter_distance := 0.0 if _reduced else 48.0 * _unit
	_drawer_layer.position.x = enter_distance * (1.0 - amount)
	_drawer_layer.modulate.a = amount
	var drawer_visible := drawer_open or amount > 0.0
	_drawer_layer.visible = drawer_visible
	drawer.visible = drawer_visible


func _apply_guide(amount: float) -> void:
	_guide_amount = amount
	_guide_layer.position.y = 0.0 if _reduced else 12.0 * _unit * amount
	_guide_layer.modulate.a = 1.0 - amount
	_guide_layer.visible = amount < 1.0 and not _guide.text.is_empty()


func _layout() -> void:
	if world == null or size.x < 2.0 or size.y < 2.0:
		return
	_unit = clampf(minf(size.x / 1280.0, size.y / 720.0), 0.35, 1.5)
	world.size = Vector2(size.x * 1.04, size.y)
	_drawer_layer.size = size
	_layout_header()
	_layout_guide()
	_layout_drawer()
	_apply_drawer(_drawer_amount)
	_apply_guide(_guide_amount)
	_hints.queue_redraw()


func _layout_header() -> void:
	var left := size.x * 0.047
	var left_width := size.x * 0.29
	_place(_header_shade, Rect2(0.0, 0.0, size.x, 194.0 * _unit))
	_size_text(_date, 19, 3)
	var title_px := _size_text(_location, 58, 6)
	var title_ink := _location.material as ShaderMaterial
	title_ink.set_shader_parameter("line_height", _serif.get_height(title_px))
	_size_text(_goal, 20, 4)
	_place(_date, Rect2(left + 20.0 * _unit, 30.0 * _unit, left_width, 29.0 * _unit))
	_place(_location, Rect2(left - _unit, 59.0 * _unit, left_width, 68.0 * _unit))
	_heading_y = 133.0 * _unit
	_heading_length = minf(255.0 * _unit, left_width * 0.95)
	_place(_goal, Rect2(left, 145.0 * _unit, left_width, 70.0 * _unit))

	var center_width := minf(540.0 * _unit, size.x * 0.42)
	var center := (size.x - center_width) * 0.5
	_size_text(_resources, 20, 3)
	_size_text(_materials, 17, 3)
	_place(_resources, Rect2(center, 18.0 * _unit, center_width, 34.0 * _unit))
	_place(_materials, Rect2(center, 57.0 * _unit, center_width, 48.0 * _unit))

	var cursor := size.x - 26.0 * _unit
	for key in ["return-menu", "settings", "opening-replay"]:
		var button: Button = buttons[key]
		var px := maxi(12, roundi((23.0 if _large else 20.0) * _unit))
		button.add_theme_font_size_override("font_size", px)
		var width := (87.0 if key == "settings" else 65.0) * _unit
		cursor -= width
		_place(button, Rect2(cursor, 17.0 * _unit, width, 43.0 * _unit))
		cursor -= 8.0 * _unit
	_header_rule.queue_redraw()


func _layout_guide() -> void:
	var guide_left := size.x * (0.14 if _large else 0.207)
	var guide_width := size.x - guide_left - 100.0 * _unit
	var guide_px := _size_text(_guide, 24, 5)
	_size_text(_speaker, 27, 4)
	var text_height := _serif.get_multiline_string_size(_guide.text, HORIZONTAL_ALIGNMENT_LEFT,
		guide_width, guide_px, -1, TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND |
		TextServer.BREAK_ADAPTIVE).y
	text_height = maxf((43.0 if _large else 34.0) * _unit, text_height)
	_guide_top = size.y - 166.0 * _unit - maxf(0.0, text_height - 34.0 * _unit)
	_place(_guide_rule, Rect2(0.0, _guide_top, size.x, 35.0 * _unit))
	_place(_guide_shade, Rect2(0.0, _guide_top - 66.0 * _unit, size.x, size.y - _guide_top + 68.0 * _unit))
	_place(_speaker, Rect2(guide_left, _guide_top + 17.0 * _unit, guide_width, 32.0 * _unit))
	_place(_guide, Rect2(guide_left, _guide_top + 55.0 * _unit, guide_width, text_height + 8.0 * _unit))
	_guide_rule.queue_redraw()


func _layout_drawer() -> void:
	var panel_minimum := 0.0
	if drawer.get_child_count() > 0 and drawer.get_child(0) is Control:
		panel_minimum = drawer.get_child(0).get_combined_minimum_size().x
	var padding := 19.0 * _unit
	var width := maxf((410.0 if _large else 368.0) * _unit, size.x * 0.28 - padding * 2.0)
	width = minf(maxf(width, panel_minimum), size.x - padding * 2.0)
	var left := size.x - width - padding
	var top := (136.0 if _large else 133.0) * _unit
	_drawer_rect = Rect2(left, top, width, maxf(0.0, size.y - top - 36.0 * _unit))
	_place(drawer, _drawer_rect)
	var fade_start := maxf(0.0, left - 36.0 * _unit)
	_place(_drawer_shade, Rect2(fade_start, 0.0, size.x - fade_start, size.y))
	_place(_drawer_rule, Rect2(left, top - 30.0 * _unit, width, 33.0 * _unit))
	var material := _drawer_shade.material as ShaderMaterial
	material.set_shader_parameter("drawer_size", _drawer_shade.size / _unit)
	material.set_shader_parameter("feather_width", (left - fade_start) / _unit)
	var crest := _drawer_rule.position + _drawer_crest_center()
	material.set_shader_parameter("crest_center", (crest - _drawer_shade.position) / _unit)
	_drawer_rule.queue_redraw()


func _draw_header() -> void:
	var left := size.x * 0.047
	_diamond(_header_rule, Vector2(left + 6.0 * _unit, 45.0 * _unit), 5.3 * _unit, BRONZE, WARM)
	var from := Vector2(left, _heading_y)
	var center := from + Vector2(_heading_length * 0.45, 0.0)
	_taper(_header_rule, center - Vector2(8.0 * _unit, 0.0), from, Color("85674f"))
	_taper(_header_rule, center + Vector2(8.0 * _unit, 0.0),
		from + Vector2(_heading_length, 0.0), Color("85674f"))
	_diamond(_header_rule, center - Vector2(6.0 * _unit, 0.0), 3.0 * _unit, COAL, BRONZE)
	_diamond(_header_rule, center + Vector2(6.0 * _unit, 0.0), 3.0 * _unit, COAL, BRONZE)
	if not _resources.text.is_empty() and not _materials.text.is_empty():
		var resources_center := Vector2(size.x * 0.50, 53.0 * _unit)
		_diamond(_header_rule, resources_center, 3.1 * _unit, COAL, BRONZE)
		for direction in [-1.0, 1.0]:
			_taper(_header_rule, resources_center + Vector2(direction * 5.0 * _unit, 0.0),
				resources_center + Vector2(direction * 160.0 * _unit, 0.0), BRONZE)


func _draw_guide_rule() -> void:
	if _guide.text.is_empty():
		return
	_crest(_guide_rule, Vector2(size.x * 0.5, 11.0 * _unit), minf(199.0 * _unit, size.x * 0.24))
	var left := size.x * (0.14 if _large else 0.207)
	if not _speaker.text.is_empty():
		_diamond(_guide_rule, Vector2(left - 17.0 * _unit, 33.0 * _unit), 5.4 * _unit,
			Color("a74430"), Color("d68c66"))


func _draw_drawer_rule() -> void:
	_crest(_drawer_rule, _drawer_crest_center(), _drawer_rect.size.x * 0.48)


func _drawer_crest_center() -> Vector2:
	return Vector2(_drawer_rect.size.x * 0.5, 10.0 * _unit)


func _crest(surface: Control, center: Vector2, reach: float) -> void:
	var soft := Color("877664")
	for direction in [-1.0, 1.0]:
		var flank := center + Vector2(direction * 32.0, 12.0) * _unit
		var tip := center + Vector2(direction * reach, 12.0 * _unit)
		_taper(surface, flank, tip, soft)
		_taper(surface, flank + Vector2(0.0, 3.0 * _unit), tip + Vector2(0.0, 3.0 * _unit),
			soft.darkened(0.35))
		surface.draw_polyline(PackedVector2Array([center + Vector2(0, -17) * _unit,
			center + Vector2(direction * 8.0, -6.0) * _unit,
			center + Vector2(direction * 14.0, 0.0) * _unit,
			center + Vector2(direction * 8.0, 8.0) * _unit,
			center + Vector2(0, 20) * _unit]), soft, maxf(0.8, _unit), true)
		surface.draw_polyline(PackedVector2Array([center + Vector2(0, 17) * _unit,
			center + Vector2(direction * 14.0, 6.0) * _unit,
			center + Vector2(direction * 27.0, 3.0) * _unit,
			center + Vector2(direction * 42.0, 7.0) * _unit,
			center + Vector2(direction * 68.0, 11.0) * _unit]),
			soft.darkened(0.15), maxf(0.8, _unit), true)
	_diamond(surface, center, 10.0 * _unit, Color("a53b25"), Color("ba7b55"))
	_diamond(surface, center, 4.7 * _unit, Color("df8150"), Color("e29b63"))


func _draw_input_hints() -> void:
	if not _input_available:
		return
	var px := maxi(12, roundi((17.0 if _large else 15.0) * _unit))
	var inset := 26.0 * _unit
	var y := size.y - (17.0 if _large else 16.0) * _unit
	var cursor := _hint("Esc", "返回" if drawer_open else "设置", size.x - inset, y, px)
	if drawer_open:
		_hint("Enter", "选择", cursor - 14.0 * _unit, y, px)
	else:
		var prompt := "点击高亮建筑交互"
		var x := cursor - 18.0 * _unit - _text_width(prompt, px)
		_hints.draw_string_outline(_serif, Vector2(x, y), prompt, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 2, COAL)
		_hints.draw_string(_serif, Vector2(x, y), prompt, HORIZONTAL_ALIGNMENT_LEFT, -1, px, MUTED)


func _hint(key: String, label: String, right: float, baseline: float, px: int) -> float:
	var label_x := right - _text_width(label, px)
	_hints.draw_string_outline(_serif, Vector2(label_x, baseline), label, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 2, COAL)
	_hints.draw_string(_serif, Vector2(label_x, baseline), label, HORIZONTAL_ALIGNMENT_LEFT, -1, px, IVORY)
	var key_px := maxi(9, roundi(px * 0.86))
	var key_width := _text_width(key, key_px) + 8.0 * _unit
	var start := label_x - key_width - 5.0 * _unit
	var box := Rect2(start, baseline - 14.0 * _unit, key_width, 17.0 * _unit)
	_hints.draw_style_box(_style(Color("d0bda0"), Color("a88d68")), box)
	_hints.draw_string(_serif, Vector2(start + 4.0 * _unit, baseline - 0.6 * _unit), key,
		HORIZONTAL_ALIGNMENT_LEFT, -1, key_px, Color("29211b"))
	return start


func _diamond(surface: Control, center: Vector2, radius: float, fill: Color, outline: Color) -> void:
	var points := PackedVector2Array([center + Vector2(0.0, -radius), center + Vector2(radius, 0.0),
		center + Vector2(0.0, radius), center + Vector2(-radius, 0.0)])
	surface.draw_colored_polygon(points, fill)
	points.append(points[0])
	surface.draw_polyline(points, outline, maxf(0.7, _unit), true)


func _taper(surface: Control, start: Vector2, end: Vector2, ink: Color) -> void:
	for index in 14:
		var progress := index / 14.0
		surface.draw_line(start.lerp(end, progress), start.lerp(end, (index + 1.0) / 14.0),
			Color(ink, (1.0 - progress) * 0.84), maxf(0.7, _unit), true)


func _add_action(key: String, title: String) -> void:
	var button := Button.new()
	button.text = title
	button.add_theme_font_override("font", _serif)
	button.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
	button.add_theme_stylebox_override("hover", _style(Color("30241bcc"), Color("867157")))
	button.add_theme_stylebox_override("pressed", _style(Color("51382bdc"), Color("a48863")))
	button.add_theme_stylebox_override("focus", _style(Color.TRANSPARENT, Color("edc78a"), 2))
	button.add_theme_color_override("font_color", WARM)
	button.add_theme_color_override("font_outline_color", COAL)
	button.add_theme_constant_override("outline_size", 2)
	for state in ["font_hover_color", "font_focus_color", "font_pressed_color"]:
		button.add_theme_color_override(state, IVORY)
	button.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	button.pressed.connect(func(): action_requested.emit(key))
	_header.add_child(button)
	buttons[key] = button


func _label(parent: Control, value: String, ink: Color, wrap := false) -> Label:
	var label := Label.new()
	label.text = value
	label.mouse_filter = MOUSE_FILTER_IGNORE
	label.add_theme_font_override("font", _serif)
	label.add_theme_color_override("font_color", ink)
	label.add_theme_color_override("font_shadow_color", COAL)
	label.add_theme_constant_override("shadow_offset_y", 2)
	if wrap:
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	else:
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	parent.add_child(label)
	return label


func _size_text(label: Label, normal_px: int, increase: int) -> int:
	var px := maxi(12, roundi((normal_px + (increase if _large else 0)) * _unit))
	label.add_theme_font_size_override("font_size", px)
	return px


func _text_width(value: String, px: int) -> float:
	return _serif.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x


func _wash(parent: Control, role: int) -> ColorRect:
	var item := ColorRect.new()
	item.mouse_filter = MOUSE_FILTER_IGNORE
	var ink := ShaderMaterial.new()
	ink.shader = SHADE
	ink.set_shader_parameter("wash", role)
	item.material = ink
	parent.add_child(item)
	return item


func _region(parent: Control, fill := false) -> Control:
	var region := Control.new()
	region.mouse_filter = MOUSE_FILTER_IGNORE
	parent.add_child(region)
	if fill:
		region.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	return region


func _place(item: Control, box: Rect2) -> void:
	item.position = box.position
	item.size = box.size


func _style(fill: Color, edge: Color, border := 1) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = edge
	box.set_border_width_all(border)
	box.set_corner_radius_all(3)
	box.set_expand_margin_all(1.0)
	return box
