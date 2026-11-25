from pathlib import Path
import sys
from types import SimpleNamespace
import unittest
from unittest.mock import MagicMock, patch

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from prepare_database import database_name, prepare_database


class PrepareDatabaseTest(unittest.TestCase):
    def environment(self):
        return dict(DB_HOST='127.0.0.1', DB_PORT='3306', DB_USER='root',
                    DB_PASSWORD='', DB_NAME='pandora_test_ci')

    def test_only_isolated_schemas_are_accepted(self):
        for name in ['pandora', 'pandora_1_0_0', 'pandora_test;DROP', '']:
            with self.subTest(name=name), self.assertRaises(ValueError):
                database_name(dict(self.environment(), DB_NAME=name))
        for name in ['pandora_test', 'pandora_ci', 'pandora_test_ci', 'pandora_ci_contract']:
            self.assertEqual(database_name(dict(DB_NAME=name)), name)

    def prepare(self, answers):
        connection = MagicMock()
        cursor = connection.cursor.return_value.__enter__.return_value
        cursor.fetchone.side_effect = [(answer,) for answer in answers]
        driver = SimpleNamespace(connect=MagicMock(return_value=connection))
        return connection, driver

    def test_empty_schema_uses_offline_preflight_before_final_migration(self):
        connection, driver = self.prepare([0])
        commands = []
        def run(args, **kwargs):
            commands.append(args)
            if '--decisions' in args:
                self.assertEqual(Path(args[-1]).read_text(), '{}')
            self.assertEqual(kwargs['env']['DB_NAME'], 'pandora_test_ci')
        with patch.dict(sys.modules, pymysql=driver), patch('prepare_database.shutil.which', return_value='java'), \
                patch('prepare_database.subprocess.run', side_effect=run):
            prepare_database(Path('server.jar'), self.environment(), Path.cwd())
        self.assertEqual(commands[0][-1], 'baseline')
        self.assertTrue(commands[1][1].endswith('legacy-affiliation-preflight.py'))
        self.assertEqual(commands[2][-1], 'migrate')
        connection.close.assert_called_once()

    def test_completed_schema_does_not_repeat_preflight(self):
        connection, driver = self.prepare([1, 0, 1])
        with patch.dict(sys.modules, pymysql=driver), patch('prepare_database.subprocess.run') as run:
            prepare_database(Path('server.jar'), self.environment(), Path.cwd())
        run.assert_not_called()
        connection.close.assert_called_once()

    def test_failed_migration_is_not_repaired(self):
        connection, driver = self.prepare([1, 1])
        with patch.dict(sys.modules, pymysql=driver), patch('prepare_database.subprocess.run') as run:
            with self.assertRaisesRegex(ValueError, 'refusing automatic repair'):
                prepare_database(Path('server.jar'), self.environment(), Path.cwd())
        run.assert_not_called()
        connection.close.assert_called_once()

    def test_preflight_failure_prevents_final_migration(self):
        connection, driver = self.prepare([0])
        with patch.dict(sys.modules, pymysql=driver), patch('prepare_database.shutil.which', return_value='java'), \
                patch('prepare_database.subprocess.run', side_effect=[None, RuntimeError('unresolved decisions')]) as run:
            with self.assertRaisesRegex(RuntimeError, 'unresolved decisions'):
                prepare_database(Path('server.jar'), self.environment(), Path.cwd())
        self.assertEqual(run.call_count, 2)


if __name__ == '__main__':
    unittest.main()
