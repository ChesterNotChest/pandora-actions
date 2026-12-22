import 'package:chopper/chopper.dart';
import 'package:flutter/foundation.dart' show Uint8List;
import 'package:pandora_actions/core/api/generated/client_index.dart';

/// 管理端适配器与共享后端客户端之间的最小边界。
///
/// 生产实现包装 `core/api/backend_api.dart` 的 `BackendApi`，因此 Bearer
/// 凭据、`ApiResponse` 拆包、失败映射与生成 DTO → JSON 的转换只有共享层一份。
/// 管理端适配器只依赖本接口，不在页面或领域端口里接触 Chopper。
///
/// 方法签名与 `BackendApi.invoke` 保持一致；测试可用同一签名接入真实生成
/// 客户端（含请求路径、参数、请求体、响应与拒绝的验证）。
abstract interface class AdminApi {
  /// 共享层当前注入的 Authorization 头（可能为 null）。
  String? get authorization;

  /// 只返回 `success=true` 的 data；失败抛 `AppFailure`。
  Future<dynamic> invoke(
    Future<Response<dynamic>> Function(Openapi client, String? authorization)
    request, {
    Duration? requestTimeout,
  });

  /// 经同一认证、超时与失败映射读取服务端下发的原始字节响应。
  ///
  /// [path] 必须是服务端在响应中给出的受控路径；非 JSON 端点（例如合同附件
  /// 的 application/pdf 流）不走 [invoke] 的统一 JSON 拆包。
  Future<Uint8List> fetchBinary(String path, {String? label});
}
