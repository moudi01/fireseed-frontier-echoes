extends SceneTree
## Prepare the #14 B smoke fixtures with the authority shipped in the Windows package.
## godot --headless --path <project> --script res://smoke_finale_seed.gd -- --sidecar=<package>/sidecar --output=<new-directory>
## Pass --source=<day-49 save-or-retry-checkpoint> to resume the historical campaign.

# Legal player actions from the original #14 campaign on days 49–68.
const PERFECT_PREPARATION := [
	["EV03", [
		"buy_supply 1", "buy_supply 1", "buy_supply 1", "buy_supply 1", "buy_supply 1",
		"depart CONFIRM", "move U", "move B1", "place INIT-S01-A 2 0 1", "fight",
		"run 145", "move V", "move B2", "fight", "run 145",
		"move W", "move C", "case return CONFIRM", "town",
	]],
	["EV05", [
		"buy_supply 1", "depart CONFIRM", "move U", "move B1", "fight",
		"run 145", "move V", "move B", "event EV05 return CONFIRM", "town",
	]],
	["EV07", [
		"route R08", "buy_supply 1", "depart CONFIRM", "move B", "event EV07 return CONFIRM",
		"town",
	]],
	["initial-letters", [
		"thread inquire CONFIRM", "thread assemble EV03,EV05,EV07 CONFIRM", "thread commission SUPPLY EV03 CONFIRM",
	]],
	["errand", [
		"route R01", "buy_supply 1", "buy_supply 1", "buy_supply 1", "buy_supply 1",
		"buy_supply 1", "depart CONFIRM", "move U", "move B1", "place INIT-S01-A 3 0 1",
		"place HERO-H06 5 0 1", "fight", "run 145", "move V", "move S",
		"thread deliver CONFIRM", "move V", "move B1", "move U", "move I",
		"return CONFIRM", "town",
	]],
	["EV09", [
		"route R08", "buy_supply 1", "buy_supply 1", "buy_supply 1", "buy_supply 1",
		"depart CONFIRM", "move U", "move B1", "fight", "run 145",
		"move V", "move B2", "fight", "run 145", "move W",
		"move C", "water load CONFIRM", "move W", "move B2", "move V",
		"move B1", "move U", "move I", "return CONFIRM", "town",
	]],
	["EV12-rest", [
		"rest CONFIRM", "rest CONFIRM",
	]],
	["EV12-redeploy", [
		"deploy HERO-H11 on",
	]],
	["EV12", [
		"route R09", "depart CONFIRM", "move U", "move B1", "fight",
		"run 145", "move V", "move A", "event EV12 destroy CONFIRM", "move V",
		"move B1", "move U", "move I", "return CONFIRM", "town",
	]],
	["EV16", [
		"buy_supply 1", "buy_supply 1", "depart CONFIRM", "move A", "event EV16 receive CONFIRM",
		"move I", "return CONFIRM", "town",
	]],
	["EV19", [
		"route R07", "buy_supply 1", "buy_supply 1", "buy_supply 1", "depart CONFIRM",
		"move B", "medicine return CONFIRM", "town",
	]],
	["EV22", [
		"buy_supply 1", "depart CONFIRM", "move U", "move B1", "fight",
		"run 145", "move V", "move B2", "fight", "run 145",
		"move W", "move T", "move G", "fight", "run 145",
		"move X", "next RG05 CONFIRM", "move U", "move B1", "fight",
		"run 145", "move V", "move A", "event EV22 release CONFIRM", "move V",
		"move B1", "move U", "move I", "return CONFIRM", "town",
	]],
	["EV25-rest", [
		"rest CONFIRM", "rest CONFIRM",
	]],
	["EV25-redeploy", [
		"deploy INIT-S01-A on", "deploy HERO-H11 on",
	]],
	["EV25", [
		"buy_supply 1", "depart CONFIRM", "move U", "move B1", "fight",
		"run 145", "move V", "move B2", "fight", "run 145",
		"move W", "move T", "move G", "fight", "run 145",
		"move X", "next RG05 CONFIRM", "move U", "move B1", "fight",
		"run 145", "move V", "move B", "event EV25 receive CONFIRM", "move V",
		"move B1", "move U", "move I", "return CONFIRM", "town",
	]],
	["EV28-redeploy", [
		"deploy HERO-H11 on",
	]],
	["EV28-rest", [
		"rest CONFIRM", "rest CONFIRM",
	]],
	["EV28", [
		"buy_supply 1", "depart CONFIRM", "move U", "move B1", "fight",
		"run 145", "move V", "move B2", "fight", "run 145",
		"move W", "move T", "move G", "fight", "run 145",
		"move X", "next RG05 CONFIRM", "move U", "move B1", "fight",
		"run 145", "move V", "move B2", "fight", "run 145",
		"move W", "move C", "event EV28 return CONFIRM", "town",
	]],
	["final-letters", [
		"thread follow CONFIRM", "thread answer CONFIRM",
	]],
	["ready-finale", [
		"rest CONFIRM", "rest CONFIRM", "place INIT-S01-A 1 1 1", "deploy INIT-S01-A on", "deploy HERO-H11 on",
		"place HERO-H06 3 0 1",
	]],
]

# Run with the package's own Python and deployment rules so the helper also
# works on a clean checkout with no system Python or external replay script.
const RESTORE_PROGRAM := """
from pathlib import Path
import hashlib
import json
import shlex
import sys

bundle, output, plan = map(Path, sys.argv[1:4])
source = Path(sys.argv[4]) if sys.argv[4] != '-' else None
routes = json.loads(plan.read_text(encoding='utf-8'))
sys.path[:0] = [str(bundle), str(bundle / 'vendor/原型/火种计划_远征灰盒')]

import archive_cache
import finale
import save_storage
from deployment import DeploymentGame
from slice_view import finale_view, valid_command


def require(condition, message):
    if not condition:
        raise RuntimeError(message)


def sha256(path):
    with path.open('rb') as stream:
        return hashlib.file_digest(stream, 'sha256').hexdigest()


def execute(game, action):
    game.execute(action)
    # A normal disk save seals detached history after the same validation.
    archive_cache.seal_validated(game.s)


def write_fixture(game, branch):
    slot = output / branch / 'runs' / 'campaign'
    slot.mkdir(parents=True)
    game.save_path = slot / 'save.json'
    game.persist()
    print(f'{branch} fixture {game.save_path} sha256={sha256(game.save_path)}', flush=True)
    game.save_path = None


if source is not None:
    source_digest = sha256(source)
    print(f'Original source sha256={source_digest}', flush=True)
    if source.name.endswith('.finale_retry.json'):
        _, checkpoint = save_storage.read_signed_sidecar(source)
        require(checkpoint.get('format') == finale.RETRY_FORMAT, 'Unrecognized retry checkpoint format')
        state = checkpoint['state']
        require(checkpoint['game_id'] == state['id'], 'Retry checkpoint belongs to another campaign')
    else:
        _, state = save_storage.read(source)
    game = DeploymentGame.from_state(state)
    archive_cache.seal_validated(game.s, decoded_json=True)
else:
    game = DeploymentGame.new_campaign(seed=11)
    for segment, actions in routes['prefix']:
        for compressed in actions:
            action, repeat = (compressed, 1) if isinstance(compressed, str) else compressed
            verb, *args = shlex.split(action)
            require(action == 'run 600' or valid_command(verb, args), f'{segment} disallows {action}')
            for _ in range(repeat):
                execute(game, action)
        print(f'Seed 11 / {segment} passed on day {game.s["day"]}', flush=True)

state = game.s
prepared = finale_view(game)
require(state['phase'] == 'TOWN' and state['day'] == 49 and not state['debug_tainted']
        and prepared.get('prepared') and prepared.get('route') == 'B'
        and not state['finale']['run'] and not state['finale']['ending']
        and finale.grade(game)['factor'] == 0, 'Source must be the natural day-49 B preparation checkpoint')
output.mkdir(parents=True, exist_ok=False)
write_fixture(game, 'imperfect')

# Persist the final prepared state once. All commands still pass the
# normal per-action validation and update the real journal in memory.
for segment, actions in routes['perfect']:
    for action in actions:
        verb, *args = shlex.split(action)
        if verb == 'run':
            require(game.s['phase'] == 'BATTLE', f'{segment} expected an active battle')
            for _ in range(int(args[0])):
                if game.s['phase'] != 'BATTLE':
                    break
                execute(game, 'step')
            require(game.s['phase'] != 'BATTLE' and game.s['battle_reports'][-1]['result'] == 'VICTORY',
                    f'{segment} expected a finished battle victory')
        else:
            require(valid_command(verb, args), f'Package disallows {action}')
            execute(game, action)
    print(f'{segment} passed on day {game.s["day"]}', flush=True)

grade = finale.grade(game)
require(game.s['phase'] == 'TOWN' and finale_view(game).get('prepared')
        and grade['perfect'] and grade['factor'] == 100 and grade['hidden_thread_ready'],
        'Preparation did not earn ten protections and the last letter')
require(not game.s['finale']['run'] and not game.s['finale']['ending'], 'Preparation reached a terminal state')
write_fixture(game, 'perfect')
if source is not None:
    require(sha256(source) == source_digest, 'The original source changed during fixture preparation')
"""


func _initialize() -> void:
	var options := {}
	for arg in OS.get_cmdline_user_args():
		var parts := arg.split("=", true, 1)
		if parts.size() == 2 and parts[0] in ["--sidecar", "--source", "--output"]:
			options[parts[0]] = parts[1]
	if not options.has("--sidecar") or not options.has("--output"):
		printerr("Set --sidecar=<package>/sidecar --output=<new directory> [--source=<day-49 checkpoint>]")
		quit(2)
		return
	var bundle := ProjectSettings.globalize_path(str(options["--sidecar"]))
	var python := bundle.path_join("runtime/python.exe")
	if not FileAccess.file_exists(python):
		printerr("Packaged Python was missing: ", python)
		quit(2)
		return
	var source: String = options.get("--source", "")
	var prefix: Array = []
	if source.is_empty():
		var history: Script = load("res://smoke_finale_seed_route.gd")
		if history == null or not history.can_instantiate():
			printerr("Could not load the seed 11 command history")
			quit(2)
			return
		prefix = history.STAGES
		source = "-"
	else:
		source = ProjectSettings.globalize_path(source)
	var plan := OS.get_temp_dir().path_join("p06-finale-seed-%d-%d.json" % [OS.get_process_id(), Time.get_ticks_usec()])
	var fixture := FileAccess.open(plan, FileAccess.WRITE)
	if fixture == null:
		printerr("Could not write temporary preparation commands: ", plan)
		quit(2)
		return
	fixture.store_string(JSON.stringify({"prefix": prefix, "perfect": PERFECT_PREPARATION}))
	fixture.close()
	# Only the small Python program is encoded for Windows argument quoting.
	# The complete campaign commands travel in the temporary file.
	var program := Marshalls.utf8_to_base64(RESTORE_PROGRAM)
	var entry := "exec(__import__('base64').b64decode(__import__('sys').argv.pop(1)))"
	var args := PackedStringArray(["-B", "-I", "-c", entry, program, bundle,
		ProjectSettings.globalize_path(str(options["--output"])), plan, source])
	print("Replaying the original #14 preparation in the packaged runtime")
	var logs := []
	var status := OS.execute(python, args, logs, true)
	DirAccess.remove_absolute(plan)
	for log in logs:
		print(log)
	quit(status if status >= 0 else 2)
