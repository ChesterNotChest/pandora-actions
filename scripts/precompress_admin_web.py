"""Build deterministic HTTP gzip variants and verify their decoded contents.

This prepares files for packaging; it does not claim that a server negotiates
Content-Encoding correctly. That requires final-image HTTP acceptance.
"""
from __future__ import annotations

import argparse
import gzip
import hashlib
import json
from pathlib import Path
import re
import shutil

MANIFEST = 'admin-web-assets.json'
RUNTIME_MANIFEST = 'admin-web-runtime.json'
RUNTIME_SCHEMA = 1
MIN_BYTES = 16 * 1024
MIME = {
    '.js': 'text/javascript', '.wasm': 'application/wasm',
    '.ttf': 'font/ttf', '.otf': 'font/otf', '.woff2': 'font/woff2', '.html': 'text/html',
    '.json': 'application/json', '.css': 'text/css', '.svg': 'image/svg+xml',
    '.txt': 'text/plain', '.webmanifest': 'application/manifest+json',
}


def sha256(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()


def inside(root: Path, relative: str) -> Path:
    path = root / relative
    if Path(relative).is_absolute() or path.is_symlink():
        raise ValueError(f'Invalid artifact path: {relative}')
    resolved = path.resolve()
    if not resolved.is_relative_to(root):
        raise ValueError(f'Artifact escapes build directory: {relative}')
    return resolved


def _entries_hash(entries: list[dict[str, str]]) -> str:
    return sha256(json.dumps(entries, separators=(',', ':')).encode())


def _version_engine(root: Path) -> dict:
    base = root / 'canvaskit'
    selected = [
        'canvaskit.js', 'canvaskit.wasm',
        'chromium/canvaskit.js', 'chromium/canvaskit.wasm',
    ]
    for relative in selected:
        if not (base / relative).is_file():
            raise ValueError(f'Missing selected CanvasKit file: {relative}')
    entries = [
        {'path': relative, 'sha256': sha256((base / relative).read_bytes())}
        for relative in selected
    ]
    version = _entries_hash(entries)
    destination = base / version
    if destination.exists():
        shutil.rmtree(destination)
    for relative in selected:
        target = destination / relative
        target.parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(base / relative, target)
    # Keep only the selected, content-versioned engine group. Backups,
    # symbols and old compressed variants must not remain runtime artifacts.
    for path in list(base.rglob('*')):
        if path.is_file() and not path.is_relative_to(destination):
            path.unlink()
    for path in sorted(
        (p for p in base.rglob('*') if p.is_dir() and not p.is_relative_to(destination)),
        key=lambda p: len(p.parts), reverse=True,
    ):
        if path != base:
            path.rmdir()
    return {
        'renderer': 'canvaskit',
        'version': version,
        'baseUrl': f'canvaskit/{version}/',
        'files': [
            {'path': f'canvaskit/{version}/{relative}', 'relative': relative,
             'sha256': sha256((destination / relative).read_bytes())}
            for relative in selected
        ],
    }


def _version_code(root: Path) -> dict:
    main = root / 'main.dart.js'
    if not main.is_file():
        raise ValueError('Missing Dart web entrypoint: main.dart.js')
    parts = sorted(p for p in root.glob('*.part.js') if p.is_file())
    names = [p.name for p in [main, *parts]]
    if len(names) != len(set(names)):
        raise ValueError('Duplicate Dart web part filename')
    code_root = root / 'code'
    if code_root.exists():
        shutil.rmtree(code_root)
    code_root.mkdir()
    records = {}
    for path in [main, *parts]:
        data = path.read_bytes()
        checksum = sha256(data)
        target = code_root / checksum / path.name
        target.parent.mkdir(parents=True, exist_ok=True)
        target.write_bytes(data)
        records[path.name] = {
            'original': path.name,
            'path': f'code/{checksum}/{path.name}',
            'sha256': checksum,
            'bytes': len(data),
        }
    for path in [main, *parts]:
        path.unlink()
        for suffix in ('.gz', '.br'):
            Path(str(path) + suffix).unlink(missing_ok=True)
    return {'main': records['main.dart.js'], 'parts': {
        name: record for name, record in records.items() if name != 'main.dart.js'
    }}


def _rewrite_bootstrap(root: Path, engine: dict, code: dict) -> None:
    path = root / 'flutter_bootstrap.js'
    text = path.read_text(encoding='utf-8')
    replacements = [
        (r'canvasKitBaseUrl:\s*"canvaskit/"',
         f'canvasKitBaseUrl: "{engine["baseUrl"]}"'),
        (r'entrypointBaseUrl:\s*"code/"',
         f'entrypointBaseUrl: "code/{code["main"]["sha256"]}/"'),
        (r'const pandoraDeferredParts = \{\};',
         'const pandoraDeferredParts = ' + json.dumps(
             {name: record['path'] for name, record in sorted(code['parts'].items())},
             separators=(',', ':'),
         ) + ';'),
    ]
    for pattern, replacement in replacements:
        text, count = re.subn(pattern, replacement, text)
        if count != 1:
            raise ValueError(f'Bootstrap marker not found exactly once: {pattern}')
    path.write_text(text, encoding='utf-8')


def _runtime_manifest(root: Path, engine: dict, code: dict) -> dict:
    assets: dict[str, dict] = {}

    def add(relative: str, category: str, immutable: bool) -> None:
        if relative in assets:
            return
        path = inside(root, relative)
        if not path.is_file():
            raise ValueError(f'Missing runtime asset: {relative}')
        data = path.read_bytes()
        assets[relative] = {
            'path': relative,
            'url': relative,
            'sha256': sha256(data),
            'bytes': len(data),
            'category': category,
            'immutable': immutable,
        }

    for entry in engine['files']:
        add(entry['path'], 'engine', True)
    add(code['main']['path'], 'code', True)
    for part in code['parts'].values():
        add(part['path'], 'code', True)

    font_manifest_path = root / 'web-fonts.json'
    if not font_manifest_path.is_file():
        raise ValueError('Missing web-fonts.json for runtime manifest')
    font_manifest = json.loads(font_manifest_path.read_text(encoding='utf-8'))
    add(font_manifest['primaryPath'], 'font', True)
    for name in sorted(font_manifest['shards']):
        relative = font_manifest['fallbackBaseUrl'] + name
        if relative != font_manifest['primaryPath']:
            add(relative, 'font', True)

    fonts_path = root / 'assets/FontManifest.json'
    if not fonts_path.is_file():
        raise ValueError('Missing assets/FontManifest.json')
    for family in json.loads(fonts_path.read_text(encoding='utf-8')):
        for font in family['fonts']:
            relative = 'assets/' + font['asset']
            if (root / relative).is_file():
                add(relative, 'icon' if family['family'] in (
                    'MaterialIcons', 'packages/cupertino_icons/CupertinoIcons',
                ) else 'font', False)
    if (root / 'assets/assets/fonts/NotoSansSC-VF.ttf').exists():
        raise ValueError('Full source TTF must not be a runtime asset')

    for relative in ['favicon.png', *(
        f'icons/{p.name}' for p in sorted((root / 'icons').glob('*.png'))
    )]:
        if (root / relative).is_file():
            add(relative, 'image', False)

    for relative, category in [
        ('index.html', 'entry'),
        ('flutter_bootstrap.js', 'bootstrap'),
        ('manifest.json', 'manifest'),
        ('web-fonts.json', 'manifest'),
        ('assets/FontManifest.json', 'manifest'),
        ('assets/AssetManifest.bin', 'manifest'),
    ]:
        if (root / relative).is_file():
            add(relative, category, False)
    for path in sorted((root / 'assets').rglob('*.frag')):
        add(path.relative_to(root).as_posix(), 'other', False)
    for path in sorted((root / 'assets/packages').rglob('*_service_worker.js')):
        add(path.relative_to(root).as_posix(), 'other', False)

    excluded = []
    for path in sorted(root.rglob('*')):
        if not path.is_file():
            continue
        relative = path.relative_to(root).as_posix()
        if relative in assets or relative in (MANIFEST, RUNTIME_MANIFEST):
            continue
        suffix = path.suffix.lower()
        if suffix in {'.gz', '.br'}:
            reason = 'compressed duplicate; variants are tracked separately'
        elif suffix in {'.symbols', '.map'}:
            reason = 'diagnostic artifact'
        elif relative in {
            'flutter_service_worker.js',
            'assets/packages/flutter_local_notifications_web/web/notifications_service_worker.js',
        }:
            reason = 'service worker is not registered'
        elif relative in {
            'flutter.js', 'version.json', '.last_build_id',
            'assets/AssetManifest.bin.json', 'assets/NOTICES',
        }:
            reason = 'not a runtime resource'
        elif relative.startswith('canvaskit/'):
            reason = 'unused engine variant'
        else:
            raise ValueError(f'Unclassified runtime artifact: {relative}')
        excluded.append({'path': relative, 'reason': reason})

    assets_list = [assets[key] for key in sorted(assets)]
    return {
        'schemaVersion': RUNTIME_SCHEMA,
        'engine': engine,
        'code': code,
        'assets': assets_list,
        'excluded': excluded,
    }


def version_runtime_assets(directory: Path) -> dict:
    """Version engine/code, rewrite bootstrap, and write the closed runtime manifest."""
    root = directory.resolve(strict=True)
    for name in (MANIFEST, RUNTIME_MANIFEST):
        (root / name).unlink(missing_ok=True)
    for path in list(root.rglob('*')):
        if path.is_file() and path.suffix.lower() in {'.gz', '.br'}:
            path.unlink()
    engine = _version_engine(root)
    code = _version_code(root)
    _rewrite_bootstrap(root, engine, code)
    manifest = _runtime_manifest(root, engine, code)
    inside(root, RUNTIME_MANIFEST).write_text(
        json.dumps(manifest, ensure_ascii=False, indent=2) + '\n', encoding='utf-8',
    )
    verify_runtime_assets(root)
    return manifest


def verify_runtime_assets(directory: Path) -> dict:
    root = directory.resolve(strict=True)
    manifest = json.loads(inside(root, RUNTIME_MANIFEST).read_text(encoding='utf-8'))
    if manifest.get('schemaVersion') != RUNTIME_SCHEMA:
        raise ValueError('Unrecognized runtime manifest')
    engine = manifest.get('engine')
    code = manifest.get('code')
    if not isinstance(engine, dict) or not isinstance(code, dict):
        raise ValueError('Runtime manifest lacks engine/code metadata')
    entries = engine.get('files')
    if not isinstance(entries, list):
        raise ValueError('Runtime manifest lacks engine files')
    if _entries_hash([
        {'path': entry['relative'], 'sha256': entry['sha256']} for entry in entries
    ]) != engine.get('version'):
        raise ValueError('Engine group hash differs')
    main = code.get('main')
    if not isinstance(main, dict):
        raise ValueError('Runtime manifest lacks code main')
    for record in [main, *code.get('parts', {}).values()]:
        path = inside(root, record['path'])
        if not path.is_file():
            raise ValueError(f'Missing code resource: {record["path"]}')
        if sha256(path.read_bytes()) != record['sha256']:
            raise ValueError(f'Code resource differs: {record["path"]}')
    seen = set()
    for entry in manifest.get('assets', []):
        relative = entry['path']
        if relative in seen:
            raise ValueError(f'Duplicate runtime asset: {relative}')
        seen.add(relative)
        path = inside(root, relative)
        if not path.is_file():
            raise ValueError(f'Missing runtime asset: {relative}')
        data = path.read_bytes()
        if len(data) != entry['bytes'] or sha256(data) != entry['sha256']:
            raise ValueError(f'Runtime asset differs: {relative}')
        if path.suffix.lower() in {'.gz', '.br', '.symbols', '.map'}:
            raise ValueError(f'Diagnostic/compressed asset listed: {relative}')
    for entry in manifest.get('excluded', []):
        if entry['path'] in seen:
            raise ValueError(f'Excluded path is also a runtime asset: {entry["path"]}')
    return manifest


def prepare(directory: Path) -> dict:
    root = directory.resolve(strict=True)
    if not (root / 'index.html').is_file():
        raise ValueError('Missing Web entrypoint: index.html')
    files = []
    for path in sorted(root.rglob('*')):
        if path.is_symlink():
            raise ValueError(f'Symlink is not a release resource: {path}')
        if not path.is_file() or path.name == MANIFEST or path.suffix in {'.gz', '.br'}:
            continue
        relative = path.relative_to(root).as_posix()
        source = path.read_bytes()
        entry = {
            'path': relative, 'mime': MIME.get(path.suffix, 'application/octet-stream'),
            'bytes': len(source), 'sha256': sha256(source), 'variants': {},
        }
        if path.suffix in MIME and path.suffix != '.woff2' and len(source) >= MIN_BYTES:
            target = inside(root, relative + '.gz')
            encoded = gzip.compress(source, compresslevel=9, mtime=0)
            if len(encoded) < len(source):
                if gzip.decompress(encoded) != source:
                    raise ValueError(f'Compression round-trip failed: {relative}')
                target.write_bytes(encoded)
                entry['variants']['gzip'] = {
                    'path': relative + '.gz', 'bytes': len(encoded),
                    'sha256': sha256(encoded), 'decodedSha256': sha256(source),
                }
            else:
                target.unlink(missing_ok=True)
        else:
            # An incremental build may shrink a previously compressed file.
            # Its old gzip must not survive with unrelated bytes.
            inside(root, relative + '.gz').unlink(missing_ok=True)
        files.append(entry)
    manifest = {'schemaVersion': 1, 'minimumBytes': MIN_BYTES, 'files': files}
    inside(root, MANIFEST).write_text(
        json.dumps(manifest, ensure_ascii=False, indent=2) + '\n', encoding='utf-8',
    )
    verify(root)
    return manifest


def verify(directory: Path) -> dict:
    root = directory.resolve(strict=True)
    manifest = json.loads(inside(root, MANIFEST).read_text(encoding='utf-8'))
    if manifest.get('schemaVersion') != 1 or manifest.get('minimumBytes') != MIN_BYTES:
        raise ValueError('Unrecognized asset manifest')
    listed = set()
    variants = set()
    for entry in manifest['files']:
        relative = entry['path']
        if relative in listed:
            raise ValueError(f'Duplicate asset: {relative}')
        listed.add(relative)
        source = inside(root, relative).read_bytes()
        if entry['mime'] != MIME.get(Path(relative).suffix, 'application/octet-stream'):
            raise ValueError(f'Mismatched MIME type: {relative}')
        if len(source) != entry['bytes'] or sha256(source) != entry['sha256']:
            raise ValueError(f'Source differs from manifest: {relative}')
        variant = entry['variants'].get('gzip')
        if variant:
            if variant['path'] != relative + '.gz':
                raise ValueError(f'Mismatched gzip resource: {relative}')
            encoded = inside(root, variant['path']).read_bytes()
            variants.add(variant['path'])
            if len(encoded) >= len(source):
                raise ValueError(f'Gzip variant has no transfer benefit: {relative}')
            if len(encoded) != variant['bytes'] or sha256(encoded) != variant['sha256']:
                raise ValueError(f'Encoded resource differs from manifest: {relative}')
            if gzip.decompress(encoded) != source or variant['decodedSha256'] != sha256(source):
                raise ValueError(f'Decoded resource differs from source: {relative}')
        elif Path(relative).suffix in MIME and Path(relative).suffix != '.woff2' and len(source) >= MIN_BYTES:
            if len(gzip.compress(source, compresslevel=9, mtime=0)) < len(source):
                raise ValueError(f'Missing beneficial gzip variant: {relative}')
    actual = {
        path.relative_to(root).as_posix() for path in root.rglob('*')
        if path.is_file() and path.name != MANIFEST and path.suffix not in {'.gz', '.br'}
    }
    if actual != listed:
        raise ValueError('Asset inventory differs from manifest')
    actual_variants = {
        path.relative_to(root).as_posix() for path in root.rglob('*')
        if path.is_file() and path.suffix in {'.gz', '.br'}
    }
    if actual_variants != variants:
        raise ValueError('Variant inventory differs from manifest')
    return manifest


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--web-dir', type=Path, required=True)
    parser.add_argument('--check', action='store_true', help='Verify without writing files')
    parser.add_argument(
        '--version', action='store_true',
        help='Version CanvasKit/code, rewrite bootstrap, then write the runtime manifest',
    )
    args = parser.parse_args()
    if args.version:
        if args.check:
            parser.error('--version cannot be combined with --check')
        version_runtime_assets(args.web_dir)
    manifest = verify(args.web_dir) if args.check else prepare(args.web_dir)
    compressed = sum(bool(entry['variants']) for entry in manifest['files'])
    print(f"Verified {len(manifest['files'])} original resources; {compressed} gzip variants")


if __name__ == '__main__':
    main()
