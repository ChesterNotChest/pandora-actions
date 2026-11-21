"""Exercise actual variable-font subsetting with a small synthetic SDK map."""
import importlib.util
import json
from pathlib import Path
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
        primary = fonts.primary_codepoints(cmap, fonts.ROOT / 'pandora_actions/lib')
        cls.dynamic, cls.unmapped = sorted(cmap - primary)[-2:]
        ranges = segment(cls.dynamic, 0) + segment(1, 1) + segment(0x110000 - cls.dynamic - 1, 0)
        unit = "  NotoFont('A', 'test/v1/a.woff2'),\n  NotoFont('B', 'test/v1/b.woff2'),"
        cls.mapping = ("List<NotoFont> getFallbackFontList() => <NotoFont>[\n" + unit +
                       "\n];\nconst String encodedFontSets = ',aa';\n" +
                       f"const String encodedFontSetRanges = '{ranges}';\n")
        (cls.engine / 'font_fallback_data.dart').write_text(cls.mapping, encoding='utf-8')
        cls.source = cls.root / 'source.ttf'
        fonts.subset_font((str(fonts.SOURCE), [32, 65, cls.dynamic, cls.unmapped, ord('田')], str(cls.source), None))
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
        self.manifest = fonts.prepare(self.web, self.sdk, self.source, jobs=1)

    def reset_input(self):
        (self.web / 'flutter_bootstrap.js').write_text('const pandoraWebConfig = {fontFallbackBaseUrl: "assets/fonts/"}; config: pandoraWebConfig; initializeEngine(pandoraWebConfig)', encoding='utf-8')
        (self.web / 'assets/FontManifest.json').write_text(json.dumps([
            {'family': 'NotoSansSC', 'fonts': [{'asset': 'assets/fonts/NotoSansSC-VF.ttf'}]}]), encoding='utf-8')

    def test_full_coverage_and_axes(self):
        manifest = fonts.verify(self.web, self.sdk, self.source)
        with TTFont(self.source) as source, TTFont(self.web / manifest['primaryPath']) as primary:
            self.assertEqual(fonts.axes(source), fonts.axes(primary))
            self.assertIn(self.unmapped, primary.getBestCmap())
            self.assertIn(ord('田'), primary.getBestCmap())
            self.assertNotIn(self.dynamic, primary.getBestCmap())
            self.assertLess((self.web / manifest['primaryPath']).stat().st_size, 4 * 1024 * 1024)
            expected = set(source.getBestCmap())
            union = set(primary.getBestCmap())
        for url in manifest['shards']:
            with TTFont(self.web / manifest['fallbackBaseUrl'] / url) as shard:
                self.assertEqual(fonts.axes(shard), [('wght', 100.0, 100.0, 900.0)])
                if url != fonts.PRIMARY_NAME:
                    self.assertIn(self.dynamic, shard.getBestCmap())
                    self.assertIn(ord('田'), shard.getBestCmap())
                union.update(shard.getBestCmap())
        self.assertEqual(union, expected)

    def test_native_source_unchanged(self):
        self.assertEqual(fonts.digest(fonts.SOURCE.read_bytes()), self.source_hash)
        self.assertEqual((fonts.ROOT / 'pandora_actions/pubspec.yaml').read_bytes(), self.pubspec)
        self.assertFalse((self.web / fonts.PRIMARY).exists())

    def test_rejects_invalid_mapping_and_missing_shard(self):
        build = (fonts.ROOT / 'scripts/build-admin-web.sh').read_text(encoding='utf-8')
        self.assertLess(build.index('scripts/prepare_web_fonts.py'), build.index('cp -r build/web/.'))
        self.assertIn('--web-dir build/web --check', build)
        for source in [self.mapping.replace("',aa'", "',a!'"),
                       self.mapping.replace("',aa'", "',az'"),
                       self.mapping.replace("',aa'", "',a1'"),
                       self.mapping.replace('const String encodedFontSetRanges =', 'const String wrong =')]:
            with self.subTest(source=source), self.assertRaises(ValueError):
                fonts.decode_mapping(source)
        # A validly encoded but incomplete Unicode range must also fail.
        with self.assertRaisesRegex(ValueError, 'Incomplete'):
            fonts.decode_mapping(self.mapping[:self.mapping.index('const String encodedFontSetRanges')] +
                                 "const String encodedFontSetRanges = 'A';")
        shard_root = self.web / self.manifest['fallbackBaseUrl']
        required = {'test/v1/a.woff2': {self.dynamic}, 'test/v1/b.woff2': {self.dynamic}}
        # Remove the character from one candidate while another retains it.
        path = shard_root / 'test/v1/a.woff2'
        original_bytes = path.read_bytes()
        with TTFont(path) as shard:
            for table in shard['cmap'].tables:
                if table.isUnicode():
                    table.cmap.pop(ord('田'), None)
            shard.save(path)
        with self.assertRaisesRegex(ValueError, 'Candidate missing hinting references'):
            fonts.validate_fonts(self.source, self.web / self.manifest['primaryPath'], shard_root, required)
        path.write_bytes(original_bytes)
        with TTFont(path) as shard:
            for table in shard['cmap'].tables:
                if table.isUnicode():
                    table.cmap[32] = next(iter(table.cmap.values()))
                    table.cmap.pop(self.dynamic, None)
            shard.save(path)
        with TTFont(shard_root / 'test/v1/b.woff2') as other:
            self.assertIn(self.dynamic, other.getBestCmap())
        with self.assertRaisesRegex(ValueError, 'Candidate missing mapped glyphs'):
            fonts.validate_fonts(self.source, self.web / self.manifest['primaryPath'], shard_root, required)
        path.unlink()
        with self.assertRaisesRegex(ValueError, 'Missing or changed shard'):
            fonts.verify(self.web, self.sdk, self.source)

    def test_content_version_and_bootstrap(self):
        first = self.manifest
        entries = dict(first['shards'])
        entries['test/v1/a.woff2'] = '0' * 64
        self.assertNotEqual(fonts.tree_version(entries), fonts.tree_version(first['shards']))
        path = self.web / first['fallbackBaseUrl'] / 'test/v1/a.woff2'
        path.write_bytes(path.read_bytes() + b'changed')
        with self.assertRaisesRegex(ValueError, 'changed shard'):
            fonts.verify(self.web, self.sdk, self.source)
        self.reset_input()
        restored = fonts.prepare(self.web, self.sdk, self.source, jobs=1)
        self.assertEqual(first, restored)
        self.assertIn(restored['fallbackBaseUrl'], (self.web / 'flutter_bootstrap.js').read_text())
        declared = json.loads((self.web / 'assets/FontManifest.json').read_text())
        self.assertEqual('assets/' + declared[0]['fonts'][0]['asset'], restored['primaryPath'])


if __name__ == '__main__':
    unittest.main()
