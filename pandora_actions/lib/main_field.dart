import 'package:flutter/material.dart';

import 'core/router/app_router.dart';
import 'field/field_app.dart';

/// 员工端入口。
///
/// 构建：
///   flutter build apk -t lib/main_field.dart
///
/// APK 是原生产物，不支持 Web 专属的 `--no-web-resources-cdn` 参数。
/// 员工端将来若另行提供 Web 形态，其 Web 构建仍须显式禁用 CDN 资源。
/// 见 openspec/changes/archive/2026-09-19-bootstrap-scaffold/design.md 技术验证结论 3.9。
void main() {
  AppRouter.usePathRouting();
  runApp(const FieldApp());
}
