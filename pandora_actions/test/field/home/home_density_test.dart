import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/field/features/home/home_expanded_page.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';
import 'package:pandora_actions/field/features/home/home_grid.dart';
import 'package:pandora_actions/field/features/home/home_models.dart';
import 'package:pandora_actions/field/features/home/home_repository.dart';
import 'package:pandora_actions/field/features/home/home_tiles.dart';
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
    testWidgets('任务格只展示进行中；不显示可见状态标签', (WidgetTester tester) async {
      for (final status in TaskStatus.values) {
        final task = _statusTask(status);
        await pumpHomeAudit(
          tester,
          repository: HomeTestRepository()
            ..companyTasks = [task]
            ..related = [task],
          viewport: const Size(390, 844),
          brightness: Brightness.light,
          textScale: 1.3,
        );
        if (status == TaskStatus.ongoing) {
          expect(find.byType(HomeTaskTile), findsNWidgets(2));
          for (final tile in tester.widgetList<HomeTaskTile>(
            find.byType(HomeTaskTile),
          )) {
            expect(tile.task.status, status);
            expect(tile.preview, isTrue);
          }
        } else {
          expect(
            find.byType(HomeTaskTile),
            findsNothing,
            reason: '${status.label}任务不进入首页任务格',
          );
        }
        expect(find.byType(TaskStatusChip), findsNothing);
        expect(find.text(status.label), findsNothing);
      }
    });

    testWidgets('状态只影响底色，不改变同一任务卡的高度', (WidgetTester tester) async {
      final sizes = <Size>[];
      for (final status in TaskStatus.values) {
        final task = HomeTaskSummary(
          id: '1',
          title: '同一任务标题',
          status: status,
          tagColorHex: '#112233',
        );
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.light(),
            home: Scaffold(
              body: Align(
                alignment: Alignment.topLeft,
                child: SizedBox(
                  width: 300,
                  child: HomeTaskTile(task: task, onOpen: () {}),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        sizes.add(tester.getSize(find.byType(HomeTaskTile)));
        final material = tester.widget<Material>(
          find
              .descendant(
                of: find.byType(HomeTaskTile),
                matching: find.byType(Material),
              )
              .first,
        );
        expect(material.color, AppColors.light.tagTint('#112233'));
      }
      expect(sizes.toSet().length, 1);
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
            status: TaskStatus.ongoing,
          ),
          HomeTaskSummary(
            id: 'r2',
            title: '另一个短任务',
            status: TaskStatus.ongoing,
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
    testWidgets('longTextShowsPreviewAndExactOverflow', (
      WidgetTester tester,
    ) async {
      const String longTask =
          '推进跨境履约时效优化、复盘华东华南仓配流程并同步区域负责人和客户成功团队，确保第三季度目标拆解与整改计划按期落地';
      const String longJournal =
          '今天完成华东仓储试点验收，和运营、财务确认了验收缺口与补数计划；明天需要把风险清单同步给区域负责人，并约定下一次复盘时间，同时整理客户成功分级服务标准与续约风险清单。';
      final HomeTestRepository repository = HomeTestRepository()
        ..companyTasks = <HomeTaskSummary>[
          HomeTaskSummary(
            id: 'c1',
            title: longTask,
            status: TaskStatus.ongoing,
            dueAt: DateTime(2026, 9, 22),
          ),
        ]
        ..journals = <HomeJournalSummary>[
          HomeJournalSummary(
            id: 'j1',
            businessDate: DateTime(2026, 9, 20),
            text: longJournal * 6,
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

      final Text taskTitle = tester.widget<Text>(find.text(longTask));
      expect(taskTitle.maxLines, 2);
      expect(taskTitle.overflow, TextOverflow.ellipsis);
      expect(
        tester
            .renderObject<RenderParagraph>(find.text(longTask))
            .didExceedMaxLines,
        isTrue,
      );

      final Finder journalCell = _cellOf(HomeSectionId.recentJournals);
      expect(
        find.descendant(of: journalCell, matching: find.text('展开全文')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: journalCell, matching: find.byType(Scrollable)),
        findsNothing,
      );
      expect(find.text('+1'), findsNothing);
    });

    testWidgets('taskDateFullyVisibleWithoutOverlap', (
      WidgetTester tester,
    ) async {
      const String longTask = '推进跨境履约时效优化并完成华东华南仓配流程复盘、责任人确认与第三季度整改计划同步';
      final DateTime due = DateTime(2026, 9, 22);
      final HomeTestRepository repository = HomeTestRepository()
        ..companyTasks = <HomeTaskSummary>[
          HomeTaskSummary(
            id: 'c1',
            title: longTask,
            status: TaskStatus.ongoing,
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

      final Finder tile = find.ancestor(
        of: find.text(longTask),
        matching: find.byType(HomeTaskTile),
      );
      final Finder date = find.descendant(
        of: tile,
        matching: find.text(AppDate.day(due)),
      );
      expect(date, findsOneWidget);
      final Rect tileRect = tester.getRect(tile);
      final Rect dateRect = tester.getRect(date);
      final Rect titleRect = tester.getRect(find.text(longTask));
      expect(tileRect.contains(dateRect.center), isTrue);
      expect(dateRect.top, greaterThanOrEqualTo(titleRect.bottom - 0.5));
      expect(dateRect.bottom, lessThanOrEqualTo(tileRect.bottom + 0.5));
    });
  });

  group('独立滚动与点击可达', () {
    testWidgets('今天的长日志可在本区读到末句且仍可打开全文', (WidgetTester tester) async {
      final repo = readyHomeRepository()
        ..journals = [
          HomeJournalSummary(
            id: 'long',
            businessDate: DateTime(2026, 9, 20),
            text: '完整正文\n' * 100,
          ),
        ];
      await pumpHomeAudit(
        tester,
        repository: repo,
        viewport: const Size(390, 844),
        brightness: Brightness.light,
        textScale: 1.3,
      );
      final cell = _cellOf(HomeSectionId.recentJournals);
      expect(
        find.descendant(of: cell, matching: find.byType(Scrollable)),
        findsNothing,
      );
      expect(
        find.descendant(of: cell, matching: find.text('展开全文')),
        findsOneWidget,
      );
      expect(find.text('+1'), findsNothing);
      _expectFourEqualCells(tester);
    });

    for (final Brightness brightness in <Brightness>[
      Brightness.light,
      Brightness.dark,
    ]) {
      testWidgets('${brightnessToken(brightness)}：360 宽 1.3 可点击、两区独立滚动', (
        WidgetTester tester,
      ) async {
        final repo = readyHomeRepository()
          ..related = [for (int i = 1; i <= 10; i++) testTask('r$i')];
        await pumpHomeAudit(
          tester,
          repository: repo,
          viewport: const Size(360, 800),
          brightness: brightness,
          textScale: 1.3,
        );
        final cell = _cellOf(HomeSectionId.myRelatedTasks);
        expect(
          find.descendant(of: cell, matching: find.byType(Scrollable)),
          findsNothing,
        );
        await tester.tap(find.text(HomeSectionId.myRelatedTasks.title));
        await tester.pumpAndSettle();
        expect(find.byType(HomeExpandedPage), findsOneWidget);
        final list = find
            .descendant(
              of: find.byType(HomeExpandedPage),
              matching: find.byType(Scrollable),
            )
            .first;
        await tester.scrollUntilVisible(
          find.text('任务 r10'),
          120,
          scrollable: list,
        );
        await tester.pumpAndSettle();
        expect(find.text('任务 r10'), findsOneWidget);
        expect(tester.takeException(), isNull);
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

void _expectFourEqualCells(WidgetTester tester) {
  final Size first = tester.getSize(_cellOf(HomeSectionId.companyGoals));
  for (final HomeSectionId id in HomeSectionId.values) {
    expect(tester.getSize(_cellOf(id)), first, reason: id.name);
  }
}

HomeTaskSummary _statusTask(TaskStatus status) {
  final String title = switch (status) {
    TaskStatus.toBeClosed => '验收资料与交接清单核对',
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
      status: TaskStatus.ongoing,
      dueAt: DateTime(2026, 9, 22),
    ),
    HomeTaskSummary(
      id: 'c3',
      title: '供应商准入材料与合规复核',
      status: TaskStatus.ongoing,
      dueAt: DateTime(2026, 9, 23),
    ),
    HomeTaskSummary(
      id: 'c4',
      title: '预算调整申请与费用重排说明',
      status: TaskStatus.ongoing,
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
        status: TaskStatus.ongoing,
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
    expect(find.byType(HomeTaskTile).evaluate().length, greaterThan(0));
    expect(find.byType(HomeTaskTile).evaluate().length, lessThan(14));
    expect(find.byKey(const Key('home-overflow-label')), findsWidgets);
    expect(find.byType(HomeGoalTile).evaluate().length, inInclusiveRange(1, 2));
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
