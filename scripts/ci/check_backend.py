"""Clean-build the backend and enforce exactly one deployable server jar.

The frontend build writes its generated assets to
``pandora_server/src/resources/static/admins`` (outside Maven's target), so a
Maven ``clean`` is intentionally scoped to ``pandora_server/target`` and does
not delete frontend artifacts.  Running ``clean verify`` before packaging is
what prevents an old ``server-*.jar`` from surviving a version change.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import os
from pathlib import Path
import subprocess
import sys

from prepare_database import prepare_database

ROOT = Path(__file__).resolve().parents[2]
ARTIFACTS = ROOT / '.ci-artifacts'
TARGET = ROOT / 'pandora_server/target'
MANIFEST_NAME = 'server-artifact.json'


def run(args, cwd=ROOT):
    print('Running: ' + ' '.join(map(str, args)), flush=True)
    subprocess.run(list(map(str, args)), cwd=cwd, check=True)


def maven(root, *args):
    directory = Path(root) / 'pandora_server'
    wrapper = directory / ('mvnw.cmd' if os.name == 'nt' else 'mvnw')
    if not wrapper.is_file():
        raise RuntimeError(f'Maven wrapper is missing: {wrapper}')
    run([wrapper, '-B', '-ntp', *args], cwd=directory)


def server_jars(target=None):
    """Return only regular, non-symlink server jars in the artifact directory."""
    target = Path(target) if target is not None else TARGET
    if not target.is_dir():
        return []
    return sorted(
        path for path in target.glob('server-*.jar')
        if path.is_file() and not path.is_symlink()
    )


def select_server_jar(target=None):
    """Return the single deployable jar or fail with the candidates found."""
    target = Path(target) if target is not None else TARGET
    jars = server_jars(target)
    if len(jars) != 1:
        found = ', '.join(path.name for path in jars) if jars else 'none'
        raise ValueError(
            f'Expected exactly one packaged server jar in {target}; '
            f'found {len(jars)}: {found}'
        )
    if jars[0].stat().st_size == 0:
        raise ValueError(f'Packaged server jar is empty: {jars[0]}')
    return jars[0]


def write_manifest(jar, root=ROOT, artifacts=ARTIFACTS):
    """Record the selected jar for review/deploy without copying it again."""
    root = Path(root).resolve()
    artifact_dir = Path(artifacts)

    jar = Path(jar).resolve()
    try:
        relative = jar.relative_to(root)
    except ValueError as exc:
        raise ValueError(f'Packaged server jar is outside the checkout: {jar}') from exc
    data = {
        'schemaVersion': 1,
        'path': relative.as_posix(),
        'name': jar.name,
        'bytes': jar.stat().st_size,
        'sha256': hashlib.sha256(jar.read_bytes()).hexdigest(),
    }
    artifact_dir.mkdir(parents=True, exist_ok=True)
    manifest = artifact_dir / MANIFEST_NAME
    manifest.write_text(json.dumps(data, ensure_ascii=False, indent=2) + '\n', encoding='utf-8')
    return manifest, data


def run_backend(root=ROOT, artifacts=ARTIFACTS):
    """Run a clean Maven verify, report coverage, and validate the artifact."""
    root = Path(root)
    artifact_dir = Path(artifacts)

    if os.environ.get('PANDORA_MYSQL_TEST') == 'true':
        # V49 requires the same offline preflight used during release.
        # Prepare the disposable database before Spring test contexts start.
        maven(root, 'package', '-DskipTests')
        prepare_database(select_server_jar(root / 'pandora_server/target'), os.environ, root)

    # Maven clean deletes only pandora_server/target.  The generated frontend
    # source resources under pandora_server/src/resources/static stay intact.
    maven(root, 'clean', 'verify')
    run([
        sys.executable,
        str(root / 'scripts/ci/report_coverage.py'),
        '--jacoco', 'pandora_server/target/site/jacoco/jacoco.xml',
        '--output', '.ci-artifacts/backend-coverage.json',
    ], cwd=root)
    jar = select_server_jar(root / 'pandora_server/target')
    manifest, data = write_manifest(jar, root=root, artifacts=artifact_dir)
    print(f'Selected backend artifact: {data["path"]} (sha256={data["sha256"]})')
    print(f'Artifact manifest: {manifest}')
    return jar


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    try:
        run_backend()
    except (OSError, RuntimeError, ValueError, subprocess.CalledProcessError) as exc:
        parser.exit(1, f'Backend check failed: {exc}\n')


if __name__ == '__main__':
    main()
