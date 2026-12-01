extends SceneTree

# Run in a restored developer checkout with --headless --script res://actor_profile_checks.gd.
const Stage = preload("res://shield_stage.gd")
const Profiles = preload("res://actor_profiles.gd")
const PYTHON := "../../local/p03_sol4_20261105/dist/p03-windows-x64-write-candidate5/runtime/python.exe"
const READ_AUTHORITY := """
import ast, json, pathlib, sys
module = ast.parse(pathlib.Path(sys.argv[1]).read_text(encoding='utf-8-sig'))
value, = (node.value for node in module.body if isinstance(node, ast.Assign)
          and any(isinstance(key, ast.Name) and key.id == 'GENERAL_CAST_MOVES' for key in node.targets))
print(json.dumps({kind: sorted(moves) for kind, moves in ast.literal_eval(value).items()}))
"""


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var project := ProjectSettings.globalize_path("res://")
	var output: Array = []
	var status := OS.execute(project.path_join(PYTHON).simplify_path(),
		["-I", "-B", "-c", READ_AUTHORITY, project.path_join("sidecar/slice_view.py")], output, true)
	if status != 0:
		push_error("Cannot read sidecar GENERAL_CAST_MOVES: " + "".join(output))
		quit(1)
		return
	var expected: Variant = JSON.parse_string("".join(output))
	var actual := {}
	for kind: String in Stage.GENERAL_CAST_MOVES:
		var moves: Array = Stage.GENERAL_CAST_MOVES[kind].duplicate()
		moves.sort()
		actual[kind] = moves
	if not expected is Dictionary or actual != expected:
		push_error("Stage and sidecar cast moves differ. Stage %s, sidecar %s" % [actual, expected])
		quit(1)
		return
	print("Stage and sidecar cast moves agree for %d actor kinds." % actual.size())
	var stage := Stage.new()
	root.add_child(stage)
	stage.size = Vector2(800, 600)
	stage.set_geometry({Vector2i(0, 0): Vector2(360, 300), Vector2i(1, 0): Vector2(440, 300),
		Vector2i(0, 1): Vector2(400, 360)}, 42.0)
	var examples := {}
	for family: String in ["S01", "H02"]:
		var profile: Dictionary = Profiles.entries[family].duplicate(true)
		profile.model = Profiles.entries.S02.model
		profile.clips = Profiles.entries.S02.clips.duplicate(true)
		profile.clips.block = profile.clips.stop
		profile.require_root_track = false
		profile.prefetch_travel = true
		examples["CHECK_CONFIG_" + family] = profile

	# A distinct PackedScene may legitimately reuse all of the original clip names.
	var same_clips: Dictionary = Profiles.entries.S01.duplicate(true)
	var alternate := (load(same_clips.model) as PackedScene).duplicate() as PackedScene
	alternate.take_over_path("user://actor-profile-test-shield.tscn")
	same_clips.model = alternate.resource_path
	examples.CHECK_CONFIG_SAME_CLIPS = same_clips
	for kind: String in examples:
		var profile: Dictionary = examples[kind]
		Profiles.entries[kind] = profile
		var failure := _check_configured_actor(stage, kind, profile)
		Profiles.entries.erase(kind)
		stage.clear_battle()
		if failure != "passed":
			push_error("Actor profile check did not complete: " + kind if failure.is_empty() else failure)
			quit(1)
			return
	print("Configured shield and hero models, movement and guard reactions passed.")
	quit(0)


# The fixture supplies a projected front-guard receipt directly to the presentation stage.
# Combat eligibility and authoritative event generation are covered by the frozen shield fixture.
func _check_configured_actor(stage: Node, kind: String, profile: Dictionary) -> String:
	var clips: Dictionary = profile.clips
	var frame := {"id": kind, "tick": 0, "actors": [
		{"id": "new", "kind": kind, "side": "player", "pos": [0, 0], "hp": 40, "facing": 0},
		{"id": "source", "kind": "S01", "side": "player", "pos": [1, 0], "hp": 40, "facing": 3},
	], "events": []}
	stage.apply(frame, true)
	if not stage.actors.has("new"):
		return "Configured actor did not mount: " + kind
	var pawn = stage.actors.new.node
	if pawn.model.scene_file_path != profile.model or pawn.player.assigned_animation != clips.guard \
			or not pawn.player.has_animation("board/" + clips.travel):
		return "Configured actor selected the wrong model, idle or travel: " + kind

	var played: Array[String] = []
	pawn.clip_started.connect(func(clip: String): played.append(clip))
	frame.tick = 1
	frame.actors[0].pos = [0, 1]
	frame.events = [{"tick": 1, "type": "move", "event_id": kind + "-move", "actor": "new", "position": [0, 1]}]
	stage.apply(frame, false)
	if pawn.player.assigned_animation != "board/" + str(clips.travel):
		return "Configured actor did not play its mapped travel: " + kind
	pawn.motion.custom_step(2.0)
	if played != [clips.travel, clips.stop, clips.guard]:
		return "Configured actor did not finish travel in its guard pose: " + kind
	played.clear()
	frame.tick = 2
	frame.events = [{"tick": 2, "type": "hit", "event_id": kind + "-hit", "actor": "source",
		"target": "new", "action": "BASIC", "action_id": "source:1", "front_guard": true,
		"absorbed": 0, "actual_hp_damage": 1}]
	stage.apply(frame, false)
	if pawn.motion == null:
		return "Configured actor received no guard reaction: " + kind
	pawn.motion.custom_step(0.01)
	if played != [clips.block] or pawn.player.assigned_animation != clips.block \
			or not is_zero_approx(pawn.player.current_animation_position):
		return "Configured actor did not play its mapped block from the start: " + kind
	var consumed: int = stage.audit.events
	stage.apply(frame, false)
	if stage.audit.events != consumed or played != [clips.block]:
		return "Repeated receipt replayed the guard reaction: " + kind
	return "passed"
