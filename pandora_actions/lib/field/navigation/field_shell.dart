import 'dart:async';

import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:pandora_actions/core/ui/paper_icon.dart';
import 'package:pandora_actions/field/navigation/field_branch.dart';
import 'package:pandora_actions/field/navigation/field_branch_visibility.dart';
import 'package:pandora_actions/field/navigation/field_page_actions.dart';
import 'package:pandora_actions/field/navigation/field_page_visibility.dart';
import 'package:pandora_actions/field/navigation/field_routes.dart';
import 'package:pandora_actions/field/navigation/field_tab.dart';
import 'package:pandora_actions/field/navigation/field_tabs.dart';
import 'package:pandora_actions/field/navigation/journal_face.dart';

/// 员工端外壳：底部五入口 + 每栏独立保活。
///
/// ## 保活由 go_router 的 `StatefulShellRoute` 负责，外壳不自己拼 Navigator
///
/// 每个底部入口是 `StatefulShellRoute.indexedStack` 的一个 **branch**，
/// 各自拥有一个独立 `Navigator`（`StatefulShellBranch.navigatorKey`）：
///
/// * **未访问过的栏不构建**：branch 的 Navigator 只在第一次进入该栏时创建，
///   未被访问的栏里没有页面，也就不可能发请求；
/// * **每栏状态各自保留**：切栏不改动其它栏的 Navigator，页面的 `State`、
///   滚动位置与已加载数据都留在原处；
/// * **不重复挂载**：每个栏的页面只挂在**它自己的** Navigator 里一次。
///   外壳**不再**把路由 child 复制进多个分支（那会把当前页克隆到所有栏并
///   让来源 State 无法保留），也不再自己渲染 overlay：任务详情、日志只读全文
///   是**根 Navigator** 上的路由，压在外壳之上，弹回即回到来源栏原位。
///
/// ## 可见性
///
/// 外壳为五个栏各持有一个 [FieldPageVisibilityController]，并在切栏时
/// 标记可见/不可见；各栏的路由构建器用 [FieldBranchPageScope] 把它交给页面。
/// 于是：
///
/// * 不可见栏的页面收到 `visible = false` 与一次代数递增，据此结束「进行中」
///   并丢弃迟到响应，不留常驻加载态；
/// * go_router 的容器已对非当前栏 `Offstage` + `TickerMode(enabled: false)`，
///   外壳再补一层 `TickerMode`，双保险。
///
/// 外壳只画底部导航，不画页面内容；页眉、页眉中的动作与下拉刷新归各页面。
/// 个人十大任务归视图栏，页眉入口 push 视图栏内的子路由，底部始终选中视图。
class FieldShell extends StatefulWidget {
  const FieldShell({
    super.key,
    required this.navigationShell,
    required this.openTaskCreate,
    this.location,
    this.tabs = FieldTabRegistry.descriptors,
  });

  /// go_router 提供的分支容器（内含五个栏各自的 Navigator）。
  final StatefulNavigationShell navigationShell;

  /// 打开“新建任务”的必需入口回调；由装配方注入资格判断，外壳不自行放行。
  final Future<void> Function() openTaskCreate;

  /// 当前完整位置（兼容既有调用方的只读快照）。
  ///
  /// 个人十大任务改由视图栏承载后，外壳不再依赖位置推算日志面；该字段保留
  /// 给既有装配/测试读取当前地址，行为不依赖它。
  final String? location;

  /// 底部导航栏目表；默认即 [FieldTabRegistry.descriptors]。
  final List<FieldTabDescriptor> tabs;

  @override
  State<FieldShell> createState() => FieldShellState();
}

/// 外壳状态。类型公开，便于详情页返回逻辑与测试读取当前栏。
class FieldShellState extends State<FieldShell> {
  /// 栏与 `StatefulShellRoute` branch 下标的**显式**对应关系。
  ///
  /// 不直接依赖 `FieldBranch.values` 的顺序：branch 顺序在
  /// `field_app.dart` 的路由表里确定，这里写死一份并与导航表断言一致，
  /// 顺序写错时构建立刻失败，而不是悄悄把用户送到别的栏。
  static const List<FieldBranch> branchOrder = <FieldBranch>[
    FieldBranch.home,
    FieldBranch.calendar,
    FieldBranch.journal,
    FieldBranch.ai,
    FieldBranch.profile,
  ];

  /// 五个栏各自的可见性控制器（栏未构建时它也没有读者）。
  final Map<FieldBranch, FieldPageVisibilityController> _branchVisibility =
      <FieldBranch, FieldPageVisibilityController>{
        for (final branch in FieldBranch.values)
          branch: FieldPageVisibilityController(visible: false),
      };

  FieldBranch? _lastActive;

  /// 当前激活的栏：由分支容器的下标决定（详情压在外壳之上时也不变）。
  FieldBranch get activeBranch {
    final int index = widget.navigationShell.currentIndex;
    if (index < 0 || index >= branchOrder.length) return FieldBranch.home;
    return branchOrder[index];
  }

  @override
  void initState() {
    super.initState();
    _syncBranchVisibility();
  }

  @override
  void didUpdateWidget(FieldShell oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncBranchVisibility();
  }

  @override
  void dispose() {
    for (final controller in _branchVisibility.values) {
      controller.invalidate('disposed');
      controller.dispose();
    }
    super.dispose();
  }

  /// 只在栏切换时改可见性，避免每帧重复通知让页面白白作废读取。
  void _syncBranchVisibility() {
    final FieldBranch active = activeBranch;
    if (_lastActive == active) return;
    _lastActive = active;
    for (final entry in _branchVisibility.entries) {
      if (entry.key == active) {
        entry.value.markVisible();
      } else {
        entry.value.markHidden();
      }
    }
  }

  void _selectBranch(FieldBranch branch) {
    final int index = branchOrder.indexOf(branch);
    if (index < 0) return;
    // 其它栏回到上次的位置；视图栏始终回到 /calendar。个人十大任务是视图栏
    // 内的子路由，回到 /calendar 不会销毁视图栏的保活宿主（日历与十大任务
    // 两个 State 都还在），因此再次进入时草稿仍可恢复。
    widget.navigationShell.goBranch(
      index,
      initialLocation: branch == FieldBranch.calendar,
    );
  }

  /// 视图页眉「个人十大任务」入口：在视图栏内 push 子路由。
  ///
  /// 不切到日志栏、不替换视图栏页面：push 进视图栏 Navigator 后，底部仍选中
  /// 视图；返回动作/系统返回 pop 回 `/calendar`，日历的日期与视图模式原样保留。
  /// 视图栏的 `FieldCalendarBranchHost` 会保活十大任务页，回到视图后再进入时
  /// 未保存名单与顺序仍在。
  void _openCalendarPersonalTopTasks() {
    if (activeBranch != FieldBranch.calendar) {
      // 入口只存在于视图页眉；若调用方来自其它栏，先回到视图栏再打开。
      _selectBranch(FieldBranch.calendar);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        context.push(FieldRoutes.calendarPersonalTopTasks);
      });
      return;
    }
    context.push(FieldRoutes.calendarPersonalTopTasks);
  }

  /// 兼容首页「写今天的日志」使用的既有动作。
  ///
  /// 个人十大任务已不属于日志入口，日志只剩一个页面；切到日志栏即可，
  /// 不再存在「另一面」需要重置。
  void _setJournalFace(JournalFace face) {
    if (face == JournalFace.journal) {
      _selectBranch(FieldBranch.journal);
    }
  }

  @override
  Widget build(BuildContext context) {
    final FieldBranch active = activeBranch;

    assert(
      widget.tabs.length == branchOrder.length && !_misorderedTabs(widget.tabs),
      '底部导航栏目表必须与 FieldShell.branchOrder 一一对应：'
      '第 i 个栏目就是第 i 个 branch，顺序写错会把用户送到别的栏。',
    );

    return FieldBranchVisibilityScope(
      controllers: _branchVisibility,
      activeBranch: active,
      child: FieldPageActionsScope(
        actions: FieldPageActions(
          // 详情与只读全文是**根 Navigator** 上的路由：push 压在外壳之上，
          // 外壳与五个栏的 Navigator 都留在下面，pop 即回到来源页原位。
          openTaskDetail: (String taskId) =>
              context.push(FieldRoutes.taskDetailPath(taskId)),
          openTaskCreate: () => unawaited(widget.openTaskCreate()),
          openJournalDetail: (String journalId) =>
              context.push(FieldRoutes.journalDetailPath(journalId)),
          // 待审核入口复用既有总表，只带初始状态查询参数；是否可点仍由
          // 首页按服务端授权总数决定，外壳不自行判断资格。
          openNotifications: () async {
            await context.push(FieldRoutes.notifications);
          },
          openTaskReviews: () async {
            await context.push(FieldRoutes.taskOverviewPendingReview);
          },
          // 首页写日志时仍调用同一动作；日志入口不再有另一面。
          setJournalFace: _setJournalFace,
          goToBranch: _selectBranch,
          // 视图页眉的「个人十大任务」入口：push 视图栏子路由。
          openJournalPersonalTopTasks: _openCalendarPersonalTopTasks,
        ),
        child: Scaffold(
          // 页面自己提供 PageHeader；外壳不再用 Stack 叠加右下角悬浮控件。
          body: widget.navigationShell,
          // 导航外观（纸面底、柔和黄指示底、主文字色图形与文字）由主题的
          // `navigationBarTheme` 统一给出，外壳不再各自覆写一套配色。
          bottomNavigationBar: NavigationBar(
            height: 64,
            selectedIndex: branchOrder.indexOf(active),
            onDestinationSelected: (int index) =>
                _selectBranch(branchOrder[index]),
            destinations: widget.tabs
                .map(
                  (FieldTabDescriptor descriptor) => NavigationDestination(
                    icon: PaperIcon(
                      descriptor.glyph,
                      size: descriptor.iconSize,
                    ),
                    selectedIcon: PaperIcon(
                      descriptor.glyph,
                      size: descriptor.iconSize,
                      color: CheerfulSkin.maybeOf(context)?.navInk,
                      fill: CheerfulSkin.enabled(context)
                          ? AppTheme.colors(context).sky
                          : null,
                    ),
                    label: descriptor.label,
                    tooltip: descriptor.tooltip,
                  ),
                )
                .toList(growable: false),
          ),
        ),
      ),
    );
  }

  /// 栏目表顺序是否与 branch 顺序不一致（仅用于断言）。
  static bool _misorderedTabs(List<FieldTabDescriptor> tabs) {
    for (int i = 0; i < tabs.length && i < branchOrder.length; i++) {
      if (tabs[i].branch != branchOrder[i]) return true;
    }
    return false;
  }
}
