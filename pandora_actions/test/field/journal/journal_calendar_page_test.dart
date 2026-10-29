import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';
import 'package:pandora_actions/field/features/journal/journal.dart';
import 'package:pandora_actions/field/features/journal/ui/journal_day_marker.dart';
import 'package:pandora_actions/field/features/person_calendar/field_person_calendar_page.dart';
import 'package:pandora_actions/field/navigation/field_page_dependencies.dart';
import 'package:pandora_actions/field/pages/field_journal_page.dart';
import 'package:pandora_actions/shared/people_lookup/people_lookup_page.dart';

import '../people_entry_support.dart';
import 'support/journal_test_support.dart';

Future<void> pumpCalendar(
  WidgetTester tester,
  FakeJournalRepository repository, {
  Size size = const Size(390, 844),
  double scale = 1,
  Brightness brightness = Brightness.light,
  DateTime? instant,
  JournalNavigator? navigator,
  FieldPageDependencies? dependencies,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  Widget page = FieldJournalPage(
    repository: repository,
    clock: TestJournalClock(instant ?? DateTime.utc(2026, 10, 25, 4)),
    navigator: navigator,
  );
  if (dependencies != null) {
    page = FieldPageDependenciesScope(dependencies: dependencies, child: page);
  }
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.of(brightness),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          textScaler: TextScaler.linear(scale),
          padding: const EdgeInsets.only(top: 24),
        ),
        child: child!,
      ),
      home: Scaffold(
        body: page,
        bottomNavigationBar: const SizedBox(
          key: Key('journal-test-bottom-nav'),
          height: 64,
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Finder recent(int day) => find.byKey(ValueKey('journal-recent-day-$day'));
void main() {
  for (final size in [
    const Size(360, 800),
    const Size(390, 844),
    const Size(430, 932),
  ]) {
    for (final brightness in Brightness.values) {
      for (final failed in [false, true]) {
        testWidgets('calendar fits $size $brightness 1.3 error=$failed', (
          tester,
        ) async {
          final repository = FakeJournalRepository();
          if (failed) {
            repository.historyFailure = const JournalFailure(
              JournalFailureKind.backendUnavailable,
              '读取失败',
            );
          }
          await pumpCalendar(
            tester,
            repository,
            size: size,
            scale: 1.3,
            brightness: brightness,
          );
          expect(tester.takeException(), isNull);
          expect(find.text('日志'), findsOneWidget);
          expect(find.byTooltip('切换到个人十大任务'), findsNothing);
          expect(find.byKey(const Key('journal-history-button')), findsNothing);
          expect(find.text('历史日志 · 查看全部'), findsNothing);
          // 1.3× 窄屏允许正文滚动；本矩阵验证三张摘要仍存在，
          // “普通屏一屏、六周小屏滚动”由专用布局用例断言。
          for (var day = 0; day < 3; day++) {
            expect(recent(day), findsOneWidget);
          }
          for (var day = 0; day < 3; day++) {
            final texts = tester
                .widgetList<Text>(
                  find.descendant(of: recent(day), matching: find.byType(Text)),
                )
                .toList();
            final preview = texts.last;
            expect(preview.maxLines, inInclusiveRange(1, 2));
            expect(preview.overflow, TextOverflow.ellipsis);
            expect(preview.data, failed ? '读取失败，请重试' : '未提交日志');
          }
        });
      }
    }
  }
  testWidgets('六周月份与返回本月按钮在窄屏放大字号下仍可达', (tester) async {
    await pumpCalendar(
      tester,
      FakeJournalRepository(),
      size: const Size(360, 800),
      scale: 1.3,
      instant: DateTime.utc(2026, 9, 1, 4),
    );
    await tester.tap(find.byTooltip('上个月'));
    await tester.pumpAndSettle();
    expect(find.text('2026年8月'), findsOneWidget);
    expect(find.text('回到本月'), findsOneWidget);
    expect(tester.takeException(), isNull);
    // 六周 + 1.3× 允许滚动，三张摘要仍保留；底部约束由布局用例验证。
    expect(recent(2), findsOneWidget);
    await tester.tap(find.text('回到本月'));
    await tester.pumpAndSettle();
    expect(find.text('2026年9月'), findsOneWidget);
  });
  testWidgets('日期单独一行，正文间隔12且最多两行，窗口外空日期不能补写', (tester) async {
    final repo = FakeJournalRepository(
      entries: [
        sampleEntry(
          id: 'yesterday',
          businessDate: DateTime.utc(2026, 10, 24),
          body: '很长的摘要内容' * 100,
        ),
      ],
    );
    await pumpCalendar(tester, repo, size: const Size(430, 932));
    final texts = find.descendant(of: recent(1), matching: find.byType(Text));
    final content = texts.last;
    expect(tester.widget<Text>(content).maxLines, 2);
    final date = find.descendant(of: recent(1), matching: find.text('10月24日'));
    expect(
      tester.getRect(content).top - tester.getRect(date).bottom,
      greaterThanOrEqualTo(12),
    );
    await tester.tap(find.byKey(const ValueKey('journal-calendar-day-22')));
    await tester.pumpAndSettle();
    expect(find.byType(JournalEditorPage), findsNothing);
    expect(find.text('该日期没有日志，仅可补写今天、昨天和前天。'), findsOneWidget);
  });
  testWidgets(
    'cross-month recent summaries are deduplicated and independent of browsing month',
    (tester) async {
      final repo = FakeJournalRepository(
        entries: [
          sampleEntry(
            id: 'oct31',
            businessDate: DateTime.utc(2026, 10, 31),
            body: '十月末的已提交日志',
          ),
          sampleEntry(
            id: 'oct30',
            businessDate: DateTime.utc(2026, 10, 30),
            body: '前天正文',
          ),
        ],
      );
      final nav = RecordingJournalNavigator();
      await pumpCalendar(
        tester,
        repo,
        instant: DateTime.utc(2026, 11, 1, 4),
        navigator: nav,
      );
      expect(repo.monthReads, [DateTime.utc(2026, 11), DateTime.utc(2026, 10)]);
      expect(find.text('十月末的已提交日志'), findsOneWidget);
      // 昨天已有日志：跨月只读全文（不进入编辑），已提交摘要仍保留。
      await tester.tap(recent(1));
      await tester.pumpAndSettle();
      expect(nav.calls, <String>['read:oct31']);
      expect(find.byType(JournalEditorPage), findsNothing);
      expect(find.text('十月末的已提交日志'), findsOneWidget);
      await tester.tap(find.byTooltip('上个月'));
      await tester.pumpAndSettle();
      // 首次进入 [Nov, Oct]；阅读返回后按 P2 要求刷新一次 [Nov, Oct]；
      // 再切到上个月追加 [Oct, Nov]。
      expect(repo.monthReads.skip(4), [
        DateTime.utc(2026, 10),
        DateTime.utc(2026, 11),
      ], reason: 'actual month reads: ${repo.monthReads}');
      expect(find.text('十月末的已提交日志'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets('older month response cannot replace current month', (
    tester,
  ) async {
    final repo = FakeJournalRepository();
    final pending = Completer<List<JournalSummary>>();
    await pumpCalendar(tester, repo);
    repo.monthHook = (month) =>
        month.month == 9 ? pending.future : Future.value([]);
    await tester.tap(find.byTooltip('上个月'));
    await tester.pump();
    await tester.tap(find.byTooltip('下个月'));
    await tester.pumpAndSettle();
    pending.complete([
      JournalSummary(
        id: 'stale',
        businessDate: DateTime.utc(2026, 9, 25),
        preview: '过期响应',
      ),
    ]);
    await tester.pumpAndSettle();
    expect(find.text('2026年10月'), findsOneWidget);
    expect(find.text('过期响应'), findsNothing);
    expect(tester.takeException(), isNull);
  });
  testWidgets('creation opens editor and saves existing date with same id', (
    tester,
  ) async {
    final today = DateTime.utc(2026, 10, 25);
    final repo = FakeJournalRepository(
      todayEntry: sampleEntry(id: 'same-id', businessDate: today, body: '原正文'),
    );
    await pumpCalendar(tester, repo);
    await tester.tap(find.byTooltip('创建日志'));
    await tester.pumpAndSettle();
    expect(find.byType(JournalEditorPage), findsOneWidget);
    await tester.enterText(find.byKey(const Key('journal-body-field')), '更新正文');
    await tester.pump();
    await tester.tap(find.byKey(const Key('journal-save-button')));
    await tester.pumpAndSettle();
    expect(repo.todayEntry!.id, 'same-id');
    expect(repo.todayEntry!.body, '更新正文');
    expect(repo.storedEntryCount, 1);
  });
  testWidgets(
    'journal calendar has no history view all and still browses months',
    (tester) async {
      final repo = FakeJournalRepository();
      await pumpCalendar(tester, repo);

      expect(find.byKey(const Key('journal-history-button')), findsNothing);
      expect(find.text('历史日志 · 查看全部'), findsNothing);
      // 月历首页只按月读取，不预取历史列表。
      expect(repo.historyCallCount, 0);
      expect(find.text('2026年10月'), findsOneWidget);

      await tester.tap(find.byTooltip('上个月'));
      await tester.pumpAndSettle();
      expect(find.text('2026年9月'), findsOneWidget);
      expect(find.text('回到本月'), findsOneWidget);

      await tester.tap(find.text('回到本月'));
      await tester.pumpAndSettle();
      expect(find.text('2026年10月'), findsOneWidget);
      expect(repo.historyCallCount, 0);
    },
  );

  testWidgets('日格最低高度随字号增大，六周小屏滚动且普通屏一屏', (tester) async {
    // 普通屏：430×932/1.0/五周应保持一屏。
    await pumpCalendar(
      tester,
      FakeJournalRepository(),
      size: const Size(430, 932),
      scale: 1.0,
      instant: DateTime.utc(2026, 10, 15, 4),
    );
    final Finder day15 = find.byKey(const ValueKey('journal-calendar-day-15'));
    final Size normalCell = tester.getSize(day15);
    expect(normalCell.height, greaterThanOrEqualTo(48));
    final ScrollableState normalScroll = _calendarScroll(tester);
    expect(normalScroll.position.maxScrollExtent, lessThanOrEqualTo(0.1));
    final Rect normalNav = tester.getRect(
      find.byKey(const Key('journal-test-bottom-nav')),
    );
    expect(normalNav.bottom, 932);
    for (var index = 0; index < 3; index++) {
      expect(recent(index), findsOneWidget);
      expect(recent(index).hitTestable(), findsOneWidget);
    }
    expect(tester.takeException(), isNull);

    // 小屏六周 + 放大字号：日期行至少 48dp 且随字号增长，正文滚动，
    // PageHeader/底部导航固定，三张摘要仍在树中。
    await pumpCalendar(
      tester,
      FakeJournalRepository(),
      size: const Size(360, 800),
      scale: 1.3,
      instant: DateTime.utc(2026, 8, 15, 4),
    );
    final Size compactCell = tester.getSize(day15);
    expect(compactCell.height, greaterThanOrEqualTo(48));
    expect(compactCell.height, greaterThan(normalCell.height));
    // 七列只均分宽度，不强制 48dp 宽。
    expect(compactCell.width, lessThan(48));
    expect(
      tester
          .getSize(find.byKey(const ValueKey('journal-calendar-day-14')))
          .width,
      compactCell.width,
    );
    final ScrollableState compactScroll = _calendarScroll(tester);
    expect(compactScroll.position.maxScrollExtent, greaterThan(0));
    final Rect compactHeader = tester.getRect(find.byType(PageHeader));
    final Rect compactNav = tester.getRect(
      find.byKey(const Key('journal-test-bottom-nav')),
    );
    expect(compactNav.top, greaterThanOrEqualTo(800 - 64));
    for (var index = 0; index < 3; index++) {
      expect(recent(index), findsOneWidget);
    }

    compactScroll.position.jumpTo(compactScroll.position.maxScrollExtent);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 16));
    expect(tester.getRect(find.byType(PageHeader)), compactHeader);
    expect(
      tester.getRect(find.byKey(const Key('journal-test-bottom-nav'))),
      compactNav,
    );
    expect(recent(2).hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('日志正式入口唯一人员查找打开PeopleLookupPage，返回保留月份；退出/换账号关闭，不调用旧下级', (
    tester,
  ) async {
    final PeopleEntryFixture fixture = await peopleEntryFixture();
    final RecordingJournalNavigator nav = RecordingJournalNavigator();
    await pumpCalendar(
      tester,
      FakeJournalRepository(),
      navigator: nav,
      dependencies: fixture.dependencies,
    );

    expect(find.byTooltip('人员查找'), findsOneWidget);
    expect(find.byTooltip('查看下级日志'), findsNothing);
    expect(
      find.descendant(
        of: find.byType(PageHeader),
        matching: find.byTooltip('人员查找'),
      ),
      findsOneWidget,
    );

    await tester.tap(find.byTooltip('人员查找'));
    await tester.pumpAndSettle();
    final Finder peoplePage = find.byType(PeopleLookupPage);
    final Finder targetPage = find.byType(FieldPersonCalendarPage);
    expect(peoplePage, findsOneWidget);
    expect(
      tester.widget<PeopleLookupPage>(peoplePage).repository,
      same(fixture.repository),
    );
    expect(find.text('研发部'), findsOneWidget);

    await tester.tap(find.text('研发部'));
    await tester.pumpAndSettle();
    expect(find.text('人员查找 / 研发部'), findsOneWidget);
    await tester.enterText(find.byKey(const Key('people-lookup-search')), '张');
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(of: peoplePage, matching: find.text('张三')),
    );
    await tester.pumpAndSettle();
    expect(targetPage, findsOneWidget);
    final FieldPersonCalendarPage target = tester
        .widget<FieldPersonCalendarPage>(targetPage);
    expect(target.personId, '77');
    expect(target.sessionController, same(fixture.session));
    expect(
      FieldPageDependencies.of(tester.element(targetPage)).dataSources,
      same(fixture.dependencies.dataSources),
    );
    expect(
      tester.widget<Text>(find.byKey(const Key('person-detail-name'))).data,
      '张三',
    );

    await tester.tap(find.byTooltip('返回上一页'));
    await tester.pumpAndSettle();
    expect(targetPage, findsNothing);
    expect(peoplePage, findsOneWidget);
    expect(find.text('人员查找 / 研发部'), findsOneWidget);
    expect(
      tester
          .widget<TextField>(find.byKey(const Key('people-lookup-search')))
          .controller!
          .text,
      '张',
    );

    await tester.tap(
      find.descendant(of: peoplePage, matching: find.byTooltip('返回上一页')),
    );
    await tester.pumpAndSettle();
    expect(find.text('研发部'), findsOneWidget);
    await tester.tap(
      find.descendant(of: peoplePage, matching: find.byTooltip('返回上一页')),
    );
    await tester.pumpAndSettle();
    expect(peoplePage, findsNothing);
    expect(find.text('2026年10月'), findsOneWidget);
    expect(nav.calls, isEmpty);

    // 页面打开期间退出：会话边界必须关闭人员页，旧行不可见。
    await tester.tap(find.byTooltip('人员查找'));
    await tester.pumpAndSettle();
    expect(peoplePage, findsOneWidget);
    expect(await fixture.session.logout(), isTrue);
    await tester.pumpAndSettle();
    expect(peoplePage, findsNothing);
    expect(find.text('研发部'), findsNothing);
    expect(fixture.repository.invalidations, greaterThan(0));
    expect(nav.calls, isEmpty);
  });

  testWidgets('日志人员视图拒绝访问不显示目标数据且返回仍保留查找层级', (tester) async {
    final PeopleEntryFixture fixture = await peopleEntryFixture();
    fixture.personJournals.failure = const JournalFailure(
      JournalFailureKind.permissionDenied,
      '无权查看该员工日志',
    );
    await pumpCalendar(
      tester,
      FakeJournalRepository(),
      dependencies: fixture.dependencies,
    );

    await tester.tap(find.byTooltip('人员查找'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('研发部'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('张三'));
    await tester.pumpAndSettle();

    expect(find.text('没有访问权限'), findsOneWidget);
    expect(
      find.byKey(const Key('person-contact-completion-card')),
      findsNothing,
    );
    expect(find.byKey(const Key('person-detail-identity')), findsNothing);
    expect(find.byType(JournalDayMarker), findsNothing);
    expect(find.byType(PeopleLookupPage, skipOffstage: false), findsOneWidget);

    await tester.tap(find.byTooltip('返回上一页'));
    await tester.pumpAndSettle();
    expect(find.byType(PeopleLookupPage), findsOneWidget);
    expect(find.text('人员查找 / 研发部'), findsOneWidget);
    expect(find.text('张三'), findsOneWidget);
  });

  testWidgets('已写日期阅读修改返回后等待导航结束并刷新月历摘要，保留月份和选中', (tester) async {
    final repo = FakeJournalRepository();
    final _PendingReadNavigator nav = _PendingReadNavigator();
    int reads = 0;
    repo.monthHook = (month) async {
      if (month.month != 10) return <JournalSummary>[];
      reads++;
      return <JournalSummary>[
        JournalSummary(id: 'j1', businessDate: DateTime.utc(2026, 10, 24)),
        JournalSummary(
          id: 'today-preview',
          businessDate: DateTime.utc(2026, 10, 28),
          preview: reads == 1 ? '旧摘要' : '新摘要',
        ),
      ];
    };

    await pumpCalendar(
      tester,
      repo,
      navigator: nav,
      instant: DateTime.utc(2026, 10, 28, 4),
    );
    expect(find.text('旧摘要'), findsOneWidget);
    expect(repo.monthReads.length, 1);

    await tester.tap(find.byKey(const ValueKey('journal-calendar-day-24')));
    await tester.pump();
    expect(nav.calls, contains('read:j1'));
    // 阅读路由 Future 未完成：不得提前刷新。
    expect(repo.monthReads.length, 1);
    expect(find.text('新摘要'), findsNothing);
    final Finder selected = find.byWidgetPredicate(
      (widget) => widget is Semantics && widget.properties.selected == true,
    );
    expect(selected, findsOneWidget);

    nav.read.complete();
    await tester.pumpAndSettle();
    expect(repo.monthReads.length, 2);
    expect(find.text('新摘要'), findsOneWidget);
    expect(find.text('旧摘要'), findsNothing);
    expect(find.text('2026年10月'), findsOneWidget);
    expect(selected, findsOneWidget);
  });
}

ScrollableState _calendarScroll(WidgetTester tester) =>
    tester.state<ScrollableState>(
      find
          .descendant(
            of: find.byKey(
              const PageStorageKey<String>('journal-calendar-scroll'),
            ),
            matching: find.byType(Scrollable),
          )
          .first,
    );

class _PendingReadNavigator implements JournalNavigator {
  final Completer<void> read = Completer<void>();
  final List<String> calls = <String>[];

  @override
  void openHistory(BuildContext context) {
    calls.add('history');
  }

  @override
  void openSubordinates(BuildContext context) {
    calls.add('subordinates');
  }

  @override
  Future<void> openJournalRead(BuildContext context, String journalId) {
    calls.add('read:$journalId');
    return read.future;
  }

  @override
  void openTaskDetail(BuildContext context, String taskId) {
    calls.add('task:$taskId');
  }

  @override
  void back(BuildContext context) {}
}
