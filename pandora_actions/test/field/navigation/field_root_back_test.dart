import 'package:chopper/chopper.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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
import 'package:pandora_actions/field/features/notifications/push/emas_push_bootstrap.dart';
import 'package:pandora_actions/field/features/notifications/push/emas_push_gateway.dart';
import 'package:pandora_actions/field/features/task_detail/task_detail_models.dart';
import 'package:pandora_actions/field/field_app.dart';
import 'package:pandora_actions/field/navigation/field_page_slots.dart';
import 'package:pandora_actions/field/navigation/field_routes.dart';
import 'package:pandora_actions/field/navigation/field_shell.dart';
import 'package:pandora_actions/field/pages/field_task_detail_page.dart';
import 'package:pandora_actions/field/splash/field_splash_screen.dart';
import 'package:pandora_actions/main_field.dart' as app;

import '../../core/auth/fakes.dart';
import '../task_detail/fakes.dart';
import 'support/field_auth_harness.dart';

const String _exitHint = '再次使用返回键将退回桌面';

NotificationItem _notice({int id = 101, int targetId = 71}) => NotificationItem(
  id: id,
  title: '深链通知',
  summary: '来自服务端的通知正文',
  occurredAt: DateTime.utc(2026, 11, 3, 1),
  readAt: DateTime.utc(2026, 11, 3, 2),
  eventType: 'TASK_REVIEW_REQUESTED',
  resolution: 'OPEN',
  targetId: targetId,
  targetType: 'TASK',
  targetName: '深链任务',
  canVisit: true,
  canProcess: false,
);

class _NotificationRepository extends NotificationRepository {
  _NotificationRepository(this.item);

  final NotificationItem item;
  int reads = 0;

  @override
  Future<NotificationPageData> page(
    int page, {
    NotificationInboxFilter filter = NotificationInboxFilter.all,
    NotificationCategory category = NotificationCategory.all,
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
  ) => throw StateError('返回栈测试不得访问真实 FieldApi');

  @override
  Future<dynamic> invokeFull({
    required String cacheKey,
    required Future<Response<dynamic>> Function(gen.Openapi, String?) request,
  }) => throw StateError('返回栈测试不得访问真实 FieldApi');

  @override
  Future<ConditionalReadResult> invokeConditional({
    required String cacheKey,
    required Future<Response<dynamic>> Function(gen.Openapi, String?, String?)
    request,
  }) => throw StateError('返回栈测试不得访问真实 FieldApi');
}

Widget _homeSlot(FieldPageContext _) =>
    const Scaffold(body: Center(child: Text('首页占位')));

FieldPageSlots _simpleSlots() => FieldPageSlots(
  home: (_) => const Scaffold(body: Center(child: Text('首页占位'))),
  calendar: (_) => const Scaffold(body: Center(child: Text('视图占位'))),
  journal: (_) => const Scaffold(body: Center(child: Text('日志占位'))),
  ai: (_) => const Scaffold(body: Center(child: Text('AI 占位'))),
  profile: (_) => const Scaffold(body: Center(child: Text('我的占位'))),
);

FieldDataSources _sourcesWith({
  required NotificationRepository notifications,
  required FakeTaskDetailRepository tasks,
}) {
  final base = FieldDataSources.fromApi(_NoCallFieldApi());
  return FieldDataSources(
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
}

void main() {
  Future<GoRouter> pumpSimpleApp(WidgetTester tester) async {
    final runtime = await FieldAuthHarness.signedInRuntime();
    addTearDown(runtime.dispose);
    await tester.pumpWidget(
      FieldAuthHarness.app(runtime, slots: _simpleSlots()),
    );
    await pumpFrames(tester);
    return GoRouter.of(tester.element(find.byType(FieldShell)));
  }

  void captureSystemExit(WidgetTester tester, void Function() onExit) {
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (
      MethodCall call,
    ) async {
      if (call.method == 'SystemNavigator.pop') onExit();
      return null;
    });
    addTearDown(
      () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
    );
  }

  Future<void> pumpHintVisible(WidgetTester tester) async {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
  }

  testWidgets('非首页底部栏根页面系统返回先统一回首页', (tester) async {
    final router = await pumpSimpleApp(tester);
    for (final entry in <(String, String, String)>[
      ('视图', FieldRoutes.calendar, '视图占位'),
      ('日志', FieldRoutes.journal, '日志占位'),
      ('AI 分析', FieldRoutes.ai, 'AI 占位'),
      ('我的', FieldRoutes.profile, '我的占位'),
    ]) {
      await tester.tap(find.text(entry.$1).hitTestable().first);
      await pumpFrames(tester);
      expect(router.state.uri.path, entry.$2);
      expect(find.text(entry.$3), findsOneWidget);

      expect(await tester.binding.handlePopRoute(), isTrue);
      await pumpFrames(tester);

      expect(router.state.uri.path, FieldRoutes.home);
      expect(find.text('首页占位'), findsOneWidget);
      expect(find.text(_exitHint), findsNothing);
    }
  });

  testWidgets('客户等根覆盖层深链无返回栈时统一回首页', (tester) async {
    final router = await pumpSimpleApp(tester);
    router.go(FieldRoutes.customerDetailPath(1));
    await pumpFrames(tester);
    expect(router.state.uri.path, FieldRoutes.customerDetailPath(1));
    expect(find.text('暂时无法读取客户资料'), findsOneWidget);

    expect(await tester.binding.handlePopRoute(), isTrue);
    await pumpFrames(tester);

    expect(router.state.uri.path, FieldRoutes.home);
    expect(find.text('首页占位'), findsOneWidget);
    expect(find.text(_exitHint), findsNothing);
  });

  testWidgets('首次在首页返回只显示底部轻提示，2秒内再次返回退出 Android APP', (tester) async {
    int exits = 0;
    captureSystemExit(tester, () => exits++);
    final router = await pumpSimpleApp(tester);

    expect(await tester.binding.handlePopRoute(), isTrue);
    await pumpHintVisible(tester);
    expect(find.text(_exitHint), findsOneWidget);
    expect(find.byType(AlertDialog), findsNothing);
    expect(find.byType(Dialog), findsNothing);
    expect(exits, 0);

    await tester.pump(const Duration(milliseconds: 500));
    expect(await tester.binding.handlePopRoute(), isTrue);
    await tester.pump();
    expect(exits, 1);
    expect(router.state.uri.path, FieldRoutes.home);
  });

  testWidgets('首页返回提示超过2秒后再返回重新提示而不退出', (tester) async {
    int exits = 0;
    captureSystemExit(tester, () => exits++);
    await pumpSimpleApp(tester);

    expect(await tester.binding.handlePopRoute(), isTrue);
    await pumpHintVisible(tester);
    expect(find.text(_exitHint), findsOneWidget);
    expect(exits, 0);

    await tester.pump(const Duration(seconds: 3));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text(_exitHint), findsNothing);
    expect(exits, 0);

    expect(await tester.binding.handlePopRoute(), isTrue);
    await pumpHintVisible(tester);
    expect(find.text(_exitHint), findsOneWidget);
    expect(exits, 0);

    await tester.pump(const Duration(milliseconds: 500));
    expect(await tester.binding.handlePopRoute(), isTrue);
    await tester.pump();
    expect(exits, 1);
  });

  testWidgets('非首页空栈回首页不提示也不退出，首页再返回才提示', (tester) async {
    int exits = 0;
    captureSystemExit(tester, () => exits++);
    final router = await pumpSimpleApp(tester);

    await tester.tap(find.text('我的').hitTestable().first);
    await pumpFrames(tester);
    expect(router.state.uri.path, FieldRoutes.profile);

    expect(await tester.binding.handlePopRoute(), isTrue);
    await pumpHintVisible(tester);
    expect(router.state.uri.path, FieldRoutes.home);
    expect(find.text('首页占位'), findsOneWidget);
    expect(find.text(_exitHint), findsNothing);
    expect(exits, 0);

    expect(await tester.binding.handlePopRoute(), isTrue);
    await pumpHintVisible(tester);
    expect(find.text(_exitHint), findsOneWidget);
    expect(exits, 0);
  });

  testWidgets('正常多层返回逐级弹栈：任务→通知详情→通知列表→首页', (tester) async {
    tester.view.physicalSize = const Size(1000, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final notifications = _NotificationRepository(_notice());
    addTearDown(notifications.dispose);
    final tasks = FakeTaskDetailRepository(
      view: buildView(
        id: '71',
        name: '深链任务',
        status: TaskStatus.pendingReview,
        viewerRole: TaskViewerRole.other,
      ),
    );
    final runtime = await FieldAuthHarness.signedInRuntime();
    addTearDown(runtime.dispose);
    await tester.pumpWidget(
      RuntimeScope(
        handle: runtime,
        child: FieldApp(
          slots: FieldPageSlots(home: _homeSlot),
          dataSources: _sourcesWith(notifications: notifications, tasks: tasks),
        ),
      ),
    );
    await pumpFrames(tester, frames: 10);
    final router = GoRouter.of(tester.element(find.byType(FieldShell)));

    router.push(FieldRoutes.notifications);
    await pumpFrames(tester, frames: 10);
    expect(find.byType(NotificationListPage), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('notification-101')));
    await pumpFrames(tester, frames: 10);
    expect(find.byType(NotificationDetailPage), findsOneWidget);

    await tester.ensureVisible(find.text('查看任务'));
    await tester.tap(find.text('查看任务'));
    await pumpFrames(tester, frames: 12);
    expect(find.byType(NotificationTaskPage), findsOneWidget);

    expect(await tester.binding.handlePopRoute(), isTrue);
    await pumpFrames(tester, frames: 10);
    expect(find.byType(NotificationDetailPage), findsOneWidget);
    expect(router.state.uri.path, '/notifications/101');

    expect(await tester.binding.handlePopRoute(), isTrue);
    await pumpFrames(tester, frames: 10);
    expect(find.byType(NotificationListPage), findsOneWidget);
    expect(router.state.uri.path, FieldRoutes.notifications);

    expect(await tester.binding.handlePopRoute(), isTrue);
    await pumpFrames(tester, frames: 10);
    expect(router.state.uri.path, FieldRoutes.home);
    expect(find.text('首页占位'), findsOneWidget);
    expect(find.text(_exitHint), findsNothing);
  });

  for (final system in [false, true]) {
    testWidgets('任务详情深链有未保存草稿时${system ? "系统" : "页眉"}返回先确认，放弃后回首页', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1000, 2400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final runtime = await FieldAuthHarness.signedInRuntime();
      addTearDown(runtime.dispose);
      final repository = FakeTaskDetailRepository(
        view: buildView(status: TaskStatus.rejected),
      );
      await tester.pumpWidget(
        FieldAuthHarness.app(
          runtime,
          slots: FieldPageSlots(
            home: _homeSlot,
            taskDetail: (_, String id) =>
                FieldTaskDetailPage(taskId: id, repository: repository),
          ),
        ),
      );
      await pumpFrames(tester);
      final router = GoRouter.of(tester.element(find.byType(FieldShell)));
      router.go('/task/71');
      await pumpFrames(tester);
      await tester.tap(find.text('修改并重新提交'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.ancestor(
          of: find.text('任务名称'),
          matching: find.byType(TextFormField),
        ),
        '未提交草稿',
      );
      await tester.pump();

      if (system) {
        expect(await tester.binding.handlePopRoute(), isTrue);
      } else {
        await tester.tap(find.byTooltip('返回上一页'));
      }
      await tester.pumpAndSettle();
      expect(find.text('放弃未提交的修改？'), findsOneWidget);
      await tester.tap(find.text('继续编辑'));
      await tester.pumpAndSettle();
      expect(router.state.uri.path, '/task/71');
      expect(find.text('未提交草稿'), findsOneWidget);

      if (system) {
        expect(await tester.binding.handlePopRoute(), isTrue);
      } else {
        await tester.tap(find.byTooltip('返回上一页'));
      }
      await tester.pumpAndSettle();
      await tester.tap(find.text('放弃并返回'));
      await tester.pumpAndSettle();
      expect(router.state.uri.path, FieldRoutes.home);
      expect(find.text('首页占位'), findsOneWidget);
      expect(find.text(_exitHint), findsNothing);
    });
  }

  testWidgets('冷启动通知经开屏进入目标，返回首页不回到开屏，热恢复不重复开屏', (tester) async {
    const secureStorage = MethodChannel(
      'plugins.it_nomads.com/flutter_secure_storage',
    );
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(secureStorage, (_) async => null);
    addTearDown(() => messenger.setMockMethodCallHandler(secureStorage, null));

    final gateway = InMemoryEmasPushGateway();
    await EmasPushBootstrap.resetForTest(pushGateway: gateway);
    addTearDown(() async {
      await EmasPushBootstrap.resetForTest();
      await gateway.dispose();
    });
    EmasPushBootstrap.taps.hold('7:101');

    final notifications = _NotificationRepository(_notice());
    addTearDown(notifications.dispose);
    final tasks = FakeTaskDetailRepository(
      view: buildView(
        id: '71',
        name: '深链任务',
        status: TaskStatus.pendingReview,
        viewerRole: TaskViewerRole.other,
      ),
    );
    final sources = _sourcesWith(notifications: notifications, tasks: tasks);
    final session = fakeSession();
    final runtime = await app.startFieldRuntime(
      repositoryFactory: (_) => FakeAuthRepository(session: session),
      sessionStore: FailingSessionStore(initial: session),
    );
    addTearDown(runtime.dispose);

    await tester.pumpWidget(
      app.fieldAppRoot(
        runtime,
        splashMinimum: const Duration(milliseconds: 200),
        dataSourcesFactory: (_) => sources,
      ),
    );
    await pumpFrames(tester, frames: 1);
    expect(find.byType(FieldSplashScreen), findsOneWidget);

    for (var i = 0; i < 40; i++) {
      await tester.pump(const Duration(milliseconds: 100));
      if (find.byType(NotificationDetailPage).evaluate().isNotEmpty) break;
    }
    expect(find.byType(NotificationDetailPage), findsOneWidget);
    expect(find.byType(FieldSplashScreen), findsNothing);

    expect(await tester.binding.handlePopRoute(), isTrue);
    await pumpFrames(tester, frames: 10);
    expect(find.byType(NotificationDetailPage), findsNothing);
    expect(find.byType(FieldSplashScreen), findsNothing);
    expect(find.byType(FieldShell), findsOneWidget);
    final router = GoRouter.of(tester.element(find.byType(FieldShell)));
    expect(router.state.uri.path, FieldRoutes.home);
    expect(find.text(_exitHint), findsNothing);
    final fieldAppState = tester.state(find.byType(FieldApp));

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await tester.pump();
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await pumpFrames(tester, frames: 5);
    expect(find.byType(FieldSplashScreen), findsNothing);
    expect(tester.state(find.byType(FieldApp)), same(fieldAppState));
    expect(router.state.uri.path, FieldRoutes.home);

    await tester.pumpWidget(const SizedBox.shrink());
  });
}
