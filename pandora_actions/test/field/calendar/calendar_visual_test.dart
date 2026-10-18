import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/field/features/calendar/calendar_date_math.dart';
import 'package:pandora_actions/field/features/calendar/calendar_metrics.dart';
import 'package:pandora_actions/field/features/calendar/calendar_models.dart';

import 'calendar_test_support.dart';
import 'calendar_visual_support.dart';

void main() {
  setUpAll(loadNotoSansScForTests);

  final DateTime augustToday = visualDate(2026, 8, 15);
  final DateTime octoberToday = visualDate(2026, 10, 15);
  final DateTime selectedOctoberDay = visualDate(2026, 10, 15);
  final DateTime emptyOctoberDay = visualDate(2026, 10, 21);

  double navTop(Size size) => size.height - 64;

  Future<void> openWeek(
    WidgetTester tester,
    DateTime day, {
    required Size size,
  }) async {
    final Finder cell = find.byKey(CalendarKeys.dayCell(day));
    await tester.ensureVisible(cell);
    await tester.tap(cell);
    await settleCalendarVisual(tester);
    expect(find.byKey(CalendarKeys.weekRange), findsOneWidget);
    expect(find.byKey(CalendarKeys.weekStack), findsOneWidget);
    expect(navTop(size), greaterThan(0));
  }

  Future<void> openDay(
    WidgetTester tester,
    DateTime day, {
    required Size size,
  }) async {
    await openWeek(tester, day, size: size);
    final Finder header = find.byKey(CalendarKeys.weekDayHeader(day));
    await tester.ensureVisible(header);
    await tester.tap(header);
    await settleCalendarVisual(tester);
  }

  group('月视图实际版面', () {
    testWidgets('360×800 浅色：6 周月完整落在底部导航之上，格内不拥挤、不溢出', (
      WidgetTester tester,
    ) async {
      const Size size = Size(360, 800);
      final GlobalKey shotKey = await pumpCalendarVisual(
        tester,
        config: CalendarVisualConfig(
          size: size,
          dark: false,
          textScale: 1,
          businessToday: augustToday,
        ),
        repository: FakeCalendarRepository(monthVisualTasks()),
      );
      expect(tester.takeException(), isNull);

      final CalendarMonthGrid grid = CalendarDateMath.monthGrid(
        AppDate.startOfMonth(augustToday),
      );
      expect(grid.weekCount, 6, reason: '2026.08 是 6 周月，必须完整铺开 6 行');
      expect(find.byKey(CalendarKeys.dayCell(grid.days.first)), findsOneWidget);
      expect(find.byKey(CalendarKeys.dayCell(grid.days.last)), findsOneWidget);

      final Rect first = tester.getRect(
        find.byKey(CalendarKeys.dayCell(grid.days.first)),
      );
      final Rect last = tester.getRect(
        find.byKey(CalendarKeys.dayCell(grid.days.last)),
      );
      expect(first.top, greaterThanOrEqualTo(0));
      expect(
        last.bottom,
        lessThanOrEqualTo(navTop(size)),
        reason: '第 6 行不能藏到底部导航或视口之外',
      );
      // 6 行铺满可用高度，没有固定 44dp 状态空条造成的额外留白。
      expect(last.bottom - first.top, greaterThan(580));
      expect(
        tester.getRect(find.byKey(CalendarKeys.monthTitle)).height,
        greaterThan(0),
      );

      // 同一列相邻两行在纵向上首尾相接，不发生跨界覆盖。
      final Rect day1 = tester.getRect(
        find.byKey(CalendarKeys.dayCell(grid.days[0])),
      );
      final Rect day8 = tester.getRect(
        find.byKey(CalendarKeys.dayCell(grid.days[7])),
      );
      expect(day8.top, closeTo(day1.bottom, 0.5));

      await captureCalendarPng(tester, shotKey, 'month-360x800-light.png');
      await disposeCalendarPage(tester);
    });

    testWidgets('390×844 深色 1.3 倍字号：不横向溢出，第 6 行可纵向滚动到达', (
      WidgetTester tester,
    ) async {
      const Size size = Size(390, 844);
      final GlobalKey shotKey = await pumpCalendarVisual(
        tester,
        config: CalendarVisualConfig(
          size: size,
          dark: true,
          textScale: 1.3,
          businessToday: augustToday,
        ),
        repository: FakeCalendarRepository(monthVisualTasks()),
      );
      expect(tester.takeException(), isNull);

      final CalendarMonthGrid grid = CalendarDateMath.monthGrid(
        AppDate.startOfMonth(augustToday),
      );
      final Finder lastCell = find.byKey(CalendarKeys.dayCell(grid.days.last));
      final Rect beforeRect = tester.getRect(lastCell);
      expect(
        beforeRect.bottom,
        greaterThan(navTop(size)),
        reason: '大字号下第 6 行至少有一部分需要滚动才能看到',
      );

      // 先截取未滚动的顶部；截图后不要再向下拖回，否则会触发外层下拉刷新。
      await captureCalendarPng(tester, shotKey, 'month-390x844-dark-1.3.png');

      await tester.drag(
        find.byKey(CalendarKeys.monthGrid),
        const Offset(0, -260),
      );
      await settleCalendarVisual(tester);
      final Rect afterRect = tester.getRect(lastCell);
      expect(
        afterRect.top,
        lessThan(beforeRect.top),
        reason: '整张网格可以纵向滚动，第 6 行可达',
      );
      expect(
        afterRect.bottom,
        lessThanOrEqualTo(navTop(size)),
        reason: '滚到底后第 6 行完整可见',
      );
      expect(tester.takeException(), isNull);

      await captureCalendarPng(
        tester,
        shotKey,
        'month-390x844-dark-1.3-scrolled.png',
      );
      await disposeCalendarPage(tester);
    });
  });

  group('周视图实际版面', () {
    testWidgets('360×800 浅色：七列日期各自合法，完整日期在语义与周范围行中', (
      WidgetTester tester,
    ) async {
      const Size size = Size(360, 800);
      final GlobalKey shotKey = await pumpCalendarVisual(
        tester,
        config: CalendarVisualConfig(
          size: size,
          dark: false,
          textScale: 1,
          businessToday: octoberToday,
        ),
        repository: FakeCalendarRepository(weekVisualTasks()),
      );
      await openWeek(tester, selectedOctoberDay, size: size);
      expect(tester.takeException(), isNull);

      final List<DateTime> days = CalendarDateMath.weekDays(selectedOctoberDay);
      final SemanticsHandle semantics = tester.ensureSemantics();
      Rect? previous;
      for (final DateTime day in days) {
        final Rect rect = tester.getRect(
          find.byKey(CalendarKeys.weekDayHeader(day)),
        );
        expect(rect.width, greaterThan(0));
        expect(
          rect.left,
          greaterThanOrEqualTo(CalendarMetrics.weekContentPadding - 0.5),
        );
        expect(
          rect.right,
          lessThanOrEqualTo(
            size.width - CalendarMetrics.weekContentPadding + 0.5,
          ),
        );
        if (previous != null) {
          expect(
            rect.left,
            greaterThanOrEqualTo(previous.right - 0.5),
            reason: '${AppDate.day(day)} 列不能与前一列重叠',
          );
        }
        previous = rect;
        // 可视标签是规格允许的 `DD` 日号 + `周X`；完整 `YYYY.MM.DD 周X`
        // 必须仍可被读屏获取，且周范围行显示完整起止日期。
        expect(find.text('${day.day}'), findsOneWidget);
        expect(
          find.bySemanticsLabel(
            RegExp('^${RegExp.escape(AppDate.day(day))}(，|\$)'),
          ),
          findsOneWidget,
        );
      }
      semantics.dispose();

      // 周范围行使用完整日粒度格式，不能只剩一个年份/月份。
      expect(
        find.text('${AppDate.day(days.first)} – ${AppDate.day(days.last)}'),
        findsOneWidget,
      );

      // 所有任务条落在自己的日期列范围内，且不压到列外。
      for (final String id in <String>[
        'w-whole',
        'w-mid',
        'w-overlap',
        'w-fri',
        'w-sat',
        'w-sun',
      ]) {
        final Rect bar = tester.getRect(find.byKey(CalendarKeys.weekBar(id)));
        expect(
          bar.left,
          greaterThanOrEqualTo(CalendarMetrics.weekContentPadding - 0.5),
        );
        expect(bar.width, greaterThan(8));
        expect(
          bar.right,
          lessThanOrEqualTo(
            size.width - CalendarMetrics.weekContentPadding + 0.5,
          ),
        );
      }

      // 不重叠的周五/周六条排在同一行；与整周任务重叠的条另起一行。
      final Rect friday = tester.getRect(
        find.byKey(CalendarKeys.weekBar('w-fri')),
      );
      final Rect saturday = tester.getRect(
        find.byKey(CalendarKeys.weekBar('w-sat')),
      );
      final Rect whole = tester.getRect(
        find.byKey(CalendarKeys.weekBar('w-whole')),
      );
      expect(friday.top, saturday.top);
      expect(whole.top, isNot(friday.top));

      await captureCalendarPng(tester, shotKey, 'week-360x800-light.png');
      await disposeCalendarPage(tester);
    });

    testWidgets('390×844 深色 1.3：条内名称仍可读，溢出时可上下拖动查看', (
      WidgetTester tester,
    ) async {
      const Size size = Size(390, 844);
      final GlobalKey shotKey = await pumpCalendarVisual(
        tester,
        config: CalendarVisualConfig(
          size: size,
          dark: true,
          textScale: 1.3,
          businessToday: octoberToday,
        ),
        repository: FakeCalendarRepository(weekVisualTasks()),
      );
      await openWeek(tester, selectedOctoberDay, size: size);
      expect(tester.takeException(), isNull);

      final Finder bar = find.byKey(CalendarKeys.weekBar('w-whole'));
      expect(tester.getRect(bar).height, greaterThanOrEqualTo(30));
      final Text name = tester.widget<Text>(
        find
            .descendant(of: bar, matching: find.text('火箭队协作平台 v2 交付 · 进行中'))
            .first,
      );
      expect(name.style?.fontSize, AppDims.denseSize);
      await captureCalendarPng(tester, shotKey, 'week-390x844-dark-1.3.png');
      await disposeCalendarPage(tester);
    });

    testWidgets('360×800 浅色 1.3：DD 与周X 两行日期不互相覆盖，完整范围换行不横向溢出', (
      WidgetTester tester,
    ) async {
      const Size size = Size(360, 800);
      final GlobalKey shotKey = await pumpCalendarVisual(
        tester,
        config: CalendarVisualConfig(
          size: size,
          dark: false,
          textScale: 1.3,
          businessToday: octoberToday,
        ),
        repository: FakeCalendarRepository(weekVisualTasks()),
      );
      await openWeek(tester, selectedOctoberDay, size: size);
      expect(tester.takeException(), isNull);

      final List<DateTime> days = CalendarDateMath.weekDays(selectedOctoberDay);
      final Finder range = find.byKey(CalendarKeys.weekRange);
      final Rect rangeRect = tester.getRect(range);
      expect(
        rangeRect.height,
        greaterThan(40),
        reason: '1.3 倍字号下完整范围必须换行，而不是挤出屏幕',
      );
      expect(
        rangeRect.right,
        lessThanOrEqualTo(size.width - AppSpace.fieldPage + 0.5),
      );

      Rect? previous;
      for (final DateTime day in days) {
        final Rect rect = tester.getRect(
          find.byKey(CalendarKeys.weekDayHeader(day)),
        );
        if (previous != null) {
          expect(rect.left, greaterThanOrEqualTo(previous.right - 0.5));
        }
        previous = rect;
        expect(find.text('${day.day}'), findsOneWidget);
      }

      await captureCalendarPng(tester, shotKey, 'week-360x800-light-1.3.png');
      await disposeCalendarPage(tester);
    });

    testWidgets('周任务条超出可视高度时可上下拖动，滚动后底部条目可达', (WidgetTester tester) async {
      const Size size = Size(390, 844);
      final GlobalKey shotKey = await pumpCalendarVisual(
        tester,
        config: CalendarVisualConfig(
          size: size,
          dark: false,
          textScale: 1.3,
          businessToday: octoberToday,
        ),
        repository: FakeCalendarRepository(weekOverflowTasks()),
      );
      await openWeek(tester, selectedOctoberDay, size: size);
      expect(tester.takeException(), isNull);

      // 最旧创建的整周任务排在最后一行，首屏必定在可视区之外。
      final Finder lastBar = find.byKey(CalendarKeys.weekBar('w-over-01'));
      expect(lastBar, findsOneWidget);
      final double beforeTop = tester.getRect(lastBar).top;
      expect(
        beforeTop,
        greaterThan(navTop(size)),
        reason: '18 行在 1.3 倍字号下超出可视高度',
      );

      await tester.drag(
        find.byKey(CalendarKeys.weekStack),
        const Offset(0, -320),
      );
      await settleCalendarVisual(tester);
      final double afterTop = tester.getRect(lastBar).top;
      expect(afterTop, lessThan(beforeTop), reason: '按住任务区上下拖动应滚动任务条');
      expect(tester.takeException(), isNull);
      await captureCalendarPng(
        tester,
        shotKey,
        'week-overflow-390x844-light-1.3-scrolled.png',
      );
      await disposeCalendarPage(tester);
    });
    testWidgets('360×800 浅色空周：日期轴照常铺开，空状态无可见重试按钮', (WidgetTester tester) async {
      const Size size = Size(360, 800);
      final GlobalKey shotKey = await pumpCalendarVisual(
        tester,
        config: CalendarVisualConfig(
          size: size,
          dark: false,
          textScale: 1,
          businessToday: octoberToday,
        ),
        repository: FakeCalendarRepository(<CalendarTask>[]),
      );
      await openWeek(tester, selectedOctoberDay, size: size);
      expect(tester.takeException(), isNull);

      expect(find.byKey(CalendarKeys.weekEmpty), findsOneWidget);
      expect(find.text('这一周没有任务'), findsOneWidget);
      expect(find.text('重新读取'), findsNothing);
      // 日期轴仍是七个连续自然日。
      for (final DateTime day in CalendarDateMath.weekDays(
        selectedOctoberDay,
      )) {
        expect(find.byKey(CalendarKeys.weekDayHeader(day)), findsOneWidget);
      }

      await captureCalendarPng(tester, shotKey, 'week-empty-360x800-light.png');
      await disposeCalendarPage(tester);
    });
  });

  group('日视图实际版面', () {
    testWidgets('360×800 浅色：8 条任务与长标题不横向溢出、不压住状态标签', (
      WidgetTester tester,
    ) async {
      const Size size = Size(360, 800);
      final GlobalKey shotKey = await pumpCalendarVisual(
        tester,
        config: CalendarVisualConfig(
          size: size,
          dark: false,
          textScale: 1,
          businessToday: octoberToday,
        ),
        repository: FakeCalendarRepository(dayVisualTasks()),
      );
      await openDay(tester, selectedOctoberDay, size: size);
      expect(tester.takeException(), isNull);

      expect(find.byKey(CalendarKeys.dayList), findsOneWidget);
      for (int index = 1; index <= 8; index++) {
        final Finder item = find.byKey(CalendarKeys.dayTaskItem('d-$index'));
        expect(item, findsOneWidget);
        final Rect rect = tester.getRect(item);
        expect(rect.left, greaterThanOrEqualTo(AppSpace.fieldPage - 0.5));
        expect(
          rect.right,
          lessThanOrEqualTo(size.width - AppSpace.fieldPage + 0.5),
        );
      }

      // 任务名是单行自动滚动控件，不使用省略号作为唯一手段。
      final Text longName = tester.widget<Text>(
        find
            .descendant(
              of: find.byKey(CalendarKeys.dayTaskItem('d-2')),
              matching: find.text('完成 Q4 版本需求评审并同步各项目组排期，标题很长用于验证单行滚动'),
            )
            .first,
      );
      expect(longName.maxLines, 1);
      expect(longName.overflow, TextOverflow.visible);

      await captureCalendarPng(tester, shotKey, 'day-360x800-light.png');
      await disposeCalendarPage(tester);
    });

    testWidgets('360×800 浅色空日：只呈现克制的空状态，不出现伪重试按钮', (WidgetTester tester) async {
      const Size size = Size(360, 800);
      final GlobalKey shotKey = await pumpCalendarVisual(
        tester,
        config: CalendarVisualConfig(
          size: size,
          dark: false,
          textScale: 1,
          businessToday: octoberToday,
        ),
        repository: FakeCalendarRepository(weekVisualTasks()),
      );
      await openDay(tester, emptyOctoberDay, size: size);
      expect(tester.takeException(), isNull);

      expect(find.byKey(CalendarKeys.dayEmpty), findsOneWidget);
      expect(find.text('这一天没有任务'), findsOneWidget);
      expect(find.text('重新读取'), findsNothing);
      expect(find.textContaining('占位条目'), findsNothing);
      final Rect empty = tester.getRect(find.byKey(CalendarKeys.dayEmpty));
      expect(empty.center.dx, closeTo(size.width / 2, 2));
      expect(empty.center.dy, closeTo((24 + navTop(size)) / 2, 60));

      await captureCalendarPng(tester, shotKey, 'day-empty-360x800-light.png');
      await disposeCalendarPage(tester);
    });

    testWidgets('390×844 深色 1.3 倍字号空日：空状态可读且不溢出', (WidgetTester tester) async {
      const Size size = Size(390, 844);
      final GlobalKey shotKey = await pumpCalendarVisual(
        tester,
        config: CalendarVisualConfig(
          size: size,
          dark: true,
          textScale: 1.3,
          businessToday: octoberToday,
        ),
        repository: FakeCalendarRepository(weekVisualTasks()),
      );
      await openDay(tester, emptyOctoberDay, size: size);
      expect(tester.takeException(), isNull);
      expect(find.byKey(CalendarKeys.dayEmpty), findsOneWidget);
      expect(find.text('这一天没有任务'), findsOneWidget);
      await captureCalendarPng(
        tester,
        shotKey,
        'day-empty-390x844-dark-1.3.png',
      );
      await disposeCalendarPage(tester);
    });

    testWidgets('390×844 深色 1.3 倍字号日列表：长标题自动滚动区域不撑破卡片', (
      WidgetTester tester,
    ) async {
      const Size size = Size(390, 844);
      final GlobalKey shotKey = await pumpCalendarVisual(
        tester,
        config: CalendarVisualConfig(
          size: size,
          dark: true,
          textScale: 1.3,
          businessToday: octoberToday,
        ),
        repository: FakeCalendarRepository(dayVisualTasks()),
      );
      await openDay(tester, selectedOctoberDay, size: size);
      expect(tester.takeException(), isNull);
      expect(find.byKey(CalendarKeys.dayTaskItem('d-2')), findsOneWidget);
      await captureCalendarPng(tester, shotKey, 'day-390x844-dark-1.3.png');
      await disposeCalendarPage(tester);
    });
  });
}
