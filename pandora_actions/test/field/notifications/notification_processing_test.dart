import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/ui/task_status.dart';
import 'package:pandora_actions/field/features/notifications/notification_pages.dart';
import 'package:pandora_actions/field/features/notifications/notification_repository.dart';
import 'package:pandora_actions/field/features/notifications/notification_task_page.dart';
import 'package:pandora_actions/field/features/task_detail/task_detail_models.dart';

import '../task_detail/fakes.dart';

NotificationItem _request({
  required bool canProcess,
  String resolution = 'OPEN',
  String event = 'TASK_REVIEW_REQUESTED',
  String? processorName,
  DateTime? processedAt,
  String? reason,
}) => NotificationItem(
  id: 101,
  title: '任务审核请求',
  summary: '请核对后处理这条请求',
  occurredAt: DateTime.utc(2026, 11, 3, 1),
  eventType: event,
  resolution: resolution,
  targetId: 71,
  targetType: 'TASK',
  targetName: '待处理任务',
  canVisit: true,
  canProcess: canProcess,
  processorName: processorName,
  processedAt: processedAt,
  reason: reason,
);

void main() {
  Future<void> pump(
    WidgetTester tester,
    _DetailRepository repository,
    FakeTaskDetailRepository tasks,
  ) async {
    tester.view.physicalSize = const Size(1000, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final router = GoRouter(
      initialLocation: '/notifications/101',
      routes: <RouteBase>[
        GoRoute(
          path: '/notifications/:notificationId',
          builder: (_, GoRouterState state) => NotificationDetailPage(
            repository: repository,
            id: int.parse(state.pathParameters['notificationId']!),
          ),
        ),
        GoRoute(
          path: '/task/:id',
          builder: (_, GoRouterState state) => NotificationTaskPage(
            taskId: state.pathParameters['id']!,
            notificationId: int.parse(
              state.uri.queryParameters['notificationId']!,
            ),
            notifications: repository,
            tasks: tasks,
            directory: FakeAssigneeDirectory(),
          ),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      MaterialApp.router(theme: AppTheme.fieldLight(), routerConfig: router),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('乙查看甲已处理的通知显示处理人时间结果且只记本人已读', (tester) async {
    final processedAt = DateTime.utc(2026, 11, 3, 2);
    final repo = _DetailRepository(
      _request(
        canProcess: false,
        resolution: 'APPROVED',
        processorName: '甲',
        processedAt: processedAt,
        reason: '同意',
      ),
    );
    final tasks = FakeTaskDetailRepository(
      view: buildView(
        id: '71',
        name: '待处理任务',
        status: TaskStatus.pendingReview,
        viewerRole: TaskViewerRole.other,
      ),
    );
    addTearDown(repo.dispose);
    await pump(tester, repo, tasks);

    expect(find.text('请核对后处理这条请求'), findsOneWidget);
    expect(find.text('处理人：甲'), findsOneWidget);
    expect(find.text('处理时间：${notificationTime(processedAt)}'), findsOneWidget);
    expect(find.text('处理结果：同意'), findsOneWidget);
    expect(find.textContaining('已读 · 已处理 · 同意'), findsOneWidget);
    expect(find.text('查看任务'), findsOneWidget);
    expect(find.text('前往处理'), findsNothing);
    expect(find.text('接受'), findsNothing);
    expect(find.text('驳回'), findsNothing);
    expect(repo.reads, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('开放审核请求前往处理先进入任务详情再显示既有审核动作', (tester) async {
    final repo = _DetailRepository(_request(canProcess: true));
    final tasks = FakeTaskDetailRepository(
      view: buildView(
        id: '71',
        name: '待处理任务',
        status: TaskStatus.pendingReview,
        viewerRole: TaskViewerRole.strictSuperior,
      ),
    );
    addTearDown(repo.dispose);
    await pump(tester, repo, tasks);

    expect(find.text('前往处理'), findsOneWidget);
    expect(find.text('接受'), findsNothing);
    expect(find.text('驳回'), findsNothing);

    await tester.tap(find.text('前往处理'));
    await tester.pumpAndSettle();

    expect(find.byType(NotificationTaskPage), findsOneWidget);
    final GoRouter router = GoRouter.of(
      tester.element(find.byType(NotificationTaskPage)),
    );
    expect(router.state.uri.path, '/task/71');
    expect(router.state.uri.queryParameters['notificationId'], '101');
    expect(find.text('待处理任务'), findsOneWidget);
    expect(find.text('接受'), findsOneWidget);
    expect(find.text('驳回'), findsOneWidget);
    expect(tasks.loadCount, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('仅失去处理权时按钮改为查看任务且目标页不显示审核动作', (tester) async {
    final repo = _DetailRepository(
      _request(
        canProcess: false,
        resolution: 'APPROVED',
        event: 'TASK_REVIEW_APPROVED',
      ),
    );
    // 服务端任务视图即使是严格上级，通知来源也必须按当前 canProcess 收窄。
    final tasks = FakeTaskDetailRepository(
      view: buildView(
        id: '71',
        name: '待处理任务',
        status: TaskStatus.pendingReview,
        viewerRole: TaskViewerRole.strictSuperior,
      ),
    );
    addTearDown(repo.dispose);
    await pump(tester, repo, tasks);

    expect(find.text('请核对后处理这条请求'), findsOneWidget);
    expect(find.text('查看任务'), findsOneWidget);
    expect(find.text('前往处理'), findsNothing);

    await tester.tap(find.text('查看任务'));
    await tester.pumpAndSettle();

    expect(find.byType(NotificationTaskPage), findsOneWidget);
    expect(find.text('待处理任务'), findsOneWidget);
    expect(find.text('接受'), findsNothing);
    expect(find.text('驳回'), findsNothing);
    expect(tasks.loadCount, 1);
    expect(tester.takeException(), isNull);
  });
}

class _DetailRepository extends NotificationRepository {
  _DetailRepository(this.item);

  final NotificationItem item;
  int reads = 0;

  @override
  Future<NotificationPageData> page(
    int page, {
    NotificationInboxFilter filter = NotificationInboxFilter.all,
    NotificationCategory category = NotificationCategory.all,
    bool conditional = false,
  }) async => NotificationPageData(<NotificationItem>[item], true);

  @override
  Future<NotificationItem> detail(int id) async => item;

  @override
  Future<int> unreadCount() async => item.unread ? 1 : 0;

  @override
  Future<void> markRead(int id) async {
    reads++;
  }

  @override
  Future<void> markUnread(int id) async {}

  @override
  Future<void> delete(int id) async {}
}
