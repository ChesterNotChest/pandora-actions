import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';
import 'package:pandora_actions/field/features/home/home_grid.dart';
import 'package:pandora_actions/field/features/home/home_models.dart';
import 'package:pandora_actions/field/features/home/home_repository.dart';
import 'package:pandora_actions/field/features/home/home_tiles.dart';
import 'package:pandora_actions/field/navigation/field_branch.dart';
import 'package:pandora_actions/field/navigation/field_page_actions.dart';
import 'package:pandora_actions/field/navigation/field_page_visibility.dart';
import 'package:pandora_actions/field/navigation/field_routes.dart';
import 'package:pandora_actions/field/navigation/journal_face.dart';
import 'package:pandora_actions/field/pages/field_home_page.dart';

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

    testWidgets('首页无完整页眉：无动作仍保留 24 高顶部空白，四区从其下开始', (WidgetTester tester) async {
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
      expect(tester.getSize(topAction).height, 24);
      expect(find.byTooltip('新建任务'), findsNothing);
      expect(
        tester.getRect(topAction).bottom,
        lessThanOrEqualTo(tester.getRect(find.byType(HomeFourGrid)).top + 0.5),
      );
    });

    testWidgets('首页顶部圆形新建按钮：24px 可视、48px 命中，视觉不遮四区', (
      WidgetTester tester,
    ) async {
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
      final Size visualSize = tester.getSize(
        find.byKey(FieldHomePage.createTaskVisualKey),
      );
      expect(visualSize, const Size(24, 24));
      final Finder button = find.byTooltip('新建任务');
      expect(button, findsOneWidget);
      final Rect hit = tester.getRect(button);
      expect(hit.width, greaterThanOrEqualTo(48));
      expect(hit.height, greaterThanOrEqualTo(48));

      // 视觉小圆完整落在 24px 留白内，不覆盖四区内容；48px 命中区用透明
      // 外框向上、下扩展，不改变四区起点。
      final Rect topAction = tester.getRect(
        find.byKey(FieldHomePage.topActionKey),
      );
      final Rect visual = tester.getRect(
        find.byKey(FieldHomePage.createTaskVisualKey),
      );
      expect(visual.top, greaterThanOrEqualTo(topAction.top - 0.5));
      expect(visual.bottom, lessThanOrEqualTo(topAction.bottom + 0.5));
      expect(
        visual.bottom,
        lessThanOrEqualTo(tester.getRect(find.byType(HomeFourGrid)).top + 0.5),
        reason: '圆形视觉不得盖住四区内容',
      );

      // 点命中区左侧边缘（在 24px 可视圆之外、24px 留白高度内）也应触发，
      // 证明命中区不是可视圆的 24px。
      await tester.tapAt(hit.centerLeft + const Offset(2, 0));
      await tester.pump();
      expect(created, 1);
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
    testWidgets('点击任务项打开完整详情：整块可点、路径正确、不弹窗、不就地展开', (WidgetTester tester) async {
      final List<String> openedTasks = <String>[];
      final DateTime closedDue = DateTime(2026, 9, 22);
      final FakeHomeRepository repo = FakeHomeRepository()
        ..companyTasks = <HomeTaskSummary>[
          sampleTask('t1', dueAt: DateTime(2026, 9, 21)),
          sampleTask('t2', status: TaskStatus.closed, dueAt: closedDue),
        ];
      await tester.pumpWidget(host(repo, actions: _spy(tasks: openedTasks)));
      await _flush(tester);

      final Map<HomeSectionId, Rect> before = <HomeSectionId, Rect>{
        for (final HomeSectionId id in HomeSectionId.values)
          id: _rectOf(tester, id),
      };
      // 路由框架为每个页面路由自带一个 ModalBarrier，所以只能比较「有没有新增遮罩」，
      // 不能断言一个都不存在（那样会把框架自带的那个算成弹窗）。
      final int barriersBefore = _barrierCount();

      // 标题处点击（单行文本自身的点击也算）。
      await tester.tap(find.text('任务 t1'));
      await tester.pump();
      expect(openedTasks, <String>['t1']);

      // 同一格的另一块区域（名称下方的日期）同样进入该任务详情：
      // 状态标签已全部移除，用稳定的任务条/日期定位，仍验证整行可点。
      final Finder closedTile = find.ancestor(
        of: find.text('任务 t2'),
        matching: find.byType(HomeTaskTile),
      );
      await tester.tap(
        find.descendant(
          of: closedTile,
          matching: find.text(AppDate.day(closedDue)),
        ),
      );
      await tester.pump();
      expect(openedTasks, <String>['t1', 't2']);

      // 不用弹窗、浮层或遮罩承载详情：没有 Dialog 类呈现，也没有新增遮罩层。
      expect(find.byType(Dialog), findsNothing);
      expect(find.byType(AlertDialog), findsNothing);
      expect(find.byType(BottomSheet), findsNothing);
      expect(find.byType(Drawer), findsNothing);
      expect(_barrierCount(), barriersBefore, reason: '点击不应新增任何遮罩层');

      // 点击不改格数与格高、格的位置。
      for (final HomeSectionId id in HomeSectionId.values) {
        expect(_rectOf(tester, id), before[id], reason: id.name);
        expect(_titleOf(id), findsOneWidget, reason: id.name);
      }
    });

    testWidgets('已关闭任务保留真实状态：无可见状态字，底色与语义仍是已关闭', (WidgetTester tester) async {
      final FakeHomeRepository repo = FakeHomeRepository()
        ..companyTasks = <HomeTaskSummary>[
          sampleTask(
            't9',
            status: TaskStatus.closed,
            dueAt: DateTime(2026, 9, 22),
          ),
        ];
      await tester.pumpWidget(host(repo));
      await _flush(tester);

      // 四种状态的可见标签都已移除，不把状态伪装成进行中。
      expect(find.text('已关闭'), findsNothing);
      expect(find.text('进行中'), findsNothing);
      final Finder tile = find.ancestor(
        of: find.text('任务 t9'),
        matching: find.byType(HomeTaskTile),
      );
      expect(
        tester
            .widget<Material>(
              find.descendant(of: tile, matching: find.byType(Material)).first,
            )
            .color,
        AppTheme.colors(tester.element(tile)).taskTint(TaskStatus.closed),
        reason: '真实状态仍由任务行底色承载',
      );
      expect(
        find.descendant(
          of: tile,
          matching: find.byWidgetPredicate(
            (Widget widget) =>
                widget is Semantics && widget.properties.label == '任务 t9，已关闭',
          ),
        ),
        findsOneWidget,
        reason: '读屏语义仍保留已关闭状态',
      );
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
      final FakeHomeRepository repo = FakeHomeRepository()
        ..related = <HomeTaskSummary>[sampleTask('r1')];
      // 不注入 FieldPageActionsScope：独立控件场景。
      await tester.pumpWidget(host(repo));
      await _flush(tester);
      final int barriersBefore = _barrierCount();

      await tester.tap(find.text('任务 r1'));
      await tester.pump();

      expect(find.textContaining('暂时无法打开'), findsOneWidget);
      // 提示是产品文案：不解释为什么（导航外壳/上下文等实现细节不上屏）。
      expect(find.textContaining('外壳'), findsNothing);
      expect(find.textContaining('导航'), findsNothing);
      expect(find.textContaining('上下文'), findsNothing);
      // 不静默失败，也不假装成功：没有弹窗/浮层，也没有新增遮罩层。
      expect(find.byType(Dialog), findsNothing);
      expect(find.byType(AlertDialog), findsNothing);
      expect(find.byType(BottomSheet), findsNothing);
      expect(_barrierCount(), barriersBefore);

      // 让提示走完出现与自动关闭，避免测试结束时留下未触发的计时器。
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump(const Duration(seconds: 4));
      await tester.pump(const Duration(seconds: 1));
      expect(find.textContaining('暂时无法打开'), findsNothing);
    });
  });

  group('真实路由下的进入与返回', () {
    testWidgets('点击任务经路由进入详情页，返回后仍是四宫格、位置与滚动保留且不重复读取', (
      WidgetTester tester,
    ) async {
      final FakeHomeRepository repo = FakeHomeRepository()
        ..related = <HomeTaskSummary>[
          for (int i = 1; i <= 10; i++) sampleTask('r$i'),
        ];
      final GoRouter router = _router(repo);
      addTearDown(router.dispose);
      await tester.pumpWidget(
        MaterialApp.router(theme: AppTheme.light(), routerConfig: router),
      );
      await _flush(tester);
      expect(repo.relatedCalls, 1);

      final Finder cell = _cellOf(HomeSectionId.myRelatedTasks);
      final Finder stack = _stackOf(cell);
      final Finder scroller = _stackScrollerOf(cell);

      // 格内条目超出一格能显示的数量：格内可纵向拖动。
      await tester.drag(
        find.descendant(of: cell, matching: find.byType(HomeTaskTile)).first,
        const Offset(0, -140),
      );
      await tester.pump();
      final double scrolled = tester
          .state<ScrollableState>(scroller)
          .position
          .pixels;
      expect(scrolled, greaterThan(0));

      final Map<HomeSectionId, Rect> before = <HomeSectionId, Rect>{
        for (final HomeSectionId id in HomeSectionId.values)
          id: _rectOf(tester, id),
      };

      // 取一个**完整落在格内滚动视口里**的任务，再点击它。
      // 不能只用格的外框判定：被滚出视口的条目其 rect 仍会落在格标题区域上，
      // getRect 看不出它已经被裁掉，点上去会命中标题（真实运行日志里的漏点即此）。
      final Rect viewport = tester.getRect(stack);
      HomeTaskTile? found;
      final Finder tiles = find.descendant(
        of: cell,
        matching: find.byType(HomeTaskTile),
      );
      for (int i = 0; i < tiles.evaluate().length; i++) {
        final Finder tile = tiles.at(i);
        final Rect rect = tester.getRect(tile);
        if (rect.top >= viewport.top - 1 &&
            rect.bottom <= viewport.bottom + 1) {
          found = tester.widget<HomeTaskTile>(tile);
          break;
        }
      }
      expect(found, isNotNull, reason: '拖动后应至少有一条完整落在格内视口中');
      final HomeTaskTile visibleTile = found!;
      await tester.tap(find.text(visibleTile.task.title));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      // 进入的是**完整详情页**（自己的页面路由），不是弹窗或浮层。
      expect(find.text('任务详情页 ${visibleTile.task.id}'), findsOneWidget);
      expect(
        find.ancestor(
          of: find.text('任务详情页 ${visibleTile.task.id}'),
          matching: find.byType(Scaffold),
        ),
        findsOneWidget,
      );
      expect(find.byType(Dialog), findsNothing);

      router.pop();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      // 返回后仍是原来的四宫格与列表位置，且没有因为返回而重新读取。
      expect(repo.relatedCalls, 1);
      expect(tester.state<ScrollableState>(scroller).position.pixels, scrolled);
      for (final HomeSectionId id in HomeSectionId.values) {
        expect(_rectOf(tester, id), before[id], reason: id.name);
        expect(_titleOf(id), findsOneWidget, reason: id.name);
      }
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
      final FakeHomeRepository repo = FakeHomeRepository()
        ..related = <HomeTaskSummary>[
          for (int i = 1; i <= 10; i++) sampleTask('r$i'),
        ];
      await tester.pumpWidget(host(repo));
      await _flush(tester);
      final Finder cell = _cellOf(HomeSectionId.myRelatedTasks);
      final ScrollPosition position = tester
          .state<ScrollableState>(_stackScrollerOf(cell))
          .position;
      position.jumpTo(100);
      await tester.pump();
      final Map<HomeSectionId, Rect> before = <HomeSectionId, Rect>{
        for (final HomeSectionId id in HomeSectionId.values)
          id: _rectOf(tester, id),
      };

      // 从**完整落在格内视口中的任务**起手：几何中心可能落在条目间隙，
      // 间隙不属于滚动视图命中路径，会被误判成页面下拉。这里断言的是
      // 「从格内条目中段下滑只滚该格」本身，不应依赖固定几何中心。
      final Rect viewport = tester.getRect(_stackOf(cell));
      Offset start = Offset.zero;
      final Finder tiles = find.descendant(
        of: cell,
        matching: find.byType(HomeTaskTile),
      );
      for (int i = 0; i < tiles.evaluate().length; i++) {
        final Finder tile = tiles.at(i);
        final Rect rect = tester.getRect(tile);
        if (rect.top >= viewport.top - 1 &&
            rect.bottom <= viewport.bottom + 1) {
          start = tester.getCenter(tile);
          break;
        }
      }
      expect(start, isNot(Offset.zero), reason: '应至少有一条完整落在格内视口中');

      final TestGesture gesture = await tester.startGesture(start);
      await gesture.moveBy(const Offset(0, 24));
      await tester.pump();
      await gesture.moveBy(const Offset(0, 50));
      await tester.pump();
      expect(position.pixels, lessThan(100));
      for (final HomeSectionId id in HomeSectionId.values) {
        expect(_rectOf(tester, id), before[id], reason: id.name);
      }
      await gesture.moveBy(const Offset(0, 160));
      await tester.pump();
      expect(position.pixels, 0);
      for (final HomeSectionId id in HomeSectionId.values) {
        expect(_rectOf(tester, id), before[id], reason: id.name);
      }
      await gesture.up();
      await _flush(tester);
      expect(repo.relatedCalls, 1);
      expect(repo.goalsCalls, 1);
      expect(repo.companyTaskCalls, 1);
      expect(repo.journalCalls, 1);
      expect(tester.takeException(), isNull);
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
      final FakeHomeRepository repo = FakeHomeRepository()
        ..related = <HomeTaskSummary>[
          for (int i = 1; i <= 10; i++) sampleTask('r$i'),
        ];
      await tester.pumpWidget(host(repo));
      await _flush(tester);

      final Finder cell = _cellOf(HomeSectionId.myRelatedTasks);
      final Finder scroller = _stackScrollerOf(cell);
      await tester.drag(
        find.descendant(of: cell, matching: find.byType(HomeTaskTile)).first,
        const Offset(0, -140),
      );
      await tester.pump();
      final double scrolled = tester
          .state<ScrollableState>(scroller)
          .position
          .pixels;
      expect(scrolled, greaterThan(0));

      // 从**左上格**（空态、内层无滚动）下拉超过阈值触发刷新；
      // 刷新周期内主内容会随下拉位移改变形态，格内列表位置不得因此被重置。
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
      await tester.pump(const Duration(milliseconds: 300));

      expect(repo.relatedCalls, 2, reason: '下拉确实触发了重新读取');
      expect(
        tester.state<ScrollableState>(scroller).position.pixels,
        scrolled,
        reason: '刷新不得把格内列表位置重置到顶部',
      );
      // 仍是四宫格，且该格标题与内容都在。
      _expectFourEqualCells(tester);
      expect(_titleOf(HomeSectionId.myRelatedTasks), findsOneWidget);
      expect(find.byType(HomeTaskTile), findsNWidgets(10));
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

    testWidgets('页面不可见时不发请求，切回后最多加载一次', (WidgetTester tester) async {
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

      // 已有数据后再切回：复用，不重复请求。
      await tester.pumpWidget(_scopedHost(repo, visibility, visible: false));
      await _flush(tester);
      await tester.pumpWidget(_scopedHost(repo, visibility, visible: true));
      await _flush(tester);
      expect(repo.goalsCalls, 1);
      expect(repo.journalCalls, 1);
    });

    testWidgets('十条上限与顺序：超出的条目在格内可达', (WidgetTester tester) async {
      final FakeHomeRepository repo = FakeHomeRepository()
        ..related = <HomeTaskSummary>[
          for (int i = 1; i <= 12; i++) sampleTask('r$i'),
        ];
      await tester.pumpWidget(host(repo));
      await _flush(tester);

      expect(find.byType(HomeTaskTile), findsNWidgets(10));
      expect(find.text('任务 r11'), findsNothing);
      expect(find.text('任务 r12'), findsNothing);

      final Finder cell = _cellOf(HomeSectionId.myRelatedTasks);
      final Finder scroller = _stackScrollerOf(cell);
      final Rect viewport = tester.getRect(_stackOf(cell));
      final Size cellSizeBefore = tester.getSize(cell);

      // 拖到格内末尾：最后一条落在格内**可见视口**里（格高不变）。
      await tester.drag(
        find.descendant(of: cell, matching: find.byType(HomeTaskTile)).first,
        const Offset(0, -600),
      );
      await tester.pump();
      expect(
        tester.state<ScrollableState>(scroller).position.pixels,
        greaterThan(0),
      );
      // 用格内滚动视口判定可见性（格的外框包含标题区，判不出被裁掉的条目）。
      final Rect last = tester.getRect(find.text('任务 r10'));
      expect(last.top, greaterThanOrEqualTo(viewport.top - 1));
      expect(last.bottom, lessThanOrEqualTo(viewport.bottom + 1));
      expect(tester.getSize(cell), cellSizeBefore);
      expect(tester.getSize(cell), _sizeOf(tester, HomeSectionId.companyGoals));
    });
  });

  group('独立待审核入口', () {
    testWidgets('注入 openTaskReviews 后点击铃铛调用回调', (WidgetTester tester) async {
      int calls = 0;
      final FieldPageActions actions = FieldPageActions(
        openTaskDetail: (_) {},
        openJournalDetail: (_) {},
        setJournalFace: (_) {},
        goToBranch: (_) {},
        openTaskReviews: () async {
          calls++;
        },
      );
      await tester.pumpWidget(host(_readyRepository(), actions: actions));
      await _flush(tester);

      final Finder bell = find.byKey(FieldHomePage.taskReviewBellKey);
      expect(bell, findsOneWidget);
      expect(
        tester
            .widget<InkWell>(
              find.descendant(of: bell, matching: find.byType(InkWell)),
            )
            .onTap,
        isNotNull,
      );

      await tester.tap(bell);
      await tester.pump();
      expect(calls, 1);
    });

    testWidgets('未注入回调时铃铛保持可见但禁用', (WidgetTester tester) async {
      final FieldPageActions actions = FieldPageActions(
        openTaskDetail: (_) {},
        openJournalDetail: (_) {},
        setJournalFace: (_) {},
        goToBranch: (_) {},
      );
      await tester.pumpWidget(host(_readyRepository(), actions: actions));
      await _flush(tester);

      final Finder bell = find.byKey(FieldHomePage.taskReviewBellKey);
      expect(bell, findsOneWidget);
      expect(
        tester
            .widget<InkWell>(
              find.descendant(of: bell, matching: find.byType(InkWell)),
            )
            .onTap,
        isNull,
      );

      await tester.tap(bell);
      await tester.pump();
      expect(tester.takeException(), isNull);
    });
  });
}

// ------------------------------------------------------------------ 测试脚手架

Widget host(FakeHomeRepository repository, {FieldPageActions? actions}) {
  final Widget page = FieldHomePage(
    repository: repository,
    clock: FixedHomeClock(DateTime(2026, 9, 20)),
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
}) {
  return MaterialApp(
    theme: AppTheme.light(),
    home: FieldPageScope(
      controller: visibility,
      isVisible: visible,
      child: FieldHomePage(
        repository: repository,
        clock: FixedHomeClock(DateTime(2026, 9, 20)),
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

/// 某一格内的堆叠滚动区（`OverflowStack` 本体，用于判定真实可见视口）。
Finder _stackOf(Finder cell) =>
    find.descendant(of: cell, matching: find.byType(OverflowStack)).first;

/// 路由框架为每个页面路由自带一个遮罩层，故「有没有弹窗」只能按增量判断。
int _barrierCount() => find.byType(ModalBarrier).evaluate().length;

/// 格内堆叠滚动区（`OverflowStack`）对应的滚动位置。
///
/// 必须从 `OverflowStack` 往下找：格标题与条目里的单行文本各自也有横向滚动视图，
/// 直接找格内第一个 `Scrollable` 会命中它们。
Finder _stackScrollerOf(Finder cell) => find
    .descendant(of: _stackOf(cell), matching: find.byType(Scrollable))
    .first;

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
