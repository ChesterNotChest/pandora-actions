import 'package:flutter/foundation.dart';

import '../../core/auth/auth.dart';
import '../../core/errors/app_failure.dart';
import 'admin_session.dart';

/// 把 `frontend--client-entrypoints` 的 [AuthSessionController] 适配成外壳的
/// [AdminSessionPort]。
///
/// 关键约束（与 `frontend--client-entrypoints` 契约 §4 一致）：
/// - 管理端准入结论**只来自后端**（[AdminAdmission]）：本适配器不按角色名、
///   职位名或导航可见性推断准入，也不因职位变化自行清除会话；
/// - 服务端明确拒绝准入通过 [AuthSessionController.handleFailure] 上报，
///   由共享会话控制器清除**管理端**本机会话；员工端存储键不受影响；
/// - 状态不明（未恢复、正在登录）映射为 [AdminAdmissionStatus.checking]：
///   外壳不展示工作区，也不把它当成未登录而立刻跳转。
class AuthSessionControllerAdminPort
    implements AdminSessionPort, AdminLogoutPort {
  AuthSessionControllerAdminPort(this.controller)
    : _snapshot = ValueNotifier<AdminSessionSnapshot>(
        mapAdminSessionState(controller.state),
      ) {
    controller.addListener(_handleControllerChanged);
  }

  final AuthSessionController controller;
  final ValueNotifier<AdminSessionSnapshot> _snapshot;
  bool _disposed = false;

  @override
  ValueListenable<AdminSessionSnapshot> get snapshot => _snapshot;

  @override
  Future<AdminSessionSnapshot> refreshAdmission() async {
    if (!_disposed) {
      await controller.validateSession();
      _publish();
    }
    return _snapshot.value;
  }

  @override
  Future<void> reportAdmissionDenied(AdminDenialReason reason) async {
    if (_disposed) return;
    await controller.handleFailure(
      AppFailure.admissionDenied(message: reason.message),
    );
    _publish();
  }

  @override
  Future<void> clearAdminSession() async {
    if (_disposed) return;
    await controller.handleFailure(
      AppFailure.admissionDenied(
        message: AdminDenialReason.downgradedToEmployee.message,
      ),
    );
    _publish();
  }

  @override
  Future<bool> logout() async {
    if (_disposed) return false;
    final bool completed = await controller.logout();
    _publish();
    return completed;
  }

  /// 解除对共享会话控制器的监听。会话本身归入口 owner 管理，这里不 dispose 它。
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    controller.removeListener(_handleControllerChanged);
    _snapshot.dispose();
  }

  void _handleControllerChanged() => _publish();

  void _publish() {
    if (_disposed) return;
    _snapshot.value = mapAdminSessionState(controller.state);
  }
}

/// 共享会话状态 → 外壳准入快照。
///
/// public 以便单独测试；不做任何本地授权推断。
AdminSessionSnapshot mapAdminSessionState(AuthSessionState state) {
  final session = state.session;
  if (session != null) {
    final user = session.user;
    final principal = AdminPrincipal(
      userId: user.id,
      displayName: user.displayName.isEmpty ? user.username : user.displayName,
      position: AdminPosition.tryParse(user.positionName),
    );
    if (session.endpoint.isAdmin) {
      switch (session.adminAdmission) {
        case AdminAdmission.granted:
          return AdminSessionSnapshot(
            status: AdminAdmissionStatus.admitted,
            principal: principal,
          );
        case AdminAdmission.denied:
          return AdminSessionSnapshot(
            status: AdminAdmissionStatus.deniedNotEligible,
            principal: principal,
            message:
                state.failure?.userMessage ??
                AdminDenialReason.notEligiblePosition.message,
          );
        case AdminAdmission.unavailable:
        case AdminAdmission.notApplicable:
          return AdminSessionSnapshot(
            status: AdminAdmissionStatus.unavailable,
            principal: principal,
            message:
                state.failure?.userMessage ??
                AppFailure.adminAdmissionUnavailable().userMessage,
          );
      }
    }
    // 员工端会话不适用于管理端：不得据此进入管理端工作区。
    return AdminSessionSnapshot(
      status: AdminAdmissionStatus.unavailable,
      principal: principal,
      message: '当前登录不能进入管理端，请使用管理端账号登录。',
    );
  }

  if (state.status == AuthStatus.unknown ||
      state.status == AuthStatus.restoring ||
      state.status == AuthStatus.signingIn) {
    return AdminSessionSnapshot.checking;
  }

  final failure = state.failure;
  if (failure != null && failure.kind == FailureKind.admissionDenied) {
    return AdminSessionSnapshot(
      status: AdminAdmissionStatus.deniedDowngraded,
      message: failure.userMessage,
    );
  }
  if (failure != null && failure.kind == FailureKind.admissionUnavailable) {
    return AdminSessionSnapshot(
      status: AdminAdmissionStatus.unavailable,
      message: failure.userMessage,
    );
  }
  if (failure != null && failure.kind == FailureKind.backendUnavailable) {
    return AdminSessionSnapshot(
      status: AdminAdmissionStatus.unavailable,
      message: failure.userMessage,
    );
  }
  return AdminSessionSnapshot.signedOut;
}
