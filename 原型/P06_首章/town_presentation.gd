extends Control

signal action_requested(key: String)

const TextFinish := preload("res://town_text.gd")

const SHADE := preload("res://town_hud_shade.gdshader")
const INK := preload("res://dialogue_ink.gdshader")
const BACKDROP := preload("res://settings_backdrop.gdshader")
const IVORY := Color("f2e5cd")
const WARM := Color("e5c89c")
const MUTED := Color("d3ba96")
const BRONZE := Color("ad8e69")
const COAL := Color("150d09cc")
const HINT_OUTLINE := Color("140d08cc")
const DRAWER_CONTENT_MARGIN := 13.0

var world: Control
var drawer: Control
var narrative_slot: PanelContainer
var buttons: Dictionary = {}
var drawer_open := false

var _serif: Font
var _sans: Font
var _header: Control
var _header_shade: ColorRect
var _date: Label
var _location: Label
var _goal: Button
var _resources: Label
var _materials: Label
var _header_rule: Control
var _blur_layer: Control
var _blur_material: ShaderMaterial
var _formation_shade: ColorRect
var _drawer_layer: Control
var _drawer_shadow: Panel
var _drawer_shade: ColorRect
var _drawer_rule: Control
var _drawer_hit: Control
var _close_popup: Button
var _drawer_tween: Tween
var _drawer_amount := 0.0
var _guide_layer: Control
var _guide_shade: ColorRect
var _guide_rule: Control
var _speaker: Label
var _guide: Label
var _guide_hit: Button
var _close_guide: Button
var _guide_text := ""
var _guide_visible := false
var _guide_tween: Tween
var _guide_amount := 0.0
var _hints: Control
var _popup_rect := Rect2()
var _guide_top := 0.0
var _heading_y := 0.0
var _heading_length := 0.0
var _unit := 1.0
var _large := false
var _reduced := false
var _input_available := true
var _formation_popup := false
var _compact_popup := false
var _tasks_popup := false
var _confirmation_popup := false
var _has_unread_journal := false
var _has_evidence_task := false
var _tutorial_active := false
var _event_active := false


func compose(serif: Font, sans: Font = null) -> void:
	_serif = serif if serif != null else get_theme_default_font()
	_sans = sans if sans != null else get_theme_default_font()
	mouse_filter = MOUSE_FILTER_IGNORE
	clip_contents = true

	world = _region(self)

	_guide_layer = _region(self)
	_guide_shade = _wash(_guide_layer, 1)
	_guide_rule = _region(_guide_layer)
	_guide_rule.draw.connect(_draw_guide_rule)
	_speaker = _label(_guide_layer, "", Color("e4ae7d"))
	_guide = _label(_guide_layer, "", IVORY, true)
	_guide_hit = Button.new()
	_guide_hit.focus_mode = FOCUS_NONE
	_guide_hit.flat = true
	_guide_hit.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	_guide_hit.pressed.connect(func(): action_requested.emit("dismiss-town-guide"))
	_guide_layer.add_child(_guide_hit)
	_close_guide = _action("×")
	_close_guide.tooltip_text = "收起引导"
	_close_guide.pressed.connect(func(): action_requested.emit("dismiss-town-guide"))
	_guide_layer.add_child(_close_guide)

	_header_shade = _wash(self, 0)
	_blur_layer = _region(self, true)
	var copy := BackBufferCopy.new()
	copy.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
	_blur_layer.add_child(copy)
	var blur := _overlay(_blur_layer, Color.WHITE)
	_blur_material = ShaderMaterial.new()
	_blur_material.shader = BACKDROP
	blur.material = _blur_material
	_formation_shade = _overlay(self, Color("1a130c00"))

	_drawer_layer = _region(self)
	_drawer_shadow = Panel.new()
	_drawer_shadow.mouse_filter = MOUSE_FILTER_IGNORE
	_drawer_layer.add_child(_drawer_shadow)
	_drawer_shade = _wash(_drawer_layer, 2)
	_drawer_rule = _region(_drawer_layer)
	_drawer_rule.draw.connect(_draw_drawer_rule)
	_drawer_hit = _region(_drawer_layer)
	drawer = _region(_drawer_layer)
	drawer.clip_contents = true
	_close_popup = _action("×")
	_close_popup.tooltip_text = "关闭窗口"
	_close_popup.pressed.connect(func(): action_requested.emit("close-town-popup"))
	_drawer_layer.add_child(_close_popup)

	_header = _region(self, true)
	_header_rule = _region(_header, true)
	_header_rule.draw.connect(_draw_header)
	_date = _label(_header, "", WARM)
	_location = _label(_header, "暮汀", Color.WHITE)
	_location.add_theme_font_override("font", _serif)
	var ink := ShaderMaterial.new()
	ink.shader = INK
	ink.set_shader_parameter("ink_top", Color("f3ead8"))
	ink.set_shader_parameter("ink_bottom", Color("b9a383"))
	_location.material = ink
	_goal = _action("")
	_goal.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_goal.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_goal.add_theme_stylebox_override("normal", _style(Color("18110b55"), Color.TRANSPARENT, 0))
	for state: String in ["normal", "hover", "pressed", "disabled"]:
		var style := _goal.get_theme_stylebox(state)
		style.set_content_margin(SIDE_LEFT, 8.0)
		style.set_content_margin(SIDE_RIGHT, 8.0)
	_goal.tooltip_text = "查看当前已接取的任务与委托"
	_goal.pressed.connect(func(): action_requested.emit("open-town-tasks"))
	_header.add_child(_goal)
	buttons["open-town-tasks"] = _goal
	_goal.draw.connect(func() -> void:
		if _has_evidence_task:
			var badge := Vector2(_goal.size.x - 4.0 * _unit, 5.0 * _unit)
			_goal.draw_circle(badge, 4.4 * _unit, COAL, true, -1.0, true)
			_goal.draw_circle(badge, 3.0 * _unit, Color("e69a64"), true, -1.0, true)
	)
	_resources = _label(_header, "", IVORY, true)
	_resources.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_materials = _label(_header, "", MUTED, true)
	_materials.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_add_action("opening-replay", "回看")
	_add_action("journal", "日志")
	var journal: Button = buttons["journal"]
	journal.draw.connect(func() -> void:
		if _has_unread_journal:
			journal.draw_circle(Vector2(journal.size.x - 9.0 * _unit, 9.0 * _unit), 3.0 * _unit, Color("e69a64"), true, -1.0, true)
	)
	_add_action("settings", "设置")
	_add_action("return-menu", "菜单")
	var order: Array = buttons.values()
	for index in order.size():
		var button: Button = order[index]
		button.focus_neighbor_left = button.get_path_to(order[posmod(index - 1, order.size())])
		button.focus_neighbor_right = button.get_path_to(order[(index + 1) % order.size()])

	_hints = _region(self, true)
	_hints.draw.connect(_draw_input_hints)
	narrative_slot = PanelContainer.new()
	narrative_slot.name = "NarrativeSlot"
	narrative_slot.mouse_filter = MOUSE_FILTER_IGNORE
	var plate := _style(Color("211812ed"), Color("866543"))
	plate.set_content_margin(SIDE_LEFT, 14.0)
	plate.set_content_margin(SIDE_RIGHT, 12.0)
	plate.set_content_margin(SIDE_TOP, 8.0)
	plate.set_content_margin(SIDE_BOTTOM, 8.0)
	plate.shadow_color = Color("10090482")
	plate.shadow_size = 5
	plate.shadow_offset = Vector2(0.0, 2.0)
	narrative_slot.add_theme_stylebox_override("panel", plate)
	add_child(narrative_slot)
	narrative_slot.hide()
	narrative_slot.minimum_size_changed.connect(_layout_narrative, CONNECT_DEFERRED)
	TextFinish.apply(_header, _serif)
	TextFinish.apply(_guide_layer, _serif)
	resized.connect(_layout)
	_set_drawer_input(false)
	_layout()
	_apply_drawer(0.0)
	_apply_guide(0.0)


func present(day: int, goal: String, resources: String, materials: String, speaker: String,
		guide: String, large: bool, reduced: bool, input_available: bool, has_unread_journal := false,
		has_evidence_task := false) -> void:
	_date.text = "暮汀 · 第 %d 日" % day
	_goal.text = goal.trim_prefix("当前") if goal.begins_with("当前目标") else goal
	if not _goal.text.is_empty() and not _goal.text.begins_with("目标"):
		_goal.text = "目标：" + _goal.text
	if not _goal.text.is_empty():
		_goal.text += " ▸"
	_resources.text = resources
	_materials.text = materials
	_guide_text = guide
	if not guide.is_empty():
		_speaker.text = speaker
		_guide.text = guide
	_large = large
	_input_available = input_available
	if _has_evidence_task != has_evidence_task:
		_has_evidence_task = has_evidence_task
		_goal.tooltip_text = "查看当前已接取的任务与委托 · 有证物委托待处理" if has_evidence_task else "查看当前已接取的任务与委托"
		_goal.queue_redraw()
	if _has_unread_journal != has_unread_journal:
		_has_unread_journal = has_unread_journal
		buttons["journal"].queue_redraw()
	if _reduced != reduced:
		_reduced = reduced
		_apply_drawer(_drawer_amount)
		_apply_guide(_guide_amount)
	_refresh_guide()
	_refresh_actions()
	_layout()


func set_popup_mode(formation: bool, compact: bool, tasks := false, confirming := false) -> void:
	compact = compact and not formation and not tasks
	if _formation_popup == formation and _compact_popup == compact and _tasks_popup == tasks \
			and _confirmation_popup == confirming:
		return
	_formation_popup = formation
	_compact_popup = compact
	_tasks_popup = tasks
	_confirmation_popup = confirming
	_layout()


func set_tutorial_active(active: bool) -> void:
	if _tutorial_active == active:
		return
	_tutorial_active = active
	if _hints == null:
		return
	_hints.visible = not active and not _event_active
	_refresh_guide()
	_refresh_actions()


func set_drawer(open: bool, immediate := false) -> void:
	if drawer_open == open and not immediate:
		return
	drawer_open = open
	if is_instance_valid(_drawer_tween):
		_drawer_tween.kill()
	_set_drawer_input(open)
	if open:
		_drawer_layer.show()
		drawer.show()
	_refresh_guide(immediate)
	_refresh_actions()
	_layout_header()
	_layout_narrative()
	_hints.queue_redraw()

	var target := 1.0 if open else 0.0
	if immediate:
		_apply_drawer(target)
		return
	var duration := 0.10 if _reduced else (0.22 if open else 0.16)
	_drawer_tween = create_tween()
	_drawer_tween.tween_method(_apply_drawer, _drawer_amount, target, duration).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func set_event_active(active: bool) -> void:
	if _event_active == active:
		return
	_event_active = active
	_header.visible = not active
	_hints.visible = not active and not _tutorial_active
	_set_drawer_input(drawer_open)
	_refresh_guide()
	_refresh_actions()
	_apply_drawer(_drawer_amount)


func set_narrative_visible(show_content: bool) -> void:
	show_content = show_content and not _event_active
	if narrative_slot.visible != show_content:
		narrative_slot.visible = show_content
		_refresh_guide(show_content)
		_refresh_actions()
	if show_content:
		_layout_narrative()


func reset() -> void:
	set_event_active(false)
	set_narrative_visible(false)
	_guide_text = ""
	set_drawer(false, true)


func _set_drawer_input(active: bool) -> void:
	active = active and not _event_active
	_drawer_hit.mouse_filter = MOUSE_FILTER_STOP if active else MOUSE_FILTER_IGNORE
	drawer.mouse_filter = MOUSE_FILTER_STOP if active else MOUSE_FILTER_IGNORE
	drawer.mouse_behavior_recursive = MOUSE_BEHAVIOR_INHERITED if active else MOUSE_BEHAVIOR_DISABLED
	drawer.focus_behavior_recursive = FOCUS_BEHAVIOR_INHERITED if active else FOCUS_BEHAVIOR_DISABLED
	world.focus_behavior_recursive = FOCUS_BEHAVIOR_DISABLED if active or _event_active else FOCUS_BEHAVIOR_INHERITED
	world.mouse_behavior_recursive = MOUSE_BEHAVIOR_DISABLED if _event_active else MOUSE_BEHAVIOR_INHERITED


func _refresh_actions() -> void:
	var menu_available := _input_available and not _tutorial_active and not _event_active
	for key: String in ["opening-replay", "journal", "settings", "return-menu"]:
		var button: Button = buttons[key]
		button.visible = _input_available
		button.disabled = not menu_available
	_goal.visible = not drawer_open and not _tutorial_active and not _goal.text.is_empty()
	_goal.disabled = not (menu_available and _goal.visible)
	var guide_available := menu_available and _guide_visible
	_guide_layer.mouse_behavior_recursive = MOUSE_BEHAVIOR_INHERITED if guide_available else MOUSE_BEHAVIOR_DISABLED
	_guide_hit.disabled = not guide_available
	_close_guide.disabled = not guide_available
	_close_guide.focus_mode = FOCUS_ALL if guide_available else FOCUS_NONE
	_close_popup.visible = not _tutorial_active
	_close_popup.disabled = not (menu_available and drawer_open)
	_close_popup.focus_mode = FOCUS_ALL if menu_available and drawer_open else FOCUS_NONE


func _apply_drawer(amount: float) -> void:
	_drawer_amount = amount
	var enter_distance := 0.0 if _reduced else 10.0 * _unit
	_drawer_layer.position.y = enter_distance * (1.0 - amount)
	_drawer_layer.modulate.a = amount
	var drawer_visible := drawer_open or amount > 0.0
	_drawer_layer.visible = drawer_visible
	drawer.visible = drawer_visible
	var blur := amount if not _formation_popup else 0.0
	if _event_active:
		blur = maxf(0.72, blur)
	_blur_layer.visible = blur > 0.0
	_blur_material.set_shader_parameter("strength", 0.34 * blur)
	_blur_material.set_shader_parameter("blur_radius", 6.0 * blur)
	_formation_shade.visible = amount > 0.0 and _formation_popup
	_formation_shade.color.a = 0.17 * amount


func _refresh_guide(immediate := false) -> void:
	var desired := not drawer_open and not _tutorial_active and not _event_active \
		and not narrative_slot.visible and not _guide_text.is_empty()
	if desired == _guide_visible and not immediate:
		return
	_guide_visible = desired
	if is_instance_valid(_guide_tween):
		_guide_tween.kill()
	var target := 1.0 if desired else 0.0
	if immediate:
		_apply_guide(target)
	else:
		_guide_tween = create_tween()
		_guide_tween.tween_method(_apply_guide, _guide_amount, target, 0.12) \
			.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func _apply_guide(amount: float) -> void:
	_guide_amount = amount
	_guide_layer.position.y = 0.0 if _reduced else 12.0 * _unit * (1.0 - amount)
	_guide_layer.modulate.a = amount
	_guide_layer.visible = amount > 0.0


func _layout() -> void:
	if world == null or size.x < 2.0 or size.y < 2.0:
		return
	_unit = clampf(minf(size.x / 1280.0, size.y / 720.0), 0.35, 1.5)
	world.size = size
	_drawer_layer.size = size
	_guide_layer.size = size
	_layout_header()
	_layout_guide()
	_layout_drawer()
	_layout_narrative()
	_apply_drawer(_drawer_amount)
	_apply_guide(_guide_amount)
	_hints.queue_redraw()


func _layout_narrative() -> void:
	if not is_instance_valid(narrative_slot) or not narrative_slot.visible:
		return
	var alongside := drawer_open and _formation_popup
	var available := _popup_rect.position.x if alongside else size.x
	var width := available * 0.86 if alongside else minf(760.0, available * 0.58)
	var minimum := narrative_slot.get_combined_minimum_size()
	var height := maxf(48.0 * _unit, minimum.y)
	var left := (available - width) * 0.5
	_place(narrative_slot, Rect2(left, size.y - 45.0 * _unit - height, width, height))


func _layout_header() -> void:
	var left := size.x * 0.047
	var left_width := size.x * 0.29
	_place(_header_shade, Rect2(0.0, 0.0, size.x, 194.0 * _unit))
	_size_text(_date, 19, 3)
	var title_px := _size_text(_location, 58, 6)
	var title_ink := _location.material as ShaderMaterial
	title_ink.set_shader_parameter("line_height", _serif.get_height(title_px))
	var goal_px := maxi(12, roundi((24.0 if _large else 20.0) * _unit))
	_goal.add_theme_font_size_override("font_size", goal_px)
	_place(_date, Rect2(left + 20.0 * _unit, 30.0 * _unit, left_width, 29.0 * _unit))
	_place(_location, Rect2(left - _unit, 59.0 * _unit, left_width, 68.0 * _unit))
	_heading_y = 133.0 * _unit
	_heading_length = minf(255.0 * _unit, left_width * 0.95)
	var goal_width := clampf(_text_width(_goal.text, goal_px) + 16.0 * _unit, 110.0 * _unit, left_width)
	var goal_height := _sans.get_multiline_string_size(_goal.text, HORIZONTAL_ALIGNMENT_LEFT,
		goal_width - 16.0, goal_px, -1, TextServer.BREAK_MANDATORY |
		TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE).y + 10.0 * _unit
	_place(_goal, Rect2(left, 145.0 * _unit, goal_width, maxf(34.0 * _unit, goal_height)))

	var center_width := minf(540.0 * _unit, size.x * 0.42)
	var center := (size.x - center_width) * 0.5
	_size_text(_resources, 20, 3)
	_size_text(_materials, 17, 3)
	_place(_resources, Rect2(center, 18.0 * _unit, center_width, 34.0 * _unit))
	_place(_materials, Rect2(center, 57.0 * _unit, center_width, 48.0 * _unit))
	_location.visible = not drawer_open
	_materials.visible = not drawer_open
	_resources.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if drawer_open else HORIZONTAL_ALIGNMENT_CENTER
	if drawer_open:
		_place(_header_shade, Rect2(0.0, 0.0, size.x, 110.0 * _unit))
		_size_text(_date, 23, 3)
		_place(_date, Rect2(24.0 * _unit, 12.0 * _unit, left_width, 34.0 * _unit))
		var resource_start := minf(207.0 * _unit, size.x * 0.22)
		_place(_resources, Rect2(resource_start, 13.0 * _unit, center_width, 34.0 * _unit))

	var cursor := size.x - 26.0 * _unit
	for key in ["return-menu", "settings", "journal", "opening-replay"]:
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
	var text_height := _sans.get_multiline_string_size(_guide.text, HORIZONTAL_ALIGNMENT_LEFT,
		guide_width, guide_px, -1, TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND |
		TextServer.BREAK_ADAPTIVE).y
	text_height = maxf((43.0 if _large else 34.0) * _unit, text_height)
	_guide_top = size.y - 166.0 * _unit - maxf(0.0, text_height - 34.0 * _unit)
	_place(_guide_rule, Rect2(0.0, _guide_top, size.x, 35.0 * _unit))
	_place(_guide_shade, Rect2(0.0, _guide_top - 66.0 * _unit, size.x, size.y - _guide_top + 68.0 * _unit))
	var close_side := 33.0 * _unit
	_close_guide.add_theme_font_size_override("font_size", maxi(15, roundi(23.0 * _unit)))
	_place(_speaker, Rect2(guide_left, _guide_top + 17.0 * _unit, guide_width - close_side, 32.0 * _unit))
	_place(_guide_hit, Rect2(guide_left - 12.0 * _unit, _guide_top + 12.0 * _unit,
		guide_width + 24.0 * _unit, text_height + 55.0 * _unit))
	_place(_close_guide, Rect2(guide_left + guide_width - close_side, _guide_top + 15.0 * _unit,
		close_side, close_side))
	_place(_guide, Rect2(guide_left, _guide_top + 55.0 * _unit, guide_width, text_height + 8.0 * _unit))
	_guide_rule.queue_redraw()


func _layout_drawer() -> void:
	var ratio := Vector2(0.74, 0.76)
	if _confirmation_popup:
		ratio = Vector2(0.47, 0.37) if _large else Vector2(0.42, 0.30)
	elif _formation_popup:
		ratio = Vector2(0.455 if _large else 0.405, 0.80)
	elif _tasks_popup:
		ratio = Vector2(0.60 if _large else 0.54, 0.68 if _large else 0.62)
	elif _compact_popup:
		ratio = Vector2(0.46, 0.50)
	var extent := size * ratio
	var margin := 18.0 * _unit
	var origin := (size - extent) * 0.5
	if _formation_popup:
		origin.x = size.x - extent.x - margin
		origin.y += 10.0 * _unit
	_popup_rect = Rect2(origin, extent)
	_place(_drawer_shadow, _popup_rect)
	_place(_drawer_shade, _popup_rect)
	_place(_drawer_hit, _popup_rect)
	var side_inset := (8.0 if _formation_popup else 15.0) * _unit
	var content_origin := origin + Vector2(side_inset, 18.0 * _unit)
	var content_extent := extent - Vector2(2.0 * side_inset, 32.0 * _unit)
	_place(drawer, Rect2(content_origin, content_extent))
	_place(_drawer_rule, Rect2(origin, extent))
	var tab_height := 38.0 if _large else 32.0
	_close_popup.add_theme_font_size_override("font_size", maxi(16, roundi(29.0 * _unit)))
	var close_size := _close_popup.get_combined_minimum_size().max(Vector2.ONE * 36.0 * _unit)
	var close_y := content_origin.y + DRAWER_CONTENT_MARGIN + (tab_height - close_size.y) * 0.5
	_place(_close_popup, Rect2(Vector2(_popup_rect.end.x - margin - close_size.x, close_y), close_size))
	var shadow := _style(Color.TRANSPARENT, Color.TRANSPARENT, 0)
	shadow.set_corner_radius_all(maxi(3, roundi(7.0 * _unit)))
	shadow.shadow_color = Color("0b0706b0")
	shadow.shadow_size = maxi(4, roundi(16.0 * _unit))
	shadow.shadow_offset = Vector2(0.0, 6.0 * _unit)
	_drawer_shadow.add_theme_stylebox_override("panel", shadow)
	var material := _drawer_shade.material as ShaderMaterial
	material.set_shader_parameter("drawer_size", extent / _unit)
	material.set_shader_parameter("crest_center", _drawer_crest_center() / _unit)
	_drawer_rule.queue_redraw()


func _draw_header() -> void:
	if drawer_open:
		return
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
	var reach := minf(_popup_rect.size.x * 0.28, 132.0 * _unit)
	_crest(_drawer_rule, _drawer_crest_center(), reach)
	_drawer_rule.draw_set_transform(Vector2(_popup_rect.size.x * 0.5, _popup_rect.size.y + 7.0 * _unit),
		0.0, Vector2(1.0, -1.0))
	_crest(_drawer_rule, Vector2.ZERO, reach)
	_drawer_rule.draw_set_transform(Vector2.ZERO)


func _drawer_crest_center() -> Vector2:
	return Vector2(_popup_rect.size.x * 0.5, -7.0 * _unit)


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
	var cursor := _hint("Esc", "关闭" if drawer_open else "设置", size.x - inset, y, px)
	if drawer_open:
		cursor = _hint("Enter", "确认", cursor - 14.0 * _unit, y, px)
		_hint("↑↓", "选择", cursor - 14.0 * _unit, y, px)
	else:
		var prompt := "点击高亮建筑交互"
		var x := cursor - 18.0 * _unit - _text_width(prompt, px)
		_draw_hint_text(prompt, Vector2(x, y), px, MUTED)


func _hint(key: String, label: String, right: float, baseline: float, px: int) -> float:
	var label_x := right - _text_width(label, px)
	_draw_hint_text(label, Vector2(label_x, baseline), px, IVORY)
	var key_px := maxi(9, roundi(px * 0.86))
	var key_width := _text_width(key, key_px) + 8.0 * _unit
	var start := label_x - key_width - 5.0 * _unit
	var box := Rect2(Vector2(start, baseline - 14.0 * _unit).round(),
		Vector2(key_width, 17.0 * _unit).round())
	_hints.draw_style_box(_style(Color("d0bda0"), Color("a88d68")), box)
	_draw_hint_text(key, Vector2(start + 4.0 * _unit, baseline - 0.6 * _unit), key_px, Color("29211b"))
	return start


func _draw_hint_text(value: String, point: Vector2, px: int, ink: Color) -> void:
	var position_on_pixel := point.round()
	_hints.draw_string_outline(_sans, position_on_pixel, value, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 2, HINT_OUTLINE)
	_hints.draw_string(_sans, position_on_pixel, value, HORIZONTAL_ALIGNMENT_LEFT, -1, px, ink)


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
	var button := _action(title)
	button.pressed.connect(func(): action_requested.emit(key))
	_header.add_child(button)
	buttons[key] = button


func _action(title: String) -> Button:
	var button := Button.new()
	button.text = title
	button.add_theme_font_override("font", _sans)
	button.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
	button.add_theme_stylebox_override("disabled", StyleBoxEmpty.new())
	button.add_theme_stylebox_override("hover", _style(Color("30241bcc"), Color("867157")))
	button.add_theme_stylebox_override("pressed", _style(Color("51382bdc"), Color("a48863")))
	button.add_theme_stylebox_override("focus", _style(Color.TRANSPARENT, Color("edc78a"), 2))
	button.add_theme_color_override("font_color", WARM)
	button.add_theme_color_override("font_disabled_color", Color("a39178"))
	button.add_theme_color_override("font_outline_color", COAL)
	button.add_theme_constant_override("outline_size", 2)
	for state in ["font_hover_color", "font_focus_color", "font_pressed_color"]:
		button.add_theme_color_override(state, IVORY)
	button.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	return button


func _label(parent: Control, value: String, ink: Color, wrap := false) -> Label:
	var label := Label.new()
	label.text = value
	label.mouse_filter = MOUSE_FILTER_IGNORE
	label.add_theme_font_override("font", _sans)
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
	return _sans.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x


func _wash(parent: Control, role: int) -> ColorRect:
	var item := ColorRect.new()
	item.mouse_filter = MOUSE_FILTER_IGNORE
	var ink := ShaderMaterial.new()
	ink.shader = SHADE
	ink.set_shader_parameter("wash", role)
	item.material = ink
	parent.add_child(item)
	return item


func _overlay(parent: Control, color: Color) -> ColorRect:
	var item := ColorRect.new()
	item.color = color
	item.mouse_filter = MOUSE_FILTER_IGNORE
	parent.add_child(item)
	item.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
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
