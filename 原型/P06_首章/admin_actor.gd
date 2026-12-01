extends "res://enemy_cast_actor.gd"

## Standalone ADMIN (管理员) boss actor for shared CITADEL_RING (90 cells).
## Matches shield_actor.gd / shield_stage.gd general-cast contract with distinct
## non-color-dependent silhouettes for:
## - ADMIN-A (秩序抹除·扩域, 7-cell magic), ADMIN-B (维护权限, 48 self-shield),
## - ADMIN-C (格式化脉冲·扩域, 15-cell magic), ADMIN-D (法令反噬, enabled by the authority after breaking a law),
## - boss_law_named (点名 84->92 拍) and formatting_started (139 拍格式化) independent state poses.

const ADMIN_MODEL := "res://assets/enemies/ADMIN_Board.glb"
const ADMIN_MOVES := ["ADMIN-A", "ADMIN-B", "ADMIN-C", "ADMIN-D"]

const SKILL_CLIPS := {
	"ADMIN-A": {
		"raise": "AdminEraseRaise",
		"hold": "AdminEraseHold",
		"release": "AdminEraseRelease",
		"cancel": "AdminEraseCancel",
	},
	"ADMIN-B": {
		"raise": "AdminShieldRaise",
		"hold": "AdminShieldHold",
		"release": "AdminShieldRelease",
		"cancel": "AdminShieldCancel",
	},
	"ADMIN-C": {
		"raise": "AdminPulseRaise",
		"hold": "AdminPulseHold",
		"release": "AdminPulseRelease",
		"cancel": "AdminPulseCancel",
	},
	"ADMIN-D": {
		"raise": "AdminBacklashRaise",
		"hold": "AdminBacklashHold",
		"release": "AdminBacklashRelease",
		"cancel": "AdminBacklashCancel",
	},
}

const STATE_CLIPS := {
	"law_named": {"raise": "AdminLawNameRaise", "hold": "AdminLawNameHold"},
	"formatting": {"raise": "AdminFormatRaise", "hold": "AdminFormatHold"},
}

const PROFILE := {
	"model": ADMIN_MODEL,
	"side": "enemy",
	"assembly": "admin",
	"head_height": 2.26,
	"contact_height": 2.40,
	"prefetch": true,
	"optional": true,
	"require_root_track": false,
	"clips": {
		"guard": "AdminIdle",
		"travel": "AdminWalk",
		"stop": "AdminStop",
		"attack": "AdminAttack",
		"hit": "AdminHit",
		"down": "AdminDown",
	},
}

var active_state := ""


static func is_available() -> bool:
	return ResourceLoader.exists(ADMIN_MODEL, "PackedScene")


static func supports_move(move_id: String) -> bool:
	return move_id in ADMIN_MOVES


static func profile_entry(script_ref: Script) -> Dictionary:
	var row := PROFILE.duplicate(true)
	row["script"] = script_ref
	return row


func assemble_board(scene: PackedScene, travel: AnimationLibrary, _kind: String, profile: Dictionary) -> bool:
	return assemble_admin(scene, travel, profile)


func assemble_admin(scene: PackedScene, travel_library: AnimationLibrary, profile: Dictionary) -> bool:
	var required: Array[String] = []
	for clips: Dictionary in STATE_CLIPS.values():
		required.append_array(clips.values())
	return _assemble_cast(scene, travel_library, profile, SKILL_CLIPS, "", required) \
		and find_child("ADMIN_LawRack", true, false) is Node3D


func snap(point: Vector3, yaw: float, down: bool, still := false) -> void:
	active_state = ""
	super.snap(point, yaw, down, still)


func apply_state_pose(state_key: String, yaw: float, reduced: bool, restore := false) -> void:
	if active_state == state_key and not restore:
		return
	var former: Dictionary = STATE_CLIPS.get(active_state, {})
	var standing := str(player.assigned_animation) in former.values()
	active_state = state_key
	var clip := str(player.assigned_animation)
	if fallen or not active_cast.is_empty() or clip.ends_with("Release") or clip.ends_with("Cancel"):
		return
	if not STATE_CLIPS.has(state_key):
		if standing:
			_settle_pose(reduced)
		return
	var bank: Dictionary = STATE_CLIPS[state_key]
	_cancel()
	_face_cast(yaw)
	if reduced or restore:
		_pose(bank.hold, 0.0)
		return
	_raise_cast(bank.raise, _play.bind(bank.hold))


func _settle_pose(reduced: bool) -> void:
	rotation.y = heading
	var state: Dictionary = STATE_CLIPS.get(active_state, {})
	var idle: String = state.get("hold", guard_clip)
	if reduced:
		_pose(idle, 0.0)
	else:
		_play(idle)


func _return_guard() -> void:
	_settle_pose(false)


func _pose_after_cast() -> void:
	_settle_pose(true)


func _blocks_cast_hit() -> bool:
	var state_raise: String = STATE_CLIPS.get(active_state, {}).get("raise", "")
	return super._blocks_cast_hit() or (not state_raise.is_empty() and player.assigned_animation == state_raise)


func _apply_other_cast_event(kind: String, reduced: bool) -> void:
	if kind == "rest":
		active_state = ""
	super._apply_other_cast_event(kind, reduced)
