import 'package:flutter/material.dart';

import 'admin/admin_app.dart';
import 'core/router/app_router.dart';

/// 管理端入口。
///
/// 构建：
///   flutter build web -t lib/main_admin.dart \
///     --base-href=/admins/ --no-web-resources-cdn
///
/// ⚠️ 两个参数都不可省略：
/// - `--base-href=/admins/` 必须与服务端挂载路径一致，否则静态资源 404
/// - `--no-web-resources-cdn` 阻止渲染引擎走 Google CDN，否则内网不可用
///
/// 见 openspec/changes/bootstrap-scaffold/design.md 决策 D2 与结论 3.9。
void main() {
  // ⚠️ 顺序不可换：必须在切换 URL 策略之前捕获地址栏里的路径，
  //    否则深链会被拉回首页（见 AppRouter.captureInitialLocation）。
  //    '/admins' 与 --base-href、AdminWebConfig.ADMIN_PATH 三处成对。
  final initialLocation = AppRouter.captureInitialLocation(mountPath: '/admins');
  AppRouter.usePathRouting();
  runApp(AdminApp(initialLocation: initialLocation));
}
