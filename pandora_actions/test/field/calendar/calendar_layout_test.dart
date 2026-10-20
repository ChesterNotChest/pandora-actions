import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';
import 'package:pandora_actions/field/features/calendar/calendar_date_math.dart';
import 'package:pandora_actions/field/features/calendar/calendar_layout.dart';
import 'package:pandora_actions/field/features/calendar/calendar_models.dart';

import 'calendar_test_support.dart';

void main() {
  final DateTime monday = DateTime.utc(2026, 8, 31); // 2026-09-01 所在周的周一

  group('排序沿用 backend--task 的查询口径', () {
    test('进行中先于已关闭，即使已关闭任务截止时间更近', () {
      final CalendarTask ongoing = calendarTask(
        'ongoing',
        '进行中任务',
        DateTime.utc(2026, 9, 10),
        end: DateTime.utc(2026, 9, 30),
        status: TaskStatus.ongoing,
        createdAt: DateTime.utc(2026, 9, 1),
      );
      final CalendarTask closed = calendarTask(
        'closed',
        '已关闭任务',
        DateTime.utc(2026, 9, 10),
        end: DateTime.utc(2026, 9, 11),
        status: TaskStatus.closed,
        createdAt: DateTime.utc(2026, 9, 2),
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
        DateTime.utc(2026, 9, 1),
        end: DateTime.utc(2026, 9, 20),
        status: TaskStatus.ongoing,
        createdAt: DateTime.utc(2026, 9, 1),
      );
      final CalendarTask earlier = calendarTask(
        'b',
        '截止较早',
        DateTime.utc(2026, 9, 1),
        end: DateTime.utc(2026, 9, 5),
        status: TaskStatus.ongoing,
        createdAt: DateTime.utc(2026, 9, 1),
      );
      final CalendarTask sameEndNewer = calendarTask(
        'a',
        '同截止但更新',
        DateTime.utc(2026, 9, 1),
        end: DateTime.utc(2026, 9, 5),
        status: TaskStatus.ongoing,
        createdAt: DateTime.utc(2026, 9, 8),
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
        DateTime.utc(2026, 9, 1),
        end: DateTime.utc(2026, 9, 5),
        status: TaskStatus.ongoing,
        createdAt: DateTime.utc(2026, 9, 1),
      );
      final CalendarTask second = calendarTask(
        'a-task',
        'A',
        DateTime.utc(2026, 9, 1),
        end: DateTime.utc(2026, 9, 5),
        status: TaskStatus.ongoing,
        createdAt: DateTime.utc(2026, 9, 1),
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
        DateTime.utc(2026, 9, 10),
        status: TaskStatus.pendingReview,
        createdAt: DateTime.utc(2026, 9, 1),
      );
      final CalendarTask rejected = calendarTask(
        'rejected',
        '已驳回',
        DateTime.utc(2026, 9, 10),
        status: TaskStatus.rejected,
        createdAt: DateTime.utc(2026, 9, 1),
      );
      final CalendarTask closed = calendarTask(
        'closed',
        '已关闭',
        DateTime.utc(2026, 9, 10),
        status: TaskStatus.closed,
        createdAt: DateTime.utc(2026, 9, 1),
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
        DateTime.utc(2026, 9, 1),
        end: DateTime.utc(2026, 9, 3),
        status: TaskStatus.ongoing,
      );

      expect(spanning.covers(DateTime.utc(2026, 9, 1)), isTrue);
      expect(spanning.covers(DateTime.utc(2026, 9, 2)), isTrue);
      expect(spanning.covers(DateTime.utc(2026, 9, 3)), isTrue);
      expect(spanning.covers(DateTime.utc(2026, 8, 31)), isFalse);
      expect(spanning.covers(DateTime.utc(2026, 9, 4)), isFalse);
      expect(spanning.spanDays, 3);
    });

    test('按范围取交集任务', () {
      final List<CalendarTask> tasks = <CalendarTask>[
        calendarTask(
          'before',
          '之前',
          DateTime.utc(2026, 8, 20),
          end: DateTime.utc(2026, 8, 25),
        ),
        calendarTask('inside', '范围内', DateTime.utc(2026, 9, 2)),
        calendarTask(
          'cross',
          '跨界',
          DateTime.utc(2026, 8, 30),
          end: DateTime.utc(2026, 9, 2),
        ),
        calendarTask('after', '之后', DateTime.utc(2026, 9, 20)),
      ];

      expect(
        CalendarTaskLayout.tasksInRange(
          tasks,
          monday,
          DateTime.utc(2026, 9, 6),
        ).map((CalendarTask task) => task.id).toList(),
        <String>['cross', 'inside'],
      );
    });
  });

  group('月格摘要：最多三个任务行', () {
    final DateTime day = DateTime.utc(2026, 9, 10);

    List<CalendarTask> tasks(int count) => <CalendarTask>[
      for (int index = 1; index <= count; index++)
        calendarTask(
          't$index',
          '任务$index',
          day,
          status: TaskStatus.ongoing,
          createdAt: DateTime.utc(2026, 9, index),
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
          createdAt: DateTime.utc(2026, 9, 2),
        ),
        calendarTask(
          'short',
          '短',
          day,
          status: TaskStatus.ongoing,
          createdAt: DateTime.utc(2026, 9, 1),
        ),
      ];

      final MonthCellSummary summary = CalendarTaskLayout.monthCell(day, two);

      expect(summary.rows.length, 2);
      expect(summary.hasHidden, isFalse);
    });

    test('整月网格的每格摘要只含覆盖该日的任务', () {
      final CalendarMonthGrid grid = CalendarDateMath.monthGrid(
        DateTime.utc(2026, 9),
      );
      final List<CalendarTask> data = <CalendarTask>[
        calendarTask(
          'a',
          'A',
          DateTime.utc(2026, 9, 1),
          end: DateTime.utc(2026, 9, 2),
          status: TaskStatus.ongoing,
        ),
        calendarTask(
          'b',
          'B',
          DateTime.utc(2026, 9, 2),
          status: TaskStatus.ongoing,
        ),
      ];

      final Map<DateTime, MonthCellSummary> summaries =
          CalendarTaskLayout.monthSummaries(grid, data);

      expect(
        summaries[DateTime.utc(2026, 9, 1)]!.rows.map((CalendarTask t) => t.id),
        <String>['a'],
      );
      expect(
        summaries[DateTime.utc(2026, 9, 2)]!.rows.map((CalendarTask t) => t.id),
        <String>['a', 'b'],
      );
      expect(summaries[DateTime.utc(2026, 9, 3)]!.rows, isEmpty);
    });
  });

  group('月视图连续跨天条布局', () {
    final CalendarMonthGrid grid = CalendarDateMath.monthGrid(
      DateTime.utc(2026, 10),
    );

    test('同一周跨天任务只生成一根连续条，不按天拆成多个 pill', () {
      final MonthBandLayout layout = CalendarTaskLayout.monthBandLayout(
        grid: grid,
        tasks: <CalendarTask>[
          calendarTask(
            'span',
            '跨天',
            DateTime.utc(2026, 10, 5),
            end: DateTime.utc(2026, 10, 7),
            status: TaskStatus.ongoing,
          ),
        ],
      );
      final List<MonthBandSegment> segments = layout.segments
          .where((MonthBandSegment s) => s.task.id == 'span')
          .toList();

      expect(segments.length, 1);
      expect(segments.single.weekIndex, 1);
      expect(segments.single.startColumn, 0);
      expect(segments.single.endColumn, 2);
      expect(segments.single.firstVisibleDay, DateTime.utc(2026, 10, 5));
      expect(segments.single.lastVisibleDay, DateTime.utc(2026, 10, 7));
    });

    test('跨周任务在周边界分成两根条，并标注续接方向', () {
      final MonthBandLayout layout = CalendarTaskLayout.monthBandLayout(
        grid: grid,
        tasks: <CalendarTask>[
          calendarTask(
            'cross-week',
            '跨周',
            DateTime.utc(2026, 10, 9),
            end: DateTime.utc(2026, 10, 14),
            status: TaskStatus.ongoing,
          ),
        ],
      );
      final List<MonthBandSegment> segments =
          layout.segments
              .where((MonthBandSegment s) => s.task.id == 'cross-week')
              .toList()
            ..sort((MonthBandSegment a, MonthBandSegment b) {
              return a.weekIndex.compareTo(b.weekIndex);
            });

      expect(segments.length, 2);
      expect(segments[0].weekIndex, 1);
      expect(segments[0].startColumn, 4);
      expect(segments[0].endColumn, 6);
      expect(segments[0].continuesAfter, isTrue);
      expect(segments[1].weekIndex, 2);
      expect(segments[1].startColumn, 0);
      expect(segments[1].endColumn, 2);
      expect(segments[1].continuesBefore, isTrue);
    });

    test('每天只取前 3 条可见；第 4 条只形成省略号，不给它虚构日期', () {
      final List<CalendarTask> tasks = <CalendarTask>[
        for (int index = 1; index <= 4; index++)
          calendarTask(
            't$index',
            '任务$index',
            DateTime.utc(2026, 10, 15),
            status: index == 4 ? TaskStatus.closed : TaskStatus.ongoing,
            createdAt: DateTime.utc(2026, 9, index),
          ),
      ];
      final MonthBandLayout layout = CalendarTaskLayout.monthBandLayout(
        grid: grid,
        tasks: tasks,
      );
      final MonthWeekBands week = layout.weeks[2];
      final Set<String> visible = <String>{
        for (final MonthBandSegment segment in week.segments) segment.task.id,
      };

      expect(week.hiddenHintDays, contains(DateTime.utc(2026, 10, 15)));
      expect(visible, isNot(contains('t4')));
      expect(
        week.segments.where((MonthBandSegment s) => s.task.id == 't4').isEmpty,
        isTrue,
      );
      expect(week.laneCount, lessThanOrEqualTo(MonthCellSummary.maxRows));
    });

    test('同周 segment 按起始列 first-fit 到最多 3 lane，lane 内不重叠', () {
      final MonthBandLayout layout = CalendarTaskLayout.monthBandLayout(
        grid: grid,
        tasks: <CalendarTask>[
          calendarTask(
            'a',
            'A',
            DateTime.utc(2026, 10, 12),
            end: DateTime.utc(2026, 10, 16),
            status: TaskStatus.ongoing,
          ),
          calendarTask(
            'b',
            'B',
            DateTime.utc(2026, 10, 13),
            end: DateTime.utc(2026, 10, 15),
            status: TaskStatus.pendingReview,
          ),
          calendarTask(
            'c',
            'C',
            DateTime.utc(2026, 10, 14),
            end: DateTime.utc(2026, 10, 17),
            status: TaskStatus.rejected,
          ),
        ],
      );
      final MonthWeekBands week = layout.weeks[2];

      expect(week.laneCount, lessThanOrEqualTo(MonthCellSummary.maxRows));
      final Map<int, List<MonthBandSegment>> lanes =
          <int, List<MonthBandSegment>>{};
      for (final MonthBandSegment segment in week.segments) {
        lanes
            .putIfAbsent(segment.lane, () => <MonthBandSegment>[])
            .add(segment);
      }
      for (final List<MonthBandSegment> lane in lanes.values) {
        for (int i = 0; i < lane.length; i++) {
          for (int j = i + 1; j < lane.length; j++) {
            expect(
              lane[i].endColumn < lane[j].startColumn ||
                  lane[j].endColumn < lane[i].startColumn,
              isTrue,
              reason: '同一 lane 的两个 segment 不得重叠',
            );
          }
        }
      }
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
            DateTime.utc(2026, 8, 31),
            end: DateTime.utc(2026, 9, 1),
            status: TaskStatus.ongoing,
          ),
          calendarTask(
            'b',
            'B',
            DateTime.utc(2026, 9, 2),
            status: TaskStatus.ongoing,
          ),
          calendarTask(
            'c',
            'C',
            DateTime.utc(2026, 9, 3),
            end: DateTime.utc(2026, 9, 4),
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

    test('完全包含也分到不同行，绝不互相遮盖', () {
      final WeekBarLayout layout = CalendarTaskLayout.weekLayout(
        weekStart: monday,
        tasks: <CalendarTask>[
          calendarTask(
            'wide',
            '大跨度',
            DateTime.utc(2026, 8, 31),
            end: DateTime.utc(2026, 9, 6),
            status: TaskStatus.ongoing,
            createdAt: DateTime.utc(2026, 9, 1),
          ),
          calendarTask(
            'inner',
            '被包含',
            DateTime.utc(2026, 9, 2),
            end: DateTime.utc(2026, 9, 3),
            status: TaskStatus.rejected,
            createdAt: DateTime.utc(2026, 9, 2),
          ),
        ],
      );

      expect(layout.rowCount, 2, reason: '重叠任务必须向下分到不同行');
      final Map<String, WeekBar> bars = <String, WeekBar>{
        for (final WeekBar bar in layout.bars) bar.task.id: bar,
      };
      expect(bars['wide']!.row, isNot(bars['inner']!.row));
      final bool overlaps =
          bars['wide']!.startColumn <= bars['inner']!.endColumn &&
          bars['inner']!.startColumn <= bars['wide']!.endColumn;
      expect(overlaps, isTrue, reason: '日期范围本身确实重叠');
    });

    test('相同跨度的重叠条也分到不同行', () {
      final WeekBarLayout layout = CalendarTaskLayout.weekLayout(
        weekStart: monday,
        tasks: <CalendarTask>[
          calendarTask(
            'earlier',
            '先出现',
            DateTime.utc(2026, 9, 1),
            end: DateTime.utc(2026, 9, 3),
            status: TaskStatus.ongoing,
            createdAt: DateTime.utc(2026, 9, 1),
          ),
          calendarTask(
            'later',
            '后出现',
            DateTime.utc(2026, 9, 2),
            end: DateTime.utc(2026, 9, 4),
            status: TaskStatus.pendingReview,
            createdAt: DateTime.utc(2026, 9, 2),
          ),
        ],
      );

      expect(layout.rowCount, 2);
      final Map<String, WeekBar> bars = <String, WeekBar>{
        for (final WeekBar bar in layout.bars) bar.task.id: bar,
      };
      expect(bars['earlier']!.spanColumns, bars['later']!.spanColumns);
      expect(bars['earlier']!.row, isNot(bars['later']!.row));
    });

    test('first-fit 搜索全部已有行：后面不冲突的条回填较早的行', () {
      final WeekBarLayout layout = CalendarTaskLayout.weekLayout(
        weekStart: monday,
        tasks: <CalendarTask>[
          calendarTask(
            'a',
            'A',
            DateTime.utc(2026, 8, 31),
            end: DateTime.utc(2026, 9, 1),
            status: TaskStatus.ongoing,
            createdAt: DateTime.utc(2026, 9, 1),
          ),
          calendarTask(
            'b',
            'B',
            DateTime.utc(2026, 9, 1),
            end: DateTime.utc(2026, 9, 2),
            status: TaskStatus.ongoing,
            createdAt: DateTime.utc(2026, 9, 2),
          ),
          calendarTask(
            'c',
            'C',
            DateTime.utc(2026, 9, 5),
            end: DateTime.utc(2026, 9, 6),
            status: TaskStatus.ongoing,
            createdAt: DateTime.utc(2026, 9, 3),
          ),
        ],
      );

      expect(layout.rowCount, 2);
      final Map<String, WeekBar> bars = <String, WeekBar>{
        for (final WeekBar bar in layout.bars) bar.task.id: bar,
      };
      expect(bars['a']!.row, 0);
      expect(bars['b']!.row, 1, reason: 'B 与 A 重叠，另起一行');
      expect(bars['c']!.row, 0, reason: 'C 与 A 不冲突，回填第一条可用行');
    });

    test('单日条不并入跨天条，避免完全遮住同区域任务', () {
      final WeekBarLayout layout = CalendarTaskLayout.weekLayout(
        weekStart: monday,
        tasks: <CalendarTask>[
          calendarTask(
            'wide',
            '整周',
            DateTime.utc(2026, 8, 31),
            end: DateTime.utc(2026, 9, 6),
            status: TaskStatus.ongoing,
          ),
          calendarTask(
            'single',
            '单日',
            DateTime.utc(2026, 9, 3),
            status: TaskStatus.ongoing,
          ),
        ],
      );

      expect(layout.rowCount, 2);
      final WeekBar single = layout.bars.firstWhere(
        (WeekBar bar) => bar.task.id == 'single',
      );
      final WeekBar wide = layout.bars.firstWhere(
        (WeekBar bar) => bar.task.id == 'wide',
      );
      expect(single.row, isNot(wide.row));
    });

    test('条被裁剪到本周列范围，长度只由覆盖日期决定', () {
      final WeekBarLayout layout = CalendarTaskLayout.weekLayout(
        weekStart: monday,
        tasks: <CalendarTask>[
          calendarTask(
            'before',
            '周前开始',
            DateTime.utc(2026, 8, 20),
            end: DateTime.utc(2026, 9, 2),
            status: TaskStatus.ongoing,
          ),
          calendarTask(
            'after',
            '周后结束',
            DateTime.utc(2026, 9, 5),
            end: DateTime.utc(2026, 9, 20),
            status: TaskStatus.ongoing,
          ),
          calendarTask(
            'whole',
            '整周',
            DateTime.utc(2026, 8, 1),
            end: DateTime.utc(2026, 10, 1),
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
    });

    test('七个互不重叠的单日条合并在同一行', () {
      final WeekBarLayout layout = CalendarTaskLayout.weekLayout(
        weekStart: monday,
        tasks: <CalendarTask>[
          for (int index = 0; index < 7; index++)
            calendarTask(
              'd$index',
              '第$index天',
              DateTime.utc(2026, 8, 31 + index),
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
            DateTime.utc(2026, 10, 1),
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
