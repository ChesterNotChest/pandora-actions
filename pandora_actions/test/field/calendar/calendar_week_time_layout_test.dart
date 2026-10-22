import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/ui/task_status.dart';
import 'package:pandora_actions/field/features/calendar/calendar_models.dart';
import 'package:pandora_actions/field/features/calendar/calendar_week_time_layout.dart';

import 'calendar_test_support.dart';

void main() {
  // 2026-09-14 是周一。
  final DateTime monday = DateTime.utc(2026, 9, 14);
  DateTime day(int offset) => DateTime.utc(2026, 9, 14 + offset);
  DateTime at(int dayOffset, int hour, [int minute = 0]) =>
      DateTime.utc(2026, 9, 14 + dayOffset, hour, minute);

  WeekTimeLayout layoutFor(
    Iterable<CalendarTask> tasks, {
    double minVisibleMinutes = 0,
  }) => CalendarWeekTimeLayout.compute(
    weekStart: monday,
    tasks: tasks,
    minVisibleMinutes: minVisibleMinutes,
  );

  group('按业务墙钟逐日切段', () {
    test('weekGrid_positionsByBusinessMinute', () {
      final WeekTimeLayout layout = layoutFor(<CalendarTask>[
        calendarTask('a', '上午评审', at(3, 9, 15), end: at(3, 10, 45)),
      ]);

      final WeekTimeSegment segment = layout.segments.single;
      expect(segment.dayIndex, 3);
      expect(segment.day, day(3));
      expect(segment.startMinute, 9 * 60 + 15);
      expect(segment.endMinute, 10 * 60 + 45);
      expect(segment.visualStartMinute, segment.startMinute);
      expect(segment.visualEndMinute, segment.endMinute);
      expect(segment.durationMinutes, 90);
      expect(segment.zeroDuration, isFalse);
      expect(segment.laneCount, 1);
      expect(layout.initialScrollMinute, 7 * 60);
    });

    test('weekGrid_splitsLateNightSegment', () {
      final WeekTimeLayout layout = layoutFor(<CalendarTask>[
        calendarTask('night', '深夜任务', at(0, 23, 30), end: at(1, 0, 15)),
      ]);

      expect(layout.segments, hasLength(2));
      final List<WeekTimeSegment> first = layout.segmentsForDay(0);
      final List<WeekTimeSegment> second = layout.segmentsForDay(1);
      expect(first.single.startMinute, 23 * 60 + 30);
      expect(first.single.endMinute, 24 * 60);
      expect(second.single.startMinute, 0);
      expect(second.single.endMinute, 15);
      expect(first.single.continuesBefore, isFalse);
      expect(second.single.continuesAfter, isFalse);
    });

    test('weekGrid_splitsCrossDayAtBusinessMidnight', () {
      final WeekTimeLayout layout = layoutFor(<CalendarTask>[
        calendarTask('cross', '跨日任务', at(0, 20), end: at(1, 9, 30)),
      ]);

      expect(layout.segments, hasLength(2));
      final WeekTimeSegment mondaySegment = layout.segmentOf('cross', day(0))!;
      final WeekTimeSegment tuesdaySegment = layout.segmentOf('cross', day(1))!;
      expect(mondaySegment.startMinute, 20 * 60);
      expect(mondaySegment.endMinute, 24 * 60);
      expect(tuesdaySegment.startMinute, 0);
      expect(tuesdaySegment.endMinute, 9 * 60 + 30);
      expect(mondaySegment.task, same(tuesdaySegment.task));
    });

    test('weekGrid_clipsToWeekAndMarksContinuation', () {
      final WeekTimeLayout layout = layoutFor(<CalendarTask>[
        calendarTask(
          'before',
          '周前开始',
          DateTime.utc(2026, 9, 11, 20),
          end: at(2, 9, 30),
        ),
        calendarTask(
          'after',
          '周后结束',
          at(5, 20),
          end: DateTime.utc(2026, 9, 21, 2),
        ),
        calendarTask(
          'whole',
          '整周以上',
          DateTime.utc(2026, 9, 7),
          end: DateTime.utc(2026, 9, 23),
        ),
      ]);

      // 周前开始、周一与周二完整覆盖：连续两日合并到顶部全天区；
      // 周三不足整日，留在下方时间轴并从 00:00 裁剪。
      final WeekAllDaySegment beforeRun = layout.allDaySegments.firstWhere(
        (WeekAllDaySegment segment) => segment.task.id == 'before',
      );
      expect(beforeRun.startDayIndex, 0);
      expect(beforeRun.endDayIndex, 2);
      expect(beforeRun.dayCount, 2);
      expect(beforeRun.continuesBefore, isTrue);
      expect(layout.segmentOf('before', day(0)), isNull);
      expect(layout.segmentOf('before', day(1)), isNull);
      final WeekTimeSegment beforeWednesday = layout.segmentOf(
        'before',
        day(2),
      )!;
      expect(beforeWednesday.startMinute, 0);
      expect(beforeWednesday.endMinute, 9 * 60 + 30);

      // 周六晚到周日结束：周六只进入下方时间轴，周日整日进入全天区。
      final WeekTimeSegment afterSaturday = layout.segmentOf('after', day(5))!;
      expect(afterSaturday.startMinute, 20 * 60);
      expect(afterSaturday.endMinute, 24 * 60);
      final WeekAllDaySegment afterRun = layout.allDaySegments.firstWhere(
        (WeekAllDaySegment segment) => segment.task.id == 'after',
      );
      expect(afterRun.startDayIndex, 6);
      expect(afterRun.endDayIndex, 7);
      expect(afterRun.continuesAfter, isTrue);
      expect(
        layout.segmentOf('after', DateTime.utc(2026, 9, 21)),
        isNull,
        reason: '不得延长到不存在的下一周日期列',
      );

      final WeekAllDaySegment whole = layout.allDaySegments.singleWhere(
        (WeekAllDaySegment segment) => segment.task.id == 'whole',
      );
      expect(whole.startDayIndex, 0);
      expect(whole.endDayIndex, 7);
      expect(whole.continuesBefore, isTrue);
      expect(whole.continuesAfter, isTrue);
      expect(
        layout.segments.any(
          (WeekTimeSegment segment) => segment.task.id == 'whole',
        ),
        isFalse,
        reason: '整周完整覆盖只进入顶部全天区，不重复进入下方泳道',
      );
    });

    test('weekGrid_allDay_partialAndFullDaysAreMutuallyExclusive', () {
      // 周一 15:00 → 周四 11:00：周一/周四不足整日，周二/周三完整覆盖。
      final WeekTimeLayout layout = layoutFor(<CalendarTask>[
        calendarTask('long', '跨天任务', at(0, 15), end: at(3, 11)),
      ]);

      final WeekTimeSegment monday = layout.segmentOf('long', day(0))!;
      expect(monday.startMinute, 15 * 60);
      expect(monday.endMinute, 24 * 60);
      final WeekTimeSegment thursday = layout.segmentOf('long', day(3))!;
      expect(thursday.startMinute, 0);
      expect(thursday.endMinute, 11 * 60);
      expect(layout.segmentOf('long', day(1)), isNull);
      expect(layout.segmentOf('long', day(2)), isNull);

      final WeekAllDaySegment run = layout.allDaySegments.single;
      expect(run.startDayIndex, 1);
      expect(run.endDayIndex, 3);
      expect(run.dayCount, 2);
      expect(run.startDay, day(1));
      expect(run.endDayExclusive, day(3));

      for (int index = 0; index < 7; index++) {
        final bool inTimeline = layout.segmentsForDay(index).isNotEmpty;
        final bool inAllDay = layout.allDaySegments.any(
          (WeekAllDaySegment segment) =>
              index >= segment.startDayIndex && index < segment.endDayIndex,
        );
        expect(
          inTimeline && inAllDay,
          isFalse,
          reason: '第 $index 天不能同时进入全天区和下方泳道',
        );
      }
    });

    test('weekGrid_allDay_connectsConsecutiveDaysIntoOneBar', () {
      final WeekTimeLayout layout = layoutFor(<CalendarTask>[
        calendarTask('long', '跨天任务', at(0, 15), end: at(3, 11)),
      ]);

      expect(layout.allDaySegments, hasLength(1));
      expect(layout.allDaySegments.single.dayCount, 2);
      expect(layout.allDayLaneCount, 1);
    });

    test('weekGrid_allDay_ignoredByInitialScroll', () {
      final WeekTimeLayout allDayOnly = layoutFor(<CalendarTask>[
        calendarTask('full', '整日', at(2, 0), end: at(3, 0)),
      ]);
      expect(allDayOnly.segments, isEmpty);
      expect(allDayOnly.allDaySegments, hasLength(1));
      expect(allDayOnly.initialScrollMinute, 7 * 60);

      final WeekTimeLayout withEarlyBoundary = layoutFor(<CalendarTask>[
        calendarTask('full', '整日', at(2, 0), end: at(3, 0)),
        calendarTask('early', '边界早班', at(4, 5, 30), end: at(4, 6, 30)),
      ]);
      expect(withEarlyBoundary.initialScrollMinute, 5 * 60);
    });

    test('weekGrid_allDay_overlappingRunsUseSeparateRows', () {
      final WeekTimeLayout layout = layoutFor(<CalendarTask>[
        calendarTask('a', '全天甲', at(2, 0), end: at(4, 0)),
        calendarTask('b', '全天乙', at(3, 0), end: at(5, 0)),
        calendarTask('c', '相邻丙', at(4, 0), end: at(6, 0)),
      ]);

      final Map<String, WeekAllDaySegment> byId = <String, WeekAllDaySegment>{
        for (final WeekAllDaySegment segment in layout.allDaySegments)
          segment.task.id: segment,
      };
      expect(byId['a']!.lane, 0);
      expect(byId['b']!.lane, 1);
      expect(byId['c']!.lane, 0, reason: '端点相接可复用同一行');
      expect(layout.allDayLaneCount, 2);
    });

    test('weekGrid_allDay_hiddenCountsRespectTwoRowCapPerDay', () {
      final WeekTimeLayout layout = layoutFor(<CalendarTask>[
        calendarTask('visible-a', '跨三日可见', at(0, 0), end: at(3, 0)),
        calendarTask('visible-b', '第二行可见', at(1, 0), end: at(4, 0)),
        calendarTask('hidden-c', '第三行隐藏', at(2, 0), end: at(5, 0)),
        calendarTask('visible-d', '四日起可见', at(3, 0), end: at(6, 0)),
      ]);

      bool visibleOn(String taskId, int dayIndex) => layout.allDaySegments.any(
        (WeekAllDaySegment segment) =>
            segment.task.id == taskId &&
            dayIndex >= segment.startDayIndex &&
            dayIndex < segment.endDayIndex,
      );

      // 周三只有两行容量：C 被隐藏，D 也未开始；周四 C 补入空位，D 被隐藏；
      // 周五 D 补入空位。+N 必须按每天实际隐藏的任务数计算。
      expect(layout.allDayHiddenCounts, <int>[0, 0, 1, 1, 0, 0, 0]);
      expect(layout.allDayLaneCount, 2);
      expect(visibleOn('visible-a', 0), isTrue);
      expect(visibleOn('visible-b', 1), isTrue);
      expect(visibleOn('hidden-c', 2), isFalse);
      expect(visibleOn('hidden-c', 3), isTrue, reason: '空位恢复后隐藏任务重新可见');
      expect(visibleOn('visible-d', 3), isFalse);
      expect(visibleOn('visible-d', 4), isTrue);

      final WeekAllDaySegment cBar = layout.allDaySegments.singleWhere(
        (WeekAllDaySegment segment) => segment.task.id == 'hidden-c',
      );
      expect(cBar.startDayIndex, 3, reason: '恢复后从周四起画，不虚构周三连接');
      expect(cBar.endDayIndex, 5);
      expect(cBar.lane, 0);
    });

    test('weekGrid_allDay_capacityRecoversWhenEarlierRunsEnd', () {
      // 父代理缓存用例：A 仅周一、B 周一周二、C 周一至周三。
      // 周一三选二，周二/周三空位应补入 C，不得固定把 C 压在第三行。
      final WeekTimeLayout layout = layoutFor(<CalendarTask>[
        calendarTask('a', '周一短任务', at(0, 0), end: at(1, 0)),
        calendarTask('b', '周一周二任务', at(0, 0), end: at(2, 0)),
        calendarTask('c', '三天任务', at(0, 0), end: at(3, 0)),
      ]);

      expect(layout.allDayHiddenCounts, <int>[1, 0, 0, 0, 0, 0, 0]);
      expect(layout.allDayLaneCount, 2);
      bool visibleOn(String taskId, int dayIndex) => layout.allDaySegments.any(
        (WeekAllDaySegment segment) =>
            segment.task.id == taskId &&
            dayIndex >= segment.startDayIndex &&
            dayIndex < segment.endDayIndex,
      );
      expect(visibleOn('c', 0), isFalse);
      expect(visibleOn('c', 1), isTrue, reason: '周二空位恢复显示 C');
      expect(visibleOn('c', 2), isTrue, reason: '周三 C 继续可见');
      expect(
        layout.allDaySegments
            .where((WeekAllDaySegment segment) => segment.task.id == 'c')
            .every((WeekAllDaySegment segment) => segment.startDayIndex > 0),
        isTrue,
        reason: 'C 的隐藏日不能被后续可见条跨过连接',
      );
    });

    test('weekGrid_endAtMidnight_hasNoNextDaySegment', () {
      final WeekTimeLayout layout = layoutFor(<CalendarTask>[
        calendarTask('night', '午夜结束', at(0, 23), end: at(1, 0)),
      ]);

      final WeekTimeSegment only = layout.segments.single;
      expect(only.dayIndex, 0);
      expect(only.startMinute, 23 * 60);
      expect(only.endMinute, 24 * 60);
      expect(only.zeroDuration, isFalse);
      expect(layout.segmentOf('night', day(1)), isNull);
    });

    test('weekGrid_zeroDurationMarkerStaysAtStart', () {
      final WeekTimeLayout layout = layoutFor(<CalendarTask>[
        calendarTask('zero', '零时长', at(0, 0)),
      ], minVisibleMinutes: 20);

      final WeekTimeSegment marker = layout.segments.single;
      expect(marker.day, day(0));
      expect(marker.zeroDuration, isTrue);
      expect(marker.startMinute, 0);
      expect(marker.endMinute, 0);
      expect(marker.visualStartMinute, 0);
      expect(marker.visualEndMinute, 20);
      expect(marker.usesMinimumHeight, isTrue);
      expect(marker.durationMinutes, 0);
    });
  });

  group('同日重叠并排', () {
    test('weekGrid_overlapsSideBySide', () {
      final WeekTimeLayout layout = layoutFor(<CalendarTask>[
        calendarTask('a', '第一段', at(0, 9), end: at(0, 10, 30)),
        calendarTask('b', '第二段', at(0, 9, 30), end: at(0, 11)),
      ]);

      final Map<String, WeekTimeSegment> byId = <String, WeekTimeSegment>{
        for (final WeekTimeSegment segment in layout.segments)
          segment.task.id: segment,
      };
      expect(byId['a']!.lane, 0);
      expect(byId['b']!.lane, 1);
      expect(byId['a']!.laneCount, 2);
      expect(byId['b']!.laneCount, 2);
      expect(byId['a']!.leftFraction, 0);
      expect(byId['b']!.leftFraction, 0.5);
      expect(byId['a']!.widthFraction, 0.5);
      expect(byId['b']!.widthFraction, 0.5);
    });

    test('weekGrid_endpointTouchReusesLaneOnlyWhenRectsSeparate', () {
      final WeekTimeLayout layout = layoutFor(<CalendarTask>[
        calendarTask('a', '前一段', at(0, 9), end: at(0, 10)),
        calendarTask('b', '后一段', at(0, 10), end: at(0, 11)),
      ]);

      final Map<String, WeekTimeSegment> byId = <String, WeekTimeSegment>{
        for (final WeekTimeSegment segment in layout.segments)
          segment.task.id: segment,
      };
      expect(byId['a']!.lane, byId['b']!.lane);
      expect(byId['a']!.laneCount, 1);
      expect(
        byId['a']!.visualEndMinute,
        byId['b']!.visualStartMinute,
        reason: '最终矩形不相交（端点相接）才允许复用横向位置',
      );
    });

    test('weekGrid_threeOverlapsEqualWidth', () {
      final WeekTimeLayout layout = layoutFor(<CalendarTask>[
        calendarTask('a', 'A', at(0, 9), end: at(0, 10)),
        calendarTask('b', 'B', at(0, 9, 15), end: at(0, 10, 15)),
        calendarTask('c', 'C', at(0, 9, 30), end: at(0, 10, 30)),
      ]);

      final List<WeekTimeSegment> segments = layout.segments;
      expect(segments.map((WeekTimeSegment s) => s.lane), <int>[0, 1, 2]);
      for (final WeekTimeSegment segment in segments) {
        expect(segment.laneCount, 3);
        expect(segment.widthFraction, closeTo(1 / 3, 1e-9));
      }
      expect(segments.map((WeekTimeSegment s) => s.leftFraction), <double>[
        0,
        1 / 3,
        2 / 3,
      ]);
    });

    test('weekOverlapBlocks_keepVisibleBoundaries', () {
      final WeekTimeLayout layout = layoutFor(<CalendarTask>[
        calendarTask('a', '宽块', at(0, 9), end: at(0, 12)),
        calendarTask('b', '窄块', at(0, 9, 30), end: at(0, 11)),
      ]);

      final WeekTimeSegment a = layout.segments.firstWhere(
        (WeekTimeSegment s) => s.task.id == 'a',
      );
      final WeekTimeSegment b = layout.segments.firstWhere(
        (WeekTimeSegment s) => s.task.id == 'b',
      );
      expect(a.laneCount, 2);
      expect(b.laneCount, 2);
      // 两个最终矩形横向不相交：各占一半，边界可见、互不覆盖。
      expect(
        a.leftFraction + a.widthFraction,
        lessThanOrEqualTo(b.leftFraction),
      );
      expect(a.widthFraction, greaterThan(0));
      expect(b.widthFraction, greaterThan(0));
    });

    test('weekGrid_laneOrderFollowsExistingQueryOrder', () {
      // 既有查询顺序：创建时间新者先 → late、later、early；
      // 真实开始时间顺序却是 early、late、later。横向位置必须跟查询顺序，
      // 不能被时间排序改写。
      final WeekTimeLayout layout = layoutFor(<CalendarTask>[
        calendarTask(
          'late',
          '晚开始但查询在前',
          at(0, 9, 30),
          end: at(0, 10, 30),
          status: TaskStatus.ongoing,
          createdAt: DateTime.utc(2026, 9, 3),
        ),
        calendarTask(
          'later',
          '更晚且与前者不相交',
          at(0, 11),
          end: at(0, 12),
          status: TaskStatus.ongoing,
          createdAt: DateTime.utc(2026, 9, 2),
        ),
        calendarTask(
          'early',
          '早开始但查询在后',
          at(0, 9),
          end: at(0, 10),
          status: TaskStatus.ongoing,
          createdAt: DateTime.utc(2026, 9, 1),
        ),
      ]);

      final Map<String, WeekTimeSegment> byId = <String, WeekTimeSegment>{
        for (final WeekTimeSegment segment in layout.segments)
          segment.task.id: segment,
      };
      expect(byId['late']!.lane, 0, reason: '查询顺序第一的任务先占左侧列');
      expect(byId['later']!.lane, 0, reason: '与 late 不相交，复用第 0 列');
      expect(byId['early']!.lane, 1, reason: '与 late 相交，按查询顺序排到第 1 列');

      expect(byId['late']!.laneCount, 2);
      expect(byId['early']!.laneCount, 2);
      expect(byId['later']!.laneCount, 1, reason: '不相交任务不残留空 lane');
      expect(byId['later']!.widthFraction, 1);

      expect(
        layout.segments.map((WeekTimeSegment segment) => segment.task.id),
        <String>['early', 'late', 'later'],
        reason: '输出仍按时间稳定排序，便于绘制与定位',
      );
    });
  });

  group('短任务与零时长最小可操作矩形', () {
    test('weekGrid_minimumHitRect_staysSideBySide', () {
      final WeekTimeLayout layout = layoutFor(<CalendarTask>[
        calendarTask('a', '短一', at(0, 9), end: at(0, 9, 5)),
        calendarTask('b', '短二', at(0, 9, 10), end: at(0, 9, 15)),
      ], minVisibleMinutes: 30);

      final Map<String, WeekTimeSegment> byId = <String, WeekTimeSegment>{
        for (final WeekTimeSegment segment in layout.segments)
          segment.task.id: segment,
      };
      expect(byId['a']!.startMinute, 9 * 60);
      expect(byId['a']!.endMinute, 9 * 60 + 5);
      expect(byId['b']!.startMinute, 9 * 60 + 10);
      expect(
        byId['a']!.visualStartMinute,
        byId['a']!.startMinute,
        reason: '不得用纵向移位解决碰撞',
      );
      expect(byId['a']!.visualEndMinute, greaterThan(byId['a']!.endMinute));
      expect(byId['b']!.visualStartMinute, byId['b']!.startMinute);
      expect(
        byId['a']!.visualEndMinute > byId['b']!.visualStartMinute,
        isTrue,
        reason: '提升后的最终矩形确实相交',
      );
      expect(byId['a']!.lane, isNot(byId['b']!.lane));
      expect(byId['a']!.laneCount, 2);
      expect(byId['b']!.laneCount, 2);
    });

    test('weekGrid_oneMinuteEndpoints_collideSideBySide', () {
      final WeekTimeLayout layout = layoutFor(<CalendarTask>[
        calendarTask('a', '第一分钟', at(0, 9), end: at(0, 9, 1)),
        calendarTask('b', '第二分钟', at(0, 9, 1), end: at(0, 9, 2)),
      ], minVisibleMinutes: 30);

      final Map<String, WeekTimeSegment> byId = <String, WeekTimeSegment>{
        for (final WeekTimeSegment segment in layout.segments)
          segment.task.id: segment,
      };
      expect(byId['a']!.endMinute, byId['b']!.startMinute);
      expect(byId['a']!.visualEndMinute > byId['b']!.visualStartMinute, isTrue);
      expect(byId['a']!.lane, isNot(byId['b']!.lane));
      expect(byId['a']!.laneCount, 2);
      expect(byId['b']!.laneCount, 2);
    });

    test('weekGrid_dayEndMinimumRect_clipsToCanvas', () {
      final WeekTimeLayout layout = layoutFor(<CalendarTask>[
        calendarTask('edge', '日终短任务', at(0, 23, 58), end: at(0, 23, 59)),
        calendarTask('zero', '日终零时长', at(0, 23, 59)),
        calendarTask('last', '到午夜', at(0, 23, 59), end: at(1, 0)),
      ], minVisibleMinutes: 30);

      final WeekTimeSegment edge = layout.segmentOf('edge', day(0))!;
      expect(edge.visualEndMinute, 24 * 60, reason: '以 24:00 为底边裁剪');
      expect(edge.visualStartMinute, 24 * 60 - 30);
      expect(edge.visualStartMinute, greaterThanOrEqualTo(0));
      expect(edge.endMinute, 23 * 60 + 59);
      expect(layout.segmentOf('edge', day(1)), isNull);

      final WeekTimeSegment zero = layout.segmentOf('zero', day(0))!;
      expect(zero.zeroDuration, isTrue);
      expect(zero.visualEndMinute, 24 * 60);
      expect(zero.visualStartMinute, 24 * 60 - 30);

      final WeekTimeSegment last = layout.segmentOf('last', day(0))!;
      expect(last.endMinute, 24 * 60);
      expect(last.visualEndMinute, 24 * 60);
      expect(last.visualStartMinute, 24 * 60 - 30);
      expect(layout.segmentOf('last', day(1)), isNull);

      for (final WeekTimeSegment segment in layout.segments) {
        expect(segment.visualStartMinute, greaterThanOrEqualTo(0));
        expect(segment.visualEndMinute, lessThanOrEqualTo(24 * 60));
      }
      expect(edge.lane, isNot(zero.lane), reason: '日终扩展仍参与并排判定');
      expect(zero.lane, isNot(last.lane));
    });
  });

  group('初始滚动取本周可见片段', () {
    test('weekGrid_initialScroll_defaultsTo0700', () {
      final WeekTimeLayout layout = layoutFor(<CalendarTask>[
        calendarTask('later', '九点', at(0, 9, 15), end: at(0, 10, 45)),
      ]);
      expect(layout.initialScrollMinute, 7 * 60);
    });

    test('weekGrid_initialScroll_usesVisibleSegment', () {
      final WeekTimeLayout layout = layoutFor(<CalendarTask>[
        calendarTask('early', '早班', at(0, 5, 30), end: at(0, 6)),
      ]);
      expect(layout.initialScrollMinute, 5 * 60);
    });

    test('weekGrid_initialScroll_clipsCrossWeekTask', () {
      final WeekTimeLayout layout = layoutFor(<CalendarTask>[
        calendarTask(
          'cross',
          '跨周任务',
          DateTime.utc(2026, 9, 11, 20),
          end: at(0, 9, 30),
        ),
      ]);
      expect(
        layout.initialScrollMinute,
        0,
        reason: '按裁剪到本周一的 00:00 片段定位，不用周外原始 20:00',
      );
    });

    test('空周的初始滚动仍为 07:00', () {
      final WeekTimeLayout layout = layoutFor(const <CalendarTask>[]);
      expect(layout.isEmpty, isTrue);
      expect(layout.initialScrollMinute, 7 * 60);
    });
  });

  group('稳定排序与墙钟格式', () {
    test('片段按日期列与顶部分钟稳定排序', () {
      final WeekTimeLayout layout = layoutFor(<CalendarTask>[
        calendarTask('sun', '周日', at(6, 9), end: at(6, 10)),
        calendarTask('mon-late', '周一晚', at(0, 15), end: at(0, 16)),
        calendarTask('mon-early', '周一早', at(0, 8), end: at(0, 9)),
      ]);

      expect(layout.segments.map((WeekTimeSegment s) => s.task.id), <String>[
        'mon-early',
        'mon-late',
        'sun',
      ]);
    });

    test('墙钟格式保留完整日期与时分', () {
      expect(
        CalendarWeekTimeLayout.wallClockLabel(at(3, 9, 5)),
        '2026.09.17 09:05',
      );
    });
  });
}
