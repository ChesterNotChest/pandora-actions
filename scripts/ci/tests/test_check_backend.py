import json
import os
from pathlib import Path
import sys
import tempfile
import unittest
from unittest.mock import patch

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import check_backend
import run_checks


class ServerArtifactTest(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)
        self.target = self.root / 'pandora_server/target'
        self.target.mkdir(parents=True)
        self.artifacts = self.root / '.ci-artifacts'

    def write_jar(self, name):
        path = self.target / name
        path.write_bytes(b'jar')
        return path

    def test_exactly_one_jar_is_selected(self):
        jar = self.write_jar('server-1.0.0.jar')
        self.assertEqual(check_backend.select_server_jar(self.target), jar)

    def test_two_jars_are_rejected_with_names(self):
        self.write_jar('server-0.0.1-SNAPSHOT.jar')
        self.write_jar('server-1.0.0.jar')
        with self.assertRaisesRegex(ValueError, 'found 2: server-0.0.1-SNAPSHOT.jar, server-1.0.0.jar'):
            check_backend.select_server_jar(self.target)

    def test_missing_jar_is_rejected(self):
        with self.assertRaisesRegex(ValueError, 'found 0: none'):
            check_backend.select_server_jar(self.target)

    def test_empty_jar_is_rejected(self):
        (self.target / 'server-1.0.0.jar').write_bytes(b'')
        with self.assertRaisesRegex(ValueError, 'empty'):
            check_backend.select_server_jar(self.target)

    def test_directories_and_symlinks_are_not_deployable_jars(self):
        (self.target / 'server-9.9.9.jar').mkdir()
        real = self.write_jar('server-1.0.0.jar')
        link = self.target / 'server-link.jar'
        try:
            link.symlink_to(real)
        except OSError as error:
            self.skipTest(f'Symlinks unavailable: {error}')
        self.assertEqual(check_backend.server_jars(self.target), [real])

    def test_manifest_records_relative_path_and_hash(self):
        jar = self.write_jar('server-1.0.0.jar')
        manifest, data = check_backend.write_manifest(
            jar, root=self.root, artifacts=self.artifacts)
        self.assertEqual(data['path'], 'pandora_server/target/server-1.0.0.jar')
        self.assertEqual(data['name'], 'server-1.0.0.jar')
        self.assertEqual(data['bytes'], 3)
        self.assertEqual(manifest, self.artifacts / 'server-artifact.json')
        self.assertEqual(json.loads(manifest.read_text(encoding='utf-8')), data)


@patch.dict(os.environ, {'PANDORA_MYSQL_TEST': 'false'})
class BackendRunTest(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)
        self.target = self.root / 'pandora_server/target'
        self.target.mkdir(parents=True)
        self.artifacts = self.root / '.ci-artifacts'
        self.static = self.root / 'pandora_server/src/resources/static/admins/index.html'
        self.static.parent.mkdir(parents=True)
        self.static.write_text('frontend', encoding='utf-8')
        (self.target / 'server-1.0.0.jar').write_bytes(b'jar')

    def test_clean_verify_runs_before_coverage_and_keeps_frontend_sources(self):
        with patch.object(check_backend, 'maven') as maven, \
                patch.object(check_backend, 'run') as run:
            jar = check_backend.run_backend(self.root, self.artifacts)
        self.assertEqual(jar, self.target / 'server-1.0.0.jar')
        maven.assert_called_once_with(self.root, 'clean', 'verify')
        commands = run.call_args.args[0]
        self.assertEqual(commands[1], str(self.root / 'scripts/ci/report_coverage.py'))
        self.assertEqual(commands[3], 'pandora_server/target/site/jacoco/jacoco.xml')
        self.assertTrue(self.static.is_file())
        self.assertTrue((self.artifacts / 'server-artifact.json').is_file())

    def test_duplicate_jars_fail_without_writing_manifest(self):
        (self.target / 'server-0.0.1-SNAPSHOT.jar').write_bytes(b'old')
        with patch.object(check_backend, 'maven'), patch.object(check_backend, 'run'):
            with self.assertRaisesRegex(ValueError, 'Expected exactly one'):
                check_backend.run_backend(self.root, self.artifacts)
        self.assertFalse((self.artifacts / 'server-artifact.json').exists())

    def test_mysql_database_is_prepared_before_clean_verify(self):
        calls = []
        with patch.dict(os.environ, {'PANDORA_MYSQL_TEST': 'true'}), \
                patch.object(check_backend, 'maven', side_effect=lambda *args: calls.append(args[1:])), \
                patch.object(check_backend, 'prepare_database', side_effect=lambda *args: calls.append(('prepare',))), \
                patch.object(check_backend, 'run'):
            check_backend.run_backend(self.root, self.artifacts)
        self.assertEqual(calls, [('package', '-DskipTests'), ('prepare',), ('clean', 'verify')])

    def test_backend_check_delegates_to_dedicated_script(self):
        with patch.object(run_checks, 'run') as run, \
                patch.object(sys, 'argv', ['run_checks.py', 'backend']):
            run_checks.main()
        command = run.call_args.args[0]
        self.assertEqual(command[0], sys.executable)
        self.assertTrue(str(command[1]).endswith('scripts/ci/check_backend.py'))


if __name__ == '__main__':
    unittest.main()
