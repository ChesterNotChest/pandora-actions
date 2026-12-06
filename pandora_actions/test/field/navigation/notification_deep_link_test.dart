import 'package:chopper/chopper.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:pandora_actions/core/api/backend_api.dart';
import 'package:pandora_actions/core/api/generated/openapi.swagger.dart' as gen;
import 'package:pandora_actions/core/runtime/runtime_scope.dart';
import 'package:pandora_actions/core/ui/task_status.dart';
import 'package:pandora_actions/field/api/field_api.dart';
import 'package:pandora_actions/field/api/field_data_sources.dart';
import 'package:pandora_actions/field/features/notifications/notification_pages.dart';
import 'package:pandora_actions/field/features/notifications/notification_repository.dart';
import 'package:pandora_actions/field/features/notifications/notification_task_page.dart';
import 'package:pandora_actions/field/features/task_detail/task_detail_models.dart';
import 'package:pandora_actions/field/field_app.dart';
import 'package:pandora_actions/field/navigation/field_page_dependencies.dart';
import 'package:pandora_actions/field/navigation/field_page_slots.dart';
import 'package:pandora_actions/field/navigation/field_shell.dart';

import '../navigation/support/field_auth_harness.dart';
import '../task_detail/fakes.dart';

void main() {
  Future<void> pumpApp(
    WidgetTester tester,
    _NotificationRepository notifications,
    FakeTaskDetailRepository tasks,
  ) async {
    tester.view.physicalSize = const Size(1000, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final runtime = await FieldAuthHarness.signedInRuntime();
    addTearDown(runtime.dispose);
    final base = FieldDataSources.fromApi(_NoCallFieldApi());
    final sources = FieldDataSources(
      homeRepository: base.homeRepository,
      taskOverviewRepository: base.taskOverviewRepository,
      notificationRepository: notifications,
      calendarRepository: base.calendarRepository,
      journalRepository: base.journalRepository,
      personalTopTasksRepository: base.personalTopTasksRepository,
      taskDetailRepository: tasks,
      assigneeDirectory: FakeAssigneeDirectory(),
      aiRepository: base.aiRepository,
      profileRepository: base.profileRepository,
    );
    await tester.pumpWidget(
      RuntimeScope(
        handle: runtime,
        child: FieldApp(
          slots: FieldPageSlots(home: _homeSlot),
          dataSources: sources,
        ),
      ),
    );
    await pumpFrames(tester, frames: 10);
    expect(find.byType(FieldShell), findsOneWidget);
  }

  testWidgets('通知详情刷新深链无来源时安全回通知列表', (tester) async {
    final notifications = _NotificationRepository(
      NotificationItem(
        id: 101,
        title: '深链通知',
        summary: '来自服务端的通知正文',
        occurredAt: DateTime.utc(2026, 11, 3, 1),
        readAt: DateTime.utc(2026, 11, 3, 2),
        eventType: 'TASK_REVIEW_REQUESTED',
        resolution: 'OPEN',
        targetId: 71,
        targetType: 'TASK',
        targetName: '深链任务',
        canVisit: true,
        canProcess: false,
      ),
    );
    addTearDown(notifications.dispose);
    final tasks = FakeTaskDetailRepository(
      view: buildView(
        id: '71',
        name: '深链任务',
        status: TaskStatus.pendingReview,
        viewerRole: TaskViewerRole.other,
      ),
    );
    await pumpApp(tester, notifications, tasks);
    final router = GoRouter.of(tester.element(find.byType(FieldShell)));

    router.go('/notifications/101');
    await pumpFrames(tester, frames: 10);

    expect(find.byType(NotificationDetailPage), findsOneWidget);
    expect(find.byType(NotificationListPage), findsNothing);
    expect(find.text('深链通知'), findsOneWidget);
    expect(find.textContaining('已读 · 待处理'), findsOneWidget);
    expect(notifications.reads, 0, reason: '服务端已有 readAt 时不得再次伪造标读');
    expect(tasks.loadCount, 0, reason: '通知详情本身不预读目标任务');

    await tester.tap(find.byTooltip('返回上一页'));
    await pumpFrames(tester, frames: 10);

    expect(find.byType(NotificationListPage), findsOneWidget);
    expect(router.state.uri.path, '/notifications');
    expect(find.text('深链通知'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('带通知来源的任务详情刷新深链返回通知详情而非伪造任务栈', (tester) async {
    final notifications = _NotificationRepository(
      NotificationItem(
        id: 101,
        title: '审核请求',
        summary: '请处理这条通知对应的任务',
        occurredAt: DateTime.utc(2026, 11, 3, 1),
        readAt: DateTime.utc(2026, 11, 3, 2),
        eventType: 'TASK_REVIEW_REQUESTED',
        resolution: 'OPEN',
        targetId: 71,
        targetType: 'TASK',
        targetName: '深链任务',
        canVisit: true,
        canProcess: true,
      ),
    );
    addTearDown(notifications.dispose);
    final tasks = FakeTaskDetailRepository(
      view: buildView(
        id: '71',
        name: '深链任务',
        status: TaskStatus.pendingReview,
        viewerRole: TaskViewerRole.strictSuperior,
      ),
    );
    await pumpApp(tester, notifications, tasks);
    final router = GoRouter.of(tester.element(find.byType(FieldShell)));

    router.go('/task/71?notificationId=101');
    await pumpFrames(tester, frames: 12);

    expect(find.byType(NotificationTaskPage), findsOneWidget);
    expect(find.text('深链任务'), findsOneWidget);
    expect(tasks.loadCount, 1, reason: '只能读取服务端当前任务，不能从旧栈恢复');
    expect(find.byType(NotificationDetailPage), findsNothing);

    await tester.tap(find.byTooltip('返回上一页'));
    await pumpFrames(tester, frames: 12);

    expect(find.byType(NotificationDetailPage), findsOneWidget);
    expect(router.state.uri.path, '/notifications/101');
    expect(find.text('审核请求'), findsOneWidget);
    expect(tasks.loadCount, 1, reason: '返回不得重新读取或伪造任务');

    await tester.tap(find.byTooltip('返回上一页'));
    await pumpFrames(tester, frames: 10);
    expect(find.byType(NotificationListPage), findsOneWidget);
    expect(router.state.uri.path, '/notifications');
    expect(tester.takeException(), isNull);
  });
}

Widget _homeSlot(FieldPageDependencies context) =>
    const Scaffold(body: Center(child: Text('首页占位')));

class _NoCallFieldApi implements FieldApi {
  @override
  String? get authorization => null;

  @override
  String? get currentUserId => '7';

  @override
  Future<dynamic> invoke(
    Future<Response<dynamic>> Function(
      gen.Openapi client,
      String? authorization,
    )
    request,
  ) {
    throw StateError('通知深链测试不得访问真实 FieldApi');
  }

  @override
  Future<dynamic> invokeFull({
    required String cacheKey,
    required Future<Response<dynamic>> Function(gen.Openapi, String?) request,
  }) => throw StateError('通知深链测试不得访问真实 FieldApi');

  @override
  Future<ConditionalReadResult> invokeConditional({
    required String cacheKey,
    required Future<Response<dynamic>> Function(gen.Openapi, String?, String?)
    request,
  }) => throw StateError('通知深链测试不得访问真实 FieldApi');
}

class _NotificationRepository extends NotificationRepository {
  _NotificationRepository(this.item);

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
