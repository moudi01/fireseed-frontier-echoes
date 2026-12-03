extends Button

const INK := Color("edddbe")
const WARM := Color("ffeecc")
const FOOTNOTE := Color("d2b78f")

var _title_font: Font
var _smoke: GradientTexture2D
var _mode := ""
var _hint := ""
var _tip := ""
var _large := false
var _readable := false
var _reduced := false
var _hover := 0.0
var _pulse := 0.0
var _tip_alpha := 0.0
var _hover_tween: Tween
var _tip_tween: Tween


func _ready() -> void:
	var empty := StyleBoxEmpty.new()
	for state in ["normal", "hover", "pressed", "disabled", "focus"]:
		add_theme_stylebox_override(state, empty)
	for state in ["font_color", "font_hover_color", "font_pressed_color",
			"font_focus_color", "font_hover_pressed_color", "font_disabled_color"]:
		add_theme_color_override(state, Color.TRANSPARENT)
	var tint := Gradient.new()
	var smoke := Color("15100b")
	tint.offsets = PackedFloat32Array([0.0, 0.17, 0.83, 1.0])
	tint.colors = PackedColorArray([Color(smoke, 0.0), smoke, smoke, Color(smoke, 0.0)])
	_smoke = GradientTexture2D.new()
	_smoke.gradient = tint
	_smoke.width = 256
	_smoke.height = 1
	_smoke.fill_to = Vector2(1, 0)
	mouse_default_cursor_shape = CURSOR_POINTING_HAND
	mouse_entered.connect(_update_hover)
	mouse_exited.connect(_update_hover)
	focus_entered.connect(_update_hover)
	focus_exited.connect(_update_hover)
	visibility_changed.connect(_update_processing)
	set_process(false)


func present(entry: Dictionary, title_font: Font, large: bool, reduced: bool) -> void:
	var next_hint := str(entry.get("locked", ""))
	if _hint != next_hint and _tip_tween != null:
		_tip_tween.kill()
		_tip_alpha = 0.0
	_title_font = title_font
	_large = large
	_readable = entry.get("readable", false)
	_reduced = reduced
	_hint = next_hint
	_mode = "guide" if entry.get("guide", false) else ("locked" if not _hint.is_empty() else "")
	text = str(entry.get("label", ""))
	disabled = entry.get("disabled", false)
	focus_mode = FOCUS_NONE if disabled else FOCUS_ALL
	_update_processing()
	_update_hover()
	queue_redraw()


func show_lock_hint() -> bool:
	if _hint.is_empty():
		return false
	if _tip_tween != null:
		_tip_tween.kill()
	_tip = _hint
	_tip_tween = create_tween()
	_tip_tween.tween_method(_set_tip_alpha, _tip_alpha, 1.0, 0.10).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_tip_tween.tween_interval(1.18)
	_tip_tween.tween_method(_set_tip_alpha, 1.0, 0.0, 0.21)
	return true


func _update_processing() -> void:
	set_process(is_visible_in_tree() and _mode == "guide" and not _reduced)


func _process(delta: float) -> void:
	_pulse = fmod(_pulse + delta, 3.6)
	queue_redraw()


func _update_hover() -> void:
	var target := 1.0 if (is_hovered() or has_focus()) and not disabled else 0.0
	if _hover_tween != null:
		_hover_tween.kill()
	if _reduced or is_equal_approx(target, _hover):
		_set_hover(target)
	else:
		_hover_tween = create_tween()
		_hover_tween.tween_method(_set_hover, _hover, target, 0.13).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func _set_hover(amount: float) -> void:
	_hover = amount
	queue_redraw()


func _set_tip_alpha(amount: float) -> void:
	_tip_alpha = amount
	queue_redraw()


func _draw() -> void:
	if _title_font == null or text.is_empty():
		return
	var px := 25 if _large else 21
	var dim := (0.80 if _readable else 0.45) if disabled or _mode == "locked" else 1.0
	var lift := 0.0 if _reduced else _hover * 3.0
	var center := size.x * 0.5
	var baseline := float(px) - lift
	var has_gem := _mode == "guide"
	var half_ink := _title_font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x * 0.5
	var plaque_w := half_ink * 2.0 + (61.0 if has_gem else 46.0)
	var opacity := 0.96 if _readable else (0.78 + _hover * 0.17) * dim
	draw_texture_rect(_smoke, Rect2(center - plaque_w * 0.5, -6.0 - lift, plaque_w, px + 16),
		false, Color(1.0, 1.0, 1.0, opacity))
	var shift := 11.0 if has_gem else 0.0
	draw_string(_title_font, Vector2(center - half_ink + shift, baseline + 1), text,
		HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color(0.09, 0.06, 0.035, dim))
	draw_string(_title_font, Vector2(center - half_ink + shift, baseline), text,
		HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color(INK.lerp(WARM, _hover), dim))
	if has_focus():
		draw_line(Vector2(center - half_ink + shift, baseline + 5), Vector2(center + half_ink + shift, baseline + 5),
			Color(FOOTNOTE, 0.70), 1.0, true)
	if has_gem:
		var pulse := 0.64 if _reduced else 0.64 + 0.31 * cos(TAU * _pulse / 3.6)
		var gem := Vector2(center - half_ink - 8, baseline - px * 0.34)
		_diamond(gem, 10.5, Color(0.24, 0.093, 0.040, 0.88))
		_diamond(gem, 7.8, Color("ac522b").lerp(Color("ec9a4e"), pulse))
		_diamond(gem, 4.3, Color("ab472c").lerp(Color("f37535"), pulse))
		_caption("点击进入", baseline + 24.0, 15 if _large else 13, 0.92)
	if _tip_alpha > 0.0:
		var tip_y := -16.0 if _reduced else -11.0 - _tip_alpha * 5.0
		_caption(_tip, tip_y, 17 if _large else 15, _tip_alpha)


func caption_rect() -> Rect2:
	var px := 25 if _large else 21
	var width := _title_font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	return Rect2((size.x - width) * 0.5 - 16.0, -6.0, width + 32.0, px + 16.0)


func _caption(copy: String, baseline: float, px: int, alpha: float) -> void:
	var width := _title_font.get_string_size(copy, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var left := (size.x - width) * 0.5
	draw_texture_rect(_smoke, Rect2(left - 22, baseline - px - 3, width + 44, px + 10),
		false, Color(1.0, 1.0, 1.0, alpha * 0.82))
	draw_string(_title_font, Vector2(left, baseline), copy, HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color(FOOTNOTE, alpha))


func _diamond(center: Vector2, radius: float, fill: Color) -> void:
	draw_colored_polygon(PackedVector2Array([center + Vector2(0, -radius), center + Vector2(radius, 0),
		center + Vector2(0, radius), center + Vector2(-radius, 0)]), fill)
