import json
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest
from unittest.mock import Mock

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from check_contract import database_environment, normalize, compare, stop, ROOT


class ContractTest(unittest.TestCase):
    def test_explicit_database_and_no_password_fallback(self):
        source = {'CI_DB_HOST': '127.0.0.1', 'CI_DB_PORT': '3306', 'CI_DB_NAME': 'pandora_ci', 'CI_DB_USER': 'root', 'DB_PASSWORD': 'development'}
        self.assertEqual(database_environment(source)['DB_PASSWORD'], '')
        source['SPRING_DATASOURCE_URL'] = 'jdbc:mysql://production/pandora'
        self.assertIn('/pandora_ci?', database_environment(source)['SPRING_DATASOURCE_URL'])
        self.assertIn('connectionTimeZone=UTC', database_environment(source)['SPRING_DATASOURCE_URL'])
        self.assertIn('forceConnectionTimeZoneToSession=true', database_environment(source)['SPRING_DATASOURCE_URL'])
        source['CI_DB_PASSWORD'] = 'test-only'
        self.assertEqual(database_environment(source)['DB_PASSWORD'], 'test-only')
        for name in ['pandora', 'pandora_test', 'pandora_ci/other', '']:
            source['CI_DB_NAME'] = name
            with self.subTest(name=name), self.assertRaises(ValueError):
                database_environment(source)

    def test_missing_database_rejected(self):
        with self.assertRaises(ValueError):
            database_environment({})

    def test_normalization_removes_only_environment_server(self):
        document = {'openapi': '3.1.0', 'paths': {'/sample': {}}, 'servers': [{'url': 'http://localhost'}]}
        self.assertEqual(normalize(document), {'openapi': '3.1.0', 'paths': {'/sample': {}}})
        self.assertIn('servers', document)

    def test_real_contract_drift_rejected(self):
        # Under the repository so diagnostics can display a relative path.
        (ROOT / '.ci-artifacts').mkdir(exist_ok=True)
        with tempfile.TemporaryDirectory(dir=ROOT / '.ci-artifacts') as temp:
            path = Path(temp) / 'contract.json'
            path.write_text(json.dumps({'paths': {}, 'openapi': '3.1.0'}), encoding='utf-8')
            compare({'openapi': '3.1.0', 'paths': {}, 'servers': []}, path)
            with self.assertRaisesRegex(ValueError, 'Contract drift'):
                compare({'openapi': '3.1.0', 'paths': {'/added': {}}}, path)

    def test_invalid_contract(self):
        for document in [{}, {'openapi': '3.1.0', 'paths': []}, []]:
            with self.subTest(document=document), self.assertRaises(ValueError):
                normalize(document)

    def test_own_server_stopped_and_timeout_killed(self):
        process = Mock()
        process.poll.return_value = None
        stop(process)
        process.terminate.assert_called_once()
        process.kill.assert_not_called()
        process.wait.side_effect = [subprocess.TimeoutExpired('java', 15), None]
        stop(process)
        process.kill.assert_called_once()

    def test_exited_server_left_alone(self):
        process = Mock()
        process.poll.return_value = 0
        stop(process)
        process.terminate.assert_not_called()
