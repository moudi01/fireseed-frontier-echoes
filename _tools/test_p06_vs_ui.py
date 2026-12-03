"""Read-only slice-1 UI probes on the native Godot renderer.

Uses the existing isolated Win32 desktop runner. --external observes an accepted
pre-fix package with the identical checks. --mode vs-menu-contrast tests a clean
default player entry without selecting a slot or booting the authority runtime.
GPU readbacks are explicitly labelled; they are not desktop screenshots.
"""
from __future__ import annotations

import argparse
import importlib.util
import json
from pathlib import Path
import shutil
import subprocess
import sys
import time

ROOT = Path(__file__).resolve().parents[1]
PROJECT = ROOT / '原型/P06_首章'
spec = importlib.util.spec_from_file_location('p0_runner', ROOT / '_tools/test_p06_p0_blockers.py')
P0 = importlib.util.module_from_spec(spec)
spec.loader.exec_module(P0)

TITLE_HARNESS = '''extends SceneTree
func _initialize() -> void:
    _run.call_deferred()
func _run() -> void:
    var app = load("res://main.tscn").instantiate()
    root.add_child(app)
    await process_frame
    var smoke = load("res://smoke.gd").new()
    app.add_child(smoke)
    smoke.app = app
    smoke.mode = "MODE"
    if smoke.mode != "vs-menu-contrast":
        if not await smoke._wait_ready():
            quit(1)
            return
    var passed: bool = await load("MODULE").run(smoke)
    var report = {"passed": passed, "failure": smoke.failure, "side_checks": smoke.side_checks,
        "window_size": [root.size.x, root.size.y], "capture_source": "GPU viewport readback"}
    var file = FileAccess.open(app.data_dir.path_join("probe.json"), FileAccess.WRITE)
    file.store_string(JSON.stringify(report))
    file.close()
    quit(0 if passed else 1)
'''


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--exe', type=Path, required=True)
    parser.add_argument('--output', type=Path, required=True)
    parser.add_argument('--sidecar', type=Path)
    parser.add_argument('--seed', type=Path)
    parser.add_argument('--mode', required=True, choices=(
        'vs-field-menu', 'vs-town-copy', 'vs-battle-labels', 'vs-menu-contrast', 'vs-battle-return-menu'))
    parser.add_argument('--size', default='1600x900')
    parser.add_argument('--large', action='store_true')
    parser.add_argument('--external', action='store_true', help='Use editor + current observer')
    parser.add_argument('--pack', type=Path, help='Use exact accepted PCK with external observer')
    parser.add_argument('--baseline', action='store_true')
    args = parser.parse_args()
    if args.mode not in ('vs-menu-contrast', 'vs-battle-return-menu'):
        argv = [sys.executable, '-X', 'utf8', '-B', str(ROOT / '_tools/test_p06_p0_blockers.py'),
                '--exe', str(args.exe), '--output', str(args.output), '--mode', args.mode,
                '--size', args.size]
        for name in ('sidecar', 'seed', 'pack'):
            if getattr(args, name):
                argv += ['--' + name, str(getattr(args, name))]
        if args.external:
            argv += ['--external', str(PROJECT / 'smoke_vs_ui.gd')]
        if args.large:
            argv.append('--large')
        if args.baseline:
            argv += ['--', '--vs-baseline']
        subprocess.run(argv, check=True)
        result = json.loads((args.output / 'result.json').read_text(encoding='utf-8'))
        assert result['preserved_initial_files'], 'A UI observer changed the saved file set or hashes'
        return
    args.output.mkdir(parents=True, exist_ok=False)
    if args.seed:
        run = args.output / 'runs/probe'
        run.mkdir(parents=True)
        shutil.copy2(args.seed, run / 'save.json')
    initial = P0.ENTRY.hashes(args.output)
    if args.large:
        (args.output / 'display.cfg').write_text('[presentation]\n"大字"=true\n', encoding='utf-8')
    harness = args.output.resolve() / 'probe.gd'
    harness.write_text(TITLE_HARNESS.replace('MODULE', (PROJECT / 'smoke_vs_ui.gd').as_posix()).replace('MODE', args.mode), encoding='utf-8')
    argv = [str(args.exe.resolve()), '--resolution', args.size, '--max-fps', '120',
            '--log-file', str(args.output.resolve() / 'engine.log')]
    argv += ['--main-pack', str(args.pack.resolve())] if args.pack else ['--path', str(PROJECT)]
    argv += ['--script', str(harness), '--', f'--data={args.output.resolve()}']
    if args.seed:
        argv.append('--case=probe')
    if args.sidecar:
        argv += [f'--sidecar={args.sidecar.resolve()}']
    if args.baseline:
        argv.append('--vs-baseline')
    process = P0.ENTRY.DesktopProcess(argv)
    start = time.monotonic()
    try:
        while process.poll() is None:
            assert not process.owns_interactive_foreground()
            if time.monotonic() - start > 45:
                raise TimeoutError('Title observer')
            time.sleep(.1)
    finally:
        if process.poll() is None:
            process.terminate()
            process.wait()
        process.close()
    report = json.loads((args.output / 'probe.json').read_text(encoding='utf-8'))
    report.update(command=argv, process_exit=process.returncode, elapsed_seconds=time.monotonic()-start)
    (args.output / 'result.json').write_text(json.dumps(report, ensure_ascii=False, indent=2), encoding='utf-8')
    raw = (args.output / 'engine.log').read_text(encoding='utf-8', errors='replace')
    assert process.returncode == 0 and report['passed'] and 'SCRIPT ERROR' not in raw, report
    assert P0.ENTRY.hashes(args.output) == initial, 'Observer changed persistent files'
    if args.mode == 'vs-menu-contrast':
        assert not (args.output / 'runs').exists(), 'Title browsing created a slot'
    print(f'PASS {args.mode}: {args.output}')


if __name__ == '__main__':
    main()
