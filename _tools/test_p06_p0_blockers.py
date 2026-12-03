"""Run P0 probes on a private desktop, against a package or the editor project.

External probes allow the exact same renderer observer to measure the accepted
pre-fix package. Captures are GPU viewport readbacks, never desktop screenshots.
"""
from __future__ import annotations

import argparse
import importlib.util
import json
from pathlib import Path
import shutil
import time


ROOT = Path(__file__).resolve().parents[1]
PROJECT = ROOT / '原型/P06_首章'
SAVED = ('save.json', 'save.json.bak', 'ledger.json', 'save.json.finale_retry.json')
SPEC = importlib.util.spec_from_file_location('entry_probe', ROOT / '_tools/test_p06_player_entry.py')
ENTRY = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(ENTRY)

HARNESS = '''extends SceneTree
func _initialize() -> void:
    _run.call_deferred()

func _run() -> void:
    var app = load("res://main.tscn").instantiate()
    root.add_child(app)
    app._town_guide_enabled = false
    app._explore_auto_narrative_enabled = false
    app._explore_guide_enabled = false
    var smoke = load("res://smoke.gd").new()
    app.add_child(smoke)
    smoke.app = app
    smoke.mode = "MODE"
    smoke.mouse = true
    var passed = await smoke._wait_ready()
    if passed:
        var checks = load("MODULE")
        passed = checks != null and checks.can_instantiate()
        if passed:
            passed = await checks.run(smoke)
        else:
            smoke.failure = "External observer did not compile"
    var report = {"passed": passed, "failure": smoke.failure, "side_checks": smoke.side_checks,
        "state_version": app.client.frame.get("state_version"),
        "state_digest": app.client.frame.get("state_digest"), "capture_source": "hidden-desktop GPU viewport readback"}
    var out = FileAccess.open(app.data_dir.path_join("probe.json"), FileAccess.WRITE)
    out.store_string(JSON.stringify(report))
    out.close()
    quit(0 if passed else 1)
'''


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--exe', type=Path, required=True)
    parser.add_argument('--sidecar', type=Path)
    parser.add_argument('--output', type=Path, required=True)
    parser.add_argument('--seed', type=Path, help='Save file or complete run folder; copied read-only')
    parser.add_argument('--mode', required=True)
    parser.add_argument('--size', default='1600x900')
    parser.add_argument('--large', action='store_true')
    parser.add_argument('--external', type=Path, help='Observer module loaded by Godot editor')
    parser.add_argument('--pack', type=Path, help='Accepted package to measure with external observer')
    parser.add_argument('--commands', type=Path, help='Native finale-route command fixture')
    parser.add_argument('extra', nargs=argparse.REMAINDER)
    args = parser.parse_args()
    args.output.mkdir(parents=True, exist_ok=False)
    run = args.output / 'runs/probe'
    run.mkdir(parents=True)
    if args.seed and args.seed.is_dir():
        for name in SAVED:
            path = args.seed / name
            if path.is_file():
                shutil.copy2(path, run / name)
    elif args.seed:
        shutil.copy2(args.seed, run / 'save.json')
    if args.commands:
        shutil.copy2(args.commands, args.output / 'probe.finale-commands.json')
    # Display-only preference; no save or protocol data is edited.
    if args.large:
        (args.output / 'display.cfg').write_text('[presentation]\n"大字"=true\n', encoding='utf-8')
    argv = [str(args.exe.resolve()), '--resolution', args.size, '--max-fps', '120',
            '--log-file', str(args.output.resolve() / 'engine.log')]
    if args.external:
        harness = args.output / 'probe.gd'
        harness.write_text(HARNESS.replace('MODE', args.mode).replace(
            'MODULE', args.external.resolve().as_posix()), encoding='utf-8')
        if args.pack:
            argv.extend(['--main-pack', str(args.pack.resolve())])
        else:
            argv.extend(['--path', str(PROJECT)])
        argv.extend(['--script', str(harness.resolve())])
    else:
        argv.extend(['--', f'--smoke={args.mode}'])
    if '--' not in argv:
        argv.append('--')
    argv.extend([f'--data={args.output.resolve()}', '--case=probe'])
    if args.sidecar:
        argv.append(f'--sidecar={args.sidecar.resolve()}')
    if args.large:
        argv.append('--p0-large')
    argv.extend(arg for arg in args.extra if arg != '--')
    initial = ENTRY.hashes(args.output)
    process = ENTRY.DesktopProcess(argv)
    started = time.monotonic()
    try:
        while process.poll() is None:
            if process.owns_interactive_foreground():
                raise RuntimeError('Game stole interactive foreground')
            if time.monotonic() - started > 180:
                raise TimeoutError(args.mode)
            time.sleep(.1)
    finally:
        if process.poll() is None:
            process.terminate()
            process.wait()
        process.close()
    report_path = args.output / ('probe.json' if args.external else f'probe.{args.mode}.json')
    report = json.loads(report_path.read_text(encoding='utf-8')) if report_path.exists() else {}
    report.update(command=argv, process_exit=process.returncode, private_desktop=process.name,
                  interactive_foreground_never_owned=True, initial_hashes=initial,
                  final_hashes=ENTRY.hashes(args.output), elapsed_seconds=time.monotonic()-started)
    report['preserved_initial_files'] = report['final_hashes'] == initial
    (args.output / 'result.json').write_text(json.dumps(report, ensure_ascii=False, indent=2), encoding='utf-8')
    raw = (args.output / 'engine.log').read_text(encoding='utf-8', errors='replace')
    if (process.returncode or not report.get('passed') or report.get('failure') or 'SCRIPT ERROR' in raw
            or args.mode.startswith('p0-') and not report['preserved_initial_files']):
        raise RuntimeError(f'{args.mode}: {report.get("failure")}\n{raw[-2500:]}')
    print(json.dumps({'mode': args.mode, 'output': str(args.output), 'exit': process.returncode,
                      'elapsed_seconds': report['elapsed_seconds']}, ensure_ascii=False))


if __name__ == '__main__':
    main()
