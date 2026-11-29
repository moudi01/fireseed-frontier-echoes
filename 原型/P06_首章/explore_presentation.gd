extends Control

signal action_requested(key: String)
signal route_requested(site: String)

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
	narrative_slot.minimum_size_changed.connect(_layout_docks, CONNECT_DEFERRED)
	notice_slot.minimum_size_changed.connect(_layout_docks, CONNECT_DEFERRED)
	resized.connect(_layout)
	_layout()
	_apply_panel(0.0)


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
		_map_art = load(art_path) as Texture2D if not art_path.is_empty() and ResourceLoader.exists(art_path) else null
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
	_mini.visible = not _event_active and not _contact and mode != "map"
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
	_mini.visible = not active and not _contact and _modal != "map"
	_footer_backplate.visible = not active and _contact
	if active:
		hide_toast()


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
	_mini.visible = not _event_active and not _contact and _modal != "map"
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
		var maximum := minf(440.0, size.x - 2.0 * left)
		var toast_width := minf(maximum, ceilf(_sans.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x) + 30.0)
		_toast_label.add_theme_font_size_override("font_size", px)
		var copy_height := _sans.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_LEFT,
			maxf(20.0, toast_width - 28.0), px).y
		var height := maxf(32.0, ceilf(copy_height) + 16.0)
		if narrative_slot.visible and left + toast_width + 12.0 > narrative_slot.position.x:
			bottom = narrative_slot.position.y - 10.0 * _unit
		_place(notice_slot, Rect2(left, bottom - height, toast_width, height))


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
		plot.size.y -= 27.0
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
			occupied.append(Rect2(point - Vector2(9, 9), Vector2(18, 18)))
	var cleared: Array = _route.get("cleared", [])
	for entry: Dictionary in _map.get("objects", []):
		if not marks.has(entry.id):
			continue
		var at: Vector2 = marks[entry.id]
		var shortcut: bool = not _busy and _route.get("map_actions", {}).get(entry.id) == "move"
		var is_cleared := cleared.has(entry.id)
		_draw_atlas_marker(surface, at, 5.0 if expanded else 3.1, is_cleared)
		if expanded:
			var name: String = _route.get("site_names", {}).get(entry.id, entry.name)
			if entry.id == "D" and _route.get("observed", false):
				name += " · 已记录"
			var pixels := maxi(12, roundi((17.0 if _large else 15.0) * _unit))
			var measured := _sans.get_string_size(name, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels)
			var below: bool = entry.id == "B_SUPPORT" or _is_atlas_lower_branch(at, links)
			var hitbox := _atlas_label_box(at, Vector2(ceilf(measured.x) + 8.0, ceilf(measured.y) + 6.0),
				plot, below, occupied, links)
			occupied.append(hitbox)
			var hovered: bool = shortcut and _map_hover == entry.id
			surface.draw_rect(hitbox, Color("594125ee") if hovered else Color("241a12df"))
			if hovered:
				surface.draw_rect(hitbox, Color("d2a772"), false, 1.0)
			var baseline := (hitbox.position + Vector2(4.0, 3.0 + _sans.get_ascent(pixels))).round()
			surface.draw_string(_sans, baseline, name, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels, PAPER if hovered else (
				MAP_CLEARED.lightened(0.23) if is_cleared else GOLD))
			if shortcut:
				_map_sites[entry.id] = [hitbox, Rect2(at - Vector2(10, 10), Vector2(20, 20))]
	var player := origin + (leader - center) * zoom
	surface.draw_circle(player, 12.0 if expanded else 7.5, Color("e9a45e45"), true, -1.0, true)
	surface.draw_circle(player, 4.5 if expanded else 3.0, Color("ffe2a3"), true, -1.0, true)
	if expanded:
		_draw_atlas_legend(surface, Vector2(14.0, area.end.y - 12.0))


func _draw_atlas_marker(surface: Control, at: Vector2, radius: float, cleared: bool) -> void:
	var tint := MAP_CLEARED if cleared else GOLD
	surface.draw_circle(at, radius + 1.0, OUTLINE, true, -1.0, true)
	surface.draw_circle(at, radius, tint, false, 1.25, true)
	if cleared:
		surface.draw_circle(at, radius * 0.45, tint, true, -1.0, true)


func _draw_atlas_legend(surface: Control, at: Vector2) -> void:
	var pixels := maxi(12, roundi(14.0 * _unit))
	var x := at.x
	var y := at.y - _sans.get_ascent(pixels) * 0.36
	surface.draw_circle(Vector2(x + 5.0, y), 4.0, Color("ffe2a3"), true, -1.0, true)
	for entry: Array in [["当前位置", false], ["已清剿", true], ["未清剿", false]]:
		if entry[0] != "当前位置":
			_draw_atlas_marker(surface, Vector2(x + 5.0, y), 4.5, entry[1])
		var legend: String = entry[0]
		surface.draw_string(_sans, Vector2(x + 14.0, at.y).round(), legend, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels, PAPER)
		x += _sans.get_string_size(legend, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels).x + 28.0
	surface.draw_string(_sans, Vector2(x, at.y).round(), "点击相邻站点折返", HORIZONTAL_ALIGNMENT_LEFT, -1, pixels, MUTED)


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
