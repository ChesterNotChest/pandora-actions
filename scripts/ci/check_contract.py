"""Export from an owned server on an isolated CI database, generate and check drift."""
import argparse
import json
import os
from pathlib import Path
import re
import socket
import subprocess
import time
import urllib.error
import urllib.request

from check_backend import select_server_jar
from prepare_database import prepare_database
from run_checks import ROOT, ARTIFACTS, bash_script, executable, maven, run


def database_environment(source):
    required = ['CI_DB_HOST', 'CI_DB_PORT', 'CI_DB_NAME', 'CI_DB_USER']
    if any(key not in source for key in required):
        raise ValueError('Set CI_DB_HOST/PORT/NAME/USER/PASSWORD for an independent test database')
    if not re.fullmatch(r'pandora_ci(?:_[A-Za-z0-9_]+)?', source['CI_DB_NAME']):
        raise ValueError('CI_DB_NAME must be pandora_ci or pandora_ci_<suffix>')
    port = int(source['CI_DB_PORT'])
    if not 1 <= port <= 65535 or not source['CI_DB_HOST'] or not source['CI_DB_USER']:
        raise ValueError('Invalid CI database host, port or user')
    result = dict(source)
    for key in required:
        result[key[3:]] = source[key]
    # Windows omits empty environment variables; an absent CI password means
    # empty test password, never a fallback to DB_PASSWORD or a local .env.
    result['DB_PASSWORD'] = source.get('CI_DB_PASSWORD', '')
    result['SPRING_DATASOURCE_URL'] = (
        f"jdbc:mysql://{result['DB_HOST']}:{port}/{result['DB_NAME']}"
        '?characterEncoding=UTF-8&connectionTimeZone=UTC&forceConnectionTimeZoneToSession=true&sslMode=DISABLED&allowPublicKeyRetrieval=true'
    )
    result['SPRING_DATASOURCE_USERNAME'] = result['DB_USER']
    result['SPRING_DATASOURCE_PASSWORD'] = result['DB_PASSWORD']
    return result


def normalize(document):
    if not isinstance(document, dict) or not str(document.get('openapi', '')).startswith('3.') or not isinstance(document.get('paths'), dict):
        raise ValueError('Invalid OpenAPI 3 document')
    result = dict(document)
    result.pop('servers', None)
    return result


def compare(document, path):
    expected = normalize(json.loads(path.read_text(encoding='utf-8')))
    if expected != normalize(document):
        raise ValueError(f'Contract drift: {path.relative_to(ROOT)}; refresh exported contract and client input')


def stop(process):
    if process.poll() is None:
        process.terminate()
        try:
            process.wait(timeout=15)
        except subprocess.TimeoutExpired:
            process.kill()
            process.wait(timeout=15)


def export(jar, env, log_path=None):
    with socket.socket() as sock:
        sock.bind(('127.0.0.1', 0))
        port = sock.getsockname()[1]
    log_path = Path(log_path) if log_path is not None else ARTIFACTS / 'contract-server.log'
    log_path.parent.mkdir(parents=True, exist_ok=True)
    # CLI disables local .env imports and overrides inherited production settings.
    with log_path.open('w', encoding='utf-8') as log:
        process = subprocess.Popen([
            executable('java'), '-jar', str(jar),
            '--spring.profiles.active=test', '--spring.config.import=',
            '--server.address=127.0.0.1', f'--server.port={port}', '--server.ssl.enabled=false',
        ], cwd=ROOT / 'pandora_server', env=env, stdout=log, stderr=subprocess.STDOUT)
        # Explicitly bypass proxies for this owned loopback service.
        opener = urllib.request.build_opener(urllib.request.ProxyHandler({}))
        base = f'http://127.0.0.1:{port}'
        try:
            deadline = time.monotonic() + 120
            while time.monotonic() < deadline:
                if process.poll() is not None:
                    raise ValueError(f'Server exited; inspect {log_path}')
                try:
                    with opener.open(base + '/actuator/health', timeout=3) as response:
                        if json.load(response).get('status') == 'UP':
                            break
                except (OSError, urllib.error.URLError):
                    pass
                time.sleep(1)
            else:
                raise ValueError(f'Server readiness timed out; inspect {log_path}')
            with opener.open(base + '/v3/api-docs', timeout=30) as response:
                return normalize(json.load(response))
        finally:
            stop(process)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--refresh', action='store_true', help='explicitly update both contract snapshots before review')
    args = parser.parse_args()
    try:
        env = database_environment(os.environ)
        maven('package', '-DskipTests')
        prepare_database(select_server_jar(ROOT / 'pandora_server/target'), env, ROOT)
        document = export(select_server_jar(ROOT / 'pandora_server/target'), env)
        text = json.dumps(document, ensure_ascii=False, sort_keys=True, indent=2) + '\n'
        (ARTIFACTS / 'openapi.actual.json').write_text(text, encoding='utf-8')
        snapshots = [ROOT / 'pandora_server/openapi.json', ROOT / 'pandora_actions/openapi/openapi.json']
        for path in snapshots:
            if args.refresh:
                path.parent.mkdir(parents=True, exist_ok=True)
                path.write_text(text, encoding='utf-8')
            else:
                compare(document, path)
        bash_script('scripts/generate-clients.sh')
        directory = ROOT / 'pandora_actions'
        generated = list((directory / 'lib/core/api/generated').glob('*.dart'))
        if not generated:
            raise ValueError('No generated Dart client; generator input/configuration is invalid')
        run([executable('flutter'), 'analyze', '--no-pub'], cwd=directory)
        # Generation starts from versioned snapshots; versioned output must
        # match, including added or removed generated files.
        if not args.refresh:
            run([executable('git'), 'diff', '--exit-code', '--', 'pandora_actions/lib/core/api/generated'])
        untracked = subprocess.check_output([
            executable('git'), 'ls-files', '--others', '--exclude-standard', '--',
            'pandora_actions/lib/core/api/generated',
        ], cwd=ROOT, text=True)
        if untracked.strip() and not args.refresh:
            raise ValueError('Untracked generated files; refresh and commit all generated outputs:\n' + untracked)
        print('Contract export, client generation and drift check passed.')
    except (OSError, ValueError, subprocess.CalledProcessError) as exc:
        parser.exit(1, f'Contract check failed: {exc}\n')


if __name__ == '__main__':
    main()
