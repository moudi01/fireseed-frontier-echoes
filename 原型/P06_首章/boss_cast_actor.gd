extends "res://enemy_cast_actor.gd"

# MG03 and MG04 recover from interruption in place and use the base hit/down reactions.
const CANCEL_SPEED := 1.8


func _cancel_cast(move_id: String, cast_id: String, _yaw: float, reduced: bool) -> void:
	if active_cast.is_empty() and cast_id.is_empty():
		return
	var bank := _cast_bank(active_move if not active_move.is_empty() else move_id)
	_clear_cast()
	_cancel()
	if reduced:
		_pose(guard_clip, 0.0)
	else:
		_play_until_guard(bank.cancel, CANCEL_SPEED)


func _cast_attack(yaw: float, reduced: bool) -> float:
	_clear_cast()
	return super._cast_attack(yaw, reduced)


func _pose_after_cast() -> void:
	_pose(guard_clip, 0.0)


func _cast_hit(reduced: bool) -> void:
	if active_cast.is_empty():
		react(hit_clip, 0.0, reduced)


func _apply_other_cast_event(kind: String, reduced: bool) -> void:
	if kind == "down":
		_clear_cast()
		react(down_clip, 0.0, reduced)
