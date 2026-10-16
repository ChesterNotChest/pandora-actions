import 'runtime_facts_source.dart';
import 'system_models.dart';

/// 既不支持 `dart:io` 也不支持 `dart:js_interop` 的目标（当前构建中不存在）。
///
/// 不猜测平台：如实报告「未知平台」，渲染器如实置空。
RuntimeFactsSource createRuntimeFactsSource() =>
    const _UnsupportedRuntimeFactsSource();

class _UnsupportedRuntimeFactsSource implements RuntimeFactsSource {
  const _UnsupportedRuntimeFactsSource();

  @override
  RuntimeFacts load() => RuntimeFacts(
        platformFamily: RuntimePlatformFamily.other,
        platformDetail: 'unsupported',
        buildMode: currentRuntimeBuildMode(),
      );
}
