extends Node
## Bounded crossfade pool. A rapid scene change never steals an audible voice.

const VOICES := 4
const FADE_SECONDS := 0.65
var _slots: Array[Dictionary] = []
var _wanted := ""
var _stream: AudioStream
var _level_db := 0.0
var _gain_db := 0.0
var _enabled := false


func setup(bus: StringName, level_db: float) -> void:
	_level_db = level_db
	for index in VOICES:
		var voice := AudioStreamPlayer.new()
		voice.bus = bus
		voice.volume_db = -80.0
		add_child(voice)
		_slots.append({"voice": voice, "key": "", "gain": 0.0})


func request(key: String, stream: AudioStream, gain_db := 0.0) -> void:
	_wanted = key if stream != null else ""
	_stream = stream
	_gain_db = gain_db
	_start_pending()


func _start_pending() -> void:
	if _wanted.is_empty():
		return
	for slot in _slots:
		if slot.key == _wanted:
			return
	for slot in _slots:
		if slot.key.is_empty():
			slot.level = _level_db + _gain_db
			slot.key = _wanted
			slot.gain = 0.0
			slot.voice.stream = _stream
			slot.voice.volume_db = -80.0
			slot.voice.play()
			return


func advance(delta: float, enabled: bool) -> void:
	_enabled = enabled
	for slot in _slots:
		if slot.key.is_empty():
			continue
		var target := 1.0 if slot.key == _wanted else 0.0
		# Scene ramps continue while muted; no stale scene appears on unmute.
		slot.gain = move_toward(slot.gain, target, delta / FADE_SECONDS)
		if slot.voice.stream_paused == enabled:
			slot.voice.stream_paused = not enabled
		slot.voice.volume_db = float(slot.level) + linear_to_db(maxf(slot.gain, 0.0001))
		if slot.gain == 0.0 and target == 0.0:
			slot.voice.stop()
			slot.key = ""
	_start_pending()


func debug_state() -> Dictionary:
	var slots := []
	for slot in _slots:
		slots.append({"key": slot.key, "gain": slot.gain, "playing": slot.voice.playing,
			"paused": slot.voice.stream_paused})
	return {"wanted": _wanted, "enabled": _enabled, "slots": slots}


func stop_all() -> void:
	for slot in _slots:
		# Release paused loops before the tree and audio mixer terminate.
		slot.voice.stream_paused = false
		slot.voice.stop()
		slot.voice.stream = null
