/// 月视图连续段与日历排序的**纯布局计算**。
///
/// 周视图的小时时间网格在 `calendar_week_time_layout.dart`，本文件只保留：
///
/// * 排序沿用 `backend--task`（① 进行中先于已关闭 ② 结束时间近者先
///   ③ 创建时间新者先 ④ 任务 id 兜底），页面不新增比较键、不使用已废除的优先级；
/// * 月视图先按既有顺序取每天前 3 条可见任务，再把每条任务在同一周内**连续的
///   可见日期**合并成一个 segment；一个任务在一周内只有一根连续条，跨周才在
///   周边界分段。周内最多 3 条 lane；超出 3 条的日期由 `+n` 计数提示。
library;

import 'package:flutter/foundation.dart';

import '../../../core/ui/task_status.dart';
import 'calendar_date_math.dart';
import 'calendar_models.dart';

/// 一个日期格的摘要（月视图兼容 API / 旧测试仍可使用）。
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

  /// 该日未被显示的任务条数；`> 0` 时格内下方显示 `+n` 计数。
  final int hiddenCount;

  /// 是否还有未显示的任务（`+n` 提示的判据）。
  bool get hasHidden => hiddenCount > 0;

  static MonthCellSummary empty(DateTime day) =>
      MonthCellSummary(day: day, rows: const <CalendarTask>[], hiddenCount: 0);

  @override
  String toString() =>
      'MonthCellSummary(${day.toIso8601String()}, ${rows.length} 行, '
      'hidden: $hiddenCount)';
}

/// 月视图的一根连续任务条。
///
/// 一个 segment 属于某一周、覆盖该周内连续的一段日期；同一任务跨周会得到
/// 多个 segment（每周一根），但周内绝不按天拆成多个圆角 pill。
@immutable
class MonthBandSegment {
  const MonthBandSegment({
    required this.task,
    required this.weekIndex,
    required this.weekStart,
    required this.startColumn,
    required this.endColumn,
    required this.firstVisibleDay,
    required this.lastVisibleDay,
    required this.lane,
    required this.paintIndex,
    required this.continuesBefore,
    required this.continuesAfter,
    required this.order,
  });

  final CalendarTask task;
  final int weekIndex;

  /// 该 segment 所在周的周一。
  final DateTime weekStart;

  /// 起始/结束列（0 = 周一，6 = 周日）。
  final int startColumn;
  final int endColumn;

  /// 该 segment 实际可见的首/末日期，用于稳定 Key 与语义。
  final DateTime firstVisibleDay;
  final DateTime lastVisibleDay;

  /// 物理行位（0..2），同 lane 的 segment 不重叠。
  final int lane;

  /// 绘制序号：越大越在上层。跨度大的先画在下层，跨度相同按稳定清单顺序。
  final int paintIndex;

  /// 是否在周边界仍有延续（显示续接 chevron，不虚构额外日期）。
  final bool continuesBefore;
  final bool continuesAfter;

  /// 既有排序中的稳定序号（只用于稳定布局，不另造业务排序）。
  final int order;

  int get spanColumns => endColumn - startColumn + 1;

  @override
  String toString() =>
      'MonthBandSegment(${task.id}, week $weekIndex, col $startColumn..$endColumn, '
      'lane $lane, paint $paintIndex)';
}

/// 某一周的可见月条与计数提示位置。
@immutable
class MonthWeekBands {
  const MonthWeekBands({
    required this.weekIndex,
    required this.weekStart,
    required this.segments,
    required this.hiddenCounts,
    required this.laneCount,
  });

  final int weekIndex;
  final DateTime weekStart;

  /// 绘制顺序（下层 → 上层）。
  final List<MonthBandSegment> segments;

  /// 该周内仍被隐藏任务的日期 → 未显示条数，格内以 `+n` 提示并可进入所在周。
  final Map<DateTime, int> hiddenCounts;

  /// 出现过计数提示的日期集合，供测试与语义标注使用。
  Set<DateTime> get hiddenHintDays => hiddenCounts.keys.toSet();

  /// 实际使用的 lane 数（≤ [MonthCellSummary.maxRows]）。
  final int laneCount;

  @override
  String toString() =>
      'MonthWeekBands($weekIndex, ${segments.length} segments, '
      'lanes: $laneCount, hints: ${hiddenCounts.length})';
}

/// 整月连续条布局。
@immutable
class MonthBandLayout {
  const MonthBandLayout({required this.weeks, required this.segments});

  static const MonthBandLayout empty = MonthBandLayout(
    weeks: <MonthWeekBands>[],
    segments: <MonthBandSegment>[],
  );

  final List<MonthWeekBands> weeks;
  final List<MonthBandSegment> segments;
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

  /// 月格摘要（兼容旧 API）：最多 3 个任务行 + 未显示条数。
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

  /// 整月网格的每格摘要（兼容旧 API / 测试）。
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

  /// 整月连续条布局。
  ///
  /// 步骤：
  /// 1. 按既有排序得到每天覆盖的任务；每天只标记前 3 条为可见。
  /// 2. 每条任务在一周内把**连续可见日期**合并成 run；run 才是一根条。
  /// 3. 同一周的 run 按起始列、稳定序号做 3-lane first-fit，生成稳定的物理行位。
  /// 4. 每天的覆盖数 > 3 时记录 `+n` 计数；lane 不会被跨天条“虚构”到别的日期。
  static MonthBandLayout monthBandLayout({
    required CalendarMonthGrid grid,
    required Iterable<CalendarTask> tasks,
  }) {
    // 月条优先保留跨越更久的任务，跨度相同时沿用查询顺序。
    final List<CalendarTask> sorted = List<CalendarTask>.of(sortTasks(tasks))
      ..sort((CalendarTask a, CalendarTask b) {
        final int bySpan = b.spanDays.compareTo(a.spanDays);
        return bySpan != 0 ? bySpan : compareTasks(a, b);
      });
    final Map<String, int> orderById = <String, int>{
      for (int index = 0; index < sorted.length; index++)
        sorted[index].id: index,
    };

    final Map<DateTime, List<CalendarTask>> covering =
        <DateTime, List<CalendarTask>>{
          for (final DateTime day in grid.days) day: <CalendarTask>[],
        };
    for (final CalendarTask task in sorted) {
      for (final DateTime day in grid.days) {
        if (task.covers(day)) covering[day]!.add(task);
      }
    }

    final Map<DateTime, Set<String>> visibleIds = <DateTime, Set<String>>{
      for (final DateTime day in grid.days)
        day: <String>{
          for (final CalendarTask task in covering[day]!.take(
            MonthCellSummary.maxRows,
          ))
            task.id,
        },
    };
    final Set<DateTime> hiddenDays = <DateTime>{
      for (final DateTime day in grid.days)
        if (covering[day]!.length > MonthCellSummary.maxRows) day,
    };

    final List<MonthWeekBands> weeks = <MonthWeekBands>[];
    final List<MonthBandSegment> allSegments = <MonthBandSegment>[];

    for (int weekIndex = 0; weekIndex < grid.weekCount; weekIndex++) {
      final List<DateTime> weekDays = grid.days.sublist(
        weekIndex * CalendarDateMath.daysPerWeek,
        (weekIndex + 1) * CalendarDateMath.daysPerWeek,
      );
      final DateTime weekStart = weekDays.first;
      final DateTime weekEnd = weekDays.last;

      final List<_MonthRawSegment> rawSegments = <_MonthRawSegment>[];
      for (final CalendarTask task in sorted) {
        final List<int> visibleColumns = <int>[
          for (int column = 0; column < weekDays.length; column++)
            if (visibleIds[weekDays[column]]!.contains(task.id)) column,
        ];
        if (visibleColumns.isEmpty) continue;

        int runStart = visibleColumns.first;
        int previous = runStart;
        for (int index = 1; index < visibleColumns.length; index++) {
          final int column = visibleColumns[index];
          if (column == previous + 1) {
            previous = column;
            continue;
          }
          rawSegments.add(
            _MonthRawSegment(
              task: task,
              order: orderById[task.id] ?? 0,
              startColumn: runStart,
              endColumn: previous,
              firstVisibleDay: weekDays[runStart],
              lastVisibleDay: weekDays[previous],
              continuesBefore:
                  runStart == 0 && task.startDay.isBefore(weekStart),
              continuesAfter:
                  previous == weekDays.length - 1 &&
                  task.endDay.isAfter(weekEnd),
            ),
          );
          runStart = column;
          previous = column;
        }
        rawSegments.add(
          _MonthRawSegment(
            task: task,
            order: orderById[task.id] ?? 0,
            startColumn: runStart,
            endColumn: previous,
            firstVisibleDay: weekDays[runStart],
            lastVisibleDay: weekDays[previous],
            continuesBefore: runStart == 0 && task.startDay.isBefore(weekStart),
            continuesAfter:
                previous == weekDays.length - 1 && task.endDay.isAfter(weekEnd),
          ),
        );
      }

      rawSegments.sort((_MonthRawSegment a, _MonthRawSegment b) {
        final int byStart = a.startColumn.compareTo(b.startColumn);
        if (byStart != 0) return byStart;
        final int byEnd = a.endColumn.compareTo(b.endColumn);
        if (byEnd != 0) return byEnd;
        return a.order.compareTo(b.order);
      });

      final List<List<_MonthRawSegment>> lanes = <List<_MonthRawSegment>>[];
      final Set<DateTime> hiddenByLane = <DateTime>{};
      for (final _MonthRawSegment segment in rawSegments) {
        int target = -1;
        for (int lane = 0; lane < lanes.length; lane++) {
          final bool free = lanes[lane].every(
            (_MonthRawSegment placed) =>
                placed.endColumn < segment.startColumn ||
                placed.startColumn > segment.endColumn,
          );
          if (free) {
            target = lane;
            break;
          }
        }
        if (target == -1) {
          if (lanes.length < MonthCellSummary.maxRows) {
            target = lanes.length;
            lanes.add(<_MonthRawSegment>[]);
          } else {
            // 理论上每日可见数 ≤3，interval graph 的 3 色足够；若数据异常，
            // 宁可如实把该段视为隐藏（并给当天 `+n` 计数），也不叠到其他条上。
            for (
              DateTime day = segment.firstVisibleDay;
              !day.isAfter(segment.lastVisibleDay);
              day = CalendarDateMath.addDays(day, 1)
            ) {
              hiddenByLane.add(day);
            }
            continue;
          }
        }
        segment.lane = target;
        lanes[target].add(segment);
      }

      final List<_MonthRawSegment> placed = <_MonthRawSegment>[
        for (final List<_MonthRawSegment> lane in lanes) ...lane,
      ];
      placed.sort((_MonthRawSegment a, _MonthRawSegment b) {
        final int bySpan = b.spanColumns.compareTo(a.spanColumns);
        if (bySpan != 0) return bySpan;
        return a.order.compareTo(b.order);
      });

      final List<MonthBandSegment> weekSegments = <MonthBandSegment>[
        for (int paint = 0; paint < placed.length; paint++)
          MonthBandSegment(
            task: placed[paint].task,
            weekIndex: weekIndex,
            weekStart: weekStart,
            startColumn: placed[paint].startColumn,
            endColumn: placed[paint].endColumn,
            firstVisibleDay: placed[paint].firstVisibleDay,
            lastVisibleDay: placed[paint].lastVisibleDay,
            lane: placed[paint].lane,
            paintIndex: paint,
            continuesBefore: placed[paint].continuesBefore,
            continuesAfter: placed[paint].continuesAfter,
            order: placed[paint].order,
          ),
      ];

      // 未显示条数 = 当天覆盖的任务数 - 当天真正画出的条数。
      // lane 溢出被降级为隐藏的条也计入，保证 `+n` 与「进入周视图能补看 n 条」一致。
      final Map<DateTime, int> hiddenCounts = <DateTime, int>{};
      for (final DateTime day in weekDays) {
        if (!hiddenDays.contains(day) && !hiddenByLane.contains(day)) continue;
        final int shown = placed
            .where(
              (_MonthRawSegment segment) =>
                  !day.isBefore(segment.firstVisibleDay) &&
                  !day.isAfter(segment.lastVisibleDay),
            )
            .length;
        final int hidden = covering[day]!.length - shown;
        if (hidden > 0) hiddenCounts[day] = hidden;
      }

      weeks.add(
        MonthWeekBands(
          weekIndex: weekIndex,
          weekStart: weekStart,
          segments: List<MonthBandSegment>.unmodifiable(weekSegments),
          hiddenCounts: Map<DateTime, int>.unmodifiable(hiddenCounts),
          laneCount: lanes.length,
        ),
      );
      allSegments.addAll(weekSegments);
    }

    return MonthBandLayout(
      weeks: List<MonthWeekBands>.unmodifiable(weeks),
      segments: List<MonthBandSegment>.unmodifiable(allSegments),
    );
  }
}

class _MonthRawSegment {
  _MonthRawSegment({
    required this.task,
    required this.order,
    required this.startColumn,
    required this.endColumn,
    required this.firstVisibleDay,
    required this.lastVisibleDay,
    required this.continuesBefore,
    required this.continuesAfter,
  });

  final CalendarTask task;
  final int order;
  final int startColumn;
  final int endColumn;
  final DateTime firstVisibleDay;
  final DateTime lastVisibleDay;
  final bool continuesBefore;
  final bool continuesAfter;
  int lane = 0;

  int get spanColumns => endColumn - startColumn + 1;
}
