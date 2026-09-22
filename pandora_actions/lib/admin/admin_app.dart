import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../core/router/app_router.dart';
import '../core/session/session.dart';
import '../core/session/session_scope.dart';
import '../core/theme/app_theme.dart';
import 'pages/dashboard_page.dart';
import 'pages/login_page.dart';
import 'pages/org_page.dart';
import 'pages/tasks_page.dart';
import 'pages/users_page.dart';
import 'widgets/admin_shell.dart';

/// 管理端应用根。入口文件为 `lib/main_admin.dart`。
///
/// 构建：`flutter build web -t lib/main_admin.dart
///        --base-href=/admins/ --no-web-resources-cdn`
///
/// ⚠️ `--base-href` 的值必须与服务端挂载路径完全一致，否则全部静态资源
/// 会 404。见 openspec/specs/admin-web-hosting。
///
/// 本入口的路由表与产物**不包含**员工端任何代码。
class AdminApp extends StatefulWidget {
  const AdminApp({super.key, this.initialLocation = '/'});

  /// 启动时的路由位置。由 `main()` 在切换 URL 策略**之前**捕获后传入 ——
  /// 见 `AppRouter.captureInitialLocation`。晚取就拿不到用户输入的地址了。
  final String initialLocation;

  @override
  State<AdminApp> createState() => _AdminAppState();
}

class _AdminAppState extends State<AdminApp> {
  final Session _session = Session();
  bool _restoring = true;

  @override
  void initState() {
    super.initState();
    // 先尝试恢复上次的会话，恢复期间显示启动态 —— 否则会闪一下登录页。
    _session.restore().whenComplete(() {
      if (mounted) setState(() => _restoring = false);
    });
  }

  @override
  void dispose() {
    _session.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SessionScope(
      session: _session,
      child: _restoring
          ? const _Splash()
          : _AdminRouter(
              session: _session,
              initialLocation: widget.initialLocation,
            ),
    );
  }
}

class _Splash extends StatelessWidget {
  const _Splash();

  @override
  Widget build(BuildContext context) => const MaterialApp(
        debugShowCheckedModeBanner: false,
        home: Scaffold(body: Center(child: CircularProgressIndicator())),
      );
}

/// 路由表：登录页 + 一个带左侧导航的外壳。
///
/// 四个业务页面挂在外壳的 [ShellRoute] 下而不是各自顶一层，是为了让左侧导航
/// 在切页时**不重建** —— 否则每次切页侧栏都要闪一下，滚动位置也丢掉。
///
/// 每条业务页面都是独立路径（`/admins/users`、`/admins/tasks`…），因此可以直接
/// 复制粘贴分享，刷新也停在原处 —— 服务端已按 admin-web-hosting 实现了深链回退。
class _AdminRouter extends StatelessWidget {
  const _AdminRouter({required this.session, required this.initialLocation});

  final Session session;
  final String initialLocation;

  @override
  Widget build(BuildContext context) {
    final router = GoRouter(
      // 深链与刷新停在原处，见 AppRouter.captureInitialLocation 的说明。
      initialLocation: initialLocation,
      // 会话变化（登录 / 登出 / 令牌失效）时重跑 redirect。
      refreshListenable: session,
      redirect: (context, state) {
        final loggingIn = state.matchedLocation == '/login';
        if (!session.isLoggedIn) return loggingIn ? null : '/login';
        if (loggingIn) return '/';
        return null;
      },
      routes: [
        GoRoute(path: '/login', builder: (_, _) => const AdminLoginPage()),
        ShellRoute(
          builder: (context, state, child) => AdminShell(child: child),
          routes: [
            GoRoute(path: '/', builder: (_, _) => const AdminDashboardPage()),
            GoRoute(path: '/users', builder: (_, _) => const AdminUsersPage()),
            GoRoute(path: '/org', builder: (_, _) => const AdminOrgPage()),
            GoRoute(path: '/tasks', builder: (_, _) => const AdminTasksPage()),
          ],
        ),
      ],
      errorBuilder: (context, state) =>
          NotFoundPage(location: state.uri.toString()),
    );

    return MaterialApp.router(
      title: 'Pandora Actions · 管理后台',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      routerConfig: router,
    );
  }
}
