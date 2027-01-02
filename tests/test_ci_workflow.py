"""Security and publication gates missing from older actionlint schema."""
from pathlib import Path
import re
import os
import subprocess
import tempfile
import unittest
import yaml

from test_ci_android_workflow import bash

ROOT = Path(__file__).resolve().parents[1]


class WorkflowTests(unittest.TestCase):
    def test_pr_checkpoints_guard_heavy_steps_without_write_permissions(self):
        jobs = yaml.safe_load((ROOT / '.github/workflows/desktop.yml').read_text())['jobs']
        for name, command in [('desktop', 'package.py'), ('android-build', '--mode diagnostic'),
                              ('test-groups', 'bootstrap.py'),
                              ('android-smoke-api24', '--emulator'), ('android-smoke-api36', '--emulator')]:
            job = jobs[name]
            steps = job['steps']
            index = next(i for i, s in enumerate(steps) if command in s.get('run', ''))
            self.assertTrue(any('pr_guard.py' in s.get('run', '') and s.get('if') == "github.event_name == 'pull_request'"
                                for s in steps[:index]), name)
            self.assertEqual(job['permissions'], {'contents': 'read', 'actions': 'read'})

    def test_nightly_populates_linux_import_cache_for_pr(self):
        nightly = yaml.safe_load((ROOT / '.github/workflows/desktop-nightly.yml').read_text())['jobs']
        jobs = yaml.safe_load((ROOT / '.github/workflows/desktop.yml').read_text())['jobs']
        def imports(job):
            return next(s['with'] for s in job['steps'] if s.get('with', {}).get('path') == '.godot/imported')
        self.assertIn('warm-linux', nightly)
        for name in ('android-build', 'test-groups'):
            self.assertEqual(imports(jobs[name]), imports(nightly['warm-linux']))
            self.assertNotIn('restore-keys', imports(jobs[name]))
            self.assertIn('assets', imports(jobs[name])['key'])

    def test_gates_and_queue(self):
        for workflow_name in ('desktop.yml', 'desktop-nightly.yml'):
            text = (ROOT / '.github/workflows' / workflow_name).read_text()
            data = yaml.safe_load(text)
            self.assertEqual(data['permissions'], {'contents': 'read'}, workflow_name)
            self.assertNotIn('pull_request_target', text, workflow_name)
            for job in data['jobs'].values():
                for step in job['steps']:
                    if 'uses' in step:
                        self.assertRegex(step['uses'], r'^[\w/-]+@[0-9a-f]{40}$', f'{workflow_name}: {step["uses"]}')
                        if step['uses'].startswith('actions/checkout@'):
                            self.assertFalse(step['with']['persist-credentials'], workflow_name)
        data = yaml.safe_load((ROOT / '.github/workflows/desktop.yml').read_text())
        self.assertIn('edited', data.get('on', data.get(True))['pull_request']['types'])
        self.assertEqual(data['concurrency']['queue'], 'max')
        self.assertFalse(data['concurrency']['cancel-in-progress'])
        self.assertEqual(data['concurrency']['group'], "${{ github.event_name == 'push' && 'desktop-main-releases' || format('desktop-pr-run-{0}', github.run_id) }}")
        jobs = data['jobs']
        for name in ('lint', 'version', 'desktop'):
            policy = jobs['automation' if name == 'lint' else name]['concurrency']
            self.assertEqual(policy['cancel-in-progress'], "${{ github.event_name == 'pull_request' }}")
            self.assertNotIn('queue', policy)  # single is the default; queue requires a literal.
            suffix = ', matrix.platform' if name == 'desktop' else ''
            group = 'desktop-{0}-desktop-{1}' if name == 'desktop' else 'desktop-{0}-' + name
            self.assertEqual(policy['group'], "${{ format('" + group + "', github.event_name == 'pull_request' && github.event.pull_request.number || github.run_id" + suffix + ") }}")
        self.assertEqual(jobs['release']['permissions'], {'contents': 'write', 'actions': 'read'})
        self.assertEqual(jobs['release']['needs'], ['version', 'desktop', 'promote', 'android', 'android-acceptance'])
        self.assertIn("github.event_name == 'push'", jobs['release']['if'])
        self.assertEqual({x['platform'] for x in jobs['desktop']['strategy']['matrix']['include']}, {'macos', 'windows'})

    def test_only_pr_runs_full_validation(self):
        jobs = yaml.safe_load((ROOT / '.github/workflows/desktop.yml').read_text())['jobs']
        pr = "github.event_name == 'pull_request'"
        push = "github.event_name == 'push'"
        self.assertEqual(jobs['automation']['if'], pr)
        self.assertNotIn('needs', jobs['version'])  # version runs in parallel with automation on PR
        self.assertEqual(jobs['lint']['if'], 'always() && ' + pr)
        self.assertEqual(jobs['lint']['needs'], ['automation', 'version', 'test-groups', 'verify-tests', 'desktop', 'android-build',
                                                'android-smoke-api24', 'android-smoke-api36', 'android'])
        gate = jobs['lint']['steps'][0]
        for job in jobs['lint']['needs']:
            self.assertIn('needs.' + job + '.result', gate['env']['RESULTS'])
        for status in ('failure', 'skipped', 'cancelled', 'success'):
            with tempfile.TemporaryDirectory() as folder:
                path = Path(folder) / 'summary'
                env = dict(os.environ, GITHUB_STEP_SUMMARY=str(path),
                           RESULTS=' '.join(name + '=' + (status if name == 'android-smoke-api24' else 'success')
                                            for name in jobs['lint']['needs']))
                result = subprocess.run([bash(), '-e', '-c', gate['run']], env=env, capture_output=True)
                self.assertEqual(result.returncode == 0, status == 'success')
                self.assertIn('android-smoke-api24', path.read_text())
                self.assertIn(status, path.read_text())
        with tempfile.TemporaryDirectory() as folder:
            env = dict(os.environ, GITHUB_STEP_SUMMARY=str(Path(folder) / 'summary'), RESULTS='desktop=success')
            self.assertNotEqual(subprocess.run([bash(), '-e', '-c', gate['run']], env=env).returncode, 0)
        version = jobs['version']['steps']
        guard = next(s for s in version if 'verify_merge.py' in s.get('run', ''))
        self.assertEqual(guard['if'], push)
        self.assertLess(version.index(guard), next(i for i, s in enumerate(version) if s.get('id') == 'release'))
        steps = jobs['desktop']['steps']
        for command in ['test_asate_satellite_audio', '--platform-suites']:
            step = next(s for s in steps if command in s.get('run', ''))
            self.assertTrue(step['if'].startswith(pr + ' && ') or step['if'] == pr)
        commands = [s.get('run', '') for s in steps]
        apply, load, package = [next(i for i, cmd in enumerate(commands) if part in cmd)
                                for part in ['--apply', '--import', 'package.py']]
        self.assertLess(apply, load)
        self.assertLess(load, package)
        self.assertEqual(steps[load]['if'], push)
        diagnostics = [s for s in jobs['android-build']['steps'] + jobs['android-smoke-api36']['steps']
                       if 'diagnostic_token' in str(s) or 'ANDROID_CI_TOKEN' in str(s)]
        self.assertEqual(len(diagnostics), 3)
        for step in diagnostics:
            self.assertEqual(step['if'], pr + " || vars.ANDROID_PUBLICATION_ENABLED == 'true'")

    def test_main_promotes_same_repo_pr_packages(self):
        jobs = yaml.safe_load((ROOT / '.github/workflows/desktop.yml').read_text())['jobs']
        steps = jobs['version']['steps']
        merge = next(s for s in steps if 'verify_merge.py' in s.get('run', ''))
        self.assertEqual(merge['id'], 'merge')
        self.assertEqual(jobs['version']['outputs']['source_run'], '${{ steps.reuse.outputs.source_run }}')
        index = {s.get('id') or s.get('name'): i for i, s in enumerate(steps)}
        plan = next(s for s in steps if 'promote.py plan' in s.get('run', ''))
        upload = next(s for s in steps if s.get('with', {}).get('name') == 'release-plan' and 'upload' in s['uses'])
        download = next(s for s in steps if s.get('with', {}).get('name') == 'release-plan' and 'download' in s['uses'])
        reuse = steps[index['reuse']]
        self.assertEqual((plan['if'], upload['if']), ("github.event_name == 'pull_request'",) * 2)
        self.assertTrue(download['continue-on-error'])
        self.assertEqual(download['with']['run-id'], '${{ steps.merge.outputs.source_run }}')
        self.assertIn('promote.py decide', reuse['run'])
        self.assertIn('steps.merge.outputs.source_run', reuse['env']['SOURCE_RUN'])
        self.assertLess(index['release'], index['reuse'])
        self.assertLess(steps.index(download), index['reuse'])
        rebuild = "needs.version.outputs.source_run == ''"
        self.assertIn("(github.event_name == 'pull_request' || " + rebuild + ')', jobs['desktop']['if'])
        for job_name in ('android-build', 'android-smoke-api36', 'android-smoke-api24', 'android'):
            self.assertIn(rebuild, jobs[job_name]['if'])
            self.assertIn("vars.ANDROID_PUBLICATION_ENABLED == 'true'", jobs[job_name]['if'])
        promote = jobs['promote']
        self.assertIn("needs.version.outputs.source_run != ''", promote['if'])
        self.assertIn("github.event_name == 'push'", promote['if'])
        self.assertEqual(promote['permissions'], {'contents': 'read', 'actions': 'read'})
        downloads = [s for s in promote['steps'] if s.get('uses', '').startswith('actions/download-artifact@')]
        self.assertEqual(len(downloads), 2)
        for step in downloads:
            self.assertEqual(step['with']['run-id'], '${{ needs.version.outputs.source_run }}')
            self.assertEqual(step['with']['github-token'], '${{ github.token }}')
        self.assertEqual(downloads[0]['with']['pattern'], 'desktop-*')
        self.assertEqual(downloads[1]['with']['name'], 'android-test-candidates-not-for-distribution')
        commands = [s.get('run', '') for s in promote['steps']]
        verify = next(i for i, cmd in enumerate(commands) if 'promote.py' in cmd)
        uploads = [i for i, s in enumerate(promote['steps']) if s.get('uses', '').startswith('actions/upload-artifact@')]
        self.assertTrue(uploads and all(verify < i for i in uploads))
        self.assertIn('HEAD^{tree}', commands[verify])
        self.assertIn('promote.py packages', commands[verify])
        android = next(promote['steps'][i] for i in uploads
                       if promote['steps'][i]['with']['name'].startswith('android'))
        self.assertNotIn('diagnostic', android['with']['path'])
        self.assertNotIn('*.apk', android['with']['path'])
        names = {promote['steps'][i]['with']['name'] for i in uploads}
        self.assertEqual(names, {'desktop-promoted', 'android-test-candidates-not-for-distribution'})
        release = jobs['release']['if']
        self.assertIn("(needs.promote.result == 'success' && needs.desktop.result == 'skipped')", release)
        self.assertIn("(needs.promote.result == 'skipped' && needs.desktop.result == 'success')", release)
        reports = next(s for s in jobs['android']['steps'] if 'smoke-api24.json' in s.get('run', ''))
        self.assertTrue(reports['if'].startswith("github.event_name == 'pull_request' || "))

    def test_desktop_sparse_checkout_covers_documentary_fixtures(self):
        data = yaml.safe_load((ROOT / '.github/workflows/desktop.yml').read_text())
        references = []
        for script in (ROOT / 'tests').glob('test_*.gd'):
            references += [(script.name, path) for path in
                           re.findall(r"res://(docs/[^\"]+)", script.read_text(encoding='utf-8'))]
        self.assertTrue(references, 'The inventory must include documentary fixture consumers')
        for job_name in ('test-groups', 'desktop'):
            checkout = next(step for step in data['jobs'][job_name]['steps']
                            if step.get('uses', '').startswith('actions/checkout@'))
            included = checkout['with']['sparse-checkout'].split()
            for script, path in references:
                with self.subTest(job=job_name, script=script, fixture=path):
                    self.assertTrue(any(path == entry or path.startswith(entry.rstrip('/') + '/')
                                        for entry in included),
                                    f'{job_name}/{script}: sparse checkout excludes required fixture {path}')

    def test_required_checks_and_full_test_command_preserved(self):
        data = yaml.safe_load((ROOT / '.github/workflows/desktop.yml').read_text())
        jobs = data['jobs']
        self.assertEqual(jobs['lint']['name'], 'Lint and automation tests')
        self.assertEqual(jobs['version']['name'], 'Calculate release version')
        self.assertEqual(jobs['desktop']['name'], 'Test, build and smoke (${{ matrix.platform }})')
        self.assertEqual(jobs['android']['name'], 'Build and smoke Android candidate')
        # PR runs all five category groups on Linux and verifies their union before lint passes.
        self.assertIn('python scripts/ci/match_groups.py linux --group ${{ matrix.group }}',
                      [step.get('run') for step in jobs['test-groups']['steps']])
        self.assertIn('python scripts/ci/match_groups.py linux --verify .tools/groups --no-import',
                      [step.get('run') for step in jobs['verify-tests']['steps']])
        self.assertIn('verify-tests', jobs['lint']['needs'])

    def test_import_cache_never_restores_other_assets(self):
        """Godot keeps a restored texture even when its .import settings changed (ADR-188)."""
        caches = [step['with'] for name in ('desktop.yml', 'desktop-nightly.yml')
                  for job in yaml.safe_load((ROOT / '.github/workflows' / name).read_text())['jobs'].values()
                  for step in job.get('steps', []) if '.godot/imported' in step.get('with', {}).get('path', '')]
        self.assertEqual(len(caches), 5)
        for cache in caches:
            self.assertIn('${{ steps.assets.outputs.tree }}', cache['key'])
            self.assertNotIn('restore-keys', cache)

    def test_nightly_workflow_runs_full_macos_and_windows_matrix(self):
        nightly = yaml.safe_load((ROOT / '.github/workflows/desktop-nightly.yml').read_text())
        triggers = nightly.get('on', nightly.get(True))
        self.assertIn('schedule', triggers)
        self.assertIn('workflow_dispatch', triggers)
        jobs = nightly['jobs']
        matrix = jobs['nightly-groups']['strategy']['matrix']
        self.assertEqual(matrix['platform'], ['macos', 'windows'])
        self.assertEqual(matrix['group'], [0, 1, 2, 3, 4])
        verify_cmds = [step.get('run', '') for step in jobs['nightly-verify']['steps']]
        self.assertIn('python scripts/ci/match_groups.py macos --verify .tools/groups --no-import', verify_cmds)
        self.assertIn('python scripts/ci/match_groups.py windows --verify .tools/groups --no-import', verify_cmds)


if __name__ == '__main__':
    unittest.main()
