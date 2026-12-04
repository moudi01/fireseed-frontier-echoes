"""Probe battle presentation and sample renderer frames on a private desktop.

Pass the regular Godot editor executable for --exe and an exact exported P06
EXE/PCK for --pack. Omit --pack to exercise the imported editor project. Copy a
signed save or run directory via --seed. The source is never written.
"""
from __future__ import annotations

import argparse
import json
import math
from pathlib import Path
import shutil
import time

from test_p06_player_entry import DesktopProcess, SAVE_FILES, hashes


ROOT = Path(__file__).resolve().parents[1]
PROJECT = ROOT / '原型/P06_首章'
HARNESS = '''extends SceneTree

func _initialize() -> void:
    _run.call_deferred()

func _run() -> void:
    var args := OS.get_cmdline_user_args()
    DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
    var app = load("res://main.tscn").instantiate()
    root.add_child(app)
    app._town_guide_enabled = false
    app._explore_auto_narrative_enabled = false
    app._explore_guide_enabled = false
    var observer: Script = load(MODULE)
    var report: Dictionary
    if observer == null or not observer.can_instantiate():
        report = {"failure": "Battle VFX observer failed to compile"}
    else:
        report = await observer.run(app, MODE, "--baseline" in args, "--readback" in args)
    var file := FileAccess.open(app.data_dir.path_join(REPORT), FileAccess.WRITE)
    file.store_string(JSON.stringify(report))
    file.close()
    quit(0 if report.get("failure", "").is_empty() else 1)
'''


def percentile(values, quantile):
    return sorted(values)[math.ceil(len(values) * quantile) - 1]


def summarize(report):
    for phase in ('regular', 'burst'):
        record = report[phase]
        rows = record['samples']
        frame_ms = [row[0] / 1000 for row in rows]
        record['summary'] = {
            'frames': len(rows), 'p50_frame_ms': percentile(frame_ms, .50),
            'p95_frame_ms': percentile(frame_ms, .95),
            'p95_board_draw_calls': percentile([r[1] for r in rows], .95),
            'max_board_draw_calls': max(r[1] for r in rows),
            'p95_total_draw_calls': percentile([r[2] for r in rows], .95),
            'max_total_draw_calls': max(r[2] for r in rows),
            'p50_board_cpu_ms': percentile([r[3] for r in rows], .50),
            'p50_board_gpu_ms': percentile([r[4] for r in rows], .50),
            'p50_root_cpu_ms': percentile([r[5] for r in rows], .50),
            'p50_root_gpu_ms': percentile([r[6] for r in rows], .50),
            'board_update_modes': sorted({r[7] for r in rows}),
            'battle_frames': sum(r[8] == 'BATTLE' for r in rows),
        }


def validate_performance(args, report):
    summarize(report)
    failures = []
    if report['window_px'] != [int(part) for part in args.size.lower().split('x')]:
        failures.append(f"Requested {args.size}, got {report['window_px']}")
    if report['max_fps'] != 120 or report['vsync'] != 0:
        failures.append('120 FPS cap or disabled vsync did not take effect')
    for phase in ('regular', 'burst'):
        summary = report[phase]['summary']
        rows = report[phase]['samples']
        if summary['battle_frames'] != 600 or any(row[1] <= 0 or row[7] != 4 for row in rows):
            failures.append(f'{phase}: scene/board did not render throughout all 600 samples')
        if not args.baseline and (summary['p50_frame_ms'] > 8.5 or summary['p95_frame_ms'] > 12):
            failures.append(f'{phase}: frame-time gate failed {summary}')
    if not args.baseline and any(report[phase]['summary']['max_total_draw_calls'] > 350
                                 for phase in ('regular', 'burst')):
        failures.append('Regular/burst total draw-call limit of 350 failed')
    if args.compare:
        before = json.loads(args.compare.read_text(encoding='utf-8'))
        for field in ('window_px', 'adapter', 'region', 'encounter', 'before'):
            if before[field] != report[field]:
                failures.append(f'Baseline setup differs for {field}')
        baseline_steps = before['burst']['receipts']
        candidate_steps = report['burst']['receipts']
        # P03 persists measured CPU duration in battle.compute_seconds, so its
        # signed state digest legitimately differs between two executions.
        # Compare the entire saved state, excluding only that exact clock field.
        baseline_state = json.loads((args.compare.parent / 'runs/probe/save.json').read_text(encoding='utf-8'))
        candidate_state = json.loads((args.output / 'runs/probe/save.json').read_text(encoding='utf-8'))
        clocks = [state['battle'].pop('compute_seconds') for state in (baseline_state, candidate_state)]
        semantic_steps = lambda rows: [{key: value for key, value in row.items() if key != 'digest'} for row in rows]
        same_steps = semantic_steps(baseline_steps) == semantic_steps(candidate_steps) and bool(candidate_steps)
        same_state = baseline_state == candidate_state
        if not same_steps or not same_state:
            failures.append('Identical battle actions produced different gameplay state or step sequence')
        report['baseline_comparison'] = {'source': str(args.compare.resolve()),
            'identical_step_coordinates': same_steps, 'identical_gameplay_state': same_state,
            'raw_step_digests_equal': baseline_steps == candidate_steps,
            'excluded_clock_field': '/battle/compute_seconds', 'baseline_compute_seconds': clocks[0],
            'candidate_compute_seconds': clocks[1], 'baseline_steps': len(baseline_steps),
            'candidate_steps': len(candidate_steps)}
    return failures


def launch(args, mode, report_name):
    data = args.output.resolve()
    harness = data / f'probe-{mode}.gd'
    harness.write_text(HARNESS.replace('MODULE', json.dumps((PROJECT / 'smoke_battle_vfx.gd').as_posix(), ensure_ascii=False))
                       .replace('MODE', json.dumps(mode)).replace('REPORT', json.dumps(report_name)), encoding='utf-8')
    log = data / f'engine-{mode}.log'
    argv = [str(args.exe.resolve()), '--resolution', args.size, '--max-fps', '120', '--log-file', str(log)]
    argv += ['--main-pack', str(args.pack.resolve())] if args.pack else ['--path', str(PROJECT)]
    argv += ['--script', str(harness), '--', f'--data={data}', '--case=probe', f'--sidecar={args.sidecar.resolve()}']
    if args.baseline:
        argv.append('--baseline')
    if args.readback:
        argv.append('--readback')
    if mode == 'events':
        argv.append(f'--vfx-steps={args.steps}')
        if args.reduced:
            argv.append('--reduced-vfx')
    process = DesktopProcess(argv)
    started = time.monotonic()
    try:
        while process.poll() is None:
            if process.owns_interactive_foreground():
                raise RuntimeError('Probe owned the interactive foreground')
            if time.monotonic() - started > 95:
                raise TimeoutError(mode)
            time.sleep(.1)
    finally:
        if process.poll() is None:
            process.terminate()
            process.wait()
        process.close()
    result = data / report_name
    report = json.loads(result.read_text(encoding='utf-8')) if result.exists() else {'failure': 'No probe result'}
    report.update(command=argv, process_exit=process.returncode, private_desktop=process.name,
                  interactive_foreground_never_owned=True, elapsed_seconds=time.monotonic() - started)
    engine = log.read_text(encoding='utf-8', errors='replace') if log.exists() else ''
    if process.returncode or 'SCRIPT ERROR' in engine:
        report['engine_tail'] = engine[-4000:]
        if not report.get('failure'):
            report['failure'] = 'Observer/engine process failed'
    return report


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--exe', type=Path, required=True)
    parser.add_argument('--pack', type=Path)
    parser.add_argument('--output', type=Path, required=True)
    parser.add_argument('--sidecar', type=Path, required=True)
    parser.add_argument('--seed', type=Path, required=True)
    parser.add_argument('--size', default='1600x900')
    parser.add_argument('--mode', choices=('performance', 'events', 'settings'), required=True)
    parser.add_argument('--baseline', action='store_true')
    parser.add_argument('--compare', type=Path, help='Baseline result.json for an identical fixture and size')
    parser.add_argument('--readback', action='store_true', help='Save one GPU viewport readback after sampling')
    parser.add_argument('--steps', type=int, default=24, help='Maximum real steps in the events probe')
    parser.add_argument('--reduced', action='store_true', help='Toggle low motion through the settings UI before live events')
    parser.add_argument('--expect', nargs='+', default=[], help='Require each named VFX cue in live receipts')
    parser.add_argument('--expect-cutin', nargs='+', default=[], help='Require native cut-ins from these character kinds')
    args = parser.parse_args()
    if args.baseline and (args.mode != 'performance' or not args.pack):
        parser.error('--baseline requires --mode performance and the accepted --pack')
    if args.compare and (args.mode != 'performance' or args.baseline):
        parser.error('--compare requires a candidate performance run')
    if (args.reduced or args.expect or args.expect_cutin) and args.mode != 'events':
        parser.error('--reduced, --expect and --expect-cutin require --mode events')
    if args.steps <= 0 or args.reduced and args.expect_cutin:
        parser.error('Use a positive step limit and leave cut-in expectations empty in reduced motion')
    args.output.mkdir(parents=True, exist_ok=False)
    slot = args.output / 'runs/probe'
    slot.mkdir(parents=True)
    if args.seed.is_dir():
        for name in SAVE_FILES:
            source = args.seed / name
            if source.is_file():
                shutil.copy2(source, slot / name)
    else:
        shutil.copy2(args.seed, slot / 'save.json')
    initial = hashes(args.output)
    report = launch(args, args.mode, 'probe.json')
    failures = [report['failure']] if report.get('failure') else []
    if args.mode == 'performance' and 'regular' in report:
        failures += validate_performance(args, report)
    if args.mode == 'events' and not failures:
        missing = sorted(set(args.expect) - report['cue_types'].keys())
        missing_cutins = sorted(set(args.expect_cutin) - {row['kind'] for row in report['cutins']})
        if missing:
            failures.append(f'Live receipts did not exercise VFX cues {missing}')
        if missing_cutins:
            failures.append(f'Live receipts did not show cut-ins for {missing_cutins}')
    if args.mode == 'settings' and not failures:
        cold = launch(args, 'settings-cold', 'probe-cold.json')
        report['cold'] = cold
        if cold.get('failure'):
            failures.append(cold['failure'])
    report.update(initial_saved_files=initial, final_saved_files=hashes(args.output), failures=failures)
    if args.mode == 'settings' and report['initial_saved_files'] != report['final_saved_files']:
        failures.append('Changing display settings altered campaign files')
    output = args.output / 'result.json'
    output.write_text(json.dumps(report, ensure_ascii=False, indent=2), encoding='utf-8')
    if failures:
        raise RuntimeError(f'{output}\n' + '\n'.join(failures))
    print(f'PASS {args.mode} {args.size} {output}')


if __name__ == '__main__':
    main()
