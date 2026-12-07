import 'package:chopper/chopper.dart';
import 'package:pandora_actions/core/api/generated/client_index.dart';
import 'package:pandora_actions/core/api/backend_api.dart'
    show ConditionalReadResult;

/// 员工端适配器与共享后端客户端之间的最小边界。
///
/// 生产实现包装 `BackendApi`，因此 Bearer 凭据、`ApiResponse` 拆包、
/// 失败映射与部分成功 `data` 的安全承载（`BackendFailurePayload`）都只有
/// 共享层一份。本接口只让员工端各 repository 调用生成客户端，不构成第二套
/// HTTP 契约。
abstract interface class FieldApi {
  /// 共享层当前注入的 Authorization 头（可能为 null）。
  String? get authorization;

  /// 与 `BackendApi.invoke` 同义：仅返回 `success=true` 的 data；
  /// 失败抛 `AppFailure`，非 2xx 的业务 data 位于 `AppFailure.cause` 的
  /// `BackendFailurePayload` 中。
  Future<dynamic> invoke(
    Future<Response<dynamic>> Function(Openapi client, String? authorization)
    request,
  );

  Future<dynamic> invokeFull({
    required String cacheKey,
    required Future<Response<dynamic>> Function(
      Openapi client,
      String? authorization,
    )
    request,
  });

  Future<ConditionalReadResult> invokeConditional({
    required String cacheKey,
    required Future<Response<dynamic>> Function(
      Openapi client,
      String? authorization,
      String? ifNoneMatch,
    )
    request,
  });

  /// 当前登录用户 id（后端 64 位整数，以字符串保存）。
  ///
  /// 为 null 表示当前没有可用会话；适配器会抛认证失败，而不是猜一个用户。
  String? get currentUserId;
}
