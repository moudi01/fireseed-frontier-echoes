extends Control

signal action_requested(key: String)
signal route_requested(site: String)

const SHADE := preload("res://town_hud_shade.gdshader")
const INK := preload("res://dialogue_ink.gdshader")
const GOLD := Color("e6c599")
const PAPER := Color("f2e5cd")
const MUTED := Color("bca98a")
const OUTLINE := Color("100d09de")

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
var _large := false
var _reduced := false
var _folded := false
var _unit := 1.0
var _drawer_tween: Tween
var _drawer_progress := 0.0
var _body_height := 0.0


func compose(serif: Font, sans: Font) -> void:
	_serif = serif
	_sans = sans
	mouse_filter = MOUSE_FILTER_IGNORE
	world = _region(self)
	world.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_header = _wash(self, 0)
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


func show_panel(mode: String, title: String, immediate := false, body_height := 0.0) -> void:
	_panel_title.text = title
	resize_content(body_height)
	if mode == _modal and not immediate:
		return
	_modal = mode
	_clear_map_hover()
	_blocker.visible = not mode.is_empty()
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


func show_docks(narrative: bool, status: bool) -> void:
	narrative_slot.visible = narrative
	notice_slot.visible = status
	_layout_docks()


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
	var menu_w := maxf(336.0 * _unit, _menu.get_combined_minimum_size().x)
	_header.size = Vector2(size.x, 172.0 * _unit)
	_location.add_theme_font_size_override("font_size", title_px)
	_location.material.set_shader_parameter("line_height", _serif.get_height(title_px))
	_place(_location, Rect2(edge, top - 4.0, size.x * 0.43, 50.0 * _unit))
	_place(_goal, Rect2(edge, top + 53.0 * _unit, minf(424.0 * _unit, size.x * 0.45), 35.0 * _unit))
	_place(_menu, Rect2(size.x - edge - menu_w, top, menu_w, 33.0 * _unit))
	_menu.alignment = BoxContainer.ALIGNMENT_END
	var resource_left := size.x * 0.34
	var resource_width := maxf(200.0 * _unit, _menu.position.x - resource_left - 9.0 * _unit)
	_resources.add_theme_font_size_override("font_size", normal_px)
	_materials.add_theme_font_size_override("font_size", maxi(11, normal_px - 2))
	_place(_resources, Rect2(resource_left, top, resource_width, 25.0 * _unit))
	_place(_materials, Rect2(resource_left, top + 25.0 * _unit, resource_width, 23.0 * _unit))
	_materials.tooltip_text = _materials.text
	_footer.add_theme_font_size_override("font_size", normal_px)
	_place(_footer, Rect2(edge, size.y - 45.0 * _unit, size.x - edge * 2.0, 25.0 * _unit))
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
	var centered: bool = _modal in ["map", "confirm"] or _panel.get_meta("centered", false) and _modal.is_empty()
	if not _modal.is_empty():
		_panel.set_meta("centered", centered)
	var content_height := clampf(_body_height + 78.0 * _unit, 170.0 * _unit, size.y * 0.75)
	var extent := Vector2(minf(506.0 * _unit, size.x * 0.54), content_height)
	if centered:
		extent = size * (Vector2(0.71, 0.75) if drawer.visible == false and _modal != "confirm" else Vector2(0.46, 0.36))
	var drift := (1.0 - amount) * (0.0 if _reduced else 22.0 * _unit)
	var base := Vector2(size.x - extent.x - 24.0 * _unit + drift, (size.y - extent.y) * 0.47)
	if centered:
		base = (size - extent) * 0.5 + Vector2(0, drift)
	_place(_panel, Rect2(base, extent))
	_sheet.material.set_shader_parameter("drawer_size", extent)
	_panel_title.add_theme_font_size_override("font_size", roundi(24.0 * _unit))
	_place(_panel_title, Rect2(22.0 * _unit, 10.0 * _unit, extent.x - 82.0 * _unit, 39.0 * _unit))
	_place(_close, Rect2(extent.x - 48.0 * _unit, 13.0 * _unit, 33.0 * _unit, 32.0 * _unit))
	var body := Rect2(Vector2(12, 53) * _unit, extent - Vector2(24, 65) * _unit)
	_place(drawer, body)
	_place(_map_body, body)
	_layout_docks()


func _layout_docks() -> void:
	if narrative_slot == null:
		return
	var width := minf(size.x * 0.68, 920.0 * _unit)
	var center := size.x * 0.5
	if _panel.visible and _modal not in ["map", "confirm"]:
		width = minf(width, _panel.position.x - 36.0 * _unit)
		center = _panel.position.x * 0.5
	var bottom := size.y - 60.0 * _unit
	for slot: PanelContainer in [narrative_slot, notice_slot]:
		if slot.visible:
			var height := maxf(slot.get_combined_minimum_size().y, 36.0 * _unit)
			_place(slot, Rect2(roundf(center - width * 0.5), roundf(bottom - height), width, height))
			bottom -= height + 9.0 * _unit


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
	var bounds: Array = _route.get("map_bounds", [])
	if bounds.size() != 4:
		return
	var plot := area.grow(-maxf(9.0, surface.size.y * 0.06))
	if expanded:
		plot.size.y -= 32.0
		var outline := Rect2(plot.position + Vector2(4, 4), plot.size - Vector2(8, 8))
		surface.draw_rect(outline, Color("ddbc8240"), false, 1.0)
		var compass := Vector2(area.end.x - 42.0, 43.0)
		surface.draw_circle(compass, 21.0, Color("a38557aa"), false, 1.15, true)
		surface.draw_line(compass - Vector2(0, 25), compass + Vector2(0, 25), Color("d4b986b0"), 1.0, true)
		surface.draw_line(compass - Vector2(25, 0), compass + Vector2(25, 0), Color("d4b98670"), 1.0, true)
		surface.draw_colored_polygon(PackedVector2Array([compass - Vector2(0, 17),
			compass + Vector2(5, 1), compass + Vector2(-5, 1)]), GOLD)
	var start := Vector2(bounds[0], bounds[2])
	var span := Vector2(bounds[1], bounds[3]) - start
	# The atlas is drawn in axial coordinates so the region's main route remains vertical.
	var to_plot := func(cell: Array) -> Vector2:
		return plot.position + Vector2((float(cell[0]) - start.x) / maxf(span.x, 1.0),
			1.0 - (float(cell[1]) - start.y) / maxf(span.y, 1.0)) * plot.size
	var cell_size := (plot.size / span.max(Vector2.ONE)).max(Vector2.ONE)
	for row: Dictionary in _map.get("cells", []):
		if row.walkable:
			var at: Vector2 = to_plot.call([row.q, row.r])
			var tint := Color("bca57270") if row.visible else Color("97805f55")
			surface.draw_rect(Rect2(at - cell_size * 0.5, cell_size + Vector2.ONE), tint)
	var marks := {}
	for entry: Dictionary in _map.get("objects", []):
		if not entry.has("command"):
			marks[entry.id] = to_plot.call(entry.position)
	for link: Array in _route.get("links", []):
		if marks.has(link[0]) and marks.has(link[1]):
			surface.draw_dashed_line(marks[link[0]], marks[link[1]], Color("b5a07a79"), 1.0 if expanded else 0.6, 5.0, false, true)
	if expanded:
		_map_sites.clear()
	for entry: Dictionary in _map.get("objects", []):
		if not marks.has(entry.id):
			continue
		var at: Vector2 = marks[entry.id]
		var shortcut: bool = not _busy and _route.get("map_actions", {}).get(entry.id) == "move"
		var tint := GOLD if shortcut else MUTED
		var radius := 5.0 if expanded else 2.8
		surface.draw_circle(at, radius + 1.5, OUTLINE, true, -1.0, true)
		surface.draw_circle(at, radius, tint, false, 1.4, true)
		if expanded:
			var site: String = _route.get("site_names", {}).get(entry.id, entry.name)
			if entry.id == "D" and _route.get("observed", false):
				site += " · 已记录"
			var name := site + ("  ▸" if shortcut else "")
			var pixels := 17 if _large else 15
			var text_width := _sans.get_string_size(name, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels).x
			var label_at := Vector2(clampf(at.x + 12.0, 4.0, area.end.x - text_width - 8.0), at.y - 7.0)
			var hitbox := Rect2(label_at - Vector2(4, 5), Vector2(text_width + 10, 27))
			surface.draw_rect(hitbox, Color("46321cd9") if _map_hover == entry.id else Color("1b160fce"))
			surface.draw_string(_sans, label_at + Vector2(1, _sans.get_ascent(pixels)).round(), name,
				HORIZONTAL_ALIGNMENT_LEFT, -1, pixels, tint)
			if shortcut:
				_map_sites[entry.id] = [hitbox, Rect2(at - Vector2(12, 12), Vector2(24, 24))]
	var player: Vector2 = to_plot.call(_map.position)
	surface.draw_circle(player, 12.0 if expanded else 7.5, Color("e9a45e45"), true, -1.0, true)
	surface.draw_circle(player, 4.5 if expanded else 3.0, Color("ffe2a3"), true, -1.0, true)
	if expanded:
		var hint := "● 当前位置    ▸ 点击已连通站点沿路折返"
		surface.draw_string_outline(_sans, Vector2(14, area.end.y - 8), hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, 2, OUTLINE)
		surface.draw_string(_sans, Vector2(14, area.end.y - 8), hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, PAPER)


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
