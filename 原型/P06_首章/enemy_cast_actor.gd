extends "res://shield_actor.gd"

const RAISE_TIME := 0.30
const CAST_SPEED := 1.45
const CAST_CONTACT := 0.35
const HIT_SPEED := 1.2

var active_cast := ""
var active_move := ""
var _skill_clips: Dictionary
var _default_cast_move := ""


func assemble_board(scene: PackedScene, travel: AnimationLibrary, _kind: String, profile: Dictionary) -> bool:
	return assemble_guard(scene, travel, profile)


func assemble_guard(scene: PackedScene, travel: AnimationLibrary, profile: Dictionary) -> bool:
	var banks: Dictionary
	if profile.has("move_clips"):
		banks = profile.move_clips
	else:
		banks = {profile.move: profile.skill_clips}
	return _assemble_cast(scene, travel, profile, banks)


func _assemble_cast(scene: PackedScene, travel: AnimationLibrary, profile: Dictionary,
		banks: Dictionary, default_move := "", extra_clips: Array[String] = []) -> bool:
	_skill_clips = banks
	_default_cast_move = default_move
	var required: Array[String] = []
	for clips: Dictionary in banks.values():
		required.append_array(clips.values())
	required.append_array(extra_clips)
	return assemble(scene, travel, profile, required)


func snap(point: Vector3, yaw: float, down: bool, still := false) -> void:
	_clear_cast()
	super.snap(point, yaw, down, still)


func apply_boss_event(kind: String, move_id: String, cast_id: String, yaw: float,
		reduced: bool, restore := false) -> float:
	if fallen and kind != "down":
		return 0.0
	match kind:
		"prepare":
			if cast_id.is_empty() or active_cast == cast_id:
				return 0.0
			var bank := _cast_bank(move_id)
			if bank.is_empty():
				return 0.0
			_cancel()
			active_cast = cast_id
			active_move = _cast_move(move_id)
			_face_cast(yaw)
			if reduced or restore:
				_pose(bank.hold, 0.0)
			else:
				_raise_cast(bank.raise, _play.bind(bank.hold))
		"release":
			return _finish_cast("release", move_id, yaw, reduced) * CAST_CONTACT
		"cancel":
			_cancel_cast(move_id, cast_id, yaw, reduced)
		"attack":
			return _cast_attack(yaw, reduced)
		"hit":
			_cast_hit(reduced)
		_:
			_apply_other_cast_event(kind, reduced)
	return 0.0


func _cast_move(move_id: String) -> String:
	return move_id if _skill_clips.has(move_id) else _default_cast_move


func _cast_bank(move_id: String) -> Dictionary:
	return _skill_clips.get(_cast_move(move_id), {})


func _clear_cast() -> void:
	active_cast = ""
	active_move = ""


func _face_cast(yaw: float) -> void:
	position = destination
	rotation.y = _closest_yaw(yaw)


func _raise_cast(clip: String, after_raise: Callable) -> void:
	_play(clip, 0.0, player.get_animation(clip).length / RAISE_TIME)
	motion = create_tween()
	motion.tween_interval(RAISE_TIME)
	motion.tween_callback(after_raise)


func _play_until_guard(clip: String, speed: float) -> float:
	_play(clip, 0.0, speed)
	var duration := player.get_animation(clip).length / speed
	motion = create_tween()
	motion.tween_interval(duration)
	motion.tween_callback(_return_guard)
	return duration


func _finish_cast(phase: String, move_id: String, yaw: float, reduced: bool) -> float:
	var bank := _cast_bank(move_id)
	if bank.is_empty():
		return 0.0
	_clear_cast()
	_cancel()
	_face_cast(yaw)
	if reduced:
		_pose_after_cast()
		return 0.0
	return _play_until_guard(bank[phase], CAST_SPEED)


func _cancel_cast(move_id: String, _cast_id: String, yaw: float, reduced: bool) -> void:
	_finish_cast("cancel", move_id, yaw, reduced)


func _pose_after_cast() -> void:
	rotation.y = heading
	_pose(guard_clip, 0.0)


func _cast_attack(yaw: float, reduced: bool) -> float:
	_cancel()
	_face_cast(yaw)
	if reduced:
		_pose(guard_clip, 0.0)
		return 0.0
	return _play_until_guard(attack_clip, CAST_SPEED) * CAST_CONTACT


func _cast_hit(reduced: bool) -> void:
	if not active_cast.is_empty() or reduced or _blocks_cast_hit():
		return
	_cancel()
	_play_until_guard(hit_clip, HIT_SPEED)


func _blocks_cast_hit() -> bool:
	var clip := str(player.assigned_animation)
	return clip.ends_with("Release") or clip.ends_with("Cancel")


func _apply_other_cast_event(kind: String, reduced: bool) -> void:
	if kind == "rest":
		_clear_cast()
		_cancel()
		if reduced:
			_pose(guard_clip, 0.0)
		else:
			_return_guard()


func release_side_step(move_id: String, cast_id: String, yaw: float, landing: Vector3, reduced: bool) -> float:
	var start := position
	var lag := apply_boss_event("release", move_id, cast_id, yaw, reduced)
	if reduced or lag <= 0.0 or not landing.is_equal_approx(destination) or start.is_equal_approx(landing):
		return lag
	var duration := player.get_animation(player.assigned_animation).length / CAST_SPEED
	_cancel()
	position = start
	motion = create_tween()
	motion.tween_property(self, "position", landing, duration * 0.60).set_trans(Tween.TRANS_SINE)
	motion.tween_interval(duration * 0.40)
	motion.tween_callback(_return_guard)
	return lag
