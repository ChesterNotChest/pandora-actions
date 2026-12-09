/// 员工端主页 —— 顶部公司摘要 + 下方私有每日事项月历。
///
/// 首页只保留公司十大目标、公司十大重要事项与当前账号的每日事项。个人十大
/// 任务和日志仍有独立页面，但首页不再读取或渲染它们。
library;

import 'dart:async';

import '../navigation/field_routes.dart';

import 'package:go_router/go_router.dart';

import 'package:flutter/material.dart';

import '../../core/auth/session_gate.dart';
import '../../core/theme/app_theme.dart';
import '../../core/time/business_time.dart';
import '../../core/ui/paper_ui.dart';
import '../features/daily_plans/daily_plans_controller.dart';
import '../features/daily_plans/daily_plans_repository.dart';
import '../features/daily_plans/daily_plans_section.dart';
import '../features/holiday/holiday_store.dart';
import '../features/home/home_bell_icon.dart';
import '../features/home/home_controller.dart';
import '../features/home/home_greeting_header.dart';
import '../features/home/home_grid.dart';
import '../features/home/home_models.dart';
import '../features/home/home_repository.dart';
import '../features/home/home_expanded_page.dart';
import '../features/home/pending_review_probe.dart';
import '../features/notifications/notification_bell.dart';
import '../features/notifications/notification_repository.dart';
import '../navigation/field_page_dependencies.dart';
import '../navigation/field_page_visibility.dart';
import '../navigation/session_bound_route.dart';

/// 员工端主页。
class FieldHomePage extends StatefulWidget {
  const FieldHomePage({
    super.key,
    this.repository,
    this.dailyPlansRepository,
    this.clock,
    this.businessTime,
    this.sessionKey,
    this.pendingReviewProbe,
    this.notificationRepository,
    this.holidayCalendarStore,
    this.onOpenProfile,
  });

  /// 顶部公司摘要读取端口。
  final FieldHomeRepository? repository;

  /// 首页头像与本人 ID 的身份入口；省略时切换到现有「我的」栏根。
  final VoidCallback? onOpenProfile;

  /// 每日事项读取端口；省略时读取页面依赖，未连接则显式失败。
  final DailyPlansRepository? dailyPlansRepository;

  /// 业务时钟；测试可固定「今天」。
  final FieldHomeClock? clock;

  /// 业务时区；省略时读取页面依赖或构建配置。
  final BusinessTime? businessTime;

  /// 会话隔离键；省略时读取当前登录 userId。
  final String? sessionKey;

  final PendingReviewProbe? pendingReviewProbe;
  final NotificationRepository? notificationRepository;

  /// 公共节假日缓存；省略时读取页面依赖，未连接则不显示标记。
  final HolidayCalendarStore? holidayCalendarStore;

  static const Key notificationBellKey = ValueKey<String>(
    'field-home-notification-bell',
  );

  @override
  State<FieldHomePage> createState() => _FieldHomePageState();
}

class _FieldHomePageState extends State<FieldHomePage> {
  late FieldHomeController _home;
  late FieldHomeClock _homeClock;
  DailyPlansController? _daily;
  DailyPlansRepository? _dailyRepository;
  BusinessTime? _dailyTime;
  String? _dailySessionKey;
  FieldHomeClock? _dailyClock;

  final _bellKey = GlobalKey<NotificationBellState>();
  final _dailySectionKey = GlobalKey<DailyPlansSectionState>();

  @override
  void initState() {
    super.initState();
    _homeClock =
        widget.clock ?? FieldHomeClock.configured(time: widget.businessTime);
    _home = _buildHomeController();
  }

  FieldHomeController _buildHomeController() => FieldHomeController(
    repository: widget.repository ?? const UnconnectedFieldHomeRepository(),
    clock: _homeClock,
  );

  @override
  void didUpdateWidget(FieldHomePage oldWidget) {
    super.didUpdateWidget(oldWidget);
    final bool homeConfigChanged =
        oldWidget.clock != widget.clock ||
        oldWidget.businessTime != widget.businessTime;
    if (homeConfigChanged) {
      _homeClock =
          widget.clock ?? FieldHomeClock.configured(time: widget.businessTime);
    }
    if (!identical(oldWidget.repository, widget.repository) ||
        homeConfigChanged) {
      _home.dispose();
      _home = _buildHomeController();
      _home.setVisible(FieldPageVisibilityScope.isPageVisible(context));
      unawaited(_home.loadAllIfNeeded());
    }
    final bool dailyConfigChanged =
        oldWidget.dailyPlansRepository != widget.dailyPlansRepository ||
        oldWidget.businessTime != widget.businessTime ||
        oldWidget.sessionKey != widget.sessionKey ||
        oldWidget.clock != widget.clock;
    if (dailyConfigChanged) {
      _syncDailyController(
        visible: FieldPageVisibilityScope.isPageVisible(context),
      );
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final bool visible = FieldPageVisibilityScope.isPageVisible(context);
    _home.setVisible(visible);
    if (visible) unawaited(_home.loadAllIfNeeded());
    _syncDailyController(visible: visible);
  }

  void _syncDailyController({required bool visible}) {
    final FieldPageDependencies dependencies = FieldPageDependencies.of(
      context,
    );
    final DailyPlansRepository repository =
        widget.dailyPlansRepository ?? dependencies.dailyPlansRepository;
    final BusinessTime time =
        widget.businessTime ??
        dependencies.businessTime ??
        BusinessTime.fromEnvironment();
    final String? sessionKey =
        widget.sessionKey ?? dependencies.session?.user.id.toString();
    final bool changed =
        _daily == null ||
        !identical(repository, _dailyRepository) ||
        time != _dailyTime ||
        sessionKey != _dailySessionKey ||
        !identical(_homeClock, _dailyClock);
    if (changed) {
      _daily?.dispose();
      _daily = DailyPlansController(
        repository: repository,
        businessTime: time,
        sessionKey: sessionKey,
        now: _homeClock.now,
      );
      _dailyRepository = repository;
      _dailyTime = time;
      _dailySessionKey = sessionKey;
      _dailyClock = _homeClock;
    } else {
      _daily!.updateSession(sessionKey);
    }
    final DailyPlansController daily = _daily!;
    daily.setVisible(visible);
    if (visible && changed) unawaited(daily.ensureLoaded());
  }

  Future<void> _refreshAll() async {
    await Future.wait<void>([
      _home.refreshAll(),
      if (_daily != null) _daily!.refresh(),
      if (_bellKey.currentState != null) _bellKey.currentState!.refresh(),
    ]);
  }

  Future<void> _expand(HomeSectionId section) async {
    final FieldPageDependencies dependencies = FieldPageDependencies.of(
      context,
    );
    await Navigator.of(context, rootNavigator: true).push<void>(
      MaterialPageRoute(
        builder: (_) {
          final page = HomeExpandedPage(
            section: section,
            clock: _homeClock,
            repository:
                widget.repository ?? const UnconnectedFieldHomeRepository(),
          );
          final session = dependencies.sessionController;
          final Widget content = session == null
              ? page
              : SessionGate(controller: session, child: page);
          return FieldPageDependenciesScope(
            dependencies: dependencies,
            child: session == null
                ? content
                : SessionBoundRoute(controller: session, child: content),
          );
        },
      ),
    );
    if (mounted) await _home.retry(section);
  }

  @override
  void dispose() {
    _daily?.dispose();
    _home.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bool visible = FieldPageVisibilityScope.isPageVisible(context);
    final DailyPlansController? daily = _daily;
    if (daily == null) {
      return const SizedBox.shrink();
    }
    final FieldPageDependencies dependencies = FieldPageDependencies.of(
      context,
    );
    final HomePalette palette = HomePalette.of(context);
    final double layoutScale = MediaQuery.textScalerOf(context)
        .scale(1)
        .clamp(1.0, 1.3);
    final BusinessTime businessTime = daily.businessTime;
    return FieldPageFrame(
      showAppBar: false,
      isVisible: visible,
      backgroundGradient: palette.backgroundGradient,
      onRefresh: _refreshAll,
      onVisibilityChanged: (bool value) {
        _home.setVisible(value);
        daily.setVisible(value);
        if (value) {
          _dailySectionKey.currentState?.refreshHolidayRange();
          unawaited(_home.loadAllIfNeeded());
          unawaited(daily.ensureLoaded(force: true));
        }
      },
      padding: const EdgeInsets.fromLTRB(
        AppSpace.fieldPage,
        0,
        AppSpace.fieldPage,
        AppSpace.fieldPage,
      ),
      child: LayoutBuilder(
        builder: (BuildContext context, BoxConstraints constraints) {
          final double gap = 16 * layoutScale;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              HomeGreetingHeader(
                user: dependencies.user,
                clock: _homeClock,
                businessTime: businessTime,
                onOpenProfile:
                    widget.onOpenProfile ??
                    () => context.go(FieldRoutes.profile),
                avatarRepository: dependencies.avatarRepository,
                isVisible: visible,
                trailing: KeyedSubtree(
                  key: FieldHomePage.notificationBellKey,
                  child: NotificationBell(
                    key: _bellKey,
                    repository: widget.notificationRepository,
                    size: 48 * layoutScale,
                    icon: HomeBellIcon(
                      size: 24 * layoutScale,
                      color: palette.ink,
                      fill: palette.bellFill,
                    ),
                  ),
                ),
              ),
              SizedBox(
                height: 126 * layoutScale,
                child: AnimatedBuilder(
                  animation: _home,
                  builder: (BuildContext context, Widget? _) =>
                      HomeSummaryStrip(
                        controller: _home,
                        onExpand: (HomeSectionId section) =>
                            unawaited(_expand(section)),
                      ),
                ),
              ),
              SizedBox(height: gap),
              Expanded(
                child: DailyPlansSection(
                  key: _dailySectionKey,
                  controller: daily,
                  businessTime: daily.businessTime,
                  isVisible: visible,
                  holidayCalendarStore:
                      widget.holidayCalendarStore ??
                      dependencies.holidayCalendarStore,
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
