"""Shared local, Actions and Jenkins checks; execute arguments without a shell."""
import argparse
import os
from pathlib import Path
import shutil
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[2]
ARTIFACTS = ROOT / '.ci-artifacts'


def executable(name):
    found = shutil.which(name)
    if not found:
        raise RuntimeError(f'{name} is required on PATH')
    return found


def flutter_dart(flutter):
    sdk_bin = Path(flutter).resolve().parent
    dart = sdk_bin / 'cache/dart-sdk/bin' / ('dart.exe' if os.name == 'nt' else 'dart')
    if not dart.is_file():
        raise RuntimeError(f'Dart bundled with the selected Flutter SDK is required: {dart}')
    return dart


def run(args, cwd=ROOT, env=None):
    print('Running: ' + ' '.join(map(str, args)), flush=True)
    subprocess.run(list(map(str, args)), cwd=cwd, env=env, check=True)


def bash_script(path):
    env = os.environ.copy()
    env.setdefault('PYTHON_BIN', sys.executable.replace('\\', '/'))
    if os.name == 'nt':
        git = Path(executable('git'))
        bash = git.parent.parent / 'bin/bash.exe'
        if not bash.is_file():
            raise RuntimeError('Git Bash required on Windows')
        flutter = executable('flutter')
        env['FLUTTER_BIN'] = str(Path(flutter).with_suffix('')).replace('\\', '/')
        if 'DART_BIN' not in env:
            env['DART_BIN'] = str(flutter_dart(flutter)).replace('\\', '/')
    else:
        bash = executable('bash')
    run([bash, path], env=env)


def maven(*args):
    directory = ROOT / 'pandora_server'
    wrapper = directory / ('mvnw.cmd' if os.name == 'nt' else 'mvnw')
    run([wrapper, '-B', '-ntp', *args], cwd=directory)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('check', choices=['specs', 'infrastructure', 'backend', 'frontend', 'frontend-build', 'frontend-android-plugin', 'contract', 'contract-skeleton'])
    args = parser.parse_args()
    try:
        if args.check == 'specs':
            run([sys.executable, 'scripts/ci/check_no_docs.py'])
            run([executable('openspec'), 'validate', '--all', '--strict'])
        elif args.check == 'infrastructure':
            run([sys.executable, '-m', 'unittest', 'discover', '-s', 'scripts/ci/tests'])
        elif args.check == 'backend':
            # The dedicated checker runs maven clean verify before packaging,
            # preventing old server-*.jar files from surviving a version bump.
            run([sys.executable, 'scripts/ci/check_backend.py'])
        elif args.check == 'frontend':
            flutter = executable('flutter')
            directory = ROOT / 'pandora_actions'
            run([flutter, 'pub', 'get', '--enforce-lockfile'], cwd=directory)
            run([flutter_dart(flutter), 'format', '--output=none', '--set-exit-if-changed',
                 'lib', 'test', 'tool'], cwd=directory)
            run([flutter, 'analyze', '--no-pub'], cwd=directory)
            # Dart's test process uses loopback HTTP. Preserve download proxies,
            # but never send the local test connection through an HTTP proxy.
            env = os.environ.copy()
            existing = env.get('NO_PROXY', env.get('no_proxy', ''))
            env['NO_PROXY'] = env['no_proxy'] = ','.join(filter(None, [existing, 'localhost,127.0.0.1,::1']))
            run([flutter, 'test', '--no-pub', '--coverage'], cwd=directory, env=env)
            run([sys.executable, 'scripts/ci/report_coverage.py', '--lcov', 'pandora_actions/coverage/lcov.info', '--output', '.ci-artifacts/frontend-coverage.json'])
        elif args.check == 'frontend-build':
            bash_script('scripts/build-admin-web.sh')
        elif args.check == 'frontend-android-plugin':
            # `flutter pub get` is the official producer of
            # GeneratedPluginRegistrant.java (injectPlugins). Never let a
            # --no-pub-only build ship an APK with the registrant missing.
            flutter = executable('flutter')
            directory = ROOT / 'pandora_actions'
            run([flutter, 'pub', 'get', '--enforce-lockfile'], cwd=directory)
            run([sys.executable, 'scripts/ci/check_android_plugin_registrant.py',
                 '--project', str(directory)], cwd=ROOT)
        elif args.check == 'contract':
            run([sys.executable, 'scripts/ci/check_contract.py'])
        elif args.check == 'contract-skeleton':
            run([sys.executable, 'scripts/ci/check_contract_skeleton.py'])
    except (OSError, RuntimeError, subprocess.CalledProcessError) as exc:
        parser.exit(1, f'Check failed: {exc}\n')


if __name__ == '__main__':
    main()
