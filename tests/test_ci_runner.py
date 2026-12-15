import importlib.util
import io
import json
import os
import shutil
from pathlib import Path
import subprocess
import sys
import tempfile
import threading
import unittest
from contextlib import redirect_stdout
from unittest.mock import patch

PATH = Path(__file__).resolve().parents[1] / 'scripts/ci/check.py'


class RunnerTests(unittest.TestCase):
    def setUp(self):
        self.assertTrue(PATH.exists(), 'portable runner missing')
        spec = importlib.util.spec_from_file_location('ci_check', PATH)
        self.module = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(self.module)

    def test_success_requires_summary(self):
        for code, expected in [("print('CHECKS: 5 | FAILURES: 0')", True), ("print('nothing')", False),
                               ("print('CHECKS:')", False), ("print('CHECKS: 0')", False),
                               ("print('CHECKS: 5'); print('SCRIPT ERROR: failed')", False),
                               ("print('CHECKS: 5'); raise SystemExit(2)", False)]:
            with tempfile.TemporaryDirectory() as temp:
                result = self.module.run_logged([sys.executable, '-c', code], Path(temp)/'log', 5, True)
                self.assertEqual(result['ok'], expected, code)

    def test_prepares_fixture_directories_without_creating_failure_targets(self):
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            self.module.prepare_test_dirs(root)
            self.assertTrue((root / '.tools/lobby-rank').is_dir())
            self.assertTrue((root / '.tools/room-ui').is_dir())
            self.assertTrue((root / '.tools/android-v1').is_dir())
            self.assertFalse((root / '.tools/missing-shop-directory').exists())

    def test_timeout_fails(self):
        with tempfile.TemporaryDirectory() as temp:
            result = self.module.run_logged([sys.executable, '-c', 'import time; time.sleep(10)'], Path(temp)/'log', 0.05, False)
            self.assertFalse(result['ok'])
            self.assertIn('TIMEOUT', (Path(temp)/'log').read_text())

    def test_all_match_suites_preserved(self):
        suites = self.module.godot_suites()
        self.assertIn('test_matches', suites)
        self.assertIn('test_classic_matches', suites)
        self.assertIn('test_scene', suites)
        self.assertEqual(len(suites), len(set(suites)))
        all_godot = {p.stem for p in (self.module.ROOT / 'tests').glob('test_*.gd')}
        self.assertEqual(set(suites), all_godot)

    def test_local_quick_uses_shared_inventory_and_rejects_skips(self):
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            (root / 'scripts/ci').mkdir(parents=True)
            (root / 'tests').mkdir()
            launcher = root / 'scripts/check_local.py'
            shutil.copy(PATH, root / 'scripts/ci/check.py')
            shutil.copy(PATH.parents[1] / 'check_local.py', launcher)
            (root / 'tests/suites.txt').write_text('test_sample test_matches')
            env = dict(os.environ, GODOT=sys.executable)
            command = [sys.executable, str(launcher), '--quick']
            for statement, expected in [('pass', 0), ('self.skipTest("missing")', 1), ('self.fail()', 1)]:
                (root / 'tests/test_sample.py').write_text(
                    f'import unittest\nclass Simple(unittest.TestCase):\n    def test_one(self): {statement}\n')
                run = subprocess.run(command, cwd=root, env=env, capture_output=True, text=True)
                self.assertEqual(run.returncode, expected, run.stdout + run.stderr)
                self.assertIn('test_sample', run.stdout)
            missing = subprocess.run(command + ['test_matches'], cwd=root, env=env, capture_output=True, text=True)
            self.assertEqual(missing.returncode, 2)
            self.assertIn('test_matches', missing.stderr)

    def test_inventory_rejects_invalid_names_and_duplicates(self):
        with tempfile.TemporaryDirectory() as temp, patch.object(self.module, 'ROOT', Path(temp)):
            inventory = Path(temp) / 'tests/suites.txt'
            inventory.parent.mkdir()
            for content in ['', 'test_a test_a', '../test_other']:
                inventory.write_text(content)
                with self.assertRaises(ValueError):
                    self.module.suite_names()

    def test_inventory_rejects_missing_and_ambiguous_suites(self):
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            (root / 'tests').mkdir()
            with patch.object(self.module, 'ROOT', root), patch.object(self.module, 'suite_names', return_value=['test_a']):
                with self.assertRaisesRegex(ValueError, 'test_a'):
                    self.module.godot_suites()
                (root / 'tests/test_a.py').touch()
                self.assertEqual(self.module.godot_suites(), [])
                (root / 'tests/test_a.gd').touch()
                with self.assertRaisesRegex(ValueError, 'test_a'):
                    self.module.godot_suites()

    def test_match_queue_is_complete_and_starts_with_long_families(self):
        families = list(self.module.MATCH_CASES)
        self.assertEqual(families[:2], ['test_jewel_matches', 'test_matches'])
        self.assertEqual(sum(map(len, self.module.MATCH_CASES.values())), 103)
        self.assertTrue(set(families).issubset(self.module.godot_suites()))

    def test_commands_report_time_and_match_count(self):
        with tempfile.TemporaryDirectory() as temp:
            result = self.module.run_logged([sys.executable, '-c', 'print("COMPLETE MATCHES: 4 | FAILURES: 0")'], Path(temp)/'log', 5, True)
            self.assertGreater(result.get('seconds', 0), 0)
            self.assertEqual(result.get('matches'), 4)

    def test_parallel_tasks_overlap_and_keep_every_failure(self):
        # A serial runner cannot cross this barrier. No timing threshold or sleep.
        barrier = threading.Barrier(2, timeout=5)
        def task(name, ok):
            def execute():
                barrier.wait()
                return {name: {'ok': ok}}
            return execute
        self.assertTrue(hasattr(self.module, 'run_parallel'), 'bounded parallel runner missing')
        results = self.module.run_parallel({'a': task('first', True), 'b': task('second', False)}, 2)
        self.assertEqual(results, {'first': {'ok': True}, 'second': {'ok': False}})

    def test_worker_exception_does_not_drop_other_results(self):
        self.assertTrue(hasattr(self.module, 'run_parallel'), 'bounded parallel runner missing')
        def broken():
            raise RuntimeError('broken worker')
        results = self.module.run_parallel({'broken': broken, 'other': lambda: {'other': {'ok': True}}}, 1)
        self.assertFalse(results['broken']['ok'])
        self.assertIn('broken worker', results['broken']['error'])
        self.assertTrue(results['other']['ok'])

    def test_match_inventory_rejects_missing_duplicate_or_wrong_cases(self):
        self.assertTrue(hasattr(self.module, 'validate_matches'), 'match inventory gate missing')
        with tempfile.TemporaryDirectory() as temp:
            log = Path(temp)/'log'
            for output, ok in [('MATCH seed=81\nMATCH seed=83\nCOMPLETE MATCHES: 2 | FAILURES: 0', True),
                               ('MATCH seed=81\nCOMPLETE MATCHES: 2 | FAILURES: 0', False),
                               ('MATCH seed=81\nMATCH seed=81\nCOMPLETE MATCHES: 2 | FAILURES: 0', False),
                               ('MATCH seed=81\nMATCH seed=82\nCOMPLETE MATCHES: 2 | FAILURES: 0', False)]:
                log.write_text(output)
                result = {'ok': True, 'matches': 2}
                self.module.validate_matches(result, log, 'test_matches', [81, 83])
                self.assertEqual(result['ok'], ok, output)

    def test_map_match_inventory_rejects_missing_duplicate_or_wrong_cases(self):
        with tempfile.TemporaryDirectory() as temp:
            log = Path(temp) / 'log'
            for cases, expected in [([0, 43], True), ([0], False), ([0, 0], False), ([0, 42], False)]:
                log.write_text(''.join(f'MAP MATCH id={case} map=cave_a\n' for case in cases))
                result = {'ok': True, 'matches': 2}
                self.module.validate_matches(result, log, 'test_map_matches', [0, 43])
                self.assertEqual(result['ok'], expected)

    def test_python_timing_records_success_failure_and_skip(self):
        self.assertTrue(hasattr(self.module, 'TimedResult'), 'per-test timings missing')
        class Cases(unittest.TestCase):
            def test_success(self):
                pass
            def test_failure(self):
                self.fail('deliberate')
            @unittest.skip('deliberate')
            def test_skip(self):
                pass
        result = unittest.TextTestRunner(stream=io.StringIO(), resultclass=self.module.TimedResult).run(unittest.defaultTestLoader.loadTestsFromTestCase(Cases))
        self.assertEqual(len(result.timings), 3)
        self.assertTrue(all(row['seconds'] >= 0 for row in result.timings))
        self.assertEqual(len(result.failures), 1)
        self.assertEqual(len(result.skipped), 1)

    def test_full_runner_keeps_29_matches_coverage_and_failing_scene(self):
        self.verify_full_runner('test_scene test_matches test_classic_matches')

    def test_full_runner_preserves_matches_with_reversed_families(self):
        self.verify_full_runner('test_scene test_classic_matches test_matches')

    def verify_full_runner(self, inventory):
        # Only replace the external engine: execute real processes and coverage.
        # A missing lane, wrong shard argument, swallowed failure or stale
        # coverage must change the final status/report observed by a caller.
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            (root/'scripts/ci').mkdir(parents=True)
            (root/'tests').mkdir()
            (root/'scripts/pixel.py').write_text('def value():\n    return 42\n')
            (root/'tests/suites.txt').write_text(inventory)
            for name in ['test_scene', 'test_matches', 'test_classic_matches']:
                (root/f'tests/{name}.gd').touch()
            fixture = root/'engine.py'
            fixture.write_text('''import sys
from pathlib import Path
args = sys.argv[1:]
if '--script' in args and '--check-only' not in args:
    name = Path(args[args.index('--script') + 1]).stem
    if name == 'test_scene':
        print('CHECKS: 7 | FAILURES: 0')
        raise SystemExit(3)
    index, count = map(int, args[-1].split('=')[1].split('/'))
    cases = list(range(81, 94)) if name == 'test_matches' else list(range(1, 17))
    if count != len(cases) or index >= count:
        print('FAIL: wrong family denominator')
        raise SystemExit(1)
    for case in cases[index::count]:
        print(('MATCH seed=' if name == 'test_matches' else 'CLASSIC MATCH id=') + str(case))
    print(('COMPLETE' if name == 'test_matches' else 'CLASSIC') + ' MATCHES: ' + str(len(cases[index::count])) + ' | FAILURES: 0')
''')
            python = root/'scripts/ci/check.py'
            python.write_text('''import sys
from pathlib import Path
sys.path.insert(0, str(Path(__file__).resolve().parents[2]))
from scripts import pixel
assert pixel.value() == 42
Path(sys.argv[-1]).write_text('[]')
print('Ran 1 test')
print('OK')
''')
            real_run = subprocess.run
            def engine_command(command, **kwargs):
                if '--headless' in command:
                    command = [sys.executable, str(fixture), *command[1:]]
                return real_run(command, **kwargs)
            with patch.object(self.module, 'ROOT', root), patch.object(self.module, '__file__', str(python)), \
                 patch.object(sys, 'argv', ['check.py', '--godot', sys.executable, '--workers', '2']), \
                 patch.object(self.module.subprocess, 'run', engine_command), redirect_stdout(io.StringIO()), \
                 self.assertRaises(SystemExit) as exit_status:
                self.module.main()
            self.assertEqual(exit_status.exception.code, 1)
            report = json.loads((root/'.tools/check-logs/report.json').read_text())
            self.assertEqual(report['matches'], 29)
            match_results = [value for name, value in report['results'].items()
                             if name.startswith(('test_matches', 'test_classic_matches'))]
            self.assertEqual(len(match_results), 29, 'each match needs its own timeout budget')
            self.assertTrue(all(len(value['cases']) == 1 for value in match_results))
            self.assertFalse(report['results']['test_scene']['ok'])
            self.assertTrue(report['results']['python']['ok'])
            self.assertTrue(report['results']['automation_coverage']['ok'])
            self.assertTrue((root/'.tools/coverage.xml').is_file())
            coverage_xml = (root/'.tools/coverage.xml').read_text()
            self.assertIn('check.py', coverage_xml)
            self.assertNotIn('pixel.py', coverage_xml, 'asset code must run without per-pixel coverage tracing')
            self.assertTrue((root/'.tools/coverage-html/index.html').is_file())

    def test_wall_clock_suites_run_alone_after_parallel_lanes(self):
        # test_performance times real frames; sharing cores with matches and
        # coverage made a Windows frame take 87 ms against its 40 ms budget.
        self.assertIn('test_performance', getattr(self.module, 'ISOLATED_SUITES', ()))
        order = []
        def parallel(tasks, workers):
            results = {}
            for task in tasks.values():
                results.update(task())
            order.append(('parallel', sorted(tasks)))
            return results
        def lane(godot, logs, profile, suites, parse):
            order.append(('lane', list(suites)))
            return {}
        def single(godot, logs, profile, name, shard=0, shards=1):
            order.append(('alone', name))
            return {name: {'ok': True}}
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            with patch.object(self.module, 'ROOT', root), \
                 patch.object(sys, 'argv', ['check.py', '--godot', sys.executable, '--suites', 'test_scene', 'test_performance']), \
                 patch.object(self.module, 'run_logged', lambda *a, **k: {'ok': True}), \
                 patch.object(self.module, 'run_parallel', parallel), \
                 patch.object(self.module, 'godot_lane', lane), patch.object(self.module, 'match_or_suite', single), \
                 redirect_stdout(io.StringIO()), self.assertRaises(SystemExit) as exit_status:
                self.module.main()
        self.assertEqual(exit_status.exception.code, False)
        self.assertEqual(order, [('lane', ['test_scene']), ('parallel', ['godot']), ('alone', 'test_performance')])


if __name__ == '__main__':
    unittest.main()
