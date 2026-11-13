import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';
import 'package:pandora_actions/field/features/calendar/calendar_date_math.dart';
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
    testWidgets('390×844 浅色：跨天一根连续条、跨周分段、`+n` 计数与形状标记', (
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
        findsNothing,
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

      // 每天最多 3 条，10.14 / 10.15 各多出的 1 条以 +1 计数提示。
      expect(
        find.byKey(CalendarKeys.hiddenHint(visualDate(2026, 10, 14))),
        findsOneWidget,
      );
      expect(
        find.byKey(CalendarKeys.hiddenHint(visualDate(2026, 10, 15))),
        findsOneWidget,
      );
      expect(find.text('+1'), findsNWidgets(2));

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

      await scrollCalendarToAdjacentMonth(tester, forward: false);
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
      // 连续月历只构建视口附近的周行；第 6 周要在真实滚动后进入视口。
      await tester.drag(
        find.byKey(CalendarKeys.monthGrid),
        const Offset(0, -500),
      );
      await settleCalendarVisual(tester);
      expect(lastCell, findsOneWidget);
      await tester.ensureVisible(lastCell);
      await tester.pump();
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

          await scrollCalendarToAdjacentMonth(tester, forward: false);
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
          final Finder actionLabel = find.text('回到本月');
          expect(actionLabel, findsOneWidget, reason: '非本月动作显示可见小字');
          expect(
            find.descendant(of: back, matching: actionLabel),
            findsOneWidget,
            reason: '可见小字属于回到本月动作，不另起文字按钮',
          );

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

  group('周视图 · 小时网格', () {
    const String outputDir = '.cache/ui-audit/hour-week';

    Future<void> openWeekShot(WidgetTester tester, DateTime day) async {
      final Finder cell = find.byKey(CalendarKeys.dayCell(day));
      await tester.ensureVisible(cell);
      final Rect rect = tester.getRect(cell);
      await tester.tapAt(rect.topLeft + const Offset(8, 8));
      await settleCalendarVisual(tester);
      // 等首次数据布局完成后的初始滚动定位落地。
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pump();
      expect(find.byKey(CalendarKeys.weekHourRuler), findsOneWidget);
      expect(find.byKey(CalendarKeys.weekGrid), findsOneWidget);
    }

    Future<void> scrollWeekToHour(WidgetTester tester, double hour) async {
      final Finder scrollFinder = find.byKey(CalendarKeys.weekTimeScroll);
      final SingleChildScrollView scroll = tester.widget<SingleChildScrollView>(
        scrollFinder,
      );
      final ScrollController controller = scroll.controller!;
      final double hourHeight = CalendarMetrics.weekHourHeight(
        tester.element(scrollFinder),
      );
      controller.jumpTo(
        (hour * hourHeight)
            .clamp(0.0, controller.position.maxScrollExtent)
            .toDouble(),
      );
      await tester.pump();
    }

    Future<void> expectHourGrid(WidgetTester tester, DateTime day) async {
      for (final DateTime value in CalendarDateMath.weekDays(day)) {
        expect(find.byKey(CalendarKeys.weekDayHeader(value)), findsOneWidget);
      }
      for (final String label in <String>['00', '07', '12', '23']) {
        expect(
          find.descendant(
            of: find.byKey(CalendarKeys.weekHourRuler),
            matching: find.text(label),
          ),
          findsOneWidget,
        );
      }
      expect(find.byType(OverflowText), findsNothing);
      expect(find.text('全天'), findsNothing);
      expect(tester.takeException(), isNull);
    }

    for (final (Size size, bool dark, String suffix) in <(Size, bool, String)>[
      (const Size(390, 844), false, '390x844-light'),
      (const Size(390, 844), true, '390x844-dark'),
      (const Size(360, 800), false, '360x800-light'),
      (const Size(360, 800), true, '360x800-dark'),
    ]) {
      testWidgets('$suffix 1.3：小时网格、跨天切段、重叠并排与长名静态换行', (
        WidgetTester tester,
      ) async {
        final GlobalKey shotKey = await pumpCalendarVisual(
          tester,
          config: CalendarVisualConfig(
            size: size,
            dark: dark,
            textScale: 1.3,
            businessToday: octoberToday,
          ),
          repository: FakeCalendarRepository(weekTimeV3Tasks()),
        );
        await openWeekShot(tester, selectedOctoberDay);
        // 基础夹具最早可见片段为周一 05:30，初始视口应对齐 05:00。
        final ScrollController scroll = tester
            .widget<SingleChildScrollView>(
              find.byKey(CalendarKeys.weekTimeScroll),
            )
            .controller!;
        expect(
          scroll.offset,
          closeTo(
            5 *
                CalendarMetrics.weekHourHeight(
                  tester.element(find.byKey(CalendarKeys.weekTimeScroll)),
                ),
            1,
          ),
          reason: '初始滚动取本周裁剪后最早可见片段（05:30 → 05:00），不是 00:00 或 07:00',
        );
        await expectHourGrid(tester, selectedOctoberDay);
        final SemanticsHandle handle = tester.ensureSemantics();

        final Finder normal = find.byKey(
          CalendarKeys.weekSegment('wt-normal', visualDate(2026, 10, 15)),
        );
        expect(normal, findsOneWidget);
        expect(
          tester.getRect(normal).height,
          greaterThan(60),
          reason: '09:15–10:45 按真实 90 分钟高度绘制',
        );

        final DateTime overlapDay = visualDate(2026, 10, 14);
        final Finder marker = find.byKey(
          CalendarKeys.weekOverlapBlock(overlapDay, 10 * 60),
        );
        expect(marker, findsNothing, reason: '两条重叠属于峰值 2 组，全部直显');
        expect(
          find.byKey(CalendarKeys.weekSegment('wt-overlap-b', overlapDay)),
          findsOneWidget,
          reason: 'B 不再被全宽聚合隐藏',
        );
        final Finder aPiece = find.byKey(
          CalendarKeys.weekTaskPiece('wt-overlap-a', overlapDay, 9 * 60 + 45),
        );
        expect(aPiece, findsOneWidget);
        expect(
          find.byKey(
            CalendarKeys.weekTaskPiece(
              'wt-overlap-a',
              overlapDay,
              10 * 60 + 45,
            ),
          ),
          findsNothing,
          reason: 'A 的相邻直显区间合并为一个连续矩形',
        );
        expect(
          tester.getRect(aPiece).height,
          closeTo(
            90 *
                CalendarMetrics.weekHourHeight(
                  tester.element(find.byKey(CalendarKeys.weekTimeScroll)),
                ) /
                60,
            1.5,
          ),
        );

        final Finder long = find.byKey(
          CalendarKeys.weekSegment('wt-long', visualDate(2026, 10, 15)),
        );
        expect(long, findsOneWidget);
        final Finder longText = find
            .descendant(of: long, matching: find.byType(Text))
            .first;
        expect(tester.widget<Text>(longText).maxLines, greaterThan(1));
        expect(
          tester.renderObject<RenderParagraph>(longText).didExceedMaxLines,
          isTrue,
          reason: '长名称在块高内换行并以省略号收束',
        );
        expect(
          tester.getSemantics(long).label,
          contains('季度复盘：跨部门协作与交付节奏的完整回顾以及下一阶段改进计划'),
        );
        handle.dispose();

        await captureCalendarPngTo(
          tester,
          shotKey,
          outputDir,
          'week-$suffix-1.3.png',
        );
        await disposeCalendarPage(tester);
      });
    }

    // 跨日场景单独使用含跨日任务的夹具：午夜后片段（周三 00:00–02:30）
    // 与午夜前片段（周二 22:00–24:00、周三 23:59）无法同屏，分别取证。
    for (final (Size size, bool dark, String suffix) in <(Size, bool, String)>[
      (const Size(390, 844), false, '390x844-light'),
      (const Size(390, 844), true, '390x844-dark'),
      (const Size(360, 800), false, '360x800-light'),
      (const Size(360, 800), true, '360x800-dark'),
    ]) {
      testWidgets('$suffix 1.3：跨日任务在午夜两侧分别成段', (WidgetTester tester) async {
        final GlobalKey shotKey = await pumpCalendarVisual(
          tester,
          config: CalendarVisualConfig(
            size: size,
            dark: dark,
            textScale: 1.3,
            businessToday: octoberToday,
          ),
          repository: FakeCalendarRepository(weekCrossDayV3Tasks()),
        );
        await openWeekShot(tester, selectedOctoberDay);

        await scrollWeekToHour(tester, 0);
        expect(
          find.byKey(
            CalendarKeys.weekSegment('wt-cross', visualDate(2026, 10, 14)),
          ),
          findsOneWidget,
        );
        await captureCalendarPngTo(
          tester,
          shotKey,
          outputDir,
          'week-$suffix-1.3-crossday-midnight.png',
        );

        await scrollWeekToHour(tester, 24);
        expect(
          find.byKey(
            CalendarKeys.weekSegment('wt-cross', visualDate(2026, 10, 13)),
          ),
          findsOneWidget,
        );
        expect(
          find.byKey(
            CalendarKeys.weekSegment('wt-late', visualDate(2026, 10, 14)),
          ),
          findsOneWidget,
        );
        await captureCalendarPngTo(
          tester,
          shotKey,
          outputDir,
          'week-$suffix-1.3-crossday-late.png',
        );
        await disposeCalendarPage(tester);
      });
    }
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
      expect(
        find.descendant(
          of: find.byKey(CalendarKeys.dayTaskItem('d-review')),
          matching: find.text('进行中'),
        ),
        findsOneWidget,
      );
      expect(find.text('待审核'), findsNothing);
      expect(find.text('已驳回'), findsNothing);
      expect(find.text('待验收'), findsOneWidget);
      final PaperCard reviewCard = tester.widget<PaperCard>(
        find.byKey(CalendarKeys.dayTaskItem('d-review')),
      );
      expect(reviewCard.color, AppColors.light.tagTint('#AABBCC'));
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
