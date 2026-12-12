import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/ui/load_coordinator.dart';
import 'package:pandora_actions/field/features/calendar/calendar_continuous_month_view.dart';
import 'package:pandora_actions/field/features/calendar/calendar_controller.dart';
import 'package:pandora_actions/field/features/calendar/calendar_metrics.dart';
import 'package:pandora_actions/field/features/calendar/calendar_models.dart';
import 'package:pandora_actions/field/features/calendar/calendar_month_view.dart';

import 'calendar_test_support.dart';

void main() {
  test('跨月周与月中周的重叠任务使用相同条数及隐藏数量', () async {
    final boundary = DateTime.utc(2026, 8, 31);
    final middle = DateTime.utc(2026, 9, 7);
    final repository = FakeCalendarRepository([
      for (var i = 0; i < 4; i++) ...[
        calendarTask('b$i', '边界$i', boundary, end: DateTime.utc(2026, 9, 2)),
        calendarTask('m$i', '月中$i', middle, end: DateTime.utc(2026, 9, 9)),
      ],
    ]);
    final controller = CalendarController(
      repository: repository,
      clock: fixedClock(boundary),
    );
    addTearDown(controller.dispose);
    controller.ensureContinuousRange(boundary, DateTime.utc(2026, 9, 13));
    for (var i = 0; i < 20; i++) {
      await pumpEventQueue();
    }
    final cross = controller.continuousWeekBands(boundary);
    final sameMonth = controller.continuousWeekBands(middle);
    expect(cross.segments.length, 3);
    expect(sameMonth.segments.length, 3);
    expect(cross.hiddenCounts[boundary], 1);
    expect(sameMonth.hiddenCounts[middle], 1);
    expect(
      cross.segments.map((s) => [s.startColumn, s.endColumn, s.lane]).toList(),
      sameMonth.segments
          .map((s) => [s.startColumn, s.endColumn, s.lane])
          .toList(),
    );
  });

  test('不同月份的本地世代号不影响跨月份请求的新旧顺序', () async {
    final coordinator = LoadCoordinator();
    const olderKey = 'calendar:month:2026.01.26..2026.03.01';
    const newerKey = 'calendar:month:2025.12.29..2026.02.01';
    final older = CalendarRangeData(
      tasks: [calendarTask('same', '旧数据', DateTime.utc(2026, 1, 30))],
      requestOrder: 10,
    );
    final newer = CalendarRangeData(
      tasks: [calendarTask('same', '新数据', DateTime.utc(2026, 1, 30))],
      requestOrder: 11,
    );
    for (var i = 0; i < 3; i++) {
      await coordinator.read(
        LoadRequest(key: olderKey, load: () async => older),
      );
    }
    await coordinator.read(LoadRequest(key: newerKey, load: () async => newer));
    final controller = CalendarController(
      repository: FakeCalendarRepository(),
      clock: fixedClock(DateTime.utc(2026, 1, 15)),
      coordinator: coordinator,
    );
    addTearDown(controller.dispose);
    controller.ensureContinuousRange(
      DateTime.utc(2026, 1, 1),
      DateTime.utc(2026, 2, 28),
    );
    expect(controller.continuousTasks.single.title, '新数据');
  });

  test('相邻月份中较早发起的迟到请求不能覆盖新任务', () async {
    final repository = _OverlappingRangeRepository();
    final controller = CalendarController(
      repository: repository,
      clock: fixedClock(DateTime.utc(2026, 1, 15)),
    );
    addTearDown(controller.dispose);
    controller.ensureContinuousRange(
      DateTime.utc(2026, 1, 1),
      DateTime.utc(2026, 2, 28),
    );
    for (var i = 0; i < 10; i++) {
      await pumpEventQueue();
    }
    expect(repository.januaryReads, 1);
    final refreshing = controller.refresh();
    for (var i = 0; i < 10; i++) {
      await pumpEventQueue();
    }
    expect(repository.januaryReads, greaterThanOrEqualTo(2));
    repository.februaryGate.complete();
    await refreshing;
    expect(controller.continuousTasks.single.title, '刷新后');
  });

  testWidgets('靠近两端时可用滚动范围继续增长，不受初始周数限制', (tester) async {
    await pumpCalendarPage(
      tester,
      repository: FakeCalendarRepository(),
      businessToday: DateTime.utc(2026, 8, 15),
      size: const Size(390, 640),
    );
    final scrollable = tester.state<ScrollableState>(
      find.descendant(
        of: find.byKey(CalendarKeys.monthGrid),
        matching: find.byType(Scrollable),
      ),
    );
    final beforeMax = scrollable.position.maxScrollExtent;
    scrollable.position.jumpTo(beforeMax - 1);
    await tester.pump();
    await tester.pump();
    expect(scrollable.position.maxScrollExtent, greaterThan(beforeMax));
    final beforeMin = scrollable.position.minScrollExtent;
    scrollable.position.jumpTo(beforeMin + 1);
    await tester.pump();
    await tester.pump();
    expect(scrollable.position.minScrollExtent, lessThan(beforeMin));
    expect(tester.takeException(), isNull);
    await disposeCalendarPage(tester);
  });

  testWidgets('窗口末尾只露出一部分的周仍计入可见数据范围', (tester) async {
    final today = DateTime.utc(2026, 8, 15);
    final controller = CalendarController(
      repository: FakeCalendarRepository(),
      clock: fixedClock(today),
    );
    addTearDown(controller.dispose);
    DateTime? reportedLastDay;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            height: 400,
            child: CalendarContinuousMonthView(
              anchorMonth: today,
              visibleMonth: today,
              today: today,
              selectedDay: today,
              weekBands: controller.continuousWeekBands,
              phase: CalendarPagePhase.ready,
              failure: null,
              truncated: false,
              onOpenWeek: (_) {},
              onVisibleMonthChanged: (_) {},
              onVisibleRangeChanged: (_, end) => reportedLastDay = end,
              onRetry: () {},
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.drag(find.byKey(CalendarKeys.monthGrid), const Offset(0, -47));
    await tester.pump(const Duration(milliseconds: 300));
    final viewport = tester.getRect(find.byKey(CalendarKeys.monthGrid));
    final visibleWeeks =
        find
            .byType(CalendarMonthWeekRow)
            .evaluate()
            .where((element) {
              final row = element.widget as CalendarMonthWeekRow;
              final rect = tester.getRect(find.byWidget(row));
              return rect.top < viewport.bottom && rect.bottom > viewport.top;
            })
            .map(
              (element) => (element.widget as CalendarMonthWeekRow).days.last,
            )
            .toList()
          ..sort();
    expect(visibleWeeks, isNotEmpty);
    expect(reportedLastDay, isNotNull);
    expect(
      reportedLastDay!.isBefore(visibleWeeks.last),
      isFalse,
      reason: '仅露出底部的一周也应提前读取，避免滚动时空白',
    );
    await tester.pumpWidget(const SizedBox.shrink());
  });

  test('跨多年移动窗口并反向返回时，迟到的旧窗口不会污染当前任务', () async {
    final oldDay = DateTime.utc(2026, 1, 15);
    final newDay = DateTime.utc(2028, 2, 15);
    final repository = FakeCalendarRepository([
      calendarTask('old', '旧窗口任务', oldDay),
      calendarTask('new', '新窗口任务', newDay),
    ]);
    final oldRequests = Completer<void>();
    repository.gate = oldRequests;
    final controller = CalendarController(
      repository: repository,
      clock: fixedClock(oldDay),
    );
    addTearDown(controller.dispose);
    controller.ensureContinuousRange(oldDay, oldDay);
    await pumpEventQueue();
    repository.gate = null;
    controller.ensureContinuousRange(newDay, newDay);
    oldRequests.complete();
    for (var i = 0; i < 20; i++) {
      await pumpEventQueue();
    }
    expect(controller.continuousTasks.map((task) => task.id), contains('new'));
    expect(
      controller.continuousTasks.map((task) => task.id),
      isNot(contains('old')),
    );

    controller.ensureContinuousRange(oldDay, oldDay);
    for (var i = 0; i < 20; i++) {
      await pumpEventQueue();
    }
    expect(controller.continuousTasks.map((task) => task.id), contains('old'));
    expect(
      controller.continuousTasks.map((task) => task.id),
      isNot(contains('new')),
    );
  });

  testWidgets('连续滑过一年后反向滑回，不存在月份边界卡点', (tester) async {
    final repository = FakeCalendarRepository();
    await pumpCalendarPage(
      tester,
      repository: repository,
      businessToday: DateTime.utc(2026, 1, 15),
      size: const Size(390, 640),
      textScale: 1.3,
    );
    final body = find.byKey(const Key('calendar-period-swipe'));
    for (var i = 0; i < 42; i++) {
      await tester.drag(body, const Offset(0, -220));
      await tester.pump(const Duration(milliseconds: 200));
    }
    expect(
      repository.queries.any(
        (query) => query.end.isAfter(DateTime.utc(2027, 1, 31)),
      ),
      isTrue,
      reason: '连续滑动应跨过一年，而不是停在某个月末',
    );
    for (var i = 0; i < 42; i++) {
      await tester.drag(body, const Offset(0, 220));
      await tester.pump(const Duration(milliseconds: 200));
    }
    expect(
      find.byKey(CalendarKeys.dayCell(DateTime.utc(2026, 1, 15))),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
    await disposeCalendarPage(tester);
  });

  for (final double width in <double>[360, 390]) {
    for (final double direction in <double>[-1, 1]) {
      testWidgets('$width 小屏大字号连续滚动穿过六周月份：方向 $direction', (tester) async {
        final repository = FakeCalendarRepository();
        await pumpCalendarPage(
          tester,
          repository: repository,
          businessToday: DateTime.utc(2026, 8, 15),
          size: Size(width, 640),
          textScale: 1.3,
        );

        final body = find.byKey(const Key('calendar-period-swipe'));
        final queryCountBefore = repository.queries.length;
        for (var i = 0; i < 8; i++) {
          await tester.drag(body, Offset(0, direction * 220));
          await tester.pump(const Duration(milliseconds: 500));
        }
        expect(repository.queries.length, greaterThan(queryCountBefore));
        expect(
          repository.queries.any(
            (query) => direction < 0
                ? query.end.isAfter(DateTime.utc(2026, 9, 30))
                : query.start.isBefore(DateTime.utc(2026, 7, 1)),
          ),
          isTrue,
          reason: '连续拖动必须跨过月份边界，不应停在当前月的内部滚动末端',
        );
        expect(tester.takeException(), isNull);
        await disposeCalendarPage(tester);
      });
    }
  }

  testWidgets('短距离拖动释放后停在当前位置而不是按月吸附', (tester) async {
    await pumpCalendarPage(
      tester,
      repository: FakeCalendarRepository(),
      businessToday: DateTime.utc(2026, 8, 15),
      size: const Size(390, 844),
    );
    final day = find.byKey(CalendarKeys.dayCell(DateTime.utc(2026, 8, 15)));
    final before = tester.getTopLeft(day).dy;
    final gesture = await tester.startGesture(tester.getCenter(day));
    await gesture.moveBy(
      const Offset(0, -30),
      timeStamp: const Duration(milliseconds: 500),
    );
    await gesture.up(timeStamp: const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    final after = tester.getTopLeft(day).dy;
    expect(after, lessThan(before - 5), reason: '拖动后必须保留中间滚动位置');
    expect(after, greaterThan(before - 80), reason: '不能吸附到其他月份');
    expect(tester.takeException(), isNull);
    await disposeCalendarPage(tester);
  });
}

class _OverlappingRangeRepository extends FakeCalendarRepository {
  final Completer<void> februaryGate = Completer<void>();
  int januaryReads = 0;

  @override
  Future<CalendarTaskPage> readTasks(
    CalendarQuery query, {
    bool conditional = false,
  }) async {
    if (query.start == DateTime.utc(2025, 12, 29)) {
      januaryReads++;
      return CalendarTaskPage(
        tasks: [
          calendarTask(
            'same',
            januaryReads == 1 ? '旧数据' : '刷新后',
            DateTime.utc(2026, 1, 30),
            end: DateTime.utc(2026, 2, 2),
          ),
        ],
        hasMore: false,
      );
    }
    if (query.start == DateTime.utc(2026, 1, 26)) {
      await februaryGate.future;
      return CalendarTaskPage(
        tasks: [
          calendarTask(
            'same',
            '迟到旧数据',
            DateTime.utc(2026, 1, 30),
            end: DateTime.utc(2026, 2, 2),
          ),
        ],
        hasMore: false,
      );
    }
    return const CalendarTaskPage(tasks: [], hasMore: false);
  }
}
