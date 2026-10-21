import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../pages/admin_goal_archive_page.dart';

/// 管理端目标管理相关路径。
///
/// 应用内路径不手工重复 `/admins` 前缀；`admin-shell` owner 已在
/// `lib/admin/shell/admin_routes.dart` 注册：
/// `/goals` → `AdminGoalPage`，`/goals/archive` → `AdminGoalArchivePage`。
/// 这里重复声明同样的字面量，只用于**未注入外壳回调**时的等价导航；
/// 两个常量必须与外壳保持一致（见 coverage 的集成断言）。
class AdminGoalRoutes {
  const AdminGoalRoutes._();

  static const String goals = '/goals';
  static const String archive = '/goals/archive';
}

/// 从目标管理页进入独立归档目标页。
///
/// 优先级：外壳注入的 [override]（生产接线，go_router `go('/goals/archive')`）
/// > go_router `push('/goals/archive')` > 直接推入归档目标页（同一页面类）。
/// 三条路径都是真实导航；都不可用时如实提示，不静默空操作。
void openAdminGoalArchive(BuildContext context, {VoidCallback? override}) {
  if (override != null) {
    override();
    return;
  }
  final GoRouter? router = GoRouter.maybeOf(context);
  if (router != null) {
    router.push(AdminGoalRoutes.archive);
    return;
  }
  final NavigatorState? navigator = Navigator.maybeOf(context);
  if (navigator != null) {
    navigator.push(
      MaterialPageRoute<void>(
        builder: (BuildContext context) => const AdminGoalArchivePage(),
      ),
    );
    return;
  }
  ScaffoldMessenger.maybeOf(context)
      ?.showSnackBar(const SnackBar(content: Text('暂时无法打开归档目标页，请稍后重试')));
}
