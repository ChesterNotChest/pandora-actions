/// 周视图「七列日期轴 + 二十四小时时间画布」的**纯布局计算**。
///
/// 本文件只做坐标与矩形计算，不依赖 [BuildContext]，因此可以逐条单测：
///
/// * 时间一律使用业务墙钟（[BusinessTime.parseInstant] 的结果）；
/// * 跨天任务在业务日 `00:00` 切成逐日片段，周前后裁剪到周一 / 周日边界；
/// * 结束恰为某日 `00:00` 时不在该日产生正时长片段；
/// * 零时长任务只在开始日产生一个位于开始时刻的最小标记；
/// * 同一日期列内按**最终可见/命中矩形**做 first-fit 横向并排，不以纵向移位避碰；
/// * 最终矩形限制在 `00:00–24:00` 内，靠近日终时以 `24:00` 为底边向上扩展；
/// * 初始滚动取本周裁剪后可见片段的最早顶部，缺省 `07:00`。
library;

import 'package:flutter/foundation.dart';

import '../../../core/theme/app_theme.dart';
import 'calendar_date_math.dart';
import 'calendar_layout.dart';
import 'calendar_models.dart';

/// 周视图中的一个任务片段：一条任务在一个业务日内的一段。
@immutable
class WeekTimeSegment {
  const WeekTimeSegment({
    required this.task,
    required this.day,
    required this.dayIndex,
    required this.startMinute,
    required this.endMinute,
    required this.visualStartMinute,
    required this.visualEndMinute,
    required this.lane,
    required this.laneCount,
    required this.continuesBefore,
    required this.continuesAfter,
    required this.zeroDuration,
    required this.order,
  });

  final CalendarTask task;

  /// 片段所属业务日（UTC 标记，只含年月日）。
  final DateTime day;

  /// 日期列下标：0 = 周一，6 = 周日。
  final int dayIndex;

  /// 真实开始分钟（相对当日 `00:00`，`0..1440`）。
  final double startMinute;

  /// 真实结束分钟（相对当日 `00:00`，`0..1440`）。
  final double endMinute;

  /// 最小可见/命中高度例外后的顶部分钟。
  final double visualStartMinute;

  /// 最小可见/命中高度例外后的底部分钟。
  final double visualEndMinute;

  /// 同一天内 first-fit 到的横向列号（0 起）。
  final int lane;

  /// 所属重叠组按最大并排数等分后的横向列数。
  final int laneCount;

  /// 周前已开始：只在周一列标注续接。
  final bool continuesBefore;

  /// 周后仍未结束：只在周日列标注续接。
  final bool continuesAfter;

  /// 开始与结束时刻相同 —— 语义保留零时长事实。
  final bool zeroDuration;

  /// 既有任务排序中的稳定序号。
  final int order;

  /// 真实时长（分钟）。
  double get durationMinutes => endMinute - startMinute;

  /// 最终可见/命中矩形的高度（分钟，含最小高度例外）。
  double get visualMinutes => visualEndMinute - visualStartMinute;

  /// 最终矩形是否因最小可操作高度而高于真实时长。
  bool get usesMinimumHeight => visualMinutes > durationMinutes + _epsilon;

  /// 横向左边界占比（按重叠组等分）。
  double get leftFraction => laneCount <= 0 ? 0 : lane / laneCount;

  /// 横向宽度占比（按重叠组等分）。
  double get widthFraction => laneCount <= 0 ? 1 : 1 / laneCount;

  static const double _epsilon = 0.0001;

  @override
  String toString() =>
      'WeekTimeSegment(${task.id}, day $dayIndex, '
      '${startMinute.toStringAsFixed(1)}..${endMinute.toStringAsFixed(1)}, '
      'lane $lane/$laneCount)';
}

/// 一周的时间网格布局结果。
@immutable
class WeekTimeLayout {
  const WeekTimeLayout({
    required this.weekStart,
    required this.segments,
    required this.initialScrollMinute,
  });

  /// 一天的总分钟数。
  static const int minutesPerDay = 24 * 60;

  /// 缺省初始滚动位置：`07:00`。
  static const int defaultInitialScrollMinute = 7 * 60;

  /// 周一（业务日历日）。
  final DateTime weekStart;

  /// 按日期列、再按顶部分钟稳定排序的全部片段。
  final List<WeekTimeSegment> segments;

  /// 首次进入本周时的滚动顶部（`0..1380`，整点）。
  final int initialScrollMinute;

  bool get isEmpty => segments.isEmpty;

  /// 某个日期列内的片段（按顶部分钟排序）。
  List<WeekTimeSegment> segmentsForDay(int dayIndex) => <WeekTimeSegment>[
    for (final WeekTimeSegment segment in segments)
      if (segment.dayIndex == dayIndex) segment,
  ];

  /// 某任务的某个业务日片段；不存在时为 `null`。
  WeekTimeSegment? segmentOf(String taskId, DateTime day) {
    final DateTime target = AppDate.dateOnly(day);
    for (final WeekTimeSegment segment in segments) {
      if (segment.task.id == taskId && segment.day == target) return segment;
    }
    return null;
  }

  WeekTimeLayout copyWith({
    DateTime? weekStart,
    List<WeekTimeSegment>? segments,
    int? initialScrollMinute,
  }) => WeekTimeLayout(
    weekStart: weekStart ?? this.weekStart,
    segments: segments ?? this.segments,
    initialScrollMinute: initialScrollMinute ?? this.initialScrollMinute,
  );

  @override
  String toString() =>
      'WeekTimeLayout(${AppDate.dayShort(weekStart)}, '
      '${segments.length} segments, initial: $initialScrollMinute)';
}

/// 时间网格的纯计算入口。
class CalendarWeekTimeLayout {
  const CalendarWeekTimeLayout._();

  /// 计算一周的片段、横向并排与初始滚动位置。
  ///
  /// [minVisibleMinutes] 是最小可见/命中矩形高度换算成的分钟数：
  /// 仅供短任务与零时长标记做高度例外，**不会**移动真实开始时刻。
  static WeekTimeLayout compute({
    required DateTime weekStart,
    required Iterable<CalendarTask> tasks,
    double minVisibleMinutes = 0,
  }) {
    final DateTime start = CalendarDateMath.dateOnly(weekStart);
    final DateTime endExclusive = CalendarDateMath.addDays(
      start,
      CalendarDateMath.daysPerWeek,
    );
    final double minimum = minVisibleMinutes.isFinite && minVisibleMinutes > 0
        ? minVisibleMinutes.clamp(0, WeekTimeLayout.minutesPerDay).toDouble()
        : 0;

    final List<CalendarTask> sorted = CalendarTaskLayout.sortTasks(tasks);
    final List<_RawSegment> raw = <_RawSegment>[];

    for (int order = 0; order < sorted.length; order++) {
      final CalendarTask task = sorted[order];
      final DateTime taskStart = task.start;
      final DateTime taskEnd = task.end;

      // 零时长：只在开始日画一个真实时刻标记，不虚构一小时或全天。
      if (taskStart.isAtSameMomentAs(taskEnd)) {
        if (taskStart.isBefore(start) || !taskStart.isBefore(endExclusive)) {
          continue;
        }
        final int dayIndex = taskStart.difference(start).inDays;
        final DateTime dayStart = CalendarDateMath.addDays(start, dayIndex);
        final double minute = minuteOfDay(taskStart);
        final _VisualSpan visual = _visualSpan(minute, minute, minimum);
        raw.add(
          _RawSegment(
            task: task,
            day: dayStart,
            dayIndex: dayIndex,
            startMinute: minute,
            endMinute: minute,
            visualStartMinute: visual.start,
            visualEndMinute: visual.end,
            continuesBefore: false,
            continuesAfter: false,
            zeroDuration: true,
            order: order,
          ),
        );
        continue;
      }

      if (!taskEnd.isAfter(taskStart)) continue;
      // 与本周没有正时长交集。
      if (!taskEnd.isAfter(start) || !taskStart.isBefore(endExclusive)) {
        continue;
      }

      for (
        int dayIndex = 0;
        dayIndex < CalendarDateMath.daysPerWeek;
        dayIndex++
      ) {
        final DateTime dayStart = CalendarDateMath.addDays(start, dayIndex);
        final DateTime dayEnd = CalendarDateMath.addDays(dayStart, 1);
        final DateTime from = taskStart.isAfter(dayStart)
            ? taskStart
            : dayStart;
        final DateTime to = taskEnd.isBefore(dayEnd) ? taskEnd : dayEnd;
        if (!to.isAfter(from)) continue;

        final double startMinute = minuteOfDay(from);
        final double endMinute = to.isAtSameMomentAs(dayEnd)
            ? WeekTimeLayout.minutesPerDay.toDouble()
            : minuteOfDay(to);
        final _VisualSpan visual = _visualSpan(startMinute, endMinute, minimum);
        raw.add(
          _RawSegment(
            task: task,
            day: dayStart,
            dayIndex: dayIndex,
            startMinute: startMinute,
            endMinute: endMinute,
            visualStartMinute: visual.start,
            visualEndMinute: visual.end,
            continuesBefore: dayIndex == 0 && taskStart.isBefore(dayStart),
            continuesAfter:
                dayIndex == CalendarDateMath.daysPerWeek - 1 &&
                taskEnd.isAfter(dayEnd),
            zeroDuration: false,
            order: order,
          ),
        );
      }
    }

    _assignLanes(raw);

    raw.sort((_RawSegment a, _RawSegment b) {
      final int byDay = a.dayIndex.compareTo(b.dayIndex);
      if (byDay != 0) return byDay;
      final int byStart = a.visualStartMinute.compareTo(b.visualStartMinute);
      if (byStart != 0) return byStart;
      return a.order.compareTo(b.order);
    });

    final List<WeekTimeSegment> segments = <WeekTimeSegment>[
      for (final _RawSegment segment in raw)
        WeekTimeSegment(
          task: segment.task,
          day: segment.day,
          dayIndex: segment.dayIndex,
          startMinute: segment.startMinute,
          endMinute: segment.endMinute,
          visualStartMinute: segment.visualStartMinute,
          visualEndMinute: segment.visualEndMinute,
          lane: segment.lane,
          laneCount: segment.laneCount,
          continuesBefore: segment.continuesBefore,
          continuesAfter: segment.continuesAfter,
          zeroDuration: segment.zeroDuration,
          order: segment.order,
        ),
    ];

    return WeekTimeLayout(
      weekStart: start,
      segments: List<WeekTimeSegment>.unmodifiable(segments),
      initialScrollMinute: initialScrollMinuteFor(segments),
    );
  }

  /// 最小可见/命中高度例外：正常从真实顶部向下扩展；靠近日终时以 `24:00`
  /// 为底边向上扩展，最终矩形始终留在当日画布内。
  static _VisualSpan _visualSpan(
    double startMinute,
    double endMinute,
    double minimum,
  ) {
    if (minimum <= 0 || endMinute - startMinute >= minimum) {
      return _VisualSpan(startMinute, endMinute);
    }
    if (startMinute + minimum > WeekTimeLayout.minutesPerDay) {
      return _VisualSpan(WeekTimeLayout.minutesPerDay - minimum, 1440);
    }
    return _VisualSpan(startMinute, startMinute + minimum);
  }

  /// 以**最终矩形**做同日 first-fit 横向并排；最后按重叠组最大并排数等分宽度。
  ///
  /// 横向列按既有 `CalendarTaskLayout` 查询顺序分配（design D3），不按开始时刻
  /// 重排：开始更晚但查询顺序更靠前的任务先占左侧列。时间先后只用于重叠分组，
  /// 分组与等分宽度仍由真实/最小矩形区间决定。
  static void _assignLanes(List<_RawSegment> raw) {
    for (
      int dayIndex = 0;
      dayIndex < CalendarDateMath.daysPerWeek;
      dayIndex++
    ) {
      final List<_RawSegment> stableOrder = <_RawSegment>[
        for (final _RawSegment segment in raw)
          if (segment.dayIndex == dayIndex) segment,
      ]..sort((_RawSegment a, _RawSegment b) => a.order.compareTo(b.order));
      if (stableOrder.isEmpty) continue;

      final List<List<_RawSegment>> lanes = <List<_RawSegment>>[];
      for (final _RawSegment segment in stableOrder) {
        int target = -1;
        for (int lane = 0; lane < lanes.length; lane++) {
          if (lanes[lane].every(
            (_RawSegment placed) => !_overlaps(placed, segment),
          )) {
            target = lane;
            break;
          }
        }
        if (target == -1) {
          target = lanes.length;
          lanes.add(<_RawSegment>[]);
        }
        segment.lane = target;
        lanes[target].add(segment);
      }

      // 传递相交的重叠组按时间排序识别；组内 lane 可能按查询顺序交错，
      // 但最大并排数仍等于该组实际需要的横向列数。
      final List<_RawSegment> timeOrder = List<_RawSegment>.of(stableOrder)
        ..sort((_RawSegment a, _RawSegment b) {
          final int byStart = a.visualStartMinute.compareTo(
            b.visualStartMinute,
          );
          if (byStart != 0) return byStart;
          final int byEnd = a.visualEndMinute.compareTo(b.visualEndMinute);
          if (byEnd != 0) return byEnd;
          return a.order.compareTo(b.order);
        });

      int index = 0;
      while (index < timeOrder.length) {
        double groupEnd = timeOrder[index].visualEndMinute;
        int next = index + 1;
        int maxLane = timeOrder[index].lane;
        while (next < timeOrder.length &&
            timeOrder[next].visualStartMinute < groupEnd) {
          if (timeOrder[next].visualEndMinute > groupEnd) {
            groupEnd = timeOrder[next].visualEndMinute;
          }
          if (timeOrder[next].lane > maxLane) {
            maxLane = timeOrder[next].lane;
          }
          next += 1;
        }
        final int laneCount = maxLane + 1;
        for (int member = index; member < next; member++) {
          timeOrder[member].laneCount = laneCount;
        }
        index = next;
      }
    }
  }

  static bool _overlaps(_RawSegment a, _RawSegment b) =>
      a.visualStartMinute < b.visualEndMinute &&
      b.visualStartMinute < a.visualEndMinute;

  /// 业务墙钟相对当日 `00:00` 的分钟数（保留秒的小数部分）。
  static double minuteOfDay(DateTime wall) =>
      wall.hour * 60 +
      wall.minute +
      wall.second / 60 +
      wall.millisecond / 60000;

  /// 完整业务墙钟：`YYYY.MM.DD HH:mm`。
  static String wallClockLabel(DateTime wall) => formatBusinessWallClock(wall);

  /// 由片段集合推导初始滚动顶部：缺省 `07:00`，有更早可见片段时取其顶部整点。
  static int initialScrollMinuteFor(Iterable<WeekTimeSegment> segments) {
    double? earliest;
    for (final WeekTimeSegment segment in segments) {
      final double top = segment.startMinute;
      if (earliest == null || top < earliest) earliest = top;
    }
    if (earliest == null ||
        earliest >= WeekTimeLayout.defaultInitialScrollMinute) {
      return WeekTimeLayout.defaultInitialScrollMinute;
    }
    final int minute = (earliest / 60).floor() * 60;
    return minute.clamp(0, WeekTimeLayout.minutesPerDay - 60);
  }
}

/// 最小高度例外前后的视觉区间。
class _VisualSpan {
  const _VisualSpan(this.start, this.end);

  final double start;
  final double end;
}

/// 计算过程中的可变片段（lane/laneCount 在并排阶段写入）。
class _RawSegment {
  _RawSegment({
    required this.task,
    required this.day,
    required this.dayIndex,
    required this.startMinute,
    required this.endMinute,
    required this.visualStartMinute,
    required this.visualEndMinute,
    required this.continuesBefore,
    required this.continuesAfter,
    required this.zeroDuration,
    required this.order,
  });

  final CalendarTask task;
  final DateTime day;
  final int dayIndex;
  final double startMinute;
  final double endMinute;
  final double visualStartMinute;
  final double visualEndMinute;
  final bool continuesBefore;
  final bool continuesAfter;
  final bool zeroDuration;
  final int order;

  int lane = 0;
  int laneCount = 1;
}
