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

    def test_paginated_operations_use_shared_defaults_and_result_shape(self):
        document = json.loads((ROOT / 'pandora_server/openapi.json').read_text(encoding='utf-8'))
        operations = 0
        for path, methods in document['paths'].items():
            for method, operation in methods.items():
                if not isinstance(operation, dict):
                    continue
                parameters = {
                    parameter.get('name'): parameter
                    for parameter in operation.get('parameters', [])
                    if isinstance(parameter, dict)
                }
                if 'page' not in parameters and 'size' not in parameters:
                    continue
                operations += 1
                with self.subTest(path=path, method=method):
                    self.assertEqual(parameters['page']['schema']['default'], 0)
                    self.assertEqual(parameters['size']['schema']['default'], 20)
        self.assertGreaterEqual(operations, 10, 'the shared paging contract is not exercised')

        page_schemas = [
            schema for name, schema in document['components']['schemas'].items()
            if name.startswith('PageResult')
        ]
        self.assertTrue(page_schemas, 'no PageResult schema in the contract')
        for schema in page_schemas:
            with self.subTest(schema=list(schema.get('properties', {}))):
                self.assertEqual(
                    set(schema['properties']),
                    {'items', 'page', 'size', 'total', 'last'},
                )

    def test_collection_and_non_collection_paths_keep_their_names(self):
        document = json.loads((ROOT / 'pandora_server/openapi.json').read_text(encoding='utf-8'))
        paths = document['paths']
        for path in (
            '/api/tasks',
            '/api/teams',
            '/api/users',
            '/api/departments',
            '/api/tags',
            '/api/comments',
            '/api/notifications',
        ):
            with self.subTest(collection=path):
                self.assertIn(path, paths)
        for path in (
            '/api/departments/count',
            '/api/goals/count',
            '/api/teams/count',
            '/api/users/active-count',
            '/api/tasks/completion-rate',
            '/api/notifications/unread-count',
        ):
            with self.subTest(non_collection=path):
                self.assertIn(path, paths)
        # The single-affiliation commands replace the old membership resource.
        self.assertNotIn('/api/teams/{teamId}/members', paths)
        self.assertIn('/api/users/{userId}/team', paths)

    def test_contract_snapshots_are_tracked(self):
        result = subprocess.run(
            ['git', '-C', str(ROOT), 'ls-files', '--error-unmatch',
             'pandora_server/openapi.json', 'pandora_actions/openapi/openapi.json'],
            stdout=subprocess.PIPE,
            stderr=subprocess.PIPE,
            text=True,
        )
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn('pandora_server/openapi.json', result.stdout)
        self.assertIn('pandora_actions/openapi/openapi.json', result.stdout)

    def test_both_entrypoints_use_the_shared_generated_boundary(self):
        generated = ROOT / 'pandora_actions/lib/core/api/generated'
        self.assertTrue((generated / 'openapi.swagger.dart').is_file())
        client_index = (generated / 'client_index.dart').read_text(encoding='utf-8')
        self.assertIn("openapi.swagger.dart' show Openapi", client_index)

        for relative in (
            'pandora_actions/lib/field/api/field_api.dart',
            'pandora_actions/lib/admin/shell/admin_backend_dependencies.dart',
        ):
            source = (ROOT / relative).read_text(encoding='utf-8')
            with self.subTest(client=relative):
                self.assertIn('BackendApi', source)
                self.assertIn('Openapi', source)

    def test_integrated_contract_keeps_tag_and_avatar_surfaces(self):
        server = json.loads((ROOT / 'pandora_server/openapi.json').read_text(encoding='utf-8'))
        client = json.loads((ROOT / 'pandora_actions/openapi/openapi.json').read_text(encoding='utf-8'))
        self.assertEqual(server, client)
        paths = server['paths']
        schemas = server['components']['schemas']
        self.assertIn('initialTagIds', schemas['TaskCreateRequest']['properties'])
        self.assertIn('initialTagIds', schemas['JournalWrite']['properties'])
        self.assertIn('TO_BE_CLOSED', json.dumps(server))
        self.assertIn('/api/profile/avatar', paths)
        self.assertIn('multipart/form-data', paths['/api/profile/avatar']['post']['requestBody']['content'])
        self.assertIn('/api/users/{userId}/avatar', paths)
        get_avatar = paths['/api/users/{userId}/avatar']['get']
        self.assertIn('image/png', get_avatar['responses']['200']['content'])
        self.assertIn('avatarUrl', schemas['Detail']['properties'])
        self.assertIn('avatarUrl', schemas['Summary']['properties'])
        self.assertIn('avatarUrl', schemas['AvatarUpload']['properties'])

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
