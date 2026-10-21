import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';
import 'package:pandora_actions/field/features/home/home_grid.dart';
import 'package:pandora_actions/field/features/home/home_models.dart';
import 'package:pandora_actions/field/features/home/home_repository.dart';
import 'package:pandora_actions/field/features/home/home_tiles.dart';
import 'package:pandora_actions/field/navigation/field_page_actions.dart';
import 'package:pandora_actions/field/pages/field_home_page.dart';

import 'home_audit_support.dart';

/// 首页内容密度最终方案：
///
/// - 四区共用统一内容面与细十字分隔，不再各自套 PaperCard；
/// - 四种任务状态都不显示可见状态标签，真实状态由底色与语义承载；
/// - 任务/目标/日志自然换行，不再依赖单行横向跑马灯；
/// - 各区独立滚动、点击进入详情/全文仍可用。
void main() {
  group('统一内容面与四区版式', () {
    testWidgets('四区共享一个内容面，细十字分隔，仍两行两列等高', (WidgetTester tester) async {
      await pumpHomeAudit(
        tester,
        repository: _densityRepository(),
        viewport: const Size(390, 844),
        brightness: Brightness.light,
        textScale: 1.0,
      );
      expect(tester.takeException(), isNull);

      // 不再有四个独立大圆角卡片。
      expect(find.byType(PaperCard), findsNothing);

      final Finder horizontal = find.byKey(HomeFourGrid.horizontalDividerKey);
      final Finder topVertical = find.byKey(HomeFourGrid.topVerticalDividerKey);
      final Finder bottomVertical = find.byKey(
        HomeFourGrid.bottomVerticalDividerKey,
      );
      expect(horizontal, findsOneWidget);
      expect(topVertical, findsOneWidget);
      expect(bottomVertical, findsOneWidget);
      expect(tester.getSize(horizontal).height, AppStroke.hair);
      expect(tester.getSize(topVertical).width, AppStroke.hair);
      expect(tester.getSize(bottomVertical).width, AppStroke.hair);

      _expectFourEqualCells(tester);

      // 四区直接夹住 1px 分隔线，不再保留旧的 8px 卡片间距。
      final Rect goals = tester.getRect(_cellOf(HomeSectionId.companyGoals));
      final Rect tasks = tester.getRect(_cellOf(HomeSectionId.companyTasks));
      final Rect related = tester.getRect(
        _cellOf(HomeSectionId.myRelatedTasks),
      );
      expect(goals.right, closeTo(tasks.left - AppStroke.hair, 0.5));
      expect(goals.bottom, closeTo(related.top - AppStroke.hair, 0.5));
    });
  });

  group('任务状态只保留语义与底色', () {
    testWidgets('四种状态在两个任务区都无可见标签，原文/底色/语义保留', (WidgetTester tester) async {
      final List<HomeTaskSummary> tasks = <HomeTaskSummary>[
        for (final TaskStatus status in TaskStatus.values) _statusTask(status),
      ];
      final HomeTestRepository repository = HomeTestRepository()
        ..companyTasks = tasks
        ..related = tasks;

      await pumpHomeAudit(
        tester,
        repository: repository,
        viewport: const Size(390, 844),
        brightness: Brightness.light,
        textScale: 1.3,
      );
      expect(tester.takeException(), isNull);

      final SemanticsHandle semantics = tester.ensureSemantics();
      try {
        for (final HomeSectionId id in <HomeSectionId>[
          HomeSectionId.companyTasks,
          HomeSectionId.myRelatedTasks,
        ]) {
          final Finder cell = _cellOf(id);
          expect(
            find.descendant(of: cell, matching: find.byType(TaskStatusChip)),
            findsNothing,
            reason: '${id.name} 不应再有任务状态标签',
          );
          for (final TaskStatus status in TaskStatus.values) {
            expect(
              find.descendant(of: cell, matching: find.text(status.label)),
              findsNothing,
              reason: '${id.name} 不应再出现 ${status.label} 的独立状态字',
            );
          }

          for (final HomeTaskSummary task in tasks) {
            final Finder tile = _tileIn(id, task.title);
            expect(
              find.descendant(of: tile, matching: find.text(task.title)),
              findsOneWidget,
              reason: '业务原名（即使含状态词）必须保留',
            );
            expect(
              find.descendant(of: tile, matching: find.byType(PaperIcon)),
              findsNothing,
              reason: '不新增状态图标',
            );

            // 真实状态仍由任务行底色承载。
            final Material material = tester.widget<Material>(
              find.descendant(of: tile, matching: find.byType(Material)).first,
            );
            expect(
              material.color,
              AppTheme.colors(tester.element(tile)).taskTint(task.status),
              reason: '${task.title} 的真实状态底色不应丢失',
            );

            // 外层语义仍完整给出名称与状态。
            final Finder semanticsFinder = find.descendant(
              of: tile,
              matching: find.byWidgetPredicate(
                (Widget widget) =>
                    widget is Semantics &&
                    widget.properties.label ==
                        '${task.title}，${task.status.label}',
              ),
            );
            expect(semanticsFinder, findsOneWidget);
            final node = tester.getSemantics(semanticsFinder);
            expect(node.label, contains(task.status.label));
          }
        }
      } finally {
        semantics.dispose();
      }
    });

    testWidgets('状态只影响底色，不改变同一任务卡的高度', (WidgetTester tester) async {
      const String title = '同一任务标题用于状态高度对照';
      final DateTime due = DateTime(2026, 9, 22);
      final HomeTestRepository repository = HomeTestRepository()
        ..companyTasks = <HomeTaskSummary>[
          for (final TaskStatus status in TaskStatus.values)
            HomeTaskSummary(
              id: 'height-${status.name}',
              title: title,
              status: status,
              dueAt: due,
            ),
        ];
      await pumpHomeAudit(
        tester,
        repository: repository,
        viewport: const Size(360, 800),
        brightness: Brightness.light,
        textScale: 1.3,
      );
      expect(tester.takeException(), isNull);

      final Finder tiles = find.descendant(
        of: _cellOf(HomeSectionId.companyTasks),
        matching: find.byType(HomeTaskTile),
      );
      expect(tiles, findsNWidgets(TaskStatus.values.length));
      final List<double> heights = <double>[
        for (int i = 0; i < tiles.evaluate().length; i++)
          tester.getSize(tiles.at(i)).height,
      ];
      for (final double height in heights) {
        expect(
          height,
          closeTo(heights.first, 0.01),
          reason: '状态只换底色，不得让卡片忽高忽低',
        );
      }
      debugPrint(
        'CARD_GEOMETRY status-invariant=${heights.first} '
        'count=${heights.length}',
      );
    });
  });

  group('自然换行与内容密度', () {
    testWidgets('任务两行省略、目标与今天日志完整换行，区标题用 body 档', (WidgetTester tester) async {
      const String longTitle =
          '推进进行中事项的复盘并完成第三季度经营分析、下季度目标拆解与客户成功分级服务标准同步，覆盖全部区域负责人';
      const String longGoal =
          '把跨境履约时效从平均 72 小时压缩到 48 小时以内，并完成华东、华南两个区域的仓配流程复盘、责任人确认和下一季度改进计划。';
      const String longJournal =
          '今天完成华东仓储试点验收，和运营、财务确认了验收缺口与补数计划；明天需要把风险清单同步给区域负责人，并约定下一次复盘时间，同时整理客户成功分级服务标准。';
      const String shortTitle = '短任务';
      final DateTime due = DateTime(2026, 9, 22);

      final HomeTestRepository repository = HomeTestRepository()
        ..goals = const <HomeGoalSummary>[
          HomeGoalSummary(id: 'g1', text: longGoal),
        ]
        ..companyTasks = <HomeTaskSummary>[
          HomeTaskSummary(
            id: 'c1',
            title: longTitle,
            status: TaskStatus.ongoing,
            dueAt: due,
          ),
        ]
        ..related = const <HomeTaskSummary>[
          HomeTaskSummary(
            id: 'r1',
            title: shortTitle,
            status: TaskStatus.closed,
          ),
          HomeTaskSummary(
            id: 'r2',
            title: '另一个短任务',
            status: TaskStatus.pendingReview,
          ),
        ]
        ..journals = <HomeJournalSummary>[
          HomeJournalSummary(
            id: 'j1',
            businessDate: DateTime(2026, 9, 20),
            text: longJournal,
          ),
        ];

      await pumpHomeAudit(
        tester,
        repository: repository,
        viewport: const Size(360, 800),
        brightness: Brightness.light,
        textScale: 1.0,
      );
      expect(tester.takeException(), isNull);

      final Finder companyTitle = find.descendant(
        of: _cellOf(HomeSectionId.companyTasks),
        matching: find.text(HomeSectionId.companyTasks.title),
      );
      final Text header = tester.widget<Text>(companyTitle);
      expect(
        header.style?.fontSize,
        AppTheme.text(tester.element(companyTitle)).body.fontSize,
      );
      expect(header.style?.fontWeight, FontWeight.w600);
      expect(header.maxLines, 2);

      final Text title = tester.widget<Text>(find.text(longTitle));
      expect(title.maxLines, 2);
      expect(title.overflow, TextOverflow.ellipsis);
      expect(title.softWrap ?? true, isTrue);
      // 原名里的「进行中」是业务文字，不是状态标签；不得因去标签而清理。
      expect(find.text('进行中'), findsNothing);
      expect(
        tester
            .renderObject<RenderParagraph>(find.text(longTitle))
            .didExceedMaxLines,
        isTrue,
        reason: '长任务标题应明确省略到两行，而不是单行横向滚动',
      );

      final Text goal = tester.widget<Text>(find.text(longGoal));
      expect(goal.maxLines, isNull);
      final RenderParagraph goalParagraph = tester
          .renderObject<RenderParagraph>(find.text(longGoal));
      expect(goalParagraph.didExceedMaxLines, isFalse);
      expect(goalParagraph.size.height, greaterThan(30));

      final Text journal = tester.widget<Text>(find.text(longJournal));
      expect(journal.maxLines, isNull);
      expect(
        tester
            .renderObject<RenderParagraph>(find.text(longJournal))
            .didExceedMaxLines,
        isFalse,
        reason: '今天的日志不能在第三行截断，完整正文应可在日志区滚动阅读',
      );

      // 首页不再用单行横向跑马灯理解标题/正文。
      expect(
        find.descendant(
          of: find.byType(HomeFourGrid),
          matching: find.byType(OverflowText),
        ),
        findsNothing,
      );

      final Finder companyTile = _tileIn(HomeSectionId.companyTasks, longTitle);
      final AppColors colors = AppTheme.colors(tester.element(companyTile));
      final Finder dateText = find.descendant(
        of: companyTile,
        matching: find.text(AppDate.day(due)),
      );
      expect(tester.widget<Text>(dateText).style?.color, colors.inkMuted);

      // 短任务不是被压成单行小药丸：仍有基本触控高度；长标题再自然增高。
      final Finder shortTile = _tileIn(
        HomeSectionId.myRelatedTasks,
        shortTitle,
      );
      expect(tester.getSize(shortTile).height, greaterThanOrEqualTo(48));
      expect(
        tester.getSize(companyTile).height,
        greaterThan(tester.getSize(shortTile).height),
      );
      debugPrint(
        'CARD_GEOMETRY scale=1.0 short=${tester.getSize(shortTile).height} '
        'long=${tester.getSize(companyTile).height}',
      );
    });
  });

  group('独立滚动与点击可达', () {
    testWidgets('今天的长日志可在本区读到末句且仍可打开全文', (WidgetTester tester) async {
      final String body =
          '${List<String>.filled(30, '完成客户回访并整理反馈，下一步跟进需求确认。').join('\n')}\n末句：已确认交付安排。';
      final HomeTestRepository repository = _densityRepository()
        ..journals = <HomeJournalSummary>[
          HomeJournalSummary(
            id: 'today-full',
            businessDate: DateTime(2026, 9, 20),
            text: body,
          ),
        ];
      final List<String> opened = <String>[];
      await pumpHomeAudit(
        tester,
        repository: repository,
        viewport: const Size(360, 800),
        brightness: Brightness.light,
        textScale: 1.3,
        actions: _spy(<String>[], opened),
      );
      final ScrollableState journal = tester.state<ScrollableState>(
        _stackScrollerOf(HomeSectionId.recentJournals),
      );
      final ScrollableState tasks = tester.state<ScrollableState>(
        _stackScrollerOf(HomeSectionId.myRelatedTasks),
      );
      expect(journal.position.maxScrollExtent, greaterThan(0));
      expect(tester.widget<Text>(find.text(body)).maxLines, isNull);

      await tester.drag(
        _stackOf(HomeSectionId.recentJournals),
        const Offset(0, -220),
      );
      await tester.pumpAndSettle();
      expect(journal.position.pixels, greaterThan(0));
      expect(tasks.position.pixels, 0);
      expect(repository.journalCalls, 1);

      journal.position.jumpTo(journal.position.maxScrollExtent);
      await tester.pumpAndSettle();
      final Rect cell = tester.getRect(_cellOf(HomeSectionId.recentJournals));
      final Rect paragraph = tester.getRect(find.text(body));
      expect(paragraph.bottom, lessThanOrEqualTo(cell.bottom));
      expect(paragraph.bottom, greaterThan(cell.top));
      await tester.tapAt(Offset(paragraph.center.dx, paragraph.bottom - 8));
      await tester.pump();
      expect(opened, <String>['today-full']);
      expect(tester.takeException(), isNull);
    });

    for (final Brightness brightness in <Brightness>[
      Brightness.light,
      Brightness.dark,
    ]) {
      testWidgets('${brightnessToken(brightness)}：360 宽 1.3 可点击、两区独立滚动', (
        WidgetTester tester,
      ) async {
        final HomeTestRepository repository = _densityRepository();
        final List<String> openedTasks = <String>[];
        final List<String> openedJournals = <String>[];

        await pumpHomeAudit(
          tester,
          repository: repository,
          viewport: const Size(360, 800),
          brightness: brightness,
          textScale: 1.3,
          actions: _spy(openedTasks, openedJournals),
        );
        expect(tester.takeException(), isNull);

        final Finder relatedTiles = find.descendant(
          of: _cellOf(HomeSectionId.myRelatedTasks),
          matching: find.byType(HomeTaskTile),
        );
        final List<double> relatedTileHeights = <double>[
          for (int i = 0; i < relatedTiles.evaluate().length; i++)
            tester.getSize(relatedTiles.at(i)).height,
        ];
        debugPrint(
          'CARD_GEOMETRY scale=1.3 ${brightnessToken(brightness)} '
          'count=${relatedTileHeights.length} '
          'min=${relatedTileHeights.reduce((double a, double b) => a < b ? a : b)} '
          'max=${relatedTileHeights.reduce((double a, double b) => a > b ? a : b)}',
        );

        final HomeTaskSummary firstTask = repository.related.first;
        await tester.tap(find.text(firstTask.title));
        await tester.pump();
        expect(openedTasks, <String>[firstTask.id]);

        final HomeJournalSummary firstJournal = repository.journals.first;
        await tester.tap(find.text(firstJournal.text));
        await tester.pump();
        expect(openedJournals, <String>[firstJournal.id]);

        final ScrollableState related = tester.state<ScrollableState>(
          _stackScrollerOf(HomeSectionId.myRelatedTasks),
        );
        final ScrollableState company = tester.state<ScrollableState>(
          _stackScrollerOf(HomeSectionId.companyTasks),
        );
        expect(related.position.pixels, 0);
        expect(company.position.pixels, 0);

        await tester.drag(
          _stackOf(HomeSectionId.myRelatedTasks),
          const Offset(0, -200),
        );
        await tester.pump();
        expect(related.position.pixels, greaterThan(0));
        expect(company.position.pixels, 0);
        final double relatedPixels = related.position.pixels;

        await tester.drag(
          _stackOf(HomeSectionId.companyTasks),
          const Offset(0, -200),
        );
        await tester.pump();
        expect(company.position.pixels, greaterThan(0));
        expect(related.position.pixels, relatedPixels);

        // 格内滚动不应转成整页刷新/重新读取。
        expect(repository.goalsCalls, 1);
        expect(repository.companyTaskCalls, 1);
        expect(repository.relatedCalls, 1);
        expect(repository.journalCalls, 1);
      });
    }
  });

  group('真实渲染截图', () {
    testWidgets('390x844 / 1.0 / light：混合成功与读取失败', (WidgetTester tester) async {
      await _captureDensity(
        tester,
        repository: _densityRepository(mixed: true),
        viewport: const Size(390, 844),
        brightness: Brightness.light,
        textScale: 1.0,
        name: '390x844-scale-1.0-light-density-mixed',
        mixed: true,
      );
    });

    testWidgets('420x900 / 1.0 / light：混合成功与读取失败', (WidgetTester tester) async {
      await _captureDensity(
        tester,
        repository: _densityRepository(mixed: true),
        viewport: const Size(420, 900),
        brightness: Brightness.light,
        textScale: 1.0,
        name: '420x900-scale-1.0-light-density-mixed',
        mixed: true,
      );
    });

    testWidgets('360x800 / 1.3 / dark：混合成功与读取失败', (WidgetTester tester) async {
      await _captureDensity(
        tester,
        repository: _densityRepository(mixed: true),
        viewport: const Size(360, 800),
        brightness: Brightness.dark,
        textScale: 1.3,
        name: '360x800-scale-1.3-dark-density-mixed',
        mixed: true,
      );
    });

    testWidgets('390x844 / 1.0 / light：全四区成功', (WidgetTester tester) async {
      await _captureDensity(
        tester,
        repository: _densityRepository(),
        viewport: const Size(390, 844),
        brightness: Brightness.light,
        textScale: 1.0,
        name: '390x844-scale-1.0-light-density-ready',
        mixed: false,
      );
    });
  });
}

// ------------------------------------------------------------------ 测试脚手架

Finder _cellOf(HomeSectionId id) => find.byKey(HomeSectionCard.keyFor(id));

Finder _tileIn(HomeSectionId id, String title) => find
    .ancestor(
      of: find.descendant(of: _cellOf(id), matching: find.text(title)),
      matching: find.byType(HomeTaskTile),
    )
    .first;

Finder _stackOf(HomeSectionId id) => find
    .descendant(of: _cellOf(id), matching: find.byType(OverflowStack))
    .first;

Finder _stackScrollerOf(HomeSectionId id) =>
    find.descendant(of: _stackOf(id), matching: find.byType(Scrollable)).first;

void _expectFourEqualCells(WidgetTester tester) {
  final Size first = tester.getSize(_cellOf(HomeSectionId.companyGoals));
  for (final HomeSectionId id in HomeSectionId.values) {
    expect(tester.getSize(_cellOf(id)), first, reason: id.name);
  }
}

TaskStatus _statusFor(int index) =>
    TaskStatus.values[index % TaskStatus.values.length];

HomeTaskSummary _statusTask(TaskStatus status) {
  final String title = switch (status) {
    TaskStatus.pendingReview => '供应商准入材料与合规复核',
    TaskStatus.rejected => '预算调整申请与费用重排说明',
    TaskStatus.ongoing => '季度经营复盘与下季度目标拆解',
    TaskStatus.closed => '客户成功分级服务标准整理',
  };
  return HomeTaskSummary(
    id: 'status-${status.name}',
    title: title,
    status: status,
    // 右上只收今天/未来；四种状态都必须带有效截止日才进入对照。
    dueAt: DateTime(2026, 9, 22),
  );
}

HomeTestRepository _densityRepository({bool mixed = false}) {
  // 审计夹具使用自然业务名称，不把状态词或序号写进标题；4 状态保留在 status。
  // 右上日期从今天（2026-09-20）起按升序排列，尊重服务端排序契约。
  final List<HomeTaskSummary> companyTasks = <HomeTaskSummary>[
    HomeTaskSummary(
      id: 'c1',
      title: '完成第三季度经营复盘与下季度目标拆解',
      status: TaskStatus.ongoing,
      dueAt: DateTime(2026, 9, 21),
    ),
    HomeTaskSummary(
      id: 'c2',
      title: '整理客户成功分级服务标准与续约风险清单',
      status: TaskStatus.closed,
      dueAt: DateTime(2026, 9, 22),
    ),
    HomeTaskSummary(
      id: 'c3',
      title: '供应商准入材料与合规复核',
      status: TaskStatus.pendingReview,
      dueAt: DateTime(2026, 9, 23),
    ),
    HomeTaskSummary(
      id: 'c4',
      title: '预算调整申请与费用重排说明',
      status: TaskStatus.rejected,
      dueAt: DateTime(2026, 9, 24),
    ),
  ];
  const List<String> relatedTitles = <String>[
    '跟进华东区域仓储自动化试点验收并完成跨部门问题清单闭环',
    '推进客户成功分级服务标准与续约风险复盘',
    '完成华南区域仓配流程复盘与责任人确认',
    '整理第三季度经营复盘缺口数据并同步区域负责人',
    '制定供应商准入材料复核清单',
    '确认重点客户季度服务响应与续约计划',
    '完成预算调整说明与费用重排方案',
    '跟进客户现场需求复盘与交付风险确认',
    '整理下季度目标拆解初稿并约定评审时间',
    '完成仓储试点验收问题整改与复测',
  ];
  final List<HomeTaskSummary> related = <HomeTaskSummary>[
    for (int i = 1; i <= relatedTitles.length; i++)
      HomeTaskSummary(
        id: 'r$i',
        title: relatedTitles[i - 1],
        status: _statusFor(i),
        dueAt: i.isEven ? DateTime(2026, 9, 20 + i) : null,
      ),
  ];
  final HomeTestRepository repository = HomeTestRepository()
    ..goals = mixed
        ? const <HomeGoalSummary>[]
        : const <HomeGoalSummary>[
            HomeGoalSummary(
              id: 'g1',
              text: '把跨境履约时效从平均 72 小时压缩到 48 小时以内，并完成华东、华南两个区域的仓配流程复盘与责任人确认。',
            ),
            HomeGoalSummary(
              id: 'g2',
              text: '在第四季度前建立客户成功分级服务标准，覆盖重点客户的续约风险、服务响应与季度复盘节奏。',
            ),
          ]
    ..companyTasks = companyTasks
    ..related = related
    ..journals = <HomeJournalSummary>[
      HomeJournalSummary(
        id: 'j1',
        businessDate: DateTime(2026, 9, 20),
        text: '今天完成华东仓储试点验收，和运营、财务确认了验收缺口与补数计划；明天需要把风险清单同步给区域负责人，并约定下一次复盘时间。',
      ),
      HomeJournalSummary(
        id: 'j2',
        businessDate: DateTime(2026, 9, 19),
        text: '整理了客户成功分级服务标准的第一版，和销售确认重点客户的续约风险；接下来补齐服务响应时限与季度复盘模板。',
      ),
      HomeJournalSummary(
        id: 'j3',
        businessDate: DateTime(2026, 9, 18),
        text: '跟进华南区域仓配流程复盘，发现两个交接环节的责任边界不清；已约运营与财务在周五前给出调整方案。',
      ),
      HomeJournalSummary(
        id: 'j4',
        businessDate: DateTime(2026, 9, 17),
        text: '把第三季度经营复盘的缺口数据补齐，并同步给各区域负责人；下周需要完成下季度目标拆解的初稿。',
      ),
    ];
  if (mixed) {
    repository.companyTasksError = const FieldHomeFailure(
      HomeFailureKind.unknown,
      '服务暂时不可用，请稍后重试。',
    );
  }
  return repository;
}

FieldPageActions _spy(List<String> tasks, List<String> journals) =>
    FieldPageActions(
      openTaskDetail: tasks.add,
      openJournalDetail: journals.add,
      setJournalFace: (_) {},
      goToBranch: (_) {},
    );

Future<void> _captureDensity(
  WidgetTester tester, {
  required HomeTestRepository repository,
  required Size viewport,
  required Brightness brightness,
  required double textScale,
  required String name,
  required bool mixed,
}) async {
  await pumpHomeAudit(
    tester,
    repository: repository,
    viewport: viewport,
    brightness: brightness,
    textScale: textScale,
  );
  expect(tester.takeException(), isNull);
  expect(
    tester.getRect(find.byKey(FieldHomePage.topActionKey)).top,
    greaterThanOrEqualTo(24),
    reason: '无 appBar 时顶部安全区仍须生效',
  );
  _expectNoVisibleStatusLabels();

  if (mixed) {
    // 成功、真实空态与读取失败同时在场；空态没有可见重试，失败可重试。
    expect(find.text('读取失败'), findsOneWidget);
    expect(find.text('重新读取'), findsOneWidget);
    expect(find.text('暂无内容'), findsOneWidget);
    expect(find.byType(PaperButton), findsOneWidget);
  } else {
    expect(find.text('读取失败'), findsNothing);
    expect(find.text('暂无内容'), findsNothing);
    expect(find.byType(HomeTaskTile), findsNWidgets(14));
    expect(find.byType(HomeGoalTile), findsNWidgets(2));
    expect(find.byType(HomeJournalTile), findsNWidgets(1));
  }

  final String path = await captureHomeAuditPng(
    tester,
    name,
    outputDirectory: homeAuditCacheDirectory('home-density-final'),
  );
  debugPrint('HOME_DENSITY_AUDIT $path');
}

void _expectNoVisibleStatusLabels() {
  expect(find.byType(TaskStatusChip), findsNothing);
  for (final TaskStatus status in TaskStatus.values) {
    expect(
      find.text(status.label),
      findsNothing,
      reason: '${status.label} 不应再作为独立可见状态字出现',
    );
  }
}
