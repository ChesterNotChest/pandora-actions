import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/ui/task_status.dart';
import 'package:pandora_actions/field/features/annotations/annotation_repository.dart';
import 'package:pandora_actions/field/features/home/home_preview.dart';
import 'package:pandora_actions/field/features/home/home_expanded_page.dart';
import 'package:pandora_actions/field/features/home/home_models.dart';
import 'package:pandora_actions/field/features/home/home_repository.dart';
import 'package:pandora_actions/field/features/home/home_tiles.dart';
import 'package:pandora_actions/field/features/journal/domain/journal_entry.dart';
import 'package:pandora_actions/field/features/journal/ui/journal_read_page.dart';

import 'home_audit_support.dart';
import '../journal/support/journal_test_support.dart'
    show
        FakeAnnotationRepository,
        FakeJournalRepository,
        TestJournalClock,
        journalTestBusinessDate,
        journalTestInstant,
        journalTestHost,
        sampleEntry;

import 'package:pandora_actions/field/pages/field_home_page.dart';
import 'package:pandora_actions/field/pages/field_task_detail_page.dart';

class _HomeRepository implements FieldHomeRepository {
  final tasks = [
    for (int i = 1; i <= 10; i++)
      HomeTaskSummary(
        id: '$i',
        title: '任务$i',
        status: TaskStatus.ongoing,
        dueAt: DateTime(2099, 1, 1),
      ),
  ];
  @override
  Future<List<HomeGoalSummary>> loadCompanyGoals() async => [];
  @override
  Future<List<HomeTaskSummary>> loadCompanyTopTasks() async => tasks;
  @override
  Future<List<HomeTaskSummary>> loadMyRelatedTasks() async => tasks;
  @override
  Future<List<HomeJournalSummary>> loadRecentJournals() async => [];
}

void main() {
  for (final section in [
    HomeSectionId.companyTasks,
    HomeSectionId.myRelatedTasks,
  ]) {
    testWidgets('$section 展开卡片留白、间距、真实信息和点击', (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.runAsync(loadEmbeddedHomeFont);
      final repository = HomeTestRepository()
        ..companyTasks = [
          testTask('a', dueAt: DateTime(2026, 10, 24)),
          testTask(
            'b',
            status: TaskStatus.ongoing,
            dueAt: DateTime(2026, 10, 25),
          ),
        ];
      repository.related = repository.companyTasks;
      String? opened;
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: HomeExpandedPage(
            section: section,
            repository: repository,
            clock: TestHomeClock(DateTime(2026, 10, 22)),
            onOpenTask: (task) => opened = task.id,
          ),
        ),
      );
      await tester.pumpAndSettle();
      final tiles = find.byType(HomeTaskTile);
      expect(tiles, findsNWidgets(2));
      final first = tester.getRect(tiles.at(0));
      final second = tester.getRect(tiles.at(1));
      expect(first.left, 16);
      expect(390 - first.right, 16);
      expect(second.top - first.bottom, greaterThanOrEqualTo(12));
      expect(
        tester.widget<HomeTaskTile>(tiles.first).contentPadding,
        const EdgeInsets.all(16),
      );
      expect(find.text('进行中'), findsNWidgets(2));
      expect(find.textContaining('截止'), findsNWidgets(2));
      await tester.tap(tiles.first);
      await tester.pump();
      expect(opened, 'a');
      expect(repository.companyTaskCalls + repository.relatedCalls, 1);
      expect(tester.takeException(), isNull);
    });
  }
  testWidgets('窄屏大字展开卡片不溢出，预览不显示展开状态标签', (tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.runAsync(loadEmbeddedHomeFont);
    final task = testTask('long', dueAt: DateTime(2026, 10, 24));
    Widget host(bool expanded) => MaterialApp(
      theme: AppTheme.light(),
      home: MediaQuery(
        data: const MediaQueryData(textScaler: TextScaler.linear(1.6)),
        child: Scaffold(
          body: Padding(
            padding: const EdgeInsets.all(16),
            child: HomeTaskTile(
              task: task,
              expanded: expanded,
              onOpen: () {},
              contentPadding: const EdgeInsets.all(16),
            ),
          ),
        ),
      ),
    );
    await tester.pumpWidget(host(true));
    await tester.pumpAndSettle();
    expect(find.text('进行中'), findsOneWidget);
    expect(find.textContaining('截止'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(host(false));
    await tester.pumpAndSettle();
    expect(find.text('进行中'), findsNothing);
    expect(find.textContaining('截止'), findsNothing);
    expect(tester.takeException(), isNull);
  });
  testWidgets('键盘只能先展开板块，隐藏测量条目不获得焦点', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(body: FieldHomePage(repository: _HomeRepository())),
      ),
    );
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(find.byType(HomeExpandedPage), findsOneWidget);
    expect(
      tester.widget<HomeExpandedPage>(find.byType(HomeExpandedPage)).section,
      HomeSectionId.companyGoals,
    );
    expect(find.byType(FieldTaskDetailPage), findsNothing);
  });
  testWidgets('十条仅容纳三条时显示+7且不能格内滚动', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 200,
              height: 200,
              child: HomePreview(
                items: [
                  for (int i = 0; i < 10; i++)
                    SizedBox(height: 48, child: Text('条目$i')),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('+7'), findsOneWidget);
    expect(find.byType(Scrollable), findsNothing);
    await tester.dragFrom(
      tester.getCenter(find.byType(HomePreview)),
      const Offset(0, -100),
    );
    await tester.pumpAndSettle();
    expect(find.text('+7'), findsOneWidget);
  });
  testWidgets('日志溢出使用展开全文而非+1', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 180,
            height: 100,
            child: HomePreview(
              journal: true,
              items: [SizedBox(height: 400, child: Text('日志' * 100))],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('展开全文'), findsOneWidget);
    expect(find.text('+1'), findsNothing);
  });
  testWidgets('主页点击先进入展开列表，详情返回展开层再回四格', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(body: FieldHomePage(repository: _HomeRepository())),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('公司十大任务'));
    await tester.pumpAndSettle();
    expect(find.byType(HomeExpandedPage), findsOneWidget);
    expect(find.byType(FieldTaskDetailPage), findsNothing);
    await tester.tap(find.text('任务1').last);
    await tester.pumpAndSettle();
    expect(find.byType(FieldTaskDetailPage), findsOneWidget);
    Navigator.of(tester.element(find.byType(FieldTaskDetailPage))).pop();
    await tester.pumpAndSettle();
    expect(find.byType(HomeExpandedPage), findsOneWidget);
    Navigator.of(tester.element(find.byType(HomeExpandedPage))).pop();
    await tester.pumpAndSettle();
    expect(find.byType(HomeExpandedPage), findsNothing);
    expect(find.text('公司十大任务'), findsOneWidget);
  });

  testWidgets('personalTopTasksRemainTenNotAll', (tester) async {
    final HomeTestRepository repository = HomeTestRepository()
      ..related = <HomeTaskSummary>[
        for (int i = 1; i <= 12; i++) testTask('r$i'),
      ];
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: HomeExpandedPage(
          section: HomeSectionId.myRelatedTasks,
          repository: repository,
          clock: TestHomeClock(DateTime(2026, 9, 20)),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final Finder list = find
        .descendant(
          of: find.byType(HomeExpandedPage),
          matching: find.byType(Scrollable),
        )
        .first;
    await tester.scrollUntilVisible(find.text('任务 r10'), 120, scrollable: list);
    await tester.pumpAndSettle();
    expect(find.text('任务 r10'), findsOneWidget);
    expect(find.text('任务 r11'), findsNothing);
    expect(find.text('任务 r12'), findsNothing);
    expect(find.text('查看全部'), findsNothing);
  });

  testWidgets('todayLogEditableHistoryReadOnlyInExpanded', (tester) async {
    final HomeTestRepository homeRepository = HomeTestRepository()
      ..journals = <HomeJournalSummary>[
        testJournal('101', DateTime(2026, 9, 1)),
      ];
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: HomeExpandedPage(
          section: HomeSectionId.recentJournals,
          repository: homeRepository,
          clock: TestHomeClock(DateTime(2026, 9, 1)),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(JournalReadPage), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();

    final JournalEntry today = sampleEntry(
      id: '101',
      businessDate: journalTestBusinessDate,
      body: '今天全文',
      isOwn: true,
    );
    await pumpExpandedJournal(
      tester,
      entry: today,
      annotations: FakeAnnotationRepository(),
    );
    expect(find.text('今天全文'), findsOneWidget);
    expect(find.text('修改日志'), findsOneWidget);
    expect(find.textContaining('历史日志'), findsNothing);
    await tester.tap(find.byKey(const Key('journal-read-edit-button')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('journal-body-field')), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
    final JournalEntry history = sampleEntry(
      id: '102',
      businessDate: journalTestBusinessDate.subtract(const Duration(days: 1)),
      body: '历史全文',
      isOwn: true,
    );
    await pumpExpandedJournal(
      tester,
      entry: history,
      annotations: FakeAnnotationRepository(),
    );
    expect(find.text('历史全文'), findsOneWidget);
    expect(find.text('修改日志'), findsNothing);
    expect(find.byKey(const Key('journal-read-edit-button')), findsNothing);
    expect(find.textContaining('历史日志'), findsNothing);
  });

  testWidgets('commentsIndependentAndOnlyTodayTagsEditable', (tester) async {
    final FakeAnnotationRepository annotations = FakeAnnotationRepository(
      selected: const <TagLabel>[TagLabel(1, '研发', '#AABBCC')],
    );
    final JournalEntry today = sampleEntry(
      id: '103',
      businessDate: journalTestBusinessDate,
      body: '今天全文',
      isOwn: true,
    );
    await pumpExpandedJournal(tester, entry: today, annotations: annotations);
    expect(find.text('写评论'), findsOneWidget);
    expect(find.text('发表'), findsOneWidget);
    expect(find.byTooltip('添加标签'), findsOneWidget);
    expect(find.textContaining('研发'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
    final JournalEntry history = sampleEntry(
      id: '104',
      businessDate: journalTestBusinessDate.subtract(const Duration(days: 1)),
      body: '历史全文',
      isOwn: true,
    );
    await pumpExpandedJournal(tester, entry: history, annotations: annotations);
    expect(find.text('写评论'), findsOneWidget);
    expect(find.text('发表'), findsOneWidget);
    expect(find.byTooltip('添加标签'), findsNothing);
    expect(find.text('修改日志'), findsNothing);
    expect(find.textContaining('研发'), findsOneWidget);
  });
}

Future<void> pumpExpandedJournal(
  WidgetTester tester, {
  required JournalEntry entry,
  required FakeAnnotationRepository annotations,
}) async {
  tester.view.physicalSize = const Size(900, 1400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final bool isToday = entry.businessDate == journalTestBusinessDate;
  final FakeJournalRepository repository = FakeJournalRepository(
    todayEntry: isToday ? entry : null,
    entries: <JournalEntry>[entry],
  );
  await tester.pumpWidget(
    journalTestHost(
      JournalReadPage(
        journalId: entry.id,
        repository: repository,
        clock: TestJournalClock(journalTestInstant),
        annotationRepository: annotations,
      ),
    ),
  );
  await tester.pumpAndSettle();
}
