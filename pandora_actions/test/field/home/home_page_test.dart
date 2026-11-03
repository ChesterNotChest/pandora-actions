import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/field/features/home/home_expanded_page.dart';
import 'package:go_router/go_router.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';
import 'package:pandora_actions/field/features/home/home_grid.dart';
import 'package:pandora_actions/field/features/home/home_models.dart';
import 'package:pandora_actions/field/features/home/home_repository.dart';
import 'package:pandora_actions/field/features/home/pending_review_probe.dart';
import 'package:pandora_actions/field/features/home/home_tiles.dart';
import 'package:pandora_actions/field/features/journal/domain/journal_entry.dart';
import 'package:pandora_actions/field/features/journal/domain/journal_draft_store.dart';
import 'package:pandora_actions/field/features/journal/journal_draft_scope.dart';
import 'package:pandora_actions/field/features/journal/ui/journal_read_page.dart';
import 'package:pandora_actions/field/navigation/field_branch.dart';
import 'package:pandora_actions/field/navigation/field_page_actions.dart';
import 'package:pandora_actions/field/navigation/field_page_visibility.dart';
import 'package:pandora_actions/field/navigation/field_routes.dart';
import 'package:pandora_actions/field/navigation/journal_face.dart';
import 'package:pandora_actions/field/pages/field_home_page.dart';
import 'package:pandora_actions/field/pages/field_task_detail_page.dart';

import '../journal/support/journal_test_support.dart'
    show
        FakeAnnotationRepository,
        FakeJournalRepository,
        PushingJournalNavigator,
        TestJournalClock,
        journalTestBusinessDate,
        journalTestInstant,
        sampleEntry;

/// 主页的实际交互与版式行为：四宫格在任何状态下成立、四格独立读取、
/// 点击任务进入完整详情（不弹窗、不就地展开）、日志摘要进入只读全文、
/// 主页不可编辑、刷新与重试的真实效果。
///
/// 刻意不用 `pumpAndSettle`：加载态有进行中动画、单行文本有自动滚动计时器，
/// 「永不 settle」本身不是缺陷，用固定帧推进即可。
void main() {
  group('四宫格版式', () {
    testWidgets('四格使用固定大标题与位置，不出现旧口径标题', (WidgetTester tester) async {
      await tester.pumpWidget(host(_readyRepository()));
      await _flush(tester);

      for (final HomeSectionId id in HomeSectionId.values) {
        expect(_titleOf(id), findsOneWidget, reason: id.name);
      }
      // 位置：左上 / 右上 / 左下 / 右下。
      expect(
        _rectOf(tester, HomeSectionId.companyGoals).left,
        lessThan(_rectOf(tester, HomeSectionId.companyTasks).left),
      );
      expect(
        _rectOf(tester, HomeSectionId.companyGoals).top,
        _rectOf(tester, HomeSectionId.companyTasks).top,
      );
      expect(
        _rectOf(tester, HomeSectionId.myRelatedTasks).top,
        greaterThan(_rectOf(tester, HomeSectionId.companyGoals).top),
      );
      expect(
        _rectOf(tester, HomeSectionId.recentJournals).left,
        greaterThan(_rectOf(tester, HomeSectionId.myRelatedTasks).left),
      );

      // 旧的来源 / 优先级 / 重要紧急分类不再出现。
      for (final String legacy in <String>['来源', '优先级', '重要紧急', '重要', '紧急']) {
        expect(find.textContaining(legacy), findsNothing, reason: legacy);
      }
    });

    testWidgets('fourQuadrantTitlesAndPositionsRemain', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(host(_readyRepository()));
      await _flush(tester);

      for (final HomeSectionId id in HomeSectionId.values) {
        expect(_titleOf(id), findsOneWidget, reason: id.name);
      }
      expect(
        _rectOf(tester, HomeSectionId.companyGoals).left,
        lessThan(_rectOf(tester, HomeSectionId.companyTasks).left),
      );
      expect(
        _rectOf(tester, HomeSectionId.companyGoals).top,
        _rectOf(tester, HomeSectionId.companyTasks).top,
      );
      expect(
        _rectOf(tester, HomeSectionId.myRelatedTasks).top,
        greaterThan(_rectOf(tester, HomeSectionId.companyGoals).top),
      );
      expect(
        _rectOf(tester, HomeSectionId.recentJournals).left,
        greaterThan(_rectOf(tester, HomeSectionId.myRelatedTasks).left),
      );
      expect(find.text('目标 g1'), findsOneWidget);
      expect(find.text('任务 t1'), findsOneWidget);
      expect(find.text('任务 r1'), findsOneWidget);
      expect(find.text('j1 的日志原文'), findsOneWidget);
      for (final String legacy in <String>['来源', '优先级', '重要紧急']) {
        expect(find.textContaining(legacy), findsNothing, reason: legacy);
      }
    });

    testWidgets('四格严格等大定高', (WidgetTester tester) async {
      await tester.pumpWidget(host(_readyRepository()));
      await _flush(tester);

      final Size first = _sizeOf(tester, HomeSectionId.companyGoals);
      for (final HomeSectionId id in HomeSectionId.values) {
        expect(_sizeOf(tester, id), first, reason: id.name);
      }
      expect(first.width, greaterThan(0));
      expect(first.height, greaterThan(0));
    });

    testWidgets('首页无完整页眉：保留通知操作区，四区从其下开始', (WidgetTester tester) async {
      await tester.pumpWidget(host(_readyRepository()));
      await _flush(tester);

      expect(find.byType(PageHeader), findsNothing);
      final Finder frame = find.byType(FieldPageFrame);
      final Scaffold scaffold = tester.widget<Scaffold>(
        find.descendant(of: frame, matching: find.byType(Scaffold)),
      );
      expect(scaffold.appBar, isNull);

      final Finder topAction = find.byKey(FieldHomePage.topActionKey);
      expect(topAction, findsOneWidget);
      expect(tester.getSize(topAction).height, 60);
      expect(find.byTooltip('新建任务'), findsNothing);
      expect(
        tester.getRect(topAction).bottom,
        lessThanOrEqualTo(tester.getRect(find.byType(HomeFourGrid)).top + 0.5),
      );
    });

    testWidgets('首页不再提供新建任务入口，传入动作也不渲染加号', (WidgetTester tester) async {
      int created = 0;
      final FieldPageActions actions = FieldPageActions(
        openTaskDetail: (_) {},
        openJournalDetail: (_) {},
        setJournalFace: (_) {},
        goToBranch: (_) {},
        openTaskCreate: () => created++,
      );
      await tester.pumpWidget(host(_readyRepository(), actions: actions));
      await _flush(tester);

      expect(find.byType(PageHeader), findsNothing);
      expect(find.byTooltip('新建任务'), findsNothing);

      // 入口撤掉后，24px 顶部留白仍保留，四区起点不随之跳动。
      final Rect topAction = tester.getRect(
        find.byKey(FieldHomePage.topActionKey),
      );
      expect(topAction.height, 60);
      expect(
        tester.getRect(find.byType(HomeFourGrid)).top,
        closeTo(topAction.bottom, 1),
      );
      expect(created, 0);
    });

    testWidgets('加载中仍是四宫格，四个标题都在', (WidgetTester tester) async {
      // 让四格都停留在「读取中」一小段时间，再让它们完成：
      // 测试结束时不允许留下未触发的计时器。
      const Duration slow = Duration(milliseconds: 400);
      final FakeHomeRepository repo = FakeHomeRepository();
      // 用独立赋值而不是级联：级联里 `..x = () => expr` 后面的 `..y`
      // 会被解析成 `expr` 的级联（闭包体吞掉下一行），必须避免。
      // 延迟完成的必须是**真实空结果**：省略 computation 的
      // `Future<T>.delayed` 会以 null 完成，对非空类型是运行时错误，不是空态。
      repo.onGoals = () => _slowEmpty<HomeGoalSummary>(slow);
      repo.onCompanyTasks = () => _slowEmpty<HomeTaskSummary>(slow);
      repo.onRelated = () => _slowEmpty<HomeTaskSummary>(slow);
      repo.onJournals = () => _slowEmpty<HomeJournalSummary>(slow);
      await tester.pumpWidget(host(repo));
      await tester.pump();

      for (final HomeSectionId id in HomeSectionId.values) {
        expect(_titleOf(id), findsOneWidget, reason: id.name);
      }
      expect(find.text('正在读取'), findsNWidgets(4));
      _expectFourEqualCells(tester);

      // 读取完成后仍是四宫格（真实空态）。
      await tester.pump(const Duration(milliseconds: 500));
      await _flush(tester);
      expect(find.text('暂无内容'), findsNWidgets(3));
      expect(
        find.text(HomeSectionId.recentJournals.emptyTitle),
        findsOneWidget,
      );
      // 空结果不是失败：不出现可见的「重新读取」按钮。
      expect(find.text('重新读取'), findsNothing);
      expect(find.byType(PaperButton), findsNothing);
      _expectFourEqualCells(tester);
    });

    testWidgets('全部失败时四格原位显示失败与重试，其他格不被顶掉', (WidgetTester tester) async {
      final FakeHomeRepository repo = FakeHomeRepository()
        ..goalsError = const FieldHomeFailure(HomeFailureKind.unknown, '读取失败 A')
        ..companyTasksError = const FieldHomeFailure(
          HomeFailureKind.unknown,
          '读取失败 B',
        )
        ..relatedError = const FieldHomeFailure(
          HomeFailureKind.unknown,
          '读取失败 C',
        )
        ..journalError = const FieldHomeFailure(
          HomeFailureKind.unknown,
          '读取失败 D',
        );
      await tester.pumpWidget(host(repo));
      await _flush(tester);

      for (final HomeSectionId id in HomeSectionId.values) {
        expect(_titleOf(id), findsOneWidget, reason: id.name);
      }
      expect(find.text('读取失败'), findsNWidgets(4));
      expect(find.text('重新读取'), findsNWidgets(4));
      _expectFourEqualCells(tester);
    });

    testWidgets('未连接真实仓库时四格真实失败，不冒充空态，也不暴露实现细节', (WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(theme: AppTheme.light(), home: const FieldHomePage()),
      );
      await _flush(tester);

      // 明确失败：四格都给出失败标题、用户可读的说明与重试入口。
      expect(find.text('读取失败'), findsNWidgets(4));
      expect(find.text('重新读取'), findsNWidgets(4));
      expect(find.text(FieldHomeFailure.unavailableMessage), findsNWidgets(4));
      // 页面文字里不出现接口/契约/OpenAPI/模因数据/异常类名等实现细节。
      for (final String jargon in _implementationJargon) {
        expect(find.textContaining(jargon), findsNothing, reason: jargon);
      }
      // 空态文案不得出现：失败不是「没有数据」。
      for (final HomeSectionId id in HomeSectionId.values) {
        expect(find.text(id.emptyMessage), findsNothing, reason: id.name);
      }
      _expectFourEqualCells(tester);
    });

    testWidgets('未知异常只显示产品文案：异常原文与类名不上屏', (WidgetTester tester) async {
      final FakeHomeRepository repo = FakeHomeRepository()
        ..relatedError = StateError('内部细节 SECRET，表 task_user');
      await tester.pumpWidget(host(repo));
      await _flush(tester);

      expect(find.text(FieldHomeFailure.unknownMessage), findsOneWidget);
      expect(find.text('读取失败'), findsOneWidget);
      for (final String leak in <String>[
        'SECRET',
        'task_user',
        'StateError',
        ..._implementationJargon,
      ]) {
        expect(find.textContaining(leak), findsNothing, reason: leak);
      }
    });

    testWidgets('小屏下仍是四宫格且四格等大', (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1080, 1920);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(host(_readyRepository()));
      await _flush(tester);

      for (final HomeSectionId id in HomeSectionId.values) {
        expect(_titleOf(id), findsOneWidget, reason: id.name);
      }
      _expectFourEqualCells(tester);
      // 四格都在屏幕内，没有被挤出视口。
      final Rect screen = Offset.zero & tester.view.physicalSize / 3;
      for (final HomeSectionId id in HomeSectionId.values) {
        expect(
          screen.contains(_rectOf(tester, id).center),
          isTrue,
          reason: id.name,
        );
      }

      await tester.pumpWidget(const SizedBox.shrink());
    });
  });

  group('四格读取状态互不替代', () {
    testWidgets('一格失败、一格空、两格成功：四种呈现同时在场', (WidgetTester tester) async {
      final FakeHomeRepository repo = FakeHomeRepository()
        ..goals =
            <HomeGoalSummary>[] // 真实空态
        ..companyTasksError = const FieldHomeFailure(
          HomeFailureKind.unknown,
          '任务暂时读不到，请稍后重试。',
          code: 'INTERNAL_ERROR',
        )
        ..related = <HomeTaskSummary>[sampleTask('r1')]
        ..journals = <HomeJournalSummary>[
          sampleJournal('j1', DateTime(2026, 9, 20)),
        ];
      await tester.pumpWidget(host(repo));
      await _flush(tester);

      // 空态：该格自己的空态说明，不是失败文案。
      expect(
        find.text(HomeSectionId.companyGoals.emptyMessage),
        findsOneWidget,
      );
      expect(find.text('读取失败'), findsOneWidget);
      expect(find.text('任务暂时读不到，请稍后重试。'), findsOneWidget);
      // 失败格保留可见重试；空态格没有可见重试。
      expect(find.text('重新读取'), findsOneWidget);
      expect(
        find.descendant(
          of: _cellOf(HomeSectionId.companyGoals),
          matching: find.byType(PaperButton),
        ),
        findsNothing,
      );
      // 错误码只作诊断，不进页面。
      expect(find.textContaining('INTERNAL_ERROR'), findsNothing);
      // 成功的两格继续展示有效内容。
      expect(find.text('任务 r1'), findsOneWidget);
      expect(find.text('j1 的日志原文'), findsOneWidget);
      for (final HomeSectionId id in HomeSectionId.values) {
        expect(_titleOf(id), findsOneWidget, reason: id.name);
      }
      _expectFourEqualCells(tester);
    });

    testWidgets('单格重试只重读该格，其他格内容不变', (WidgetTester tester) async {
      final FakeHomeRepository repo = FakeHomeRepository()
        ..goals = <HomeGoalSummary>[sampleGoal('g1')]
        ..companyTasksError = const FieldHomeFailure(
          HomeFailureKind.unknown,
          '本次读取失败',
        )
        ..related = <HomeTaskSummary>[sampleTask('r1')];
      await tester.pumpWidget(host(repo));
      await _flush(tester);
      expect(repo.goalsCalls, 1);
      expect(repo.companyTaskCalls, 1);

      // 让公司任务这次能成功，然后只点该格的重试。
      repo.companyTasksError = null;
      repo.companyTasks = <HomeTaskSummary>[
        sampleTask('t1', dueAt: DateTime(2026, 9, 22)),
      ];
      await tester.tap(
        find.descendant(
          of: _cellOf(HomeSectionId.companyTasks),
          matching: find.text('重新读取'),
        ),
      );
      await _flush(tester);

      expect(repo.companyTaskCalls, 2);
      expect(repo.goalsCalls, 1);
      expect(repo.relatedCalls, 1);
      expect(repo.journalCalls, 1);
      expect(find.text('任务 t1'), findsOneWidget);
      expect(find.text('目标 g1'), findsOneWidget);
      expect(find.text('任务 r1'), findsOneWidget);
    });
  });

  group('只读与详情跳转', () {
    testWidgets('点击任务项打开完整详情：整块可点、不弹窗、不就地展开', (WidgetTester tester) async {
      final opened = <String>[];
      final repo = FakeHomeRepository()
        ..companyTasks = [
          sampleTask('t1', dueAt: DateTime(2026, 9, 21)),
          sampleTask('t2', dueAt: DateTime(2026, 9, 22)),
        ];
      await tester.pumpWidget(host(repo, actions: _spy(tasks: opened)));
      await _flush(tester);
      final before = {
        for (final id in HomeSectionId.values) id: _rectOf(tester, id),
      };
      await tester.tap(find.text('任务 t1'));
      await tester.pumpAndSettle();
      expect(opened, isEmpty);
      expect(find.byType(HomeExpandedPage), findsOneWidget);
      await tester.tap(find.text('任务 t1').last);
      await tester.pumpAndSettle();
      expect(find.byType(FieldTaskDetailPage), findsOneWidget);
      expect(find.byType(Dialog), findsNothing);
      Navigator.of(tester.element(find.byType(FieldTaskDetailPage))).pop();
      await tester.pumpAndSettle();
      expect(find.byType(HomeExpandedPage), findsOneWidget);
      await tester.tap(find.text('任务 t2').last);
      await tester.pumpAndSettle();
      expect(find.byType(FieldTaskDetailPage), findsOneWidget);
      Navigator.of(tester.element(find.byType(FieldTaskDetailPage))).pop();
      await tester.pumpAndSettle();
      Navigator.of(tester.element(find.byType(HomeExpandedPage))).pop();
      await tester.pumpAndSettle();
      for (final id in HomeSectionId.values) {
        expect(_rectOf(tester, id), before[id]);
      }
    });

    testWidgets('已关闭/待审核任务不进入任务格，页面不显示可见状态字', (WidgetTester tester) async {
      final FakeHomeRepository repo = FakeHomeRepository()
        ..companyTasks = <HomeTaskSummary>[
          sampleTask(
            't9',
            status: TaskStatus.closed,
            dueAt: DateTime(2026, 9, 22),
          ),
          sampleTask(
            't10',
            status: TaskStatus.pendingReview,
            dueAt: DateTime(2026, 9, 23),
          ),
          sampleTask('t11', dueAt: DateTime(2026, 9, 24)),
        ]
        ..related = <HomeTaskSummary>[
          sampleTask('r9', status: TaskStatus.closed),
          sampleTask('r10', status: TaskStatus.rejected),
          sampleTask('r11'),
        ];
      await tester.pumpWidget(host(repo));
      await _flush(tester);

      // 任务格只展示进行中；非进行中任务被过滤，不以其它状态补位。
      expect(find.text('任务 t9'), findsNothing);
      expect(find.text('任务 t10'), findsNothing);
      expect(find.text('任务 t11'), findsOneWidget);
      expect(find.text('任务 r9'), findsNothing);
      expect(find.text('任务 r10'), findsNothing);
      expect(find.text('任务 r11'), findsOneWidget);
      // 四种状态的可见标签都已移除，不把状态伪装成进行中。
      expect(find.text('已关闭'), findsNothing);
      expect(find.text('待审核'), findsNothing);
      expect(find.text('已驳回'), findsNothing);
      expect(find.text('进行中'), findsNothing);
    });

    testWidgets('点击日志摘要进入只读全文（复用日志子路由动作）', (WidgetTester tester) async {
      final List<String> openedJournals = <String>[];
      final FakeHomeRepository repo = FakeHomeRepository()
        ..journals = <HomeJournalSummary>[
          sampleJournal('j1', DateTime(2026, 9, 20)),
        ];
      await tester.pumpWidget(
        host(repo, actions: _spy(journals: openedJournals)),
      );
      await _flush(tester);

      await tester.tap(find.text('j1 的日志原文'));
      await tester.pump();

      expect(openedJournals, <String>['j1']);
      // 主页没有就地编辑入口，也没有把日志变成可编辑控件。
      expect(find.byType(EditableText), findsNothing);
      expect(find.byType(TextField), findsNothing);
    });

    testWidgets('今天没有日志时是友善空态，写日志入口走既有导航', (WidgetTester tester) async {
      JournalFace? face;
      FieldBranch? branch;
      final FieldPageActions actions = FieldPageActions(
        openTaskDetail: (_) {},
        openJournalDetail: (_) {},
        setJournalFace: (JournalFace value) => face = value,
        goToBranch: (FieldBranch value) => branch = value,
      );
      await tester.pumpWidget(host(FakeHomeRepository(), actions: actions));
      await _flush(tester);

      final Finder cell = _cellOf(HomeSectionId.recentJournals);
      expect(
        find.descendant(of: cell, matching: find.text('今天还没有写日志')),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: cell,
          matching: find.text(HomeSectionId.recentJournals.emptyMessage),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(of: cell, matching: find.textContaining('缺失')),
        findsNothing,
      );
      expect(find.text('重新读取'), findsNothing);
      final Finder write = find.widgetWithText(PaperButton, '写今天的日志');
      expect(write, findsOneWidget);

      await tester.tap(write);
      await tester.pump();
      expect(face, JournalFace.journal);
      expect(branch, FieldBranch.journal);
    });

    testWidgets('todaySummaryOpensFullTextWithTodayOnlyEdit', (
      WidgetTester tester,
    ) async {
      final List<String> openedJournals = <String>[];
      final FakeHomeRepository repo = FakeHomeRepository()
        ..journals = <HomeJournalSummary>[
          sampleJournal('today', DateTime(2026, 9, 20)),
          sampleJournal('yesterday', DateTime(2026, 9, 19)),
        ];
      await tester.pumpWidget(
        host(repo, actions: _spy(journals: openedJournals)),
      );
      await _flush(tester);

      expect(find.text('today 的日志原文'), findsOneWidget);
      expect(find.text('yesterday 的日志原文'), findsNothing);
      await tester.tap(find.text('today 的日志原文'));
      await tester.pump();
      expect(openedJournals, <String>['today']);
      // 首页本身没有编辑入口；今天全文的编辑资格由全文页按日期决定。
      expect(find.byType(TextField), findsNothing);
    });

    testWidgets('summaryReadKeepsDraftAndLimitsEditToToday', (
      WidgetTester tester,
    ) async {
      tester.view.physicalSize = const Size(900, 1400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      final GlobalKey<NavigatorState> navigatorKey =
          GlobalKey<NavigatorState>();
      final InMemoryJournalDraftStore draftStore = InMemoryJournalDraftStore();
      final FakeJournalRepository journalRepository = FakeJournalRepository(
        todayEntry: sampleEntry(
          id: 'today',
          businessDate: journalTestBusinessDate,
          body: '今天全文',
          isOwn: true,
        ),
        entries: <JournalEntry>[
          sampleEntry(
            id: 'history',
            businessDate: journalTestBusinessDate.subtract(
              const Duration(days: 1),
            ),
            body: '历史全文',
            isOwn: true,
          ),
        ],
      );
      final FakeAnnotationRepository annotations = FakeAnnotationRepository();
      final FakeHomeRepository homeRepository = FakeHomeRepository()
        ..journals = <HomeJournalSummary>[
          sampleJournal('today', DateTime(2026, 9, 1)),
        ];

      MaterialPageRoute<void> readRoute(String id) => MaterialPageRoute<void>(
        builder: (_) => JournalReadPage(
          journalId: id,
          repository: journalRepository,
          clock: TestJournalClock(journalTestInstant),
          navigator: const PushingJournalNavigator(),
          annotationRepository: annotations,
        ),
      );

      await tester.pumpWidget(
        JournalDraftScope(
          store: draftStore,
          child: MaterialApp(
            theme: AppTheme.light(),
            navigatorKey: navigatorKey,
            home: FieldPageActionsScope(
              actions: FieldPageActions(
                openTaskDetail: (_) {},
                openJournalDetail: (String id) {
                  navigatorKey.currentState!.push<void>(readRoute(id)).ignore();
                },
                setJournalFace: (_) {},
                goToBranch: (_) {},
              ),
              child: FieldHomePage(
                repository: homeRepository,
                clock: FixedHomeClock(DateTime(2026, 9, 1)),
              ),
            ),
          ),
        ),
      );
      await _flush(tester);

      expect(find.text('today 的日志原文'), findsOneWidget);
      final Finder summaryTile = find.ancestor(
        of: find.text('today 的日志原文'),
        matching: find.byType(HomeJournalTile),
      );
      expect(summaryTile, findsOneWidget);
      await tester.ensureVisible(summaryTile);
      await tester.tap(
        find.descendant(of: summaryTile, matching: find.byType(InkWell)).first,
      );
      await tester.pumpAndSettle();
      expect(find.byType(JournalReadPage), findsOneWidget);
      expect(find.text('修改日志'), findsOneWidget);

      await tester.tap(find.byKey(const Key('journal-read-edit-button')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('journal-body-field')), findsOneWidget);
      await tester.enterText(
        find.byKey(const Key('journal-body-field')),
        '未保存草稿',
      );
      await tester.pump();
      expect(draftStore.entryCount, 1);

      await tester.tap(find.byTooltip('返回上一页'));
      await tester.pumpAndSettle();
      expect(find.byType(JournalReadPage), findsOneWidget);
      await tester.tap(find.byTooltip('返回上一页'));
      await tester.pumpAndSettle();
      expect(find.text('公司十大任务'), findsOneWidget);
      expect(
        draftStore.read('anonymous', journalTestBusinessDate)?.body,
        '未保存草稿',
      );

      navigatorKey.currentState!.push<void>(readRoute('history')).ignore();
      await tester.pumpAndSettle();
      expect(find.text('历史全文'), findsOneWidget);
      expect(find.text('修改日志'), findsNothing);
      expect(
        draftStore.read('anonymous', journalTestBusinessDate)?.body,
        '未保存草稿',
      );
    });

    testWidgets('missingTodayJournalShowsFriendlyEmptyWithoutRetry', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(host(FakeHomeRepository()));
      await _flush(tester);
      expect(find.text('今天还没有写日志'), findsOneWidget);
      expect(find.text('重新读取'), findsNothing);
    });

    testWidgets('右下只展示今天的一条日志，历史不入格', (WidgetTester tester) async {
      final List<String> openedJournals = <String>[];
      final FakeHomeRepository repo = FakeHomeRepository()
        ..journals = <HomeJournalSummary>[
          sampleJournal('j1', DateTime(2026, 9, 20)),
          sampleJournal('j2', DateTime(2026, 9, 19)),
        ];
      await tester.pumpWidget(
        host(repo, actions: _spy(journals: openedJournals)),
      );
      await _flush(tester);

      expect(find.byType(HomeJournalTile), findsOneWidget);
      expect(find.text('j1 的日志原文'), findsOneWidget);
      expect(find.text('j2 的日志原文'), findsNothing);

      await tester.tap(find.text('j1 的日志原文'));
      await tester.pump();
      expect(openedJournals, <String>['j1']);
    });

    testWidgets('主页不提供编辑与「全部」入口', (WidgetTester tester) async {
      await tester.pumpWidget(host(_readyRepository()));
      await _flush(tester);

      expect(find.byType(EditableText), findsNothing);
      expect(find.byType(TextField), findsNothing);
      expect(find.byType(TextFormField), findsNothing);
      expect(find.byType(PaperTextField), findsNothing);
      for (final String forbidden in <String>[
        '全部',
        '查看全部',
        '编辑',
        '保存',
        '新增',
        '删除',
      ]) {
        expect(find.textContaining(forbidden), findsNothing, reason: forbidden);
      }
    });

    testWidgets('没有导航外壳时如实提示不可用，不假装跳转成功', (WidgetTester tester) async {
      await tester.pumpWidget(host(_readyRepository()));
      await _flush(tester);
      await tester.tap(_titleOf(HomeSectionId.myRelatedTasks));
      await tester.pumpAndSettle();
      expect(find.byType(HomeExpandedPage), findsOneWidget);
      expect(find.text('任务 r1'), findsOneWidget);
      expect(find.byType(Dialog), findsNothing);
    });
  });

  group('真实路由下的进入与返回', () {
    testWidgets('点击任务经路由进入详情页，返回后仍是四宫格、位置与滚动保留且不重复读取', (
      WidgetTester tester,
    ) async {
      final repo = FakeHomeRepository()
        ..related = [for (int i = 1; i <= 12; i++) sampleTask('r$i')];
      final router = _router(repo);
      addTearDown(router.dispose);
      await tester.pumpWidget(
        MaterialApp.router(theme: AppTheme.light(), routerConfig: router),
      );
      await _flush(tester);
      await tester.tap(_titleOf(HomeSectionId.myRelatedTasks));
      await tester.pumpAndSettle();
      final list = find
          .descendant(
            of: find.byType(HomeExpandedPage),
            matching: find.byType(Scrollable),
          )
          .first;
      await tester.scrollUntilVisible(
        find.text('任务 r8'),
        100,
        scrollable: list,
      );
      await tester.pumpAndSettle();
      final offset = tester.state<ScrollableState>(list).position.pixels;
      await tester.tap(find.text('任务 r8'));
      await tester.pumpAndSettle();
      expect(find.byType(FieldTaskDetailPage), findsOneWidget);
      Navigator.of(tester.element(find.byType(FieldTaskDetailPage))).pop();
      await tester.pumpAndSettle();
      expect(find.byType(HomeExpandedPage), findsOneWidget);
      expect(
        tester.state<ScrollableState>(list).position.pixels,
        closeTo(offset, 0.5),
      );
      Navigator.of(tester.element(find.byType(HomeExpandedPage))).pop();
      await tester.pumpAndSettle();
      _expectFourEqualCells(tester);
    });

    testWidgets('点击日志摘要进入日志只读全文路由', (WidgetTester tester) async {
      final FakeHomeRepository repo = FakeHomeRepository()
        ..journals = <HomeJournalSummary>[
          sampleJournal('j7', DateTime(2026, 9, 20)),
        ];
      final GoRouter router = _router(repo);
      addTearDown(router.dispose);
      await tester.pumpWidget(
        MaterialApp.router(theme: AppTheme.light(), routerConfig: router),
      );
      await _flush(tester);

      await tester.tap(find.text('j7 的日志原文'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      expect(find.text('日志全文页 j7'), findsOneWidget);

      router.pop();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(_titleOf(HomeSectionId.recentJournals), findsOneWidget);
    });
  });

  group('刷新与重试', () {
    testWidgets('格内从中段下滑到顶仅滚当前栏目，不拖动整页或触发刷新', (WidgetTester tester) async {
      final repo = FakeHomeRepository()
        ..related = [for (int i = 1; i <= 12; i++) sampleTask('r$i')];
      await tester.pumpWidget(host(repo));
      await _flush(tester);
      final cell = _cellOf(HomeSectionId.myRelatedTasks);
      expect(
        find.descendant(of: cell, matching: find.byType(Scrollable)),
        findsNothing,
      );
      final before = _rectOf(tester, HomeSectionId.companyGoals);
      await tester.dragFrom(tester.getCenter(cell), const Offset(0, -150));
      await _flush(tester);
      expect(_rectOf(tester, HomeSectionId.companyGoals), before);
      expect(repo.relatedCalls, 1);
      expect(
        find.descendant(of: cell, matching: find.textContaining('+')),
        findsOneWidget,
      );
    });

    testWidgets('空态也能下拉刷新，四格分别重新读取且仍是四宫格', (WidgetTester tester) async {
      final FakeHomeRepository repo = FakeHomeRepository();
      await tester.pumpWidget(host(repo));
      await _flush(tester);
      expect(find.text('暂无内容'), findsNWidgets(3));
      expect(
        find.text(HomeSectionId.recentJournals.emptyTitle),
        findsOneWidget,
      );
      expect(repo.goalsCalls, 1);
      expect(repo.companyTaskCalls, 1);
      expect(repo.relatedCalls, 1);
      expect(repo.journalCalls, 1);

      // 从**左上格**的空态文字处下拉超过共用阈值（72）后释放：
      // 用该格内的空态文字起手，触点落在卡片内（不是页面空白）。
      await tester.dragFrom(
        tester.getCenter(
          find.descendant(
            of: _cellOf(HomeSectionId.companyGoals),
            matching: find.text('暂无内容'),
          ),
        ),
        const Offset(0, 240),
      );
      await _flush(tester);

      expect(repo.goalsCalls, 2);
      expect(repo.companyTaskCalls, 2);
      expect(repo.relatedCalls, 2);
      expect(repo.journalCalls, 2);
      _expectFourEqualCells(tester);
      // 收尾：让刷新指示的回弹动画结束。
      await tester.pump(const Duration(milliseconds: 300));
    });

    testWidgets('下拉刷新期间与结束后，格内已滚到的位置保持不变', (WidgetTester tester) async {
      final repo = FakeHomeRepository()
        ..related = [for (int i = 1; i <= 10; i++) sampleTask('r$i')];
      await tester.pumpWidget(host(repo));
      await _flush(tester);
      await tester.tap(_titleOf(HomeSectionId.myRelatedTasks));
      await tester.pumpAndSettle();
      final list = find
          .descendant(
            of: find.byType(HomeExpandedPage),
            matching: find.byType(Scrollable),
          )
          .first;
      await tester.drag(list, const Offset(0, -200));
      await tester.pumpAndSettle();
      final offset = tester.state<ScrollableState>(list).position.pixels;
      final frame = tester.widget<FieldPageFrame>(
        find.descendant(
          of: find.byType(HomeExpandedPage),
          matching: find.byType(FieldPageFrame),
        ),
      );
      await frame.onRefresh!();
      await tester.pumpAndSettle();
      expect(
        tester.state<ScrollableState>(list).position.pixels,
        closeTo(offset, 0.5),
      );
      expect(repo.relatedCalls, greaterThan(1));
    });

    testWidgets('刷新失败时旧内容仍可读并明确标识本次失败', (WidgetTester tester) async {
      final FakeHomeRepository repo = _readyRepository();
      await tester.pumpWidget(host(repo));
      await _flush(tester);
      expect(find.text('目标 g1'), findsOneWidget);

      // 通过页面接在框架上的刷新入口触发（与下拉手势同一动作）。
      repo.goalsError = const FieldHomeFailure(
        HomeFailureKind.unknown,
        '网络不可达',
      );
      final FieldPageFrame frame = tester.widget<FieldPageFrame>(
        find.byType(FieldPageFrame),
      );
      expect(frame.onRefresh, isNotNull);
      await frame.onRefresh!();
      await _flush(tester);

      // 旧内容保留 + 本次失败可识别。
      expect(find.text('目标 g1'), findsOneWidget);
      expect(find.textContaining('本次刷新失败'), findsOneWidget);
      expect(find.textContaining('网络不可达'), findsOneWidget);
      // 其他格成功刷新，仍旧展示内容。
      expect(find.text('任务 t1'), findsOneWidget);
      _expectFourEqualCells(tester);

      // 从标识里重试：只重读该格，标识消失、内容更新。
      repo.goalsError = null;
      repo.goals = <HomeGoalSummary>[sampleGoal('g2')];
      await tester.tap(
        find.descendant(
          of: _cellOf(HomeSectionId.companyGoals),
          matching: find.text('重试'),
        ),
      );
      await _flush(tester);
      expect(find.text('目标 g2'), findsOneWidget);
      expect(find.textContaining('本次刷新失败'), findsNothing);
      expect(repo.goalsCalls, 3);
      expect(repo.companyTaskCalls, 2);
    });

    testWidgets('注入另一个仓库实例后重新读取，页面构造不变', (WidgetTester tester) async {
      await tester.pumpWidget(host(_readyRepository()));
      await _flush(tester);
      expect(find.text('目标 g1'), findsOneWidget);

      final FakeHomeRepository replacement = FakeHomeRepository()
        ..goals = <HomeGoalSummary>[sampleGoal('g9')]
        ..companyTasks = <HomeTaskSummary>[
          sampleTask('t9', dueAt: DateTime(2026, 9, 22)),
        ]
        ..related = <HomeTaskSummary>[sampleTask('r9')]
        ..journals = <HomeJournalSummary>[
          sampleJournal('j9', DateTime(2026, 9, 20)),
        ];
      await tester.pumpWidget(host(replacement));
      await _flush(tester);

      expect(replacement.goalsCalls, 1);
      expect(find.text('目标 g9'), findsOneWidget);
      expect(find.text('目标 g1'), findsNothing);
      expect(find.byType(Dialog), findsNothing);
    });

    testWidgets('页面不可见时不发请求，切回后读取一次并刷新左下名单', (WidgetTester tester) async {
      final FakeHomeRepository repo = _readyRepository();
      final FieldPageVisibilityController visibility =
          FieldPageVisibilityController(visible: false);
      addTearDown(visibility.dispose);

      await tester.pumpWidget(_scopedHost(repo, visibility, visible: false));
      await _flush(tester);
      expect(repo.goalsCalls, 0);
      expect(repo.companyTaskCalls, 0);
      expect(repo.relatedCalls, 0);
      expect(repo.journalCalls, 0);

      await tester.pumpWidget(_scopedHost(repo, visibility, visible: true));
      await _flush(tester);
      expect(repo.goalsCalls, 1);
      expect(repo.companyTaskCalls, 1);
      expect(repo.relatedCalls, 1);
      expect(repo.journalCalls, 1);

      // 左下保存名单后切回首页：personal-top 必须重新读取；其余格复用。
      repo.related = <HomeTaskSummary>[sampleTask('r9')];
      await tester.pumpWidget(_scopedHost(repo, visibility, visible: false));
      await _flush(tester);
      await tester.pumpWidget(_scopedHost(repo, visibility, visible: true));
      await _flush(tester);
      expect(repo.goalsCalls, 1);
      expect(repo.companyTaskCalls, 1);
      expect(repo.relatedCalls, 2);
      expect(repo.journalCalls, 1);
      expect(find.text('任务 r9'), findsOneWidget);
      expect(find.text('任务 r1'), findsNothing);
    });

    testWidgets('切回可见不再读取旧待审核资格', (WidgetTester tester) async {
      final FakeHomeRepository repo = _readyRepository();
      final FieldPageVisibilityController visibility =
          FieldPageVisibilityController(visible: false);
      final _FakePendingReviewProbe probe = _FakePendingReviewProbe(1);
      addTearDown(visibility.dispose);

      await tester.pumpWidget(
        _scopedHost(repo, visibility, visible: false, probe: probe),
      );
      await _flush(tester);
      expect(probe.calls, 0, reason: '不可见时不读取资格');

      await tester.pumpWidget(
        _scopedHost(repo, visibility, visible: true, probe: probe),
      );
      await _flush(tester);
      expect(probe.calls, 0, reason: '首页通知不再读取旧待审核资格');

      await tester.pumpWidget(
        _scopedHost(repo, visibility, visible: false, probe: probe),
      );
      await _flush(tester);
      await tester.pumpWidget(
        _scopedHost(repo, visibility, visible: true, probe: probe),
      );
      await _flush(tester);
      expect(probe.calls, 0, reason: '恢复可见也不读取旧探针');
    });

    testWidgets('十条上限与顺序：超出的条目在格内可达', (WidgetTester tester) async {
      final repo = FakeHomeRepository()
        ..related = [for (int i = 1; i <= 12; i++) sampleTask('r$i')];
      await tester.pumpWidget(host(repo));
      await _flush(tester);
      final cell = _cellOf(HomeSectionId.myRelatedTasks);
      expect(
        find.descendant(of: cell, matching: find.byType(Scrollable)),
        findsNothing,
      );
      await tester.tap(_titleOf(HomeSectionId.myRelatedTasks));
      await tester.pumpAndSettle();
      final list = find
          .descendant(
            of: find.byType(HomeExpandedPage),
            matching: find.byType(Scrollable),
          )
          .first;
      await tester.scrollUntilVisible(
        find.text('任务 r10'),
        150,
        scrollable: list,
      );
      await tester.pumpAndSettle();
      expect(find.text('任务 r10'), findsOneWidget);
      expect(find.text('任务 r11'), findsNothing);
    });
  });

  group('独立通知入口', () {
    testWidgets('通知动作可用时点击铃铛调用回调，不依赖旧探针', (WidgetTester tester) async {
      int calls = 0;
      final FieldPageActions actions = FieldPageActions(
        openTaskDetail: (_) {},
        openJournalDetail: (_) {},
        setJournalFace: (_) {},
        goToBranch: (_) {},
        openNotifications: () async {
          calls++;
        },
      );
      final _FakePendingReviewProbe probe = _FakePendingReviewProbe(2);
      await tester.pumpWidget(
        host(_readyRepository(), actions: actions, probe: probe),
      );
      await _flush(tester);

      final Finder bell = find.byKey(FieldHomePage.notificationBellKey);
      expect(bell, findsOneWidget);
      expect(
        tester
            .widget<IconButton>(
              find.descendant(of: bell, matching: find.byType(IconButton)),
            )
            .onPressed,
        isNotNull,
      );
      expect(probe.calls, 0);

      await tester.tap(bell);
      await tester.pump();
      expect(calls, 1);
    });

    testWidgets('bell_disabledWithoutProbeOrAction', (
      WidgetTester tester,
    ) async {
      final FieldPageActions actions = FieldPageActions(
        openTaskDetail: (_) {},
        openJournalDetail: (_) {},
        setJournalFace: (_) {},
        goToBranch: (_) {},
      );
      await tester.pumpWidget(host(_readyRepository(), actions: actions));
      await _flush(tester);

      final Finder bell = find.byKey(FieldHomePage.notificationBellKey);
      expect(bell, findsOneWidget);
      expect(
        tester
            .widget<IconButton>(
              find.descendant(of: bell, matching: find.byType(IconButton)),
            )
            .onPressed,
        isNull,
      );

      await tester.tap(bell);
      await tester.pump();
      expect(tester.takeException(), isNull);

      // 即使资格为正是可点，没有外壳动作也不能伪造入口。
      await tester.pumpWidget(
        host(
          _readyRepository(),
          actions: actions,
          probe: _FakePendingReviewProbe(2),
        ),
      );
      await _flush(tester);
      expect(
        tester
            .widget<IconButton>(
              find.descendant(
                of: find.byKey(FieldHomePage.notificationBellKey),
                matching: find.byType(IconButton),
              ),
            )
            .onPressed,
        isNull,
      );
    });
  });
}

// ------------------------------------------------------------------ 测试脚手架

Widget host(
  FakeHomeRepository repository, {
  FieldPageActions? actions,
  PendingReviewProbe? probe,
}) {
  final Widget page = FieldHomePage(
    repository: repository,
    clock: FixedHomeClock(DateTime(2026, 9, 20)),
    pendingReviewProbe: probe,
  );
  return MaterialApp(
    theme: AppTheme.light(),
    home: actions == null
        ? page
        : FieldPageActionsScope(actions: actions, child: page),
  );
}

Widget _scopedHost(
  FakeHomeRepository repository,
  FieldPageVisibilityController visibility, {
  required bool visible,
  PendingReviewProbe? probe,
}) {
  return MaterialApp(
    theme: AppTheme.light(),
    home: FieldPageScope(
      controller: visibility,
      isVisible: visible,
      child: FieldHomePage(
        repository: repository,
        clock: FixedHomeClock(DateTime(2026, 9, 20)),
        pendingReviewProbe: probe,
      ),
    ),
  );
}

/// 真实路由：主页 + 任务详情 + 日志只读全文，动作由页面自己取自外壳作用域。
GoRouter _router(FakeHomeRepository repository) => GoRouter(
  initialLocation: FieldRoutes.home,
  routes: <RouteBase>[
    GoRoute(
      path: FieldRoutes.home,
      builder: (BuildContext context, GoRouterState state) =>
          FieldPageActionsScope(
            actions: FieldPageActions(
              openTaskDetail: (String taskId) =>
                  context.push(FieldRoutes.taskDetailPath(taskId)),
              openJournalDetail: (String journalId) =>
                  context.push(FieldRoutes.journalDetailPath(journalId)),
              setJournalFace: (_) {},
              goToBranch: (_) {},
            ),
            child: FieldHomePage(
              repository: repository,
              clock: FixedHomeClock(DateTime(2026, 9, 20)),
            ),
          ),
    ),
    GoRoute(
      path: FieldRoutes.taskDetail,
      builder: (BuildContext context, GoRouterState state) => Scaffold(
        body: Center(child: Text('任务详情页 ${state.pathParameters['id']}')),
      ),
    ),
    GoRoute(
      path: FieldRoutes.journalHistoryDetail,
      builder: (BuildContext context, GoRouterState state) => Scaffold(
        body: Center(child: Text('日志全文页 ${state.pathParameters['id']}')),
      ),
    ),
  ],
);

FieldPageActions _spy({List<String>? tasks, List<String>? journals}) =>
    FieldPageActions(
      openTaskDetail: (String taskId) => tasks?.add(taskId),
      openJournalDetail: (String journalId) => journals?.add(journalId),
      setJournalFace: (_) {},
      goToBranch: (_) {},
    );

FakeHomeRepository _readyRepository() => FakeHomeRepository()
  ..goals = <HomeGoalSummary>[sampleGoal('g1')]
  ..companyTasks = <HomeTaskSummary>[
    sampleTask('t1', dueAt: DateTime(2026, 9, 22)),
  ]
  ..related = <HomeTaskSummary>[sampleTask('r1')]
  ..journals = <HomeJournalSummary>[sampleJournal('j1', DateTime(2026, 9, 20))];

Finder _cellOf(HomeSectionId id) => find.byKey(HomeSectionCard.keyFor(id));

/// 产品文案里**不得出现**的实现细节（接口/契约/生成客户端/替身/异常类名等）。
///
/// 与 `frontend--admin-task` 的失败文字用例同一口径，避免各页各写一套。
const List<String> _implementationJargon = <String>[
  '接口',
  '契约',
  'OpenAPI',
  'openapi',
  'paths',
  'schemas',
  'DTO',
  '端点',
  '适配',
  'Mock',
  'mock',
  '模拟',
  '替身',
  '服务端',
  'Exception',
  'StateError',
  'BACKEND_UNAVAILABLE',
];

/// 某一格的**大标题**（在该格内查找，避免与页面其它位置的同名字样混淆）。
Finder _titleOf(HomeSectionId id) =>
    find.descendant(of: _cellOf(id), matching: find.text(id.title));

Rect _rectOf(WidgetTester tester, HomeSectionId id) =>
    tester.getRect(_cellOf(id));

Size _sizeOf(WidgetTester tester, HomeSectionId id) =>
    tester.getSize(_cellOf(id));

void _expectFourEqualCells(WidgetTester tester) {
  final Size first = _sizeOf(tester, HomeSectionId.companyGoals);
  for (final HomeSectionId id in HomeSectionId.values) {
    expect(_sizeOf(tester, id), first, reason: id.name);
  }
}

/// 固定帧推进：加载动画与自动滚动计时器让 `pumpAndSettle` 永不收敛，
/// 这里只推进足够的帧让读取结果落盘。
Future<void> _flush(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 32));
  await tester.pump(const Duration(milliseconds: 32));
}

/// 延迟 [delay] 后返回**空结果**（用于「读取中」状态的断言）。
Future<List<T>> _slowEmpty<T>(Duration delay) =>
    Future<List<T>>.delayed(delay, () => const <Never>[]);

HomeGoalSummary sampleGoal(
  String id, {
  HomeGoalState state = HomeGoalState.ongoing,
}) => HomeGoalSummary(id: id, text: '目标 $id', state: state);

HomeTaskSummary sampleTask(
  String id, {
  TaskStatus status = TaskStatus.ongoing,
  DateTime? dueAt,
}) => HomeTaskSummary(id: id, title: '任务 $id', status: status, dueAt: dueAt);

HomeJournalSummary sampleJournal(String id, DateTime date) =>
    HomeJournalSummary(id: id, businessDate: date, text: '$id 的日志原文');

/// 业务时钟替身：把「今天」固定为 2026-09-20，使右上/右下当天口径可断言。
class FixedHomeClock extends FieldHomeClock {
  const FixedHomeClock(this.fixed);

  final DateTime fixed;

  @override
  DateTime now() => fixed;
}

/// 待审核资格探针替身：按给定总数成功返回，并记录读取次数。
class _FakePendingReviewProbe implements PendingReviewProbe {
  _FakePendingReviewProbe(this.total);

  final int total;
  int calls = 0;

  @override
  Future<int> pendingReviewTotal() async {
    calls++;
    return total;
  }
}

/// 端口替身：每格可分别给出结果、失败或挂起中的 Future，并记录调用次数。
class FakeHomeRepository implements FieldHomeRepository {
  int goalsCalls = 0;
  int companyTaskCalls = 0;
  int relatedCalls = 0;
  int journalCalls = 0;

  List<HomeGoalSummary> goals = const <HomeGoalSummary>[];
  List<HomeTaskSummary> companyTasks = const <HomeTaskSummary>[];
  List<HomeTaskSummary> related = const <HomeTaskSummary>[];
  List<HomeJournalSummary> journals = const <HomeJournalSummary>[];

  Object? goalsError;
  Object? companyTasksError;
  Object? relatedError;
  Object? journalError;

  Future<List<HomeGoalSummary>> Function()? onGoals;
  Future<List<HomeTaskSummary>> Function()? onCompanyTasks;
  Future<List<HomeTaskSummary>> Function()? onRelated;
  Future<List<HomeJournalSummary>> Function()? onJournals;

  @override
  Future<List<HomeGoalSummary>> loadCompanyGoals() {
    goalsCalls++;
    if (onGoals != null) return onGoals!();
    if (goalsError != null) {
      return Future<List<HomeGoalSummary>>.error(goalsError!);
    }
    return Future<List<HomeGoalSummary>>.value(goals);
  }

  @override
  Future<List<HomeTaskSummary>> loadCompanyTopTasks() {
    companyTaskCalls++;
    if (onCompanyTasks != null) return onCompanyTasks!();
    if (companyTasksError != null) {
      return Future<List<HomeTaskSummary>>.error(companyTasksError!);
    }
    return Future<List<HomeTaskSummary>>.value(companyTasks);
  }

  @override
  Future<List<HomeTaskSummary>> loadMyRelatedTasks() {
    relatedCalls++;
    if (onRelated != null) return onRelated!();
    if (relatedError != null) {
      return Future<List<HomeTaskSummary>>.error(relatedError!);
    }
    return Future<List<HomeTaskSummary>>.value(related);
  }

  @override
  Future<List<HomeJournalSummary>> loadRecentJournals() {
    journalCalls++;
    if (onJournals != null) return onJournals!();
    if (journalError != null) {
      return Future<List<HomeJournalSummary>>.error(journalError!);
    }
    return Future<List<HomeJournalSummary>>.value(journals);
  }
}
