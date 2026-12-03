extends Button

const DEPLOYED_BG := Color("3a2d20")
const DEPLOYED_BORDER := Color("8c7453")
const DEPLOYED_STRIPE := Color("c79e5c")
const DEPLOYED_NAME := Color("f2e6d2")
const DEPLOYED_PILL_BG := Color("c79e5c")
const DEPLOYED_PILL_INK := Color("1d150e")
const DEPLOYED_ICON := Color("dfc191")
const DEPLOYED_HP := Color("7d9458")

const RESERVE_BG := Color("1c1612")
const RESERVE_BORDER := Color("44392e")
const RESERVE_NAME := Color("8e8273")
const RESERVE_PILL_BG := Color("2e261f")
const RESERVE_PILL_BORDER := Color("4a3f34")
const RESERVE_PILL_INK := Color("8f8272")
const RESERVE_ICON := Color("6e6357")
const RESERVE_HP := Color("525846")

const INJURED_PILL_BG := Color("472718")
const INJURED_PILL_BORDER := Color("df9362")
const INJURED_PILL_INK := Color("f4b487")

const NAME_INK := Color("f2e6d2")
const BRASS := Color("c5af90")
const QUIET_INK := Color("8e8273")
const MOSS := Color("7d9458")
const NAME_LEFT := 41.0

var _name_label: Label
var _status_label: Label
var _hp_label: Label
var _unit_id := ""
var _large := false
var _selected := false
var _deployed := false
var _home := false
var _injured := false
var _health := 0.0
var _bar_left := 0.0
var _bar_width := 0.0
var _pill_rect := Rect2()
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
	_status_label = _make_label(HORIZONTAL_ALIGNMENT_CENTER)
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
	_home = home
	if not interactive:
		focus_mode = FOCUS_NONE
		mouse_default_cursor_shape = CURSOR_ARROW
		mouse_filter = MOUSE_FILTER_PASS
	_selected = selected
	_deployed = bool(member.get("deployed", false)) and not home
	var injury := int(member.get("injury_days", 0))
	_injured = injury > 0
	var hp := int(member.get("hp", 0))
	var maximum := int(member.get("max_hp", 0))
	_health = clampf(float(hp) / float(maximum), 0.0, 1.0) if maximum > 0 else 0.0
	var state := "留城" if home else ("上阵" if _deployed else "预备")
	_status_label.text = "旧伤 %d 日" % injury if _injured else state
	_hp_label.text = "%d/%d" % [hp, maximum]
	tooltip_text = "%s · %s\n生命 %s" % [member_name, state, _hp_label.text]
	if _injured:
		tooltip_text += " · " + _status_label.text
	text = member_name
	autowrap_mode = TextServer.AUTOWRAP_OFF
	size_flags_horizontal = SIZE_EXPAND_FILL
	custom_minimum_size.y = 64.0 if large else 56.0
	_name_label.text = member_name
	var name_ink := DEPLOYED_NAME if _deployed else (RESERVE_NAME.lightened(0.22) if selected else RESERVE_NAME)
	if _deployed and selected:
		name_ink = Color("fff6e5")
	_style_label(_name_label, font, 18 if large else 16, name_ink)
	var status_ink := INJURED_PILL_INK if _injured else (DEPLOYED_PILL_INK if _deployed else RESERVE_PILL_INK)
	_style_label(_status_label, font, 14 if large else 12, status_ink)
	var hp_ink := DEPLOYED_NAME if _deployed else Color("827668")
	_style_label(_hp_label, font, 15 if large else 13, hp_ink)
	_layout()


func _layout() -> void:
	var hp_width := ceilf(_label_width(_hp_label)) + 4.0
	var pill_pad_x := 8.0 if _large else 7.0
	var pill_w := ceilf(_label_width(_status_label)) + pill_pad_x * 2.0
	var pill_h := 24.0 if _large else 20.0
	var pill_y := 5.0 if _large else 5.0
	_pill_rect = Rect2(size.x - pill_w - 8.0, pill_y, pill_w, pill_h)
	_bar_left = 12.0
	_bar_width = maxf(1.0, size.x - hp_width - 25.0)
	var first_line := 28.0 if _large else 24.0
	_place_label(_name_label, Rect2(NAME_LEFT, 4.0, _pill_rect.position.x - NAME_LEFT - 5.0, first_line))
	_place_label(_status_label, _pill_rect)
	_place_label(_hp_label, Rect2(size.x - hp_width - 8.0, size.y - 24.0, hp_width, 19.0))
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
	var bg := DEPLOYED_BG if _deployed else RESERVE_BG
	var border := DEPLOYED_BORDER if _deployed else RESERVE_BORDER
	draw_rect(face, bg)
	if _deployed:
		draw_rect(Rect2(Vector2(1.0, 2.0), Vector2(3.0, size.y - 4.0)), DEPLOYED_STRIPE)
	if _selected:
		draw_rect(face, Color("b6553e2e") if _deployed else Color("b0765924"))
		draw_rect(Rect2(Vector2(1.0, 2.0), Vector2(3.5, size.y - 4.0)), Color("d65a42"))
	if _interactive and (is_hovered() or is_pressed()):
		draw_rect(face, Color(0.82, 0.68, 0.49, 0.16 if is_pressed() else 0.09))
	var frame_color := Color("dfb885") if has_focus() else (Color("c88464") if _selected else border)
	draw_rect(face, frame_color, false, 1.0)
	var icon_ink := DEPLOYED_ICON if _deployed else RESERVE_ICON
	_draw_diamond(self, Vector2(12.0, upper), 2.8, icon_ink, _deployed)
	_draw_role(self, Vector2(26.0, upper), _unit_id, _large, icon_ink)
	# Status badge capsule (top right)
	var pill_box := StyleBoxFlat.new()
	pill_box.set_corner_radius_all(4)
	if _injured:
		pill_box.bg_color = INJURED_PILL_BG
		pill_box.border_color = INJURED_PILL_BORDER
		pill_box.set_border_width_all(1)
	elif _deployed:
		pill_box.bg_color = DEPLOYED_PILL_BG
		pill_box.border_color = Color("e3bf82")
		pill_box.set_border_width_all(1)
	else:
		pill_box.bg_color = RESERVE_PILL_BG
		pill_box.border_color = RESERVE_PILL_BORDER
		pill_box.set_border_width_all(1)
	draw_style_box(pill_box, _pill_rect)
	var bar_height := 7.0 if _large else 6.0
	var track := Rect2(_bar_left, size.y - 14.5 - bar_height * 0.5, _bar_width, bar_height)
	draw_rect(track, Color("17100c") if _deployed else Color("120e0b"))
	draw_rect(track, Color("725f49") if _deployed else Color("3b322a"), false, 1.0)
	if _health > 0.0:
		var fill := track.grow(-1.0)
		fill.size.x = maxf(fill.size.x * _health, 1.0)
		draw_rect(fill, DEPLOYED_HP if _deployed else RESERVE_HP)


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
