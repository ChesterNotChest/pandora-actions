import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:pandora_actions/field/features/notifications/notification_pages.dart';
import 'package:pandora_actions/field/features/notifications/notification_repository.dart';

NotificationItem _item({
  String event = 'CUSTOMER_LIAISON_REQUESTED',
  bool canProcess = true,
  String resolution = 'OPEN',
}) => NotificationItem(
  id: 101,
  title: event == 'CUSTOMER_LIAISON_REQUESTED' ? '客户对接审核请求' : '客户对接审核通过',
  summary: '对接记录等待审核',
  occurredAt: DateTime.utc(2026, 12, 13),
  eventType: event,
  resolution: resolution,
  targetId: 66,
  targetType: 'CUSTOMER_LIAISON',
  targetName: '客户对接记录',
  customerId: 44,
  canVisit: true,
  canProcess: canProcess,
);

class _Repository extends NotificationRepository {
  _Repository(this.item);
  final NotificationItem item;
  int reads = 0;

  @override
  Future<NotificationItem> detail(int id) async => item;

  @override
  Future<NotificationPageData> page(
    int page, {
    NotificationInboxFilter filter = NotificationInboxFilter.all,
    NotificationCategory category = NotificationCategory.all,
  }) async => NotificationPageData(<NotificationItem>[item], true);

  @override
  Future<int> unreadCount() async => 0;

  @override
  Future<void> markRead(int id) async => reads++;

  @override
  Future<void> markUnread(int id) async {}

  @override
  Future<void> delete(int id) async {}
}

void main() {
  testWidgets('客户对接请求前往处理定位客户与对接记录', (tester) async {
    final repository = _Repository(_item());
    addTearDown(repository.dispose);
    final router = GoRouter(
      initialLocation: '/notifications/101',
      routes: <RouteBase>[
        GoRoute(
          path: '/notifications/:id',
          builder: (_, _) =>
              NotificationDetailPage(repository: repository, id: 101),
        ),
        GoRoute(
          path: '/customers/:id',
          builder: (_, GoRouterState state) =>
              Scaffold(body: Text('客户详情 ${state.pathParameters['id']}')),
        ),
      ],
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    await tester.pumpAndSettle();

    expect(find.text('前往处理'), findsOneWidget);
    await tester.tap(find.text('前往处理'));
    await tester.pumpAndSettle();

    expect(router.state.uri.path, '/customers/44');
    expect(router.state.uri.queryParameters['liaisonId'], '66');
    expect(find.text('客户详情 44'), findsOneWidget);
  });

  testWidgets('客户对接结果只提供查看客户', (tester) async {
    final repository = _Repository(
      _item(
        event: 'CUSTOMER_LIAISON_APPROVED',
        canProcess: false,
        resolution: 'NOT_REQUIRED',
      ),
    );
    addTearDown(repository.dispose);
    final router = GoRouter(
      initialLocation: '/notifications/101',
      routes: <RouteBase>[
        GoRoute(
          path: '/notifications/:id',
          builder: (_, _) =>
              NotificationDetailPage(repository: repository, id: 101),
        ),
        GoRoute(
          path: '/customers/:id',
          builder: (_, GoRouterState state) =>
              Scaffold(body: Text('客户详情 ${state.pathParameters['id']}')),
        ),
      ],
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    await tester.pumpAndSettle();

    expect(find.text('查看客户'), findsOneWidget);
    expect(find.text('前往处理'), findsNothing);
    expect(find.textContaining('结果通知'), findsOneWidget);
  });
}
