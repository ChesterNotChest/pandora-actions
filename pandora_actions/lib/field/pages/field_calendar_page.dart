import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../core/ui/paper_ui.dart';
import '../features/calendar/calendar_clock.dart';
import '../features/calendar/calendar_controller.dart';
import '../features/calendar/calendar_day_view.dart';
import '../features/calendar/calendar_layout.dart';
import '../features/calendar/calendar_month_picker.dart';
import '../features/calendar/calendar_month_view.dart';
import '../features/calendar/calendar_repository.dart';
import '../features/calendar/calendar_week_view.dart';
import '../navigation/field_page_actions.dart';
import '../navigation/field_page_visibility.dart';

/// 员工端**视图页**（底部入口「视图」，路由 `/calendar`）。
///
/// 页面本身提供月、周、日三种粒度的**子视图**（不是三条路由、也不是新的底部入口，
/// 也没有年视图）：默认进入月视图；月点日期/省略号/任务行 → 该日期所在周；
/// 周点日期 → 该日日视图、点任务项 → 任务完整详情；日点任务项 → 任务完整详情。
/// 返回逐级且与进入路径一致（日 → 周 → 月，跨月周返回最初进入的月份）。
///
/// 数据边界：本页只声明它需要读到什么（`FieldCalendarRepository`）。
/// 生产入口已接入真实适配器；独立控件未注入时，因此默认实现 [UnavailableCalendarRepository] 对任何读取
/// 都**真实失败**并给出失败说明与重试入口 —— 不用空结果、模拟数据或假成功替代。
/// 测试可注入明确的测试替身；生产没有回退路径。
///
/// 视觉与交互全部引用 `frontend--design-language` 的公共实现（`core/ui/paper_ui.dart`
/// 与 `core/theme/app_theme.dart`）：页眉不放刷新、刷新走下拉手势、任务名称用共用
/// 溢出文本在条内自动滚动与手动拖动、任务着色沿用低饱和半透明约定。
class FieldCalendarPage extends StatefulWidget {
  const FieldCalendarPage({super.key, this.repository, this.clock});

  /// 视图数据读取端口；未注入时使用未连接的真实失败实现。
  final FieldCalendarRepository? repository;

  /// 业务时钟（东八区）；测试可注入固定「今天」，默认取真实时间。
  final CalendarClock? clock;

  @override
  State<FieldCalendarPage> createState() => FieldCalendarPageState();
}

class FieldCalendarPageState extends State<FieldCalendarPage> {
  late final CalendarController _controller;

  /// 外壳可见性（`frontend--field-navigation`）：不可见时不读取、不呈现加载态。
  bool _scopeVisible = true;

  /// 路由/应用可见性（页面被详情等路由遮挡、应用退到后台时为 false）。
  bool _frameVisible = true;

  double _horizontalTravel = 0;

  void _finishHorizontalDrag(DragEndDetails details) {
    final double travel = _horizontalTravel;
    _horizontalTravel = 0;
    if (!(_scopeVisible && _frameVisible)) return;
    // 短促横滑或足够距离的拖动才翻页，轻触和纵向滚动不改变日期。
    final double velocity = details.primaryVelocity ?? 0;
    if (travel.abs() < 48 && !(travel.abs() >= 24 && velocity.abs() >= 300)) {
      return;
    }
    _controller.showAdjacentPeriod(forward: travel < 0);
  }

  @override
  void initState() {
    super.initState();
    _controller = CalendarController(
      repository: widget.repository,
      clock: widget.clock,
    );
    _controller.addListener(_onControllerChanged);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _scopeVisible = FieldPageVisibilityScope.isPageVisible(context);
    _syncVisibility();
  }

  @override
  void dispose() {
    _controller.removeListener(_onControllerChanged);
    _controller.dispose();
    super.dispose();
  }

  void _onControllerChanged() {
    if (mounted) setState(() {});
  }

  void _syncVisibility() {
    final bool effective = _scopeVisible && _frameVisible;
    _controller.setVisible(effective);
    if (effective) unawaited(_controller.ensureLoaded());
  }

  /// 日视图页眉上下文为所选日期；月、周在 [_header] 里用专用页眉控件。
  String? _contextLabel(CalendarController controller) {
    switch (controller.level) {
      case CalendarLevel.month:
      case CalendarLevel.week:
        return null;
      case CalendarLevel.day:
        return AppDate.day(controller.selectedDay);
    }
  }

  /// 打开任务完整详情。
  ///
  /// 走外壳提供的导航动作（`FieldPageActions.openTaskDetail`），因此详情页的
  /// 实际构造（`TaskDetailPage({required String taskId})`）与 `/task/:id` 路由
  /// 都由 navigation owner 决定，本页不构造详情页、不写路径字面量、不直接跳转。
  /// 脱离外壳时**如实提示**入口不可用，不静默失败、也不假装已打开。
  void _openTaskDetail(String taskId) {
    final FieldPageActions? actions = FieldPageActions.maybeOf(context);
    if (actions == null) {
      ScaffoldMessenger.maybeOf(
        context,
      )?.showSnackBar(const SnackBar(content: Text('任务详情入口未接入导航，暂时无法打开任务详情')));
      return;
    }
    actions.openTaskDetail(taskId);
  }

  /// 年月面板：**确认后**才生效；取消、点遮罩或返回都不改变显示月份。
  Future<void> _pickMonth() async {
    final CalendarController controller = _controller;
    final DateTime? selected = await CalendarMonthPickerDialog.show(
      context,
      initialMonth: controller.visibleMonth,
      today: controller.today,
    );
    if (!mounted || selected == null) return;
    controller.applyMonthSelection(selected.year, selected.month);
  }

  /// 页眉上下文：月级年月选择/翻月、周级完整起止日期都放在真实 PageHeader；
  /// 日级以所选日期为上下文。正文不再另占一条日期栏。
  PageHeader _header(CalendarController controller) {
    final VoidCallback? createTask = FieldPageActions.maybeOf(context)
        ?.openTaskCreate;
    final List<HeaderAction> actions = <HeaderAction>[
      if (createTask != null)
        HeaderAction(
          glyph: PaperGlyph.plus,
          semanticLabel: '新建任务',
          tooltip: '新建任务',
          onPressed: createTask,
        ),
    ];
    if (controller.level == CalendarLevel.month) {
      return PageHeader(
        contextWidget: CalendarMonthHeader(
          month: controller.visibleMonth,
          showsBackToCurrentMonth: controller.showsBackToCurrentMonth,
          onPickMonth: () => unawaited(_pickMonth()),
          onPreviousMonth: controller.showPreviousMonth,
          onNextMonth: controller.showNextMonth,
          onBackToCurrentMonth: controller.backToCurrentMonth,
        ),
        automaticallyImplyLeading: false,
        actions: actions,
      );
    }
    if (controller.level == CalendarLevel.week) {
      return PageHeader(
        contextWidget: CalendarWeekRange(weekStart: controller.weekStart),
        showBack: true,
        onBack: () => controller.goBackOneLevel(),
        actions: actions,
      );
    }
    return PageHeader(
      contextLabel: _contextLabel(controller),
      showBack: true,
      onBack: () => controller.goBackOneLevel(),
      actions: actions,
    );
  }

  @override
  Widget build(BuildContext context) {
    final CalendarController controller = _controller;

    return PopScope<Object?>(
      // 只有在本页可见且不在月视图时才接管系统返回；被遮挡时不抢外壳的返回。
      canPop: !controller.isVisible || controller.level == CalendarLevel.month,
      onPopInvokedWithResult: (bool didPop, Object? result) {
        if (didPop) return;
        // 逐级返回：日 → 周 → 月，不直接从日跳回月。
        controller.goBackOneLevel();
      },
      child: FieldPageFrame(
        header: _header(controller),
        isVisible: _scopeVisible,
        onRefresh: controller.refresh,
        onVisibilityChanged: (bool visible) {
          if (visible == _frameVisible) return;
          _frameVisible = visible;
          _syncVisibility();
        },
        child: Semantics(
          onScrollLeft: () => controller.showAdjacentPeriod(forward: true),
          onScrollRight: () => controller.showAdjacentPeriod(forward: false),
          child: GestureDetector(
            key: const Key('calendar-period-swipe'),
            behavior: HitTestBehavior.opaque,
            onHorizontalDragStart: (_) => _horizontalTravel = 0,
            onHorizontalDragUpdate: (details) =>
                _horizontalTravel += details.primaryDelta ?? 0,
            onHorizontalDragEnd: _finishHorizontalDrag,
            onHorizontalDragCancel: () => _horizontalTravel = 0,
            child: ColoredBox(
              // 整个正文面都是可接收手势的页面区域：空状态条、任务条下方留白这类
              // 「当前没有子控件」的地方也能起点下拉刷新（触点不必落在网格或卡片上）。
              // 颜色取当前主题纸面角色，与页面框架底色一致，不产生视觉变化。
              color: AppTheme.colors(context).paper,
              child: _body(controller),
            ),
          ),
        ),
      ),
    );
  }

  Widget _body(CalendarController controller) {
    switch (controller.level) {
      case CalendarLevel.month:
        return CalendarMonthView(
          month: controller.visibleMonth,
          today: controller.today,
          selectedDay: controller.selectedDay,
          grid: controller.monthGrid,
          bands: controller.monthBands,
          phase: controller.phase,
          failure: controller.failure,
          truncated: controller.rangeTruncated,
          onOpenWeek: controller.openWeekFor,
          onRetry: () => unawaited(controller.retry()),
        );

      case CalendarLevel.week:
        return CalendarWeekView(
          weekStart: controller.weekStart,
          today: controller.today,
          selectedDay: controller.selectedDay,
          layout: CalendarTaskLayout.weekLayout(
            weekStart: controller.weekStart,
            tasks: controller.rangeTasks,
          ),
          phase: controller.phase,
          failure: controller.failure,
          truncated: controller.rangeTruncated,
          onRetry: () => unawaited(controller.retry()),
          onOpenDay: controller.openDay,
          onOpenTask: _openTaskDetail,
        );

      case CalendarLevel.day:
        return CalendarDayView(
          tasks: controller.dayTasks,
          hasMore: controller.dayHasMore,
          isLoadingMore: controller.isLoadingMoreDay,
          failure: controller.dayFailure,
          phase: controller.dayPhase,
          isEmpty: controller.dayIsEmpty,
          onOpenTask: _openTaskDetail,
          onRetry: () => unawaited(controller.retryDay()),
          onLoadMore: () => unawaited(controller.loadMoreDay()),
        );
    }
  }
}
