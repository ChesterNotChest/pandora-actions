import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

import '../../navigation/field_branch.dart';
import '../../navigation/field_branch_visibility.dart';
import '../../navigation/field_routes.dart';
import '../../navigation/journal_face.dart';
import '../../navigation/journal_faces_host.dart';
import 'task_detail_models.dart';

/// 「返回进入详情的来源页面」的解析与执行。
///
/// 规格（`frontend--field-task-detail` Requirement 3）要求返回来源页面并保留其
/// 版式、所选日期与视图、列表位置及未保存选择，**不一律回首页或当前日期**。
///
/// 落点选择顺序（每一步都不猜页面，只回登记过的位置）：
///
/// 1. 路由 owner 注入的 [VoidCallback]（`onBack`）—— 最终由它决定；
/// 2. **弹出当前路由**：`/task/:id` 是 `frontend--field-navigation` 压在外壳之上的
///    路由（`context.push`），弹回即回到来源栏、来源面与原来的滚动/草稿位置，
///    完全不需要推断，也不会新建页面；
/// 3. 显式传入的来源（`TaskDetailSource.home/calendar/personalTopTasks`）——
///    没有可弹出的栈时（例如入口自行替换了路由）由它决定；
/// 4. 外壳公开作用域推断：`FieldBranchVisibilityScope.activeBranch` 与
///    `FieldJournalFaceScope`（不依赖外壳的 State 类型），适用于详情被渲染在外壳内部的情形；
/// 5. 以上都没有（例如深链直接打开详情）才退回首页 —— 这是唯一允许回首页的分支。
class TaskDetailReturn {
  const TaskDetailReturn._();

  /// 来源 → 栏根位置；[TaskDetailSource.unknown] 返回 `null`（不臆测来源）。
  static String? locationOf(TaskDetailSource source) {
    switch (source) {
      case TaskDetailSource.home:
        return FieldRoutes.home;
      case TaskDetailSource.calendar:
        return FieldRoutes.calendar;
      case TaskDetailSource.personalTopTasks:
        // 个人十大任务已归视图栏：旧的 `/journal/personal-top-tasks` 只是
        // 重定向，走它会把保活宿主重建一遍，草稿与日历位置都会丢。
        return FieldRoutes.calendarPersonalTopTasks;
      case TaskDetailSource.unknown:
        return null;
    }
  }

  /// 从外壳公布的公开作用域推断来源落点；不在外壳内时返回 `null`。
  ///
  /// 只读 `frontend--field-navigation` 已公开、且不依赖外壳 State 类型的两个作用域：
  /// [FieldBranchVisibilityScope.activeBranch] 与 [FieldJournalFaceScope]。
  /// 取不到就交给别的分支，不抛异常、不猜。
  static String? locationFromShell(BuildContext context) {
    final FieldBranch? branch = FieldBranchVisibilityScope.maybeOf(context)
        ?.activeBranch;
    if (branch == null) return null;
    switch (branch) {
      case FieldBranch.home:
        return FieldRoutes.home;
      case FieldBranch.calendar:
        return FieldRoutes.calendar;
      case FieldBranch.journal:
        // 日志栏只剩编辑器一个页面；十大任务面即使仍有 `FieldJournalFaceScope`
        // 提供，也落在视图栏，不能回旧日志路径。
        final JournalFace face =
            FieldJournalFaceScope.maybeFaceOf(context) ?? JournalFace.journal;
        return face == JournalFace.personalTopTasks
            ? FieldRoutes.calendarPersonalTopTasks
            : FieldRoutes.journal;
      case FieldBranch.ai:
        return FieldRoutes.ai;
      case FieldBranch.profile:
        return FieldRoutes.profile;
    }
  }

  /// 执行返回。调用方（页面）在页眉返回动作里调用它。
  static void goBack(
    BuildContext context, {
    required TaskDetailSource source,
    VoidCallback? onBack,
  }) {
    if (onBack != null) {
      onBack();
      return;
    }

    final GoRouter? router = GoRouter.maybeOf(context);
    final NavigatorState? navigator = Navigator.maybeOf(context);

    // 1) 详情是压在外壳之上的路由：弹出即回到来源栏/来源面原位，
    //    外壳与各栏的 Navigator 都留在下面，无需任何推断。
    if (router != null) {
      if (router.canPop()) {
        router.pop();
        return;
      }
    } else if (navigator != null && navigator.canPop()) {
      navigator.pop();
      return;
    }

    // 2) 没有可弹出的栈：按登记来源或外壳公开状态回到对应位置。
    final String? target = locationOf(source) ?? locationFromShell(context);
    if (target != null) {
      if (router != null) {
        router.go(target);
        return;
      }
      if (navigator != null && navigator.canPop()) navigator.pop();
      return;
    }

    // 3) 连来源信息都没有（深链/直达）：退回首页是唯一可确定的落点。
    router?.go(FieldRoutes.home);
  }
}
