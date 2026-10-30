import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';
import 'package:pandora_actions/field/features/calendar/calendar_date_math.dart';
import 'package:pandora_actions/field/features/calendar/calendar_metrics.dart';
import 'package:pandora_actions/field/features/calendar/calendar_models.dart';

import 'calendar_test_support.dart';

void main() {
  final DateTime day = DateTime.utc(2026, 9, 17);
  final String longTitle = List<String>.filled(8, '很长的任务名称').join();

  DateTime at(int hour, [int minute = 0]) =>
      DateTime.utc(day.year, day.month, day.day, hour, minute);

  Future<void> settle(WidgetTester tester) async {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump();
  }

  Future<void> openWeek(WidgetTester tester, DateTime target) async {
    final Rect cell = tester.getRect(find.byKey(CalendarKeys.dayCell(target)));
    await tester.tapAt(cell.topLeft + const Offset(8, 8));
    await settle(tester);
  }

  Future<void> openDay(WidgetTester tester, DateTime target) async {
    await openWeek(tester, target);
    await tester.tap(find.byKey(CalendarKeys.weekDayHeader(target)));
    await settle(tester);
  }

  CalendarTask longTask({
    String id = 'long',
    String title = '',
    DateTime? start,
    DateTime? end,
    TaskStatus status = TaskStatus.ongoing,
  }) => calendarTask(
    id,
    title.isEmpty ? longTitle : title,
    start ?? at(9, 15),
    end: end ?? at(10, 45),
    status: status,
    createdAt: DateTime.utc(2026, 1, 1),
  );

  group('月条静态单行', () {
    testWidgets('monthBar_longTitle_staticEllipsis', (
      WidgetTester tester,
    ) async {
      await pumpCalendarPage(
        tester,
        repository: FakeCalendarRepository(<CalendarTask>[longTask()]),
        recorder: RecordingPageActions(),
        size: const Size(390, 844),
      );

      final Finder bar = find.byKey(CalendarKeys.monthTaskBar('long', day));
      expect(bar, findsOneWidget);
      final Finder title = find
          .descendant(of: bar, matching: find.byType(Text))
          .first;
      final Text widget = tester.widget<Text>(title);
      expect(widget.maxLines, 1);
      expect(widget.softWrap, isFalse);
      expect(widget.overflow, TextOverflow.ellipsis);
      expect(
        find.descendant(of: bar, matching: find.byType(OverflowText)),
        findsNothing,
      );
      final RenderParagraph paragraph = tester.renderObject<RenderParagraph>(
        title,
      );
      expect(paragraph.didExceedMaxLines, isTrue);

      await disposeCalendarPage(tester);
    });

    testWidgets('calendarText_monthBarStaysStatic', (
      WidgetTester tester,
    ) async {
      await pumpCalendarPage(
        tester,
        repository: FakeCalendarRepository(<CalendarTask>[longTask()]),
        recorder: RecordingPageActions(),
        size: const Size(390, 844),
      );
      final Finder bar = find.byKey(CalendarKeys.monthTaskBar('long', day));
      final Finder title = find
          .descendant(of: bar, matching: find.byType(Text))
          .first;
      final Rect before = tester.getRect(title);

      // 静置一秒：没有自动滚动定时器驱动文字移动。
      await tester.pump(const Duration(seconds: 1));
      expect(tester.getRect(title), before);
      expect(find.byType(OverflowText), findsNothing);

      // 点击月条仍进入所在周（不是详情）。
      final RecordingPageActions recorder = RecordingPageActions();
      await disposeCalendarPage(tester);
      await pumpCalendarPage(
        tester,
        repository: FakeCalendarRepository(<CalendarTask>[longTask()]),
        recorder: recorder,
        size: const Size(390, 844),
      );
      await tester.tap(find.byKey(CalendarKeys.monthTaskBar('long', day)));
      await settle(tester);
      expect(recorder.openedTaskIds, isEmpty);
      expect(find.byKey(CalendarKeys.weekDayHeader(day)), findsOneWidget);

      await disposeCalendarPage(tester);
    });
  });

  group('周块与日卡静态换行', () {
    testWidgets('calendarText_weekBlockWrapsWithoutAutoScroll', (
      WidgetTester tester,
    ) async {
      await pumpCalendarPage(
        tester,
        repository: FakeCalendarRepository(<CalendarTask>[
          longTask(start: at(10), end: at(12)),
        ]),
        recorder: RecordingPageActions(),
        size: const Size(390, 844),
      );
      await openWeek(tester, day);

      final Finder block = find.byKey(CalendarKeys.weekSegment('long', day));
      final Finder title = find
          .descendant(of: block, matching: find.byType(Text))
          .first;
      final Text widget = tester.widget<Text>(title);
      expect(widget.maxLines, greaterThan(1));
      expect(widget.overflow, TextOverflow.ellipsis);
      expect(widget.softWrap, isTrue);
      expect(find.byType(OverflowText), findsNothing);

      final Rect before = tester.getRect(title);
      await tester.pump(const Duration(seconds: 1));
      expect(tester.getRect(title), before, reason: '文字不自动滚动');

      await disposeCalendarPage(tester);
    });

    testWidgets('calendarText_dayCardMaxTwoLines', (WidgetTester tester) async {
      await pumpCalendarPage(
        tester,
        repository: FakeCalendarRepository(<CalendarTask>[longTask()]),
        recorder: RecordingPageActions(),
        size: const Size(390, 844),
      );
      await openDay(tester, day);

      final Finder card = find.byKey(CalendarKeys.dayTaskItem('long'));
      final Finder title = find
          .descendant(of: card, matching: find.byType(Text))
          .first;
      final Text widget = tester.widget<Text>(title);
      expect(widget.maxLines, 2);
      expect(widget.overflow, TextOverflow.ellipsis);
      expect(
        find.descendant(of: card, matching: find.byType(OverflowText)),
        findsNothing,
      );
      final RenderParagraph paragraph = tester.renderObject<RenderParagraph>(
        title,
      );
      expect(paragraph.didExceedMaxLines, isTrue);

      await disposeCalendarPage(tester);
    });

    testWidgets('calendarText_fullTitleInSemanticsAndDetail', (
      WidgetTester tester,
    ) async {
      final RecordingPageActions recorder = RecordingPageActions();
      await pumpCalendarPage(
        tester,
        repository: FakeCalendarRepository(<CalendarTask>[longTask()]),
        recorder: recorder,
        size: const Size(390, 844),
      );
      final SemanticsHandle handle = tester.ensureSemantics();

      // 月条语义完整。
      final Finder bar = find.byKey(CalendarKeys.monthTaskBar('long', day));
      expect(tester.getSemantics(bar).label, contains(longTitle));

      await openWeek(tester, day);
      final Finder block = find.byKey(CalendarKeys.weekSegment('long', day));
      expect(tester.getSemantics(block).label, contains(longTitle));

      await tester.tap(find.byKey(CalendarKeys.weekDayHeader(day)));
      await settle(tester);
      final Finder card = find.byKey(CalendarKeys.dayTaskItem('long'));
      expect(tester.getSemantics(card).label, contains(longTitle));

      await tester.tap(card);
      await settle(tester);
      expect(recorder.openedTaskIds, <String>['long']);
      handle.dispose();

      await disposeCalendarPage(tester);
    });

    testWidgets('calendarText_noAutoScrollOrDragHint', (
      WidgetTester tester,
    ) async {
      await pumpCalendarPage(
        tester,
        repository: FakeCalendarRepository(<CalendarTask>[longTask()]),
        recorder: RecordingPageActions(),
        size: const Size(390, 844),
      );
      expect(find.byType(OverflowText), findsNothing);

      await openWeek(tester, day);
      expect(find.byType(OverflowText), findsNothing);
      for (final String hint in <String>['还能拖', '横向拖动', '左右拖动查看', '自动滚动']) {
        expect(find.textContaining(hint), findsNothing);
      }

      await tester.tap(find.byKey(CalendarKeys.weekDayHeader(day)));
      await settle(tester);
      expect(find.byType(OverflowText), findsNothing);

      await disposeCalendarPage(tester);
    });
  });

  group('文字起手的手势边界', () {
    testWidgets('calendarText_dragStaysStatic_andUsesPageThreshold', (
      WidgetTester tester,
    ) async {
      await pumpCalendarPage(
        tester,
        repository: FakeCalendarRepository(<CalendarTask>[longTask()]),
        recorder: RecordingPageActions(),
        size: const Size(390, 844),
      );
      final Finder bar = find.byKey(CalendarKeys.monthTaskBar('long', day));
      final Rect barRect = tester.getRect(bar);
      final Finder title = find
          .descendant(of: bar, matching: find.byType(Text))
          .first;
      final Rect textBefore = tester.getRect(title);
      final double titleOffsetInBar = textBefore.top - barRect.top;

      // 短纵向拖动：不翻月，但正文作为连续日历保留真实滚动落点；任务文字
      // 只随日历整体移动，不在自身坐标系里单独滚动。
      final TestGesture shortDrag = await tester.startGesture(
        Offset(barRect.left + 20, barRect.center.dy),
      );
      await shortDrag.moveBy(const Offset(0, -20));
      await shortDrag.up();
      await settle(tester);
      expect(find.text(AppDate.month(DateTime.utc(2026, 9))), findsOneWidget);
      final Rect barAfter = tester.getRect(bar);
      final Rect textAfter = tester.getRect(title);
      expect(barAfter.top, lessThan(barRect.top - 5));
      expect(textAfter.top - barAfter.top, closeTo(titleOffsetInBar, 0.01));

      // 继续向上滚动跨过月份边界：页眉更新，文字仍不在条内移动。
      await tester.drag(bar, const Offset(0, -800));
      await settle(tester);
      expect(find.text(AppDate.month(DateTime.utc(2026, 10))), findsOneWidget);

      await disposeCalendarPage(tester);
    });

    testWidgets('calendarText_doesNotConsumePageSwipe', (
      WidgetTester tester,
    ) async {
      await pumpCalendarPage(
        tester,
        repository: FakeCalendarRepository(<CalendarTask>[longTask()]),
        recorder: RecordingPageActions(),
        size: const Size(390, 844),
      );
      final SemanticsHandle handle = tester.ensureSemantics();

      // 月条上纵向拖动 → 由连续月历正文滚动跨月，任务文字不被单独拖动。
      await tester.drag(
        find.byKey(CalendarKeys.monthTaskBar('long', day)),
        const Offset(0, -800),
      );
      await settle(tester);
      expect(find.text(AppDate.month(DateTime.utc(2026, 10))), findsOneWidget);

      // 回到 9 月并进入周，周块上达到阈值 → 翻周。
      await tester.tap(find.byKey(CalendarKeys.backToCurrentMonth));
      await settle(tester);
      await openWeek(tester, day);
      final DateTime weekStart = CalendarDateMath.startOfWeek(day);
      await tester.drag(
        find.byKey(CalendarKeys.weekSegment('long', day)),
        const Offset(-80, 0),
      );
      await settle(tester);
      expect(
        find.byKey(
          CalendarKeys.weekDayHeader(CalendarDateMath.addDays(weekStart, 7)),
        ),
        findsOneWidget,
      );

      // 翻回原周并在日卡上达到阈值 → 翻日。
      await tester.drag(
        find.byKey(CalendarKeys.weekTimeScroll),
        const Offset(80, 0),
      );
      await settle(tester);
      await tester.tap(find.byKey(CalendarKeys.weekDayHeader(day)));
      await settle(tester);
      expect(find.byKey(CalendarKeys.dayTaskItem('long')), findsOneWidget);
      await tester.drag(
        find.byKey(CalendarKeys.dayTaskItem('long')),
        const Offset(-80, 0),
      );
      await settle(tester);
      expect(find.text(AppDate.day(DateTime.utc(2026, 9, 18))), findsOneWidget);
      handle.dispose();

      await disposeCalendarPage(tester);
    });

    testWidgets('periodFlip_taskTextShortDrag_andCrossAxisDrag_doNotFlip', (
      WidgetTester tester,
    ) async {
      await pumpCalendarPage(
        tester,
        repository: FakeCalendarRepository(<CalendarTask>[longTask()]),
        recorder: RecordingPageActions(),
        size: const Size(390, 844),
      );
      final Finder bar = find.byKey(CalendarKeys.monthTaskBar('long', day));
      final Rect rect = tester.getRect(bar);

      // 短纵向拖动。
      final TestGesture shortDrag = await tester.startGesture(rect.center);
      await shortDrag.moveBy(const Offset(0, -20));
      await shortDrag.up();
      await settle(tester);
      expect(find.text(AppDate.month(DateTime.utc(2026, 9))), findsOneWidget);

      // 横向拖动：月视图不再用左右滑动翻月。
      await tester.drag(bar, const Offset(160, 0));
      await settle(tester);
      expect(find.text(AppDate.month(DateTime.utc(2026, 9))), findsOneWidget);
      expect(find.byType(OverflowText), findsNothing);

      // 周块上的短横拖与纵向拖动同样不翻周。
      await openWeek(tester, day);
      final DateTime weekStart = CalendarDateMath.startOfWeek(day);
      final Finder block = find.byKey(CalendarKeys.weekSegment('long', day));
      final TestGesture weekShortDrag = await tester.startGesture(
        tester.getCenter(block),
      );
      await weekShortDrag.moveBy(const Offset(-20, 0));
      await weekShortDrag.up();
      await settle(tester);
      expect(find.byKey(CalendarKeys.weekDayHeader(weekStart)), findsOneWidget);

      await tester.drag(block, const Offset(0, 160));
      await settle(tester);
      expect(find.byKey(CalendarKeys.weekDayHeader(weekStart)), findsOneWidget);
      expect(find.byType(OverflowText), findsNothing);

      await disposeCalendarPage(tester);
    });
  });
}
