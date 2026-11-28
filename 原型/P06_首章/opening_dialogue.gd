extends Control

signal action_requested(key: String)
signal focus_changed(key: String)

const INK_SHADER := preload("res://dialogue_ink.gdshader")
const IVORY := Color("efe7d8")
const WARM := Color("ddc5a4")
const MUTED := Color("b8a48a")
const METAL := Color("817662")
const FOCUS_EDGE := Color("d2ad80")
const NORTH_GATE_LABEL := "暮汀北门"

var buttons: Dictionary = {}

var _serif: Font
var _stage: Control
var _shade: TextureRect
var _header_shade: TextureRect
var _etching: Control
var _footer: Control
var _chapter: Label
var _location: Label
var _portrait_frame: Panel
var _portrait: TextureRect
var _speaker: Label
var _body_scroll: ScrollContainer
var _body: Label
var _record: Button
var _skip_early: Button
var _skip_late: Button
var _replay_return: Button
var _settings: Button
var _prev: Button
var _next: Button
var _reopen: Button
var _ask: Button
var _enter: Button
var _history: Control
var _history_sheet: Panel
var _history_title: Label
var _history_close: Button
var _history_scroll: ScrollContainer
var _history_rows: VBoxContainer
var _history_lines: Array = []
var _history_limit := -1
var _intro: Control
var _intro_card: Control
var _intro_title: Label
var _intro_continue: Button
var _intro_fade: Tween
var _large := false
var _unit := 1.0
var _reader_top := 0.0
var _chapter_mark := Vector2.ZERO
var _heading_rule := Rect2()
var _footer_caps: Array[Dictionary] = []
var _last_line: Dictionary = {}
var _button_roles: Dictionary = {}
var _cut_from: Dictionary = {}
var _cut_to: Dictionary = {}
var _cut_pose: Dictionary = {}
var _caption_applied_offset := 0.0
var _heading_reveal := 1.0
var _gem_glow := 0.0


func compose(serif: Font, art: Control) -> void:
	_serif = serif if serif != null else get_theme_default_font()
	mouse_filter = MOUSE_FILTER_STOP
	clip_contents = true
	if art.get_parent() == null:
		add_child(art)
	elif art.get_parent() != self:
		art.reparent(self, false)
	move_child(art, 0)
	art.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	art.mouse_filter = MOUSE_FILTER_IGNORE

	_stage = _layer(self)
	_header_shade = _gradient_rect(_stage, Vector2.DOWN, [0.0, 0.45, 1.0],
		[Color("0e0c0bdc"), Color("0e0c0b88"), Color("0e0c0b00")])
	_shade = _gradient_rect(_stage, Vector2.DOWN, [0.0, 0.26, 0.48, 1.0],
		[Color("0b090700"), Color("0b0907a4"), Color("0b0907ec"), Color("100d0af9")])
	_etching = _layer(_stage)
	_etching.draw.connect(_draw_etching)
	_footer = _layer(_stage)
	_footer.draw.connect(_draw_keycaps)

	_chapter = _label(_stage, "序章 · 独返", WARM)
	_location = _ink_label(_stage, NORTH_GATE_LABEL, Color("f3ead8"), Color("b9a383"))
	_portrait_frame = Panel.new()
	_portrait_frame.mouse_filter = MOUSE_FILTER_IGNORE
	_portrait_frame.add_theme_stylebox_override("panel", _box(Color("110e0d"), Color("87735b")))
	_stage.add_child(_portrait_frame)
	_portrait_frame.draw.connect(_draw_portrait_slot)
	_portrait = TextureRect.new()
	_portrait.mouse_filter = MOUSE_FILTER_IGNORE
	_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_portrait_frame.add_child(_portrait)
	_speaker = _ink_label(_stage, "", Color("e8d2af"), Color("b5986e"))
	_body_scroll = _scroll(_stage)
	_body = _ink_label(_body_scroll, "", IVORY, Color("d8cebc"), true)
	_body.size_flags_horizontal = SIZE_EXPAND_FILL

	_record = _button(_stage, "记录", "opening-history", "record")
	_skip_early = _button(_stage, "跳过开场", "opening", "skip")
	_skip_late = _button(_stage, "跳过开场", "opening-skip", "skip")
	_replay_return = _button(_stage, "返回", "opening", "back")
	_settings = _button(_stage, "设置", "settings", "settings")
	_prev = _button(_stage, "上一句", "subtitle-prev", "previous")
	_next = _button(_stage, "点击继续", "subtitle-next", "next")
	_reopen = _button(_stage, "重新打开", "opening-reopen-record", "reply")
	_ask = _button(_stage, "谁回来过", "opening-ask", "reply")
	_enter = _button(_stage, "先让我进去", "opening", "reply")

	_history = _layer(self, true)
	_fill(_history, Color("0a0908be"))
	_history_sheet = Panel.new()
	_history_sheet.add_theme_stylebox_override("panel", _box(Color("191511"), Color("7e6952"), 1, 6))
	_history.add_child(_history_sheet)
	_history_title = _ink_label(_history_sheet, "开场记录", Color("f3ead8"), Color("b9a383"))
	_history_close = _button(_history_sheet, "返回对白", "opening-history-close", "reply")
	_history_close.gui_input.connect(_history_keys)
	_history_scroll = _scroll(_history_sheet)
	_history_rows = VBoxContainer.new()
	_history_rows.size_flags_horizontal = SIZE_EXPAND_FILL
	_history_scroll.add_child(_history_rows)
	_history.hide()

	_intro = _layer(self, true)
	_fill(_intro, Color("110e0c"))
	var intro_wash := _gradient_rect(_intro, Vector2.DOWN, [0.0, 0.55, 1.0],
		[Color("221d16"), Color("17130f"), Color("0b0a08")])
	intro_wash.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_intro_card = _layer(_intro)
	_intro_card.draw.connect(_draw_intro_rule)
	_intro_title = _ink_label(_intro_card, "开场动画 · 占位", Color("f3ead8"), Color("b9a383"))
	_intro_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_intro_continue = _button(_intro, "继续", "intro-continue", "next")
	_intro.hide()

	resized.connect(_layout)
	_layout()


func show_intro(reduced: bool) -> void:
	var new_intro := not _intro.visible
	_stage.hide()
	_history.hide()
	_intro.show()
	_update_active_buttons([_intro_continue])
	_layout()
	if new_intro:
		_intro_card.modulate.a = 1.0 if reduced else 0.0
		if not reduced:
			_intro_fade = create_tween()
			_intro_fade.tween_property(_intro_card, "modulate:a", 1.0, 0.65).set_trans(Tween.TRANS_SINE)


func present(lines: Array, index: int, portrait: Texture2D, replay: bool, history_open: bool,
		highest_seen: int, large: bool) -> void:
	if is_instance_valid(_intro_fade):
		_intro_fade.kill()
	_intro.hide()
	_stage.show()
	_large = large

	var have_line := index >= 0 and index < lines.size()
	var current: Dictionary = lines[index] if have_line else {}
	_set_line(current if _cut_from.is_empty() else _cut_line("text_new"))
	_location.text = _location_of(current if _cut_from.is_empty() else _cut_line("header_new"))
	_portrait.texture = portrait
	_portrait_frame.visible = have_line
	_portrait_frame.queue_redraw()

	var has_next := have_line and index + 1 < lines.size()
	var has_replies := have_line and not has_next and not replay
	var top_return := _replay_return if replay else (_skip_early if has_next else _skip_late)
	_prev.disabled = index <= 0
	_prev.visible = have_line
	_record.visible = have_line
	_settings.show()
	_replay_return.visible = replay
	_skip_early.visible = not replay and has_next
	_skip_late.visible = has_replies
	_next.visible = has_next
	_reopen.visible = has_replies
	_ask.visible = has_replies
	_enter.visible = has_replies

	var active: Array[Button] = []
	if history_open:
		var first_open := not _history.visible
		_sync_history(lines, mini(lines.size(), highest_seen + 1))
		_history.show()
		_stage.hide()
		active.append(_history_close)
		if first_open:
			_history_scroll.scroll_vertical = 0
	else:
		_history.hide()
		if have_line:
			active.append_array([_record, top_return, _settings, _prev])
		else:
			active.append(_settings)
		if has_next:
			active.append(_next)
		if has_replies:
			active.append_array([_reopen, _ask, _enter])
	_update_active_buttons(active)
	_layout()


func begin_cut(previous: Dictionary, next: Dictionary) -> void:
	_cut_from = previous
	_cut_to = next
	_cut_pose = {}


func show_cut_pose(pose: Dictionary, finished: bool) -> void:
	if _cut_from.is_empty():
		return
	_cut_pose = pose
	var line := _cut_line("text_new")
	var reading_changed := _set_line(line)
	_location.text = _location_of(_cut_line("header_new"))
	if finished:
		_cut_from = {}
		_cut_to = {}
		_cut_pose = {}
	if reading_changed:
		_layout()
	else:
		_apply_cut_style()


func _set_line(line: Dictionary) -> bool:
	if line == _last_line:
		return false
	_speaker.text = str(line.get("speaker", ""))
	_body.text = str(line.get("text", ""))
	_body_scroll.scroll_vertical = 0
	_last_line = line
	return true


func _location_of(line: Dictionary) -> String:
	return str(line.get("location", NORTH_GATE_LABEL))


func _cut_line(key: String) -> Dictionary:
	return _cut_to if _cut_pose.get(key, false) else _cut_from


func _apply_cut_style() -> void:
	var next_offset := float(_cut_pose.get("text_offset", 0.0)) * _unit
	var opacity := float(_cut_pose.get("text_alpha", 1.0))
	for entry: Control in [_speaker, _body_scroll, _portrait_frame]:
		entry.position.y += next_offset - _caption_applied_offset
		entry.modulate.a = opacity
	_caption_applied_offset = next_offset
	var show_replies := _cut_pose.is_empty() or bool(_cut_pose.get("text_new", false))
	for entry: Button in [_enter, _ask, _reopen]:
		entry.modulate.a = opacity if show_replies else 0.0
	var location_changed := not _cut_from.is_empty() and _location_of(_cut_from) != _location_of(_cut_to)
	_heading_reveal = float(_cut_pose.get("header_reveal", 1.0)) if location_changed else 1.0
	_location.modulate.a = float(_cut_pose.get("header_alpha", 1.0)) if location_changed else 1.0
	_location.scale.x = lerpf(0.92, 1.0, _heading_reveal)
	_gem_glow = float(_cut_pose.get("gem", 0.0))
	_etching.queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed \
			and _stage.visible and not _history.visible:
		action_requested.emit("dialogue-background")
		accept_event()


func _update_active_buttons(active: Array[Button]) -> void:
	var previous := get_viewport().gui_get_focus_owner()
	var tab_order: Array[Button] = []
	buttons.clear()
	for entry: Button in _button_roles:
		var available := active.has(entry)
		entry.focus_mode = FOCUS_ALL if available and not entry.disabled else FOCUS_NONE
		if available:
			buttons[entry.get_meta("action_key")] = entry
			if not entry.disabled:
				tab_order.append(entry)
	for index in tab_order.size():
		var entry := tab_order[index]
		entry.focus_previous = entry.get_path_to(tab_order[posmod(index - 1, tab_order.size())])
		entry.focus_next = entry.get_path_to(tab_order[(index + 1) % tab_order.size()])
		entry.focus_neighbor_left = entry.focus_previous
		entry.focus_neighbor_top = entry.focus_previous
		entry.focus_neighbor_right = entry.focus_next
		entry.focus_neighbor_bottom = entry.focus_next
	if tab_order.is_empty() or tab_order.has(previous):
		return
	var preferred := tab_order[0]
	if tab_order.has(_next):
		preferred = _next
	elif tab_order.has(_reopen):
		preferred = _reopen
	elif tab_order.has(_replay_return):
		preferred = _replay_return
	_focus_when_visible.call_deferred(preferred)


func _focus_when_visible(entry: Button) -> void:
	if (entry.is_visible_in_tree() and entry.focus_mode == FOCUS_ALL and not entry.disabled
			and get_viewport().gui_get_focus_owner() == null):
		entry.grab_focus()


func _sync_history(lines: Array, count: int) -> void:
	if _history_limit == count and _history_lines == lines:
		return
	_history_limit = count
	_history_lines = lines.duplicate()
	for child in _history_rows.get_children():
		_history_rows.remove_child(child)
		child.queue_free()
	for index in count:
		var line: Dictionary = lines[index]
		var block := VBoxContainer.new()
		_history_rows.add_child(block)
		_label(block, str(line.get("speaker", "")), WARM)
		_label(block, str(line.get("text", "")), IVORY, true)


func _history_keys(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed:
		return
	var page := roundi(_history_scroll.size.y * 0.85)
	var step := roundi(38.0 * _unit)
	match event.keycode:
		KEY_PAGEUP: _history_scroll.scroll_vertical -= page
		KEY_PAGEDOWN: _history_scroll.scroll_vertical += page
		KEY_HOME: _history_scroll.scroll_vertical = 0
		KEY_END: _history_scroll.scroll_vertical = roundi(_history_scroll.get_v_scroll_bar().max_value)
		KEY_UP: _history_scroll.scroll_vertical -= step
		KEY_DOWN: _history_scroll.scroll_vertical += step
		_: return
	_history_close.accept_event()


func _layout() -> void:
	if _stage == null or size.x <= 1.0 or size.y <= 1.0:
		return
	_unit = clampf(minf(size.x / 1376.0, size.y / 768.0), 0.35, 1.5)
	if _intro.visible:
		_layout_intro()
		return
	if _history.visible:
		_layout_history()
		return
	_layout_header()
	_layout_reader()
	_etching.queue_redraw()


func _layout_header() -> void:
	var margin := maxf(size.x * 0.05, 45.0 * _unit)
	var right := size.x - 35.0 * _unit
	var header_width := minf(432.0 * _unit, size.x * 0.43)
	_header_shade.size = Vector2(size.x, 235.0 * _unit)
	_label_size(_chapter, 24 if not _large else 27)
	_label_size(_location, 51 if not _large else 57)
	_place(_chapter, Rect2(margin, 35.0 * _unit, header_width, 40.0 * _unit))
	_place(_location, Rect2(margin - _unit, 73.0 * _unit, header_width, 70.0 * _unit))
	_chapter_mark = Vector2(margin - 18.0 * _unit, 57.0 * _unit)
	_heading_rule = Rect2(margin - 3.0 * _unit, 142.0 * _unit, header_width, 10.0 * _unit)

	var middle := _replay_return if _replay_return.visible else (_skip_early if _skip_early.visible else _skip_late)
	var cursor := right
	for entry: Button in [_settings, middle, _record]:
		_action_size(entry, 20, 42)
		var width := _action_width(entry)
		cursor -= width
		_place(entry, Rect2(cursor, 26.0 * _unit, width, 42.0 * _unit))
		cursor -= 14.0 * _unit


func _layout_reader() -> void:
	var left := maxf(34.0 * _unit, (size.x - 1228.0 * _unit) * 0.5)
	var right := size.x - left
	var portrait_side := (94.0 if not _large else 104.0) * _unit
	var text_left := left + (portrait_side + 24.0 * _unit if _portrait_frame.visible else 24.0 * _unit)
	var text_width := right - text_left - 30.0 * _unit
	var footer_top := size.y - 34.0 * _unit
	var actions_top := footer_top - 59.0 * _unit
	var body_px := _label_size(_body, 34 if not _large else 42)
	_label_size(_speaker, 32 if not _large else 38)
	var body_height := _serif.get_multiline_string_size(_body.text, HORIZONTAL_ALIGNMENT_LEFT,
		text_width - 12.0 * _unit, body_px, -1, TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND |
		TextServer.BREAK_ADAPTIVE).y
	body_height = maxf((59.0 if not _large else 68.0) * _unit, body_height + 12.0 * _unit)
	var body_top := maxf(actions_top - body_height, size.y * 0.48)
	_reader_top = body_top - (56.0 if not _large else 62.0) * _unit
	var shade_top := _reader_top - 103.0 * _unit
	_place(_shade, Rect2(0.0, shade_top, size.x, size.y - shade_top))
	_place(_portrait_frame, Rect2(left, _reader_top + 17.0 * _unit, portrait_side, portrait_side))
	_place(_portrait, Rect2(Vector2.ONE * (3.0 * _unit), Vector2.ONE * (portrait_side - 6.0 * _unit)))
	_place(_speaker, Rect2(text_left, _reader_top + 9.0 * _unit, text_width, 54.0 * _unit))
	_place(_body_scroll, Rect2(text_left, body_top, text_width, actions_top - body_top))
	_caption_applied_offset = 0.0

	var action_cursor := right - 32.0 * _unit
	for entry: Button in [_next, _enter, _ask, _reopen]:
		if not entry.visible:
			continue
		_action_size(entry, 22, 46)
		var width := _action_width(entry)
		action_cursor -= width
		_place(entry, Rect2(action_cursor, actions_top + 3.0 * _unit, width, 46.0 * _unit))
		action_cursor -= 10.0 * _unit
	_layout_footer(footer_top)
	_apply_cut_style()


func _layout_footer(top: float) -> void:
	var cursor := size.x - 22.0 * _unit
	var font_px := roundi((18.0 if _large else 16.0) * _unit)
	_footer_caps.clear()
	for hint in [["Esc", "设置"], ["H", "记录"], ["Space", "下一句"]]:
		if hint[0] == "Space" and not _next.visible:
			continue
		cursor -= _serif.get_string_size(hint[1], HORIZONTAL_ALIGNMENT_LEFT, -1, font_px).x
		var cap_width := _key_width(hint[0], font_px)
		cursor -= cap_width + 5.0 * _unit
		_footer_caps.append({"key": hint[0], "label": hint[1],
			"box": Rect2(cursor, top + 7.0 * _unit, cap_width, 21.0 * _unit), "px": font_px})
		cursor -= 13.0 * _unit
	_action_size(_prev, 16, 34, false)
	var width := _action_width(_prev)
	_place(_prev, Rect2(cursor - width, top, width, 34.0 * _unit))
	_footer.queue_redraw()


func _layout_history() -> void:
	var margin := 36.0 * _unit
	var extent := Vector2(minf(size.x - margin * 2.0, 900.0 * _unit),
		minf(size.y - margin * 2.0, 638.0 * _unit))
	_place(_history_sheet, Rect2((size - extent) * 0.5, extent))
	_label_size(_history_title, 43 if not _large else 49)
	_place(_history_title, Rect2(margin, 24.0 * _unit, extent.x * 0.55, 65.0 * _unit))
	_action_size(_history_close, 22, 44)
	var close_width := _action_width(_history_close)
	_place(_history_close, Rect2(extent.x - close_width - margin, 31.0 * _unit, close_width, 44.0 * _unit))
	_place(_history_scroll, Rect2(margin, 110.0 * _unit, extent.x - 2.0 * margin, extent.y - 138.0 * _unit))
	_history_rows.add_theme_constant_override("separation", roundi(24.0 * _unit))
	for block: VBoxContainer in _history_rows.get_children():
		block.add_theme_constant_override("separation", roundi(3.0 * _unit))
		_label_size(block.get_child(0), 22 if not _large else 28)
		_label_size(block.get_child(1), 26 if not _large else 34)


func _layout_intro() -> void:
	_label_size(_intro_title, 52 if not _large else 59)
	_place(_intro_title, Rect2(0.0, size.y * 0.395, size.x, 80.0 * _unit))
	_action_size(_intro_continue, 22, 46)
	var width := _action_width(_intro_continue)
	_place(_intro_continue, Rect2((size.x - width) * 0.5, size.y * 0.655, width, 46.0 * _unit))
	_intro_card.queue_redraw()


func _draw_etching() -> void:
	_diamond(_etching, _chapter_mark, 6.4 * _unit, Color("9c483a"), Color("c7775b"))
	_draw_heading_rule()
	_draw_reader_rule()


func _draw_heading_rule() -> void:
	var from := _heading_rule.position
	if _heading_reveal <= 0.01:
		return
	var length := _heading_rule.size.x * 0.88 * _heading_reveal
	_metal_taper(_etching, from, from + Vector2(length, 0), METAL.darkened(0.18))
	_etching.draw_polyline(PackedVector2Array([from, from + Vector2(10, 2) * _unit,
		from + Vector2(19, 8) * _unit, from + Vector2(37, 5) * _unit,
		from + Vector2(96, 4.2) * _unit]), Color("61584c"), maxf(1.0, _unit), true)
	_metal_taper(_etching, from + Vector2(94, 4.2) * _unit,
		from + Vector2(length * 0.72, 4.2 * _unit), Color("61584c"))


func _draw_reader_rule() -> void:
	var center := Vector2(size.x * 0.5, _reader_top + 2.0 * _unit)
	var span := minf(370.0 * _unit, size.x * 0.28)
	var iron := Color("756e60")
	for side in [-1.0, 1.0]:
		var direction := Vector2(side, 0.0)
		_metal_taper(_etching, center + direction * (39.0 * _unit),
			center + direction * span, iron)
		_metal_taper(_etching, center + direction * (27.0 * _unit) + Vector2(0.0, 5.0 * _unit),
			center + direction * (span * 0.76) + Vector2(0.0, 5.0 * _unit), Color("60594e"))
		_etching.draw_polyline(PackedVector2Array([center + Vector2(0, -17.0 * _unit),
			center + Vector2(side * 7.0, -7.0) * _unit, center + Vector2(side * 20.0, 2.0) * _unit,
			center + Vector2(side * 32.0, -1.0) * _unit, center + direction * (40.0 * _unit)]),
			iron, maxf(1.0, _unit), true)
		_etching.draw_polyline(PackedVector2Array([center + Vector2(0, 22.0 * _unit),
			center + Vector2(side * 7.0, 12.0) * _unit, center + Vector2(side * 20.0, 6.0) * _unit,
			center + Vector2(side * 28.0, 5.0) * _unit]), Color("60594e"), maxf(1.0, _unit), true)
	_diamond(_etching, center + Vector2(0.0, 3.0 * _unit), 12.0 * _unit, Color("3b201a"), Color("382922"))
	_diamond(_etching, center + Vector2(0.0, 3.0 * _unit), 8.6 * _unit * (1.0 + 0.10 * _gem_glow),
		Color("a94635").lerp(Color("ed8455"), _gem_glow), Color("ce7051").lerp(Color("f3b174"), _gem_glow))


func _draw_intro_rule() -> void:
	var center := Vector2(size.x * 0.5, size.y * 0.395 + 97.0 * _unit)
	var span := minf(size.x * 0.20, 220.0 * _unit)
	_diamond(_intro_card, center, 5.5 * _unit, Color("963e31"), Color("bd6750"))
	for side in [-1.0, 1.0]:
		_metal_taper(_intro_card, center + Vector2(side * 13.0 * _unit, 0.0),
			center + Vector2(side * span, 0.0), METAL)


func _draw_portrait_slot() -> void:
	if _portrait.texture != null:
		return
	var center := _portrait_frame.size * 0.5
	var patina := Color("2b231b")
	_portrait_frame.draw_circle(center - Vector2(0.0, 11.0 * _unit), 10.0 * _unit, patina, true, -1.0, true)
	var shoulders := PackedVector2Array([center + Vector2(-24, 22) * _unit,
		center + Vector2(-20, 13) * _unit, center + Vector2(-8, 7) * _unit,
		center + Vector2(8, 7) * _unit, center + Vector2(20, 13) * _unit,
		center + Vector2(24, 22) * _unit])
	_portrait_frame.draw_colored_polygon(shoulders, patina)


func _metal_taper(surface: Control, from: Vector2, to: Vector2, color: Color) -> void:
	# Short segments give the engraved lines a soft fade without additional textures.
	for index in 16:
		var weight := index / 16.0
		var finish := (index + 1.0) / 16.0
		surface.draw_line(from.lerp(to, weight), from.lerp(to, finish),
			Color(color, pow(1.0 - weight, 1.35)), maxf(1.0, 1.35 * _unit), true)


func _diamond(surface: Control, center: Vector2, radius: float, fill: Color, edge: Color) -> void:
	var points := PackedVector2Array([center + Vector2(0.0, -radius), center + Vector2(radius, 0.0),
		center + Vector2(0.0, radius), center + Vector2(-radius, 0.0)])
	surface.draw_colored_polygon(points, fill)
	points.append(points[0])
	surface.draw_polyline(points, edge, maxf(0.7, _unit), true)


func _draw_keycaps() -> void:
	for hint in _footer_caps:
		var box: Rect2 = hint.box
		var px: int = hint.px
		_draw_key(_footer, hint.key, box, px, Color("b7a48b"))
		var baseline := box.position.y + box.size.y * 0.5 + _serif.get_ascent(px) * 0.44
		_footer.draw_string(_serif, Vector2(box.end.x + 5.0 * _unit, baseline),
			hint.label, HORIZONTAL_ALIGNMENT_LEFT, -1.0, px, MUTED)


func _draw_key(surface: Control, value: String, box: Rect2, px: int, color: Color) -> void:
	var background := _box(Color("373026"), color.darkened(0.4), 1, maxi(1, roundi(3.0 * _unit)))
	surface.draw_style_box(background, box)
	var key_px := maxi(8, roundi(px * 0.84))
	var extent := _serif.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1.0, key_px)
	var start := box.get_center() + Vector2(-extent.x * 0.5, _serif.get_ascent(key_px) * 0.46)
	surface.draw_string(_serif, start, value, HORIZONTAL_ALIGNMENT_LEFT, -1.0, key_px, color)


func _key_width(value: String, px: int) -> float:
	var key_px := maxi(8, roundi(px * 0.84))
	return maxf(21.0 * _unit, _serif.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1.0, key_px).x + 10.0 * _unit)


func _button(parent: Control, value: String, key: String, role: String) -> Button:
	var entry := Button.new()
	entry.set_meta("action_key", key)
	entry.text = value
	entry.add_theme_font_override("font", _serif)
	entry.add_theme_color_override("font_color", WARM if role in ["reply", "next"] else MUTED)
	entry.add_theme_color_override("font_hover_color", IVORY)
	entry.add_theme_color_override("font_focus_color", IVORY)
	entry.add_theme_color_override("font_pressed_color", IVORY)
	entry.add_theme_color_override("font_disabled_color", Color("88745c"))
	entry.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	entry.pressed.connect(func():
		if buttons.get(key) == entry:
			action_requested.emit(key))
	entry.focus_entered.connect(func(): focus_changed.emit(key))
	_button_roles[entry] = role
	parent.add_child(entry)
	entry.draw.connect(_draw_button_mark.bind(entry, role))
	return entry


func _action_size(entry: Button, normal_px: int, height: int, respect_large := true) -> void:
	var role: String = _button_roles[entry]
	var px := maxi(11, roundi((normal_px + (4 if _large and respect_large else 0)) * _unit))
	entry.add_theme_font_size_override("font_size", px)
	var normal_color := Color("282019") if role == "reply" else Color.TRANSPARENT
	var normal_border := Color("79634c") if role == "reply" else Color.TRANSPARENT
	var boxes := {"normal": _box(normal_color, normal_border), "hover": _box(Color("37271ec9"), Color("a18263")),
		"pressed": _box(Color("4b3226"), Color("c49b74")), "focus": _box(Color.TRANSPARENT, FOCUS_EDGE, 2),
		"disabled": _box(Color.TRANSPARENT, Color.TRANSPARENT)}
	var left := 16.0 if role in ["reply", "next"] else (30.0 if role == "previous" else 32.0)
	var right := 31.0 if role == "next" else (16.0 if role == "reply" else 9.0)
	for state: String in boxes:
		var box: StyleBoxFlat = boxes[state]
		box.content_margin_left = left * _unit
		box.content_margin_right = right * _unit
		box.content_margin_top = 3.0 * _unit
		box.content_margin_bottom = 3.0 * _unit
		entry.add_theme_stylebox_override(state, box)
	entry.custom_minimum_size.y = height * _unit
	entry.queue_redraw()


func _action_width(entry: Button) -> float:
	return ceilf(entry.get_combined_minimum_size().x)


func _draw_button_mark(entry: Button, role: String) -> void:
	var mark := WARM if entry.has_focus() or entry.is_hovered() else MUTED
	var mid := entry.size.y * 0.5
	var center := Vector2(17.0 * _unit, mid)
	match role:
		"record":
			var book := Rect2(center - Vector2(7.0, 9.0) * _unit, Vector2(13.0, 17.0) * _unit)
			entry.draw_rect(book, mark, false, maxf(1.0, 1.2 * _unit))
			for y in [-4.0, 0.0, 4.0]:
				entry.draw_line(center + Vector2(-4.0, y) * _unit, center + Vector2(3.0, y) * _unit,
					mark, maxf(0.7, _unit), true)
		"skip":
			_triangle(entry, center - Vector2(4.0 * _unit, 0.0), 5.7 * _unit, mark)
			_triangle(entry, center + Vector2(4.0 * _unit, 0.0), 5.7 * _unit, mark)
		"back":
			entry.draw_polyline(PackedVector2Array([center + Vector2(2, -5) * _unit,
				center + Vector2(-4, 0) * _unit, center + Vector2(2, 5) * _unit]), mark, maxf(1.0, 1.5 * _unit), true)
		"settings":
			entry.draw_arc(center, 6.4 * _unit, 0.0, TAU, 20, mark, maxf(1.0, 2.5 * _unit), true)
			for index in 8:
				var ray := Vector2.from_angle(TAU * index / 8.0)
				entry.draw_line(center + ray * (6.4 * _unit), center + ray * (9.5 * _unit),
					mark, maxf(1.0, 2.8 * _unit), true)
		"next":
			_triangle(entry, Vector2(entry.size.x - 16.0 * _unit, mid), 6.7 * _unit, Color("db8d67"))
		"previous":
			var px := entry.get_theme_font_size("font_size")
			var extent := Vector2(_key_width("←", px), 21.0 * _unit)
			_draw_key(entry, "←", Rect2(Vector2(3.0 * _unit, mid - extent.y * 0.5), extent), px,
				Color("88745c") if entry.disabled else mark)


func _triangle(surface: Control, center: Vector2, radius: float, color: Color) -> void:
	surface.draw_colored_polygon(PackedVector2Array([center + Vector2(-radius * 0.57, -radius),
		center + Vector2(radius * 0.69, 0.0), center + Vector2(-radius * 0.57, radius)]), color)


func _label(parent: Control, value: String, ink: Color, wrap := false) -> Label:
	var label := Label.new()
	label.text = value
	label.mouse_filter = MOUSE_FILTER_IGNORE
	label.add_theme_font_override("font", _serif)
	label.add_theme_color_override("font_color", ink)
	label.add_theme_color_override("font_shadow_color", Color("060403b0"))
	label.add_theme_constant_override("shadow_offset_y", 2)
	if wrap:
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	else:
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	parent.add_child(label)
	return label


func _ink_label(parent: Control, value: String, top: Color, bottom: Color, wrap := false) -> Label:
	var label := _label(parent, value, Color.WHITE, wrap)
	var ink := ShaderMaterial.new()
	ink.shader = INK_SHADER
	ink.set_shader_parameter("ink_top", top)
	ink.set_shader_parameter("ink_bottom", bottom)
	label.material = ink
	return label


func _label_size(label: Label, design_px: int) -> int:
	var px := maxi(11, roundi(design_px * _unit))
	var line_spacing := roundi(3.0 * _unit)
	label.add_theme_font_size_override("font_size", px)
	label.add_theme_constant_override("line_spacing", line_spacing)
	if label.material is ShaderMaterial:
		var ink := label.material as ShaderMaterial
		ink.set_shader_parameter("line_height", _serif.get_height(px))
		ink.set_shader_parameter("line_spacing", line_spacing)
	return px


func _scroll(parent: Control) -> ScrollContainer:
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	var bar := scroll.get_v_scroll_bar()
	bar.add_theme_stylebox_override("scroll", _box(Color("211b15"), Color.TRANSPARENT))
	bar.add_theme_stylebox_override("grabber", _box(Color("6e5a47"), Color.TRANSPARENT, 0, 2))
	bar.add_theme_stylebox_override("grabber_highlight", _box(Color("9d7b59"), Color.TRANSPARENT, 0, 2))
	bar.add_theme_stylebox_override("grabber_pressed", _box(Color("b88e69"), Color.TRANSPARENT, 0, 2))
	bar.custom_minimum_size.x = 7.0
	parent.add_child(scroll)
	return scroll


func _layer(parent: Control, modal := false) -> Control:
	var layer := Control.new()
	layer.mouse_filter = MOUSE_FILTER_STOP if modal else MOUSE_FILTER_IGNORE
	parent.add_child(layer)
	layer.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	return layer


func _fill(parent: Control, color: Color) -> void:
	var block := ColorRect.new()
	block.mouse_filter = MOUSE_FILTER_IGNORE
	block.color = color
	parent.add_child(block)
	block.set_anchors_and_offsets_preset(PRESET_FULL_RECT)


func _gradient_rect(parent: Control, direction: Vector2, stops: PackedFloat32Array,
		colors: PackedColorArray) -> TextureRect:
	var gradient := Gradient.new()
	gradient.offsets = stops
	gradient.colors = colors
	var texture := GradientTexture2D.new()
	texture.width = 2
	texture.height = 256
	texture.gradient = gradient
	texture.fill_from = Vector2.ZERO
	texture.fill_to = direction
	var quad := TextureRect.new()
	quad.mouse_filter = MOUSE_FILTER_IGNORE
	quad.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	quad.texture = texture
	parent.add_child(quad)
	return quad


func _place(control: Control, box: Rect2) -> void:
	control.position = box.position
	control.size = box.size


func _box(fill: Color, edge: Color, border := 1, radius := 3) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = edge
	style.set_border_width_all(border)
	style.set_corner_radius_all(radius)
	return style
