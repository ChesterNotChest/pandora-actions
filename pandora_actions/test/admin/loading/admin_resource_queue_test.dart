import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pandora_actions/admin/loading/admin_preparation_environment.dart';
import 'package:pandora_actions/admin/loading/admin_static_resource_queue.dart';
import 'package:pandora_actions/admin/loading/admin_web_font_registry.dart';

Uint8List _bytes(List<int> values) => Uint8List.fromList(values);

String _sha(List<int> values) => sha256.convert(values).toString();

AdminRuntimeAssetManifest _manifest() => AdminRuntimeAssetManifest.fromJson({
  'schemaVersion': 1,
  'engine': {'version': 'e' * 64},
  'code': {
    'main': {'sha256': 'm' * 64},
  },
  'assets': [
    {
      'path': 'icons/a.png',
      'url': 'icons/a.png',
      'sha256': _sha([1, 2, 3]),
      'bytes': 3,
      'category': 'image',
      'immutable': false,
    },
    {
      'path': 'icons/b.png',
      'url': 'icons/b.png',
      'sha256': _sha([4, 5, 6]),
      'bytes': 3,
      'category': 'image',
      'immutable': false,
    },
    {
      'path': 'assets/shaders/a.frag',
      'url': 'assets/shaders/a.frag',
      'sha256': _sha([7, 8, 9]),
      'bytes': 3,
      'category': 'other',
      'immutable': false,
    },
    {
      'path': 'icons/a-dup.png',
      'url': 'icons/a.png',
      'sha256': _sha([1, 2, 3]),
      'bytes': 3,
      'category': 'image',
      'immutable': false,
    },
    {
      'path': 'assets/fonts/font.ttf',
      'url': 'assets/fonts/font.ttf',
      'sha256': _sha([9]),
      'bytes': 1,
      'category': 'font',
      'immutable': false,
    },
    {
      'path': 'canvaskit/x.js',
      'url': 'canvaskit/x.js',
      'sha256': _sha([10]),
      'bytes': 1,
      'category': 'engine',
      'immutable': true,
    },
  ],
  'excluded': <Object>[],
}, baseUri: Uri.parse('https://example.test/admins/'));

class _FakeFetch {
  final Map<String, Uint8List> payloads = {
    'icons/a.png': _bytes([1, 2, 3]),
    'icons/b.png': _bytes([4, 5, 6]),
    'assets/shaders/a.frag': _bytes([7, 8, 9]),
  };
  final Set<String> failPaths = {};
  final Map<String, Completer<void>> gates = {};
  final Map<String, int> calls = {};
  int active = 0;
  int maxActive = 0;

  int get total => calls.values.fold(0, (sum, value) => sum + value);

  Future<Uint8List> call(Uri uri) async {
    final relative = uri.path.replaceFirst('/admins/', '');
    calls[relative] = (calls[relative] ?? 0) + 1;
    active += 1;
    maxActive = active > maxActive ? active : maxActive;
    try {
      final gate = gates[relative];
      if (gate != null) await gate.future;
      if (failPaths.contains(relative)) {
        throw StateError('injected failure: $relative');
      }
      return payloads[relative]!;
    } finally {
      active -= 1;
    }
  }
}

void main() {
  test('nestedDeepLinkUsesDocumentBase', () async {
    final requested = <Uri>[];
    final client = MockClient((request) async {
      requested.add(request.url);
      if (request.url.path.endsWith('/web-fonts.json')) {
        return http.Response(
          jsonEncode(<String, Object?>{
            'schemaVersion': 2,
            'sourceSha256': 'source',
            'fallbackBaseUrl': 'assets/fonts/v1/',
            'primaryPath': 'assets/fonts/v1/NotoSansSC.ttf',
            'primaryFamily': 'NotoSansSC',
            'shards': <String, Object?>{
              'NotoSansSC.ttf': 'primary',
              'web-01.woff2': 'shard',
            },
            'shardFamilies': <String, Object?>{
              'web-01.woff2': 'NotoSansSC-web-01',
            },
            'shardRanges': <String, Object?>{},
            'candidateMap': <String, Object?>{},
            'budgets': <String, Object?>{},
          }),
          200,
        );
      }
      return http.Response(
        jsonEncode(<String, Object?>{
          'schemaVersion': 1,
          'engine': <String, Object?>{'version': 'e' * 64},
          'code': <String, Object?>{
            'main': <String, Object?>{'sha256': 'm' * 64},
          },
          'assets': <Object?>[],
        }),
        200,
      );
    });

    debugResetAdminPreparationEnvironment(
      documentBase: Uri.parse('https://example.test/admins/'),
    );
    try {
      final font = await loadAdminWebFontManifest(client: client);
      final runtime = await loadAdminRuntimeAssetManifest(client: client);

      expect(
        requested.map((uri) => uri.path),
        containsAll(<String>[
          '/admins/web-fonts.json',
          '/admins/admin-web-runtime.json',
        ]),
      );
      expect(
        font.urlFor('web-01.woff2').path,
        '/admins/assets/fonts/v1/web-01.woff2',
      );
      expect(runtime.resolve('icons/a.png').path, '/admins/icons/a.png');
      expect(requested.every((uri) => uri.path.startsWith('/admins/')), isTrue);
      expect(
        requested.any((uri) => uri.path.startsWith('/admins/goals/')),
        isFalse,
      );
    } finally {
      debugResetAdminPreparationEnvironment();
    }
  });

  test('startsAfterLoginReadyAndPreparesAllResources', () async {
    final manifest = _manifest();
    final fetch = _FakeFetch();
    final queue = AdminStaticResourceQueue(
      manifest: manifest,
      fetch: fetch.call,
    );
    expect(queue.totalCount, 4);
    expect(queue.assets.map((asset) => asset.path), [
      'icons/a.png',
      'icons/b.png',
      'assets/shaders/a.frag',
      'icons/a-dup.png',
    ]);
    expect(queue.isReady, isFalse);
    expect(fetch.total, 0);

    final first = queue.prepare();
    final second = queue.prepare();
    expect(identical(first, second), isTrue);
    await first;

    expect(queue.isReady, isTrue);
    expect(queue.error, isNull);
    expect(queue.preparedCount, 4);
    expect(queue.completedPaths, [
      'assets/shaders/a.frag',
      'icons/a-dup.png',
      'icons/a.png',
      'icons/b.png',
    ]);
    expect(fetch.maxActive, lessThanOrEqualTo(2));
    expect(fetch.calls.keys.toSet(), {
      'icons/a.png',
      'icons/b.png',
      'assets/shaders/a.frag',
    });
    await queue.prepare();
    expect(fetch.total, 3, reason: 'ready queue must not refetch');
  });

  test('reusesInFlightAndCompletedResources', () async {
    final manifest = _manifest();
    final fetch = _FakeFetch();
    final gate = Completer<void>();
    fetch.gates['icons/a.png'] = gate;
    final queue = AdminStaticResourceQueue(
      manifest: manifest,
      fetch: fetch.call,
    );
    final ready = queue.prepare();
    await Future<void>.delayed(const Duration(milliseconds: 10));
    expect(queue.isReady, isFalse);
    expect(fetch.calls['icons/a.png'], 1);
    expect(identical(queue.prepare(), ready), isTrue);
    gate.complete();
    await ready;
    expect(queue.isReady, isTrue);
    expect(fetch.calls['icons/a.png'], 1);
    expect(fetch.total, 3, reason: 'duplicate URL is fetched once');

    AdminStaticResourceQueue.resetShared();
    final sharedFetch = _FakeFetch();
    final sharedA = AdminStaticResourceQueue.sharedFor(
      manifest,
      fetch: sharedFetch.call,
    );
    final sharedB = AdminStaticResourceQueue.sharedFor(
      manifest,
      fetch: sharedFetch.call,
    );
    expect(identical(sharedA, sharedB), isTrue);
    await sharedA.prepare();
    expect(sharedA.isReady, isTrue);
    expect(sharedFetch.total, 3, reason: 'shared completed state is reused');
  });

  test('failurePauseResumeAndRequiredPreparation', () async {
    final manifest = _manifest();
    final fetch = _FakeFetch()..failPaths.add('icons/b.png');
    final queue = AdminStaticResourceQueue(
      manifest: manifest,
      fetch: fetch.call,
    );
    await expectLater(queue.prepare(), throwsA(isA<StateError>()));
    expect(queue.isReady, isFalse);
    expect(queue.error, isA<StateError>());
    final completedBeforeRetry = queue.preparedCount;
    expect(completedBeforeRetry, greaterThan(0));
    fetch.failPaths.clear();
    await queue.retry();
    expect(queue.isReady, isTrue);
    expect(queue.error, isNull);
    expect(queue.preparedCount, 4);
    expect(fetch.calls['icons/a.png'], 1);
    expect(fetch.calls['icons/b.png'], 2);
    expect(fetch.calls['assets/shaders/a.frag'], 1);

    final hiddenFetch = _FakeFetch();
    final hidden = AdminStaticResourceQueue(
      manifest: manifest,
      fetch: hiddenFetch.call,
    );
    hidden.setPageVisible(false);
    final hiddenReady = hidden.prepare();
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(hidden.isPaused, isTrue);
    expect(hiddenFetch.total, 0);
    hidden.setPageVisible(true);
    await hiddenReady;
    expect(hidden.isReady, isTrue);

    final saveDataFetch = _FakeFetch();
    final saveData = AdminStaticResourceQueue(
      manifest: manifest,
      fetch: saveDataFetch.call,
    );
    saveData.setSaveData(true);
    final saveDataReady = saveData.prepare();
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(saveData.isPaused, isTrue);
    expect(saveDataFetch.total, 0);
    saveData.markRequired();
    await saveDataReady;
    expect(saveData.isReady, isTrue);
    expect(saveDataFetch.total, 3);

    final requiredHiddenFetch = _FakeFetch();
    final requiredHidden = AdminStaticResourceQueue(
      manifest: manifest,
      fetch: requiredHiddenFetch.call,
    );
    requiredHidden.setPageVisible(false);
    requiredHidden.markRequired();
    final requiredHiddenReady = requiredHidden.prepare();
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(requiredHidden.isPaused, isTrue);
    expect(requiredHiddenFetch.total, 0);
    requiredHidden.setPageVisible(true);
    await requiredHiddenReady;
    expect(requiredHidden.isReady, isTrue);
  });
}
