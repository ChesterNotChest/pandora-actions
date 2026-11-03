import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/field/features/notifications/notification_pages.dart';
import 'package:pandora_actions/field/features/notifications/notification_repository.dart';

NotificationItem _item({
  required int id,
  required String title,
  required String summary,
  required String event,
  required String resolution,
  required DateTime occurredAt,
  DateTime? readAt,
  bool canVisit = true,
  bool canProcess = false,
  String availability = 'AVAILABLE',
  String? targetName,
  String? processorName,
  DateTime? processedAt,
  String? reason,
}) => NotificationItem(
  id: id,
  title: title,
  summary: summary,
  occurredAt: occurredAt,
  eventType: event,
  resolution: resolution,
  readAt: readAt,
  canVisit: canVisit,
  canProcess: canProcess,
  availability: availability,
  targetId: canVisit ? 71 : null,
  targetType: canVisit ? 'TASK' : null,
  targetName: targetName,
  processorName: processorName,
  processedAt: processedAt,
  reason: reason,
);

void main() {
  testWidgets('请求、关闭请求与结果按服务端时间混排且不使用旧任务三列表格', (tester) async {
    final repo = _ListRepository(<NotificationItem>[
      _item(
        id: 1,
        title: '审核请求',
        summary: '请处理这条审核请求',
        event: 'TASK_REVIEW_REQUESTED',
        resolution: 'OPEN',
        occurredAt: DateTime.utc(2026, 11, 3, 3),
        canProcess: true,
      ),
      _item(
        id: 2,
        title: '关闭请求',
        summary: '请确认这条关闭请求',
        event: 'TASK_CLOSE_REQUESTED',
        resolution: 'OPEN',
        occurredAt: DateTime.utc(2026, 11, 3, 2),
      ),
      _item(
        id: 3,
        title: '审核结果',
        summary: '这条任务审核通过了',
        event: 'TASK_REVIEW_APPROVED',
        resolution: 'APPROVED',
        occurredAt: DateTime.utc(2026, 11, 3, 1),
        processorName: '甲',
        processedAt: DateTime.utc(2026, 11, 3, 1),
        reason: '同意',
      ),
    ]);
    addTearDown(repo.dispose);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.fieldLight(),
        home: NotificationListPage(repository: repo),
      ),
    );
    await tester.pumpAndSettle();

    for (final title in <String>['审核请求', '关闭请求', '审核结果']) {
      expect(find.text(title), findsOneWidget, reason: title);
    }
    for (final summary in <String>['请处理这条审核请求', '请确认这条关闭请求', '这条任务审核通过了']) {
      expect(find.text(summary), findsOneWidget, reason: summary);
    }
    final double requestY = tester.getTopLeft(find.text('审核请求')).dy;
    final double closeY = tester.getTopLeft(find.text('关闭请求')).dy;
    final double resultY = tester.getTopLeft(find.text('审核结果')).dy;
    expect(requestY, lessThan(closeY), reason: '列表必须沿用仓库返回的服务端时间顺序，不按未读或待处理重排');
    expect(closeY, lessThan(resultY), reason: '列表必须沿用仓库返回的服务端时间顺序，不按未读或待处理重排');
    // 顶部筛选胶囊也有一个「待处理」，另两个是请求/关闭请求的状态。
    expect(find.text('待处理'), findsNWidgets(3));
    expect(find.text('已处理 · 同意'), findsOneWidget);
    expect(find.text('名字'), findsNothing);
    expect(find.text('标签'), findsNothing);
    expect(find.text('关联人'), findsNothing);
    expect(repo.reads, 0);
    expect(tester.takeException(), isNull);
  });

  testWidgets('本人已读的开放请求仍显示待处理且阅读不写处理状态', (tester) async {
    final repo = _ListRepository(<NotificationItem>[
      _item(
        id: 1,
        title: '已读但未处理的请求',
        summary: '正文仍可阅读',
        event: 'TASK_REVIEW_REQUESTED',
        resolution: 'OPEN',
        occurredAt: DateTime.utc(2026, 11, 3, 1),
        readAt: DateTime.utc(2026, 11, 3, 2),
        canProcess: true,
      ),
    ]);
    addTearDown(repo.dispose);
    final router = GoRouter(
      initialLocation: '/notifications',
      routes: <RouteBase>[
        GoRoute(
          path: '/notifications',
          builder: (_, _) => NotificationListPage(repository: repo),
        ),
        GoRoute(
          path: '/notifications/:notificationId',
          builder: (_, GoRouterState state) => NotificationDetailPage(
            repository: repo,
            id: int.parse(state.pathParameters['notificationId']!),
          ),
        ),
      ],
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(
      MaterialApp.router(theme: AppTheme.fieldLight(), routerConfig: router),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('notification-unread-1')), findsNothing);
    // 顶部筛选胶囊 + 该条自己的待处理状态。
    expect(find.text('待处理'), findsNWidgets(2));

    await tester.tap(find.byKey(const ValueKey('notification-1')));
    await tester.pumpAndSettle();

    expect(find.byType(NotificationDetailPage), findsOneWidget);
    expect(find.textContaining('已读 · 待处理'), findsOneWidget);
    expect(find.textContaining('已处理'), findsNothing);
    expect(find.text('接受'), findsNothing);
    expect(find.text('驳回'), findsNothing);
    expect(find.text('前往处理'), findsOneWidget);
    expect(repo.reads, 0);

    router.pop();
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('notification-unread-1')), findsNothing);
    expect(find.text('待处理'), findsNWidgets(2));
    expect(repo.reads, 0);
    expect(tester.takeException(), isNull);
  });

  testWidgets('目标已删除时列表和详情使用不可用占位且禁用跳转', (tester) async {
    final repo = _ListRepository(<NotificationItem>[
      _item(
        id: 1,
        title: '目标通知',
        summary: '可见正文',
        event: 'TASK_REVIEW_APPROVED',
        resolution: 'APPROVED',
        occurredAt: DateTime.utc(2026, 11, 3, 1),
        targetName: '待处理任务',
      ),
    ]);
    addTearDown(repo.dispose);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.fieldLight(),
        home: NotificationListPage(repository: repo),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('目标通知'), findsOneWidget);
    expect(find.text('待处理任务'), findsNothing);

    await tester.pumpWidget(
      MaterialApp(
        key: UniqueKey(),
        theme: AppTheme.fieldLight(),
        home: NotificationDetailPage(repository: repo, id: 1),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('相关任务：待处理任务'), findsOneWidget);

    repo.items[0] = _item(
      id: 1,
      title: '相关内容已不可用',
      summary: '相关内容已不可用',
      event: 'TASK_REVIEW_APPROVED',
      resolution: 'APPROVED',
      occurredAt: DateTime.utc(2026, 11, 3, 1),
      readAt: DateTime.utc(2026, 11, 3, 2),
      canVisit: false,
      availability: 'UNAVAILABLE',
    );
    await tester.drag(find.byType(ListView), const Offset(0, 500));
    await tester.pumpAndSettle();

    expect(find.text('相关内容已不可用'), findsWidgets);
    expect(find.text('待处理任务'), findsNothing);
    expect(find.text('相关任务：待处理任务'), findsNothing);
    expect(find.text('前往处理'), findsNothing);
    expect(
      tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
      isNull,
    );

    await tester.pumpWidget(
      MaterialApp(
        key: UniqueKey(),
        theme: AppTheme.fieldLight(),
        home: NotificationListPage(repository: repo),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('相关内容已不可用'), findsNWidgets(2));
    expect(find.text('目标通知'), findsNothing);
    expect(find.text('待处理任务'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}

class _ListRepository extends NotificationRepository {
  _ListRepository(this.items);

  final List<NotificationItem> items;
  int reads = 0;

  @override
  Future<NotificationPageData> page(
    int page, {
    NotificationInboxFilter filter = NotificationInboxFilter.all,
    NotificationCategory category = NotificationCategory.all,
  }) async => NotificationPageData(items, true);

  @override
  Future<NotificationItem> detail(int id) async =>
      items.singleWhere((NotificationItem item) => item.id == id);

  @override
  Future<int> unreadCount() async =>
      items.where((NotificationItem item) => item.unread).length;

  @override
  Future<void> markRead(int id) async {
    reads++;
  }

  @override
  Future<void> markUnread(int id) async {}

  @override
  Future<void> delete(int id) async {}
}
