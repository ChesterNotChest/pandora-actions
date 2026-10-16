import 'package:flutter/foundation.dart';

import 'system_models.dart';

/// 一行运行环境事实（标签 / 取值）。
///
/// 页面自有展示模型：不序列化、不充当接口契约，取值只来自真实运行环境读数。
@immutable
class SystemFact {
  const SystemFact({required this.label, required this.value});

  /// 事实名称，如「运行平台」。
  final String label;

  /// 事实取值，原样呈现，不做省略式改写。
  final String value;

  @override
  bool operator ==(Object other) =>
      other is SystemFact && other.label == label && other.value == value;

  @override
  int get hashCode => Object.hash(label, value);

  @override
  String toString() => 'SystemFact($label: $value)';
}

/// 运行环境事实的展示模型（纯格式化，无 IO）。
///
/// 全部文字由真实读数派生：取值缺失时如实说明，不硬编码演示值，不补默认值。
/// 标签用词与「未报告」说明取自 `RuntimeFactLabels`（单一来源，不产生第二套写法）。
@immutable
class SystemInfoViewModel {
  const SystemInfoViewModel({required this.facts});

  /// 运行环境实测事实。
  final RuntimeFacts facts;

  /// 运行平台取值：族名 + 原始平台标识（原始标识始终保留，便于核对）。
  String get platformValue =>
      '${facts.platformFamily.label}（${facts.platformDetail}）';

  /// 构建模式取值。
  String get buildModeValue => facts.buildMode.display;

  /// 渲染器取值；未由运行环境报告时如实说明。
  String get rendererValue {
    final String? name = facts.rendererName?.trim();
    if (name == null || name.isEmpty) return RuntimeFactLabels.notReported;
    return name;
  }

  /// 逐行呈现的事实，顺序固定为 运行平台 / 构建模式 / 渲染器。
  List<SystemFact> get rows => <SystemFact>[
        SystemFact(
          label: RuntimeFactLabels.platform,
          value: platformValue,
        ),
        SystemFact(
          label: RuntimeFactLabels.buildMode,
          value: buildModeValue,
        ),
        SystemFact(
          label: RuntimeFactLabels.renderer,
          value: rendererValue,
        ),
      ];
}
