extends Control

const Atmosphere := preload("res://menu_atmosphere.gdshader")
const Paper := preload("res://menu_paper.gdshader")
const TitleInk := preload("res://menu_title_ink.gdshader")
const BackgroundPath := "res://assets/menu/frontier_keep_watch_detail.webp"
const Ivory := Color("e8dfce")
const PaperText := Color("ddd2bf")
const QuietText := Color("a59988")

var actions := VBoxContainer.new()
var notice := Label.new()
var _scroll := ScrollContainer.new()
var _title := Label.new()
var _seal := ColorRect.new()
var _seal_text := Label.new()
var _rule := Control.new()
var _footer := HBoxContainer.new()
var _build_label := Label.new()
var _back_hint: HBoxContainer
var _atmosphere: ShaderMaterial
var _seal_material: ShaderMaterial
var _serif: FontVariation
var _motion_time := 0.0
var _secondary := false
var _large := false
var _reduced := false
var _settings_covered := false
var _settings_cover_tween: Tween
var _unit := 1.0
var _row_height := 68.0


func compose(serif: Font, build_id: String) -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	_serif = FontVariation.new()
	_serif.base_font = serif
	_serif.variation_embolden = 0.36

	var background := ColorRect.new()
	background.color = Color("0b0b0c")
	background.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(background)
	background.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	if ResourceLoader.exists(BackgroundPath):
		_atmosphere = ShaderMaterial.new()
		_atmosphere.shader = Atmosphere
		_atmosphere.set_shader_parameter("background_texture", load(BackgroundPath))
		background.material = _atmosphere

	_title.text = "火种计划"
	_title.add_theme_font_override("font", _serif)
	_title.add_theme_color_override("font_color", Ivory)
	_title.add_theme_color_override("font_shadow_color", Color("0c0a07a0"))
	_title.add_theme_constant_override("shadow_offset_y", 2)
	var title_material := ShaderMaterial.new()
	title_material.shader = TitleInk
	_title.material = title_material
	_title.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_title)

	_seal_material = ShaderMaterial.new()
	_seal_material.shader = Paper
	_seal_material.set_shader_parameter("state", 4)
	_seal.material = _seal_material
	_seal.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_seal)
	_seal_text.text = "边境\n回响"
	_seal_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_seal_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_seal_text.add_theme_font_override("font", _serif)
	_seal_text.add_theme_color_override("font_color", Color("eee7d6"))
	_seal_text.mouse_filter = MOUSE_FILTER_IGNORE
	_seal.add_child(_seal_text)
	_seal_text.set_anchors_and_offsets_preset(PRESET_FULL_RECT)

	_rule.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_rule)
	_rule.draw.connect(_draw_rule)

	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.follow_focus = true
	add_child(_scroll)
	var inset := MarginContainer.new()
	inset.size_flags_horizontal = SIZE_EXPAND_FILL
	inset.add_theme_constant_override("margin_right", 9)
	_scroll.add_child(inset)
	actions.size_flags_horizontal = SIZE_EXPAND_FILL
	inset.add_child(actions)

	notice.hide()
	add_child(notice)

	_footer.mouse_filter = MOUSE_FILTER_IGNORE
	_footer.add_theme_constant_override("separation", 19)
	add_child(_footer)
	_build_label.text = "P06 · %s" % (build_id if not build_id.is_empty() else "开发版")
	_build_label.size_flags_horizontal = SIZE_EXPAND_FILL
	_build_label.add_theme_color_override("font_color", QuietText)
	_build_label.mouse_filter = MOUSE_FILTER_IGNORE
	_footer.add_child(_build_label)
	_footer.add_child(_key_hint("↑↓", "选择"))
	_footer.add_child(_key_hint("Enter", "确认"))
	_back_hint = _key_hint("Esc", "返回")
	_footer.add_child(_back_hint)

	resized.connect(_layout)
	_layout()


func show_page(secondary: bool, large: bool, reduced: bool) -> void:
	_secondary = secondary
	_large = large
	if reduced != _reduced:
		_reduced = reduced
		if reduced and _atmosphere != null:
			_motion_time = 0.0
			_atmosphere.set_shader_parameter("motion_time", 0.0)
	set_process(not _reduced and _atmosphere != null)
	_back_hint.visible = secondary
	_scroll.scroll_vertical = 0
	_layout()


func _process(delta: float) -> void:
	var window := get_window()
	if window.visible and window.mode != Window.MODE_MINIMIZED:
		_motion_time += delta
		_atmosphere.set_shader_parameter("motion_time", _motion_time)


func set_settings_cover(covered: bool, reduced: bool) -> void:
	if _settings_covered == covered and not reduced:
		return
	_settings_covered = covered
	if _settings_cover_tween != null:
		_settings_cover_tween.kill()
		_settings_cover_tween = null
	var opacity := 0.0 if covered else 1.0
	if not reduced:
		_settings_cover_tween = create_tween().set_parallel().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	for item: Control in [_title, _seal, _rule, _scroll, _footer]:
		if reduced:
			item.modulate.a = opacity
		else:
			_settings_cover_tween.tween_property(item, "modulate:a", opacity, 0.18 if covered else 0.15)


func _layout() -> void:
	if size.x <= 0 or size.y <= 0:
		return
	_unit = minf(size.x / 1440.0, size.y / 840.0)
	var column_x := size.x * 0.063
	var column_width := minf(size.x * (0.34 if _secondary else 0.30), 465.0 * _unit)
	var title_px := roundi(minf(104.0 * _unit, column_width * 0.235) * (0.77 if _secondary else 1.0))
	var seal_side := (55.0 if _secondary else 60.0) * _unit
	var header_y := size.y * (0.084 if _secondary else 0.109)
	var title_height := 121.0 * _unit if not _secondary else 92.0 * _unit
	_title.add_theme_font_size_override("font_size", title_px)
	_title.position = Vector2(column_x - 1.0 * _unit, header_y)
	_title.size = Vector2(column_width, title_height)
	var title_width := _serif.get_string_size(_title.text, HORIZONTAL_ALIGNMENT_LEFT, -1, title_px).x
	_seal.position = Vector2(column_x + title_width + 13.0 * _unit, header_y + title_height - seal_side - 2.0 * _unit)
	_seal.size = Vector2.ONE * seal_side
	_seal_material.set_shader_parameter("face_size", _seal.size)
	_seal_text.add_theme_font_size_override("font_size", roundi(seal_side * 0.37))
	_seal_text.add_theme_constant_override("line_spacing", -roundi(seal_side * 0.06))

	_rule.position = Vector2(column_x, size.y * (0.218 if _secondary else 0.267))
	_rule.size = Vector2(column_width, 14.0 * _unit)
	_rule.queue_redraw()

	var menu_y := size.y * (0.261 if _secondary else 0.324)
	_scroll.position = Vector2(column_x, menu_y)
	_scroll.size = Vector2(column_width + 9.0, size.y * 0.902 - menu_y)
	var gap := roundi((11.0 if _secondary else 16.0) * _unit)
	actions.add_theme_constant_override("separation", gap)
	_row_height = (58.0 if _large else 52.0) * _unit if _secondary else minf(69.0 * _unit, floorf((_scroll.size.y - gap * 4 - 3.0) / 5.0))
	for child in actions.get_children():
		if child is Button:
			_size_button(child)

	_footer.position = Vector2(column_x, size.y - 55.0 * _unit)
	_footer.size = Vector2(size.x - column_x - 36.0 * _unit, 27.0 * _unit)
	_build_label.add_theme_font_size_override("font_size", maxi(12, roundi(15.0 * _unit)))
	for item in _footer.get_children():
		if item is HBoxContainer:
			for child: Label in item.get_children():
				child.add_theme_font_size_override("font_size", maxi(12, roundi(17.0 * _unit)))
	if _atmosphere != null:
		_atmosphere.set_shader_parameter("viewport_size", size)


func _key_hint(key: String, verb: String) -> HBoxContainer:
	var hint := HBoxContainer.new()
	hint.mouse_filter = MOUSE_FILTER_IGNORE
	hint.add_theme_constant_override("separation", 7)
	var cap := Label.new()
	cap.text = key
	cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cap.add_theme_color_override("font_color", Ivory)
	var outline := StyleBoxFlat.new()
	outline.bg_color = Color("1a1916bf")
	outline.border_color = Color("aea18dbb")
	outline.set_border_width_all(1)
	outline.set_corner_radius_all(3)
	outline.content_margin_left = 6
	outline.content_margin_right = 6
	cap.add_theme_stylebox_override("normal", outline)
	cap.mouse_filter = MOUSE_FILTER_IGNORE
	hint.add_child(cap)
	var caption := Label.new()
	caption.text = verb
	caption.add_theme_color_override("font_color", Ivory)
	caption.mouse_filter = MOUSE_FILTER_IGNORE
	hint.add_child(caption)
	return hint


func _draw_rule() -> void:
	var center := _rule.size * 0.5
	var edge := Color("907b65a0")
	_rule.draw_line(Vector2(0, center.y), Vector2(center.x - 16.0 * _unit, center.y), edge, 1.0)
	_rule.draw_line(Vector2(center.x + 16.0 * _unit, center.y), Vector2(_rule.size.x, center.y), edge, 1.0)
	var flame := PackedVector2Array()
	for point in [Vector2(0, -6), Vector2(4, 0), Vector2(3, 4), Vector2(0, 5), Vector2(-4, 3), Vector2(-3, -1)]:
		flame.append(center + point * _unit)
	_rule.draw_colored_polygon(flame, Color("b84a32"))
	_rule.draw_circle(center + Vector2(0, 2) * _unit, 1.35 * _unit, Color("e19658"))


func style_button(entry: Button) -> void:
	var empty := StyleBoxEmpty.new()
	for state in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
		entry.add_theme_stylebox_override(state, empty)
	for color in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color",
			"font_focus_color", "font_disabled_color"]:
		entry.add_theme_color_override(color, Color.TRANSPARENT)
	entry.focus_mode = FOCUS_NONE if entry.disabled else FOCUS_ALL

	var face := ColorRect.new()
	face.name = "PaperFace"
	face.mouse_filter = MOUSE_FILTER_IGNORE
	var paper := ShaderMaterial.new()
	paper.shader = Paper
	face.material = paper
	entry.add_child(face)
	face.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	face.resized.connect(func() -> void:
		face.pivot_offset = face.size * 0.5
		paper.set_shader_parameter("face_size", face.size))

	var caption := Label.new()
	caption.name = "MenuCaption"
	caption.text = entry.text
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	caption.autowrap_mode = TextServer.AUTOWRAP_OFF
	caption.clip_text = true
	caption.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	caption.mouse_filter = MOUSE_FILTER_IGNORE
	caption.add_theme_font_override("font", _serif if not _secondary else get_theme_default_font())
	face.add_child(caption)
	caption.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	caption.offset_left = 20.0
	caption.offset_right = -20.0
	_size_button(entry)

	var refresh := func() -> void: _update_face(entry, face, caption, paper)
	entry.draw.connect(refresh)
	entry.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseMotion and not entry.disabled and not event.relative.is_zero_approx():
			entry.grab_focus())
	refresh.call()


func _size_button(entry: Button) -> void:
	entry.custom_minimum_size.y = _row_height
	var caption := entry.get_node_or_null("PaperFace/MenuCaption") as Label
	if caption != null:
		var pixels := (27 if _large else 22) if _secondary else (38 if _large else 32)
		caption.add_theme_font_size_override("font_size", maxi(14, roundi(pixels * _unit)))


func _update_face(entry: Button, face: ColorRect, caption: Label, paper: ShaderMaterial) -> void:
	var draw_mode := entry.get_draw_mode()
	var pressed := draw_mode == BaseButton.DRAW_PRESSED or draw_mode == BaseButton.DRAW_HOVER_PRESSED
	var state := 3 if entry.disabled else (2 if pressed else (1 if entry.has_focus() else 0))
	if face.has_meta(&"menu_state") and face.get_meta(&"menu_state") == state:
		return
	face.set_meta(&"menu_state", state)
	paper.set_shader_parameter("state", state)
	var ink := Color("776d60") if state == 3 else (Color("211a13") if state in [1, 2] else PaperText)
	caption.add_theme_color_override("font_color", ink)
	var offset := 6.0 * _unit if state in [1, 2] and not _reduced else 0.0
	var face_scale := Vector2.ONE * 0.98 if pressed and not _reduced else Vector2.ONE
	if face.has_meta(&"menu_tween"):
		var previous: Tween = face.get_meta(&"menu_tween")
		previous.kill()
	if _reduced or not entry.is_inside_tree():
		face.position.x = offset
		face.scale = face_scale
		return
	var tween := face.create_tween().set_parallel().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(face, "position:x", offset, 0.12)
	tween.tween_property(face, "scale", face_scale, 0.09)
	face.set_meta(&"menu_tween", tween)
