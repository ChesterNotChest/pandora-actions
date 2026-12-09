"""Unit checks for the build-time engine/code hashing and runtime manifest."""
import hashlib
import importlib.util
import json
from pathlib import Path
import shutil
import tempfile
import unittest

SOURCE = Path(__file__).resolve().parents[2] / 'precompress_admin_web.py'
SPEC = importlib.util.spec_from_file_location('precompress_admin_web', SOURCE)
module = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(module)
BOOTSTRAP = Path(__file__).resolve().parents[3] / 'pandora_actions/web/flutter_bootstrap.js'


def sha(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()


class VersionedAssetsTest(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)

    def build(self, *, main=b'main-v1', part=b'part-v1', engine=b'engine-v1',
              image=b'image-v1', font=b'font-v1', directory=None):
        root = Path(directory) if directory else self.root
        if root.exists():
            shutil.rmtree(root)
        root.mkdir(parents=True)
        (root / 'index.html').write_text('<base href="/admins/">', encoding='utf-8')
        shutil.copyfile(BOOTSTRAP, root / 'flutter_bootstrap.js')
        (root / 'main.dart.js').write_bytes(main)
        (root / 'main.dart.js_1.part.js').write_bytes(part)
        (root / 'main.dart.js.map').write_bytes(b'map')
        (root / 'flutter.js').write_bytes(b'flutter-js')
        (root / 'manifest.json').write_text('{}', encoding='utf-8')
        (root / 'version.json').write_text('{}', encoding='utf-8')
        (root / '.last_build_id').write_text('id', encoding='utf-8')
        (root / 'flutter_service_worker.js').write_text('sw', encoding='utf-8')
        notification_worker = root / 'assets/packages/flutter_local_notifications_web/web/notifications_service_worker.js'
        notification_worker.parent.mkdir(parents=True)
        notification_worker.write_text('notification-sw', encoding='utf-8')
        (root / 'favicon.png').write_bytes(image)
        (root / 'icons').mkdir()
        (root / 'icons/Icon-192.png').write_bytes(image)
        canvaskit = root / 'canvaskit'
        (canvaskit / 'chromium').mkdir(parents=True)
        (canvaskit / 'canvaskit.js').write_bytes(engine)
        (canvaskit / 'canvaskit.wasm').write_bytes(engine + b'-wasm')
        (canvaskit / 'chromium/canvaskit.js').write_bytes(engine + b'-chromium')
        (canvaskit / 'chromium/canvaskit.wasm').write_bytes(engine + b'-chromium-wasm')
        (canvaskit / 'skwasm.js').write_bytes(b'backup')
        (canvaskit / 'canvaskit.js.symbols').write_bytes(b'symbols')
        fonts = root / 'assets/fonts/web-test'
        (fonts / 'shards').mkdir(parents=True)
        (fonts / 'NotoSansSC.woff2').write_bytes(font)
        (fonts / 'shards/full-00.woff2').write_bytes(font + b'-shard')
        (root / 'assets/fonts/fallback').mkdir(parents=True)
        (root / 'assets/fonts/fallback/Roboto-Regular.ttf').write_bytes(b'roboto')
        (root / 'assets/fonts/MaterialIcons-Regular.otf').write_bytes(b'icons')
        (root / 'assets/packages/cupertino_icons/assets').mkdir(parents=True)
        (root / 'assets/packages/cupertino_icons/assets/CupertinoIcons.ttf').write_bytes(b'cupertino')
        (root / 'assets/packages/material_ui/shaders').mkdir(parents=True)
        (root / 'assets/packages/material_ui/shaders/ink.frag').write_bytes(b'frag')
        (root / 'assets/shaders').mkdir(parents=True)
        (root / 'assets/shaders/stretch.frag').write_bytes(b'frag2')
        (root / 'assets/AssetManifest.bin').write_bytes(b'asset-bin')
        (root / 'assets/AssetManifest.bin.json').write_text('{}', encoding='utf-8')
        (root / 'assets/NOTICES').write_text('notices', encoding='utf-8')
        (root / 'assets/FontManifest.json').write_text(json.dumps([
            {'family': 'NotoSansSC', 'fonts': [
                {'asset': 'fonts/web-test/NotoSansSC.woff2'},
            ]},
            {'family': 'MaterialIcons', 'fonts': [
                {'asset': 'fonts/MaterialIcons-Regular.otf'},
            ]},
            {'family': 'packages/cupertino_icons/CupertinoIcons', 'fonts': [
                {'asset': 'packages/cupertino_icons/assets/CupertinoIcons.ttf'},
            ]},
            {'family': 'Roboto', 'fonts': [
                {'asset': 'fonts/fallback/Roboto-Regular.ttf'},
            ]},
        ]), encoding='utf-8')
        (root / 'web-fonts.json').write_text(json.dumps({
            'primaryPath': 'assets/fonts/web-test/NotoSansSC.woff2',
            'fallbackBaseUrl': 'assets/fonts/web-test/',
            'shards': {
                'NotoSansSC.woff2': 'primary',
                'shards/full-00.woff2': 'shard',
            },
        }), encoding='utf-8')
        manifest = module.version_runtime_assets(root)
        return root, manifest

    def test_unchanged_engine_reuses_hash(self):
        root_a, manifest_a = self.build(main=b'main-a', part=b'part')
        engine_a = manifest_a['engine']['version']
        code_a = manifest_a['code']['main']['path']
        part_a = manifest_a['code']['parts']['main.dart.js_1.part.js']['path']
        other = self.root / 'other'
        _, manifest_b = self.build(main=b'main-b', part=b'part', directory=other)
        self.assertEqual(manifest_b['engine']['version'], engine_a)
        self.assertNotEqual(manifest_b['code']['main']['path'], code_a)
        self.assertEqual(
            manifest_b['code']['parts']['main.dart.js_1.part.js']['path'],
            part_a,
        )
        self.assertTrue((root_a / engine_a_path(manifest_a)).is_dir())
        self.assertTrue((other / engine_a_path(manifest_b)).is_dir())

    def test_imageAndFontUrlsRemainIndependent(self):
        root_a, manifest_a = self.build(image=b'image-a', font=b'font-a')
        root_b, manifest_b = self.build(image=b'image-b', font=b'font-a',
                                        directory=self.root / 'b')
        self.assertEqual(manifest_a['engine']['version'], manifest_b['engine']['version'])
        self.assertEqual(manifest_a['code']['main']['path'], manifest_b['code']['main']['path'])
        self.assertEqual(
            [a['path'] for a in manifest_a['assets'] if a['category'] == 'font'],
            [a['path'] for a in manifest_b['assets'] if a['category'] == 'font'],
        )
        image_a = next(a for a in manifest_a['assets'] if a['path'] == 'favicon.png')
        image_b = next(a for a in manifest_b['assets'] if a['path'] == 'favicon.png')
        self.assertEqual(image_a['path'], image_b['path'])
        self.assertNotEqual(image_a['sha256'], image_b['sha256'])
        self.assertFalse(image_a['immutable'])

    def test_changed_bundle_has_closed_references(self):
        root, first = self.build(part=b'old-part')
        old_part = first['code']['parts']['main.dart.js_1.part.js']['path']
        bootstrap = (root / 'flutter_bootstrap.js').read_text(encoding='utf-8')
        self.assertIn(json.dumps({'main.dart.js_1.part.js': old_part},
                                 separators=(',', ':')), bootstrap)
        _, second = self.build(part=b'new-part', directory=root)
        new_part = second['code']['parts']['main.dart.js_1.part.js']['path']
        self.assertNotEqual(old_part, new_part)
        bootstrap = (root / 'flutter_bootstrap.js').read_text(encoding='utf-8')
        self.assertIn(json.dumps({'main.dart.js_1.part.js': new_part},
                                 separators=(',', ':')), bootstrap)
        self.assertTrue((root / new_part).is_file())
        self.assertFalse((root / old_part).exists())
        record = second['code']['parts']['main.dart.js_1.part.js']
        self.assertEqual(sha((root / new_part).read_bytes()), record['sha256'])

    def test_deferred_loader_preserves_supported_priority_hint(self):
        source = BOOTSTRAP.read_text(encoding='utf-8')
        self.assertIn('entry.priority', source)
        self.assertIn('script.fetchPriority = entry.priority', source)
        self.assertIn('["high", "low", "auto"]', source)
        self.assertIn('pandoraDeferredMaxInFlight = 2', source)
        self.assertIn('"dart2jsRetry"', source)
        self.assertIn('pandoraDeferredNonce', source)

    def test_completePreparationManifestMatchesRuntimeAssets(self):
        root, manifest = self.build()
        self.assertEqual(manifest['schemaVersion'], 1)
        self.assertTrue(manifest['engine']['baseUrl'].endswith('/'))
        self.assertTrue(manifest['engine']['version'])
        assets = {entry['path']: entry for entry in manifest['assets']}
        for relative, entry in assets.items():
            self.assertTrue((root / relative).is_file(), relative)
            self.assertEqual(sha((root / relative).read_bytes()), entry['sha256'])
            self.assertNotIn(relative, {'main.dart.js', 'flutter.js'})
        excluded = {entry['path'] for entry in manifest['excluded']}
        self.assertFalse(set(assets) & excluded)
        for relative in ['main.dart.js.map', 'flutter_service_worker.js',
                         'assets/packages/flutter_local_notifications_web/web/notifications_service_worker.js',
                         'flutter.js', 'assets/NOTICES',
                         'assets/AssetManifest.bin.json']:
            self.assertIn(relative, excluded)
        self.assertNotIn('canvaskit/skwasm.js', assets)
        self.assertTrue(any(path.startswith('code/') for path in assets))
        self.assertTrue(any(path.startswith('canvaskit/') for path in assets))
        self.assertTrue(all(entry['immutable'] for path, entry in assets.items()
                            if path.startswith(('code/', 'canvaskit/'))))
        self.assertFalse((root / 'main.dart.js').exists())


def engine_a_path(manifest):
    return manifest['engine']['baseUrl'].rstrip('/')


if __name__ == '__main__':
    unittest.main()
