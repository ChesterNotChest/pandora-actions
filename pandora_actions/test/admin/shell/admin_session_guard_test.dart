import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/admin/shell/admin_session.dart';

import 'support/admin_shell_test_support.dart';

/// 准入守卫的单元测试：清除时机、提示内容、只影响管理端会话。
void main() {
  group('AdminAccessGuard', () {
    test('未登录时不放行工作区', () {
      final port = FakeAdminSessionPort();
      final guard = AdminAccessGuard(port);
      addTearDown(guard.dispose);

      expect(guard.isAdmitted, isFalse);
      expect(guard.allowsWorkspace, isFalse);
      expect(guard.notice, isNull);
    });

    test('准入拒绝时记录提示并清除管理端登录态一次', () async {
      final port = admittedSession();
      final guard = AdminAccessGuard(port);
      addTearDown(guard.dispose);

      await port.reportAdmissionDenied(AdminDenialReason.downgradedToEmployee);
      await Future<void>.delayed(Duration.zero);

      expect(guard.notice, isNotNull);
      expect(guard.notice!.status, AdminAdmissionStatus.deniedDowngraded);
      expect(guard.notice!.message, contains('管理端登录态已清除'));
      expect(guard.allowsWorkspace, isFalse);
      expect(port.clearAdminSessionCalls, 1);
      expect(port.adminSessionActive, isFalse);
      // 员工端会话不属于本规格，必须保持原状。
      expect(port.fieldSessionActive, isTrue);
    });

    test('无资格拒绝不触碰员工端会话', () async {
      final port = FakeAdminSessionPort();
      final guard = AdminAccessGuard(port);
      addTearDown(guard.dispose);

      await port.reportAdmissionDenied(AdminDenialReason.notEligiblePosition);
      await Future<void>.delayed(Duration.zero);

      expect(guard.notice!.status, AdminAdmissionStatus.deniedNotEligible);
      expect(port.fieldSessionActive, isTrue);
      expect(guard.allowsWorkspace, isFalse);
    });

    test('重新准入后提示清空且工作区恢复', () async {
      final port = admittedSession();
      final guard = AdminAccessGuard(port);
      addTearDown(guard.dispose);

      await port.reportAdmissionDenied(AdminDenialReason.downgradedToEmployee);
      await Future<void>.delayed(Duration.zero);
      expect(guard.notice, isNotNull);

      port.emit(
        AdminSessionSnapshot(
          status: AdminAdmissionStatus.admitted,
          principal: const AdminPrincipal(
            userId: 'u-admin-1',
            displayName: '管理员甲',
            position: AdminPosition.administrator,
          ),
        ),
      );

      expect(guard.notice, isNull);
      expect(guard.allowsWorkspace, isTrue);
    });

    test('外部可主动清空提示', () async {
      final port = FakeAdminSessionPort();
      final guard = AdminAccessGuard(port);
      addTearDown(guard.dispose);

      await port.reportAdmissionDenied(AdminDenialReason.notEligiblePosition);
      await Future<void>.delayed(Duration.zero);
      expect(guard.notice, isNotNull);

      guard.clearNotice();
      expect(guard.notice, isNull);
    });

    test('后端不可用不放行工作区', () {
      final port = FakeAdminSessionPort(
        initial: const AdminSessionSnapshot(
          status: AdminAdmissionStatus.unavailable,
          message: '未连接',
        ),
      );
      final guard = AdminAccessGuard(port);
      addTearDown(guard.dispose);

      expect(guard.allowsWorkspace, isFalse);
      expect(port.clearAdminSessionCalls, 0);
    });

    test('释放后不再响应会话变化', () async {
      final port = FakeAdminSessionPort();
      final guard = AdminAccessGuard(port);
      var notifications = 0;
      guard.addListener(() => notifications += 1);
      guard.dispose();

      port.emit(
        AdminSessionSnapshot.deniedBy(AdminDenialReason.downgradedToEmployee),
      );
      await Future<void>.delayed(Duration.zero);

      expect(notifications, 0);
      expect(port.clearAdminSessionCalls, 0);
    });
  });

  group('AdminSessionSnapshot', () {
    test('拒绝原因映射到状态与可展示说明', () {
      final notEligible = AdminSessionSnapshot.deniedBy(
        AdminDenialReason.notEligiblePosition,
      );
      expect(notEligible.status, AdminAdmissionStatus.deniedNotEligible);
      expect(notEligible.isDenied, isTrue);
      expect(notEligible.isAdmitted, isFalse);

      final downgraded = AdminSessionSnapshot.deniedBy(
        AdminDenialReason.downgradedToEmployee,
      );
      expect(downgraded.status, AdminAdmissionStatus.deniedDowngraded);
      expect(downgraded.message, contains('员工端登录不受影响'));
    });

    test('相同取值的快照相等（避免重复通知）', () {
      const a = AdminSessionSnapshot(
        status: AdminAdmissionStatus.unauthenticated,
      );
      const b = AdminSessionSnapshot(
        status: AdminAdmissionStatus.unauthenticated,
      );
      expect(a, b);
      expect(a.hashCode, b.hashCode);
    });

    test('未连接端口如实报告不可用且不产生登录成功', () async {
      final port = UnconnectedAdminSessionPort();

      expect(port.snapshot, isA<ValueListenable<AdminSessionSnapshot>>());
      expect(port.snapshot.value.status, AdminAdmissionStatus.unavailable);
      expect(port.snapshot.value.isAdmitted, isFalse);

      final refreshed = await port.refreshAdmission();
      expect(refreshed.isAdmitted, isFalse);

      await port.clearAdminSession();
      expect(port.snapshot.value.status, AdminAdmissionStatus.unauthenticated);
    });
  });
}
