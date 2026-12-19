"""Promotion of PR-tested packages to the identical tree merged on main."""
import hashlib
import importlib.util
import json
from pathlib import Path
import sys
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / 'scripts/ci'))
spec = importlib.util.spec_from_file_location('promote', ROOT / 'scripts/ci/promote.py')
promote = importlib.util.module_from_spec(spec)
spec.loader.exec_module(promote)

VERSION = '0.25.8'
MAIN = 'a' * 40
BUILT = 'b' * 40
TREE = 'c' * 40


class PromoteTests(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.folder = Path(temp.name)
        self.archives = {}
        for platform, suffix in promote.PLATFORMS:
            archive = self.folder / f'Gunbound-Recomp-{VERSION}-{suffix}.zip'
            archive.write_bytes(f'zip for {platform}'.encode())
            digest = hashlib.sha256(archive.read_bytes()).hexdigest()
            data = {'schema': 1, 'version': VERSION, 'commit': BUILT, 'tree': TREE, 'platform': platform,
                    'file': archive.name, 'size': archive.stat().st_size, 'sha256': digest, 'smoke': 'passed'}
            archive.with_suffix('.json').write_text(json.dumps(data))
            archive.with_suffix('.zip.sha256').write_text(f'{digest}  {archive.name}\n')
            self.archives[platform] = archive

    def manifest(self, platform):
        return json.loads(self.archives[platform].with_suffix('.json').read_text())

    def edit(self, platform, **changes):
        data = self.manifest(platform)
        data.update(changes)
        self.archives[platform].with_suffix('.json').write_text(json.dumps(data))

    def test_promotion_rewrites_only_the_commit_in_the_sidecar(self):
        before = {p: (a.read_bytes(), a.with_suffix('.zip.sha256').read_text()) for p, a in self.archives.items()}
        promote.promote_desktop(self.folder, VERSION, MAIN, TREE, '42')
        for platform, archive in self.archives.items():
            data = self.manifest(platform)
            self.assertEqual((data['commit'], data['source_commit'], data['source_run']), (MAIN, BUILT, 42))
            self.assertEqual(data['tree'], TREE)
            self.assertEqual((archive.read_bytes(), archive.with_suffix('.zip.sha256').read_text()), before[platform])
        sys.path.insert(0, str(ROOT / 'scripts/ci'))
        from publish import validate_assets
        self.assertEqual(len(validate_assets(self.folder, VERSION, MAIN, include_android=False)), 6)

    def test_different_tree_version_or_bytes_block_promotion(self):
        cases = [('tree', dict(tree='d' * 40)), ('version', dict(version='0.25.9')),
                 ('smoke', dict(smoke='failed')), ('sha256', dict(sha256='0' * 64))]
        for field, change in cases:
            with self.subTest(field=field):
                original = self.manifest('windows')
                self.edit('windows', **change)
                with self.assertRaisesRegex(ValueError, field):
                    promote.promote_desktop(self.folder, VERSION, MAIN, TREE, '42')
                self.archives['windows'].with_suffix('.json').write_text(json.dumps(original))
        self.edit('macos', tree=None)
        with self.assertRaisesRegex(ValueError, 'tree'):
            promote.promote_desktop(self.folder, VERSION, MAIN, TREE, '42')

    def test_failure_on_one_platform_leaves_every_manifest_untouched(self):
        before = {p: a.with_suffix('.json').read_text() for p, a in self.archives.items()}
        self.edit('windows', tree='d' * 40)
        before['windows'] = self.archives['windows'].with_suffix('.json').read_text()
        with self.assertRaises(ValueError):
            promote.promote_desktop(self.folder, VERSION, MAIN, TREE, '42')
        self.assertEqual({p: a.with_suffix('.json').read_text() for p, a in self.archives.items()}, before)

    def test_wrong_version_missing_package_or_extra_file(self):
        with self.assertRaisesRegex(ValueError, 'complete macos'):
            promote.promote_desktop(self.folder, '0.25.9', MAIN, TREE, '42')
        (self.folder / 'extra.txt').write_text('x')
        with self.assertRaisesRegex(ValueError, 'Unexpected files'):
            promote.promote_desktop(self.folder, VERSION, MAIN, TREE, '42')

    def test_checksum_and_already_promoted_manifests_are_rejected(self):
        self.archives['macos'].with_suffix('.zip.sha256').write_text('0  other.zip\n')
        with self.assertRaisesRegex(ValueError, 'Checksum'):
            promote.promote_desktop(self.folder, VERSION, MAIN, TREE, '42')
        self.setUp()
        self.edit('macos', source_run=1)
        with self.assertRaisesRegex(ValueError, 'Unexpected PR manifest'):
            promote.promote_desktop(self.folder, VERSION, MAIN, TREE, '42')

    def test_invalid_identifiers(self):
        for args in [('1.2', MAIN, TREE, '42'), (VERSION, 'main', TREE, '42'),
                     (VERSION, MAIN, 'HEAD', '42'), (VERSION, MAIN, TREE, '0'), (VERSION, MAIN, TREE, 'x')]:
            with self.subTest(args=args), self.assertRaises(ValueError):
                promote.promote_desktop(self.folder, *args)


class PlanTests(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.plan = Path(temp.name) / 'release-plan' / 'release-plan.json'

    def test_same_version_and_tree_keep_the_pr_run(self):
        promote.write_plan(self.plan, VERSION, BUILT, TREE)
        self.assertEqual(json.loads(self.plan.read_text()), {'version': VERSION, 'commit': BUILT, 'tree': TREE})
        self.assertEqual(promote.decide(self.plan, VERSION, TREE, '42'), '42')

    def test_version_computed_before_the_previous_tag_falls_back_to_rebuild(self):
        promote.write_plan(self.plan, '0.25.8', BUILT, TREE)
        self.assertEqual(promote.decide(self.plan, '0.25.9', TREE, '42'), '')
        self.assertEqual(promote.decide(self.plan, '0.25.8', 'd' * 40, '42'), '')

    def test_missing_expired_or_corrupt_plan_falls_back_to_rebuild(self):
        self.assertEqual(promote.decide(self.plan, VERSION, TREE, '42'), '')
        self.plan.parent.mkdir(parents=True)
        self.plan.write_text('{not json')
        self.assertEqual(promote.decide(self.plan, VERSION, TREE, '42'), '')

    def test_fork_or_unverified_run_never_promotes(self):
        promote.write_plan(self.plan, VERSION, BUILT, TREE)
        self.assertEqual(promote.decide(self.plan, VERSION, TREE, ''), '')

    def test_invalid_plan_values_are_rejected_when_written(self):
        for args in [('1.2', BUILT, TREE), (VERSION, 'HEAD', TREE), (VERSION, BUILT, 'tree')]:
            with self.subTest(args=args), self.assertRaises(ValueError):
                promote.write_plan(self.plan, *args)

    def test_decide_writes_the_job_output(self):
        import os
        import subprocess
        promote.write_plan(self.plan, VERSION, BUILT, TREE)
        output = self.plan.parent / 'github-output'
        command = [sys.executable, str(ROOT / 'scripts/ci/promote.py'), 'decide', '--plan', str(self.plan),
                   '--source-run', '42', '--version', VERSION, '--tree', TREE]
        subprocess.run(command, check=True, capture_output=True, env={**os.environ, 'GITHUB_OUTPUT': str(output)})
        self.assertEqual(output.read_text(), 'source_run=42\n')
        subprocess.run(command[:-1] + ['d' * 40], check=True, capture_output=True,
                       env={**os.environ, 'GITHUB_OUTPUT': str(output)})
        self.assertEqual(output.read_text(), 'source_run=42\nsource_run=\n')


if __name__ == '__main__':
    unittest.main()
