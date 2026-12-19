import importlib.util
import os
from pathlib import Path
import unittest
from unittest.mock import patch

spec = importlib.util.spec_from_file_location(
    'verify_merge', Path(__file__).resolve().parents[1] / 'scripts/ci/verify_merge.py')
verify_merge = importlib.util.module_from_spec(spec)
spec.loader.exec_module(verify_merge)


@patch.dict(os.environ, GITHUB_REPOSITORY='owner/repo')
class MergeTests(unittest.TestCase):
    def setUp(self):
        self.pr = dict(number=81, merged_at='today', merge_commit_sha='merged',
                       base=dict(ref='main', repo=dict(full_name='owner/repo')), head=dict(sha='head'))
        self.run = dict(id=1, head_sha='head', conclusion='success', html_url='url',
                        pull_requests=[dict(number=81)])
        self.jobs = [dict(name=name, conclusion='success') for name in (
            'Lint and automation tests', 'Calculate release version',
            'Test, build and smoke (macos)', 'Test, build and smoke (windows)',
            'Build and smoke Android candidate')]
        self.responses = {
            'commits/merged/pulls': [self.pr],
            'git/commits/head': {'tree': {'sha': 'same'}},
            'actions/workflows/desktop.yml/runs?event=pull_request&head_sha=head&per_page=1':
                {'workflow_runs': [self.run]},
            'actions/runs/1/jobs?per_page=100': {'jobs': self.jobs},
        }
        self.enterContext(patch.object(verify_merge, 'api', side_effect=self.responses.__getitem__))

    def test_rebase_with_identical_files(self):
        verify_merge.verify('merged', 'same')

    def test_changed_files_or_direct_push(self):
        with self.assertRaisesRegex(ValueError, 'differ'):
            verify_merge.verify('merged', 'different')
        self.responses['commits/merged/pulls'] = []
        with self.assertRaisesRegex(ValueError, 'merged PR'):
            verify_merge.verify('merged', 'same')

    def test_wrong_run_or_unsuccessful_workflow(self):
        for changes in [dict(head_sha='other'), dict(conclusion='failure'),
                        dict(pull_requests=[dict(number=82)])]:
            with patch.dict(self.run, changes), self.assertRaises(ValueError):
                verify_merge.verify('merged', 'same')

    def test_missing_or_skipped_checks(self):
        for job in self.jobs:
            with patch.dict(job, conclusion='skipped'), self.assertRaisesRegex(ValueError, 'Missing'):
                verify_merge.verify('merged', 'same')
        self.jobs.pop()
        with self.assertRaisesRegex(ValueError, 'Android'):
            verify_merge.verify('merged', 'same')

    def test_same_repository_run_is_promoted_and_fork_is_rebuilt(self):
        self.pr['head']['repo'] = dict(full_name='owner/repo')
        self.assertEqual(verify_merge.verify('merged', 'same'), {'pr': '81', 'source_run': '1'})
        self.pr['head']['repo'] = dict(full_name='someone/fork')
        self.assertEqual(verify_merge.verify('merged', 'same'), {'pr': '81', 'source_run': ''})
        self.pr['head']['repo'] = None
        self.assertEqual(verify_merge.verify('merged', 'same')['source_run'], '')

    def test_outputs_are_appended_for_later_jobs(self):
        import tempfile
        with tempfile.TemporaryDirectory() as temp:
            path = Path(temp) / 'output'
            path.write_text('version=1.2.3\n')
            verify_merge.write_outputs({'pr': '81', 'source_run': '1'}, path)
            self.assertEqual(path.read_text(), 'version=1.2.3\npr=81\nsource_run=1\n')
