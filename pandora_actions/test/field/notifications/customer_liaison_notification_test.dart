import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:pandora_actions/core/errors/app_failure.dart';
import 'package:pandora_actions/core/ui/field_page_frame.dart';
import 'package:pandora_actions/field/features/notifications/notification_pages.dart';
import 'package:pandora_actions/field/features/notifications/notification_repository.dart';
import 'package:pandora_actions/field/features/customer/customer_models.dart';
import 'package:pandora_actions/field/features/customer/customer_repository.dart';
import 'package:pandora_actions/field/features/customer/customer_route_pages.dart';

NotificationItem _item({
  String event = 'CUSTOMER_LIAISON_REQUESTED',
  bool canProcess = true,
  bool canVisit = true,
  String resolution = 'OPEN',
  DateTime? readAt,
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
  canVisit: canVisit,
  canProcess: canProcess,
  readAt: readAt,
);

class _Repository extends NotificationRepository {
  _Repository(this.item);
  final NotificationItem item;
  AppFailure? detailFailure;
  int reads = 0;

  @override
  Future<NotificationItem> detail(int id) async {
    final failure = detailFailure;
    if (failure != null) throw failure;
    return item;
  }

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

class _LiaisonCustomerRepository implements CustomerRepository {
  _LiaisonCustomerRepository({required this.locate, required this.list});

  final Future<CustomerLiaisonLocation> Function(
    int customerId,
    int liaisonId,
    int positionSize,
  )
  locate;
  final Future<CustomerPage<CustomerLiaison>> Function(
    int customerId,
    int page,
    int size,
  )
  list;

  @override
  Future<CustomerView> loadCustomer(int id) async =>
      CustomerView(id: id, name: '客户 $id', type: CustomerType.personal);

  @override
  Future<CustomerLiaisonLocation> locateCustomerLiaison(
    int customerId,
    int liaisonId, {
    int positionSize = 20,
  }) => locate(customerId, liaisonId, positionSize);

  @override
  Future<CustomerPage<CustomerLiaison>> listCustomerLiaisons(
    int customerId, {
    required int page,
    required int size,
  }) => list(customerId, page, size);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  test('客户对接请求与结果分类', () {
    final request = _item();
    expect(request.request, isTrue);
    expect(request.informational, isFalse);
    expect(request.settled, isFalse);
    expect(request.stateLabel, '待处理');
    for (final event in [
      'CUSTOMER_LIAISON_APPROVED',
      'CUSTOMER_LIAISON_REJECTED',
    ]) {
      final result = _item(
        event: event,
        resolution: 'NOT_REQUIRED',
        canProcess: false,
      );
      expect(result.request, isFalse);
      expect(result.informational, isFalse);
      expect(result.canProcess, isFalse);
      expect(result.stateLabel, '结果通知');
    }
  });

  test('已处理未读仍计未读', () {
    final unread = _item(resolution: 'REJECTED', canProcess: false);
    final read = _item(
      resolution: 'REJECTED',
      canProcess: false,
      readAt: DateTime.utc(2026, 12, 13),
    );
    expect(unread.settled, isTrue);
    expect(unread.unread, isTrue);
    expect(unread.stateLabel, '已处理 · 驳回');
    expect(read.settled, isTrue);
    expect(read.unread, isFalse);
  });

  testWidgets('已处理请求的灰色与本人红点独立展示', (tester) async {
    final unread = _Repository(
      _item(resolution: 'REJECTED', canProcess: false),
    );
    final read = _Repository(
      _item(
        resolution: 'REJECTED',
        canProcess: false,
        readAt: DateTime.utc(2026, 12, 13),
      ),
    );
    addTearDown(unread.dispose);
    addTearDown(read.dispose);
    await tester.pumpWidget(
      MaterialApp(home: NotificationListPage(repository: unread)),
    );
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('notification-unread-101')),
      findsOneWidget,
    );
    final title = find.text(unread.item.title);
    expect(tester.widget<Text>(title).style?.color, Colors.grey);

    await tester.pumpWidget(
      MaterialApp(
        home: NotificationListPage(
          key: const ValueKey('read-page'),
          repository: read,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('notification-unread-101')), findsNothing);
    expect(tester.widget<Text>(title).style?.color, Colors.grey);
  });

  testWidgets('对接通知刷新失权后清除旧内容且不标读', (tester) async {
    final repository = _Repository(_item());
    addTearDown(repository.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: NotificationDetailPage(repository: repository, id: 101),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text(repository.item.summary), findsOneWidget);
    final readsBefore = repository.reads;
    repository.detailFailure = AppFailure.forbidden();
    await tester
        .widget<FieldPageFrame>(find.byType(FieldPageFrame))
        .onRefresh!();
    await tester.pumpAndSettle();
    expect(find.text('重试'), findsOneWidget);
    expect(find.text(repository.item.title), findsNothing);
    expect(find.text(repository.item.summary), findsNothing);
    expect(find.text('前往处理'), findsNothing);
    expect(repository.reads, readsBefore);
  });

  testWidgets('时间轴定位 目标客户无权时收束', (tester) async {
    final repository = _Repository(_item(canVisit: false, canProcess: false));
    addTearDown(repository.dispose);
    final router = GoRouter(
      initialLocation: '/notifications/101',
      routes: [
        GoRoute(
          path: '/notifications/:id',
          builder: (_, _) =>
              NotificationDetailPage(repository: repository, id: 101),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    await tester.pumpAndSettle();
    expect(find.text('当前无法访问相关内容。'), findsOneWidget);
    expect(find.text('前往处理'), findsNothing);
    final visit = find.widgetWithText(FilledButton, '查看客户');
    expect(tester.widget<FilledButton>(visit).onPressed, isNull);
    await tester.tap(visit);
    await tester.pumpAndSettle();
    expect(router.state.uri.path, '/notifications/101');
  });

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

  testWidgets('时间轴定位 跳入不在第一页的旧记录', (tester) async {
    for (final event in [
      'CUSTOMER_LIAISON_REQUESTED',
      'CUSTOMER_LIAISON_APPROVED',
      'CUSTOMER_LIAISON_REJECTED',
    ]) {
      final request = event == 'CUSTOMER_LIAISON_REQUESTED';
      final listCalls = <(int, int)>[];
      final locateCalls = <(int, int)>[];
      final records = <CustomerLiaison>[
        for (var id = 1; id <= 65; id++)
          (
            id: id,
            customerId: 44,
            authorUserId: 7,
            authorName: '王敏',
            liaisonAt: DateTime.utc(
              2026,
              12,
              1,
            ).subtract(Duration(minutes: id)),
            content: id == 66 ? '目标正文' : '对接内容 $id',
            status: id == 66
                ? CustomerLiaisonStatus.pending
                : CustomerLiaisonStatus.approved,
            reviewerUserId: id == 66 ? null : 7,
            reviewedAt: id == 66 ? null : DateTime.utc(2026, 12, 2),
            reviewComment: null,
          ),
        (
          id: 66,
          customerId: 44,
          authorUserId: 7,
          authorName: '王敏',
          liaisonAt: DateTime.utc(2026, 11, 30),
          content: '目标正文',
          status: CustomerLiaisonStatus.pending,
          reviewerUserId: null,
          reviewedAt: null,
          reviewComment: null,
        ),
      ];
      final target = records.firstWhere((item) => item.id == 66);
      final page2 = [records[40], target, ...records.skip(42).take(18)];
      final customerRepository = _LiaisonCustomerRepository(
        locate: (customerId, liaisonId, positionSize) async {
          locateCalls.add((liaisonId, positionSize));
          return CustomerLiaisonLocation(
            liaison: target,
            positionPage: 2,
            positionIndex: 1,
          );
        },
        list: (customerId, page, size) async {
          listCalls.add((page, size));
          return CustomerPage(
            items: page == 2 ? page2 : <CustomerLiaison>[],
            page: page,
            size: size,
            total: records.length,
          );
        },
      );
      final notificationRepository = _Repository(
        _item(
          event: event,
          canProcess: request,
          resolution: request ? 'OPEN' : 'NOT_REQUIRED',
        ),
      );
      addTearDown(notificationRepository.dispose);
      final router = GoRouter(
        initialLocation: '/notifications/101',
        routes: <RouteBase>[
          GoRoute(
            path: '/notifications/:id',
            builder: (_, _) => NotificationDetailPage(
              repository: notificationRepository,
              id: 101,
            ),
          ),
          GoRoute(
            path: '/customers/:id',
            builder: (_, state) => CustomerDetailRoute(
              repository: customerRepository,
              customerId: int.parse(state.pathParameters['id']!),
              isFounder: false,
              liaisonId: int.tryParse(
                state.uri.queryParameters['liaisonId'] ?? '',
              ),
            ),
          ),
        ],
      );
      addTearDown(router.dispose);
      await tester.pumpWidget(MaterialApp.router(routerConfig: router));
      await tester.pumpAndSettle();
      final action = find.text(request ? '前往处理' : '查看客户');
      expect(action, findsOneWidget, reason: event);
      await tester.tap(action);
      await tester.pumpAndSettle();
      expect(router.state.uri.path, '/customers/44', reason: event);
      expect(
        router.state.uri.queryParameters['liaisonId'],
        '66',
        reason: event,
      );
      expect(locateCalls, [(66, 20)], reason: event);
      expect(listCalls, [(2, 20)], reason: event);
      expect(find.byKey(const ValueKey('liaison-timeline-66')), findsOneWidget);
      expect(find.byKey(const ValueKey('liaison-focused-66')), findsNothing);
      expect(find.text('目标正文'), findsOneWidget);
      expect(find.byKey(const ValueKey('liaison-content-66')), findsOneWidget);
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
    }
  });

  testWidgets('时间轴定位 目标客户无权时收束定位结果', (tester) async {
    final notificationRepository = _Repository(
      _item(event: 'CUSTOMER_LIAISON_REQUESTED', canProcess: true),
    );
    addTearDown(notificationRepository.dispose);
    final customerRepository = _LiaisonCustomerRepository(
      locate: (customerId, liaisonId, positionSize) async =>
          throw AppFailure.forbidden(),
      list: (customerId, page, size) async => CustomerPage(
        items: const <CustomerLiaison>[],
        page: page,
        size: size,
        total: 0,
      ),
    );
    final router = GoRouter(
      initialLocation: '/customers/44?liaisonId=66',
      routes: <RouteBase>[
        GoRoute(
          path: '/customers/:id',
          builder: (_, state) => CustomerDetailRoute(
            repository: customerRepository,
            customerId: int.parse(state.pathParameters['id']!),
            isFounder: false,
            liaisonId: int.tryParse(
              state.uri.queryParameters['liaisonId'] ?? '',
            ),
          ),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    await tester.pumpAndSettle();
    expect(find.text('客户访问权限已失效'), findsOneWidget);
    expect(find.text('目标正文'), findsNothing);
    expect(find.byKey(const ValueKey('liaison-accept-66')), findsNothing);
    expect(notificationRepository.reads, 0);
  });
}
