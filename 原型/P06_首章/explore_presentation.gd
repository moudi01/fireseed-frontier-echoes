extends Control

signal action_requested(key: String)
signal route_requested(site: String)
signal guide_action(action: String)

const StageGeometry := preload("res://shield_stage.gd")
const SHADE := preload("res://town_hud_shade.gdshader")
const INK := preload("res://dialogue_ink.gdshader")
const GOLD := Color("e6c599")
const PAPER := Color("f2e5cd")
const MUTED := Color("bca98a")
const OUTLINE := Color("100d09de")
const MAP_CLEARED := Color("8fb6ae")
const CONTACT_DOCK_RATIO := 0.39

var world: Control
var drawer: Control
var narrative_slot: PanelContainer
var notice_slot: PanelContainer
var buttons := {}

var _serif: Font
var _sans: Font
var _header: ColorRect
var _location: Label
var _resources: Label
var _materials: Label
var _footer_backplate: Panel
var _footer: Label
var _menu: HBoxContainer
var _goal: Button
var _mini: Control
var _small_map: Control
var _map_toggle: Button
var _collapse: Button
var _blocker: ColorRect
var _panel: Panel
var _sheet: ColorRect
var _panel_title: Label
var _panel_meta: Label
var _panel_rule: ColorRect
var _close: Button
var _map_body: Control
var _map_art: Texture2D
var _map_art_pending := ""
var _map_art_cache: Dictionary = {}
var _map_art_path := ""


var _map: Dictionary = {}
var _route: Dictionary = {}
var _map_sites := {}
var _map_hover := ""
var _map_down := ""
var _modal := ""
var _busy := false
var _event_active := false
var _large := false
var _reduced := false
var _folded := false
var _unit := 1.0
var _drawer_tween: Tween
var _drawer_progress := 0.0
var _body_height := 0.0
var _body_width := 0.0
var _contact := false
var _closing_panel := ""
var _radar_center := Vector2.INF
var _toast_label: Label
var _toast_tween: Tween
var _toast_source := ""
var _guide_card: Panel
var _guide_speaker: Label
var _guide_body: Label
var _guide_ack: Button
var _guide_skip: Button
var _guide_step := ""
var _guide_highlight_map := false
var _guide_tween: Tween
var _map_highlight_style: StyleBoxFlat


func _request_map_art(path: String) -> void:
	_map_art_path = path
	if _map_art_pending == path and not path.is_empty():
		return
	if not _map_art_pending.is_empty():
		# Retire the previous request before replacing it; keep its result cached.
		return
	if path.is_empty() or not ResourceLoader.exists(path):
		_map_art = null
	elif _map_art_cache.has(path):
		_map_art = _map_art_cache[path]
	elif DisplayServer.get_name() == "headless":
		_map_art = load(path) as Texture2D
	elif ResourceLoader.load_threaded_request(path, "Texture2D") == OK:
		_map_art_pending = path
		if not get_tree().process_frame.is_connected(_poll_map_art):
			get_tree().process_frame.connect(_poll_map_art)


func _poll_map_art() -> void:
	var status := ResourceLoader.load_threaded_get_status(_map_art_pending)
	if status == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		return
	var path := _map_art_pending
	var texture := ResourceLoader.load_threaded_get(path) as Texture2D if status == ResourceLoader.THREAD_LOAD_LOADED else null
	_map_art_cache[path] = texture
	if path == _map_art_path:
		_map_art = texture
	_map_art_pending = ""
	get_tree().process_frame.disconnect(_poll_map_art)
	if path != _map_art_path:
		_request_map_art(_map_art_path)
	_small_map.queue_redraw()
	_map_body.queue_redraw()


func is_map_art_loading() -> bool:
	return not _map_art_pending.is_empty()


func compose(serif: Font, sans: Font) -> void:
	_serif = serif
	_sans = sans
	mouse_filter = MOUSE_FILTER_IGNORE
	world = _region(self)
	world.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_header = _wash(self, 0)
	_footer_backplate = Panel.new()
	_footer_backplate.mouse_filter = MOUSE_FILTER_IGNORE
	var footer_style := StyleBoxFlat.new()
	footer_style.bg_color = Color("150f0a99")
	footer_style.set_corner_radius_all(8)
	_footer_backplate.add_theme_stylebox_override("panel", footer_style)
	add_child(_footer_backplate)
	_footer_backplate.hide()
	_footer = _label(self, "WASD / 点击地面 移动    E 交互    M 路线图    Esc 菜单", MUTED)
	_footer.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_location = _label(self, "", Color.WHITE, true)
	var ink := ShaderMaterial.new()
	ink.shader = INK
	ink.set_shader_parameter("ink_top", Color("fff0d5"))
	ink.set_shader_parameter("ink_bottom", Color("c2a983"))
	_location.material = ink
	_resources = _label(self, "", PAPER)
	_materials = _label(self, "", MUTED)
	for label in [_resources, _materials]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_goal = _button(self, "explore-goal", "")
	_goal.alignment = HORIZONTAL_ALIGNMENT_LEFT
	for state: String in ["normal", "hover", "pressed", "focus", "disabled", "hover_pressed"]:
		var style := _goal.get_theme_stylebox(state).duplicate() as StyleBox
		style.set_content_margin(SIDE_LEFT, 14.0)
		style.set_content_margin(SIDE_RIGHT, 14.0)
		_goal.add_theme_stylebox_override(state, style)
	_goal.autowrap_mode = TextServer.AUTOWRAP_OFF
	_goal.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_menu = HBoxContainer.new()
	_menu.mouse_filter = MOUSE_FILTER_IGNORE
	_menu.add_theme_constant_override("separation", 6)
	add_child(_menu)
	for entry: Array in [["field-items", "道具"], ["explore-team", "队伍"], ["explore-log", "日志"],
			["settings", "设置"], ["explore-menu", "菜单"]]:
		var action := _button(_menu, entry[0], entry[1])
		action.custom_minimum_size.x = 86.0 if entry[0] == "field-items" else 48.0

	_mini = _region(self)
	var small_plate := Panel.new()
	small_plate.mouse_filter = MOUSE_FILTER_IGNORE
	small_plate.add_theme_stylebox_override("panel", _plate(Color("19140fea"), Color("8d6d44")))
	_mini.add_child(small_plate)
	small_plate.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_small_map = _region(_mini)
	_small_map.clip_contents = true
	_small_map.draw.connect(_paint_atlas.bind(_small_map, false))
	_small_map.resized.connect(_small_map.queue_redraw)
	_map_toggle = _button(_mini, "explore-map", "[M] 展开")
	_collapse = Button.new()
	_collapse.theme_type_variation = &"TownQuick"
	_collapse.text = "−"
	_collapse.tooltip_text = "折叠小地图"
	_collapse.focus_mode = FOCUS_NONE
	_collapse.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	_collapse.pressed.connect(_toggle_small_map)
	_mini.add_child(_collapse)

	_blocker = ColorRect.new()
	_blocker.color = Color("0e0b07a3")
	_blocker.mouse_filter = MOUSE_FILTER_STOP
	add_child(_blocker)
	_blocker.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_blocker.gui_input.connect(_close_on_backdrop)
	_blocker.hide()
	_panel = Panel.new()
	_panel.mouse_filter = MOUSE_FILTER_STOP
	_panel.clip_contents = true
	_panel.add_theme_stylebox_override("panel", _plate(Color("1d160e"), Color("795e3d")))
	add_child(_panel)
	_sheet = _wash(_panel, 2)
	_sheet.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_panel_title = _label(_panel, "", GOLD, true)
	_panel_meta = _label(_panel, "", PAPER)
	_panel_meta.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_panel_meta.hide()
	_panel_rule = ColorRect.new()
	_panel_rule.color = Color("b18b566b")
	_panel_rule.mouse_filter = MOUSE_FILTER_IGNORE
	_panel.add_child(_panel_rule)
	_close = _button(_panel, "explore-close", "×")
	drawer = _region(_panel)
	drawer.clip_contents = true
	drawer.hide()
	_map_body = _region(_panel)
	_map_body.hide()
	_map_body.mouse_filter = MOUSE_FILTER_STOP
	_map_body.draw.connect(_paint_atlas.bind(_map_body, true))
	_map_body.resized.connect(_map_body.queue_redraw)
	_map_body.gui_input.connect(_map_input)
	_map_body.mouse_exited.connect(_clear_map_hover)
	narrative_slot = _floating_slot()
	notice_slot = _floating_slot()
	_toast_label = _label(notice_slot, "", PAPER)
	_toast_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_toast_label.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	_toast_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_build_guide_card()
	narrative_slot.minimum_size_changed.connect(_layout_docks, CONNECT_DEFERRED)
	notice_slot.minimum_size_changed.connect(_layout_docks, CONNECT_DEFERRED)
	resized.connect(_layout)
	_layout()
	_apply_panel(0.0)


func _build_guide_card() -> void:
	_guide_card = Panel.new()
	_guide_card.mouse_filter = MOUSE_FILTER_PASS
	var plate := _plate(Color("221912f2"), Color("c69a5c"))
	plate.border_width_left = 4
	_guide_card.add_theme_stylebox_override("panel", plate)
	add_child(_guide_card)
	var stack := VBoxContainer.new()
	stack.mouse_filter = MOUSE_FILTER_IGNORE
	stack.add_theme_constant_override("separation", 6)
	_guide_card.add_child(stack)
	stack.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	stack.offset_left = 15.0
	stack.offset_right = -14.0
	stack.offset_top = 10.0
	stack.offset_bottom = -10.0
	var top := HBoxContainer.new()
	top.mouse_filter = MOUSE_FILTER_IGNORE
	top.add_theme_constant_override("separation", 8)
	stack.add_child(top)
	_guide_speaker = _label(top, "", Color("e8c488"), true)
	_guide_speaker.size_flags_horizontal = SIZE_EXPAND_FILL
	_guide_ack = Button.new()
	_guide_ack.text = "知道了"
	_guide_ack.theme_type_variation = &"TownQuick"
	_guide_ack.focus_mode = FOCUS_NONE
	_guide_ack.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	_guide_ack.add_theme_font_override("font", _sans)
	_guide_ack.pressed.connect(guide_action.emit.bind("ack"))
	top.add_child(_guide_ack)
	_guide_skip = Button.new()
	_guide_skip.text = "跳过远征引导"
	_guide_skip.theme_type_variation = &"TownPill"
	_guide_skip.focus_mode = FOCUS_NONE
	_guide_skip.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	_guide_skip.add_theme_font_override("font", _sans)
	_guide_skip.modulate = Color("d8cab8")
	_guide_skip.pressed.connect(guide_action.emit.bind("skip"))
	top.add_child(_guide_skip)
	_guide_body = _label(stack, "", PAPER)
	_guide_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_guide_body.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	_guide_body.add_theme_constant_override("line_spacing", 3)
	_guide_card.hide()
	_map_highlight_style = StyleBoxFlat.new()
	_map_highlight_style.bg_color = Color("3b2a17f2")
	_map_highlight_style.border_color = Color("f2c26c")
	_map_highlight_style.set_border_width_all(2)
	_map_highlight_style.set_corner_radius_all(4)


func _region(parent: Control) -> Control:
	var node := Control.new()
	node.mouse_filter = MOUSE_FILTER_IGNORE
	parent.add_child(node)
	return node


func _wash(parent: Control, mode: int) -> ColorRect:
	var rect := ColorRect.new()
	rect.mouse_filter = MOUSE_FILTER_IGNORE
	var surface := ShaderMaterial.new()
	surface.shader = SHADE
	surface.set_shader_parameter("wash", mode)
	rect.material = surface
	parent.add_child(rect)
	return rect


func _floating_slot() -> PanelContainer:
	var slot := PanelContainer.new()
	slot.mouse_filter = MOUSE_FILTER_IGNORE
	var style := _plate(Color("1d1510ed"), Color("806342"))
	for edge in [SIDE_LEFT, SIDE_RIGHT]:
		style.set_content_margin(edge, 14.0)
	for edge in [SIDE_TOP, SIDE_BOTTOM]:
		style.set_content_margin(edge, 8.0)
	slot.add_theme_stylebox_override("panel", style)
	add_child(slot)
	slot.hide()
	return slot


func _plate(fill: Color, trim: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = trim
	style.set_border_width_all(1)
	style.set_corner_radius_all(5)
	style.shadow_size = 7
	style.shadow_color = Color("0b0806a3")
	return style


func _label(parent: Control, text: String, ink: Color, heading := false) -> Label:
	var entry := Label.new()
	entry.text = text
	entry.mouse_filter = MOUSE_FILTER_IGNORE
	entry.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	entry.add_theme_font_override("font", _serif if heading else _sans)
	entry.add_theme_color_override("font_color", ink)
	entry.add_theme_color_override("font_outline_color", OUTLINE)
	entry.add_theme_constant_override("outline_size", 2)
	entry.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	parent.add_child(entry)
	return entry


func _button(parent: Control, key: String, text: String) -> Button:
	var entry := Button.new()
	entry.theme_type_variation = &"TownQuick"
	entry.text = text
	entry.add_theme_font_override("font", _sans)
	entry.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	entry.pressed.connect(action_requested.emit.bind(key))
	parent.add_child(entry)
	buttons[key] = entry
	return entry


func present(header: Dictionary, field: Dictionary, route: Dictionary, art_path: String,
		large: bool, reduced: bool, busy: bool) -> void:
	_location.text = header.location
	_goal.text = header.goal
	_goal.tooltip_text = header.goal
	_resources.text = header.resources
	_materials.text = header.materials
	buttons["field-items"].text = header.items
	_contact = route.get("contact_pending", false)
	_panel_meta.text = str(header.get("battle_cost", ""))
	_footer.text = "点击士兵 检视    拖动 调整阵位    Esc 菜单" if _contact else (
		"WASD / 点击地面 移动    E 交互    M 路线图    Esc 菜单")
	_footer.add_theme_color_override("font_color", PAPER if _contact else MUTED)
	_footer.add_theme_color_override("font_outline_color", Color("100a06") if _contact else OUTLINE)
	_footer.add_theme_constant_override("outline_size", 3 if _contact else 2)
	_footer.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if _contact else HORIZONTAL_ALIGNMENT_RIGHT
	_footer_backplate.visible = _contact and not _event_active
	_goal.mouse_filter = MOUSE_FILTER_IGNORE if _contact else MOUSE_FILTER_STOP
	_goal.focus_mode = FOCUS_NONE if _contact else FOCUS_ALL
	_goal.mouse_default_cursor_shape = CURSOR_ARROW if _contact else CURSOR_POINTING_HAND
	for key: String in ["field-items", "explore-team", "explore-log"]:
		buttons[key].visible = not _contact
	_large = large
	_reduced = reduced
	_busy = busy
	_map = field
	_route = route
	if art_path != (_map_art.resource_path if _map_art != null else ""):
		_request_map_art(art_path)
	for key: String in buttons:
		var button: Button = buttons[key]
		button.disabled = _busy
		button.add_theme_font_size_override("font_size", 17 if large else 15)
	_layout()
	_small_map.queue_redraw()
	_map_body.queue_redraw()


func show_panel(mode: String, title: String, immediate := false, body_height := 0.0, body_width := 0.0) -> void:
	_panel_title.text = title
	var width_changed := not is_equal_approx(_body_width, body_width)
	_body_width = body_width
	resize_content(body_height)
	if width_changed:
		_apply_panel(_drawer_progress)
	if mode == _modal and not immediate:
		return
	_closing_panel = _modal
	_modal = mode
	_map_sites.clear()
	_mini.visible = not _event_active and not _contact and mode not in ["map", "items", "team", "log"]
	if not mode.is_empty():
		hide_toast()
	_clear_map_hover()
	_blocker.visible = not mode.is_empty() and mode != "contact"
	drawer.visible = not mode.is_empty() and mode != "map"
	_map_body.visible = mode == "map"
	if mode != "":
		_panel.show()
	if is_instance_valid(_drawer_tween):
		_drawer_tween.kill()
	var target := 0.0 if mode.is_empty() else 1.0
	if immediate or _reduced or is_equal_approx(target, _drawer_progress):
		_apply_panel(target)
	else:
		_drawer_tween = create_tween()
		_drawer_tween.tween_method(_apply_panel, _drawer_progress, target, 0.15).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_small_map.queue_redraw()


func resize_content(height: float) -> void:
	if not is_equal_approx(height, _body_height):
		_body_height = height
		_apply_panel(_drawer_progress)


func set_event_active(active: bool) -> void:
	if _event_active == active:
		return
	_event_active = active
	for control: Control in [_location, _goal, _resources, _materials, _menu, _footer]:
		control.visible = not active
	_mini.visible = not active and not _contact and _modal not in ["map", "items", "team", "log"]
	_footer_backplate.visible = not active and _contact
	if active:
		hide_toast()
		if _guide_card != null:
			_guide_card.hide()


func show_docks(narrative: bool) -> void:
	narrative_slot.visible = narrative and not _contact
	_layout_docks()


func present_toast(message: String) -> void:
	var clean := message.strip_edges()
	if clean == _toast_source:
		return
	_toast_source = clean
	hide_toast()
	if clean.is_empty():
		return
	_toast_label.text = clean
	notice_slot.modulate.a = 1.0
	notice_slot.show()
	_layout_docks()
	_toast_tween = create_tween()
	_toast_tween.tween_interval(3.0)
	if not _reduced:
		_toast_tween.tween_property(notice_slot, "modulate:a", 0.0, 0.25)
	_toast_tween.tween_callback(notice_slot.hide)


func present_guide(step_id: String, speaker: String, body: String, show_ack := false, highlight_map := false) -> void:
	if _guide_card == null:
		return
	var changed := step_id != _guide_step
	_guide_step = step_id
	_guide_highlight_map = highlight_map and not step_id.is_empty()
	if _guide_highlight_map:
		_map_toggle.add_theme_stylebox_override("normal", _map_highlight_style)
	else:
		_map_toggle.remove_theme_stylebox_override("normal")
	if step_id.is_empty() or _event_active:
		if is_instance_valid(_guide_tween):
			_guide_tween.kill()
		_guide_card.hide()
		return
	_guide_speaker.text = "◆  " + speaker
	_guide_body.text = body
	_guide_ack.visible = show_ack
	_guide_card.show()
	_layout_guide_card()
	if changed and not _reduced:
		if is_instance_valid(_guide_tween):
			_guide_tween.kill()
		_guide_card.modulate.a = 0.0
		_guide_tween = create_tween()
		_guide_tween.tween_property(_guide_card, "modulate:a", 1.0, 0.16).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	else:
		_guide_card.modulate.a = 1.0


func _layout_guide_card() -> void:
	if _guide_card == null or not _guide_card.visible or size.x < 2.0:
		return
	var left := 27.0 * _unit
	var max_span := (size.x * (1.0 - CONTACT_DOCK_RATIO) - left * 2.0) if _contact else (size.x - left * 2.0 - 250.0 * _unit)
	var width := clampf((600.0 if _large else 520.0) * _unit, 280.0, maxf(280.0, max_span))
	var speaker_px := maxi(13, roundi((19.0 if _large else 16.0) * _unit))
	var body_px := maxi(13, roundi((19.0 if _large else 15.0) * _unit))
	var btn_px := maxi(12, roundi((15.0 if _large else 13.0) * _unit))
	_guide_speaker.add_theme_font_size_override("font_size", speaker_px)
	_guide_body.add_theme_font_size_override("font_size", body_px)
	for btn: Button in [_guide_ack, _guide_skip]:
		btn.add_theme_font_size_override("font_size", btn_px)
		btn.custom_minimum_size.y = maxf(26.0, roundf((32.0 if _large else 27.0) * _unit))
	var inner_w := maxf(180.0, width - 32.0)
	var text_h := _sans.get_multiline_string_size(_guide_body.text, HORIZONTAL_ALIGNMENT_LEFT, inner_w, body_px,
		-1, TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE).y
	var header_h := maxf(_serif.get_height(speaker_px), _guide_skip.custom_minimum_size.y)
	var height := ceilf(header_h + text_h + 30.0)
	var bottom_pad := (64.0 if _contact else 54.0) * _unit
	var top_y := clampf(size.y - height - bottom_pad, 16.0, maxf(16.0, size.y - height - 16.0))
	_place(_guide_card, Rect2(left, top_y, width, height))


func hide_toast() -> void:
	if is_instance_valid(_toast_tween):
		_toast_tween.kill()
	_toast_tween = null
	notice_slot.hide()


func follow_commander(position: Vector2) -> void:
	_radar_center = position
	if _small_map.is_visible_in_tree():
		_small_map.queue_redraw()
	if _map_body.is_visible_in_tree():
		_map_body.queue_redraw()


func _toggle_small_map() -> void:
	_folded = not _folded
	_small_map.visible = not _folded
	_collapse.text = "+" if _folded else "−"
	_collapse.tooltip_text = "展开小地图" if _folded else "折叠小地图"
	_layout()


func _close_on_backdrop(event: InputEvent) -> void:
	if event is InputEventMouseButton and not event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		action_requested.emit("explore-close")


func _clear_map_hover() -> void:
	_map_hover = ""
	_map_down = ""
	_map_body.queue_redraw()


func _layout() -> void:
	if world == null or size.x < 2.0:
		return
	_unit = clampf(minf(size.x / 1280.0, size.y / 760.0), 0.55, 1.4)
	var edge := 27.0 * _unit
	var top := 21.0 * _unit
	var title_px := roundi((35.0 if _large else 30.0) * _unit)
	var normal_px := roundi((19.0 if _large else 16.0) * _unit)
	var menu_w := maxf((108.0 if _contact else 336.0) * _unit, _menu.get_combined_minimum_size().x)
	_header.size = Vector2(size.x, 172.0 * _unit)
	_location.add_theme_font_size_override("font_size", title_px)
	_location.material.set_shader_parameter("line_height", _serif.get_height(title_px))
	_place(_location, Rect2(edge, top - 4.0, size.x * 0.43, 50.0 * _unit))
	var goal_px := _goal.get_theme_font_size("font_size")
	var goal_text := _sans.get_string_size(_goal.text, HORIZONTAL_ALIGNMENT_LEFT, -1, goal_px).x
	_place(_goal, Rect2(edge, top + 53.0 * _unit, minf(ceilf(goal_text) + 28.0, size.x * 0.34), 35.0 * _unit))
	_place(_menu, Rect2(size.x - edge - menu_w, top, menu_w, 33.0 * _unit))
	_menu.alignment = BoxContainer.ALIGNMENT_END
	var resource_left := size.x * 0.34
	var resource_end := size.x * 0.66 if _contact else _menu.position.x - 9.0 * _unit
	var resource_width := maxf(200.0 * _unit, resource_end - resource_left)
	_resources.add_theme_font_size_override("font_size", normal_px)
	_materials.add_theme_font_size_override("font_size", maxi(11, normal_px - 2))
	_place(_resources, Rect2(resource_left, top, resource_width, 25.0 * _unit))
	_place(_materials, Rect2(resource_left, top + 25.0 * _unit, resource_width, 23.0 * _unit))
	_materials.tooltip_text = _materials.text
	_footer.add_theme_font_size_override("font_size", normal_px)
	if _contact:
		var padding := roundf(12.0 * _unit)
		var measured := _sans.get_string_size(_footer.text, HORIZONTAL_ALIGNMENT_LEFT, -1, normal_px).x
		var field_width := size.x * (1.0 - CONTACT_DOCK_RATIO)
		var max_width := maxf(field_width - edge * 2.0 - padding * 2.0, 0.0)
		var text_box := Rect2(edge + padding, size.y - 45.0 * _unit, minf(ceilf(measured) + 2.0, max_width), 25.0 * _unit)
		_place(_footer_backplate, text_box.grow_individual(padding, 3.0 * _unit, padding, 3.0 * _unit))
		_place(_footer, text_box)
	else:
		_place(_footer, Rect2(edge, size.y - 45.0 * _unit, size.x - edge * 2.0, 25.0 * _unit))
	_mini.visible = not _event_active and not _contact and _modal not in ["map", "items", "team", "log"]
	var map_extent := Vector2(226.0, 164.0 if not _folded else 31.0) * _unit
	_place(_mini, Rect2(Vector2(size.x - edge - map_extent.x, top + 45.0 * _unit), map_extent))
	_place(_small_map, Rect2(Vector2(5.0, 5.0) * _unit, Vector2(216.0, 128.0) * _unit))
	_place(_collapse, Rect2(6.0 * _unit, _mini.size.y - 28.0 * _unit, 30.0 * _unit, 23.0 * _unit))
	_place(_map_toggle, Rect2(_mini.size.x - 98.0 * _unit, _mini.size.y - 28.0 * _unit, 92.0 * _unit, 23.0 * _unit))
	_apply_panel(_drawer_progress)


func _apply_panel(amount: float) -> void:
	_drawer_progress = amount
	_panel.visible = not _modal.is_empty() or amount > 0.0
	_panel.modulate.a = amount
	var mode := _modal if not _modal.is_empty() else _closing_panel
	var contact := mode == "contact"
	var centered := mode not in ["items", "team", "log", "contact"]
	var top := 79.0 * _unit
	var content_height := clampf(_body_height + 87.0 * _unit, 145.0 * _unit, size.y * 0.86)
	var wanted_width := _body_width if _body_width > 0.0 else 548.0
	var extent := Vector2(minf(wanted_width * _unit, size.x * 0.68), content_height)
	var drift := (1.0 - amount) * (0.0 if _reduced else 24.0 * _unit)
	if mode == "map":
		extent = size * Vector2(0.78, 0.75)
	elif mode == "confirm":
		extent = size * Vector2(0.46, 0.36)
	elif contact:
		extent = Vector2(size.x * CONTACT_DOCK_RATIO, size.y - top)
	elif not centered:
		extent.y = size.y - 140.0 * _unit
	var base := (size - extent) * 0.5 + Vector2(0, drift) if centered else Vector2(size.x - extent.x + drift, top)
	_place(_panel, Rect2(base, extent))
	_sheet.material.set_shader_parameter("drawer_size", extent)
	_sheet.material.set_shader_parameter("crest_center", Vector2(extent.x * 0.5, 4.0))
	var title_px := maxi(16, roundi(24.0 * _unit))
	_panel_title.add_theme_font_size_override("font_size", title_px)
	_close.visible = not contact
	_panel_meta.visible = contact and not _panel_meta.text.is_empty()
	var right_reserve := 60.0 * _unit
	if contact:
		var meta_px := maxi(12, roundi((17.0 if _large else 15.0) * _unit))
		_panel_meta.add_theme_font_size_override("font_size", meta_px)
		var meta_width := ceilf(_sans.get_string_size(_panel_meta.text, HORIZONTAL_ALIGNMENT_LEFT, -1, meta_px).x)
		_place(_panel_meta, Rect2(extent.x - 22.0 * _unit - meta_width, 9.0 * _unit, meta_width, 36.0 * _unit))
		right_reserve = meta_width + 34.0 * _unit
	_place(_panel_title, Rect2(22.0 * _unit, 9.0 * _unit, extent.x - 22.0 * _unit - right_reserve, 36.0 * _unit))
	_place(_close, Rect2(extent.x - 48.0 * _unit, 11.0 * _unit, 33.0 * _unit, 32.0 * _unit))
	_place(_panel_rule, Rect2(20.0 * _unit, 49.0 * _unit, extent.x - 40.0 * _unit, 1.0))
	var body := Rect2(Vector2(12, 57) * _unit, extent - Vector2(24, 68) * _unit)
	_place(drawer, body)
	_place(_map_body, body)
	_layout_docks()


func _layout_docks() -> void:
	if narrative_slot == null:
		return
	var width := minf(size.x * 0.68, 920.0 * _unit)
	var center := size.x * 0.5
	if _panel.visible and _modal in ["items", "team", "log"]:
		width = minf(width, _panel.position.x - 36.0 * _unit)
		center = _panel.position.x * 0.5
	var bottom := size.y - 60.0 * _unit
	var left := 27.0 * _unit
	if narrative_slot.visible:
		var height := maxf(narrative_slot.get_combined_minimum_size().y, 36.0 * _unit)
		_place(narrative_slot, Rect2(center - width * 0.5, bottom - height, width, height))
	if notice_slot.visible:
		var px := maxi(13, roundi((18.0 if _large else 15.0) * _unit))
		var text := _toast_label.text
		var maximum := minf(480.0 * _unit, size.x - 2.0 * left)
		var toast_width := minf(maximum, ceilf(_sans.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x) + 36.0)
		_toast_label.add_theme_font_size_override("font_size", px)
		var copy_height := _sans.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_LEFT,
			maxf(20.0, toast_width - 32.0), px, -1,
			TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE).y
		var height := maxf(36.0, ceilf(copy_height) + 22.0)
		if narrative_slot.visible and left + toast_width + 12.0 > narrative_slot.position.x:
			bottom = narrative_slot.position.y - 10.0 * _unit
		_place(notice_slot, Rect2(left, bottom - height, toast_width, height))
	_layout_guide_card()


func _place(node: Control, box: Rect2) -> void:
	node.position = box.position.round()
	node.size = box.size.round()


func _paint_atlas(surface: Control, expanded: bool) -> void:
	var area := Rect2(Vector2.ZERO, surface.size)
	surface.draw_rect(area, Color("221e14"))
	if _map_art != null:
		surface.draw_texture_rect(_map_art, area, false, Color("e6cea0"))
		surface.draw_rect(area, Color("21190e42"))
	if not _map.has("position"):
		return
	var plot := area.grow(-maxf(9.0, surface.size.y * 0.06))
	var discovered: Array = _map.get("cells", [])
	var leader: Vector2 = _radar_center if _radar_center.is_finite() else _atlas_world(_map.position)
	var origin := plot.get_center()
	var center := leader
	# One axial step measures 5 to 7 pixels on the local radar.
	var zoom := 4.15 * _unit
	if expanded:
		var legend_reserve := (62.0 if _large else 48.0) * _unit
		plot.size.y -= legend_reserve
		var outline := plot.grow(-4.0)
		surface.draw_rect(outline, Color("ddbc8240"), false, 1.0)
		_draw_atlas_compass(surface, Vector2(area.end.x - 52.0, 52.0))
		var low := leader
		var high := leader
		for row: Dictionary in discovered:
			var point := StageGeometry.project_axial(row.q, row.r)
			low = low.min(point)
			high = high.max(point)
		var span := high - low + Vector2(5.6, 4.6)
		zoom = clampf(minf((plot.size.x - 54.0) / span.x, (plot.size.y - 30.0) / span.y), 0.55, 15.0)
		center = (low + high) * 0.5
		origin = plot.get_center()
	var to_plot := func(cell: Array) -> Vector2:
		return origin + (_atlas_world(cell) - center) * zoom
	var hex := PackedVector2Array()
	for index in 6:
		var angle := TAU * (float(index) / 6.0 + 0.25)
		hex.append(StageGeometry.project_ground(Vector2(cos(angle), sin(angle)), true) * zoom * 1.02)
	for row: Dictionary in discovered:
		var at := origin + (StageGeometry.project_axial(row.q, row.r) - center) * zoom
		if not area.grow(zoom).has_point(at):
			continue
		var tint := Color("c1a575a2") if row.visible else Color("a48a5a6b")
		if not row.walkable:
			tint = Color("7c856452") if row.visible else Color("5d6b5232")
		elif row.terrain_id == "SHALLOW_WATER":
			tint = Color("6e9a9c99") if row.visible else Color("65828e64")
		surface.draw_set_transform(at)
		surface.draw_colored_polygon(hex, tint)
	surface.draw_set_transform(Vector2.ZERO)
	var marks := {}
	for entry: Dictionary in _map.get("objects", []):
		if not entry.has("command"):
			var point: Vector2 = to_plot.call(entry.position)
			if expanded or plot.has_point(point):
				marks[entry.id] = point
	var links: Array[PackedVector2Array] = []
	var occupied: Array[Rect2] = []
	if expanded:
		for link: Array in _route.get("links", []):
			if marks.has(link[0]) and marks.has(link[1]):
				var segment := PackedVector2Array([marks[link[0]], marks[link[1]]])
				links.append(segment)
				surface.draw_dashed_line(segment[0], segment[1], Color("b5a07a66"), 1.0, 5.0, false, true)
		_map_sites.clear()
		occupied.append(Rect2(area.end.x - 84.0, 28.0, 70.0, 55.0))
		for point: Vector2 in marks.values():
			occupied.append(Rect2(point - Vector2(11, 11), Vector2(22, 22)))
	for entry: Dictionary in _map.get("objects", []):
		if not marks.has(entry.id):
			continue
		var at: Vector2 = marks[entry.id]
		var shortcut: bool = not _busy and _route.get("map_actions", {}).get(entry.id) == "move"
		var site_type := resolve_site_type(entry, _route)
		var state_info := resolve_site_state(entry, _route)
		var state := str(state_info.get("state", "pending"))
		var tag := str(state_info.get("tag", ""))
		var highlight := bool(state_info.get("highlight", false))
		draw_site_icon(surface, at, 7.6 if expanded else 4.7, site_type, state, highlight)
		if expanded:
			var name: String = _route.get("site_names", {}).get(entry.id, entry.name)
			if state in ["done", "partial"] and not tag.is_empty():
				name += " · " + tag
			elif state == "utility" and not tag.is_empty():
				name += " · " + tag
			var pixels := maxi(12, roundi((17.0 if _large else 14.0) * _unit))
			var measured := _sans.get_string_size(name, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels)
			var below: bool = entry.id == "B_SUPPORT" or _is_atlas_lower_branch(at, links)
			var hitbox := _atlas_label_box(at, Vector2(ceilf(measured.x) + 12.0, ceilf(measured.y) + 6.0),
				plot, below, occupied, links)
			occupied.append(hitbox)
			var hovered: bool = shortcut and _map_hover == entry.id
			var box_bg := Color("271c12e6")
			var box_border := Color("b48c57")
			var text_ink := Color("f5e6cc")
			match state:
				"done":
					box_bg = Color("17130fd6")
					box_border = Color("526d68")
					text_ink = MAP_CLEARED.lightened(0.12)
				"partial":
					box_bg = Color("2c2012ee")
					box_border = Color("e8ac54")
					text_ink = Color("ffd98f")
				"utility":
					if highlight:
						box_bg = Color("322312ee")
						box_border = Color("e8bf6e")
						text_ink = Color("ffe6ad")
					else:
						box_bg = Color("221a12df")
						box_border = Color("7b654c")
						text_ink = PAPER
			if hovered:
				box_bg = Color("594125f2")
				box_border = Color("e8bc7e")
				text_ink = PAPER
			surface.draw_rect(hitbox, box_bg)
			surface.draw_rect(hitbox, box_border, false, 1.2 if hovered or highlight or state == "partial" else 1.0)
			var baseline := (hitbox.position + Vector2(6.0, 3.0 + _sans.get_ascent(pixels))).round()
			surface.draw_string(_sans, baseline, name, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels, text_ink)
			if shortcut:
				_map_sites[entry.id] = [hitbox, Rect2(at - Vector2(12, 12), Vector2(24, 24))]
	var player := origin + (leader - center) * zoom
	surface.draw_circle(player, 12.0 if expanded else 7.5, Color("e9a45e45"), true, -1.0, true)
	surface.draw_circle(player, 4.5 if expanded else 3.0, Color("ffe2a3"), true, -1.0, true)
	if expanded:
		_draw_atlas_legend(surface, Rect2(14.0, plot.end.y + 6.0, area.size.x - 28.0, area.end.y - plot.end.y - 10.0))


static func resolve_site_type(entry: Dictionary, route: Dictionary) -> String:
	var direct := str(entry.get("site_type", ""))
	if not direct.is_empty():
		return direct
	var id := str(entry.get("id", ""))
	var meta: Variant = route.get("site_meta", {}).get(id)
	if meta is Dictionary and not str(meta.get("site_type", "")).is_empty():
		return str(meta.get("site_type", ""))
	if entry.has("command"):
		return "observe"
	if id in ["I", "X"]:
		return "portal"
	if str(entry.get("kind", "")) == "enemy" or id in ["A", "G", "B1", "B2"]:
		return "combat"
	if id == "B_MATERIAL":
		return "supply"
	if id in ["B_SUPPORT", "S"]:
		return "support"
	if id == "C":
		return "rest"
	return "observe"


static func resolve_site_state(entry: Dictionary, route: Dictionary) -> Dictionary:
	var id := str(entry.get("id", ""))
	var states: Dictionary = route.get("site_states", {})
	if states.has(id) and states[id] is Dictionary:
		return states[id]
	var cleared: Array = route.get("cleared", [])
	if id in ["I", "X"]:
		var ready: bool = id == "X" and cleared.has("G") and (route.get("observed", false) or cleared.size() >= 2)
		return {"state": "utility", "tag": "可归城" if ready else "", "highlight": ready}
	if cleared.has(id):
		return {"state": "done", "tag": "已清"}
	if id == "D" and route.get("observed", false):
		return {"state": "done", "tag": "已记录"}
	return {"state": "pending", "tag": ""}


static func _site_type_color(site_type: String, highlight := false) -> Color:
	match site_type:
		"combat": return Color("d96f52")
		"supply": return Color("e5b96f")
		"support": return Color("ebd39b")
		"rest": return Color("df9e57")
		"observe": return Color("e6c88a")
		"portal": return Color("ffd682") if highlight else Color("f2e5cd")
	return GOLD


static func draw_site_icon(surface: CanvasItem, at: Vector2, radius: float, site_type: String,
		status := "pending", highlight := false) -> void:
	var done := status == "done"
	var partial := status == "partial"
	var fill := _site_type_color(site_type, highlight)
	if done:
		fill = Color(MAP_CLEARED, 0.78)
	elif partial:
		fill = Color(MAP_CLEARED, 0.90)
	var rim := Color("f0cf96") if site_type == "combat" and not done else (
		Color("ffe2a3") if highlight or partial else Color("2a1e13"))
	var r := radius
	match site_type:
		"combat":
			var outer := PackedVector2Array([
				at + Vector2(0.0, -r * 1.20), at + Vector2(r * 1.12, 0.0),
				at + Vector2(0.0, r * 1.20), at + Vector2(-r * 1.12, 0.0),
			])
			surface.draw_colored_polygon(outer, OUTLINE)
			var body := PackedVector2Array([
				at + Vector2(0.0, -r * 0.98), at + Vector2(r * 0.90, 0.0),
				at + Vector2(0.0, r * 0.98), at + Vector2(-r * 0.90, 0.0),
			])
			surface.draw_colored_polygon(body, fill)
			body.append(body[0])
			surface.draw_polyline(body, rim, 1.15, true)
			if r >= 4.2:
				var blade := Color("fff0d4") if not done else Color("172321")
				var d := r * 0.44
				surface.draw_line(at + Vector2(-d, -d), at + Vector2(d, d), blade, 1.25, true)
				surface.draw_line(at + Vector2(d, -d), at + Vector2(-d, d), blade, 1.25, true)
		"supply":
			var back := Rect2(at - Vector2(r * 1.02, r * 0.90), Vector2(r * 2.04, r * 1.84))
			surface.draw_rect(back, OUTLINE)
			var crate := back.grow(-1.1)
			surface.draw_rect(crate, fill)
			surface.draw_rect(crate, OUTLINE, false, 1.0)
			var seam_y := crate.position.y + crate.size.y * 0.34
			surface.draw_line(Vector2(crate.position.x, seam_y), Vector2(crate.end.x, seam_y), OUTLINE, 1.1, true)
			surface.draw_line(Vector2(at.x, crate.position.y), Vector2(at.x, crate.end.y), OUTLINE, 1.1, true)
		"support":
			var outer := PackedVector2Array([
				at + Vector2(-r * 0.92, -r * 0.88), at + Vector2(r * 0.92, -r * 0.88),
				at + Vector2(r * 0.88, r * 0.14), at + Vector2(0.0, r * 1.14),
				at + Vector2(-r * 0.88, r * 0.14),
			])
			surface.draw_colored_polygon(outer, OUTLINE)
			var shield := PackedVector2Array([
				at + Vector2(-r * 0.74, -r * 0.70), at + Vector2(r * 0.74, -r * 0.70),
				at + Vector2(r * 0.70, r * 0.10), at + Vector2(0.0, r * 0.92),
				at + Vector2(-r * 0.70, r * 0.10),
			])
			surface.draw_colored_polygon(shield, fill)
			var cross := Color("231911")
			var arm := r * 0.38
			surface.draw_line(at + Vector2(-arm, -r * 0.04), at + Vector2(arm, -r * 0.04), cross, 1.4, true)
			surface.draw_line(at + Vector2(0.0, -arm - r * 0.04), at + Vector2(0.0, arm - r * 0.04), cross, 1.4, true)
		"rest":
			var outer := PackedVector2Array([
				at + Vector2(0.0, -r * 1.14), at + Vector2(r * 1.12, r * 0.92),
				at + Vector2(-r * 1.12, r * 0.92),
			])
			surface.draw_colored_polygon(outer, OUTLINE)
			var tent := PackedVector2Array([
				at + Vector2(0.0, -r * 0.90), at + Vector2(r * 0.88, r * 0.74),
				at + Vector2(-r * 0.88, r * 0.74),
			])
			surface.draw_colored_polygon(tent, fill)
			var door := PackedVector2Array([
				at + Vector2(0.0, 0.0), at + Vector2(r * 0.34, r * 0.74),
				at + Vector2(-r * 0.34, r * 0.74),
			])
			surface.draw_colored_polygon(door, Color("24180f"))
		"observe":
			var outer := PackedVector2Array([
				at + Vector2(0.0, -r * 1.05), at + Vector2(r * 0.44, -r * 0.38),
				at + Vector2(r * 1.14, 0.0), at + Vector2(r * 0.44, r * 0.38),
				at + Vector2(0.0, r * 1.05), at + Vector2(-r * 0.44, r * 0.38),
				at + Vector2(-r * 1.14, 0.0), at + Vector2(-r * 0.44, -r * 0.38),
			])
			surface.draw_colored_polygon(outer, OUTLINE)
			var star := PackedVector2Array([
				at + Vector2(0.0, -r * 0.84), at + Vector2(r * 0.33, -r * 0.28),
				at + Vector2(r * 0.92, 0.0), at + Vector2(r * 0.33, r * 0.28),
				at + Vector2(0.0, r * 0.84), at + Vector2(-r * 0.33, r * 0.28),
				at + Vector2(-r * 0.92, 0.0), at + Vector2(-r * 0.33, -r * 0.28),
			])
			surface.draw_colored_polygon(star, fill)
			surface.draw_circle(at, maxf(1.3, r * 0.24), Color("241a11"), true, -1.0, true)
		"portal":
			var outer := PackedVector2Array([
				at + Vector2(-r * 0.96, r * 0.94), at + Vector2(-r * 0.96, -r * 0.20),
				at + Vector2(-r * 0.56, -r * 0.94), at + Vector2(0.0, -r * 1.12),
				at + Vector2(r * 0.56, -r * 0.94), at + Vector2(r * 0.96, -r * 0.20),
				at + Vector2(r * 0.96, r * 0.94),
			])
			surface.draw_colored_polygon(outer, OUTLINE)
			var arch := PackedVector2Array([
				at + Vector2(-r * 0.76, r * 0.78), at + Vector2(-r * 0.76, -r * 0.16),
				at + Vector2(-r * 0.42, -r * 0.74), at + Vector2(0.0, -r * 0.90),
				at + Vector2(r * 0.42, -r * 0.74), at + Vector2(r * 0.76, -r * 0.16),
				at + Vector2(r * 0.76, r * 0.78),
			])
			surface.draw_colored_polygon(arch, fill)
			var gate := PackedVector2Array([
				at + Vector2(-r * 0.34, r * 0.78), at + Vector2(-r * 0.34, -r * 0.02),
				at + Vector2(0.0, -r * 0.34), at + Vector2(r * 0.34, -r * 0.02),
				at + Vector2(r * 0.34, r * 0.78),
			])
			surface.draw_colored_polygon(gate, Color("20160f"))
		_:
			surface.draw_circle(at, r + 1.0, OUTLINE, true, -1.0, true)
			surface.draw_circle(at, r, fill, true, -1.0, true)
	if partial and r >= 4.5:
		var dot := at + Vector2(r * 0.76, -r * 0.76)
		surface.draw_circle(dot, maxf(2.4, r * 0.42), OUTLINE, true, -1.0, true)
		surface.draw_circle(dot, maxf(1.7, r * 0.30), Color("ffbe5c"), true, -1.0, true)
	elif done and r >= 5.5:
		var badge := at + Vector2(r * 0.74, r * 0.68)
		var br := maxf(3.6, r * 0.50)
		surface.draw_circle(badge, br + 0.9, OUTLINE, true, -1.0, true)
		surface.draw_circle(badge, br, Color("2d4743"), true, -1.0, true)
		var check := PackedVector2Array([
			badge + Vector2(-br * 0.46, 0.0),
			badge + Vector2(-br * 0.10, br * 0.38),
			badge + Vector2(br * 0.52, -br * 0.38),
		])
		surface.draw_polyline(check, Color("c8ede4"), 1.5, true)


func _draw_atlas_legend(surface: Control, box: Rect2) -> void:
	var pixels := maxi(12, roundi((15.0 if _large else 13.0) * _unit))
	var ascent := _sans.get_ascent(pixels)
	var line_h := ceilf(_sans.get_height(pixels)) + 5.0
	var y1 := box.position.y + ascent
	var y2 := y1 + line_h
	var x := box.position.x
	var mid1 := y1 - ascent * 0.34
	# Row 1: States + right-aligned hint
	surface.draw_string(_sans, Vector2(x, y1).round(), "状态：", HORIZONTAL_ALIGNMENT_LEFT, -1, pixels, MUTED)
	x += _sans.get_string_size("状态：", HORIZONTAL_ALIGNMENT_LEFT, -1, pixels).x + 6.0
	surface.draw_circle(Vector2(x + 5.0, mid1), 4.2, Color("ffe2a3"), true, -1.0, true)
	surface.draw_string(_sans, Vector2(x + 14.0, y1).round(), "当前位置", HORIZONTAL_ALIGNMENT_LEFT, -1, pixels, PAPER)
	x += _sans.get_string_size("当前位置", HORIZONTAL_ALIGNMENT_LEFT, -1, pixels).x + 28.0
	draw_site_icon(surface, Vector2(x + 5.5, mid1), 5.2, "combat", "pending")
	surface.draw_string(_sans, Vector2(x + 16.0, y1).round(), "待交互", HORIZONTAL_ALIGNMENT_LEFT, -1, pixels, GOLD)
	x += _sans.get_string_size("待交互", HORIZONTAL_ALIGNMENT_LEFT, -1, pixels).x + 28.0
	draw_site_icon(surface, Vector2(x + 5.5, mid1), 5.2, "supply", "partial")
	surface.draw_string(_sans, Vector2(x + 16.0, y1).round(), "待整备", HORIZONTAL_ALIGNMENT_LEFT, -1, pixels, Color("ffd98f"))
	x += _sans.get_string_size("待整备", HORIZONTAL_ALIGNMENT_LEFT, -1, pixels).x + 28.0
	draw_site_icon(surface, Vector2(x + 5.5, mid1), 5.6, "observe", "done")
	surface.draw_string(_sans, Vector2(x + 17.0, y1).round(), "已交互", HORIZONTAL_ALIGNMENT_LEFT, -1, pixels, MAP_CLEARED.lightened(0.15))
	var tip := "点击相邻站点折返"
	var tip_w := _sans.get_string_size(tip, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels).x
	if box.end.x - tip_w > x + 64.0:
		surface.draw_string(_sans, Vector2(box.end.x - tip_w, y1).round(), tip, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels, MUTED)
	# Row 2: Site types with vector micro-icons (wraps cleanly if large font)
	var tx := box.position.x
	var ty := y2
	surface.draw_string(_sans, Vector2(tx, ty).round(), "类型：", HORIZONTAL_ALIGNMENT_LEFT, -1, pixels, MUTED)
	tx += _sans.get_string_size("类型：", HORIZONTAL_ALIGNMENT_LEFT, -1, pixels).x + 6.0
	for item: Array in [
		["combat", "战斗"], ["supply", "物资"], ["support", "支援"],
		["rest", "休整"], ["observe", "观察/事件"], ["portal", "出入口"],
	]:
		var label: String = item[1]
		var w := _sans.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels).x + 28.0
		if tx + w > box.end.x and tx > box.position.x + 60.0:
			tx = box.position.x + _sans.get_string_size("类型：", HORIZONTAL_ALIGNMENT_LEFT, -1, pixels).x + 6.0
			ty += line_h
		draw_site_icon(surface, Vector2(tx + 5.5, ty - ascent * 0.34), 5.2, item[0], "pending")
		surface.draw_string(_sans, Vector2(tx + 16.0, ty).round(), label, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels, PAPER)
		tx += w


func _is_atlas_lower_branch(at: Vector2, links: Array[PackedVector2Array]) -> bool:
	var count := 0
	var parent_y := at.y
	for segment in links:
		if at == segment[0] or at == segment[1]:
			count += 1
			parent_y = segment[0].y if at == segment[1] else segment[1].y
	return count == 1 and at.y > parent_y + 16.0


func _atlas_label_box(at: Vector2, extent: Vector2, plot: Rect2, below: bool,
		occupied: Array[Rect2], links: Array[PackedVector2Array]) -> Rect2:
	var x := clampf(at.x - extent.x * 0.5, plot.position.x, plot.end.x - extent.x)
	var sides := [1.0, -1.0] if below else [-1.0, 1.0]
	for side: float in sides:
		for level in 5:
			var gap := 14.0 + float(level) * 13.0
			var y := at.y + gap if side > 0.0 else at.y - gap - extent.y
			var candidate := Rect2(Vector2(x, y).round(), extent)
			if not plot.encloses(candidate) or occupied.any(func(placed: Rect2): return placed.grow(3.0).intersects(candidate)):
				continue
			if not links.any(func(segment: PackedVector2Array): return _atlas_crosses_label(segment, candidate.grow(4.0))):
				return candidate
	var fallback_y := at.y + 14.0 if below else at.y - 14.0 - extent.y
	return Rect2(Vector2(x, clampf(fallback_y, plot.position.y, plot.end.y - extent.y)).round(), extent)


func _atlas_crosses_label(segment: PackedVector2Array, rect: Rect2) -> bool:
	if rect.has_point(segment[0]) or rect.has_point(segment[1]):
		return true
	var top_right := Vector2(rect.end.x, rect.position.y)
	var bottom_left := Vector2(rect.position.x, rect.end.y)
	for side: Array in [[rect.position, top_right], [top_right, rect.end], [rect.end, bottom_left], [bottom_left, rect.position]]:
		if Geometry2D.segment_intersects_segment(segment[0], segment[1], side[0], side[1]) != null:
			return true
	return false


static func _atlas_world(cell: Array) -> Vector2:
	return StageGeometry.project_axial(float(cell[0]), float(cell[1]))


func _draw_atlas_compass(surface: Control, at: Vector2) -> void:
	var north := StageGeometry.project_axial(0, 1).normalized()
	var cross := north.orthogonal()
	surface.draw_circle(at, 16.0, Color("a38557bb"), false, 1.15, true)
	surface.draw_line(at - north * 17.0, at + north * 21.0, Color("d4b986b0"), 1.0, true)
	surface.draw_line(at - cross * 14.0, at + cross * 14.0, Color("d4b98670"), 1.0, true)
	surface.draw_colored_polygon(PackedVector2Array([at + north * 21.0,
		at + north * 4.0 + cross * 4.0, at + north * 4.0 - cross * 4.0]), GOLD)
	surface.draw_string(_sans, at + north * 24.0 + Vector2(0, 4), "北", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, PAPER)


func _map_input(event: InputEvent) -> void:
	if not (event is InputEventMouseMotion or event is InputEventMouseButton):
		return
	var id := ""
	for key: String in _map_sites:
		if _map_sites[key].any(func(rect: Rect2) -> bool: return rect.has_point(event.position)):
			id = key
			break
	if id != _map_hover:
		_map_hover = id
		_map_body.mouse_default_cursor_shape = CURSOR_ARROW if id.is_empty() else CURSOR_POINTING_HAND
		_map_body.queue_redraw()
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_map_down = id
		elif not id.is_empty() and _map_down == id:
			_map_down = ""
			route_requested.emit(id)
		accept_event()
