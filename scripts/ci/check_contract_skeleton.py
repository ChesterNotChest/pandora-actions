"""Exercise the contract export and generation chain with a health-only server.

The fixture is a real Spring Boot application.  The export path is the same
``check_contract.export`` HTTP routine used by the production contract check,
and the client generation runs ``scripts/generate-clients.sh`` verbatim in a
temporary repository root.  No export or generation step is mocked.
"""
from __future__ import annotations

import argparse
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import tempfile
import urllib.error

from check_contract import export
from run_checks import ARTIFACTS, ROOT, bash_script, executable, maven, run

FIXTURE_ROOT = ROOT / 'scripts/ci/fixtures/health-only-server'
FIXTURE_POM = FIXTURE_ROOT / 'pom.xml'
CLIENT_ROOT = ROOT / 'pandora_actions'
GENERATOR = ROOT / 'scripts/generate-clients.sh'

SKELETON_FILES = {
    'client_index.dart',
    'client_mapping.dart',
    'openapi.metadata.swagger.dart',
    'openapi.swagger.chopper.dart',
    'openapi.swagger.dart',
}


def jar_candidates(target):
    target = Path(target)
    if not target.is_dir():
        return []
    return sorted(
        path for path in target.glob('health-only-server-*.jar')
        if path.is_file() and not path.is_symlink()
    )


def select_fixture_jar(target=None):
    target = FIXTURE_ROOT / 'target' if target is None else Path(target)
    jars = jar_candidates(target)
    if len(jars) != 1:
        found = ', '.join(path.name for path in jars) if jars else 'none'
        raise ValueError(
            f'Expected exactly one packaged fixture jar in {target}; '
            f'found {len(jars)}: {found}'
        )
    if jars[0].stat().st_size == 0:
        raise ValueError(f'Packaged fixture jar is empty: {jars[0]}')
    return jars[0]


def validate_skeleton_contract(document):
    if not isinstance(document, dict):
        raise ValueError('Fixture OpenAPI document is not an object')
    if not str(document.get('openapi', '')).startswith('3.'):
        raise ValueError('Fixture OpenAPI document is not OpenAPI 3')
    paths = document.get('paths')
    if paths != {}:
        names = sorted(paths) if isinstance(paths, dict) else [repr(paths)]
        raise ValueError(
            'Health-only fixture exposed OpenAPI paths: ' + ', '.join(names)
        )
    info = document.get('info')
    if not isinstance(info, dict) or info.get('title') != 'Pandora Actions API':
        raise ValueError('Fixture OpenAPI document is missing the expected info.title')
    return document


def build_fixture():
    if not FIXTURE_POM.is_file():
        raise ValueError(f'Health-only fixture pom is missing: {FIXTURE_POM}')
    maven('-f', str(FIXTURE_POM), 'clean', 'package', '-DskipTests')
    return select_fixture_jar()


def export_fixture(jar):
    ARTIFACTS.mkdir(parents=True, exist_ok=True)
    document = export(
        jar,
        os.environ.copy(),
        log_path=ARTIFACTS / 'contract-skeleton-server.log',
    )
    return validate_skeleton_contract(document)


def _copy_client_config(client):
    for name in ('pubspec.yaml', 'pubspec.lock', 'build.yaml', 'analysis_options.yaml'):
        source = CLIENT_ROOT / name
        if not source.is_file():
            raise ValueError(f'Client configuration is missing: {source}')
        shutil.copy2(source, client / name)

    # The generator recreates analysis options from the committed template.
    template = CLIENT_ROOT / 'tool/templates/generated_analysis_options.yaml'
    if not template.is_file():
        raise ValueError(f'Generated analysis template is missing: {template}')
    target = client / 'tool/templates/generated_analysis_options.yaml'
    target.parent.mkdir(parents=True)
    shutil.copy2(template, target)

    (client / 'lib').mkdir(parents=True, exist_ok=True)
    (client / 'lib/main.dart').write_text('void main() {}\n', encoding='utf-8')


def _write_contract(document, path):
    text = json.dumps(document, ensure_ascii=False, sort_keys=True, indent=2) + '\n'
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(text, encoding='utf-8')
    return text


def _assert_generated(generated):
    files = {path.name for path in generated.glob('*.dart') if path.is_file()}
    missing = SKELETON_FILES - files
    if missing:
        raise ValueError(
            'Generated client is missing skeleton files: ' + ', '.join(sorted(missing))
        )

    swagger = (generated / 'openapi.swagger.dart').read_text(encoding='utf-8')
    if not re.search(r'\bclass Openapi\b', swagger) or 'ChopperService' not in swagger:
        raise ValueError('Generated Openapi Chopper service is missing')
    if '_$Openapi' not in (generated / 'openapi.swagger.chopper.dart').read_text(encoding='utf-8'):
        raise ValueError('Generated Openapi Chopper implementation is missing')
    if 'Openapi' not in (generated / 'client_index.dart').read_text(encoding='utf-8'):
        raise ValueError('Generated client index does not export Openapi')

    return sorted(files)


def generate_from_fixture(document):
    ARTIFACTS.mkdir(parents=True, exist_ok=True)
    temp_root = Path(tempfile.mkdtemp(prefix='pandora-health-only-', dir=ARTIFACTS))
    try:
        script = temp_root / 'scripts/generate-clients.sh'
        script.parent.mkdir(parents=True)
        # Run the repository generator verbatim; only its checkout root differs.
        shutil.copy2(GENERATOR, script)

        contract_text = _write_contract(document, temp_root / 'pandora_server/openapi.json')
        client = temp_root / 'pandora_actions'
        client.mkdir()
        _copy_client_config(client)

        bash_script(script.as_posix())

        copied = client / 'openapi/openapi.json'
        if not copied.is_file():
            raise ValueError('generate-clients.sh did not copy the fixture contract')
        if copied.read_text(encoding='utf-8') != contract_text:
            raise ValueError('Generated client input differs from the exported health-only contract')

        generated = client / 'lib/core/api/generated'
        files = _assert_generated(generated)
        run([executable('flutter'), 'analyze', '--no-pub'], cwd=client)
        return files
    finally:
        shutil.rmtree(temp_root, ignore_errors=True)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    try:
        ARTIFACTS.mkdir(parents=True, exist_ok=True)
        jar = build_fixture()
        document = export_fixture(jar)
        files = generate_from_fixture(document)
        print(
            'Health-only contract export and client generation passed '
            f'({len(files)} Dart files).'
        )
    except (
        OSError,
        RuntimeError,
        ValueError,
        subprocess.CalledProcessError,
        urllib.error.URLError,
    ) as exc:
        parser.exit(1, f'Health-only contract check failed: {exc}\n')


if __name__ == '__main__':
    main()
