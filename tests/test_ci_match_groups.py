import json
from pathlib import Path
import sys
import tempfile
import unittest
from unittest.mock import patch

import yaml

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / 'scripts/ci'))
import match_groups as groups
import compare_desktop


class GroupTests(unittest.TestCase):
    def reports(self, folder, platform):
        identity = dict(platform=platform, sha='a' * 40, run='7', attempt='1')
        paths = []
        inventory = groups.cases()
        for index, labels in enumerate(groups.plan(platform)):
            extra = {'import'}
            if index == 0:
                extra.update(groups.common_keys())
            results = {key: dict(ok=True, exit=0, matches=0) for key in extra}
            for label in labels:
                results[label] = dict(ok=True, exit=0, matches=1, cases=[inventory[label]])
            path = Path(folder) / f'{index}.json'
            path.write_text(json.dumps(dict(identity=dict(identity, group=index),
                                            matches=len(labels), results=results)))
            paths.append(path)
        return paths, identity

    def test_both_platforms_cover_every_case_once(self):
        for platform in ('linux', 'windows', 'macos'):
            plan = groups.plan(platform)
            labels = [label for group in plan for label in group]
            self.assertEqual(len(labels), 103)
            self.assertEqual(len(set(labels)), 103)
            self.assertEqual(set(labels), set(groups.cases()))
            self.assertEqual(sorted(map(len, groups.check.MATCH_CASES.values())), [13, 16, 30, 44])
            with tempfile.TemporaryDirectory() as folder:
                groups.verify(*self.reports(folder, platform))
            if platform != 'linux':
                self.assertGreaterEqual(len({s['run'] for s in groups.samples(platform)}), 3)
                a, b = groups.balanced_plan(platform)
                self.assertEqual(set(a + b), set(groups.cases()))
        data = compare_desktop.compare()
        summary = compare_desktop.summary(data)
        for label in ('macOS', 'Windows', 'Último check', 'DESKTOP_SPLIT_MATCHES'):
            self.assertIn(label, summary)
        for run in data.values():
            self.assertEqual(run['last']['split'], max(run[k]['split'] for k in ('macos', 'windows')))

    def test_linux_reduces_longest_queue_with_recorded_cases(self):
        rows = groups.samples('linux')
        self.assertGreaterEqual(len(rows), 3)
        for row in rows:
            def longest(plan):
                return max(compare_desktop.simulate(dict(row, setup=0, godot=0), group, False)
                           for group in plan[1:])
            self.assertLess(longest(groups.plan('linux')), longest(groups.plan()), row['run'])

    def test_categories_isolate_the_common_lanes_and_each_family(self):
        plan = groups.plan()
        self.assertEqual([category[0] for category in groups.CATEGORIES],
                         ['common', 'jewel-even', 'jewel-odd', 'maps', 'seeds-classic'])
        self.assertEqual(plan[0], [])
        jobs = groups.check.match_jobs()
        families = [{jobs[label][0] for label in group} for group in plan[1:]]
        self.assertEqual(families, [{'test_jewel_matches'}, {'test_jewel_matches'}, {'test_map_matches'},
                                    {'test_matches', 'test_classic_matches'}])
        self.assertEqual(list(map(len, plan)), [0, 15, 15, 44, 29])
        self.assertEqual([{jobs[label][1] % 2 for label in group} for group in plan[1:3]], [{0}, {1}])
        self.assertEqual(plan, groups.plan('windows'))
        with patch.object(groups, 'CATEGORIES', groups.CATEGORIES[:-1]), \
                self.assertRaisesRegex(ValueError, 'every match'):
            groups.plan()

    def test_no_incomplete_or_mismatched_evidence(self):
        with tempfile.TemporaryDirectory() as folder:
            paths, identity = self.reports(folder, 'windows')
            for key in ('sha', 'platform', 'run', 'attempt'):
                with self.subTest(key=key), self.assertRaises(ValueError):
                    groups.verify(paths, {**identity, key: 'mismatch'})
            with self.assertRaises(ValueError):
                groups.verify(paths[::-1], identity)
            original = paths[0].read_text()
            for key in ('python', 'test_performance', 'automation_coverage'):
                report = json.loads(original)
                del report['results'][key]
                paths[0].write_text(json.dumps(report))
                with self.assertRaises(ValueError):
                    groups.verify(paths, identity)
            paths[0].write_text(original)
            first, second = groups.plan('windows')[1][:2]
            clean = paths[1].read_text()
            for change in [dict(ok=False), dict(exit=124), dict(exit=130),
                           dict(cases=[groups.cases()[second]]), dict(matches=2)]:
                report = json.loads(clean)
                report['results'][first].update(change)
                paths[1].write_text(json.dumps(report))
                with self.subTest(change=change), self.assertRaises(ValueError):
                    groups.verify(paths, identity)
            paths[1].write_text(clean.replace(second, first))
            with self.assertRaisesRegex(ValueError, 'Duplicate'):
                groups.verify(paths, identity)
            paths[1].unlink()
            with self.assertRaises(FileNotFoundError):
                groups.verify(paths, identity)

    def test_runner_executes_selected_cases_and_isolates_frames(self):
        check = groups.check
        for group, selection in enumerate(groups.plan('linux')):
            commands = []
            def record(godot, logs, profile, name, shard=0, shards=1):
                commands.append(check.match_label(name, shard, shards))
                return {}
            with tempfile.TemporaryDirectory() as folder, patch.object(check, 'ROOT', Path(folder)), \
                    patch.object(check, 'godot_suites', return_value=['test_scene', 'test_performance', *check.MATCH_CASES]), \
                    patch.object(check, 'all_gd_scripts', return_value=[Path(folder) / 'scripts/a.gd']), \
                    patch.object(check, 'run_logged', return_value={'ok': True}), \
                    patch.object(check, 'python_lane', return_value={}) as python, \
                    patch.object(check, 'parse_scripts', return_value={}) as parse, \
                    patch.object(check, 'match_or_suite', side_effect=record):
                with self.assertRaises(SystemExit) as done:
                    check.main(['--workers', '1'], selection=selection, identity={'group': group})
                self.assertEqual(done.exception.code, 0)
                expected = selection if group else ['test_scene', 'test_performance']
                self.assertEqual(commands, expected)
                self.assertEqual((python.call_count, parse.call_count), (int(group == 0),) * 2)

    def test_verify_no_import_skips_godot_import(self):
        with tempfile.TemporaryDirectory() as folder:
            root = Path(folder)
            paths, identity = self.reports(root, 'linux')
            for idx, src in enumerate(paths):
                dest = root / f'group-linux-{idx}/report.json'
                dest.parent.mkdir()
                dest.write_text(src.read_text())
            env = {
                'RELEASE_SHA': identity['sha'],
                'GITHUB_SHA': identity['sha'],
                'GITHUB_RUN_ID': identity['run'],
                'GITHUB_RUN_ATTEMPT': identity['attempt'],
            }
            with patch.dict(groups.os.environ, env, clear=False), \
                 patch.object(groups.subprocess, 'check_output', return_value=identity['sha'] + '\n'), \
                 patch.object(groups.check, 'import_project') as imp, \
                 patch.object(sys, 'argv', ['match_groups.py', 'linux', '--verify', str(root), '--no-import']):
                groups.main()
            imp.assert_not_called()

    def test_failed_skipped_or_cancelled_groups_block_pr_merge_and_release(self):
        text = (ROOT / '.github/workflows/desktop.yml').read_text()
        jobs = yaml.safe_load(text)['jobs']
        self.assertEqual(jobs['test-groups']['if'], "github.event_name == 'pull_request'")
        self.assertEqual(jobs['test-groups']['runs-on'], 'ubuntu-24.04')
        self.assertEqual(jobs['test-groups']['strategy']['matrix']['group'], list(range(len(groups.CATEGORIES))))
        self.assertNotIn('DESKTOP_SPLIT_MATCHES', text)
        verify_job = jobs['verify-tests']
        self.assertEqual(verify_job['needs'], ['version', 'test-groups'])
        self.assertIn('!cancelled()', verify_job['if'])
        gate = verify_job['steps'][0]
        self.assertIn('needs.test-groups.result', gate['env']['GROUP_STATUS'])
        self.assertEqual(gate['run'], 'test "$GROUP_STATUS" = "success"')
        self.assertTrue(any('match_groups.py linux --verify .tools/groups --no-import' in s.get('run', '')
                            for s in verify_job['steps']))
        self.assertIn('verify-tests', jobs['lint']['needs'])
        desktop = jobs['desktop']
        self.assertEqual(desktop['needs'], 'version')
        steps = desktop['steps']
        platform_check = next(i for i, s in enumerate(steps) if '--platform-suites' in s.get('run', ''))
        package = next(i for i, s in enumerate(steps) if 'scripts/ci/package.py' in s.get('run', ''))
        self.assertLess(platform_check, package)
        self.assertEqual(steps[platform_check]['if'], "github.event_name == 'pull_request'")
        self.assertNotIn('if', steps[package])
        self.assertFalse(any(s.get('continue-on-error') for s in steps))
        self.assertIn("needs.desktop.result == 'success'", jobs['release']['if'])
