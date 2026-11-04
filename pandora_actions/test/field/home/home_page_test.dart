import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';
import 'package:pandora_actions/field/features/daily_plans/daily_plan_models.dart';
import 'package:pandora_actions/field/features/home/home_expanded_page.dart';
import 'package:pandora_actions/field/features/home/home_grid.dart';
import 'package:pandora_actions/field/features/home/home_models.dart';
import 'package:pandora_actions/field/features/home/home_repository.dart';
import 'package:pandora_actions/field/features/notifications/notification_bell.dart';
import 'package:pandora_actions/field/navigation/field_page_actions.dart';
import 'package:pandora_actions/field/pages/field_home_page.dart';

import '../daily_plans/support.dart';
import 'home_test_support.dart';

/// 新首页的实际交互与版式：两个公司摘要固定标题/位置、独立读取与重试、
/// 通知入口、展开返回和每日事项月历。旧四宫格、个人任务与日志首页断言已删除。
void main() {
  testWidgets('两区使用固定标题与左右位置，不出现旧四宫格标题', (WidgetTester tester) async {
    await pumpHome(tester, viewport: const Size(800, 1200));

    for (final HomeSectionId id in HomeSectionId.values) {
      expect(find.text(id.title), findsOneWidget, reason: id.name);
    }
    final Rect goals = tester.getRect(
      find.byKey(HomeSectionCard.keyFor(HomeSectionId.companyGoals)),
    );
    final Rect tasks = tester.getRect(
      find.byKey(HomeSectionCard.keyFor(HomeSectionId.companyTasks)),
    );
    expect(goals.left, lessThan(tasks.left));
    expect(goals.top, closeTo(tasks.top, 0.5));
    expect(goals.height, closeTo(tasks.height, 0.5));
    expect(goals.right, closeTo(tasks.left, 0.5));
    expect(
      goals.width + tasks.width,
      closeTo(tester.getSize(find.byType(HomeSummaryStrip)).width, 0.5),
    );
    for (final String legacy in <String>['个人十大任务', '今天的日志', '公司十大任务']) {
      expect(find.text(legacy), findsNothing, reason: legacy);
    }
  });

  testWidgets('首页无页眉，通知从安全区下开始且不遮挡两区', (WidgetTester tester) async {
    await pumpHome(tester, viewport: const Size(800, 1200));

    expect(find.byType(PageHeader), findsNothing);
    expect(find.byType(NotificationBell), findsOneWidget);
    final Rect strip = tester.getRect(find.byType(HomeSummaryStrip));
    final Rect bell = tester.getRect(find.byType(NotificationBell));
    expect(bell.width, greaterThanOrEqualTo(48));
    expect(bell.height, greaterThanOrEqualTo(48));
    expect(bell.bottom, lessThanOrEqualTo(strip.bottom));
    expect(find.byTooltip('新建任务'), findsNothing);
  });

  testWidgets('首页不再提供新建任务入口', (WidgetTester tester) async {
    await pumpHome(tester, viewport: const Size(800, 1200));
    expect(find.byTooltip('新建任务'), findsNothing);
    expect(find.byIcon(Icons.add), findsNothing);
  });

  testWidgets('加载中仍显示两个固定标题与两区', (WidgetTester tester) async {
    final TestHomeRepository repo = TestHomeRepository()
      ..goalsGate = Completer<List<HomeGoalSummary>>()
      ..companyTasksGate = Completer<List<HomeTaskSummary>>();
    await pumpHome(tester, repository: repo, viewport: const Size(800, 1200));

    expect(find.text('公司十大目标'), findsOneWidget);
    expect(find.text('公司十大重要事项'), findsOneWidget);
    expect(find.byType(HomeSectionCard), findsNWidgets(2));
    expect(tester.takeException(), isNull);

    repo.goalsGate!.complete(const <HomeGoalSummary>[]);
    repo.companyTasksGate!.complete(const <HomeTaskSummary>[]);
    await tester.pump();
  });

  testWidgets('两区同时失败时原位显示失败与重试', (WidgetTester tester) async {
    await pumpHome(
      tester,
      repository: failedHomeRepository(),
      viewport: const Size(800, 1200),
    );

    expect(find.textContaining('读取失败'), findsNWidgets(2));
    expect(find.text('重新读取'), findsNWidgets(2));
    expect(find.textContaining('暂无内容'), findsNothing);
    expect(find.byType(HomeSectionCard), findsNWidgets(2));
  });

  testWidgets('未连接仓库真实失败，不冒充空态也不泄露实现细节', (WidgetTester tester) async {
    final TestHomeRepository repo = TestHomeRepository()
      ..goalsError = const FieldHomeUnavailable()
      ..companyTasksError = const FieldHomeUnavailable();
    await pumpHome(tester, repository: repo, viewport: const Size(800, 1200));

    expect(find.textContaining('服务暂时不可用，请稍后重试。'), findsNWidgets(2));
    expect(find.textContaining('暂无内容'), findsNothing);
    expect(find.textContaining('BACKEND_UNAVAILABLE'), findsNothing);
    expect(find.textContaining('Exception'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('未知异常只显示产品文案，原文和类名不上屏', (WidgetTester tester) async {
    final TestHomeRepository repo = TestHomeRepository()
      ..companyTasksError = StateError('SECRET 内部表 task_user');
    await pumpHome(tester, repository: repo, viewport: const Size(800, 1200));
    expect(find.textContaining('读取失败，请稍后重试。'), findsOneWidget);
    expect(find.textContaining('SECRET'), findsNothing);
    expect(find.textContaining('StateError'), findsNothing);
    expect(find.textContaining('task_user'), findsNothing);
  });

  testWidgets('空摘要使用各自的空态说明', (WidgetTester tester) async {
    await pumpHome(
      tester,
      repository: TestHomeRepository(),
      viewport: const Size(800, 1200),
    );

    expect(find.textContaining('管理端还没有配置公司目标。'), findsOneWidget);
    expect(find.textContaining('今天和未来没有即将到期的任务。'), findsOneWidget);
  });

  testWidgets('一格失败不阻塞另一格，重试只重读失败格', (WidgetTester tester) async {
    final TestHomeRepository repo = readyHomeRepository()
      ..goalsError = const FieldHomeFailure(
        HomeFailureKind.unknown,
        '目标读取失败，请重试。',
      );
    await pumpHome(tester, repository: repo, viewport: const Size(800, 1200));

    expect(find.textContaining('读取失败'), findsOneWidget);
    expect(find.textContaining('目标读取失败，请重试。'), findsOneWidget);
    expect(find.text('任务 t1'), findsOneWidget);

    final Finder retry = find.descendant(
      of: find.byKey(HomeSectionCard.keyFor(HomeSectionId.companyGoals)),
      matching: find.text('重新读取'),
    );
    repo.goalsError = null;
    repo.goals = <HomeGoalSummary>[testGoal('g2')];
    await tester.tap(retry);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 40));

    expect(find.text('目标 g2'), findsOneWidget);
    expect(find.text('任务 t1'), findsOneWidget);
    expect(repo.companyTaskCalls, 1);
  });

  testWidgets('通知铃铛展示未读数', (WidgetTester tester) async {
    await pumpHome(
      tester,
      viewport: const Size(800, 1200),
      notificationRepository: FixedNotificationRepository(3),
    );
    await tester.pump(const Duration(milliseconds: 50));

    expect(find.byKey(FieldHomePage.notificationBellKey), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(FieldHomePage.notificationBellKey),
        matching: find.text('3'),
      ),
      findsOneWidget,
    );
    expect(find.byTooltip('通知，3 条未读'), findsOneWidget);
  });

  testWidgets('通知动作可用时点击铃铛调用回调', (WidgetTester tester) async {
    bool opened = false;
    final TestHomeRepository repo = readyHomeRepository();
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.fieldLight(),
        home: FieldPageActionsScope(
          actions: FieldPageActions(
            openTaskDetail: (_) {},
            openJournalDetail: (_) {},
            setJournalFace: (_) {},
            goToBranch: (_) {},
            openNotifications: () async {
              opened = true;
            },
          ),
          child: FieldHomePage(
            repository: repo,
            dailyPlansRepository: FakeDailyPlansRepository(),
            clock: TestHomeClock(DateTime.utc(2026, 11, 5, 2)),
            businessTime: testBusinessTime,
            sessionKey: 'user-a',
            notificationRepository: FixedNotificationRepository(2),
          ),
        ),
      ),
    );
    tester.view.physicalSize = const Size(800, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    await tester.tap(find.byKey(FieldHomePage.notificationBellKey));
    await tester.pump();
    expect(opened, isTrue);
  });

  testWidgets('公司目标摘要可展开并返回首页', (WidgetTester tester) async {
    await pumpHome(tester, viewport: const Size(800, 1200));

    await tester.tap(find.text('公司十大目标'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 40));
    expect(find.byType(HomeExpandedPage), findsOneWidget);

    await tester.tap(find.byTooltip('返回上一页'));
    await tester.pumpAndSettle();
    expect(find.byType(HomeExpandedPage), findsNothing);
    expect(find.text('公司十大目标'), findsOneWidget);
  });

  testWidgets('注入另一个仓库实例后重新读取，页面构造不变', (WidgetTester tester) async {
    final TestHomeRepository first = TestHomeRepository()
      ..goals = <HomeGoalSummary>[testGoal('g1')]
      ..companyTasks = <HomeTaskSummary>[testTask('t1')];
    final TestHomeRepository second = TestHomeRepository()
      ..goals = <HomeGoalSummary>[testGoal('g2')]
      ..companyTasks = <HomeTaskSummary>[testTask('t2')];
    final ValueNotifier<FieldHomeRepository> current =
        ValueNotifier<FieldHomeRepository>(first);
    addTearDown(current.dispose);
    tester.view.physicalSize = const Size(800, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.fieldLight(),
        home: ValueListenableBuilder<FieldHomeRepository>(
          valueListenable: current,
          builder: (BuildContext context, FieldHomeRepository repository, _) =>
              FieldHomePage(
                repository: repository,
                dailyPlansRepository: FakeDailyPlansRepository(),
                clock: TestHomeClock(DateTime.utc(2026, 11, 5, 2)),
                businessTime: testBusinessTime,
                sessionKey: 'user-a',
                notificationRepository: FixedNotificationRepository(0),
              ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 40));
    expect(find.text('目标 g1'), findsOneWidget);

    current.value = second;
    await tester.pump();
    await tester.pumpAndSettle();

    expect(find.text('目标 g2'), findsOneWidget);
    expect(find.text('任务 t2'), findsOneWidget);
    expect(find.text('目标 g1'), findsNothing);
  });

  testWidgets('每日事项月历在首屏与两区共存', (WidgetTester tester) async {
    await pumpHome(
      tester,
      viewport: const Size(800, 1200),
      withDownloads: true,
    );

    expect(find.byType(HomeSummaryStrip), findsOneWidget);
    expect(find.byKey(DailyPlansKeys.calendar), findsOneWidget);
    expect(find.text('每日事项'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
