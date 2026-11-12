import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';
import 'package:pandora_actions/field/features/calendar/calendar_date_math.dart';
import 'package:pandora_actions/field/features/calendar/calendar_day_view.dart';
import 'package:pandora_actions/field/features/calendar/calendar_metrics.dart';
import 'package:pandora_actions/field/features/calendar/calendar_models.dart';
import 'package:pandora_actions/field/features/calendar/calendar_repository.dart';
import 'package:pandora_actions/field/features/calendar/calendar_week_view.dart';
import 'package:pandora_actions/field/features/journal/ui/journal_day_marker.dart';
import 'package:pandora_actions/field/features/person_calendar/field_person_calendar_page.dart';
import 'package:pandora_actions/field/navigation/field_page_dependencies.dart';
import 'package:pandora_actions/core/people_lookup/people_lookup_page.dart';

import '../people_entry_support.dart';
import 'calendar_test_support.dart';

void main() {
  // 页面注入固定业务时钟（2026-09-15 周二），日期夹具确定、不受运行时刻影响。
  final DateTime today = defaultBusinessToday;
  final DateTime monthStart = CalendarDateMath.startOfMonth(today);
  final DateTime previousMonth = CalendarDateMath.addMonths(monthStart, -1);

  DateTime dayIn(DateTime month, int day) =>
      DateTime.utc(month.year, month.month, day);

  CalendarTask task(
    String id,
    String title,
    DateTime day, {
    DateTime? end,
    TaskStatus status = TaskStatus.ongoing,
    int createdOffset = 0,
  }) => calendarTask(
    id,
    title,
    day,
    end: end,
    status: status,
    createdAt: DateTime.utc(2026, 1, 1).add(Duration(days: createdOffset)),
  );

  /// 推进到稳定状态：先处理读取回调，再让路由/容器过渡动画走完。
  ///
  /// 不用 `pumpAndSettle`：组件里存在按需出现的自动滚动定时器，
  /// 走到稳定态应由测试显式控制（并显式卸载控件树）。
  Future<void> settle(WidgetTester tester) async {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump();
  }

  testWidgets('视图正式入口人员查找打开PeopleLookupPage，人员行进入目标视图并保留查找层级；退出/换账号关闭且不显示旧数据', (
    tester,
  ) async {
    final PeopleEntryFixture fixture = await peopleEntryFixture();
    await pumpCalendarPage(
      tester,
      repository: FakeCalendarRepository(),
      recorder: RecordingPageActions(),
      dependencies: fixture.dependencies,
    );

    final Finder people = find.byTooltip('人员查找');
    final Finder peoplePage = find.byType(PeopleLookupPage);
    final Finder targetPage = find.byType(FieldPersonCalendarPage);
    expect(people, findsOneWidget);

    Future<void> openAndReturn() async {
      await tester.tap(people);
      await tester.pumpAndSettle();
      expect(peoplePage, findsOneWidget);
      expect(
        tester.widget<PeopleLookupPage>(peoplePage).repository,
        same(fixture.repository),
      );
      expect(find.text('研发部'), findsOneWidget);
      await tester.tap(
        find.descendant(of: peoplePage, matching: find.byTooltip('返回上一页')),
      );
      await tester.pumpAndSettle();
      expect(peoplePage, findsNothing);
    }

    // 月视图入口：点人员行进入目标视图，返回先回到原查找层级与搜索词。
    await tester.tap(people);
    await tester.pumpAndSettle();
    expect(peoplePage, findsOneWidget);
    expect(find.text('研发部'), findsOneWidget);

    await tester.tap(find.text('研发部'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(TextButton, '人员查找'), findsOneWidget);
    expect(find.widgetWithText(TextButton, '研发部'), findsOneWidget);
    expect(
      tester
          .widget<TextButton>(find.byKey(const ValueKey('people-path-1')))
          .onPressed,
      isNull,
      reason: '当前层级仍是研发部，根路径可返回',
    );
    expect(
      tester
          .widget<TextButton>(find.byKey(const ValueKey('people-path-0')))
          .onPressed,
      isNotNull,
    );
    await tester.enterText(find.byKey(const Key('people-lookup-search')), '张');
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pumpAndSettle();
    expect(find.text('张三'), findsOneWidget);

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
    expect(find.widgetWithText(TextButton, '人员查找'), findsOneWidget);
    expect(find.widgetWithText(TextButton, '研发部'), findsOneWidget);
    expect(
      tester
          .widget<TextButton>(find.byKey(const ValueKey('people-path-1')))
          .onPressed,
      isNull,
      reason: '当前层级仍是研发部，根路径可返回',
    );
    expect(
      tester
          .widget<TextButton>(find.byKey(const ValueKey('people-path-0')))
          .onPressed,
      isNotNull,
    );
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
    expect(find.text(AppDate.month(monthStart)), findsOneWidget);

    // 周视图入口。
    final DateTime day = dayIn(monthStart, 10);
    await tester.tap(find.byKey(CalendarKeys.dayCell(day)));
    await tester.pumpAndSettle();
    expect(find.byKey(CalendarKeys.weekStack), findsOneWidget);
    await openAndReturn();
    expect(find.byKey(CalendarKeys.weekStack), findsOneWidget);

    // 日视图入口；在人员页打开期间退出，原页面关闭且旧数据不可见。
    await tester.tap(find.byKey(CalendarKeys.weekDayHeader(day)));
    await tester.pumpAndSettle();
    expect(find.byKey(CalendarKeys.dayEmpty), findsOneWidget);
    await tester.tap(find.byTooltip('人员查找'));
    await tester.pumpAndSettle();
    expect(peoplePage, findsOneWidget);
    expect(await fixture.session.logout(), isTrue);
    await tester.pumpAndSettle();
    expect(peoplePage, findsNothing);
    expect(find.text('研发部'), findsNothing);
    expect(fixture.repository.invalidations, greaterThan(0));
    expect(find.byKey(CalendarKeys.dayEmpty), findsOneWidget);

    await disposeCalendarPage(tester);
  });

  testWidgets('人员视图拒绝访问不显示目标数据且返回仍保留查找层级', (tester) async {
    final PeopleEntryFixture fixture = await peopleEntryFixture();
    fixture.personOverview.failure = const CalendarFailure(
      CalendarFailureKind.denied,
      '无权查看该员工概览',
    );
    await pumpCalendarPage(
      tester,
      repository: FakeCalendarRepository(),
      recorder: RecordingPageActions(),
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
    expect(find.byKey(const Key('person-calendar-card')), findsNothing);
    expect(find.byType(JournalDayMarker), findsNothing);
    // 目标页盖在查找页上；拒绝没有把下面的查找栈一起弹掉。
    expect(find.byType(PeopleLookupPage, skipOffstage: false), findsOneWidget);

    await tester.tap(find.byTooltip('返回上一页'));
    await tester.pumpAndSettle();
    expect(find.byType(PeopleLookupPage), findsOneWidget);
    expect(find.widgetWithText(TextButton, '人员查找'), findsOneWidget);
    expect(find.widgetWithText(TextButton, '研发部'), findsOneWidget);
    expect(
      tester
          .widget<TextButton>(find.byKey(const ValueKey('people-path-1')))
          .onPressed,
      isNull,
      reason: '当前层级仍是研发部，根路径可返回',
    );
    expect(
      tester
          .widget<TextButton>(find.byKey(const ValueKey('people-path-0')))
          .onPressed,
      isNotNull,
    );
    expect(find.text('张三'), findsOneWidget);

    await disposeCalendarPage(tester);
  });

  group('默认进入月视图 / 月视图的样子', () {
    testWidgets('打开视图页面呈现月视图：月份标题 + 星期表头 + 整月七列网格', (
      WidgetTester tester,
    ) async {
      final FakeCalendarRepository repository = FakeCalendarRepository();
      await pumpCalendarPage(
        tester,
        repository: repository,
        recorder: RecordingPageActions(),
      );

      expect(find.text(AppDate.month(monthStart)), findsOneWidget);
      // 年月选择与翻月位于真实 PageHeader，且正文不重复一份。
      expect(find.byType(PageHeader), findsOneWidget);
      expect(find.byKey(CalendarKeys.monthTitle), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(PageHeader),
          matching: find.byKey(CalendarKeys.monthTitle),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byType(PageHeader),
          matching: find.byKey(CalendarKeys.previousMonth),
        ),
        findsNothing,
      );
      expect(
        find.descendant(
          of: find.byType(PageHeader),
          matching: find.byKey(CalendarKeys.nextMonth),
        ),
        findsNothing,
      );
      for (final String label in <String>['一', '二', '三', '四', '五', '六', '日']) {
        expect(find.text(label), findsWidgets);
      }
      expect(find.byKey(CalendarKeys.monthGrid), findsOneWidget);

      final CalendarMonthGrid grid = CalendarDateMath.monthGrid(monthStart);
      for (final DateTime day in grid.days) {
        expect(
          find.byKey(CalendarKeys.dayCell(day)),
          findsOneWidget,
          reason: '${AppDate.dayShort(day)} 的日期格必须铺开',
        );
      }
      // 默认不是周视图，也不是日视图。
      expect(find.byKey(CalendarKeys.weekStack), findsNothing);
      expect(find.byKey(CalendarKeys.dayList), findsNothing);

      await disposeCalendarPage(tester);
    });

    testWidgets('点击日期格进入该日期所在周（周一起始的七个自然日）', (WidgetTester tester) async {
      final FakeCalendarRepository repository = FakeCalendarRepository();
      await pumpCalendarPage(
        tester,
        repository: repository,
        recorder: RecordingPageActions(),
      );

      final DateTime target = dayIn(monthStart, 10);
      await tester.tap(find.byKey(CalendarKeys.dayCell(target)));
      await settle(tester);

      final List<DateTime> week = CalendarDateMath.weekDays(target);
      expect(week.first.weekday, DateTime.monday);
      expect(week.last.weekday, DateTime.sunday);
      for (final DateTime day in week) {
        expect(find.byKey(CalendarKeys.weekDayHeader(day)), findsOneWidget);
      }
      expect(
        find.byKey(
          CalendarKeys.weekDayHeader(CalendarDateMath.addDays(week.first, -1)),
        ),
        findsNothing,
      );
      expect(find.byKey(CalendarKeys.weekStack), findsOneWidget);

      await disposeCalendarPage(tester);
    });

    testWidgets('点击相邻月份的日期格也进入该日期所在周', (WidgetTester tester) async {
      // 2026-09 的网格从 8 月 31 日铺到 10 月 4 日，10 月 1 日属于「相邻月份日期格」。
      final DateTime outside = dayIn(
        monthStart,
        1,
      ).add(const Duration(days: 30));
      final FakeCalendarRepository repository = FakeCalendarRepository();
      await pumpCalendarPage(
        tester,
        repository: repository,
        recorder: RecordingPageActions(),
      );

      await tester.tap(find.byKey(CalendarKeys.dayCell(outside)));
      await settle(tester);

      final List<DateTime> week = CalendarDateMath.weekDays(outside);
      expect(week.first, DateTime.utc(2026, 9, 28));
      expect(week.last, DateTime.utc(2026, 10, 4));
      for (final DateTime day in week) {
        expect(find.byKey(CalendarKeys.weekDayHeader(day)), findsOneWidget);
      }
      expect(find.byKey(CalendarKeys.weekStack), findsOneWidget);

      await disposeCalendarPage(tester);
    });
  });

  group('月格最多三个任务行并可进入所在周', () {
    testWidgets('三条以内显示任务行且没有 `+n` 提示', (WidgetTester tester) async {
      final DateTime day = dayIn(monthStart, 10);
      final FakeCalendarRepository repository = FakeCalendarRepository(
        <CalendarTask>[
          task('t1', '任务一', day, createdOffset: 1),
          task('t2', '任务二', day, createdOffset: 2),
          task('t3', '任务三', day, createdOffset: 3),
        ],
      );
      await pumpCalendarPage(
        tester,
        repository: repository,
        recorder: RecordingPageActions(),
      );

      for (final String id in <String>['t1', 't2', 't3']) {
        expect(find.byKey(CalendarKeys.monthTaskRow(id, day)), findsOneWidget);
      }
      expect(find.byKey(CalendarKeys.hiddenHint(day)), findsNothing);
      expect(find.textContaining('+'), findsNothing);

      await disposeCalendarPage(tester);
    });

    testWidgets('五条任务显示前三条，并以 +2 提示未显示的条数', (WidgetTester tester) async {
      final DateTime day = dayIn(monthStart, 10);
      final FakeCalendarRepository repository = FakeCalendarRepository(
        <CalendarTask>[
          for (int index = 1; index <= 5; index++)
            task('t$index', '任务$index', day, createdOffset: index),
        ],
      );
      await pumpCalendarPage(
        tester,
        repository: repository,
        recorder: RecordingPageActions(),
      );

      // 顺序：创建时间新者先 → t5、t4、t3 显示，t2、t1 不显示。
      for (final String id in <String>['t5', 't4', 't3']) {
        expect(find.byKey(CalendarKeys.monthTaskRow(id, day)), findsOneWidget);
      }
      for (final String id in <String>['t2', 't1']) {
        expect(find.byKey(CalendarKeys.monthTaskRow(id, day)), findsNothing);
      }
      expect(find.byKey(CalendarKeys.hiddenHint(day)), findsOneWidget);
      // 未显示的 2 条写成 +2，不再是省略号。
      expect(find.text('+2'), findsOneWidget);

      await disposeCalendarPage(tester);
    });

    testWidgets('点击日期格、`+n` 提示与任务行都进入同一个周视图，任务行不直接进详情', (
      WidgetTester tester,
    ) async {
      final DateTime day = dayIn(monthStart, 10);
      final List<CalendarTask> tasks = <CalendarTask>[
        for (int index = 1; index <= 5; index++)
          task('t$index', '任务$index', day, createdOffset: index),
      ];
      final List<DateTime> week = CalendarDateMath.weekDays(day);

      for (final Finder target in <Finder>[
        find.byKey(CalendarKeys.dayCell(day)),
        find.byKey(CalendarKeys.hiddenHint(day)),
        find.byKey(CalendarKeys.monthTaskRow('t5', day)),
      ]) {
        final RecordingPageActions recorder = RecordingPageActions();
        await pumpCalendarPage(
          tester,
          repository: FakeCalendarRepository(tasks),
          recorder: recorder,
        );

        await tester.tap(target);
        await settle(tester);

        for (final DateTime value in week) {
          expect(
            find.byKey(CalendarKeys.weekDayHeader(value)),
            findsOneWidget,
            reason: '必须进入包含该日期的周',
          );
        }
        expect(recorder.openedTaskIds, isEmpty, reason: '月视图点任务行不得直接进入任务详情');

        await disposeCalendarPage(tester);
      }
    });

    testWidgets('日视图可看到该日完整任务，包含月格中未显示的任务', (WidgetTester tester) async {
      final DateTime day = dayIn(monthStart, 10);
      final FakeCalendarRepository repository = FakeCalendarRepository(
        <CalendarTask>[
          for (int index = 1; index <= 5; index++)
            task('t$index', '任务$index', day, createdOffset: index),
        ],
      );
      await pumpCalendarPage(
        tester,
        repository: repository,
        recorder: RecordingPageActions(),
      );

      await tester.tap(find.byKey(CalendarKeys.hiddenHint(day)));
      await settle(tester);
      await tester.tap(find.byKey(CalendarKeys.weekDayHeader(day)));
      await settle(tester);

      for (int index = 1; index <= 5; index++) {
        expect(find.byKey(CalendarKeys.dayTaskItem('t$index')), findsOneWidget);
      }
      expect(repository.lastQuery.start, day);
      expect(repository.lastQuery.end, day);

      await disposeCalendarPage(tester);
    });

    testWidgets('计数按任务条目：超长标题仍是一条任务行', (WidgetTester tester) async {
      final DateTime day = dayIn(monthStart, 10);
      final FakeCalendarRepository repository = FakeCalendarRepository(
        <CalendarTask>[
          task(
            'long',
            List<String>.filled(8, '很长的任务名称').join(),
            day,
            createdOffset: 2,
          ),
          task('short', '短', day, createdOffset: 1),
        ],
      );
      await pumpCalendarPage(
        tester,
        repository: repository,
        recorder: RecordingPageActions(),
      );

      expect(
        find.byKey(CalendarKeys.monthTaskRow('long', day)),
        findsOneWidget,
      );
      expect(
        find.byKey(CalendarKeys.monthTaskRow('short', day)),
        findsOneWidget,
      );
      expect(find.byKey(CalendarKeys.hiddenHint(day)), findsNothing);

      await disposeCalendarPage(tester);
    });
  });

  group('年月选择面板确认后生效', () {
    testWidgets('选择年月并确认后标题与网格切换到所选月份', (WidgetTester tester) async {
      final FakeCalendarRepository repository = FakeCalendarRepository();
      await pumpCalendarPage(
        tester,
        repository: repository,
        recorder: RecordingPageActions(),
      );

      await tester.tap(find.byKey(CalendarKeys.monthTitle));
      await settle(tester);
      expect(find.byKey(CalendarKeys.monthPicker), findsOneWidget);

      final int targetMonth = monthStart.month == 12 ? 1 : monthStart.month + 1;
      await tester.tap(find.byKey(CalendarKeys.monthPickerMonth(targetMonth)));
      await tester.pump();
      await tester.tap(find.byKey(CalendarKeys.monthPickerNextYear));
      await tester.pump();
      await tester.tap(find.byKey(CalendarKeys.monthPickerConfirm));
      await settle(tester);

      final DateTime expected = DateTime.utc(monthStart.year + 1, targetMonth);
      expect(find.text(AppDate.month(expected)), findsOneWidget);
      expect(
        repository.queries.any(
          (CalendarQuery query) =>
              query.start == CalendarDateMath.monthGrid(expected).start,
        ),
        isTrue,
        reason: '确认后按新月份重新读取',
      );
      // 新月份的日期格铺开（网格形状不变）。
      expect(
        find.byKey(
          CalendarKeys.dayCell(CalendarDateMath.monthGrid(expected).days.first),
        ),
        findsOneWidget,
      );

      await disposeCalendarPage(tester);
    });

    testWidgets('取消不切换月份', (WidgetTester tester) async {
      await pumpCalendarPage(
        tester,
        repository: FakeCalendarRepository(),
        recorder: RecordingPageActions(),
      );

      await tester.tap(find.byKey(CalendarKeys.monthTitle));
      await settle(tester);
      final int targetMonth = monthStart.month == 12 ? 1 : monthStart.month + 1;
      await tester.tap(find.byKey(CalendarKeys.monthPickerMonth(targetMonth)));
      await tester.pump();
      await tester.tap(find.byKey(CalendarKeys.monthPickerCancel));
      await settle(tester);

      expect(find.byKey(CalendarKeys.monthPicker), findsNothing);
      expect(find.text(AppDate.month(monthStart)), findsOneWidget);

      await disposeCalendarPage(tester);
    });

    testWidgets('点面板外关闭（未确认）不切换月份', (WidgetTester tester) async {
      await pumpCalendarPage(
        tester,
        repository: FakeCalendarRepository(),
        recorder: RecordingPageActions(),
      );

      await tester.tap(find.byKey(CalendarKeys.monthTitle));
      await settle(tester);
      final int targetMonth = monthStart.month == 12 ? 1 : monthStart.month + 1;
      await tester.tap(find.byKey(CalendarKeys.monthPickerMonth(targetMonth)));
      await tester.pump();
      // 点遮罩关闭：未确认 → 保留打开面板前的显示月份。
      await tester.tapAt(const Offset(8, 8));
      await settle(tester);

      expect(find.byKey(CalendarKeys.monthPicker), findsNothing);
      expect(find.text(AppDate.month(monthStart)), findsOneWidget);

      await disposeCalendarPage(tester);
    });
  });

  group('连续滚动与按需出现的「回到本月」', () {
    testWidgets('当前月不呈现「回到本月」，也不为它保留占位或置灰控件', (WidgetTester tester) async {
      await pumpCalendarPage(
        tester,
        repository: FakeCalendarRepository(),
        recorder: RecordingPageActions(),
      );

      expect(find.byKey(CalendarKeys.backToCurrentMonth), findsNothing);
      expect(find.text('回到本月'), findsNothing);
      expect(find.text('回到今天'), findsNothing);

      await disposeCalendarPage(tester);
    });

    testWidgets('切到相邻月份后出现「回到本月」，点击即回到当前月', (WidgetTester tester) async {
      await pumpCalendarPage(
        tester,
        repository: FakeCalendarRepository(),
        recorder: RecordingPageActions(),
      );

      await scrollCalendarToAdjacentMonth(tester, forward: true);
      await settle(tester);
      final DateTime next = CalendarDateMath.addMonths(monthStart, 1);
      expect(find.text(AppDate.month(next)), findsOneWidget);
      expect(find.byKey(CalendarKeys.backToCurrentMonth), findsOneWidget);

      await tester.tap(find.byKey(CalendarKeys.backToCurrentMonth));
      await settle(tester);
      expect(find.text(AppDate.month(monthStart)), findsOneWidget);
      expect(find.byKey(CalendarKeys.backToCurrentMonth), findsNothing);

      await disposeCalendarPage(tester);
    });

    testWidgets('连续滚动无需打开面板即可切换相邻月份', (WidgetTester tester) async {
      await pumpCalendarPage(
        tester,
        repository: FakeCalendarRepository(),
        recorder: RecordingPageActions(),
      );

      await scrollCalendarToAdjacentMonth(tester, forward: false);
      await settle(tester);
      expect(
        find.text(AppDate.month(CalendarDateMath.addMonths(monthStart, -1))),
        findsOneWidget,
      );

      await scrollCalendarToAdjacentMonth(tester, forward: true);
      await settle(tester);
      expect(find.text(AppDate.month(monthStart)), findsOneWidget);

      await disposeCalendarPage(tester);
    });
  });

  group('周视图：按真实时刻定位且重叠并排', () {
    testWidgets('同一天不重叠的两条复用横向位置，按真实时刻上下排列', (WidgetTester tester) async {
      final DateTime day = dayIn(monthStart, 10);
      await pumpCalendarPage(
        tester,
        repository: FakeCalendarRepository(<CalendarTask>[
          task(
            'a',
            '先开始',
            DateTime.utc(day.year, day.month, day.day, 9),
            end: DateTime.utc(day.year, day.month, day.day, 9, 30),
          ),
          task(
            'b',
            '后开始',
            DateTime.utc(day.year, day.month, day.day, 10),
            end: DateTime.utc(day.year, day.month, day.day, 10, 30),
          ),
        ]),
        recorder: RecordingPageActions(),
      );

      await tester.tap(find.byKey(CalendarKeys.dayCell(day)));
      await settle(tester);

      final Rect first = tester.getRect(
        find.byKey(CalendarKeys.weekSegment('a', day)),
      );
      final Rect second = tester.getRect(
        find.byKey(CalendarKeys.weekSegment('b', day)),
      );

      expect(first.left, second.left, reason: '不重叠的任务复用同一横向位置');
      expect(first.top, lessThan(second.top), reason: '按真实开始时刻从上到下');
      expect(first.width, closeTo(second.width, 0.5));

      await disposeCalendarPage(tester);
    });

    testWidgets('weekThreeLane_fourOverlaps_renderTwoColumnsAndThirdPlus4', (
      WidgetTester tester,
    ) async {
      final DateTime day = dayIn(monthStart, 10);
      await pumpCalendarPage(
        tester,
        repository: FakeCalendarRepository(<CalendarTask>[
          task(
            'long',
            '长任务',
            DateTime.utc(day.year, day.month, day.day, 9),
            end: DateTime.utc(day.year, day.month, day.day, 10, 30),
            createdOffset: 3,
          ),
          task(
            'short',
            '短任务',
            DateTime.utc(day.year, day.month, day.day, 9, 30),
            end: DateTime.utc(day.year, day.month, day.day, 11),
            createdOffset: 2,
          ),
          task(
            'third',
            '任务 C',
            DateTime.utc(day.year, day.month, day.day, 9, 30),
            end: DateTime.utc(day.year, day.month, day.day, 11),
            createdOffset: 1,
          ),
          task(
            'fourth',
            '任务 D',
            DateTime.utc(day.year, day.month, day.day, 9, 30),
            end: DateTime.utc(day.year, day.month, day.day, 11),
            createdOffset: 0,
          ),
        ]),
        recorder: RecordingPageActions(),
      );

      await tester.tap(find.byKey(CalendarKeys.dayCell(day)));
      await settle(tester);

      final Finder marker = find.byKey(
        CalendarKeys.weekOverlapBlock(day, 9 * 60 + 30),
      );
      expect(marker, findsOneWidget);
      expect(
        find.descendant(of: marker, matching: find.text('+4')),
        findsOneWidget,
      );
      expect(
        find.byKey(CalendarKeys.weekTaskPiece('long', day, 9 * 60)),
        findsOneWidget,
        reason: '9:00–10:30 的 A 合并为一个矩形，不从 9:30 切断',
      );
      final Rect longBlock = tester.getRect(
        find.byKey(CalendarKeys.weekTaskPiece('long', day, 9 * 60)),
      );
      final Rect shortBlock = tester.getRect(
        find.byKey(CalendarKeys.weekTaskPiece('short', day, 9 * 60 + 30)),
      );
      final Rect markerRect = tester.getRect(marker);
      final Rect column = tester.getRect(
        find.byKey(CalendarKeys.weekDayColumn(day)),
      );
      final double third = column.width / 3;

      expect(longBlock.width, closeTo(third - 1, 2));
      expect(shortBlock.width, closeTo(third - 1, 2));
      expect(markerRect.width, closeTo(third - 1, 2));
      expect(longBlock.left, closeTo(column.left, 2));
      expect(shortBlock.left, closeTo(column.left + third, 2));
      expect(markerRect.left, closeTo(column.left + 2 * third, 2));
      expect(longBlock.bottom, closeTo(markerRect.bottom, 1));
      expect(shortBlock.height, greaterThanOrEqualTo(28));

      final Text name = tester.widget<Text>(
        find
            .descendant(
              of: find.byKey(
                CalendarKeys.weekTaskPiece('short', day, 9 * 60 + 30),
              ),
              matching: find.text('短任务'),
            )
            .first,
      );
      expect(name.style?.fontSize, 12);
      expect(find.text('短任务 · 进行中'), findsNothing);

      await disposeCalendarPage(tester);
    });

    testWidgets('任务块使用低饱和半透明浅色矩形且无边框圆角', (WidgetTester tester) async {
      final DateTime day = dayIn(monthStart, 10);
      await pumpCalendarPage(
        tester,
        repository: FakeCalendarRepository(<CalendarTask>[
          task(
            'a',
            '任务',
            DateTime.utc(day.year, day.month, day.day, 9),
            end: DateTime.utc(day.year, day.month, day.day, 10),
          ),
        ]),
        recorder: RecordingPageActions(),
      );

      await tester.tap(find.byKey(CalendarKeys.dayCell(day)));
      await settle(tester);

      final DecoratedBox block = tester.widget<DecoratedBox>(
        find
            .descendant(
              of: find.byKey(CalendarKeys.weekSegment('a', day)),
              matching: find.byType(DecoratedBox),
            )
            .first,
      );
      final BoxDecoration decoration = block.decoration as BoxDecoration;

      expect(decoration.color, AppColors.light.taskTint(TaskStatus.ongoing));
      expect(decoration.color, isNot(AppPalette.skyLight));
      expect(decoration.border, isNull, reason: '泳道块只用浅色矩形填充');
      expect(decoration.borderRadius, isNull, reason: '泳道块不引用通用圆角');

      await disposeCalendarPage(tester);
    });
  });

  group('周视图：七列二十四小时时间网格', () {
    testWidgets('weekGrid_positionsByBusinessMinute', (
      WidgetTester tester,
    ) async {
      final DateTime day = dayIn(monthStart, 10);
      await pumpCalendarPage(
        tester,
        repository: FakeCalendarRepository(<CalendarTask>[
          task(
            'early',
            '九点开始',
            DateTime.utc(2026, 9, 10, 9),
            end: DateTime.utc(2026, 9, 10, 9, 10),
          ),
          task(
            'offset',
            '九点十五开始',
            DateTime.utc(2026, 9, 10, 9, 15),
            end: DateTime.utc(2026, 9, 10, 9, 45),
          ),
          task(
            'later',
            '十点开始',
            DateTime.utc(2026, 9, 10, 10),
            end: DateTime.utc(2026, 9, 10, 10, 30),
          ),
        ]),
        recorder: RecordingPageActions(),
      );

      await tester.tap(find.byKey(CalendarKeys.dayCell(day)));
      await settle(tester);

      final Rect early = tester.getRect(
        find.byKey(CalendarKeys.weekBar('early')),
      );
      final Rect offset = tester.getRect(
        find.byKey(CalendarKeys.weekBar('offset')),
      );
      final Rect later = tester.getRect(
        find.byKey(CalendarKeys.weekBar('later')),
      );

      final double oneHour = later.top - early.top;
      final double quarterHour = offset.top - early.top;
      expect(oneHour, greaterThan(0));
      expect(
        quarterHour,
        closeTo(oneHour / 4, 1.5),
        reason: '09:15 必须落在 09:00 与 10:00 之间四分之一处，而不是整点或整日吸附',
      );

      await disposeCalendarPage(tester);
    });

    testWidgets('weekGrid_twoOverlapsUseTwoColumnsWithoutPlusN', (
      WidgetTester tester,
    ) async {
      final DateTime day = dayIn(monthStart, 10);
      await pumpCalendarPage(
        tester,
        repository: FakeCalendarRepository(<CalendarTask>[
          task(
            'first',
            '第一段',
            DateTime.utc(2026, 9, 10, 9),
            end: DateTime.utc(2026, 9, 10, 10, 30),
          ),
          task(
            'second',
            '第二段',
            DateTime.utc(2026, 9, 10, 9, 30),
            end: DateTime.utc(2026, 9, 10, 11),
          ),
        ]),
        recorder: RecordingPageActions(),
      );

      await tester.tap(find.byKey(CalendarKeys.dayCell(day)));
      await settle(tester);

      expect(
        find.byKey(CalendarKeys.weekOverlapBlock(day, 9 * 60 + 30)),
        findsNothing,
      );
      final Rect first = tester.getRect(
        find.byKey(CalendarKeys.weekTaskPiece('first', day, 9 * 60)),
      );
      final Rect second = tester.getRect(
        find.byKey(CalendarKeys.weekTaskPiece('second', day, 9 * 60 + 30)),
      );
      expect(first.left, lessThan(second.left));
      expect(first.width, closeTo(second.width, 0.5));

      await disposeCalendarPage(tester);
    });

    testWidgets('weekGrid_splitsCrossDayAtBusinessMidnight', (
      WidgetTester tester,
    ) async {
      final DateTime monday = DateTime.utc(2026, 9, 14);
      await pumpCalendarPage(
        tester,
        repository: FakeCalendarRepository(<CalendarTask>[
          task(
            'cross',
            '跨日任务',
            DateTime.utc(2026, 9, 14, 20),
            end: DateTime.utc(2026, 9, 15, 9, 30),
          ),
        ]),
        recorder: RecordingPageActions(),
      );

      await tester.tap(find.byKey(CalendarKeys.dayCell(monday)));
      await settle(tester);

      expect(find.text('跨日任务'), findsNWidgets(2), reason: '跨日任务必须在周一、周二各画一个片段');
      expect(find.byKey(CalendarKeys.weekBar('cross')), findsOneWidget);

      await disposeCalendarPage(tester);
    });

    testWidgets('weekGrid_endAtMidnight_hasNoNextDaySegment', (
      WidgetTester tester,
    ) async {
      final DateTime monday = DateTime.utc(2026, 9, 14);
      await pumpCalendarPage(
        tester,
        repository: FakeCalendarRepository(<CalendarTask>[
          task(
            'night',
            '午夜结束',
            DateTime.utc(2026, 9, 14, 23),
            end: DateTime.utc(2026, 9, 15),
          ),
        ]),
        recorder: RecordingPageActions(),
      );

      await tester.tap(find.byKey(CalendarKeys.dayCell(monday)));
      await settle(tester);

      expect(find.text('午夜结束'), findsOneWidget);
      final double columnWidth = tester
          .getSize(find.byKey(CalendarKeys.weekDayHeader(monday)))
          .width;
      final double barWidth = tester
          .getSize(find.byKey(CalendarKeys.weekBar('night')))
          .width;
      expect(
        barWidth,
        lessThanOrEqualTo(columnWidth * 1.15),
        reason: '结束于午夜的片段只占周一列，不在周二生成零长度片段',
      );

      await disposeCalendarPage(tester);
    });
  });

  group('周视图的范围与不含时间轴细节', () {
    testWidgets('从月末日期进入的周仍覆盖连续七天（可跨月）', (WidgetTester tester) async {
      final DateTime lastDay = CalendarDateMath.lastDayOfMonth(monthStart);
      await pumpCalendarPage(
        tester,
        repository: FakeCalendarRepository(),
        recorder: RecordingPageActions(),
      );

      await tester.tap(find.byKey(CalendarKeys.dayCell(lastDay)));
      await settle(tester);

      final List<DateTime> week = CalendarDateMath.weekDays(lastDay);
      for (final DateTime day in week) {
        expect(find.byKey(CalendarKeys.weekDayHeader(day)), findsOneWidget);
      }
      // 日期范围在实际 PageHeader 内；正文日期轴只用 `DD` 日号 + 星期。
      expect(
        find.text(
          '${AppDate.dayShort(week.first)}—${AppDate.dayShort(week.last)}',
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byType(PageHeader),
          matching: find.byKey(CalendarKeys.weekRange),
        ),
        findsOneWidget,
        reason: '周范围必须实际位于页眉，正文不另占日期栏',
      );
      expect(find.text(AppDate.weekdayLabel(week.first.weekday)), findsWidgets);
      expect(find.text('${week.first.day}'), findsOneWidget);

      await disposeCalendarPage(tester);
    });

    testWidgets('周视图使用二十四小时时间轴且无整日片段不显示全天区', (WidgetTester tester) async {
      final DateTime day = dayIn(monthStart, 10);
      await pumpCalendarPage(
        tester,
        repository: FakeCalendarRepository(<CalendarTask>[
          task(
            'a',
            '任务',
            DateTime.utc(day.year, day.month, day.day, 9, 15),
            end: DateTime.utc(day.year, day.month, day.day, 10, 45),
          ),
        ]),
        recorder: RecordingPageActions(),
      );

      await tester.tap(find.byKey(CalendarKeys.dayCell(day)));
      await settle(tester);

      expect(find.byKey(CalendarKeys.weekHourRuler), findsOneWidget);
      expect(find.byKey(CalendarKeys.weekGrid), findsOneWidget);
      expect(find.byKey(CalendarKeys.weekAllDayBand), findsNothing);
      final Finder ruler = find.byKey(CalendarKeys.weekHourRuler);
      for (final String hour in <String>['00', '09', '12', '23']) {
        expect(
          find.descendant(of: ruler, matching: find.text(hour)),
          findsOneWidget,
        );
      }
      expect(find.textContaining('全天'), findsNothing);

      await disposeCalendarPage(tester);
    });
  });

  group('日视图按日期筛选并覆盖该日完整任务', () {
    testWidgets('只包含归属所选日期的任务，不含其它日期任务', (WidgetTester tester) async {
      final DateTime day = dayIn(monthStart, 10);
      final DateTime other = CalendarDateMath.addDays(day, 3);
      await pumpCalendarPage(
        tester,
        repository: FakeCalendarRepository(<CalendarTask>[
          task('mine', '当天的任务', day),
          task('other', '别的日期', other),
        ]),
        recorder: RecordingPageActions(),
      );

      await tester.tap(find.byKey(CalendarKeys.dayCell(day)));
      await settle(tester);
      await tester.tap(find.byKey(CalendarKeys.weekDayHeader(day)));
      await settle(tester);

      expect(find.byKey(CalendarKeys.dayTaskItem('mine')), findsOneWidget);
      expect(find.byKey(CalendarKeys.dayTaskItem('other')), findsNothing);

      await disposeCalendarPage(tester);
    });

    testWidgets('多于一屏时继续加载到该日完整任务并可到达末页', (WidgetTester tester) async {
      final DateTime day = dayIn(monthStart, 10);
      final FakeCalendarRepository repository = FakeCalendarRepository(
        <CalendarTask>[
          for (int index = 1; index <= 25; index++)
            task(
              't${index.toString().padLeft(2, '0')}',
              '任务${index.toString().padLeft(2, '0')}',
              day,
            ),
        ],
      );
      // 视口足够高（一屏放不下 25 条的一页）→ 已加载数据不足以覆盖可见范围，
      // 页面须按视口可见需求继续加载，直到该日完整任务可达。
      await pumpCalendarPage(
        tester,
        repository: repository,
        recorder: RecordingPageActions(),
        size: const Size(600, 2600),
      );

      await tester.tap(find.byKey(CalendarKeys.dayCell(day)));
      await settle(tester);
      await tester.tap(find.byKey(CalendarKeys.weekDayHeader(day)));
      await settle(tester);
      await settle(tester);

      expect(find.byKey(CalendarKeys.dayTaskItem('t01')), findsOneWidget);

      // 卡片按自然高度显示，25 条超出视口；向下滚动触发按视口加载下一页。
      for (int i = 0; i < 8; i++) {
        await tester.drag(
          find.byKey(CalendarKeys.dayList),
          const Offset(0, -1200),
        );
        await settle(tester);
      }

      expect(repository.calls, greaterThanOrEqualTo(2));
      expect(find.byKey(CalendarKeys.dayTaskItem('t25')), findsOneWidget);
      expect(find.text('没有更多了'), findsOneWidget);

      await disposeCalendarPage(tester);
    });

    testWidgets('该日没有任务时呈现空状态，不用其它日期任务或占位条目填充', (WidgetTester tester) async {
      final DateTime day = dayIn(monthStart, 10);
      final DateTime other = CalendarDateMath.addDays(day, 1);
      await pumpCalendarPage(
        tester,
        repository: FakeCalendarRepository(<CalendarTask>[
          task('other', '别的日期', other),
        ]),
        recorder: RecordingPageActions(),
      );

      await tester.tap(find.byKey(CalendarKeys.dayCell(day)));
      await settle(tester);
      await tester.tap(find.byKey(CalendarKeys.weekDayHeader(day)));
      await settle(tester);

      expect(find.text('这一天没有任务'), findsOneWidget);
      expect(find.text('重新读取'), findsNothing);
      expect(find.byKey(CalendarKeys.dayTaskItem('other')), findsNothing);

      await disposeCalendarPage(tester);
    });

    testWidgets('点任务项进入完整详情（周视图与日视图一致）', (WidgetTester tester) async {
      final DateTime day = dayIn(monthStart, 10);
      final RecordingPageActions recorder = RecordingPageActions();
      await pumpCalendarPage(
        tester,
        repository: FakeCalendarRepository(<CalendarTask>[
          task(
            'a',
            '周里的任务',
            DateTime.utc(day.year, day.month, day.day, 9),
            end: DateTime.utc(day.year, day.month, day.day, 10),
          ),
        ]),
        recorder: recorder,
      );

      // 周视图点任务条 → 详情。
      await tester.tap(find.byKey(CalendarKeys.dayCell(day)));
      await settle(tester);
      await tester.tap(find.byKey(CalendarKeys.weekBar('a')));
      await settle(tester);
      expect(recorder.openedTaskIds, <String>['a']);

      // 日视图点任务项 → 详情。
      await tester.tap(find.byKey(CalendarKeys.weekDayHeader(day)));
      await settle(tester);
      await tester.tap(find.byKey(CalendarKeys.dayTaskItem('a')));
      await settle(tester);
      expect(recorder.openedTaskIds, <String>['a', 'a']);

      await disposeCalendarPage(tester);
    });
  });

  group('逐级返回', () {
    testWidgets('日返回原周、周返回原月，不直接从日跳回月', (WidgetTester tester) async {
      final DateTime day = dayIn(monthStart, 10);
      await pumpCalendarPage(
        tester,
        repository: FakeCalendarRepository(<CalendarTask>[
          task('a', '任务', day),
        ]),
        recorder: RecordingPageActions(),
      );

      await tester.tap(find.byKey(CalendarKeys.dayCell(day)));
      await settle(tester);
      await tester.tap(find.byKey(CalendarKeys.weekDayHeader(day)));
      await settle(tester);
      expect(find.byKey(CalendarKeys.dayList), findsOneWidget);

      // 页眉返回：日 → 周。
      await tester.tap(find.byTooltip('返回上一页').first);
      await settle(tester);
      expect(find.byKey(CalendarKeys.weekStack), findsOneWidget);
      expect(find.byKey(CalendarKeys.monthGrid), findsNothing);

      // 周 → 月。
      await tester.tap(find.byTooltip('返回上一页').first);
      await settle(tester);
      expect(find.byKey(CalendarKeys.monthGrid), findsOneWidget);
      expect(find.text(AppDate.month(monthStart)), findsOneWidget);

      await disposeCalendarPage(tester);
    });

    testWidgets('系统返回同样逐级回退：日→周→月，不落到退出应用', (WidgetTester tester) async {
      final DateTime day = dayIn(monthStart, 10);
      await pumpCalendarPage(
        tester,
        repository: FakeCalendarRepository(<CalendarTask>[
          task('a', '任务', day),
        ]),
        recorder: RecordingPageActions(),
      );

      await tester.tap(find.byKey(CalendarKeys.dayCell(day)));
      await settle(tester);
      await tester.tap(find.byKey(CalendarKeys.weekDayHeader(day)));
      await settle(tester);
      expect(find.byKey(CalendarKeys.dayList), findsOneWidget);

      // 系统返回先被页面消费：日 → 周，而不是把路由弹掉。
      expect(await tester.binding.handlePopRoute(), isTrue);
      await settle(tester);
      expect(find.byKey(CalendarKeys.weekStack), findsOneWidget);
      expect(find.byKey(CalendarKeys.dayList), findsNothing);

      // 周 → 月。
      expect(await tester.binding.handlePopRoute(), isTrue);
      await settle(tester);
      expect(find.byKey(CalendarKeys.monthGrid), findsOneWidget);
      expect(find.text(AppDate.month(monthStart)), findsOneWidget);

      await disposeCalendarPage(tester);
    });

    testWidgets('跨月周：日返回同一周，周返回最初进入的月份（不跟随周里其它月份）', (
      WidgetTester tester,
    ) async {
      // 2026-09-30 是周三，它所在的一周跨到 10 月；该周里挑一天属于 10 月。
      final DateTime monthEnd = CalendarDateMath.lastDayOfMonth(monthStart);
      final List<DateTime> week = CalendarDateMath.weekDays(monthEnd);
      final DateTime otherMonthDay = week.firstWhere(
        (DateTime value) => value.month != monthStart.month,
      );
      expect(
        week.any((DateTime value) => value.month != monthStart.month),
        isTrue,
        reason: '夹具要求这一周跨月',
      );

      // 该日有任务，日视图因此呈现任务列表（空日按规格呈现空状态，不是列表）。
      await pumpCalendarPage(
        tester,
        repository: FakeCalendarRepository(<CalendarTask>[
          task('cross', '跨月任务', otherMonthDay),
        ]),
        recorder: RecordingPageActions(),
      );
      expect(find.text(AppDate.month(monthStart)), findsOneWidget);

      await tester.tap(find.byKey(CalendarKeys.dayCell(monthEnd)));
      await settle(tester);
      for (final DateTime value in week) {
        expect(find.byKey(CalendarKeys.weekDayHeader(value)), findsOneWidget);
      }

      // 查看该周里属于 10 月的日期 → 日视图。
      await tester.tap(find.byKey(CalendarKeys.weekDayHeader(otherMonthDay)));
      await settle(tester);
      expect(find.byKey(CalendarKeys.dayList), findsOneWidget);
      expect(find.byKey(CalendarKeys.dayTaskItem('cross')), findsOneWidget);

      // 日 → 周：同一周。
      await tester.tap(find.byTooltip('返回上一页').first);
      await settle(tester);
      for (final DateTime value in week) {
        expect(find.byKey(CalendarKeys.weekDayHeader(value)), findsOneWidget);
      }

      // 周 → 月：回到最初进入的月份，而不是所选日期所在的月份。
      await tester.tap(find.byTooltip('返回上一页').first);
      await settle(tester);
      expect(find.byKey(CalendarKeys.monthGrid), findsOneWidget);
      expect(find.text(AppDate.month(monthStart)), findsOneWidget);

      await disposeCalendarPage(tester);
    });
  });

  group('月视图在加载与失败时保持整月平铺', () {
    testWidgets('首取加载中整月网格照常平铺，数据到达后日期格位置不变', (WidgetTester tester) async {
      final DateTime day = dayIn(monthStart, 10);
      final FakeCalendarRepository repository = FakeCalendarRepository(
        <CalendarTask>[task('a', '任务', day)],
      );
      final Completer<void> gate = Completer<void>();
      repository.gate = gate;

      await pumpCalendarPage(
        tester,
        repository: repository,
        recorder: RecordingPageActions(),
      );

      final CalendarMonthGrid grid = CalendarDateMath.monthGrid(monthStart);
      for (final DateTime value in grid.days) {
        expect(find.byKey(CalendarKeys.dayCell(value)), findsOneWidget);
      }
      final Rect loadingFirst = tester.getRect(
        find.byKey(CalendarKeys.dayCell(grid.days.first)),
      );
      final Rect loadingLast = tester.getRect(
        find.byKey(CalendarKeys.dayCell(grid.days.last)),
      );

      // 数据到达。
      repository.gate = null;
      gate.complete();
      await settle(tester);

      expect(find.byKey(CalendarKeys.monthTaskRow('a', day)), findsOneWidget);
      expect(
        tester.getRect(find.byKey(CalendarKeys.dayCell(grid.days.first))),
        loadingFirst,
        reason: '数据到达不得引起网格重排',
      );
      expect(
        tester.getRect(find.byKey(CalendarKeys.dayCell(grid.days.last))),
        loadingLast,
      );

      await disposeCalendarPage(tester);
    });

    testWidgets('取数失败时网格仍平铺，失败说明与重试在不改变网格形状的位置呈现', (WidgetTester tester) async {
      final DateTime day = dayIn(monthStart, 10);
      final FakeCalendarRepository repository = FakeCalendarRepository(
        <CalendarTask>[task('a', '任务', day)],
      )..failure = const CalendarUnavailable();

      await pumpCalendarPage(
        tester,
        repository: repository,
        recorder: RecordingPageActions(),
      );

      final CalendarMonthGrid grid = CalendarDateMath.monthGrid(monthStart);
      expect(find.byKey(CalendarKeys.monthGrid), findsOneWidget);
      // 失败说明是面向用户的普通说法（不讲接口/契约/适配器一类实现细节）。
      expect(find.textContaining('任务暂时读不到'), findsOneWidget);
      expect(find.textContaining('OpenAPI'), findsNothing);
      expect(find.textContaining('契约'), findsNothing);
      expect(find.text('重新读取'), findsOneWidget);
      final Rect failedFirst = tester.getRect(
        find.byKey(CalendarKeys.dayCell(grid.days.first)),
      );

      // 重试成功后网格位置不变，且填入任务行。
      repository.failure = null;
      await tester.tap(find.text('重新读取'));
      await settle(tester);

      expect(find.byKey(CalendarKeys.monthTaskRow('a', day)), findsOneWidget);
      expect(
        tester.getRect(find.byKey(CalendarKeys.dayCell(grid.days.first))),
        failedFirst,
      );

      await disposeCalendarPage(tester);
    });
  });

  group('状态与边界', () {
    testWidgets('默认未连接真实数据源：状态条如实说明失败，不显示假数据也不假成功', (
      WidgetTester tester,
    ) async {
      await pumpCalendarPage(tester, recorder: RecordingPageActions());

      expect(find.byKey(CalendarKeys.monthGrid), findsOneWidget);
      // 未连接数据源仍如实显示读取失败（不假成功、不显示假数据），文案面向用户。
      expect(find.textContaining('任务暂时读不到'), findsOneWidget);
      expect(find.textContaining('OpenAPI'), findsNothing);
      expect(find.text('重新读取'), findsOneWidget);
      // 没有任何任务行被伪造出来。
      expect(find.byType(OverflowText), findsNothing);

      await disposeCalendarPage(tester);
    });

    testWidgets('页面不在可见范围时不发起读取，也不呈现加载态', (WidgetTester tester) async {
      final FakeCalendarRepository repository = FakeCalendarRepository();
      await pumpCalendarPage(
        tester,
        repository: repository,
        recorder: RecordingPageActions(),
        visible: false,
      );

      expect(repository.calls, 0);
      expect(find.byType(CircularProgressIndicator), findsNothing);

      await disposeCalendarPage(tester);
    });

    testWidgets('下拉刷新重新读取当前上下文，保留层级与所选日期', (WidgetTester tester) async {
      final DateTime day = dayIn(previousMonth, 10);
      final FakeCalendarRepository repository = FakeCalendarRepository(
        <CalendarTask>[task('a', '历史任务', day)],
      );
      await pumpCalendarPage(
        tester,
        repository: repository,
        recorder: RecordingPageActions(),
      );

      // 切到上个月并进入该日期所在周（历史周）。
      await scrollCalendarToAdjacentMonth(tester, forward: false);
      await settle(tester);
      await tester.scrollUntilVisible(
        find.byKey(CalendarKeys.dayCell(day)),
        -80,
        scrollable: find
            .descendant(
              of: find.byKey(CalendarKeys.monthGrid),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await tester.ensureVisible(find.byKey(CalendarKeys.dayCell(day)));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(CalendarKeys.dayCell(day)));
      await settle(tester);
      expect(find.byKey(CalendarKeys.weekStack), findsOneWidget);

      final List<DateTime> week = CalendarDateMath.weekDays(day);
      final int callsBefore = repository.calls;

      // 从周视图正文左上角的空白边距下拉：周范围已在页眉，正文不再有
      // 日期栏可作触点；这里验证页面正文面仍整体接收刷新手势。
      final Offset blankArea =
          tester.getTopLeft(find.byType(CalendarWeekView)) + const Offset(2, 2);
      await tester.dragFrom(blankArea, const Offset(0, 220));
      await tester.pump();
      await tester.pump();
      await tester.pump();

      expect(
        repository.calls,
        greaterThan(callsBefore),
        reason: '下拉刷新应重新读取当前查询',
      );
      // 仍在原周，不跳回今天/当前月。
      for (final DateTime value in week) {
        expect(find.byKey(CalendarKeys.weekDayHeader(value)), findsOneWidget);
      }
      expect(find.byKey(CalendarKeys.monthGrid), findsNothing);

      await disposeCalendarPage(tester);
    });

    testWidgets('参考实现的能力不构成本系统要求：无日程/待办分栏、无专注/统计入口、无年视图', (
      WidgetTester tester,
    ) async {
      await pumpCalendarPage(
        tester,
        repository: FakeCalendarRepository(),
        recorder: RecordingPageActions(),
      );

      for (final String forbidden in <String>[
        '日程',
        '待办',
        '专注',
        '统计',
        '年视图',
        '全部任务',
      ]) {
        expect(
          find.textContaining(forbidden),
          findsNothing,
          reason: '参考应用的能力不得被实现为需求',
        );
      }
      // 三级视图在同一页面内切换，不新增底部入口。
      expect(find.byType(NavigationBar), findsNothing);

      await disposeCalendarPage(tester);
    });

    testWidgets('selfMonthViewKeepsButterTodayAndNoJournalDecorator', (
      WidgetTester tester,
    ) async {
      await pumpCalendarPage(
        tester,
        repository: FakeCalendarRepository(),
        recorder: RecordingPageActions(),
      );

      expect(find.byType(JournalDayMarker), findsNothing);
      expect(
        find.byKey(CalendarKeys.journalDay(defaultBusinessToday)),
        findsNothing,
      );
      // 今天仍由 CalendarMonthView 的 butter 圆点承担；没有目标日志动作。
      expect(
        find.byKey(CalendarKeys.dayCell(defaultBusinessToday)),
        findsOneWidget,
      );
      await disposeCalendarPage(tester);
    });

    testWidgets('selfWeekViewRemainsReachable', (WidgetTester tester) async {
      await pumpCalendarPage(
        tester,
        repository: FakeCalendarRepository(),
        recorder: RecordingPageActions(),
      );
      await tester.tap(find.byKey(CalendarKeys.dayCell(defaultBusinessToday)));
      await tester.pumpAndSettle();
      expect(find.byType(CalendarWeekView), findsOneWidget);
      await disposeCalendarPage(tester);
    });

    testWidgets('selfDayViewRemainsReachable', (WidgetTester tester) async {
      await pumpCalendarPage(
        tester,
        repository: FakeCalendarRepository(),
        recorder: RecordingPageActions(),
      );
      await tester.tap(find.byKey(CalendarKeys.dayCell(defaultBusinessToday)));
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(CalendarKeys.weekDayHeader(defaultBusinessToday)),
      );
      await tester.pumpAndSettle();
      expect(find.byType(CalendarDayView), findsOneWidget);
      await disposeCalendarPage(tester);
    });
  });
}
