extends Control

signal finished
signal settings_requested

const Plates := preload("res://cutscene_plates.gd")
const Transition := preload("res://scene_transition.gd")

var sequence: Dictionary
var beat_index := 0
var line_index := 0
var elapsed := 0.0
var _line_age := 0.0
var fade_age := 0.0
var fade_length := 0.0
var reduced := false
var suspended := false
var audio_scene := ""
var plates: Plates
var buttons := {}
var header := Label.new()
var speaker := Label.new()
var subtitle := RichTextLabel.new()
var portrait := TextureRect.new()
var history := RichTextLabel.new()
var transition := Transition.new()

var _sound: Node
var _backdrop := GradientTexture2D.new()
var _plate: Texture2D
var _old_plate: Texture2D
var _old_shot := Rect2()
var _kind := Transition.Kind.EMBER
var _furthest := Vector2i.ZERO
var _resume_focus: Control
var _origin_scene := ""
var _bar := HBoxContainer.new()


func _ready() -> void:
	hide()
	set_process(false)
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var gradient := Gradient.new()
	gradient.colors = PackedColorArray([Color("655246"), Color("253736"), Color("151a1a")])
	_backdrop.gradient = gradient
	_backdrop.fill_to = Vector2(0.85, 1.0)
	add_child(transition)
	transition.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var footer := ColorRect.new()
	footer.color = Color("151918f5")
	_place(footer, Rect2(0, 0.64, 1, 0.36))
	_place(header, Rect2(0.035, 0.65, 0.93, 0.045))
	header.modulate = Color("dcc99f")
	_place(speaker, Rect2(0.035, 0.70, 0.93, 0.045))
	_place(subtitle, Rect2(0.035, 0.753, 0.93, 0.14))
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_place(portrait, Rect2(0.035, 0.28, 0.22, 0.35))
	subtitle.scroll_active = true
	_place(history, Rect2(0.035, 0.06, 0.93, 0.80))
	var paper := StyleBoxFlat.new()
	paper.bg_color = Color("181e1ef8")
	for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		paper.set_content_margin(side, 24)
	history.add_theme_stylebox_override("normal", paper)
	history.hide()
	_place(_bar, Rect2(0.035, 0.905, 0.93, 0.07))
	_bar.alignment = BoxContainer.ALIGNMENT_END
	_bar.add_theme_constant_override("separation", 12)
	_button("previous", "上一句", previous)
	_button("history", "对白记录", toggle_history)
	_button("settings", "设置", settings_requested.emit)
	_button("skip", "跳过过场", finish)
	_button("next", "继续", advance)


func _place(control: Control, bounds: Rect2) -> void:
	add_child(control)
	control.anchor_left = bounds.position.x
	control.anchor_top = bounds.position.y
	control.anchor_right = bounds.end.x
	control.anchor_bottom = bounds.end.y
	control.mouse_filter = MOUSE_FILTER_IGNORE


func _button(key: String, caption: String, action: Callable) -> void:
	var button := Button.new()
	button.text = caption
	button.pressed.connect(action)
	_bar.add_child(button)
	buttons[key] = button


func play(entry: Dictionary, sound: Node, origin_scene: String, options: Dictionary, external_root := "") -> void:
	if visible or entry.is_empty():
		return
	sequence = entry.duplicate(true)
	_sound = sound
	_origin_scene = origin_scene
	audio_scene = str(entry.get("audio_scene", origin_scene))
	plates = Plates.new()
	add_child(plates)
	if not external_root.is_empty():
		plates.external_root = external_root
	for beat: Dictionary in sequence.beats:
		beat.paths = plates.candidates(entry.id, beat.plate, beat.get("fallback", ""))
		beat.portraits = plates.candidates(entry.id, beat.get("portrait_slot", ""))
		plates.request(beat.paths)
		plates.request(beat.portraits)
	_furthest = Vector2i.ZERO
	beat_index = 0
	line_index = 0
	suspended = false
	history.hide()
	show()
	configure(options, false)
	_enter_beat()
	set_process(true)
	buttons.next.grab_focus()


func configure(options: Dictionary, paused: bool) -> void:
	var large: bool = options["大字"]
	if reduced != bool(options["低动态"]):
		var progress := minf(fade_age / fade_length, 1.0) if fade_length > 0.0 else 1.0
		reduced = options["低动态"]
		if progress < 1.0:
			var standard := Transition.duration(_kind, reduced)
			fade_length = standard if reduced else maxf(0.0, sequence.beats[beat_index].get("fade_duration", standard))
			fade_age = fade_length * progress
			_start_transition()
			transition.seek(standard * progress)
	var px := 31 if large else 23
	subtitle.add_theme_font_size_override("normal_font_size", px)
	history.add_theme_font_size_override("normal_font_size", px)
	speaker.add_theme_font_size_override("font_size", px)
	header.add_theme_font_size_override("font_size", 25 if large else 19)
	for button: Button in buttons.values():
		button.add_theme_font_size_override("font_size", 26 if large else 20)
	if paused and not suspended:
		_resume_focus = get_viewport().gui_get_focus_owner()
	elif suspended and not paused:
		if is_instance_valid(_resume_focus) and is_ancestor_of(_resume_focus):
			_resume_focus.grab_focus()
		else:
			buttons.next.grab_focus()
	suspended = paused
	queue_redraw()


func _enter_beat() -> void:
	var beat: Dictionary = sequence.beats[beat_index]
	elapsed = 0.0
	fade_age = 0.0
	_kind = Transition.Kind.get(beat.get("transition", "EMBER"), Transition.Kind.EMBER)
	var standard := Transition.duration(_kind, reduced)
	fade_length = standard if reduced else maxf(0.0, beat.get("fade_duration", standard))
	_plate = plates.first(beat.paths, _backdrop)
	_start_transition()
	# Stepping backwards restores the scene inherited at the target beat.
	audio_scene = sequence.get("audio_scene", _origin_scene)
	for index in beat_index + 1:
		audio_scene = sequence.beats[index].get("audio_scene", audio_scene)
	_sound.scene(audio_scene)
	if not str(beat.get("sfx_cue", "")).is_empty():
		_sound.ui(beat.sfx_cue, get_instance_id())
	_show_line()


func _start_transition() -> void:
	if fade_length > 0.0:
		transition.begin(_old_plate, _old_shot, _plate, shot(), _kind, reduced, 1.0)
	else:
		transition.reset()


func _show_line() -> void:
	_line_age = 0.0
	var beat: Dictionary = sequence.beats[beat_index]
	header.text = "%s　·　%s　·　%s　　%d / %d" % [sequence.chapter_label, sequence.location_label,
		sequence.title, beat_index + 1, sequence.beats.size()]
	speaker.text = beat.speaker
	if not str(beat.get("cue_label", "")).is_empty():
		speaker.text += "　〔%s〕" % beat.cue_label
	subtitle.text = beat.lines[line_index]
	subtitle.scroll_to_line(0)
	buttons.previous.disabled = beat_index == 0 and line_index == 0
	if buttons.previous.disabled and buttons.previous.has_focus():
		buttons.next.grab_focus()
	buttons.next.text = "结束" if beat_index + 1 == sequence.beats.size() and line_index + 1 == beat.lines.size() else "继续"
	if beat_index > _furthest.x or (beat_index == _furthest.x and line_index > _furthest.y):
		_furthest = Vector2i(beat_index, line_index)
	queue_redraw()


func shot() -> Rect2:
	var beat: Dictionary = sequence.beats[beat_index]
	var start: Array = beat.get("shot_from", [0, 0, 1, 1])
	var end: Array = beat.get("shot_to", start)
	var rect := Rect2(start[0], start[1], start[2], start[3])
	if not reduced:
		var weight := clampf(elapsed / maxf(0.001, beat.get("pan_duration", 4.0)), 0.0, 1.0)
		var target := Rect2(end[0], end[1], end[2], end[3])
		rect = Rect2(rect.position.lerp(target.position, weight), rect.size.lerp(target.size, weight))
	var pixels := _plate.get_size()
	return Rect2(rect.position * pixels, rect.size * pixels)


func _process(delta: float) -> void:
	if suspended or history.visible:
		return
	var beat: Dictionary = sequence.beats[beat_index]
	var ready_plate := plates.first(beat.paths, _backdrop)
	if ready_plate != _plate:
		_plate = ready_plate
		_start_transition()
		queue_redraw()
	portrait.texture = plates.first(beat.portraits)
	if fade_length > 0.0:
		fade_age += delta
		if fade_age >= fade_length:
			fade_length = 0.0
			transition.reset()
			_old_plate = null
		else:
			transition.seek(Transition.duration(_kind, reduced) * fade_age / fade_length)
		return
	elapsed += delta
	_line_age += delta
	if not reduced and elapsed <= float(beat.get("pan_duration", 4.0)) + delta:
		queue_redraw()
	if not beat.get("wait_for_input", true) and _line_age >= float(beat.get("auto_hold", 4.0)):
		advance()


func _draw() -> void:
	if not visible or _plate == null or size.x <= 0 or size.y <= 0:
		return
	draw_rect(Rect2(Vector2.ZERO, size), Transition.BACKDROP)
	var rect := shot()
	var scale_factor := maxf(size.x / rect.size.x, size.y / rect.size.y)
	var sampled := size / scale_factor
	var crop := Rect2(rect.get_center() - sampled * 0.5, sampled)
	draw_texture_rect_region(_plate, Rect2(Vector2.ZERO, size), crop, Transition.PLATE_TINT)


func advance() -> void:
	if not visible or suspended or history.visible:
		return
	var beat: Dictionary = sequence.beats[beat_index]
	if line_index + 1 < beat.lines.size():
		line_index += 1
		_show_line()
	elif beat_index + 1 < sequence.beats.size():
		_change_beat(beat_index + 1, 0)
	else:
		finish()


func previous() -> void:
	if not visible or suspended or history.visible:
		return
	if line_index > 0:
		line_index -= 1
		_show_line()
	elif beat_index > 0:
		_change_beat(beat_index - 1, sequence.beats[beat_index - 1].lines.size() - 1)


func _change_beat(index: int, line: int) -> void:
	_old_plate = _plate
	_old_shot = shot()
	beat_index = index
	line_index = line
	_enter_beat()


func toggle_history() -> void:
	if suspended or not visible:
		return
	history.visible = not history.visible
	history.mouse_filter = MOUSE_FILTER_STOP if history.visible else MOUSE_FILTER_IGNORE
	buttons.history.text = "收起记录" if history.visible else "对白记录"
	buttons.next.disabled = history.visible
	buttons.previous.disabled = history.visible or (beat_index == 0 and line_index == 0)
	if history.visible:
		var rows := PackedStringArray()
		for i in _furthest.x + 1:
			var beat: Dictionary = sequence.beats[i]
			var count: int = _furthest.y + 1 if i == _furthest.x else beat.lines.size()
			for j in count:
				rows.append("%s　%s" % [beat.speaker, beat.lines[j]])
		history.text = "\n\n".join(rows)
		history.scroll_to_line(history.get_line_count() - 1)
	buttons.history.grab_focus()


func handle_key(event: InputEventKey) -> bool:
	if history.visible and event.keycode in [KEY_PAGEUP, KEY_PAGEDOWN]:
		if event.pressed:
			var bar := history.get_v_scroll_bar()
			bar.value += bar.page * (-1 if event.keycode == KEY_PAGEUP else 1)
		return true
	if event.keycode in [KEY_TAB, KEY_UP, KEY_DOWN, KEY_RIGHT] and event.pressed:
		var active: Array = buttons.values().filter(func(b): return not b.disabled)
		var offset := -1 if event.shift_pressed or event.keycode == KEY_UP else 1
		active[posmod(active.find(get_viewport().gui_get_focus_owner()) + offset, active.size())].grab_focus()
		return true
	if event.keycode not in [KEY_ESCAPE, KEY_SPACE, KEY_LEFT, KEY_H, KEY_S]:
		return false
	if event.pressed and not event.echo:
		match event.keycode:
			KEY_ESCAPE: settings_requested.emit()
			KEY_SPACE: advance()
			KEY_LEFT: previous()
			KEY_H: toggle_history()
			KEY_S: finish()
	return true


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		accept_event()
		if not event.double_click:
			advance()


func finish() -> void:
	if not visible:
		return
	hide()
	set_process(false)
	transition.reset()
	fade_length = 0.0
	history.hide()
	buttons.next.disabled = false
	buttons.history.text = "对白记录"
	portrait.texture = null
	_old_plate = null
	_plate = null
	sequence = {}
	plates.retire()
	_sound.stop_ui(get_instance_id())
	_sound.scene(_origin_scene)
	finished.emit()
