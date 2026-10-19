import 'package:flutter/foundation.dart';
import 'package:pandora_actions/admin/shell/admin_session.dart';

/// 记录管理端准入上报的会话端口替身（只用于测试）。
///
/// 生产实现是 admin-shell 的 `UnconnectedAdminSessionPort` / `AuthSessionControllerAdminPort`。
class RecordingAdminSessionPort implements AdminSessionPort {
  RecordingAdminSessionPort([AdminSessionSnapshot? initial])
    : _snapshot = ValueNotifier<AdminSessionSnapshot>(
        initial ?? AdminSessionSnapshot.checking,
      );

  final ValueNotifier<AdminSessionSnapshot> _snapshot;

  /// 页面调用 `reportAdmissionDenied` 的记录（应按降级原因恰好一次）。
  final List<AdminDenialReason> reportedDenials = <AdminDenialReason>[];

  /// 外壳清除管理端登录态的次数。
  int clearCalls = 0;

  @override
  ValueListenable<AdminSessionSnapshot> get snapshot => _snapshot;

  @override
  Future<AdminSessionSnapshot> refreshAdmission() async => _snapshot.value;

  @override
  Future<void> reportAdmissionDenied(AdminDenialReason reason) async {
    reportedDenials.add(reason);
  }

  @override
  Future<void> clearAdminSession() async {
    clearCalls += 1;
    _snapshot.value = AdminSessionSnapshot.signedOut;
  }

  void dispose() => _snapshot.dispose();
}
