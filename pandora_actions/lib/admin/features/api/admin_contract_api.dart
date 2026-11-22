import 'package:chopper/chopper.dart';

import 'admin_api.dart';

/// 尚未纳入生成客户端的组织契约仍使用共享认证、超时和错误处理。
Future<dynamic> adminContractRequest(
  AdminApi api,
  String method,
  String path, {
  Map<String, dynamic>? body,
  Map<String, dynamic> parameters = const {},
}) => api.invoke(
  (client, authorization) => client.client.send<dynamic, dynamic>(
    Request(
      method,
      Uri.parse(path),
      client.client.baseUrl,
      body: body,
      parameters: parameters,
      headers: {
        'Authorization': ?authorization,
        if (body != null) 'Content-Type': 'application/json',
      },
    ),
  ),
);
