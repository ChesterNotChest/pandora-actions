import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/admin/loading/admin_static_resource_queue.dart';

Uint8List _bytes(List<int> values) => Uint8List.fromList(values);
String _sha(List<int> values) => sha256.convert(values).toString();

Map<String, dynamic> _asset(
  String path, {
  required List<int> bytes,
  String category = 'image',
  String? url,
  bool immutable = false,
}) => {
  'path': path,
  'url': url ?? path,
  'sha256': _sha(bytes),
  'bytes': bytes.length,
  'category': category,
  'immutable': immutable,
};

Map<String, dynamic> _manifestJson({
  bool includePrivateImage = false,
  List<Map<String, dynamic>>? extra,
}) => {
  'schemaVersion': 1,
  'engine': {'version': 'e' * 64},
  'code': {
    'main': {'sha256': 'm' * 64},
  },
  'assets': [
    _asset('favicon.png', bytes: [1]),
    _asset('icons/Icon-192.png', bytes: [2]),
    _asset('icons/Icon-512.png', bytes: [3]),
    _asset('icons/Icon-maskable-192.png', bytes: [4]),
    _asset('icons/Icon-maskable-512.png', bytes: [5]),
    _asset('assets/shaders/ink_sparkle.frag', bytes: [6], category: 'other'),
    _asset('assets/fonts/font.ttf', bytes: [7], category: 'font'),
    _asset('canvaskit/x.js', bytes: [8], category: 'engine', immutable: true),
    _asset(
      'code/x/main.dart.js',
      bytes: [9],
      category: 'code',
      immutable: true,
    ),
    _asset('web-fonts.json', bytes: [10], category: 'manifest'),
    if (includePrivateImage)
      _asset('api/avatars/u1.png', bytes: [11], category: 'image'),
    ...?extra,
  ],
  'excluded': <Object>[],
};

AdminRuntimeAssetManifest _manifest({bool includePrivateImage = false}) =>
    AdminRuntimeAssetManifest.fromJson(
      _manifestJson(includePrivateImage: includePrivateImage),
      baseUri: Uri.parse('https://example.test/admins/'),
    );

class _FakeImageFetch {
  final Map<String, Uint8List> payloads = {
    'favicon.png': _bytes([1]),
    'icons/Icon-192.png': _bytes([2]),
    'icons/Icon-512.png': _bytes([3]),
    'icons/Icon-maskable-192.png': _bytes([4]),
    'icons/Icon-maskable-512.png': _bytes([5]),
    'assets/shaders/ink_sparkle.frag': _bytes([6]),
  };
  final Set<String> failPaths = {};
  final Map<String, int> calls = {};
  int active = 0;
  int maxActive = 0;

  int get total => calls.values.fold(0, (sum, value) => sum + value);
  int get imageCalls => calls.entries
      .where((entry) => entry.key.endsWith('.png'))
      .fold(0, (sum, entry) => sum + entry.value);

  Future<Uint8List> call(Uri uri) async {
    final relative = uri.path.replaceFirst('/admins/', '');
    calls[relative] = (calls[relative] ?? 0) + 1;
    active += 1;
    maxActive = active > maxActive ? active : maxActive;
    try {
      if (failPaths.contains(relative)) {
        throw StateError('injected image failure: $relative');
      }
      return payloads[relative]!;
    } finally {
      active -= 1;
    }
  }
}

void main() {
  test('allStaticImagesPrepared', () async {
    final manifest = _manifest();
    final fetch = _FakeImageFetch();
    final queue = AdminStaticResourceQueue(
      manifest: manifest,
      fetch: fetch.call,
    );

    expect(queue.totalImageCount, 5);
    expect(queue.imageAssets.map((asset) => asset.path), [
      'favicon.png',
      'icons/Icon-192.png',
      'icons/Icon-512.png',
      'icons/Icon-maskable-192.png',
      'icons/Icon-maskable-512.png',
    ]);
    expect(queue.imageAssets.map((asset) => asset.category).toSet(), {'image'});
    expect(queue.allStaticImagesPrepared, isFalse);
    expect(fetch.total, 0);

    final first = queue.prepare();
    final second = queue.prepare();
    expect(identical(first, second), isTrue);
    await first;

    // No scroll/build event was needed: the 5 manifest images are fetched
    // as bytes and verified. This asserts transport preparation, not decoded
    // ImageProvider memory residency.
    expect(queue.allStaticImagesPrepared, isTrue);
    expect(queue.preparedImageCount, 5);
    expect(queue.isReady, isTrue);
    expect(queue.imageAssets.length, 5);
    expect(fetch.imageCalls, 5);
    expect(fetch.maxActive, lessThanOrEqualTo(2));
    expect(fetch.calls.values.reduce((a, b) => a + b), 6);
    expect(fetch.calls.keys.where((path) => path.contains('font')), isEmpty);
    await queue.prepare();
    expect(fetch.imageCalls, 5, reason: 'ready queue must not refetch images');
  });

  test('privateImageAuthorization', () async {
    final valid = _manifest();
    final validQueue = AdminStaticResourceQueue(
      manifest: valid,
      fetch: _FakeImageFetch().call,
    );
    expect(validQueue.imageAssets, hasLength(5));
    expect(
      validQueue.imageAssets.any(
        (asset) =>
            asset.url.contains('/api/') ||
            asset.url.contains('avatar') ||
            asset.url.contains('://') ||
            asset.url.startsWith('/'),
      ),
      isFalse,
    );
    expect(
      validQueue.imageAssets.map((asset) => asset.path),
      isNot(contains('api/avatars/u1.png')),
    );

    expect(
      () => _manifest(includePrivateImage: true),
      throwsA(isA<FormatException>()),
    );
    expect(
      () => AdminRuntimeAssetManifest.fromJson({
        ..._manifestJson(),
        'assets': [
          ...(_manifestJson()['assets'] as List),
          _asset(
            'https://example.test/api/avatar/u1.png',
            bytes: [12],
            category: 'image',
          ),
        ],
      }),
      throwsA(isA<FormatException>()),
    );

    final fetch = _FakeImageFetch()..failPaths.add('icons/Icon-512.png');
    final queue = AdminStaticResourceQueue(manifest: valid, fetch: fetch.call);
    final first = queue.prepare();
    expect(identical(first, queue.prepare()), isTrue);
    await expectLater(first, throwsA(isA<StateError>()));
    expect(queue.isReady, isFalse);
    expect(queue.allStaticImagesPrepared, isFalse);
    final successfulBeforeRetry = queue.preparedImageCount;
    expect(successfulBeforeRetry, greaterThan(0));

    fetch.failPaths.clear();
    await queue.retry();
    expect(queue.isReady, isTrue);
    expect(queue.allStaticImagesPrepared, isTrue);
    expect(fetch.imageCalls, 6); // five images; one failed attempt is retried
    expect(fetch.calls['favicon.png'], 1);
    expect(fetch.calls['icons/Icon-512.png'], 2);
  });
}
