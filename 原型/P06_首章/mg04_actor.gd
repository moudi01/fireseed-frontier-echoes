extends "res://boss_cast_actor.gd"

# Standalone MG04 (Helan) boss actor for RG05 · FORGE_CROSSING.
# Supports distinct A (物理重铸裁线), B (本人44私盾), and C (双锚魔法 — 非锤击)
# raise/hold/release/cancel clips driven by authoritative battle events, plus reduced_motion and restore.

const MG04_MODEL := "res://assets/enemies/MG04_Board.glb"
const MG04_MOVES := ["MG04-A", "MG04-B", "MG04-C"]

const SKILL_CLIPS := {
	"MG04-A": {
		"raise": "Mg04CleaveRaise",
		"hold": "Mg04CleaveHold",
		"release": "Mg04CleaveRelease",
		"cancel": "Mg04CleaveCancel",
	},
	"MG04-B": {
		"raise": "Mg04ShieldRaise",
		"hold": "Mg04ShieldHold",
		"release": "Mg04ShieldRelease",
		"cancel": "Mg04ShieldCancel",
	},
	"MG04-C": {
		"raise": "Mg04AnchorRaise",
		"hold": "Mg04AnchorHold",
		"release": "Mg04AnchorRelease",
		"cancel": "Mg04AnchorCancel",
	},
}

const PROFILE := {
	"model": MG04_MODEL,
	"side": "enemy",
	"assembly": "mg04",
	"head_height": 2.28,
	"contact_height": 2.42,
	"prefetch": true,
	"optional": true,
	"require_root_track": false,
	"clips": {
		"guard": "Mg04Idle",
		"travel": "Mg04Walk",
		"stop": "Mg04Stop",
		"attack": "Mg04Attack",
		"hit": "Mg04Hit",
		"down": "Mg04Down",
	},
}

var _hammer_node: Node3D


static func profile_entry(script_ref: Script) -> Dictionary:
	var row := PROFILE.duplicate(true)
	row["script"] = script_ref
	return row


func assemble_board(scene: PackedScene, travel: AnimationLibrary, _kind: String, profile: Dictionary) -> bool:
	return assemble_mg04(scene, travel, profile)


func assemble_mg04(scene: PackedScene, travel_library: AnimationLibrary, profile: Dictionary) -> bool:
	if not _assemble_cast(scene, travel_library, profile, SKILL_CLIPS, "MG04-A"):
		return false
	_hammer_node = find_child("MG04_Hammer", true, false) as Node3D
	return _hammer_node != null
