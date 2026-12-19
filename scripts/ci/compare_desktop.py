"""Replay measured process durations. Runner minutes are estimates."""
import argparse
import json
from math import ceil
from pathlib import Path
from statistics import median

from match_groups import balanced_plan as plan
from match_groups import cases, samples, timings, unique


def simulate(row, labels, common):
    weights = timings(row)
    lanes = [0.] * row['workers']
    durations = [row['common'], row['python']] if common else []
    for seconds in durations + [weights[key] for key in labels]:
        lanes[lanes.index(min(lanes))] += seconds
    return row['setup'] + row['godot'] + max(lanes) + (row['perf'] if common else 0)


def replay_report(path, platform):
    """Cross-check a full report with its observed duration, excluding hosted job overhead."""
    report = json.loads(path.read_text(encoding='utf-8'), object_pairs_hook=unique)
    results = report['results']
    if report['matches'] != len(cases()) or not all(v['ok'] and v['exit'] == 0 for v in results.values()):
        raise ValueError('Requires a successful full report')
    for label, case in cases().items():
        if results[label]['cases'] != [case] or results[label]['matches'] != 1:
            raise ValueError(f'Wrong inventory for {label}')
    times = {name: row['seconds'] for name, row in results.items()}
    row = dict(workers=report['workers'], setup=0, godot=times.pop('import'),
               perf=times.pop('test_performance'), times={})
    row['python'] = sum(times.pop(key) for key in ('python', 'coverage_xml', 'coverage_html', 'automation_coverage'))
    for label in cases():
        name = label.split('-')[0]
        row['times'].setdefault(name, []).append(times.pop(label))
    row['common'] = sum(times.values())
    groups = plan(platform)
    return dict(observed=report['seconds'], single=round(simulate(row, cases(), True), 3),
                split=round(max(simulate(row, group, i == 0) for i, group in enumerate(groups)), 3))


def compare():
    runs = {}
    for platform in ('macos', 'windows'):
        groups = plan(platform)
        for r in samples(platform):
            # Allow 10s per group for uploading logs, 10s for downloading both
            # reports. Charge full bootstrap even on jobs skipping templates.
            jobs = [simulate(r, group, i == 0) + 10 for i, group in enumerate(groups)]
            package = r['setup'] + r['godot'] + r['post'] + 10
            baseline = simulate(r, cases(), True) + r['post']
            runs.setdefault(r['run'], {})[platform] = dict(
                observed=r['start'] + r['queue'] + r['actual'],
                single=r['start'] + r['queue'] + baseline,
                single_minutes=ceil(baseline / 60),
                groups=r['start'] + r['queue'] + max(jobs),
                package=r['queue'] + package,
                split_minutes=sum(ceil(job / 60) for job in jobs + [package]),
                android=r['android'])
    for by_os in runs.values():
        # needs.match-groups is a barrier across both platforms.
        finish = max(r['groups'] for r in by_os.values())
        for r in by_os.values():
            r['split'] = finish + r['package']
        by_os['last'] = {key: max(max(r[key], r['android']) for r in by_os.values())
                         for key in ('observed', 'single', 'split')}
    return runs


def summary(data):
    lines = ['## CI desktop · projeção histórica da issue 78', '',
             'Medianas em minutos. A tabela usa quatro execuções anteriores por sistema. '
             'O tempo até o último check inclui Android e a espera pelos runners.', '',
             '| Check | Fila única | Dois grupos | Runner na fila única | Runner em grupos |',
             '|---|---:|---:|---:|---:|']
    for platform, title in [('macos', 'macOS'), ('windows', 'Windows'), ('last', 'Último check')]:
        rows = [run[platform] for run in data.values()]
        times = [f'{median(r[k] for r in rows) / 60:.2f}' for k in ('single', 'split')]
        cost = [f'{median(r[k] for r in rows):.1f}' if k in rows[0] else '—'
                for k in ('single_minutes', 'split_minutes')]
        lines.append('| ' + ' | '.join([title, *times, *cost]) + ' |')
    lines.extend(['', 'Após três execuções comparáveis por configuração, desativar '
                  '`DESKTOP_SPLIT_MATCHES` se o ganho mediano ficar abaixo de 20%, '
                  'o custo por sistema subir mais de 15% ou a cobertura mudar. '
                  'Método em `docs/sdd/MEDIA_CI_76_78.md`.'])
    return '\n'.join(lines)


if __name__ == '__main__':
    parser = argparse.ArgumentParser()
    parser.add_argument('--report', nargs=2, metavar=('PLATFORM', 'PATH'), action='append', default=[])
    parser.add_argument('--summary', action='store_true')
    args = parser.parse_args()
    if args.summary:
        print(summary(compare()))
        raise SystemExit(0)
    for platform, path in args.report:
        print(platform, path, 'test command only (seconds)', replay_report(Path(path), platform))
    data = compare()
    for platform in ('macos', 'windows', 'last'):
        rows = [run[platform] for run in data.values()]
        if platform != 'last':
            print(platform, 'cases', list(map(len, plan(platform))))
            print('setup components (seconds)', {k: median(r[k] for r in samples(platform))
                                                for k in ('checkout', 'bootstrap', 'godot', 'queue')})
        for run, row in zip(data, rows):
            print(platform, run, *(round(row[k] / 60, 2) for k in ('observed', 'single', 'split')))
        print('medians', {k: median(r[k] for r in rows) if k.endswith('_minutes')
                          else round(median(r[k] for r in rows) / 60, 2)
                          for k in rows[0] if k not in ('groups', 'package', 'android')})
