import 'features/task_overview/task_overview_page.dart';
import 'features/task_overview/task_overview_repository.dart';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:pandora_actions/core/auth/auth.dart';
import 'package:pandora_actions/core/router/app_router.dart';
import 'package:pandora_actions/core/runtime/runtime.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/ui/task_status.dart';
import 'package:pandora_actions/field/api/field_backend_dependencies.dart';
import 'package:pandora_actions/field/api/field_data_sources.dart';
import 'package:pandora_actions/field/features/person_calendar/field_person_calendar_page.dart';
import 'package:pandora_actions/field/features/task_detail/task_detail_repository.dart';
import 'package:pandora_actions/field/navigation/field_branch.dart';
import 'package:pandora_actions/field/navigation/field_branch_visibility.dart';
import 'package:pandora_actions/field/navigation/field_page_dependencies.dart';
import 'package:pandora_actions/field/navigation/field_page_router.dart';
import 'package:pandora_actions/field/navigation/field_page_slots.dart';
import 'package:pandora_actions/field/navigation/field_routes.dart';
import 'package:pandora_actions/field/navigation/field_shell.dart';
import 'package:pandora_actions/field/navigation/journal_face.dart';
import 'package:pandora_actions/field/navigation/journal_faces_host.dart';
import 'package:pandora_actions/field/pages/field_task_create_page.dart';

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
///        ├─ branch 1  /calendar             视图
///        ├─ branch 2  /journal              日志（两个面 + /journal/history）
///        │              /journal/personal-top-tasks
///        ├─ branch 3  /ai                   AI 分析
///        └─ branch 4  /profile              我的（+ /profile/edit、/profile/password）
/// ```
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
  });

  /// 页面接线点；见 [FieldPageSlots]。默认全部为各页真实实现。
  final FieldPageSlots slots;

  /// 测试或嵌入方注入的真实适配器集合；生产省略时从 RuntimeScope 创建。
  final FieldDataSources? dataSources;

  /// 测试/嵌入方按运行时构造适配器集合的工厂。生产省略，使用共享
  /// `BackendApi` 的默认装配；每次登录会话变更都会重新调用。
  final FieldDataSources Function(RuntimeHandle runtime)? dataSourcesFactory;

  @override
  State<FieldApp> createState() => _FieldAppState();
}

class _FieldAppState extends State<FieldApp> {
  AuthSessionController? _session;
  AuthRepository? _authRepository;
  GoRouter? _router;
  FieldPageDependencies _dependencies = FieldPageDependencies.none;
  FieldBackendDependencies? _backendDependencies;
  FieldDataSources? _dataSources;
  RuntimeHandle? _runtime;

  /// 日志栏自己的 Navigator。只用于在视图页眉进入个人十大任务前把该栏
  /// 从历史/下级日志子路由弹回面根；不替换面根宿主，草稿仍留在原 State。
  GlobalKey<NavigatorState> _journalBranchNavigatorKey =
      GlobalKey<NavigatorState>(debugLabel: 'journal-branch');

  /// token + identity 的会话作用域。资料名称/职位刷新不改变它，因此普通
  /// 会话校验不会清掉页面草稿；退出、换人、重新登录会改变它。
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
    _router?.dispose();
    _router = null;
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
    _sessionScopeKey = nextKey;
    _router?.dispose();
    _router = null;
    _backendDependencies?.dispose();
    _backendDependencies = null;
    _dataSources = null;
    if (authSession == null || _session == null) {
      // 未登录仍保留登录路由（外壳不渲染工作区），但不创建业务适配器。
      _router = _session == null ? null : _buildRouter(_session!);
      return;
    }
    if (widget.dataSources != null) {
      _dataSources = widget.dataSources;
    } else if (widget.dataSourcesFactory != null && _runtime != null) {
      _dataSources = widget.dataSourcesFactory!(_runtime!);
    } else if (_runtime != null) {
      _backendDependencies = FieldBackendDependencies.tryCreate(_runtime!);
      _dataSources = _backendDependencies?.dataSources;
    }
    _router = _buildRouter(_session!);
  }

  static String? _scopeKeyOf(AuthSession? session) => session == null
      ? null
      : '${session.endpoint.name}\u0000${session.user.id}\u0000${session.token}';

  @override
  void dispose() {
    _session?.removeListener(_onSessionChanged);
    _router?.dispose();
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
      content = FieldPageDependenciesScope(
        dependencies: _dependencies,
        // 路由之上再加一层共享会话门：会话恢复期间显示轻量占位（既不闪登录页，
        // 也不放行工作区），未登录显示共用登录页。与守卫一起保证「没有会话就
        // 没有工作区」在渲染层也成立，而不是只靠跳转。
        child: SessionGate(
          controller: session,
          child: Router.withConfig(config: router),
        ),
      );
    }

    return MaterialApp(
      title: 'Pandora Actions',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      home: content,
    );
  }

  GoRouter _buildRouter(AuthSessionController session) {
    // 每次重建路由都换一把 key：旧路由树可能尚未卸载，复用同一把
    // GlobalKey 会让新旧两个日志 Navigator 在同一帧争用。
    _journalBranchNavigatorKey = GlobalKey<NavigatorState>(
      debugLabel: 'journal-branch',
    );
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
        GoRoute(
          path: FieldRoutes.taskOverview,
          builder: (context, state) => TaskOverviewPage(
            repository:
                _dataSources?.taskOverviewRepository ??
                const UnavailableTaskOverviewRepository(),
            initialStatuses: _initialTaskStatuses(state.uri),
          ),
        ),
        GoRoute(
          path: FieldRoutes.taskCreate,
          builder: (BuildContext context, GoRouterState state) =>
              FieldTaskCreatePage(
                repository:
                    _dependencies.taskDetailRepository ??
                    const UnavailableTaskDetailRepository(),
                assigneeDirectory:
                    _dependencies.assigneeDirectory ??
                    const UnavailableTaskAssigneeDirectory(),
                businessTime: _runtime?.businessTime,
                onBack: () => context.pop(),
                onCreated: (view) => context.pushReplacement(
                  FieldRoutes.taskDetailPath(view.id),
                ),
              ),
        ),
        GoRoute(
          path: FieldRoutes.taskDetail,
          builder: (BuildContext context, GoRouterState state) => _page(
            FieldRoutes.taskDetailPath(state.pathParameters['id'] ?? ''),
          ),
        ),
        GoRoute(
          path: FieldRoutes.journalHistoryDetail,
          builder: (BuildContext context, GoRouterState state) => _page(
            FieldRoutes.journalDetailPath(state.pathParameters['id'] ?? ''),
          ),
        ),
        // 目标员工视图是根 Navigator 上的覆盖层，不是第六个底部入口；深链
        // 没有人员查找摘要，页眉由页面显示中性「员工视图」。
        GoRoute(
          path: FieldRoutes.personCalendar,
          builder: (BuildContext context, GoRouterState state) =>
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
                onResetJournalBranchToRoot: _resetJournalBranchToRoot,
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
            // branch 1：视图
            StatefulShellBranch(
              routes: <RouteBase>[
                GoRoute(
                  path: FieldRoutes.calendar,
                  builder: (context, state) => _branchPage(
                    FieldBranch.calendar,
                    _page(FieldRoutes.calendar),
                  ),
                ),
              ],
            ),
            // branch 2：日志入口（两个面 + 历史子路由）
            StatefulShellBranch(
              navigatorKey: _journalBranchNavigatorKey,
              routes: <RouteBase>[
                GoRoute(
                  path: FieldRoutes.journal,
                  builder: (context, state) => _branchPage(
                    FieldBranch.journal,
                    _journalFaces(JournalFace.journal),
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
                // 同一入口的另一面：保留给深链/刷新。视图页眉入口只切栏与面、
                // 不换路由，因此不经过这条根路由；两条根路由共用外壳持有的
                // 面控制器与同一个宿主语义，草稿不会因入口切换被销毁。
                GoRoute(
                  path: FieldRoutes.journalPersonalTopTasks,
                  builder: (context, state) => _branchPage(
                    FieldBranch.journal,
                    _journalFaces(JournalFace.personalTopTasks),
                  ),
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

  /// 把日志栏弹回面根。只弹该栏 Navigator 的子路由，不动根 Navigator
  /// 上的详情，也不替换面根宿主；任务详情/日志只读全文因此仍能按原路返回。
  void _resetJournalBranchToRoot() {
    final NavigatorState? navigator = _journalBranchNavigatorKey.currentState;
    if (navigator != null && navigator.canPop()) {
      navigator.popUntil((Route<dynamic> route) => route.isFirst);
    }
  }

  /// 日志入口两个面的宿主：同一入口、两面各自保活。
  Widget _journalFaces(JournalFace initialFace) => JournalFacesHost(
    initialFace: initialFace,
    buildJournal: () => _page(FieldRoutes.journal),
    buildPersonalTopTasks: () => _page(FieldRoutes.journalPersonalTopTasks),
  );

  /// 把一个栏的页面包进该栏的可见性作用域。
  Widget _branchPage(FieldBranch branch, Widget page) =>
      FieldBranchPageScope(branch: branch, child: page);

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
