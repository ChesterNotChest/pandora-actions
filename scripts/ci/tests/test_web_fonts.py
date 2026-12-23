"""Exercise the real variable-font sharding, allowlist and budget contracts."""
import importlib.util
import json
from pathlib import Path
import shutil
import sys
import tempfile
import unittest

from fontTools.ttLib import TTFont

SCRIPT = Path(__file__).resolve().parents[2] / 'prepare_web_fonts.py'
SPEC = importlib.util.spec_from_file_location('prepare_web_fonts', SCRIPT)
fonts = importlib.util.module_from_spec(SPEC)
sys.modules[SPEC.name] = fonts
SPEC.loader.exec_module(fonts)


def number(value, digit):
    prefix, terminal = divmod(value, 26)
    return (str(prefix) if prefix else '') + chr(ord(digit) + terminal)


def segment(size, component):
    return (number(size - 2, 'a') if size > 1 else '') + number(component, 'A')


class WebFontsTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.temp = tempfile.TemporaryDirectory()
        cls.root = Path(cls.temp.name)
        cls.sdk = cls.root / 'sdk'
        cls.engine = cls.sdk / 'bin/cache/flutter_web_sdk/lib/_engine/engine'
        cls.engine.mkdir(parents=True)
        constants = {'kMaxCodePoint': '0x10ffff', 'kPrefixDigit0': '48', 'kPrefixRadix': '10',
                     'kFontIndexDigit0': '65 + 32', 'kFontIndexRadix': '26',
                     'kRangeSizeDigit0': '65 + 32', 'kRangeSizeRadix': '26',
                     'kRangeValueDigit0': '65', 'kRangeValueRadix': '26'}
        (cls.engine / 'noto_font_encoding.dart').write_text('\n'.join(
            f'const int {key} = {value};' for key, value in constants.items()), encoding='utf-8')
        with TTFont(fonts.SOURCE) as font:
            cmap = set(font.getBestCmap())
        primary = fonts.initial_codepoints(cmap)
        cls.dynamic, cls.unmapped = sorted(cmap - primary)[-2:]
        ranges = segment(cls.dynamic, 0) + segment(1, 1) + segment(0x110000 - cls.dynamic - 1, 0)
        unit = "  NotoFont('A', 'test/v1/a.woff2'),\n  NotoFont('B', 'test/v1/b.woff2'),"
        cls.mapping = ("List<NotoFont> getFallbackFontList() => <NotoFont>[\n" + unit +
                       "\n];\nconst String encodedFontSets = ',aa';\n" +
                       f"const String encodedFontSetRanges = '{ranges}';\n")
        (cls.engine / 'font_fallback_data.dart').write_text(cls.mapping, encoding='utf-8')
        cls.source = cls.root / 'source.ttf'
        fonts.subset_font((str(fonts.SOURCE),
                           [32, 65, cls.dynamic, cls.unmapped, ord('田')],
                           str(cls.source), None))
        with TTFont(cls.source) as font:
            cls.cmap = set(font.getBestCmap())
        cls.initial = {32, 65, ord('田')}
        cls.source_hash = fonts.digest(fonts.SOURCE.read_bytes())
        cls.pubspec = (fonts.ROOT / 'pandora_actions/pubspec.yaml').read_bytes()

    @classmethod
    def tearDownClass(cls):
        cls.temp.cleanup()

    def setUp(self):
        self.directory = tempfile.TemporaryDirectory(dir=self.root)
        self.addCleanup(self.directory.cleanup)
        self.web = Path(self.directory.name)
        (self.web / 'assets').mkdir()
        self.reset_input()
        self.manifest = fonts.prepare(self.web, self.sdk, self.source, jobs=1, initial=self.initial)

    def reset_input(self):
        (self.web / 'flutter_bootstrap.js').write_text(
            'const pandoraWebConfig = {fontFallbackBaseUrl: "assets/fonts/"}; '
            'config: pandoraWebConfig; initializeEngine(pandoraWebConfig)', encoding='utf-8')
        (self.web / 'assets/FontManifest.json').write_text(json.dumps([
            {'family': 'NotoSansSC',
             'fonts': [{'asset': 'assets/fonts/NotoSansSC-VF.ttf'}]}]), encoding='utf-8')

    def shard_root(self):
        return self.web / self.manifest['fallbackBaseUrl']

    def test_initialThenFullBackgroundFontPreparation(self):
        with TTFont(self.web / self.manifest['primaryPath']) as primary:
            self.assertEqual(set(primary.getBestCmap()), self.initial | (self.cmap & fonts.HINTING_REFERENCES))
        self.assertEqual(self.manifest['primaryFamily'], 'NotoSansSC')
        self.assertGreater(len(self.manifest['shards']), 1)
        self.assertNotIn('NotoSansSC-VF.ttf', json.dumps(self.manifest['shards']))
        self.assertFalse((self.web / fonts.PRIMARY).exists())
        self.assertLessEqual(self.manifest['budgets']['initialIdentityBytes'], 512 * 1024)
        self.assertLessEqual(self.manifest['budgets']['initialEncodedBytes'], 512 * 1024)
        self.assertIn(self.manifest['fallbackBaseUrl'], (self.web / 'flutter_bootstrap.js').read_text())
        declared = json.loads((self.web / 'assets/FontManifest.json').read_text())
        self.assertEqual('assets/' + declared[0]['fonts'][0]['asset'], self.manifest['primaryPath'])

    def test_disjointShardCoverageAndBudget(self):
        references = self.cmap & fonts.HINTING_REFERENCES
        seen = set()
        union = set()
        with TTFont(self.web / self.manifest['primaryPath']) as primary:
            union.update(primary.getBestCmap())
            seen.update(set(primary.getBestCmap()) - references)
        canonical = {name for name in self.manifest['shards'] if name != fonts.PRIMARY_NAME}
        self.assertLessEqual(len(canonical), fonts.SHARD_COUNT)
        for name in canonical:
            with TTFont(self.shard_root() / name) as shard:
                actual = set(shard.getBestCmap())
            unique = actual - references
            self.assertFalse(seen & unique, name)
            seen.update(unique)
            union.update(actual)
            self.assertIn(name, self.manifest['shardFamilies'])
            self.assertIn(name, self.manifest['shardRanges'])
        self.assertEqual(union, self.cmap)
        self.assertEqual(seen, self.cmap - references)
        self.assertLessEqual(self.manifest['budgets']['fullShardIdentityBytes'], 10 * 1024 * 1024)
        self.assertLessEqual(self.manifest['budgets']['fontTotalIdentityBytes'], 16 * 1024 * 1024)
        self.assertTrue(self.manifest['candidateMap'])
        for shards in self.manifest['candidateMap'].values():
            self.assertTrue(shards)
            self.assertTrue(set(shards) <= canonical)
        # Two SDK candidate URLs both resolve to one canonical shard, not two files.
        self.assertLess(len({tuple(value) for value in self.manifest['candidateMap'].values()}),
                        len(self.manifest['candidateMap']))

    def test_full_source_coverage_and_native_unchanged(self):
        self.assertEqual(fonts.digest(fonts.SOURCE.read_bytes()), self.source_hash)
        self.assertEqual((fonts.ROOT / 'pandora_actions/pubspec.yaml').read_bytes(), self.pubspec)
        with TTFont(self.source) as source:
            expected = set(source.getBestCmap())
            expected_axes = fonts.axes(source)
            self.assertIn(self.unmapped, expected)
        union = set()
        for name in self.manifest['shards']:
            with TTFont(self.shard_root() / name) as shard:
                self.assertEqual(fonts.axes(shard), expected_axes)
                union.update(shard.getBestCmap())
        self.assertEqual(union, expected)
        for name in self.manifest['shards']:
            self.assertEqual((self.shard_root() / name).read_bytes()[:4], b'wOF2')

    def test_unrelated_text_does_not_expand_primary(self):
        with TTFont(fonts.SOURCE) as font:
            real_cmap = set(font.getBestCmap())
        baseline = fonts.initial_codepoints(real_cmap)
        copied = self.root / 'allowlist-copy'
        shutil.rmtree(copied, ignore_errors=True)
        for relative in fonts.INITIAL_COPY_FILES:
            target = copied / relative
            target.parent.mkdir(parents=True, exist_ok=True)
            shutil.copyfile(fonts.ROOT / relative, target)
        login = copied / fonts.INITIAL_COPY_FILES[0]
        text = login.read_text(encoding='utf-8')
        text = text.replace('让工作轻松一点', '让工作轻松一点龘')
        text += '\n// 注释里的独有字：龘\n'
        login.write_text(text, encoding='utf-8')
        hidden = copied / 'pandora_actions/lib/field/hidden_page.dart'
        hidden.parent.mkdir(parents=True, exist_ok=True)
        hidden.write_text("const hidden = '隐藏页独有龘字';\n", encoding='utf-8')
        self.assertEqual(fonts.initial_codepoints(real_cmap, copied), baseline)
        self.assertNotIn(ord('龘'), baseline)

    def test_firstScreenVisibleCopyIsInInitialSubset(self):
        with TTFont(fonts.SOURCE) as font:
            initial = fonts.initial_codepoints(set(font.getBestCmap()))
        for text in (
            '管理后台',
            '组织、人员、目标与运行记录的统一工作台',
            '请稍候',
            '无法查询管理员设置状态',
            '注册管理员账号',
            '请输入内部设置码。注册成功后，原管理员将降为普通员工。',
            '注册失败，请重试',
            '两次输入的密码不一致',
            '正在准备工作区',
            '准备工作区失败，请稍后重试。',
            '重试',
        ):
            missing = {c for c in text if not c.isspace() and ord(c) not in initial}
            self.assertFalse(missing, f'{text}: missing {sorted(missing)}')

    def test_dynamic_missing_glyph_weights(self):
        with TTFont(fonts.SOURCE) as source:
            expected_axes = fonts.axes(source)
        with self.assertRaises(StopIteration):
            next(name for name in self.manifest['shards']
                 if self.unmapped in TTFont(self.shard_root() / name).getBestCmap()
                 and name == fonts.PRIMARY_NAME)
        holders = [name for name in self.manifest['shards'] if name != fonts.PRIMARY_NAME
                   and self.unmapped in TTFont(self.shard_root() / name).getBestCmap()]
        self.assertTrue(holders)
        for name in holders:
            with TTFont(self.shard_root() / name) as shard:
                self.assertEqual(fonts.axes(shard), expected_axes)
        # The SDK maps the dynamic codepoint to two URLs; both target the same shard.
        targets = [self.manifest['candidateMap'][url] for url in
                   ('test/v1/a.woff2', 'test/v1/b.woff2')]
        self.assertEqual(targets[0], targets[1])

    def test_invalidMappingRejectsBuild(self):
        build = (fonts.ROOT / 'scripts/build-admin-web.sh').read_text(encoding='utf-8')
        self.assertLess(build.index('scripts/prepare_web_fonts.py'), build.index('cp -r build/web/.'))
        self.assertIn('--web-dir build/web --check', build)
        for source in [self.mapping.replace("',aa'", "',a!'"),
                       self.mapping.replace("',aa'", "',az'"),
                       self.mapping.replace("',aa'", "',a1'"),
                       self.mapping.replace('const String encodedFontSetRanges =', 'const String wrong =')]:
            with self.subTest(source=source), self.assertRaises(ValueError):
                fonts.decode_mapping(source)
        with self.assertRaisesRegex(ValueError, 'Incomplete'):
            fonts.decode_mapping(self.mapping[:self.mapping.index('const String encodedFontSetRanges')] +
                                 "const String encodedFontSetRanges = 'A';")

    def test_outOfRangeMappingRejectsBuild(self):
        with self.assertRaisesRegex(ValueError, 'out of bounds'):
            fonts.decode_mapping(self.mapping.replace("',aa'", "',ac'"))

    def test_missingShardRejectsBuild(self):
        name = next(name for name in self.manifest['shards'] if name != fonts.PRIMARY_NAME)
        (self.shard_root() / name).unlink()
        with self.assertRaisesRegex(ValueError, 'Missing or changed shard'):
            fonts.verify(self.web, self.sdk, self.source, self.initial)

    def test_incompleteCmapRejectsBuild(self):
        name = next(name for name in self.manifest['shards'] if name != fonts.PRIMARY_NAME)
        path = self.shard_root() / name
        with TTFont(path) as shard:
            removed = next(cp for cp in shard.getBestCmap() if cp not in fonts.HINTING_REFERENCES)
            for table in shard['cmap'].tables:
                if table.isUnicode():
                    table.cmap.pop(removed, None)
            shard.save(path)
        manifest_path = self.web / fonts.MANIFEST
        manifest = json.loads(manifest_path.read_text(encoding='utf-8'))
        manifest['shards'][name] = fonts.digest(path.read_bytes())
        manifest_path.write_text(json.dumps(manifest), encoding='utf-8')
        # The changed checksum also changes the content-version directory, so the
        # build rejects before serving. Validate the incomplete cmap directly too.
        with self.assertRaises(ValueError):
            fonts.verify(self.web, self.sdk, self.source, self.initial)
        expected_shards, _ = fonts.allocation(self.cmap, self.initial)
        with self.assertRaisesRegex(ValueError, 'character mapping differs'):
            fonts.validate_fonts(
                self.source, self.web / self.manifest['primaryPath'],
                self.shard_root(), self.initial | (self.cmap & fonts.HINTING_REFERENCES),
                expected_shards)

    def test_contentVersionAndBootstrapAreClosed(self):
        first = self.manifest
        entries = dict(first['shards'])
        entries[next(name for name in entries if name != fonts.PRIMARY_NAME)] = '0' * 64
        self.assertNotEqual(fonts.tree_version(entries), fonts.tree_version(first['shards']))
        path = self.shard_root() / next(name for name in first['shards'] if name != fonts.PRIMARY_NAME)
        path.write_bytes(path.read_bytes() + b'changed')
        with self.assertRaisesRegex(ValueError, 'changed shard'):
            fonts.verify(self.web, self.sdk, self.source, self.initial)
        self.reset_input()
        restored = fonts.prepare(self.web, self.sdk, self.source, jobs=1, initial=self.initial)
        self.assertEqual(first, restored)
        self.assertIn(restored['fallbackBaseUrl'], (self.web / 'flutter_bootstrap.js').read_text())


if __name__ == '__main__':
    unittest.main()
