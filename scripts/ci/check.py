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
# Suites that time real frames; they run alone once the parallel lanes finish.
ISOLATED_SUITES = ('test_performance',)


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


def python_tests(timings_path=None):
    names = [name for name in suite_names() if (ROOT / f'tests/{name}.py').exists()]
    names += [p.stem for p in sorted((ROOT / 'tests').glob('test_ci_*.py'))]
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


def python_lane(logs, profile):
    env = isolated_env(profile)
    # Never accept an earlier run's coverage or timings as this run's evidence.
    env['COVERAGE_FILE'] = str(logs / 'coverage-data')
    Path(env['COVERAGE_FILE']).unlink(missing_ok=True)
    timings = logs / 'python-times.json'
    timings.unlink(missing_ok=True)
    # The gate measures CI automation. Keep every asset test, but do not trace
    # their per-pixel/decompression loops into an unmeasured coverage scope.
    results = {'python': run_logged([sys.executable, '-m', 'coverage', 'run', '--branch', '--source=scripts/ci',
                                    str(Path(__file__).resolve()), '--python-tests', '--python-timings', str(timings)],
                                   logs / 'python.log', 900, env=env)}
    print(('OK' if results['python']['ok'] else 'FAIL'), 'python', results['python']['seconds'], 's', flush=True)
    if not results['python']['ok']:
        print((logs / 'python.log').read_text(encoding='utf-8', errors='replace')[-12000:], flush=True)
    elif timings.is_file():
        for row in sorted(json.loads(timings.read_text(encoding='utf-8')), key=lambda row: row['seconds'], reverse=True)[:15]:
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


def godot_lane(godot, logs, profile, suites, parse):
    results = {}
    env = isolated_env(profile)
    if parse:
        for script in sorted(list((ROOT / 'scripts').rglob('*.gd')) + list((ROOT / 'tests').rglob('*.gd'))):
            key = str(script.relative_to(ROOT))
            label = key.replace('/', '-').replace('\\', '-')
            results[key] = run_logged([godot, '--headless', '--log-file', str(logs / f'parse-{label}-engine.log'),
                                       '--path', str(ROOT), '--check-only', '--script', key],
                                      logs / f'parse-{label}.log', 60, env=env)
            if not results[key]['ok']:
                print('FAIL parse', key, flush=True)
    for name in suites:
        results.update(match_or_suite(godot, logs, profile, name))
    return results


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
    parser.add_argument('--python-timings')
    parser.add_argument('--workers', type=int, default=min(4, os.cpu_count() or 1))
    parser.add_argument('--godot', default=os.environ.get('GODOT', '/Applications/Godot.app/Contents/MacOS/Godot'))
    parser.add_argument('--suites', nargs='*')
    args = parser.parse_args(argv)
    if args.workers < 1:
        parser.error('--workers must be positive')
    if args.python_tests:
        raise SystemExit(python_tests(args.python_timings))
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
        results['import'] = import_project(godot, logs, profile('import'))
        suites = args.suites or godot_suites()
        # Only category group 0 runs the parse, suite and Python lanes.
        if identity and identity['group'] != 0:
            suites = list(MATCH_CASES)
        common = [name for name in suites if name not in MATCH_CASES and name not in ISOLATED_SUITES]
        common_profile = profile('godot')
        tasks = {}
        if common:
            tasks['godot'] = lambda: godot_lane(godot, logs, common_profile, common, not args.suites)
        if not args.suites and common:
            python_profile = profile('python')
            tasks['python'] = lambda: python_lane(logs, python_profile)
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
                results.update(match_or_suite(godot, logs, common_profile, name))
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
