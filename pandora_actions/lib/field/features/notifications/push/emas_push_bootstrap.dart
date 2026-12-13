import 'dart:async';

import 'emas_push_gateway.dart';
import 'notification_push_taps.dart';

/// 入口级初始化：安装点击监听、回收安装监听之前发生的点击。
///
/// 顺序固定为「先安装 listener，再主动 `consumePendingTap()` 一次」：原生槽是唯一权威，
/// 事件到达与主动读取走同一条 `pullPending` 确认路径，因此
/// engine 已附着但 Dart listener 尚未安装时的点击不会被丢弃，也不会被消费两次。
class EmasPushBootstrap {
  EmasPushBootstrap._();

  static EmasPushGateway gateway = MethodChannelEmasPushGateway();
  static NotificationPushTaps taps = NotificationPushTaps.instance;

  static StreamSubscription<String>? _subscription;
  static bool _initialized = false;

  static bool get initialized => _initialized;

  /// 冷启动调用一次；失败只记录，不阻止应用启动。
  static Future<void> initialize({
    EmasPushGateway? pushGateway,
    void Function(Object error)? onError,
  }) async {
    final current = pushGateway ?? gateway;
    if (!current.supported) return;
    gateway = current;
    if (_initialized) {
      await pullPending(onError: onError);
      return;
    }
    _initialized = true;
    _subscription ??= current.taps.listen(
      (String payload) {
        // 运行时事件同样走一次性槽确认，避免事件内容与槽不一致。
        unawaited(pullPending(onError: onError));
      },
      onError: (Object error) => onError?.call(error),
      cancelOnError: false,
    );
    await pullPending(onError: onError);
  }

  /// 主动读取一次原生待消费 payload 并保存到 [taps]。
  static Future<void> pullPending({
    void Function(Object error)? onError,
  }) async {
    try {
      await taps.pullPending(gateway);
    } on Object catch (error) {
      onError?.call(error);
    }
  }

  /// 仅测试用：重置静态状态，避免用例之间互相影响。
  static Future<void> resetForTest({EmasPushGateway? pushGateway}) async {
    await _subscription?.cancel();
    _subscription = null;
    _initialized = false;
    taps = NotificationPushTaps();
    gateway = pushGateway ?? MethodChannelEmasPushGateway();
  }
}
