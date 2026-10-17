import 'package:flutter/foundation.dart';

import 'runtime_facts_source_stub.dart'
    if (dart.library.js_interop) 'runtime_facts_source_web.dart'
    if (dart.library.io) 'runtime_facts_source_io.dart'
    as platform;
import 'system_models.dart';

/// 当前运行环境事实的读取端口。
///
/// 只读**本机**可判定的事实（运行平台 / 构建模式 / 渲染器），不定义任何网络
/// 请求、不涉及服务端数据；读不到的项以 `null` 如实呈报（例如渲染器不由运行
/// 环境报告），绝不猜测。
///
/// 页面主类可注入本接口的替身以便测试；生产默认实现读取真实运行环境。
abstract interface class RuntimeFactsSource {
  /// 真实运行环境读数实现。
  factory RuntimeFactsSource.forCurrentRuntime() => currentRuntimeFactsSource();

  /// 读取一次当前运行环境事实（本地同步读数，无 IO 等待）。
  RuntimeFacts load();
}

/// 当前运行环境的读数实现（按目标平台条件导入）。
RuntimeFactsSource currentRuntimeFactsSource() =>
    platform.createRuntimeFactsSource();

/// 当前编译模式 —— 三个模式常量互斥且由编译期决定。
RuntimeBuildMode currentRuntimeBuildMode() {
  if (kReleaseMode) return RuntimeBuildMode.release;
  if (kProfileMode) return RuntimeBuildMode.profile;
  return RuntimeBuildMode.debug;
}
