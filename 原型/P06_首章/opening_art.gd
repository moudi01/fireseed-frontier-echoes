extends Control

signal cut_pose(pose: Dictionary, finished: bool)

const SceneTransition := preload("res://scene_transition.gd")
const Catalog := preload("res://cutscene_catalog.gd")
const Plates := preload("res://cutscene_plates.gd")
const NORTH_GATE := "res://assets/town/north_gate_dusk.webp"
const REGISTRY := "res://assets/town/north_gate_registry.webp"
const PLATE_SIZE := Vector2(1536, 1024)
const FULL_SHOT := Rect2(Vector2.ZERO, PLATE_SIZE)
# Framing in the coordinates of the painted north-gate plate.
const ARRIVAL_SHOT := Rect2(250, 225, 1050, 700)
const MAYOR_SHOT := Rect2(686, 190, 795, 530)

var _cue := ""
var _plate: Texture2D
var _plates: Plates
var _paths := {}
var _transition: SceneTransition
var _cut_kind := SceneTransition.Kind.EMBER
var _cut_elapsed := 0.0
var _cut_duration := 0.0
var _idle_age := 0.0
var _reduced_motion := false
var _motion_suspended := false


func _ready() -> void:
	resized.connect(queue_redraw)
	set_process(false)


func present(cue: String) -> void:
	visible = not cue.is_empty()
	if cue == _cue:
		return
	_cue = cue
	_idle_age = 0.0
	if cue.is_empty():
		finish_cut()
		_plate = null
		if _plates != null:
			_plates.retire()
			_plates = null
		_paths.clear()
	else:
		if _plates == null:
			_plates = Plates.new()
			add_child(_plates)
			_plates.textures_changed.connect(_refresh_plate)
			for entry: Dictionary in Catalog.TABLE.data:
				if entry.id == "north-gate":
					for beat: Dictionary in entry.beats:
						var key := str(beat.source).get_slice(":", 1)
						_paths[key] = _plates.candidates(entry.id, beat.plate, beat.fallback)
						_plates.request(_paths[key])
		_refresh_plate()
	queue_redraw()
	_update_processing()


func _refresh_plate() -> void:
	if _plates != null:
		_plate = _plates.first(_paths.get(_cue, PackedStringArray()))
		queue_redraw()


func set_motion(reduced: bool, suspended: bool) -> void:
	if reduced != _reduced_motion:
		_idle_age = 0.0
		queue_redraw()
	_reduced_motion = reduced
	_motion_suspended = suspended
	_update_processing()


func snapshot() -> Dictionary:
	return {"texture": _plate, "shot": _shot(), "zoom": _idle_zoom()}


func is_cutting() -> bool:
	return _cut_duration > 0.0


func start_cut(previous: Dictionary, kind: int) -> void:
	if _transition == null:
		_transition = SceneTransition.new()
		add_child(_transition)
		_transition.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_cut_kind = kind
	_cut_elapsed = 0.0
	_cut_duration = SceneTransition.duration(kind, _reduced_motion)
	_transition.begin(previous.texture, previous.shot, _plate, _shot(), kind, _reduced_motion, previous.zoom)
	cut_pose.emit(SceneTransition.sample(kind, 0.0, _reduced_motion), false)
	queue_redraw()
	_update_processing()


func finish_cut(skipped := true) -> void:
	if not is_cutting():
		return
	var pose := SceneTransition.sample(_cut_kind, _cut_duration, _reduced_motion)
	if skipped:
		pose["play_cue"] = false
	_cut_duration = 0.0
	_idle_age = 0.0
	_transition.reset()
	cut_pose.emit(pose, true)
	queue_redraw()
	_update_processing()


func _process(delta: float) -> void:
	if is_cutting():
		_cut_elapsed += delta
		if _cut_elapsed >= _cut_duration:
			finish_cut(false)
		else:
			_transition.seek(_cut_elapsed)
			cut_pose.emit(SceneTransition.sample(_cut_kind, _cut_elapsed, _reduced_motion), false)
	elif not _motion_suspended and not _reduced_motion and not _cue.is_empty():
		_idle_age = fmod(_idle_age + delta, 20.0)
		queue_redraw()


func _update_processing() -> void:
	set_process(is_cutting()
		or (not _cue.is_empty() and not _reduced_motion and not _motion_suspended))


func _draw() -> void:
	var frame := Rect2(Vector2.ZERO, size)
	draw_rect(frame, Color("121513"))
	if is_cutting() or _plate == null or size.x <= 0.0 or size.y <= 0.0:
		return
	var shot := _shot()
	var zoom := maxf(size.x / shot.size.x, size.y / shot.size.y) * _idle_zoom()
	var sampled := size / zoom
	var crop := Rect2(shot.get_center() - sampled * 0.5, sampled)
	draw_texture_rect_region(_plate, frame, crop, Color("cfc7be"))


func _idle_zoom() -> float:
	return 1.0 + 0.0175 * (1.0 - cos(PI * _idle_age / 10.0)) if not _reduced_motion else 1.0


func _shot() -> Rect2:
	var ratio := _plate.get_size() / PLATE_SIZE if _plate != null else Vector2.ONE
	var rect := FULL_SHOT
	match _cue:
		"TD002": rect = ARRIVAL_SHOT
		"TD003": rect = MAYOR_SHOT
	return Rect2(rect.position * ratio, rect.size * ratio)
