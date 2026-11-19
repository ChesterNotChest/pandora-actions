/// 每日事项周内连续段布局 —— 纯布局计算，不依赖 Widget。
///
/// 与任务月历的 `calendar_layout.dart` 使用同一套连续段思路，但只服务
/// 私有每日事项：先按开始时刻和 id 决定每天前 [maxVisiblePerDay] 条，
/// 再把同一事项在一周内**连续可见**的日期合并成一根横条；跨周才在周界
/// 分段，跨月不额外切段。共享任务/人员月历仍走原有布局，不受本文件影响。
library;

import 'package:flutter/foundation.dart';

import '../../../core/time/business_time.dart';
import '../calendar/calendar_date_math.dart';
import 'daily_plan_models.dart';

/// 每日事项的一根周内连续条。
///
/// 一个 segment 属于某一周，覆盖该周内连续的一段可见日期；同一事项跨周
/// 会得到多个 segment，但周内不会按天拆成多张独立卡片。
@immutable
class DailyPlanSpanSegment {
  const DailyPlanSpanSegment({
    required this.plan,
    required this.weekStart,
    required this.startColumn,
    required this.endColumn,
    required this.firstVisibleDay,
    required this.lastVisibleDay,
    required this.lane,
    required this.paintIndex,
    required this.order,
    required this.continuesBefore,
    required this.continuesAfter,
  });

  final DailyPlan plan;

  /// 该 segment 所在周的周一。
  final DateTime weekStart;

  /// 起始/结束列（0 = 周一，6 = 周日）。
  final int startColumn;
  final int endColumn;

  /// 该 segment 实际可见的首/末日期，用于稳定 Key 与语义。
  final DateTime firstVisibleDay;
  final DateTime lastVisibleDay;

  /// 物理行位；同 lane 的 segment 不重叠。
  final int lane;

  /// 绘制序号：越大越在上层。只用于稳定绘制，不改变业务排序。
  final int paintIndex;

  /// 既有排序中的稳定序号（开始时刻、id）。
  final int order;

  /// 周界之外是否仍有该事项的覆盖日期（仅表达数据跨度，不虚构日期）。
  final bool continuesBefore;
  final bool continuesAfter;

  int get spanColumns => endColumn - startColumn + 1;

  @override
  String toString() =>
      'DailyPlanSpanSegment(${plan.id}, week $weekStart, '
      'col $startColumn..$endColumn, lane $lane, paint $paintIndex)';
}

/// 某一周的每日事项连续条与隐藏计数。
@immutable
class DailyPlanWeekBands {
  const DailyPlanWeekBands({
    required this.weekStart,
    required this.segments,
    required this.hiddenCounts,
    required this.laneCount,
  });

  final DateTime weekStart;

  /// 绘制顺序（下层 → 上层）。
  final List<DailyPlanSpanSegment> segments;

  /// 该周内仍被隐藏事项的日期 → 未显示条数。
  final Map<DateTime, int> hiddenCounts;

  /// 出现过隐藏计数的日期集合，便于测试与语义标注。
  Set<DateTime> get hiddenHintDays => hiddenCounts.keys.toSet();

  /// 实际使用的 lane 数（≤ 每日可见条数）。
  final int laneCount;

  @override
  String toString() =>
      'DailyPlanWeekBands($weekStart, ${segments.length} segments, '
      'lanes: $laneCount, hints: ${hiddenCounts.length})';
}

/// 每日事项连续段的纯计算入口。
class DailyPlanWeekLayout {
  const DailyPlanWeekLayout._();

  /// 计算 [weekStart] 所在周的每日事项连续条。
  ///
  /// 1. 事项按开始时刻、id 排序，与控制器可见顺序一致；每天只标记前
  ///    [maxVisiblePerDay] 条为可见。
  /// 2. 同一事项在本周内连续可见的日期合并成 run；可见区间被隐藏日期打断
  ///    时分成多个 run，绝不把隐藏日期画进条内。
  /// 3. run 按起始列、稳定序号做 first-fit lane 分配；正常情况下每天至多
  ///    两条可见，两条 lane 足够，重叠条不会互相遮挡。
  /// 4. 每天实际未画出的数量作为 `+n` 计数；lane 溢出降级为隐藏时也计入。
  static DailyPlanWeekBands weekBands({
    required DateTime weekStart,
    required Iterable<DailyPlan> plans,
    required BusinessTime businessTime,
    int maxVisiblePerDay = 2,
  }) {
    assert(maxVisiblePerDay > 0);
    final DateTime normalizedWeekStart = CalendarDateMath.startOfWeek(
      weekStart,
    );
    final List<DateTime> weekDays = CalendarDateMath.weekDays(
      normalizedWeekStart,
    );
    final DateTime weekEnd = weekDays.last;

    // 按 id 去重，避免跨月缓存合并后重复传入时画出重复条。
    final Map<int, _PlanSpan> spanById = <int, _PlanSpan>{};
    for (final DailyPlan plan in plans) {
      final DateTime start = businessTime.dateOfInstant(plan.startInstant);
      final DateTime end = businessTime.dateOfInstant(plan.endInstant);
      if (end.isBefore(start)) continue;
      if (end.isBefore(normalizedWeekStart) || start.isAfter(weekEnd)) continue;
      spanById[plan.id] = _PlanSpan(plan: plan, startDay: start, endDay: end);
    }

    final List<_PlanSpan> sorted = spanById.values.toList(growable: false)
      ..sort((_PlanSpan a, _PlanSpan b) {
        final int byTime = a.plan.startInstant.compareTo(b.plan.startInstant);
        return byTime != 0 ? byTime : a.plan.id.compareTo(b.plan.id);
      });
    final Map<int, int> orderById = <int, int>{
      for (int index = 0; index < sorted.length; index++)
        sorted[index].plan.id: index,
    };

    final Map<DateTime, List<_PlanSpan>> covering = <DateTime, List<_PlanSpan>>{
      for (final DateTime day in weekDays) day: <_PlanSpan>[],
    };
    for (final _PlanSpan span in sorted) {
      for (final DateTime day in weekDays) {
        if (!span.startDay.isAfter(day) && !span.endDay.isBefore(day)) {
          covering[day]!.add(span);
        }
      }
    }

    final Map<DateTime, Set<int>> visibleIds = <DateTime, Set<int>>{
      for (final DateTime day in weekDays)
        day: <int>{
          for (final _PlanSpan span in covering[day]!.take(maxVisiblePerDay))
            span.plan.id,
        },
    };

    final List<_RawSegment> rawSegments = <_RawSegment>[];
    for (final _PlanSpan span in sorted) {
      final List<int> visibleColumns = <int>[
        for (int column = 0; column < weekDays.length; column++)
          if (visibleIds[weekDays[column]]!.contains(span.plan.id)) column,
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
          _rawSegment(
            span: span,
            order: orderById[span.plan.id] ?? 0,
            weekDays: weekDays,
            weekStart: normalizedWeekStart,
            weekEnd: weekEnd,
            startColumn: runStart,
            endColumn: previous,
          ),
        );
        runStart = column;
        previous = column;
      }
      rawSegments.add(
        _rawSegment(
          span: span,
          order: orderById[span.plan.id] ?? 0,
          weekDays: weekDays,
          weekStart: normalizedWeekStart,
          weekEnd: weekEnd,
          startColumn: runStart,
          endColumn: previous,
        ),
      );
    }

    // 起始列优先，再按稳定业务 order；同起点时开始更早的事项留在更靠上的
    // lane，不为视觉方便另造比较键。
    rawSegments.sort((_RawSegment a, _RawSegment b) {
      final int byStart = a.startColumn.compareTo(b.startColumn);
      if (byStart != 0) return byStart;
      return a.order.compareTo(b.order);
    });

    // 每天最多两条可见，run 的区间图可用两条 lane first-fit 着色；若数据
    // 异常仍需要第三条，则诚实降级为隐藏并计入当天 +n，不叠到其他条上。
    final List<List<_RawSegment>> lanes = <List<_RawSegment>>[];
    for (final _RawSegment segment in rawSegments) {
      int target = -1;
      for (int lane = 0; lane < lanes.length; lane++) {
        final bool free = lanes[lane].every(
          (_RawSegment placed) =>
              placed.endColumn < segment.startColumn ||
              placed.startColumn > segment.endColumn,
        );
        if (free) {
          target = lane;
          break;
        }
      }
      if (target == -1) {
        if (lanes.length < maxVisiblePerDay) {
          target = lanes.length;
          lanes.add(<_RawSegment>[]);
        } else {
          // 不叠到其他条上；该段未进入 placed，下面按总覆盖数自动计入 +n。
          continue;
        }
      }
      segment.lane = target;
      lanes[target].add(segment);
    }

    final List<_RawSegment> placed = <_RawSegment>[
      for (final List<_RawSegment> lane in lanes) ...lane,
    ];
    placed.sort((_RawSegment a, _RawSegment b) {
      final int bySpan = b.spanColumns.compareTo(a.spanColumns);
      if (bySpan != 0) return bySpan;
      final int byStart = a.startColumn.compareTo(b.startColumn);
      if (byStart != 0) return byStart;
      return a.order.compareTo(b.order);
    });

    final List<DailyPlanSpanSegment> segments = <DailyPlanSpanSegment>[
      for (int paint = 0; paint < placed.length; paint++)
        DailyPlanSpanSegment(
          plan: placed[paint].span.plan,
          weekStart: normalizedWeekStart,
          startColumn: placed[paint].startColumn,
          endColumn: placed[paint].endColumn,
          firstVisibleDay: placed[paint].firstVisibleDay,
          lastVisibleDay: placed[paint].lastVisibleDay,
          lane: placed[paint].lane,
          paintIndex: paint,
          order: placed[paint].order,
          continuesBefore: placed[paint].continuesBefore,
          continuesAfter: placed[paint].continuesAfter,
        ),
    ];

    // 未显示数量 = 当天覆盖数 - 当天真正画出的条数；lane 溢出被降级为
    // 隐藏的条也计入，保证 +n 与浮窗语义一致。
    final Map<DateTime, int> hiddenCounts = <DateTime, int>{};
    for (final DateTime day in weekDays) {
      final int total = covering[day]!.length;
      final int shown = placed
          .where(
            (_RawSegment segment) =>
                !day.isBefore(segment.firstVisibleDay) &&
                !day.isAfter(segment.lastVisibleDay),
          )
          .length;
      final int hidden = total - shown;
      if (hidden > 0) hiddenCounts[day] = hidden;
    }

    return DailyPlanWeekBands(
      weekStart: normalizedWeekStart,
      segments: List<DailyPlanSpanSegment>.unmodifiable(segments),
      hiddenCounts: Map<DateTime, int>.unmodifiable(hiddenCounts),
      laneCount: lanes.length,
    );
  }

  static _RawSegment _rawSegment({
    required _PlanSpan span,
    required int order,
    required List<DateTime> weekDays,
    required DateTime weekStart,
    required DateTime weekEnd,
    required int startColumn,
    required int endColumn,
  }) {
    return _RawSegment(
      span: span,
      order: order,
      startColumn: startColumn,
      endColumn: endColumn,
      firstVisibleDay: weekDays[startColumn],
      lastVisibleDay: weekDays[endColumn],
      continuesBefore: startColumn == 0 && span.startDay.isBefore(weekStart),
      continuesAfter:
          endColumn == weekDays.length - 1 && span.endDay.isAfter(weekEnd),
    );
  }
}

@immutable
class _PlanSpan {
  const _PlanSpan({
    required this.plan,
    required this.startDay,
    required this.endDay,
  });

  final DailyPlan plan;
  final DateTime startDay;
  final DateTime endDay;
}

class _RawSegment {
  _RawSegment({
    required this.span,
    required this.order,
    required this.startColumn,
    required this.endColumn,
    required this.firstVisibleDay,
    required this.lastVisibleDay,
    required this.continuesBefore,
    required this.continuesAfter,
  });

  final _PlanSpan span;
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
