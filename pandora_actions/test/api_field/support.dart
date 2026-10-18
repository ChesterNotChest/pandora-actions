import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pandora_actions/core/api/backend_api.dart';
import 'package:pandora_actions/core/auth/session_user.dart';
import 'package:pandora_actions/core/runtime/runtime_scope.dart';
import 'package:pandora_actions/field/api/backend_api_field_api.dart';

import '../field/navigation/support/field_auth_harness.dart';

const String fieldTestBaseUrl = 'http://api.test.local';

/// 真实 `BackendApi` + `http.MockClient` 的接口级测试夹具。
///
/// 适配器拿到的是共享层返回的普通 JSON；这里验证请求路径、查询参数、请求头、
/// 生成 DTO 请求体（序列化后的 JSON）与响应映射，不伪造第二套 HTTP 层。
class FieldApiTestHarness {
  FieldApiTestHarness(this._handler, {SessionUser? user})
    : user =
          user ??
          const SessionUser(
            id: '42',
            username: 'me',
            displayName: '本人',
            positionName: '部门老总',
          );

  final Future<http.Response> Function(http.Request request) _handler;
  final SessionUser user;
  final List<http.Request> requests = <http.Request>[];
  RuntimeHandle? _runtime;
  late final MockClient client = MockClient((http.Request request) async {
    requests.add(request);
    return _handler(request);
  });
  late final BackendApi backend = BackendApi(
    baseUrl: Uri.parse(fieldTestBaseUrl),
    token: () => 'test-token',
    httpClient: client,
  );
  late final BackendApiFieldApi fieldApi = BackendApiFieldApi(
    _ensureRuntime,
    backend: backend,
  );

  RuntimeHandle get _ensureRuntime {
    final RuntimeHandle? runtime = _runtime;
    if (runtime == null) {
      throw StateError('必须先调用 build()');
    }
    return runtime;
  }

  Future<BackendApiFieldApi> build() async {
    _runtime = await FieldAuthHarness.signedInRuntime(user: user);
    return fieldApi;
  }

  void dispose() {
    backend.close();
    _runtime?.dispose();
  }
}

http.Response jsonResponse(
  Object? data, {
  int status = 200,
  bool success = true,
  String? errorCode,
  String? errorMessage,
  Map<String, String>? fields,
}) {
  final Map<String, Object?>? error = success
      ? null
      : <String, Object?>{
          'code': errorCode ?? 'INTERNAL_ERROR',
          'message': errorMessage ?? '服务端处理失败',
        };
  if (error != null && fields != null) {
    error['fields'] = fields;
  }
  final Map<String, Object?> envelope = <String, Object?>{
    'success': success,
    'data': data,
  };
  if (error != null) envelope['error'] = error;
  return http.Response(
    jsonEncode(envelope),
    status,
    headers: const <String, String>{'content-type': 'application/json'},
  );
}

http.Response errorResponse(
  int status, {
  required String code,
  required String message,
  Map<String, String>? fields,
}) => jsonResponse(
  null,
  status: status,
  success: false,
  errorCode: code,
  errorMessage: message,
  fields: fields,
);
