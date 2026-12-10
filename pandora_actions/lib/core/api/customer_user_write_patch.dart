import 'generated/openapi.swagger.dart' as api;

/// 客户授权 PUT 的“出现事实”请求体。
///
/// 生成的 [api.CustomerUserWriteRequest] 的 `toJson` 总会写出 revokeAt 键，
/// 无法区分“缺键保持”和“显式 null 清空”。本类表达三态：
/// - `keepRevokeAt = true` = 不写 revokeAt 键，服务端保持原值；
/// - `keepRevokeAt = false, revokeAt = null` = 显式传 null 清空为长期有效；
/// - `keepRevokeAt = false, revokeAt 非空` = 设置收回时刻（UTC 提交）。
///
/// 它仍是生成的 [api.CustomerUserWriteRequest] 子类型，可直接传给生成客户端
/// 方法，不粘贴端点、不手改生成文件。
class CustomerUserWritePatch extends api.CustomerUserWriteRequest {
  const CustomerUserWritePatch({
    super.canViewContact,
    super.canViewAddress,
    super.canViewNotes,
    super.canViewMembership,
    super.canViewActivityParticipationCount,
    super.canViewNoWinCount,
    required this.keepRevokeAt,
    super.revokeAt,
  });

  final bool keepRevokeAt;

  @override
  Map<String, dynamic> toJson() {
    final json = <String, dynamic>{
      'canViewContact': canViewContact,
      'canViewAddress': canViewAddress,
      'canViewNotes': canViewNotes,
      'canViewMembership': canViewMembership,
      'canViewActivityParticipationCount': canViewActivityParticipationCount,
      'canViewNoWinCount': canViewNoWinCount,
    };
    if (!keepRevokeAt) {
      json['revokeAt'] = revokeAt?.toUtc().toIso8601String();
    }
    return json;
  }
}
