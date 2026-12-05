import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/field/features/notifications/api/notification_api_repository.dart';
import 'package:pandora_actions/field/features/notifications/notification_pages.dart';
import 'package:pandora_actions/field/features/notifications/notification_repository.dart';

const _taskName = '本周交付安排';

NotificationItem _result({
  required String event,
  required String summary,
  String? processor,
}) => notificationItemFromJson({
  'id': 101,
  'eventType': event,
  'title': event == 'TASK_CLOSED' ? '任务已完成' : '任务审核通过',
  'summary': summary,
  'occurredAt': '2026-11-03T08:00:00.000Z',
  'resolutionState': 'NOT_REQUIRED',
  'targetAvailability': 'AVAILABLE',
  ...{
    'targetType': 'TASK',
    'targetId': 71,
    'targetName': _taskName,
    if (processor != null) ...{
      'processorName': processor,
      'processedAt': '2026-11-03T08:00:00.000Z',
    },
  },
  'canVisitTarget': true,
  'canProcess': false,
});

Future<void> _expectListAndDetail(
  WidgetTester tester,
  NotificationItem item,
  String message,
) async {
  final repository = _ResultRepository(item);
  addTearDown(repository.dispose);
  await tester.pumpWidget(
    MaterialApp(
      key: UniqueKey(),
      home: NotificationListPage(repository: repository),
    ),
  );
  await tester.pumpAndSettle();
  expect(find.text(message), findsOneWidget);
  expect(find.text('任务内容已更新'), findsNothing);
  expect(find.text('前往处理'), findsNothing);
  expect(repository.reads, 0);

  await tester.pumpWidget(
    MaterialApp(
      key: UniqueKey(),
      home: NotificationDetailPage(repository: repository, id: item.id),
    ),
  );
  await tester.pumpAndSettle();
  expect(find.text(message), findsOneWidget);
  expect(find.textContaining('结果通知'), findsOneWidget);
  expect(find.text('任务内容已更新'), findsNothing);
  expect(find.text('前往处理'), findsNothing);
  expect(find.text('同意'), findsNothing);
  expect(find.text('驳回'), findsNothing);
  expect(repository.reads, 1);
  expect(tester.takeException(), isNull);
}

void main() {
  testWidgets(
    'approval results show the same work change message in list and detail',
    (tester) async {
      const message = '$_taskName任务审核通过了，请留意工作变动。';
      // 人工通过可附带实际处理人；即时通过没有待处理请求。
      for (final processor in <String?>['审核人', null]) {
        await _expectListAndDetail(
          tester,
          _result(
            event: 'TASK_REVIEW_APPROVED',
            summary: message,
            processor: processor,
          ),
          message,
        );
      }
    },
  );

  testWidgets(
    'closed results show the work direction message in list and detail',
    (tester) async {
      const message = '$_taskName任务已完成，请留意工作动向。';
      await _expectListAndDetail(
        tester,
        _result(event: 'TASK_CLOSED', summary: message, processor: '审核人'),
        message,
      );
    },
  );
}

class _ResultRepository extends NotificationRepository {
  _ResultRepository(this.item);
  final NotificationItem item;
  int reads = 0;

  @override
  Future<NotificationPageData> page(
    int page, {
    NotificationInboxFilter filter = NotificationInboxFilter.all,
    NotificationCategory category = NotificationCategory.all,
    bool conditional = false,
  }) async => NotificationPageData([item], true);

  @override
  Future<NotificationItem> detail(int id) async => item;

  @override
  Future<int> unreadCount() async => 1;

  @override
  Future<void> markRead(int id) async {
    reads++;
  }

  @override
  Future<void> markUnread(int id) async {}

  @override
  Future<void> delete(int id) async {}
}
