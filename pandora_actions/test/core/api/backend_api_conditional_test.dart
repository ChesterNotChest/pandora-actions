import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pandora_actions/core/api/backend_api.dart';
import 'package:pandora_actions/core/errors/app_failure.dart';

http.Response page(int value, String etag) => http.Response(
  jsonEncode({
    'success': true,
    'data': {'items': [], 'page': 0, 'size': 20, 'total': value, 'last': true},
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
