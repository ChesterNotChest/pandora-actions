import os
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest
from unittest.mock import patch

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import run_checks


class FrontendChecksTest(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        sdk = Path(self.temp.name) / 'Flutter SDK'
        self.flutter = sdk / 'bin' / ('flutter.bat' if os.name == 'nt' else 'flutter')
        self.dart = sdk / 'bin/cache/dart-sdk/bin' / ('dart.exe' if os.name == 'nt' else 'dart')
        self.flutter.parent.mkdir(parents=True)
        self.dart.parent.mkdir(parents=True)
        self.flutter.touch()
        self.dart.touch()

    def invoke(self, runner):
        with patch.object(sys, 'argv', ['run_checks.py', 'frontend']), \
                patch.object(run_checks.shutil, 'which', return_value=str(self.flutter)) as which, \
                patch.object(run_checks, 'run', side_effect=runner):
            try:
                run_checks.main()
            finally:
                which.assert_called_once_with('flutter')

    def test_format_gate_uses_selected_sdk_before_analysis_and_tests(self):
        commands = []
        self.invoke(lambda args, **kwargs: commands.append(list(map(str, args))))
        command = commands[1]
        self.assertEqual(command[0], str(self.dart.resolve()))
        self.assertEqual(command[1:], ['format', '--output=none', '--set-exit-if-changed', 'lib', 'test', 'tool'])
        self.assertEqual(commands[2][1], 'analyze')
        self.assertEqual(commands[3][1], 'test')

    def test_format_failure_stops_before_analysis_and_tests(self):
        commands = []

        def runner(args, **kwargs):
            commands.append(list(map(str, args)))
            if args[1] == 'format':
                raise subprocess.CalledProcessError(1, args)

        with self.assertRaises(SystemExit) as error:
            self.invoke(runner)
        self.assertEqual(error.exception.code, 1)
        self.assertEqual([c[1] for c in commands], ['pub', 'format'])

    def test_missing_paired_dart_never_falls_back_to_path(self):
        self.dart.unlink()
        commands = []
        with self.assertRaises(SystemExit) as error:
            self.invoke(lambda args, **kwargs: commands.append(args))
        self.assertEqual(error.exception.code, 1)
        self.assertEqual(len(commands), 1)
        self.assertEqual(commands[0][1:3], ['pub', 'get'])

    def invoke_web_script(self, environment):
        git = Path(self.temp.name) / 'Git/cmd/git.exe'
        bash = git.parent.parent / 'bin/bash.exe'
        bash.parent.mkdir(parents=True, exist_ok=True)
        bash.touch()
        programs = {'git': str(git), 'bash': str(bash), 'flutter': str(self.flutter)}
        with patch.dict(os.environ, environment, clear=True), \
                patch.object(run_checks, 'executable', side_effect=programs.__getitem__), \
                patch.object(run_checks, 'run') as run:
            run_checks.bash_script('scripts/build-admin-web.sh')
        return run.call_args.kwargs['env']

    def test_web_build_passes_current_python_without_python3_lookup(self):
        environment = self.invoke_web_script({})
        self.assertEqual(environment['PYTHON_BIN'], sys.executable.replace('\\', '/'))
        if os.name == 'nt':
            self.assertEqual(environment['DART_BIN'], str(self.dart.resolve()).replace('\\', '/'))

    def test_web_build_preserves_explicit_python_and_dart(self):
        self.dart.unlink()
        overrides = {'PYTHON_BIN': '/custom/python', 'DART_BIN': '/custom/dart'}
        environment = self.invoke_web_script(overrides)
        for name, value in overrides.items():
            self.assertEqual(environment[name], value)


if __name__ == '__main__':
    unittest.main()
