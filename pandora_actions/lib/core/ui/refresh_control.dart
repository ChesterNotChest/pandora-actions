import 'dart:async';

import 'package:flutter/foundation.dart';

/// 下拉刷新的可观察状态：拉动中 / 已到阈值 / 进行中 / 上一次失败。
@immutable
class RefreshState {
  const RefreshState({
    required this.dragOffset,
    required this.armed,
    required this.isRefreshing,
    this.lastError,
  });

  /// 当前拉动位移（逻辑像素）。
  final double dragOffset;

  /// 是否已超过触发阈值（释放即触发）。
  final bool armed;

  final bool isRefreshing;

  /// 本轮刷新失败原因；保留旧内容时用它给出可识别的失败提示。
  final Object? lastError;

  @override
  String toString() =>
      'RefreshState(offset: ${dragOffset.toStringAsFixed(1)}, armed: $armed, '
      'refreshing: $isRefreshing, error: $lastError)';
}

/// 程序化刷新句柄。
///
/// 与下拉手势、页面切回及数据区重试**复用同一加载协调**：不叠加请求、
/// 不产生第二个刷新指示。辅助技术的刷新语义也走这里。
class RefreshController extends ChangeNotifier {
  RefreshHost? _host;

  /// 该控制器当前是否已挂到某个刷新容器上。
  bool get isAttached => _host != null;

  bool get isRefreshing => _host?.isRefreshing ?? false;

  /// 触发一次刷新；未挂载或页面不可见时安全返回。
  Future<void> refresh() async {
    await _host?.triggerRefresh();
  }

  /// 供测试与页面读取当前状态。
  RefreshState? get state => _host?.state;

  /// 由刷新容器在挂载/卸载时调用。
  void attach(RefreshHost host) => _host = host;

  void detach(RefreshHost host) {
    if (identical(_host, host)) _host = null;
  }
}

/// 刷新容器向 [RefreshController] 暴露的最小接口。
abstract interface class RefreshHost {
  bool get isRefreshing;

  RefreshState get state;

  Future<void> triggerRefresh();
}
