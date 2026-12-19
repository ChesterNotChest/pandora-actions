import 'package:flutter/material.dart';

import '../features/personnel/personnel_leave_scope.dart';

import 'package:go_router/go_router.dart';

import '../../core/router/app_router.dart';
import '../loading/admin_workspace_preparation_controller.dart';
import '../loading/admin_workspace_preparation_gate.dart';
import 'admin_login_gate.dart';
import 'admin_page_bindings.dart';
import 'admin_session.dart';
import 'admin_shell.dart';

/// 管理端路由表与路径常量。
///
/// 应用内路径**不手工重复**部署前缀 `/admins`：该前缀由
/// `flutter build web -t lib/main_admin.dart --base-href=/admins/` 统一处理，
/// 代码里写死前缀会导致深链与静态资源路径不一致。
class AdminRoutes {
  const AdminRoutes._();

  static const String login = '/login';
  static const String home = '/';
  static const String customerImport = '/customer-import';
  static const String personnel = '/personnel';
  static const String organization = '/org';
  static const String goals = '/goals';

  /// 归档目标页：由目标管理页进入，不是导航项。
  static const String goalArchive = '/goals/archive';

  /// 管理端系统日志（只读操作审计）。
  static const String audit = '/audit';
  static const String taskHistory = '/task-history';

  /// 部署前缀（仅供文档与测试断言，应用内路径不带它）。
  static const String deploymentBaseHref = '/admins/';

  /// 工作区内的全部业务路径。
  ///
  /// 归档目标页使用扁平路径（而非嵌套 `GoRoute`），避免父页面被压栈渲染出
  /// 两个外壳；它仍然只由目标管理页的入口进入。
  static const List<String> businessPaths = <String>[
    customerImport,
    personnel,
    organization,
    goals,
    goalArchive,
    audit,
    taskHistory,
  ];

  /// 归档目标页的父路径（导航高亮与上下文归属）。
  static const String goalArchiveParent = goals;

  /// 子路由展示标签。
  static const Map<String, String> subRouteLabels = <String, String>{
    goalArchive: '归档目标',
  };

  /// 每条业务路径对应的交付 capability（未接入视图与覆盖记录使用）。
  static const Map<String, String> capabilities = <String, String>{
    customerImport: 'frontend--admin-customer-import',
    personnel: 'frontend--admin-personnel',
    organization: 'frontend--admin-organization',
    goals: 'frontend--admin-goal',
    goalArchive: 'frontend--admin-goal-archive',
    audit: 'frontend--admin-operation-audit',
    taskHistory: 'frontend--admin-task-history',
  };

  /// 是否为工作区路径（含归档子路由）。
  static bool isWorkspacePath(String path) => businessPaths.contains(path);

  /// 构建管理端路由。
  ///
  /// - 未准入（未登录、认证失败、服务端拒绝准入或后端不可用）时一律回到
  ///   [login]，不展示受保护的工作区；
  /// - 已准入时访问 [login] 回到 [goals]；
  /// - 未匹配路径：未准入显示登录页，已准入在工作区内显示未找到页面。
  static GoRouter router({
    required AdminSessionPort session,
    required AdminAccessGuard guard,
    required AdminWorkspacePreparation preparation,
    AdminPageBindings bindings = AdminPageBindings.production,
    AdminLoginPageBuilder? loginBuilder,
    String initialLocation = home,
    VoidCallback? onLoginReady,
  }) {
    final personnelLeaveGuard = PersonnelLeaveGuard();
    Widget buildLogin(BuildContext context) {
      final child = loginBuilder?.call(context) ?? const AdminLoginGate();
      if (onLoginReady == null) return child;
      return _LoginFrameReady(onReady: onLoginReady, child: child);
    }

    return GoRouter(
      initialLocation: initialLocation,
      // AdminApp resolves the browser document path (minus `/admins`) and must
      // win over GoRouter's `/` platform fallback, otherwise a refresh on
      // `/goals/archive` silently lands on the home page.
      overridePlatformDefaultLocation: true,
      refreshListenable: Listenable.merge(<Listenable>[
        session.snapshot,
        guard,
      ]),
      redirect: (BuildContext context, GoRouterState state) {
        final location = state.uri.path;
        final snapshot = session.snapshot.value;
        if (snapshot.status == AdminAdmissionStatus.checking) {
          // 会话仍在恢复：不把「尚未有结论」当成未登录而立刻跳转，
          // 但也不展示受保护工作区 —— 外壳在此期间渲染准入占位。
          return null;
        }
        if (!guard.allowsWorkspace) {
          return location == login ? null : login;
        }
        if (location == login || location == home) return goals;
        return null;
      },
      routes: <RouteBase>[
        GoRoute(path: home, builder: (_, _) => const SizedBox.shrink()),
        GoRoute(path: login, builder: (context, state) => buildLogin(context)),
        ShellRoute(
          observers: [personnelLeaveGuard.routeObserver],
          builder: (context, state, child) => ColoredBox(
            color: Theme.of(context).colorScheme.surface,
            child: AdminWorkspacePreparationGate(
              preparation: preparation,
              childBuilder: () =>
                  AdminShell(location: state.uri.path, child: child),
            ),
          ),
          routes: <RouteBase>[
            for (final path in businessPaths)
              GoRoute(
                path: path,
                onExit: path == personnel
                    ? (context, state) => personnelLeaveGuard.confirm()
                    : null,
                builder: (context, state) {
                  final page = AdminWorkspacePreparationGate(
                    preparation: preparation,
                    childBuilder: () => bindings.build(context, state, path),
                  );
                  return path == personnel
                      ? PersonnelLeaveScope(
                          guard: personnelLeaveGuard,
                          child: page,
                        )
                      : page;
                },
              ),
          ],
        ),
      ],
      errorBuilder: (context, state) => guard.allowsWorkspace
          ? AdminWorkspacePreparationGate(
              preparation: preparation,
              childBuilder: () => AdminShell(
                location: state.uri.path,
                child: NotFoundPage(location: state.uri.toString()),
              ),
            )
          : buildLogin(context),
    );
  }
}

/// Notifies after the login route's first real frame, never the manifest
/// bootstrap frame. The callback is deliberately idempotent at the app layer.
class _LoginFrameReady extends StatefulWidget {
  const _LoginFrameReady({required this.onReady, required this.child});

  final VoidCallback onReady;
  final Widget child;

  @override
  State<_LoginFrameReady> createState() => _LoginFrameReadyState();
}

class _LoginFrameReadyState extends State<_LoginFrameReady> {
  bool _notified = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _notified) return;
      _notified = true;
      widget.onReady();
    });
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
