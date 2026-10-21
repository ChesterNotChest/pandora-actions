import shutil
from pathlib import Path
import subprocess
import unittest


ROOT = Path(__file__).resolve().parents[3]
HELPER = ROOT / 'scripts/ci/run_backend_with_mysql_tunnel.sh'
SECRET = 'probe-secret-not-for-output'


class FormalMysqlHelperTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.bash = shutil.which('bash')
        if not cls.bash:
            raise unittest.SkipTest('bash is required')
        cls.helper = HELPER.read_text(encoding='utf-8')

    def run_helper(self, backend_fails=False):
        script = f'''
set -u
work=$(mktemp -d)
cleanup_work() {{
    case "$work" in
        /tmp/*) rm -rf -- "$work" ;;
        *) echo "refusing test cleanup outside /tmp: $work" >&2; exit 1 ;;
    esac
}}
trap cleanup_work EXIT
mkdir -p "$work/repo"
ssh() {{
    printf 'SSH %s\\n' "$*" >> "$work/ssh.log"
}}
python3() {{
    if [ "$1" = "scripts/ci/run_checks.py" ] && [ "$2" = "backend" ]; then
        printf '%s|%s|%s|%s|%s|%s|%s\\n' "$DB_HOST" "$DB_PORT" "$DB_NAME" "$TEST_DB_NAME" "$TEST_MIGRATION_DB_NAME" "$SPRING_DATASOURCE_URL" "$PANDORA_MYSQL_TEST" > "$work/backend.env"
        return {1 if backend_fails else 0}
    fi
    return 0
}}
export CI_REPO_ROOT="$work/repo"
export MYSQL_TUNNEL_PROBE=0
export PANDORA_CI_ENV=$'DB_HOST=10.0.0.1\\nDB_PORT=13319\\nDB_NAME=pandora_test_dev\\nTEST_DB_NAME=pandora_test_dev\\nTEST_MIGRATION_DB_NAME=pandora_test_case_migration\\nDB_USER=pandora_ci\\nDB_PASSWORD={SECRET}'
set +e
(
    set -e
{self.helper}
)
rc=$?
set +e
if [ -f "$work/backend.env" ]; then
    IFS='|' read -r db_host db_port db_name test_db_name migration_db_name datasource_url mysql_test < "$work/backend.env"
    printf 'BACKEND_HOST=%s\\n' "$db_host"
    printf 'BACKEND_PORT=%s\\n' "$db_port"
    printf 'BACKEND_NAME=%s\\n' "$db_name"
    printf 'BACKEND_TEST_NAME=%s\\n' "$test_db_name"
    printf 'BACKEND_MIGRATION_NAME=%s\\n' "$migration_db_name"
    printf 'BACKEND_URL=%s\\n' "$datasource_url"
    printf 'BACKEND_MYSQL=%s\\n' "$mysql_test"
fi
printf 'RC=%s\\n' "$rc"
printf '%s\\n' '=== SSH ==='
cat "$work/ssh.log" 2>/dev/null || true
'''
        result = subprocess.run(
            [self.bash, '-s'],
            input=script.encode('utf-8'),
            capture_output=True,
            timeout=30,
        )
        output = result.stdout.decode('utf-8', 'replace')
        values = {}
        for line in output.splitlines():
            if '=' in line:
                key, value = line.split('=', 1)
                values[key] = value
        self.assertEqual(result.returncode, 0, output + result.stderr.decode('utf-8', 'replace'))
        self.assertNotIn(SECRET, output + result.stderr.decode('utf-8', 'replace'))
        return values, output

    def test_opens_13320_with_formal_schema_and_cleans_up(self):
        values, output = self.run_helper()
        self.assertEqual(values['RC'], '0')
        self.assertEqual(values['BACKEND_HOST'], '127.0.0.1')
        self.assertEqual(values['BACKEND_PORT'], '13320')
        self.assertEqual(values['BACKEND_NAME'], 'pandora_test_formal')
        self.assertEqual(values['BACKEND_TEST_NAME'], 'pandora_test_formal')
        self.assertEqual(values['BACKEND_MIGRATION_NAME'], 'pandora_test_formal_case_migration')
        self.assertIn('127.0.0.1:13320/pandora_test_formal', values['BACKEND_URL'])
        self.assertEqual(values['BACKEND_MYSQL'], 'true')
        self.assertIn('-L 127.0.0.1:13320:127.0.0.1:3306', output)
        self.assertIn('-O exit', output)

    def test_backend_failure_still_closes_tunnel(self):
        values, output = self.run_helper(backend_fails=True)
        self.assertNotEqual(values['RC'], '0')
        self.assertIn('-O exit', output)


if __name__ == '__main__':
    unittest.main()
