import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../core/router/app_router.dart';
import '../core/theme/app_theme.dart';
import 'pages/field_home_page.dart';

/// 员工端应用根。入口文件为 `lib/main_field.dart`。
///
/// 构建：`flutter build apk -t lib/main_field.dart --no-web-resources-cdn`
///
/// 本入口的路由表与产物**不包含**管理端任何代码 —— 见
/// openspec/changes/archive/2026-09-19-bootstrap-scaffold/specs/client-entrypoints/spec.md。
class FieldApp extends StatelessWidget {
  const FieldApp({super.key});

  static final GoRouter _router = GoRouter(
    initialLocation: '/',
    routes: [
      GoRoute(
        path: '/',
        builder: (context, state) => const FieldHomePage(),
      ),
    ],
    errorBuilder: (context, state) =>
        NotFoundPage(location: state.uri.toString()),
  );

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      title: 'Pandora Actions',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      routerConfig: _router,
    );
  }
}
