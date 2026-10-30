import 'package:flutter_test/flutter_test.dart';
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
      expect(layout.blocks.single, isA<WeekTaskBlock>());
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
      // 每个方向单独成一版布局：全天区只留一行，多个横条放在一起会互相挤占，
      // 掩盖这里真正要验证的「跨周边界裁剪 + 延续标记」。
      final WeekTimeLayout beforeLayout = layoutFor(<CalendarTask>[
        calendarTask(
          'before',
          '周前开始',
          DateTime.utc(2026, 9, 11, 20),
          end: at(2, 9, 30),
        ),
      ]);

      // 周前开始、周一与周二完整覆盖：连续两日合并到顶部全天区；
      // 周三不足整日，留在下方时间轴并从 00:00 裁剪。
      final WeekAllDaySegment beforeRun = beforeLayout.allDaySegments.single;
      expect(beforeRun.startDayIndex, 0);
      expect(beforeRun.endDayIndex, 2);
      expect(beforeRun.dayCount, 2);
      expect(beforeRun.continuesBefore, isTrue);
      expect(beforeLayout.segmentOf('before', day(0)), isNull);
      expect(beforeLayout.segmentOf('before', day(1)), isNull);
      final WeekTimeSegment beforeWednesday = beforeLayout.segmentOf(
        'before',
        day(2),
      )!;
      expect(beforeWednesday.startMinute, 0);
      expect(beforeWednesday.endMinute, 9 * 60 + 30);

      final WeekTimeLayout afterLayout = layoutFor(<CalendarTask>[
        calendarTask(
          'after',
          '周后结束',
          at(5, 20),
          end: DateTime.utc(2026, 9, 21, 2),
        ),
      ]);

      // 周六晚到周日结束：周六只进入下方时间轴，周日整日进入全天区。
      final WeekTimeSegment afterSaturday = afterLayout.segmentOf(
        'after',
        day(5),
      )!;
      expect(afterSaturday.startMinute, 20 * 60);
      expect(afterSaturday.endMinute, 24 * 60);
      final WeekAllDaySegment afterRun = afterLayout.allDaySegments.single;
      expect(afterRun.startDayIndex, 6);
      expect(afterRun.endDayIndex, 7);
      expect(afterRun.continuesAfter, isTrue);
      expect(
        afterLayout.segmentOf('after', DateTime.utc(2026, 9, 21)),
        isNull,
        reason: '不得延长到不存在的下一周日期列',
      );

      final WeekTimeLayout wholeLayout = layoutFor(<CalendarTask>[
        calendarTask(
          'whole',
          '整周以上',
          DateTime.utc(2026, 9, 7),
          end: DateTime.utc(2026, 9, 23),
        ),
      ]);

      final WeekAllDaySegment whole = wholeLayout.allDaySegments.single;
      expect(whole.startDayIndex, 0);
      expect(whole.endDayIndex, 7);
      expect(whole.continuesBefore, isTrue);
      expect(whole.continuesAfter, isTrue);
      expect(
        wholeLayout.segments.any(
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

    test('weekGrid_allDay_overlappingRunsShareSingleRowAndHideExtras', () {
      final WeekTimeLayout layout = layoutFor(<CalendarTask>[
        calendarTask('a', '全天甲', at(2, 0), end: at(4, 0)),
        calendarTask('b', '全天乙', at(3, 0), end: at(5, 0)),
        calendarTask('c', '相邻丙', at(4, 0), end: at(6, 0)),
      ]);

      // 全天区只保留一行：同一天按任务稳定顺序先到先得，其余按天计入 +N。
      expect(layout.allDayLaneCount, 1);
      expect(layout.allDayHiddenCounts, <int>[0, 0, 0, 1, 1, 0, 0]);
      final Map<String, WeekAllDaySegment> byId = <String, WeekAllDaySegment>{
        for (final WeekAllDaySegment segment in layout.allDaySegments)
          segment.task.id: segment,
      };
      expect(byId['a']!.lane, 0);
      expect(byId['a']!.startDayIndex, 2);
      expect(byId['a']!.endDayIndex, 4);
      expect(byId['b']!.lane, 0, reason: '周三被挤出后从周四起画，不虚构连接');
      expect(byId['b']!.startDayIndex, 4);
      expect(byId['c']!.lane, 0);
      expect(byId['c']!.startDayIndex, 5);
    });

    test('weekGrid_allDay_hiddenCountsRespectSingleRowCapPerDay', () {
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

      // 全天区只有一行：A 占满周一到周三，B/C/D 依次被挤出；周四轮到 B，
      // 周五轮到 C，周六轮到 D。+N 必须按每天实际隐藏的任务数计算。
      expect(layout.allDayHiddenCounts, <int>[0, 1, 2, 2, 1, 0, 0]);
      expect(layout.allDayLaneCount, 1);
      expect(visibleOn('visible-a', 0), isTrue);
      expect(visibleOn('visible-a', 2), isTrue);
      expect(visibleOn('visible-b', 1), isFalse);
      expect(visibleOn('visible-b', 3), isTrue, reason: 'A 结束后 B 轮到这一行');
      expect(visibleOn('hidden-c', 2), isFalse);
      expect(visibleOn('hidden-c', 3), isFalse);
      expect(visibleOn('hidden-c', 4), isTrue, reason: 'B 结束后 C 轮到这一行');
      expect(visibleOn('visible-d', 3), isFalse);
      expect(visibleOn('visible-d', 4), isFalse);
      expect(visibleOn('visible-d', 5), isTrue);

      final WeekAllDaySegment cBar = layout.allDaySegments.singleWhere(
        (WeekAllDaySegment segment) => segment.task.id == 'hidden-c',
      );
      expect(cBar.startDayIndex, 4, reason: '可见首日从周五起画，不虚构前几天的连接');
      expect(cBar.endDayIndex, 5);
      expect(cBar.lane, 0);
    });

    test('weekGrid_allDay_capacityRecoversWhenEarlierRunsEnd', () {
      // A 仅周一、B 周一周二、C 周一至周三；单行上限下 C 要等前两条让位。
      final WeekTimeLayout layout = layoutFor(<CalendarTask>[
        calendarTask('a', '周一短任务', at(0, 0), end: at(1, 0)),
        calendarTask('b', '周一周二任务', at(0, 0), end: at(2, 0)),
        calendarTask('c', '三天任务', at(0, 0), end: at(3, 0)),
      ]);

      expect(layout.allDayHiddenCounts, <int>[2, 1, 0, 0, 0, 0, 0]);
      expect(layout.allDayLaneCount, 1);
      bool visibleOn(String taskId, int dayIndex) => layout.allDaySegments.any(
        (WeekAllDaySegment segment) =>
            segment.task.id == taskId &&
            dayIndex >= segment.startDayIndex &&
            dayIndex < segment.endDayIndex,
      );
      expect(visibleOn('a', 0), isTrue);
      expect(visibleOn('b', 1), isTrue, reason: '周二 B 轮到这一行');
      expect(visibleOn('c', 0), isFalse);
      expect(visibleOn('c', 1), isFalse);
      expect(visibleOn('c', 2), isTrue, reason: '周三 C 轮到这一行');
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

  group('短任务与零时长最小矩形不参与重叠统计', () {
    test('weekGrid_minimumHitRect_noOverlapCount', () {
      final WeekTimeLayout layout = layoutFor(<CalendarTask>[
        calendarTask('a', '短一', at(0, 9), end: at(0, 9, 5)),
        calendarTask('b', '短二', at(0, 9, 10), end: at(0, 9, 15)),
      ], minVisibleMinutes: 30);

      final List<WeekTaskBlock> blocks = layout.blocks
          .whereType<WeekTaskBlock>()
          .toList();
      expect(blocks, hasLength(2));
      expect(layout.overlapBlocks, isEmpty, reason: '最小矩形提高了可见高度，但不是真实相交');
      final WeekTaskBlock a = blocks.singleWhere(
        (WeekTaskBlock block) => block.task.id == 'a',
      );
      final WeekTaskBlock b = blocks.singleWhere(
        (WeekTaskBlock block) => block.task.id == 'b',
      );
      expect(a.startMinute, 9 * 60);
      expect(a.endMinute, 9 * 60 + 5);
      expect(b.startMinute, 9 * 60 + 10);
      expect(a.visualStartMinute, a.startMinute);
      expect(a.visualEndMinute, greaterThan(a.endMinute));
      expect(
        a.visualEndMinute <= b.visualStartMinute,
        isTrue,
        reason: '最小绘制及命中矩形不得覆盖下一正时长块，真实活动集合仍各只有一条',
      );
    });

    test('weekGrid_oneMinuteEndpoints_notPlus2_layout', () {
      final WeekTimeLayout layout = layoutFor(<CalendarTask>[
        calendarTask('a', '第一分钟', at(0, 9), end: at(0, 9, 1)),
        calendarTask('b', '第二分钟', at(0, 9, 1), end: at(0, 9, 2)),
      ], minVisibleMinutes: 30);

      final List<WeekTaskBlock> blocks = layout.blocks
          .whereType<WeekTaskBlock>()
          .toList();
      expect(blocks, hasLength(2));
      expect(layout.overlapBlocks, isEmpty);
      final WeekTaskBlock a = blocks.singleWhere(
        (WeekTaskBlock block) => block.task.id == 'a',
      );
      final WeekTaskBlock b = blocks.singleWhere(
        (WeekTaskBlock block) => block.task.id == 'b',
      );
      expect(a.endMinute, b.startMinute, reason: '真实端点相接');
      expect(a.visualEndMinute, b.visualStartMinute);
      expect(a.startMinute, 9 * 60);
      expect(b.startMinute, 9 * 60 + 1);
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
      expect(layout.overlapBlocks, isEmpty, reason: '零时长和端点相接不生成 +n');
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

  group('闭区间日末的全天判定', () {
    // 后端把全天任务归整到结束日 23:59:59.999；判据必须与这个闭区间对齐，
    // 否则真实的全天任务会被当成「不足整日」落到下方时间轴。
    final DateTime lastMilli = DateTime.utc(2026, 9, 16, 23, 59, 59, 999);

    test('weekGrid_allDay_singleDayEndingAtLastMillisecond', () {
      final WeekTimeLayout layout = layoutFor(<CalendarTask>[
        calendarTask(
          'day',
          '单日全天',
          at(0, 0),
          end: DateTime.utc(2026, 9, 14, 23, 59, 59, 999),
        ),
      ]);

      final WeekAllDaySegment run = layout.allDaySegments.single;
      expect(run.startDayIndex, 0);
      expect(run.endDayIndex, 1);
      expect(run.dayCount, 1);
      expect(layout.segmentOf('day', day(0)), isNull);
      expect(layout.allDayLaneCount, 1);
      expect(layout.segments, isEmpty);
    });

    test('weekGrid_allDay_crossDayLastDayEndingAtLastMillisecond', () {
      final WeekTimeLayout layout = layoutFor(<CalendarTask>[
        calendarTask('span', '跨日全天', at(0, 0), end: lastMilli),
      ]);

      final WeekAllDaySegment run = layout.allDaySegments.single;
      expect(run.startDayIndex, 0);
      expect(run.endDayIndex, 3);
      expect(run.dayCount, 3);
      for (int index = 0; index < 3; index++) {
        expect(
          layout.segmentOf('span', day(index)),
          isNull,
          reason: '第 $index 天是完整业务日，不得再进入下方时间轴',
        );
      }
      expect(layout.segments, isEmpty);
    });

    test('weekGrid_allDay_crossWeekLastDayEndingAtLastMillisecond', () {
      // 周五 18:00 → 下周一 23:59:59.999：周五首段留在时间轴，
      // 周六与周日完整覆盖进顶部全天区，并向下一周延续。
      final WeekTimeLayout layout = layoutFor(<CalendarTask>[
        calendarTask(
          'week',
          '跨周全天',
          at(4, 18),
          end: DateTime.utc(2026, 9, 21, 23, 59, 59, 999),
        ),
      ]);

      final WeekTimeSegment friday = layout.segmentOf('week', day(4))!;
      expect(friday.startMinute, 18 * 60);
      expect(friday.endMinute, 24 * 60);
      final WeekAllDaySegment run = layout.allDaySegments.single;
      expect(run.startDayIndex, 5);
      expect(run.endDayIndex, 7);
      expect(run.continuesAfter, isTrue);
      expect(layout.segmentOf('week', day(5)), isNull);
      expect(layout.segmentOf('week', day(6)), isNull);
    });
  });
}
