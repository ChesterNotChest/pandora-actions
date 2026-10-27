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
import 'package:pandora_actions/field/navigation/journal_face.dart';
import 'package:pandora_actions/field/pages/field_ai_page.dart';
import 'package:pandora_actions/field/pages/field_calendar_page.dart';
import 'package:pandora_actions/field/pages/field_home_page.dart';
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
/// * 日志入口两个面：按路由连栏带面一起切过去，地址栏与呈现一致，草稿可恢复；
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

  group('日志入口两个面：入口在视图页眉、面状态随之切换', () {
    testWidgets('从视图页眉进入另一面：切栏改面，不换路由销毁宿主', (tester) async {
      await pumpFieldApp(tester);
      await tester.tap(find.text('日志').hitTestable().first);
      await pumpFrames(tester);

      expect(
        find.byType(FieldJournalPage, skipOffstage: false),
        findsOneWidget,
      );
      expect(
        find.byType(FieldPersonalTopTasksPage, skipOffstage: false),
        findsNothing,
        reason: '还没进去过的那一面不应构建',
      );

      await tester.tap(find.text('视图').hitTestable().first);
      await pumpFrames(tester);
      await tester.tap(find.byTooltip('个人十大任务'));
      await pumpFrames(tester);

      expect(
        find.byType(FieldPersonalTopTasksPage, skipOffstage: false),
        findsOneWidget,
      );
      expect(shell(tester).activeBranch, FieldBranch.journal);
      expect(shell(tester).activeJournalFace, JournalFace.personalTopTasks);
      expect(
        router(tester).state.uri.path,
        FieldRoutes.journal,
        reason: '入口只切栏与面，不换路由；同一宿主里的两面因此都保活',
      );
    });

    testWidgets('切到另一面再切回：未保存草稿仍在', (tester) async {
      // 草稿恢复走的是页面自己的数据端口 + 草稿保存点：这里给真实页面注入
      // 替身，让它能进入可编辑状态并真正写出一份未保存草稿。
      final InMemoryJournalDraftStore draftStore = InMemoryJournalDraftStore();
      final FakeJournalRepository repository = FakeJournalRepository(
        todayEntry: sampleEntry(body: '已有正文'),
      );
      await pumpFieldApp(
        tester,
        slots: FieldPageSlots(
          journal: (FieldPageContext context) =>
              JournalEditorPage(repository: repository, draftStore: draftStore),
        ),
      );
      await tester.tap(find.text('日志').hitTestable().first);
      await pumpFrames(tester);

      await tester.enterText(
        find.byKey(const Key('journal-body-field')),
        '入口切换前的草稿',
      );
      await pumpFrames(tester);

      await tester.tap(find.text('视图').hitTestable().first);
      await pumpFrames(tester);
      await tester.tap(find.byTooltip('个人十大任务'));
      await pumpFrames(tester);
      expect(
        find.byType(FieldPersonalTopTasksPage, skipOffstage: false),
        findsOneWidget,
      );

      // 十大任务面仍保留一条回到日志的页眉动作。
      await tester.tap(find.byTooltip('切换到日志'));
      await pumpFrames(tester);

      expect(shell(tester).activeJournalFace, JournalFace.journal);
      expect(
        find.text('入口切换前的草稿'),
        findsOneWidget,
        reason: '未保存草稿由草稿保存点恢复，不因切换丢失',
      );
    });

    testWidgets('十大任务编辑名单与顺序后切日志、跨栏、进详情返回，草稿都还在', (tester) async {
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
          personalTopTasks: (FieldPageContext context) =>
              FieldPersonalTopTasksPage(repository: repository),
        ),
      );

      // 真实路由：视图页眉 -> 日志栏个人十大任务面。
      await tester.tap(find.text('视图').hitTestable().first);
      await pumpFrames(tester);
      await tester.tap(find.byTooltip('个人十大任务'));
      await pumpFrames(tester);
      expect(shell(tester).activeJournalFace, JournalFace.personalTopTasks);
      expect(find.text('已选 3/10'), findsOneWidget);

      // 编辑：移出 t1，并把 t2 拖到 t3 之后，形成未保存草稿。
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

      // 编辑 -> 日志：只改面，不销毁十大任务页。
      await tester.tap(find.byTooltip('切换到日志'));
      await pumpFrames(tester);
      expect(shell(tester).activeJournalFace, JournalFace.journal);
      expect(
        find.byKey(
          const Key('personal-top-tasks-item-t2'),
          skipOffstage: false,
        ),
        findsOneWidget,
        reason: '十大任务页仍在同一宿主里保活',
      );

      // 日志 -> 视图页眉 -> 十大任务：草稿与顺序原样恢复。
      await tester.tap(find.text('视图').hitTestable().first);
      await pumpFrames(tester);
      await tester.tap(find.byTooltip('个人十大任务'));
      await pumpFrames(tester);
      expect(shell(tester).activeJournalFace, JournalFace.personalTopTasks);
      expect(visibleOrder(tester, <String>['t2', 't3']), <String>['t3', 't2']);
      expect(find.byKey(const Key('personal-top-tasks-item-t1')), findsNothing);
      expect(
        find.byKey(const Key('personal-top-tasks-unsaved-hint')),
        findsOneWidget,
      );

      // 跨底部 tab 再回来，仍是同一份编辑状态。
      await tester.tap(find.text('我的').hitTestable().first);
      await pumpFrames(tester);
      await tester.tap(find.text('日志').hitTestable().first);
      await pumpFrames(tester);
      expect(shell(tester).activeJournalFace, JournalFace.personalTopTasks);
      expect(visibleOrder(tester, <String>['t2', 't3']), <String>['t3', 't2']);

      // 进任务详情再返回：详情是根 Navigator overlay，不得重置草稿。
      router(tester).push(FieldRoutes.taskDetailPath('t2'));
      await pumpFrames(tester);
      expect(
        find.byTooltip(RegExp(r'^切换到(个人十大任务|日志)$')),
        findsNothing,
        reason: '详情不是日志面根，不呈现切换动作',
      );
      router(tester).pop();
      await pumpFrames(tester);
      expect(shell(tester).activeJournalFace, JournalFace.personalTopTasks);
      expect(visibleOrder(tester, <String>['t2', 't3']), <String>['t3', 't2']);
      expect(
        find.byKey(const Key('personal-top-tasks-unsaved-hint')),
        findsOneWidget,
      );
    });
  });

  group('详情压在外壳之上（根 Navigator）', () {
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

    testWidgets('任务详情压在外壳之上，返回后来源栏与日志面原样保留', (tester) async {
      await pumpFieldApp(tester);

      await tester.tap(find.text('视图').hitTestable().first);
      await pumpFrames(tester);
      await tester.tap(find.byTooltip('个人十大任务'));
      await pumpFrames(tester);
      expect(shell(tester).activeJournalFace, JournalFace.personalTopTasks);

      // push（不是 go）：外壳与五个栏的 Navigator 都留在下面。
      router(tester).push(FieldRoutes.taskDetailPath('t-1'));
      await pumpFrames(tester);

      expect(shellFinder(), findsOneWidget, reason: '详情只压在外壳之上，不得把外壳与各栏一起换掉');
      expect(shell(tester).activeBranch, FieldBranch.journal);
      expect(shell(tester).activeJournalFace, JournalFace.personalTopTasks);
      expect(
        find.byTooltip(RegExp(r'^切换到(个人十大任务|日志)$')),
        findsNothing,
        reason: '当前位置是详情，不是日志面根',
      );

      router(tester).pop();
      await pumpFrames(tester);

      expect(shell(tester).activeBranch, FieldBranch.journal);
      expect(
        shell(tester).activeJournalFace,
        JournalFace.personalTopTasks,
        reason: '返回后应仍在离开前的那一面',
      );
      expect(find.byTooltip('切换到日志'), findsOneWidget);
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
        '主页': FieldBranch.home,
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
      expect(find.text('主页'), findsOneWidget);
      expect(find.text('视图'), findsOneWidget);
      expect(find.text('日志'), findsOneWidget);
      expect(find.text('AI 分析'), findsOneWidget);
      expect(find.text('我的'), findsOneWidget);
      expect(find.text('员工'), findsNothing, reason: '目标员工视图不是第六个底栏');
    });
  });
}
