"""Require a tested PR with exactly the source tree being released."""
import json
import os
import subprocess
import time


def api(path):
    return json.loads(subprocess.check_output(['gh', 'api', f'repos/{os.environ["GITHUB_REPOSITORY"]}/{path}']))


def verify(sha, tree):
    merged = [pr for pr in api(f'commits/{sha}/pulls')
              if pr['merged_at'] and pr['base']['ref'] == 'main'
              and pr['base']['repo']['full_name'] == os.environ['GITHUB_REPOSITORY']
              and pr['merge_commit_sha'] == sha]
    if len(merged) != 1:
        raise ValueError('Expected one merged PR for this main commit')
    pr = merged[0]
    head = pr['head']['sha']
    if api(f'git/commits/{head}')['tree']['sha'] != tree:
        raise ValueError('Merged files differ from the PR head')
    # Auto-merge can precede the workflow's final status by a few seconds.
    for attempt in range(7):
        runs = api(f'actions/workflows/desktop.yml/runs?event=pull_request&head_sha={head}&per_page=1')
        if not runs['workflow_runs']:
            raise ValueError('No PR workflow for this head')
        run = runs['workflow_runs'][0]
        if run['conclusion'] is not None or attempt == 6:
            break
        time.sleep(5)
    if run['pull_requests'] and not any(item['number'] == pr['number'] for item in run['pull_requests']):
        raise ValueError('Workflow belongs to a different PR')
    if run['head_sha'] != head or run['conclusion'] != 'success':
        raise ValueError('Latest PR workflow did not succeed')
    jobs = api(f"actions/runs/{run['id']}/jobs?per_page=100")['jobs']
    with open('.github/main-protection.json', encoding='utf-8') as config:
        checks = json.load(config)['required_status_checks']['checks']
    required = {check['context'] for check in checks} | {'Build and smoke Android candidate'}
    passed = {job['name'] for job in jobs if job['conclusion'] == 'success'}
    if required - passed:
        raise ValueError(f'Missing successful PR checks: {sorted(required - passed)}')
    print(f"Verified PR #{pr['number']} at {head}, tree {tree}, run {run['html_url']}")
    # Packages from a fork run are rebuilt on main instead of promoted.
    same_repo = (pr['head'].get('repo') or {}).get('full_name') == os.environ['GITHUB_REPOSITORY']
    return {'pr': str(pr['number']), 'source_run': str(run['id']) if same_repo else ''}


def write_outputs(values, path=None):
    path = path or os.environ.get('GITHUB_OUTPUT')
    if path:
        with open(path, 'a', encoding='utf-8') as output:
            output.writelines(f'{key}={value}\n' for key, value in values.items())


if __name__ == '__main__':
    write_outputs(verify(os.environ['GITHUB_SHA'], subprocess.check_output(
        ['git', 'rev-parse', 'HEAD^{tree}'], text=True).strip()))
