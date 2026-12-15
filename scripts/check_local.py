"""Sequential development CLI. The full parallel job lives in ci/check.py."""
import argparse
import os
from pathlib import Path
import re
import sys
import tempfile

from ci import check


def python_suite(name, logs, profile):
    log = logs / f'{name}.log'
    command = [sys.executable, '-m', 'unittest', 'discover', '-s', 'tests', '-p', name + '.py', '-v']
    result = check.run_logged(command, log, int(os.environ.get('SUITE_TIMEOUT', '900')),
                              env=check.isolated_env(profile))
    output = log.read_text(encoding='utf-8', errors='replace')
    summary = re.search(r'^Ran [1-9]\d* tests? in .*', output, re.M)
    result['ok'] = result['ok'] and bool(summary and re.search(r'^OK$', output, re.M))
    print('OK' if result['ok'] else 'FAIL', name, summary[0] if summary else log, flush=True)
    return result


def main():
    parser = argparse.ArgumentParser(prog='scripts/check.sh')
    parser.add_argument('--quick', action='store_true', help='Omit full matches from the default selection')
    parser.add_argument('suites', nargs='*')
    args = parser.parse_args()
    try:
        names = args.suites or [name for name in check.suite_names() if not args.quick or name not in check.MATCH_CASES]
        godot_names = check.godot_suites(names)
    except ValueError as error:
        parser.error(str(error))
    godot = str(Path(os.environ.get('GODOT', '/Applications/Godot.app/Contents/MacOS/Godot')).resolve())
    if not os.access(godot, os.X_OK):
        parser.error(f'Godot nao encontrado em {godot} (defina GODOT=...)')
    logs = check.ROOT / '.tools/check-logs'
    check.prepare_test_dirs(check.ROOT)
    with tempfile.TemporaryDirectory(prefix='gunbound-local-') as temp:
        profile = Path(temp)
        results = check.godot_lane(godot, logs, profile, [], parse=not args.suites)
        for name in names:
            if name in godot_names:
                results.update(check.match_or_suite(godot, logs, profile, name))
            else:
                results[name] = python_suite(name, logs, profile)
    failures = [name for name, result in results.items() if not result['ok']]
    if failures:
        print('CHECK HARNESS: falhas em', ', '.join(failures), '— logs em .tools/check-logs/')
        return 1
    total = sum(result['checks'] for result in results.values())
    print(f'CHECK HARNESS: todas as suites passaram ({total} checks)')
    return 0


if __name__ == '__main__':
    raise SystemExit(main())
