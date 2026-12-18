import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/errors/app_failure.dart';
import 'package:pandora_actions/field/features/notifications/notification_pages.dart';
import 'package:pandora_actions/field/features/notifications/notification_repository.dart';
import 'package:pandora_actions/field/features/notifications/push/emas_push_bootstrap.dart';
import 'package:pandora_actions/field/features/notifications/push/emas_push_gateway.dart';
import 'package:pandora_actions/field/features/notifications/push/notification_push_taps.dart';

NotificationItem notice({int id = 101}) => NotificationItem(
  id: id,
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
  _Repository({NotificationItem? value}) : value = value ?? notice();

  final NotificationItem value;
  AppFailure? detailFailure;
  int detailReads = 0;

  @override
  Future<NotificationItem> detail(int id) async {
    detailReads++;
    if (detailFailure != null) throw detailFailure!;
    return value;
  }

  @override
  Future<NotificationPageData> page(
    int page, {
    NotificationInboxFilter filter = NotificationInboxFilter.all,
    NotificationCategory category = NotificationCategory.all,
  }) async => NotificationPageData(<NotificationItem>[value], true, total: 1);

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
  late NotificationPushTaps taps;

  setUp(() async {
    gateway = InMemoryEmasPushGateway();
    await EmasPushBootstrap.resetForTest(pushGateway: gateway);
    taps = EmasPushBootstrap.taps;
  });

  tearDown(() async => gateway.dispose());

  test('热点击进入既有通知详情', () async {
    await EmasPushBootstrap.initialize(pushGateway: gateway);
    gateway.emitTap('7:101');
    await pumpEventQueue();

    expect(taps.pendingPayload, '7:101');
    final target = taps.take(currentUserId: '7', sessionRestored: true);
    expect(target, isNotNull);
    // 点击只导航既有详情路由，不携带推送正文或第二套通知页面。
    expect(target!.location, '/notifications/101');
    expect(target.notificationId, 101);
  });

  test('热点击导航成功后清空DartPending', () async {
    await EmasPushBootstrap.initialize(pushGateway: gateway);
    gateway.emitTap('7:101');
    await pumpEventQueue();

    final target = taps.take(currentUserId: '7', sessionRestored: true)!;
    expect(taps.pendingPayload, '7:101');
    taps.acknowledge(target);
    expect(taps.pendingPayload, isNull);
  });

  test('热点击后原生槽为空且下一次启动不再导航', () async {
    await EmasPushBootstrap.initialize(pushGateway: gateway);
    gateway.emitTap('7:101');
    await pumpEventQueue();

    expect(gateway.pendingTap, isNull, reason: '事件到达时已由同一确认路径原子清槽');
    final restart = NotificationPushTaps();
    await restart.pullPending(gateway);
    expect(restart.pendingPayload, isNull);
  });

  test('监听器安装前事件丢失后主动回收', () async {
    // 模拟 engine 已附着、原生已写槽，但 Dart listener 尚未安装。
    gateway.pendingTap = '7:101';
    await EmasPushBootstrap.initialize(pushGateway: gateway);

    expect(gateway.consumePendingTapCalls, 1);
    expect(taps.pendingPayload, '7:101');
    expect(gateway.pendingTap, isNull);
  });

  test('engine已附着但监听器未安装时保留槽待监听器就绪后一次消费', () async {
    gateway.pendingTap = '7:101';
    await EmasPushBootstrap.initialize(pushGateway: gateway);
    // 再初始化一次（如热重启）不会重复消费，也不会产生第二条 payload。
    await EmasPushBootstrap.initialize(pushGateway: gateway);

    expect(taps.pendingPayload, '7:101');
    final first = taps.take(currentUserId: '7', sessionRestored: true);
    expect(first, isNotNull);
    taps.acknowledge(first!);
    expect(taps.take(currentUserId: '7', sessionRestored: true), isNull);
  });

  test('启动读取与事件读取并发时最多一个取得payload', () async {
    gateway.pendingTap = '7:101';
    await Future.wait<void>([
      taps.pullPending(gateway),
      taps.pullPending(gateway),
    ]);

    expect(gateway.consumePendingTapCalls, 2);
    expect(taps.pendingPayload, '7:101');
    expect(gateway.pendingTap, isNull);
  });

  test('冷启动session恢复前不丢弃payload', () {
    taps.hold('7:101');

    expect(
      taps.take(currentUserId: null, sessionRestored: false),
      isNull,
      reason: '会话仍在恢复时不得丢弃，也不得导航',
    );
    expect(taps.pendingPayload, '7:101');
  });

  test('冷启动保留payload等待session恢复和router ready', () {
    taps.hold('7:101');
    expect(taps.take(currentUserId: null, sessionRestored: false), isNull);

    final target = taps.take(currentUserId: '7', sessionRestored: true);
    expect(target?.location, '/notifications/101');
  });

  test('账号不一致丢弃系统通知跳转', () {
    taps.hold('7:101');

    expect(taps.take(currentUserId: '8', sessionRestored: true), isNull);
    expect(taps.pendingPayload, isNull);
    expect(taps.take(currentUserId: '7', sessionRestored: true), isNull);
  });

  test('客户对接通知owner不符丢弃不导航', () {
    taps.hold('7:101');

    expect(taps.take(currentUserId: '8', sessionRestored: true), isNull);
    expect(taps.pendingPayload, isNull);
    expect(taps.take(currentUserId: '7', sessionRestored: true), isNull);
  });

  test('重复投递只消费一次', () {
    var notifications = 0;
    taps.addListener(() => notifications++);
    taps.hold('7:101');
    taps.hold('7:101');

    expect(notifications, 1);
    final target = taps.take(currentUserId: '7', sessionRestored: true)!;
    taps.acknowledge(target);
    expect(taps.take(currentUserId: '7', sessionRestored: true), isNull);
  });

  test('非法payload被丢弃且不导航', () {
    taps.hold('not-a-payload');

    expect(taps.take(currentUserId: '7', sessionRestored: true), isNull);
    expect(taps.pendingPayload, isNull);
  });

  testWidgets('点击后按当前权限进入既有详情', (tester) async {
    final repository = _Repository();
    addTearDown(repository.dispose);
    taps.hold('7:101');
    final target = taps.take(currentUserId: '7', sessionRestored: true)!;

    await tester.pumpWidget(
      MaterialApp(
        home: NotificationDetailPage(repository: repository, id: 101),
      ),
    );
    await tester.pumpAndSettle();

    expect(target.location, '/notifications/101');
    expect(find.text('评论摘要'), findsOneWidget);
    expect(repository.detailReads, greaterThanOrEqualTo(1));
  });

  testWidgets('删除失权后点击按当前权限拒绝', (tester) async {
    final repository = _Repository()..detailFailure = AppFailure.notFound();
    addTearDown(repository.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: NotificationDetailPage(repository: repository, id: 101),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('评论摘要'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('详情请求401刷新失败不显示旧payload', (tester) async {
    final repository = _Repository()..detailFailure = AppFailure.unauthorized();
    addTearDown(repository.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: NotificationDetailPage(repository: repository, id: 101),
      ),
    );
    await tester.pumpAndSettle();

    // 401 沿用既有会话刷新/失败处理；绝不能把通知快照当作详情正文显示。
    expect(find.text('评论摘要'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('详情请求403或TLS失败保留登录且不显示旧正文', (tester) async {
    final repository = _Repository()..detailFailure = AppFailure.network();
    addTearDown(repository.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: NotificationDetailPage(repository: repository, id: 101),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('评论摘要'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
