extends Node3D

signal clip_started(clip: String)

var model: Node3D
var player: AnimationPlayer
var destination := Vector3.ZERO
var heading := 0.0
var fallen := false
var motion: Tween


func assemble_board(scene: PackedScene, _travel: AnimationLibrary, _kind: String,
		_profile: Dictionary) -> bool:
	return bool(call(&"assemble", scene))


func _set_destination(point: Vector3, yaw: float) -> void:
	destination = point
	heading = yaw


func _snap_transform(point: Vector3, yaw: float, down: bool) -> void:
	_cancel()
	_set_destination(point, yaw)
	position = point
	rotation.y = yaw
	fallen = down


func _cancel() -> void:
	if motion != null and motion.is_valid():
		motion.kill()
	motion = null


func _closest_yaw(yaw: float) -> float:
	return rotation.y + angle_difference(rotation.y, yaw)


func _tween_travel(point: Vector3, yaw: float, duration: float, turn_time: float) -> void:
	_cancel()
	motion = create_tween()
	motion.tween_property(self, "position", point, duration)
	if turn_time > 0.0:
		motion.parallel().tween_property(self, "rotation:y", _closest_yaw(yaw), turn_time)


func _sample_clip(clip: String, time: float) -> void:
	player.play(clip)
	player.seek(time, true)
	player.pause()


func _play_clip(clip: String, blend: float, speed := 1.0, start := -1.0) -> void:
	player.play(clip, blend, speed)
	if start >= 0.0:
		player.seek(start, true)
	clip_started.emit(clip.get_file())


func _play_idle_clip(clip: String, paused: bool) -> void:
	player.play(clip)
	player.advance(0.0)
	if paused:
		player.pause()
