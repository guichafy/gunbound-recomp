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
        for platform in ('windows', 'macos'):
            a, b = groups.plan(platform)
            self.assertEqual(len(a) + len(b), 103)
            self.assertFalse(set(a) & set(b))
            self.assertEqual(set(a + b), set(groups.cases()))
            self.assertEqual(sorted(map(len, groups.check.MATCH_CASES.values())), [13, 16, 30, 44])
            self.assertGreaterEqual(len({s['run'] for s in groups.samples(platform)}), 3)
            with tempfile.TemporaryDirectory() as folder:
                groups.verify(*self.reports(folder, platform))
        data = compare_desktop.compare()
        summary = compare_desktop.summary(data)
        for label in ('macOS', 'Windows', 'Último check', 'DESKTOP_SPLIT_MATCHES'):
            self.assertIn(label, summary)
        for run in data.values():
            self.assertEqual(run['last']['split'], max(run[k]['split'] for k in ('macos', 'windows')))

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
        for group, selection in enumerate(groups.plan('macos')):
            commands = []
            def record(godot, logs, profile, name, shard=0, shards=1):
                commands.append(check.match_label(name, shard, shards))
                return {}
            with tempfile.TemporaryDirectory() as folder, patch.object(check, 'ROOT', Path(folder)), \
                    patch.object(check, 'godot_suites', return_value=['test_scene', 'test_performance', *check.MATCH_CASES]), \
                    patch.object(check, 'run_logged', return_value={'ok': True}), \
                    patch.object(check, 'python_lane', return_value={}) as python, \
                    patch.object(check, 'godot_lane', return_value={}) as godot, \
                    patch.object(check, 'match_or_suite', side_effect=record):
                with self.assertRaises(SystemExit) as done:
                    check.main(['--workers', '1'], selection=selection, identity={'group': group})
                self.assertEqual(done.exception.code, 0)
                self.assertEqual(commands, selection + ([] if group else ['test_performance']))
                self.assertEqual((python.call_count, godot.call_count), (1 - group, 1 - group))

    def test_failed_skipped_or_cancelled_groups_block_package_and_release(self):
        jobs = yaml.safe_load((ROOT / '.github/workflows/desktop.yml').read_text())['jobs']
        self.assertEqual(jobs['match-groups']['if'], "github.event_name == 'pull_request' && vars.DESKTOP_SPLIT_MATCHES == 'true'")
        desktop = jobs['desktop']
        self.assertIn('match-groups', desktop['needs'])
        self.assertIn('!cancelled()', desktop['if'])
        steps = desktop['steps']
        gate = steps[0]
        self.assertIn('needs.match-groups.result', gate['env']['GROUP_STATUS'])
        self.assertIn("&& 'success' || 'skipped'", gate['env']['EXPECTED'])
        self.assertEqual(gate['run'], 'test "$GROUP_STATUS" = "$EXPECTED"')
        verify = next(i for i, s in enumerate(steps) if '--verify .tools/groups' in s.get('run', ''))
        package = next(i for i, s in enumerate(steps) if 'scripts/ci/package.py' in s.get('run', ''))
        self.assertLess(verify, package)
        self.assertEqual(steps[verify]['if'], jobs['match-groups']['if'])
        self.assertNotIn('if', steps[package])
        self.assertFalse(any(s.get('continue-on-error') for s in steps))
        self.assertIn("needs.desktop.result == 'success'", jobs['release']['if'])
