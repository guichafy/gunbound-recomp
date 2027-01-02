#!/usr/bin/env python3
"""Shared test runner for local development and CI, with durable logs and explicit coverage scope."""
import argparse
from concurrent.futures import ThreadPoolExecutor, as_completed
import json
import os
from pathlib import Path
import re
import subprocess
import sys
import tempfile
import time
import unittest

ROOT = Path(__file__).resolve().parents[2]
ERRORS = re.compile(r'SCRIPT ERROR|Parse Error|Failed to load script|^ERROR:|^FAIL:|FAILURES: [1-9]', re.M)
# Submit expensive families first so short matches can fill idle workers near
# the end. Within each family the shard index and denominator stay unchanged.
# Run 44870640904, Windows and macOS. See docs/sdd/PRE_ONLINE.md.
MATCH_CASES = {
    'test_jewel_matches': list(range(1, 31)),
    'test_matches': list(range(81, 94)),
    'test_map_matches': list(range(44)),
    'test_classic_matches': list(range(1, 17)),
}
# Suites that time real frames or real-time localhost ENet sync; they run alone
# once the parallel lanes finish so competing Godot scenes never starve them.
ISOLATED_SUITES = ('test_lan_scene', 'test_performance')
# Long non-match suites submitted first in group 0 to avoid straggler tails.
HEAVY_COMMON_SUITES = ('test_cpu_tactics',)
# Suites that share a fixed workspace fixture directory; each group runs
# sequentially in its own lane while other suites run in parallel across workers.
SERIALIZED_SUITE_GROUPS = (
    ('test_i18n', 'test_lobby_settings', 'test_settings_i18n'),
    ('test_android_layout', 'test_android_lifecycle', 'test_android_resources', 'test_android_touch'),
    ('test_avatar_profile', 'test_avatar_continuity'),
)
# Platform-sensitive suites kept on native macOS/Windows PR runners alongside
# native packaging, architecture/signing checks and full extracted smoke.gd.
PLATFORM_SUITES = (
    'test_scene',
    'test_local_login',
    'test_comfort',
    'test_client_audio',
    'test_music_screens',
    'test_lan_room',
    'test_lan_match',
    'test_lan_scene',
    'test_shop_audit',
    'test_ci_smoke',
    'test_performance',
)


class TimedResult(unittest.TextTestResult):
    def __init__(self, *args, **kwargs):
        super().__init__(*args, **kwargs)
        self.timings = []

    def startTest(self, test):
        self.started = time.perf_counter()
        super().startTest(test)

    def stopTest(self, test):
        self.timings.append({'test': test.id(), 'seconds': round(time.perf_counter() - self.started, 6)})
        super().stopTest(test)


def suite_names():
    names = (ROOT / 'tests/suites.txt').read_text(encoding='utf-8').split()
    if not names or len(set(names)) != len(names) or any(not re.fullmatch(r'test_\w+', name) for name in names):
        raise ValueError('Expected a non-empty list of unique test names in tests/suites.txt')
    return names


def godot_suites(names=None):
    suites = []
    if names is None:
        names = suite_names()
    for name in names:
        if not re.fullmatch(r'\w+', name):
            raise ValueError(f'Invalid suite name: {name}')
        godot = (ROOT / f'tests/{name}.gd').is_file()
        python = (ROOT / f'tests/{name}.py').is_file()
        if godot == python:
            raise ValueError(f'Expected exactly one .gd or .py suite for {name}')
        if godot:
            suites.append(name)
    return suites


def run_logged(command, log, timeout, summary=False, cwd=None, env=None):
    started = time.perf_counter()
    log.parent.mkdir(parents=True, exist_ok=True)
    with log.open('w', encoding='utf-8') as output:
        try:
            result = subprocess.run(command, cwd=ROOT if cwd is None else cwd, env=env, stdout=output, stderr=subprocess.STDOUT, timeout=timeout, check=False)
            status = result.returncode
        except subprocess.TimeoutExpired:
            output.write('\nTIMEOUT\n')
            status = 124
    text = log.read_text(encoding='utf-8', errors='replace')
    has_summary = bool(re.search(r'(?:CHECKS|MATCHES):[ \t]*[1-9]\d*\b', text))
    ok = status == 0 and not ERRORS.search(text) and (not summary or has_summary)
    return {'ok': ok, 'exit': status, 'seconds': round(time.perf_counter() - started, 3),
            'matches': sum(map(int, re.findall(r'^(?:COMPLETE|CLASSIC|MAP|JEWEL) MATCHES:\s*(\d+)', text, re.M))),
            'log': str(log.relative_to(ROOT)) if log.is_relative_to(ROOT) else str(log),
            'checks': sum(map(int, re.findall(r'CHECKS:\s*(\d+)', text)))}


def run_parallel(tasks, workers):
    """Collect every result, even if one worker raises; never hide a failed lane."""
    results = {}
    with ThreadPoolExecutor(max_workers=workers) as pool:
        pending = {pool.submit(task): name for name, task in tasks.items()}
        for future in as_completed(pending):
            name = pending[future]
            try:
                results.update(future.result())
            except Exception as error:
                results[name] = {'ok': False, 'error': repr(error)}
                print('FAIL', name, error, flush=True)
    return results


def validate_matches(result, log, suite, expected):
    text = log.read_text(encoding='utf-8', errors='replace')
    pattern = {'test_matches': r'^MATCH seed=(\d+)\b', 'test_classic_matches': r'^CLASSIC MATCH id=(\d+)\b',
               'test_map_matches': r'^MAP MATCH id=(\d+)\b', 'test_jewel_matches': r'^JEWEL MATCH id=(\d+)\b'}[suite]
    cases = list(map(int, re.findall(pattern, text, re.M)))
    result['cases'] = cases
    result['ok'] = result['ok'] and cases == expected and result['matches'] == len(expected)


def isolated_env(profile):
    # Keep each Godot process's user data separate, as in the original runner.
    return dict(os.environ, HOME=str(profile), APPDATA=str(profile),
                XDG_DATA_HOME=str(profile), XDG_CONFIG_HOME=str(profile))


def prepare_test_dirs(root):
    # Existing scene fixtures write directly to these paths. Never create the
    # deliberately missing directories used by rollback/failure-path tests.
    for name in ('lobby-rank', 'room-ui', 'room-contact', 'room-polish', 'room-reference',
                 'classic-buttons-hd', 'hud-layout', 'battle-menu', 'match-loading',
                 'result-port', 'turtle-fix', 'turtle-t2', 'android-v1'):
        (root / '.tools' / name).mkdir(parents=True, exist_ok=True)


def asset_python_suites():
    if not (ROOT / 'tests/suites.txt').is_file():
        return []
    return [name for name in suite_names() if (ROOT / f'tests/{name}.py').exists()]


def python_tests(timings_path=None, scope='all', suites=None):
    if suites:
        names = list(suites)
    elif scope == 'ci':
        names = [p.stem for p in sorted((ROOT / 'tests').glob('test_ci_*.py'))]
    elif scope == 'assets':
        names = asset_python_suites()
    else:
        names = asset_python_suites() + [p.stem for p in sorted((ROOT / 'tests').glob('test_ci_*.py'))]
    loader = unittest.TestLoader()
    suite = unittest.TestSuite(loader.discover(str(ROOT / 'tests'), pattern=f'{name}.py') for name in names)
    result = unittest.TextTestRunner(verbosity=2, resultclass=TimedResult).run(suite)
    if timings_path:
        Path(timings_path).write_text(json.dumps(result.timings, indent=2) + '\n', encoding='utf-8')
    for row in sorted(result.timings, key=lambda row: row['seconds'], reverse=True)[:15]:
        print(f"PYTHON TIME {row['seconds']:.3f}s {row['test']}", flush=True)
    if result.skipped:
        print('SKIPPED:', [(str(test), reason) for test, reason in result.skipped])
    return 0 if result.wasSuccessful() and not result.skipped else 1


def python_lane(logs, profile, workers=1):
    started = time.perf_counter()
    env = isolated_env(profile)
    # Never accept an earlier run's coverage or timings as this run's evidence.
    env['COVERAGE_FILE'] = str(logs / 'coverage-data')
    Path(env['COVERAGE_FILE']).unlink(missing_ok=True)
    timings = logs / 'python-times.json'
    ci_timings = logs / 'python-ci-times.json'
    timings.unlink(missing_ok=True)
    ci_timings.unlink(missing_ok=True)
    # The gate measures CI automation. Keep every asset test, running them in
    # parallel outside coverage so per-pixel/XFS loops pay neither tracing nor
    # single-thread overhead.
    ci_result = run_logged([sys.executable, '-m', 'coverage', 'run', '--branch', '--source=scripts/ci',
                            str(Path(__file__).resolve()), '--python-tests', '--python-scope', 'ci',
                            '--python-timings', str(ci_timings)],
                           logs / 'python.log', 900, env=env)
    all_timings = json.loads(ci_timings.read_text(encoding='utf-8')) if ci_timings.is_file() else []
    assets = asset_python_suites()
    asset_results = {}
    if assets:
        def run_asset(name):
            part_timings = logs / f'python-{name}-times.json'
            part_timings.unlink(missing_ok=True)
            res = run_logged([sys.executable, str(Path(__file__).resolve()), '--python-tests',
                              '--python-suite', name, '--python-timings', str(part_timings)],
                             logs / f'python-{name}.log', 900, env=env)
            rows = json.loads(part_timings.read_text(encoding='utf-8')) if part_timings.is_file() else []
            return name, res, rows
        with ThreadPoolExecutor(max_workers=max(1, workers)) as pool:
            for name, res, rows in pool.map(run_asset, assets):
                asset_results[name] = res
                all_timings.extend(rows)
                if not res['ok']:
                    print('FAIL', f'python:{name}', res['seconds'], 's', flush=True)
                    print((logs / f'python-{name}.log').read_text(encoding='utf-8', errors='replace')[-6000:], flush=True)
    timings.write_text(json.dumps(all_timings, indent=2) + '\n', encoding='utf-8')
    failed_assets = [res for res in asset_results.values() if not res['ok']]
    ok = ci_result['ok'] and not failed_assets
    exit_code = ci_result['exit'] if not ci_result['ok'] else (failed_assets[0]['exit'] if failed_assets else 0)
    results = {'python': {**ci_result, 'ok': ok, 'exit': exit_code,
                          'seconds': round(time.perf_counter() - started, 3)}}
    print(('OK' if results['python']['ok'] else 'FAIL'), 'python', results['python']['seconds'], 's', flush=True)
    if not ci_result['ok']:
        print((logs / 'python.log').read_text(encoding='utf-8', errors='replace')[-12000:], flush=True)
    elif results['python']['ok']:
        for row in sorted(all_timings, key=lambda row: row['seconds'], reverse=True)[:15]:
            print(f"PYTHON TIME {row['seconds']:.3f}s {row['test']}", flush=True)
    for mode, path in [('xml', '.tools/coverage.xml'), ('html', '.tools/coverage-html')]:
        results['coverage_' + mode] = run_logged([sys.executable, '-m', 'coverage', mode,
                                                 '-o' if mode == 'xml' else '-d', path],
                                                logs / f'coverage-{mode}.log', 120, env=env)
    results['automation_coverage'] = run_logged([sys.executable, '-m', 'coverage', 'report',
                                                '--include=scripts/ci/*', '--fail-under=40'],
                                               logs / 'coverage-report.log', 120, env=env)
    print((logs / 'coverage-report.log').read_text(encoding='utf-8'), flush=True)
    return results


def all_gd_scripts():
    return sorted(list((ROOT / 'scripts').rglob('*.gd')) + list((ROOT / 'tests').rglob('*.gd')))


def parse_scripts_individual(godot, logs, profile, keys):
    results = {}
    env = isolated_env(profile)
    for key in keys:
        label = key.replace('/', '-').replace('\\', '-')
        results[key] = run_logged([godot, '--headless', '--log-file', str(logs / f'parse-{label}-engine.log'),
                                   '--path', str(ROOT), '--check-only', '--script', key],
                                  logs / f'parse-{label}.log', 60, env=env)
        if not results[key]['ok']:
            print('FAIL parse', key, flush=True)
    return results


def parse_scripts(godot, logs, profile, scripts=None, batch_id='all'):
    items = all_gd_scripts() if scripts is None else list(scripts)
    keys = [s.relative_to(ROOT).as_posix() if isinstance(s, Path) else str(s).replace('\\', '/') for s in items]
    if not keys:
        return {}
    if not (ROOT / 'tests/support/parse_check.gd').is_file():
        return parse_scripts_individual(godot, logs, profile, keys)
    logs.mkdir(parents=True, exist_ok=True)
    list_file = logs / f'parse-batch-{batch_id}.list'
    list_file.write_text('\n'.join(keys) + '\n', encoding='utf-8')
    log = logs / f'parse-batch-{batch_id}.log'
    batch = run_logged([godot, '--headless', '--log-file', str(logs / f'parse-batch-{batch_id}-engine.log'),
                        '--path', str(ROOT), '--script', 'tests/support/parse_check.gd',
                        '--', f'--list={list_file}'],
                       log, max(120, len(keys) * 2), summary=True, env=isolated_env(profile))
    text = log.read_text(encoding='utf-8', errors='replace')
    ok_keys = {line.rstrip('\r') for line in re.findall(r'^PARSE OK (.+)$', text, re.M)}
    if batch['ok'] and ok_keys == set(keys):
        per = round(batch['seconds'] / len(keys), 3)
        print('OK', f'parse-batch-{batch_id}', len(keys), 'scripts', batch['seconds'], 's', flush=True)
        return {key: {'ok': True, 'exit': 0, 'seconds': per, 'matches': 0,
                      'log': batch['log'], 'checks': 1} for key in keys}
    print('FALLBACK', f'parse-batch-{batch_id}', 're-checking individually', flush=True)
    return parse_scripts_individual(godot, logs, profile, keys)


def godot_lane(godot, logs, profile, suites, parse):
    results = {}
    if parse:
        results.update(parse_scripts(godot, logs, profile))
    for name in suites:
        results.update(match_or_suite(godot, logs, profile, name))
    return results


def schedule_common(godot, logs, profile, common, parse, workers):
    tasks = {}
    if parse:
        scripts = all_gd_scripts()
        chunks = min(max(1, workers), max(1, len(scripts)))
        for index in range(chunks):
            chunk = scripts[index::chunks]
            if chunk:
                parse_profile = profile(f'parse-{index}')
                tasks[f'parse-{index}'] = (
                    lambda c=chunk, p=parse_profile, idx=str(index): parse_scripts(godot, logs, p, c, batch_id=idx)
                )
    grouped = set()
    group_tasks = {}
    for index, group in enumerate(SERIALIZED_SUITE_GROUPS):
        present = [name for name in group if name in common]
        if len(present) > 1:
            grouped.update(present)
            group_profile = profile(f'group-{index}')
            group_tasks[f'group-{index}'] = lambda s=present, p=group_profile: godot_lane(godot, logs, p, s, False)
    for name in HEAVY_COMMON_SUITES:
        if name in common and name not in grouped:
            suite_profile = profile(name)
            tasks[name] = lambda n=name, p=suite_profile: match_or_suite(godot, logs, p, n)
    tasks.update(group_tasks)
    for name in common:
        if name not in grouped and name not in tasks:
            suite_profile = profile(name)
            tasks[name] = lambda n=name, p=suite_profile: match_or_suite(godot, logs, p, n)
    return tasks


def match_label(name, shard, shards):
    return name if shards == 1 else f'{name}-{shard + 1}-of-{shards}'


def match_jobs():
    return {match_label(name, shard, len(ids)): (name, shard, len(ids))
            for name, ids in MATCH_CASES.items() for shard in range(len(ids))}


def match_or_suite(godot, logs, profile, name, shard=0, shards=1):
    label = match_label(name, shard, shards)
    command = [godot, '--headless', '--log-file', str(logs / f'{label}-engine.log'),
               '--path', str(ROOT), '--script', f'tests/{name}.gd']
    if name in MATCH_CASES:
        command += ['--', f'--match-shard={shard}/{shards}']
    log = logs / f'{label}.log'
    result = run_logged(command, log, int(os.environ.get('SUITE_TIMEOUT', '900')), True, env=isolated_env(profile))
    if name in MATCH_CASES:
        validate_matches(result, log, name, MATCH_CASES[name][shard::shards])
    print(('OK' if result['ok'] else 'FAIL'), label, result['checks'], 'checks', result['matches'], 'matches', result['seconds'], 's', flush=True)
    if not result['ok']:
        # The artifact may be out of reach: name the cause in the job log too.
        lines = log.read_text(encoding='utf-8', errors='replace').splitlines()
        print(*[line for line in lines if ERRORS.search(line)][:20], f"exit {result['exit']}", sep='\n', flush=True)
    return {label: result}


def import_project(godot, logs, profile):
    result = run_logged([godot, '--headless', '--log-file', str(logs / 'import-engine.log'),
                         '--editor', '--path', str(ROOT), '--import'],
                        logs / 'import.log', 900, env=isolated_env(profile))
    if not result['ok']:
        print((logs / 'import.log').read_text(errors='replace')[-6000:])
        raise SystemExit(1)
    return result


def main(argv=None, *, selection=None, identity=None):
    parser = argparse.ArgumentParser()
    parser.add_argument('--python-tests', action='store_true')
    parser.add_argument('--python-scope', choices=['all', 'ci', 'assets'], default='all')
    parser.add_argument('--python-suite', nargs='*')
    parser.add_argument('--python-timings')
    parser.add_argument('--workers', type=int, default=min(4, os.cpu_count() or 1))
    parser.add_argument('--godot', default=os.environ.get('GODOT', '/Applications/Godot.app/Contents/MacOS/Godot'))
    parser.add_argument('--suites', nargs='*')
    parser.add_argument('--platform-suites', action='store_true')
    parser.add_argument('--no-parse', action='store_true')
    parser.add_argument('--no-python', action='store_true')
    parser.add_argument('--no-import', action='store_true')
    args = parser.parse_args(argv)
    if args.workers < 1:
        parser.error('--workers must be positive')
    if args.suites and args.platform_suites:
        parser.error('--suites and --platform-suites are mutually exclusive')
    if args.python_tests:
        raise SystemExit(python_tests(args.python_timings, scope=args.python_scope, suites=args.python_suite))
    godot = str(Path(args.godot).resolve())
    prepare_test_dirs(ROOT)
    logs = ROOT / '.tools/check-logs'
    logs.mkdir(parents=True, exist_ok=True)
    (logs / 'report.json').unlink(missing_ok=True)
    results = {}
    started = time.perf_counter()
    with tempfile.TemporaryDirectory(prefix='gunbound-ci-profile-') as temporary:
        profiles = Path(temporary)
        def profile(name):
            path = profiles / name
            path.mkdir()
            return path
        if not args.no_import:
            results['import'] = import_project(godot, logs, profile('import'))
        if args.platform_suites:
            suites = list(PLATFORM_SUITES)
        else:
            suites = args.suites or godot_suites()
        # Only category group 0 runs the parse, suite and Python lanes.
        if identity and identity['group'] != 0:
            suites = list(MATCH_CASES)
        common = [name for name in suites if name not in MATCH_CASES and name not in ISOLATED_SUITES]
        custom_selection = bool(args.suites or args.platform_suites)
        run_parse = not args.no_parse and not custom_selection and bool(common)
        run_python = not args.no_python and not custom_selection and bool(common)
        tasks = {}
        if run_python:
            python_profile = profile('python')
            py_workers = max(1, args.workers // 2)
            tasks['python'] = lambda p=python_profile, w=py_workers: python_lane(logs, p, w)
        if common or run_parse:
            tasks.update(schedule_common(godot, logs, profile, common, run_parse, args.workers))
        # Preserve each case's original shard identity even when scheduling
        # only a subset on this runner. Dictionary order drives the queue.
        jobs = match_jobs()
        for label in jobs if selection is None else selection:
            name, shard, count = jobs[label]
            if name in suites:
                shard_profile = profile(label)
                tasks[label] = lambda n=name, s=shard, p=shard_profile, c=count: match_or_suite(godot, logs, p, n, s, c)
        print(f'CI workers: {args.workers}; one complete match per process', flush=True)
        results.update(run_parallel(tasks, args.workers))
        for name in suites:
            if name in ISOLATED_SUITES:
                results.update(match_or_suite(godot, logs, profile(name), name))
    report = {'scope': 'GDScript suite results; line coverage is Python only', 'workers': args.workers,
              'seconds': round(time.perf_counter() - started, 3),
              'matches': sum(value.get('matches', 0) for value in results.values()), 'results': results}
    if identity:
        report['identity'] = identity
    (logs / 'report.json').write_text(json.dumps(report, indent=2) + '\n', encoding='utf-8')
    failed = [name for name, value in results.items() if not value['ok']]
    print('FAILED:', failed)
    raise SystemExit(bool(failed))


if __name__ == '__main__':
    main()
