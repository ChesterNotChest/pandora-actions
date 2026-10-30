import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/ui/task_status.dart';
import 'package:pandora_actions/field/features/calendar/calendar_models.dart';
import 'package:pandora_actions/field/features/calendar/calendar_week_time_layout.dart';

import 'calendar_test_support.dart';

/// 周视图三列重叠布局测试。
///
/// 契约（openspec `frontend--field-calendar`）：
/// * 每个日期先求真实正时长相交连通组，端点相接不连通；
/// * 组列宽由组内峰值决定：独立单条整列、纯 2/3 条两/三列、4+ 三列；
/// * 组内活动数 1/2/3 全部直显；4+ 前两列直显、第三列 `+n` 总数；
/// * 同任务同列同宽度的相邻直显区间合并成一个连续矩形；
/// * 长任务可多次进入/离开第三列聚合，其余部分保持直显。
void main() {
  final DateTime monday = DateTime.utc(2026, 9, 14);
  final DateTime tuesday = DateTime.utc(2026, 9, 15);
  final DateTime wednesday = DateTime.utc(2026, 9, 16);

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

  CalendarTask task(
    String id,
    String title,
    int dayOffset,
    int hour,
    int minute,
    int endHour,
    int endMinute, {
    TaskStatus status = TaskStatus.ongoing,
    String? tagColorHex,
  }) => calendarTask(
    id,
    title,
    at(dayOffset, hour, minute),
    end: at(dayOffset, endHour, endMinute),
    status: status,
    tagColorHex: tagColorHex,
  );

  List<WeekTaskBlock> piecesFor(WeekTimeLayout layout, String taskId) =>
      <WeekTaskBlock>[
        for (final WeekTaskBlock block in layout.taskBlocks)
          if (block.task.id == taskId) block,
      ];

  group('连通组峰值决定固定列宽', () {
    test('weekThreeLane_independentSingleGroup_usesFullWidth', () {
      final WeekTimeLayout layout = layoutFor(<CalendarTask>[
        task('a', '独立任务', 1, 9, 0, 10, 0),
      ]);

      final WeekTaskBlock block = layout.taskBlocks.single;
      expect(block.columnIndex, 0);
      expect(block.columnCount, 1);
      expect(block.leftFraction, 0);
      expect(block.widthFraction, 1);
      expect(layout.overlapBlocks, isEmpty);
    });

    test('weekThreeLane_pureTwoGroup_usesHalfWidths_withoutPlusN', () {
      final WeekTimeLayout layout = layoutFor(<CalendarTask>[
        task('a', '任务 A', 1, 9, 0, 10, 0),
        task('b', '任务 B', 1, 9, 0, 10, 0),
      ]);

      expect(layout.overlapBlocks, isEmpty);
      final List<WeekTaskBlock> blocks = layout.taskBlocks;
      expect(blocks, hasLength(2));
      expect(blocks.map((WeekTaskBlock b) => b.columnCount), everyElement(2));
      expect(blocks[0].columnIndex, 0);
      expect(blocks[0].widthFraction, closeTo(0.5, 1e-9));
      expect(blocks[1].columnIndex, 1);
      expect(blocks[1].widthFraction, closeTo(0.5, 1e-9));
      expect(blocks[0].leftFraction, 0);
      expect(blocks[1].leftFraction, closeTo(0.5, 1e-9));
    });

    test('weekThreeLane_pureThreeGroup_usesThirds_withoutPlusN', () {
      final WeekTimeLayout layout = layoutFor(<CalendarTask>[
        task('a', '任务 A', 1, 9, 0, 10, 0),
        task('b', '任务 B', 1, 9, 0, 10, 0),
        task('c', '任务 C', 1, 9, 0, 10, 0),
      ]);

      expect(layout.overlapBlocks, isEmpty);
      final List<WeekTaskBlock> blocks = layout.taskBlocks;
      expect(blocks, hasLength(3));
      expect(blocks.map((WeekTaskBlock b) => b.columnCount), everyElement(3));
      expect(blocks.map((WeekTaskBlock b) => b.columnIndex), <int>[0, 1, 2]);
      expect(blocks[1].leftFraction, closeTo(1 / 3, 1e-9));
      expect(blocks[2].leftFraction, closeTo(2 / 3, 1e-9));
      expect(blocks[2].widthFraction, closeTo(1 / 3, 1e-9));
    });

    test(
      'weekThreeLane_peakFourGroup_keepsFixedThirds_whenOnlyOneTaskRemains',
      () {
        final WeekTimeLayout layout = layoutFor(<CalendarTask>[
          task('a', '长任务 A', 1, 9, 0, 16, 0),
          task('b', '任务 B', 1, 10, 0, 15, 0),
          task('c', '任务 C', 1, 10, 0, 15, 0),
          task('d', '局部 D', 1, 11, 0, 12, 0),
        ]);

        final List<WeekTaskBlock> aPieces = piecesFor(layout, 'a');
        expect(aPieces, hasLength(1), reason: 'A 全程直显，合并为一个矩形');
        expect(aPieces.single.startMinute, 9 * 60);
        expect(aPieces.single.endMinute, 16 * 60);
        expect(aPieces.single.columnCount, 3);
        expect(aPieces.single.columnIndex, 0);
        expect(aPieces.single.widthFraction, closeTo(1 / 3, 1e-9));

        final WeekTaskBlock b = piecesFor(layout, 'b').single;
        expect(b.startMinute, 10 * 60);
        expect(b.columnCount, 3);
        expect(b.columnIndex, 1);
        expect(b.leftFraction, closeTo(1 / 3, 1e-9));

        final List<WeekTaskBlock> cPieces = piecesFor(layout, 'c');
        expect(cPieces, hasLength(2), reason: 'C 在 11–12 被聚合，前后各一段');
        expect(
          cPieces.map((WeekTaskBlock b) => b.columnIndex),
          everyElement(2),
        );
        expect(
          cPieces.map((WeekTaskBlock b) => b.columnCount),
          everyElement(3),
        );
        expect(layout.overlapBlocks.single.timeRangeLabel, '11:00–12:00');
        expect(layout.overlapBlocks.single.count, 4);
      },
    );

    test('weekThreeLane_fourSimultaneous_thirdShowsPlus4_totalCount', () {
      final WeekTimeLayout layout = layoutFor(<CalendarTask>[
        task('a', '任务 A', 1, 9, 0, 10, 0),
        task('b', '任务 B', 1, 9, 0, 10, 0),
        task('c', '任务 C', 1, 9, 0, 10, 0),
        task('d', '任务 D', 1, 9, 0, 10, 0),
      ]);

      expect(layout.taskBlocks, hasLength(2));
      final WeekOverlapBlock overlap = layout.overlapBlocks.single;
      expect(overlap.count, 4);
      expect(overlap.countLabel, '+4');
      expect(overlap.hiddenCount, 2, reason: '仅说明用，不进入文案');
      expect(overlap.columnIndex, 2);
      expect(overlap.columnCount, 3);
      expect(overlap.tasks.map((CalendarTask task) => task.id), <String>[
        'a',
        'b',
        'c',
        'd',
      ]);
    });

    test('weekThreeLane_eightSimultaneous_thirdShowsPlus8_notHiddenCount', () {
      final WeekTimeLayout layout = layoutFor(<CalendarTask>[
        for (int index = 0; index < 8; index++)
          task('t$index', '任务 $index', 1, 9, 0, 10, 0),
      ]);

      final WeekOverlapBlock overlap = layout.overlapBlocks.single;
      expect(overlap.count, 8);
      expect(overlap.countLabel, '+8');
      expect(overlap.tasks, hasLength(8));
      expect(layout.taskBlocks, hasLength(2));
    });

    test('weekThreeLane_popoverSources_listAllActiveTasks', () {
      final WeekTimeLayout layout = layoutFor(<CalendarTask>[
        task('a', '长任务 A', 1, 9, 0, 12, 0),
        task('b', '任务 B', 1, 9, 0, 11, 0),
        task('c', '任务 C', 1, 10, 0, 11, 0),
        task('d', '任务 D', 1, 10, 30, 11, 0),
      ]);

      final WeekOverlapBlock overlap = layout.overlapBlocks.single;
      expect(overlap.startMinute, 10 * 60 + 30);
      expect(overlap.endMinute, 11 * 60);
      expect(overlap.tasks.map((CalendarTask task) => task.id), <String>[
        'a',
        'b',
        'c',
        'd',
      ]);
      expect(overlap.tasks, hasLength(overlap.count));
    });
  });

  group('长任务连续矩形与多次聚合', () {
    test('weekThreeLane_longABC_withLocalD_keepsABContinuous_andCRestores', () {
      final WeekTimeLayout layout = layoutFor(<CalendarTask>[
        task('a', 'A 长任务', 1, 9, 0, 18, 0),
        task('b', 'B 长任务', 1, 10, 0, 18, 0),
        task('c', 'C 长任务', 1, 10, 0, 18, 0),
        task('d', 'D 局部', 1, 11, 0, 12, 0),
        task('e', 'E 局部', 1, 14, 0, 14, 30),
        task('f', 'F 局部', 1, 14, 0, 14, 30),
      ]);

      final WeekTaskBlock a = piecesFor(layout, 'a').single;
      final WeekTaskBlock b = piecesFor(layout, 'b').single;
      expect(a.startMinute, 9 * 60);
      expect(a.endMinute, 18 * 60);
      expect(b.startMinute, 10 * 60);
      expect(b.endMinute, 18 * 60);
      expect(a.columnIndex, 0);
      expect(b.columnIndex, 1);
      expect(a.columnCount, 3);
      expect(b.columnCount, 3);
      expect(a.leftFraction, 0);
      expect(b.leftFraction, closeTo(1 / 3, 1e-9));
      expect(a.widthFraction, closeTo(b.widthFraction, 1e-9));

      final List<WeekTaskBlock> cPieces = piecesFor(layout, 'c');
      expect(cPieces, hasLength(3));
      expect(
        cPieces.map((WeekTaskBlock b) => (b.startMinute, b.endMinute)),
        <(double, double)>[
          (10 * 60, 11 * 60),
          (12 * 60, 14 * 60),
          (14 * 60 + 30, 18 * 60),
        ],
      );
      expect(cPieces.map((WeekTaskBlock b) => b.columnIndex), everyElement(2));
      expect(
        layout.overlapBlocks.map((WeekOverlapBlock b) => b.countLabel),
        <String>['+4', '+5'],
      );
      expect(
        layout.overlapBlocks.map(
          (WeekOverlapBlock b) => (b.startMinute, b.endMinute),
        ),
        <(double, double)>[(11 * 60, 12 * 60), (14 * 60, 14 * 60 + 30)],
      );
    });

    test('weekThreeLane_longTask_multipleAggregateSections_thenReturns', () {
      final WeekTimeLayout layout = layoutFor(<CalendarTask>[
        task('a', '长任务 A', 1, 9, 0, 15, 0),
        task('b', '冲突 B', 1, 10, 0, 11, 0),
        task('c', '冲突 C', 1, 10, 0, 11, 0),
        task('d', '冲突 D', 1, 10, 0, 11, 0),
        task('e', '冲突 E', 1, 13, 0, 14, 0),
        task('f', '冲突 F', 1, 13, 0, 14, 0),
        task('g', '冲突 G', 1, 13, 0, 14, 0),
      ]);

      final WeekTaskBlock a = piecesFor(layout, 'a').single;
      expect(a.startMinute, 9 * 60);
      expect(a.endMinute, 15 * 60);
      expect(
        layout.overlapBlocks.map((WeekOverlapBlock b) => b.countLabel),
        <String>['+4', '+4'],
      );
      expect(
        layout.overlapBlocks.map(
          (WeekOverlapBlock b) => (b.startMinute, b.endMinute),
        ),
        <(double, double)>[(10 * 60, 11 * 60), (13 * 60, 14 * 60)],
      );
      expect(
        layout.overlapBlocks.every((WeekOverlapBlock b) => b.columnIndex == 2),
        isTrue,
      );
    });
  });

  group('半开边界、全天与零时长', () {
    test('weekThreeLane_endpointTouch_startsNewGroup', () {
      final WeekTimeLayout layout = layoutFor(<CalendarTask>[
        task('a', '前一段', 1, 9, 0, 10, 0),
        task('b', '后一段', 1, 10, 0, 11, 0),
      ]);

      expect(layout.overlapBlocks, isEmpty);
      expect(layout.taskBlocks, hasLength(2));
      expect(
        layout.taskBlocks.map((WeekTaskBlock b) => b.columnCount),
        everyElement(1),
      );
      expect(
        layout.taskBlocks.map((WeekTaskBlock b) => b.startMinute),
        <double>[9 * 60, 10 * 60],
      );
    });

    test('weekThreeLane_allDayAndZeroDuration_doNotIncreaseCount', () {
      final WeekTimeLayout layout = layoutFor(<CalendarTask>[
        calendarTask(
          'full',
          '全天任务',
          tuesday,
          end: wednesday,
          status: TaskStatus.ongoing,
        ),
        task('a', '下午 A', 1, 14, 0, 15, 0),
        task('b', '下午 B', 1, 14, 0, 15, 0),
        calendarTask('zero', '零时长', at(1, 15, 0), status: TaskStatus.ongoing),
      ], minVisibleMinutes: 30);

      expect(layout.allDaySegments.single.task.id, 'full');
      expect(layout.overlapBlocks, isEmpty);
      expect(layout.taskBlocks.whereType<WeekTaskBlock>(), isNotEmpty);
      final WeekTaskBlock zero = layout.taskBlocks.singleWhere(
        (WeekTaskBlock block) => block.task.id == 'zero',
      );
      expect(zero.zeroDuration, isTrue);
      expect(zero.columnCount, 1);
      expect(layout.taskBlocks.length, 3, reason: '两个下午任务 + 一个零时长标记');
    });

    test('weekThreeLane_minimumHeight_doesNotChangeCount', () {
      final WeekTimeLayout layout = layoutFor(<CalendarTask>[
        task('a', '短一', 1, 9, 0, 9, 5),
        task('b', '短二', 1, 9, 10, 9, 15),
      ], minVisibleMinutes: 30);

      expect(layout.overlapBlocks, isEmpty);
      final List<WeekTaskBlock> blocks = layout.taskBlocks;
      expect(blocks, hasLength(2));
      expect(
        blocks.every((WeekTaskBlock block) => block.usesMinimumHeight),
        isTrue,
      );
      expect(
        blocks.first.visualEndMinute,
        lessThanOrEqualTo(blocks.last.startMinute),
      );
    });

    test('weekThreeLane_crossDaySegments_withThirdColumnAggregate', () {
      final WeekTimeLayout layout = layoutFor(<CalendarTask>[
        task('a', '跨夜 A', 1, 23, 0, 25, 0),
        task('b', '跨夜 B', 1, 23, 30, 24, 30),
        task('c', '跨夜 C', 1, 23, 30, 24, 30),
        task('d', '跨夜 D', 1, 23, 30, 24, 30),
      ]);

      final WeekOverlapBlock overlap = layout.overlapBlocks.first;
      expect(overlap.dayIndex, 1);
      expect(overlap.startMinute, 23 * 60 + 30);
      expect(overlap.endMinute, 24 * 60);
      expect(overlap.count, 4);
      expect(layout.overlapBlocks.last.dayIndex, 2);
      expect(layout.overlapBlocks.last.startMinute, 0);
      expect(layout.overlapBlocks.last.endMinute, 30);
      expect(layout.overlapBlocks.last.count, 4);
    });
  });
}
