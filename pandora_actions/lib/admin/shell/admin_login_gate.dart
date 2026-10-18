import 'package:flutter/material.dart';

import 'admin_session.dart';

/// 管理端登录路由的默认视图。
///
/// 它**不是**第二套登录实现：共用登录界面由 `frontend--client-entrypoints`
/// 提供并通过 `AdminLoginPageBuilder` 注入（见契约）。未注入时本视图如实说明
/// 现状，并且不提供任何假的登录表单、不自动进入工作区：
/// - 后端未连接 → 报告「登录当前不可用」；
/// - 职位无准入资格 → 提示「没有管理端登录资格」；
/// - 被降为员工 → 说明已清除管理端登录态且员工端登录不受影响。
class AdminLoginGate extends StatelessWidget {
  const AdminLoginGate({super.key});

  @override
  Widget build(BuildContext context) {
    final scope = AdminSessionScope.maybeOf(context);
    final port = scope?.session;
    final guard = scope?.notifier;
    final snapshot =
        port?.snapshot.value ??
        const AdminSessionSnapshot(
          status: AdminAdmissionStatus.unavailable,
          message: UnconnectedAdminSessionPort.defaultMessage,
        );
    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.surface,
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: _Card(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  const _Header(),
                  const SizedBox(height: 16),
                  _StatusBlock(snapshot: snapshot, notice: guard?.notice),
                  const SizedBox(height: 16),
                  const _AdmissionRule(),
                  const SizedBox(height: 12),
                  const _SharedLoginNote(),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 登录页要展示的状态说明。
///
/// 优先显示准入守卫记录的拒绝原因（清除登录态后的说明），其次用端口给出的
/// 说明，最后按状态给出默认文案。
String adminLoginStatusMessage(
  AdminSessionSnapshot snapshot,
  AdminAccessNotice? notice,
) {
  final noticeMessage = notice?.message;
  if (noticeMessage != null && noticeMessage.isNotEmpty) return noticeMessage;
  final message = snapshot.message;
  if (message != null && message.isNotEmpty) return message;
  if (snapshot.status == AdminAdmissionStatus.unavailable) {
    return UnconnectedAdminSessionPort.defaultMessage;
  }
  if (snapshot.status == AdminAdmissionStatus.deniedNotEligible) {
    return AdminDenialReason.notEligiblePosition.message;
  }
  if (snapshot.status == AdminAdmissionStatus.deniedDowngraded) {
    return AdminDenialReason.downgradedToEmployee.message;
  }
  if (snapshot.status == AdminAdmissionStatus.checking) {
    return '正在确认管理端准入…';
  }
  return '请使用管理端账号登录。';
}

class _Header extends StatelessWidget {
  const _Header();

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text('Pandora Actions · 管理后台', style: textTheme.titleLarge),
        const SizedBox(height: 4),
        Text('管理端登录', style: textTheme.titleMedium),
      ],
    );
  }
}

class _StatusBlock extends StatelessWidget {
  const _StatusBlock({required this.snapshot, required this.notice});

  final AdminSessionSnapshot snapshot;
  final AdminAccessNotice? notice;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final status = notice?.status ?? snapshot.status;
    final IconData icon;
    if (status == AdminAdmissionStatus.admitted) {
      icon = Icons.check_circle_outline;
    } else if (status.isDenied) {
      icon = Icons.error_outline;
    } else if (status == AdminAdmissionStatus.unavailable) {
      icon = Icons.cloud_off;
    } else {
      icon = Icons.login;
    }
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Icon(icon, size: 24, color: scheme.onSurfaceVariant),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              adminLoginStatusMessage(snapshot, notice),
              style: textTheme.bodyMedium,
            ),
          ),
        ],
      ),
    );
  }
}

class _AdmissionRule extends StatelessWidget {
  const _AdmissionRule();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Text(
      '仅管理员、创始人、部门老总和团队长可进入管理端；其他职位即使凭据正确，'
      '也不会进入管理端工作区。管理端准入由服务端按当前职位判定，'
      '且不扩大任何业务操作权限。',
      style: Theme.of(context).textTheme.bodySmall
          ?.copyWith(color: scheme.onSurfaceVariant),
    );
  }
}

class _SharedLoginNote extends StatelessWidget {
  const _SharedLoginNote();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Text(
      '登录表单由共用登录界面（frontend--client-entrypoints）提供；'
      '未接入该界面时管理端不会自动进入工作区。',
      style: Theme.of(context).textTheme.bodySmall
          ?.copyWith(color: scheme.onSurfaceVariant),
    );
  }
}

class _Card extends StatelessWidget {
  const _Card({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: child,
    );
  }
}
