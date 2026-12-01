extends SceneTree

# Run in a restored developer checkout with --headless --script res://actor_profile_checks.gd.
const Stage = preload("res://shield_stage.gd")
const PYTHON := "../../local/p03_sol4_20261105/dist/p03-windows-x64-write-candidate5/runtime/python.exe"
const READ_AUTHORITY := """
import ast, json, pathlib, sys
module = ast.parse(pathlib.Path(sys.argv[1]).read_text(encoding='utf-8-sig'))
value, = (node.value for node in module.body if isinstance(node, ast.Assign)
          and any(isinstance(key, ast.Name) and key.id == 'GENERAL_CAST_MOVES' for key in node.targets))
print(json.dumps({kind: sorted(moves) for kind, moves in ast.literal_eval(value).items()}))
"""


func _initialize() -> void:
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
	quit(0)
