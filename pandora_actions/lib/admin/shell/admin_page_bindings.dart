import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:pandora_actions/core/runtime/runtime_scope.dart';

import '../features/personnel/personnel_models.dart'
    show PersonnelOperator, PositionName;
import '../features/audit/audit_repository.dart'
    show UnavailableAdminAuditRepository;
import '../features/task_history/task_history_repository.dart'
    show UnavailableTaskHistoryRepository;
import '../pages/admin_audit_page.dart' deferred as audit_page;
import '../pages/admin_task_history_page.dart' deferred as task_history_page;
import '../pages/admin_goal_archive_page.dart' deferred as goal_archive_page;
import '../pages/admin_goal_page.dart' deferred as goal_page;
import '../features/customer_import/customer_import.dart'
    show UnavailableCustomerImportGateway;
import '../features/customer_import/customer_import_page.dart'
    deferred as customer_import_page;
import '../pages/admin_home_page.dart' deferred as home_page;
import '../pages/admin_organization_page.dart' deferred as organization_page;
import '../pages/admin_personnel_page.dart' deferred as personnel_page;
import 'admin_page_dependencies.dart';
import 'admin_routes.dart';
import 'admin_session.dart';

/// 业务页面构建器：把路由状态交给该页 owner 的页面类。
typedef AdminPageBuilder = Widget Function(
  BuildContext context,
  GoRouterState state,
);

/// 管理端登录路由的构建器。由 `frontend--client-entrypoints` 的共用登录界面提供。
typedef AdminLoginPageBuilder = Widget Function(BuildContext context);

/// 业务页面绑定表：管理端外壳与各业务页面 owner 之间的唯一集成点。
///
/// - [production] 绑定各 capability 交付的**真实页面类**：正式路由不存在占位页。
/// - 万一某条路径没有绑定，产品视图只呈现通用不可用状态（[AdminUnavailablePage]）：
///   不显示业务内容、不伪装成功，也不把 capability、文件位置或接入方式带进界面；
///   绑定完整性由 [unboundPaths] 在集成与测试层核对。
/// - 页面 owner 更换类名或构造时，只需改本文件一处。
@immutable
class AdminPageBindings {
  const AdminPageBindings({
    this.home,
    this.customerImport,
    this.personnel,
    this.organization,
    this.goals,
    this.goalArchive,
    this.audit,
    this.taskHistory,
    this.codePreparation,
  });

  final AdminPageBuilder? home;
  final AdminPageBuilder? customerImport;
  final AdminPageBuilder? personnel;
  final AdminPageBuilder? organization;
  final AdminPageBuilder? goals;
  final AdminPageBuilder? goalArchive;
  final AdminPageBuilder? audit;
  final AdminPageBuilder? taskHistory;

  /// Loads every deferred business page library. Only production bindings set
  /// this; test bindings may supply their own controlled hook.
  final Future<void> Function({Future<void> Function()? beforeBatch})?
  codePreparation;

  /// 全部未绑定（测试与集成边界验证使用）。
  static const AdminPageBindings unbound = AdminPageBindings();

  /// 正式绑定：每条路由都指向对应 capability 交付的真实页面类。
  ///
  /// 会话职位事实通过 [AdminSessionConsumer] 交给需要它的页面（人员），
  /// 只用于页面呈现写入入口的取舍；业务动作仍由服务端按
  /// `backend--role-permission` 判定，页面自身的策略实现也不以本注入为准。
  static const AdminPageBindings production = AdminPageBindings(
    home: _homePage,
    customerImport: _customerImportPage,
    personnel: _personnelPage,
    organization: _organizationPage,
    goals: _goalsPage,
    goalArchive: _goalArchivePage,
    audit: _auditPage,
    taskHistory: _taskHistoryPage,
    codePreparation: loadAllBusinessCode,
  );

  /// Loads all eight page libraries in batches of at most two. The Web
  /// bootstrap loader also enforces the same in-flight cap for dependency
  /// parts, so call count is never used as a concurrency claim.
  static Future<void> loadAllBusinessCode({
    Future<void> Function()? beforeBatch,
  }) async {
    final loaders = <Future<void> Function()>[
      home_page.loadLibrary,
      customer_import_page.loadLibrary,
      personnel_page.loadLibrary,
      organization_page.loadLibrary,
      goal_page.loadLibrary,
      goal_archive_page.loadLibrary,
      audit_page.loadLibrary,
      task_history_page.loadLibrary,
    ];
    for (var start = 0; start < loaders.length; start += 2) {
      await beforeBatch?.call();
      final end = (start + 2).clamp(0, loaders.length).toInt();
      await Future.wait<void>([
        for (var index = start; index < end; index++) loaders[index](),
      ]);
      // Yield between batches so login input/auth work is not starved.
      await Future<void>.delayed(Duration.zero);
    }
  }

  /// 该路径的页面构建器；未绑定时为 null。
  AdminPageBuilder? forPath(String path) {
    if (path == AdminRoutes.home) return home;
    if (path == AdminRoutes.customerImport) return customerImport;
    if (path == AdminRoutes.personnel) return personnel;
    if (path == AdminRoutes.organization) return organization;
    if (path == AdminRoutes.goals) return goals;
    if (path == AdminRoutes.goalArchive) return goalArchive;
    if (path == AdminRoutes.audit) return audit;
    if (path == AdminRoutes.taskHistory) return taskHistory;
    return null;
  }

  /// 构建工作区页面；未绑定时返回通用不可用状态。
  Widget build(BuildContext context, GoRouterState state, String path) {
    final builder = forPath(path);
    if (builder != null) return builder(context, state);
    // 未绑定时只给通用不可用状态：交付细节留在集成层（unboundPaths / coverage），
    // 不进入产品视图。
    return const AdminUnavailablePage();
  }

  /// 尚未绑定页面的路径（用于集成检查与覆盖记录）。
  List<String> get unboundPaths => <String>[
    for (final path in AdminRoutes.businessPaths)
      if (forPath(path) == null) path,
  ];
}

/// 读取当前管理端会话并按快照构建页面；会话变化时重建。
///
/// 页面因此拿到的是**会话事实**（谁、当前职位），而不是客户端授权结论。
class AdminSessionConsumer extends StatelessWidget {
  const AdminSessionConsumer({super.key, required this.builder});

  final Widget Function(BuildContext context, AdminSessionSnapshot snapshot)
  builder;

  @override
  Widget build(BuildContext context) {
    final scope = AdminSessionScope.maybeOf(context);
    final port = scope?.session;
    if (port == null) {
      return builder(context, AdminSessionSnapshot.backendUnavailable);
    }
    return ValueListenableBuilder<AdminSessionSnapshot>(
      valueListenable: port.snapshot,
      builder: (context, snapshot, _) => builder(context, snapshot),
    );
  }
}

/// 通用不可用状态：某个工作区页面当前没有可显示的内容时使用。
///
/// 产品视图只说明「当前不可用」，**不**暴露交付细节（capability 名、文件位置、
/// 绑定方式、路由字符串等），也不显示任何业务内容或成功提示。
/// 绑定是否完整由 [AdminPageBindings.unboundPaths] 在集成与测试层核对。
class AdminUnavailablePage extends StatelessWidget {
  const AdminUnavailablePage({super.key});

  /// 稳定 key：供测试与集成断言定位（不依赖文案）。
  static const Key viewKey = Key('admin-unavailable-page');

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    return Center(
      key: viewKey,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: scheme.surfaceContainerLowest,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: scheme.outlineVariant),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(
                Icons.hourglass_empty,
                size: 28,
                color: scheme.onSurfaceVariant,
              ),
              const SizedBox(height: 12),
              Text('该页面暂时不可用', style: textTheme.titleMedium),
              const SizedBox(height: 8),
              Text(
                '暂时没有可显示的内容。你可以从左侧导航前往其它页面，或稍后再试。',
                textAlign: TextAlign.center,
                style: textTheme.bodyMedium,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// 正式绑定实现
// ---------------------------------------------------------------------------

Widget _homePage(BuildContext context, GoRouterState state) =>
    home_page.AdminHomePage(
      repository: AdminPageDependenciesScope.maybeOf(context)?.home,
      businessTime: RuntimeScope.maybeOf(context)?.businessTime,
    );

Widget _customerImportPage(BuildContext context, GoRouterState state) =>
    customer_import_page.CustomerImportPage(
      gateway:
          AdminPageDependenciesScope.maybeOf(context)?.customerImport ??
          const UnavailableCustomerImportGateway(),
    );

Widget _personnelPage(BuildContext context, GoRouterState state) {
  final dependencies = AdminPageDependenciesScope.maybeOf(context);
  final query = state.uri.queryParameters;
  return AdminSessionConsumer(
    builder: (context, snapshot) {
      final principal = snapshot.principal;
      final viewer = principal == null
          ? null
          : PersonnelOperator(
              id: principal.userId,
              name: principal.displayName,
              position: personnelPositionOf(principal.position),
            );
      if (dependencies == null) {
        return personnel_page.AdminPersonnelPage(viewer: viewer);
      }
      return personnel_page.AdminPersonnelPage(
        repository: dependencies.personnel,
        viewer: viewer,
        organizationRepository: dependencies.organization,
        contractRepository: dependencies.contracts,
        initialUserId: _queryValue(query, 'userId'),
        onOpenOrganization:
            ({String? userId, String? departmentId, String? teamId}) async {
              // Navigation completion belongs to the router, not the detail action.
              Router.navigate(context, () {
                unawaited(
                  context.push<void>(
                    _adminUri(
                      AdminRoutes.organization,
                      userId: userId,
                      departmentId: departmentId,
                      teamId: teamId,
                      from: 'personnel',
                    ),
                  ),
                );
              });
            },
      );
    },
  );
}

Widget _organizationPage(BuildContext context, GoRouterState state) {
  final dependencies = AdminPageDependenciesScope.maybeOf(context);
  final query = state.uri.queryParameters;
  return AdminSessionConsumer(
    builder: (context, snapshot) {
      final fromPersonnel = _queryValue(query, 'from') == 'personnel';
      return organization_page.AdminOrganizationPage(
        repository: dependencies?.organization,
        initialDepartmentId: _queryValue(query, 'deptId'),
        initialTeamId: _queryValue(query, 'teamId'),
        focusUserId: _queryValue(query, 'userId'),
        sessionKey: _sessionFactsKey(snapshot),
        onReturn: fromPersonnel
            ? () {
                if (context.canPop()) {
                  context.pop();
                  return;
                }
                context.go(
                  _adminUri(
                    AdminRoutes.personnel,
                    userId: _queryValue(query, 'userId'),
                  ),
                );
              }
            : null,
        onOpenPersonnel: (String userId) async {
          await context.push(_adminUri(AdminRoutes.personnel, userId: userId));
        },
      );
    },
  );
}

String? _queryValue(Map<String, String> query, String key) {
  final value = query[key]?.trim();
  return value == null || value.isEmpty ? null : value;
}

String? _nonBlank(String? value) {
  final text = value?.trim();
  return text == null || text.isEmpty ? null : text;
}

String _adminUri(
  String path, {
  String? userId,
  String? departmentId,
  String? teamId,
  String? from,
}) {
  final query = <String, String>{
    if (_nonBlank(userId) != null) 'userId': userId!.trim(),
    if (_nonBlank(departmentId) != null) 'deptId': departmentId!.trim(),
    if (_nonBlank(teamId) != null) 'teamId': teamId!.trim(),
    if (_nonBlank(from) != null) 'from': from!.trim(),
  };
  return Uri(
    path: path,
    queryParameters: query.isEmpty ? null : query,
  ).toString();
}

/// 只用现有会话事实构成页面代际键：状态、身份、职位、显示名与说明。
///
/// 同一用户职位或准入状态变化会得到不同的键；页面据此重建控制器并丢弃旧
/// viewer 的迟到读取，而无需新增持久化字段。
String? _sessionFactsKey(AdminSessionSnapshot snapshot) {
  final principal = snapshot.principal;
  if (principal == null && snapshot.status == AdminAdmissionStatus.checking) {
    return null;
  }
  return <String>[
    snapshot.status.name,
    principal?.userId ?? '',
    principal?.position?.name ?? '',
    principal?.displayName ?? '',
    snapshot.message ?? '',
  ].join(':');
}

Widget _goalsPage(BuildContext context, GoRouterState state) =>
    goal_page.AdminGoalPage(
      repository: AdminPageDependenciesScope.maybeOf(context)?.goals,
      onOpenArchive: () => openGoalArchive(context),
    );

Widget _goalArchivePage(BuildContext context, GoRouterState state) {
  final dependencies = AdminPageDependenciesScope.maybeOf(context);
  if (dependencies == null) {
    return goal_archive_page.AdminGoalArchivePage(
      onBack: () => returnFromGoalArchive(context),
    );
  }
  return goal_archive_page.AdminGoalArchivePage(
    repository: dependencies.goalArchive,
    onBack: () => returnFromGoalArchive(context),
  );
}

/// 从目标管理页进入归档目标页。
///
/// 用 `push` 而不是 `go`：目标管理页留在栈中，其位置、滚动与未保存编辑在返回时
/// 不需要重建即被保留（`frontend--admin-goal-archive` 的返回要求）。
void openGoalArchive(BuildContext context) {
  context.push(AdminRoutes.goalArchive);
}

/// 从归档目标页返回目标管理页。
///
/// 有可回退栈时只做回退（不重建目标管理页）；深链直达、没有栈时回到 `/goals`。
/// 两种路径都只做导航，不重新加载或重置目标页数据。
void returnFromGoalArchive(BuildContext context) {
  if (context.canPop()) {
    context.pop();
    return;
  }
  context.go(AdminRoutes.goals);
}

Widget _auditPage(BuildContext context, GoRouterState state) {
  final dependencies = AdminPageDependenciesScope.maybeOf(context);
  final runtime = RuntimeScope.maybeOf(context);
  return AdminSessionConsumer(
    builder: (BuildContext context, AdminSessionSnapshot snapshot) {
      return audit_page.AdminAuditPage(
        key: ValueKey<String>(
          'admin-audit-${_sessionFactsKey(snapshot) ?? 'checking'}',
        ),
        repository:
            dependencies?.audit ?? const UnavailableAdminAuditRepository(),
        businessTime: runtime?.businessTime,
        onBack: () => context.go(AdminRoutes.home),
      );
    },
  );
}

Widget _taskHistoryPage(BuildContext context, GoRouterState state) {
  final dependencies = AdminPageDependenciesScope.maybeOf(context);
  final runtime = RuntimeScope.maybeOf(context);
  return AdminSessionConsumer(
    builder: (context, snapshot) {
      if (snapshot.principal?.position != AdminPosition.administrator) {
        return const Center(child: Text('无权限查看任务历史，请使用管理员账号。'));
      }
      return task_history_page.AdminTaskHistoryPage(
        key: ValueKey('task-history-${_sessionFactsKey(snapshot)}'),
        repository:
            dependencies?.taskHistory ??
            const UnavailableTaskHistoryRepository(),
        businessTime: runtime?.businessTime,
      );
    },
  );
}

/// 会话职位 → 人员页的职位事实。仅用于页面呈现写入入口的取舍，不代替服务端授权。
PositionName? personnelPositionOf(AdminPosition? position) {
  if (position == AdminPosition.administrator) return PositionName.admin;
  if (position == AdminPosition.founder) return PositionName.founder;
  if (position == AdminPosition.departmentHead) {
    return PositionName.departmentHead;
  }
  if (position == AdminPosition.teamLead) return PositionName.teamLead;
  if (position == AdminPosition.employee) return PositionName.staff;
  return null;
}
