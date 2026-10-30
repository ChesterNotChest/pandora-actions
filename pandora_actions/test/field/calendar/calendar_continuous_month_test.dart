import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/field/features/calendar/calendar_clock.dart';
import 'package:pandora_actions/field/features/calendar/calendar_controller.dart';
import 'package:pandora_actions/field/features/calendar/calendar_layout.dart';
import 'package:pandora_actions/field/features/calendar/calendar_metrics.dart';
import 'package:pandora_actions/field/features/calendar/calendar_models.dart';
import 'package:pandora_actions/field/features/calendar/calendar_month_view.dart';

import 'calendar_test_support.dart';

void main() {
  group('连续月视图 · 跨边界任务', () {
    testWidgets('跨月任务在月份边界与月中使用同一任务条，不断裂', (WidgetTester tester) async {
      final DateTime crossStart = DateTime.utc(2026, 8, 31);
      final DateTime midMonthDay = DateTime.utc(2026, 9, 7);
      await pumpCalendarPage(
        tester,
        repository: FakeCalendarRepository(<CalendarTask>[
          calendarTask(
            'cross-month',
            '跨月任务',
            crossStart,
            end: DateTime.utc(2026, 9, 2),
          ),
          calendarTask(
            'mid-month',
            '月中任务',
            midMonthDay,
            end: DateTime.utc(2026, 9, 9),
          ),
        ]),
        businessToday: DateTime.utc(2026, 8, 15),
        size: const Size(390, 844),
        textScale: 1.3,
      );

      // 滚到 8 月末/9 月初所在周，让边界行与月中行同时布局。
      await tester.drag(
        find.byKey(CalendarKeys.monthGrid),
        const Offset(0, -400),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      final Finder crossBar = find.byKey(
        CalendarKeys.monthTaskBar('cross-month', crossStart),
      );
      final Finder midBar = find.byKey(
        CalendarKeys.monthTaskBar('mid-month', midMonthDay),
      );
      expect(crossBar, findsOneWidget);
      expect(midBar, findsOneWidget);
      expect(
        find.byKey(
          CalendarKeys.monthTaskBar('cross-month', DateTime.utc(2026, 9, 1)),
        ),
        findsNothing,
        reason: '同周跨月任务不得按天拆分或重复绘制',
      );
      expect(
        tester.getSize(crossBar).height,
        closeTo(tester.getSize(midBar).height, 0.01),
        reason: '跨月条与月中条必须使用同一几何高度',
      );
      expect(find.text('跨月任务'), findsOneWidget);
      expect(find.text('月中任务'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await disposeCalendarPage(tester);
    });

    testWidgets('跨年任务在 12 月与次年 1 月的真实周上连续显示', (WidgetTester tester) async {
      final DateTime start = DateTime.utc(2026, 12, 28);
      await pumpCalendarPage(
        tester,
        repository: FakeCalendarRepository(<CalendarTask>[
          calendarTask(
            'cross-year',
            '跨年任务',
            start,
            end: DateTime.utc(2027, 1, 3),
          ),
        ]),
        businessToday: DateTime.utc(2026, 12, 15),
        size: const Size(390, 844),
      );
      await tester.drag(
        find.byKey(CalendarKeys.monthGrid),
        const Offset(0, -420),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      final Finder bar = find.byKey(
        CalendarKeys.monthTaskBar('cross-year', start),
      );
      expect(bar, findsOneWidget);
      final double cellWidth = tester
          .getSize(find.byKey(CalendarKeys.dayCell(start)))
          .width;
      expect(
        tester.getSize(bar).width,
        greaterThan(cellWidth * 6),
        reason: '12.28—01.03 覆盖整周七列，跨年不得断条',
      );
      expect(tester.takeException(), isNull);
      await disposeCalendarPage(tester);
    });

    testWidgets('闰年 2 月末到 3 月的任务覆盖 2 月 29 日且连续', (WidgetTester tester) async {
      final DateTime start = DateTime.utc(2028, 2, 28);
      await pumpCalendarPage(
        tester,
        repository: FakeCalendarRepository(<CalendarTask>[
          calendarTask('leap', '闰日任务', start, end: DateTime.utc(2028, 3, 2)),
        ]),
        businessToday: DateTime.utc(2028, 2, 15),
        size: const Size(390, 844),
      );
      await tester.drag(
        find.byKey(CalendarKeys.monthGrid),
        const Offset(0, -300),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      expect(
        find.byKey(CalendarKeys.dayCell(DateTime.utc(2028, 2, 29))),
        findsOneWidget,
      );
      final Finder bar = find.byKey(CalendarKeys.monthTaskBar('leap', start));
      expect(bar, findsOneWidget);
      final double cellWidth = tester
          .getSize(find.byKey(CalendarKeys.dayCell(start)))
          .width;
      expect(
        tester.getSize(bar).width,
        greaterThan(cellWidth * 3.5),
        reason: '02.28—03.02 连续覆盖四列，包含闰日',
      );
      expect(tester.takeException(), isNull);
      await disposeCalendarPage(tester);
    });
  });

  test('控制器按可见范围预取相邻月份，并合并跨月任务', () async {
    final FakeCalendarRepository repository = FakeCalendarRepository(
      <CalendarTask>[
        calendarTask(
          'cross',
          '跨月任务',
          DateTime.utc(2026, 9, 28),
          end: DateTime.utc(2026, 10, 4),
        ),
      ],
    );
    final CalendarController controller = CalendarController(
      repository: repository,
      clock: CalendarClock(now: () => DateTime.utc(2026, 9, 15, 4)),
    );
    addTearDown(controller.dispose);

    await controller.ensureLoaded();
    controller.ensureContinuousRange(
      DateTime.utc(2026, 9, 1),
      DateTime.utc(2026, 9, 30),
    );
    for (int index = 0; index < 12; index++) {
      await pumpEventQueue();
    }

    expect(
      repository.queries.any(
        (CalendarQuery query) => query.start == DateTime.utc(2026, 7, 27),
      ),
      isTrue,
      reason: '可见月份之前应有预取',
    );
    expect(
      repository.queries.any(
        (CalendarQuery query) => query.start == DateTime.utc(2026, 10, 26),
      ),
      isTrue,
      reason: '可见月份之后应有预取',
    );
    expect(
      controller.continuousTasks.map((CalendarTask task) => task.id),
      contains('cross'),
    );
    final MonthWeekBands bands = controller.continuousWeekBands(
      DateTime.utc(2026, 9, 28),
    );
    expect(
      bands.segments.any(
        (MonthBandSegment segment) =>
            segment.task.id == 'cross' &&
            segment.firstVisibleDay == DateTime.utc(2026, 9, 28),
      ),
      isTrue,
      reason: '跨月任务应落在真实周序列上',
    );
  });

  testWidgets('内容区下拉只滚动月历；固定星期表头下拉仍可刷新', (WidgetTester tester) async {
    final FakeCalendarRepository repository = FakeCalendarRepository();
    await pumpCalendarPage(
      tester,
      repository: repository,
      size: const Size(390, 844),
    );
    final int callsBefore = repository.calls;

    // 从日期内容区向下拖：只浏览更早日期，不抢成刷新。
    await tester.drag(find.byKey(CalendarKeys.monthGrid), const Offset(0, 120));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(repository.calls, callsBefore);

    // 固定星期表头不属于纵向滚动区，保留既有下拉刷新入口。
    await tester.drag(find.byType(CalendarWeekdayHeader), const Offset(0, 220));
    await tester.pump();
    await tester.pump();
    expect(repository.calls, greaterThan(callsBefore));
    expect(tester.takeException(), isNull);
    await disposeCalendarPage(tester);
  });

  testWidgets('连续月视图提供上下辅助技术滚动动作', (WidgetTester tester) async {
    await pumpCalendarPage(
      tester,
      repository: FakeCalendarRepository(),
      size: const Size(390, 844),
    );
    final SemanticsHandle handle = tester.ensureSemantics();
    final SemanticsNode node = tester.getSemantics(
      find.byKey(CalendarKeys.monthGrid),
    );
    final SemanticsData data = node.getSemanticsData();
    expect(data.hasAction(SemanticsAction.scrollUp), isTrue);
    expect(data.hasAction(SemanticsAction.scrollDown), isTrue);
    handle.dispose();
    await disposeCalendarPage(tester);
  });
}
