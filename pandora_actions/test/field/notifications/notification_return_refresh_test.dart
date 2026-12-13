import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/field/features/notifications/notification_bell.dart';
import 'package:pandora_actions/field/features/notifications/notification_pages.dart';
import 'package:pandora_actions/field/features/notifications/notification_repository.dart';

NotificationItem _item(int id, {String? summary}) => NotificationItem(
  id: id,
  title: '待处理通知 $id',
  summary: summary ?? '待处理摘要 $id',
  occurredAt: DateTime.utc(2026, 12, 1, 1).subtract(Duration(minutes: id)),
  eventType: 'TASK_REVIEW_REQUESTED',
  resolution: 'OPEN',
  targetId: 71,
  targetType: 'TASK',
  targetName: '任务 $id',
  canVisit: true,
  canProcess: true,
);

class _ReturnRepository extends NotificationRepository {
  _ReturnRepository() {
    for (var id = 1; id <= 30; id++) {
      items.add(_item(id));
    }
  }

  final List<NotificationItem> items = <NotificationItem>[];
  int unread = 30;
  int pageCalls = 0;
  int detailReads = 0;
  NotificationInboxFilter lastFilter = NotificationInboxFilter.all;

  @override
  Future<NotificationPageData> page(
    int page, {
    NotificationInboxFilter filter = NotificationInboxFilter.all,
    NotificationCategory category = NotificationCategory.all,
  }) async {
    pageCalls++;
    lastFilter = filter;
    return NotificationPageData(
      <NotificationItem>[...items],
      true,
      total: items.length,
    );
  }

  @override
  Future<NotificationItem> detail(int id) async {
    detailReads++;
    return items.singleWhere((NotificationItem item) => item.id == id);
  }

  @override
  Future<int> unreadCount() async => unread;

  @override
  Future<void> markRead(int id) async {
    unread = (unread - 1).clamp(0, 999);
    notifyListeners();
  }

  @override
  Future<void> markUnread(int id) async {
    unread++;
    notifyListeners();
  }

  @override
  Future<void> delete(int id) async {
    items.removeWhere((NotificationItem item) => item.id == id);
    unread = (unread - 1).clamp(0, 999);
    notifyListeners();
  }
}

void main() {
  testWidgets('任务处理返回重取PENDING列表摘要保留滚动并刷新首页未读', (tester) async {
    tester.view.physicalSize = const Size(420, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final repository = _ReturnRepository();
    addTearDown(repository.dispose);
    final router = GoRouter(
      initialLocation: '/notifications',
      routes: <RouteBase>[
        GoRoute(
          path: '/notifications',
          builder: (_, _) => Scaffold(
            body: Column(
              children: <Widget>[
                NotificationBell(repository: repository, size: 48),
                Expanded(child: NotificationListPage(repository: repository)),
              ],
            ),
          ),
        ),
        GoRoute(
          path: '/notifications/:notificationId',
          builder: (BuildContext context, GoRouterState state) {
            final int id = int.parse(state.pathParameters['notificationId']!);
            return Scaffold(
              body: Center(
                child: TextButton(
                  onPressed: () async {
                    await repository.markRead(id);
                    final int index = repository.items.indexWhere(
                      (NotificationItem item) => item.id == id,
                    );
                    repository.items[index] = _item(id, summary: '已处理后的摘要 $id');
                    context.pop();
                  },
                  child: const Text('完成处理'),
                ),
              ),
            );
          },
        ),
      ],
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(
      MaterialApp.router(theme: AppTheme.fieldLight(), routerConfig: router),
    );
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel(RegExp('通知，30 条未读')), findsWidgets);

    await tester.tap(find.byKey(const ValueKey('notification-filter-pending')));
    await tester.pumpAndSettle();
    expect(repository.lastFilter, NotificationInboxFilter.pending);
    final int callsBeforeDetail = repository.pageCalls;

    final Finder list = find.byKey(const PageStorageKey('notification-list'));
    final Finder row = find.byKey(const ValueKey('notification-actions-25'));
    await tester.dragUntilVisible(row, list, const Offset(0, -240));
    await tester.pumpAndSettle();
    final ScrollableState scrollable = tester.state<ScrollableState>(
      find.descendant(of: list, matching: find.byType(Scrollable)),
    );
    final double offsetBefore = scrollable.position.pixels;
    expect(offsetBefore, greaterThan(0));

    await tester.tap(find.text('待处理通知 25'));
    await tester.pumpAndSettle();
    expect(find.text('完成处理'), findsOneWidget);
    await tester.tap(find.text('完成处理'));
    await tester.pumpAndSettle();

    expect(repository.pageCalls, greaterThan(callsBeforeDetail));
    expect(repository.lastFilter, NotificationInboxFilter.pending);
    expect(find.text('已处理后的摘要 25'), findsOneWidget);
    final double offsetAfter = tester
        .state<ScrollableState>(
          find.descendant(of: list, matching: find.byType(Scrollable)),
        )
        .position
        .pixels;
    expect(offsetAfter, closeTo(offsetBefore, 1.0), reason: '返回列表保留原滚动位置');
    expect(find.bySemanticsLabel(RegExp('通知，29 条未读')), findsWidgets);
    expect(tester.takeException(), isNull);
  });
}
