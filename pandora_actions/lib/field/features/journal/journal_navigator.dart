import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

import 'package:pandora_actions/field/navigation/field_page_actions.dart';
import 'package:pandora_actions/field/navigation/field_root_back.dart';
import 'package:pandora_actions/field/navigation/field_routes.dart';

/// 日志面的导航出口。
///
/// 抽成 port 的原因有两个：
/// * 页面不自己手写路径字面量（路径唯一权威是 [FieldRoutes]）；
/// * 控件测试可以注入记录型替身，断言「点了什么、去了哪里」，
///   而不必在测试里搭一套真实路由。
///
/// 真实实现只做跳转，不携带业务数据：只读全文按 id 读取，避免把原文塞进路由参数。
abstract interface class JournalNavigator {
  /// 进入独立历史列表子视图（`/journal/history`）。
  ///
  /// 这是**日志栏内的子路由**：用 `go` 在栏内前进，来源栏的栈与保活不受影响。
  void openHistory(BuildContext context);

  /// 进入下级日志列表子视图（`/journal/subordinates`）。
  ///
  /// 与 [openHistory] 同为日志栏内的子路由：`go` 前进，不替换来源栏的栈，
  /// 因此返回日志主页面时草稿与位置都还在。
  void openSubordinates(BuildContext context);

  /// 进入只读全文（`/journal/history/<id>`）；历史列表与首页摘要共用。
  ///
  /// 只读全文是**根 Navigator 上的 overlay**（`field-navigation` 契约）：必须
  /// `push` 压在外壳之上，`pop` 即回来源，且**不替换来源栈** —— 否则来源页的
  /// 草稿、分页与滚动位置会随来源路由一起被销毁。
  ///
  /// 返回的 Future 在 overlay 被弹出时完成，供月历在阅读/修改返回后刷新摘要。
  Future<void> openJournalRead(BuildContext context, String journalId);

  /// 进入任务的完整详情页（引用关系保留在原任务上）。
  ///
  /// 同为根 Navigator overlay，同样 `push`，不替换来源栈。
  void openTaskDetail(BuildContext context, String taskId);

  /// 返回进入前的来源页面。
  ///
  /// 当前路由栈有可弹页面时正常弹出来源页；深链直达等无栈场景由公共导航层
  /// 统一回 APP 首页。
  void back(BuildContext context);
}

/// 基于 go_router 的默认真实导航实现。
class RouteJournalNavigator implements JournalNavigator {
  const RouteJournalNavigator();

  @override
  void openHistory(BuildContext context) {
    // 栏内子路由：`go` 只在本栏前进，栏的 Navigator 栈与保活都保留。
    context.go(FieldRoutes.journalHistory);
  }

  @override
  void openSubordinates(BuildContext context) {
    // 同为栏内子路由：`go` 只在本栏前进，来源页的草稿与位置保留。
    context.go(FieldRoutes.journalSubordinates);
  }

  @override
  Future<void> openJournalRead(BuildContext context, String journalId) async {
    // 直接返回 go_router 的 push Future；阅读页弹出时调用方才能刷新月历。
    // 与外壳公布的 openJournalDetail 使用同一路径和同一根 Navigator overlay。
    await context.push(FieldRoutes.journalDetailPath(journalId));
  }

  @override
  void openTaskDetail(BuildContext context, String taskId) {
    _openOverlay(
      context,
      path: FieldRoutes.taskDetailPath(taskId),
      fromShellActions: (FieldPageActions actions) =>
          actions.openTaskDetail(taskId),
    );
  }

  /// 打开「压在外壳之上」的任务详情根 Navigator 路由。
  ///
  /// 外壳在时优先用外壳公布的动作（`field-navigation` 里就是 `push`，与路由表保持
  /// 同一处真相）；没有外壳（独立控件测试 / 嵌入用法）时退回 `push` 同一路径。
  /// **不使用 `go`**：那会替换来源栈，把来源页的草稿与列表位置一起丢掉。
  void _openOverlay(
    BuildContext context, {
    required String path,
    required void Function(FieldPageActions actions) fromShellActions,
  }) {
    final FieldPageActions? actions = FieldPageActions.maybeOf(context);
    if (actions != null) {
      fromShellActions(actions);
      return;
    }
    context.push(path);
  }

  @override
  void back(BuildContext context) {
    // 原生覆盖层（首页展开全文、人员详情中的日志）由最近一层 Navigator
    // 弹出；go_router overlay 同样优先正常弹栈，空栈时由公共导航层统一回首页。
    FieldRootBack.goBack(context);
  }
}
