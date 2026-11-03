import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';
import 'package:pandora_actions/field/features/calendar/calendar_date_math.dart';
import 'package:pandora_actions/field/features/calendar/calendar_layout.dart';
import 'package:pandora_actions/field/features/calendar/calendar_models.dart';
import 'package:pandora_actions/field/features/calendar/calendar_week_time_layout.dart';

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

    test('0、1、2、3 条都不显示 `+n` 提示', () {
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

    test('5 条任务显示前 3 行与隐藏计数 2，UI 由 `+n` 承接', () {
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

    test('长跨度任务优先展示，短任务隐藏数准确', () {
      final DateTime day = DateTime.utc(2026, 10, 15);
      final MonthBandLayout layout = CalendarTaskLayout.monthBandLayout(
        grid: grid,
        tasks: <CalendarTask>[
          for (int i = 0; i < 3; i++)
            calendarTask('short$i', '短任务', day, status: TaskStatus.ongoing),
          calendarTask(
            'long',
            '长任务',
            DateTime.utc(2026, 10, 12),
            end: DateTime.utc(2026, 10, 18),
            status: TaskStatus.ongoing,
          ),
        ],
      );
      final MonthWeekBands week = layout.weeks[2];
      expect(week.segments.any((segment) => segment.task.id == 'long'), isTrue);
      expect(week.hiddenCounts[day], 1);
    });

    test('同跨度使用既有排序，跨月长任务在边界周保持显示', () {
      final DateTime day = DateTime.utc(2026, 10, 30);
      final tasks = <CalendarTask>[
        for (int i = 0; i < 3; i++)
          calendarTask('short$i', '短任务', day, status: TaskStatus.ongoing),
        calendarTask(
          'cross',
          '跨月',
          DateTime.utc(2026, 10, 27),
          end: DateTime.utc(2026, 11, 3),
          status: TaskStatus.ongoing,
        ),
      ];
      final first = CalendarTaskLayout.monthBandLayout(
        grid: grid,
        tasks: tasks,
      );
      final secondGrid = CalendarMonthGrid(
        month: DateTime.utc(2026, 11),
        days: CalendarDateMath.weekDays(DateTime.utc(2026, 10, 26)),
      );
      final boundary = CalendarTaskLayout.monthBandLayout(
        grid: secondGrid,
        tasks: tasks,
      );
      final original = first.segments.firstWhere(
        (segment) => segment.task.id == 'cross',
      );
      final sameWeek = boundary.segments.singleWhere(
        (segment) => segment.task.id == 'cross',
      );
      expect(sameWeek.firstVisibleDay, original.firstVisibleDay);
      expect(sameWeek.lastVisibleDay, original.lastVisibleDay);
      expect(first.weeks[4].hiddenCounts[day], 1);
      final shown = first.segments
          .where((segment) => segment.firstVisibleDay == day)
          .map((segment) => segment.task.id);
      expect(shown, containsAll(<String>['short0', 'short1']));
      expect(shown, isNot(contains('short2')));
    });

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

    test('每天只取前 3 条可见；第 4 条计入隐藏计数，不给它虚构日期', () {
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
      expect(week.hiddenCounts[DateTime.utc(2026, 10, 15)], 1);
      expect(visible, isNot(contains('t4')));
      expect(
        week.segments.where((MonthBandSegment s) => s.task.id == 't4').isEmpty,
        isTrue,
      );
      expect(week.laneCount, lessThanOrEqualTo(MonthCellSummary.maxRows));
    });

    test('跨天条与当天任务共同占用覆盖数，隐藏计数不重复', () {
      final DateTime day = DateTime.utc(2026, 10, 15);
      final MonthBandLayout layout = CalendarTaskLayout.monthBandLayout(
        grid: grid,
        tasks: <CalendarTask>[
          calendarTask(
            'span',
            '跨天',
            DateTime.utc(2026, 10, 14),
            end: DateTime.utc(2026, 10, 16),
            status: TaskStatus.ongoing,
            createdAt: DateTime.utc(2026, 9, 1),
          ),
          for (int index = 1; index <= 3; index++)
            calendarTask(
              't$index',
              '任务$index',
              day,
              status: TaskStatus.ongoing,
              createdAt: DateTime.utc(2026, 9, index + 1),
            ),
        ],
      );
      final MonthWeekBands week = layout.weeks[2];

      // 当天覆盖 4 条（跨天条 + 3 条普通任务），实际画出 3 条；
      // 跨天条只算一次，因此隐藏计数是 1，而不是把跨天条重复累加。
      expect(week.hiddenCounts[day], 1);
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

  group('月视图跨月、跨年与特殊月份', () {
    CalendarTask span(String id, DateTime start, DateTime end) =>
        calendarTask(id, id, start, end: end, status: TaskStatus.ongoing);

    test('跨月任务在月末格里连续，月末后在次月网格续接', () {
      final CalendarTask task = span(
        'cross-month',
        DateTime.utc(2026, 10, 26),
        DateTime.utc(2026, 11, 8),
      );

      final MonthBandLayout october = CalendarTaskLayout.monthBandLayout(
        grid: CalendarDateMath.monthGrid(DateTime.utc(2026, 10)),
        tasks: <CalendarTask>[task],
      );
      final List<MonthBandSegment> octoberSegments = october.segments
          .where((MonthBandSegment s) => s.task.id == 'cross-month')
          .toList();

      expect(octoberSegments.length, 1, reason: '同一条在 10 月网格里只有一根条');
      expect(octoberSegments.single.weekIndex, 4);
      expect(octoberSegments.single.startColumn, 0);
      expect(octoberSegments.single.endColumn, 6);
      expect(octoberSegments.single.continuesBefore, isFalse);
      expect(
        octoberSegments.single.continuesAfter,
        isTrue,
        reason: '任务延续到 11 月',
      );
      expect(
        octoberSegments.single.lastVisibleDay,
        DateTime.utc(2026, 11, 1),
        reason: '10 月网格最后一天是 11 月 1 日',
      );

      final MonthBandLayout november = CalendarTaskLayout.monthBandLayout(
        grid: CalendarDateMath.monthGrid(DateTime.utc(2026, 11)),
        tasks: <CalendarTask>[task],
      );
      final List<MonthBandSegment> novemberSegments =
          november.segments
              .where((MonthBandSegment s) => s.task.id == 'cross-month')
              .toList()
            ..sort((MonthBandSegment a, MonthBandSegment b) {
              return a.weekIndex.compareTo(b.weekIndex);
            });

      expect(novemberSegments.length, 2, reason: '跨周在次月切成两根续接条');
      expect(novemberSegments.first.weekIndex, 0);
      expect(novemberSegments.first.continuesAfter, isTrue);
      expect(novemberSegments.last.weekIndex, 1);
      expect(novemberSegments.last.startColumn, 0);
      expect(novemberSegments.last.endColumn, 6);
      expect(novemberSegments.last.continuesBefore, isTrue);
      expect(novemberSegments.last.continuesAfter, isFalse);
      expect(novemberSegments.last.lastVisibleDay, DateTime.utc(2026, 11, 8));
    });

    test('跨年任务在 12 月网格尾部与次年 1 月网格头部分别续接', () {
      final CalendarTask task = span(
        'cross-year',
        DateTime.utc(2026, 12, 28),
        DateTime.utc(2027, 1, 6),
      );

      final MonthBandLayout december = CalendarTaskLayout.monthBandLayout(
        grid: CalendarDateMath.monthGrid(DateTime.utc(2026, 12)),
        tasks: <CalendarTask>[task],
      );
      final MonthBandSegment decemberSegment = december.segments.singleWhere(
        (MonthBandSegment s) => s.task.id == 'cross-year',
      );
      expect(decemberSegment.weekIndex, 4);
      expect(decemberSegment.startColumn, 0);
      expect(decemberSegment.endColumn, 6);
      expect(decemberSegment.continuesAfter, isTrue);

      final MonthBandLayout january = CalendarTaskLayout.monthBandLayout(
        grid: CalendarDateMath.monthGrid(DateTime.utc(2027, 1)),
        tasks: <CalendarTask>[task],
      );
      final List<MonthBandSegment> januarySegments =
          january.segments
              .where((MonthBandSegment s) => s.task.id == 'cross-year')
              .toList()
            ..sort((MonthBandSegment a, MonthBandSegment b) {
              return a.weekIndex.compareTo(b.weekIndex);
            });

      expect(januarySegments.length, 2);
      expect(januarySegments.first.weekIndex, 0);
      expect(
        januarySegments.first.continuesBefore,
        isFalse,
        reason: '12 月 28 日就是网格首日',
      );
      expect(januarySegments.last.weekIndex, 1);
      expect(januarySegments.last.startColumn, 0);
      expect(januarySegments.last.endColumn, 2, reason: '1 月 4 日到 1 月 6 日');
      expect(januarySegments.last.continuesBefore, isTrue);
      expect(januarySegments.last.lastVisibleDay, DateTime.utc(2027, 1, 6));
    });

    test('闰年 2 月含 29 日，跨到 3 月的条在最后一周连续', () {
      final CalendarMonthGrid grid = CalendarDateMath.monthGrid(
        DateTime.utc(2028, 2),
      );
      expect(
        grid.days.where((DateTime d) => d.month == 2).length,
        29,
        reason: '2028 年是闰年',
      );
      expect(grid.weekCount, 5);

      final MonthBandLayout layout = CalendarTaskLayout.monthBandLayout(
        grid: grid,
        tasks: <CalendarTask>[
          span('leap', DateTime.utc(2028, 2, 28), DateTime.utc(2028, 3, 2)),
        ],
      );
      final MonthBandSegment segment = layout.segments.singleWhere(
        (MonthBandSegment s) => s.task.id == 'leap',
      );

      expect(segment.weekIndex, 4);
      expect(segment.startColumn, 0);
      expect(segment.endColumn, 3);
      expect(segment.firstVisibleDay, DateTime.utc(2028, 2, 28));
      expect(segment.lastVisibleDay, DateTime.utc(2028, 3, 2));
    });

    test('恰好四周的 2 月网格不补相邻月份日期格，跨天条仍落在最后一周', () {
      final CalendarMonthGrid grid = CalendarDateMath.monthGrid(
        DateTime.utc(2021, 2),
      );
      expect(grid.weekCount, 4, reason: '2021-02-01 是周一，28 天正好四周');
      expect(grid.days.first, DateTime.utc(2021, 2, 1));
      expect(grid.days.last, DateTime.utc(2021, 2, 28));

      final MonthBandLayout layout = CalendarTaskLayout.monthBandLayout(
        grid: grid,
        tasks: <CalendarTask>[
          span(
            'four-week',
            DateTime.utc(2021, 2, 22),
            DateTime.utc(2021, 2, 28),
          ),
        ],
      );
      final MonthBandSegment segment = layout.segments.singleWhere(
        (MonthBandSegment s) => s.task.id == 'four-week',
      );

      expect(segment.weekIndex, 3);
      expect(segment.startColumn, 0);
      expect(segment.endColumn, 6);
      expect(segment.continuesAfter, isFalse);
    });

    test('同日四条覆盖时只显示三行，隐藏计数记为 1', () {
      final CalendarTask single = calendarTask(
        'single',
        '单日',
        DateTime.utc(2026, 10, 14),
        status: TaskStatus.ongoing,
        createdAt: DateTime.utc(2026, 10, 1),
      );
      final MonthBandLayout layout = CalendarTaskLayout.monthBandLayout(
        grid: CalendarDateMath.monthGrid(DateTime.utc(2026, 10)),
        tasks: <CalendarTask>[
          span('a', DateTime.utc(2026, 10, 12), DateTime.utc(2026, 10, 16)),
          span('b', DateTime.utc(2026, 10, 12), DateTime.utc(2026, 10, 14)),
          span('c', DateTime.utc(2026, 10, 13), DateTime.utc(2026, 10, 17)),
          single,
        ],
      );
      final MonthWeekBands week = layout.weeks[2];
      final MonthCellSummary cell = CalendarTaskLayout.monthCell(
        DateTime.utc(2026, 10, 14),
        <CalendarTask>[
          span('a', DateTime.utc(2026, 10, 12), DateTime.utc(2026, 10, 16)),
          span('b', DateTime.utc(2026, 10, 12), DateTime.utc(2026, 10, 14)),
          span('c', DateTime.utc(2026, 10, 13), DateTime.utc(2026, 10, 17)),
          single,
        ],
      );

      expect(cell.rows.length, MonthCellSummary.maxRows, reason: '四条只显示三行');
      expect(cell.hiddenCount, 1);
      expect(week.laneCount, MonthCellSummary.maxRows);
      expect(week.hiddenHintDays, contains(DateTime.utc(2026, 10, 14)));
    });
  });

  group('周视图时间网格布局（旧周条回归按新规格）', () {
    test('周外任务不进入本周，跨周任务裁剪到周一/周日边界', () {
      final WeekTimeLayout layout = CalendarWeekTimeLayout.compute(
        weekStart: monday,
        tasks: <CalendarTask>[
          calendarTask(
            'cross',
            '周前开始',
            DateTime.utc(2026, 8, 30, 20),
            end: DateTime.utc(2026, 9, 1, 9, 30),
            status: TaskStatus.ongoing,
          ),
          calendarTask(
            'after',
            '周后结束',
            DateTime.utc(2026, 9, 5, 20),
            end: DateTime.utc(2026, 9, 8, 2),
            status: TaskStatus.ongoing,
          ),
          calendarTask(
            'outside',
            '两周外',
            DateTime.utc(2026, 9, 20),
            status: TaskStatus.ongoing,
          ),
        ],
      );

      expect(
        layout.segments.any(
          (WeekTimeSegment segment) => segment.task.id == 'outside',
        ),
        isFalse,
      );
      // 周一整天属于本周且被完整覆盖：进入头顶全天区，不再进入下方泳道。
      final WeekAllDaySegment mondayRun = layout.allDaySegments.firstWhere(
        (WeekAllDaySegment segment) => segment.task.id == 'cross',
      );
      expect(mondayRun.startDayIndex, 0);
      expect(mondayRun.endDayIndex, 1);
      expect(mondayRun.continuesBefore, isTrue);
      expect(layout.segmentOf('cross', DateTime.utc(2026, 8, 31)), isNull);
      final WeekTimeSegment second = layout.segmentOf(
        'cross',
        DateTime.utc(2026, 9, 1),
      )!;
      expect(second.startMinute, 0);
      expect(second.endMinute, 9 * 60 + 30);
      final WeekTimeSegment afterSaturday = layout.segmentOf(
        'after',
        DateTime.utc(2026, 9, 5),
      )!;
      expect(afterSaturday.startMinute, 20 * 60);
      expect(afterSaturday.endMinute, 24 * 60);
      final WeekAllDaySegment sundayRun = layout.allDaySegments.firstWhere(
        (WeekAllDaySegment segment) => segment.task.id == 'after',
      );
      expect(sundayRun.startDayIndex, 6);
      expect(sundayRun.endDayIndex, 7);
      expect(sundayRun.continuesAfter, isTrue);
    });

    test('weekThreeLane_twoOverlaps_renderTwoColumnsWithoutAggregate', () {
      final WeekTimeLayout layout = CalendarWeekTimeLayout.compute(
        weekStart: monday,
        tasks: <CalendarTask>[
          calendarTask(
            'a',
            'A',
            DateTime.utc(2026, 9, 1, 9),
            end: DateTime.utc(2026, 9, 1, 10, 30),
            status: TaskStatus.ongoing,
          ),
          calendarTask(
            'b',
            'B',
            DateTime.utc(2026, 9, 1, 9, 30),
            end: DateTime.utc(2026, 9, 1, 11),
            status: TaskStatus.pendingReview,
          ),
        ],
      );

      expect(layout.overlapBlocks, isEmpty);
      final List<WeekTaskBlock> taskBlocks = layout.blocks
          .whereType<WeekTaskBlock>()
          .toList();
      expect(taskBlocks, hasLength(2));
      expect(
        taskBlocks.map((WeekTaskBlock block) => block.columnCount),
        everyElement(2),
      );
      expect(taskBlocks.map((WeekTaskBlock block) => block.columnIndex), <int>[
        0,
        1,
      ]);
      expect(
        taskBlocks.every((WeekTaskBlock block) => block.isFirstPiece),
        isTrue,
      );
      expect(
        taskBlocks.every((WeekTaskBlock block) => block.isLastPiece),
        isTrue,
      );
    });

    test('同日不重叠任务各保留全宽普通块，按真实时刻上下排列', () {
      final WeekTimeLayout layout = CalendarWeekTimeLayout.compute(
        weekStart: monday,
        tasks: <CalendarTask>[
          calendarTask(
            'early',
            '早',
            DateTime.utc(2026, 9, 1, 9),
            end: DateTime.utc(2026, 9, 1, 9, 30),
            status: TaskStatus.ongoing,
          ),
          calendarTask(
            'late',
            '晚',
            DateTime.utc(2026, 9, 1, 10),
            end: DateTime.utc(2026, 9, 1, 10, 30),
            status: TaskStatus.ongoing,
          ),
        ],
      );

      expect(layout.overlapBlocks, isEmpty);
      final WeekTaskBlock early = layout.blocks
          .whereType<WeekTaskBlock>()
          .singleWhere((WeekTaskBlock block) => block.task.id == 'early');
      final WeekTaskBlock late = layout.blocks
          .whereType<WeekTaskBlock>()
          .singleWhere((WeekTaskBlock block) => block.task.id == 'late');
      expect(late.startMinute - early.startMinute, 60);
    });

    test('weekThreeLane_threeSimultaneous_keepStableColumnOrder', () {
      final WeekTimeLayout layout = CalendarWeekTimeLayout.compute(
        weekStart: monday,
        tasks: <CalendarTask>[
          calendarTask(
            'old',
            '旧任务',
            DateTime.utc(2026, 9, 1, 9),
            end: DateTime.utc(2026, 9, 1, 10),
            status: TaskStatus.ongoing,
            createdAt: DateTime.utc(2026, 8, 30),
          ),
          calendarTask(
            'new',
            '新任务',
            DateTime.utc(2026, 9, 1, 9),
            end: DateTime.utc(2026, 9, 1, 10),
            status: TaskStatus.ongoing,
            createdAt: DateTime.utc(2026, 9, 1),
          ),
          calendarTask(
            'mid',
            '中间任务',
            DateTime.utc(2026, 9, 1, 9),
            end: DateTime.utc(2026, 9, 1, 10),
            status: TaskStatus.ongoing,
            createdAt: DateTime.utc(2026, 8, 31),
          ),
        ],
      );

      expect(layout.overlapBlocks, isEmpty);
      expect(
        layout.taskBlocks.map((WeekTaskBlock block) => block.task.id),
        <String>['new', 'mid', 'old'],
      );
      expect(
        layout.taskBlocks.map((WeekTaskBlock block) => block.columnIndex),
        <int>[0, 1, 2],
      );
      expect(
        layout.taskBlocks.map((WeekTaskBlock block) => block.columnCount),
        everyElement(3),
      );
    });
  });
}
