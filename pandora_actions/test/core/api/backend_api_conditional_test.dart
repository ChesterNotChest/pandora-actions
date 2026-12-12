import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pandora_actions/core/api/backend_api.dart';
import 'package:pandora_actions/core/errors/app_failure.dart';

import '../auth/fakes.dart';

http.Response page(int value, String etag, {List<int> items = const []}) =>
    http.Response(
      jsonEncode({
        'success': true,
        'data': {
          'items': items
              .map(
                (id) => {
                  'id': id,
                  'title': 'notice $id',
                  'summary': 'summary',
                  'eventType': 'TASK_ASSIGNED',
                  'occurredAt': '2026-11-03T01:00:00.000Z',
                  'targetAvailability': 'AVAILABLE',
                  'canVisitTarget': true,
                  'canProcess': false,
                },
              )
              .toList(),
          'page': 0,
          'size': 20,
          'total': value,
          'last': true,
        },
      }),
      200,
      headers: {'content-type': 'application/json', 'etag': etag},
    );

Future<ConditionalReadResult> poll(BackendApi api) => api.invokeConditional(
  cacheKey: 'notifications:0',
  request: (client, auth, etag) => client.apiNotificationsGet(
    authorization: auth,
    ifNoneMatch: etag,
    page: 0,
    size: 20,
  ),
);

Future<dynamic> full(BackendApi api) => api.invokeFull(
  cacheKey: 'notifications:0',
  request: (client, auth) =>
      client.apiNotificationsGet(authorization: auth, page: 0, size: 20),
);

void main() {
  for (final status in [200, 304]) {
    test('退出后同令牌重新登录拒绝迟到$status并清空缓存', () async {
      final auth = FakeAuthRepository(session: fakeSession(token: 'same'));
      final runtime = fakeRuntimeHandle(
        repository: auth,
        defines: {'PANDORA_API_BASE_URL': 'https://example.test'},
      );
      await runtime.session.login(username: 'a', password: 'a');
      final delayed = Completer<http.Response>();
      final headers = <String?>[];
      final client = MockClient((request) async {
        headers.add(request.headers['If-None-Match']);
        if (headers.length == 2) return delayed.future;
        return page(headers.length, '"v${headers.length}"');
      });
      final api = BackendApi.fromRuntime(runtime, httpClient: client);
      addTearDown(() {
        api.close();
        runtime.dispose();
        client.close();
      });
      await full(api);
      final old = poll(api);
      final rejected = expectLater(
        old,
        throwsA(
          isA<AppFailure>().having(
            (f) => f.kind,
            'kind',
            FailureKind.cancelled,
          ),
        ),
      );
      await Future<void>.delayed(Duration.zero);
      expect(await runtime.session.logout(), isTrue);
      await runtime.session.login(username: 'a', password: 'a');
      delayed.complete(
        status == 304 ? http.Response('', 304) : page(99, '"stale"'),
      );
      await rejected;
      final newSessionResult = await poll(api);
      expect(newSessionResult.data['total'], 3);
      expect(newSessionResult.notModified, isFalse);
      expect(headers, [null, '"v1"', null]);
      api.close();
    });
  }
  test('TLS失败不清会话不清缓存', () async {
    final headers = <String?>[];
    var unauthorized = 0;
    final client = MockClient((request) async {
      headers.add(request.headers['If-None-Match']);
      if (headers.length == 1) return page(5, '"valid"');
      if (headers.length == 2) throw const HandshakeException('TLS failure');
      return http.Response('', 304);
    });
    final api = BackendApi(
      baseUrl: Uri.parse('https://example.test'),
      token: () => 'a',
      httpClient: client,
      onUnauthorized: () => unauthorized++,
    );
    addTearDown(() {
      api.close();
      client.close();
    });
    await full(api);
    await expectLater(
      poll(api),
      throwsA(
        isA<AppFailure>().having((f) => f.kind, 'kind', FailureKind.network),
      ),
    );
    expect((await poll(api)).data['total'], 5);
    expect(headers, [null, '"valid"', '"valid"']);
    expect(unauthorized, 0);
  });
  test('换账号后迟到响应被拒且新账号不发送旧ETag', () async {
    final delayed = Completer<http.Response>();
    final headers = <String?>[];
    var account = 'a';
    final client = MockClient((request) async {
      headers.add(request.headers['If-None-Match']);
      switch (headers.length) {
        case 1:
          return page(1, '"a"');
        case 2:
          return delayed.future;
        case 3:
          return page(2, '"b"');
        default:
          return http.Response('', 304);
      }
    });
    final api = BackendApi(
      baseUrl: Uri.parse('https://example.test'),
      token: () => account,
      httpClient: client,
    );
    addTearDown(() {
      api.close();
      client.close();
    });
    await full(api);
    final old = poll(api);
    final rejected = expectLater(
      old,
      throwsA(
        isA<AppFailure>().having((f) => f.kind, 'kind', FailureKind.cancelled),
      ),
    );
    await Future<void>.delayed(Duration.zero);
    account = 'b';
    expect((await poll(api)).data['total'], 2);
    delayed.complete(http.Response('', 304));
    await rejected;
    expect((await poll(api)).data['total'], 2);
    expect(headers, [null, '"a"', null, '"b"']);
  });
  test('主动完整读取后迟到304不重试或回放旧缓存', () async {
    final delayed = Completer<http.Response>();
    final headers = <String?>[];
    final client = MockClient((request) async {
      headers.add(request.headers['If-None-Match']);
      switch (headers.length) {
        case 1:
          return page(1, '"old"');
        case 2:
          return delayed.future;
        case 3:
          return page(2, '"new"');
        default:
          return http.Response('', 304);
      }
    });
    final api = BackendApi(
      baseUrl: Uri.parse('https://example.test'),
      token: () => 'a',
      httpClient: client,
    );
    addTearDown(() {
      api.close();
      client.close();
    });
    await full(api);
    final old = poll(api);
    final rejected = expectLater(
      old,
      throwsA(
        isA<AppFailure>().having((f) => f.kind, 'kind', FailureKind.cancelled),
      ),
    );
    await Future<void>.delayed(Duration.zero);
    await full(api);
    delayed.complete(http.Response('', 304));
    await rejected;
    expect((await poll(api)).data['total'], 2);
    expect(headers, [null, '"old"', null, '"new"']);
  });
  test('200完整替换不合并旧items', () async {
    var calls = 0;
    final headers = <String?>[];
    final client = MockClient((request) async {
      headers.add(request.headers['If-None-Match']);
      calls++;
      return calls == 1
          ? page(3, '"old"', items: [1, 2, 3])
          : calls == 2
          ? page(1, '"new"', items: [4])
          : http.Response('', 304);
    });
    final api = BackendApi(
      baseUrl: Uri.parse('https://example.test'),
      token: () => 'a',
      httpClient: client,
    );
    addTearDown(() {
      api.close();
      client.close();
    });
    await poll(api);
    final changed = (await poll(api)).data;
    expect(changed['total'], 1);
    expect((changed['items'] as List).map((item) => item['id']), [4]);
    expect(changed['last'], isTrue);
    final cached = (await poll(api)).data;
    expect(cached['total'], 1);
    expect((cached['items'] as List).map((item) => item['id']), [4]);
    expect(headers, [null, '"old"', '"new"']);
  });

  test('主动完整读取播种同一查询缓存', () async {
    final headers = <String?>[];
    final client = MockClient((request) async {
      headers.add(request.headers['If-None-Match']);
      return headers.length == 1 ? page(2, '"full"') : http.Response('', 304);
    });
    final api = BackendApi(
      baseUrl: Uri.parse('https://example.test'),
      token: () => 'a',
      httpClient: client,
    );
    addTearDown(() {
      api.close();
      client.close();
    });
    expect((await full(api))['total'], 2);
    expect((await poll(api)).data['total'], 2);
    expect(headers, [null, '"full"']);
  });
  test('304无缓存重试普通GET', () async {
    final headers = <String?>[];
    final client = MockClient((request) async {
      headers.add(request.headers['If-None-Match']);
      return headers.length == 1 ? http.Response('', 304) : page(4, '"new"');
    });
    final api = BackendApi(
      baseUrl: Uri.parse('https://example.test'),
      token: () => 'a',
      httpClient: client,
    );
    addTearDown(() {
      api.close();
      client.close();
    });
    expect((await poll(api)).data['total'], 4);
    expect(headers, [null, null]);
  });

  test('重复304按响应损坏失败不登出', () async {
    var calls = 0;
    var unauthorized = 0;
    final client = MockClient((_) async {
      calls++;
      return http.Response('', 304);
    });
    final api = BackendApi(
      baseUrl: Uri.parse('https://example.test'),
      token: () => 'a',
      httpClient: client,
      onUnauthorized: () => unauthorized++,
    );
    addTearDown(() {
      api.close();
      client.close();
    });
    await expectLater(
      poll(api),
      throwsA(
        isA<AppFailure>().having(
          (f) => f.kind,
          'kind',
          FailureKind.malformedResponse,
        ),
      ),
    );
    expect(calls, 2);
    expect(unauthorized, 0);
  });

  for (final status in [401, 403]) {
    test(status == 401 ? '401清空缓存并触发会话失效' : '403清空缓存但保留会话', () async {
      final headers = <String?>[];
      var unauthorized = 0;
      final client = MockClient((request) async {
        headers.add(request.headers['If-None-Match']);
        if (headers.length == 2) {
          return http.Response(
            '{}',
            status,
            headers: {'content-type': 'application/json'},
          );
        }
        return page(headers.length, '"tag"');
      });
      final api = BackendApi(
        baseUrl: Uri.parse('https://example.test'),
        token: () => 'a',
        httpClient: client,
        onUnauthorized: () => unauthorized++,
      );
      addTearDown(() {
        api.close();
        client.close();
      });
      await full(api);
      await expectLater(
        poll(api),
        throwsA(
          isA<AppFailure>().having(
            (f) => f.kind,
            'kind',
            status == 401 ? FailureKind.unauthorized : FailureKind.forbidden,
          ),
        ),
      );
      await poll(api);
      expect(headers, [null, '"tag"', null]);
      expect(unauthorized, status == 401 ? 1 : 0);
    });
  }
  test('首次轮询200播种缓存供下一次304复用', () async {
    final headers = <String?>[];
    final httpClient = MockClient((request) async {
      headers.add(request.headers['If-None-Match']);
      return headers.length == 1 ? page(3, '"first"') : http.Response('', 304);
    });
    final api = BackendApi(
      baseUrl: Uri.parse('https://example.test'),
      token: () => 'a',
      httpClient: httpClient,
    );
    addTearDown(() {
      api.close();
      httpClient.close();
    });
    final initial = await poll(api);
    final unchanged = await poll(api);
    expect(initial.notModified, isFalse);
    expect(unchanged.notModified, isTrue);
    expect(identical(initial.data, unchanged.data), isTrue);
    expect(headers, [null, '"first"']);
  });

  test('旧代次200不覆盖新缓存', () async {
    final oldResponse = Completer<http.Response>();
    var requests = 0;
    final httpClient = MockClient((_) async {
      switch (++requests) {
        case 1:
          return page(1, '"old"');
        case 2:
          return oldResponse.future;
        case 3:
          return page(2, '"new"');
        default:
          return http.Response('', 304);
      }
    });
    final api = BackendApi(
      baseUrl: Uri.parse('https://example.test'),
      token: () => 'a',
      httpClient: httpClient,
    );
    addTearDown(() {
      api.close();
      httpClient.close();
    });
    await full(api);
    final old = poll(api);
    final rejected = expectLater(
      old,
      throwsA(
        isA<AppFailure>().having((f) => f.kind, 'kind', FailureKind.cancelled),
      ),
    );
    await Future<void>.delayed(Duration.zero);
    expect((await full(api))['total'], 2);
    oldResponse.complete(page(9, '"stale"'));
    await rejected;
    final result = await poll(api);
    expect(result.notModified, isTrue);
    expect(result.data['total'], 2);
    expect(requests, 4);
  });

  test('超时不当作304不回放旧数据', () async {
    var calls = 0;
    final never = Completer<http.Response>();
    final httpClient = MockClient(
      (_) async => ++calls == 1 ? page(1, '"a"') : never.future,
    );
    final api = BackendApi(
      baseUrl: Uri.parse('https://example.test'),
      token: () => 'a',
      httpClient: httpClient,
      requestTimeout: const Duration(milliseconds: 50),
    );
    addTearDown(() {
      api.close();
      httpClient.close();
    });
    await full(api);
    await expectLater(
      poll(api),
      throwsA(
        isA<AppFailure>().having((f) => f.kind, 'kind', FailureKind.timeout),
      ),
    );
  });
}
