import 'dart:async';

import 'style/field_visual_style.dart';

import 'package:pandora_actions/core/theme/visual_brightness.dart';

import 'features/customer/customer_repository.dart';
import 'features/customer/customer_route_pages.dart';

import 'package:pandora_actions/core/people_lookup/people_lookup_repository.dart';

import 'features/notifications/background/background_notification_workmanager.dart';
import 'features/notifications/notification_journal_page.dart';
import 'features/journal/domain/journal_repository.dart';
import 'features/notifications/notification_repository.dart';
import 'features/notifications/notification_pages.dart';
import 'features/notifications/notification_task_page.dart';
import 'features/task_overview/task_overview_page.dart';
import 'features/task_overview/task_overview_repository.dart';

import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show kIsWeb, defaultTargetPlatform;
import 'package:go_router/go_router.dart';
import 'package:pandora_actions/core/auth/auth.dart';
import 'package:pandora_actions/core/router/app_router.dart';
import 'package:pandora_actions/core/runtime/runtime.dart';
import 'package:pandora_actions/core/theme/app_tokens.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';
import 'package:pandora_actions/core/ui/task_status.dart';
import 'package:pandora_actions/field/api/field_backend_dependencies.dart';
import 'package:pandora_actions/field/api/field_data_sources.dart';
import 'package:pandora_actions/field/features/person_calendar/field_person_calendar_page.dart';
import 'package:pandora_actions/field/features/task_detail/task_detail_repository.dart';
import 'package:pandora_actions/field/navigation/field_branch.dart';
import 'package:pandora_actions/field/navigation/field_branch_visibility.dart';
import 'package:pandora_actions/field/navigation/field_calendar_branch_host.dart';
import 'package:pandora_actions/field/navigation/field_page_dependencies.dart';
import 'package:pandora_actions/field/navigation/field_page_router.dart';
import 'package:pandora_actions/field/navigation/field_page_slots.dart';
import 'package:pandora_actions/field/navigation/field_route_origin.dart';
import 'package:pandora_actions/field/navigation/field_routes.dart';
import 'package:pandora_actions/field/navigation/field_shell.dart';
import 'package:pandora_actions/field/pages/field_task_create_page.dart';
import 'package:pandora_actions/core/avatar/avatar_repository.dart';

/// 员工端应用根。入口文件为 `lib/main_field.dart`。
///
/// 构建：`flutter build apk -t lib/main_field.dart`
///
/// 本入口的路由表与产物**不包含**管理端任何代码 —— 见
/// openspec/changes/archive/2026-09-19-bootstrap-scaffold/specs/client-entrypoints/spec.md。
/// `test/field/navigation/field_entry_boundary_test.dart` 有一条守卫断言
/// `lib/field/**` 不 import `lib/admin/**`。
///
/// ## 会话不是可选项（没有「无会话即放行」的分支）
///
/// * 路由以 `/login` 为起点，并由 `core/auth` 的 `AuthRouteGuard` 守卫：
///   未登录访问任何受保护位置都会被重定向回登录页，页面组件根本不会被构建；
/// * 登录界面是 `core/auth` 的**唯一**实现 `SharedLoginPage(variant: field)`；
/// * `refreshListenable` 传会话控制器，登录成功/退出后守卫会自动重判；
/// * 连会话控制器都取不到（缺少 [RuntimeScope]）时同样只渲染登录页：
///   提交会如实报告「登录不可用」，**绝不**进入工作区。
///
/// ## 路由表结构（保活的正确做法）
///
/// ```text
/// 根 Navigator
///   ├─ /login                       共用登录页
///   ├─ /task/:id                    任务详情（push 在外壳之上）
///   ├─ /journal/history/:id         日志只读全文（push 在外壳之上）
///   └─ StatefulShellRoute.indexedStack
///        ├─ branch 0  /                     主页
///        ├─ branch 1  /calendar             视图（含 /calendar/personal-top-tasks）
///        ├─ branch 2  /journal              日志（+ /journal/history）
///        ├─ branch 3  /ai                   AI 分析
///        └─ branch 4  /profile              我的（+ /profile/edit、/profile/password）
/// ```
///
/// 个人十大任务由视图栏承载：`/calendar/personal-top-tasks` 是视图栏内的
/// 子路由，旧日志入口 `/journal/personal-top-tasks` 会重定向到这里。视图栏
/// 的保活宿主同时持有日历与十大任务页，返回视图或切换底部栏不会销毁草稿。
///
/// 每个 branch 有**自己的 Navigator**（go_router 内部创建），因此：
/// 未访问过的栏不构建、每栏状态各自保留、同一页面绝不会被挂载多次。
/// 详情与只读全文放在根 Navigator 上，`push` 后外壳与五个栏都留在下面，
/// `pop` 回到来源页原位（`frontend--field-task-detail`「返回进入它的来源页面」）。
class FieldApp extends StatefulWidget {
  const FieldApp({
    super.key,
    this.slots = const FieldPageSlots(),
    this.dataSources,
    this.dataSourcesFactory,
    this.backendDependenciesFactory,
    this.customerRepositoryFactory,
    this.visualStyle,
    this.visualBrightness,
  });

  /// 页面接线点；见 [FieldPageSlots]。默认全部为各页真实实现。
  final FieldPageSlots slots;

  /// 程序级运行时风格源；切换仅重建主题，不重建会话与路由。
  final FieldVisualStyleController? visualStyle;

  /// 员工端明暗源；生产入口注入与风格共享存储的实例，测试/嵌入方可省略。
  final VisualBrightnessController? visualBrightness;

  /// 测试或嵌入方注入的真实适配器集合；生产省略时从 RuntimeScope 创建。
  final FieldDataSources? dataSources;

  /// 测试/嵌入方按运行时构造适配器集合的工厂。生产省略，使用共享
  /// `BackendApi` 的默认装配；每次登录会话变更都会重新调用。
  final FieldDataSources Function(RuntimeHandle runtime)? dataSourcesFactory;

  /// 开屏移交当前会话已预加载的数据源；创建后由本应用负责销毁。
  final FieldBackendDependencies? Function(RuntimeHandle runtime)?
  backendDependenciesFactory;

  /// A's generated-client adapter is supplied for each signed-in session.
  final CustomerRepository Function(RuntimeHandle runtime)?
  customerRepositoryFactory;

  @override
  State<FieldApp> createState() => _FieldAppState();
}

class _FieldAppState extends State<FieldApp> with WidgetsBindingObserver {
  FieldVisualStyleController? _ownedVisualStyle;
  FieldVisualStyleController get _style =>
      widget.visualStyle ??
      (_ownedVisualStyle ??= FieldVisualStyleController());
  VisualBrightnessController? _ownedVisualBrightness;
  VisualBrightnessController get _brightness =>
      widget.visualBrightness ??
      (_ownedVisualBrightness ??= VisualBrightnessController());
  AuthSessionController? _session;
  AuthRepository? _authRepository;
  GoRouter? _router;

  /// 入口读取部门事实期间的防重；不把读取中当成无部门。
  bool _openingTaskCreate = false;

  @override
  void initState() {
    super.initState();
    BackgroundNotifications.taps.addListener(_onNotificationTap);
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foregroundNotificationTimer?.cancel();
    _foregroundNotificationTimer = null;
    if (state == AppLifecycleState.resumed) {
      _backgroundCoordinator?.allowForeground();
      _startBackgroundNotifications(checkNow: true);
      _scheduleForegroundNotifications();
    } else {
      _backgroundCoordinator?.pauseForeground();
    }
  }

  void _scheduleForegroundNotifications() {
    if (_backgroundCoordinator == null ||
        WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed) {
      return;
    }
    _foregroundNotificationTimer ??= Timer.periodic(
      foregroundNotificationFrequency,
      (_) => _startBackgroundNotifications(checkNow: true),
    );
  }

  void _startBackgroundNotifications({
    bool requestPermission = false,
    bool checkNow = false,
  }) {
    final coordinator = _backgroundCoordinator;
    if (coordinator == null) return;
    unawaited(
      _backgroundTransition
          .then((_) async {
            if (!mounted || !identical(coordinator, _backgroundCoordinator)) {
              return;
            }
            if (checkNow &&
                WidgetsBinding.instance.lifecycleState !=
                    AppLifecycleState.resumed) {
              return;
            }
            await coordinator.start(
              requestPermission: requestPermission,
              checkNow: checkNow,
            );
          })
          .catchError((Object error) {
            debugPrint('启动后台通知失败: $error');
          }),
    );
  }

  void _onNotificationTap() => _consumeNotificationTap();

  /// 冷/热启动只消费一次：session 尚未恢复时继续保留 payload；
  /// 恢复后仍无会话、payload 非法或账号不符才丢弃。
  void _consumeNotificationTap() {
    final session = _session;
    final router = _router;
    if (session == null || router == null) return;
    if (!session.state.isSignedIn) {
      if (session.state.status == AuthStatus.signedOut) {
        BackgroundNotifications.taps.consume(
          currentUserId: null,
          sessionRestored: true,
        );
      }
      return;
    }
    final target = BackgroundNotifications.taps.consume(
      currentUserId: session.state.user?.id,
      sessionRestored: true,
    );
    if (target == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      // 延迟帧期间可能退出/切号或重建 router；导航前复核实际当前 owner
      // 和当前 router，绝不能把 A 的 payload 交给 B 的 router。
      final currentSession = _session?.state;
      final currentRouter = _router;
      if (currentRouter == null ||
          currentSession == null ||
          !currentSession.isSignedIn ||
          currentSession.user?.id != target.ownerUserId) {
        return;
      }
      currentRouter.go(target.location);
    });
  }

  /// 最近一次「属于底部某栏」的真实路由位置。
  ///
  /// 任务详情等覆盖层是根 Navigator 上的兄弟路由，页面里读不到外壳栏；
  /// 由导航 owner 在 Router 之上监听路由并登记，供详情进入时记下原入口。
  final FieldRouteOriginBook _routeOrigin = FieldRouteOriginBook();

  FieldPageDependencies _dependencies = FieldPageDependencies.none;
  FieldBackendDependencies? _backendDependencies;
  FieldDataSources? _dataSources;
  CustomerRepository? _customerRepository;
  RuntimeHandle? _runtime;
  final _unavailableNotifications = UnavailableNotificationRepository();
  NotificationRepository get _notifications =>
      _dataSources?.notificationRepository ?? _unavailableNotifications;
  BackgroundNotificationSessionCoordinator? _backgroundCoordinator;
  Timer? _foregroundNotificationTimer;
  Future<void> _backgroundTransition = Future<void>.value();
  String? _backgroundOwnerUserId;

  /// identity + 长期凭据的会话作用域。资料名称/职位刷新不改变它，访问凭据
  /// 到期后的静默刷新也不改变它，因此普通校验或刷新不会清掉页面草稿；
  /// 退出、换人、重新登录会改变它。
  String? _sessionScopeKey;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // RuntimeScope 由入口包在应用根之上（见 lib/main_field.dart）。
    final RuntimeHandle? runtime = RuntimeScope.maybeOf(context);
    final AuthSessionController? resolved = runtime?.session;
    if (identical(runtime, _runtime) && identical(resolved, _session)) {
      return;
    }
    _session?.removeListener(_onSessionChanged);
    _disposeRouter();
    _routeOrigin.reset();
    _backendDependencies?.dispose();
    _backendDependencies = null;
    _dataSources = null;
    _sessionScopeKey = null;
    _runtime = runtime;
    _session = resolved;
    _authRepository = runtime?.authRepository;
    _session?.addListener(_onSessionChanged);
    _syncSessionScope();
  }

  void _onSessionChanged() {
    if (!mounted) return;
    setState(_syncSessionScope);
    _consumeNotificationTap();
  }

  /// 只在 token 或用户身份变化时重建数据源与路由。
  ///
  /// 这样 A 退出后 B 登录不会复用 A 的 `ProfileApiRepository` 缓存，也不会
  /// 复用 A 保活的页面；而同一会话的 `/me` 校验、姓名/职位/准入字段刷新
  /// 不会改变 key，未保存草稿不会被误清。
  void _syncSessionScope() {
    final AuthSession? authSession = _session?.state.session;
    final String? nextKey = _scopeKeyOf(authSession);
    if (nextKey == _sessionScopeKey && _router != null) {
      return;
    }
    final String? previousOwner = _backgroundOwnerUserId;
    final String? nextOwner = authSession?.user.id;
    final previous = _backgroundCoordinator;
    previous?.dispose();
    _backgroundCoordinator = null;
    _foregroundNotificationTimer?.cancel();
    _foregroundNotificationTimer = null;
    final clearCache = _backendDependencies?.api.clearConditionalCache;
    if (previousOwner != null &&
        previousOwner != nextOwner &&
        shouldInitializeAndroidBackgroundNotifications(
          isWeb: kIsWeb,
          platform: defaultTargetPlatform,
        )) {
      // 清理不等待在途基线请求；新账号只等待旧账号清理完成。
      final cleanup = previous != null
          ? previous.stop()
          : BackgroundNotifications.onSessionChanged(
              previousUserId: previousOwner,
              nextUserId: nextOwner,
              clearConditionalCache: clearCache,
            );
      _backgroundTransition =
          Future.wait<void>([_backgroundTransition, cleanup])
              .then((_) {})
              .catchError((Object error) {
                debugPrint('清理后台通知失败: $error');
              });
    }
    _backgroundOwnerUserId = nextOwner;
    _sessionScopeKey = nextKey;
    _disposeRouter();
    _routeOrigin.reset();
    _backendDependencies?.dispose();
    _backendDependencies = null;
    _dataSources = null;
    _customerRepository = null;
    if (authSession == null || _session == null) {
      // 未登录仍保留登录路由（外壳不渲染工作区），但不创建业务适配器。
      if (_session != null) {
        _router = _buildRouter(_session!);
        _attachRouter(_router!);
      }
      return;
    }
    final runtime = _runtime;
    if (runtime != null) {
      _customerRepository = widget.customerRepositoryFactory?.call(runtime);
    }
    if (widget.dataSources != null) {
      _dataSources = widget.dataSources;
    } else if (widget.dataSourcesFactory != null && _runtime != null) {
      _dataSources = widget.dataSourcesFactory!(_runtime!);
    } else if (_runtime != null) {
      _backendDependencies =
          widget.backendDependenciesFactory?.call(_runtime!) ??
          FieldBackendDependencies.tryCreate(_runtime!);
      _dataSources = _backendDependencies?.dataSources;
    }
    _customerRepository ??= _dataSources?.customerRepository;
    if (shouldInitializeAndroidBackgroundNotifications(
      isWeb: kIsWeb,
      platform: defaultTargetPlatform,
    )) {
      _backgroundCoordinator = BackgroundNotifications.createSessionCoordinator(
        repository: _notifications,
        ownerUserId: authSession.user.id,
        apiBaseUrl: _runtime?.info.apiBaseUrl?.toString(),
        clearConditionalCache: _backendDependencies?.api.clearConditionalCache,
        currentOwnerUserId: () => _session?.state.user?.id,
      );
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _startBackgroundNotifications(requestPermission: true);
        _scheduleForegroundNotifications();
      });
    }
    _router = _buildRouter(_session!);
    _attachRouter(_router!);
  }

  /// 记录当前路由位置：能归属到底部某栏的位置才登记；无栏归属的覆盖层不覆盖。
  void _onRouteChanged() {
    final GoRouter? router = _router;
    if (router == null) return;
    _routeOrigin.record(
      router.routerDelegate.currentConfiguration.uri.toString(),
    );
  }

  void _attachRouter(GoRouter router) {
    router.routerDelegate.addListener(_onRouteChanged);
    _onRouteChanged();
    _consumeNotificationTap();
  }

  void _disposeRouter() {
    _router?.routerDelegate.removeListener(_onRouteChanged);
    _router?.dispose();
    _router = null;
  }

  static String? _scopeKeyOf(AuthSession? session) => session == null
      ? null
      : '${session.endpoint.name}\u0000${session.user.id}\u0000'
            '${session.refreshToken ?? session.token}';

  @override
  void dispose() {
    BackgroundNotifications.taps.removeListener(_onNotificationTap);
    WidgetsBinding.instance.removeObserver(this);
    _foregroundNotificationTimer?.cancel();
    _backgroundCoordinator?.dispose();
    _ownedVisualStyle?.dispose();
    _ownedVisualBrightness?.dispose();
    _session?.removeListener(_onSessionChanged);
    _disposeRouter();
    _routeOrigin.dispose();
    _backendDependencies?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final GoRouter? router = _router;
    final AuthSessionController? session = _session;

    final Widget content;
    if (router == null || session == null) {
      // 失败关闭：只有登录界面，没有工作区、没有任何业务读取。
      content = const FieldSessionUnavailablePage();
    } else {
      // 每次构建都刷新依赖快照，页面槽位拿到的会话信息不会停留在旧值；
      // 页面也可以直接用 FieldPageDependencies.of(context) 读取同一份。
      _dependencies = FieldPageDependencies.fromRuntime(
        sessionController: session,
        authRepository: _authRepository,
        dataSources: _dataSources,
        businessTime: _runtime?.businessTime,
      );
      content = AvatarRepositoryScope(
        repository: _dataSources?.avatarRepository,
        child: FieldPageDependenciesScope(
          dependencies: _dependencies,
          // 路由之上再加一层共享会话门：会话恢复期间显示轻量占位（既不闪登录页，
          // 也不放行工作区），未登录显示共用登录页。与守卫一起保证「没有会话就
          // 没有工作区」在渲染层也成立，而不是只靠跳转。
          child: SessionGate(
            controller: session,
            child: CustomerRepositoryScope(
              repository: _customerRepository,
              child: Router.withConfig(config: router),
            ),
          ),
        ),
      );
    }

    return FieldRouteOriginScope(
      origin: _routeOrigin,
      child: VisualBrightnessScope(
        controller: _brightness,
        child: FieldVisualStyleScope(
          controller: _style,
          child: ListenableBuilder(
            listenable: Listenable.merge(<Listenable>[_style, _brightness]),
            child: content,
            builder: (context, child) {
              final style = _style.value;
              return MaterialApp(
                title: 'Pandora Actions',
                debugShowCheckedModeBanner: false,
                theme: style.theme(Brightness.light),
                darkTheme: style.theme(Brightness.dark),
                themeMode: _brightness.value.themeMode,
                home: child,
              );
            },
          ),
        ),
      ),
    );
  }

  GoRouter _buildRouter(AuthSessionController session) {
    final AuthRouteGuard guard = AuthRouteGuard(
      controller: session,
      // 员工端只需要认证；不得打开管理端准入开关（那会让员工端永远回登录页）。
      requiresAuthentication: true,
      requiresAdminAdmission: false,
      loginPath: FieldRoutes.login,
      homePath: FieldRoutes.home,
    );

    return AppRouter.createRouter(
      // 起点是登录页：未登录时受保护页面不会被构建，也就不可能发请求。
      initialLocation: FieldRoutes.login,
      // 会话变化后重新判定：登录成功即离开登录页，退出即回到登录页。
      refreshListenable: session,
      redirect: guard.call,
      routes: <RouteBase>[
        GoRoute(
          path: FieldRoutes.login,
          builder: (BuildContext context, GoRouterState state) =>
              SharedLoginPage(
                variant: LoginVariant.field,
                sessionController: session,
                onAuthenticated: (AuthSession _) =>
                    context.go(FieldRoutes.home),
              ),
        ),

        // ---- 根 Navigator 上的 overlay：压在外壳之上，pop 即回来源页 ----
        for (final path in [FieldRoutes.customers, FieldRoutes.customerDetail])
          GoRoute(
            path: path,
            builder: (context, state) => ListenableBuilder(
              listenable: session,
              builder: (context, _) =>
                  FieldPageRouter.resolveCustomer(
                    location: state.uri.toString(),
                    repository: _customerRepository,
                    isFounder: session.state.user?.positionName == '创始人',
                    sessionUserId: session.state.user?.id,
                  ) ??
                  const CustomerUnavailablePage(),
            ),
          ),
        GoRoute(
          path: FieldRoutes.notifications,
          builder: (context, state) => NotificationSessionBoundary(
            child: NotificationListPage(repository: _notifications),
          ),
        ),
        GoRoute(
          path: FieldRoutes.notificationDetail,
          builder: (context, state) => NotificationSessionBoundary(
            child: NotificationDetailPage(
              repository: _notifications,
              id:
                  int.tryParse(state.pathParameters['notificationId'] ?? '') ??
                  0,
            ),
          ),
        ),
        GoRoute(
          path: FieldRoutes.taskOverview,
          builder: (context, state) {
            final OverviewScope initialScope = _initialTaskScope(state.uri);
            return _withRootBackDestination(
              context,
              FieldRoutes.calendar,
              TaskOverviewPage(
                repository:
                    _dataSources?.taskOverviewRepository ??
                    const UnavailableTaskOverviewRepository(),
                initialStatuses: _initialTaskStatuses(state.uri),
                initialScope: initialScope,
                // 只有审核入口（带 scope=visible）是独立审核上下文，可以在
                // 「全部可见」与「我的任务」之间切换；普通入口固定我的任务。
                allowScopeChange: initialScope == OverviewScope.visible,
              ),
            );
          },
        ),
        GoRoute(
          path: FieldRoutes.taskCreate,
          builder: (BuildContext context, GoRouterState state) {
            final Object? extra = state.extra;
            return _withRootBackDestination(
              context,
              FieldRoutes.calendar,
              _TaskCreateRouteGate(
                repository:
                    _dependencies.taskDetailRepository ??
                    const UnavailableTaskDetailRepository(),
                initialContext: extra is TaskCreationContext ? extra : null,
                builder:
                    (BuildContext pageContext, TaskCreationContext creation) =>
                        FieldTaskCreatePage(
                          repository:
                              _dependencies.taskDetailRepository ??
                              const UnavailableTaskDetailRepository(),
                          assigneeDirectory:
                              _dependencies.assigneeDirectory ??
                              const UnavailablePeopleLookupRepository(),
                          businessTime: _runtime?.businessTime,
                          initialCreationContext: creation,
                          onBack: () => pageContext.canPop()
                              ? pageContext.pop()
                              : pageContext.go(FieldRoutes.calendar),
                          onCreated: (view) => pageContext.pushReplacement(
                            FieldRoutes.taskDetailPath(view.id),
                          ),
                        ),
              ),
            );
          },
        ),
        GoRoute(
          path: FieldRoutes.taskDetail,
          builder: (BuildContext context, GoRouterState state) {
            final id = state.pathParameters['id'] ?? '';
            if (state.uri.queryParameters.containsKey('notificationId')) {
              final notificationId =
                  int.tryParse(
                    state.uri.queryParameters['notificationId'] ?? '',
                  ) ??
                  0;
              return NotificationSessionBoundary(
                child: NotificationTaskPage(
                  key: ValueKey('$id/$notificationId'),
                  taskId: id,
                  notificationId: notificationId,
                  notifications: _notifications,
                  tasks:
                      _dataSources?.taskDetailRepository ??
                      const UnavailableTaskDetailRepository(),
                  directory:
                      _dependencies.assigneeDirectory ??
                      const UnavailablePeopleLookupRepository(),
                ),
              );
            }
            return _page(FieldRoutes.taskDetailPath(id));
          },
        ),
        GoRoute(
          path: FieldRoutes.journalHistoryDetail,
          builder: (BuildContext context, GoRouterState state) {
            final id = state.pathParameters['id'] ?? '';
            if (state.uri.queryParameters.containsKey('notificationId')) {
              final notificationId =
                  int.tryParse(
                    state.uri.queryParameters['notificationId'] ?? '',
                  ) ??
                  0;
              return NotificationSessionBoundary(
                child: NotificationJournalPage(
                  key: ValueKey('journal/$id/$notificationId'),
                  id: id,
                  notificationId: notificationId,
                  notifications: _notifications,
                  journals:
                      _dataSources?.journalRepository ??
                      const UnavailableJournalRepository(),
                ),
              );
            }
            return _withRootBackDestination(
              context,
              FieldRoutes.journal,
              _page(FieldRoutes.journalDetailPath(id)),
            );
          },
        ),
        // 目标员工视图是根 Navigator 上的覆盖层，不是第六个底部入口；深链
        // 没有人员查找摘要，页眉由页面显示中性「员工视图」。
        GoRoute(
          path: FieldRoutes.personCalendar,
          builder: (BuildContext context, GoRouterState state) =>
              _withRootBackDestination(
                context,
                FieldRoutes.calendar,
                FieldPersonCalendarPage(
                  personId: state.pathParameters['personId'] ?? '',
                  onBack: () {
                    if (context.canPop()) {
                      context.pop();
                    } else {
                      context.go(FieldRoutes.calendar);
                    }
                  },
                ),
              ),
        ),

        // 旧日志栏深链兼容：/journal/personal-top-tasks 重定向到视图栏的新路径。
        // 这里必须是根级重定向（早于日志栏匹配），这样地址栏变为新路径、底部
        // 选中的也是视图栏，而不是被日志栏的 /journal 前缀吞掉。
        GoRoute(
          path: FieldRoutes.legacyJournalPersonalTopTasks,
          redirect: (BuildContext context, GoRouterState state) =>
              FieldRoutes.calendarPersonalTopTasks,
        ),

        // ---- 五个顶层入口：每个栏一个独立 Navigator ----
        StatefulShellRoute.indexedStack(
          builder:
              (
                BuildContext context,
                GoRouterState state,
                StatefulNavigationShell navigationShell,
              ) => FieldShell(
                navigationShell: navigationShell,
                location: state.uri.toString(),
                openTaskCreate: () => _openTaskCreate(context),
              ),
          branches: <StatefulShellBranch>[
            // branch 0：主页
            StatefulShellBranch(
              routes: <RouteBase>[
                GoRoute(
                  path: FieldRoutes.home,
                  builder: (context, state) =>
                      _branchPage(FieldBranch.home, _page(FieldRoutes.home)),
                ),
              ],
            ),
            // branch 1：视图（日历 + 个人十大任务）
            StatefulShellBranch(
              routes: <RouteBase>[
                ShellRoute(
                  builder:
                      (
                        BuildContext context,
                        GoRouterState state,
                        Widget child,
                      ) => _branchPage(
                        FieldBranch.calendar,
                        FieldCalendarBranchHost(
                          location: state.uri.path,
                          child: child,
                          buildCalendar: () => _page(FieldRoutes.calendar),
                          buildPersonalTopTasks: () =>
                              _page(FieldRoutes.calendarPersonalTopTasks),
                        ),
                      ),
                  routes: <RouteBase>[
                    GoRoute(
                      path: FieldRoutes.calendar,
                      // 画面由 FieldCalendarBranchHost 的保活页提供；这里的
                      // 路由页只负责让 go_router 建立可返回的子路由栈。
                      builder: (context, state) => const SizedBox.shrink(),
                      routes: <RouteBase>[
                        GoRoute(
                          path: 'personal-top-tasks',
                          builder: (context, state) =>
                              const FieldCalendarFaceBackGuard(
                                child: SizedBox.shrink(),
                              ),
                        ),
                      ],
                    ),
                  ],
                ),
              ],
            ),
            // branch 2：日志入口（日志页 + 历史子路由）
            StatefulShellBranch(
              routes: <RouteBase>[
                GoRoute(
                  path: FieldRoutes.journal,
                  builder: (context, state) => _branchPage(
                    FieldBranch.journal,
                    _page(FieldRoutes.journal),
                  ),
                  routes: <RouteBase>[
                    GoRoute(
                      path: 'history',
                      builder: (context, state) => _branchPage(
                        FieldBranch.journal,
                        _page(FieldRoutes.journalHistory),
                      ),
                    ),
                    // 上级查看下级日志：与历史列表同栏子路由，不新增顶层入口。
                    GoRoute(
                      path: 'subordinates',
                      builder: (context, state) => _branchPage(
                        FieldBranch.journal,
                        _page(FieldRoutes.journalSubordinates),
                      ),
                    ),
                  ],
                ),
              ],
            ),
            // branch 3：AI 分析
            StatefulShellBranch(
              routes: <RouteBase>[
                GoRoute(
                  path: FieldRoutes.ai,
                  builder: (context, state) =>
                      _branchPage(FieldBranch.ai, _page(FieldRoutes.ai)),
                ),
              ],
            ),
            // branch 4：我的（含两个页内分区）
            StatefulShellBranch(
              routes: <RouteBase>[
                GoRoute(
                  path: FieldRoutes.profile,
                  builder: (context, state) => _branchPage(
                    FieldBranch.profile,
                    _page(FieldRoutes.profile),
                  ),
                  routes: <RouteBase>[
                    GoRoute(
                      path: 'edit',
                      builder: (context, state) => _branchPage(
                        FieldBranch.profile,
                        _page(FieldRoutes.profileEdit),
                      ),
                    ),
                    GoRoute(
                      path: 'password',
                      builder: (context, state) => _branchPage(
                        FieldBranch.profile,
                        _page(FieldRoutes.profilePassword),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ],
        ),
      ],
    );
  }

  /// 任务总表的初始状态查询。
  ///
  /// 无参数（视图页眉入口）保持既有全选；`status` 只接受既有四状态，未知值
  /// 忽略，去重后没有已知状态时回退全选，绝不发送空状态请求。
  static Set<TaskStatus> _initialTaskStatuses(Uri uri) {
    final List<String> raw =
        uri.queryParametersAll['status'] ?? const <String>[];
    if (raw.isEmpty) return TaskStatus.values.toSet();
    final Set<TaskStatus> parsed = <TaskStatus>{};
    for (final String value in raw) {
      final TaskStatus? status = TaskStatus.tryParse(value);
      if (status != null) parsed.add(status);
    }
    return parsed.isEmpty ? TaskStatus.values.toSet() : parsed;
  }

  /// 任务总表的初始范围查询。
  ///
  /// 缺省是「我的任务」；首页待审核入口以 `scope=visible` 打开，使审核人看到
  /// 下级创建的任务。未知取值按缺省处理，不发送无法识别的范围。
  static OverviewScope _initialTaskScope(Uri uri) =>
      OverviewScope.tryParse(uri.queryParameters['scope']) ??
      OverviewScope.mine;

  /// 深链没有来源栈时，系统返回与页眉返回落到同一个业务页面；
  /// 从已有页面进入时仍交给 Navigator 弹回原位。
  Widget _withRootBackDestination(
    BuildContext context,
    String destination,
    Widget child,
  ) => PopScope<Object?>(
    canPop: !(ModalRoute.of(context)?.isFirst ?? true),
    onPopInvokedWithResult: (didPop, _) {
      if (!didPop) context.go(destination);
    },
    child: child,
  );

  /// 把一个栏的页面包进该栏的可见性作用域。
  Widget _branchPage(FieldBranch branch, Widget page) =>
      FieldBranchPageScope(branch: branch, child: page);

  /// 实际“新建任务”入口：先读既有部门事实，再决定是否进入创建页。
  ///
  /// 不新增接口或类型；无部门只在读取成功后由
  /// `TaskCreationContext.ordinaryWithoutDepartment` 判定。读取失败保持失败，
  /// 不显示无部门原文；读取中不导航，重复点击被忽略。
  Future<void> _openTaskCreate(BuildContext context) async {
    if (_openingTaskCreate) return;
    _openingTaskCreate = true;
    try {
      final TaskDetailRepository repository =
          _dependencies.taskDetailRepository ??
          const UnavailableTaskDetailRepository();
      if (repository is! TaskCreationContextRepository) {
        _showTaskCreateMessage(context, '所属部门读取失败，请重试。');
        return;
      }
      final TaskCreationContext creationContext;
      try {
        creationContext = await (repository as TaskCreationContextRepository)
            .loadCreationContext();
      } catch (_) {
        if (context.mounted) {
          _showTaskCreateMessage(context, '所属部门读取失败，请重试。');
        }
        return;
      }
      if (!context.mounted) return;
      if (creationContext.ordinaryWithoutDepartment) {
        _showTaskCreateMessage(context, '当前不属于任何部门');
        return;
      }
      context.push(FieldRoutes.taskCreate, extra: creationContext);
    } finally {
      _openingTaskCreate = false;
    }
  }

  void _showTaskCreateMessage(BuildContext context, String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  /// 依位置解析页面。
  ///
  /// 未知位置返回 `NotFoundPage`（`AppRouter` 兜底），不猜页面、
  /// 不把用户丢进一个空白页。
  Widget _page(String location) {
    final resolved = FieldPageRouter.resolve(
      location: location,
      slots: widget.slots,
      dependencies: _dependencies,
    );
    return resolved ?? NotFoundPage(location: location);
  }
}

/// `/task/new` 的直接路由门：与页眉入口使用同一部门事实和派生判断。
///
/// 入口已带上下文时不重复读取；否则只调用既有
/// [TaskCreationContextRepository.loadCreationContext]。无部门只显示原文，
/// 不构建创建表单；读取失败保留失败页与重试，不伪装成无部门。
class _TaskCreateRouteGate extends StatefulWidget {
  const _TaskCreateRouteGate({
    required this.repository,
    required this.initialContext,
    required this.builder,
  });

  final TaskDetailRepository repository;
  final TaskCreationContext? initialContext;
  final Widget Function(BuildContext, TaskCreationContext) builder;

  @override
  State<_TaskCreateRouteGate> createState() => _TaskCreateRouteGateState();
}

class _TaskCreateRouteGateState extends State<_TaskCreateRouteGate> {
  TaskCreationContext? _context;
  bool _loading = false;
  bool _failed = false;
  int _epoch = 0;

  @override
  void initState() {
    super.initState();
    if (widget.initialContext != null) {
      _context = widget.initialContext;
      return;
    }
    _load();
  }

  Future<void> _load() async {
    final int epoch = ++_epoch;
    setState(() {
      _loading = true;
      _failed = false;
      _context = null;
    });
    try {
      final TaskDetailRepository repository = widget.repository;
      if (repository is! TaskCreationContextRepository) {
        throw StateError('缺少创建上下文读取能力');
      }
      final TaskCreationContext creationContext =
          await (repository as TaskCreationContextRepository)
              .loadCreationContext();
      if (!mounted || epoch != _epoch) return;
      setState(() {
        _context = creationContext;
        _loading = false;
      });
    } catch (_) {
      if (!mounted || epoch != _epoch) return;
      setState(() {
        _failed = true;
        _loading = false;
      });
    }
  }

  void _back() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go(FieldRoutes.calendar);
    }
  }

  Widget _message({
    required String message,
    bool canRetry = false,
    bool canBack = false,
  }) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(AppSpace.fieldPage),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(
                  message,
                  key: const Key('task-create-route-gate-message'),
                  textAlign: TextAlign.center,
                ),
                if (canRetry) ...<Widget>[
                  const SizedBox(height: AppSpace.sm),
                  TextButton(onPressed: _load, child: const Text('重新读取所属部门')),
                ],
                if (canBack) ...<Widget>[
                  const SizedBox(height: AppSpace.xs),
                  TextButton(onPressed: _back, child: const Text('返回')),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final TaskCreationContext? creationContext = _context;
    if (creationContext != null) {
      if (creationContext.ordinaryWithoutDepartment) {
        return _message(message: '当前不属于任何部门', canBack: true);
      }
      return widget.builder(context, creationContext);
    }
    if (_loading) {
      return _message(message: '正在读取所属部门……');
    }
    assert(_failed);
    return _message(message: '所属部门读取失败，请重试。', canRetry: true, canBack: true);
  }
}

/// 没有会话上下文时的**失败关闭**呈现：只有登录界面。
///
/// `SharedLoginPage` 在缺少会话控制器时会如实报「登录不可用」；
/// 这里不提供任何绕过路径，也不提前渲染工作区或页面骨架。
class FieldSessionUnavailablePage extends StatelessWidget {
  const FieldSessionUnavailablePage({super.key});

  @override
  Widget build(BuildContext context) =>
      const SharedLoginPage(variant: LoginVariant.field, onAuthenticated: null);
}
