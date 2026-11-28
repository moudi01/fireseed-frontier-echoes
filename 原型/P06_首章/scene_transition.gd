extends ColorRect

enum Kind { EMBER, INK, FLASH }

const TRANSITION_SHADER := preload("res://scene_transition.gdshader")
const PLATE_TINT := Color("cfc7be")
const BACKDROP := Color("121513")
const WARM_BLACK := Color("120f0d")
const FLASH_COLOR := Color("7d635f")

var _transition_material: ShaderMaterial
var _kind: int = Kind.EMBER
var _reduced := false
var _old_shot := Rect2()
var _new_shot := Rect2()
var _old_texture_size := Vector2.ZERO
var _new_texture_size := Vector2.ZERO
var _outgoing_zoom := 1.0


func _init() -> void:
	hide()
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_transition_material = ShaderMaterial.new()
	_transition_material.shader = TRANSITION_SHADER
	_transition_material.set_shader_parameter("plate_tint", PLATE_TINT)
	_transition_material.set_shader_parameter("backdrop", BACKDROP)
	_transition_material.set_shader_parameter("warm_black", WARM_BLACK)
	_transition_material.set_shader_parameter("flash_color", FLASH_COLOR)
	material = _transition_material
	resized.connect(_apply_projection)


static func duration(kind: int, reduced: bool) -> float:
	if reduced:
		return 0.25
	match kind:
		Kind.INK: return 0.90
		Kind.FLASH: return 0.35
		_: return 0.65


static func sample(kind: int, elapsed: float, reduced: bool) -> Dictionary:
	var seconds := clampf(elapsed, 0.0, duration(kind, reduced))
	var frame := {
		"text_new": false,
		"text_alpha": 1.0,
		"text_offset": 0.0,
		"header_new": false,
		"header_alpha": 1.0,
		"header_reveal": 1.0,
		"gem": 0.0,
		"play_cue": false,
	}
	if reduced:
		var phase := seconds / duration(kind, true)
		frame.text_new = phase >= 0.50
		frame.text_alpha = absf(phase * 2.0 - 1.0)
		frame.header_new = frame.text_new
		frame.header_alpha = frame.text_alpha
		return frame
	match kind:
		Kind.INK:
			frame.header_new = seconds >= 0.26
			frame.text_new = seconds >= 0.60
			var old_alpha := 1.0 - _ease_in_out_sine(_interval(seconds, 0.0, 0.26))
			frame.text_alpha = _ease_out_sine(_interval(seconds, 0.60, 0.86)) if frame.text_new else old_alpha
			if frame.header_new:
				frame.header_alpha = _ease_out_sine(_interval(seconds, 0.38, 0.60))
				frame.header_reveal = _interval(seconds, 0.38, 0.60)
			else:
				frame.header_alpha = old_alpha
			frame.play_cue = seconds >= 0.38
		Kind.FLASH:
			frame.text_new = seconds >= 0.06
			frame.header_new = frame.text_new
			frame.play_cue = frame.text_new
		_:
			frame.text_new = seconds >= 0.32
			if frame.text_new:
				var reveal := _ease_out_sine(_interval(seconds, 0.32, 0.56))
				frame.text_alpha = reveal
				frame.text_offset = 6.0 * (1.0 - reveal)
			else:
				var exit_progress := _ease_in_out_sine(_interval(seconds, 0.0, 0.15))
				frame.text_alpha = 1.0 - exit_progress
				frame.text_offset = -4.0 * exit_progress
			frame.header_new = frame.text_new
			frame.header_alpha = frame.text_alpha
			frame.gem = _ease_out_sine(_interval(seconds, 0.12, 0.26)) * (
				1.0 - _ease_in_out_sine(_interval(seconds, 0.26, 0.56))
			)
	return frame


func begin(old_texture: Texture2D, old_rect: Rect2, new_texture: Texture2D, new_rect: Rect2,
		kind: int, reduced: bool, old_zoom: float) -> void:
	_kind = kind
	_reduced = reduced
	_old_shot = old_rect
	_new_shot = new_rect
	_old_texture_size = old_texture.get_size() if old_texture != null else Vector2.ZERO
	_new_texture_size = new_texture.get_size() if new_texture != null else Vector2.ZERO
	_transition_material.set_shader_parameter("old_plate", old_texture)
	_transition_material.set_shader_parameter("new_plate", new_texture)
	_transition_material.set_shader_parameter("has_old_plate", old_texture != null)
	_transition_material.set_shader_parameter("has_new_plate", new_texture != null)
	_outgoing_zoom = maxf(old_zoom, 1.0)
	_transition_material.set_shader_parameter("use_ink_mask", kind == Kind.INK and not reduced)
	_apply_projection()
	seek(0.0)
	show()


func seek(elapsed: float) -> void:
	var length := duration(_kind, _reduced)
	var seconds := clampf(elapsed, 0.0, length)
	# Components are the shot blend, darkening, incoming zoom and flash opacity.
	var composition := Vector4(0.0, 0.0, 1.0, 0.0)
	var outgoing_zoom := _outgoing_zoom
	if _reduced:
		composition.x = seconds / length
	else:
		match _kind:
			Kind.INK:
				if seconds >= 0.26:
					composition.x = 1.0
				if seconds < 0.38:
					composition.y = _interval(seconds, 0.0, 0.26)
				else:
					composition.y = 1.0 - _interval(seconds, 0.38, 0.76)
					composition.z = lerpf(1.03, 1.0, _ease_in_out_sine(_interval(seconds, 0.38, 0.76)))
			Kind.FLASH:
				if seconds >= 0.06:
					var settle := _ease_out_sine(_interval(seconds, 0.06, 0.21))
					composition.x = 1.0
					composition.z = lerpf(1.02, 1.0, settle)
				var flash_in := _ease_out_sine(_interval(seconds, 0.03, 0.06))
				var flash_out := 1.0 - _ease_in_out_sine(_interval(seconds, 0.06, 0.09))
				composition.w = 0.18 * flash_in * flash_out
			_:
				outgoing_zoom += 0.0015 * _ease_out_sine(_interval(seconds, 0.0, 0.15))
				composition.x = _ease_in_out_sine(_interval(seconds, 0.12, 0.42))
				composition.y = 0.65 * _ease_in_out_sine(_interval(seconds, 0.0, 0.15)) * (
					1.0 - _ease_in_out_sine(_interval(seconds, 0.15, 0.42))
				)
				composition.z = lerpf(1.04, 1.0, composition.x)
	_transition_material.set_shader_parameter("old_zoom", outgoing_zoom)
	_transition_material.set_shader_parameter("composition", composition)


func reset() -> void:
	hide()
	_transition_material.set_shader_parameter("old_plate", null)
	_transition_material.set_shader_parameter("new_plate", null)
	_transition_material.set_shader_parameter("has_old_plate", false)
	_transition_material.set_shader_parameter("has_new_plate", false)
	_old_texture_size = Vector2.ZERO
	_new_texture_size = Vector2.ZERO


func _apply_projection() -> void:
	if size.x <= 0.0 or size.y <= 0.0:
		return
	_transition_material.set_shader_parameter("old_crop", _cover_uv(_old_shot, _old_texture_size))
	_transition_material.set_shader_parameter("new_crop", _cover_uv(_new_shot, _new_texture_size))
	_transition_material.set_shader_parameter("paper_aspect", size.x / size.y)


func _cover_uv(shot: Rect2, texture_size: Vector2) -> Vector4:
	if texture_size.x <= 0.0 or texture_size.y <= 0.0:
		return Vector4(0.5, 0.5, 1.0, 1.0)
	if not shot.has_area():
		shot = Rect2(Vector2.ZERO, texture_size)
	var cover_scale := maxf(size.x / shot.size.x, size.y / shot.size.y)
	var center := shot.get_center() / texture_size
	var span := size / (cover_scale * texture_size)
	return Vector4(center.x, center.y, span.x, span.y)


static func _interval(value: float, start: float, end: float) -> float:
	return clampf(inverse_lerp(start, end, value), 0.0, 1.0)


static func _ease_in_out_sine(value: float) -> float:
	return 0.5 - 0.5 * cos(PI * value)


static func _ease_out_sine(value: float) -> float:
	return sin(PI * 0.5 * value)
