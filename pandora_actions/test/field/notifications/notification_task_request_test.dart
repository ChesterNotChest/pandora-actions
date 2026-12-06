import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/ui/task_status.dart';
import 'package:pandora_actions/field/features/notifications/notification_repository.dart';
import 'package:pandora_actions/field/features/notifications/notification_task_page.dart';
import 'package:pandora_actions/field/features/task_detail/task_detail_models.dart';
import 'package:pandora_actions/field/features/task_detail/task_detail_repository.dart';

import '../task_detail/fakes.dart' show FakeAssigneeDirectory, buildView;

/// 从通知进入任务详情时的请求轮次绑定：
/// - 当前审核请求同意时提交原 requestNotificationId，并展示服务端处理结果；
/// - 查看型通知即使本人有审核资格，也不升级成审核入口；
/// - 旧请求遇到新轮次时不提交新轮次，刷新后移除审核动作；
/// - 并发冲突不伪造本人成功，刷新显示真实处理人，且不替其他收件人标记已读。
void main() {
  testWidgets('失效交接通知不恢复新申请的处理资格', (tester) async {
    final notices = _NotificationRepo(
      _notice(
        event: 'TASK_HANDOVER_REQUESTED',
        canProcess: false,
        resolution: 'SUPERSEDED',
      ),
    );
    final tasks = _TaskRepo(
      view:
          buildView(
            id: '71',
            status: TaskStatus.ongoing,
            viewerRole: TaskViewerRole.other,
          ).copyWith(
            handover: const TaskHandover(
              id: 999,
              target: TaskPerson(id: '2', name: '新负责人'),
              reviewEligible: true,
            ),
          ),
    );
    await _pumpPage(tester, notices: notices, tasks: tasks);
    expect(find.text('同意交接'), findsNothing);
    expect(find.text('驳回交接'), findsNothing);
    expect(tasks.reviewCalls, isEmpty);
  });
  testWidgets('交接通知不能触发任务内容审核', (tester) async {
    final notices = _NotificationRepo(
      _notice(event: 'TASK_HANDOVER_REQUESTED', canProcess: true),
    );
    final tasks = _TaskRepo(
      view: buildView(
        id: '71',
        name: '待审核任务',
        status: TaskStatus.pendingReview,
        viewerRole: TaskViewerRole.strictSuperior,
      ),
    );
    await _pumpPage(tester, notices: notices, tasks: tasks);
    expect(find.text('接受'), findsNothing);
    expect(find.text('驳回'), findsNothing);
    expect(tasks.reviewCalls, isEmpty);
  });

  testWidgets('从当前审核请求同意时绑定原请求轮次并展示真实处理结果', (tester) async {
    final notices = _NotificationRepo(
      _notice(canProcess: true, resolution: 'OPEN', requestId: 88),
    );
    final tasks = _TaskRepo(
      view: buildView(
        id: '71',
        name: '待审核任务',
        status: TaskStatus.pendingReview,
        viewerRole: TaskViewerRole.other,
      ),
    );
    tasks.onReview = (bool accept) {
      notices.item = _notice(
        canProcess: false,
        resolution: 'APPROVED',
        requestId: 88,
        processor: '审核人',
        processedAt: DateTime.utc(2026, 11, 3, 2),
        reason: '审核通过',
      );
      tasks.view = tasks.view.copyWith(status: TaskStatus.ongoing);
    };
    await _pumpPage(tester, notices: notices, tasks: tasks);

    expect(find.text('接受'), findsOneWidget);
    expect(find.text('驳回'), findsOneWidget);
    await tester.tap(find.text('接受'));
    await tester.pumpAndSettle();

    expect(tasks.reviewCalls, <String>['71/88/true']);
    expect(tasks.acceptCalls, 0, reason: '通知入口必须走原请求轮次，不调用普通审核');
    expect(find.text('已接受，任务进入进行中。'), findsOneWidget);
    expect(find.textContaining('处理人：审核人'), findsOneWidget);
    expect(find.textContaining('处理时间：'), findsOneWidget);
    expect(find.textContaining('处理结果：审核通过'), findsOneWidget);
    expect(find.text('接受'), findsNothing);
    expect(find.text('驳回'), findsNothing);
    await _drainSnackBar(tester);
    expect(tester.takeException(), isNull);
  });

  testWidgets('查看型通知进入待审核任务时不显示审核动作', (tester) async {
    final notices = _NotificationRepo(
      _notice(
        event: 'TASK_CONTENT_UPDATED',
        canProcess: false,
        resolution: 'NOT_REQUIRED',
        requestId: null,
      ),
    );
    final tasks = _TaskRepo(
      view: buildView(
        id: '71',
        name: '待审核任务',
        status: TaskStatus.pendingReview,
        // 即使服务端投影本人可审核，查看型来源也不得升级成审核令牌。
        viewerRole: TaskViewerRole.strictSuperior,
      ),
    );
    await _pumpPage(tester, notices: notices, tasks: tasks);

    expect(find.text('待审核任务'), findsWidgets);
    expect(find.text('任务内容已更新'), findsOneWidget);
    expect(find.text('查看通知'), findsOneWidget);
    expect(find.text('接受'), findsNothing);
    expect(find.text('驳回'), findsNothing);
    expect(find.text('同意'), findsNothing);
    expect(tasks.reviewCalls, isEmpty);
    expect(notices.detailCalls, greaterThanOrEqualTo(1));
    expect(tester.takeException(), isNull);
  });

  testWidgets('旧请求页面提交不处理新轮次，刷新后显示旧请求结果并移除审核动作', (tester) async {
    final notices = _NotificationRepo(
      _notice(canProcess: true, resolution: 'OPEN', requestId: 88),
    );
    final tasks = _TaskRepo(
      view: buildView(
        id: '71',
        name: '待审核任务',
        status: TaskStatus.pendingReview,
        viewerRole: TaskViewerRole.other,
      ),
    );
    await _pumpPage(tester, notices: notices, tasks: tasks);
    expect(find.text('接受'), findsOneWidget);

    // 其他人已处理；创建者又发起的新轮次与旧通知的 requestId 无关。
    notices.item = _notice(
      canProcess: false,
      resolution: 'APPROVED',
      requestId: 88,
      processor: '审核人',
      processedAt: DateTime.utc(2026, 11, 3, 2),
      reason: '审核通过',
    );
    tasks.view = buildView(
      id: '71',
      name: '待审核任务',
      status: TaskStatus.pendingReview,
      viewerRole: TaskViewerRole.other,
    );
    await tester.tap(find.text('接受'));
    await tester.pumpAndSettle();

    expect(tasks.reviewCalls, isEmpty, reason: '不得擅自用新轮次重试');
    expect(find.textContaining('处理人：审核人'), findsOneWidget);
    expect(find.textContaining('处理时间：'), findsOneWidget);
    expect(find.textContaining('处理结果：审核通过'), findsOneWidget);
    expect(find.text('接受'), findsNothing);
    expect(find.text('驳回'), findsNothing);
    expect(find.text('已接受，任务进入进行中。'), findsNothing);
    expect(find.text('该申请已处理或失效，请查看最新结果。'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('并发处理冲突后刷新显示他人处理结果且不标记已读', (tester) async {
    final notices = _NotificationRepo(
      _notice(canProcess: true, resolution: 'OPEN', requestId: 88),
    );
    final tasks = _TaskRepo(
      view: buildView(
        id: '71',
        name: '待审核任务',
        status: TaskStatus.pendingReview,
        viewerRole: TaskViewerRole.other,
      ),
    );
    tasks.reviewFailure = const TaskDetailFailure(
      TaskDetailFailureKind.stateConflict,
      message: '任务状态已经变化，请刷新后重试。',
    );
    tasks.onReview = (bool accept) {
      notices.item = _notice(
        canProcess: false,
        resolution: 'APPROVED',
        requestId: 88,
        processor: '另一位审核人',
        processedAt: DateTime.utc(2026, 11, 3, 3),
        reason: '同意',
      );
      tasks.view = buildView(
        id: '71',
        name: '待审核任务',
        status: TaskStatus.pendingReview,
        viewerRole: TaskViewerRole.other,
      );
    };
    await _pumpPage(tester, notices: notices, tasks: tasks);

    await tester.tap(find.text('接受'));
    await tester.pumpAndSettle();

    expect(tasks.reviewCalls, <String>['71/88/true']);
    expect(find.textContaining('处理人：另一位审核人'), findsOneWidget);
    expect(find.textContaining('处理时间：'), findsOneWidget);
    expect(find.textContaining('处理结果：同意'), findsOneWidget);
    expect(find.text('接受'), findsNothing);
    expect(find.text('驳回'), findsNothing);
    expect(find.text('已接受，任务进入进行中。'), findsNothing);
    expect(notices.markReadCalls, 0, reason: '任务详情不得替其他收件人清掉未读');
    expect(tester.takeException(), isNull);
  });
}

Future<void> _pumpPage(
  WidgetTester tester, {
  required _NotificationRepo notices,
  required _TaskRepo tasks,
}) async {
  tester.view.physicalSize = const Size(1000, 2600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  addTearDown(notices.dispose);
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light(),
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
}

Future<void> _drainSnackBar(WidgetTester tester) async {
  await tester.pump(const Duration(seconds: 5));
  await tester.pumpAndSettle();
}

NotificationItem _notice({
  String event = 'TASK_REVIEW_REQUESTED',
  bool canProcess = true,
  String resolution = 'OPEN',
  int? requestId = 88,
  String? processor,
  DateTime? processedAt,
  String? reason,
}) => NotificationItem(
  id: 101,
  title: event == 'TASK_CONTENT_UPDATED' ? '任务内容已更新' : '任务审核请求',
  summary: '请审核产品方案',
  occurredAt: DateTime.utc(2026, 11, 3, 1),
  eventType: event,
  resolution: resolution,
  targetId: 71,
  targetType: 'TASK',
  targetName: '待审核任务',
  canVisit: true,
  canProcess: canProcess,
  requestId: requestId,
  processorName: processor,
  processedAt: processedAt,
  reason: reason,
);

class _NotificationRepo extends NotificationRepository {
  _NotificationRepo(this.item);

  NotificationItem item;
  int detailCalls = 0;
  int markReadCalls = 0;

  @override
  Future<NotificationPageData> page(
    int page, {
    NotificationInboxFilter filter = NotificationInboxFilter.all,
    NotificationCategory category = NotificationCategory.all,
    bool conditional = false,
  }) async => NotificationPageData(<NotificationItem>[item], true);

  @override
  Future<NotificationItem> detail(int id) async {
    detailCalls++;
    return item;
  }

  @override
  Future<int> unreadCount() async => item.unread ? 1 : 0;

  @override
  Future<void> markRead(int id) async {
    markReadCalls++;
  }

  @override
  Future<void> markUnread(int id) async {}

  @override
  Future<void> delete(int id) async {}
}

class _TaskRepo implements TaskDetailRepository, TaskRequestReviewRepository {
  _TaskRepo({required this.view});

  TaskDetailView view;
  int acceptCalls = 0;
  final List<String> reviewCalls = <String>[];
  TaskDetailFailure? reviewFailure;
  void Function(bool accept)? onReview;

  @override
  Future<TaskDetailView> loadTask(String taskId) async => view;

  @override
  Future<TaskDetailView> reviewRequest(
    String taskId,
    int requestNotificationId,
    bool accept,
  ) async {
    reviewCalls.add('$taskId/$requestNotificationId/$accept');
    onReview?.call(accept);
    final TaskDetailFailure? failure = reviewFailure;
    if (failure != null) throw failure;
    return view;
  }

  @override
  Future<TaskDetailView> acceptTask(String taskId) async {
    acceptCalls++;
    return view;
  }

  @override
  Future<TaskDetailView> rejectTask(String taskId) async => view;

  @override
  Future<TaskDetailView> createTask(TaskDetailDraft draft) =>
      throw UnimplementedError();

  @override
  Future<TaskDetailView> editTask(String taskId, TaskDetailDraft draft) =>
      throw UnimplementedError();

  @override
  Future<TaskDetailView> resubmitTask(String taskId, TaskDetailDraft draft) =>
      throw UnimplementedError();

  @override
  Future<TaskDetailView> replaceAssignees(
    String taskId,
    List<TaskPerson> people,
  ) => throw UnimplementedError();

  @override
  @override
  Future<TaskDetailView> terminateTask(String taskId) =>
      throw UnimplementedError();
}
