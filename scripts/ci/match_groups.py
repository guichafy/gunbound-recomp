"""Opt-in desktop experiment. Plan the same case identities on both hosts."""
import argparse
import json
import os
from pathlib import Path
from statistics import median
import subprocess
import tempfile

import check


def cases():
    return {label: check.MATCH_CASES[name][shard]
            for label, (name, shard, _) in check.match_jobs().items()}


def samples(platform):
    data = Path(__file__).with_name('desktop_timings.json')
    return [row for row in json.loads(data.read_text()) if row['platform'] == platform]


def timings(row):
    times = {check.match_label(name, i, len(values)): seconds
             for name, values in row['times'].items() for i, seconds in enumerate(values)}
    if times.keys() != cases().keys() or min(times.values()) <= 0:
        raise ValueError('Incomplete match measurements')
    return times


def plan(platform):
    rows = samples(platform)
    costs = [timings(row) for row in rows]
    weights = {label: median(cost[label] for cost in costs) for label in cases()}
    # Reserve the cost of the two concurrent lanes and the isolated frame test.
    loads = [median(r['common'] + r['python'] + r['workers'] * r['perf'] for r in rows), 0]
    groups = [[], []]
    for label in sorted(weights, key=weights.get, reverse=True):
        index = int(loads[1] < loads[0])
        groups[index].append(label)
        loads[index] += weights[label]
    return groups


def unique(pairs):
    result = {}
    for key, value in pairs:
        if key in result:
            raise ValueError(f'Duplicate report field: {key}')
        result[key] = value
    return result


def common_keys():
    scripts = {p.relative_to(check.ROOT).as_posix() for folder in ('scripts', 'tests')
               for p in (check.ROOT / folder).rglob('*.gd')}
    return (scripts | (set(check.godot_suites()) - set(check.MATCH_CASES)) |
            {'python', 'coverage_xml', 'coverage_html', 'automation_coverage'})


def verify(paths, identity):
    if len(paths) != 2:
        raise ValueError('Expected two reports')
    expected = cases()
    seen = set()
    groups = plan(identity['platform'])
    for index, path in enumerate(paths):
        report = json.loads(path.read_text(encoding='utf-8'), object_pairs_hook=unique)
        if report.get('identity') != dict(identity, group=index):
            raise ValueError('Wrong SHA, run, attempt, platform or group')
        results = unique((k.replace('\\', '/'), v) for k, v in report['results'].items())
        keys = set(groups[index]) | {'import'}
        if index == 0:
            keys.update(common_keys())
        if results.keys() != keys or report['matches'] != len(groups[index]):
            raise ValueError('Unexpected or missing results')
        for key, result in results.items():
            if result.get('ok') is not True or result.get('exit') != 0:
                raise ValueError(f'Failed or cancelled: {key}')
            if key in expected:
                if key in seen or result['matches'] != 1 or result['cases'] != [expected[key]]:
                    raise ValueError(f'Invalid case: {key}')
                seen.add(key)
            elif result['matches'] or result.get('cases'):
                raise ValueError(f'Unexpected match: {key}')
    if seen != expected.keys():
        raise ValueError('Incomplete match inventory')
    print(f'Validated {len(seen)} matches for {identity}')


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('platform', choices=['macos', 'windows'])
    mode = parser.add_mutually_exclusive_group(required=True)
    mode.add_argument('--group', type=int, choices=[0, 1])
    mode.add_argument('--verify', type=Path)
    args = parser.parse_args()
    sha = subprocess.check_output(['git', 'rev-parse', 'HEAD'], text=True).strip()
    if sha != os.environ['RELEASE_SHA'] or sha != os.environ['GITHUB_SHA']:
        raise ValueError('Checkout does not match release SHA')
    identity = dict(platform=args.platform, sha=sha, run=os.environ['GITHUB_RUN_ID'],
                    attempt=os.environ['GITHUB_RUN_ATTEMPT'])
    if args.verify:
        paths = sorted(args.verify.glob(f'group-{args.platform}-*/report.json'))
        verify(paths, identity)
        with tempfile.TemporaryDirectory(prefix='gunbound-ci-export-') as profile:
            check.import_project(os.environ['GODOT'], check.ROOT / '.tools/check-logs', Path(profile))
    else:
        check.main([], selection=plan(args.platform)[args.group], identity=dict(identity, group=args.group))


if __name__ == '__main__':
    main()
