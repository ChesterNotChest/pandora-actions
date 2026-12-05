import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/ui/task_status.dart';
import 'package:pandora_actions/field/features/notifications/notification_repository.dart';
import 'package:pandora_actions/field/features/notifications/notification_task_page.dart';
import 'package:pandora_actions/field/features/task_detail/task_detail_models.dart';
import 'package:pandora_actions/field/features/task_detail/task_detail_repository.dart';

import '../task_detail/fakes.dart';

class Notices extends NotificationRepository {
  bool open = true;
  bool read = false;
  String viewer = 'B';
  String reviewer = 'B';
  bool get visible => open && viewer == reviewer;
  NotificationItem get item => NotificationItem(
    id: 101,
    title: '交接申请',
    summary: '请处理',
    occurredAt: DateTime.utc(2026),
    eventType: 'TASK_HANDOVER_REQUESTED',
    resolution: open ? 'OPEN' : 'SUPERSEDED',
    targetId: 71,
    targetType: 'TASK',
    canVisit: true,
    canProcess: visible,
    readAt: read ? DateTime.utc(2026) : null,
  );
  @override
  Future<NotificationItem> detail(int id) async => item;
  @override
  Future<NotificationPageData> page(
    int page, {
    NotificationInboxFilter filter = NotificationInboxFilter.all,
    NotificationCategory category = NotificationCategory.all,
    bool conditional = false,
  }) async => NotificationPageData(visible ? [item] : [], true);
  @override
  Future<int> unreadCount() async => visible && !read ? 1 : 0;
  @override
  Future<void> markRead(int id) async {
    read = true;
  }

  @override
  Future<void> markUnread(int id) async {
    read = false;
  }

  @override
  Future<void> delete(int id) async {}
}

class Tasks extends FakeTaskDetailRepository implements TaskHandoverRepository {
  Tasks()
    : super(
        view:
            buildView(
              id: '71',
              status: TaskStatus.pendingReview,
              viewerRole: TaskViewerRole.strictSuperior,
            ).copyWith(
              handover: const TaskHandover(
                id: 9,
                target: TaskPerson(id: '2', name: '新负责人'),
                reviewEligible: true,
              ),
            ),
      );
  final handoverCalls = <String>[];
  void Function()? onReview;
  @override
  Future<void> requestHandover(
    String taskId,
    String targetId,
    String idempotencyKey,
  ) async {}
  @override
  Future<void> reviewHandover(
    String taskId,
    int requestId,
    bool accept, {
    int? notificationId,
  }) async {
    handoverCalls.add('$taskId/$requestId/$accept/$notificationId');
    onReview?.call();
  }
}

void main() {
  testWidgets('停留期间交接失效时收束按钮并刷新集合计数', (tester) async {
    final notices = Notices();
    final tasks = Tasks();
    addTearDown(notices.dispose);
    tester.view.physicalSize = const Size(1000, 2600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: NotificationTaskPage(
          taskId: '71',
          notificationId: 101,
          notifications: notices,
          tasks: tasks,
          directory: FakeAssigneeDirectory(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('同意交接'), findsOneWidget);
    expect(await notices.unreadCount(), 1);
    final responsible = tasks.view.responsible;
    notices.open = false;
    tasks.view = tasks.view.copyWith(clearHandover: true);
    await tester.tap(find.text('同意交接'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('确认'));
    await tester.pumpAndSettle();
    expect(tasks.handoverCalls, isEmpty);
    expect(find.text('同意交接'), findsNothing);
    expect(find.text('驳回交接'), findsNothing);
    expect(tasks.view.responsible, responsible);
    expect((await notices.page(0)).items, isEmpty);
    expect(await notices.unreadCount(), 0);
  });
  test('接受和驳回走交接接口', () async {
    for (final accept in [true, false]) {
      final notices = Notices();
      final tasks = Tasks();
      final repo = NotificationTaskRepository(tasks, notices, 101);
      addTearDown(repo.dispose);
      addTearDown(notices.dispose);
      final view = await repo.loadTask('71');
      expect(view.handover!.reviewEligible, isTrue);
      expect(view.availableActions, isEmpty);
      await repo.reviewHandover('71', 9, accept);
      expect(tasks.handoverCalls, ['71/9/$accept/101']);
      expect(
        tasks.calls.where(
          (e) => const {'accept', 'reject', 'terminate'}.contains(e),
        ),
        isEmpty,
      );
    }
  });
  test('失效条目不继续操作', () async {
    final notices = Notices()..open = false;
    final tasks = Tasks();
    final repo = NotificationTaskRepository(tasks, notices, 101);
    addTearDown(repo.dispose);
    addTearDown(notices.dispose);
    expect((await repo.loadTask('71')).handover!.reviewEligible, isFalse);
    await expectLater(
      repo.reviewHandover('71', 9, true),
      throwsA(isA<TaskDetailFailure>()),
    );
    expect(tasks.handoverCalls, isEmpty);
  });
  testWidgets('交接请求进入详情且处理后当前集合和计数刷新', (tester) async {
    final notices = Notices();
    final tasks = Tasks()
      ..onReview = () {
        notices.open = false;
      };
    addTearDown(notices.dispose);
    tester.view.physicalSize = const Size(1000, 2600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: NotificationTaskPage(
          taskId: '71',
          notificationId: 101,
          notifications: notices,
          tasks: tasks,
          directory: FakeAssigneeDirectory(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('同意交接'), findsOneWidget);
    expect(find.text('接受'), findsNothing);
    expect(await notices.unreadCount(), 1);
    await tester.tap(find.text('同意交接'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('确认'));
    await tester.pumpAndSettle();
    expect(tasks.handoverCalls, ['71/9/true/101']);
    expect((await notices.page(0)).items, isEmpty);
    expect(await notices.unreadCount(), 0);
  });
  test('新审核人看到既有事件', () async {
    final notices = Notices()..read = true;
    addTearDown(notices.dispose);
    expect((await notices.page(0)).items.single.readAt, isNotNull);
    notices.reviewer = 'C';
    expect((await notices.page(0)).items, isEmpty);
    notices.viewer = 'C';
    notices.read = false;
    expect((await notices.page(0)).items.single.id, 101);
    expect(await notices.unreadCount(), 1);
    notices.open = false;
    expect((await notices.page(0)).items, isEmpty);
  });
  test('旧审核人移出列表', () async {
    final notices = Notices()..read = true;
    addTearDown(notices.dispose);
    expect((await notices.page(0)).items.single.readAt, isNotNull);
    notices.reviewer = 'C';
    expect((await notices.page(0)).items, isEmpty);
    expect(await notices.unreadCount(), 0);
    notices.reviewer = 'B';
    expect((await notices.page(0)).items.single.readAt, isNotNull);
    notices.open = false; // 负责人顺延后原交接申请失效。
    notices.reviewer = 'C';
    notices.viewer = 'C';
    expect((await notices.page(0)).items, isEmpty);
    expect(await notices.unreadCount(), 0);
  });
}
