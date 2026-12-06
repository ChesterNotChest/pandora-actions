import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/api/backend_api.dart';
import 'package:pandora_actions/core/api/generated/client_index.dart';
import 'package:pandora_actions/core/auth/auth_session_controller.dart';
import 'package:pandora_actions/core/auth/session_gate.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/ui/task_status.dart';
import 'package:pandora_actions/field/api/field_api.dart';
import 'package:pandora_actions/field/api/field_data_sources.dart';
import 'package:pandora_actions/field/features/home/home_expanded_page.dart';
import 'package:pandora_actions/field/features/home/home_grid.dart';
import 'package:pandora_actions/field/features/home/home_models.dart';
import 'package:pandora_actions/field/features/home/home_repository.dart';
import 'package:pandora_actions/field/navigation/field_page_dependencies.dart';
import 'package:pandora_actions/field/navigation/field_routes.dart';
import 'package:pandora_actions/field/pages/field_home_page.dart';
import 'package:pandora_actions/field/pages/field_task_detail_page.dart';
import 'package:chopper/chopper.dart';

import '../navigation/support/field_auth_harness.dart';
import '../navigation/support/field_navigation_harness.dart';
import '../../core/auth/fakes.dart';
import '../task_detail/fakes.dart';
import 'home_audit_support.dart';

/// 不访问网络的 API 替身；只用于构造真实 FieldDataSources。
class _NoCallFieldApi implements FieldApi {
  @override
  String? get authorization => 'Bearer test-token';

  @override
  String? get currentUserId => '42';

  @override
  Future<dynamic> invoke(
    Future<Response<dynamic>> Function(Openapi, String?) request,
  ) => throw StateError('no network in home navigation test');

  @override
  Future<dynamic> invokeFull({
    required String cacheKey,
    required Future<Response<dynamic>> Function(Openapi, String?) request,
  }) => throw StateError('no network in home navigation test');

  @override
  Future<ConditionalReadResult> invokeConditional({
    required String cacheKey,
    required Future<Response<dynamic>> Function(Openapi, String?, String?)
    request,
  }) => throw StateError('no network in home navigation test');
}

class _HomeRepository implements FieldHomeRepository {
  _HomeRepository(this.tasks);

  final List<HomeTaskSummary> tasks;
  bool denied = false;

  Future<List<HomeTaskSummary>> _load() async {
    if (denied) {
      throw const FieldHomeFailure(
        HomeFailureKind.denied,
        FieldHomeFailure.deniedMessage,
        code: 'FORBIDDEN',
      );
    }
    return tasks;
  }

  @override
  Future<List<HomeGoalSummary>> loadCompanyGoals() async => <HomeGoalSummary>[
    const HomeGoalSummary(id: 'g1', text: '公司目标'),
  ];

  @override
  Future<List<HomeTaskSummary>> loadCompanyTopTasks() => _load();
}

void main() {
  for (final section in <HomeSectionId>[HomeSectionId.companyTasks]) {
    testWidgets('$section 展开列表打开任务详情时，详情是最上层路由且返回保留列表', (
      WidgetTester tester,
    ) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      final tasks = [
        for (var i = 1; i <= 12; i++)
          testTask('t$i', dueAt: DateTime(2030, 10, 24)),
      ];
      final repository = _HomeRepository(tasks);
      final fakeDetail = FakeTaskDetailRepository(
        view: buildView(
          id: 't8',
          name: '真实详情 t8',
          detail: '详情正文来自注入的 FakeTaskDetailRepository。',
        ),
      );
      final baseSources = FieldDataSources.fromApi(_NoCallFieldApi());
      final sources = FieldDataSources(
        homeRepository: baseSources.homeRepository,
        taskOverviewRepository: baseSources.taskOverviewRepository,
        calendarRepository: baseSources.calendarRepository,
        journalRepository: baseSources.journalRepository,
        personalTopTasksRepository: baseSources.personalTopTasksRepository,
        taskDetailRepository: fakeDetail,
        assigneeDirectory: FakeAssigneeDirectory(),
        aiRepository: baseSources.aiRepository,
        profileRepository: baseSources.profileRepository,
        annotationRepository: baseSources.annotationRepository,
      );
      final dependencies = FieldPageDependencies(dataSources: sources);
      final harness = FieldNavigationHarness(
        pageFor: (BuildContext context, String path) {
          if (path == FieldRoutes.home) {
            return FieldPageDependenciesScope(
              dependencies: dependencies,
              child: FieldHomePage(
                repository: repository,
                clock: TestHomeClock(DateTime(2026, 10, 22)),
              ),
            );
          }
          if (path.startsWith('/task/')) {
            return FieldTaskDetailPage(taskId: path.split('/').last);
          }
          return const SizedBox.shrink();
        },
      );
      addTearDown(harness.dispose);

      await harness.pump(tester, nestedRouter: true);
      final cell = find.byKey(HomeSectionCard.keyFor(section));
      expect(cell.hitTestable(), findsOneWidget);
      final NavigatorState branchNavigator = Navigator.of(tester.element(cell));
      await tester.tap(cell);
      await harness.settle(tester);
      expect(find.byType(HomeExpandedPage), findsOneWidget);
      final NavigatorState expandedNavigator = Navigator.of(
        tester.element(find.byType(HomeExpandedPage)),
      );
      expect(
        expandedNavigator,
        isNot(same(branchNavigator)),
        reason: '展开页 push 到根 Navigator，首页仍在分支 Navigator',
      );
      expect(
        FieldPageDependencies.of(tester.element(find.byType(HomeExpandedPage)))
            .dataSources
            ?.taskDetailRepository,
        same(fakeDetail),
      );

      final list = find
          .descendant(
            of: find.byType(HomeExpandedPage),
            matching: find.byType(Scrollable),
          )
          .first;
      await tester.scrollUntilVisible(
        find.text('任务 t8'),
        100,
        scrollable: list,
      );
      await harness.settle(tester);
      final offset = tester.state<ScrollableState>(list).position.pixels;

      await tester.tap(find.text('任务 t8').last);
      await harness.settle(tester, frames: 12);

      // 真实路由树断言：详情必须是当前最上层路由；只断言回调/路由被触发会漏掉
      // “详情被不透明展开页视觉覆盖”的层级错误。
      final detail = find.byType(FieldTaskDetailPage);
      expect(
        find.byType(FieldTaskDetailPage, skipOffstage: false),
        findsOneWidget,
      );
      expect(detail, findsOneWidget);
      expect(
        ModalRoute.of(tester.element(detail))?.isCurrent,
        isTrue,
        reason: '详情必须压在展开列表之上，不能停留在展开页下面',
      );
      final NavigatorState detailNavigator = Navigator.of(
        tester.element(detail),
      );
      expect(
        detailNavigator,
        same(expandedNavigator),
        reason: '详情与展开页同在根 Navigator，首页分支层级不参与详情路由',
      );
      expect(detailNavigator, isNot(same(branchNavigator)));
      // 依赖必须从展开页路由重放给详情页；否则这里会走 Unavailable
      // 仓库，显示不可用页而不是注入的真实 FakeTaskDetailRepository 数据。
      expect(fakeDetail.loadCount, 1);
      expect(
        FieldPageDependencies.of(tester.element(detail))
            .dataSources
            ?.taskDetailRepository,
        same(fakeDetail),
      );
      expect(find.text('真实详情 t8'), findsOneWidget);
      expect(find.text('详情正文来自注入的 FakeTaskDetailRepository。'), findsOneWidget);

      Navigator.of(tester.element(detail)).pop();
      await harness.settle(tester);
      expect(find.byType(HomeExpandedPage).hitTestable(), findsOneWidget);
      expect(
        tester.state<ScrollableState>(list).position.pixels,
        closeTo(offset, 0.5),
      );

      Navigator.of(tester.element(find.byType(HomeExpandedPage))).pop();
      await harness.settle(tester);
      expect(find.byType(HomeExpandedPage), findsNothing);
      expect(cell.hitTestable(), findsOneWidget);
    });
  }

  testWidgets('公司任务长标题进入详情后保留完整原文', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final String longText = '公司重要事项的完整长标题，用于检查详情页不会改写或截断原文。' * 4;
    final _HomeRepository repository = _HomeRepository(<HomeTaskSummary>[
      HomeTaskSummary(
        id: 'long-task',
        title: longText,
        status: TaskStatus.ongoing,
        dueAt: DateTime(2030, 1, 1),
      ),
    ]);
    final FakeTaskDetailRepository fakeDetail = FakeTaskDetailRepository(
      view: buildView(id: 'long-task', name: longText, detail: longText),
    );
    final FieldDataSources baseSources = FieldDataSources.fromApi(
      _NoCallFieldApi(),
    );
    final FieldDataSources sources = FieldDataSources(
      homeRepository: baseSources.homeRepository,
      taskOverviewRepository: baseSources.taskOverviewRepository,
      calendarRepository: baseSources.calendarRepository,
      journalRepository: baseSources.journalRepository,
      personalTopTasksRepository: baseSources.personalTopTasksRepository,
      taskDetailRepository: fakeDetail,
      assigneeDirectory: FakeAssigneeDirectory(),
      aiRepository: baseSources.aiRepository,
      profileRepository: baseSources.profileRepository,
      annotationRepository: baseSources.annotationRepository,
    );
    final FieldPageDependencies dependencies = FieldPageDependencies(
      dataSources: sources,
    );
    final FieldNavigationHarness harness = FieldNavigationHarness(
      pageFor: (BuildContext context, String path) {
        if (path == FieldRoutes.home) {
          return FieldPageDependenciesScope(
            dependencies: dependencies,
            child: FieldHomePage(
              repository: repository,
              clock: TestHomeClock(DateTime(2026, 10, 22)),
            ),
          );
        }
        if (path.startsWith('/task/')) {
          return FieldTaskDetailPage(taskId: path.split('/').last);
        }
        return const SizedBox.shrink();
      },
    );
    addTearDown(harness.dispose);

    await harness.pump(tester, nestedRouter: true);
    await tester.tap(
      find.byKey(HomeSectionCard.keyFor(HomeSectionId.companyTasks)),
    );
    await harness.settle(tester);
    expect(find.byType(HomeExpandedPage), findsOneWidget);

    await tester.tap(find.text(longText).last);
    await harness.settle(tester, frames: 12);
    final Finder detail = find.byType(FieldTaskDetailPage);
    expect(detail, findsOneWidget);
    expect(
      find.descendant(of: detail, matching: find.text(longText)),
      findsWidgets,
      reason: '详情必须显示同一任务摘要的原标题，不截断或改写',
    );
    expect(
      find.descendant(of: detail, matching: find.text('进行中')),
      findsWidgets,
      reason: '详情保留真实状态文字，不只显示摘要图标',
    );
    expect(fakeDetail.loadCount, 1);

    Navigator.of(tester.element(detail)).pop();
    await harness.settle(tester, frames: 12);
    expect(find.byType(HomeExpandedPage), findsOneWidget);
  });

  // 已知 lib 阻塞：详情 pop 后 HomeExpandedPage._task 立刻 retry，但此时
  // FieldPageFrame 的可见性回调尚未把 controller 设回可见，retry 直接返回，
  // 列表不会重读。当前断言保持旧行为，待 lib 修复后应通过。
  testWidgets('homeExpanded_detailReturn_removedTaskNotShown', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    for (final section in <HomeSectionId>[HomeSectionId.companyTasks]) {
      final tasks = [
        for (var i = 1; i <= 12; i++)
          testTask('t$i', dueAt: DateTime(2030, 10, 24)),
      ];
      final repository = _HomeRepository(tasks);
      final fakeDetail = FakeTaskDetailRepository(
        view: buildView(
          id: 't8',
          name: '真实详情 t8',
          detail: '详情正文来自注入的 FakeTaskDetailRepository。',
        ),
      );
      final baseSources = FieldDataSources.fromApi(_NoCallFieldApi());
      final sources = FieldDataSources(
        homeRepository: baseSources.homeRepository,
        taskOverviewRepository: baseSources.taskOverviewRepository,
        calendarRepository: baseSources.calendarRepository,
        journalRepository: baseSources.journalRepository,
        personalTopTasksRepository: baseSources.personalTopTasksRepository,
        taskDetailRepository: fakeDetail,
        assigneeDirectory: FakeAssigneeDirectory(),
        aiRepository: baseSources.aiRepository,
        profileRepository: baseSources.profileRepository,
        annotationRepository: baseSources.annotationRepository,
      );
      final dependencies = FieldPageDependencies(dataSources: sources);
      final harness = FieldNavigationHarness(
        pageFor: (BuildContext context, String path) {
          if (path == FieldRoutes.home) {
            return FieldPageDependenciesScope(
              dependencies: dependencies,
              child: FieldHomePage(
                repository: repository,
                clock: TestHomeClock(DateTime(2026, 10, 22)),
              ),
            );
          }
          if (path.startsWith('/task/')) {
            return FieldTaskDetailPage(taskId: path.split('/').last);
          }
          return const SizedBox.shrink();
        },
      );
      addTearDown(harness.dispose);

      await harness.pump(tester, nestedRouter: true);
      final cell = find.byKey(HomeSectionCard.keyFor(section));
      await tester.tap(cell);
      await harness.settle(tester);
      expect(find.byType(HomeExpandedPage), findsOneWidget);

      final list = find
          .descendant(
            of: find.byType(HomeExpandedPage),
            matching: find.byType(Scrollable),
          )
          .first;
      await tester.scrollUntilVisible(
        find.text('任务 t8'),
        100,
        scrollable: list,
      );
      await harness.settle(tester);
      final before = tester.state<ScrollableState>(list).position.pixels;

      await tester.tap(find.text('任务 t8').last);
      await harness.settle(tester, frames: 12);
      expect(find.byType(FieldTaskDetailPage), findsOneWidget);

      // 真实后台源在详情期间移除了该任务（权限撤销的替身）；返回时
      // HomeExpandedPage._task 必须重新读取，而不是保留旧 item。
      repository.tasks.removeWhere((task) => task.id == 't8');

      Navigator.of(tester.element(find.byType(FieldTaskDetailPage))).pop();
      await tester.pumpAndSettle();
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.byType(HomeExpandedPage), findsOneWidget);
      expect(find.text('任务 t8'), findsNothing);

      final position = tester.state<ScrollableState>(list).position;
      expect(
        position.pixels,
        lessThanOrEqualTo(position.maxScrollExtent + 0.5),
        reason: '任务移除后滚动位置必须被合法夹取，不能停在越界 offset',
      );
      expect(position.pixels, lessThanOrEqualTo(before + 0.5));

      Navigator.of(tester.element(find.byType(HomeExpandedPage))).pop();
      await harness.settle(tester);
      expect(find.byType(HomeExpandedPage), findsNothing);
      expect(find.text('任务 t8'), findsNothing);
    }
  });

  // 已知 lib 行为差异：有旧数据时 _HomeSlot._fail(hasOld: true) 会保留旧
  // items 并标记 refreshFailed；旧首页要求 403 清空旧 items。当前断言保持
  // 旧行为，待 lib 修复后再启用。
  testWidgets('homeExpanded_detailReturn_deniedClearsOldItems', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final tasks = [
      for (var i = 1; i <= 12; i++)
        testTask('t$i', dueAt: DateTime(2030, 10, 24)),
    ];
    final repository = _HomeRepository(tasks);
    final fakeDetail = FakeTaskDetailRepository(
      view: buildView(id: 't8', name: '真实详情 t8'),
    );
    final baseSources = FieldDataSources.fromApi(_NoCallFieldApi());
    final sources = FieldDataSources(
      homeRepository: baseSources.homeRepository,
      taskOverviewRepository: baseSources.taskOverviewRepository,
      calendarRepository: baseSources.calendarRepository,
      journalRepository: baseSources.journalRepository,
      personalTopTasksRepository: baseSources.personalTopTasksRepository,
      taskDetailRepository: fakeDetail,
      assigneeDirectory: FakeAssigneeDirectory(),
      aiRepository: baseSources.aiRepository,
      profileRepository: baseSources.profileRepository,
      annotationRepository: baseSources.annotationRepository,
    );
    final dependencies = FieldPageDependencies(dataSources: sources);
    final harness = FieldNavigationHarness(
      pageFor: (BuildContext context, String path) {
        if (path == FieldRoutes.home) {
          return FieldPageDependenciesScope(
            dependencies: dependencies,
            child: FieldHomePage(
              repository: repository,
              clock: TestHomeClock(DateTime(2026, 10, 22)),
            ),
          );
        }
        if (path.startsWith('/task/')) {
          return FieldTaskDetailPage(taskId: path.split('/').last);
        }
        return const SizedBox.shrink();
      },
    );
    addTearDown(harness.dispose);

    await harness.pump(tester, nestedRouter: true);
    await tester.tap(
      find.byKey(HomeSectionCard.keyFor(HomeSectionId.companyTasks)),
    );
    await harness.settle(tester);
    final list = find
        .descendant(
          of: find.byType(HomeExpandedPage),
          matching: find.byType(Scrollable),
        )
        .first;
    await tester.scrollUntilVisible(find.text('任务 t8'), 100, scrollable: list);
    await harness.settle(tester);
    await tester.tap(find.text('任务 t8').last);
    await harness.settle(tester, frames: 12);
    expect(find.byType(FieldTaskDetailPage), findsOneWidget);

    // 详情期间权限被撤销：返回列表的刷新结果为 denied，不能保留旧 items。
    repository.denied = true;
    Navigator.of(tester.element(find.byType(FieldTaskDetailPage))).pop();
    await harness.settle(tester, frames: 24);
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.byType(HomeExpandedPage), findsOneWidget);
    expect(find.text('任务 t8'), findsNothing);
    expect(find.text('没有访问权限'), findsOneWidget);
    expect(find.text('本次刷新失败，以下为上次读取的内容。'), findsNothing);
  });

  testWidgets('homeExpanded_sessionInvalidated_detailHidden', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final auth = FakeAuthRepository(
      session: fakeSession(
        token: 'token-a',
        user: fakeUser(id: 'A', username: 'alice', displayName: 'Alice'),
      ),
    );
    final runtime = await FieldAuthHarness.signedInRuntime(repository: auth);
    addTearDown(runtime.dispose);

    final tasks = [
      for (var i = 1; i <= 12; i++)
        testTask('t$i', dueAt: DateTime(2030, 10, 24)),
    ];
    final repository = _HomeRepository(tasks);
    final fakeDetail = FakeTaskDetailRepository(
      view: buildView(id: 't8', name: '私有详情 t8', detail: '旧账号的私有正文。'),
    );
    final baseSources = FieldDataSources.fromApi(_NoCallFieldApi());
    final sources = FieldDataSources(
      homeRepository: baseSources.homeRepository,
      taskOverviewRepository: baseSources.taskOverviewRepository,
      calendarRepository: baseSources.calendarRepository,
      journalRepository: baseSources.journalRepository,
      personalTopTasksRepository: baseSources.personalTopTasksRepository,
      taskDetailRepository: fakeDetail,
      assigneeDirectory: FakeAssigneeDirectory(),
      aiRepository: baseSources.aiRepository,
      profileRepository: baseSources.profileRepository,
      annotationRepository: baseSources.annotationRepository,
    );
    final dependencies = FieldPageDependencies(
      sessionController: runtime.session,
      dataSources: sources,
    );
    final harness = FieldNavigationHarness(
      pageFor: (BuildContext context, String path) {
        if (path == FieldRoutes.home) {
          return FieldHomePage(
            repository: repository,
            clock: TestHomeClock(DateTime(2026, 10, 22)),
          );
        }
        if (path.startsWith('/task/')) {
          return FieldTaskDetailPage(taskId: path.split('/').last);
        }
        return const SizedBox.shrink();
      },
    );
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox.shrink());
      harness.router.dispose();
    });

    // 与 FieldApp.home 同构：SessionGate 包住 Router，而原生根 Navigator 上
    // 的展开页/详情页在 SessionGate 之外。会话失效时，这两层 route 必须
    // 自己保留同一会话门，不能继续露出旧私有内容。
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: FieldPageDependenciesScope(
          dependencies: dependencies,
          child: SessionGate(
            controller: runtime.session,
            child: Router.withConfig(config: harness.router),
          ),
        ),
      ),
    );
    await harness.settle(tester);

    final cell = find.byKey(HomeSectionCard.keyFor(HomeSectionId.companyTasks));
    await tester.tap(cell);
    await harness.settle(tester);
    await tester.scrollUntilVisible(
      find.text('任务 t8'),
      100,
      scrollable: find
          .descendant(
            of: find.byType(HomeExpandedPage),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await harness.settle(tester);
    await tester.tap(find.text('任务 t8').last);
    await harness.settle(tester, frames: 12);

    expect(find.text('私有详情 t8'), findsOneWidget);
    expect(find.text('旧账号的私有正文。'), findsOneWidget);
    expect(await runtime.session.logout(), isTrue);
    await harness.settle(tester, frames: 12);

    expect(
      find.text('私有详情 t8'),
      findsNothing,
      reason: '会话清空后外层原生详情 route 不能再呈现旧账号私有标题',
    );
    expect(find.text('旧账号的私有正文。'), findsNothing);
    expect(find.byType(FieldTaskDetailPage), findsNothing);
    expect(find.byType(HomeExpandedPage), findsNothing);

    // A 退出后 B 重新登录：旧 A 的原生 route 不能重新复活并显示 A 的私有内容。
    auth.session = fakeSession(
      token: 'token-b',
      user: fakeUser(id: 'B', username: 'bob', displayName: 'Bob'),
    );
    final outcome = await runtime.session.login(
      username: 'bob',
      password: 'secret',
    );
    expect(outcome, isA<AuthLoginSucceeded>());
    await harness.settle(tester, frames: 12);
    expect(runtime.session.state.session?.user.id, 'B');
    expect(find.byType(FieldTaskDetailPage), findsNothing);
    expect(find.byType(HomeExpandedPage), findsNothing);
    expect(find.text('私有详情 t8'), findsNothing);
    expect(find.text('旧账号的私有正文。'), findsNothing);
  });
}
