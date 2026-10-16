import 'package:flutter/foundation.dart';

/// 运行平台族 —— 页面自有展示枚举，**不是** API DTO，不参与序列化。
///
/// [name] 由运行环境原始标识解析得到，[label] 是显示名称；两者都只来自真实运行
/// 环境，不由页面猜测。无法识别时落到 [RuntimePlatformFamily.other]，调用方必须
/// 同时保留原始标识，不得把未知平台伪装成已知平台。
enum RuntimePlatformFamily {
  android('Android'),
  ios('iOS'),
  web('Web / 浏览器'),
  windows('Windows'),
  macos('macOS'),
  linux('Linux'),
  other('未知平台');

  const RuntimePlatformFamily(this.label);

  final String label;

  /// 由运行环境给出的原始平台标识解析（大小写与首尾空白不敏感）。
  static RuntimePlatformFamily parse(String rawIdentifier) {
    switch (rawIdentifier.trim().toLowerCase()) {
      case 'android':
        return RuntimePlatformFamily.android;
      case 'ios':
        return RuntimePlatformFamily.ios;
      case 'web':
        return RuntimePlatformFamily.web;
      case 'windows':
        return RuntimePlatformFamily.windows;
      case 'macos':
      case 'darwin':
        return RuntimePlatformFamily.macos;
      case 'linux':
      case 'fuchsia':
        return RuntimePlatformFamily.linux;
      default:
        return RuntimePlatformFamily.other;
    }
  }
}

/// 构建模式 —— 由编译期决定，不是可配置项。
enum RuntimeBuildMode {
  debug('debug', '调试构建'),
  profile('profile', '性能分析构建'),
  release('release', '发布构建');

  const RuntimeBuildMode(this.label, this.description);

  /// 与 Flutter 官方字面量一致的标识。
  final String label;

  /// 面向使用者的说明文字。
  final String description;

  /// 显示形如 `release（发布构建）`。
  String get display => '$label（$description）';
}

/// 当前运行环境的真实事实快照。
///
/// 由运行环境事实读取端口（`RuntimeFactsSource`）读出；页面只呈现，不编造、
/// 不猜测，也不把任何一项写成便于演示的固定值。
@immutable
class RuntimeFacts {
  const RuntimeFacts({
    required this.platformFamily,
    required this.platformDetail,
    required this.buildMode,
    this.rendererName,
  });

  final RuntimePlatformFamily platformFamily;

  /// 运行环境给出的原始平台标识，原样保留（便于核对，不因无法识别而丢弃）。
  final String platformDetail;

  final RuntimeBuildMode buildMode;

  /// 渲染器名称；`null` 表示运行环境未报告 —— 必须如实呈报，不写猜测值。
  final String? rendererName;

  @override
  bool operator ==(Object other) =>
      other is RuntimeFacts &&
      other.platformFamily == platformFamily &&
      other.platformDetail == platformDetail &&
      other.buildMode == buildMode &&
      other.rendererName == rendererName;

  @override
  int get hashCode =>
      Object.hash(platformFamily, platformDetail, buildMode, rendererName);
}

/// 三项运行事实的展示标签与「未报告」用词。
///
/// 与事实模型放在同一文件：本页只有一套事实词汇，页面、读数实现与展示模型都从这里取，
/// 不产生第二套写法。
class RuntimeFactLabels {
  const RuntimeFactLabels._();

  static const String platform = '运行平台';
  static const String buildMode = '构建模式';
  static const String renderer = '渲染器';

  /// 渲染器不由运行环境报告时的如实说明（不是猜测值）。
  static const String notReported = '未由运行环境报告';
}
