import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';
import 'package:pandora_actions/field/features/personal_top_tasks/personal_top_tasks_models.dart';
import 'package:pandora_actions/field/features/personal_top_tasks/personal_top_tasks_repository.dart';
import 'package:pandora_actions/field/navigation/field_page_actions.dart';
import 'package:pandora_actions/field/navigation/field_page_visibility.dart';
import 'package:pandora_actions/field/navigation/field_routes.dart';
import 'package:pandora_actions/field/pages/field_personal_top_tasks_page.dart';

import 'fake_personal_top_tasks_repository.dart';
import 'page_test_harness.dart';

void main() {
  group('读取状态', () {
    testWidgets('默认未连接：如实报失败，不显示空名单也不造条目', (WidgetTester tester) async {
      await pumpPersonalTopTasksPage(
        tester,
        repository: const UnconnectedPersonalTopTasksRepository(),
      );

      expect(find.textContaining('任务服务暂不可用'), findsOneWidget);
      expect(find.byKey(const Key('personal-top-tasks-item-t1')), findsNothing);
      expect(find.textContaining('还没有个人十大任务'), findsNothing);
    });

    testWidgets('读取成功：按服务端顺序展示、显示计数、只读不显示编辑控件', (WidgetTester tester) async {
      final FakePersonalTopTasksRepository repository =
          FakePersonalTopTasksRepository(
            saved: <PersonalTopTaskSummary>[
              ongoingTask('t2'),
              ongoingTask('t1'),
            ],
          );
      await pumpPersonalTopTasksPage(tester, repository: repository);

      expect(visibleOrder(tester, <String>['t1', 't2']), <String>['t2', 't1']);
      expect(find.text('已选 2/10'), findsOneWidget);
      expect(find.textContaining('进行中'), findsNWidgets(2));
      expect(
        find.byKey(const Key('personal-top-tasks-handle-t1')),
        findsNothing,
      );
      expect(
        find.byKey(const Key('personal-top-tasks-remove-t1')),
        findsNothing,
      );
      expect(find.byKey(const Key('personal-top-tasks-edit')), findsOneWidget);
    });

    testWidgets('空名单：空状态且不伪造条目', (WidgetTester tester) async {
      final FakePersonalTopTasksRepository repository =
          FakePersonalTopTasksRepository();
      await pumpPersonalTopTasksPage(tester, repository: repository);

      expect(find.text('还没有个人十大任务'), findsOneWidget);
      expect(find.byKey(const Key('personal-top-tasks-edit')), findsOneWidget);
      expect(find.byKey(const Key('personal-top-tasks-item-t1')), findsNothing);
      expect(find.byType(PaperCheckboxField), findsNothing);
    });

    testWidgets('首取失败可从数据区重试，重试成功后展示名单', (WidgetTester tester) async {
      final FakePersonalTopTasksRepository repository =
          FakePersonalTopTasksRepository(
            saved: <PersonalTopTaskSummary>[ongoingTask('t1')],
          );
      repository.readFailure = const PersonalTopTasksFailure(
        kind: PersonalTopTasksFailureKind.unknown,
        message: '读取失败：服务不可达',
      );
      await pumpPersonalTopTasksPage(tester, repository: repository);

      expect(find.textContaining('服务不可达'), findsOneWidget);

      repository.readFailure = null;
      final AsyncRegion region = tester.widget<AsyncRegion>(
        find.byType(AsyncRegion),
      );
      region.onRetry?.call();
      await tester.pump();
      await tester.pump(kAsyncSettle);

      expect(find.text('已选 1/10'), findsOneWidget);
      expect(
        find.byKey(const Key('personal-top-tasks-item-t1')),
        findsOneWidget,
      );
    });

    testWidgets('无查看权限呈现无权限状态，不显示空名单', (WidgetTester tester) async {
      final FakePersonalTopTasksRepository repository =
          FakePersonalTopTasksRepository(
            saved: <PersonalTopTaskSummary>[ongoingTask('t1')],
          );
      repository.readFailure = const PersonalTopTasksFailure.denied();
      await pumpPersonalTopTasksPage(tester, repository: repository);

      expect(find.text('没有访问权限'), findsOneWidget);
      expect(find.textContaining('权限'), findsWidgets);
      expect(find.text('还没有个人十大任务'), findsNothing);
      expect(find.byKey(const Key('personal-top-tasks-item-t1')), findsNothing);
    });

    testWidgets('数据区重试与下拉刷新复用同一协调：重新读取当前名单且不隐式写入', (WidgetTester tester) async {
      final FakePersonalTopTasksRepository repository =
          FakePersonalTopTasksRepository(
            saved: <PersonalTopTaskSummary>[
              ongoingTask('t1'),
              ongoingTask('t2'),
            ],
          );
      await pumpPersonalTopTasksPage(tester, repository: repository);
      expect(repository.readCount, 1);

      // 页面框架把「数据区重试」接到与下拉刷新同一个刷新协调上。
      final FieldPageFrame frame = tester.widget<FieldPageFrame>(
        find.byType(FieldPageFrame),
      );
      expect(frame.onRefresh, isNotNull);

      final FieldPageFrameState frameState = tester.state<FieldPageFrameState>(
        find.byType(FieldPageFrame),
      );
      await frameState.retry();
      await tester.pump();
      await tester.pump(kAsyncSettle);

      expect(repository.readCount, greaterThan(1));
      expect(repository.saveCalls, isEmpty);
      expect(visibleOrder(tester, <String>['t1', 't2']), <String>['t1', 't2']);
    });

    testWidgets('页面不可见时不请求，切回可见后读取', (WidgetTester tester) async {
      final FakePersonalTopTasksRepository repository =
          FakePersonalTopTasksRepository(
            saved: <PersonalTopTaskSummary>[ongoingTask('t1')],
          );
      final ValueNotifier<bool> visible = ValueNotifier<bool>(false);
      addTearDown(visible.dispose);
      final FieldPageVisibilityController visibility =
          FieldPageVisibilityController(visible: false);
      addTearDown(visibility.dispose);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: ValueListenableBuilder<bool>(
            valueListenable: visible,
            builder: (BuildContext context, bool value, Widget? child) {
              return FieldPageVisibilityScope(
                controller: visibility,
                isVisible: value,
                child: child!,
              );
            },
            child: FieldPersonalTopTasksPage(repository: repository),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(kAsyncSettle);

      expect(repository.readCount, 0);

      visible.value = true;
      await tester.pump();
      await tester.pump(kAsyncSettle);

      expect(repository.readCount, 1);
      expect(find.text('已选 1/10'), findsOneWidget);
    });
  });

  group('标题进入既有详情页', () {
    testWidgets('注入回调时把任务 id 交给外壳', (WidgetTester tester) async {
      final List<String> opened = <String>[];
      await pumpPersonalTopTasksPage(
        tester,
        repository: FakePersonalTopTasksRepository(
          saved: <PersonalTopTaskSummary>[ongoingTask('t7')],
        ),
        openTaskDetail: opened.add,
      );

      await tester.tap(find.byKey(const Key('personal-top-tasks-title-t7')));
      await tester.pump();

      expect(opened, <String>['t7']);
    });

    testWidgets('默认实现按 FieldRoutes.taskDetailPath 跳到 /task/:id', (
      WidgetTester tester,
    ) async {
      final List<String> opened = <String>[];
      final FakePersonalTopTasksRepository repository =
          FakePersonalTopTasksRepository(
            saved: <PersonalTopTaskSummary>[ongoingTask('t9')],
          );
      final GoRouter router = GoRouter(
        initialLocation: FieldRoutes.journalPersonalTopTasks,
        routes: <RouteBase>[
          GoRoute(
            path: FieldRoutes.journalPersonalTopTasks,
            builder: (BuildContext context, GoRouterState state) =>
                FieldPersonalTopTasksPage(repository: repository),
          ),
          GoRoute(
            path: FieldRoutes.taskDetail,
            builder: (BuildContext context, GoRouterState state) {
              opened.add(state.pathParameters['id']!);
              return const Scaffold(body: Text('任务详情'));
            },
          ),
        ],
      );
      addTearDown(router.dispose);
      tester.view.physicalSize = kDefaultTestViewSize;
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        MaterialApp.router(theme: AppTheme.light(), routerConfig: router),
      );
      await tester.pump();
      await tester.pump(kAsyncSettle);

      await tester.tap(find.byKey(const Key('personal-top-tasks-title-t9')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      expect(opened, <String>['t9']);
      expect(find.text('任务详情'), findsOneWidget);
    });

    testWidgets('经外壳动作 push 打开详情并返回：未保存的草稿名单与顺序保持', (
      WidgetTester tester,
    ) async {
      final FakePersonalTopTasksRepository repository =
          FakePersonalTopTasksRepository(
            saved: <PersonalTopTaskSummary>[
              ongoingTask('t1'),
              ongoingTask('t2'),
              ongoingTask('t3'),
            ],
          );
      final List<String> opened = <String>[];
      late final GoRouter router;
      router = GoRouter(
        initialLocation: FieldRoutes.journalPersonalTopTasks,
        routes: <RouteBase>[
          GoRoute(
            path: FieldRoutes.journalPersonalTopTasks,
            builder: (BuildContext context, GoRouterState state) {
              return FieldPageActionsScope(
                actions: FieldPageActions(
                  // 外壳的真实做法：push（overlay）打开详情，保留来源页。
                  openTaskDetail: (String taskId) {
                    opened.add(taskId);
                    router.push(FieldRoutes.taskDetailPath(taskId));
                  },
                  openJournalDetail: (_) {},
                  setJournalFace: (_) {},
                  goToBranch: (_) {},
                ),
                child: FieldPersonalTopTasksPage(repository: repository),
              );
            },
          ),
          GoRoute(
            path: FieldRoutes.taskDetail,
            builder: (BuildContext context, GoRouterState state) =>
                Scaffold(body: Text('任务详情 ${state.pathParameters['id']}')),
          ),
        ],
      );
      addTearDown(router.dispose);
      tester.view.physicalSize = kDefaultTestViewSize;
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        MaterialApp.router(theme: AppTheme.light(), routerConfig: router),
      );
      await tester.pump();
      await tester.pump(kAsyncSettle);

      // 形成未保存草稿：先把 t1 拖到末尾（顺序），再移出 t2（名单）。
      // 拖动与 `drag_test.dart` 的已绿用例同一时序：长按把手 → 单次 moveTo →
      // 有限 pump → 松手 → 等落位动画；不直接调用 onReorder。
      await enterEditMode(tester);
      final TestGesture gesture = await tester.startGesture(
        tester.getCenter(find.byKey(const Key('personal-top-tasks-handle-t1'))),
      );
      await tester.pump(const Duration(milliseconds: 700));
      await gesture.moveTo(
        tester.getBottomLeft(
              find.byKey(const Key('personal-top-tasks-item-t3')),
            ) +
            const Offset(0, 40),
      );
      await tester.pump();
      await gesture.up();
      await settleDrop(tester);
      expect(visibleOrder(tester, <String>['t1', 't2', 't3']), <String>[
        't2',
        't3',
        't1',
      ]);

      await tester.tap(find.byKey(const Key('personal-top-tasks-remove-t2')));
      await tester.pump();
      expect(visibleOrder(tester, <String>['t1', 't2', 't3']), <String>[
        't3',
        't1',
      ], reason: '草稿：t1 已拖到末尾、t2 已移出，且都还没保存');
      expect(
        find.byKey(const Key('personal-top-tasks-unsaved-hint')),
        findsOneWidget,
      );

      // 点标题：走外壳动作（push overlay）。
      await tester.tap(find.byKey(const Key('personal-top-tasks-title-t3')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      expect(opened, <String>['t3']);
      expect(find.text('任务详情 t3'), findsOneWidget);
      expect(
        find.byType(FieldPersonalTopTasksPage, skipOffstage: false),
        findsOneWidget,
        reason: '详情压在外壳之上：来源页必须留在路由栈里（go 会把它销毁）',
      );

      // 从详情返回来源页：草稿名单、顺序与编辑态都还在，且仍标记未保存。
      router.pop();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      expect(find.text('任务详情 t3'), findsNothing);
      expect(
        find.byKey(const Key('personal-top-tasks-handle-t3')),
        findsOneWidget,
        reason: '返回后仍是编辑模式（页面 State 未被销毁）',
      );
      expect(visibleOrder(tester, <String>['t1', 't2', 't3']), <String>[
        't3',
        't1',
      ]);
      expect(
        find.byKey(const Key('personal-top-tasks-unsaved-hint')),
        findsOneWidget,
      );
      expect(repository.saveCalls, isEmpty);
    });

    testWidgets('无外壳动作时用 push 打开详情：来源页与草稿同样保持', (WidgetTester tester) async {
      final FakePersonalTopTasksRepository repository =
          FakePersonalTopTasksRepository(
            saved: <PersonalTopTaskSummary>[
              ongoingTask('t1'),
              ongoingTask('t2'),
            ],
          );
      final GoRouter router = GoRouter(
        initialLocation: FieldRoutes.journalPersonalTopTasks,
        routes: <RouteBase>[
          GoRoute(
            path: FieldRoutes.journalPersonalTopTasks,
            builder: (BuildContext context, GoRouterState state) =>
                FieldPersonalTopTasksPage(repository: repository),
          ),
          GoRoute(
            path: FieldRoutes.taskDetail,
            builder: (BuildContext context, GoRouterState state) =>
                Scaffold(body: Text('任务详情 ${state.pathParameters['id']}')),
          ),
        ],
      );
      addTearDown(router.dispose);
      tester.view.physicalSize = kDefaultTestViewSize;
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        MaterialApp.router(theme: AppTheme.light(), routerConfig: router),
      );
      await tester.pump();
      await tester.pump(kAsyncSettle);

      await enterEditMode(tester);
      await tester.tap(find.byKey(const Key('personal-top-tasks-remove-t1')));
      await tester.pump();
      expect(visibleOrder(tester, <String>['t2']), <String>['t2']);

      await tester.tap(find.byKey(const Key('personal-top-tasks-title-t2')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      expect(find.text('任务详情 t2'), findsOneWidget);
      expect(
        find.byType(FieldPersonalTopTasksPage, skipOffstage: false),
        findsOneWidget,
        reason: 'push 保来源页；go 会把外壳与来源页一起换掉',
      );

      router.pop();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      expect(visibleOrder(tester, <String>['t2']), <String>['t2']);
      expect(
        find.byKey(const Key('personal-top-tasks-unsaved-hint')),
        findsOneWidget,
      );
      expect(repository.saveCalls, isEmpty);
    });
  });

  group('编辑模式：主区为已选名单', () {
    testWidgets('进入编辑后显示把手与叉号，候选不并列铺开', (WidgetTester tester) async {
      final FakePersonalTopTasksRepository repository =
          FakePersonalTopTasksRepository(
            saved: <PersonalTopTaskSummary>[
              ongoingTask('t1'),
              ongoingTask('t2'),
            ],
            candidates: <PersonalTopTaskSummary>[
              ongoingTask('t1'),
              ongoingTask('t2'),
              ongoingTask('t3'),
            ],
          );
      await pumpPersonalTopTasksPage(tester, repository: repository);
      await enterEditMode(tester);

      expect(
        find.byKey(const Key('personal-top-tasks-handle-t1')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('personal-top-tasks-remove-t1')),
        findsOneWidget,
      );
      expect(find.byKey(const Key('personal-top-tasks-add')), findsOneWidget);
      final Rect lastSelected = tester.getRect(
        find.byKey(const Key('personal-top-tasks-item-t2')),
      );
      final Rect add = tester.getRect(
        find.byKey(const Key('personal-top-tasks-add')),
      );
      expect(add.top, greaterThanOrEqualTo(lastSelected.bottom));
      expect(
        find.byKey(const Key('personal-top-tasks-candidate-list')),
        findsNothing,
      );
      expect(
        find.byKey(const Key('personal-top-tasks-candidate-t3')),
        findsNothing,
      );
      // 编辑列表此时已可接受拖动（首帧布局完成后才置为 true）。
      final ReorderableDelayedDragStartListener listener = tester
          .widget<ReorderableDelayedDragStartListener>(
            find.byKey(const Key('personal-top-tasks-handle-t1')),
          );
      expect(listener.enabled, isTrue);
    });

    testWidgets('圆形叉号只改草稿：不调用服务端，保存后才持久化', (WidgetTester tester) async {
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
      await pumpPersonalTopTasksPage(tester, repository: repository);
      await enterEditMode(tester);

      await tester.tap(find.byKey(const Key('personal-top-tasks-remove-t1')));
      await tester.pump();

      expect(find.byKey(const Key('personal-top-tasks-item-t1')), findsNothing);
      expect(
        find.byKey(const Key('personal-top-tasks-unsaved-hint')),
        findsOneWidget,
      );
      expect(repository.saveCalls, isEmpty);

      await tester.tap(find.byKey(const Key('personal-top-tasks-save')));
      await tester.pump();
      await tester.pump(kAsyncSettle);

      expect(repository.saveCalls, <List<String>>[
        <String>['t2'],
      ]);
      expect(
        find.byKey(const Key('personal-top-tasks-unsaved-hint')),
        findsNothing,
      );

      // 移出只是取消展示：任务仍在候选里，可再次选择。
      await openPicker(tester);
      expect(
        find.byKey(const Key('personal-top-tasks-candidate-t1')),
        findsOneWidget,
      );
      final PaperCheckboxField checkbox = tester.widget<PaperCheckboxField>(
        find.byKey(const Key('personal-top-tasks-candidate-check-t1')),
      );
      expect(checkbox.value, isFalse);
    });

    testWidgets('保存失败保留本地顺序并明确提示未保存，不宣称已保存', (WidgetTester tester) async {
      final FakePersonalTopTasksRepository repository =
          FakePersonalTopTasksRepository(
            saved: <PersonalTopTaskSummary>[
              ongoingTask('t1'),
              ongoingTask('t2'),
            ],
          );
      await pumpPersonalTopTasksPage(tester, repository: repository);
      await enterEditMode(tester);

      await tester.tap(find.byKey(const Key('personal-top-tasks-remove-t1')));
      await tester.pump();
      repository.saveFailure = const PersonalTopTasksFailure(
        kind: PersonalTopTasksFailureKind.conflict,
        message: '顺序槽冲突，整次提交失败',
      );

      await tester.tap(find.byKey(const Key('personal-top-tasks-save')));
      await tester.pump();
      await tester.pump(kAsyncSettle);

      expect(find.textContaining('顺序槽冲突'), findsOneWidget);
      expect(
        find.byKey(const Key('personal-top-tasks-unsaved-hint')),
        findsOneWidget,
      );
      expect(find.byKey(const Key('personal-top-tasks-item-t1')), findsNothing);
    });

    testWidgets('保存成功采用服务端已持久化的顺序', (WidgetTester tester) async {
      final FakePersonalTopTasksRepository repository =
          FakePersonalTopTasksRepository(
            saved: <PersonalTopTaskSummary>[
              ongoingTask('t1'),
              ongoingTask('t2'),
            ],
          );
      await pumpPersonalTopTasksPage(tester, repository: repository);
      await enterEditMode(tester);

      await tester.tap(find.byKey(const Key('personal-top-tasks-remove-t2')));
      await tester.pump();
      repository.saveEchoOrder = <String>['t2'];
      await tester.tap(find.byKey(const Key('personal-top-tasks-save')));
      await tester.pump();
      await tester.pump(kAsyncSettle);

      expect(repository.saveCalls, <List<String>>[
        <String>['t1'],
      ]);
      // 服务端回显为准：界面随之展示真实持久化结果。
      expect(visibleOrder(tester, <String>['t1', 't2']), <String>['t2']);
    });

    testWidgets('超过十条的提交被整体拒绝，不发出写入请求', (WidgetTester tester) async {
      final FakePersonalTopTasksRepository repository =
          FakePersonalTopTasksRepository(saved: manyTasks(11));
      await pumpPersonalTopTasksPage(tester, repository: repository);
      await enterEditMode(tester);

      // 先让草稿与基线不同（未修改时保存本就不可用），条目数仍是 11。
      final Finder firstHandle = find.byKey(
        const Key('personal-top-tasks-handle-t1'),
      );
      final Offset dragStart = tester.getCenter(firstHandle);
      final Offset dragTarget = dragStart + const Offset(0, 180);
      final TestGesture gesture = await tester.startGesture(dragStart);
      await tester.pump(const Duration(milliseconds: 700));
      await gesture.moveTo(dragTarget);
      await tester.pump();
      await gesture.up();
      await settleDrop(tester);

      await tester.tap(find.byKey(const Key('personal-top-tasks-save')));
      await tester.pump();
      await tester.pump(kAsyncSettle);

      expect(repository.saveCalls, isEmpty);
      expect(find.textContaining('最多 10 项'), findsOneWidget);
    });

    testWidgets('未修改时保存不写入；编辑模式可取消但不丢弃未保存顺序', (WidgetTester tester) async {
      final FakePersonalTopTasksRepository repository =
          FakePersonalTopTasksRepository(
            saved: <PersonalTopTaskSummary>[
              ongoingTask('t1'),
              ongoingTask('t2'),
            ],
          );
      await pumpPersonalTopTasksPage(tester, repository: repository);
      await enterEditMode(tester);

      await tester.tap(find.byKey(const Key('personal-top-tasks-save')));
      await tester.pump();
      await tester.pump(kAsyncSettle);
      expect(repository.saveCalls, isEmpty);

      await tester.tap(find.byKey(const Key('personal-top-tasks-remove-t1')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('personal-top-tasks-cancel-edit')));
      await tester.pump();
      await tester.pump(kAsyncSettle);

      expect(
        find.byKey(const Key('personal-top-tasks-handle-t1')),
        findsNothing,
      );
      expect(find.byKey(const Key('personal-top-tasks-item-t1')), findsNothing);
      expect(
        find.byKey(const Key('personal-top-tasks-unsaved-hint')),
        findsOneWidget,
      );
    });

    testWidgets('已完成任务照常展示、不自动替换；状态未识别按原文显示', (WidgetTester tester) async {
      final FakePersonalTopTasksRepository repository =
          FakePersonalTopTasksRepository(
            saved: <PersonalTopTaskSummary>[
              ongoingTask('t1'),
              closedTask('t2'),
              unknownStatusTask('t3', statusLabel: '待排期'),
            ],
          );
      await pumpPersonalTopTasksPage(tester, repository: repository);

      expect(visibleOrder(tester, <String>['t1', 't2', 't3']), <String>[
        't1',
        't2',
        't3',
      ]);
      expect(find.text('已完成'), findsOneWidget);
      expect(find.text('待排期'), findsOneWidget);
      // 未识别的状态不猜测成四状态之一：只有两条真实识别到状态的行用状态标签。
      expect(find.byType(TaskStatusChip), findsNWidgets(2));
    });

    testWidgets('不提供任务创建与全任务筛选入口', (WidgetTester tester) async {
      final FakePersonalTopTasksRepository repository =
          FakePersonalTopTasksRepository(
            saved: <PersonalTopTaskSummary>[ongoingTask('t1')],
          );
      await pumpPersonalTopTasksPage(tester, repository: repository);

      expect(find.textContaining('创建'), findsNothing);
      expect(find.textContaining('筛选'), findsNothing);
      expect(find.textContaining('过滤'), findsNothing);
    });

    testWidgets('小屏加大字：不压缩行高，靠单一纵向滚动区到达全部条目', (WidgetTester tester) async {
      final FakePersonalTopTasksRepository repository =
          FakePersonalTopTasksRepository(saved: manyTasks(10));
      tester.view.physicalSize = const Size(360, 560);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: Builder(
            builder: (BuildContext context) {
              return MediaQuery(
                data: MediaQuery.of(context)
                    .copyWith(textScaler: const TextScaler.linear(1.6)),
                child: FieldPersonalTopTasksPage(repository: repository),
              );
            },
          ),
        ),
      );
      await tester.pump();
      await tester.pump(kAsyncSettle);

      final List<String> ids = <String>[for (int i = 1; i <= 10; i++) 't$i'];
      final ScrollController controller = tester
          .widget<ListView>(find.byKey(const Key('personal-top-tasks-list')))
          .controller!;

      // 只有一条纵向滚动区，反复下拉即可到达最后一条。
      // 起点取列表右侧的非文本区：行内单行文本的纵向识别器会接管文本上的拖动
      // （公共组件缺陷，已报父），这里用真实手势验证「能滚到底」而不掩盖它。
      final Rect listRect = tester.getRect(
        find.byKey(const Key('personal-top-tasks-list')),
      );
      final Offset dragStart = Offset(listRect.right - 8, listRect.center.dy);
      for (int i = 0; i < 10; i++) {
        await tester.dragFrom(dragStart, const Offset(0, -240));
        await tester.pump();
      }

      expect(controller.offset, greaterThan(0));
      expect(
        find.byKey(const Key('personal-top-tasks-item-t10')),
        findsOneWidget,
      );
      final List<String> visible = visibleOrder(tester, ids);
      expect(visible, isNotEmpty);
      expect(visible, ids.where(visible.contains).toList());
    });
  });
}
