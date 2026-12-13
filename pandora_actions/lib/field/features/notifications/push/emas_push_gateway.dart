import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// 原生桥的失败原因。原生只返回错误码，业务不因推送通道失败而改变登录/会话状态。
enum EmasPushFailureKind {
  permissionDenied,
  notInitialized,
  registerFailed,
  bindFailed,
  unbindFailed,
  timeout,
  invalidAccount,
  unavailable,
}

class EmasPushFailure implements Exception {
  const EmasPushFailure(this.kind, this.code, [this.message]);

  factory EmasPushFailure.fromCode(String? code, [String? message]) {
    return EmasPushFailure(
      switch (code) {
        'permission_denied' => EmasPushFailureKind.permissionDenied,
        'not_initialized' => EmasPushFailureKind.notInitialized,
        'register_failed' => EmasPushFailureKind.registerFailed,
        'bind_failed' => EmasPushFailureKind.bindFailed,
        'unbind_failed' => EmasPushFailureKind.unbindFailed,
        'timeout' => EmasPushFailureKind.timeout,
        'invalid_account' => EmasPushFailureKind.invalidAccount,
        _ => EmasPushFailureKind.unavailable,
      },
      code ?? 'unavailable',
      message,
    );
  }

  final EmasPushFailureKind kind;
  final String code;
  final String? message;

  /// 远端解绑未完成：调用方只记录 pending unbind，不声称已解绑。
  bool get remoteUnbindFailed =>
      kind == EmasPushFailureKind.unbindFailed ||
      kind == EmasPushFailureKind.timeout ||
      kind == EmasPushFailureKind.unavailable ||
      kind == EmasPushFailureKind.notInitialized;

  @override
  String toString() => 'EmasPushFailure($code)';
}

/// 原生注册+绑定结果；`deviceId` 只用于日志/排查，不参与业务判断。
class EmasPushBinding {
  const EmasPushBinding({required this.deviceId, required this.bound});

  final String deviceId;
  final bool bound;
}

/// EMAS 推送桥的窄接口，便于单元测试注入替身而不触碰真实插件。
abstract interface class EmasPushGateway {
  /// 该平台是否支持系统推送（仅 Android 原生实现）。
  bool get supported;

  Future<bool> notificationsEnabled();

  Future<bool> requestPermission();

  Future<EmasPushBinding> registerAndBind(String account);

  /// 先清理本应用通知与原生一次性 payload，再尝试远端解绑。
  Future<void> unbindAndClear();

  /// 运行时点击事件；payload 格式为 `<ownerUserId>:<notificationId>`。
  Stream<String> get taps;

  /// 原子读取并清空原生一次性槽；并发读取最多一个取得 payload。
  Future<String?> consumePendingTap();
}

/// 生产实现：MethodChannel `pandora/emas_push` + EventChannel `pandora/emas_push/taps`。
class MethodChannelEmasPushGateway implements EmasPushGateway {
  MethodChannelEmasPushGateway({
    MethodChannel? methodChannel,
    EventChannel? eventChannel,
    bool? supported,
  }) : _method = methodChannel ?? const MethodChannel(methodChannelName),
       _events = eventChannel ?? const EventChannel(eventChannelName),
       _supported = supported ?? _platformSupported;

  static const String methodChannelName = 'pandora/emas_push';
  static const String eventChannelName = 'pandora/emas_push/taps';

  final MethodChannel _method;
  final EventChannel _events;
  final bool _supported;

  static bool get _platformSupported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  @override
  bool get supported => _supported;

  @override
  Stream<String> get taps => _events
      .receiveBroadcastStream()
      .where((Object? payload) => payload is String && payload.isNotEmpty)
      .cast<String>();

  @override
  Future<bool> notificationsEnabled() => _bool('notificationsEnabled');

  @override
  Future<bool> requestPermission() => _bool('requestPermission');

  Future<bool> _bool(String method) async {
    if (!_supported) return false;
    try {
      return await _method.invokeMethod<bool>(method) ?? false;
    } on PlatformException catch (failure) {
      throw EmasPushFailure.fromCode(failure.code, failure.message);
    } on MissingPluginException catch (failure) {
      throw EmasPushFailure(
        EmasPushFailureKind.unavailable,
        'missing_plugin',
        failure.message,
      );
    }
  }

  @override
  Future<EmasPushBinding> registerAndBind(String account) async {
    if (!_supported) {
      throw const EmasPushFailure(
        EmasPushFailureKind.notInitialized,
        'unsupported_platform',
      );
    }
    if (account.trim().isEmpty) {
      throw const EmasPushFailure(
        EmasPushFailureKind.invalidAccount,
        'invalid_account',
      );
    }
    try {
      final result = await _method.invokeMapMethod<String, Object?>(
        'registerAndBind',
        <String, Object?>{'account': account},
      );
      return EmasPushBinding(
        deviceId: '${result?['deviceId'] ?? ''}',
        bound: result?['bound'] == true,
      );
    } on PlatformException catch (failure) {
      throw EmasPushFailure.fromCode(failure.code, failure.message);
    } on MissingPluginException catch (failure) {
      throw EmasPushFailure(
        EmasPushFailureKind.unavailable,
        'missing_plugin',
        failure.message,
      );
    }
  }

  @override
  Future<void> unbindAndClear() async {
    if (!_supported) return;
    try {
      await _method.invokeMethod<void>('unbindAndClear');
    } on PlatformException catch (failure) {
      throw EmasPushFailure.fromCode(failure.code, failure.message);
    } on MissingPluginException catch (failure) {
      throw EmasPushFailure(
        EmasPushFailureKind.unavailable,
        'missing_plugin',
        failure.message,
      );
    }
  }

  @override
  Future<String?> consumePendingTap() async {
    if (!_supported) return null;
    try {
      final payload = await _method.invokeMethod<String>('consumePendingTap');
      if (payload == null || payload.isEmpty) return null;
      return payload;
    } on PlatformException catch (failure) {
      throw EmasPushFailure.fromCode(failure.code, failure.message);
    } on MissingPluginException catch (failure) {
      throw EmasPushFailure(
        EmasPushFailureKind.unavailable,
        'missing_plugin',
        failure.message,
      );
    }
  }
}

/// 测试用内存替身：记录调用并可按需注入失败。
class InMemoryEmasPushGateway implements EmasPushGateway {
  InMemoryEmasPushGateway({this.supported = true});

  @override
  final bool supported;

  bool notifications = true;
  bool permissionResult = true;
  String? pendingTap;
  Object? requestPermissionError;
  Object? registerError;
  Object? unbindError;
  Completer<void>? registerGate;
  Completer<void>? unbindGate;
  String deviceId = 'device-1';

  final List<String> registeredAccounts = <String>[];

  /// 按发生顺序记录 bind/unbind 的开始与结束，供生命周期排队回归断言。
  final List<String> lifecycleEvents = <String>[];
  int requestPermissionCalls = 0;
  int unbindCalls = 0;
  int notificationsEnabledCalls = 0;
  int consumePendingTapCalls = 0;
  int cancelLocalNotificationCalls = 0;

  final StreamController<String> _taps = StreamController<String>.broadcast();

  void emitTap(String payload) {
    pendingTap = payload;
    _taps.add(payload);
  }

  @override
  Stream<String> get taps => _taps.stream;

  @override
  Future<bool> notificationsEnabled() async {
    notificationsEnabledCalls++;
    return notifications;
  }

  @override
  Future<bool> requestPermission() async {
    requestPermissionCalls++;
    if (requestPermissionError != null) throw requestPermissionError!;
    notifications = permissionResult;
    return permissionResult;
  }

  @override
  Future<EmasPushBinding> registerAndBind(String account) async {
    if (registerError != null) throw registerError!;
    final gate = registerGate;
    if (gate != null) await gate.future;
    lifecycleEvents.add('bind:$account');
    registeredAccounts.add(account);
    return EmasPushBinding(deviceId: deviceId, bound: true);
  }

  @override
  Future<void> unbindAndClear() async {
    unbindCalls++;
    cancelLocalNotificationCalls++;
    pendingTap = null;
    lifecycleEvents.add('unbind:start');
    final gate = unbindGate;
    if (gate != null) await gate.future;
    lifecycleEvents.add('unbind:end');
    if (unbindError != null) throw unbindError!;
  }

  @override
  Future<String?> consumePendingTap() async {
    consumePendingTapCalls++;
    final payload = pendingTap;
    pendingTap = null;
    return payload;
  }

  Future<void> dispose() => _taps.close();
}
