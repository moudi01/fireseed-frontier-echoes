extends Button

const NAME_INK := Color("e6daca")
const BRASS := Color("c5af90")
const QUIET_INK := Color("aa9e8b")
const MOSS := Color("7c875a")
const SEPARATOR := Color(0.70, 0.61, 0.47, 0.23)
const NAME_LEFT := 41.0

var _name_label: Label
var _status_label: Label
var _hp_label: Label
var _unit_id := ""
var _large := false
var _selected := false
var _deployed := false
var _health := 0.0
var _bar_left := 0.0
var _bar_width := 0.0


func _init() -> void:
	clip_text = true
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var empty := StyleBoxEmpty.new()
	for state in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		add_theme_stylebox_override(state, empty)
	for item in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color",
			"font_focus_color", "font_disabled_color", "font_outline_color"]:
		add_theme_color_override(item, Color.TRANSPARENT)
	_name_label = _make_label(HORIZONTAL_ALIGNMENT_LEFT)
	_status_label = _make_label(HORIZONTAL_ALIGNMENT_RIGHT)
	_hp_label = _make_label(HORIZONTAL_ALIGNMENT_RIGHT)
	_hp_label.text = "HP"
	add_child(_name_label)
	add_child(_status_label)
	add_child(_hp_label)
	resized.connect(_layout)
	mouse_entered.connect(queue_redraw)
	mouse_exited.connect(queue_redraw)
	focus_entered.connect(queue_redraw)
	focus_exited.connect(queue_redraw)
	button_down.connect(queue_redraw)
	button_up.connect(queue_redraw)


func present(member: Dictionary, member_name: String, selected: bool, large: bool, serif: Font) -> void:
	_unit_id = str(member.get("unit_id", ""))
	_large = large
	_selected = selected
	_deployed = bool(member.get("deployed", false))
	var hp := int(member.get("hp", 0))
	var max_hp := int(member.get("max_hp", 0))
	_health = clampf(float(hp) / float(max_hp), 0.0, 1.0) if max_hp > 0 else 0.0
	var status := "上阵" if _deployed else "预备"
	var current_hp := "HP %d / %d" % [hp, max_hp] if max_hp > 0 else "HP %d" % hp
	tooltip_text = "%s · %s\n%s" % [member_name, status, current_hp]
	var injury_days := int(member.get("injury_days", 0))
	if injury_days > 0:
		tooltip_text += " · 旧伤 %d 日" % injury_days

	text = member_name
	autowrap_mode = TextServer.AUTOWRAP_OFF
	custom_minimum_size.y = 44.0 if large else 39.0
	_name_label.text = member_name
	_status_label.text = status
	_style_label(_name_label, serif, 18 if large else 16, NAME_INK.lightened(0.12) if selected else NAME_INK)
	_style_label(_status_label, serif, 14 if large else 12, BRASS if _deployed else QUIET_INK)
	_style_label(_hp_label, serif, 14 if large else 12, QUIET_INK)
	_layout()


func _layout() -> void:
	var hp_width := 27.0 if _large else 23.0
	var status_width := 33.0 if _large else 28.0
	_bar_width = clampf(size.x * 0.24, 42.0, 88.0)
	_bar_left = size.x - _bar_width - 10.0
	var hp_left := _bar_left - hp_width - 6.0
	var status_left := hp_left - status_width - 14.0
	_status_label.visible = size.x >= (248.0 if _large else 224.0)
	var name_end := status_left if _status_label.visible else hp_left
	_place_label(_name_label, NAME_LEFT, name_end - NAME_LEFT - 7.0)
	_place_label(_hp_label, hp_left, hp_width)
	_place_label(_status_label, status_left, status_width)
	queue_redraw()


func _place_label(label: Label, left: float, width: float) -> void:
	label.position = Vector2(left, 0.0)
	label.size = Vector2(maxf(width, 0.0), size.y)


func _draw() -> void:
	if size.x <= NAME_LEFT or size.y <= 2.0:
		return
	var face := Rect2(Vector2.ZERO, size).grow(-1.0)
	var middle := size.y * 0.5
	if _selected:
		draw_rect(face, Color(0.61, 0.37, 0.26, 0.13))
		draw_line(Vector2(1.5, 5.0), Vector2(1.5, size.y - 5.0), Color("a25c4e"), 2.0)
	if is_hovered() or is_pressed():
		var hover_alpha := 0.17 if is_pressed() else 0.09
		draw_rect(face, Color(0.77, 0.65, 0.49, hover_alpha))
	if has_focus():
		draw_rect(face, Color("c6a281"), false, 1.0)
	draw_line(Vector2(6.0, size.y - 0.5), Vector2(size.x - 4.0, size.y - 0.5), SEPARATOR, 1.0)
	_draw_diamond(self, Vector2(9.5, middle), 2.4, BRASS, _deployed)
	_draw_role(self, Vector2(25.0, middle), _unit_id, _large, BRASS if _deployed else QUIET_INK)

	var bar_height := 7.0 if _large else 6.0
	var track := Rect2(_bar_left, floorf(middle - bar_height * 0.5), _bar_width, bar_height)
	draw_rect(track, Color(0.08, 0.074, 0.057, 0.74))
	draw_rect(track, Color("5e5645"), false, 1.0)
	if _health > 0.0:
		var fill := track.grow(-1.0)
		fill.size.x = maxf(fill.size.x * _health, 1.0)
		draw_rect(fill, MOSS)


static func selected_identity(member: Dictionary, member_name: String, large: bool, serif: Font) -> Control:
	var identity := Control.new()
	identity.mouse_filter = Control.MOUSE_FILTER_IGNORE
	identity.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	identity.custom_minimum_size.y = 51.0 if large else 45.0
	var title := _make_label(HORIZONTAL_ALIGNMENT_LEFT)
	title.text = member_name
	_style_label(title, serif, 19 if large else 16, Color("dfc498"))
	identity.add_child(title)
	var unit_id := str(member.get("unit_id", ""))
	var avatar_width := 54.0 if large else 49.0
	var title_left := avatar_width + 24.0
	identity.resized.connect(func() -> void:
		title.position = Vector2(title_left, 0.0)
		title.size = Vector2(maxf(identity.size.x - title_left - 23.0, 0.0), identity.size.y)
		identity.queue_redraw()
	)
	identity.draw.connect(_draw_identity.bind(identity, title, unit_id, large, avatar_width))
	return identity


static func _make_label(alignment: HorizontalAlignment) -> Label:
	var label := Label.new()
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.horizontal_alignment = alignment
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.clip_text = true
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	return label


static func _style_label(label: Label, serif: Font, pixels: int, ink: Color) -> void:
	if serif != null:
		label.add_theme_font_override("font", serif)
	else:
		label.remove_theme_font_override("font")
	label.add_theme_font_size_override("font_size", pixels)
	label.add_theme_color_override("font_color", ink)


static func _draw_identity(surface: Control, title: Label, unit_id: String, large: bool, avatar_width: float) -> void:
	var middle := surface.size.y * 0.5
	var avatar_height := 43.0 if large else 38.0
	var avatar := Rect2(0.5, floorf(middle - avatar_height * 0.5) + 0.5, avatar_width - 1.0, avatar_height)
	var center := avatar.get_center()
	surface.draw_rect(avatar, Color(0.24, 0.20, 0.16, 0.73))
	surface.draw_rect(avatar, Color("66523e"), false, 1.0)
	var silhouette := Color("877868")
	surface.draw_circle(center + Vector2(0.0, -5.5), 5.7, silhouette, true, -1.0, true)
	surface.draw_colored_polygon(PackedVector2Array([
		center + Vector2(-11.0, 10.0), center + Vector2(-8.0, 5.0), center + Vector2(-3.5, 2.0),
		center + Vector2(3.5, 2.0), center + Vector2(8.0, 5.0), center + Vector2(11.0, 10.0),
	]), silhouette)
	var marker := Vector2(avatar_width + 12.0, middle)
	_draw_diamond(surface, marker, 5.0, Color("a16a55"), false)
	_draw_diamond(surface, marker, 3.0, Color("864137"), true)
	if title.size.x > 0.0:
		var font := title.get_theme_font("font")
		var wanted := font.get_string_size(title.text, HORIZONTAL_ALIGNMENT_LEFT, -1.0,
			title.get_theme_font_size("font_size")).x
		var role_x := title.position.x + minf(wanted, title.size.x) + 11.0
		_draw_role(surface, Vector2(role_x, middle), unit_id, large, BRASS)


static func _draw_diamond(surface: Control, center: Vector2, radius: float, ink: Color, filled: bool) -> void:
	var points := PackedVector2Array([
		center + Vector2(0.0, -radius), center + Vector2(radius, 0.0),
		center + Vector2(0.0, radius), center + Vector2(-radius, 0.0),
	])
	if filled:
		surface.draw_colored_polygon(points, ink)
	else:
		points.append(points[0])
		surface.draw_polyline(points, ink, 1.0, true)


static func _draw_role(surface: Control, center: Vector2, unit_id: String, large: bool, ink: Color) -> void:
	var scale := Vector2.ONE * (1.15 if large else 1.0)
	surface.draw_set_transform(center - scale * 8.0, 0.0, scale)
	match unit_id:
		"S01": # 盾兵
			var shield := PackedVector2Array([Vector2(2.5, 3.5), Vector2(8, 1.5), Vector2(13.5, 3.5),
				Vector2(12.3, 10), Vector2(8, 14.3), Vector2(3.7, 10)])
			surface.draw_colored_polygon(shield, ink.darkened(0.54))
			shield.append(shield[0])
			surface.draw_polyline(shield, ink, 1.05, true)
			surface.draw_line(Vector2(8, 4), Vector2(8, 11), ink, 1.0, true)
		"S02": # 近战兵
			surface.draw_colored_polygon(PackedVector2Array([Vector2(5, 10), Vector2(11, 3),
				Vector2(14.5, 1.5), Vector2(13, 5), Vector2(7, 12)]), ink)
			surface.draw_line(Vector2(3.0, 8.5), Vector2(7.5, 13.0), ink, 1.35, true)
			surface.draw_line(Vector2(2.5, 13.5), Vector2(5.0, 11.0), ink, 1.35, true)
		"S03": # 弓兵
			surface.draw_arc(Vector2(4, 8), 8, -1.10, 1.10, 12, ink, 1.2, true)
			surface.draw_polyline(PackedVector2Array([Vector2(7.6, 1.0), Vector2(6, 8),
				Vector2(7.6, 15.0)]), ink.darkened(0.18), 1.0, true)
			surface.draw_line(Vector2(3, 8), Vector2(14, 8), ink, 1.05, true)
		"M01": # 护运枪卫
			surface.draw_line(Vector2(2, 14), Vector2(12, 4), ink, 1.3, true)
			surface.draw_colored_polygon(PackedVector2Array([Vector2(8.6, 6.1), Vector2(11, 2.5),
				Vector2(15, 1.0), Vector2(13.5, 5), Vector2(10.4, 8.0)]), ink)
		"M02": # 野战药师
			surface.draw_polyline(PackedVector2Array([Vector2(5.5, 2), Vector2(10.5, 2), Vector2(10.5, 5),
				Vector2(13, 8), Vector2(13, 13), Vector2(3, 13), Vector2(3, 8), Vector2(5.5, 5),
				Vector2(5.5, 2)]), ink, 1.15, true)
			surface.draw_line(Vector2(6, 9.7), Vector2(10, 9.7), ink, 1.0, true)
			surface.draw_line(Vector2(8, 7.7), Vector2(8, 11.7), ink, 1.0, true)
		"M03": # 弩机匠
			surface.draw_arc(Vector2(8, 10), 6.2, -2.77, -0.37, 12, ink, 1.2, true)
			surface.draw_line(Vector2(2, 8), Vector2(14, 8), ink.darkened(0.18), 1.0, true)
			surface.draw_line(Vector2(8, 2.5), Vector2(8, 14.5), ink, 1.4, true)
		"M04": # 雾术师
			surface.draw_polyline(PackedVector2Array([Vector2(4, 5), Vector2(10, 5), Vector2(12, 3.4)]), ink, 1.2, true)
			surface.draw_line(Vector2(2, 8.3), Vector2(14, 8.3), ink, 1.2, true)
			surface.draw_line(Vector2(5, 11.6), Vector2(12, 11.6), ink, 1.2, true)
		_:
			_draw_diamond(surface, Vector2(8, 8), 5.1, ink, false)
			surface.draw_circle(Vector2(8, 8), 1.2, ink, true, -1.0, true)
	surface.draw_set_transform(Vector2.ZERO)
