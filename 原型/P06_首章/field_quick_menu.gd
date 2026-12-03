extends Control

signal resume_requested
signal settings_requested
signal return_menu_requested

var buttons: Dictionary = {}
var _panel := PanelContainer.new()
var _title := Label.new()


func compose(font: Font) -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	var shade := ColorRect.new()
	shade.color = Color("17130f99")
	shade.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(shade)
	shade.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var center := CenterContainer.new()
	add_child(center)
	center.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	center.add_child(_panel)
	var paper := StyleBoxFlat.new()
	paper.bg_color = Color("29251eee")
	paper.border_color = Color("a38b66")
	paper.set_border_width_all(1)
	paper.content_margin_left = 24
	paper.content_margin_right = 24
	paper.content_margin_top = 20
	paper.content_margin_bottom = 20
	_panel.add_theme_stylebox_override("panel", paper)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 14)
	_panel.add_child(column)
	_title.text = "战斗菜单"
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.add_theme_font_override("font", font)
	_title.add_theme_color_override("font_color", Color("eee7d6"))
	column.add_child(_title)
	var ids := ["field-resume", "field-settings", "field-return-menu"]
	var captions := ["返回战场", "设置", "返回主菜单"]
	var callbacks := [resume_requested.emit, settings_requested.emit, return_menu_requested.emit]
	for index in ids.size():
		var button := Button.new()
		button.text = captions[index]
		button.add_theme_font_override("font", font)
		button.theme_type_variation = &"FieldButton"
		button.pressed.connect(callbacks[index])
		column.add_child(button)
		buttons[ids[index]] = button
	for index in ids.size():
		var button: Button = buttons[ids[index]]
		button.focus_neighbor_top = button.get_path_to(buttons[ids[posmod(index - 1, ids.size())]])
		button.focus_neighbor_bottom = button.get_path_to(buttons[ids[(index + 1) % ids.size()]])
	hide()


func present(active: bool, large: bool) -> void:
	visible = active
	for button: Button in buttons.values():
		button.disabled = not active
		button.focus_mode = FOCUS_ALL if active else FOCUS_NONE
		button.custom_minimum_size = Vector2(280, 52 if large else 44)
		button.add_theme_font_size_override("font_size", 26 if large else 21)
	_title.add_theme_font_size_override("font_size", 30 if large else 25)
