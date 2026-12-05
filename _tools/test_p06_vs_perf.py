"""Measure signed P06 scenes on a private Windows GPU desktop.

Use the Godot editor executable for --exe. Supply an exported EXE or PCK to
--pack to observe that exact build without modifying it. Omit --pack for the
imported worktree project. --fixtures accepts {"scenes": [...]} or an array.
Each row needs id, seed, phase and region (null for town). Seed paths are
relative to the manifest and can be save.json files or whole run directories.
Use phase CONTACT for an EXPLORE save with pending enemy contact. Optional
site, encounter and battle_board_id pin the signed scene. BATTLE runs four
live steps by default. Set burst:false for a steady-only spot check.

Each process receives its own copy of the fixture. Output includes the raw
frames, cold startup stages, signed receipts, and resulting slot. Keep that
directory when supplying its summary.json to --compare.

Use pack_p06_perf_fixtures.py to store a portable manifest and checksummed
copies of the same fixtures for subsequent asset changes or another machine.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import math
from pathlib import Path
import re
import shutil
import sys
import time

# The bundled Python uses an isolated ._pth and omits the script directory.
sys.path.insert(0, str(Path(__file__).resolve().parent))
from test_p06_player_entry import DesktopProcess, SAVE_FILES


ROOT = Path(__file__).resolve().parents[1]
PROJECT = ROOT / '原型/P06_首章'
OBSERVER = PROJECT / 'smoke_vs_perf.gd'
DEFAULT_SIZES = ('1280x800', '1600x900', '1920x1080')
SLOT = Path('runs/probe')
CLOCK_FIELD = '/battle/compute_seconds'
STEP_COUNT = 4
WARMUP_FRAMES = 90
COORDINATES = ('version', 'tick', 'phase', 'battle_id', 'region', 'site', 'command', 'args')


def read_json(path):
    return json.loads(path.read_text(encoding='utf-8-sig'))


def write_json(path, value):
    path.write_text(json.dumps(value, indent=2, ensure_ascii=False, allow_nan=False) + '\n', encoding='utf-8')


def sha256(path):
    with path.open('rb') as stream:
        return hashlib.file_digest(stream, 'sha256').hexdigest()


def slot_hashes(directory):
    return {name: sha256(directory / name) for name in SAVE_FILES if (directory / name).is_file()}


def load_fixtures(path):
    raw = read_json(path)
    rows = raw.get('scenes') if isinstance(raw, dict) else raw
    bundle = raw.get('fixture_bundle') if isinstance(raw, dict) else None
    if not isinstance(rows, list) or not rows:
        raise ValueError('Fixture manifest must contain at least one scene')
    if bundle is not None and (not isinstance(bundle, dict) or bundle.get('version') != 1
                               or not isinstance(bundle.get('files'), dict)):
        raise ValueError('Unknown fixture bundle format')
    fixtures = []
    ids = set()
    for row in rows:
        if not isinstance(row, dict) or not {'id', 'seed', 'phase', 'region'} <= row.keys():
            raise ValueError('Every fixture needs id, seed, phase and region')
        name = row['id']
        if not isinstance(name, str) or not re.fullmatch(r'[a-zA-Z0-9][a-zA-Z0-9_-]*', name):
            raise ValueError(f'Invalid fixture id {name!r}')
        if name.casefold() in ids:
            raise ValueError(f'Duplicate fixture id {name!r}')
        ids.add(name.casefold())
        phase = row['phase']
        if phase not in ('TOWN', 'EXPLORE', 'CONTACT', 'BATTLE'):
            raise ValueError(f'{name}: expected TOWN, EXPLORE, CONTACT, or BATTLE')
        for field in ('region', 'site', 'encounter', 'battle_board_id'):
            if field in row and row[field] is not None and not isinstance(row[field], str):
                raise ValueError(f'{name}: {field} must be a string or null')
        burst = row.get('burst', phase == 'BATTLE')
        if not isinstance(burst, bool) or burst and phase != 'BATTLE':
            raise ValueError(f'{name}: burst must be a boolean and requires phase BATTLE')
        if not isinstance(row['seed'], str) or not row['seed']:
            raise ValueError(f'{name}: seed must be a nonempty path')
        seed = (path.parent / row['seed']).resolve(strict=True)
        if seed.is_file():
            if seed.suffix.lower() != '.json':
                raise ValueError(f'{name}: seed file must be JSON')
        elif not (seed / 'save.json').is_file():
            raise ValueError(f'{name}: run directory lacks save.json')
        if bundle is not None:
            if not seed.is_relative_to(path.parent.resolve()) or not seed.is_dir():
                raise ValueError(f'{name}: fixture bundle must contain its own slot directory')
            if slot_hashes(seed) != bundle['files'].get(name):
                raise ValueError(f'{name}: fixture bundle file checksums do not match')
        fixtures.append({**row, 'seed': str(seed), 'burst': burst})
    return fixtures


def launch(args, fixture, size, directory):
    log_path = directory / 'engine.log'
    argv = [str(args.exe), '--resolution', size, '--max-fps', '120', '--log-file', str(log_path)]
    argv += ['--main-pack', str(args.pack)] if args.pack else ['--path', str(PROJECT)]
    argv += ['--script', str(args.observer), '--', '--case=probe', f'--data={directory}',
             f'--sidecar={args.sidecar}', f'--perf-frames={args.frames}']
    if args.readback:
        argv.append('--perf-readback')
    if args.scenery_breakdown:
        argv.append('--perf-scenery-breakdown')
    host_start = time.time()
    started = time.monotonic()
    process = DesktopProcess(argv)
    failure = ''
    foreground = False
    try:
        while process.poll() is None:
            if process.owns_interactive_foreground():
                foreground = True
                failure = 'The private-desktop process owned the interactive foreground'
                break
            if time.monotonic() - started > args.timeout:
                failure = f'The observer exceeded its {args.timeout:g}-second timeout'
                break
            time.sleep(.1)
    finally:
        try:
            if process.poll() is None:
                process.terminate()
                process.wait()
        finally:
            process.close()
    report_path = directory / 'observer.json'
    report = read_json(report_path) if report_path.is_file() else {}
    report.update(command=argv, process_exit=process.returncode, private_desktop=process.name,
                  interactive_foreground_never_owned=not foreground, fixture=fixture, size=size,
                  elapsed_seconds=time.monotonic() - started)
    failures = [value for value in (failure, report.get('failure')) if value]
    engine = log_path.read_text(encoding='utf-8', errors='replace') if log_path.is_file() else ''
    if not report_path.is_file() or process.returncode != 0 or re.search(r'(?m)^\s*(?:SCRIPT )?ERROR:', engine):
        report['engine_tail'] = engine[-4000:]
        failures.append(f'The observer or engine failed (exit {process.returncode}); see {log_path.name}')
    for name in ('first_post_draw', 'first_board_post_draw'):
        cold = report.get('cold', {})
        if f'{name}_unix_sec' in cold:
            cold[f'host_launch_to_{name}_ms'] = (cold[f'{name}_unix_sec'] - host_start) * 1000
    return report, failures


def percentile(values, quantile):
    return sorted(values)[math.ceil(len(values) * quantile) - 1]


def summary_stats(values):
    return {'p50': percentile(values, .50), 'p95': percentile(values, .95), 'max': max(values)}


def summarize_phase(phase, record, fixture, expected_frames, failures):
    columns = record.get('columns', [])
    samples = record.get('samples', [])
    fields = ('frame_usec', 'board_draw_calls', 'total_draw_calls', 'board_cpu_ms', 'board_gpu_ms',
              'root_cpu_ms', 'root_gpu_ms', 'board_update_mode', 'board_update_requested', 'board_visible', 'scene')
    if not samples or len(samples) != expected_frames or not set(fields) <= set(columns) \
            or any(len(row) != len(columns) for row in samples):
        failures.append(f'{phase}: expected {expected_frames} complete post-draw frames, got {len(samples)}')
        return {}
    values = dict(zip(columns, zip(*samples, strict=True), strict=True))
    for name in fields[:7]:
        if any(not isinstance(value, (int, float)) or not math.isfinite(value) or value < 0
               for value in values[name]):
            failures.append(f'{phase}: invalid renderer statistics in {name}')
            return {}
    if any(frame <= 0 for frame in values['frame_usec']) or any(dc <= 0 for dc in values['total_draw_calls']):
        failures.append(f'{phase}: a sampled post-draw frame has no elapsed time or global draw calls')
        return {}
    if not all(values['board_visible']) or set(values['scene']) != {fixture['phase']}:
        failures.append(f'{phase}: the requested scene or its board was hidden during sampling')
    frame_ms = [interval / 1000 for interval in values['frame_usec']]
    requested = values['board_update_requested']
    observed = [request and draw > 0 for request, draw in zip(requested, values['board_draw_calls'], strict=True)]
    metrics = {'frames': len(samples), 'wall_frame_ms': summary_stats(frame_ms),
               'observed_average_fps': len(samples) * 1000 / sum(frame_ms),
               'board_update_modes': sorted(set(values['board_update_mode'])),
               'board_update_requested_frames': sum(requested), 'board_draw_frames': sum(observed),
               'cached_board_frames': sum(not request for request in requested)}
    for name in ('total_draw_calls', 'root_cpu_ms', 'root_gpu_ms'):
        metrics[name] = summary_stats(values[name])
    for name in ('board_draw_calls', 'board_cpu_ms', 'board_gpu_ms'):
        # Counters may retain the previous draw when UPDATE_ONCE finishes. Do
        # not count those repeated values as work that happened on cached frames.
        rendered = [value for value, fresh in zip(values[name], observed, strict=True) if fresh]
        metrics[name] = summary_stats(rendered) if rendered else None
    metrics['board_draw_calls_per_wall_frame'] = summary_stats(
        [draw if fresh else 0 for draw, fresh in zip(values['board_draw_calls'], observed, strict=True)])
    metrics['timing_positive_frames'] = {
        name: sum(value > 0 for value, fresh in zip(values[name], observed, strict=True) if fresh)
        if name.startswith('board_') else sum(value > 0 for value in values[name])
        for name in ('board_cpu_ms', 'board_gpu_ms', 'root_cpu_ms', 'root_gpu_ms')}
    if any(request and not fresh for request, fresh in zip(requested, observed, strict=True)):
        failures.append(f'{phase}: the board requested rendering but reported zero visible draws')
    if fixture['phase'] == 'BATTLE' and not all(observed):
        failures.append(f'{phase}: the live battle board did not draw on every frame')
    if phase == 'burst':
        receipts = record.get('receipts', [])
        if len(receipts) != STEP_COUNT:
            failures.append(f'{phase}: expected four committed steps, got {len(receipts)}')
        for index, receipt in enumerate(receipts):
            start = receipt['receipt_frame'] - 1
            stop = receipts[index + 1]['submitted_frame'] if index + 1 < len(receipts) else len(samples)
            if not any(observed[start:stop]):
                failures.append(f'{phase}: no board draw observed for committed tick {receipt["tick"]}')
    return metrics


def summarize_cold(cold, budget_ms):
    if not cold.get('initial_frames') or not cold.get('first_board_row'):
        return {}
    measures = {
        'first_app_interval_ms': cold['initial_frames'][0][0] / 1000,
        'first_signed_board_interval_ms': cold['first_board_row'][0] / 1000,
        'first_16_app_intervals_ms': [row[0] / 1000 for row in cold['initial_frames']],
        'first_16_signed_scene_intervals_ms': [row[0] / 1000 for row in cold['signed_scene_frames'][:16]],
        'all_startup_scene_intervals_ms': [row[0] / 1000 for row in cold['signed_scene_frames']],
        'worst_startup_scene_interval_ms': max(row[0] for row in cold['signed_scene_frames']) / 1000,
        'render_sync_peak_ms': max(cold['render_sync_usec']) / 1000 if cold.get('render_sync_usec') else None,
        'first_board_draw_calls': cold['first_board_row'][1],
        'first_board_global_draw_calls': cold['first_board_row'][2],
        'first_board_cpu_ms': cold['first_board_row'][3],
        'first_board_gpu_ms': cold['first_board_row'][4],
        'resource_load_ms': (cold['load_end_usec'] - cold['load_begin_usec']) / 1000,
        'instantiate_ms': (cold['instantiate_end_usec'] - cold['load_end_usec']) / 1000,
        'app_ready_ms': (cold['ready_end_usec'] - cold['ready_begin_usec']) / 1000,
        'autoload_and_observer_setup_ms': (cold['load_begin_usec'] - cold['observer_initialize_usec']) / 1000
            if 'observer_initialize_usec' in cold else None,
        'font_first_measure_ms': cold['font_first_measure_usec'] / 1000 if 'font_first_measure_usec' in cold else None,
        'ready_to_first_draw_ms': (cold['first_post_draw_usec'] - cold['ready_end_usec']) / 1000
            if 'first_post_draw_usec' in cold else None,
        'cold_frame_budget_ms': budget_ms,
    }
    for mark in ('first_post_draw', 'first_snapshot_post_draw', 'first_board_post_draw', 'models_settled_post_draw'):
        if f'{mark}_usec' in cold:
            measures[f'engine_clock_to_{mark}_ms'] = cold[f'{mark}_usec'] / 1000
        if f'host_launch_to_{mark}_ms' in cold:
            measures[f'host_launch_to_{mark}_ms'] = cold[f'host_launch_to_{mark}_ms']
    measured = max(measures['first_app_interval_ms'], measures['first_signed_board_interval_ms'])
    measures['budget_result'] = ('not_evaluated' if budget_ms is None else 'pass' if measured <= budget_ms else 'fail')
    return measures


def evaluate(args, report, fixture, size, initial_files, final_files, failures):
    if report.get('window_px') != list(map(int, size.split('x'))):
        failures.append(f'Requested physical resolution {size}, got {report.get("window_px")}')
    if report.get('max_fps') != 120 or report.get('vsync') != 0:
        failures.append('120 FPS cap or disabled vsync did not take effect')
    if not report.get('adapter') or not report.get('renderer') or report.get('display_server') == 'headless':
        failures.append('GPU adapter or rendering method was not verified')
    if report.get('warmup_frames') != WARMUP_FRAMES:
        failures.append(f'Expected {WARMUP_FRAMES} warmup frames')
    cold = report.get('cold', {})
    board = cold.get('first_board_row', [])
    if not cold.get('first_post_draw_usec') or not cold.get('first_snapshot_post_draw_usec') \
            or not cold.get('first_board_post_draw_usec') or not board or board[1] <= 0 or board[8:10] != [True, True]:
        failures.append('No positive, visible post-draw board proof from the signed cold scene')
    if not cold.get('model_status', {}).get('complete'):
        failures.append('The signed scene did not draw its complete staged models before warmup')
    if not report.get('geometry') or not report.get('board_px'):
        failures.append('The signed scene did not record its board geometry and viewport size')
    report['cold_summary'] = summarize_cold(cold, args.first_frame_budget_ms)
    before = report.get('before', {})
    if before.get('saved_files') != initial_files or before != report.get('after_warmup') \
            or before != report.get('after_regular') or before.get('pending') != {}:
        failures.append('Opening, warming up, or observing the steady scene changed the saved authority')
    final_authority = report.get('after_burst' if fixture['burst'] else 'after_regular', {})
    if final_authority.get('saved_files') != final_files or final_authority.get('pending') != {}:
        failures.append('On-disk slot state did not match the last verified observer state')
    if args.readback and report.get('after_readback') != final_authority:
        failures.append('GPU readback changed the saved authority or did not finish')

    perf_failures = []
    if args.scene_startup_budget_ms is not None and report['cold_summary']:
        elapsed = report['cold_summary']['worst_startup_scene_interval_ms']
        if elapsed > args.scene_startup_budget_ms:
            perf_failures.append(f'Entire cold scene startup: {elapsed:.3f} ms exceeds {args.scene_startup_budget_ms:g} ms')
    if args.first_frame_budget_ms is not None and report['cold_summary']:
        # The initial interval includes synchronous load, instantiate, and
        # ready. The board interval measures the first signed board frame.
        for name, elapsed in (('first app post-draw', cold['initial_frames'][0][0] / 1000),
                              ('first signed board frame', board[0] / 1000)):
            if elapsed > args.first_frame_budget_ms:
                perf_failures.append(f'{name}: {elapsed:.3f} ms exceeds {args.first_frame_budget_ms:g} ms')
    for phase in ('regular', 'burst') if fixture['burst'] else ('regular',):
        record = report.get(phase, {})
        if record.get('failure') and record['failure'] not in failures:
            failures.append(record['failure'])
        metrics = summarize_phase(phase, record, fixture, args.frames, failures)
        record['summary'] = metrics
        if not metrics:
            continue
        limits = [(metrics['wall_frame_ms']['p50'], args.p50_ms, 'p50 wall frame ms'),
                  (metrics['wall_frame_ms']['p95'], args.p95_ms, 'p95 wall frame ms')]
        if fixture['phase'] in ('CONTACT', 'BATTLE'):
            limits.append((metrics['total_draw_calls']['max'], args.max_draw_calls, 'maximum global draws'))
        for measured, limit, label in limits:
            if measured > limit:
                perf_failures.append(f'{phase}: {label} {measured:.3f} exceeds {limit:g}')
    report['performance_failures'] = perf_failures
    if not args.measure_only:
        failures.extend(perf_failures)


def read_gameplay_state(path, exclude_clock):
    state = read_json(path)
    battle = state.get('battle')
    if not exclude_clock or not isinstance(battle, dict) or 'compute_seconds' not in battle:
        return state, {}
    value = battle['compute_seconds']
    if type(value) not in (int, float) or not math.isfinite(value):
        raise ValueError(f'{path} has a non-numeric {CLOCK_FIELD}')
    return state, {CLOCK_FIELD: battle.pop('compute_seconds')}


def compare(case, report, baseline_path, failures):
    baseline = read_json(baseline_path)
    comparison = {'baseline_result': str(baseline_path), 'metric_delta_candidate_minus_baseline': {}}
    comparable = ('fixture_definition', 'scene', 'initial_saved_files', 'before', 'adapter', 'adapter_type',
                  'renderer', 'graphics_api', 'window_px', 'board_px', 'max_fps', 'vsync', 'warmup_frames')
    comparison['setup_differences'] = [name for name in comparable if baseline.get(name) != report.get(name)]
    if baseline.get('validation_failures') or comparison['setup_differences']:
        failures.append(f'Baseline measurements failed or setup differs: {comparison["setup_differences"]}')
    old_geometry = baseline.get('geometry') or {}
    new_geometry = report.get('geometry') or {}
    comparison['geometry_differences'] = sorted(key for key in old_geometry.keys() | new_geometry.keys()
                                                if old_geometry.get(key) != new_geometry.get(key))
    comparison['identical_board_geometry'] = bool(old_geometry and new_geometry and not comparison['geometry_differences'])
    if not comparison['identical_board_geometry']:
        failures.append(f'Baseline and candidate board geometry differs: {comparison["geometry_differences"]}')
    for phase in ('regular', 'burst'):
        old = baseline.get(phase, {}).get('summary', {})
        new = report.get(phase, {}).get('summary', {})
        if not (old and new):
            continue
        if old['frames'] != new['frames']:
            failures.append(f'{phase}: baseline and candidate sample lengths differ')
        comparison['metric_delta_candidate_minus_baseline'][phase] = {
            metric: {label: new[metric][label] - old[metric][label] for label in ('p50', 'p95', 'max')}
            for metric in ('wall_frame_ms', 'total_draw_calls', 'board_draw_calls', 'board_cpu_ms',
                           'board_gpu_ms', 'root_cpu_ms', 'root_gpu_ms')
            if old[metric] is not None and new[metric] is not None}
    initial = baseline_path.parent / SLOT / 'save.json'
    final = case / SLOT / 'save.json'
    if sha256(initial) != baseline['final_saved_files']['save.json'] \
            or sha256(final) != report['final_saved_files']['save.json']:
        failures.append('A saved state used for comparison has changed since sampling')
    live = report['fixture_definition']['burst']
    old_state, old_clock = read_gameplay_state(initial, live)
    new_state, new_clock = read_gameplay_state(final, live)
    comparison['excluded_fields'] = sorted(old_clock.keys() | new_clock.keys())
    comparison['baseline_excluded_values'] = old_clock
    comparison['candidate_excluded_values'] = new_clock
    comparison['identical_gameplay_state'] = old_clock.keys() == new_clock.keys() and \
        json.dumps(old_state, sort_keys=True, allow_nan=False) == json.dumps(new_state, sort_keys=True, allow_nan=False)
    old_steps = baseline.get('burst', {}).get('receipts', [])
    new_steps = report.get('burst', {}).get('receipts', [])
    coordinates = lambda rows: [{key: row[key] for key in COORDINATES} for row in rows]
    expected_steps = STEP_COUNT if live else 0
    comparison['identical_step_coordinates'] = (len(old_steps) == len(new_steps) == expected_steps
                                                and coordinates(old_steps) == coordinates(new_steps))
    comparison['raw_step_digests_equal'] = [row['digest'] for row in old_steps] == [row['digest'] for row in new_steps]
    if not comparison['identical_gameplay_state'] or not comparison['identical_step_coordinates']:
        failures.append('Baseline and candidate did not produce identical gameplay state and step coordinates')
    return comparison


def run_case(args, fixture, size, case, baseline_results):
    case.mkdir(parents=True)
    target = case / SLOT
    target.mkdir(parents=True)
    seed = Path(fixture['seed'])
    if seed.is_file():
        shutil.copy2(seed, target / 'save.json')
    else:
        for file in SAVE_FILES:
            if (seed / file).is_file():
                shutil.copy2(seed / file, target / file)
    fixture_definition = {key: value for key, value in fixture.items() if key != 'seed'}
    write_json(case / 'fixture.json', fixture_definition)
    initial = slot_hashes(target)
    source_hashes = sha256(seed) if seed.is_file() else slot_hashes(seed)
    report, failures = launch(args, fixture, size, case)
    final = slot_hashes(target)
    report.update(fixture_definition=fixture_definition, initial_saved_files=initial, final_saved_files=final)
    evaluate(args, report, fixture, size, initial, final, failures)
    if source_hashes != (sha256(seed) if seed.is_file() else slot_hashes(seed)):
        failures.append('The source fixture was changed during sampling')
    if any(case.glob('probe.pending.json*')):
        failures.append('An unresolved command journal remained after process exit')
    report['validation_failures'] = [item for item in failures if item not in report['performance_failures']]
    if args.compare:
        baseline = baseline_results.get((fixture['id'], size))
        if baseline is None:
            failures.append('Comparison summary lacks this scene and size')
        else:
            try:
                report['comparison'] = compare(case, report, baseline, failures)
            except (OSError, ValueError, KeyError, TypeError) as error:
                failures.append(f'Unable to compare saved results: {error}')
    report.update(failures=failures, passed=not failures)
    return report


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--exe', type=Path, required=True, help='Godot editor executable')
    parser.add_argument('--pack', type=Path, help='Original exported PCK or embedded-PCK EXE')
    parser.add_argument('--sidecar', type=Path, required=True)
    parser.add_argument('--fixtures', type=Path, required=True, help='Signed fixture manifest JSON')
    parser.add_argument('--output', type=Path, required=True)
    parser.add_argument('--compare', type=Path, help='Baseline summary.json and its neighboring results')
    parser.add_argument('--sizes', nargs='+', default=DEFAULT_SIZES, help='Physical sizes, e.g. 1280x800 1600x900 1920x1080')
    parser.add_argument('--frames', type=int, default=600, help='Each steady sample and each live burst')
    parser.add_argument('--readback', action='store_true', help='Save one root GPU viewport PNG after each run')
    parser.add_argument('--scenery-breakdown', action='store_true', help='Inventory visible scenery geometry after timing')
    parser.add_argument('--measure-only', action='store_true', help='Report budget breaches while enforcing observation and authority checks')
    parser.add_argument('--first-frame-budget-ms', type=float, help='Gate first app and first signed board intervals, including their cold work')
    parser.add_argument('--scene-startup-budget-ms', type=float, help='Gate every signed scene frame until models settle, including frames beyond the first 16')
    parser.add_argument('--p50-ms', type=float, default=8.5)
    parser.add_argument('--p95-ms', type=float, default=12)
    parser.add_argument('--max-draw-calls', type=int, default=350, help='Maximum global draws in contact and battle frames')
    parser.add_argument('--timeout', type=float, default=120, help='Maximum seconds per isolated scene process')
    args = parser.parse_args()
    sizes = [size.lower() for group in args.sizes for size in group.split(',')]
    if len(sizes) != len(set(sizes)) or any(not re.fullmatch(r'[1-9]\d*x[1-9]\d*', value) for value in sizes):
        parser.error('Use distinct sizes WIDTHxHEIGHT')
    limits = [args.frames, args.timeout, args.p50_ms, args.p95_ms, args.max_draw_calls]
    if args.first_frame_budget_ms is not None:
        limits.append(args.first_frame_budget_ms)
    if args.scene_startup_budget_ms is not None:
        limits.append(args.scene_startup_budget_ms)
    if any(not math.isfinite(value) or value <= 0 for value in limits):
        parser.error('Frame counts, timeouts, and budgets must be positive and finite')
    args.exe = args.exe.resolve(strict=True)
    args.pack = args.pack.resolve(strict=True) if args.pack else None
    args.sidecar = args.sidecar.resolve(strict=True)
    if not (args.sidecar / 'launch_runtime.py').is_file() or not (args.sidecar / 'runtime/python.exe').is_file():
        parser.error('--sidecar must contain the staged launch_runtime.py and runtime/python.exe')
    args.fixtures = args.fixtures.resolve(strict=True)
    fixtures = load_fixtures(args.fixtures)
    args.output = args.output.resolve()
    baseline_results = {}
    if args.compare:
        args.compare = args.compare.resolve(strict=True)
        for row in read_json(args.compare)['runs']:
            baseline_results[(row['id'], row['size'])] = args.compare.parent / row['result']
    args.output.mkdir(parents=True, exist_ok=False)
    args.observer = args.output / OBSERVER.name
    shutil.copy2(OBSERVER, args.observer)
    summary = {'schema_version': 1, 'exe': str(args.exe), 'exe_sha256': sha256(args.exe),
               'pack': str(args.pack) if args.pack else None, 'pack_sha256': sha256(args.pack) if args.pack else None,
               'sidecar': str(args.sidecar), 'manifest': str(args.fixtures), 'manifest_sha256': sha256(args.fixtures),
               'observer_sha256': sha256(args.observer), 'baseline_summary': str(args.compare) if args.compare else None,
               'sizes': sizes, 'sample_frames': args.frames, 'warmup_frames': WARMUP_FRAMES,
               'max_fps': 120, 'vsync': 'disabled', 'measure_only': args.measure_only,
               'budgets': {'p50_wall_frame_ms': args.p50_ms, 'p95_wall_frame_ms': args.p95_ms,
                           'max_global_draw_calls': args.max_draw_calls,
                           'max_global_draw_calls_applies_to': ['CONTACT', 'BATTLE'],
                           'first_frame_ms': args.first_frame_budget_ms,
                           'scene_startup_ms': args.scene_startup_budget_ms}, 'runs': [], 'complete': False, 'passed': False}
    summary_path = args.output / 'summary.json'
    for fixture in fixtures:
        for size in sizes:
            case = args.output / fixture['id'] / size
            result = case / 'result.json'
            try:
                report = run_case(args, fixture, size, case, baseline_results)
            except (OSError, ValueError, RuntimeError, KeyError, TypeError, IndexError) as error:
                case.mkdir(parents=True, exist_ok=True)
                report = {'passed': False, 'validation_failures': [str(error)], 'failures': [str(error)]}
            write_json(result, report)
            entry = {'id': fixture['id'], 'size': size, 'passed': report['passed'], 'failures': report['failures'],
                     'performance_failures': report.get('performance_failures', []),
                     'result': result.relative_to(args.output).as_posix(),
                     'cold': report.get('cold_summary'),
                     'regular': report.get('regular', {}).get('summary'), 'burst': report.get('burst', {}).get('summary')}
            if 'comparison' in report:
                entry['comparison'] = report['comparison']
            summary['runs'].append(entry)
            write_json(summary_path, summary)
            status = 'FAIL' if not entry['passed'] else 'MEASURED' if args.measure_only else 'PASS'
            print(f'{fixture["id"]} {size}: {status}', flush=True)
            for failure in dict.fromkeys(entry['failures'] + entry['performance_failures']):
                print(f'  {failure}', flush=True)
    summary.update(complete=True, passed=all(run['passed'] for run in summary['runs']),
                   measured_performance_budgets_met=all(run['passed'] and not run['performance_failures']
                                                        for run in summary['runs']))
    write_json(summary_path, summary)
    print(summary_path, flush=True)
    return 0 if summary['passed'] else 1


if __name__ == '__main__':
    raise SystemExit(main())
