import 'dart:convert';
import 'dart:typed_data';

import 'package:chopper/chopper.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pandora_actions/admin/features/api/admin_api.dart';
import 'package:pandora_actions/core/api/backend_api.dart';
import 'package:pandora_actions/core/api/generated/openapi.swagger.dart';

/// 管理端适配器测试使用的请求边界。
///
/// 这里**包装真实共享层** [BackendApi]（仅注入 MockClient 与固定 token），
/// 不复制 Bearer、`ApiResponse` 拆包或失败映射。因此适配器测试会真实经过
/// 共享请求层与生成的 Chopper 客户端。
class TestAdminApi implements AdminApi {
  TestAdminApi({
    required http.Client httpClient,
    String token = 'test-token',
    Uri? baseUrl,
    void Function()? onUnauthorized,
  }) : _backend = BackendApi(
         baseUrl: baseUrl ?? Uri.parse('http://localhost:8080'),
         token: () => token,
         onUnauthorized: onUnauthorized,
         httpClient: httpClient,
       );

  final BackendApi _backend;
  Duration? lastRequestTimeout;

  @override
  String? get authorization => _backend.authorization;

  @override
  Future<dynamic> invoke(
    Future<Response<dynamic>> Function(Openapi client, String? authorization)
    request, {
    Duration? requestTimeout,
  }) {
    lastRequestTimeout = requestTimeout;
    return _backend.invoke(request, requestTimeout: requestTimeout);
  }

  @override
  Future<Uint8List> fetchBinary(String path, {String? label}) =>
      _backend.fetchBinary(path, label: label ?? '文件');

  void close() => _backend.close();
}

/// 一次 Mock 后端的请求记录与响应路由。
class MockBackend {
  MockBackend({String token = 'test-token', void Function()? onUnauthorized}) {
    api = TestAdminApi(
      httpClient: MockClient(_handle),
      token: token,
      onUnauthorized: onUnauthorized,
    );
  }

  final List<http.Request> requests = <http.Request>[];
  late final TestAdminApi api;

  Future<http.Response> Function(http.Request request)? handler;

  Future<http.Response> _handle(http.Request request) {
    requests.add(request);
    final route = handler;
    if (route == null) {
      return Future<http.Response>.value(
        apiFail('NOT_FOUND', '没有为测试注册该请求', status: 404),
      );
    }
    return route(request);
  }
}

const Map<String, String> _headers = <String, String>{
  'content-type': 'application/json; charset=utf-8',
};

http.Response ok(Object? data, {int status = 200}) => http.Response(
  jsonEncode(<String, dynamic>{'success': true, 'data': data, 'error': null}),
  status,
  headers: _headers,
);

http.Response apiFail(
  String code,
  String message, {
  int status = 400,
  Map<String, dynamic> fields = const <String, dynamic>{},
}) => http.Response(
  jsonEncode(<String, dynamic>{
    'success': false,
    'data': null,
    'error': <String, dynamic>{
      'code': code,
      'message': message,
      'fields': fields,
    },
  }),
  status,
  headers: _headers,
);

/// 读取 MockClient 记录到的 JSON 请求体。
Map<String, dynamic> requestJson(http.Request request) {
  final raw = request.body.trim();
  if (raw.isEmpty) return const <String, dynamic>{};
  final decoded = jsonDecode(raw);
  if (decoded is Map<String, dynamic>) return decoded;
  if (decoded is Map) {
    return decoded.map<String, dynamic>(
      (key, value) => MapEntry(key.toString(), value),
    );
  }
  throw StateError('请求体不是 JSON 对象：$decoded');
}

Map<String, dynamic> jsonMap(Object? value) {
  if (value is Map<String, dynamic>) return value;
  if (value is Map) {
    return value.map<String, dynamic>(
      (key, item) => MapEntry(key.toString(), item),
    );
  }
  throw StateError('期望 JSON 对象，实际为 $value');
}

List<dynamic> jsonList(Object? value) {
  if (value is List) return value;
  throw StateError('期望 JSON 数组，实际为 $value');
}
