import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../../core/auth/session_store.dart';
import 'emas_push_gateway.dart';
import 'notification_push_taps.dart';

/// 会话级 EMAS 推送协调器：注册/绑定、解绑、权限与失败收口。
///
/// 生命周期跟随登录会话，但**没有**定时任务、没有本地通知、没有基线扫描：
/// 一次失败即结束本轮，等待下一次前台 resume 或下一次启动再试，
/// 不忙等待、不循环重试、不弹第二次权限框。
class EmasPushCoordinator {
  EmasPushCoordinator({
    required this.gateway,
    required this.ownerUserId,
    this.keyValueStore = const FlutterSecureKeyValueStore(),
    this.taps,
    this.currentOwnerUserId,
    this.onError,
  });

  /// 旧账号远端解绑未完成时记录的待重试账号。
  static const String pendingUnbindKey = 'pandora.emas_push.pending_unbind';

  /// 已经弹过一次系统通知权限；再次进入只检查状态，不重复弹框。
  static const String permissionRequestedKey =
      'pandora.emas_push.permission_requested';

  final EmasPushGateway gateway;
  final String ownerUserId;
  final SecureKeyValueStore keyValueStore;

  /// 可选：退出/换号/权限撤销时清空 Dart 侧待消费 payload。
  final NotificationPushTaps? taps;
  final String? Function()? currentOwnerUserId;
  final void Function(String message, Object error, StackTrace stackTrace)?
  onError;

  int _intent = 0;
  bool _busy = false;
  bool _bound = false;
  bool _disposed = false;
  Future<void>? _inFlightStart;

  /// 本地记录的待重试解绑账号（测试与排查用）。
  String? pendingUnbindAccount;

  bool get bound => _bound;
  bool get busy => _busy;

  bool _current(int intent) =>
      !_disposed &&
      intent == _intent &&
      (currentOwnerUserId == null || currentOwnerUserId!() == ownerUserId);

  void _report(String message, Object error, StackTrace stackTrace) {
    final handler = onError;
    if (handler != null) {
      handler(message, error, stackTrace);
    } else if (kDebugMode) {
      debugPrint('$message: $error');
    }
  }

  /// 登录成功或恢复会话后调用。失败只记录，不影响登录态与业务请求。
  ///
  /// 并发调用（登录、前台 resume、重复触发）复用同一个在途 Future；
  /// `_startOnce` 的“忙碌即返回”不得覆盖它，否则 `stop()` 会等待错误的
  /// 空 Future，停止时仍在执行的 bind 就会在退出后复活。
  Future<void> start({bool requestPermission = true}) {
    final inFlight = _inFlightStart;
    if (inFlight != null) return inFlight;
    final completer = Completer<void>();
    final tracked = completer.future;
    // 先登记再启动：即使 _startOnce 同步触发重入，也不会被第二个空 Future 覆盖。
    _inFlightStart = tracked;
    _startOnce(requestPermission: requestPermission).then(
      (_) {
        if (identical(_inFlightStart, tracked)) _inFlightStart = null;
        completer.complete();
      },
      onError: (Object error, StackTrace stackTrace) {
        if (identical(_inFlightStart, tracked)) _inFlightStart = null;
        completer.completeError(error, stackTrace);
      },
    );
    return tracked;
  }

  Future<void> _startOnce({required bool requestPermission}) async {
    // 未登录不注册、不绑定、不写任何标记。
    if (ownerUserId.trim().isEmpty) return;
    if (_disposed || _busy || !_current(_intent)) return;
    final intent = ++_intent;
    _busy = true;
    try {
      // 1. 先重试旧账号解绑；失败则本轮不绑定当前账号（不声称远端已解绑）。
      if (!await _retryPendingUnbind(intent)) return;
      if (!_current(intent)) return;

      // 2. 标准 OS 通知权限；只在从未请求过时弹一次。
      var allowed = await gateway.notificationsEnabled();
      if (!_current(intent)) return;
      if (!allowed && requestPermission) {
        allowed = await _requestPermissionOnce();
        if (!_current(intent)) return;
      }
      if (!allowed) {
        // 权限不可用/被撤销：撤销绑定并清理，不宣称系统通知可达。
        await _revokeLocalBinding();
        return;
      }

      // 3. 注册（幂等）并绑定当前账号。
      await gateway.registerAndBind(ownerUserId);
      if (!_current(intent)) {
        // 绑定期间发生退出/换号：撤回刚刚建立的旧绑定，避免退出后台仍可接收。
        await _unbindRemote();
        return;
      }
      _bound = true;
      pendingUnbindAccount = null;
    } on Object catch (error, stackTrace) {
      _report('EMAS 注册/绑定失败', error, stackTrace);
    } finally {
      _busy = false;
    }
  }

  /// 前台 resume：只重试一次，不请求权限、不忙等待。
  Future<void> resume() => start(requestPermission: false);

  Future<bool> _requestPermissionOnce() async {
    try {
      if (await keyValueStore.read(permissionRequestedKey) != null) {
        return await gateway.notificationsEnabled();
      }
      await keyValueStore.write(permissionRequestedKey, '1');
      final granted = await gateway.requestPermission();
      return granted && await gateway.notificationsEnabled();
    } on Object catch (error, stackTrace) {
      // 权限请求失败不得阻塞登录；按未授权处理。
      _report('EMAS 通知权限请求失败', error, stackTrace);
      return false;
    }
  }

  Future<bool> _retryPendingUnbind(int intent) async {
    final pending = await keyValueStore.read(pendingUnbindKey);
    if (!_current(intent)) return false;
    if (pending == null || pending.isEmpty) {
      pendingUnbindAccount = null;
      return true;
    }
    pendingUnbindAccount = pending;
    final released = await _unbindRemote();
    if (!_current(intent)) return false;
    if (!released) return false;
    await keyValueStore.delete(pendingUnbindKey);
    pendingUnbindAccount = null;
    return true;
  }

  Future<bool> _unbindRemote() async {
    try {
      await gateway.unbindAndClear();
      return true;
    } on Object catch (error, stackTrace) {
      _report('EMAS 解绑失败', error, stackTrace);
      return false;
    }
  }

  /// 退出/换号/权限撤销：清理本地通知与一次性 payload，并尝试远端解绑。
  Future<void> stop() async {
    _intent++;
    _bound = false;
    taps?.clear();
    final inFlight = _inFlightStart;
    var released = await _unbindRemote();
    if (inFlight != null) {
      // 若退出与 register/bind 并发，等本轮结束后再解绑一次，避免旧账号在退出后复活。
      await inFlight;
      released = await _unbindRemote() && released;
    }
    if (released) {
      await _forgetPendingUnbind();
      return;
    }
    // 离线/失败：记录 pending unbind，下次 resume 或启动先重试。
    await _rememberPendingUnbind();
  }

  Future<void> _revokeLocalBinding() async {
    _bound = false;
    taps?.clear();
    final released = await _unbindRemote();
    if (released) {
      await _forgetPendingUnbind();
    } else {
      await _rememberPendingUnbind();
    }
  }

  Future<void> _rememberPendingUnbind() async {
    pendingUnbindAccount = ownerUserId;
    try {
      await keyValueStore.write(pendingUnbindKey, ownerUserId);
    } on Object catch (error, stackTrace) {
      _report('EMAS pending unbind 记录失败', error, stackTrace);
    }
  }

  Future<void> _forgetPendingUnbind() async {
    pendingUnbindAccount = null;
    try {
      await keyValueStore.delete(pendingUnbindKey);
    } on Object catch (error, stackTrace) {
      _report('EMAS pending unbind 清理失败', error, stackTrace);
    }
  }

  void dispose() {
    _disposed = true;
    _intent++;
  }
}
