extends RefCounted

const INK := preload("res://dialogue_ink.gdshader")
const ROSTER_ROW := preload("res://town_roster_row.gd")
const PAPER_TOP := Color("fffaf1")
const PAPER_BOTTOM := Color("ebddca")
const SHADOW := Color("0b080573")
const LABEL_INK := &"town_label_ink"
const BUTTON_TEXT := &"town_button_text"
const BUTTON_COLORS := [
	&"font_color", &"font_focus_color", &"font_hover_color", &"font_pressed_color",
	&"font_hover_pressed_color", &"font_disabled_color", &"font_outline_color",
]
const BUTTON_STYLES := {
	BaseButton.DRAW_NORMAL: &"normal", BaseButton.DRAW_HOVER: &"hover", BaseButton.DRAW_PRESSED: &"pressed",
	BaseButton.DRAW_HOVER_PRESSED: &"hover_pressed", BaseButton.DRAW_DISABLED: &"disabled",
}


static func apply(root: Control, serif: Font) -> void:
	_apply_tree(root, serif, false)


static func _apply_tree(node: Node, serif: Font, disabled_parent: bool) -> void:
	if node.is_queued_for_deletion():
		return
	if node is Label:
		_apply_label(node, serif, disabled_parent)
	elif node is Button and node.get_script() != ROSTER_ROW:
		_apply_button(node, serif, disabled_parent)
	var disabled_children: bool = disabled_parent or (node is BaseButton and node.disabled)
	for child in node.get_children():
		_apply_tree(child, serif, disabled_children)


static func _apply_label(label: Label, serif: Font, disabled_parent: bool) -> void:
	var color := label.label_settings.font_color if label.label_settings != null else label.get_theme_color(&"font_color")
	var shadow := _ink_shadow(color)
	if label.label_settings != null:
		var typography := label.label_settings
		if typography.shadow_color.a == 0.0:
			typography = typography.duplicate()
			typography.shadow_color = shadow
			typography.shadow_offset = Vector2(0.0, 1.0)
			label.label_settings = typography
	elif label.get_theme_color(&"font_shadow_color").a == 0.0:
		label.add_theme_color_override(&"font_shadow_color", shadow)
		label.add_theme_constant_override(&"shadow_offset_y", 1)
	var owned_ink := label.get_meta(LABEL_INK, null) as ShaderMaterial if label.has_meta(LABEL_INK) else null
	if disabled_parent or label.use_parent_material:
		if owned_ink != null and label.material == owned_ink:
			label.material = null
		return
	if label.material != null and label.material != owned_ink:
		return
	if owned_ink == null:
		owned_ink = _new_ink()
		label.set_meta(LABEL_INK, owned_ink)
	label.material = owned_ink
	var typography := label.label_settings
	var font := typography.font if typography != null and typography.font != null else label.get_theme_font(&"font")
	if font == null:
		font = serif
	var pixels := typography.font_size if typography != null else label.get_theme_font_size(&"font_size")
	var spacing: float = typography.line_spacing if typography != null else label.get_theme_constant(&"line_spacing")
	owned_ink.set_shader_parameter(&"line_height", maxf(1.0, font.get_height(pixels)))
	owned_ink.set_shader_parameter(&"line_spacing", spacing)


static func _apply_button(button: Button, serif: Font, disabled_parent: bool) -> void:
	var surface: Control = button.get_meta(BUTTON_TEXT, null) as Control if button.has_meta(BUTTON_TEXT) else null
	if surface == null and (button.material != null or button.use_parent_material or button.icon != null
			or button.has_theme_icon(&"icon") or button.get_class() != "Button" or button.get_script() != null):
		if button.get_theme_constant(&"outline_size") <= 0:
			button.add_theme_color_override(&"font_outline_color", SHADOW)
			button.add_theme_constant_override(&"outline_size", 1)
		return
	if surface == null:
		surface = Control.new()
		surface.name = "TownButtonText"
		surface.mouse_filter = Control.MOUSE_FILTER_IGNORE
		surface.focus_mode = Control.FOCUS_NONE
		surface.material = _new_ink()
		button.add_child(surface, false, Node.INTERNAL_MODE_BACK)
		surface.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		button.set_meta(BUTTON_TEXT, surface)
		var paragraph := TextParagraph.new()
		surface.draw.connect(_draw_button.bind(button, surface, paragraph, serif))
		button.draw.connect(surface.queue_redraw)
	surface.set_meta(&"disabled_parent", disabled_parent)
	var overrides: Dictionary = surface.get_meta(&"font_overrides", {})
	for item in BUTTON_COLORS:
		var existing := button.get_theme_color(item)
		if existing != Color.TRANSPARENT or not button.has_theme_color_override(item):
			if button.has_theme_color_override(item):
				overrides[item] = existing
			button.add_theme_color_override(item, Color.TRANSPARENT)
	surface.set_meta(&"font_overrides", overrides)
	surface.queue_redraw()


static func _draw_button(button: Button, surface: Control, paragraph: TextParagraph, serif: Font) -> void:
	var caption := button.atr(button.text)
	if caption.is_empty():
		return
	var font := button.get_theme_font(&"font")
	if font == null:
		font = serif
	var pixels := button.get_theme_font_size(&"font_size")
	var spacing := button.get_theme_constant(&"line_spacing")
	var rtl := button.is_layout_rtl()
	var state: StringName = BUTTON_STYLES[button.get_draw_mode()]
	var style_key := state
	if style_key == &"hover_pressed" and not button.has_theme_stylebox(style_key):
		style_key = &"pressed"
	var margins := _button_margins(button, style_key, rtl)
	var alignment := button.alignment
	if rtl and alignment != HORIZONTAL_ALIGNMENT_CENTER:
		alignment = HORIZONTAL_ALIGNMENT_RIGHT if alignment == HORIZONTAL_ALIGNMENT_LEFT else HORIZONTAL_ALIGNMENT_LEFT
	var breaks := TextServer.BREAK_MANDATORY | button.autowrap_trim_flags
	match button.autowrap_mode:
		TextServer.AUTOWRAP_WORD_SMART:
			breaks |= TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE
		TextServer.AUTOWRAP_WORD:
			breaks |= TextServer.BREAK_WORD_BOUND
		TextServer.AUTOWRAP_ARBITRARY:
			breaks |= TextServer.BREAK_GRAPHEME_BOUND
	paragraph.clear()
	paragraph.break_flags = breaks
	paragraph.line_spacing = spacing
	paragraph.direction = (TextServer.DIRECTION_RTL if rtl else TextServer.DIRECTION_LTR) \
		if button.text_direction == Control.TEXT_DIRECTION_INHERITED else button.text_direction as TextServer.Direction
	paragraph.add_string(caption, font, pixels, TranslationServer.get_locale() if button.language.is_empty() else button.language)
	paragraph.text_overrun_behavior = button.text_overrun_behavior
	paragraph.alignment = alignment
	var width := button.size.x - margins.x - margins.z
	paragraph.width = ceilf(maxf(1.0, width))
	var origin := Vector2(margins.x, (button.size.y + margins.y - margins.w - paragraph.get_size().y) * 0.5)
	if alignment == HORIZONTAL_ALIGNMENT_CENTER:
		origin.x += (width - paragraph.width) * 0.5
	var ink := surface.material as ShaderMaterial
	var paint := not button.disabled and not bool(surface.get_meta(&"disabled_parent", false))
	ink.set_shader_parameter(&"ink_top", PAPER_TOP if paint else Color.WHITE)
	ink.set_shader_parameter(&"ink_bottom", PAPER_BOTTOM if paint else Color.WHITE)
	ink.set_shader_parameter(&"line_height", maxf(1.0, font.get_height(pixels)))
	ink.set_shader_parameter(&"line_spacing", spacing)
	var color_key := &"font_color" if state == &"normal" else StringName("font_%s_color" % state)
	if state == &"normal" and button.has_focus(true):
		color_key = &"font_focus_color"
	var overrides: Dictionary = surface.get_meta(&"font_overrides")
	var type: StringName = &"Button" if button.theme_type_variation.is_empty() else button.theme_type_variation
	var color: Color = overrides.get(color_key, surface.get_theme_color(color_key, type))
	var outline_size := button.get_theme_constant(&"outline_size")
	var canvas := surface.get_canvas_item()
	if outline_size > 0:
		var outline: Color = overrides.get(&"font_outline_color", surface.get_theme_color(&"font_outline_color", type))
		paragraph.draw_outline(canvas, origin, outline_size, outline)
	var shadow := _ink_shadow(color)
	paragraph.draw(canvas, origin + Vector2(0.0, 1.0), Color(shadow, shadow.a * color.a))
	paragraph.draw(canvas, origin, color)


static func _ink_shadow(color: Color) -> Color:
	return Color("fff1cf26") if color.get_luminance() < 0.19 else SHADOW


static func _button_margins(button: Button, style_key: StringName, rtl: bool) -> Vector4:
	var margins := Vector4.ZERO
	var styles := BUTTON_STYLES.values() if button.get_theme_constant(&"align_to_largest_stylebox") != 0 else [style_key]
	for key in styles:
		if key == &"hover_pressed" and not button.has_theme_stylebox(key):
			continue
		var mirrored := StringName("%s_mirrored" % key)
		var style := button.get_theme_stylebox(mirrored if rtl and button.has_theme_stylebox(mirrored) else key)
		margins = margins.max(Vector4(style.get_margin(SIDE_LEFT), style.get_margin(SIDE_TOP),
			style.get_margin(SIDE_RIGHT), style.get_margin(SIDE_BOTTOM)))
	return margins


static func _new_ink() -> ShaderMaterial:
	var ink := ShaderMaterial.new()
	ink.shader = INK
	ink.set_shader_parameter(&"ink_top", PAPER_TOP)
	ink.set_shader_parameter(&"ink_bottom", PAPER_BOTTOM)
	return ink
