import 'dart:js_interop';

import 'package:flutter/foundation.dart';

import 'runtime_facts_source.dart';
import 'system_models.dart';

/// 浏览器给出的原始 userAgent —— 只读原始事实，用于呈报真实运行环境。
@JS('navigator.userAgent')
external String? get _userAgent;

/// Web 目标的真实读数实现。
///
/// 平台族取自浏览器的原始 userAgent；渲染器取自 Flutter 构建该产物时的编译期
/// 事实（`kIsWasm`，与 flutter_tools 的 Web 渲染器选项一一对应）。读不到的项
/// 如实置空，不猜。
RuntimeFactsSource createRuntimeFactsSource() => const WebRuntimeFactsSource();

/// 浏览器环境的运行信息读数。
class WebRuntimeFactsSource implements RuntimeFactsSource {
  const WebRuntimeFactsSource();

  @override
  RuntimeFacts load() {
    final String agent = (_userAgent ?? '').trim();
    return RuntimeFacts(
      platformFamily: RuntimePlatformFamily.web,
      // 浏览器未提供 userAgent 时退化为平台名本身，不编造版本或内核。
      platformDetail: agent.isEmpty ? 'web' : agent,
      buildMode: currentRuntimeBuildMode(),
      rendererName: kIsWasm ? 'skwasm' : 'CanvasKit',
    );
  }
}
