"""Record/verify generated client files against the exact checked-out source."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import shutil
import subprocess

from check_contract import normalize
from run_checks import ROOT


SNAPSHOTS = ('pandora_server/openapi.json', 'pandora_actions/openapi/openapi.json')
GENERATED = 'pandora_actions/lib/core/api/generated'
INPUTS = ('pandora_actions/pubspec.yaml', 'pandora_actions/pubspec.lock',
          'pandora_actions/build.yaml',
          'pandora_actions/tool/templates/generated_analysis_options.yaml',
          'scripts/generate-clients.sh', 'scripts/ci/check_contract.py')
DEFAULT_MANIFEST = ROOT / '.ci-artifacts/client-generation.json'


def fingerprint(root, relative, *, normalize_lf=False):
    path = root / relative
    if not path.resolve().is_relative_to(root.resolve()):
        raise ValueError(f'File outside checkout: {relative}')
    data = path.read_bytes()
    if normalize_lf:
        data = data.replace(b'\r\n', b'\n')
    return {'bytes': len(data), 'sha256': hashlib.sha256(data).hexdigest()}


def output_files(root):
    directory = root / GENERATED
    if not directory.is_dir() or directory.is_symlink():
        raise ValueError('Generated directory is missing or is a symlink')
    files = sorted(p.relative_to(root).as_posix()
                   for p in directory.rglob('*') if p.is_file())
    if not any(p.endswith('.dart') for p in files):
        raise ValueError('No generated Dart files')
    result = {p: fingerprint(root, p) for p in sorted([*SNAPSHOTS, *files])}
    documents = [normalize(json.loads((root / p).read_text(encoding='utf-8')))
                 for p in SNAPSHOTS]
    if documents[0] != documents[1]:
        raise ValueError('Server and client contract snapshots differ')
    return result


def source_commit(root):
    def git(*args):
        return subprocess.check_output(['git', *args], cwd=root, text=True).strip()
    changed = git('diff', '--name-only', '-z', 'HEAD').split('\0')
    changed += git('ls-files', '--others', '--exclude-standard', '-z').split('\0')
    unexpected = [p for p in changed if p and p not in SNAPSHOTS
                  and not p.startswith(GENERATED + '/')]
    if unexpected:
        raise ValueError('Uncommitted source changes: ' + ', '.join(unexpected))
    return git('rev-parse', 'HEAD')


def create_manifest(root, commit, toolchain, source_ref='', run_url=''):
    return {
        'formatVersion': 1,
        'sourceCommit': commit,
        'sourceRef': source_ref,
        'runUrl': run_url,
        'toolchain': toolchain,
        'inputHashMode': 'lf-normalized',
        'inputs': {p: fingerprint(root, p, normalize_lf=True) for p in INPUTS},
        'files': output_files(root),
    }


def verify_manifest(root, manifest, commit):
    if not isinstance(manifest, dict) or manifest.get('formatVersion') != 1:
        raise ValueError('Unsupported manifest format')
    if manifest.get('sourceCommit') != commit:
        raise ValueError('Source commit mismatch; regenerate for the current branch HEAD')
    toolchain = manifest.get('toolchain')
    if not isinstance(toolchain, dict) or not all(toolchain.get(key) for key in
                                               ('frameworkVersion', 'dartSdkVersion')):
        raise ValueError('Missing Flutter/Dart version provenance')
    if manifest.get('inputHashMode') != 'lf-normalized':
        raise ValueError('Unsupported input fingerprint mode')
    inputs = {p: fingerprint(root, p, normalize_lf=True) for p in INPUTS}
    if manifest.get('inputs') != inputs:
        raise ValueError('Generation inputs differ from the recorded source')
    if manifest.get('files') != output_files(root):
        raise ValueError('Generated output differs: missing, extra, or modified files')


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--check', action='store_true')
    parser.add_argument('--manifest', type=Path, default=DEFAULT_MANIFEST)
    args = parser.parse_args()
    try:
        commit = source_commit(ROOT)
        if args.check:
            manifest = json.loads(args.manifest.read_text(encoding='utf-8'))
        else:
            flutter = shutil.which('flutter')
            if not flutter:
                raise ValueError('flutter is required to record the generation toolchain')
            toolchain = json.loads(subprocess.check_output(
                [flutter, '--version', '--machine'], text=True, encoding='utf-8'))
            run_url = ''
            if os.environ.get('GITHUB_RUN_ID'):
                run_url = (f"{os.environ.get('GITHUB_SERVER_URL', 'https://github.com')}/"
                           f"{os.environ['GITHUB_REPOSITORY']}/actions/runs/{os.environ['GITHUB_RUN_ID']}")
            manifest = create_manifest(ROOT, commit, toolchain,
                                       os.environ.get('GITHUB_REF', ''), run_url)
        verify_manifest(ROOT, manifest, commit)
        if not args.check:
            args.manifest.parent.mkdir(parents=True, exist_ok=True)
            args.manifest.write_text(json.dumps(manifest, ensure_ascii=False, indent=2) + '\n', encoding='utf-8')
        print(f"Verified client artifact: source={commit}, files={len(manifest['files'])}")
    except (OSError, ValueError, KeyError, subprocess.CalledProcessError) as exc:
        parser.exit(1, f'Client artifact check failed: {exc}\n')


if __name__ == '__main__':
    main()
