import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pandora_actions/core/api/backend_api.dart';
import 'package:pandora_actions/core/api/conditional_read_cache.dart';
import 'package:pandora_actions/core/errors/app_failure.dart';
import 'package:pandora_actions/field/api/backend_api_field_api.dart';
import 'package:pandora_actions/field/features/notifications/api/notification_api_repository.dart';
import 'package:pandora_actions/field/features/notifications/background/background_notification_poller.dart';

import '../field/notifications/background/background_test_support.dart';

http.Response _page(int total, {String? etag}) => http.Response(
  jsonEncode({
    'success': true,
    'data': {'items': [], 'page': 0, 'size': 20, 'total': total, 'last': true},
  }),
  200,
  headers: {'content-type': 'application/json', 'etag': ?etag},
);

Future<ConditionalReadResult> _poll(
  BackendApiFieldApi api, {
  String key = 'notifications:ALL:ALL:0:20',
}) => api.invokeConditional(
  cacheKey: key,
  request: (client, auth, etag) => client.apiNotificationsGet(
    authorization: auth,
    page: 0,
    size: 20,
    ifNoneMatch: etag,
  ),
);

Future<dynamic> _full(BackendApiFieldApi api) => api.invokeFull(
  cacheKey: 'notifications:ALL:ALL:0:20',
  request: (client, auth) =>
      client.apiNotificationsGet(authorization: auth, page: 0, size: 20),
);

void main() {
  test('在途304的缓存被淘汰时重试一次完整读取', () async {
    final waiting = Completer<void>();
    final release = Completer<void>();
    var conditionalRequests = 0;
    var plainRequests = 0;
    final httpClient = MockClient((request) async {
      if (request.headers['If-None-Match'] != null) {
        conditionalRequests++;
        waiting.complete();
        await release.future;
        return http.Response('', 304);
      }
      plainRequests++;
      return _page(plainRequests, etag: '"a"');
    });
    final backend = BackendApi(
      baseUrl: Uri.parse('https://example.test'),
      token: () => 'access',
      httpClient: httpClient,
    );
    final api = BackendApiFieldApi.forBackground(
      backend: backend,
      currentUserId: () => '1',
    );
    addTearDown(() {
      backend.close();
      httpClient.close();
    });
    await _full(api);
    final pending = _poll(api);
    await waiting.future;
    for (var i = 0; i < 64; i++) {
      await api.invokeFull(
        cacheKey: 'other:$i',
        request: (client, auth) =>
            client.apiNotificationsGet(authorization: auth, page: 0, size: 20),
      );
    }
    release.complete();
    final result = await pending;
    expect(result.notModified, isFalse);
    expect(conditionalRequests, 1);
    expect(plainRequests, 66);
  });

  test('真实条件缓存304可以完成下一轮完整核对', () async {
    var requests = 0;
    final httpClient = MockClient((request) async {
      requests++;
      return request.headers['If-None-Match'] == '"a"'
          ? http.Response('', 304)
          : _page(0, etag: '"a"');
    });
    final backend = BackendApi(
      baseUrl: Uri.parse('https://example.test'),
      token: () => 'access',
      httpClient: httpClient,
    );
    addTearDown(() {
      backend.close();
      httpClient.close();
    });
    final api = BackendApiFieldApi.forBackground(
      backend: backend,
      currentUserId: () => '1',
    );
    final repository = NotificationApiRepository(api);
    addTearDown(repository.dispose);
    final stateStore = memoryStateStore(MemorySecureKeyValueStore());
    final presenter = FakeBackgroundPlatform();
    final poller = BackgroundNotificationPoller(
      gateway: ForegroundNotificationGateway(repository),
      stateStore: stateStore,
      presenter: presenter,
      ownerUserId: '1',
      enableGeneration: 1,
      canPublish: (_) async => true,
    );
    final baseline = await poller.establishBaseline();
    baseline.enabled = true;
    await stateStore.write(baseline);
    final conditioned = await repository.page(0, conditional: true);
    expect(conditioned.total, 0);
    expect(conditioned.notModified, isTrue);
    final result = await poller.poll();
    expect(result.status, BackgroundNotificationPollStatus.completed);
    expect(requests, 4, reason: '完整基线、缓存确认、条件扫描、条件复核各一次');
    expect(presenter.shown, isEmpty);
    expect(presenter.cancelled, isEmpty);
  });

  test('forBackground复用同一BackendApi适配器', () async {
    final requests = <http.Request>[];
    var count = 0;
    final httpClient = MockClient((request) async {
      requests.add(request);
      return count++ == 0 ? _page(0, etag: '"a"') : http.Response('', 304);
    });
    final backend = BackendApi(
      baseUrl: Uri.parse('https://example.test'),
      token: () => 'access',
      httpClient: httpClient,
    );
    addTearDown(() {
      backend.close();
      httpClient.close();
    });
    final api = BackendApiFieldApi.forBackground(
      backend: backend,
      currentUserId: () => '17',
    );
    expect(api.currentUserId, '17');
    final full = await _full(api);
    final unchanged = await _poll(api);
    expect(unchanged.notModified, isTrue);
    expect(identical(unchanged.data, full), isTrue);
    expect(requests.first.headers['If-None-Match'], isNull);
    expect(requests.last.headers['If-None-Match'], '"a"');
    expect(requests.last.headers['Authorization'], 'Bearer access');
    expect(requests.last.url.path, '/api/notifications');
  });

  test('200完整替换且不同查询不共享条件头', () async {
    final requests = <http.Request>[];
    final httpClient = MockClient((request) async {
      requests.add(request);
      return _page(requests.length, etag: '"${requests.length}"');
    });
    final backend = BackendApi(
      baseUrl: Uri.parse('https://example.test'),
      token: () => 'a',
      httpClient: httpClient,
    );
    addTearDown(() {
      backend.close();
      httpClient.close();
    });
    final api = BackendApiFieldApi.forBackground(
      backend: backend,
      currentUserId: () => '1',
    );
    expect((await _poll(api)).data['total'], 1);
    final changed = await _poll(api);
    expect(changed.notModified, isFalse);
    expect(changed.data['total'], 2);
    expect(requests.last.headers['If-None-Match'], '"1"');
    await _poll(api, key: 'notifications:UNREAD:ALL:0:20');
    expect(requests.last.headers['If-None-Match'], isNull);
  });

  test('无缓存304只重试一次完整读取', () async {
    var requests = 0;
    final httpClient = MockClient(
      (_) async => ++requests == 1 ? http.Response('', 304) : _page(0),
    );
    final backend = BackendApi(
      baseUrl: Uri.parse('https://example.test'),
      token: () => 'a',
      httpClient: httpClient,
    );
    addTearDown(() {
      backend.close();
      httpClient.close();
    });
    final api = BackendApiFieldApi.forBackground(
      backend: backend,
      currentUserId: () => '1',
    );
    expect((await _poll(api)).notModified, isFalse);
    expect(requests, 2);
  });

  test('重复无缓存304按损坏响应失败', () async {
    var requests = 0;
    final httpClient = MockClient((_) async {
      requests++;
      return http.Response('', 304);
    });
    final backend = BackendApi(
      baseUrl: Uri.parse('https://example.test'),
      token: () => 'a',
      httpClient: httpClient,
    );
    addTearDown(() {
      backend.close();
      httpClient.close();
    });
    final api = BackendApiFieldApi.forBackground(
      backend: backend,
      currentUserId: () => '1',
    );
    await expectLater(
      _poll(api),
      throwsA(
        isA<AppFailure>().having(
          (f) => f.kind,
          'kind',
          FailureKind.malformedResponse,
        ),
      ),
    );
    expect(requests, 2);
  });

  test('主动刷新后迟到304作废且不重试', () async {
    var count = 0;
    final waiting = Completer<http.Response>();
    final httpClient = MockClient(
      (_) async => switch (++count) {
        1 => _page(1, etag: '"a"'),
        2 => waiting.future,
        _ => _page(2, etag: '"b"'),
      },
    );
    final backend = BackendApi(
      baseUrl: Uri.parse('https://example.test'),
      token: () => 'a',
      httpClient: httpClient,
    );
    addTearDown(() {
      backend.close();
      httpClient.close();
    });
    final api = BackendApiFieldApi.forBackground(
      backend: backend,
      currentUserId: () => '1',
    );
    await _full(api);
    final old = _poll(api);
    final checked = expectLater(
      old,
      throwsA(
        isA<AppFailure>().having((f) => f.kind, 'kind', FailureKind.cancelled),
      ),
    );
    await Future<void>.delayed(Duration.zero);
    expect((await _full(api))['total'], 2);
    waiting.complete(http.Response('', 304));
    await checked;
    expect(count, 3);
  });

  test('切换凭据不复用旧账号缓存', () async {
    var token = 'a';
    final requests = <http.Request>[];
    final httpClient = MockClient((r) async {
      requests.add(r);
      return _page(0, etag: '"a"');
    });
    final backend = BackendApi(
      baseUrl: Uri.parse('https://example.test'),
      token: () => token,
      httpClient: httpClient,
    );
    addTearDown(() {
      backend.close();
      httpClient.close();
    });
    final api = BackendApiFieldApi.forBackground(
      backend: backend,
      currentUserId: () => '1',
    );
    await _full(api);
    token = 'b';
    await _poll(api);
    expect(requests.last.headers['If-None-Match'], isNull);
    expect(requests.last.headers['Authorization'], 'Bearer b');
  });

  for (final status in [401, 403]) {
    test('$status清缓存且403不触发登出', () async {
      var phase = 0;
      var unauthorized = 0;
      final requests = <http.Request>[];
      final httpClient = MockClient((request) async {
        requests.add(request);
        if (phase++ == 1) {
          return http.Response(
            jsonEncode({
              'success': false,
              'error': {
                'code': status == 401 ? 'UNAUTHENTICATED' : 'FORBIDDEN',
              },
            }),
            status,
            headers: {'content-type': 'application/json'},
          );
        }
        return _page(0, etag: '"a"');
      });
      final backend = BackendApi(
        baseUrl: Uri.parse('https://example.test'),
        token: () => 'a',
        httpClient: httpClient,
        onUnauthorized: () => unauthorized++,
      );
      addTearDown(() {
        backend.close();
        httpClient.close();
      });
      final api = BackendApiFieldApi.forBackground(
        backend: backend,
        currentUserId: () => '1',
      );
      await _full(api);
      await expectLater(
        _poll(api),
        throwsA(
          isA<AppFailure>().having(
            (f) => f.kind,
            'kind',
            status == 401 ? FailureKind.unauthorized : FailureKind.forbidden,
          ),
        ),
      );
      await _poll(api);
      expect(requests.last.headers['If-None-Match'], isNull);
      expect(unauthorized, status == 401 ? 1 : 0);
    });
  }

  test('TLS失败保留缓存但不回放旧数据', () async {
    var phase = 0;
    final requests = <http.Request>[];
    final httpClient = MockClient((request) async {
      requests.add(request);
      if (phase++ == 1) throw const HandshakeException('certificate');
      return phase == 1 ? _page(0, etag: '"a"') : http.Response('', 304);
    });
    final backend = BackendApi(
      baseUrl: Uri.parse('https://example.test'),
      token: () => 'a',
      httpClient: httpClient,
    );
    addTearDown(() {
      backend.close();
      httpClient.close();
    });
    final api = BackendApiFieldApi.forBackground(
      backend: backend,
      currentUserId: () => '1',
    );
    await _full(api);
    await expectLater(
      _poll(api),
      throwsA(
        isA<AppFailure>().having((f) => f.kind, 'kind', FailureKind.network),
      ),
    );
    expect((await _poll(api)).notModified, isTrue);
    expect(requests.last.headers['If-None-Match'], '"a"');
  });

  test('缓存拒绝旧查询与旧会话令牌并有界淘汰', () {
    final cache = ConditionalReadCache(capacity: 2);
    final old = cache.beginRequest('page0');
    final latest = cache.beginRequest('page0');
    expect(cache.write('page0', old, '"old"', 1), isFalse);
    expect(cache.write('page0', latest, '"new"', 2), isTrue);
    for (final key in ['page1', 'page2']) {
      cache.write(key, cache.beginRequest(key), '"$key"', 0);
    }
    expect(cache.read('page0', latest), isNull);
    final token = cache.beginRequest('page2');
    cache.clear();
    expect(cache.read('page2', token), isNull);
    expect(cache.write('page2', token, '"stale"', 0), isFalse);
  });
}
