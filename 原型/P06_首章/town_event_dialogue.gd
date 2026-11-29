extends Control

signal choice_selected(action: Dictionary)
signal closed()

const INK_SHADER := preload("res://dialogue_ink.gdshader")
const IVORY := Color("efe7d8")
const WARM := Color("e8d2af")
const ALERT := Color("efac6d")

var buttons: Dictionary = {}
var _title: Label
var _location: Label
var _speaker: Label
var _body: Label
var _stamp: Label
var _portrait: TextureRect
var _illustration_frame: PanelContainer
var _illustration: TextureRect
var _reader: VBoxContainer
var _header: VBoxContainer
var _portrait_frame: PanelContainer
var _controls: HBoxContainer
var _options: GridContainer
var _choice_scroll: ScrollContainer
var _hint: Label
var _serif: Font
var _sans: Font
var _scene: Dictionary
var _index := 0
var _large := false
var _reduced := false
var _working := false
var _closing := false
var _fade: Tween


func compose(serif: Font, sans: Font) -> void:
	_serif = serif
	_sans = sans
	mouse_filter = MOUSE_FILTER_STOP
	clip_contents = true
	_gradient(0.0, 1.0, [Color("140f0a36"), Color("16110c36")])
	_gradient(0.0, 0.28, [Color("100d0be2"), Color("100d0b00")])
	_gradient(0.39, 1.0, [Color("110c0900"), Color("110c09c6"), Color("100c09f2")])
	_header = VBoxContainer.new()
	_header.mouse_filter = MOUSE_FILTER_IGNORE
	_header.add_theme_constant_override("separation", 5)
	add_child(_header)
	_title = _label(_header, Color("d3b38b"))
	_location = _label(_header, IVORY, true, Color("f3ead8"), Color("b9a383"))
	_rule(_header, false)

	_illustration_frame = PanelContainer.new()
	_illustration_frame.mouse_filter = MOUSE_FILTER_IGNORE
	var plate := StyleBoxFlat.new()
	plate.bg_color = Color("1f160e")
	plate.border_color = Color("947353")
	plate.set_border_width_all(1)
	plate.shadow_color = Color("0b0806a3")
	plate.shadow_size = 6
	plate.shadow_offset = Vector2(0, 2)
	_illustration_frame.add_theme_stylebox_override("panel", plate)
	add_child(_illustration_frame)
	_illustration = TextureRect.new()
	_illustration.mouse_filter = MOUSE_FILTER_IGNORE
	_illustration.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_illustration.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_illustration_frame.add_child(_illustration)
	_illustration_frame.hide()

	_reader = VBoxContainer.new()
	_reader.mouse_filter = MOUSE_FILTER_IGNORE
	_reader.add_theme_constant_override("separation", 10)
	add_child(_reader)
	_rule(_reader, true)
	var line := HBoxContainer.new()
	line.mouse_filter = MOUSE_FILTER_IGNORE
	line.add_theme_constant_override("separation", 20)
	_reader.add_child(line)
	_portrait_frame = PanelContainer.new()
	_portrait_frame.mouse_filter = MOUSE_FILTER_IGNORE
	_portrait_frame.size_flags_vertical = SIZE_SHRINK_BEGIN
	var frame := StyleBoxFlat.new()
	frame.bg_color = Color("241912d9")
	frame.border_color = Color("8b6e50")
	frame.set_border_width_all(1)
	frame.set_corner_radius_all(3)
	frame.set_content_margin_all(4)
	_portrait_frame.add_theme_stylebox_override("panel", frame)
	line.add_child(_portrait_frame)
	_portrait = TextureRect.new()
	_portrait.mouse_filter = MOUSE_FILTER_IGNORE
	_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_portrait_frame.add_child(_portrait)
	_stamp = _label(_portrait_frame, Color("e5c099"), true, WARM, Color("a77e55"))
	_stamp.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_stamp.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var copy := VBoxContainer.new()
	copy.mouse_filter = MOUSE_FILTER_IGNORE
	copy.size_flags_horizontal = SIZE_EXPAND_FILL
	copy.add_theme_constant_override("separation", 5)
	line.add_child(copy)
	_speaker = _label(copy, WARM, false, WARM, Color("b5986e"))
	_body = _label(copy, IVORY, false, IVORY, Color("d8cebc"))
	_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

	_hint = _label(_reader, ALERT)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hint.hide()
	_controls = HBoxContainer.new()
	_controls.mouse_filter = MOUSE_FILTER_IGNORE
	_controls.add_theme_constant_override("separation", 10)
	_reader.add_child(_controls)
	_button(_controls, "上一句", "previous", _previous)
	_button(_controls, "跳过 / 关闭", "close", dismiss)
	var spacer := Control.new()
	spacer.mouse_filter = MOUSE_FILTER_IGNORE
	spacer.size_flags_horizontal = SIZE_EXPAND_FILL
	_controls.add_child(spacer)
	_button(_controls, "点击继续 ▸", "next", _next)
	_choice_scroll = ScrollContainer.new()
	_choice_scroll.follow_focus = true
	_choice_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_choice_scroll.get_v_scroll_bar().theme_type_variation = &"FieldScroll"
	_reader.add_child(_choice_scroll)
	_choice_scroll.hide()
	_options = GridContainer.new()
	_options.mouse_filter = MOUSE_FILTER_IGNORE
	_options.add_theme_constant_override("h_separation", 10)
	_options.add_theme_constant_override("v_separation", 7)
	_controls.add_child(_options)
	_reader.minimum_size_changed.connect(_place_reader, CONNECT_DEFERRED)
	_header.minimum_size_changed.connect(_place_reader, CONNECT_DEFERRED)
	resized.connect(_layout)
	hide()


func play(scene: Dictionary, large: bool, reduced: bool) -> void:
	var first_open := not visible
	_scene = scene
	_index = 0
	_large = large
	_reduced = reduced
	_working = false
	_closing = false
	show()
	_render_line()
	if first_open:
		_fade_to(1.0, 0.20, 0.0)


func set_working(value: bool) -> void:
	_working = value
	_update_controls("正在提交…" if value else "")


func show_error(message: String, scene: Dictionary) -> void:
	_working = false
	if not scene.is_empty():
		_scene = scene
		_index = _scene.lines.size() - 1
	_render_line(message)


func dismiss() -> void:
	if _working or _closing or not visible:
		return
	_closing = true
	if _reduced:
		reset()
		closed.emit()
		return
	_fade_to(0.0, 0.12, modulate.a)
	_fade.finished.connect(func() -> void:
		reset()
		closed.emit()
	)


func reset() -> void:
	if is_instance_valid(_fade):
		_fade.kill()
	hide()
	_scene = {}
	_illustration.texture = null
	_illustration_frame.hide()
	_working = false
	_closing = false


func handle_key(event: InputEvent) -> bool:
	if not visible or not (event is InputEventKey or event is InputEventJoypadButton):
		return false
	var accept := event.is_action("ui_accept")
	var cancel := event.is_action("ui_cancel")
	var space: bool = event is InputEventKey and event.keycode == KEY_SPACE
	if not (accept or cancel or space):
		return _working or _closing
	if _working or _closing or not event.is_pressed() or event.is_echo():
		return true
	if cancel:
		dismiss()
		return true
	var focus := get_viewport().gui_get_focus_owner()
	if focus is Button and _reader.is_ancestor_of(focus) and not focus.disabled:
		focus.pressed.emit()
	elif not _at_choices():
		_next()
	return true


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT \
			and event.pressed and not event.double_click and _reader.get_rect().has_point(event.position):
		_next()
	accept_event()


func _next() -> void:
	if _working or _closing or _at_choices():
		return
	if _index + 1 < _scene.lines.size():
		_index += 1
		_render_line()
	else:
		dismiss()


func _previous() -> void:
	if _working or _closing or _index == 0:
		return
	_index -= 1
	_render_line()


func _choose(action: Dictionary) -> void:
	if not _working and not _closing and action.get("enabled", true):
		choice_selected.emit(action)


func _at_choices() -> bool:
	return _index == _scene.get("lines", []).size() - 1 and not _scene.get("choices", []).is_empty()


func _render_line(message := "") -> void:
	var line: Dictionary = _scene.lines[_index]
	_illustration.texture = _scene.get("illustration") as Texture2D
	_title.text = "◆  " + _scene.title
	_location.text = line.location
	_speaker.text = line.speaker
	_body.text = line.text
	var source: Variant = line.get("portrait")
	var portrait: Texture2D
	if source is Texture2D:
		portrait = source
	elif source is String and not source.is_empty() and ResourceLoader.exists(source, "Texture2D"):
		portrait = load(source) as Texture2D
	_portrait.texture = portrait
	_portrait.visible = portrait != null
	_stamp.visible = not _portrait.visible
	_stamp.text = str(line.speaker).left(1)
	_update_controls(message)


func _update_controls(message := "") -> void:
	for child in _options.get_children():
		buttons.erase(child.get_meta("dialogue_key"))
		_options.remove_child(child)
		child.queue_free()
	var ending := _at_choices()
	buttons.previous.disabled = _index == 0 or _working
	buttons.close.disabled = _working
	buttons.close.visible = not ending
	buttons.next.visible = not ending
	buttons.next.disabled = _working
	buttons.next.text = "完成阅读 ▸" if _index == _scene.lines.size() - 1 else "点击继续 ▸"
	var focus: Button = buttons.next
	var hints: PackedStringArray = []
	_options.visible = ending
	if ending:
		focus = null
		for choice: Dictionary in _scene.choices:
			var command: String = choice.get("command", "")
			var secondary: bool = choice.get("close_only", false) or command == "close"
			var key: String = choice.get("key", "choice-close" if secondary else "choice-" + " ".join([command] + choice.get("args", [])))
			var button := _button(_options, choice.label, key, _choose.bind(choice), choice.get("primary", false))
			button.clip_text = true
			button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			button.tooltip_text = choice.label
			button.disabled = _working or not choice.get("enabled", true)
			if secondary:
				_options.move_child(button, 0)
			var hint: String = choice.get("hint", "")
			if not hint.is_empty():
				hints.append(hint)
			if not button.disabled and (focus == null or choice.get("focus_default", secondary)):
				focus = button
	if not message.is_empty():
		hints.append(message)
	_hint.text = "   ".join(hints)
	_hint.visible = not _hint.text.is_empty()
	_layout()
	if focus != null and not _working:
		_focus_choice.call_deferred(focus)


func _focus_choice(button: Button) -> void:
	if is_instance_valid(button) and button.is_visible_in_tree() and not button.disabled:
		button.grab_focus()


func _layout() -> void:
	if _reader == null or size.x < 2.0:
		return
	var unit := clampf(minf(size.x / 1280.0, size.y / 720.0), 0.48, 1.4)
	_header.position = Vector2(roundf(54.0 * unit), roundf(46.0 * unit))
	_header.size.x = roundf(380.0 * unit)
	_font_size(_title, 19 if _large else 16, unit)
	_font_size(_location, 44 if _large else 38, unit)
	_font_size(_speaker, 27 if _large else 23, unit)
	_font_size(_body, 29 if _large else 24, unit)
	_font_size(_stamp, 36, unit)
	_font_size(_hint, 18 if _large else 15, unit)
	_portrait_frame.custom_minimum_size = Vector2.ONE * roundf((92.0 if _large else 78.0) * unit)
	_layout_choices(unit)
	_place_reader()


func _layout_choices(unit: float) -> void:
	var available := minf(size.x * 0.84, 1100.0 * unit)
	var px := maxi(12, roundi((18.0 if _large else 16.0) * unit))
	var row_height := maxf(30.0, roundf(40.0 * unit))
	var widths := {}
	for button: Button in buttons.values():
		button.add_theme_font_size_override("font_size", px)
		widths[button] = ceilf(_sans.get_string_size(button.text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x + 24.0 * unit)
		button.custom_minimum_size = Vector2(widths[button], row_height)
		button.size_flags_horizontal = SIZE_FILL
	var choices := _options.get_children()
	var inline_width: float = widths[buttons.previous] + _controls.get_theme_constant("separation") * 3.0
	for button: Button in choices:
		inline_width += widths[button] + _options.get_theme_constant("h_separation")
	var grid := choices.size() > 3 or inline_width > available
	var target: Container = _choice_scroll if grid else _controls
	if _options.get_parent() != target:
		_options.reparent(target, false)
	_options.size_flags_horizontal = SIZE_EXPAND_FILL if grid else SIZE_FILL
	_options.columns = clampi(choices.size(), 1, (3 if available >= 760.0 else 2) if grid else 3)
	_choice_scroll.visible = grid and not choices.is_empty()
	if not _choice_scroll.visible:
		return
	for button: Button in choices:
		button.custom_minimum_size.x = 0.0
		button.size_flags_horizontal = SIZE_EXPAND_FILL
	var rows := ceili(float(choices.size()) / _options.columns)
	var gap := float(_options.get_theme_constant("v_separation"))
	_choice_scroll.custom_minimum_size.y = minf(rows * (row_height + gap) - gap, floorf(size.y * 0.27))


func _place_reader() -> void:
	if not visible or _reader == null:
		return
	var unit := clampf(minf(size.x / 1280.0, size.y / 720.0), 0.48, 1.4)
	var width := roundf(minf(size.x * 0.84, 1100.0 * unit))
	var height := _reader.get_combined_minimum_size().y
	_reader.size = Vector2(width, height)
	_reader.position = Vector2(roundf((size.x - width) * 0.5),
		roundf(size.y - height - maxf(26.0, 62.0 * unit)))
	_place_illustration(unit)


func _place_illustration(unit: float) -> void:
	var texture := _illustration.texture
	if texture == null:
		_illustration_frame.hide()
		return
	var top := _header.position.y + _header.get_combined_minimum_size().y + 14.0 * unit
	var bottom := _reader.position.y - 22.0 * unit
	var available := Vector2(minf(size.x * 0.72, 760.0 * unit), bottom - top) - Vector2(2, 2)
	_illustration_frame.visible = available.y >= 36.0
	if not _illustration_frame.visible:
		return
	var natural := texture.get_size()
	var fitted := (natural * minf(available.x / natural.x, available.y / natural.y)).floor() + Vector2(2, 2)
	_illustration_frame.size = fitted
	_illustration_frame.position = Vector2((size.x - fitted.x) * 0.5, (top + bottom - fitted.y) * 0.5).round()


func _button(parent: Control, label: String, key: String, handler: Callable, primary := false) -> Button:
	var button := Button.new()
	button.set_meta("dialogue_key", key)
	button.text = label
	button.theme_type_variation = &"TownDepart" if primary else &"TownQuick"
	button.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	button.add_theme_font_override("font", _sans)
	button.pressed.connect(handler)
	parent.add_child(button)
	buttons[key] = button
	return button


func _label(parent: Control, color: Color, title := false, top := Color.TRANSPARENT, bottom := Color.TRANSPARENT) -> Label:
	var label := Label.new()
	label.mouse_filter = MOUSE_FILTER_IGNORE
	label.add_theme_font_override("font", _serif if title else _sans)
	label.add_theme_color_override("font_color", color if top == Color.TRANSPARENT else Color.WHITE)
	label.add_theme_color_override("font_shadow_color", Color("0a0806c0"))
	label.add_theme_constant_override("shadow_offset_y", 2)
	label.add_theme_constant_override("line_spacing", 4)
	if top != Color.TRANSPARENT:
		var ink := ShaderMaterial.new()
		ink.shader = INK_SHADER
		ink.set_shader_parameter("ink_top", top)
		ink.set_shader_parameter("ink_bottom", bottom)
		label.material = ink
	parent.add_child(label)
	return label


func _font_size(label: Label, design: int, unit: float) -> void:
	var px := maxi(12, roundi(design * unit))
	label.add_theme_font_size_override("font_size", px)
	if label.material is ShaderMaterial:
		label.material.set_shader_parameter("line_height", label.get_theme_font("font").get_height(px))
		label.material.set_shader_parameter("line_spacing", 4)


func _gradient(start: float, finish: float, colors: PackedColorArray) -> void:
	var rect := TextureRect.new()
	rect.mouse_filter = MOUSE_FILTER_IGNORE
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	var gradient := Gradient.new()
	var offsets: PackedFloat32Array = [0.0, 1.0] if colors.size() == 2 else [0.0, 0.58, 1.0]
	gradient.offsets = offsets
	gradient.colors = colors
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.width = 2
	texture.height = 256
	texture.fill_to = Vector2.DOWN
	rect.texture = texture
	add_child(rect)
	rect.anchor_right = 1.0
	rect.anchor_top = start
	rect.anchor_bottom = finish


func _rule(parent: Control, center_gem: bool) -> void:
	var rule := Control.new()
	rule.mouse_filter = MOUSE_FILTER_IGNORE
	rule.custom_minimum_size.y = 20.0 if center_gem else 8.0
	parent.add_child(rule)
	rule.resized.connect(rule.queue_redraw)
	rule.draw.connect(func() -> void:
		var y := rule.size.y * 0.5
		var x := rule.size.x * 0.5
		var points := PackedVector2Array([Vector2(0, y), Vector2(x, y), Vector2(x, y), Vector2(rule.size.x, y)])
		rule.draw_multiline_colors(points, PackedColorArray([Color("a487685e"), Color("a4876845")]), 1.0, true)
		if center_gem:
			var gem := PackedVector2Array([Vector2(x, y - 9), Vector2(x + 9, y),
				Vector2(x, y + 9), Vector2(x - 9, y)])
			rule.draw_colored_polygon(gem, Color("362319"))
			rule.draw_polyline(PackedVector2Array([gem[0], gem[1], gem[2], gem[3], gem[0]]), Color("a38661"), 1.0, true)
			rule.draw_colored_polygon(PackedVector2Array([Vector2(x, y - 5), Vector2(x + 5, y),
				Vector2(x, y + 5), Vector2(x - 5, y)]), Color("bf533a"))
	)


func _fade_to(target: float, duration: float, from: float) -> void:
	if is_instance_valid(_fade):
		_fade.kill()
	modulate.a = target if _reduced else from
	if not _reduced:
		_fade = create_tween()
		_fade.tween_property(self, "modulate:a", target, duration).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
