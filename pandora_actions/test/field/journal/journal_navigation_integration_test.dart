import 'package:pandora_actions/field/features/journal/ui/journal_subordinate_page.dart';
import 'package:flutter/material.dart';
import 'package:pandora_actions/field/features/journal/domain/journal_draft.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';
import 'package:pandora_actions/field/features/journal/domain/journal_draft_store.dart';
import 'package:pandora_actions/field/features/journal/domain/journal_entry.dart';
import 'package:pandora_actions/field/features/journal/domain/journal_task_ref.dart';
import 'package:pandora_actions/field/features/journal/ui/journal_history_page.dart';
import 'package:pandora_actions/field/features/journal/ui/journal_read_page.dart';
import 'package:pandora_actions/field/navigation/field_branch.dart';
import 'package:pandora_actions/field/navigation/field_branch_visibility.dart';
import 'package:pandora_actions/field/navigation/field_routes.dart';
import 'package:pandora_actions/field/navigation/field_shell.dart';
import 'package:pandora_actions/field/pages/field_journal_page.dart';

import 'support/journal_test_support.dart';

/// 「真实导航壳 + 当前日志页面」的集成回归。
///
/// 路由拓扑与 `FieldApp` 当前一致（`field-navigation` 契约）：
/// * **详情与只读全文在根 Navigator**：压在外壳之上，`push` 进入、`pop` 回来源，
///   来源栈（日志页草稿、历史列表分页与滚动位置）必须原样保留；
/// * **历史列表是日志栏的栏内子路由**：栏内 `go` 前进。
///
/// 断言的是这个跳转语义本身（`GoRouter.canPop()`、外壳是否还在树里、来源页 State
/// 是否还在、列表位置是否不变），不是「回调被调用过」。
GoRouter buildJournalShellRouter({
  required FakeJournalRepository repository,
  required InMemoryJournalDraftStore draftStore,
  required TestJournalClock clock,
}) {
  return GoRouter(
    initialLocation: FieldRoutes.journal,
    routes: <RouteBase>[
      // 根 Navigator 上的 overlay（与 FieldApp 的注册位置一致）。
      GoRoute(
        path: FieldRoutes.taskDetail,
        builder: (BuildContext context, GoRouterState state) =>
            _TaskDetailStubPage(taskId: state.pathParameters['id'] ?? ''),
      ),
      GoRoute(
        path: FieldRoutes.journalHistoryDetail,
        builder: (BuildContext context, GoRouterState state) => JournalReadPage(
          journalId: state.pathParameters['id'] ?? '',
          repository: repository,
          clock: clock,
        ),
      ),
      // 五个顶层入口：这里只需要日志栏，但**分支下标**必须与外壳的
      // `FieldShellState.branchOrder`（主页/视图/日志/AI/我的）一致 —— 外壳按
      // 下标决定哪个栏可见，少放分支会把日志栏当成主页，页面会一直「不可见」。
      StatefulShellRoute.indexedStack(
        builder:
            (
              BuildContext context,
              GoRouterState state,
              StatefulNavigationShell navigationShell,
            ) => FieldShell(
              navigationShell: navigationShell,
              location: state.uri.toString(),
              openTaskCreate: () async {},
            ),
        branches: <StatefulShellBranch>[
          StatefulShellBranch(
            routes: <RouteBase>[
              GoRoute(
                path: FieldRoutes.home,
                builder: (BuildContext context, GoRouterState state) =>
                    const _OtherBranchStubPage(label: '主页（未使用）'),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: <RouteBase>[
              GoRoute(
                path: FieldRoutes.calendar,
                builder: (BuildContext context, GoRouterState state) =>
                    const _OtherBranchStubPage(label: '视图（未使用）'),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: <RouteBase>[
              GoRoute(
                path: FieldRoutes.journal,
                builder: (BuildContext context, GoRouterState state) =>
                    FieldBranchPageScope(
                      branch: FieldBranch.journal,
                      child: FieldJournalPage(
                        repository: repository,
                        clock: clock,
                        draftStore: draftStore,
                      ),
                    ),
                routes: <RouteBase>[
                  GoRoute(
                    path: 'subordinates',
                    builder: (context, state) => FieldBranchPageScope(
                      branch: FieldBranch.journal,
                      child: JournalSubordinatePage(repository: repository),
                    ),
                  ),
                  GoRoute(
                    path: 'history',
                    builder: (BuildContext context, GoRouterState state) =>
                        FieldBranchPageScope(
                          branch: FieldBranch.journal,
                          child: JournalHistoryPage(repository: repository),
                        ),
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: <RouteBase>[
              GoRoute(
                path: FieldRoutes.ai,
                builder: (BuildContext context, GoRouterState state) =>
                    const _OtherBranchStubPage(label: 'AI（未使用）'),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: <RouteBase>[
              GoRoute(
                path: FieldRoutes.profile,
                builder: (BuildContext context, GoRouterState state) =>
                    const _OtherBranchStubPage(label: '我的（未使用）'),
              ),
            ],
          ),
        ],
      ),
    ],
  );
}

Future<void> pumpShellRouter(WidgetTester tester, GoRouter router) async {
  tester.view.physicalSize = const Size(1200, 2700);
  tester.view.devicePixelRatio = 3.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp.router(theme: AppTheme.light(), routerConfig: router),
  );
  await tester.pumpAndSettle();
}

String currentLocation(GoRouter router) => router.state.uri.toString();

void main() {
  testWidgets('下级日志列表由保留路由直接进入并返回月历，保留草稿与位置', (tester) async {
    final repository = FakeJournalRepository(
      subordinates: journalTestSubordinates(count: 2),
    );
    final store = InMemoryJournalDraftStore();
    store.write(
      'anonymous',
      journalTestBusinessDate,
      JournalDraft(body: '待保存的正文', references: [sampleTask('t1')]),
    );
    final router = buildJournalShellRouter(
      repository: repository,
      draftStore: store,
      clock: TestJournalClock(journalTestInstant),
    );
    addTearDown(router.dispose);
    await pumpShellRouter(tester, router);
    await tester.tap(find.byTooltip('上个月'));
    await tester.pumpAndSettle();
    expect(find.text('2026年8月'), findsOneWidget);
    expect(repository.subordinateCallCount, 0);
    router.push(FieldRoutes.journalSubordinates);
    await tester.pumpAndSettle();
    expect(currentLocation(router), FieldRoutes.journalSubordinates);
    expect(find.text('下级日志'), findsOneWidget);
    expect(repository.subordinateCallCount, 1);
    router.pop();
    await tester.pumpAndSettle();
    expect(currentLocation(router), FieldRoutes.journal);
    expect(find.text('2026年8月'), findsOneWidget);
    expect(store.read('anonymous', journalTestBusinessDate)?.body, '待保存的正文');
    expect(
      store
          .read('anonymous', journalTestBusinessDate)
          ?.references
          .single
          .taskId,
      't1',
    );
    expect(find.byType(FieldShell), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('引用任务进任务详情再返回：详情 push 在外壳之上，来源与草稿都保留', (
    WidgetTester tester,
  ) async {
    final FakeJournalRepository repository = FakeJournalRepository(
      todayEntry: sampleEntry(
        id: 'jrn-1',
        worked: '已有原文',
        plan: '已有计划',
        references: <JournalTaskRef>[sampleTask('t1', title: '整理需求')],
      ),
    );
    final InMemoryJournalDraftStore draftStore = InMemoryJournalDraftStore();
    final GoRouter router = buildJournalShellRouter(
      repository: repository,
      draftStore: draftStore,
      clock: TestJournalClock(journalTestInstant),
    );
    addTearDown(router.dispose);

    await pumpShellRouter(tester, router);
    expect(currentLocation(router), FieldRoutes.journal);

    await tester.tap(find.byTooltip('创建日志'));
    await tester.pumpAndSettle();

    // 先留下一段未保存草稿。
    await tester.enterText(
      find.byKey(const Key('journal-body-field')),
      '未保存的工作',
    );
    await tester.pump();
    expect(draftStore.entryCount, 1);

    // 点引用任务标题 → 进任务详情。
    final Finder row = find.byKey(
      const ValueKey<String>('journal-reference-t1'),
    );
    expect(row, findsOneWidget);
    await tester.tap(
      find.descendant(of: row, matching: find.byType(GestureDetector)).first,
    );
    await tester.pumpAndSettle();

    expect(currentLocation(router), '/task/t1');
    expect(find.text('任务详情 t1'), findsOneWidget);
    // 关键：是 push 上来的 overlay，不是替换来源栈 —— 此刻可以 pop 回来源，
    // 且外壳与来源页仍挂载在 overlay 之下（被遮挡，故用 skipOffstage: false 断言挂载）。
    expect(router.canPop(), isTrue);
    expect(find.byType(FieldShell, skipOffstage: false), findsOneWidget);
    expect(find.byType(FieldJournalPage, skipOffstage: false), findsOneWidget);
    expect(find.text('未保存的工作', skipOffstage: false), findsOneWidget);

    // 用详情页页眉的返回动作回到来源。
    await tester.tap(
      find.descendant(
        of: find.byType(_TaskDetailStubPage),
        matching: find.byTooltip('返回上一页'),
      ),
    );
    await tester.pumpAndSettle();

    expect(currentLocation(router), FieldRoutes.journal);
    expect(find.text('未保存的工作'), findsOneWidget);
    // 往返没有触发保存，也没有因为重建而重新读取/丢草稿。
    expect(repository.saveCount, 0);
    expect(repository.todayLoadCount, 1);
    expect(draftStore.entryCount, 1);
  });

  testWidgets('历史列表进只读全文再返回：来源仍是历史列表，分页与滚动位置保留', (WidgetTester tester) async {
    const String readId = 'jrn-h44';
    final FakeJournalRepository repository = FakeJournalRepository(
      todayEntry: sampleEntry(id: 'jrn-1'),
      history: sampleHistory(count: 45),
      entries: <JournalEntry>[
        sampleEntry(
          id: readId,
          businessDate: journalTestBusinessDate.subtract(
            const Duration(days: 44),
          ),
          worked: '历史全文原文',
          plan: '历史计划',
        ),
      ],
    );
    final InMemoryJournalDraftStore draftStore = InMemoryJournalDraftStore();
    final GoRouter router = buildJournalShellRouter(
      repository: repository,
      draftStore: draftStore,
      clock: TestJournalClock(journalTestInstant),
    );
    addTearDown(router.dispose);

    await pumpShellRouter(tester, router);

    // 月历首页不再有历史按钮；历史列表保留为可直达的栏内子路由。
    router.go(FieldRoutes.journalHistory);
    await tester.pumpAndSettle();
    expect(currentLocation(router), FieldRoutes.journalHistory);
    expect(find.byType(FieldShell), findsOneWidget);
    expect(repository.historyOffsets, <int>[0]);

    // 按视口需求加载到第二页之后，并记录当前滚动位置。
    await scrollHistoryToEnd(tester);
    expect(repository.historyOffsets.length, greaterThanOrEqualTo(2));
    final ScrollController listController = historyScrollController(tester);
    final double offsetBefore = listController.offset;
    expect(offsetBefore, greaterThan(0));
    final int callsBefore = repository.historyCallCount;

    // 点当前可见条目 → 只读全文（根 Navigator overlay）。
    final Finder item = find.byKey(
      const ValueKey<String>('journal-history-item-$readId'),
    );
    expect(item, findsOneWidget);
    await tester.tap(item);
    await tester.pumpAndSettle();

    expect(currentLocation(router), '/journal/history/$readId');
    expect(find.textContaining('历史全文原文'), findsOneWidget);
    // 同样是 push 上来的 overlay：来源列表与外壳仍挂载（被遮挡），可 pop 回来源。
    expect(router.canPop(), isTrue);
    expect(find.byType(FieldShell, skipOffstage: false), findsOneWidget);
    expect(
      find.byType(JournalHistoryPage, skipOffstage: false),
      findsOneWidget,
    );

    // 用只读全文页眉的返回动作回到来源。
    await tester.tap(
      find.descendant(
        of: find.byType(JournalReadPage),
        matching: find.byTooltip('返回上一页'),
      ),
    );
    await tester.pumpAndSettle();

    expect(currentLocation(router), FieldRoutes.journalHistory);
    // 来源列表沿用已加载分页，滚动位置不变，也没有重新取第一页。
    final Finder listFinder = find.byKey(
      const PageStorageKey<String>('journal-history-list'),
    );
    final ListView listAfter = tester.widget<ListView>(listFinder);
    debugPrint(
      'DIAG after-pop: sameController=${identical(listAfter.controller, listController)} '
      'positions=${listController.positions.length} offset=${listController.offset} '
      'calls=${repository.historyCallCount}/$callsBefore '
      'items=${repository.historyOffsets}',
    );
    expect(historyScrollController(tester).offset, offsetBefore);
    expect(repository.historyCallCount, callsBefore);
    expect(repository.historyOffsets.last, isNot(0));
  });
}

/// 其它栏的占位页：本用例只走日志栏，它们不会被访问。
class _OtherBranchStubPage extends StatelessWidget {
  const _OtherBranchStubPage({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) =>
      Scaffold(body: Center(child: Text(label)));
}

/// 任务详情占位页：只用它验证「详情压在外壳之上、页眉返回回到来源」。
///
/// 真实任务详情归 `frontend--field-task-detail`；本页只关心日志页发出的导航语义。
class _TaskDetailStubPage extends StatelessWidget {
  const _TaskDetailStubPage({required this.taskId});

  final String taskId;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: PageHeader(showBack: true),
      body: Center(child: Text('任务详情 $taskId')),
    );
  }
}
