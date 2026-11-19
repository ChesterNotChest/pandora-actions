import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/field/features/calendar/calendar_continuous_month_view.dart';
import 'package:pandora_actions/field/features/calendar/calendar_month_view.dart';
import 'package:pandora_actions/field/features/daily_plans/daily_plan_models.dart';

import '../daily_plans/support.dart';
import '../home/home_test_support.dart';
import 'page_support.dart';

Finder _row(DateTime firstDay) => find.byWidgetPredicate(
  (Widget widget) =>
      widget is CalendarMonthWeekRow && widget.days.first == firstDay,
);

Finder _date(DateTime weekStart, String day) =>
    find.descendant(of: _row(weekStart), matching: find.text(day));

double _baseline(WidgetTester tester, Finder finder) {
  final Finder baseline = find
      .ancestor(of: finder, matching: find.byType(Baseline))
      .first;
  return tester.getRect(baseline).top +
      tester.widget<Baseline>(baseline).baseline;
}

FakeDailyPlansRepository _fivePlans() => FakeDailyPlansRepository(
  plans: <DailyPlan>[
    testPlan(1, DateTime.utc(2026, 11, 5, 9), content: '上午整理计划'),
    testPlan(2, DateTime.utc(2026, 11, 5, 10), content: '下午复盘'),
    testPlan(3, DateTime.utc(2026, 11, 5, 11), content: '整理收件箱'),
    testPlan(4, DateTime.utc(2026, 11, 5, 12), content: '准备明日安排'),
    testPlan(5, DateTime.utc(2026, 11, 5, 13), content: '晚间读书'),
  ],
);

void main() {
  testWidgets('390x844 周高 132 与日期基线 404-536-668-800', (
    WidgetTester tester,
  ) async {
    await pumpHome(tester, dailyRepository: _fivePlans(), withDownloads: true);

    for (final DateTime first in <DateTime>[
      DateTime.utc(2026, 10, 26),
      DateTime.utc(2026, 11, 2),
      DateTime.utc(2026, 11, 9),
      DateTime.utc(2026, 11, 16),
    ]) {
      expect(tester.getSize(_row(first)).height, 132, reason: '$first');
    }
    expect(_baseline(tester, _date(DateTime.utc(2026, 10, 26), '26')), 404);
    expect(_baseline(tester, _date(DateTime.utc(2026, 11, 2), '2')), 536);
    expect(_baseline(tester, _date(DateTime.utc(2026, 11, 9), '9')), 668);
    expect(_baseline(tester, _date(DateTime.utc(2026, 11, 16), '16')), 800);
    expect(
      tester.getRect(find.byKey(DailyPlansKeys.calendar)).top,
      closeTo(226, .5),
    );
    expect(
      tester.getRect(find.byType(CalendarContinuousMonthView)).top,
      closeTo(338, .5),
    );
  });

  testWidgets('390x844 选中日期圆心 195-530 半径 16', (WidgetTester tester) async {
    await pumpHome(tester, dailyRepository: _fivePlans(), withDownloads: true);

    final Finder circle = find.byWidgetPredicate((Widget widget) {
      if (widget is! Container) return false;
      final Decoration? decoration = widget.decoration;
      return decoration is BoxDecoration &&
          decoration.shape == BoxShape.circle &&
          decoration.color == HomePalette.light.accent;
    });
    expect(circle, findsOneWidget);
    final Rect rect = tester.getRect(circle);
    expect(rect.center.dx, closeTo(195, .5));
    expect(rect.center.dy, closeTo(530, .5));
    expect(rect.width, 32);
    expect(rect.height, 32);
    expect(_baseline(tester, _date(DateTime.utc(2026, 11, 2), '5')), 536);
  });

  testWidgets('390x844 五条显示前两条与+3胶囊28.57×18', (WidgetTester tester) async {
    await pumpHome(tester, dailyRepository: _fivePlans(), withDownloads: true);

    final Rect first = tester.getRect(find.byKey(DailyPlansKeys.bar(1)));
    final Rect second = tester.getRect(find.byKey(DailyPlansKeys.bar(2)));
    expect(first.left, closeTo(172.71, .5));
    expect(first.top, closeTo(548, .5));
    expect(first.width, closeTo(44.57, .5));
    expect(first.height, closeTo(28, .5));
    expect(second.top, closeTo(580, .5));
    expect(second.top - first.bottom, closeTo(4, .5));
    expect(find.byKey(DailyPlansKeys.bar(3)), findsNothing);

    final Finder pill = find
        .ancestor(of: find.text('+3'), matching: find.byType(Container))
        .first;
    final Rect pillRect = tester.getRect(pill);
    expect(pillRect.left, closeTo(180.71, .5));
    expect(pillRect.top, closeTo(608, .5));
    expect(pillRect.width, closeTo(28.57, .5));
    expect(pillRect.height, closeTo(18, .5));
    expect(
      tester.widget<Container>(pill).decoration,
      BoxDecoration(
        color: HomePalette.light.plusPill,
        borderRadius: BorderRadius.circular(9),
      ),
    );
    final Text plusText = tester.widget<Text>(find.text('+3'));
    expect(plusText.style?.fontSize, 12);
    expect(plusText.style?.fontWeight, FontWeight.w600);
    expect(find.textContaining('进行中'), findsNothing);
    expect(find.textContaining('负责人'), findsNothing);
    expect(find.textContaining('#'), findsNothing);
  });

  testWidgets('360x800 1.3 深色日期事项不重叠且可滚动', (WidgetTester tester) async {
    await pumpHome(
      tester,
      viewport: const Size(360, 800),
      textScale: 1.3,
      brightness: Brightness.dark,
      dailyRepository: _fivePlans(),
      withDownloads: true,
    );
    final Rect first = tester.getRect(find.byKey(DailyPlansKeys.bar(1)));
    final Rect second = tester.getRect(find.byKey(DailyPlansKeys.bar(2)));
    expect(second.top - first.bottom, closeTo(4 * 1.3, .5));
    expect(first.overlaps(second), isFalse);
    expect(find.byKey(DailyPlansKeys.bar(3)), findsNothing);
    expect(tester.takeException(), isNull);

    await tester.drag(
      find.byType(CalendarContinuousMonthView),
      const Offset(0, -160),
    );
    await tester.pump(const Duration(milliseconds: 250));
    expect(tester.takeException(), isNull);
  });

  testWidgets('360×800 1.3 倍字号非当前月回到本月完整可达且不溢出', (WidgetTester tester) async {
    await pumpDailySection(
      tester,
      viewport: const Size(360, 800),
      textScale: 1.3,
    );
    await scrollDailyPlansToAdjacentMonth(tester);

    final Finder back = find.byKey(DailyPlansKeys.backToCurrentMonth);
    expect(back, findsOneWidget);
    final Finder label = find.descendant(of: back, matching: find.text('回到本月'));
    expect(label, findsOneWidget);
    expect(
      tester.renderObject<RenderParagraph>(label).didExceedMaxLines,
      isFalse,
    );
    expect(find.byTooltip('回到本月'), findsOneWidget);

    final Rect backRect = tester.getRect(back);
    expect(backRect.height, closeTo(48, 0.01));
    expect(backRect.width, greaterThanOrEqualTo(48));
    expect(
      backRect.overlaps(tester.getRect(find.byKey(DailyPlansKeys.monthLabel))),
      isFalse,
      reason: '回到本月不得遮挡月份',
    );
    expect(
      backRect.overlaps(tester.getRect(find.byKey(DailyPlansKeys.addButton))),
      isFalse,
      reason: '回到本月不得遮挡新建入口',
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('360×800 1.3 倍字号新建小字单行且与加号共用命中范围', (WidgetTester tester) async {
    await pumpDailySection(
      tester,
      viewport: const Size(360, 800),
      textScale: 1.3,
    );

    final Finder add = find.byKey(DailyPlansKeys.addButton);
    final Finder label = find.descendant(of: add, matching: find.text('新建'));
    expect(label, findsOneWidget);
    final Text text = tester.widget<Text>(label);
    expect(text.maxLines, 1);
    expect(text.softWrap, isFalse);
    expect(
      tester.renderObject<RenderParagraph>(label).didExceedMaxLines,
      isFalse,
    );

    final Rect addRect = tester.getRect(add);
    expect(addRect.width, greaterThanOrEqualTo(48));
    expect(addRect.height, greaterThanOrEqualTo(48));
    expect(addRect.contains(tester.getCenter(label)), isTrue);
    expect(
      addRect.overlaps(tester.getRect(find.byKey(DailyPlansKeys.monthLabel))),
      isFalse,
      reason: '新建小字与按钮不得遮挡月份',
    );
    expect(tester.takeException(), isNull);
  });
}
