import 'package:flutter/material.dart';

import 'core/router/app_router.dart';
import 'field/field_app.dart';

/// 员工端入口。
///
/// 构建：
///   flutter build apk -t lib/main_field.dart --no-web-resources-cdn
///
/// ⚠️ `--no-web-resources-cdn` 不可省略。Flutter Web 默认从
/// www.gstatic.com 加载渲染引擎；员工端若需 Web 形态或离线包，该默认值
/// 会导致内网环境下应用无法启动。
/// 见 openspec/changes/bootstrap-scaffold/design.md 技术验证结论 3.9。
void main() {
  // 同 main_admin.dart：先捕获再切策略，否则深链会被拉回首页。
  final initialLocation = AppRouter.captureInitialLocation();
  AppRouter.usePathRouting();
  runApp(FieldApp(initialLocation: initialLocation));
}
