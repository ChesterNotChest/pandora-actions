import 'package:flutter/material.dart';

/// 员工端与管理端共用的主题。
///
/// ⚠️ `fontFamily` 必须显式指定为内嵌的 NotoSansSC。
///
/// Flutter Web 不内嵌 CJK 字体。若不指定，运行时遇到中文字符会向
/// fonts.gstatic.com 请求 Noto 回退字体（实测约 17 个分片）。在内网或
/// 中国网络环境下该域名不可达，届时**页面中文将永久显示为豆腐块**。
///
/// 该字体经 pubspec.yaml 的 fonts 段落打包进产物，不产生任何外部请求。
/// 见 openspec/changes/archive/2026-09-19-bootstrap-scaffold/design.md 技术验证结论 3.10。
class AppTheme {
  const AppTheme._();

  /// 内嵌中文字体族名，须与 pubspec.yaml 中的声明一致。
  static const String fontFamily = 'NotoSansSC';

  static const Color _seed = Color(0xFF3F51B5);

  static ThemeData light() => _build(Brightness.light);

  static ThemeData dark() => _build(Brightness.dark);

  static ThemeData _build(Brightness brightness) {
    return ThemeData(
      colorScheme: ColorScheme.fromSeed(seedColor: _seed, brightness: brightness),
      useMaterial3: true,
      fontFamily: fontFamily,
    );
  }
}
