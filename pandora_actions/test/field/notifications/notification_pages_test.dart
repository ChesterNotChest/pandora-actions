import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/errors/app_failure.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/field/features/notifications/notification_pages.dart';
import 'package:pandora_actions/field/features/notifications/notification_repository.dart';

NotificationItem item({String event = 'TASK_COMMENT_CREATED'}) =>
    NotificationItem(
      id: 101,
      title: '新的通知',
      summary: '评论摘要',
      occurredAt: DateTime.utc(2026, 11, 3),
      eventType: event,
      resolution: 'NOT_REQUIRED',
      canVisit: true,
      targetId: 71,
      targetType: 'TASK',
    );

void main() {
  test('relative notification time boundaries', () {
    final now = DateTime.utc(2026, 11, 3, 12);
    for (final entry in <Duration, String>{
      const Duration(seconds: 59): '刚刚',
      const Duration(minutes: 1): '1分钟前',
      const Duration(hours: 1): '1小时前',
      const Duration(days: 1): '1天前',
      const Duration(days: 30): '1个月前',
      const Duration(days: 365): '1年前',
    }.entries) {
      expect(
        notificationRelativeTime(now.subtract(entry.key), now: now),
        entry.value,
      );
    }
    expect(
      notificationRelativeTime(now.add(const Duration(minutes: 1)), now: now),
      '刚刚',
    );
  });
  testWidgets(
    'left swipe reveals actions; failure preserves row; deletion removes it',
    (tester) async {
      final repo = _Repository(item());
      addTearDown(repo.dispose);
      await tester.pumpWidget(
        MaterialApp(home: NotificationListPage(repository: repo)),
      );
      await tester.pumpAndSettle();
      final row = find.byKey(const ValueKey('notification-101'));
      expect(find.text('删除'), findsNothing);
      await tester.drag(row, const Offset(220, 0));
      await tester.pumpAndSettle();
      expect(find.text('删除'), findsNothing);
      await tester.drag(row, const Offset(-220, 0));
      await tester.pumpAndSettle();
      expect(find.text('设为未读'), findsOneWidget);
      expect(find.text('删除'), findsOneWidget);
      expect(repo.deletes, 0);
      await tester.tap(find.text('设为未读'));
      await tester.pumpAndSettle();
      expect(repo.unreads, 1);
      expect(repo.reads, 0);
      await tester.drag(row, const Offset(-220, 0));
      await tester.pumpAndSettle();
      repo.failMutation = true;
      await tester.tap(find.text('删除'));
      await tester.pumpAndSettle();
      expect(row, findsOneWidget);
      expect(repo.hidden, isFalse);
      repo.failMutation = false;
      await tester.tap(find.text('删除'));
      await tester.pumpAndSettle();
      expect(row, findsNothing);
      expect(find.text('暂无通知'), findsOneWidget);
      expect(repo.deletes, 2);
    },
  );

  testWidgets('filters go to repository and do not mark read', (tester) async {
    final repo = _Repository(item());
    addTearDown(repo.dispose);
    await tester.pumpWidget(
      MaterialApp(home: NotificationListPage(repository: repo)),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('notification-filter-unread')));
    await tester.pumpAndSettle();
    expect(repo.lastFilter, NotificationInboxFilter.unread);
    await tester.tap(find.byTooltip('通知类型'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('评论').last);
    await tester.pumpAndSettle();
    expect(repo.lastCategory, NotificationCategory.comment);
    expect(repo.lastFilter, NotificationInboxFilter.unread);
    expect(repo.reads, 0);
  });

  testWidgets(
    'processed unread request stays gray with red dot at large text size',
    (tester) async {
      tester.view.physicalSize = const Size(320, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final title = '已由其他人处理的通知标题' * 8;
      final repo = _Repository(
        NotificationItem(
          id: 101,
          title: title,
          summary: '较长的说明文字' * 50,
          occurredAt: DateTime.utc(2026, 11, 3),
          eventType: 'TASK_REVIEW_REQUESTED',
          resolution: 'APPROVED',
        ),
      );
      addTearDown(repo.dispose);
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.fieldLight(),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: const TextScaler.linear(2)),
            child: child!,
          ),
          home: NotificationListPage(repository: repo),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.widget<Text>(find.text(title)).style?.color, Colors.grey);
      expect(find.bySemanticsLabel(RegExp('未读')), findsWidgets);
      expect(find.text('已处理 · 同意'), findsOneWidget);
      expect(repo.reads, 0);
      expect(tester.takeException(), isNull);
    },
  );
  for (final event in [
    'TASK_COMMENT_CREATED',
    'JOURNAL_COMMENT_CREATED',
    'TASK_ASSIGNED',
    'TASK_CONTENT_UPDATED',
  ]) {
    testWidgets('$event marks only personal read state and offers viewing', (
      tester,
    ) async {
      final repo = _Repository(item(event: event));
      addTearDown(repo.dispose);
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.fieldLight(),
          home: NotificationDetailPage(repository: repo, id: 101),
        ),
      );
      await tester.pumpAndSettle();
      expect(repo.reads, 1);
      expect(find.textContaining('已读 · 查看通知'), findsOneWidget);
      expect(
        find.text(event.endsWith('COMMENT_CREATED') ? '查看评论' : '查看任务'),
        findsOneWidget,
      );
      expect(find.text('前往处理'), findsNothing);
      expect(find.textContaining('处理人：'), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }
  testWidgets('failed read keeps content and retry changes only read state', (
    tester,
  ) async {
    final repo = _Repository(item())..failRead = true;
    addTearDown(repo.dispose);
    await tester.pumpWidget(
      MaterialApp(home: NotificationDetailPage(repository: repo, id: 101)),
    );
    await tester.pumpAndSettle();
    expect(find.text('评论摘要'), findsOneWidget);
    expect(find.textContaining('未读 · 查看通知'), findsOneWidget);
    expect(find.text('重试标记已读'), findsOneWidget);
    repo.failRead = false;
    await tester.tap(find.text('重试标记已读'));
    await tester.pumpAndSettle();
    expect(find.textContaining('已读 · 查看通知'), findsOneWidget);
    expect(repo.reads, 2);
  });
  testWidgets(
    'refresh after permission loss removes cached content and target button',
    (tester) async {
      final repo = _Repository(item());
      addTearDown(repo.dispose);
      await tester.pumpWidget(
        MaterialApp(home: NotificationDetailPage(repository: repo, id: 101)),
      );
      await tester.pumpAndSettle();
      expect(find.text('评论摘要'), findsOneWidget);
      repo.detailFailure = AppFailure.forbidden();
      await tester.drag(find.byType(ListView), const Offset(0, 500));
      await tester.pumpAndSettle();
      expect(find.text('评论摘要'), findsNothing);
      expect(find.text('相关内容已无权查看'), findsNothing);
      expect(find.text('查看评论'), findsNothing);
      expect(find.text('重试'), findsOneWidget);
      expect(repo.reads, 1);
    },
  );
  testWidgets('list reads never mark notifications read; error is not empty', (
    tester,
  ) async {
    final repo = _Repository(item())..failPage = true;
    addTearDown(repo.dispose);
    await tester.pumpWidget(
      MaterialApp(home: NotificationListPage(repository: repo)),
    );
    await tester.pumpAndSettle();
    expect(repo.reads, 0);
    expect(find.text('暂无通知'), findsNothing);
    expect(find.text('重试'), findsOneWidget);
    repo.failPage = false;
    await tester.tap(find.text('重试'));
    await tester.pumpAndSettle();
    expect(find.text('新的通知'), findsOneWidget);
    expect(repo.reads, 0);
  });
}

class _Repository extends NotificationRepository {
  _Repository(this.value);
  NotificationItem value;
  int reads = 0, unreads = 0, deletes = 0;
  bool hidden = false, failMutation = false;
  NotificationInboxFilter? lastFilter;
  NotificationCategory? lastCategory;
  bool failRead = false, failPage = false;
  AppFailure? detailFailure;
  @override
  Future<int> unreadCount() async => 1;
  @override
  Future<NotificationItem> detail(int id) async {
    if (detailFailure != null) throw detailFailure!;
    return value;
  }

  @override
  Future<void> markUnread(int id) async {
    unreads++;
    if (failMutation) throw AppFailure.malformedResponse();
  }

  @override
  Future<void> delete(int id) async {
    deletes++;
    if (failMutation) throw AppFailure.malformedResponse();
    hidden = true;
  }

  @override
  Future<void> markRead(int id) async {
    reads++;
    if (failRead) throw AppFailure.malformedResponse();
  }

  @override
  Future<NotificationPageData> page(
    int page, {
    NotificationInboxFilter filter = NotificationInboxFilter.all,
    NotificationCategory category = NotificationCategory.all,
    bool conditional = false,
  }) async {
    lastFilter = filter;
    lastCategory = category;
    if (failPage) throw AppFailure.malformedResponse();
    return NotificationPageData(hidden ? [] : [value], true);
  }
}
