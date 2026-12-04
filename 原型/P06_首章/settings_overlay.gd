extends Control

signal focus_changed(key: String)
signal option_toggled(key: String)
signal volume_changed(value: int)
signal volume_committed
signal reset_requested
signal close_requested
signal return_menu_requested
signal replay_requested

const BackdropShader := preload("res://settings_backdrop.gdshader")
const LicenseReader := preload("res://license_reader.gd")
const HelpReader := preload("res://help_reader.gd")
const DesignSize := Vector2(1376.0, 768.0)
const OpenSeconds := 0.25
const CloseSeconds := 0.15
const FocusSeconds := 0.10
const SwitchSeconds := 0.12
const TrackStart := 711.0
const TrackEnd := 1003.0
const TrackGrabberWidth := 28
const Rows := ["volume", "音效", "音乐", "静音", "大字", "低动态", "战斗数字", "技能特写演出"]
const RowCenters := [219.0, 269.0, 319.0, 369.0, 460.0, 510.0, 560.0, 610.0]
const Footer := ["settings-reset", "settings-back", "settings-licenses", "settings-help", "return-menu", "opening-replay"]
const FooterText := ["恢复默认", "返回", "许可说明", "帮助手册", "返回主菜单", "回看开场字幕"]
const Ivory := Color("eee3ce")
const Bronze := Color("a38b66")
const Iron := Color("555044")
const DeepIron := Color("23211d")

var buttons: Dictionary = {}

var _reader: LicenseReader
var _help_reader: HelpReader
var _serif: Font
var _title_font: FontVariation
var _backdrop := ShaderMaterial.new()
var _canvas := Control.new()
var _chrome := Control.new()
var _hints := Control.new()
var _track := HSlider.new()
var _paper: ImageTexture
var _sweep: GradientTexture2D
var _defaults: Dictionary
var _default_volume: int
var _values: Dictionary = {}
var _switches: Dictionary = {}
var _switch_origins: Dictionary = {}
var _switch_ages: Dictionary = {}
var _order: Array[String] = []
var _active := false
var _reduced := false
var _large := false
var _dragging := false
var _volume := 100
var _opacity := 0.0
var _fade_from := 0.0
var _age := 0.0
var _entry_age_at_close := 0.0
var _thumb_scale := 1.0
var _unit := 1.0
var _focus_key := ""
var _drawn_hint_boxes: Array[Rect2] = []
var _focus_y := float(RowCenters[0])
var _focus_from := float(RowCenters[0])
var _focus_age := FocusSeconds


func compose(serif: Font, defaults: Dictionary, default_volume: int) -> void:
	_serif = serif
	_defaults = defaults
	_default_volume = default_volume
	_title_font = FontVariation.new()
	_title_font.base_font = serif
	_title_font.variation_embolden = 0.45
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var copy := BackBufferCopy.new()
	copy.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
	add_child(copy)
	var shade := ColorRect.new()
	shade.mouse_filter = MOUSE_FILTER_IGNORE
	_backdrop.shader = BackdropShader
	shade.material = _backdrop
	add_child(shade)
	shade.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_canvas.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_canvas)
	_chrome.mouse_filter = MOUSE_FILTER_IGNORE
	_canvas.add_child(_chrome)
	_chrome.draw.connect(_draw_chrome)
	_hints.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_hints)
	_hints.draw.connect(_draw_hints)
	_paper = _paper_texture()
	_sweep = _gradient(PackedFloat32Array([0.0, 0.5, 1.0]), PackedColorArray([
		Color("fff3d200"), Color("fff3d2a0"), Color("fff3d200")]))
	for index in Rows.size():
		var key: String = Rows[index]
		var callback := _cycle_volume if index == 0 else option_toggled.emit.bind(key)
		var button := _make_button(key, "主音量" if index == 0 else key, callback)
		button.position = Vector2(279.0, float(RowCenters[index]) - 24.5)
		button.size = Vector2(809.0, 49.0)
	var volume_button := _button("volume")
	_track.name = "VolumeTrack"
	volume_button.add_child(_track)
	_track.focus_mode = FOCUS_NONE
	_track.accessibility_name = "主音量"
	_track.position = Vector2(TrackStart - volume_button.position.x - TrackGrabberWidth / 2.0, 8.0)
	_track.size = Vector2(TrackEnd - TrackStart + TrackGrabberWidth, 35.0)
	_track.max_value = 100.0
	_track.step = 1.0
	_track.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	_track.scrollable = false
	_track.add_theme_constant_override("center_grabber", 0)
	for style in ["slider", "grabber_area", "grabber_area_highlight"]:
		_track.add_theme_stylebox_override(style, StyleBoxEmpty.new())
	var blank := ImageTexture.create_from_image(Image.create_empty(TrackGrabberWidth, 1, false, Image.FORMAT_RGBA8))
	for icon in ["grabber", "grabber_highlight", "grabber_disabled", "tick"]:
		_track.add_theme_icon_override(icon, blank)
	_track.drag_started.connect(_volume_drag_started)
	_track.drag_ended.connect(_volume_drag_ended)
	_track.value_changed.connect(_change_volume)
	var callbacks := [reset_requested.emit, close_requested.emit, _show_licenses, _show_help,
		return_menu_requested.emit, replay_requested.emit]
	for index in Footer.size():
		_make_button(Footer[index], FooterText[index], callbacks[index])
	resized.connect(_layout)
	get_window().focus_exited.connect(_finish_drag)
	_layout()
	mouse_filter = MOUSE_FILTER_IGNORE
	set_process(false)
	set_process_input(false)
	hide()


func present(values: Dictionary, volume: int, in_session: bool, can_replay: bool) -> void:
	var opening := not _active
	if opening:
		_active = true
		_age = 0.0
		_focus_key = ""
		_dragging = false
		_thumb_scale = 1.0
		mouse_filter = MOUSE_FILTER_STOP
		show()
		set_process_input(true)
	var old_values := _values
	_values = values.duplicate()
	_reduced = bool(values.get("低动态", false))
	_large = bool(values.get("大字", false))
	_volume = clampi(volume, 0, 100)
	_track.set_value_no_signal(float(_volume))
	for key in Rows.slice(1):
		var enabled := bool(_values.get(key, false))
		var state := "开" if enabled else "关"
		if key == "技能特写演出" and enabled and _reduced:
			state = "开，低动态时停用"
		_button(key).accessibility_name = "%s，%s" % [key, state]
		if opening or _reduced:
			_switches[key] = float(enabled)
			_switch_ages[key] = SwitchSeconds
		elif enabled != bool(old_values.get(key, false)):
			_switch_origins[key] = _switches[key]
			_switch_ages[key] = 0.0
	_button("volume").accessibility_name = "主音量，%d%%" % _volume
	_place_controls(in_session, can_replay)
	if opening:
		_button("volume").grab_focus()
	elif not _order.has(_focus_key):
		_button("settings-back").grab_focus()
	if _reduced:
		_age = OpenSeconds
		_thumb_scale = 1.0
		_focus_age = FocusSeconds
		set_process(false)
	else:
		set_process(true)
	_update_effects()


func dismiss(reduced: bool) -> void:
	if not _active:
		return
	_active = false
	if _reader != null:
		_reader.hide()
	if _help_reader != null:
		_help_reader.hide()
	set_process_input(false)
	mouse_filter = MOUSE_FILTER_IGNORE
	_track.mouse_filter = MOUSE_FILTER_IGNORE
	for button: Button in buttons.values():
		button.disabled = true
		button.mouse_filter = MOUSE_FILTER_IGNORE
		button.release_focus()
	_finish_drag()
	if reduced or _opacity <= 0.0:
		hide()
		set_process(false)
		return
	_fade_from = _opacity
	_entry_age_at_close = _age
	_age = 0.0
	set_process(true)


func _make_button(key: String, caption: String, callback: Callable) -> Button:
	var button := Button.new()
	button.accessibility_name = caption
	button.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	for style in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		button.add_theme_stylebox_override(style, StyleBoxEmpty.new())
	buttons[key] = button
	_canvas.add_child(button)
	button.pressed.connect(callback)
	button.focus_entered.connect(_set_focus.bind(key))
	button.mouse_entered.connect(_chrome.queue_redraw)
	button.mouse_exited.connect(_chrome.queue_redraw)
	return button


func _button(key: String) -> Button:
	return buttons[key]


func _show_licenses() -> void:
	if _reader == null:
		_reader = LicenseReader.new()
		add_child(_reader)
		_reader.visibility_changed.connect(_restore_reader_focus.bind(_reader, "settings-licenses"))
	_reader.present(_large)


func _show_help() -> void:
	if _help_reader == null:
		_help_reader = HelpReader.new()
		add_child(_help_reader)
		_help_reader.visibility_changed.connect(_restore_reader_focus.bind(_help_reader, "settings-help"))
	_help_reader.present(_large)


func _restore_reader_focus(reader: Window, key: String) -> void:
	if _active and not reader.visible:
		_button(key).grab_focus.call_deferred()


func _place_controls(in_session: bool, can_replay: bool) -> void:
	_order.assign(Rows)
	_track.mouse_filter = MOUSE_FILTER_STOP
	for key in Rows:
		_button(key).disabled = false
		_button(key).mouse_filter = MOUSE_FILTER_STOP
	var reset := _button("settings-reset")
	reset.disabled = _at_defaults()
	var footer_count := 4 + int(in_session) + int(in_session and can_replay)
	var gap := 20.0
	var widths := PackedFloat32Array()
	var total_width := gap * (footer_count - 1)
	for index in footer_count:
		var text_width := _serif.get_string_size(FooterText[index], HORIZONTAL_ALIGNMENT_LEFT, -1, _footer_font_size()).x
		var width := maxf(150.0, ceilf(text_width) + 44.0)
		widths.append(width)
		total_width += width
	var left := (DesignSize.x - total_width) * 0.5
	for index in Footer.size():
		var key: String = Footer[index]
		var button := _button(key)
		button.visible = index < footer_count
		button.mouse_filter = MOUSE_FILTER_STOP
		if index != 0:
			button.disabled = false
		if button.visible and not button.disabled:
			_order.append(key)
		if button.visible:
			button.position = Vector2(left, 675.0)
			button.size = Vector2(widths[index], 42.0)
			left += widths[index] + gap


func _layout() -> void:
	_unit = minf(size.x / DesignSize.x, size.y / DesignSize.y)
	if _unit <= 0.0:
		return
	_position_panel()
	_hints.scale = Vector2.ONE * _unit
	_hints.position = size
	_hints.queue_redraw()


func _position_panel() -> void:
	var shrink := 1.0 if _active else 1.0 - 0.02 * _ease_out(_age / CloseSeconds)
	_canvas.scale = Vector2.ONE * (_unit * shrink)
	_canvas.position = (size - DesignSize * _canvas.scale) * 0.5


func _input(event: InputEvent) -> void:
	if not _active or (_reader != null and _reader.visible) or (_help_reader != null and _help_reader.visible):
		return
	var direction := int(event.is_action_pressed("ui_down", true)) - int(event.is_action_pressed("ui_up", true))
	if event.is_action_pressed("ui_focus_next"):
		direction = 1
	elif event.is_action_pressed("ui_focus_prev"):
		direction = -1
	if direction != 0:
		var index := _order.find(_focus_key)
		_button(_order[posmod(index + direction, _order.size())]).grab_focus()
		get_viewport().set_input_as_handled()
		return
	var horizontal := int(event.is_action_pressed("ui_right", true)) - int(event.is_action_pressed("ui_left", true))
	if horizontal == 0:
		return
	if _focus_key == "volume":
		_commit_volume(_volume + horizontal * 5)
	get_viewport().set_input_as_handled()


func _set_focus(key: String) -> void:
	if not _active or _focus_key == key:
		return
	var previous := _focus_key
	_focus_key = key
	var index := Rows.find(key)
	if index >= 0:
		_focus_from = _focus_y
		_focus_age = 0.0 if Rows.has(previous) and not _reduced else FocusSeconds
		if _focus_age == FocusSeconds:
			_focus_y = RowCenters[index]
	_chrome.queue_redraw()
	if not _reduced:
		set_process(true)
	focus_changed.emit(key)


func _volume_drag_started() -> void:
	_dragging = true
	_button("volume").grab_focus()
	if not _reduced:
		set_process(true)


func _volume_drag_ended(_changed: bool) -> void:
	_finish_drag()


func _finish_drag() -> void:
	if _dragging:
		_dragging = false
		volume_committed.emit()


func _cycle_volume() -> void:
	_commit_volume(maxi(0, _volume - 25) if _volume > 0 else 100)


func _commit_volume(value: int) -> void:
	if clampi(value, 0, 100) == _volume:
		return
	_track.set_value_no_signal(float(value))
	_change_volume(value)
	volume_committed.emit()


func _change_volume(value: float) -> void:
	var percentage := clampi(roundi(value), 0, 100)
	if _volume == percentage:
		return
	_volume = percentage
	_button("volume").accessibility_name = "主音量，%d%%" % _volume
	_chrome.queue_redraw()
	volume_changed.emit(_volume)


func _process(delta: float) -> void:
	_age += delta
	if not _active:
		if _age >= CloseSeconds:
			hide()
			set_process(false)
			return
		_update_effects()
		return
	var animating := _age < OpenSeconds
	var focus_index := Rows.find(_focus_key)
	if focus_index >= 0 and _focus_age < FocusSeconds:
		_focus_age = minf(_focus_age + delta, FocusSeconds)
		var rest := 1.0 - _focus_age / FocusSeconds
		_focus_y = lerpf(_focus_from, RowCenters[focus_index], 1.0 - rest * rest)
		animating = animating or _focus_age < FocusSeconds
	for key in Rows.slice(1):
		var age: float = _switch_ages[key]
		if age >= SwitchSeconds:
			continue
		age = minf(age + delta, SwitchSeconds)
		_switch_ages[key] = age
		var p := age / SwitchSeconds - 1.0
		var rebound := 1.0 + 2.2 * p * p * p + 1.2 * p * p
		_switches[key] = lerpf(_switch_origins[key], float(bool(_values[key])), rebound)
		animating = animating or age < SwitchSeconds
	var target := 1.12 if _dragging else 1.0
	_thumb_scale = move_toward(_thumb_scale, target, delta * 3.3)
	_update_effects()
	set_process(animating or _dragging or not is_equal_approx(_thumb_scale, target))


func _update_effects() -> void:
	_opacity = _ease_out(_age / OpenSeconds) if _active else _fade_from * (1.0 - _ease_out(_age / CloseSeconds))
	_position_panel()
	var entry_age := _age if _active else _entry_age_at_close
	var shade := _ease_out(entry_age / 0.18) * (1.0 if _active else 1.0 - _ease_out(_age / CloseSeconds))
	_backdrop.set_shader_parameter("strength", shade)
	_backdrop.set_shader_parameter("blur_radius", 6.0 * shade)
	_chrome.queue_redraw()
	_hints.queue_redraw()


func _ease_out(progress: float) -> float:
	var rest := 1.0 - clampf(progress, 0.0, 1.0)
	return 1.0 - rest * rest * rest


func _gradient(offsets: PackedFloat32Array, colors: PackedColorArray) -> GradientTexture2D:
	var ramp := Gradient.new()
	ramp.offsets = offsets
	ramp.colors = colors
	var texture := GradientTexture2D.new()
	texture.width = 512
	texture.height = 1
	texture.gradient = ramp
	return texture


func _paper_texture() -> ImageTexture:
	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array([0.0, 0.075, 0.20, 0.49, 0.77, 0.94, 1.0])
	ramp.colors = PackedColorArray([Color("64402500"), Color("a5784638"), Color("dfba83df"),
		Color("eddbb7f6"), Color("d9b27bd9"), Color("a77d4d4a"), Color("60482d00")])
	var detail := Image.create_empty(256, 48, false, Image.FORMAT_RGBA8)
	for x in detail.get_width():
		var ink := ramp.sample(float(x) / float(detail.get_width() - 1))
		for y in detail.get_height():
			var edge := absf(2.0 * float(y) / float(detail.get_height() - 1) - 1.0)
			var opacity := ink.a * (1.0 - smoothstep(0.38, 1.0, edge))
			detail.set_pixel(x, y, Color(ink, opacity))
	return ImageTexture.create_from_image(detail)


func _draw_chrome() -> void:
	if _opacity <= 0.0:
		return
	var entry_age := _age if _active else _entry_age_at_close
	var ornament_progress := _ease_out((entry_age - 0.04) / 0.16)
	var title_fade := ornament_progress
	if not _active:
		var remaining := 1.0 - _ease_out(_age / CloseSeconds)
		ornament_progress *= remaining
		title_fade *= remaining
	var title_y := 87.0 + (8.0 * (1.0 - title_fade) if _active else 0.0)
	_draw_gear(Vector2(584.0, title_y), title_fade)
	_text(_chrome, "设置", Vector2(687.0, title_y), 56 if _large else 50, Ivory, title_fade,
		HORIZONTAL_ALIGNMENT_CENTER, _title_font)
	_draw_rule(136.0, 180.0 * ornament_progress, true, _opacity)
	_draw_rule(647.0, 397.0 * ornament_progress, false, _opacity)
	_draw_section("音频", 161.0, 66.0, _row_reveal(0))
	_draw_section("显示与辅助", 402.0, 127.0, _row_reveal(4))
	if Rows.has(_focus_key):
		_draw_paper_focus(_focus_y, _row_reveal(Rows.find(_focus_key)))
	for index in Rows.size():
		_draw_row(index, _row_reveal(index))
	_draw_footer()


func _row_reveal(index: int) -> float:
	if _reduced:
		return _opacity
	var entry_age := _age if _active else _entry_age_at_close
	var appearance := _ease_out((entry_age - (0.08 + float(index) * 0.017)) / 0.05)
	return appearance * (1.0 if _active else 1.0 - _ease_out(_age / CloseSeconds))


func _draw_section(label: String, y: float, width: float, alpha: float) -> void:
	var left := 294.0
	var shape := PackedVector2Array([Vector2(left, y + 30.0), Vector2(left, y + 5.0), Vector2(left + 5.0, y),
		Vector2(left + width - 5.0, y), Vector2(left + width, y + 5.0), Vector2(left + width, y + 30.0)])
	_chrome.draw_colored_polygon(shape, _tint(Color("3f3529"), alpha))
	_chrome.draw_polyline(shape, _tint(Color("796244"), alpha * 0.64), 1.0, true)
	_line(Vector2(left, y + 30.0), Vector2(1084.0, y + 30.0), Iron, alpha, 1.0)
	_text(_chrome, label, Vector2(left + 12.0, y + 14.5), 21 if _large else 18, Color("c9ac82"), alpha)


func _draw_row(index: int, alpha: float) -> void:
	var key: String = Rows[index]
	var y: float = RowCenters[index]
	var offset := (1.0 - alpha) * 6.0 if _active else 0.0
	if index < Rows.size() - 1:
		_line(Vector2(294.0, y + 25.0), Vector2(1084.0, y + 25.0), Iron, alpha * 0.72, 1.0)
	var button := _button(key)
	if _active and button.is_hovered() and key != _focus_key:
		_chrome.draw_texture_rect(_paper, Rect2(270, y - 24, 834, 48), false, Color(1.0, 1.0, 1.0, alpha * 0.15))
	y += offset
	if index == 0:
		_draw_volume(y, alpha)
	else:
		_draw_switch(key, y, alpha)
	_text(_chrome, "主音量" if key == "volume" else key, Vector2(306.0, y), 28 if _large else 24, Ivory, alpha)
	if key == "技能特写演出" and _values[key] and _reduced:
		_text(_chrome, "低动态时停用", Vector2(506.0, y), 22 if _large else 19, Color("c9ac82"), alpha)


func _draw_paper_focus(y: float, alpha: float) -> void:
	var rect := Rect2(267.0, y - 27.0, 841.0, 54.0)
	_chrome.draw_texture_rect(_paper, rect.grow(6.0), false, Color(0.72, 0.42, 0.22, alpha * 0.26))
	_chrome.draw_texture_rect(_paper, rect, false, Color(1.0, 0.95, 0.86, alpha * 0.89))
	if _active and not _reduced and _age > 0.13 and _age < OpenSeconds:
		var sweep_progress := (_age - 0.13) / 0.12
		var sweep_x := lerpf(300.0, 933.0, sweep_progress)
		_chrome.draw_texture_rect(_sweep, Rect2(sweep_x, y - 18.0, 132.0, 36.0), false,
			Color(1.0, 1.0, 1.0, alpha * 0.55 * sin(PI * sweep_progress)))
	_diamond(Vector2(286.0, y), Vector2(6.5, 7.5), Color("9e412b"), Color("bd875f"), alpha)


func _draw_volume(y: float, alpha: float) -> void:
	var rod := Rect2(697.0, y - 9.0, 319.0, 18.0)
	_plate(rod, 11.0, Color("221b17"), Color("a09175"), alpha)
	_plate(rod.grow(-3.0), 8.0, Color("332a24"), Color("52453a"), alpha)
	var x := lerpf(TrackStart, TrackEnd, float(_volume) / 100.0)
	if _volume > 0:
		var fill := Rect2(704.0, y - 4.0, x - 704.0, 8.0)
		_plate(fill, 4.0, Color("6d2521"), Color("412019"), alpha)
		_line(Vector2(708.0, y - 2.0), Vector2(x, y - 2.0), Color("a54435"), alpha, 1.0)
	for tick in 9:
		var tick_x := lerpf(TrackStart, TrackEnd, float(tick) / 8.0)
		var tick_length := 6.0 if tick % 2 == 0 else 4.0
		_line(Vector2(tick_x, y + 14.0), Vector2(tick_x, y + 14.0 + tick_length), Color("685945"), alpha, 1.0)
		_line(Vector2(tick_x + 1.0, y + 14.0), Vector2(tick_x + 1.0, y + 14.0 + tick_length),
			Color("dfc9a4"), alpha * 0.42, 1.0)
	var thumb := Vector2(x, y)
	_diamond(thumb, Vector2(13.0, 14.0) * _thumb_scale, Color("31241d"), Color("a6987f"), alpha)
	_diamond(thumb, Vector2(9.0, 10.0) * _thumb_scale, Color("934436"), Color("ce9277"), alpha)
	_text(_chrome, "%d%%" % _volume, Vector2(1085.0, y), 25 if _large else 22, Ivory, alpha, HORIZONTAL_ALIGNMENT_RIGHT)


func _draw_switch(key: String, y: float, alpha: float) -> void:
	var travel: float = _switches[key]
	var amount := clampf(travel, 0.0, 1.0)
	var bounce := 1.0 + 0.04 * sin(PI * float(_switch_ages[key]) / SwitchSeconds)
	_chrome.draw_set_transform(Vector2(1037.0, y) * (1.0 - bounce), 0.0, Vector2.ONE * bounce)
	var bezel := Rect2(991.0, y - 16.0, 92.0, 32.0)
	_plate(bezel.grow(2.0), 14.0, Color("141310"), Color("221e19"), alpha)
	_plate(bezel, 13.0, Color("43403a").lerp(Color("60312b"), amount), Color("787065"), alpha)
	var inset := bezel.grow(-3.0)
	_plate(inset, 11.0, Color("2b2925").lerp(Color("702922"), amount), Color("1e1b18"), alpha)
	_line(Vector2(1006.0, y - 11.0), Vector2(1068.0, y - 11.0),
		Color("74695a").lerp(Color("bc6b53"), amount), alpha * 0.57, 1.0)
	_line(Vector2(1006.0, y + 11.0), Vector2(1068.0, y + 11.0),
		Color("7c705e").lerp(Color("d0765a"), amount), alpha * 0.27, 1.0)
	var center := Vector2(lerpf(1008.0, 1066.0, travel), y)
	_diamond(center, Vector2(14.0, 15.0), Color("231d19"), Color("8a7664"), alpha)
	_diamond(center, Vector2(11.0, 12.0), Color("59534a").lerp(Color("9a4939"), amount),
		Color("958c7d").lerp(Color("d39275"), amount), alpha)
	_text(_chrome, "开" if _values[key] else "关", Vector2(1037.0, y), 23 if _large else 20,
		Ivory if _values[key] else Color("c4b395"), alpha, HORIZONTAL_ALIGNMENT_CENTER)
	_chrome.draw_set_transform(Vector2.ZERO)


func _draw_footer() -> void:
	var alpha := _opacity
	for index in Footer.size():
		var key: String = Footer[index]
		var button := _button(key)
		if not button.visible:
			continue
		var rect := Rect2(button.position, button.size)
		var focused := key == _focus_key
		if focused or button.is_hovered():
			_chrome.draw_texture_rect(_paper, rect.grow(-2.0), false, Color(0.60, 0.37, 0.21, alpha * 0.6))
		if not button.disabled or not _active:
			_chrome.draw_rect(rect, _tint(Bronze if focused else Iron, alpha), false, 1.0)
			_chrome.draw_rect(rect.grow(-2.0), _tint(Color("846a49"), alpha * 0.21), false, 1.0)
		if focused:
			_diamond(Vector2(rect.position.x + 14.0, rect.get_center().y), Vector2(4.0, 5.0),
				Color("a34b36"), Color("bd875f"), alpha)
		var dimmed := key == "settings-reset" and _at_defaults()
		_text(_chrome, FooterText[index], rect.get_center(), _footer_font_size(),
			Color("8c8274") if dimmed else Ivory, alpha, HORIZONTAL_ALIGNMENT_CENTER)


func _footer_font_size() -> int:
	return 26 if _large else 23


func _at_defaults() -> bool:
	return _volume == _default_volume and _values == _defaults


func _draw_hints() -> void:
	_drawn_hint_boxes.clear()
	var x := -27.0
	var y := -23.0 if _large else -20.0
	var px := 19 if _large else 17
	var keys := ["Esc", "Enter", "←→", "↑↓"]
	var labels := ["返回", "切换", "调节", "选择"]
	for index in keys.size():
		var label: String = labels[index]
		_text(_hints, label, Vector2(x, y), px, Color("c6b69a"), _opacity, HORIZONTAL_ALIGNMENT_RIGHT)
		x -= _serif.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x + 6.0
		var key: String = keys[index]
		var key_px := px - 3
		_text(_hints, key, Vector2(x - 3.0, y), key_px, Ivory, _opacity * 0.95, HORIZONTAL_ALIGNMENT_RIGHT)
		var width := _serif.get_string_size(key, HORIZONTAL_ALIGNMENT_LEFT, -1, key_px).x + 6.0
		var box := Rect2(x - width, y - 10.0, width, 20.0)
		_drawn_hint_boxes.append(box)
		_hints.draw_rect(box, _tint(Bronze, _opacity * 0.68), false, 1.0)
		x -= width + 14.0


func _draw_rule(y: float, half: float, header: bool, alpha: float) -> void:
	var center := Vector2(688.0, y)
	for direction in [-1.0, 1.0]:
		var end := center + Vector2(half * direction, 0.0)
		if half > 19.0:
			var elbow := center + Vector2(24.0 * direction, 0.0)
			_line(end, elbow, Color("726652"), alpha, 1.0)
			_line(elbow, center + Vector2(9.0 * direction, 6.0 if header else 2.0), Iron, alpha, 1.0)
			if header:
				_line(center + Vector2(20.0 * direction, 4.0), end.lerp(center, 0.38) + Vector2(0.0, 4.0), Iron, alpha, 1.0)
			_diamond(end + Vector2(-7.0 * direction, 0.0), Vector2(6.0, 2.5), DeepIron, Iron, alpha)
	var point := Vector2(10.0, 14.0) if header else Vector2(8.0, 8.0)
	_diamond(center, point, Color("462620") if header else DeepIron, Color("755340") if header else Iron, alpha)
	_diamond(center, point * 0.62, Color("9d3f2c") if header else DeepIron, Bronze, alpha)


func _draw_gear(center: Vector2, alpha: float) -> void:
	var profile := PackedVector2Array()
	var radii := [28.0, 34.5, 34.5, 28.0]
	var corners := [0.0, 0.18, 0.59, 0.79]
	for tooth in 12:
		for edge in 4:
			var angle := (float(tooth) + float(corners[edge])) * TAU / 12.0
			profile.append(center + Vector2.from_angle(angle) * float(radii[edge]))
	_chrome.draw_colored_polygon(profile, _tint(Color("59564d"), alpha))
	profile.append(profile[0])
	_chrome.draw_polyline(profile, _tint(Color("88806d"), alpha), 1.0, true)
	_chrome.draw_circle(center, 25.5, _tint(Color("27251f"), alpha), true, -1.0, true)
	for ring in [24.0, 20.0, 12.0]:
		_chrome.draw_circle(center, ring, _tint(Color("797261"), alpha * 0.83), false, 1.2, true)
	for spoke in 4:
		var axis := Vector2.from_angle(float(spoke) * TAU / 4.0)
		_line(center + axis * 11.0, center + axis * 24.0, Color("514d43"), alpha, 5.0)
		_line(center + axis * 12.0 + axis.orthogonal(), center + axis * 21.0 + axis.orthogonal(),
			Color("8a8270"), alpha, 1.0)
	_chrome.draw_circle(center, 10.0, _tint(Color("151510"), alpha), true, -1.0, true)
	_chrome.draw_circle(center, 9.0, _tint(Color("746855"), alpha), false, 1.1, true)
	_chrome.draw_arc(center, 26.5, PI, 1.71 * PI, 32, _tint(Color("a09880"), alpha * 0.77), 1.0, true)


func _plate(rect: Rect2, cut: float, fill: Color, edge: Color, alpha: float) -> void:
	var a := rect.position
	var b := rect.end
	var mid := rect.get_center().y
	var vertices := PackedVector2Array([Vector2(a.x + cut, a.y), Vector2(b.x - cut, a.y),
		Vector2(b.x, mid), Vector2(b.x - cut, b.y), Vector2(a.x + cut, b.y), Vector2(a.x, mid)])
	_chrome.draw_colored_polygon(vertices, _tint(fill, alpha))
	vertices.append(vertices[0])
	_chrome.draw_polyline(vertices, _tint(edge, alpha), 1.05, true)


func _diamond(center: Vector2, radius: Vector2, fill: Color, edge: Color, alpha: float) -> void:
	var vertices := PackedVector2Array([center - Vector2(0.0, radius.y), center + Vector2(radius.x, 0.0),
		center + Vector2(0.0, radius.y), center - Vector2(radius.x, 0.0)])
	_chrome.draw_colored_polygon(vertices, _tint(fill, alpha))
	_line(vertices[0], vertices[1], edge, alpha, 1.0)
	_line(vertices[0], vertices[3], edge, alpha, 1.0)
	_line(vertices[2], vertices[1], edge, alpha * 0.57, 1.0)
	_line(vertices[2], vertices[3], edge, alpha * 0.57, 1.0)


func _line(start: Vector2, end: Vector2, color: Color, alpha: float, width: float) -> void:
	_chrome.draw_line(start, end, _tint(color, alpha), width, true)


func _text(surface: Control, label: String, center: Vector2, px: int, color: Color, alpha: float,
		alignment := HORIZONTAL_ALIGNMENT_LEFT, typeface: Font = null) -> void:
	var font := _serif if typeface == null else typeface
	var origin := center + Vector2(0.0, (font.get_ascent(px) - font.get_descent(px)) * 0.5)
	if alignment != HORIZONTAL_ALIGNMENT_LEFT:
		var width := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		origin.x -= width if alignment == HORIZONTAL_ALIGNMENT_RIGHT else width * 0.5
	surface.draw_string(font, origin + Vector2(0.0, 1.0), label, HORIZONTAL_ALIGNMENT_LEFT, -1.0, px,
		_tint(Color("110c08"), alpha * 0.86))
	surface.draw_string(font, origin, label, HORIZONTAL_ALIGNMENT_LEFT, -1.0, px, _tint(color, alpha))


func _tint(color: Color, alpha: float) -> Color:
	return Color(color, color.a * alpha)
