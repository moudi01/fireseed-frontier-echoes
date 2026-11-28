extends RefCounted

const INK := preload("res://dialogue_ink.gdshader")
const MIN_DISPLAY_PX := 20
const PAPER_TOP := Color("fffaf1")
const PAPER_BOTTOM := Color("ebddca")
const SHADOW := Color("0b080573")
const LABEL_INK := &"town_label_ink"
const LABEL_SHADOW := &"town_label_shadow"


static func apply(root: Control, serif: Font) -> void:
	_apply_tree(root, serif, false)


static func _apply_tree(node: Node, serif: Font, disabled_parent: bool) -> void:
	if node.is_queued_for_deletion():
		return
	if node is Label:
		_apply_label(node, serif, disabled_parent)
	var disabled_children: bool = disabled_parent or (node is BaseButton and node.disabled)
	for child in node.get_children():
		_apply_tree(child, serif, disabled_children)


static func _apply_label(label: Label, serif: Font, disabled_parent: bool) -> void:
	var typography := label.label_settings
	var pixels := typography.font_size if typography != null else label.get_theme_font_size(&"font_size")
	var ink := label.get_meta(LABEL_INK) as ShaderMaterial if label.has_meta(LABEL_INK) else null
	if disabled_parent or pixels < MIN_DISPLAY_PX:
		_remove_ink(label, ink)
		_restore_shadow(label)
		return
	_add_shadow(label)
	if label.use_parent_material:
		_remove_ink(label, ink)
		return
	if label.material != null and label.material != ink:
		return
	if ink == null:
		ink = ShaderMaterial.new()
		ink.shader = INK
		ink.set_shader_parameter(&"ink_top", PAPER_TOP)
		ink.set_shader_parameter(&"ink_bottom", PAPER_BOTTOM)
		label.set_meta(LABEL_INK, ink)
	var font := typography.font if typography != null and typography.font != null else label.get_theme_font(&"font")
	if font == null:
		font = serif
	var spacing: float = typography.line_spacing if typography != null else label.get_theme_constant(&"line_spacing")
	ink.set_shader_parameter(&"line_height", maxf(1.0, font.get_height(pixels)))
	ink.set_shader_parameter(&"line_spacing", spacing)
	label.material = ink


static func _remove_ink(label: Label, ink: ShaderMaterial) -> void:
	if ink != null and label.material == ink:
		label.material = null


static func _add_shadow(label: Label) -> void:
	var typography := label.label_settings
	if typography != null:
		if typography.shadow_color.a == 0.0:
			var styled := typography.duplicate() as LabelSettings
			var shade := _shadow(typography.font_color)
			styled.shadow_color = shade
			styled.shadow_offset = Vector2(0.0, 1.0)
			label.label_settings = styled
			label.set_meta(LABEL_SHADOW, {"settings": styled, "color": typography.shadow_color,
				"offset": typography.shadow_offset, "applied_color": shade})
	elif label.get_theme_color(&"font_shadow_color").a == 0.0:
		var shade := _shadow(label.get_theme_color(&"font_color"))
		label.set_meta(LABEL_SHADOW, {
			"color": label.get_theme_color(&"font_shadow_color") if label.has_theme_color_override(&"font_shadow_color") else null,
			"offset": label.get_theme_constant(&"shadow_offset_y") if label.has_theme_constant_override(&"shadow_offset_y") else null,
			"applied_color": shade,
		})
		label.add_theme_color_override(&"font_shadow_color", shade)
		label.add_theme_constant_override(&"shadow_offset_y", 1)


static func _restore_shadow(label: Label) -> void:
	if not label.has_meta(LABEL_SHADOW):
		return
	var previous: Dictionary = label.get_meta(LABEL_SHADOW)
	label.remove_meta(LABEL_SHADOW)
	if previous.has("settings"):
		var typography := label.label_settings
		if typography != previous.settings or typography.shadow_color != previous.applied_color:
			return
		typography.shadow_color = previous.color
		if typography.shadow_offset == Vector2(0.0, 1.0):
			typography.shadow_offset = previous.offset
	elif label.get_theme_color(&"font_shadow_color") == previous.applied_color:
		if previous.color == null:
			label.remove_theme_color_override(&"font_shadow_color")
		else:
			label.add_theme_color_override(&"font_shadow_color", previous.color)
		if label.get_theme_constant(&"shadow_offset_y") == 1:
			if previous.offset == null:
				label.remove_theme_constant_override(&"shadow_offset_y")
			else:
				label.add_theme_constant_override(&"shadow_offset_y", previous.offset)


static func _shadow(color: Color) -> Color:
	return Color("fff1cf26") if color.get_luminance() < 0.19 else SHADOW
