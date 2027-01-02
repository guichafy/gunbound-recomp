import unittest
import os
import subprocess
from pathlib import Path
import yaml

ROOT = Path(__file__).resolve().parents[1]


def bash():
    # windows-latest also exposes the WSL launcher as bash.exe. These jobs use
    # Git Bash; neither WSL nor an executable POSIX stub belongs in this test.
    if os.name == 'nt':
        return str(Path(os.environ['ProgramFiles']) / 'Git/bin/bash.exe')
    return 'bash'


class AndroidWorkflowTests(unittest.TestCase):
    def test_android_installs_locked_python_dependencies_before_bootstrap(self):
        jobs = yaml.safe_load((ROOT / '.github/workflows/desktop.yml').read_text())['jobs']
        steps = jobs['android-build']['steps']
        installations = [i for i, s in enumerate(steps) if 'python -m pip install -r .github/requirements-ci.txt' in s.get('run', '')]
        self.assertTrue(installations, 'Clean Android build runner needs Pillow before client/bootstrap imports')
        bootstrap = next(i for i, s in enumerate(steps) if 'python scripts/ci/bootstrap.py' in s.get('run', ''))
        setup = next(i for i, s in enumerate(steps) if s.get('uses', '').startswith('actions/setup-python@'))
        self.assertLess(setup, installations[0])
        self.assertLess(installations[0], bootstrap)
        self.assertRegex((ROOT / '.github/requirements-ci.txt').read_text(), r'(?m)^Pillow==[^\s]+$')
        # Build job must skip emulator downloads; each smoke job downloads only its own API image.
        build_tools = next(s for s in steps if 'scripts/ci/android_tools.py' in s.get('run', ''))
        self.assertNotIn('--emulator', build_tools['run'])
        for api in (24, 36):
            smoke_steps = jobs[f'android-smoke-api{api}']['steps']
            prep = next(s for s in smoke_steps if 'scripts/ci/android_tools.py --emulator' in s.get('run', ''))
            self.assertIn(f'--api {api}', prep['run'])

    @staticmethod
    def gate(expression, event, publication):
        expression = expression.removeprefix('${{').removesuffix('}}').strip()
        for field, value in [('github.event_name', event), ('github.ref', 'refs/heads/main'), ('vars.ANDROID_PUBLICATION_ENABLED', publication)]:
            expression = expression.replace(field, "'" + value + "'")
        result = subprocess.run([bash(), '-c', 'if [[ ' + expression + ' ]]; then printf true; else printf false; fi'], capture_output=True, text=True, check=True)
        if result.stdout not in ['true', 'false']:
            raise AssertionError(result.stderr or result.stdout)
        return result.stdout == 'true'

    def test_pr_and_main_default_to_installable_test_artifacts_without_secrets(self):
        jobs = yaml.safe_load((ROOT / '.github/workflows/desktop.yml').read_text())['jobs']
        build_steps = jobs['android-build']['steps']
        final_steps = jobs['android']['steps']
        candidate = next(s for s in build_steps if '--mode candidate' in s.get('run', ''))
        production = next(s for s in build_steps if 'ANDROID_KEYSTORE_BASE64' in s.get('env', {}))
        candidate_upload = next(s for s in final_steps if s.get('with', {}).get('name') == 'android-test-candidates-not-for-distribution')
        production_upload = next(s for s in final_steps if s.get('with', {}).get('name') == 'android-package')
        self.assertNotIn('secrets.', str(candidate.get('env', {})))
        # Never re-upload the 700 MB diagnostic APK in the candidate artifact.
        self.assertNotIn('diagnostic', candidate_upload['with']['path'])
        self.assertNotIn('*.apk', candidate_upload['with']['path'])
        self.assertIn('builds/android/candidate.apk', candidate_upload['with']['path'])
        for event in ['pull_request', 'push']:
            for flag in ['', 'false', 'true']:
                with self.subTest(event=event, publication=flag):
                    official = event == 'push' and flag == 'true'
                    self.assertEqual(self.gate(candidate['if'], event, flag), not official)
                    self.assertEqual(self.gate(candidate_upload['if'], event, flag), not official)
                    self.assertEqual(self.gate(production['if'], event, flag), official)
                    self.assertEqual(self.gate(production_upload['if'], event, flag), official)

    def test_api24_and_api36_execute_the_same_test_or_distribution_apk_in_parallel(self):
        jobs = yaml.safe_load((ROOT / '.github/workflows/desktop.yml').read_text())['jobs']
        self.assertEqual(jobs['android-smoke-api36']['needs'], ['version', 'android-build'])
        self.assertEqual(jobs['android-smoke-api24']['needs'], ['version', 'android-build'])
        for api in (24, 36):
            steps = jobs[f'android-smoke-api{api}']['steps']
            smoke = next(s for s in steps if f'--output .tools/android-reports/final-api{api}' in s.get('run', ''))
            for event in ['pull_request', 'push']:
                for flag in ['', 'false', 'true']:
                    with self.subTest(api=api, event=event, publication=flag):
                        official = self.gate(smoke['env']['ANDROID_DISTRIBUTION'], event, flag)
                        env = dict(os.environ, RELEASE_VERSION='0.23.0', ANDROID_DISTRIBUTION=str(official).lower())
                        script = 'python() { printf "%s\\n" "$@"; }\n' + smoke['run']
                        result = subprocess.run([bash(), '-e', '-c', script], env=env, capture_output=True, text=True, check=True)
                        args = result.stdout.splitlines()
                        expected = 'builds/dist/Gunbound-Recomp-0.23.0-Android.apk' if official else 'builds/android/candidate.apk'
                        self.assertEqual(args[args.index('--apk') + 1], expected)
                        self.assertEqual(args[args.index('--app-id') + 1], 'com.chafy.gunboundrecomp' + ('' if official else '.ci'))
            evidence = next(s for s in steps if s.get('with', {}).get('name') == f'android-evidence-api{api}')
            self.assertEqual(evidence['if'], 'failure()')

    def test_android_is_additive_and_publication_waits_for_separate_acceptance(self):
        data = yaml.safe_load((ROOT / '.github/workflows/desktop.yml').read_text())
        jobs = data['jobs']
        self.assertIn('android', jobs, 'Android candidate/sign/smoke job missing')
        self.assertEqual(jobs['android']['name'], 'Build and smoke Android candidate')
        self.assertEqual(jobs['android']['permissions'], {'contents': 'read'})
        self.assertEqual(jobs['android']['needs'], ['version', 'android-build', 'android-smoke-api36', 'android-smoke-api24'])
        gate = jobs['android']['steps'][0]
        self.assertEqual(gate['run'], 'test "$RESULTS" = "success success success"')
        self.assertEqual(jobs['android-acceptance']['environment'], 'android-device-acceptance')
        self.assertIn('android', jobs['release']['needs'])
        self.assertIn('android-acceptance', jobs['release']['needs'])
        # Secrets stay strictly isolated to android-build on push to main.
        for job_name in ('android-smoke-api36', 'android-smoke-api24', 'android'):
            self.assertNotIn('secrets.', str(jobs[job_name]), job_name)
        for step in jobs['android-build']['steps']:
            if any('secrets.' in str(value) for value in step.get('env', {}).values()):
                self.assertIn("github.event_name == 'push'", step.get('if', ''))
                self.assertIn("refs/heads/main", step.get('if', ''))
        finalize = next(s for s in jobs['android']['steps'] if '--finalize' in s.get('run', ''))
        self.assertIn('--ui-report-api24', finalize['run'])
        self.assertEqual(data['concurrency']['queue'], 'max')
        self.assertFalse(data['concurrency']['cancel-in-progress'])
