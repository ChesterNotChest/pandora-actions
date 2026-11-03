import 'package:flutter/widgets.dart';
import 'package:pandora_actions/field/navigation/field_branch.dart';
import 'package:pandora_actions/field/navigation/journal_face.dart';

/// 外壳提供给页面的导航动作。
///
/// 为什么不让页面自己 `context.go('/task/$id')`：路径字面量分散在各页面后，
/// 改路由必然漏改；而且日志翻转若用 `context.go` 重建另一面，会把该面已填的
/// 草稿、滚动位置和已加载数据全部丢掉——正是规格明令要保留的东西。
///
/// 页面通过 `FieldPageActions.maybeOf(context)` 取用；在没有外壳的独立
/// widget 测试里返回 `null`，页面据此如实报告动作不可用（或注入测试替身），
/// 不静默失败。
///
/// **除可选的 [openTaskReviews] 外，这里只放已经真实接线、且有调用方的动作**：
/// 必填参数不存在「默认值一调用就抛未实现」的占位动作——那种占位会让页面看起来
/// 有路可走，实际一按就崩。[openTaskReviews] 由外壳在具备待审核入口时注入；
/// 未注入时首页铃铛保持禁用，不绑定不存在或仅作占位的路由。
///
/// 「我的」的修改信息 / 修改密码**不在**本类：它们是 `frontend--field-profile`
/// 页面内部的分区（由该页自己切换呈现），同时已登记为可深链的真实路由
/// （`FieldRoutes.profileEdit` / `FieldRoutes.profilePassword`，见 `FieldPageRouter`）。
/// 需要跳到某个分区时，用路由字符串（已发布常量）即可；本类不另造一个
/// 「跳分区」的间接层，避免出现没有实现的动作。
class FieldPageActions {
  const FieldPageActions({
    required this.openTaskDetail,
    required this.openJournalDetail,
    required this.setJournalFace,
    required this.goToBranch,
    this.openTaskCreate,
    this.openTaskReviews,
    this.openNotifications,
    this.openJournalPersonalTopTasks,
  });

  /// 打开待审核任务入口。由外壳在具备该入口时注入；未注入时首页铃铛禁用。
  /// 本分支不绑定审核队列路由或后端接口。
  final Future<void> Function()? openTaskReviews;
  final Future<void> Function()? openNotifications;

  /// 打开任务完整详情（`/task/:id`）。
  final void Function(String taskId) openTaskDetail;

  /// 打开“新建任务”页（`/task/new`）。仅独立 widget 测试可省略。
  final void Function()? openTaskCreate;

  /// 打开日志只读全文（`/journal/history/:id`）；首页日志摘要复用同一路径。
  final void Function(String journalId) openJournalDetail;

  /// 切换日志入口的页面状态（兼容首页「写今天的日志」）。
  ///
  /// 日志入口现在只有日志页；个人十大任务已归视图栏。该动作保留为
  /// 「确保日志入口准备就绪」的兼容接口，不再存在可翻转的另一面。
  final void Function(JournalFace face) setJournalFace;

  /// 打开「个人十大任务」页面（视图栏内的子路由）。
  ///
  /// 该页面的**入口**在视图页眉：动作 push `/calendar/personal-top-tasks`，
  /// 底部栏保持视图选中。视图栏的保活宿主同时持有日历和十大任务页，返回视图
  /// 或切走再回来后，十大任务未保存的名单/顺序与日历日期都不会丢。
  /// 仅独立 widget 测试可省略。
  final void Function()? openJournalPersonalTopTasks;

  /// 切换到某个底部栏。
  final void Function(FieldBranch branch) goToBranch;

  static FieldPageActions? maybeOf(BuildContext context) => context
      .dependOnInheritedWidgetOfExactType<FieldPageActionsScope>()
      ?.actions;

  static FieldPageActions of(BuildContext context) {
    final actions = maybeOf(context);
    assert(actions != null, '当前上下文没有 FieldPageActions；请确认页面在外壳内。');
    return actions!;
  }
}

/// [FieldPageActions] 的继承载体。
class FieldPageActionsScope extends InheritedWidget {
  const FieldPageActionsScope({
    super.key,
    required this.actions,
    required super.child,
  });

  final FieldPageActions actions;

  @override
  bool updateShouldNotify(FieldPageActionsScope oldWidget) =>
      oldWidget.actions != actions;
}
