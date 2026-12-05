import 'package:chopper/chopper.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:pandora_actions/core/api/backend_api.dart';
import 'package:pandora_actions/core/api/generated/openapi.swagger.dart' as gen;
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/ui/task_status.dart';
import 'package:pandora_actions/field/api/field_api.dart';
import 'package:pandora_actions/field/api/field_data_sources.dart';
import 'package:pandora_actions/field/features/annotations/annotation_repository.dart';
import 'package:pandora_actions/field/features/journal/domain/journal_entry.dart';
import 'package:pandora_actions/field/features/notifications/notification_journal_page.dart';
import 'package:pandora_actions/field/features/notifications/notification_pages.dart';
import 'package:pandora_actions/field/features/notifications/notification_repository.dart';
import 'package:pandora_actions/field/features/notifications/notification_task_page.dart';
import 'package:pandora_actions/field/navigation/field_page_dependencies.dart';

import '../journal/support/journal_test_support.dart'
    show FakeJournalRepository, sampleEntry;
import '../task_detail/fakes.dart'
    show FakeAssigneeDirectory, FakeTaskDetailRepository, buildView;

NotificationItem _comment({
  required String event,
  required String targetType,
  required int targetId,
  required String title,
}) => NotificationItem(
  id: 101,
  title: title,
  summary: '甲：请查看原评论',
  occurredAt: DateTime.utc(2026, 11, 3, 1),
  eventType: event,
  resolution: 'NOT_REQUIRED',
  targetId: targetId,
  targetType: targetType,
  commentId: 900,
  canVisit: true,
);

void main() {
  Future<void> pump(
    WidgetTester tester,
    _NotificationRepository notifications,
    GoRouter router,
    AnnotationRepository annotations,
  ) async {
    tester.view.physicalSize = const Size(1000, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final sources = _sources(annotations);
    await tester.pumpWidget(
      MaterialApp.router(
        theme: AppTheme.fieldLight(),
        routerConfig: router,
        builder: (BuildContext context, Widget? child) =>
            FieldPageDependenciesScope(
              dependencies: FieldPageDependencies(dataSources: sources),
              child: child ?? const SizedBox.shrink(),
            ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('任务评论通知进入任务详情并定位原评论', (tester) async {
    final notifications = _NotificationRepository(
      _comment(
        event: 'TASK_COMMENT_CREATED',
        targetType: 'TASK',
        targetId: 71,
        title: '任务有新评论',
      ),
    );
    addTearDown(notifications.dispose);
    final tasks = FakeTaskDetailRepository(
      view: buildView(id: '71', name: '任务目标', status: TaskStatus.ongoing),
    );
    final router = GoRouter(
      initialLocation: '/notifications/101',
      routes: <RouteBase>[
        GoRoute(
          path: '/notifications/:notificationId',
          builder: (_, GoRouterState state) => NotificationDetailPage(
            repository: notifications,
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
            notifications: notifications,
            tasks: tasks,
            directory: FakeAssigneeDirectory(),
          ),
        ),
      ],
    );
    addTearDown(router.dispose);
    await pump(
      tester,
      notifications,
      router,
      _CommentRepository(<TargetComment>[
        TargetComment(
          id: 900,
          body: '任务评论定位正文',
          author: '甲',
          createdAt: DateTime.utc(2026, 11, 3),
        ),
      ]),
    );

    expect(find.text('查看评论'), findsOneWidget);
    await tester.tap(find.text('查看评论'));
    await tester.pumpAndSettle();

    expect(find.byType(NotificationTaskPage), findsOneWidget);
    expect(router.state.uri.path, '/task/71');
    expect(router.state.uri.queryParameters['notificationId'], '101');
    expect(find.text('任务目标'), findsOneWidget);
    expect(find.text('通知对应评论'), findsOneWidget);
    expect(find.text('任务评论定位正文'), findsOneWidget);
    expect(find.text('接受'), findsNothing);
    expect(find.text('驳回'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('日志评论通知进入只读日志全文并定位原评论', (tester) async {
    final notifications = _NotificationRepository(
      _comment(
        event: 'JOURNAL_COMMENT_CREATED',
        targetType: 'JOURNAL',
        targetId: 72,
        title: '日志有新评论',
      ),
    );
    addTearDown(notifications.dispose);
    final journals = FakeJournalRepository(
      entries: <JournalEntry>[
        sampleEntry(id: '72', body: '今天的日志正文', isOwn: false),
      ],
    );
    final router = GoRouter(
      initialLocation: '/notifications/101',
      routes: <RouteBase>[
        GoRoute(
          path: '/notifications/:notificationId',
          builder: (_, GoRouterState state) => NotificationDetailPage(
            repository: notifications,
            id: int.parse(state.pathParameters['notificationId']!),
          ),
        ),
        GoRoute(
          path: '/journal/history/:id',
          builder: (_, GoRouterState state) => NotificationJournalPage(
            id: state.pathParameters['id']!,
            notificationId: int.parse(
              state.uri.queryParameters['notificationId']!,
            ),
            notifications: notifications,
            journals: journals,
          ),
        ),
      ],
    );
    addTearDown(router.dispose);
    await pump(
      tester,
      notifications,
      router,
      _CommentRepository(<TargetComment>[
        TargetComment(
          id: 900,
          body: '日志评论定位正文',
          author: '甲',
          createdAt: DateTime.utc(2026, 11, 3),
        ),
      ]),
    );

    expect(find.text('查看评论'), findsOneWidget);
    await tester.tap(find.text('查看评论'));
    await tester.pumpAndSettle();

    expect(find.byType(NotificationJournalPage), findsOneWidget);
    expect(router.state.uri.path, '/journal/history/72');
    expect(router.state.uri.queryParameters['notificationId'], '101');
    expect(find.text('今天的日志正文'), findsOneWidget);
    expect(find.text('通知对应评论'), findsOneWidget);
    expect(find.text('日志评论定位正文'), findsOneWidget);
    expect(find.text('修改日志'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}

FieldDataSources _sources(AnnotationRepository annotations) {
  final base = FieldDataSources.fromApi(_NoCallFieldApi());
  return FieldDataSources(
    homeRepository: base.homeRepository,
    taskOverviewRepository: base.taskOverviewRepository,
    calendarRepository: base.calendarRepository,
    journalRepository: base.journalRepository,
    personalTopTasksRepository: base.personalTopTasksRepository,
    taskDetailRepository: base.taskDetailRepository,
    assigneeDirectory: base.assigneeDirectory,
    aiRepository: base.aiRepository,
    profileRepository: base.profileRepository,
    annotationRepository: annotations,
  );
}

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
    throw StateError('评论通知定位测试不得访问真实 FieldApi');
  }

  @override
  Future<dynamic> invokeFull({
    required String cacheKey,
    required Future<Response<dynamic>> Function(gen.Openapi, String?) request,
  }) => throw StateError('评论通知定位测试不得访问真实 FieldApi');

  @override
  Future<ConditionalReadResult> invokeConditional({
    required String cacheKey,
    required Future<Response<dynamic>> Function(gen.Openapi, String?, String?)
    request,
  }) => throw StateError('评论通知定位测试不得访问真实 FieldApi');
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

class _CommentRepository implements AnnotationRepository {
  _CommentRepository(this.entries);

  final List<TargetComment> entries;

  @override
  Future<AnnotationPage<TargetComment>> comments(
    AnnotationTarget type,
    int id,
    int page,
  ) async =>
      AnnotationPage<TargetComment>(page == 0 ? entries : const [], true);

  @override
  Future<AnnotationPage<TagLabel>> tags(int page) async =>
      const AnnotationPage<TagLabel>(<TagLabel>[], true);

  @override
  Future<List<TagLabel>> selected(AnnotationTarget type, int id) async =>
      const <TagLabel>[];

  @override
  Future<bool> editable(AnnotationTarget type, int id) async => false;

  @override
  Future<TargetComment> publish(AnnotationTarget type, int id, String body) =>
      throw UnimplementedError();

  @override
  Future<List<TagLabel>> mark(
    AnnotationTarget type,
    int id,
    int tag,
    bool add,
  ) => throw UnimplementedError();

  @override
  Future<TagLabel> saveTag(int? id, String name, String hex) =>
      throw UnimplementedError();

  @override
  Future<void> deleteTag(int id) => throw UnimplementedError();
}
