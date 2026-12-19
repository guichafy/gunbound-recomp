#!/usr/bin/env python3
"""Promote packages tested in the PR run whose tree is the one merged on main."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import sys

sys.path.insert(0, str(Path(__file__).resolve().parent))
from publish import validate_test_candidate

PLATFORMS = (('macos', 'macOS'), ('windows', 'Windows-x86_64'))
SHA = re.compile(r'[0-9a-f]{40}')


def promote_desktop(folder, version, sha, tree, source_run):
    if not re.fullmatch(r'\d+\.\d+\.\d+', version) or not SHA.fullmatch(sha) or not SHA.fullmatch(tree):
        raise ValueError('Invalid version, commit or tree')
    if not re.fullmatch(r'[1-9]\d*', source_run):
        raise ValueError('Invalid source run')
    expected_files = set()
    promoted = []
    for platform, suffix in PLATFORMS:
        archive = folder / f'Gunbound-Recomp-{version}-{suffix}.zip'
        manifest = archive.with_suffix('.json')
        checksum = archive.with_suffix('.zip.sha256')
        if not all(path.is_file() for path in (archive, manifest, checksum)):
            raise ValueError(f'PR run has no complete {platform} package for {version}')
        data = json.loads(manifest.read_text(encoding='utf-8'))
        with archive.open('rb') as source:
            digest = hashlib.file_digest(source, 'sha256').hexdigest()
        expected = {'version': version, 'tree': tree, 'platform': platform, 'file': archive.name,
                    'size': archive.stat().st_size, 'sha256': digest, 'smoke': 'passed'}
        wrong = sorted(key for key, value in expected.items() if data.get(key) != value)
        if wrong:
            raise ValueError(f'PR {platform} package differs from main: {", ".join(wrong)}')
        if checksum.read_text(encoding='utf-8') != f'{digest}  {archive.name}\n':
            raise ValueError(f'Checksum mismatch: {platform}')
        if not SHA.fullmatch(data.get('commit', '')) or 'source_run' in data:
            raise ValueError(f'Unexpected PR manifest: {platform}')
        promoted.append((manifest, data))
        expected_files |= {archive.name, manifest.name, checksum.name}
    extra = {path.name for path in folder.iterdir()} - expected_files
    if extra:
        raise ValueError(f'Unexpected files in PR packages: {sorted(extra)}')
    # Write only after both platforms passed. Only the sidecar changes; the
    # tested ZIP and its checksum stay byte for byte.
    for manifest, data in promoted:
        data['source_commit'] = data['commit']
        data['source_run'] = int(source_run)
        data['commit'] = sha
        manifest.write_text(json.dumps(data, indent=2) + '\n', encoding='utf-8')


def write_plan(path, version, sha, tree):
    """Record what the PR run built, so main can tell whether it may promote it."""
    if not re.fullmatch(r'\d+\.\d+\.\d+', version) or not SHA.fullmatch(sha) or not SHA.fullmatch(tree):
        raise ValueError('Invalid version, commit or tree')
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps({'version': version, 'commit': sha, 'tree': tree}) + '\n', encoding='utf-8')


def decide(plan, version, tree, source_run):
    """Return the run to promote, or '' so main rebuilds the packages itself.

    The PR can compute another version when the previous release tag did not
    exist yet, and its artifacts expire. Neither case may leave main without a
    release, so a mismatch falls back to the rebuild path instead of failing.
    """
    if not source_run:
        return ''
    try:
        data = json.loads(plan.read_text(encoding='utf-8'))
    except (OSError, ValueError):
        print(f'::notice::No release plan from run {source_run}; main rebuilds the packages')
        return ''
    if data.get('version') != version or data.get('tree') != tree:
        print(f"::notice::PR run {source_run} built {data.get('version')} at tree {data.get('tree')}; "
              f'main needs {version} at {tree} and rebuilds the packages')
        return ''
    return source_run


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    commands = parser.add_subparsers(dest='command', required=True)
    plan = commands.add_parser('plan', help='Write the PR release plan')
    plan.add_argument('--output', type=Path, required=True)
    decision = commands.add_parser('decide', help='Choose promotion or rebuild on main')
    decision.add_argument('--plan', type=Path, required=True)
    decision.add_argument('--source-run', default='')
    packages = commands.add_parser('packages', help='Verify and promote downloaded packages')
    packages.add_argument('--desktop', type=Path, required=True)
    packages.add_argument('--android-test-candidate', type=Path)
    packages.add_argument('--source-run', required=True)
    for command in (plan, decision, packages):
        command.add_argument('--version', required=True)
        command.add_argument('--tree', required=True)
    for command in (plan, packages):
        command.add_argument('--sha', required=True)
    args = parser.parse_args()
    if args.command == 'plan':
        write_plan(args.output, args.version, args.sha, args.tree)
    elif args.command == 'decide':
        run = decide(args.plan, args.version, args.tree, args.source_run)
        output = os.environ.get('GITHUB_OUTPUT')
        if output:
            with open(output, 'a', encoding='utf-8') as file:
                file.write(f'source_run={run}\n')
        print(f'source_run={run}')
    else:
        promote_desktop(args.desktop, args.version, args.sha, args.tree, args.source_run)
        if args.android_test_candidate:
            validate_test_candidate(args.android_test_candidate, args.version)
        print(f'Promoted packages from run {args.source_run} to {args.sha} ({args.version})')


if __name__ == '__main__':
    main()
