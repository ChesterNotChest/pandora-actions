import 'package:pandora_actions/core/api/generated/client_index.dart';

import 'field_api.dart';
import 'field_api_mapping.dart';

/// 生成客户端尚未包含、但后端契约已确定的查询参数/请求字段的**临时**适配。
///
/// 这里仍然经过共享 `BackendApi.invoke`：Bearer、统一 `ApiResponse` 拆包、
/// 失败分类与会话失效都只有共享层一份。生成契约包含这些字段后，各适配器应
/// 删除对本扩展的调用并回到生成客户端；本文件不复制第二条 HTTP 语义。
extension FieldApiRawRequests on FieldApi {
  /// 发送一个真实 GET，返回 `success=true` 的 `data` Map。
  Future<Map<String, dynamic>> rawGetMap(
    String path, {
    Map<String, dynamic> query = const <String, dynamic>{},
  }) async {
    final Object? raw = await invoke(
      (Openapi client, String? authorization) =>
          client.client.get<Map<String, dynamic>, Map<String, dynamic>>(
            Uri.parse(path),
            headers: <String, String>{'Authorization': ?authorization},
            parameters: query,
          ),
    );
    return FieldApiMapping.mapOf(raw, path);
  }

  /// 发送一个真实 PUT（JSON 对象请求体），返回 `success=true` 的 `data`。
  Future<Object?> rawPutJson(String path, Map<String, dynamic> body) => invoke(
    (Openapi client, String? authorization) =>
        client.client.put<Map<String, dynamic>, Map<String, dynamic>>(
          Uri.parse(path),
          headers: <String, String>{
            'Content-Type': 'application/json',
            'Authorization': ?authorization,
          },
          body: body,
        ),
  );
}
