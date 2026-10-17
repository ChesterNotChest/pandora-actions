import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';
import 'package:pandora_actions/field/features/calendar/calendar_date_math.dart';
import 'package:pandora_actions/field/features/calendar/calendar_layout.dart';
import 'package:pandora_actions/field/features/calendar/calendar_models.dart';

import 'calendar_test_support.dart';

void main() {
  final DateTime monday = DateTime(2026, 8, 31); // 2026-09-01 所在周的周一

  group('排序沿用 backend--task 的查询口径', () {
    test('进行中先于已关闭，即使已关闭任务截止时间更近', () {
      final CalendarTask ongoing = calendarTask(
        'ongoing',
        '进行中任务',
        DateTime(2026, 9, 10),
        end: DateTime(2026, 9, 30),
        status: TaskStatus.ongoing,
        createdAt: DateTime(2026, 9, 1),
      );
      final CalendarTask closed = calendarTask(
        'closed',
        '已关闭任务',
        DateTime(2026, 9, 10),
        end: DateTime(2026, 9, 11),
        status: TaskStatus.closed,
        createdAt: DateTime(2026, 9, 2),
      );

      expect(
        CalendarTaskLayout.sortTasks(<CalendarTask>[closed, ongoing])
            .map((CalendarTask task) => task.id)
            .toList(),
        <String>['ongoing', 'closed'],
      );
    });

    test('同组内结束时间近者先，再创建时间新者先，最后任务 id 兜底', () {
      final CalendarTask later = calendarTask(
        'c',
        '截止较晚',
        DateTime(2026, 9, 1),
        end: DateTime(2026, 9, 20),
        status: TaskStatus.ongoing,
        createdAt: DateTime(2026, 9, 1),
      );
      final CalendarTask earlier = calendarTask(
        'b',
        '截止较早',
        DateTime(2026, 9, 1),
        end: DateTime(2026, 9, 5),
        status: TaskStatus.ongoing,
        createdAt: DateTime(2026, 9, 1),
      );
      final CalendarTask sameEndNewer = calendarTask(
        'a',
        '同截止但更新',
        DateTime(2026, 9, 1),
        end: DateTime(2026, 9, 5),
        status: TaskStatus.ongoing,
        createdAt: DateTime(2026, 9, 8),
      );

      expect(
        CalendarTaskLayout.sortTasks(<CalendarTask>[
          later,
          earlier,
          sameEndNewer,
        ]).map((CalendarTask task) => task.id).toList(),
        <String>['a', 'b', 'c'],
      );
    });

    test('结束时间与创建时间都相同时按任务 id 得到确定顺序', () {
      final CalendarTask first = calendarTask(
        'b-task',
        'B',
        DateTime(2026, 9, 1),
        end: DateTime(2026, 9, 5),
        status: TaskStatus.ongoing,
        createdAt: DateTime(2026, 9, 1),
      );
      final CalendarTask second = calendarTask(
        'a-task',
        'A',
        DateTime(2026, 9, 1),
        end: DateTime(2026, 9, 5),
        status: TaskStatus.ongoing,
        createdAt: DateTime(2026, 9, 1),
      );

      final List<String> once = CalendarTaskLayout.sortTasks(<CalendarTask>[
        first,
        second,
      ]).map((CalendarTask task) => task.id).toList();
      final List<String> twice = CalendarTaskLayout.sortTasks(<CalendarTask>[
        second,
        first,
      ]).map((CalendarTask task) => task.id).toList();

      expect(once, <String>['a-task', 'b-task']);
      expect(twice, once, reason: '同一输入两次查询得到同一顺序');
    });

    test('待审核与已驳回不伪装成已关闭，排在已关闭之前', () {
      final CalendarTask pending = calendarTask(
        'pending',
        '待审核',
        DateTime(2026, 9, 10),
        status: TaskStatus.pendingReview,
        createdAt: DateTime(2026, 9, 1),
      );
      final CalendarTask rejected = calendarTask(
        'rejected',
        '已驳回',
        DateTime(2026, 9, 10),
        status: TaskStatus.rejected,
        createdAt: DateTime(2026, 9, 1),
      );
      final CalendarTask closed = calendarTask(
        'closed',
        '已关闭',
        DateTime(2026, 9, 10),
        status: TaskStatus.closed,
        createdAt: DateTime(2026, 9, 1),
      );

      final List<String> order = CalendarTaskLayout.sortTasks(<CalendarTask>[
        closed,
        rejected,
        pending,
      ]).map((CalendarTask task) => task.id).toList();

      expect(order.last, 'closed');
      expect(order.sublist(0, 2).toSet(), <String>{'pending', 'rejected'});
    });
  });

  group('任务日期归属', () {
    test('跨天任务覆盖范围内的每一天，范围外不出现', () {
      final CalendarTask spanning = calendarTask(
        'span',
        '跨天任务',
        DateTime(2026, 9, 1),
        end: DateTime(2026, 9, 3),
        status: TaskStatus.ongoing,
      );

      expect(spanning.covers(DateTime(2026, 9, 1)), isTrue);
      expect(spanning.covers(DateTime(2026, 9, 2)), isTrue);
      expect(spanning.covers(DateTime(2026, 9, 3)), isTrue);
      expect(spanning.covers(DateTime(2026, 8, 31)), isFalse);
      expect(spanning.covers(DateTime(2026, 9, 4)), isFalse);
      expect(spanning.spanDays, 3);
    });

    test('按范围取交集任务', () {
      final List<CalendarTask> tasks = <CalendarTask>[
        calendarTask(
          'before',
          '之前',
          DateTime(2026, 8, 20),
          end: DateTime(2026, 8, 25),
        ),
        calendarTask('inside', '范围内', DateTime(2026, 9, 2)),
        calendarTask(
          'cross',
          '跨界',
          DateTime(2026, 8, 30),
          end: DateTime(2026, 9, 2),
        ),
        calendarTask('after', '之后', DateTime(2026, 9, 20)),
      ];

      expect(
        CalendarTaskLayout.tasksInRange(
          tasks,
          monday,
          DateTime(2026, 9, 6),
        ).map((CalendarTask task) => task.id).toList(),
        <String>['cross', 'inside'],
      );
    });
  });

  group('月格摘要：最多三个任务行', () {
    final DateTime day = DateTime(2026, 9, 10);

    List<CalendarTask> tasks(int count) => <CalendarTask>[
      for (int index = 1; index <= count; index++)
        calendarTask(
          't$index',
          '任务$index',
          day,
          status: TaskStatus.ongoing,
          createdAt: DateTime(2026, 9, index),
        ),
    ];

    test('0、1、2、3 条都不显示省略号提示', () {
      for (final int count in <int>[0, 1, 2, 3]) {
        final MonthCellSummary summary = CalendarTaskLayout.monthCell(
          day,
          tasks(count),
        );
        expect(summary.rows.length, count, reason: '$count 条任务');
        expect(summary.hiddenCount, 0, reason: '$count 条任务');
        expect(summary.hasHidden, isFalse, reason: '$count 条任务');
      }
    });

    test('5 条任务显示前 3 行 + 下方省略号提示，剩余 2 条不显示计数写法', () {
      final MonthCellSummary summary = CalendarTaskLayout.monthCell(
        day,
        tasks(5),
      );

      expect(summary.rows.length, MonthCellSummary.maxRows);
      expect(summary.hiddenCount, 2);
      expect(summary.hasHidden, isTrue);
      // 前 3 条按既有顺序（创建时间新者先）。
      expect(
        summary.rows.map((CalendarTask task) => task.id).toList(),
        <String>['t5', 't4', 't3'],
      );
    });

    test('计数按任务条目而不是标题折成的文字行数', () {
      final List<CalendarTask> two = <CalendarTask>[
        calendarTask(
          'long',
          List<String>.filled(6, '这是一条非常长的任务名称').join(),
          day,
          status: TaskStatus.ongoing,
          createdAt: DateTime(2026, 9, 2),
        ),
        calendarTask(
          'short',
          '短',
          day,
          status: TaskStatus.ongoing,
          createdAt: DateTime(2026, 9, 1),
        ),
      ];

      final MonthCellSummary summary = CalendarTaskLayout.monthCell(day, two);

      expect(summary.rows.length, 2);
      expect(summary.hasHidden, isFalse);
    });

    test('整月网格的每格摘要只含覆盖该日的任务', () {
      final CalendarMonthGrid grid = CalendarDateMath.monthGrid(
        DateTime(2026, 9),
      );
      final List<CalendarTask> data = <CalendarTask>[
        calendarTask(
          'a',
          'A',
          DateTime(2026, 9, 1),
          end: DateTime(2026, 9, 2),
          status: TaskStatus.ongoing,
        ),
        calendarTask(
          'b',
          'B',
          DateTime(2026, 9, 2),
          status: TaskStatus.ongoing,
        ),
      ];

      final Map<DateTime, MonthCellSummary> summaries =
          CalendarTaskLayout.monthSummaries(grid, data);

      expect(
        summaries[DateTime(2026, 9, 1)]!.rows.map((CalendarTask t) => t.id),
        <String>['a'],
      );
      expect(
        summaries[DateTime(2026, 9, 2)]!.rows.map((CalendarTask t) => t.id),
        <String>['a', 'b'],
      );
      expect(summaries[DateTime(2026, 9, 3)]!.rows, isEmpty);
    });
  });

  group('周视图任务条布局', () {
    test('日期范围互不重叠的条合并在同一行，按起始日期从左到右', () {
      final WeekBarLayout layout = CalendarTaskLayout.weekLayout(
        weekStart: monday,
        tasks: <CalendarTask>[
          calendarTask(
            'a',
            'A',
            DateTime(2026, 8, 31),
            end: DateTime(2026, 9, 1),
            status: TaskStatus.ongoing,
          ),
          calendarTask(
            'b',
            'B',
            DateTime(2026, 9, 2),
            status: TaskStatus.ongoing,
          ),
          calendarTask(
            'c',
            'C',
            DateTime(2026, 9, 3),
            end: DateTime(2026, 9, 4),
            status: TaskStatus.ongoing,
          ),
        ],
      );

      expect(layout.rowCount, 1);
      expect(
        layout.barsInRow(0).map((WeekBar bar) => bar.task.id).toList(),
        <String>['a', 'b', 'c'],
      );
      expect(
        layout.barsInRow(0).map((WeekBar bar) => bar.startColumn).toList(),
        <int>[0, 2, 3],
      );
    });

    test('确实重叠的条各占一行，行数由实际需要决定', () {
      final WeekBarLayout layout = CalendarTaskLayout.weekLayout(
        weekStart: monday,
        tasks: <CalendarTask>[
          calendarTask(
            'a',
            'A',
            DateTime(2026, 8, 31),
            end: DateTime(2026, 9, 1),
            status: TaskStatus.ongoing,
          ),
          calendarTask(
            'b',
            'B',
            DateTime(2026, 9, 2),
            status: TaskStatus.ongoing,
          ),
          calendarTask(
            'c',
            'C',
            DateTime(2026, 9, 3),
            end: DateTime(2026, 9, 4),
            status: TaskStatus.ongoing,
          ),
          calendarTask(
            'd',
            'D',
            DateTime(2026, 9, 4),
            end: DateTime(2026, 9, 6),
            status: TaskStatus.ongoing,
          ),
        ],
      );

      expect(layout.rowCount, 2);
      expect(
        layout.barsInRow(0).map((WeekBar bar) => bar.task.id).toList(),
        <String>['a', 'b', 'c'],
      );
      expect(
        layout.barsInRow(1).map((WeekBar bar) => bar.task.id).toList(),
        <String>['d'],
      );
    });

    test('绘制层级：跨度大的在下层，跨度相同按清单顺序（后出现者在上层）', () {
      final WeekBarLayout layout = CalendarTaskLayout.weekLayout(
        weekStart: monday,
        tasks: <CalendarTask>[
          calendarTask(
            'short',
            '短',
            DateTime(2026, 9, 3),
            end: DateTime(2026, 9, 4),
            status: TaskStatus.ongoing,
          ),
          calendarTask(
            'long',
            '长',
            DateTime(2026, 8, 31),
            end: DateTime(2026, 9, 6),
            status: TaskStatus.ongoing,
          ),
          calendarTask(
            'same1',
            '同跨度1',
            DateTime(2026, 9, 1),
            end: DateTime(2026, 9, 2),
            status: TaskStatus.ongoing,
          ),
          calendarTask(
            'same2',
            '同跨度2',
            DateTime(2026, 9, 2),
            end: DateTime(2026, 9, 3),
            status: TaskStatus.ongoing,
          ),
        ],
      );

      final Map<String, int> paint = <String, int>{
        for (final WeekBar bar in layout.bars) bar.task.id: bar.paintIndex,
      };

      // 跨度最大（7 列）在最下层。
      expect(paint['long'], 0);
      // 跨度小（2 列）的短任务画在长任务之上。
      expect(paint['short']! > paint['long']!, isTrue);
      // 跨度相同时，清单里先出现的先绘制（在下层）。
      expect(paint['same1']! < paint['same2']!, isTrue);
    });

    test('条被裁剪到本周列范围，长度只由覆盖日期决定', () {
      final WeekBarLayout layout = CalendarTaskLayout.weekLayout(
        weekStart: monday,
        tasks: <CalendarTask>[
          calendarTask(
            'before',
            '周前开始',
            DateTime(2026, 8, 20),
            end: DateTime(2026, 9, 2),
            status: TaskStatus.ongoing,
          ),
          calendarTask(
            'after',
            '周后结束',
            DateTime(2026, 9, 5),
            end: DateTime(2026, 9, 20),
            status: TaskStatus.ongoing,
          ),
          calendarTask(
            'whole',
            '整周',
            DateTime(2026, 8, 1),
            end: DateTime(2026, 10, 1),
            status: TaskStatus.ongoing,
          ),
        ],
      );

      final Map<String, WeekBar> bars = <String, WeekBar>{
        for (final WeekBar bar in layout.bars) bar.task.id: bar,
      };

      expect(bars['before']!.startColumn, 0);
      expect(bars['before']!.endColumn, 2);
      expect(bars['after']!.startColumn, 5);
      expect(bars['after']!.endColumn, 6);
      expect(bars['whole']!.startColumn, 0);
      expect(bars['whole']!.endColumn, 6);
      expect(bars['whole']!.spanColumns, 7);
      // 大跨度在下层。
      expect(bars['whole']!.paintIndex, 0);
    });

    test('同一行永远不出现重叠的条', () {
      final WeekBarLayout layout = CalendarTaskLayout.weekLayout(
        weekStart: monday,
        tasks: <CalendarTask>[
          for (int index = 0; index < 7; index++)
            calendarTask(
              'd$index',
              '第$index天',
              DateTime(2026, 8, 31 + index),
              status: TaskStatus.ongoing,
            ),
        ],
      );

      expect(layout.rowCount, 1);
      for (final WeekBar bar in layout.bars) {
        expect(bar.row, 0);
        expect(bar.spanColumns, 1);
      }
    });

    test('一周没有任何任务时为空布局', () {
      final WeekBarLayout layout = CalendarTaskLayout.weekLayout(
        weekStart: monday,
        tasks: <CalendarTask>[
          calendarTask(
            'outside',
            '范围外',
            DateTime(2026, 10, 1),
            status: TaskStatus.ongoing,
          ),
        ],
      );

      expect(layout.rowCount, 0);
      expect(layout.bars, isEmpty);
      expect(layout.maxSpanColumns, 0);
    });
  });
}
