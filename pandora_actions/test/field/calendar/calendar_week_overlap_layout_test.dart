import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/ui/task_status.dart';
import 'package:pandora_actions/field/features/calendar/calendar_models.dart';
import 'package:pandora_actions/field/features/calendar/calendar_week_time_layout.dart';

import 'calendar_test_support.dart';

/// 周视图「重叠聚合」布局测试。
///
/// 契约（openspec `frontend--field-calendar`）：
/// * `WeekTimeSegment` 是源片段，每任务每日最多一条；
/// * `WeekTimeLayout.blocks` 按真实半开区间边界切块；
/// * 活动任务 1 条 → 全宽普通块；≥2 条 → 全宽 `+n`，n 为该段任务总数；
/// * 同一长任务可被多个不连续冲突段切开，中间普通块保留；
/// * 端点、最小矩形、零时长与全天不伪造冲突计数。
void main() {
  test('adjacentHalfHourBlocks_doNotOverlapVisualOrHitRegions', () {
    final DateTime day = DateTime.utc(2026, 9, 14);
    final WeekTimeLayout result = CalendarWeekTimeLayout.compute(
      weekStart: day,
      minVisibleMinutes: 50,
      tasks: [
        calendarTask(
          'a',
          'A',
          DateTime.utc(2026, 9, 14, 9),
          end: DateTime.utc(2026, 9, 14, 9, 30),
        ),
        calendarTask(
          'b',
          'B',
          DateTime.utc(2026, 9, 14, 9, 30),
          end: DateTime.utc(2026, 9, 14, 10),
        ),
      ],
    );
    expect(result.overlapBlocks, isEmpty);
    expect(result.blocks, hasLength(2));
    expect(result.blocks.first.visualEndMinute, 570);
    expect(
      result.blocks.first.visualEndMinute,
      lessThanOrEqualTo(result.blocks.last.visualStartMinute),
    );
    expect(result.blocks.first.startMinute, 540);
    expect(result.blocks.last.startMinute, 570);
  });
  final DateTime monday = DateTime.utc(2026, 9, 14);
  final DateTime tuesday = DateTime.utc(2026, 9, 15);
  final DateTime wednesday = DateTime.utc(2026, 9, 16);

  DateTime at(int hour, [int minute = 0]) =>
      DateTime.utc(2026, 9, 15, hour, minute);

  WeekTimeLayout layoutFor(
    Iterable<CalendarTask> tasks, {
    double minVisibleMinutes = 0,
  }) => CalendarWeekTimeLayout.compute(
    weekStart: monday,
    tasks: tasks,
    minVisibleMinutes: minVisibleMinutes,
  );

  List<(int, int)> piecesFor(
    WeekTimeLayout layout,
    String taskId, {
    DateTime? day,
  }) => <(int, int)>[
    for (final WeekTaskBlock block in layout.blocks.whereType<WeekTaskBlock>())
      if (!block.zeroDuration &&
          block.task.id == taskId &&
          (day == null || block.day == day))
        (block.startMinute.round(), block.endMinute.round()),
  ];

  CalendarTask task(
    String id,
    String title,
    int hour,
    int minute,
    int endHour,
    int endMinute,
  ) => calendarTask(
    id,
    title,
    at(hour, minute),
    end: at(endHour, endMinute),
    status: TaskStatus.ongoing,
  );

  group('重叠区段按真实起止边界拆分', () {
    test('部分重叠只拆出冲突段，被完全覆盖的任务没有普通条', () {
      final WeekTimeLayout layout = layoutFor(<CalendarTask>[
        task('a', '长任务 A', 9, 0, 14, 0),
        task('b', '被覆盖 B', 10, 0, 11, 0),
      ]);

      expect(piecesFor(layout, 'a'), <(int, int)>[(540, 600), (660, 840)]);
      expect(
        piecesFor(layout, 'b'),
        isEmpty,
        reason: '10:00–11:00 的 B 完全被 A 覆盖，只应出现在 +2 聚合块中',
      );
      final WeekOverlapBlock overlap = layout.overlapBlocks.single;
      expect(overlap.startMinute, 600);
      expect(overlap.endMinute, 660);
      expect(overlap.count, 2);
      expect(overlap.countLabel, '+2');
      expect(overlap.tasks.map((CalendarTask task) => task.id), <String>[
        'a',
        'b',
      ]);
    });

    test('多个分离冲突各自分段，不合并成一条长冲突', () {
      final WeekTimeLayout layout = layoutFor(<CalendarTask>[
        task('a', '长任务 A', 9, 0, 14, 0),
        task('b', '冲突 B', 10, 0, 11, 0),
        task('c', '冲突 C', 12, 0, 13, 0),
      ]);

      expect(piecesFor(layout, 'a'), <(int, int)>[
        (540, 600),
        (660, 720),
        (780, 840),
      ]);
      expect(piecesFor(layout, 'b'), isEmpty);
      expect(piecesFor(layout, 'c'), isEmpty);
      expect(
        layout.overlapBlocks
            .map(
              (WeekOverlapBlock block) =>
                  (block.startMinute.round(), block.endMinute.round()),
            )
            .toList(),
        <(int, int)>[(600, 660), (720, 780)],
      );
    });

    test('传递重叠按三个真实边界分段，不完全覆盖的尾段保留', () {
      final WeekTimeLayout layout = layoutFor(<CalendarTask>[
        task('a', '长任务 A', 9, 0, 14, 0),
        task('b', '冲突 B', 10, 0, 11, 0),
        task('c', '冲突 C', 10, 30, 11, 30),
      ]);

      expect(piecesFor(layout, 'a'), <(int, int)>[(540, 600), (690, 840)]);
      expect(piecesFor(layout, 'b'), isEmpty);
      expect(piecesFor(layout, 'c'), isEmpty);
      expect(
        layout.overlapBlocks
            .map((WeekOverlapBlock block) => block.count)
            .toList(),
        <int>[2, 3, 2],
      );
      expect(
        layout.overlapBlocks
            .map(
              (WeekOverlapBlock block) =>
                  (block.startMinute.round(), block.endMinute.round()),
            )
            .toList(),
        <(int, int)>[(600, 630), (630, 660), (660, 690)],
      );
    });

    test('weekGrid_sameDayMultiplePieces_withPlus2', () {
      final WeekTimeLayout layout = layoutFor(<CalendarTask>[
        task('a', '长任务 A', 9, 0, 14, 0),
        task('b', '冲突 B', 10, 0, 11, 0),
        task('c', '冲突 C', 12, 0, 13, 0),
        task('d', '冲突 D', 12, 30, 13, 0),
      ]);

      expect(piecesFor(layout, 'a'), <(int, int)>[
        (540, 600),
        (660, 720),
        (780, 840),
      ]);
      for (final String id in <String>['b', 'c', 'd']) {
        expect(piecesFor(layout, id), isEmpty);
      }
      expect(
        layout.overlapBlocks
            .map(
              (WeekOverlapBlock block) =>
                  (block.startMinute.round(), block.endMinute.round()),
            )
            .toList(),
        <(int, int)>[(600, 660), (720, 750), (750, 780)],
      );
      expect(
        layout.overlapBlocks.map((WeekOverlapBlock block) => block.count),
        <int>[2, 2, 3],
      );
    });

    test('完全相同的时段只保留聚合区段，不保留任一任务普通条', () {
      final WeekTimeLayout layout = layoutFor(<CalendarTask>[
        task('a', '完全重叠 A', 9, 0, 10, 0),
        task('b', '完全重叠 B', 9, 0, 10, 0),
      ]);

      expect(
        layout.blocks.whereType<WeekTaskBlock>(),
        isEmpty,
        reason: '两条任务都被冲突区段完全覆盖，画面上只应出现一个 +2',
      );
      final WeekOverlapBlock overlap = layout.overlapBlocks.single;
      expect(overlap.count, 2);
      expect(overlap.timeRangeLabel, '09:00–10:00');
    });

    test('三条完全重叠同样不保留普通条', () {
      final WeekTimeLayout layout = layoutFor(<CalendarTask>[
        task('a', '完全重叠 A', 9, 0, 10, 0),
        task('b', '完全重叠 B', 9, 0, 10, 0),
        task('c', '完全重叠 C', 9, 0, 10, 0),
      ]);

      expect(layout.blocks.whereType<WeekTaskBlock>(), isEmpty);
      expect(layout.overlapBlocks.single.count, 3);
    });

    test('端点相接不算重叠，两个任务都保留普通条', () {
      final WeekTimeLayout layout = layoutFor(<CalendarTask>[
        task('a', '前一段', 9, 0, 10, 0),
        task('b', '后一段', 10, 0, 11, 0),
      ]);

      expect(piecesFor(layout, 'a'), <(int, int)>[(540, 600)]);
      expect(piecesFor(layout, 'b'), <(int, int)>[(600, 660)]);
      expect(layout.overlapBlocks, isEmpty);
    });

    test('weekOverlap_normalIntersection_counts', () {
      final WeekTimeLayout layout = layoutFor(<CalendarTask>[
        task('a', '前一段 A', 9, 0, 11, 0),
        task('b', '后一段 B', 10, 0, 12, 0),
      ]);

      expect(piecesFor(layout, 'a'), <(int, int)>[(540, 600)]);
      expect(piecesFor(layout, 'b'), <(int, int)>[(660, 720)]);
      final WeekOverlapBlock overlap = layout.overlapBlocks.single;
      expect(overlap.startMinute, 600);
      expect(overlap.endMinute, 660);
      expect(overlap.count, 2);
      expect(overlap.tasks.map((CalendarTask task) => task.id), <String>[
        'a',
        'b',
      ]);
    });
  });

  group('午夜、零时长与全天不混淆', () {
    test('跨午夜重叠在每天分别分段，结束午夜不产生次日零时长', () {
      final WeekTimeLayout layout = layoutFor(<CalendarTask>[
        task('a', '跨夜长任务', 23, 0, 25, 0),
        task('b', '跨夜冲突', 23, 30, 24, 30),
      ]);

      expect(piecesFor(layout, 'a', day: tuesday), <(int, int)>[(1380, 1410)]);
      expect(piecesFor(layout, 'a', day: wednesday), <(int, int)>[(30, 60)]);
      expect(piecesFor(layout, 'b'), isEmpty);
      expect(
        layout.overlapBlocks
            .map(
              (WeekOverlapBlock block) => (
                block.dayIndex,
                block.startMinute.round(),
                block.endMinute.round(),
              ),
            )
            .toList(),
        <(int, int, int)>[(1, 1410, 1440), (2, 0, 30)],
      );
      for (final WeekTimeSegment segment in layout.segments) {
        expect(
          segment.endMinute,
          greaterThan(segment.startMinute),
          reason: '午夜切片不得产生零长度正时长片段',
        );
      }
    });

    test('零时长标记不参与重叠拆分，也不虚构时长', () {
      final WeekTimeLayout layout = layoutFor(<CalendarTask>[
        task('a', '完全重叠 A', 9, 0, 10, 0),
        task('b', '完全重叠 B', 9, 0, 10, 0),
        calendarTask('zero', '零时长', at(9, 30), status: TaskStatus.ongoing),
      ], minVisibleMinutes: 20);

      expect(piecesFor(layout, 'a'), isEmpty);
      expect(piecesFor(layout, 'b'), isEmpty);
      final WeekTaskBlock zero = layout.blocks
          .whereType<WeekTaskBlock>()
          .singleWhere((WeekTaskBlock block) => block.task.id == 'zero');
      expect(zero.zeroDuration, isTrue);
      expect(zero.startMinute, 9 * 60 + 30);
      expect(zero.endMinute, 9 * 60 + 30);
      expect(zero.visualEndMinute, greaterThan(zero.endMinute));
      expect(layout.overlapBlocks.single.count, 2);
    });

    test('完整全天任务不参与下方冲突，也不因冲突被拆成普通条', () {
      final WeekTimeLayout layout = layoutFor(<CalendarTask>[
        calendarTask(
          'full',
          '全天任务',
          DateTime.utc(2026, 9, 15),
          end: DateTime.utc(2026, 9, 16),
          status: TaskStatus.ongoing,
        ),
        task('a', '完全重叠 A', 9, 0, 10, 0),
        task('b', '完全重叠 B', 9, 0, 10, 0),
      ]);

      expect(layout.allDaySegments.single.task.id, 'full');
      expect(piecesFor(layout, 'full'), isEmpty, reason: '完整全天只进顶部固定全天区');
      expect(
        piecesFor(layout, 'a'),
        isEmpty,
        reason: '下方 A/B 的 +2 不应把全天任务算进冲突',
      );
      expect(piecesFor(layout, 'b'), isEmpty);
      expect(layout.overlapBlocks.single.count, 2);
    });

    test('只有冲突区段时初始滚动仍取源片段最早顶部', () {
      final WeekTimeLayout layout = layoutFor(<CalendarTask>[
        task('a', '早班 A', 5, 0, 6, 0),
        task('b', '早班 B', 5, 0, 6, 0),
      ]);

      expect(
        layout.initialScrollMinute,
        5 * 60,
        reason: '即使没有普通条，+2 冲突段也是本周最早可见内容',
      );
    });
  });
}
