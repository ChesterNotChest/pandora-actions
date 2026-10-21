import 'dart:io' show Platform;

import 'runtime_facts_source.dart';
import 'system_models.dart';

/// 非 Web 目标的真实读数实现。
///
/// 取值来自运行环境本身：`dart:io` 的 `Platform.operatingSystem` 与 Flutter 的
/// 编译期模式常量（后者在 [runtime_facts_source.dart] 中统一判定）。渲染器不由
/// `dart:io` 报告，因此如实置空，页面按 `RuntimeFactLabels.notReported` 呈现，
/// 不写猜测值。
RuntimeFactsSource createRuntimeFactsSource() =>
    const NativeRuntimeFactsSource();

/// 桌面 / 移动端的运行环境读数。
class NativeRuntimeFactsSource implements RuntimeFactsSource {
  const NativeRuntimeFactsSource();

  @override
  RuntimeFacts load() {
    final String identifier = Platform.operatingSystem;
    return RuntimeFacts(
      platformFamily: RuntimePlatformFamily.parse(identifier),
      platformDetail: identifier,
      buildMode: currentRuntimeBuildMode(),
    );
  }
}
