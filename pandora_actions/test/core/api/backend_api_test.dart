import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pandora_actions/core/api/backend_api.dart';
import 'package:pandora_actions/core/api/generated/openapi.swagger.dart' as gen;
import 'package:pandora_actions/core/errors/app_failure.dart';
import 'package:pandora_actions/core/runtime/client_endpoint.dart';

import '../auth/fakes.dart';

http.Response _json(Object body, int status) => http.Response(
  jsonEncode(body),
  status,
  headers: const <String, String>{'content-type': 'application/json'},
);

Map<String, Object?> _success(Object? data) => <String, Object?>{
  'success': true,
  'data': data,
  'error': null,
};

Map<String, Object?> _error(
  String code,
  String message, {
  Map<String, String> fields = const <String, String>{},
  Object? data,
}) => <String, Object?>{
  'success': false,
  'data': data,
  'error': <String, Object?>{
    'code': code,
    'message': message,
    'fields': fields,
  },
};

BackendApi _api(
  MockClient client, {
  String? token = 'token-1',
  void Function()? onUnauthorized,
  Duration timeout = const Duration(seconds: 2),
}) => BackendApi(
  baseUrl: Uri.parse('http://backend.test:8080'),
  token: () => token,
  httpClient: client,
  onUnauthorized: onUnauthorized,
  requestTimeout: timeout,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('BackendApi 成功解包', () {
    test('generated DTO 递归转为普通 JSON；分页参数真实发出', () async {
      late http.Request seen;
      final client = MockClient((request) async {
        seen = request;
        return _json(
          _success(<String, Object?>{
            'items': <Object?>[
              <String, Object?>{
                'userId': 1,
                'username': 'alice',
                'realName': '爱丽丝',
                'age': 30,
                'position': '员工',
                'phone': '0010',
                'mbti': 'INFP',
                'status': 'ENABLED',
              },
            ],
            'page': 1,
            'size': 20,
            'total': 21,
            'last': false,
          }),
          200,
        );
      });
      final api = _api(client);
      addTearDown(api.close);

      final dynamic data = await api.invoke(
        (c, a) => c.apiUsersGet(authorization: a, page: 1, size: 20),
      );

      expect(seen.url.path, '/api/users');
      expect(seen.url.queryParameters['page'], '1');
      expect(seen.url.queryParameters['size'], '20');
      expect(seen.headers['Authorization'], 'Bearer token-1');
      expect(data, isA<Map>());
      final items = (data as Map)['items'];
      expect(items, isA<List>());
      expect((items as List).single, isA<Map>());
      expect((items.single as Map)['username'], 'alice');
      expect((items.single as Map)['mbti'], 'INFP');
    });

    test('success=true 且 data=null 返回 null，不伪造空对象', () async {
      final client = MockClient((request) async => _json(_success(null), 200));
      final api = _api(client);
      addTearDown(api.close);

      final data = await api.invoke(
        (c, a) => c.apiAuthLogoutPost(authorization: a),
      );

      expect(data, isNull);
    });
  });

  group('BackendApi 非 2xx 错误体', () {
    test('Chopper 把 JSON 放在 error/bodyString：仍解码稳定 code/message', () async {
      var unauthorizedCalls = 0;
      final client = MockClient(
        (request) async => _json(_error('UNAUTHENTICATED', '登录信息无效或已过期'), 401),
      );
      final api = _api(client, onUnauthorized: () => unauthorizedCalls++);
      addTearDown(api.close);

      final failure = await _captureFailure(api);

      expect(failure.kind, FailureKind.unauthorized);
      expect(failure.code, 'UNAUTHENTICATED');
      expect(failure.message, '登录信息无效或已过期');
      expect(failure.statusCode, 401);
      expect(unauthorizedCalls, 1);
    });

    test('管理端准入 403 的 adminAdmission 标记成为 admissionDenied', () async {
      var unauthorizedCalls = 0;
      final client = MockClient(
        (request) async => _json(
          _error(
            'FORBIDDEN',
            '管理端准入已失效',
            fields: <String, String>{'adminAdmission': 'DENIED'},
          ),
          403,
        ),
      );
      final api = _api(client, onUnauthorized: () => unauthorizedCalls++);
      addTearDown(api.close);

      final failure = await _captureFailure(api);

      expect(failure.kind, FailureKind.admissionDenied);
      expect(failure.statusCode, 403);
      expect(failure.message, '管理端准入已失效');
      expect(unauthorizedCalls, 0);
    });

    test('普通 403 仍是 forbidden，不触发会话清理', () async {
      var unauthorizedCalls = 0;
      final client = MockClient(
        (request) async => _json(_error('FORBIDDEN', '无权限执行此操作'), 403),
      );
      final api = _api(client, onUnauthorized: () => unauthorizedCalls++);
      addTearDown(api.close);

      final failure = await _captureFailure(api);

      expect(failure.kind, FailureKind.forbidden);
      expect(unauthorizedCalls, 0);
    });

    test('400 字段错误保留 fieldName', () async {
      final client = MockClient(
        (request) async => _json(
          _error(
            'VALIDATION_FAILED',
            '请求参数校验失败',
            fields: <String, String>{'username': '登录名不能为空'},
          ),
          400,
        ),
      );
      final api = _api(client);
      addTearDown(api.close);

      final failure = await _captureFailure(api);

      expect(failure.kind, FailureKind.validation);
      expect(failure.fieldName, 'username');
      expect(failure.code, 'VALIDATION_FAILED');
      expect(failure.fields['username'], '登录名不能为空');
    });

    test('日志分阶段失败：非 2xx data 保存在 BackendFailurePayload，失败仍是失败', () async {
      final journal = <String, Object?>{
        'id': 9,
        'date': '2026-10-18',
        'content': '今天的工作',
      };
      final generation = <String, Object?>{
        'success': false,
        'message': '模型暂不可用',
      };
      final client = MockClient(
        (request) async => _json(
          _error(
            'AI_UPSTREAM_FAILED',
            '报告生成失败',
            data: <String, Object?>{
              'saved': true,
              'journal': journal,
              'generation': generation,
            },
          ),
          502,
        ),
      );
      final api = _api(client);
      addTearDown(api.close);

      final failure = await _captureJournalFailure(api);

      expect(failure.kind, FailureKind.server);
      expect(failure.code, 'AI_UPSTREAM_FAILED');
      expect(failure.cause, isA<BackendFailurePayload>());
      final payload = failure.cause as BackendFailurePayload;
      expect(payload.data, isA<Map>());
      final data = payload.data as Map;
      expect(data['saved'], isTrue);
      expect((data['journal'] as Map)['content'], '今天的工作');
      expect((data['generation'] as Map)['success'], isFalse);
      // 安全 toString 不输出原文/正文。
      expect(payload.toString(), isNot(contains('今天的工作')));
      expect(payload.toString(), contains('hasData: true'));
    });

    test('2xx success=false 的 data 同样保留为失败载荷', () async {
      final client = MockClient(
        (request) async => _json(
          _error(
            'AI_UPSTREAM_FAILED',
            '报告生成失败',
            data: <String, Object?>{'saved': true, 'journal': null},
          ),
          200,
        ),
      );
      final api = _api(client);
      addTearDown(api.close);

      final failure = await _captureJournalFailure(api);

      expect(failure.kind, FailureKind.server);
      expect(failure.cause, isA<BackendFailurePayload>());
      expect(
        ((failure.cause as BackendFailurePayload).data as Map)['saved'],
        isTrue,
      );
    });
  });

  group('BackendApi 传输出错', () {
    test('超时映射 timeout', () async {
      final client = MockClient((request) async => throw TimeoutException('x'));
      final api = _api(client);
      addTearDown(api.close);

      final failure = await _captureFailure(api);

      expect(failure.kind, FailureKind.timeout);
    });

    test('http.ClientException 映射 network', () async {
      final client = MockClient(
        (request) async => throw http.ClientException('connection refused'),
      );
      final api = _api(client);
      addTearDown(api.close);

      final failure = await _captureFailure(api);

      expect(failure.kind, FailureKind.network);
    });
  });

  group('BackendApi.fromRuntime 会话回调', () {
    test('普通 403 不清会话；准入 403 清管理端会话', () async {
      final store = FailingSessionStore();
      final repo = FakeAuthRepository(
        endpoint: ClientEndpoint.admin,
        session: fakeAdminSession(token: 'admin-token'),
      );
      final handle = fakeRuntimeHandle(
        endpoint: ClientEndpoint.admin,
        repository: repo,
        store: store,
        defines: const <String, String>{
          'PANDORA_API_BASE_URL': 'http://backend.test:8080',
        },
      );
      addTearDown(handle.dispose);
      await handle.session.login(username: 'admin', password: 'pw');
      expect(handle.session.isSignedIn, isTrue);

      final ordinary = BackendApi.fromRuntime(
        handle,
        httpClient: MockClient(
          (request) async => _json(_error('FORBIDDEN', '普通业务无权'), 403),
        ),
      );
      await _captureFailure(ordinary);
      expect(handle.session.isSignedIn, isTrue);

      final admitted = BackendApi.fromRuntime(
        handle,
        httpClient: MockClient(
          (request) async => _json(
            _error(
              'FORBIDDEN',
              '管理端准入已失效',
              fields: <String, String>{'adminAdmission': 'DENIED'},
            ),
            403,
          ),
        ),
      );
      await _captureFailure(admitted);
      await _settle();
      expect(handle.session.isSignedIn, isFalse);
      expect(store.stored, isNull);
    });

    test('旧请求的 401 不清掉后来登录的新会话', () async {
      final store = FailingSessionStore();
      final repo = FakeAuthRepository(
        endpoint: ClientEndpoint.field,
        session: fakeSession(token: 'old-token'),
      );
      final handle = fakeRuntimeHandle(
        repository: repo,
        store: store,
        defines: const <String, String>{
          'PANDORA_API_BASE_URL': 'http://backend.test:8080',
        },
      );
      addTearDown(handle.dispose);
      await handle.session.login(username: 'alice', password: 'pw');
      expect(handle.session.session?.token, 'old-token');

      final completer = Completer<http.Response>();
      final requestSeen = Completer<void>();
      final api = BackendApi.fromRuntime(
        handle,
        httpClient: MockClient((request) {
          if (!requestSeen.isCompleted) {
            requestSeen.complete();
          }
          return completer.future;
        }),
      );
      final requestFuture = api.invoke(
        (c, a) => c.apiUsersGet(authorization: a),
      );
      await requestSeen.future;

      repo.session = fakeSession(token: 'new-token');
      await handle.session.login(username: 'alice', password: 'pw');
      expect(handle.session.session?.token, 'new-token');

      completer.complete(_json(_error('UNAUTHENTICATED', '旧凭据失效'), 401));
      await expectLater(requestFuture, throwsA(isA<AppFailure>()));
      await _settle();

      expect(handle.session.isSignedIn, isTrue);
      expect(handle.session.session?.token, 'new-token');
      expect(store.stored, isNotNull);
    });

    test('当前凭据的 401 清除会话', () async {
      final store = FailingSessionStore();
      final repo = FakeAuthRepository(session: fakeSession(token: 'current'));
      final handle = fakeRuntimeHandle(
        repository: repo,
        store: store,
        defines: const <String, String>{
          'PANDORA_API_BASE_URL': 'http://backend.test:8080',
        },
      );
      addTearDown(handle.dispose);
      await handle.session.login(username: 'alice', password: 'pw');

      final api = BackendApi.fromRuntime(
        handle,
        httpClient: MockClient(
          (request) async => _json(_error('UNAUTHENTICATED', '凭据失效'), 401),
        ),
      );
      await _captureFailure(api);
      await _settle();

      expect(handle.session.isSignedIn, isFalse);
      expect(store.stored, isNull);
    });

    test('未配置基地址时拒绝创建，不退回本机假地址', () {
      final handle = fakeRuntimeHandle(defines: const <String, String>{});
      addTearDown(handle.dispose);
      expect(() => BackendApi.fromRuntime(handle), throwsStateError);
    });
  });
}

Future<AppFailure> _captureFailure(BackendApi api) async {
  try {
    await api.invoke((c, a) => c.apiUsersGet(authorization: a));
  } on AppFailure catch (failure) {
    return failure;
  }
  fail('请求应失败，但返回了成功结果');
}

Future<AppFailure> _captureJournalFailure(BackendApi api) async {
  try {
    await api.invoke(
      (c, a) => c.apiJournalsDailyPut(
        authorization: a,
        body: gen.JournalWrite(
          creatorId: 7,
          date: DateTime.utc(2026, 10, 18),
          content: '今天的工作',
        ),
      ),
    );
  } on AppFailure catch (failure) {
    return failure;
  }
  fail('请求应失败，但返回了成功结果');
}

Future<void> _settle() async {
  // 会话清理回调使用 unawaited；让它的异步仓储操作完成。
  await Future<void>.delayed(const Duration(milliseconds: 20));
}
