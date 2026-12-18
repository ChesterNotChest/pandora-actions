import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:pandora_actions/core/runtime/runtime_scope.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';
import 'package:pandora_actions/field/features/task_detail/task_detail_models.dart';
import 'package:pandora_actions/field/navigation/field_branch.dart';
import 'package:pandora_actions/field/navigation/field_branch_visibility.dart';
import 'package:pandora_actions/field/navigation/field_page_actions.dart';
import 'package:pandora_actions/field/navigation/field_page_slots.dart';
import 'package:pandora_actions/field/navigation/field_routes.dart';
import 'package:pandora_actions/field/navigation/journal_face_header.dart';
import 'package:pandora_actions/field/pages/field_task_detail_page.dart';

import '../navigation/support/field_auth_harness.dart';
import 'fakes.dart';

/// 来源页替身。
///
/// 它只通过外壳的公开动作 `FieldPageActions.openTaskDetail` 进入详情 —— 不手写
/// 路由字面量，也不自己实现导航，这样测试断言的是真实的进入路径与返回落点。
/// 页面自身的状态（如所选日期）由外部持有者提供：这既是页面在保活/重建之间
/// 保留状态的常规做法，也让断言只盯着「是否回到同一个来源视图」。
class _SourcePage extends StatelessWidget {
  const _SourcePage({required this.label, this.extra});

  /// 三个来源进入的是同一项任务：详情内容与返回落点都应一致。
  static const String taskId = 't1';

  final String label;
  final String? extra;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: PageHeader(actions: journalFaceHeaderActions(context)),
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Text(label),
            if (extra != null) Text(extra!),
            TextButton(
              onPressed: () =>
                  FieldPageActions.of(context).openTaskDetail(taskId),
              child: const Text('打开任务详情'),
            ),
          ],
        ),
      ),
    );
  }
}

void main() {
  /// 生产同构的接线：`RuntimeScope`（真实会话输入）+ `FieldApp` + 自定义槽位。
  ///
  /// 会话来自 `FieldAuthHarness.signedInRuntime()`：它走的是**真实登录路径**
  /// （`AuthSessionController.login` + 测试目录里显式给出的仓库替身），
  /// 因此「进入工作区」这件事与生产同一条代码路径，没有测试专用放行分支。
  FieldPageSlots slotsFor({
    required FakeTaskDetailRepository repository,
    required ValueNotifier<String> calendarDate,
  }) {
    return FieldPageSlots(
      home: (_) => const _SourcePage(label: '首页来源'),
      calendar: (_) => ValueListenableBuilder<String>(
        valueListenable: calendarDate,
        builder: (BuildContext context, String value, Widget? child) =>
            _SourcePage(label: '日历来源', extra: '所选日期 $value'),
      ),
      journal: (_) => const _SourcePage(label: '日志来源'),
      personalTopTasks: (_) => const _SourcePage(label: '个人名单来源'),
      taskDetail: (_, String id) =>
          FieldTaskDetailPage(taskId: id, repository: repository),
    );
  }

  Future<RuntimeHandle> pumpFieldApp(
    WidgetTester tester, {
    required FakeTaskDetailRepository repository,
    required ValueNotifier<String> calendarDate,
  }) async {
    final RuntimeHandle runtime = await FieldAuthHarness.signedInRuntime();
    addTearDown(runtime.dispose);
    await tester.pumpWidget(
      FieldAuthHarness.app(
        runtime,
        slots: slotsFor(repository: repository, calendarDate: calendarDate),
      ),
    );
    await tester.pumpAndSettle();
    return runtime;
  }

  /// 当前完整位置（含 query）—— 返回落点的直接证据。
  ///
  /// 位置由路由器读取（外壳内部也这么做），因此压上详情路由时同样反映真实位置。
  String currentLocation(WidgetTester tester) {
    final BuildContext context = tester.element(find.byType(Scaffold).first);
    return GoRouter.of(context).state.uri.toString();
  }

  /// 来源页当前所在上下文：外壳公布的公开作用域都在它的祖先上。
  BuildContext sourceContext(WidgetTester tester) =>
      tester.element(find.text('打开任务详情').hitTestable().first);

  /// 当前激活的栏（读导航 owner 公布的 `FieldBranchVisibilityScope`）。
  FieldBranch? activeBranchOf(WidgetTester tester) =>
      FieldBranchVisibilityScope.maybeOf(sourceContext(tester))?.activeBranch;

  Future<void> openDetail(WidgetTester tester) async {
    await tester.tap(find.text('打开任务详情').hitTestable().first);
    await tester.pumpAndSettle();
    // 详情确实压在外壳之上：页面框架在场，且任务名可见。
    expect(find.byType(FieldPageFrame), findsOneWidget);
    expect(find.text('整理季度任务台账').hitTestable(), findsWidgets);
  }

  Future<void> goBack(WidgetTester tester) async {
    await tester.tap(find.byTooltip('返回上一页').hitTestable().first);
    await tester.pumpAndSettle();
  }

  Finder fieldWithLabel(String label) =>
      find.ancestor(of: find.text(label), matching: find.byType(TextFormField));

  Future<void> drainSnackBar(WidgetTester tester) async {
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
  }

  /// 从日历来源进入详情、执行一次状态变更，再返回；断言仍在日历来源且
  /// 所选日期未被重置。这也是「页面重建后登记来源仍在」的直接证据。
  Future<void> expectStateChangeKeepsCalendarSource(
    WidgetTester tester, {
    required TaskDetailView view,
    required String actionCall,
    required Future<void> Function(
      WidgetTester tester,
      FakeTaskDetailRepository repository,
    )
    action,
  }) async {
    tester.view.physicalSize = const Size(1000, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final FakeTaskDetailRepository repository = FakeTaskDetailRepository(
      view: view,
    );
    final ValueNotifier<String> calendarDate = ValueNotifier<String>(
      '2026.09.01 周二',
    );
    addTearDown(calendarDate.dispose);

    await pumpFieldApp(
      tester,
      repository: repository,
      calendarDate: calendarDate,
    );
    await tester.tap(find.text('视图').hitTestable().first);
    await tester.pumpAndSettle();
    expect(currentLocation(tester), FieldRoutes.calendar);
    await openDetail(tester);

    await action(tester, repository);
    await tester.pumpAndSettle();
    expect(repository.calls, contains(actionCall));
    await drainSnackBar(tester);

    await goBack(tester);

    expect(
      currentLocation(tester),
      FieldRoutes.calendar,
      reason: '状态变更引起页面重建后，返回仍应回到进入详情时的来源',
    );
    expect(activeBranchOf(tester), FieldBranch.calendar);
    expect(
      find.text('所选日期 2026.09.01 周二').hitTestable(),
      findsWidgets,
      reason: '来源页的所选日期不应被重置或丢失',
    );
  }

  group('详情返回进入它的来源页面（Requirement 3，生产外壳 + 真实会话）', () {
    testWidgets('从首页进入：返回首页栏根', (WidgetTester tester) async {
      final FakeTaskDetailRepository repository = FakeTaskDetailRepository(
        view: buildView(),
      );
      final ValueNotifier<String> calendarDate = ValueNotifier<String>(
        '2026.09.01 周二',
      );
      addTearDown(calendarDate.dispose);

      await pumpFieldApp(
        tester,
        repository: repository,
        calendarDate: calendarDate,
      );

      expect(currentLocation(tester), FieldRoutes.home);
      expect(activeBranchOf(tester), FieldBranch.home);

      await openDetail(tester);
      // 详情盖在来源栏之上：来源页不再可点。
      expect(find.text('打开任务详情').hitTestable(), findsNothing);
      // 真实读取走注入的端口，且只读一次（详情没有被重复挂载）。
      expect(repository.calls, <String>['load']);

      await goBack(tester);

      expect(currentLocation(tester), FieldRoutes.home);
      expect(activeBranchOf(tester), FieldBranch.home);
      expect(find.text('首页来源').hitTestable(), findsWidgets);
    });

    testWidgets('从日历进入：返回日历栏根，所选日期不被重置为今天', (WidgetTester tester) async {
      final FakeTaskDetailRepository repository = FakeTaskDetailRepository(
        view: buildView(),
      );
      final ValueNotifier<String> calendarDate = ValueNotifier<String>(
        '2026.09.01 周二',
      );
      addTearDown(calendarDate.dispose);

      await pumpFieldApp(
        tester,
        repository: repository,
        calendarDate: calendarDate,
      );

      // 从底部入口进入「视图」（日历）栏。
      await tester.tap(find.text('视图').hitTestable().first);
      await tester.pumpAndSettle();
      expect(currentLocation(tester), FieldRoutes.calendar);
      expect(activeBranchOf(tester), FieldBranch.calendar);
      expect(find.text('所选日期 2026.09.01 周二').hitTestable(), findsWidgets);

      await openDetail(tester);
      await goBack(tester);

      expect(
        currentLocation(tester),
        FieldRoutes.calendar,
        reason: '返回进入它的日历，而不是首页或当前日期',
      );
      expect(activeBranchOf(tester), FieldBranch.calendar);
      expect(
        find.text('所选日期 2026.09.01 周二').hitTestable(),
        findsWidgets,
        reason: '来源页的选择仍在，不因进详情而重置',
      );
    });

    testWidgets('从个人十大任务面进入：返回该面而不是日志面或首页', (WidgetTester tester) async {
      final FakeTaskDetailRepository repository = FakeTaskDetailRepository(
        view: buildView(),
      );
      final ValueNotifier<String> calendarDate = ValueNotifier<String>(
        '2026.09.01 周二',
      );
      addTearDown(calendarDate.dispose);

      await pumpFieldApp(
        tester,
        repository: repository,
        calendarDate: calendarDate,
      );

      await tester.tap(find.text('视图').hitTestable().first);
      await tester.pumpAndSettle();
      expect(currentLocation(tester), FieldRoutes.calendar);
      expect(activeBranchOf(tester), FieldBranch.calendar);

      // 入口在视图页眉：push 视图栏子路由，底部仍选视图。
      final BuildContext shellContext = tester.element(find.text('日历来源').first);
      FieldPageActions.of(shellContext).openJournalPersonalTopTasks!();
      await tester.pumpAndSettle();
      expect(currentLocation(tester), FieldRoutes.calendarPersonalTopTasks);
      expect(activeBranchOf(tester), FieldBranch.calendar);
      expect(find.text('个人名单来源').hitTestable(), findsWidgets);

      await openDetail(tester);
      await goBack(tester);

      expect(
        currentLocation(tester),
        FieldRoutes.calendarPersonalTopTasks,
        reason: '返回来源页：详情 pop 后仍在进入详情时的视图栏路由',
      );
      expect(activeBranchOf(tester), FieldBranch.calendar);
      expect(find.text('个人名单来源').hitTestable(), findsWidgets);
      expect(find.text('日志来源').hitTestable(), findsNothing);
    });
  });

  group('状态变更后返回仍在原来源', () {
    testWidgets('审核接受后返回仍在原来源且所选日期保留', (WidgetTester tester) async {
      await expectStateChangeKeepsCalendarSource(
        tester,
        view: buildView(
          status: TaskStatus.pendingReview,
          viewerRole: TaskViewerRole.strictSuperior,
        ),
        actionCall: 'accept',
        action:
            (WidgetTester tester, FakeTaskDetailRepository repository) async {
              await tester.tap(find.text('接受'));
              await tester.pumpAndSettle();
              expect(find.text('进行中'), findsWidgets);
            },
      );
    });

    testWidgets('审核驳回后返回仍在原来源且所选日期保留', (WidgetTester tester) async {
      await expectStateChangeKeepsCalendarSource(
        tester,
        view: buildView(
          status: TaskStatus.pendingReview,
          viewerRole: TaskViewerRole.strictSuperior,
        ),
        actionCall: 'reject',
        action:
            (WidgetTester tester, FakeTaskDetailRepository repository) async {
              await tester.tap(find.text('驳回'));
              await tester.pumpAndSettle();
              expect(find.text('已驳回'), findsWidgets);
            },
      );
    });

    testWidgets('申请验收后返回仍在原来源且所选日期保留', (WidgetTester tester) async {
      await expectStateChangeKeepsCalendarSource(
        tester,
        view: buildView(status: TaskStatus.ongoing),
        actionCall: 'terminate',
        action:
            (WidgetTester tester, FakeTaskDetailRepository repository) async {
              await tester.tap(find.text('申请验收'));
              await tester.pumpAndSettle();
              await tester.tap(find.text('申请验收').last);
              await tester.pumpAndSettle();
              expect(find.text('待验收'), findsWidgets);
            },
      );
    });

    testWidgets('编辑保存后返回仍在原来源且所选日期保留', (WidgetTester tester) async {
      await expectStateChangeKeepsCalendarSource(
        tester,
        view: buildView(status: TaskStatus.ongoing),
        actionCall: 'edit',
        action:
            (WidgetTester tester, FakeTaskDetailRepository repository) async {
              await tester.tap(find.text('编辑任务'));
              await tester.pumpAndSettle();
              await tester.enterText(fieldWithLabel('任务名称'), '状态变更后的名称');
              await tester.tap(find.text('提交'));
              await tester.pumpAndSettle();
              expect(repository.view.name, '状态变更后的名称');
            },
      );
    });
  });

  group('返回落点的其余分支（隔离路由）', () {
    testWidgets('push 进入详情：返回弹出到来源页并保留其未保存输入', (WidgetTester tester) async {
      final FakeTaskDetailRepository repository = FakeTaskDetailRepository(
        view: buildView(),
      );
      final TextEditingController unsaved = TextEditingController(
        text: '尚未保存的输入',
      );
      addTearDown(unsaved.dispose);

      final GoRouter router = GoRouter(
        initialLocation: '/source',
        routes: <RouteBase>[
          GoRoute(
            path: '/source',
            builder: (BuildContext context, GoRouterState state) => Scaffold(
              body: Column(
                children: <Widget>[
                  TextField(controller: unsaved),
                  TextButton(
                    onPressed: () => context.push('/task/t1'),
                    child: const Text('打开任务详情'),
                  ),
                ],
              ),
            ),
          ),
          GoRoute(
            path: '/task/:id',
            builder: (BuildContext context, GoRouterState state) =>
                FieldTaskDetailPage(
                  taskId: state.pathParameters['id'] ?? '',
                  repository: repository,
                ),
          ),
        ],
      );
      addTearDown(router.dispose);

      await tester.pumpWidget(
        MaterialApp.router(theme: AppTheme.light(), routerConfig: router),
      );
      await tester.pumpAndSettle();
      expect(find.text('尚未保存的输入'), findsOneWidget);

      await tester.tap(find.text('打开任务详情'));
      await tester.pumpAndSettle();
      expect(find.text('整理季度任务台账'), findsOneWidget);

      await goBack(tester);

      expect(find.text('尚未保存的输入'), findsOneWidget, reason: '来源页未保存输入仍在');
      expect(find.text('整理季度任务台账'), findsNothing);
    });

    testWidgets('深链直达且无来源信息：才退回首页（唯一兜底分支）', (WidgetTester tester) async {
      final FakeTaskDetailRepository repository = FakeTaskDetailRepository(
        view: buildView(),
      );

      final GoRouter router = GoRouter(
        initialLocation: '/task/t1',
        routes: <RouteBase>[
          GoRoute(
            path: '/',
            builder: (BuildContext context, GoRouterState state) =>
                const Scaffold(body: Center(child: Text('首页'))),
          ),
          GoRoute(
            path: '/task/:id',
            builder: (BuildContext context, GoRouterState state) =>
                FieldTaskDetailPage(
                  taskId: state.pathParameters['id'] ?? '',
                  repository: repository,
                ),
          ),
        ],
      );
      addTearDown(router.dispose);

      await tester.pumpWidget(
        MaterialApp.router(theme: AppTheme.light(), routerConfig: router),
      );
      await tester.pumpAndSettle();
      expect(find.text('整理季度任务台账'), findsOneWidget);

      await goBack(tester);

      expect(find.text('首页'), findsOneWidget);
    });

    testWidgets('深链直达无返回栈时统一回首页，不以显式来源改落点', (WidgetTester tester) async {
      final FakeTaskDetailRepository repository = FakeTaskDetailRepository(
        view: buildView(),
      );

      final GoRouter router = GoRouter(
        initialLocation: '/task/t1',
        routes: <RouteBase>[
          GoRoute(
            path: '/calendar',
            builder: (BuildContext context, GoRouterState state) =>
                const Scaffold(body: Center(child: Text('日历栏'))),
          ),
          GoRoute(
            path: '/',
            builder: (BuildContext context, GoRouterState state) =>
                const Scaffold(body: Center(child: Text('首页'))),
          ),
          GoRoute(
            path: '/task/:id',
            builder: (BuildContext context, GoRouterState state) =>
                FieldTaskDetailPage(
                  taskId: state.pathParameters['id'] ?? '',
                  repository: repository,
                  source: TaskDetailSource.calendar,
                ),
          ),
        ],
      );
      addTearDown(router.dispose);

      await tester.pumpWidget(
        MaterialApp.router(theme: AppTheme.light(), routerConfig: router),
      );
      await tester.pumpAndSettle();

      await goBack(tester);

      expect(find.text('首页'), findsOneWidget);
      expect(find.text('日历栏'), findsNothing);
    });
  });
}
