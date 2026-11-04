import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:pandora_actions/core/auth/auth.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';
import 'package:pandora_actions/field/field_app.dart';
import 'package:pandora_actions/field/features/home/home_grid.dart';
import 'package:pandora_actions/field/features/journal/ui/journal_read_page.dart';
import 'package:pandora_actions/field/features/profile/profile_section.dart';
import 'package:pandora_actions/field/navigation/field_branch.dart';
import 'package:pandora_actions/field/navigation/field_page_dependencies.dart';
import 'package:pandora_actions/field/navigation/field_page_router.dart';
import 'package:pandora_actions/field/navigation/field_page_slots.dart';
import 'package:pandora_actions/field/navigation/field_routes.dart';
import 'package:pandora_actions/field/navigation/field_shell.dart';
import 'package:pandora_actions/field/navigation/field_tabs.dart';
import 'package:pandora_actions/field/pages/field_ai_page.dart';
import 'package:pandora_actions/field/pages/field_calendar_page.dart';
import 'package:pandora_actions/field/pages/field_home_page.dart';
import 'package:pandora_actions/field/pages/field_journal_page.dart';
import 'package:pandora_actions/field/pages/field_personal_top_tasks_page.dart';
import 'package:pandora_actions/field/pages/field_profile_page.dart';
import 'package:pandora_actions/field/pages/field_task_detail_page.dart';

import 'support/field_auth_harness.dart';

/// 覆盖路由接线本身：每个页面路径命中**正确的**页面类；未知位置不被猜成页面。
void main() {
  const slots = FieldPageSlots();
  const deps = FieldPageDependencies.none;

  Widget? resolve(String location) => FieldPageRouter.resolve(
    location: location,
    slots: slots,
    dependencies: deps,
  );

  group('路由到页面的映射', () {
    test('五个栏根都命中真实页面类', () {
      expect(resolve(FieldRoutes.home), isA<FieldHomePage>());
      expect(resolve(FieldRoutes.calendar), isA<FieldCalendarPage>());
      expect(resolve(FieldRoutes.journal), isA<FieldJournalPage>());
      expect(resolve(FieldRoutes.ai), isA<FieldAiPage>());
      expect(resolve(FieldRoutes.profile), isA<FieldProfilePage>());
    });

    test('个人十大任务归视图栏，旧日志路径仍解析到同一页面', () {
      expect(
        resolve(FieldRoutes.calendarPersonalTopTasks),
        isA<FieldPersonalTopTasksPage>(),
      );
      expect(
        resolve(FieldRoutes.legacyJournalPersonalTopTasks),
        isA<FieldPersonalTopTasksPage>(),
        reason: '旧深链在路由层重定向；静态解析也保持兼容',
      );
      expect(
        FieldRoutes.branchOf(FieldRoutes.calendarPersonalTopTasks),
        FieldBranch.calendar,
        reason: '个人十大任务由视图栏承载，不是第二个入口',
      );
      expect(
        FieldRoutes.branchOf(FieldRoutes.legacyJournalPersonalTopTasks),
        FieldBranch.calendar,
        reason: '旧链接重定向后底部应选中视图栏',
      );
      expect(
        FieldRoutes.topLevel,
        isNot(contains(FieldRoutes.calendarPersonalTopTasks)),
        reason: '个人十大任务不是第六个顶层入口',
      );
    });

    test('日志子路由命中历史列表与只读全文，并带出 id', () {
      expect(
        resolve(FieldRoutes.journalHistory)!.runtimeType.toString(),
        'JournalHistoryPage',
      );

      final detail = resolve(FieldRoutes.journalDetailPath('42'));
      expect(detail, isA<JournalDetailPage>());
      expect((detail! as JournalDetailPage).id, '42');
    });

    test('任务详情命中详情页并带出 taskId', () {
      final page = resolve(FieldRoutes.taskDetailPath('t-9'));
      expect(page, isA<FieldTaskDetailPage>());
      expect((page! as FieldTaskDetailPage).taskId, 't-9');
    });

    test('「我的」的页内分区复用同一页面，不是新的顶层入口', () {
      for (final entry in <String, ProfileSection>{
        FieldRoutes.profileEdit: ProfileSection.edit,
        FieldRoutes.profilePassword: ProfileSection.password,
      }.entries) {
        final page = resolve(entry.key);
        expect(page, isA<FieldProfilePage>());
        expect((page! as FieldProfilePage).section, entry.value);
        expect(FieldRoutes.topLevel, isNot(contains(entry.key)));
        expect(FieldRoutes.branchOf(entry.key), FieldBranch.profile);
      }
    });

    test('未知位置不猜页面', () {
      expect(resolve('/nope'), isNull);
      expect(resolve('/task/42/edit'), isNull, reason: '更深的子路径必须显式登记');
      expect(resolve('/journal/history/42/extra'), isNull);
      expect(
        resolve('/journal/personal-top-tasks/picker'),
        isNull,
        reason: '选择列表是该面的页内子流程，不是独立路由',
      );
    });

    test('默认槽位已全部接真实页面，没有待接入说明', () {
      expect(slots.isFullyWired, isTrue);
    });

    test('注入槽位后，对应路径改由注入的页面渲染', () {
      final injected = FieldPageSlots(
        calendar: (FieldPageContext context) => const Text('calendar-page'),
      );
      final page = FieldPageRouter.resolve(
        location: FieldRoutes.calendar,
        slots: injected,
        dependencies: deps,
      );
      expect(page, isA<Text>());
      expect((page! as Text).data, 'calendar-page');
    });

    test('注入「我的」分区槽位后，分区路径也走注入实现', () {
      final injected = FieldPageSlots(
        profileSection: (FieldPageContext context, ProfileSection section) =>
            Text('section:${section.name}'),
      );
      final page = FieldPageRouter.resolve(
        location: FieldRoutes.profilePassword,
        slots: injected,
        dependencies: deps,
      );
      expect((page! as Text).data, 'section:password');
    });
  });

  group('栏切换位置', () {
    test('每个栏只有一个栏根，切栏不会跳到别的栏', () {
      for (final branch in FieldBranch.values) {
        final location = FieldBranchLocation.of(branch);
        expect(FieldRoutes.branchOf(location), branch);
      }
    });

    test('外壳的 branch 顺序与底部导航一致', () {
      expect(FieldShellState.branchOrder.length, 5);
      expect(
        FieldTabRegistry.descriptors.map((d) => d.branch).toList(),
        FieldShellState.branchOrder,
      );
    });

    test('每个栏只回自己的栏根，个人十大任务不再占用日志面', () {
      expect(
        FieldBranchLocation.ofBranch(branch: FieldBranch.journal),
        FieldRoutes.journal,
      );
      expect(
        FieldBranchLocation.ofBranch(branch: FieldBranch.calendar),
        FieldRoutes.calendar,
        reason: '个人十大任务在视图栏内，切栏目标是日历根',
      );
      expect(
        FieldNavigationTarget.resolve(
          branch: FieldBranch.calendar,
          currentLocation: FieldRoutes.calendarPersonalTopTasks,
        ),
        FieldRoutes.calendar,
      );
    });
  });

  group('FieldApp 装配（必须已登录）', () {
    testWidgets('未登录时停在登录页，工作区不构建', (tester) async {
      final runtime = await FieldAuthHarness.signedOutRuntime();
      addTearDown(runtime.dispose);

      await tester.pumpWidget(FieldAuthHarness.app(runtime));
      await pumpFrames(tester);

      expect(find.byType(SharedLoginPage), findsOneWidget);
      expect(find.byType(FieldShell, skipOffstage: false), findsNothing);
      expect(find.byType(HomeSummaryStrip, skipOffstage: false), findsNothing);
    });

    testWidgets('已登录时渲染五个入口与主页公司摘要', (tester) async {
      final runtime = await FieldAuthHarness.signedInRuntime();
      addTearDown(runtime.dispose);

      await tester.pumpWidget(FieldAuthHarness.app(runtime));
      await pumpFrames(tester);

      final Finder shell = find.byType(FieldShell);
      expect(shell, findsOneWidget);
      final state = tester.state<FieldShellState>(shell);
      expect(state.widget.tabs.length, 5);
      expect(
        state.widget.tabs.map((t) => t.label).toList(),
        FieldTabRegistry.descriptors.map((t) => t.label).toList(),
      );
      expect(state.activeBranch, FieldBranch.home);
      expect(find.byType(FieldHomePage), findsOneWidget);
      expect(find.byType(HomeSummaryStrip), findsOneWidget);
    });

    testWidgets('五个入口逐个点开都渲染各自真实页面', (tester) async {
      final runtime = await FieldAuthHarness.signedInRuntime();
      addTearDown(runtime.dispose);

      await tester.pumpWidget(FieldAuthHarness.app(runtime));
      await pumpFrames(tester);

      await tester.tap(find.text('视图').hitTestable().first);
      await pumpFrames(tester);
      expect(find.byType(FieldCalendarPage), findsOneWidget);

      await tester.tap(find.text('日志').hitTestable().first);
      await pumpFrames(tester);
      expect(find.byType(FieldJournalPage), findsOneWidget);

      await tester.tap(find.text('AI 分析').hitTestable().first);
      await pumpFrames(tester);
      expect(find.byType(FieldAiPage), findsOneWidget);

      await tester.tap(find.text('我的').hitTestable().first);
      await pumpFrames(tester);
      expect(find.byType(FieldProfilePage), findsOneWidget);

      await tester.tap(find.text('主页').hitTestable().first);
      await pumpFrames(tester);
      expect(find.byType(FieldHomePage), findsOneWidget);
    });

    testWidgets('个人十大任务已接真实页面：视图栏子路由、底部仍选视图', (tester) async {
      final runtime = await FieldAuthHarness.signedInRuntime();
      addTearDown(runtime.dispose);

      await tester.pumpWidget(FieldAuthHarness.app(runtime));
      await pumpFrames(tester);

      await tester.tap(find.text('视图').hitTestable().first);
      await pumpFrames(tester);
      final calendarState = tester.state<State<FieldCalendarPage>>(
        find.byType(FieldCalendarPage),
      );

      await tester.tap(find.byTooltip('个人十大任务'));
      await pumpFrames(tester);

      expect(find.byType(FieldPersonalTopTasksPage), findsOneWidget);
      expect(find.byType(FieldPageUnavailable), findsNothing);
      final shell = tester.state<FieldShellState>(
        find.byType(FieldShell, skipOffstage: false),
      );
      expect(shell.activeBranch, FieldBranch.calendar);
      expect(
        GoRouter.of(tester.element(find.byType(FieldPersonalTopTasksPage)))
            .state
            .uri
            .path,
        FieldRoutes.calendarPersonalTopTasks,
      );
      expect(
        tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex,
        1,
        reason: '个人十大任务呈现时底部仍选中视图',
      );
      expect(
        tester.state<State<FieldCalendarPage>>(
          find.byType(FieldCalendarPage, skipOffstage: false),
        ),
        same(calendarState),
        reason: '视图栏保活宿主不得因进入十大任务而重建日历',
      );

      await tester.tap(find.byTooltip('返回视图'));
      await pumpFrames(tester);

      expect(
        GoRouter.of(tester.element(find.byType(FieldCalendarPage)))
            .state
            .uri
            .path,
        FieldRoutes.calendar,
      );
      expect(
        tester.state<State<FieldCalendarPage>>(find.byType(FieldCalendarPage)),
        same(calendarState),
        reason: '返回视图后仍是同一份日历 State，日期与视图模式不重置',
      );
    });

    testWidgets('「个人十大任务」入口只在视图页眉，日志页眉不再提供', (tester) async {
      final runtime = await FieldAuthHarness.signedInRuntime();
      addTearDown(runtime.dispose);

      await tester.pumpWidget(FieldAuthHarness.app(runtime));
      await pumpFrames(tester);

      await tester.tap(find.text('日志').hitTestable().first);
      await pumpFrames(tester);
      expect(
        find.byTooltip(RegExp(r'^切换到')),
        findsNothing,
        reason: '日志页眉不再有翻转动作',
      );
      expect(find.byType(FieldJournalPage), findsOneWidget);

      await tester.tap(find.text('视图').hitTestable().first);
      await pumpFrames(tester);
      expect(
        find.descendant(
          of: find.byType(PageHeader),
          matching: find.byTooltip('个人十大任务'),
        ),
        findsOneWidget,
        reason: '入口必须落在真实页眉，而不是浮动控件',
      );
    });

    testWidgets('注入页面槽位后，对应入口渲染注入的页面', (tester) async {
      final runtime = await FieldAuthHarness.signedInRuntime();
      addTearDown(runtime.dispose);

      await tester.pumpWidget(
        FieldAuthHarness.app(
          runtime,
          slots: FieldPageSlots(
            calendar: (FieldPageContext context) =>
                const Center(child: Text('日历页替身')),
          ),
        ),
      );
      await pumpFrames(tester);

      await tester.tap(find.text('视图').hitTestable().first);
      await pumpFrames(tester);

      expect(find.text('日历页替身'), findsOneWidget);
      expect(find.byType(FieldCalendarPage), findsNothing);
    });

    testWidgets('任务详情 push 后保持来源栏选中，pop 回到来源页', (tester) async {
      final runtime = await FieldAuthHarness.signedInRuntime();
      addTearDown(runtime.dispose);

      await tester.pumpWidget(
        FieldAuthHarness.app(
          runtime,
          slots: FieldPageSlots(
            calendar: (FieldPageContext context) => Builder(
              builder: (BuildContext inner) => Center(
                child: ElevatedButton(
                  onPressed: () =>
                      GoRouter.of(inner)
                          .push(FieldRoutes.taskDetailPath('t-1')),
                  child: const Text('打开任务'),
                ),
              ),
            ),
            taskDetail: (FieldPageContext context, String id) =>
                Center(child: Text('任务详情 $id')),
          ),
        ),
      );
      await pumpFrames(tester);

      await tester.tap(find.text('视图').hitTestable().first);
      await pumpFrames(tester);
      await tester.tap(find.text('打开任务'));
      await pumpFrames(tester);

      expect(find.text('任务详情 t-1'), findsOneWidget);
      expect(
        tester
            .state<FieldShellState>(
              find.byType(FieldShell, skipOffstage: false),
            )
            .activeBranch,
        FieldBranch.calendar,
        reason: '从视图进入详情，来源栏应保持选中',
      );

      GoRouter.of(tester.element(find.text('任务详情 t-1'))).pop();
      await pumpFrames(tester);
      // 回到来源栏：注入的页面重新可见（本用例注入了替身，故断言替身而非真实页）。
      expect(find.text('打开任务'), findsOneWidget);
      expect(
        GoRouter.of(tester.element(find.text('打开任务'))).state.uri.path,
        FieldRoutes.calendar,
      );
    });

    testWidgets('页面依赖包携带真实会话（供页面读取用户与退出动作）', (tester) async {
      final runtime = await FieldAuthHarness.signedInRuntime();
      addTearDown(runtime.dispose);

      await tester.pumpWidget(
        FieldAuthHarness.app(
          runtime,
          slots: FieldPageSlots(
            calendar: (FieldPageContext _) => Builder(
              builder: (BuildContext context) {
                // 页面推荐的读取方式：从 InheritedWidget 取当前依赖。
                final deps = FieldPageDependencies.of(context);
                return Text(
                  'user:${deps.user?.displayName ?? '-'}'
                  '|repo:${deps.authRepository == runtime.authRepository}'
                  '|controller:${deps.sessionController == runtime.session}'
                  '|profileSession:${deps.profileSession != null}',
                );
              },
            ),
          ),
        ),
      );
      await pumpFrames(tester);
      await tester.tap(find.text('视图').hitTestable().first);
      await pumpFrames(tester);

      expect(
        find.text('user:张三|repo:true|controller:true|profileSession:true'),
        findsOneWidget,
      );
    });
  });

  group('缺少运行时上下文时失败关闭', () {
    testWidgets('没有 RuntimeScope：只渲染登录页，不进入工作区', (tester) async {
      await tester.pumpWidget(const FieldApp());
      await pumpFrames(tester);

      expect(find.byType(SharedLoginPage), findsOneWidget);
      expect(find.byType(FieldShell, skipOffstage: false), findsNothing);
      expect(find.byType(HomeSummaryStrip, skipOffstage: false), findsNothing);
      expect(find.textContaining('登录成功'), findsNothing);
    });

    testWidgets('没有 RuntimeScope 时提交登录会如实报不可用，绝不进入工作区', (tester) async {
      await tester.pumpWidget(const FieldApp());
      await pumpFrames(tester);

      // 缺少运行时上下文时登录页**当场**就报不可用（不是等提交后伪装成功）。
      expect(find.byKey(LoginKeys.errorRegion), findsOneWidget);
      expect(find.textContaining('不可用'), findsWidgets);

      await tester.enterText(find.byKey(LoginKeys.usernameField), 'zhangsan');
      await tester.enterText(find.byKey(LoginKeys.passwordField), 'secret');
      await tester.tap(find.byKey(LoginKeys.submitButton));
      // 有限 pump：只推进到提交这一帧，不等待任何持续动画。
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.textContaining('不可用'), findsWidgets);
      expect(find.byType(FieldShell, skipOffstage: false), findsNothing);
      expect(find.byType(HomeSummaryStrip, skipOffstage: false), findsNothing);
    });
  });
}
