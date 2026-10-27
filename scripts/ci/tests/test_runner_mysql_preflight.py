"""Focused validation for the runner MySQL lock-metadata preflight probe."""
from __future__ import annotations

import os
from pathlib import Path
import shutil
import stat
import subprocess
import tempfile
import textwrap
import unittest

SCRIPT = Path(__file__).resolve().parents[1] / 'runner_mysql_preflight.sh'


@unittest.skipUnless(shutil.which('bash') and os.name != 'nt',
                     'POSIX bash is required for the runner preflight contract')
class RunnerMysqlPreflightTest(unittest.TestCase):
    def setUp(self):
        self.temporary = tempfile.TemporaryDirectory()
        self.root = Path(self.temporary.name)
        self.log = self.root / 'mysql.log'
        self.client = self.root / 'mysql'
        self.env_file = self.root / 'mysql-ci.env'
        self.client.write_text(textwrap.dedent('''\
            #!/usr/bin/env bash
            set -u
            printf '%s\\n' "$*" >> "$FAKE_LOG"
            sql=""
            while [ "$#" -gt 0 ]; do
                case "$1" in
                    -e) sql=$2; shift 2 ;;
                    *) shift ;;
                esac
            done
            mode=${FAKE_MODE:-backend}
            case "$sql" in
                *"SELECT VERSION()"*) printf '8.4.7\\n' ;;
                *"SELECT @@port"*) printf '3306\\n' ;;
                *"SELECT CURRENT_USER()"*)
                    if [ "$mode" = contract ]; then
                        printf 'pandora_ci_runner@127.0.0.1\\n'
                    else
                        printf 'pandora_test_runner@127.0.0.1\\n'
                    fi ;;
                *"information_schema.tables"*) printf '21\\n' ;;
                *"information_schema.SCHEMATA"*) printf 'utf8mb4\\n' ;;
                *"SHOW GRANTS"*)
                    if [ "$mode" = contract ]; then
                        printf 'GRANT USAGE ON *.* TO `pandora_ci_runner`@`127.0.0.1`\\n'
                        printf 'GRANT ALL PRIVILEGES ON `pandora_ci_runner`.* TO `pandora_ci_runner`@`127.0.0.1`\\n'
                    else
                        printf 'GRANT USAGE ON *.* TO `pandora_test_runner`@`127.0.0.1`\\n'
                        printf 'GRANT ALL PRIVILEGES ON `pandora_test_runner`.* TO `pandora_test_runner`@`127.0.0.1`\\n'
                        printf 'GRANT SELECT ON `performance_schema`.`data_lock_waits` TO `pandora_test_runner`@`127.0.0.1`\\n'
                        printf 'GRANT SELECT ON `performance_schema`.`data_locks` TO `pandora_test_runner`@`127.0.0.1`\\n'
                    fi ;;
                *"performance_schema.data_lock_waits"*)
                    if [ "${FAIL_LOCK_TABLE:-}" = data_lock_waits ]; then
                        printf 'ERROR 1142: SELECT command denied for data_lock_waits\\n' >&2
                        exit 1
                    fi ;;
                *"performance_schema.data_locks"*)
                    if [ "${FAIL_LOCK_TABLE:-}" = data_locks ]; then
                        printf 'ERROR 1142: SELECT command denied for data_locks\\n' >&2
                        exit 1
                    fi ;;
            esac
        '''), encoding='utf-8')
        self.client.chmod(self.client.stat().st_mode | stat.S_IXUSR)
        self.env_file.write_text(textwrap.dedent('''\
            DB_HOST=127.0.0.1
            DB_PORT=3306
            DB_NAME=pandora_test_runner
            DB_USER=pandora_test_runner
            DB_PASSWORD=testpass
            TEST_DB_NAME=pandora_test_runner
            TEST_MIGRATION_DB_NAME=pandora_test_runner_case_migration
            PANDORA_MYSQL_TEST=true
            CI_DB_HOST=127.0.0.1
            CI_DB_PORT=3306
            CI_DB_NAME=pandora_ci_runner
            CI_DB_USER=pandora_ci_runner
            CI_DB_PASSWORD=testpass
        '''), encoding='utf-8')
        self.env_file.chmod(0o600)

    def tearDown(self):
        self.temporary.cleanup()

    def run_preflight(self, mode, *, fail_table=None):
        env = os.environ.copy()
        env.update({
            'PANDORA_RUNNER_MYSQL_ENV': str(self.env_file),
            'PANDORA_RUNNER_MYSQL_CLIENT': str(self.client),
            'FAKE_LOG': str(self.log),
            'FAKE_MODE': mode,
        })
        if fail_table:
            env['FAIL_LOCK_TABLE'] = fail_table
        return subprocess.run(
            ['bash', str(SCRIPT), mode],
            env=env, text=True, capture_output=True, check=False,
        )

    def test_backend_probes_both_lock_tables(self):
        result = self.run_preflight('backend')
        self.assertEqual(result.returncode, 0, result.stderr)
        calls = self.log.read_text(encoding='utf-8')
        self.assertIn('performance_schema.data_lock_waits', calls)
        self.assertIn('performance_schema.data_locks', calls)
        self.assertIn('Connected as: pandora_test_runner@127.0.0.1', result.stdout)
        self.assertNotIn('testpass', result.stdout + result.stderr + calls)

    def test_contract_does_not_gain_lock_probes(self):
        result = self.run_preflight('contract')
        self.assertEqual(result.returncode, 0, result.stderr)
        calls = self.log.read_text(encoding='utf-8')
        self.assertNotIn('performance_schema.data_lock_waits', calls)
        self.assertNotIn('performance_schema.data_locks', calls)
        self.assertIn('Connected as: pandora_ci_runner@127.0.0.1', result.stdout)

    def test_missing_lock_grant_fails_early_with_table_name(self):
        for table in ('data_lock_waits', 'data_locks'):
            with self.subTest(table=table):
                result = self.run_preflight('backend', fail_table=table)
                self.assertNotEqual(result.returncode, 0)
                self.assertIn(
                    f'missing SELECT on performance_schema.{table}',
                    result.stderr,
                )


if __name__ == '__main__':
    unittest.main()
