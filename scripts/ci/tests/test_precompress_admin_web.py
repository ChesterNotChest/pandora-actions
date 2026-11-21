import gzip
import importlib.util
import json
from pathlib import Path
import tempfile
import unittest

SOURCE = Path(__file__).resolve().parents[2] / 'precompress_admin_web.py'
SPEC = importlib.util.spec_from_file_location('precompress_admin_web', SOURCE)
module = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(module)


class PrecompressionTest(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)
        (self.root / 'index.html').write_text('<html></html>', encoding='utf-8')
        self.payload = b'Complete dynamic character coverage must be retained.\n' * 1000
        for name in ['main.dart.js', 'canvaskit.wasm', 'NotoSansSC-VF.ttf']:
            (self.root / name).write_bytes(self.payload)

    def test_three_large_resource_types_round_trip_and_are_reproducible(self):
        first = module.prepare(self.root)
        self.assertEqual(sum(bool(e['variants']) for e in first['files']), 3)
        for name in ['main.dart.js', 'canvaskit.wasm', 'NotoSansSC-VF.ttf']:
            self.assertEqual(gzip.decompress((self.root / (name + '.gz')).read_bytes()), self.payload)
        self.assertEqual(module.prepare(self.root), first)

    def test_small_resource_has_no_forced_compression(self):
        module.prepare(self.root)
        self.assertFalse((self.root / 'index.html.gz').exists())

    def test_shrunk_resource_drops_stale_gzip(self):
        module.prepare(self.root)
        (self.root / 'main.dart.js').write_bytes(b'small')
        module.prepare(self.root)
        self.assertFalse((self.root / 'main.dart.js.gz').exists())

    def test_modified_source_is_rejected_even_with_unchanged_size(self):
        module.prepare(self.root)
        (self.root / 'main.dart.js').write_bytes(b'X' * len(self.payload))
        with self.assertRaisesRegex(ValueError, 'Source differs'):
            module.verify(self.root)

    def test_modified_encoded_body_is_rejected(self):
        module.prepare(self.root)
        (self.root / 'canvaskit.wasm.gz').write_bytes(b'not a gzip stream')
        with self.assertRaisesRegex(ValueError, 'Encoded resource differs'):
            module.verify(self.root)

    def test_missing_beneficial_variant_is_rejected(self):
        manifest = module.prepare(self.root)
        manifest['files'][0]['variants'] = {}
        (self.root / module.MANIFEST).write_text(json.dumps(manifest), encoding='utf-8')
        with self.assertRaisesRegex(ValueError, 'Missing beneficial'):
            module.verify(self.root)

    def test_outside_manifest_path_is_rejected(self):
        manifest = module.prepare(self.root)
        manifest['files'][0]['path'] = '../outside.js'
        (self.root / module.MANIFEST).write_text(json.dumps(manifest), encoding='utf-8')
        with self.assertRaisesRegex(ValueError, 'escapes build'):
            module.verify(self.root)

    def test_unlisted_resource_is_rejected(self):
        module.prepare(self.root)
        (self.root / 'new.js').write_bytes(b'changed build')
        with self.assertRaisesRegex(ValueError, 'inventory differs'):
            module.verify(self.root)

    def test_stale_encoded_resource_is_rejected(self):
        module.prepare(self.root)
        (self.root / 'removed.js.gz').write_bytes(b'stale build')
        with self.assertRaisesRegex(ValueError, 'Variant inventory differs'):
            module.verify(self.root)

    def test_binary_mime_cannot_be_changed_in_manifest(self):
        manifest = module.prepare(self.root)
        manifest['files'][0]['mime'] = 'text/html'
        (self.root / module.MANIFEST).write_text(json.dumps(manifest), encoding='utf-8')
        with self.assertRaisesRegex(ValueError, 'Mismatched MIME'):
            module.verify(self.root)


if __name__ == '__main__':
    unittest.main()
