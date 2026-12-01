extends "res://boss_cast_actor.gd"

# Standalone MG03 (Yilei) boss actor for RG04 · SALT_CROSSING.
# Supports distinct A (失名诵读), B (空页私盾), and C (抹名针) raise/hold/release/cancel clips
# driven by authoritative battle events, plus reduced_motion and restore handling.

const MG03_MODEL := "res://assets/enemies/MG03_Board.glb"
const MG03_MOVES := ["MG03-A", "MG03-B", "MG03-C"]

const SKILL_CLIPS := {
	"MG03-A": {
		"raise": "Mg03ChantRaise",
		"hold": "Mg03ChantHold",
		"release": "Mg03ChantRelease",
		"cancel": "Mg03ChantCancel",
	},
	"MG03-B": {
		"raise": "Mg03ShieldRaise",
		"hold": "Mg03ShieldHold",
		"release": "Mg03ShieldRelease",
		"cancel": "Mg03ShieldCancel",
	},
	"MG03-C": {
		"raise": "Mg03NeedleRaise",
		"hold": "Mg03NeedleHold",
		"release": "Mg03NeedleRelease",
		"cancel": "Mg03NeedleCancel",
	},
}

const PROFILE := {
	"model": MG03_MODEL,
	"side": "enemy",
	"assembly": "mg03",
	"head_height": 2.02,
	"contact_height": 2.15,
	"prefetch": true,
	"optional": true,
	"require_root_track": false,
	"clips": {
		"guard": "Mg03Idle",
		"travel": "Mg03Walk",
		"stop": "Mg03Stop",
		"attack": "Mg03Attack",
		"hit": "Mg03Hit",
		"down": "Mg03Down",
	},
}

var _needle_node: Node3D
var _ledger_node: Node3D


static func profile_entry(script_ref: Script) -> Dictionary:
	var row := PROFILE.duplicate(true)
	row["script"] = script_ref
	return row


func assemble_board(scene: PackedScene, travel: AnimationLibrary, _kind: String, profile: Dictionary) -> bool:
	return assemble_mg03(scene, travel, profile)


func assemble_mg03(scene: PackedScene, travel_library: AnimationLibrary, profile: Dictionary) -> bool:
	if not _assemble_cast(scene, travel_library, profile, SKILL_CLIPS, "MG03-A"):
		return false
	_needle_node = find_child("MG03_Needle", true, false) as Node3D
	_ledger_node = find_child("MG03_Ledger", true, false) as Node3D
	return _needle_node != null and _ledger_node != null
