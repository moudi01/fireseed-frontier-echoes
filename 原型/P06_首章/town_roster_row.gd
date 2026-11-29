extends Button

const NAME_INK := Color("e6daca")
const BRASS := Color("c5af90")
const QUIET_INK := Color("aa9e8b")
const MOSS := Color("7c875a")
const SEPARATOR := Color(0.70, 0.61, 0.47, 0.23)
const NAME_LEFT := 39.0

var _name_label: Label
var _status_label: Label
var _hp_label: Label
var _unit_id := ""
var _large := false
var _selected := false
var _deployed := false
var _injured := false
var _health := 0.0
var _bar_left := 0.0
var _bar_width := 0.0
var _interactive := true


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


func present(member: Dictionary, member_name: String, selected: bool, large: bool, font: Font, home := false, interactive := true) -> void:
	_unit_id = str(member.get("unit_id", ""))
	_large = large
	_interactive = interactive
	if not interactive:
		focus_mode = FOCUS_NONE
		mouse_default_cursor_shape = CURSOR_ARROW
		mouse_filter = MOUSE_FILTER_PASS
	_selected = selected
	_deployed = bool(member.get("deployed", false))
	var injury := int(member.get("injury_days", 0))
	_injured = injury > 0
	var hp := int(member.get("hp", 0))
	var maximum := int(member.get("max_hp", 0))
	_health = clampf(float(hp) / float(maximum), 0.0, 1.0) if maximum > 0 else 0.0
	var state := "留城" if home else ("上阵" if _deployed else "预备")
	_status_label.text = "旧伤 %d 日" % injury if _injured else state
	_hp_label.text = "%d/%d" % [hp, maximum]
	tooltip_text = "%s · %s\nHP %s" % [member_name, state, _hp_label.text]
	if _injured:
		tooltip_text += " · " + _status_label.text
	text = member_name
	autowrap_mode = TextServer.AUTOWRAP_OFF
	size_flags_horizontal = SIZE_EXPAND_FILL
	custom_minimum_size.y = 62.0 if large else 54.0
	_name_label.text = member_name
	_style_label(_name_label, font, 18 if large else 16, NAME_INK.lightened(0.12) if selected else NAME_INK)
	var accent := Color("df9c80") if _injured else (BRASS if _deployed else QUIET_INK)
	_style_label(_status_label, font, 15 if large else 13, accent)
	_style_label(_hp_label, font, 15 if large else 13, NAME_INK)
	_layout()


func _layout() -> void:
	var hp_width := ceilf(_label_width(_hp_label)) + 4.0
	var status_width := ceilf(_label_width(_status_label)) + 4.0
	_bar_left = 11.0
	_bar_width = maxf(1.0, size.x - hp_width - 24.0)
	var status_left := size.x - status_width - 9.0
	var first_line := 29.0 if _large else 24.0
	_place_label(_name_label, Rect2(NAME_LEFT, 4.0, status_left - NAME_LEFT - 3.0, first_line))
	_place_label(_status_label, Rect2(status_left, 4.0, status_width, first_line))
	_place_label(_hp_label, Rect2(size.x - hp_width - 9.0, size.y - 24.0, hp_width, 19.0))
	queue_redraw()


func _label_width(label: Label) -> float:
	return label.get_theme_font("font").get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1,
		label.get_theme_font_size("font_size")).x


func _place_label(label: Label, box: Rect2) -> void:
	label.position = box.position
	label.size = Vector2(maxf(box.size.x, 0.0), box.size.y)


func _draw() -> void:
	if size.x <= NAME_LEFT or size.y <= 2.0:
		return
	var face := Rect2(Vector2.ZERO, size).grow(-1.0)
	var upper := 18.0 if _large else 16.0
	draw_rect(face, Color("2b221b"))
	if _selected:
		draw_rect(face, Color("b0765933"))
		draw_rect(Rect2(Vector2(1.0, 3.0), Vector2(3.0, size.y - 6.0)), Color("b64f3e"))
	if _interactive and (is_hovered() or is_pressed()):
		draw_rect(face, Color(0.77, 0.65, 0.49, 0.15 if is_pressed() else 0.08))
	draw_rect(face, Color("c6a281") if has_focus() else SEPARATOR, false, 1.0)
	_draw_diamond(self, Vector2(10.0, upper), 2.7, BRASS if _deployed else QUIET_INK, _deployed)
	_draw_role(self, Vector2(24.0, upper), _unit_id, _large, BRASS if _deployed else QUIET_INK)
	var bar_height := 7.0 if _large else 6.0
	var track := Rect2(_bar_left, size.y - 14.5 - bar_height * 0.5, _bar_width, bar_height)
	draw_rect(track, Color("160f0c"))
	draw_rect(track, Color("655644"), false, 1.0)
	if _health > 0.0:
		var fill := track.grow(-1.0)
		fill.size.x = maxf(fill.size.x * _health, 1.0)
		draw_rect(fill, MOSS)


static func selected_identity(member: Dictionary, member_name: String, large: bool, serif: Font) -> Control:
	var identity := Control.new()
	identity.mouse_filter = Control.MOUSE_FILTER_IGNORE
	identity.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	identity.custom_minimum_size = Vector2(143.0 if large else 124.0, 50.0 if large else 43.0)
	var title := _make_label(HORIZONTAL_ALIGNMENT_LEFT)
	title.text = member_name
	_style_label(title, serif, 19 if large else 16, Color("dfc498"))
	identity.add_child(title)
	var unit_id := str(member.get("unit_id", ""))
	var avatar_width := 45.0 if large else 38.0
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
	var avatar_height := 43.0 if large else 35.0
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
