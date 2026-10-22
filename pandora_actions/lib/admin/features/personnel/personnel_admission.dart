import 'package:flutter/widgets.dart';
import 'package:pandora_actions/admin/shell/admin_session.dart';

import 'personnel_models.dart';

/// 管理端准入被服务端拒绝时的统一上报入口。
///
/// 依据 `frontend--admin-shell` 契约 §3：任何管理端请求收到服务端明确的
/// 「管理端准入不可用」拒绝时，页面调用
/// `AdminSessionScope.reportAdmissionDenied(context, AdminDenialReason.downgradedToEmployee)`，
/// 外壳随即清除管理端登录态、停止展示工作区并返回登录页。
/// 普通权限不足或职位名称变化不构成该拒绝。
///
/// 边界：
/// - **只**对 [PersonnelFailureKind.admissionDenied] 上报；普通业务 `FORBIDDEN`
///   （准入仍然有效）不得上报，否则会误退出管理端；
/// - 没有 `AdminSessionScope`（页面单独渲染、测试）时返回 `false`，不做任何事。
bool reportPersonnelAdmissionDenied(
  BuildContext context,
  PersonnelFailure? failure,
) {
  if (failure == null || failure.kind != PersonnelFailureKind.admissionDenied) {
    return false;
  }
  return AdminSessionScope.reportAdmissionDenied(
    context,
    AdminDenialReason.downgradedToEmployee,
  );
}
