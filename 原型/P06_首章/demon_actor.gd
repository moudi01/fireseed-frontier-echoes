extends "res://enemy_cast_actor.gd"

## Standalone DEMON (初生魔王) boss actor for shared CITADEL_RING (90 cells).
## Matches shield_actor.gd / shield_stage.gd general-cast contract with distinct
## non-color-dependent silhouettes for DEMON-A (临摹号令), DEMON-B (样本回声, from recorded basic attacks),
## DEMON-C (未解之问 52私盾), DEMON-D (见证崩流 W3可打断), and MIMIC-* (镜像习得/适应技能).

const DEMON_MODEL := "res://assets/enemies/DEMON_Board.glb"
const DEMON_MOVES := ["DEMON-A", "DEMON-B", "DEMON-C", "DEMON-D"]
const MIMIC_PREFIX := "MIMIC-"

const SKILL_CLIPS := {
	"DEMON-A": {
		"raise": "DemonOrderRaise",
		"hold": "DemonOrderHold",
		"release": "DemonOrderRelease",
		"cancel": "DemonOrderCancel",
	},
	"DEMON-B": {
		"raise": "DemonEchoRaise",
		"hold": "DemonEchoHold",
		"release": "DemonEchoRelease",
		"cancel": "DemonEchoCancel",
	},
	"DEMON-C": {
		"raise": "DemonShieldRaise",
		"hold": "DemonShieldHold",
		"release": "DemonShieldRelease",
		"cancel": "DemonShieldCancel",
	},
	"DEMON-D": {
		"raise": "DemonCollapseRaise",
		"hold": "DemonCollapseHold",
		"release": "DemonCollapseRelease",
		"cancel": "DemonCollapseCancel",
	},
	"MIMIC": {
		"raise": "DemonMimicRaise",
		"hold": "DemonMimicHold",
		"release": "DemonMimicRelease",
		"cancel": "DemonMimicCancel",
	},
}

const PROFILE := {
	"model": DEMON_MODEL,
	"side": "enemy",
	"assembly": "demon",
	"head_height": 2.12,
	"contact_height": 2.24,
	"prefetch": true,
	"optional": true,
	"require_root_track": false,
	"clips": {
		"guard": "DemonIdle",
		"travel": "DemonWalk",
		"stop": "DemonStop",
		"attack": "DemonAttack",
		"hit": "DemonHit",
		"down": "DemonDown",
	},
}


static func is_available() -> bool:
	return ResourceLoader.exists(DEMON_MODEL, "PackedScene")


static func supports_move(move_id: String) -> bool:
	return move_id in DEMON_MOVES or move_id.begins_with(MIMIC_PREFIX)


static func skill_family(move_id: String) -> String:
	if SKILL_CLIPS.has(move_id):
		return move_id
	if move_id.begins_with(MIMIC_PREFIX):
		return "MIMIC"
	return "DEMON-A"


static func profile_entry(script_ref: Script) -> Dictionary:
	var row := PROFILE.duplicate(true)
	row["script"] = script_ref
	return row


func assemble_board(scene: PackedScene, travel: AnimationLibrary, _kind: String, profile: Dictionary) -> bool:
	return assemble_demon(scene, travel, profile)


func assemble_demon(scene: PackedScene, travel_library: AnimationLibrary, profile: Dictionary) -> bool:
	return _assemble_cast(scene, travel_library, profile, SKILL_CLIPS)


func _cast_move(move_id: String) -> String:
	return move_id if supports_move(move_id) else "DEMON-A"


func _cast_bank(move_id: String) -> Dictionary:
	return SKILL_CLIPS[skill_family(move_id)]


func _pose_after_cast() -> void:
	_pose(guard_clip, 0.0)


func _blocks_cast_hit() -> bool:
	return false


func _apply_other_cast_event(kind: String, reduced: bool) -> void:
	if kind != "mirror_learn":
		super._apply_other_cast_event(kind, reduced)
		return
	if not active_cast.is_empty():
		return
	_cancel()
	var bank: Dictionary = SKILL_CLIPS["MIMIC"]
	if reduced:
		_pose(bank.hold, 0.0)
	else:
		_raise_cast(bank.raise, _return_guard)
