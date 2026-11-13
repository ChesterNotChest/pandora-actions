import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

import '../../navigation/field_branch.dart';
import '../../navigation/field_branch_visibility.dart';
import '../../navigation/field_route_origin.dart';
import '../../navigation/field_routes.dart';
import '../../navigation/journal_face.dart';
import '../../navigation/journal_faces_host.dart';
import 'task_detail_models.dart';

/// 「返回进入详情的来源页面」的解析与执行。
///
/// 规格（`frontend--field-task-detail` Requirement 3）要求返回来源页面并保留其
/// 版式、所选日期与视图、列表位置及未保存选择，**不一律回首页或当前日期**。
///
/// 关键约束（与 `frontend--field-navigation` 的 overlay 返回契约一致）：
///
/// * `/task/:id` 是 `context.push` 压在外壳之上的根级路由，正常返回就是**弹栈**，
///   回到来源栏、来源面与原位，不做任何推断；
/// * 一旦没有可弹的栈（深链直达、栈被清理，或有人改用 `go` 打开详情），
///   **不能把系统返回交给系统** —— 那时详情是根 Navigator 里唯一的页面，弹出
///   最后一个页面等于退出应用；必须按**进入详情时登记的原入口**回到某一栏；
/// * 原入口在进入时就要记下（见 `TaskDetailBody` 的 `_origin` 与
///   [FieldRouteOriginScope]）：状态变更（审核、驳回、申请验收、编辑、删除）
///   会重建页面，重建不得改写返回目标；
/// * 页眉返回与系统返回必须走**同一判定**（[canPopNatively]），否则两条路会给出
///   两个不同的落点，其中一个把用户送出应用。
///
/// 落点选择顺序（每一步都不猜页面，只回登记过的位置）：
///
/// 1. 路由 owner 注入的 [VoidCallback]（`onBack`）—— 最终由它决定；
/// 2. 当前路由所在的 Navigator 还能弹：弹出它，回到来源栏/来源面原位；
/// 3. 不能弹：进入时登记的原入口（`origin`）→ 显式来源
///    （`TaskDetailSource.home/calendar/personalTopTasks`）→ 导航 owner 登记簿
///    （[FieldRouteOriginScope]）→ 外壳公开作用域（详情被渲染在外壳内部时）；
/// 4. 以上都没有（例如直接打开详情且从未进入任何栏）才退回首页 ——
///    这是唯一允许回首页的分支；
/// 5. 连路由环境都没有（独立控件测试）：留在当前页，**不**尝试弹出最后一个
///    页面，也不调用任何退出应用的系统动作。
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
        // 个人十大任务已归视图栏，使用当前路径的规范名称。
        return FieldRoutes.calendarPersonalTopTasks;
      case TaskDetailSource.unknown:
        return null;
    }
  }

  /// 从外壳公布的公开作用域推断来源落点；不在外壳内时返回 `null`。
  ///
  /// 只读 `frontend--field-navigation` 已公开、且不依赖外壳 State 类型的两个作用域：
  /// [FieldBranchVisibilityScope.activeBranch] 与 [FieldJournalFaceScope]。
  /// 详情是根 Navigator 上的兄弟路由时这里取不到值（这是预期），由
  /// [FieldRouteOriginScope] 的登记簿兜住；取不到就交给别的分支，不抛异常、不猜。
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
        // 日志栏以日志月历为主页面；十大任务面即使仍有 `FieldJournalFaceScope`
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

  /// 返回落点：进入时登记的原入口优先，其次显式来源、当前登记簿与外壳公开状态。
  ///
  /// [recorded] 是详情页进入时记下的原入口（`TaskDetailBody` 的 `_origin`）。它比
  /// 任何「现在再看一眼树上有什么」的推断都可靠：状态变更重建页面前后它都不变。
  static String? originLocation(
    BuildContext context, {
    required TaskDetailSource source,
    String? recorded,
  }) {
    if (recorded != null && recorded.isNotEmpty) return recorded;
    final String? explicit = locationOf(source);
    if (explicit != null) return explicit;
    return FieldRouteOriginScope.maybeOriginOf(context) ??
        locationFromShell(context);
  }

  /// 当前路由所在的 Navigator 是否真的还有可弹的页面（页眉返回与系统返回
  /// 共用这一个判定）。
  ///
  /// 只看**最近一层 Navigator**：它就是承载本页路由的那一层。`GoRouter.canPop()`
  /// 可能因为外壳栏内的其它子路由而为 true，却不代表本页可以弹；反过来，原生
  /// 覆盖层（`Navigator.push`）不在 GoRouter 的匹配列表里，也不该被它代替。
  ///
  /// 没有 Navigator 环境（例如直接在 `MaterialApp` 外构造控件）时返回 false，
  /// 调用方据此留在当前页，绝不把「弹出最后一个页面」当成返回。
  static bool canPopNatively(BuildContext context) =>
      Navigator.maybeOf(context)?.canPop() ?? false;

  /// 执行返回。调用方（页面）在页眉返回动作与系统返回里都调用它。
  static void goBack(
    BuildContext context, {
    required TaskDetailSource source,
    String? origin,
    VoidCallback? onBack,
  }) {
    if (onBack != null) {
      onBack();
      return;
    }

    // 1) 只弹承载本页的 Navigator：go_router overlay 与原生覆盖层都走这里。
    //    用 pop（不是 maybePop）：未保存草稿已由调用方确认，继续询问 PopScope
    //    会把同一次返回重新送进本方法。
    final NavigatorState? navigator = Navigator.maybeOf(context);
    if (navigator != null && navigator.canPop()) {
      navigator.pop();
      return;
    }

    // 2) 没有可弹的栈：按进入时登记的原入口回到某一栏，绝不弹掉最后一个页面。
    final GoRouter? router = GoRouter.maybeOf(context);
    if (router == null) return; // 没有路由环境：留在当前页，不退出应用。
    final String target =
        originLocation(context, source: source, recorded: origin) ??
        FieldRoutes.home;
    router.go(target);
  }
}
