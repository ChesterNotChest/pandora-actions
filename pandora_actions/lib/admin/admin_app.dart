import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../core/router/app_router.dart';
import '../core/theme/app_theme.dart';
import 'pages/admin_home_page.dart';
import 'pages/admin_system_page.dart';

/// 管理端应用根。入口文件为 `lib/main_admin.dart`。
///
/// 构建：`flutter build web -t lib/main_admin.dart
///        --base-href=/admins/ --no-web-resources-cdn`
///
/// ⚠️ `--base-href` 的值必须与服务端挂载路径完全一致，否则全部静态资源
/// 会 404。见 openspec/changes/archive/2026-09-19-bootstrap-scaffold/design.md 决策 D2。
///
/// 本入口的路由表与产物**不包含**员工端任何代码。
class AdminApp extends StatelessWidget {
  const AdminApp({super.key});

  static final GoRouter _router = GoRouter(
    initialLocation: '/',
    routes: [
      GoRoute(
        path: '/',
        builder: (context, state) => const AdminHomePage(),
        routes: [
          // 二级路由：直接访问 /system（部署后为 /admins/system）应正常渲染
          GoRoute(
            path: 'system',
            builder: (context, state) => const AdminSystemPage(),
          ),
        ],
      ),
    ],
    errorBuilder: (context, state) =>
        NotFoundPage(location: state.uri.toString()),
  );

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      title: 'Pandora Actions · 管理后台',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      routerConfig: _router,
    );
  }
}
