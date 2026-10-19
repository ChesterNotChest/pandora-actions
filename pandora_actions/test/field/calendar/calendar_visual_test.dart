import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';
import 'package:pandora_actions/field/features/calendar/calendar_date_math.dart';
import 'package:pandora_actions/field/features/calendar/calendar_layout.dart';
import 'package:pandora_actions/field/features/calendar/calendar_metrics.dart';
import 'package:pandora_actions/field/features/calendar/calendar_models.dart';

import 'calendar_test_support.dart';
import 'calendar_visual_fixtures_v3.dart';
import 'calendar_visual_support.dart';

void main() {
  setUpAll(loadNotoSansScForTests);

  final DateTime octoberToday = visualDate(2026, 10, 18);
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
    final Rect cellRect = tester.getRect(cell);
    // 点日期格顶部的日号区域：月任务条会盖住格中部，但日期格与任务条
    // 都进入同一周；这里用日期格本身，顺便保留“所选日期=day”。
    await tester.tapAt(Offset(cellRect.left + 8, cellRect.top + 8));
    await settleCalendarVisual(tester);
    expect(find.byKey(CalendarKeys.weekRange), findsOneWidget);
    expect(find.byKey(CalendarKeys.weekStack), findsOneWidget);
    expect(navTop(size), greaterThan(0));
  }

  Future<void> backToMonth(WidgetTester tester) async {
    await tester.tap(find.byTooltip('返回上一页').first);
    await settleCalendarVisual(tester);
    expect(find.byKey(CalendarKeys.monthGrid), findsOneWidget);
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

  group('月视图 · approved v3', () {
    testWidgets('390×844 浅色：跨天一根连续条、跨周分段、隐藏省略号与形状标记', (
      WidgetTester tester,
    ) async {
      const Size size = Size(390, 844);
      final GlobalKey shotKey = await pumpCalendarVisual(
        tester,
        config: CalendarVisualConfig(
          size: size,
          dark: false,
          textScale: 1,
          businessToday: octoberToday,
        ),
        repository: FakeCalendarRepository(monthV3Tasks()),
      );
      expect(find.byType(PageHeader), findsOneWidget);

      // 先进入 10.15 所在周再返回月，使 selectedDay=15 且 today=18 可同时呈现。
      await openWeek(tester, selectedOctoberDay, size: size);
      await backToMonth(tester);
      expect(tester.takeException(), isNull);

      final CalendarMonthGrid grid = CalendarDateMath.monthGrid(
        AppDate.startOfMonth(octoberToday),
      );
      expect(grid.weekCount, 5);
      expect(find.byType(PageHeader), findsOneWidget);
      // 年月选择/翻月只在真实 PageHeader 内出现一份，正文不再有重复工具栏。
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
        findsOneWidget,
      );
      // 五周月自然分配正文高度：最后一行贴近底部导航上方的正文底边，
      // 不在 PageHeader 下方再留一条重复工具栏的空白。
      final Rect lastWeekRow = tester.getRect(
        find.byKey(CalendarKeys.dayCell(grid.days.last)),
      );
      expect(lastWeekRow.bottom, greaterThan(navTop(size) - 40));
      expect(lastWeekRow.bottom, lessThanOrEqualTo(navTop(size)));

      // 跨周任务：week1 尾段与 week2 头段各一根；周内不按天碎片化。
      final Finder week1 = find.byKey(
        CalendarKeys.monthTaskBar('acceptance', visualDate(2026, 10, 9)),
      );
      final Finder week2 = find.byKey(
        CalendarKeys.monthTaskBar('acceptance', visualDate(2026, 10, 12)),
      );
      expect(week1, findsOneWidget);
      expect(week2, findsOneWidget);
      expect(
        find.byKey(
          CalendarKeys.monthTaskBar('acceptance', visualDate(2026, 10, 10)),
        ),
        findsNothing,
        reason: '同周内不得按天重复画 pill',
      );
      final double cellWidth = tester
          .getSize(find.byKey(CalendarKeys.dayCell(visualDate(2026, 10, 12))))
          .width;
      expect(
        tester.getSize(week2).width,
        greaterThan(cellWidth * 2.4),
        reason: '连续段应横跨 3 个日期列',
      );
      expect(
        find.descendant(of: week2, matching: find.text('版本验收')),
        findsOneWidget,
      );
      expect(find.textContaining('进行中'), findsNothing, reason: '月条不显示状态文字');

      // 每天最多 3 条，10.14 / 10.15 的第 4 条只以省略号提示。
      expect(
        find.byKey(CalendarKeys.hiddenHint(visualDate(2026, 10, 14))),
        findsOneWidget,
      );
      expect(
        find.byKey(CalendarKeys.hiddenHint(visualDate(2026, 10, 15))),
        findsOneWidget,
      );
      expect(find.textContaining('+'), findsNothing);

      // 今天填充 + 所选轮廓：两者都可由语义验证。
      final SemanticsHandle semantics = tester.ensureSemantics();
      expect(
        find.bySemanticsLabel(
          RegExp('^${RegExp.escape(AppDate.day(octoberToday))}.*今天'),
        ),
        findsOneWidget,
      );
      expect(
        find.bySemanticsLabel(
          RegExp('^${RegExp.escape(AppDate.day(selectedOctoberDay))}.*所选日期'),
        ),
        findsOneWidget,
      );
      semantics.dispose();

      await captureCalendarPng(tester, shotKey, 'month-390x844-light.png');
      await disposeCalendarPage(tester);
    });

    testWidgets('360×800 浅色 1.3：页眉内非本月紧凑「回到本月」仍可操作且不溢出', (
      WidgetTester tester,
    ) async {
      const Size size = Size(360, 800);
      await pumpCalendarVisual(
        tester,
        config: CalendarVisualConfig(
          size: size,
          dark: false,
          textScale: 1.3,
          businessToday: octoberToday,
        ),
        repository: FakeCalendarRepository(monthV3Tasks()),
      );
      expect(tester.takeException(), isNull);

      await tester.tap(find.byKey(CalendarKeys.previousMonth));
      await settleCalendarVisual(tester);
      await tester.pump(const Duration(milliseconds: 400));
      expect(tester.takeException(), isNull);
      final Finder monthLabel = find.text('2026.09');
      expect(monthLabel, findsOneWidget);
      final RenderParagraph monthParagraph = tester
          .renderObject<RenderParagraph>(monthLabel);
      expect(
        monthParagraph.didExceedMaxLines,
        isFalse,
        reason: '360 宽 1.3 字号且页眉有新建入口时，年月不得被「回到本月」挤成省略号',
      );
      expect(monthParagraph.text.toPlainText(), '2026.09');
      final Finder back = find.byKey(CalendarKeys.backToCurrentMonth);
      expect(back, findsOneWidget);
      expect(
        find.descendant(of: find.byType(PageHeader), matching: back),
        findsOneWidget,
      );
      expect(find.byTooltip('显示当前月份'), findsOneWidget);

      await tester.tap(back);
      await settleCalendarVisual(tester);
      expect(tester.takeException(), isNull);
      expect(find.text('2026.10'), findsOneWidget);
      expect(find.byKey(CalendarKeys.backToCurrentMonth), findsNothing);
      await disposeCalendarPage(tester);
    });

    testWidgets('360×800 浅色 1.3、6 周月：整网格滚动可达第 6 行且不裁切', (
      WidgetTester tester,
    ) async {
      const Size size = Size(360, 800);
      final GlobalKey shotKey = await pumpCalendarVisual(
        tester,
        config: CalendarVisualConfig(
          size: size,
          dark: false,
          textScale: 1.3,
          businessToday: visualDate(2026, 8, 15),
        ),
        repository: FakeCalendarRepository(monthSixWeekV3Tasks()),
      );
      expect(tester.takeException(), isNull);

      final CalendarMonthGrid grid = CalendarDateMath.monthGrid(
        visualDate(2026, 8, 1),
      );
      expect(grid.weekCount, 6);
      expect(find.byKey(CalendarKeys.monthGrid), findsOneWidget);
      await captureCalendarPng(
        tester,
        shotKey,
        'month-360x800-sixweek-1.3.png',
      );

      final Finder lastCell = find.byKey(CalendarKeys.dayCell(grid.days.last));
      expect(lastCell, findsOneWidget);
      await tester.drag(
        find.byKey(CalendarKeys.monthGrid),
        const Offset(0, -1200),
      );
      await settleCalendarVisual(tester);
      expect(
        tester.getRect(lastCell).bottom,
        lessThanOrEqualTo(navTop(size)),
        reason: '滚动后第 6 行完整可见，不裁在导航后',
      );
      expect(tester.takeException(), isNull);
      await captureCalendarPng(
        tester,
        shotKey,
        'month-360x800-sixweek-1.3-scrolled.png',
      );
      await disposeCalendarPage(tester);
    });
  });

  group('月视图 · 非本月页眉窄屏回归', () {
    for (final Size size in <Size>[
      const Size(360, 800),
      const Size(390, 844),
    ]) {
      for (final Brightness brightness in <Brightness>[
        Brightness.light,
        Brightness.dark,
      ]) {
        final String token =
            '${size.width.toInt()}x${size.height.toInt()}-${brightness.name}';
        testWidgets('$token 1.3：年月完整、回到本月为可用紧凑图标', (WidgetTester tester) async {
          final GlobalKey shotKey = await pumpCalendarVisual(
            tester,
            config: CalendarVisualConfig(
              size: size,
              dark: brightness == Brightness.dark,
              textScale: 1.3,
              businessToday: octoberToday,
            ),
            repository: FakeCalendarRepository(monthV3Tasks()),
          );
          expect(find.byType(PageHeader), findsOneWidget);

          await tester.tap(find.byKey(CalendarKeys.previousMonth));
          await settleCalendarVisual(tester);
          // 等页眉淡换与正文落位完成后再截图/取段落，证据必须是稳定终帧。
          await tester.pump(const Duration(milliseconds: 400));
          expect(tester.takeException(), isNull);

          final Finder title = find.text('2026.09');
          expect(title, findsOneWidget);
          final RenderParagraph month = tester.renderObject<RenderParagraph>(
            title,
          );
          expect(
            month.didExceedMaxLines,
            isFalse,
            reason: '$token：年月不得省略，年份必须完整可读',
          );
          expect(month.text.toPlainText(), '2026.09');

          final Finder back = find.byKey(CalendarKeys.backToCurrentMonth);
          expect(back, findsOneWidget);
          expect(
            find.descendant(of: find.byType(PageHeader), matching: back),
            findsOneWidget,
            reason: '回到本月必须仍在真实 PageHeader 内',
          );
          expect(
            tester.getSize(back),
            const Size.square(48),
            reason: '紧凑图标仍保留标准 48dp 命中区',
          );
          expect(find.byTooltip('显示当前月份'), findsOneWidget);
          expect(find.text('回到本月'), findsNothing, reason: '非本月动作不常驻文字');

          final SemanticsHandle semantics = tester.ensureSemantics();
          expect(find.bySemanticsLabel('回到本月'), findsOneWidget);
          semantics.dispose();

          await captureCalendarPngTo(
            tester,
            shotKey,
            '.cache/ui-audit/followup-20261019/minor-ui',
            'calendar-month-noncurrent-$token-1.3.png',
          );

          await tester.tap(back);
          await settleCalendarVisual(tester);
          await tester.pump(const Duration(milliseconds: 400));
          expect(tester.takeException(), isNull);
          expect(find.text('2026.10'), findsOneWidget);
          expect(find.byKey(CalendarKeys.backToCurrentMonth), findsNothing);
          await disposeCalendarPage(tester);
        });
      }
    }
  });

  group('周视图 · approved v3', () {
    testWidgets('390×844 浅色：非重叠合行、跨天条与完整日期语义', (WidgetTester tester) async {
      const Size size = Size(390, 844);
      final GlobalKey shotKey = await pumpCalendarVisual(
        tester,
        config: CalendarVisualConfig(
          size: size,
          dark: false,
          textScale: 1,
          businessToday: octoberToday,
        ),
        repository: FakeCalendarRepository(weekV3Tasks()),
      );
      await openWeek(tester, selectedOctoberDay, size: size);
      expect(find.byType(PageHeader), findsOneWidget);
      expect(tester.takeException(), isNull);

      expect(find.text('2026.10.12—2026.10.18'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(PageHeader),
          matching: find.byKey(CalendarKeys.weekRange),
        ),
        findsOneWidget,
        reason: '周范围位于真实页眉，正文不重复日期栏',
      );
      final SemanticsHandle semantics = tester.ensureSemantics();
      final rangeNode = tester.getSemantics(find.byKey(CalendarKeys.weekRange));
      expect(rangeNode.label, contains(AppDate.day(visualDate(2026, 10, 12))));
      expect(rangeNode.label, contains(AppDate.day(visualDate(2026, 10, 18))));
      semantics.dispose();

      final List<DateTime> days = CalendarDateMath.weekDays(selectedOctoberDay);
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
        expect(find.text(AppDate.weekdayLabel(day.weekday)), findsWidgets);
      }

      final WeekBarLayout layout = CalendarTaskLayout.weekLayout(
        weekStart: CalendarDateMath.startOfWeek(selectedOctoberDay),
        tasks: weekV3Tasks(),
      );
      // 至少一行承载了两条非重叠任务，验证 02-week 的合行。
      expect(
        List<int>.generate(
          layout.rowCount,
          (int row) => row,
        ).any((int row) => layout.barsInRow(row).length >= 2),
        isTrue,
      );
      // 条内只显示任务名。
      expect(find.text('版本验收'), findsOneWidget);
      expect(find.textContaining('· 进行中'), findsNothing);
      expect(find.textContaining('待审核'), findsNothing);

      await captureCalendarPng(tester, shotKey, 'week-390x844-light.png');
      await disposeCalendarPage(tester);
    });

    testWidgets('360×800 深色 1.3：窄屏长名单行可达，重叠仍不覆盖', (WidgetTester tester) async {
      const Size size = Size(360, 800);
      final GlobalKey shotKey = await pumpCalendarVisual(
        tester,
        config: CalendarVisualConfig(
          size: size,
          dark: true,
          textScale: 1.3,
          businessToday: octoberToday,
        ),
        repository: FakeCalendarRepository(weekV3Tasks()),
      );
      await openWeek(tester, selectedOctoberDay, size: size);
      expect(tester.takeException(), isNull);
      expect(find.byType(PageHeader), findsOneWidget);

      final Finder range = find.byKey(CalendarKeys.weekRange);
      final RenderParagraph rangeParagraph = tester
          .renderObject<RenderParagraph>(range);
      expect(
        rangeParagraph.didExceedMaxLines,
        isFalse,
        reason: '360 宽 1.3 字号下周范围不得截断',
      );
      final Rect rangeRect = tester.getRect(range);
      final Rect headerRect = tester.getRect(find.byType(PageHeader));
      expect(rangeRect.left, greaterThanOrEqualTo(headerRect.left));
      expect(rangeRect.right, lessThanOrEqualTo(headerRect.right + 0.5));
      Rect? previous;
      for (final DateTime day in CalendarDateMath.weekDays(
        selectedOctoberDay,
      )) {
        final Rect rect = tester.getRect(
          find.byKey(CalendarKeys.weekDayHeader(day)),
        );
        if (previous != null) {
          expect(rect.left, greaterThanOrEqualTo(previous.right - 0.5));
        }
        previous = rect;
      }

      final Finder customerBar = find.byKey(CalendarKeys.weekBar('customer'));
      final Finder longName = find.descendant(
        of: customerBar,
        matching: find.byType(OverflowText),
      );
      expect(longName, findsOneWidget);
      final OverflowText longNameWidget = tester.widget<OverflowText>(longName);
      expect(longNameWidget.text, '客户现场支持排期确认');
      expect(
        tester.state<OverflowTextState>(longName).hasOverflow,
        isTrue,
        reason: '窄屏长名在条内必须有可横向查看的余量',
      );
      expect(find.textContaining('已驳回'), findsNothing);

      // 有重叠任务的周：任意两条任务条垂直位置不重合。
      final WeekBarLayout layout = CalendarTaskLayout.weekLayout(
        weekStart: CalendarDateMath.startOfWeek(selectedOctoberDay),
        tasks: weekV3Tasks(),
      );
      for (int row = 0; row < layout.rowCount; row++) {
        final List<WeekBar> bars = layout.barsInRow(row);
        for (int i = 0; i < bars.length; i++) {
          for (int j = i + 1; j < bars.length; j++) {
            expect(
              bars[i].endColumn < bars[j].startColumn ||
                  bars[j].endColumn < bars[i].startColumn,
              isTrue,
            );
          }
        }
      }

      await captureCalendarPng(tester, shotKey, 'week-360x800-dark-1.3.png');
      await disposeCalendarPage(tester);
    });

    testWidgets('390×844 浅色：重叠任务向下分行、绝不覆盖（week-separated）', (
      WidgetTester tester,
    ) async {
      const Size size = Size(390, 844);
      final GlobalKey shotKey = await pumpCalendarVisual(
        tester,
        config: CalendarVisualConfig(
          size: size,
          dark: false,
          textScale: 1,
          businessToday: octoberToday,
        ),
        repository: FakeCalendarRepository(weekOverlapV3Tasks()),
      );
      await openWeek(tester, selectedOctoberDay, size: size);
      expect(tester.takeException(), isNull);

      final List<String> ids = <String>[
        'customer-wide',
        'regression-small',
        'equal-earlier',
        'equal-later',
      ];
      final List<Rect> rects = <Rect>[
        for (final String id in ids)
          tester.getRect(find.byKey(CalendarKeys.weekBar(id))),
      ];
      for (int i = 0; i < rects.length; i++) {
        for (int j = i + 1; j < rects.length; j++) {
          expect(
            rects[i].overlaps(rects[j]),
            isFalse,
            reason: '${ids[i]} 与 ${ids[j]} 绝不能互相覆盖',
          );
        }
      }
      // 至少两条重叠任务被排到不同行（向下排布）。
      expect(rects.map((Rect rect) => rect.top).toSet().length, greaterThan(1));

      await captureCalendarPng(tester, shotKey, 'week-separated.png');

      // 仍可从日期进入该日完整列表。
      await tester.tap(
        find.byKey(CalendarKeys.weekDayHeader(selectedOctoberDay)),
      );
      await settleCalendarVisual(tester);
      for (final String id in ids) {
        expect(
          find.byKey(CalendarKeys.dayTaskItem(id)),
          findsOneWidget,
          reason: '$id 必须可通过日期进入日列表到达',
        );
      }
      await disposeCalendarPage(tester);
    });

    testWidgets('390×844 浅色 1.3：周任务条溢出可上下拖动到底', (WidgetTester tester) async {
      const Size size = Size(390, 844);
      final GlobalKey shotKey = await pumpCalendarVisual(
        tester,
        config: CalendarVisualConfig(
          size: size,
          dark: false,
          textScale: 1.3,
          businessToday: octoberToday,
        ),
        repository: FakeCalendarRepository(weekOverflowV3Tasks()),
      );
      await openWeek(tester, selectedOctoberDay, size: size);
      expect(tester.takeException(), isNull);

      final Finder bottomBar = find.byKey(CalendarKeys.weekBar('w-over-01'));
      expect(bottomBar, findsOneWidget);
      final double beforeTop = tester.getRect(bottomBar).top;
      expect(
        beforeTop,
        greaterThan(navTop(size)),
        reason: '30 条两两合并后仍有 15 行，首屏放不下',
      );

      for (int i = 0; i < 4; i++) {
        await tester.drag(
          find.byKey(CalendarKeys.weekStack),
          const Offset(0, -1000),
        );
        await settleCalendarVisual(tester);
      }
      expect(
        tester.getRect(bottomBar).top,
        lessThan(beforeTop),
        reason: '按住任务区上下拖动应滚动到底部条目',
      );
      expect(tester.takeException(), isNull);
      await captureCalendarPng(
        tester,
        shotKey,
        'week-overflow-390x844-light-1.3-scrolled.png',
      );
      await disposeCalendarPage(tester);
    });
  });

  group('日视图 · approved v3', () {
    testWidgets('390×844 浅色：状态、起止与发起/接收层级完整', (WidgetTester tester) async {
      const Size size = Size(390, 844);
      final GlobalKey shotKey = await pumpCalendarVisual(
        tester,
        config: CalendarVisualConfig(
          size: size,
          dark: false,
          textScale: 1,
          businessToday: octoberToday,
        ),
        repository: FakeCalendarRepository(dayV3Tasks()),
      );
      await openDay(tester, selectedOctoberDay, size: size);
      expect(find.byType(PageHeader), findsOneWidget);
      expect(tester.takeException(), isNull);

      expect(find.text('需求评审'), findsOneWidget);
      expect(find.text('待审核'), findsOneWidget);
      expect(find.text('开始 2026.10.13 周二'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(CalendarKeys.dayTaskItem('d-review')),
          matching: find.text('截止 2026.10.15 周四'),
        ),
        findsOneWidget,
      );
      expect(find.text('创建人 李维 · 关联者 ChesterNotChest'), findsOneWidget);
      expect(find.text('创建人 苏文岚 · 关联者 ChesterNotChest'), findsOneWidget);
      for (final String id in <String>[
        'd-review',
        'd-dashboard',
        'd-customer',
        'd-training',
      ]) {
        expect(find.byKey(CalendarKeys.dayTaskItem(id)), findsOneWidget);
      }
      // 日卡按内容自然增高，不压标题。
      expect(
        tester.getSize(find.byKey(CalendarKeys.dayTaskItem('d-review'))).height,
        greaterThan(120),
      );

      await captureCalendarPng(tester, shotKey, 'day-390x844-light.png');
      await disposeCalendarPage(tester);
    });

    testWidgets('360×800 浅色 1.3 空日：无可见重试按钮，空状态可读', (WidgetTester tester) async {
      const Size size = Size(360, 800);
      final GlobalKey shotKey = await pumpCalendarVisual(
        tester,
        config: CalendarVisualConfig(
          size: size,
          dark: false,
          textScale: 1.3,
          businessToday: octoberToday,
        ),
        repository: FakeCalendarRepository(<CalendarTask>[]),
      );
      await openDay(tester, emptyOctoberDay, size: size);
      expect(tester.takeException(), isNull);
      expect(find.byKey(CalendarKeys.dayEmpty), findsOneWidget);
      expect(find.text('这一天没有任务'), findsOneWidget);
      expect(find.text('重新读取'), findsNothing);
      await captureCalendarPng(
        tester,
        shotKey,
        'day-empty-360x800-light-1.3.png',
      );
      await disposeCalendarPage(tester);
    });

    testWidgets('人员姓名缺失时显示真实缺失，不编造姓名', (WidgetTester tester) async {
      const Size size = Size(360, 800);
      await pumpCalendarVisual(
        tester,
        config: CalendarVisualConfig(
          size: size,
          dark: false,
          textScale: 1,
          businessToday: octoberToday,
        ),
        repository: FakeCalendarRepository(<CalendarTask>[
          calendarTask(
            'missing-people',
            '无人员信息任务',
            selectedOctoberDay,
            status: TaskStatus.ongoing,
            createdAt: DateTime(2026, 10, 1),
            creatorId: '99',
          ),
        ]),
      );
      await openDay(tester, selectedOctoberDay, size: size);
      expect(find.text('无人员信息任务'), findsOneWidget);
      expect(find.textContaining('姓名未提供'), findsNothing);
      expect(find.textContaining('ID 99'), findsNothing);
      expect(find.textContaining('接收 未提供'), findsNothing);
      await disposeCalendarPage(tester);
    });
  });
}
