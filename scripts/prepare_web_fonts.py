"""Subset the bundled font using the selected Flutter SDK's fallback map.

No SDK patches or remote font downloads. The engine still chooses and loads
fallbacks; every possible candidate is served with glyphs from our own font.
Install scripts/web-font-requirements.txt before a Web release build.
"""
from __future__ import annotations

import argparse
import bisect
from concurrent.futures import ProcessPoolExecutor
import hashlib
import json
import os
from pathlib import Path, PurePosixPath
import re
import shutil
import tempfile

from fontTools import subset
from fontTools.ttLib import TTFont

ROOT = Path(__file__).resolve().parents[1]
SOURCE = ROOT / 'pandora_actions/assets/fonts/NotoSansSC-VF.ttf'
PRIMARY = 'assets/assets/fonts/NotoSansSC-VF.ttf'
MANIFEST = 'web-fonts.json'
MAX_PRIMARY = 4 * 1024 * 1024
PRIMARY_NAME = 'NotoSansSC.woff2'
# FreeType's CJK auto-hinter derives stem widths/blue zones from these glyphs.
# Keep them in every face so subsetting does not change rasterized strokes.
# The checked-in data records the upstream files and their content digests;
# release builds never fetch it from the network.
HINTING_REFERENCES = frozenset(json.loads(
    (Path(__file__).with_name('web-font-hinting.json')).read_text(encoding='utf-8')
)['codepoints'])


def digest(data):
    return hashlib.sha256(data).hexdigest()


def packed(source, name):
    match = re.search(r'const String ' + name + r'\s*=\s*(.*?);', source, re.S)
    if not match:
        raise ValueError(f'Unsupported Flutter mapping: missing {name}')
    value = re.sub(r'//[^\n]*', '', match[1])
    strings = re.findall(r"'([^'\\]*)'", value)
    if re.sub(r"'[^'\\]*'", '', value).strip():
        raise ValueError(f'Unsupported Flutter mapping: invalid {name}')
    return ''.join(strings)


def decode_mapping(source):
    """Mirror the SDK's noto_font_encoding and _UnicodePropertyLookup format."""
    urls = re.findall(r"NotoFont\(\s*'[^']+'\s*,\s*'([^']+)'\s*,?\s*\)", source)
    if not urls or len(urls) != source.count('  NotoFont('):
        raise ValueError('Unsupported Flutter font list')
    for url in urls:
        path = PurePosixPath(url)
        if path.is_absolute() or '..' in path.parts or not re.fullmatch(r'[\w/.-]+\.woff2', url):
            raise ValueError('Unsafe Flutter font URL')
    sets = []
    for encoded in packed(source, 'encodedFontSets').split(','):
        indices, prefix, previous = [], 0, -1
        for char in encoded:
            if '0' <= char <= '9':
                prefix = prefix * 10 + ord(char) - 48
            elif 'a' <= char <= 'z':
                previous += prefix * 26 + ord(char) - 97 + 1
                if previous >= len(urls):
                    raise ValueError('Flutter font index out of bounds')
                indices.append(previous)
                prefix = 0
            else:
                raise ValueError('Invalid Flutter font-set encoding')
        if encoded and encoded[-1].isdigit():
            raise ValueError('Truncated Flutter font-set encoding')
        sets.append(indices)
    ranges, start, prefix, size = [], 0, 0, 1
    for char in packed(source, 'encodedFontSetRanges'):
        if '0' <= char <= '9':
            prefix = prefix * 10 + ord(char) - 48
        elif 'a' <= char <= 'z':
            size = prefix * 26 + ord(char) - 97 + 2
            prefix = 0
        elif 'A' <= char <= 'Z':
            index = prefix * 26 + ord(char) - 65
            if index >= len(sets):
                raise ValueError('Flutter component index out of bounds')
            ranges.append((start, start + size, sets[index]))
            start, prefix, size = start + size, 0, 1
        else:
            raise ValueError('Invalid Flutter range encoding')
    if start != 0x110000 or prefix or size != 1:
        raise ValueError('Incomplete Flutter Unicode ranges')
    return urls, ranges


def read_mapping(sdk):
    engine = sdk / 'bin/cache/flutter_web_sdk/lib/_engine/engine'
    # Fail closed if the encoding constants change in a future SDK.
    constants = (engine / 'noto_font_encoding.dart').read_text(encoding='utf-8')
    expected = {'kMaxCodePoint': '0x10ffff', 'kPrefixDigit0': '48', 'kPrefixRadix': '10',
                'kFontIndexDigit0': '65+32', 'kFontIndexRadix': '26',
                'kRangeSizeDigit0': '65+32', 'kRangeSizeRadix': '26',
                'kRangeValueDigit0': '65', 'kRangeValueRadix': '26'}
    for name, value in expected.items():
        match = re.search(r'const int ' + name + r'\s*=\s*([^;]+);', constants)
        if not match or re.sub(r'\s+', '', match[1]).lower() != value:
            raise ValueError(f'Unsupported Flutter encoding constant: {name}')
    return decode_mapping((engine / 'font_fallback_data.dart').read_text(encoding='utf-8'))


def axes(font):
    return [(a.axisTag, a.minValue, a.defaultValue, a.maxValue) for a in font['fvar'].axes]


def primary_codepoints(cmap, lib):
    fixed = set(map(ord, ''.join(p.read_text(encoding='utf-8') for p in lib.rglob('*.dart'))))
    def cjk(cp):
        return 0x3400 <= cp <= 0x9fff or 0xf900 <= cp <= 0xfaff or 0x20000 <= cp <= 0x323af
    return {cp for cp in cmap if not cjk(cp) or cp in fixed or cp in HINTING_REFERENCES}


def allocation(cmap, primary, mapping):
    urls, ranges = mapping
    starts = [r[0] for r in ranges]
    required = {}
    primary = set(primary)
    for cp in sorted(set(cmap) - primary):
        candidates = ranges[bisect.bisect_right(starts, cp) - 1][2]
        if not candidates:
            primary.add(cp)
        for index in candidates:
            required.setdefault(urls[index], set()).add(cp)
    return primary, required


def subset_font(job):
    source, codepoints, target, flavor = job
    target = Path(target)
    target.parent.mkdir(parents=True, exist_ok=True)
    font = TTFont(source, recalcTimestamp=False)
    options = subset.Options()
    options.recalc_timestamp = False
    cutter = subset.Subsetter(options=options)
    cutter.populate(unicodes=codepoints)
    cutter.subset(font)
    font.flavor = flavor
    temporary = target.with_suffix('.tmp')
    font.save(temporary)
    font.close()
    os.replace(temporary, target)
    return str(target)


def tree_version(entries):
    return digest(json.dumps(entries, sort_keys=True, separators=(',', ':')).encode())


def validate_fonts(source, primary_path, shard_root, required):
    with TTFont(source) as font:
        original, original_axes = set(font.getBestCmap()), axes(font)
    references = original & HINTING_REFERENCES
    with TTFont(primary_path) as font:
        primary = set(font.getBestCmap())
        if axes(font) != original_axes:
            raise ValueError('Primary font weight axes changed')
        if not references <= primary:
            raise ValueError('Primary font missing hinting references')
    if primary_path.stat().st_size > MAX_PRIMARY:
        raise ValueError('Primary font exceeds 4 MiB')
    union = set(primary)
    for url, expected in required.items():
        path = shard_root / url
        if not path.is_file():
            raise ValueError(f'Missing font shard: {url}')
        with TTFont(path) as font:
            actual = set(font.getBestCmap())
            if not references <= actual:
                raise ValueError(f'Candidate missing hinting references: {url}')
            if not set(expected) <= actual | primary:
                raise ValueError(f'Candidate missing mapped glyphs: {url}')
            if axes(font) != original_axes:
                raise ValueError(f'Shard weight axes changed: {url}')
            union.update(actual)
    if union != original:
        raise ValueError('Font character coverage changed')


def verify(web, sdk, source=SOURCE):
    manifest = json.loads((web / MANIFEST).read_text(encoding='utf-8'))
    with TTFont(source) as font:
        cmap = set(font.getBestCmap())
    entries = manifest['shards']
    version = tree_version(entries)
    prefix = f'assets/fonts/web-{version}/'
    if manifest['fallbackBaseUrl'] != prefix or manifest['primaryPath'] != prefix + PRIMARY_NAME:
        raise ValueError('Font content version differs')
    with TTFont(web / manifest['primaryPath']) as font:
        primary = set(font.getBestCmap())
    primary_expected, required = allocation(cmap, primary_codepoints(cmap, ROOT / 'pandora_actions/lib'), read_mapping(sdk))
    if primary != primary_expected:
        raise ValueError('Primary font character mapping differs')
    if manifest['sourceSha256'] != digest(source.read_bytes()):
        raise ValueError('Source font changed')
    if set(entries) != set(required) | {PRIMARY_NAME}:
        raise ValueError('Shard manifest differs from SDK candidates')
    for url, checksum in entries.items():
        path = web / prefix / url
        if not path.is_file() or digest(path.read_bytes()) != checksum:
            raise ValueError(f'Missing or changed shard: {url}')
    validate_fonts(source, web / manifest['primaryPath'], web / prefix, required)
    bootstrap = (web / 'flutter_bootstrap.js').read_text(encoding='utf-8')
    if f'fontFallbackBaseUrl: "{prefix}"' not in bootstrap:
        raise ValueError('Bootstrap does not reference current font version')
    if not re.search(r'config:\s*pandoraWebConfig', bootstrap) or 'initializeEngine(pandoraWebConfig)' not in bootstrap:
        raise ValueError('Loader and engine must share the local font configuration')
    fonts = json.loads((web / 'assets/FontManifest.json').read_text(encoding='utf-8'))
    declared = [f['asset'] for family in fonts if family['family'] == 'NotoSansSC' for f in family['fonts']]
    if declared != [manifest['primaryPath'].removeprefix('assets/')]:
        raise ValueError('FontManifest must preload only the current primary font')
    if (web / PRIMARY).exists():
        raise ValueError('Full source font must not remain in Web release')
    return manifest


def prepare(web, sdk, source=SOURCE, jobs=4):
    with TTFont(source) as font:
        cmap = set(font.getBestCmap())
    primary, required = allocation(cmap, primary_codepoints(cmap, ROOT / 'pandora_actions/lib'), read_mapping(sdk))
    cache = ROOT / '.cache/web-fonts'
    cache.mkdir(parents=True, exist_ok=True)
    source_hash = digest(source.read_bytes())
    tasks, cached, queued = [], {}, set()
    for url, points in [('primary', primary), *sorted(required.items())]:
        points = set(points) | (cmap & HINTING_REFERENCES)
        key = digest((source_hash + json.dumps(sorted(points)) + 'woff2').encode())
        target = cache / key
        cached[url] = target
        if not target.is_file() and key not in queued:
            tasks.append((str(source), sorted(points), str(target), 'woff2'))
            queued.add(key)
    print(f'Generating {len(required)} lazy font candidates ({len(tasks)} uncached)', flush=True)
    if jobs == 1:
        for i, job in enumerate(tasks, 1):
            subset_font(job)
            if i % 25 == 0:
                print(f'Font subsets: {i}/{len(tasks)}', flush=True)
    else:
        with ProcessPoolExecutor(max_workers=jobs) as pool:
            for i, _ in enumerate(pool.map(subset_font, tasks), 1):
                if i % 25 == 0:
                    print(f'Font subsets: {i}/{len(tasks)}', flush=True)
    with tempfile.TemporaryDirectory(prefix='web-fonts-') as temporary:
        staged = Path(temporary)
        shutil.copyfile(cached['primary'], staged / PRIMARY_NAME)
        entries = {PRIMARY_NAME: digest(cached['primary'].read_bytes())}
        for url in required:
            target = staged / url
            target.parent.mkdir(parents=True, exist_ok=True)
            shutil.copyfile(cached[url], target)
            entries[url] = digest(target.read_bytes())
        validate_fonts(source, cached['primary'], staged, required)
        prefix = f'assets/fonts/web-{tree_version(entries)}/'
        destination = web / prefix
        destination.mkdir(parents=True, exist_ok=True)
        shutil.copytree(staged, destination, dirs_exist_ok=True)
    (web / PRIMARY).unlink(missing_ok=True)
    # Old precompression belongs to the old full font and must never survive.
    for suffix in ('.gz', '.br'):
        Path(str(web / PRIMARY) + suffix).unlink(missing_ok=True)
    bootstrap_path = web / 'flutter_bootstrap.js'
    bootstrap = bootstrap_path.read_text(encoding='utf-8')
    marker = 'fontFallbackBaseUrl: "assets/fonts/"'
    if bootstrap.count(marker) != 1:
        raise ValueError('Expected exactly one local font fallback bootstrap marker')
    bootstrap = bootstrap.replace(marker, f'fontFallbackBaseUrl: "{prefix}"')
    bootstrap_path.write_text(bootstrap, encoding='utf-8')
    fonts_path = web / 'assets/FontManifest.json'
    fonts = json.loads(fonts_path.read_text(encoding='utf-8'))
    families = [family for family in fonts if family['family'] == 'NotoSansSC']
    if len(families) != 1:
        raise ValueError('Expected exactly one NotoSansSC FontManifest entry')
    families[0]['fonts'] = [{'asset': (prefix + PRIMARY_NAME).removeprefix('assets/')}]
    fonts_path.write_text(json.dumps(fonts), encoding='utf-8')
    manifest = {'sourceSha256': source_hash, 'fallbackBaseUrl': prefix,
                'primaryPath': prefix + PRIMARY_NAME,
                'primaryBytes': cached['primary'].stat().st_size, 'shards': entries}
    (web / MANIFEST).write_text(json.dumps(manifest, indent=2) + '\n', encoding='utf-8')
    verify(web, sdk, source)
    # This build-owned namespace may contain an older tree after incremental
    # Flutter builds. Keep only the tree referenced by the verified manifests.
    for previous in (web / 'assets/fonts').iterdir():
        if re.fullmatch(r'web-[0-9a-f]{64}', previous.name) and previous != web / prefix:
            if previous.is_symlink() or not previous.resolve().is_relative_to(web.resolve()):
                raise ValueError(f'Unsafe obsolete font tree: {previous}')
            if previous.is_dir():
                shutil.rmtree(previous)
    print(f'Primary font: {manifest["primaryBytes"]:,} bytes; full source: {source.stat().st_size:,}', flush=True)
    return manifest


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--web-dir', type=Path, required=True)
    parser.add_argument('--flutter-sdk', type=Path)
    parser.add_argument('--flutter-bin', default='flutter')
    parser.add_argument('--check', action='store_true')
    parser.add_argument('--jobs', type=int, default=4)
    args = parser.parse_args()
    sdk = args.flutter_sdk
    if sdk is None:
        flutter = shutil.which(args.flutter_bin)
        if flutter is None and Path(args.flutter_bin).is_file():
            flutter = args.flutter_bin
        if not flutter:
            parser.error('Flutter SDK is required on PATH or via --flutter-sdk')
        sdk = Path(flutter).resolve().parent.parent
    try:
        if args.check:
            verify(args.web_dir.resolve(), sdk.resolve())
        else:
            prepare(args.web_dir.resolve(), sdk.resolve(), jobs=args.jobs)
    except (ValueError, OSError, KeyError) as error:
        parser.exit(1, f'Web font preparation failed: {error}\n')


if __name__ == '__main__':
    main()
