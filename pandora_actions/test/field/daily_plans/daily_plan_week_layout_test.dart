import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/field/features/daily_plans/daily_plan_models.dart';
import 'package:pandora_actions/field/features/daily_plans/daily_plan_week_layout.dart';

import 'support.dart';

DailyPlan _plan(
  int id,
  DateTime startWall,
  DateTime endWall, {
  String? content,
}) => DailyPlan(
  id: id,
  content: content ?? '事项 $id',
  startInstant: testBusinessTime.toInstant(startWall),
  endInstant: testBusinessTime.toInstant(endWall),
);

void main() {
  group('DailyPlanWeekLayout', () {
    test('同周跨月合并为一条连续段，不按月切分', () {
      final DailyPlanWeekBands bands = DailyPlanWeekLayout.weekBands(
        weekStart: DateTime.utc(2026, 11, 30),
        plans: <DailyPlan>[
          _plan(
            1,
            DateTime.utc(2026, 11, 29, 9),
            DateTime.utc(2026, 12, 2, 18),
          ),
        ],
        businessTime: testBusinessTime,
      );

      expect(bands.segments, hasLength(1));
      final DailyPlanSpanSegment segment = bands.segments.single;
      expect(segment.startColumn, 0);
      expect(segment.endColumn, 2);
      expect(segment.spanColumns, 3);
      expect(segment.firstVisibleDay, DateTime.utc(2026, 11, 30));
      expect(segment.lastVisibleDay, DateTime.utc(2026, 12, 2));
      expect(segment.continuesBefore, isTrue);
      expect(segment.continuesAfter, isFalse);
      expect(bands.hiddenCounts, isEmpty);
    });

    test('跨周在周边界分段且各段只覆盖本周', () {
      final DailyPlan plan = _plan(
        1,
        DateTime.utc(2026, 10, 30, 9),
        DateTime.utc(2026, 11, 3, 18),
      );

      final DailyPlanWeekBands firstWeek = DailyPlanWeekLayout.weekBands(
        weekStart: DateTime.utc(2026, 10, 26),
        plans: <DailyPlan>[plan],
        businessTime: testBusinessTime,
      );
      final DailyPlanWeekBands secondWeek = DailyPlanWeekLayout.weekBands(
        weekStart: DateTime.utc(2026, 11, 2),
        plans: <DailyPlan>[plan],
        businessTime: testBusinessTime,
      );

      expect(firstWeek.segments, hasLength(1));
      expect(firstWeek.segments.single.startColumn, 4);
      expect(firstWeek.segments.single.endColumn, 6);
      expect(
        firstWeek.segments.single.firstVisibleDay,
        DateTime.utc(2026, 10, 30),
      );
      expect(
        firstWeek.segments.single.lastVisibleDay,
        DateTime.utc(2026, 11, 1),
      );
      expect(firstWeek.segments.single.continuesAfter, isTrue);
      expect(firstWeek.segments.single.continuesBefore, isFalse);

      expect(secondWeek.segments, hasLength(1));
      expect(secondWeek.segments.single.startColumn, 0);
      expect(secondWeek.segments.single.endColumn, 1);
      expect(
        secondWeek.segments.single.firstVisibleDay,
        DateTime.utc(2026, 11, 2),
      );
      expect(
        secondWeek.segments.single.lastVisibleDay,
        DateTime.utc(2026, 11, 3),
      );
      expect(secondWeek.segments.single.continuesBefore, isTrue);
      expect(secondWeek.segments.single.continuesAfter, isFalse);
    });

    test('周日至下周二跨周分段且周内跨月连续', () {
      final DailyPlan plan = _plan(
        1,
        DateTime.utc(2026, 11, 29, 9),
        DateTime.utc(2026, 12, 1, 18),
      );

      final DailyPlanWeekBands firstWeek = DailyPlanWeekLayout.weekBands(
        weekStart: DateTime.utc(2026, 11, 23),
        plans: <DailyPlan>[plan],
        businessTime: testBusinessTime,
      );
      final DailyPlanWeekBands secondWeek = DailyPlanWeekLayout.weekBands(
        weekStart: DateTime.utc(2026, 11, 30),
        plans: <DailyPlan>[plan],
        businessTime: testBusinessTime,
      );

      expect(firstWeek.segments.single.startColumn, 6);
      expect(firstWeek.segments.single.endColumn, 6);
      expect(
        firstWeek.segments.single.firstVisibleDay,
        DateTime.utc(2026, 11, 29),
      );
      expect(firstWeek.segments.single.continuesAfter, isTrue);

      expect(secondWeek.segments, hasLength(1));
      expect(secondWeek.segments.single.startColumn, 0);
      expect(secondWeek.segments.single.endColumn, 1);
      expect(
        secondWeek.segments.single.firstVisibleDay,
        DateTime.utc(2026, 11, 30),
      );
      expect(
        secondWeek.segments.single.lastVisibleDay,
        DateTime.utc(2026, 12, 1),
      );
      expect(secondWeek.segments.single.continuesBefore, isTrue);
      expect(secondWeek.segments.single.continuesAfter, isFalse);
    });

    test('每日前两条与隐藏计数准确，相交段分配到不同轨道', () {
      final DailyPlanWeekBands bands = DailyPlanWeekLayout.weekBands(
        weekStart: DateTime.utc(2026, 11, 2),
        plans: <DailyPlan>[
          _plan(1, DateTime.utc(2026, 11, 2, 9), DateTime.utc(2026, 11, 4, 18)),
          _plan(2, DateTime.utc(2026, 11, 3, 8), DateTime.utc(2026, 11, 4, 18)),
          _plan(
            3,
            DateTime.utc(2026, 11, 3, 10),
            DateTime.utc(2026, 11, 3, 18),
          ),
          _plan(
            4,
            DateTime.utc(2026, 11, 3, 11),
            DateTime.utc(2026, 11, 3, 18),
          ),
        ],
        businessTime: testBusinessTime,
      );

      expect(bands.hiddenCounts[DateTime.utc(2026, 11, 3)], 2);
      expect(bands.segments.map((DailyPlanSpanSegment s) => s.plan.id), <int>[
        1,
        2,
      ]);
      final Map<int, DailyPlanSpanSegment> byId = <int, DailyPlanSpanSegment>{
        for (final DailyPlanSpanSegment segment in bands.segments)
          segment.plan.id: segment,
      };
      expect(byId[1]!.lane, isNot(byId[2]!.lane));
      expect(byId[1]!.startColumn, 0);
      expect(byId[1]!.endColumn, 2);
      expect(byId[2]!.startColumn, 1);
      expect(byId[2]!.endColumn, 2);
      expect(bands.laneCount, 2);
    });

    test('起始日被前两条占满时从首个可见日开始且不覆盖隐藏日', () {
      final DailyPlanWeekBands bands = DailyPlanWeekLayout.weekBands(
        weekStart: DateTime.utc(2026, 11, 2),
        plans: <DailyPlan>[
          _plan(1, DateTime.utc(2026, 11, 3, 9), DateTime.utc(2026, 11, 5, 18)),
          _plan(2, DateTime.utc(2026, 11, 2, 8), DateTime.utc(2026, 11, 3, 18)),
          _plan(3, DateTime.utc(2026, 11, 2, 9), DateTime.utc(2026, 11, 3, 18)),
        ],
        businessTime: testBusinessTime,
      );

      final DailyPlanSpanSegment segment = bands.segments.singleWhere(
        (DailyPlanSpanSegment value) => value.plan.id == 1,
      );
      expect(segment.startColumn, 2);
      expect(segment.endColumn, 3);
      expect(segment.spanColumns, 2);
      expect(segment.firstVisibleDay, DateTime.utc(2026, 11, 4));
      expect(segment.lastVisibleDay, DateTime.utc(2026, 11, 5));
      expect(segment.startColumn <= 1 && segment.endColumn >= 1, isFalse);
      expect(bands.hiddenCounts[DateTime.utc(2026, 11, 3)], 1);
    });

    test('同一开始时刻按 id 排序后决定每日前两条', () {
      final DailyPlanWeekBands bands = DailyPlanWeekLayout.weekBands(
        weekStart: DateTime.utc(2026, 11, 2),
        plans: <DailyPlan>[
          _plan(9, DateTime.utc(2026, 11, 3, 9), DateTime.utc(2026, 11, 3, 18)),
          _plan(1, DateTime.utc(2026, 11, 3, 9), DateTime.utc(2026, 11, 3, 18)),
          _plan(5, DateTime.utc(2026, 11, 3, 9), DateTime.utc(2026, 11, 3, 18)),
        ],
        businessTime: testBusinessTime,
        maxVisiblePerDay: 1,
      );

      expect(bands.segments.single.plan.id, 1);
      expect(bands.hiddenCounts[DateTime.utc(2026, 11, 3)], 2);
    });
  });
}
