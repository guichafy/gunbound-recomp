import os
from pathlib import Path
import subprocess
import sys
import unittest
from unittest.mock import patch

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / 'scripts/ci'))
import pr_guard


class GuardTests(unittest.TestCase):
    @patch('builtins.print')
    @patch.dict(os.environ, GITHUB_EVENT_NAME='pull_request', GITHUB_REPOSITORY='repo/name',
                GITHUB_RUN_ID='12', GITHUB_RUN_ATTEMPT='3')
    @patch('subprocess.check_output')
    def test_only_confirmed_failure_of_current_attempt_stops_work(self, api, output):
        api.return_value = ''
        self.assertFalse(pr_guard.blocked('token'))
        self.assertIn('repos/repo/name/actions/runs/12/attempts/3/jobs?per_page=100', api.call_args.args[0])
        api.return_value = 'Test, build and smoke (windows)\n'
        self.assertTrue(pr_guard.blocked('token'))
        api.side_effect = subprocess.TimeoutExpired('gh', 5)
        self.assertFalse(pr_guard.blocked('token'))
        with patch.dict(os.environ, GITHUB_EVENT_NAME='push'):
            api.reset_mock()
            self.assertFalse(pr_guard.blocked('token'))
            api.assert_not_called()
