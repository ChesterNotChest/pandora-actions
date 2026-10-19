import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pandora_actions/core/api/adapters/auth_repository_adapter.dart';
import 'package:pandora_actions/core/api/backend_api.dart';
import 'package:pandora_actions/core/auth/auth_repository.dart';
import 'package:pandora_actions/core/auth/auth_session.dart';
import 'package:pandora_actions/core/auth/session_user.dart';
import 'package:pandora_actions/core/errors/app_failure.dart';
import 'package:pandora_actions/core/runtime/client_endpoint.dart';
import 'package:pandora_actions/core/runtime/runtime_info.dart';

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
}) => <String, Object?>{
  'success': false,
  'data': null,
  'error': <String, Object?>{
    'code': code,
    'message': message,
    'fields': fields,
  },
};

Map<String, Object?> _userJson() => <String, Object?>{
  'userId': 7,
  'username': 'alice',
  'realName': '爱丽丝',
  'position': '团队长',
};

AuthSession _fieldSession({String token = 'old-token'}) => AuthSession(
  endpoint: ClientEndpoint.field,
  token: token,
  user: const SessionUser(id: '7', username: 'alice', displayName: '爱丽丝'),
  issuedAt: DateTime.utc(2026, 10, 18, 0, 0),
);

AuthSession _adminSession({String token = 'admin-token'}) => AuthSession(
  endpoint: ClientEndpoint.admin,
  token: token,
  user: const SessionUser(
    id: '7',
    username: 'alice',
    displayName: '爱丽丝',
    positionName: '管理员',
  ),
  issuedAt: DateTime.utc(2026, 10, 18, 0, 0),
  adminAdmission: AdminAdmission.granted,
);

BackendAuthRepository _repository(
  MockClient client, {
  ClientEndpoint endpoint = ClientEndpoint.field,
}) {
  final api = BackendApi(
    baseUrl: Uri.parse('http://backend.test:8080'),
    token: () => null,
    httpClient: client,
  );
  addTearDown(api.close);
  return BackendAuthRepository(endpoint: endpoint, api: api);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('BackendAuthRepository 登录', () {
    test('员工端：generated 请求体，服务端身份转会话，准入 notApplicable', () async {
      late http.Request seen;
      final repo = _repository(
        MockClient((request) async {
          seen = request;
          return _json(
            _success(<String, Object?>{
              'token': 'tok-1',
              'expiresAt': '2026-10-18T02:00:00Z',
              'user': _userJson(),
              'adminAdmission': 'NOT_APPLICABLE',
            }),
            200,
          );
        }),
      );

      final session = await repo.login(username: 'alice', password: 'pw');

      expect(seen.url.path, '/api/auth/login');
      final body = jsonDecode(seen.body) as Map<String, dynamic>;
      expect(body['username'], 'alice');
      expect(body['password'], 'pw');
      expect(session.endpoint, ClientEndpoint.field);
      expect(session.token, 'tok-1');
      expect(session.user.id, '7');
      expect(session.user.displayName, '爱丽丝');
      expect(session.user.positionName, '团队长');
      expect(session.expiresAt, DateTime.utc(2026, 10, 18, 2));
      expect(session.adminAdmission, AdminAdmission.notApplicable);
    });

    test('管理端：准入 granted 才返回可进入工作区的会话', () async {
      final repo = _repository(
        MockClient((request) async {
          expect(request.url.path, '/api/admin/auth/login');
          return _json(
            _success(<String, Object?>{
              'token': 'admin-token',
              'expiresAt': '2026-10-18T02:00:00Z',
              'user': _userJson(),
              'adminAdmission': 'GRANTED',
            }),
            200,
          );
        }),
        endpoint: ClientEndpoint.admin,
      );

      final session = await repo.login(username: 'alice', password: 'pw');

      expect(session.endpoint, ClientEndpoint.admin);
      expect(session.adminAdmission, AdminAdmission.granted);
      expect(session.canEnterAdminWorkspace, isTrue);
    });

    test('管理端凭据正确但员工职位：403 标记转为 admissionDenied', () async {
      final repo = _repository(
        MockClient(
          (request) async => _json(
            _error(
              'FORBIDDEN',
              '没有进入管理端的资格',
              fields: <String, String>{'adminAdmission': 'DENIED'},
            ),
            403,
          ),
        ),
        endpoint: ClientEndpoint.admin,
      );

      await expectLater(
        repo.login(username: 'alice', password: 'pw'),
        throwsA(
          isA<AppFailure>()
              .having((f) => f.kind, 'kind', FailureKind.admissionDenied)
              .having((f) => f.statusCode, 'statusCode', 403),
        ),
      );
    });
  });

  group('BackendAuthRepository 会话校验与退出', () {
    test('员工端 me：Bearer 头与会话用户刷新', () async {
      late http.Request seen;
      final repo = _repository(
        MockClient((request) async {
          seen = request;
          return _json(
            _success(<String, Object?>{
              'expiresAt': '2026-10-18T03:00:00Z',
              'user': _userJson(),
              'adminAdmission': 'NOT_APPLICABLE',
            }),
            200,
          );
        }),
      );

      final refreshed = await repo.refreshSession(_fieldSession());

      expect(seen.url.path, '/api/auth/me');
      expect(seen.headers['Authorization'], 'Bearer old-token');
      expect(refreshed.token, 'old-token');
      expect(refreshed.expiresAt, DateTime.utc(2026, 10, 18, 3));
      expect(refreshed.adminAdmission, AdminAdmission.notApplicable);
    });

    test('管理端 me 的 admission 403 保持失败并转为 admissionDenied', () async {
      final repo = _repository(
        MockClient(
          (request) async => _json(
            _error(
              'FORBIDDEN',
              '管理端准入已失效，请重新登录',
              fields: <String, String>{'adminAdmission': 'DENIED'},
            ),
            403,
          ),
        ),
        endpoint: ClientEndpoint.admin,
      );

      await expectLater(
        repo.refreshSession(_adminSession()),
        throwsA(
          isA<AppFailure>().having(
            (f) => f.kind,
            'kind',
            FailureKind.admissionDenied,
          ),
        ),
      );
    });

    test('退出必须真实请求服务端撤销并带当前令牌', () async {
      late http.Request seen;
      final repo = _repository(
        MockClient((request) async {
          seen = request;
          return _json(_success(null), 200);
        }),
      );

      await repo.logout(_fieldSession(token: 'logout-token'));

      expect(seen.method, 'POST');
      expect(seen.url.path, '/api/auth/logout');
      expect(seen.headers['Authorization'], 'Bearer logout-token');
    });

    test('退出失败如实抛出，不报告成功', () async {
      final repo = _repository(
        MockClient(
          (request) async => _json(_error('INTERNAL_ERROR', '服务内部错误'), 500),
        ),
      );

      await expectLater(
        repo.logout(_fieldSession()),
        throwsA(
          isA<AppFailure>().having((f) => f.kind, 'kind', FailureKind.server),
        ),
      );
    });
  });

  group('AuthRepositoryAdapter 生产默认路由', () {
    test('有合法基地址即创建真实适配器', () {
      final info = RuntimeInfo.resolve(
        endpoint: ClientEndpoint.field,
        defines: const <String, String>{
          'PANDORA_API_BASE_URL': 'https://pandora.example.com',
        },
        isWeb: false,
      );

      expect(AuthRepositoryAdapter.create(info), isA<BackendAuthRepository>());
    });

    test('没有基地址时明确不可用，不伪造登录', () {
      final info = RuntimeInfo.resolve(
        endpoint: ClientEndpoint.admin,
        defines: const <String, String>{},
        isWeb: true,
      );

      expect(
        AuthRepositoryAdapter.create(info),
        isA<UnavailableAuthRepository>(),
      );
    });
  });
}
