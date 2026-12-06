import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:pandora_actions/core/auth/auth.dart';
import 'package:pandora_actions/core/errors/app_failure.dart';
import 'package:pandora_actions/core/runtime/runtime_scope.dart';
import 'package:pandora_actions/field/features/journal/domain/journal_draft_store.dart';
import 'package:pandora_actions/field/features/personal_top_tasks/personal_top_tasks_models.dart';
import 'package:pandora_actions/field/navigation/field_branch.dart';
import 'package:pandora_actions/field/navigation/field_page_slots.dart';
import 'package:pandora_actions/field/navigation/field_routes.dart';
import 'package:pandora_actions/field/navigation/field_shell.dart';
import 'package:pandora_actions/field/pages/field_ai_page.dart';
import 'package:pandora_actions/field/pages/field_calendar_page.dart';
import 'package:pandora_actions/field/pages/field_home_page.dart';
import 'package:pandora_actions/field/features/home/home_greeting_header.dart';
import 'package:pandora_actions/field/pages/field_journal_page.dart';
import 'package:pandora_actions/field/pages/field_personal_top_tasks_page.dart';
import 'package:pandora_actions/field/pages/field_profile_page.dart';

import '../journal/support/journal_test_support.dart'
    show FakeJournalRepository, sampleEntry;
import '../personal_top_tasks/fake_personal_top_tasks_repository.dart';
import '../personal_top_tasks/page_test_harness.dart'
    show enterEditMode, settleDrop, visibleOrder;
import 'support/field_auth_harness.dart';

/// 用**生产页面**（默认槽位）验证外壳对外承诺的集成行为。
///
/// 这里的断言都是别的 owner 已经依赖的：
/// * 每栏独立 Navigator：页面只挂一份、切栏不重建、未访问不构建；
/// * 个人十大任务归视图栏：入口在视图页眉、底部仍选视图、返回与系统返回
///   落回 `/calendar`、日历与未保存草稿都保活；
/// * 详情/只读全文压在外壳之上（根 Navigator），返回后来源栏原位；
/// * 未登录一律停在登录页（没有「无会话即进工作区」的路径）。
void main() {
  Future<RuntimeHandle> pumpFieldApp(
    WidgetTester tester, {
    FieldPageSlots? slots,
  }) async {
    final runtime = await FieldAuthHarness.signedInRuntime();
    addTearDown(runtime.dispose);
    await tester.pumpWidget(FieldAuthHarness.app(runtime, slots: slots));
    await pumpFrames(tester);
    return runtime;
  }

  /// `skipOffstage: false`：详情压在外壳之上时外壳仍在树里（保活），
  /// 断言外壳状态必须能看到它。
  Finder shellFinder() => find.byType(FieldShell, skipOffstage: false);

  FieldShellState shell(WidgetTester tester) =>
      tester.state<FieldShellState>(shellFinder());

  GoRouter router(WidgetTester tester) =>
      GoRouter.of(tester.element(shellFinder()));

  Future<void> enterPersonalTopTasks(WidgetTester tester) async {
    await tester.tap(find.text('视图').hitTestable().first);
    await pumpFrames(tester);
    await tester.tap(find.byTooltip('个人十大任务'));
    await pumpFrames(tester);
  }

  group('会话门（不得绕过）', () {
    testWidgets('未登录启动停在登录页，不构建任何工作区页面', (tester) async {
      final runtime = await FieldAuthHarness.signedOutRuntime();
      addTearDown(runtime.dispose);

      await tester.pumpWidget(FieldAuthHarness.app(runtime));
      await pumpFrames(tester);

      expect(find.byType(SharedLoginPage), findsOneWidget);
      expect(shellFinder(), findsNothing);
      expect(find.byType(FieldProfilePage, skipOffstage: false), findsNothing);
    });

    testWidgets('会话失效后守卫把受保护位置送回登录页，工作区不残留', (tester) async {
      final runtime = await FieldAuthHarness.signedInRuntime();
      addTearDown(runtime.dispose);

      await tester.pumpWidget(FieldAuthHarness.app(runtime));
      await pumpFrames(tester);

      // 已登录时确实能到受保护位置（`/profile` 就是深链目标）。
      router(tester).go(FieldRoutes.profile);
      await pumpFrames(tester);
      expect(
        find.byType(FieldProfilePage, skipOffstage: false),
        findsOneWidget,
      );

      // 凭据失效（服务端 401）：守卫必须重判，把受保护位置送回登录页。
      await runtime.session.handleFailure(
        AppFailure.unauthorized(message: '登录状态已失效，请重新登录。'),
      );
      await pumpFrames(tester);

      expect(find.byType(SharedLoginPage), findsOneWidget);
      expect(find.byType(FieldProfilePage, skipOffstage: false), findsNothing);
      expect(shellFinder(), findsNothing);
    });

    testWidgets('登录成功后才进入工作区，退出后回到登录页', (tester) async {
      final runtime = await FieldAuthHarness.signedInRuntime();
      addTearDown(runtime.dispose);

      await tester.pumpWidget(FieldAuthHarness.app(runtime));
      await pumpFrames(tester);
      expect(shellFinder(), findsOneWidget);

      await runtime.session.logout();
      await pumpFrames(tester);

      expect(find.byType(SharedLoginPage), findsOneWidget);
      expect(shellFinder(), findsNothing);
    });
  });

  group('每栏独立 Navigator：不克隆、不重建', () {
    testWidgets('切栏不会把当前页克隆到其它栏', (tester) async {
      await pumpFieldApp(tester);

      expect(find.byType(FieldHomePage, skipOffstage: false), findsOneWidget);

      await tester.tap(find.text('视图').hitTestable().first);
      await pumpFrames(tester);

      expect(
        find.byType(FieldHomePage, skipOffstage: false),
        findsOneWidget,
        reason: '保活的主页仍应恰好一份，绝不能被复制到每个栏',
      );
      expect(
        find.byType(FieldCalendarPage, skipOffstage: false),
        findsOneWidget,
      );
    });

    testWidgets('切走再切回，栏内页面仍是同一个 State（真保活）', (tester) async {
      await pumpFieldApp(tester);

      await tester.tap(find.text('视图').hitTestable().first);
      await pumpFrames(tester);
      final calendarState = tester.state(find.byType(FieldCalendarPage));

      await tester.tap(find.text('我的').hitTestable().first);
      await pumpFrames(tester);
      await tester.tap(find.text('视图').hitTestable().first);
      await pumpFrames(tester);

      expect(
        tester.state(find.byType(FieldCalendarPage)),
        same(calendarState),
        reason: '每栏独立 Navigator 必须保留该栏页面的 State（日期、视图、列表位置）',
      );
    });

    testWidgets('未访问过的栏不构建页面', (tester) async {
      await pumpFieldApp(tester);

      for (final Type page in <Type>[
        FieldCalendarPage,
        FieldJournalPage,
        FieldAiPage,
        FieldProfilePage,
      ]) {
        expect(
          find.byType(page, skipOffstage: false),
          findsNothing,
          reason: '$page 从未被访问，不应构建，也就不可能发请求',
        );
      }
    });
  });

  group('个人十大任务：视图栏入口、返回与保活', () {
    testWidgets('从视图页眉进入后底部仍选视图，地址是视图栏子路由', (tester) async {
      await pumpFieldApp(tester);
      await tester.tap(find.text('视图').hitTestable().first);
      await pumpFrames(tester);
      final calendarState = tester.state<State<FieldCalendarPage>>(
        find.byType(FieldCalendarPage),
      );

      await tester.tap(find.byTooltip('个人十大任务'));
      await pumpFrames(tester);

      expect(find.byType(FieldPersonalTopTasksPage), findsOneWidget);
      expect(shell(tester).activeBranch, FieldBranch.calendar);
      expect(
        router(tester).state.uri.path,
        FieldRoutes.calendarPersonalTopTasks,
      );
      expect(
        tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex,
        1,
      );
      expect(
        tester.state<State<FieldCalendarPage>>(
          find.byType(FieldCalendarPage, skipOffstage: false),
        ),
        same(calendarState),
        reason: '日历在视图栏保活宿主里，不应因进入十大任务而重建',
      );
    });

    testWidgets('页眉返回视图：回到 /calendar 且日历仍是同一份 State', (tester) async {
      await pumpFieldApp(tester);
      await tester.tap(find.text('视图').hitTestable().first);
      await pumpFrames(tester);
      final calendarState = tester.state<State<FieldCalendarPage>>(
        find.byType(FieldCalendarPage),
      );

      await tester.tap(find.byTooltip('个人十大任务'));
      await pumpFrames(tester);
      expect(find.byTooltip('返回视图'), findsOneWidget);

      await tester.tap(find.byTooltip('返回视图'));
      await pumpFrames(tester);

      expect(router(tester).state.uri.path, FieldRoutes.calendar);
      expect(shell(tester).activeBranch, FieldBranch.calendar);
      expect(
        tester.state<State<FieldCalendarPage>>(find.byType(FieldCalendarPage)),
        same(calendarState),
      );
      expect(
        find.byType(FieldPersonalTopTasksPage, skipOffstage: false),
        findsOneWidget,
        reason: '返回视图不销毁十大任务页，草稿仍可恢复',
      );
    });

    testWidgets('返回视图后再进入：未保存名单与顺序草稿仍在', (tester) async {
      final FakePersonalTopTasksRepository repository =
          FakePersonalTopTasksRepository(
            saved: <PersonalTopTaskSummary>[
              ongoingTask('t1'),
              ongoingTask('t2'),
              ongoingTask('t3'),
            ],
            candidates: <PersonalTopTaskSummary>[
              ongoingTask('t1'),
              ongoingTask('t2'),
              ongoingTask('t3'),
            ],
          );
      await pumpFieldApp(
        tester,
        slots: FieldPageSlots(
          personalTopTasks: (context) =>
              FieldPersonalTopTasksPage(repository: repository),
        ),
      );

      await enterPersonalTopTasks(tester);
      expect(find.text('已选 3/10'), findsOneWidget);

      // 形成未保存草稿：移出 t1，并把 t2 拖到 t3 之后。
      await enterEditMode(tester);
      await tester.tap(find.byKey(const Key('personal-top-tasks-remove-t1')));
      await tester.pump();

      final Finder handle = find.byKey(
        const Key('personal-top-tasks-handle-t2'),
      );
      final Offset start = tester.getCenter(handle);
      final TestGesture gesture = await tester.startGesture(start);
      await tester.pump(const Duration(milliseconds: 700));
      await gesture.moveTo(start + const Offset(0, 180));
      await tester.pump();
      await gesture.up();
      await settleDrop(tester);

      expect(visibleOrder(tester, <String>['t2', 't3']), <String>['t3', 't2']);
      expect(
        find.byKey(const Key('personal-top-tasks-unsaved-hint')),
        findsOneWidget,
      );

      // 返回视图；页面隐藏但视图栏保活。
      await tester.tap(find.byTooltip('返回视图'));
      await pumpFrames(tester);
      expect(router(tester).state.uri.path, FieldRoutes.calendar);
      expect(
        find.byType(FieldPersonalTopTasksPage, skipOffstage: false),
        findsOneWidget,
      );

      // 视图 -> 日志 -> 视图：切回视图落在 /calendar，再次从页眉进入。
      await tester.tap(find.text('日志').hitTestable().first);
      await pumpFrames(tester);
      expect(find.byType(FieldJournalPage), findsOneWidget);
      await tester.tap(find.text('视图').hitTestable().first);
      await pumpFrames(tester);
      expect(router(tester).state.uri.path, FieldRoutes.calendar);
      await tester.tap(find.byTooltip('个人十大任务'));
      await pumpFrames(tester);

      expect(find.byType(FieldPersonalTopTasksPage), findsOneWidget);
      expect(visibleOrder(tester, <String>['t2', 't3']), <String>['t3', 't2']);
      expect(find.byKey(const Key('personal-top-tasks-item-t1')), findsNothing);
      expect(
        find.byKey(const Key('personal-top-tasks-unsaved-hint')),
        findsOneWidget,
      );
    });

    testWidgets('进入十大任务不会丢日志草稿', (tester) async {
      final InMemoryJournalDraftStore draftStore = InMemoryJournalDraftStore();
      final FakeJournalRepository repository = FakeJournalRepository(
        todayEntry: sampleEntry(
          body: '已有正文',
          createdAt: DateTime.now().toUtc(),
        ),
      );
      await pumpFieldApp(
        tester,
        slots: FieldPageSlots(
          journal: (context) =>
              JournalEditorPage(repository: repository, draftStore: draftStore),
        ),
      );

      await tester.tap(find.text('日志').hitTestable().first);
      await pumpFrames(tester);
      await tester.enterText(
        find.byKey(const Key('journal-body-field')),
        '进入十大任务前的日志草稿',
      );
      await pumpFrames(tester);

      await enterPersonalTopTasks(tester);
      expect(find.byType(FieldPersonalTopTasksPage), findsOneWidget);

      await tester.tap(find.text('日志').hitTestable().first);
      await pumpFrames(tester);

      expect(find.text('进入十大任务前的日志草稿'), findsOneWidget);
      expect(
        find.byType(JournalEditorPage, skipOffstage: false),
        findsOneWidget,
      );
    });

    testWidgets('任务详情从十大任务 push 后返回，仍在十大任务且草稿不丢', (tester) async {
      final FakePersonalTopTasksRepository repository =
          FakePersonalTopTasksRepository(
            saved: <PersonalTopTaskSummary>[ongoingTask('t1')],
            candidates: <PersonalTopTaskSummary>[ongoingTask('t1')],
          );
      await pumpFieldApp(
        tester,
        slots: FieldPageSlots(
          personalTopTasks: (context) =>
              FieldPersonalTopTasksPage(repository: repository),
          taskDetail: (context, id) =>
              Scaffold(body: Center(child: Text('任务详情 $id'))),
        ),
      );

      await enterPersonalTopTasks(tester);
      await enterEditMode(tester);
      await tester.tap(find.byKey(const Key('personal-top-tasks-remove-t1')));
      await tester.pump();
      expect(
        find.byKey(const Key('personal-top-tasks-unsaved-hint')),
        findsOneWidget,
      );

      router(tester).push(FieldRoutes.taskDetailPath('t1'));
      await pumpFrames(tester);
      expect(find.text('任务详情 t1'), findsOneWidget);
      expect(shell(tester).activeBranch, FieldBranch.calendar);
      expect(
        find.byTooltip('返回视图'),
        findsNothing,
        reason: '详情页不是十大任务路由，不显示返回视图动作',
      );

      router(tester).pop();
      await pumpFrames(tester);

      expect(
        router(tester).state.uri.path,
        FieldRoutes.calendarPersonalTopTasks,
      );
      expect(
        find.byKey(const Key('personal-top-tasks-unsaved-hint')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('personal-top-tasks-item-t1')),
        findsNothing,
        reason: '详情返回后仍是同一份未保存草稿，而不是服务端旧名单',
      );
    });

    testWidgets('旧日志深链兼容：重定向到视图栏并返回 /calendar', (tester) async {
      await pumpFieldApp(tester);

      router(tester).go(FieldRoutes.legacyJournalPersonalTopTasks);
      await pumpFrames(tester);

      expect(
        router(tester).state.uri.path,
        FieldRoutes.calendarPersonalTopTasks,
      );
      expect(shell(tester).activeBranch, FieldBranch.calendar);
      expect(find.byType(FieldPersonalTopTasksPage), findsOneWidget);
      expect(
        tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex,
        1,
      );

      await tester.tap(find.byTooltip('返回视图'));
      await pumpFrames(tester);

      expect(router(tester).state.uri.path, FieldRoutes.calendar);
      expect(find.byType(FieldCalendarPage), findsOneWidget);
    });

    testWidgets('系统返回：十大任务回原视图，选择列表先关闭并保留草稿', (tester) async {
      final FakePersonalTopTasksRepository repository =
          FakePersonalTopTasksRepository(
            saved: <PersonalTopTaskSummary>[
              ongoingTask('t1'),
              ongoingTask('t2'),
            ],
            candidates: <PersonalTopTaskSummary>[
              ongoingTask('t1'),
              ongoingTask('t2'),
            ],
          );
      await pumpFieldApp(
        tester,
        slots: FieldPageSlots(
          personalTopTasks: (context) =>
              FieldPersonalTopTasksPage(repository: repository),
        ),
      );

      await enterPersonalTopTasks(tester);
      expect(await tester.binding.handlePopRoute(), isTrue);
      await pumpFrames(tester);
      expect(router(tester).state.uri.path, FieldRoutes.calendar);
      expect(find.byType(FieldCalendarPage), findsOneWidget);

      // 再次进入，打开选择列表；系统返回应先关闭选择列表，不丢当前草稿。
      await tester.tap(find.byTooltip('个人十大任务'));
      await pumpFrames(tester);
      await enterEditMode(tester);
      await tester.tap(find.byKey(const Key('personal-top-tasks-remove-t1')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('personal-top-tasks-add')));
      await pumpFrames(tester);
      expect(find.text('选择任务'), findsOneWidget);

      expect(await tester.binding.handlePopRoute(), isTrue);
      await pumpFrames(tester);
      expect(find.text('选择任务'), findsNothing);
      expect(
        router(tester).state.uri.path,
        FieldRoutes.calendarPersonalTopTasks,
      );
      expect(
        find.byKey(const Key('personal-top-tasks-unsaved-hint')),
        findsOneWidget,
      );
    });

    testWidgets('日志页眉不含个人十大任务入口', (tester) async {
      await pumpFieldApp(tester);
      await tester.tap(find.text('日志').hitTestable().first);
      await pumpFrames(tester);

      expect(find.byTooltip('个人十大任务'), findsNothing, reason: '该入口只属于视图页眉');
      expect(find.byTooltip(RegExp(r'^切换到')), findsNothing);
    });
  });

  group('详情压在外壳之上（根 Navigator）', () {

    testWidgets('首页头像与本人 ID 进入我的栏', (tester) async {
      await pumpFieldApp(tester);
      expect(shell(tester).activeBranch, FieldBranch.home);

      final Finder entry = find.byKey(
        HomeGreetingHeader.profileEntryKey,
        skipOffstage: false,
      );
      expect(entry, findsOneWidget);
      await tester.tap(entry);
      await pumpFrames(tester);
      expect(shell(tester).activeBranch, FieldBranch.profile);
      expect(
        tester
            .widget<NavigationBar>(find.byType(NavigationBar))
            .destinations,
        hasLength(5),
      );

      await tester.tap(find.text('首页').hitTestable().first);
      await pumpFrames(tester);
      expect(find.textContaining('张三，'), findsOneWidget);
      await tester.tap(
        find.byKey(HomeGreetingHeader.idKey, skipOffstage: false),
      );
      await pumpFrames(tester);
      expect(shell(tester).activeBranch, FieldBranch.profile);
    });

    testWidgets('从「我的」进入分区子页后，「我的」栏仍被选中', (tester) async {
      await pumpFieldApp(tester);

      await tester.tap(find.text('我的').hitTestable().first);
      await pumpFrames(tester);
      expect(shell(tester).activeBranch, FieldBranch.profile);

      router(tester).go(FieldRoutes.profileEdit);
      await pumpFrames(tester);

      expect(shell(tester).activeBranch, FieldBranch.profile);
      expect(
        FieldRoutes.shellRoots.contains(router(tester).state.uri.path),
        isFalse,
        reason: '子页不是栏根，详情类返回逻辑据此选择落点',
      );
    });

    testWidgets('任务详情压在外壳之上，返回后来源栏与十大任务原样保留', (tester) async {
      await pumpFieldApp(tester);
      await enterPersonalTopTasks(tester);

      // push（不是 go）：外壳与五个栏的 Navigator 都留在下面。
      router(tester).push(FieldRoutes.taskDetailPath('t-1'));
      await pumpFrames(tester);

      expect(shellFinder(), findsOneWidget, reason: '详情只压在外壳之上，不得把外壳与各栏一起换掉');
      expect(shell(tester).activeBranch, FieldBranch.calendar);
      expect(find.byTooltip('返回视图'), findsNothing, reason: '当前位置是详情，不是十大任务路由');

      router(tester).pop();
      await pumpFrames(tester);

      expect(shell(tester).activeBranch, FieldBranch.calendar);
      expect(
        router(tester).state.uri.path,
        FieldRoutes.calendarPersonalTopTasks,
        reason: '返回后仍在离开前的十大任务路由',
      );
      expect(find.byTooltip('返回视图'), findsOneWidget);
    });

    testWidgets('任务详情返回后，来源栏页面仍是同一个 State', (tester) async {
      await pumpFieldApp(tester);

      await tester.tap(find.text('视图').hitTestable().first);
      await pumpFrames(tester);
      final calendarState = tester.state(find.byType(FieldCalendarPage));

      router(tester).push(FieldRoutes.taskDetailPath('t-1'));
      await pumpFrames(tester);
      router(tester).pop();
      await pumpFrames(tester);

      expect(
        tester.state(find.byType(FieldCalendarPage)),
        same(calendarState),
        reason: '详情是 overlay：返回后来源页不得重建，否则日期、视图与列表位置都会丢',
      );
      expect(shell(tester).activeBranch, FieldBranch.calendar);
    });

    testWidgets('未知位置不静默变白：落到 404 兜底而不是空页面', (tester) async {
      await pumpFieldApp(tester);

      router(tester).go('/does-not-exist');
      await pumpFrames(tester);

      expect(find.text('找不到该页面'), findsOneWidget);
    });
  });

  group('顶层页面可达性（生产路由）', () {
    testWidgets('五个栏根逐个可达，且都是真实页面', (tester) async {
      await pumpFieldApp(tester);

      for (final entry in <String, FieldBranch>{
        '首页': FieldBranch.home,
        '视图': FieldBranch.calendar,
        '日志': FieldBranch.journal,
        'AI 分析': FieldBranch.ai,
        '我的': FieldBranch.profile,
      }.entries) {
        await tester.tap(find.text(entry.key).hitTestable().first);
        await pumpFrames(tester);
        expect(shell(tester).activeBranch, entry.value);
        expect(FieldRoutes.shellRoots, contains(router(tester).state.uri.path));
      }
    });

    testWidgets('journalSubroutesDoNotAddSixthTab', (tester) async {
      await pumpFieldApp(tester);
      router(tester).go(FieldRoutes.journalHistory);
      await pumpFrames(tester);

      expect(shell(tester).activeBranch, FieldBranch.journal);
      final Finder nav = find.byType(NavigationBar);
      expect(nav, findsOneWidget);
      expect(tester.widget<NavigationBar>(nav).destinations, hasLength(5));
      expect(find.text('首页'), findsOneWidget);
      expect(find.text('视图'), findsOneWidget);
      expect(find.text('日志'), findsOneWidget);
      expect(find.text('AI 分析'), findsOneWidget);
      expect(find.text('我的'), findsOneWidget);
      expect(find.text('员工'), findsNothing, reason: '目标员工视图不是第六个底栏');
    });
  });

  // 返回键逐个审计：每一条压在外壳之上的路由都必须能被系统返回弹回来源栏，
  // 且外壳与底部导航仍在（不允许把外壳一起弹掉，也不允许返回无反应）。
  group('系统返回逐个审计', () {
    Future<void> expectSystemBackPopsTo(
      WidgetTester tester,
      String location, {
      required String expectedPath,
    }) async {
      router(tester).push(location);
      await pumpFrames(tester);
      expect(router(tester).state.uri.path, location);

      expect(
        await tester.binding.handlePopRoute(),
        isTrue,
        reason: '$location 的系统返回必须被处理，不能落到退出应用',
      );
      await pumpFrames(tester);

      expect(router(tester).state.uri.path, expectedPath);
      expect(shellFinder(), findsOneWidget);
      expect(find.byType(NavigationBar), findsOneWidget);
    }

    testWidgets('任务详情：系统返回回到来源栏', (tester) async {
      await pumpFieldApp(tester);
      await expectSystemBackPopsTo(
        tester,
        FieldRoutes.taskDetailPath('t1'),
        expectedPath: FieldRoutes.home,
      );
    });

    testWidgets('新建任务：系统返回走路由 owner 的返回动作', (tester) async {
      await pumpFieldApp(tester);
      await expectSystemBackPopsTo(
        tester,
        FieldRoutes.taskCreate,
        expectedPath: FieldRoutes.home,
      );
    });

    testWidgets('任务总表：系统返回回到来源栏', (tester) async {
      await pumpFieldApp(tester);
      await expectSystemBackPopsTo(
        tester,
        FieldRoutes.taskOverview,
        expectedPath: FieldRoutes.home,
      );
    });

    testWidgets('日志只读全文：系统返回回到来源栏', (tester) async {
      await pumpFieldApp(tester);
      await expectSystemBackPopsTo(
        tester,
        FieldRoutes.journalDetailPath('j1'),
        expectedPath: FieldRoutes.home,
      );
    });

    testWidgets('员工视图覆盖层：系统返回回到来源栏', (tester) async {
      await pumpFieldApp(tester);
      await expectSystemBackPopsTo(
        tester,
        FieldRoutes.personCalendarPath('p1'),
        expectedPath: FieldRoutes.home,
      );
    });
  });
}
