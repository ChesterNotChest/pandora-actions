/// 月格摘要与周视图任务条的**纯布局计算**。
///
/// 这里只算「呈现什么、放在哪一行、按什么顺序绘制」，不画界面，因此可以逐条单测：
///
/// * 排序沿用 `backend--task`（① 进行中先于已关闭 ② 结束时间近者先
///   ③ 创建时间新者先 ④ 任务 id 兜底），页面不新增比较键、不使用已废除的优先级；
/// * 月格按既有顺序最多 **3 个任务行**，多出的以省略号提示表示（**不写 `+n`**），
///   不提供格内纵向滚动；
/// * 周视图按七个自然日日期轴排布任务条：日期范围**互不重叠**的条合并在同一行，
///   确实重叠的条分别占行，并按「跨度大在下层、跨度相同按清单稳定顺序」给出绘制顺序。
library;

import 'package:flutter/foundation.dart';

import '../../../core/ui/task_status.dart';
import 'calendar_date_math.dart';
import 'calendar_models.dart';

/// 一个日期格的摘要（月视图用）。
@immutable
class MonthCellSummary {
  const MonthCellSummary({
    required this.day,
    required this.rows,
    required this.hiddenCount,
  });

  /// 日期格显示的最大任务行数 —— 数的是**任务条目**，不是标题折成的文字行数。
  static const int maxRows = 3;

  final DateTime day;

  /// 按既有顺序取前 [maxRows] 条。
  final List<CalendarTask> rows;

  /// 该日未被显示的任务条数；`> 0` 时格内下方显示省略号提示。
  final int hiddenCount;

  /// 是否还有未显示的任务（省略号提示的判据）。
  bool get hasHidden => hiddenCount > 0;

  static MonthCellSummary empty(DateTime day) =>
      MonthCellSummary(day: day, rows: const <CalendarTask>[], hiddenCount: 0);

  @override
  String toString() =>
      'MonthCellSummary(${day.toIso8601String()}, ${rows.length} 行, '
      'hidden: $hiddenCount)';
}

/// 周视图中的一条任务条。
@immutable
class WeekBar {
  const WeekBar({
    required this.task,
    required this.startColumn,
    required this.endColumn,
    required this.row,
    required this.paintIndex,
  });

  final CalendarTask task;

  /// 起始列（0 = 周一，6 = 周日），已按本周裁剪。
  final int startColumn;

  /// 结束列（含）。
  final int endColumn;

  /// 合行后的行号（0 起）。同行的条日期范围互不重叠。
  final int row;

  /// 绘制序号：越大越在上层。跨度大的先绘制（在下层），跨度相同按清单顺序。
  final int paintIndex;

  /// 覆盖的列数 —— 条的横向长度由它决定，不因放下名称而改变。
  int get spanColumns => endColumn - startColumn + 1;

  @override
  String toString() =>
      'WeekBar(${task.id}, col $startColumn..$endColumn, row $row, '
      'paint: $paintIndex)';
}

/// 一周的任务条布局结果。
@immutable
class WeekBarLayout {
  const WeekBarLayout({required this.bars, required this.rowCount});

  static const WeekBarLayout empty = WeekBarLayout(
    bars: <WeekBar>[],
    rowCount: 0,
  );

  /// 按绘制顺序（下层 → 上层）排列的全部条。
  final List<WeekBar> bars;

  /// 实际需要的行数；由内容决定，不设固定上限。
  final int rowCount;

  /// 该行的条（按起始列从左到右）。
  List<WeekBar> barsInRow(int row) {
    final List<WeekBar> result = <WeekBar>[
      for (final WeekBar bar in bars)
        if (bar.row == row) bar,
    ]..sort((WeekBar a, WeekBar b) => a.startColumn.compareTo(b.startColumn));
    return List<WeekBar>.unmodifiable(result);
  }

  /// 任一行的最大跨度（供测试与调参用）。
  int get maxSpanColumns =>
      bars.isEmpty ? 0 : bars.map((WeekBar b) => b.spanColumns).reduce(_max);

  static int _max(int a, int b) => a > b ? a : b;

  @override
  String toString() => 'WeekBarLayout(${bars.length} 条, $rowCount 行)';
}

/// 排序与布局的纯计算入口。
class CalendarTaskLayout {
  const CalendarTaskLayout._();

  /// 按 `backend--task` 的查询口径排序。
  ///
  /// ① 进行中先于已关闭（未关闭状态：进行中、待审核、已驳回、未知）；
  /// ② 结束时间近者先；③ 创建时间新者先；④ 任务 id 兜底。
  ///
  /// Dart 的 `List.sort` 不保证稳定，故相等时追加原清单次序，使两次查询顺序一致。
  static List<CalendarTask> sortTasks(Iterable<CalendarTask> tasks) {
    final List<CalendarTask> input = List<CalendarTask>.of(tasks);
    final List<int> order = List<int>.generate(input.length, (int i) => i);
    order.sort((int a, int b) {
      final int compared = compareTasks(input[a], input[b]);
      return compared != 0 ? compared : a.compareTo(b);
    });
    return List<CalendarTask>.unmodifiable(
      order.map((int index) => input[index]),
    );
  }

  /// 单对比较 —— 与 [sortTasks] 同一套比较键。
  static int compareTasks(CalendarTask a, CalendarTask b) {
    final int byClosed = _closedRank(a).compareTo(_closedRank(b));
    if (byClosed != 0) return byClosed;

    final int byEnd = a.endDay.compareTo(b.endDay);
    if (byEnd != 0) return byEnd;

    final int byCreated = _createdRank(b).compareTo(_createdRank(a));
    if (byCreated != 0) return byCreated;

    return a.id.compareTo(b.id);
  }

  /// 已关闭排在未关闭之后；未关闭的四种情况彼此不分先后（其余键决定顺序）。
  static int _closedRank(CalendarTask task) =>
      task.status == TaskStatus.closed ? 1 : 0;

  /// 创建时间新者先；缺失时按最旧处理，不编造时刻。
  static int _createdRank(CalendarTask task) =>
      task.createdAt?.millisecondsSinceEpoch ?? 0;

  /// 覆盖该日的全部任务（已排序）。
  static List<CalendarTask> tasksCovering(
    Iterable<CalendarTask> tasks,
    DateTime day,
  ) => sortTasks(tasks.where((CalendarTask task) => task.covers(day)));

  /// 与该日期范围有交集的全部任务（已排序）。
  static List<CalendarTask> tasksInRange(
    Iterable<CalendarTask> tasks,
    DateTime start,
    DateTime end,
  ) => sortTasks(
    tasks.where((CalendarTask task) => task.intersects(start, end)),
  );

  /// 月格摘要：最多 3 个任务行 + 未显示条数。
  static MonthCellSummary monthCell(
    DateTime day,
    Iterable<CalendarTask> tasksCoveringDay,
  ) {
    final List<CalendarTask> all = sortTasks(tasksCoveringDay);
    final List<CalendarTask> rows = all.length > MonthCellSummary.maxRows
        ? all.sublist(0, MonthCellSummary.maxRows)
        : all;
    return MonthCellSummary(
      day: CalendarDateMath.dateOnly(day),
      rows: List<CalendarTask>.unmodifiable(rows),
      hiddenCount: all.length - rows.length,
    );
  }

  /// 整月网格的每格摘要。
  static Map<DateTime, MonthCellSummary> monthSummaries(
    CalendarMonthGrid grid,
    Iterable<CalendarTask> tasks,
  ) {
    final List<CalendarTask> sorted = sortTasks(tasks);
    final Map<DateTime, List<CalendarTask>> covering =
        <DateTime, List<CalendarTask>>{
          for (final DateTime day in grid.days) day: <CalendarTask>[],
        };
    for (final CalendarTask task in sorted) {
      for (final DateTime day in grid.days) {
        if (task.covers(day)) covering[day]!.add(task);
      }
    }
    return <DateTime, MonthCellSummary>{
      for (final MapEntry<DateTime, List<CalendarTask>> entry
          in covering.entries)
        entry.key: monthCell(entry.key, entry.value),
    };
  }

  /// 周视图任务条布局：合行 + 绘制顺序。
  static WeekBarLayout weekLayout({
    required DateTime weekStart,
    required List<CalendarTask> tasks,
  }) {
    final DateTime start = CalendarDateMath.dateOnly(weekStart);
    final DateTime end = CalendarDateMath.addDays(
      start,
      CalendarDateMath.daysPerWeek - 1,
    );
    final List<CalendarTask> inWeek = tasksInRange(tasks, start, end);
    if (inWeek.isEmpty) return WeekBarLayout.empty;

    // 1) 把每条任务裁剪到本周，得到列区间。
    final List<_PackedBar> pending = <_PackedBar>[];
    for (int order = 0; order < inWeek.length; order++) {
      final CalendarTask task = inWeek[order];
      final DateTime from = task.startDay.isBefore(start)
          ? start
          : task.startDay;
      final DateTime to = task.endDay.isAfter(end) ? end : task.endDay;
      pending.add(
        _PackedBar(
          task: task,
          order: order,
          startColumn: from.difference(start).inDays,
          endColumn: to.difference(start).inDays,
        ),
      );
    }

    // 2) 合行：按起始列（再按清单顺序）放进第一条不冲突的行。
    final List<_PackedBar> byStart = List<_PackedBar>.of(pending)
      ..sort((_PackedBar a, _PackedBar b) {
        final int byColumn = a.startColumn.compareTo(b.startColumn);
        return byColumn != 0 ? byColumn : a.order.compareTo(b.order);
      });
    final List<List<_PackedBar>> rows = <List<_PackedBar>>[];
    for (final _PackedBar bar in byStart) {
      int target = rows.length;
      for (int index = 0; index < rows.length; index++) {
        final bool free = rows[index].every(
          (_PackedBar placed) =>
              placed.endColumn < bar.startColumn ||
              placed.startColumn > bar.endColumn,
        );
        if (free) {
          target = index;
          break;
        }
      }
      if (target == rows.length) rows.add(<_PackedBar>[]);
      bar.row = target;
      rows[target].add(bar);
    }

    // 3) 绘制顺序：跨度大 → 小（大的在下层），跨度相同按清单顺序。
    final List<_PackedBar> painting = List<_PackedBar>.of(pending)
      ..sort((_PackedBar a, _PackedBar b) {
        final int bySpan = b.spanColumns.compareTo(a.spanColumns);
        return bySpan != 0 ? bySpan : a.order.compareTo(b.order);
      });

    return WeekBarLayout(
      bars: List<WeekBar>.unmodifiable(<WeekBar>[
        for (int index = 0; index < painting.length; index++)
          WeekBar(
            task: painting[index].task,
            startColumn: painting[index].startColumn,
            endColumn: painting[index].endColumn,
            row: painting[index].row,
            paintIndex: index,
          ),
      ]),
      rowCount: rows.length,
    );
  }
}

class _PackedBar {
  _PackedBar({
    required this.task,
    required this.order,
    required this.startColumn,
    required this.endColumn,
  });

  final CalendarTask task;
  final int order;
  final int startColumn;
  final int endColumn;
  int row = 0;

  int get spanColumns => endColumn - startColumn + 1;
}
