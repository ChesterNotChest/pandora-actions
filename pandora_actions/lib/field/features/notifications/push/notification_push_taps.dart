import 'package:flutter/foundation.dart';

import '../../../navigation/field_routes.dart';
import 'emas_push_gateway.dart';

/// 一次通知点击目标。payload 只携带发布账号与服务端通知 id，不含正文或其他业务数据。
class NotificationPushTapTarget {
  const NotificationPushTapTarget({
    required this.ownerUserId,
    required this.notificationId,
  });

  final String ownerUserId;
  final int notificationId;

  String get payload => '$ownerUserId:$notificationId';

  String get location => '${FieldRoutes.notifications}/$notificationId';

  static NotificationPushTapTarget? tryParse(String? payload) {
    if (payload == null) return null;
    final index = payload.lastIndexOf(':');
    if (index <= 0 || index == payload.length - 1) return null;
    final owner = payload.substring(0, index);
    final id = int.tryParse(payload.substring(index + 1));
    if (owner.isEmpty || id == null || id <= 0) return null;
    return NotificationPushTapTarget(ownerUserId: owner, notificationId: id);
  }
}

/// 冷/热启动共用的一次性待消费链。
///
/// 原生是 slot 的唯一权威：这里只镜像「尚未确认消费」的 payload。读取用 [take]
/// 取得目标但**不清空**，导航成功后才 [acknowledge]；账号不符、payload 非法或
/// session 已恢复仍无账号时丢弃，避免旧账号的点击进入新会话。
class NotificationPushTaps extends ChangeNotifier {
  NotificationPushTaps();

  static final NotificationPushTaps instance = NotificationPushTaps();

  String? _pending;

  String? get pendingPayload => _pending;

  /// 只保存非空 payload；重复点击覆盖为最新一次（草稿式一次性槽）。
  void hold(String? payload) {
    if (payload == null || payload.isEmpty) return;
    if (_pending == payload) return;
    _pending = payload;
    notifyListeners();
  }

  void clear() {
    if (_pending == null) return;
    _pending = null;
    notifyListeners();
  }

  /// 从原生原子读取一次并保存；bootstrap 安装监听后与每次运行时事件都走同一确认。
  Future<void> pullPending(EmasPushGateway gateway) async {
    final payload = await gateway.consumePendingTap();
    hold(payload);
  }

  /// 取一次可消费目标；不满足账号/恢复条件时按规则保留或丢弃，但成功后仍保留原槽，
  /// 由调用方在导航完成后 [acknowledge]。
  NotificationPushTapTarget? take({
    required String? currentUserId,
    required bool sessionRestored,
  }) {
    final payload = _pending;
    if (payload == null) return null;
    final target = NotificationPushTapTarget.tryParse(payload);
    if (target == null) {
      clear();
      return null;
    }
    if (currentUserId == null) {
      // session 仍在恢复：保留；已确认无会话则丢弃。
      if (sessionRestored) clear();
      return null;
    }
    if (target.ownerUserId != currentUserId) {
      clear();
      return null;
    }
    return target;
  }

  /// 导航成功后才清空；期间被更新的 payload 不会被误清。
  void acknowledge(NotificationPushTapTarget target) {
    if (_pending == target.payload) clear();
  }
}
