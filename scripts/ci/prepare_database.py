"""按正式离线迁移顺序准备隔离 CI 库，不启动应用或修复失败迁移。"""
from pathlib import Path
import re
import shutil
import subprocess
import sys
import tempfile


def database_name(env):
    name = env.get('DB_NAME', '')
    if not re.fullmatch(r'pandora_(?:test|ci)(?:_[A-Za-z0-9_]+)?', name):
        raise ValueError('Database preparation requires an isolated pandora_test/pandora_ci database')
    return name


def prepare_database(jar, env, root):
    name = database_name(env)
    import pymysql
    # Explicit CI credentials only; never import a workstation .env.
    env = dict(env, DB_PASSWORD=env.get('DB_PASSWORD', ''))
    connection = pymysql.connect(
        host=env['DB_HOST'], port=int(env.get('DB_PORT', '3306')),
        user=env['DB_USER'], password=env['DB_PASSWORD'], charset='utf8mb4',
    )
    try:
        with connection.cursor() as cursor:
            cursor.execute(f'CREATE DATABASE IF NOT EXISTS `{name}` CHARACTER SET utf8mb4')
            cursor.execute(
                'SELECT COUNT(*) FROM information_schema.tables '
                'WHERE table_schema=%s AND table_name=%s', (name, 'flyway_schema_history'))
            if cursor.fetchone()[0]:
                cursor.execute(f'SELECT COUNT(*) FROM `{name}`.flyway_schema_history WHERE success=FALSE')
                if cursor.fetchone()[0]:
                    raise ValueError('CI database has a failed migration; refusing automatic repair')
                cursor.execute(f"SELECT COUNT(*) FROM `{name}`.flyway_schema_history WHERE version='52' AND success=TRUE")
                if cursor.fetchone()[0]:
                    return
    finally:
        connection.close()
    java = shutil.which('java')
    if not java:
        raise ValueError('Java is required for offline CI database preparation')
    command = [java, '-Dloader.main=com.pandora.server.OrganizationMigrationCli',
               '-cp', str(jar), 'org.springframework.boot.loader.launch.PropertiesLauncher']
    def run(args):
        subprocess.run(args, cwd=root, env=env, check=True)
    run([*command, 'baseline'])
    with tempfile.TemporaryDirectory(prefix='pandora-ci-decisions-') as temporary:
        decisions = Path(temporary) / 'decisions.json'
        decisions.write_text('{}', encoding='utf-8')
        run([sys.executable, str(Path(root) / 'pandora_server/scripts/legacy-affiliation-preflight.py'),
             '--decisions', str(decisions)])
    run([*command, 'migrate'])
