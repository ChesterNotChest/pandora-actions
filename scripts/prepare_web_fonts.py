"""Prepare the Web font: small login set plus disjoint full-coverage shards.

The login first screen only declares a small subset built from an explicit
allowlist of login/preparation copy. A single Web registrar later downloads the
canonical full shards and registers every family fallback; SDK candidate URLs
are mapped onto those canonical shards instead of producing hundreds of
overlapping files. No network font is ever downloaded.

Install scripts/web-font-requirements.txt before a Web release build.
"""
from __future__ import annotations

import argparse
import bisect
import gzip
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
PRIMARY_NAME = 'NotoSansSC.woff2'
PRIMARY_FAMILY = 'NotoSansSC'
MAX_PRIMARY = 512 * 1024
MAX_FULL_SHARDS = 10 * 1024 * 1024
MAX_FONT_TOTAL = 16 * 1024 * 1024
SHARD_COUNT = 16
SCHEMA_VERSION = 2

# Explicit allowlist of copy visible on the admin login and preparation
# surfaces. Comments, keys, field-only branches and developer diagnostics are
# deliberately absent: adding those must not grow the initial font.
INITIAL_COPY_FILES = (
    'pandora_actions/lib/core/auth/login/shared_login_page.dart',
    'pandora_actions/lib/core/auth/auth_session_controller.dart',
    'pandora_actions/lib/core/errors/app_failure.dart',
    'pandora_actions/lib/admin/shell/admin_login_gate.dart',
    'pandora_actions/lib/admin/shell/admin_session.dart',
)
OPTIONAL_COPY_FILES = (
    'pandora_actions/lib/admin/loading/admin_workspace_preparation_gate.dart',
)
INITIAL_VISIBLE_TEXT = (
    'Pandora Actions · 管理后台',
    '管理端登录',
    '正在确认管理端登录…',
    '请使用管理端账号登录。',
    '管理端登录暂不可用，请稍后重试。',
    '管理端登录未被接受，请重新登录。',
    '管理端会话已失效，请重新登录。',
    '无法登录管理端，请稍后重试。',
    '账号',
    '密码',
    '登录',
    '显示',
    '隐藏',
    '显示密码',
    '隐藏密码',
    '请输入账号',
    '请输入密码',
    '当前已登录：',
    '可切换账号重新登录。',
    '注意：',
    '登录暂时不可用，请稍后重试。',
    '登录状态已过期，请重新登录。',
    '正在恢复登录状态，请稍候再试。',
    '登录请求正在处理中，请稍候。',
    '登录未成功，请重试。',
    '当前未登录。',
    '会话状态已更新，已忽略旧的校验结果。',
    '登录已被更新的操作取代，请重试。',
    '本机登录状态保存失败，重启后需要重新登录。',
    '请重新登录。',
    '没有管理端登录资格。',
    '暂时无法确认管理端登录资格，请稍后重试。',
    '提交的内容未通过校验。',
    '服务暂时不可用，请稍后重试。',
    '网络不可达，请检查连接后重试。',
    '请求超时，请稍后重试。',
    '登录状态已失效，请重新登录。',
    '当前账号没有执行该操作的权限。',
    '请求的内容不存在。',
    '数据已被其他操作修改，请刷新后重试。',
    '操作过于频繁，请稍后再试。',
    '服务端处理失败，请稍后重试。',
    '操作已取消。',
    '服务返回的数据无法识别，请联系管理员。',
    '无法保存或读取本机登录状态，请稍后重试。',
    '操作正在处理中，请稍候。',
    '操作失败，请重试。',
)
# The preparation gate is delivered by the later workspace-gate task. These
# literals are validated once that file exists; including them now keeps the
# known gate copy in the initial set without scanning hidden pages.
PREPARATION_GATE_TEXT = ('正在准备工作区',)
INITIAL_SYMBOLS = '，。！？：；、（）【】《》“”‘’…—·'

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


def dart_string_literals(source):
    """Return decoded Dart string literals; comments and interpolations skipped."""
    literals = []
    index, length = 0, len(source)
    while index < length:
        char = source[index]
        if source.startswith('//', index):
            newline = source.find('\n', index)
            index = length if newline < 0 else newline + 1
            continue
        if source.startswith('/*', index):
            end = source.find('*/', index + 2)
            index = length if end < 0 else end + 2
            continue
        raw = char == 'r' and index + 1 < length and source[index + 1] in "'\""
        if char in "'\"" or raw:
            quote_index = index + 1 if raw else index
            quote = source[quote_index]
            triple = source.startswith(quote * 3, quote_index)
            cursor = quote_index + (3 if triple else 1)
            buffer = []
            while cursor < length:
                if triple and source.startswith(quote * 3, cursor):
                    cursor += 3
                    break
                if not triple and source[cursor] == quote:
                    cursor += 1
                    break
                if not raw and source[cursor] == '\\':
                    value, cursor = _decode_escape(source, cursor)
                    buffer.append(value)
                    continue
                if not raw and source[cursor] == '$':
                    cursor = _skip_interpolation(source, cursor + 1)
                    continue
                buffer.append(source[cursor])
                cursor += 1
            literals.append(''.join(buffer))
            index = cursor
            continue
        index += 1
    return literals


def _decode_escape(source, index):
    cursor = index + 1
    if cursor >= len(source):
        return '', cursor
    char = source[cursor]
    simple = {'n': '\n', 'r': '\r', 't': '\t', 'b': '\b', 'f': '\f', 'v': '\v',
              '\\': '\\', "'": "'", '"': '"', '$': '$'}
    if char in simple:
        return simple[char], cursor + 1
    if char == 'u':
        if cursor + 1 < len(source) and source[cursor + 1] == '{':
            end = source.find('}', cursor + 2)
            if end < 0:
                raise ValueError('Unterminated Dart unicode escape')
            return chr(int(source[cursor + 2:end], 16)), end + 1
        return chr(int(source[cursor + 1:cursor + 5], 16)), cursor + 5
    return char, cursor + 1


def _skip_interpolation(source, index):
    if index >= len(source):
        return index
    if source[index] == '{':
        depth, cursor = 1, index + 1
        while cursor < len(source) and depth:
            if source[cursor] == "'":
                cursor = _skip_quoted(source, cursor, "'")
                continue
            if source[cursor] == '"':
                cursor = _skip_quoted(source, cursor, '"')
                continue
            if source[cursor] == '{':
                depth += 1
            elif source[cursor] == '}':
                depth -= 1
            cursor += 1
        return cursor
    while index < len(source) and (source[index].isalnum() or source[index] == '_'):
        index += 1
    return index


def _skip_quoted(source, index, quote):
    cursor = index + 1
    while cursor < len(source):
        if source[cursor] == '\\':
            cursor += 2
        elif source[cursor] == quote:
            return cursor + 1
        else:
            cursor += 1
    return cursor


def _copy_literals(path):
    if not path.is_file():
        raise ValueError(f'Missing login/preparation source: {path}')
    return '\n'.join(dart_string_literals(path.read_text(encoding='utf-8')))


def initial_codepoints(cmap, text_root=ROOT):
    """Return the login/preparation subset codepoints from the explicit allowlist."""
    literals = '\n'.join(_copy_literals(text_root / relative) for relative in INITIAL_COPY_FILES)
    for text in INITIAL_VISIBLE_TEXT:
        if text not in literals:
            raise ValueError(f'Missing login copy from allowlist: {text}')
    gate = text_root / OPTIONAL_COPY_FILES[0]
    if gate.is_file():
        gate_text = _copy_literals(gate)
        for text in PREPARATION_GATE_TEXT:
            if text not in gate_text:
                raise ValueError(f'Missing preparation copy from allowlist: {text}')
    chars = ''.join(INITIAL_VISIBLE_TEXT) + ''.join(PREPARATION_GATE_TEXT) + INITIAL_SYMBOLS
    codepoints = {ord(char) for char in chars} | set(range(0x20, 0x7F))
    missing = codepoints - set(cmap)
    if missing:
        raise ValueError(
            'Login copy is not covered by the source font: '
            + ', '.join(f'U+{cp:04X}' for cp in sorted(missing)[:10]))
    return codepoints


def ranges_of(codepoints):
    result, start, previous = [], None, None
    for cp in sorted(codepoints):
        if start is None:
            start = previous = cp
        elif cp == previous + 1:
            previous = cp
        else:
            result.append([start, previous])
            start = previous = cp
    if start is not None:
        result.append([start, previous])
    return result


def partition(cmap, primary, count=SHARD_COUNT):
    remaining = sorted(set(cmap) - set(primary))
    count = min(count, len(remaining))
    if count == 0:
        return []
    base, extra = divmod(len(remaining), count)
    chunks, start = [], 0
    for index in range(count):
        size = base + (1 if index < extra else 0)
        chunks.append(remaining[start:start + size])
        start += size
    return chunks


def shard_name(index):
    return f'shards/full-{index:02d}.woff2'


def shard_family(index):
    return f'{PRIMARY_FAMILY}-web-{index + 1:02d}'


def allocation(cmap, primary):
    """Assign every non-initial source codepoint to exactly one canonical shard."""
    expected, assignment = {}, {}
    for index, chunk in enumerate(partition(cmap, primary)):
        name = shard_name(index)
        expected[name] = set(chunk) | (set(cmap) & HINTING_REFERENCES)
        for cp in chunk:
            assignment[cp] = name
    return expected, assignment


def candidate_shards(cmap, primary, assignment, mapping):
    """Map each SDK candidate URL to the canonical shards covering its codepoints."""
    urls, ranges = mapping
    starts = [entry[0] for entry in ranges]
    result = {}
    for cp in sorted(set(cmap) - set(primary)):
        candidates = ranges[bisect.bisect_right(starts, cp) - 1][2]
        for index in candidates:
            result.setdefault(urls[index], set()).add(assignment[cp])
    return {url: sorted(names) for url, names in sorted(result.items())}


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


def encoded_sizes(path):
    data = path.read_bytes()
    return {'identity': len(data), 'gzip': len(gzip.compress(data, 9, mtime=0))}


def manifest_font_assets(web):
    fonts = json.loads((web / 'assets/FontManifest.json').read_text(encoding='utf-8'))
    result = []
    for family in fonts:
        for font in family['fonts']:
            path = web / 'assets' / font['asset']
            if not path.is_file():
                raise ValueError(f'FontManifest asset missing: {font["asset"]}')
            result.append(path)
    return result


def measure_budgets(web, primary_path, shard_paths):
    primary = encoded_sizes(primary_path)
    shards = {path: encoded_sizes(web / path) for path in shard_paths}
    initial_assets = manifest_font_assets(web)
    initial_identity = sum(path.stat().st_size for path in initial_assets)
    initial_encoded = 0
    for path in initial_assets:
        size = encoded_sizes(path)
        initial_encoded += min(size['identity'], size['gzip'])
    full_identity = sum(size['identity'] for size in shards.values())
    total_identity = primary['identity'] + full_identity
    if initial_identity > MAX_PRIMARY or initial_encoded > MAX_PRIMARY:
        raise ValueError(
            f'Initial font families exceed 512 KiB: identity={initial_identity:,} '
            f'encoded={initial_encoded:,}')
    if full_identity > MAX_FULL_SHARDS:
        raise ValueError(f'Full font shards exceed budget: {full_identity:,} bytes')
    if total_identity > MAX_FONT_TOTAL:
        raise ValueError(f'Total font bytes exceed budget: {total_identity:,} bytes')
    return {
        'initialIdentityBytes': initial_identity,
        'initialEncodedBytes': initial_encoded,
        'primaryIdentityBytes': primary['identity'],
        'primaryGzipBytes': primary['gzip'],
        'fullShardIdentityBytes': full_identity,
        'fullShardGzipBytes': sum(size['gzip'] for size in shards.values()),
        'fontTotalIdentityBytes': total_identity,
    }


def validate_fonts(source, primary_path, shard_root, expected_primary, expected_shards):
    with TTFont(source) as font:
        original, original_axes = set(font.getBestCmap()), axes(font)
    references = original & HINTING_REFERENCES
    with TTFont(primary_path) as font:
        primary = set(font.getBestCmap())
        if axes(font) != original_axes:
            raise ValueError('Primary font weight axes changed')
        if primary != expected_primary:
            raise ValueError('Primary font character mapping differs')
        if not references <= primary:
            raise ValueError('Primary font missing hinting references')
    union = set(primary)
    non_hinting_union = set(primary) - references
    for name, expected in expected_shards.items():
        path = shard_root / name
        if not path.is_file():
            raise ValueError(f'Missing font shard: {name}')
        with TTFont(path) as font:
            actual = set(font.getBestCmap())
            if actual != expected:
                raise ValueError(f'Font shard character mapping differs: {name}')
            if not references <= actual:
                raise ValueError(f'Shard missing hinting references: {name}')
            if axes(font) != original_axes:
                raise ValueError(f'Shard weight axes changed: {name}')
        overlap = non_hinting_union & (actual - references)
        if overlap:
            raise ValueError(f'Source characters overlap between shards: {name}')
        non_hinting_union.update(actual - references)
        union.update(actual)
    if union != original:
        raise ValueError('Font character coverage changed')


def verify(web, sdk, source=SOURCE, initial=None):
    manifest = json.loads((web / MANIFEST).read_text(encoding='utf-8'))
    if manifest.get('schemaVersion') != SCHEMA_VERSION:
        raise ValueError('Unsupported web font manifest schema')
    with TTFont(source) as font:
        cmap = set(font.getBestCmap())
        original_axes = axes(font)
    if initial is None:
        initial = initial_codepoints(cmap)
    expected_shards, assignment = allocation(cmap, initial)
    expected_primary = set(initial) | (cmap & HINTING_REFERENCES)
    entries = manifest['shards']
    version = tree_version(entries)
    prefix = f'assets/fonts/web-{version}/'
    if manifest['fallbackBaseUrl'] != prefix or manifest['primaryPath'] != prefix + PRIMARY_NAME:
        raise ValueError('Font content version differs')
    if manifest.get('primaryFamily') != PRIMARY_FAMILY:
        raise ValueError('Unexpected primary font family')
    if set(entries) != set(expected_shards) | {PRIMARY_NAME}:
        raise ValueError('Shard manifest differs from canonical shards')
    if set(manifest.get('shardFamilies', {})) != set(expected_shards):
        raise ValueError('Shard family manifest differs')
    if set(manifest.get('shardRanges', {})) != set(expected_shards) | {PRIMARY_NAME}:
        raise ValueError('Shard range manifest differs')
    if manifest.get('axes') != [list(entry) for entry in original_axes]:
        raise ValueError('Manifest weight axes differ')
    if manifest['sourceSha256'] != digest(source.read_bytes()):
        raise ValueError('Source font changed')
    if manifest.get('candidateMap') != candidate_shards(cmap, initial, assignment, read_mapping(sdk)):
        raise ValueError('SDK candidate mapping differs from canonical shards')
    with TTFont(web / manifest['primaryPath']) as font:
        primary = set(font.getBestCmap())
    if primary != expected_primary:
        raise ValueError('Primary font character mapping differs')
    for name, checksum in entries.items():
        path = web / prefix / name
        if not path.is_file() or digest(path.read_bytes()) != checksum:
            raise ValueError(f'Missing or changed shard: {name}')
    validate_fonts(source, web / manifest['primaryPath'], web / prefix,
                   expected_primary, expected_shards)
    bootstrap = (web / 'flutter_bootstrap.js').read_text(encoding='utf-8')
    if f'fontFallbackBaseUrl: "{prefix}"' not in bootstrap:
        raise ValueError('Bootstrap does not reference current font version')
    if not re.search(r'config:\s*pandoraWebConfig', bootstrap) or 'initializeEngine(pandoraWebConfig)' not in bootstrap:
        raise ValueError('Loader and engine must share the local font configuration')
    fonts = json.loads((web / 'assets/FontManifest.json').read_text(encoding='utf-8'))
    declared = [f['asset'] for family in fonts if family['family'] == PRIMARY_FAMILY
                for f in family['fonts']]
    if declared != [manifest['primaryPath'].removeprefix('assets/')]:
        raise ValueError('FontManifest must preload only the current primary font')
    if (web / PRIMARY).exists():
        raise ValueError('Full source font must not remain in Web release')
    budgets = measure_budgets(
        web, web / manifest['primaryPath'],
        [prefix + name for name in expected_shards])
    if manifest.get('budgets') != budgets:
        raise ValueError('Font budget manifest differs from actual files')
    return manifest


def prepare(web, sdk, source=SOURCE, jobs=4, initial=None):
    with TTFont(source) as font:
        cmap = set(font.getBestCmap())
        original_axes = axes(font)
    if initial is None:
        initial = initial_codepoints(cmap)
    expected_shards, assignment = allocation(cmap, initial)
    expected_primary = set(initial) | (cmap & HINTING_REFERENCES)
    cache = ROOT / '.cache/web-fonts'
    cache.mkdir(parents=True, exist_ok=True)
    source_hash = digest(source.read_bytes())
    tasks, cached, queued = [], {}, set()
    jobs_by_name = [(PRIMARY_NAME, expected_primary),
                    *sorted(expected_shards.items())]
    for name, points in jobs_by_name:
        key = digest((source_hash + json.dumps(sorted(points)) + 'woff2').encode())
        target = cache / key
        cached[name] = target
        if not target.is_file() and key not in queued:
            tasks.append((str(source), sorted(points), str(target), 'woff2'))
            queued.add(key)
    print(f'Generating {len(expected_shards)} canonical shards ({len(tasks)} uncached)', flush=True)
    if jobs == 1:
        for index, job in enumerate(tasks, 1):
            subset_font(job)
            if index % 4 == 0:
                print(f'Font subsets: {index}/{len(tasks)}', flush=True)
    else:
        with ProcessPoolExecutor(max_workers=jobs) as pool:
            for index, _ in enumerate(pool.map(subset_font, tasks), 1):
                if index % 4 == 0:
                    print(f'Font subsets: {index}/{len(tasks)}', flush=True)
    with tempfile.TemporaryDirectory(prefix='web-fonts-') as temporary:
        staged = Path(temporary)
        for name in cached:
            target = staged / name
            target.parent.mkdir(parents=True, exist_ok=True)
            shutil.copyfile(cached[name], target)
        validate_fonts(source, cached[PRIMARY_NAME], staged, expected_primary, expected_shards)
        entries = {name: digest((staged / name).read_bytes()) for name in sorted(cached)}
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
    families = [family for family in fonts if family['family'] == PRIMARY_FAMILY]
    if len(families) != 1:
        raise ValueError('Expected exactly one NotoSansSC FontManifest entry')
    families[0]['fonts'] = [{'asset': (prefix + PRIMARY_NAME).removeprefix('assets/')}]
    fonts_path.write_text(json.dumps(fonts), encoding='utf-8')
    shard_paths = sorted(expected_shards)
    budgets = measure_budgets(web, web / prefix / PRIMARY_NAME,
                              [prefix + name for name in shard_paths])
    manifest = {
        'schemaVersion': SCHEMA_VERSION,
        'sourceSha256': source_hash,
        'sourceBytes': source.stat().st_size,
        'fallbackBaseUrl': prefix,
        'primaryPath': prefix + PRIMARY_NAME,
        'primaryFamily': PRIMARY_FAMILY,
        'primaryBytes': (web / prefix / PRIMARY_NAME).stat().st_size,
        'primaryCodepoints': len(expected_primary),
        'initialCodepoints': len(initial),
        'axes': [list(entry) for entry in original_axes],
        'shards': entries,
        'shardFamilies': {name: shard_family(index)
                          for index, name in enumerate(shard_paths)},
        'shardRanges': {
            PRIMARY_NAME: ranges_of(expected_primary),
            **{name: ranges_of(set(points)) for name, points in sorted(expected_shards.items())},
        },
        'candidateMap': candidate_shards(cmap, initial, assignment, read_mapping(sdk)),
        'budgets': budgets,
    }
    (web / MANIFEST).write_text(json.dumps(manifest, indent=2) + '\n', encoding='utf-8')
    verify(web, sdk, source, initial)
    # This build-owned namespace may contain an older tree after incremental
    # Flutter builds. Keep only the tree referenced by the verified manifests.
    for previous in (web / 'assets/fonts').iterdir():
        if re.fullmatch(r'web-[0-9a-f]{64}', previous.name) and previous != web / prefix:
            if previous.is_symlink() or not previous.resolve().is_relative_to(web.resolve()):
                raise ValueError(f'Unsafe obsolete font tree: {previous}')
            if previous.is_dir():
                shutil.rmtree(previous)
    print(
        f'Primary font: {manifest["primaryBytes"]:,} bytes; '
        f'{len(expected_shards)} shards: {budgets["fullShardIdentityBytes"]:,} bytes; '
        f'initial families: {budgets["initialIdentityBytes"]:,} bytes; '
        f'source: {manifest["sourceBytes"]:,}', flush=True)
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
