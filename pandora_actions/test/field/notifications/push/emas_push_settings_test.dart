import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/auth/session_store.dart';
import 'package:pandora_actions/core/errors/app_failure.dart';
import 'package:pandora_actions/field/features/notifications/notification_pages.dart';
import 'package:pandora_actions/field/features/notifications/notification_repository.dart';
import 'package:pandora_actions/field/features/notifications/push/emas_push_coordinator.dart';
import 'package:pandora_actions/field/features/notifications/push/emas_push_gateway.dart';
import 'package:pandora_actions/field/features/notifications/push/notification_push_taps.dart';

class _MemoryStore implements SecureKeyValueStore {
  final Map<String, String> values = <String, String>{};

  @override
  Future<String?> read(String key) async => values[key];

  @override
  Future<void> write(String key, String value) async => values[key] = value;

  @override
  Future<void> delete(String key) async => values.remove(key);
}

NotificationItem _notice() => NotificationItem(
  id: 101,
  title: '任务审核请求',
  summary: '评论摘要',
  occurredAt: DateTime.utc(2026, 12, 1),
  eventType: 'TASK_COMMENT_CREATED',
  resolution: 'NOT_REQUIRED',
  canVisit: true,
  targetId: 71,
  targetType: 'TASK',
);

class _Repository extends NotificationRepository {
  @override
  Future<NotificationItem> detail(int id) async => _notice();

  @override
  Future<NotificationPageData> page(
    int page, {
    NotificationInboxFilter filter = NotificationInboxFilter.all,
    NotificationCategory category = NotificationCategory.all,
  }) async =>
      NotificationPageData(<NotificationItem>[_notice()], true, total: 1);

  @override
  Future<int> unreadCount() async => 1;

  @override
  Future<void> markRead(int id) async {}

  @override
  Future<void> markUnread(int id) async {}

  @override
  Future<void> delete(int id) async {}
}

void main() {
  late InMemoryEmasPushGateway gateway;
  late _MemoryStore store;
  late NotificationPushTaps taps;

  EmasPushCoordinator coordinatorFor(String owner) => EmasPushCoordinator(
    gateway: gateway,
    ownerUserId: owner,
    keyValueStore: store,
    taps: taps,
    currentOwnerUserId: () => owner,
  );

  setUp(() {
    gateway = InMemoryEmasPushGateway();
    store = _MemoryStore();
    taps = NotificationPushTaps();
  });

  tearDown(() async => gateway.dispose());

  test('登录成功后自动注册绑定', () async {
    final coordinator = coordinatorFor('7');
    await coordinator.start();

    expect(gateway.registeredAccounts, <String>['7']);
    expect(coordinator.bound, isTrue);
  });

  test('登录后注册并绑定当前账号', () async {
    // 首次登录：系统权限尚未授予，先请求一次标准权限再注册绑定。
    gateway.notifications = false;
    await coordinatorFor('7').start();

    expect(gateway.registeredAccounts, <String>['7']);
    expect(gateway.requestPermissionCalls, 1);
  });

  test('恢复会话自动注册绑定', () async {
    store.values[EmasPushCoordinator.permissionRequestedKey] = '1';
    final coordinator = coordinatorFor('7');
    await coordinator.start();

    expect(gateway.registeredAccounts, <String>['7']);
    expect(coordinator.bound, isTrue);
  });

  test('冷启动已注册设备只做绑定确认', () async {
    store.values[EmasPushCoordinator.permissionRequestedKey] = '1';
    await coordinatorFor('7').start();
    // 再次启动（冷启动）只确认权限与绑定，不重复弹框。
    await coordinatorFor('7').start();

    expect(gateway.requestPermissionCalls, 0);
    expect(gateway.registeredAccounts, <String>['7', '7']);
  });

  test('权限可用才注册绑定', () async {
    gateway.notifications = false;
    gateway.permissionResult = false;
    final coordinator = coordinatorFor('7');
    await coordinator.start();

    expect(gateway.registeredAccounts, isEmpty);
    expect(coordinator.bound, isFalse);
  });

  test('权限拒绝不注册绑定且不重复请求', () async {
    gateway.notifications = false;
    gateway.permissionResult = false;
    final coordinator = coordinatorFor('7');
    await coordinator.start();
    await coordinator.start();
    await coordinator.resume();

    expect(gateway.requestPermissionCalls, 1);
    expect(gateway.registeredAccounts, isEmpty);
  });

  test('仅请求标准OS通知权限', () async {
    gateway.notifications = false;
    await coordinatorFor('7').start();

    // 只有标准 POST_NOTIFICATIONS 权限请求；没有独立的隐私同意状态或额外开关。
    expect(gateway.requestPermissionCalls, 1);
    expect(gateway.registeredAccounts, <String>['7']);
  });

  test('前台resume检查权限并自动注册绑定', () async {
    gateway.notifications = false;
    gateway.permissionResult = false;
    final coordinator = coordinatorFor('7');
    await coordinator.start();
    expect(coordinator.bound, isFalse);

    // 用户在系统设置里打开通知，回前台 resume 自动绑定。
    gateway.notifications = true;
    await coordinator.resume();
    expect(coordinator.bound, isTrue);
    expect(gateway.requestPermissionCalls, 1);
  });

  test('系统设置恢复授权后自动绑定', () async {
    gateway.notifications = false;
    gateway.permissionResult = false;
    final coordinator = coordinatorFor('7');
    await coordinator.start();

    gateway.notifications = true;
    await coordinator.resume();

    expect(gateway.registeredAccounts, <String>['7']);
  });

  test('绑定失败不循环重试', () async {
    gateway.registerError = const EmasPushFailure(
      EmasPushFailureKind.unavailable,
      'register_failed',
    );
    final coordinator = coordinatorFor('7');
    await coordinator.start();

    expect(gateway.registeredAccounts, isEmpty);
    expect(coordinator.bound, isFalse);
    expect(coordinator.busy, isFalse);
  });

  test('绑定失败不阻塞登录且下次resume重试', () async {
    gateway.registerError = const EmasPushFailure(
      EmasPushFailureKind.unavailable,
      'register_failed',
    );
    final coordinator = coordinatorFor('7');
    await coordinator.start();
    expect(coordinator.bound, isFalse);

    gateway.registerError = null;
    await coordinator.resume();
    expect(coordinator.bound, isTrue);
    expect(gateway.registeredAccounts, <String>['7']);
  });

  test('重复绑定同账号不产生第二套状态', () async {
    final coordinator = coordinatorFor('7');
    await coordinator.start();
    await coordinator.start();

    expect(gateway.registeredAccounts, <String>['7', '7']);
    expect(coordinator.bound, isTrue);
  });

  test('未登录不注册绑定', () async {
    gateway.notifications = true;
    final coordinator = coordinatorFor('');
    await coordinator.start();

    // 账号为空视为非法账号：原生拒绝绑定，不伪造注册成功。
    expect(gateway.registeredAccounts, isEmpty);
    expect(coordinator.bound, isFalse);
  });

  test('退出解绑并清理本应用通知', () async {
    final coordinator = coordinatorFor('7');
    await coordinator.start();
    await coordinator.stop();

    expect(gateway.unbindCalls, 1);
    expect(gateway.cancelLocalNotificationCalls, greaterThanOrEqualTo(1));
    expect(coordinator.bound, isFalse);
  });

  test('退出清理Dart和原生pending', () async {
    final coordinator = coordinatorFor('7');
    await coordinator.start();
    taps.hold('7:101');
    gateway.pendingTap = '7:101';
    await coordinator.stop();

    expect(taps.pendingPayload, isNull);
    expect(gateway.pendingTap, isNull);
  });

  test('离线退出记录pending unbind且不声称远端成功', () async {
    final coordinator = coordinatorFor('7');
    await coordinator.start();
    gateway.unbindError = const EmasPushFailure(
      EmasPushFailureKind.unbindFailed,
      'unbind_failed',
    );
    await coordinator.stop();

    expect(coordinator.bound, isFalse);
    expect(coordinator.pendingUnbindAccount, '7');
    expect(
      store.values[EmasPushCoordinator.pendingUnbindKey],
      '7',
      reason: '离线/失败只记录本地重试，不声称远端已解绑',
    );
  });

  test('离线解绑失败仍清理本地通知', () async {
    final coordinator = coordinatorFor('7');
    await coordinator.start();
    taps.hold('7:101');
    gateway.unbindError = const EmasPushFailure(
      EmasPushFailureKind.unbindFailed,
      'unbind_failed',
    );
    await coordinator.stop();

    expect(gateway.cancelLocalNotificationCalls, greaterThanOrEqualTo(1));
    expect(taps.pendingPayload, isNull);
  });

  test('离线换号记录pending unbind且不绑定新账号', () async {
    final old = coordinatorFor('7');
    await old.start();
    gateway.unbindError = const EmasPushFailure(
      EmasPushFailureKind.unbindFailed,
      'unbind_failed',
    );
    await old.stop();

    final next = coordinatorFor('8');
    await next.start();

    expect(gateway.registeredAccounts, <String>['7']);
    expect(next.bound, isFalse);
    expect(store.values[EmasPushCoordinator.pendingUnbindKey], '7');
  });

  test('离线换号清理Dart和原生pending', () async {
    final old = coordinatorFor('7');
    await old.start();
    taps.hold('7:101');
    gateway.pendingTap = '7:101';
    gateway.unbindError = const EmasPushFailure(
      EmasPushFailureKind.unbindFailed,
      'unbind_failed',
    );
    await old.stop();
    await coordinatorFor('8').start();

    expect(taps.pendingPayload, isNull);
    expect(gateway.pendingTap, isNull);
  });

  test('退出与在途绑定并发时最终保持远端解绑', () async {
    final gate = Completer<void>();
    gateway.registerGate = gate;
    final coordinator = coordinatorFor('7');
    final starting = coordinator.start();
    await pumpEventQueue();

    final stopping = coordinator.stop();
    gate.complete();
    await Future.wait<void>([starting, stopping]);

    expect(gateway.unbindCalls, greaterThanOrEqualTo(2));
    expect(coordinator.bound, isFalse);
    expect(
      store.values.containsKey(EmasPushCoordinator.pendingUnbindKey),
      isFalse,
    );
  });

  test('重复start复用实际在途绑定且stop等待真实bind结束', () async {
    final gate = Completer<void>();
    gateway.registerGate = gate;
    final coordinator = coordinatorFor('7');

    final first = coordinator.start();
    await pumpEventQueue();
    final second = coordinator.start();
    expect(
      identical(first, second),
      isTrue,
      reason: '忙碌时的重复 start 必须复用真实在途 Future，不能返回空 Future 覆盖它',
    );

    var stopped = false;
    final stopping = coordinator.stop().whenComplete(() => stopped = true);
    await pumpEventQueue();
    expect(
      stopped,
      isFalse,
      reason: 'register/bind 尚未完成时 stop 不得先结束，否则 bind 会在退出后复活',
    );

    gate.complete();
    await Future.wait<void>([first, second, stopping]);

    expect(stopped, isTrue);
    expect(gateway.registeredAccounts, <String>['7']);
    expect(coordinator.bound, isFalse);
    expect(
      store.values.containsKey(EmasPushCoordinator.pendingUnbindKey),
      isFalse,
    );
  });

  test('在线解绑成功后清除pending unbind', () async {
    store.values[EmasPushCoordinator.pendingUnbindKey] = '7';
    final coordinator = coordinatorFor('8');
    await coordinator.start();

    expect(gateway.unbindCalls, 1);
    expect(
      store.values.containsKey(EmasPushCoordinator.pendingUnbindKey),
      isFalse,
    );
    expect(gateway.registeredAccounts, <String>['8']);
  });

  test('resume先重试旧账号解绑再绑定当前账号', () async {
    store.values[EmasPushCoordinator.pendingUnbindKey] = '7';
    final coordinator = coordinatorFor('8');
    await coordinator.start();

    expect(gateway.unbindCalls, 1);
    expect(gateway.registeredAccounts, <String>['8']);
    expect(coordinator.bound, isTrue);
  });

  test('换号重新绑定新账号', () async {
    final old = coordinatorFor('7');
    await old.start();
    await old.stop();
    final next = coordinatorFor('8');
    await next.start();

    expect(gateway.unbindCalls, 1);
    expect(gateway.registeredAccounts, <String>['7', '8']);
    expect(next.bound, isTrue);
  });

  test('权限撤销后解绑并清理', () async {
    final coordinator = coordinatorFor('7');
    await coordinator.start();

    gateway.notifications = false;
    await coordinator.resume();

    expect(gateway.unbindCalls, 1);
    expect(coordinator.bound, isFalse);
  });

  test('权限撤销清理Dart和原生pending', () async {
    final coordinator = coordinatorFor('7');
    await coordinator.start();
    taps.hold('7:101');
    gateway.pendingTap = '7:101';

    gateway.notifications = false;
    await coordinator.resume();

    expect(taps.pendingPayload, isNull);
    expect(gateway.pendingTap, isNull);
  });

  testWidgets('通知页不新增推送状态卡片', (tester) async {
    final repository = _Repository();
    addTearDown(repository.dispose);
    await tester.pumpWidget(
      MaterialApp(home: NotificationListPage(repository: repository)),
    );
    await tester.pumpAndSettle();

    // 推送状态不进入通知页 UI：没有开关、没有状态卡片、没有页内重试提示。
    expect(find.byType(Switch), findsNothing);
    expect(find.textContaining('推送'), findsNothing);
    expect(find.textContaining('后台'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  test('存储不可用时绑定仍不阻塞且不声称成功', () async {
    final failing = EmasPushCoordinator(
      gateway: gateway,
      ownerUserId: '7',
      keyValueStore: _FailingStore(),
    );
    await failing.start();

    expect(failing.bound, isFalse);
    expect(gateway.registeredAccounts, isEmpty);
  });
}

class _FailingStore implements SecureKeyValueStore {
  @override
  Future<String?> read(String key) async => throw AppFailure.storage();

  @override
  Future<void> write(String key, String value) async =>
      throw AppFailure.storage();

  @override
  Future<void> delete(String key) async => throw AppFailure.storage();
}
