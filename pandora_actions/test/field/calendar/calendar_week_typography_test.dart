import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';
import 'package:pandora_actions/field/features/calendar/calendar_date_math.dart';
import 'package:pandora_actions/field/features/calendar/calendar_metrics.dart';
import 'package:pandora_actions/field/features/calendar/calendar_models.dart';

import 'calendar_test_support.dart';
import 'calendar_visual_support.dart';

void main() {
  setUpAll(loadNotoSansScForTests);

  final DateTime today = defaultBusinessToday; // 2026-09-15
  final DateTime monthStart = CalendarDateMath.startOfMonth(today);

  DateTime dayIn(int day) =>
      DateTime.utc(monthStart.year, monthStart.month, day);
  DateTime at(DateTime day, int hour, [int minute = 0]) =>
      DateTime.utc(day.year, day.month, day.day, hour, minute);

  Future<void> settle(WidgetTester tester) async {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump();
  }

  Future<void> openWeek(WidgetTester tester, DateTime day) async {
    final Rect cell = tester.getRect(find.byKey(CalendarKeys.dayCell(day)));
    await tester.tapAt(cell.topLeft + const Offset(8, 8));
    await settle(tester);
  }

  for (final double width in <double>[360, 390]) {
    testWidgets('$width 宽 1.3 字号：实测刻度宽，单列至少容纳两个完整汉字', (
      WidgetTester tester,
    ) async {
      final DateTime day = dayIn(10);
      await pumpCalendarPage(
        tester,
        repository: FakeCalendarRepository(<CalendarTask>[
          calendarTask(
            'a',
            '任务',
            at(day, 9, 15),
            end: at(day, 10, 45),
            status: TaskStatus.ongoing,
          ),
        ]),
        recorder: RecordingPageActions(),
        size: Size(width, 844),
        textScale: 1.3,
      );
      await openWeek(tester, day);

      final BuildContext context = tester.element(
        find.byKey(CalendarKeys.weekTimeScroll),
      );
      final AppTextStyles text = AppTheme.text(context);
      final TextScaler scaler = MediaQuery.textScalerOf(context);
      final TextDirection direction = Directionality.of(context);

      // 左侧栏宽度必须由实际字体/字号测量得到，而不是固定 46*scale。
      final TextPainter hourLabel = TextPainter(
        text: TextSpan(text: '00', style: text.dense),
        textDirection: direction,
        textScaler: scaler,
        maxLines: 1,
      )..layout();
      final TextPainter allDayLabel = TextPainter(
        text: TextSpan(text: '全天', style: text.dense),
        textDirection: direction,
        textScaler: scaler,
        maxLines: 1,
      )..layout();
      final double labelWidth = allDayLabel.width > hourLabel.width
          ? allDayLabel.width
          : hourLabel.width;
      final double gutter = CalendarMetrics.weekGutterWidth(context);
      final double gap = CalendarMetrics.weekHourLabelGap(context);
      final double leading = CalendarMetrics.weekHourLabelLeading(context);
      expect(gutter, greaterThanOrEqualTo(labelWidth));
      expect(
        gutter - labelWidth,
        closeTo(leading + gap, 0.5),
        reason: 'gutter = 两位小时与「全天」较宽者 + 左侧呼吸位 + 少量间距',
      );
      final RenderParagraph hourParagraph = tester
          .renderObject<RenderParagraph>(find.text('00'));
      expect(hourParagraph.didExceedMaxLines, isFalse);
      expect(hourParagraph.size.width, lessThanOrEqualTo(gutter));
      hourLabel.dispose();
      allDayLabel.dispose();

      final Finder block = find.byKey(CalendarKeys.weekSegment('a', day));
      final Finder titleFinder = find
          .descendant(of: block, matching: find.byType(Text))
          .first;
      final Text title = tester.widget<Text>(titleFinder);
      final TextPainter twoChars = TextPainter(
        text: TextSpan(text: '任务', style: title.style),
        textDirection: direction,
        textScaler: scaler,
        maxLines: 1,
      )..layout();
      final RenderParagraph paragraph = tester.renderObject<RenderParagraph>(
        titleFinder,
      );
      final TextStyle style = title.style!;
      final double lineHeight =
          scaler.scale(style.fontSize ?? AppDims.denseSize) *
          (style.height ?? 1.25);
      expect(
        paragraph.size.height,
        lessThanOrEqualTo(lineHeight + 1),
        reason: '单列 1.3 字号应让两个汉字在同一行完整显示',
      );
      expect(paragraph.didExceedMaxLines, isFalse);
      expect(paragraph.size.width, greaterThanOrEqualTo(twoChars.width - 0.5));
      expect(
        tester.getSize(find.byKey(CalendarKeys.weekDayHeader(day))).width,
        greaterThanOrEqualTo(twoChars.width + 2),
        reason: '列宽扣除 inset 后仍至少容纳两个汉字',
      );
      expect(paragraph.size.width, lessThanOrEqualTo(width));
      expect(
        find.descendant(of: block, matching: find.byType(OverflowText)),
        findsNothing,
      );
      twoChars.dispose();

      await disposeCalendarPage(tester);
    });
  }

  for (final double width in <double>[360, 390]) {
    testWidgets('$width 宽 1.3 字号：两列重叠的名称不被横向/纵向裁切', (
      WidgetTester tester,
    ) async {
      final DateTime day = dayIn(10);
      await pumpCalendarPage(
        tester,
        repository: FakeCalendarRepository(<CalendarTask>[
          calendarTask(
            'a',
            '回归测试',
            at(day, 9, 15),
            end: at(day, 10),
            status: TaskStatus.rejected,
            createdAt: DateTime.utc(2026, 9, 3),
          ),
          calendarTask(
            'b',
            '客户方案确认',
            at(day, 9, 15),
            end: at(day, 10),
            status: TaskStatus.ongoing,
            createdAt: DateTime.utc(2026, 9, 2),
          ),
        ]),
        recorder: RecordingPageActions(),
        size: Size(width, 844),
        textScale: 1.3,
      );
      await openWeek(tester, day);

      for (final String id in <String>['a', 'b']) {
        final Finder block = find.byKey(CalendarKeys.weekSegment(id, day));
        final Finder titleFinder = find
            .descendant(of: block, matching: find.byType(Text))
            .first;
        final Text title = tester.widget<Text>(titleFinder);
        final RenderParagraph paragraph = tester.renderObject<RenderParagraph>(
          titleFinder,
        );
        final Rect blockRect = tester.getRect(block);
        final Rect textRect = tester.getRect(titleFinder);
        final TextStyle style = title.style!;
        final double lineHeight =
            MediaQuery.textScalerOf(tester.element(titleFinder))
                .scale(style.fontSize ?? AppDims.denseSize) *
            (style.height ?? 1.25);
        expect(title.maxLines, greaterThanOrEqualTo(2));
        expect(
          paragraph.size.height,
          greaterThan(lineHeight * 1.5),
          reason: '两行都实际参与布局，而不是只画一行',
        );
        expect(paragraph.didExceedMaxLines, isTrue);
        expect(textRect.left, greaterThanOrEqualTo(blockRect.left - 0.5));
        expect(textRect.right, lessThanOrEqualTo(blockRect.right + 0.5));
        expect(textRect.top, greaterThanOrEqualTo(blockRect.top - 0.5));
        expect(textRect.bottom, lessThanOrEqualTo(blockRect.bottom + 0.5));
      }

      await disposeCalendarPage(tester);
    });
  }

  testWidgets('360 宽 1.3 字号：三列重叠放不下完整汉字时用静态省略/小标记', (
    WidgetTester tester,
  ) async {
    final DateTime day = dayIn(10);
    final Map<String, String> titles = <String, String>{
      'a': '甲任务',
      'b': '乙任务',
      'c': '丙任务',
    };
    final List<String> ids = titles.keys.toList(growable: false);
    final RecordingPageActions recorder = RecordingPageActions();
    await pumpCalendarPage(
      tester,
      repository: FakeCalendarRepository(<CalendarTask>[
        for (int index = 0; index < ids.length; index++)
          calendarTask(
            ids[index],
            titles[ids[index]]!,
            at(day, 9, 15),
            end: at(day, 10, 45),
            status: TaskStatus.ongoing,
            createdAt: DateTime.utc(2026, 9, 3 - index),
          ),
      ]),
      recorder: recorder,
      size: const Size(360, 844),
      textScale: 1.3,
    );
    await openWeek(tester, day);
    final SemanticsHandle handle = tester.ensureSemantics();

    for (final MapEntry<String, String> entry in titles.entries) {
      final Finder block = find.byKey(CalendarKeys.weekSegment(entry.key, day));
      expect(block, findsOneWidget);
      // 不放不下一个完整汉字时，不渲染被裁半个字的标题。
      expect(
        find.descendant(of: block, matching: find.text(entry.value)),
        findsNothing,
      );
      final Finder marker = find.byKey(
        CalendarKeys.weekNarrowMarker(entry.key, day),
      );
      expect(marker, findsOneWidget, reason: '窄列改用静态省略/小标记');
      final Rect blockRect = tester.getRect(block);
      final Rect markerRect = tester.getRect(marker);
      expect(markerRect.left, greaterThanOrEqualTo(blockRect.left - 0.5));
      expect(markerRect.right, lessThanOrEqualTo(blockRect.right + 0.5));
      expect(
        tester.getSemantics(block).label,
        contains(entry.value),
        reason: '完整名称仍在语义中',
      );
    }

    await tester.tap(find.byKey(CalendarKeys.weekSegment('b', day)));
    await settle(tester);
    expect(recorder.openedTaskIds, <String>['b']);
    handle.dispose();

    await disposeCalendarPage(tester);
  });
}
