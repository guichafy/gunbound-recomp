"""Stop at a PR work boundary only after a job in this attempt has failed."""
import os
import subprocess


def blocked(token):
    if not token or os.environ.get('GITHUB_EVENT_NAME') != 'pull_request':
        return False
    run = os.environ['GITHUB_RUN_ID']
    attempt = os.environ['GITHUB_RUN_ATTEMPT']
    path = f"repos/{os.environ['GITHUB_REPOSITORY']}/actions/runs/{run}/attempts/{attempt}/jobs?per_page=100"
    try:
        failed = subprocess.check_output(
            ['gh', 'api', path, '--jq', '.jobs[] | select(.conclusion == "failure" or .conclusion == "timed_out") | .name'],
            text=True, timeout=5, env=dict(os.environ, GH_TOKEN=token)).splitlines()
    except (OSError, subprocess.SubprocessError):
        print('::warning::Cannot read PR job status. Continuing validation.')
        return False
    if failed:
        print('::notice::Stopping pending work after failure in ' + ', '.join(failed), flush=True)
    return bool(failed)


if __name__ == '__main__':
    raise SystemExit(blocked(os.environ.get('GH_TOKEN')))
