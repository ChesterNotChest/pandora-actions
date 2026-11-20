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

MANIFEST = 'admin-web-assets.json'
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
    args = parser.parse_args()
    manifest = verify(args.web_dir) if args.check else prepare(args.web_dir)
    compressed = sum(bool(entry['variants']) for entry in manifest['files'])
    print(f"Verified {len(manifest['files'])} original resources; {compressed} gzip variants")


if __name__ == '__main__':
    main()
