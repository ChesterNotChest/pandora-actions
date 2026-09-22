import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../core/router/app_router.dart';
import '../core/session/session.dart';
import '../core/session/session_scope.dart';
import '../core/theme/app_theme.dart';
import 'pages/ai_page.dart';
import 'pages/calendar_page.dart';
import 'pages/home_page.dart';
import 'pages/journal_page.dart';
import 'pages/login_page.dart';
import 'pages/profile_page.dart';

/// 员工端应用根。入口文件为 `lib/main_field.dart`。
///
/// 构建：`flutter build apk -t lib/main_field.dart`
///
/// 本入口的路由表与产物**不包含**管理端任何代码 —— 见
/// openspec/specs/client-entrypoints。
class FieldApp extends StatefulWidget {
  const FieldApp({super.key, this.initialLocation = '/'});

  /// 启动时的路由位置。由 `main()` 在切换 URL 策略**之前**捕获后传入 ——
  /// 见 `AppRouter.captureInitialLocation`。晚取就拿不到用户输入的地址了。
  final String initialLocation;

  @override
  State<FieldApp> createState() => _FieldAppState();
}

class _FieldAppState extends State<FieldApp> {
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
          : _FieldRouter(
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

/// 路由表只含**顶层**页面：登录页与带底部导航的外壳。
///
/// 详情类页面（任务详情、某日的日视图等）由各页面自行 push，不进这张表 ——
/// 顶层页面因此恒等于底部导航的五个入口，openspec/specs/field-navigation
/// 的「无导航不可达的顶层页面」由此成立。
class _FieldRouter extends StatelessWidget {
  const _FieldRouter({required this.session, required this.initialLocation});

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
        GoRoute(path: '/login', builder: (_, _) => const FieldLoginPage()),
        GoRoute(path: '/', builder: (_, _) => const FieldShell()),
      ],
      errorBuilder: (context, state) =>
          NotFoundPage(location: state.uri.toString()),
    );

    return MaterialApp.router(
      title: 'Pandora Actions',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      routerConfig: router,
    );
  }
}

/// 底部导航外壳。五个入口对应五个顶层页面，用 IndexedStack 保活，
/// 使切走再切回时不丢滚动位置与已加载的数据。
class FieldShell extends StatefulWidget {
  const FieldShell({super.key});

  @override
  State<FieldShell> createState() => _FieldShellState();
}

class _FieldShellState extends State<FieldShell> {
  int _index = 0;

  static const _destinations = <NavigationDestination>[
    NavigationDestination(
      icon: Icon(Icons.dashboard_outlined),
      selectedIcon: Icon(Icons.dashboard),
      label: '主页',
    ),
    NavigationDestination(
      icon: Icon(Icons.calendar_month_outlined),
      selectedIcon: Icon(Icons.calendar_month),
      label: '视图',
    ),
    NavigationDestination(
      icon: Icon(Icons.menu_book_outlined),
      selectedIcon: Icon(Icons.menu_book),
      label: '日志',
    ),
    NavigationDestination(
      icon: Icon(Icons.auto_awesome_outlined),
      selectedIcon: Icon(Icons.auto_awesome),
      label: 'AI 分析',
    ),
    NavigationDestination(
      icon: Icon(Icons.person_outline),
      selectedIcon: Icon(Icons.person),
      label: '我的',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(
        index: _index,
        children: const [
          FieldHomePage(),
          FieldCalendarPage(),
          FieldJournalPage(),
          FieldAiPage(),
          FieldProfilePage(),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) => setState(() => _index = i),
        destinations: _destinations,
      ),
    );
  }
}
