/// 周视图「七列日期轴 + 二十四小时时间画布」的**纯布局计算**。
///
/// 本文件只做坐标与矩形计算，不依赖 [BuildContext]，因此可以逐条单测：
///
/// * 时间一律使用业务墙钟（[BusinessTime.parseInstant] 的结果）；
/// * 跨天任务在业务日 `00:00` 切成逐日片段，周前后裁剪到周一 / 周日边界；
/// * 结束恰为某日 `00:00` 时不在该日产生正时长片段；
/// * `WeekTimeSegment` 是**源片段**（每任务每日最多一条正时长片段），零时长
///   任务也保留为源片段；
/// * 渲染块按真实半开区间边界扫描：活动任务 1 条 → [WeekTaskBlock]，2 条以上
///   → [WeekOverlapBlock]（全宽 `+n`）；最小可见矩形不参与统计；
/// * 同一任务可被多个不连续冲突段切开，普通块与聚合块交替；
/// * 最终矩形限制在 `00:00–24:00` 内，靠近日终时以 `24:00` 为底边向上扩展；
/// * 初始滚动取本周裁剪后**源片段**的最早顶部，缺省 `07:00`。
library;

import 'dart:math' as math;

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

  /// 兼容旧调用方：重叠不再横向并排，普通片段始终占满日期列。
  @Deprecated('重叠改为 +n 聚合；所有普通块占满日期列')
  int get lane => 0;

  @Deprecated('重叠改为 +n 聚合；所有普通块占满日期列')
  int get laneCount => 1;

  @Deprecated('重叠改为 +n 聚合；所有普通块占满日期列')
  double get leftFraction => 0;

  @Deprecated('重叠改为 +n 聚合；所有普通块占满日期列')
  double get widthFraction => 1;

  static const double _epsilon = 0.0001;

  @override
  String toString() =>
      'WeekTimeSegment(${task.id}, day $dayIndex, '
      '${startMinute.toStringAsFixed(1)}..${endMinute.toStringAsFixed(1)}, '
      '${zeroDuration ? 'zero' : 'positive'})';
}

/// 周视图的一个渲染块：普通条或 `+n` 聚合条。
///
/// 块时间使用真实半开区间边界；[visualStartMinute]/[visualEndMinute] 只表达
/// 最小可见/点击高度例外，不参与重叠统计。
sealed class WeekRenderBlock {
  const WeekRenderBlock({
    required this.day,
    required this.dayIndex,
    required this.startMinute,
    required this.endMinute,
    required this.visualStartMinute,
    required this.visualEndMinute,
    required this.order,
  });

  final DateTime day;
  final int dayIndex;
  final double startMinute;
  final double endMinute;
  final double visualStartMinute;
  final double visualEndMinute;

  /// 既有查询顺序中的稳定序号；聚合块取活动任务中的最小值。
  final int order;

  double get durationMinutes => endMinute - startMinute;
  double get visualMinutes => visualEndMinute - visualStartMinute;
  bool get usesMinimumHeight => visualMinutes > durationMinutes + 0.0001;

  String get timeRangeLabel =>
      '${_clock(startMinute)}–${_clock(endMinute == 1440 ? 1440 : endMinute)}';

  static String _clock(double minute) {
    final int total = minute.round().clamp(0, 1440);
    final int hour = total ~/ 60;
    final int value = total % 60;
    return '${hour.toString().padLeft(2, '0')}:'
        '${value.toString().padLeft(2, '0')}';
  }
}

/// 单任务普通块：真实活动集合恰好只有一条任务。
@immutable
final class WeekTaskBlock extends WeekRenderBlock {
  const WeekTaskBlock({
    required super.day,
    required super.dayIndex,
    required super.startMinute,
    required super.endMinute,
    required super.visualStartMinute,
    required super.visualEndMinute,
    required super.order,
    required this.source,
    required this.isFirstPiece,
    required this.isLastPiece,
  });

  final WeekTimeSegment source;
  final bool isFirstPiece;
  final bool isLastPiece;

  CalendarTask get task => source.task;

  bool get zeroDuration => source.zeroDuration;

  /// 周边界续接只挂在当天第一/最后一个普通块，内部切段不重复画。
  bool get continuesBefore => source.continuesBefore && isFirstPiece;
  bool get continuesAfter => source.continuesAfter && isLastPiece;

  @override
  String toString() =>
      'WeekTaskBlock(${task.id}, day $dayIndex, '
      '${startMinute.toStringAsFixed(1)}..${endMinute.toStringAsFixed(1)})';
}

/// 重叠聚合块：真实活动任务至少两条，全宽显示 `+n`。
@immutable
final class WeekOverlapBlock extends WeekRenderBlock {
  const WeekOverlapBlock({
    required super.day,
    required super.dayIndex,
    required super.startMinute,
    required super.endMinute,
    required super.visualStartMinute,
    required super.visualEndMinute,
    required super.order,
    required this.sources,
  });

  /// 活动任务源片段，按既有查询顺序稳定排列且每个任务只出现一次。
  final List<WeekTimeSegment> sources;

  int get count => sources.length;

  List<CalendarTask> get tasks => List<CalendarTask>.unmodifiable(
    sources.map((WeekTimeSegment source) => source.task),
  );

  String get countLabel => '+$count';

  @override
  String toString() =>
      'WeekOverlapBlock(day $dayIndex, '
      '${startMinute.toStringAsFixed(1)}..${endMinute.toStringAsFixed(1)}, '
      '+$count)';
}

/// 周视图顶部固定「全天」区中的一个连续横条。
///
/// 只表示某任务在连续自然日里完整覆盖 `00:00–24:00` 的片段；不足整日的
/// 首尾片段仍由 [WeekTimeSegment] 放到下方时间轴。这里不新增任务类型或
/// 后端字段，完全由既有起止时刻派生。
@immutable
class WeekAllDaySegment {
  const WeekAllDaySegment({
    required this.task,
    required this.startDayIndex,
    required this.endDayIndex,
    required this.startDay,
    required this.endDayExclusive,
    required this.lane,
    required this.continuesBefore,
    required this.continuesAfter,
    required this.order,
  });

  final CalendarTask task;

  /// 连续整日片段的第一个日期列（0 = 周一）。
  final int startDayIndex;

  /// 连续整日片段的结束列（不包含）。
  final int endDayIndex;

  /// 片段第一天的业务日（UTC 标记，只含年月日）。
  final DateTime startDay;

  /// 片段结束后的第一天（不包含）。
  final DateTime endDayExclusive;

  /// 全天横条的纵向行号（0 起）。
  final int lane;

  /// 连续整日片段从周一延续自上一周。
  final bool continuesBefore;

  /// 连续整日片段从周日延续到下一周。
  final bool continuesAfter;

  /// 既有任务排序中的稳定序号。
  final int order;

  int get dayCount => endDayIndex - startDayIndex;

  @override
  String toString() =>
      'WeekAllDaySegment(${task.id}, days $startDayIndex..$endDayIndex, '
      'lane $lane)';
}

/// 一周的顶部全天区与下方时间轴布局结果。
@immutable
class WeekTimeLayout {
  const WeekTimeLayout({
    required this.weekStart,
    required this.segments,
    required this.blocks,
    required this.initialScrollMinute,
    required this.allDaySegments,
    required this.allDayLaneCount,
    required this.allDayHiddenCounts,
  });

  /// 一天的总分钟数。
  static const int minutesPerDay = 24 * 60;

  /// 缺省初始滚动位置：`07:00`。
  static const int defaultInitialScrollMinute = 7 * 60;

  /// 顶部全天区固定展示的行数；更多全天横条隐藏并由 `+N` 提示。
  static const int allDayVisibleLaneCount = 2;

  /// 周一（业务日历日）。
  final DateTime weekStart;

  /// 下方时间轴的源片段（每任务每日最多一条；按日期列、顶部分钟稳定排序）。
  final List<WeekTimeSegment> segments;

  /// 按真实边界切出的渲染块：普通块与 `+n` 聚合块交替。
  final List<WeekRenderBlock> blocks;

  /// 顶部固定全天区中的连续可见整日横条；隐藏日只计入隐藏数量。
  final List<WeekAllDaySegment> allDaySegments;

  /// 顶部全天区实际分配到的可见行数，不超过两行。
  final int allDayLaneCount;

  /// 每个日期列因全天区只展示两行而被隐藏的任务数量（下标 0 = 周一）。
  final List<int> allDayHiddenCounts;

  /// 首次进入本周时的滚动顶部（`0..1380`，整点）。
  final int initialScrollMinute;

  bool get isEmpty => segments.isEmpty && allDaySegments.isEmpty;

  /// 某个日期列内的下方时间轴源片段（按顶部分钟排序）。
  List<WeekTimeSegment> segmentsForDay(int dayIndex) => <WeekTimeSegment>[
    for (final WeekTimeSegment segment in segments)
      if (segment.dayIndex == dayIndex) segment,
  ];

  /// 某个日期列内的渲染块（按真实开始分钟稳定排序）。
  List<WeekRenderBlock> blocksForDay(int dayIndex) => <WeekRenderBlock>[
    for (final WeekRenderBlock block in blocks)
      if (block.dayIndex == dayIndex) block,
  ];

  /// 所有 `+n` 聚合块，供测试与无障碍汇总。
  List<WeekOverlapBlock> get overlapBlocks => <WeekOverlapBlock>[
    for (final WeekRenderBlock block in blocks)
      if (block is WeekOverlapBlock) block,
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
    List<WeekRenderBlock>? blocks,
    int? initialScrollMinute,
    List<WeekAllDaySegment>? allDaySegments,
    int? allDayLaneCount,
    List<int>? allDayHiddenCounts,
  }) => WeekTimeLayout(
    weekStart: weekStart ?? this.weekStart,
    segments: segments ?? this.segments,
    blocks: blocks ?? this.blocks,
    initialScrollMinute: initialScrollMinute ?? this.initialScrollMinute,
    allDaySegments: allDaySegments ?? this.allDaySegments,
    allDayLaneCount: allDayLaneCount ?? this.allDayLaneCount,
    allDayHiddenCounts: allDayHiddenCounts ?? this.allDayHiddenCounts,
  );

  @override
  String toString() =>
      'WeekTimeLayout(${AppDate.dayShort(weekStart)}, '
      '${segments.length} source segments, ${blocks.length} render blocks, '
      '${allDaySegments.length} all-day runs, '
      'all-day lanes: $allDayLaneCount, '
      'hidden: $allDayHiddenCounts, initial: $initialScrollMinute)';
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
    final List<_RawAllDay> allDayRaw = <_RawAllDay>[];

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

      final List<int> fullDays = <int>[];
      for (
        int dayIndex = 0;
        dayIndex < CalendarDateMath.daysPerWeek;
        dayIndex++
      ) {
        final DateTime dayStart = CalendarDateMath.addDays(start, dayIndex);
        final DateTime dayEnd = CalendarDateMath.addDays(dayStart, 1);
        // 闭区间末日：后端把全天任务归整到 `23:59:59.999`，若仍要求覆盖到次日
        // `00:00`，真实的全天任务会被判成「不足整日」而落入下方时间轴。
        final DateTime dayEndInclusive = dayEnd.subtract(
          const Duration(milliseconds: 1),
        );
        final DateTime from = taskStart.isAfter(dayStart)
            ? taskStart
            : dayStart;
        final DateTime to = taskEnd.isBefore(dayEnd) ? taskEnd : dayEnd;
        if (!to.isAfter(from)) continue;

        // 完整覆盖自然日：只进入顶部固定全天区，不再进入下方时间轴。
        final bool fullDay =
            !from.isAfter(dayStart) && !to.isBefore(dayEndInclusive);
        if (fullDay) {
          fullDays.add(dayIndex);
          continue;
        }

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

      // 连续整日合并为一根横条；首尾不足整日的片段已进入上方时间轴。
      if (fullDays.isNotEmpty) {
        int runStart = fullDays.first;
        int previous = runStart;
        for (int index = 1; index <= fullDays.length; index++) {
          final bool continues =
              index < fullDays.length && fullDays[index] == previous + 1;
          if (continues) {
            previous = fullDays[index];
            continue;
          }
          final int runEnd = previous + 1;
          allDayRaw.add(
            _RawAllDay(
              task: task,
              startDayIndex: runStart,
              endDayIndex: runEnd,
              continuesBefore: runStart == 0 && taskStart.isBefore(start),
              continuesAfter:
                  runEnd == CalendarDateMath.daysPerWeek &&
                  taskEnd.isAfter(endExclusive),
              order: order,
            ),
          );
          if (index < fullDays.length) {
            runStart = fullDays[index];
            previous = runStart;
          }
        }
      }
    }

    final _AllDayPackingResult allDay = _packAllDay(start, allDayRaw);

    raw.sort((_RawSegment a, _RawSegment b) {
      final int byDay = a.dayIndex.compareTo(b.dayIndex);
      if (byDay != 0) return byDay;
      final int byStart = a.startMinute.compareTo(b.startMinute);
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
          continuesBefore: segment.continuesBefore,
          continuesAfter: segment.continuesAfter,
          zeroDuration: segment.zeroDuration,
          order: segment.order,
        ),
    ];

    final List<WeekRenderBlock> blocks = _buildBlocks(segments, minimum);

    return WeekTimeLayout(
      weekStart: start,
      segments: List<WeekTimeSegment>.unmodifiable(segments),
      blocks: List<WeekRenderBlock>.unmodifiable(blocks),
      initialScrollMinute: initialScrollMinuteFor(segments),
      allDaySegments: allDay.segments,
      allDayLaneCount: allDay.laneCount,
      allDayHiddenCounts: allDay.hiddenCounts,
    );
  }

  /// 按真实半开区间边界构造渲染块。
  ///
  /// 关键约束：
  /// * 只用真实 `startMinute/endMinute`，最小可见矩形不参与；
  /// * 零时长不进入正时长边界集合，单独保留点标记；
  /// * 相邻区间只有活动任务集合完全相同才合并；不按传递连通组吞并；
  /// * `+n` 的 n 是该段活动任务数，按既有查询顺序排列。
  static List<WeekRenderBlock> _buildBlocks(
    List<WeekTimeSegment> segments,
    double minimum,
  ) {
    final List<WeekTaskBlock> zeroBlocks = <WeekTaskBlock>[];
    final Map<int, List<WeekTimeSegment>> positiveByDay =
        <int, List<WeekTimeSegment>>{};
    for (final WeekTimeSegment segment in segments) {
      if (segment.zeroDuration) {
        zeroBlocks.add(
          WeekTaskBlock(
            day: segment.day,
            dayIndex: segment.dayIndex,
            startMinute: segment.startMinute,
            endMinute: segment.endMinute,
            visualStartMinute: segment.visualStartMinute,
            visualEndMinute: segment.visualEndMinute,
            order: segment.order,
            source: segment,
            isFirstPiece: true,
            isLastPiece: true,
          ),
        );
        continue;
      }
      positiveByDay
          .putIfAbsent(segment.dayIndex, () => <WeekTimeSegment>[])
          .add(segment);
    }

    final List<WeekRenderBlock> blocks = <WeekRenderBlock>[];
    for (
      int dayIndex = 0;
      dayIndex < CalendarDateMath.daysPerWeek;
      dayIndex++
    ) {
      final List<WeekTimeSegment> daySegments =
          positiveByDay[dayIndex] ?? const <WeekTimeSegment>[];
      if (daySegments.isEmpty) continue;

      final Map<int, List<WeekTimeSegment>> starts =
          <int, List<WeekTimeSegment>>{};
      final Map<int, List<WeekTimeSegment>> ends =
          <int, List<WeekTimeSegment>>{};
      final Set<int> boundarySet = <int>{0, _dayMicros};
      for (final WeekTimeSegment segment in daySegments) {
        final int start = _microsOfMinute(segment.startMinute);
        final int end = _microsOfMinute(segment.endMinute);
        starts.putIfAbsent(start, () => <WeekTimeSegment>[]).add(segment);
        ends.putIfAbsent(end, () => <WeekTimeSegment>[]).add(segment);
        boundarySet.add(start);
        boundarySet.add(end);
      }
      final List<int> boundaries = boundarySet.toList()..sort();

      final Map<String, WeekTimeSegment> active = <String, WeekTimeSegment>{};
      final List<_BlockDraft> drafts = <_BlockDraft>[];
      for (int index = 0; index < boundaries.length - 1; index++) {
        final int boundary = boundaries[index];
        for (final WeekTimeSegment segment
            in ends[boundary] ?? const <WeekTimeSegment>[]) {
          active.remove(segment.task.id);
        }
        for (final WeekTimeSegment segment
            in starts[boundary] ?? const <WeekTimeSegment>[]) {
          active[segment.task.id] = segment;
        }
        final int next = boundaries[index + 1];
        if (next <= boundary || active.isEmpty) continue;

        final List<WeekTimeSegment> members = active.values.toList()
          ..sort(
            (WeekTimeSegment a, WeekTimeSegment b) =>
                a.order.compareTo(b.order),
          );
        final bool sameAsLast =
            drafts.isNotEmpty &&
            drafts.last.end == boundary &&
            drafts.last.sameMembers(members);
        if (sameAsLast) {
          drafts.last.end = next;
        } else {
          drafts.add(_BlockDraft(members: members, start: boundary, end: next));
        }
      }

      // 普通块的首/末标记用于周边界续接：只在当天该任务第一个/最后一个
      // 普通块显示，内部 `+n` 切段不重复画续接。
      final Map<String, List<_BlockDraft>> normalByTask =
          <String, List<_BlockDraft>>{};
      for (final _BlockDraft draft in drafts) {
        if (!draft.isOverlap) {
          normalByTask
              .putIfAbsent(draft.members.single.task.id, () => <_BlockDraft>[])
              .add(draft);
        }
      }

      for (int index = 0; index < drafts.length; index++) {
        final _BlockDraft draft = drafts[index];
        final double start = _minutesOfMicros(draft.start);
        final double end = _minutesOfMicros(draft.end);
        final double nextStart = index + 1 < drafts.length
            ? _minutesOfMicros(drafts[index + 1].start)
            : WeekTimeLayout.minutesPerDay.toDouble();
        // Keep the drawing and hit region inside the free space before the
        // next real block. Minimum height must not obscure an adjacent task
        // or aggregate; semantic time boundaries and +n counts stay intact.
        final _VisualSpan visual = _VisualSpan(
          start,
          math.min(math.max(end, start + minimum), nextStart),
        );
        if (draft.isOverlap) {
          blocks.add(
            WeekOverlapBlock(
              day: draft.members.first.day,
              dayIndex: dayIndex,
              startMinute: _minutesOfMicros(draft.start),
              endMinute: _minutesOfMicros(draft.end),
              visualStartMinute: visual.start,
              visualEndMinute: visual.end,
              order: draft.members
                  .map((WeekTimeSegment s) => s.order)
                  .reduce((int a, int b) => a < b ? a : b),
              sources: List<WeekTimeSegment>.unmodifiable(draft.members),
            ),
          );
          continue;
        }
        final WeekTimeSegment source = draft.members.single;
        final List<_BlockDraft> taskPieces =
            normalByTask[source.task.id] ?? const <_BlockDraft>[];
        blocks.add(
          WeekTaskBlock(
            day: source.day,
            dayIndex: dayIndex,
            startMinute: _minutesOfMicros(draft.start),
            endMinute: _minutesOfMicros(draft.end),
            visualStartMinute: visual.start,
            visualEndMinute: visual.end,
            order: source.order,
            source: source,
            isFirstPiece: taskPieces.isNotEmpty && taskPieces.first == draft,
            isLastPiece: taskPieces.isNotEmpty && taskPieces.last == draft,
          ),
        );
      }
    }

    blocks.addAll(zeroBlocks);
    blocks.sort((WeekRenderBlock a, WeekRenderBlock b) {
      final int byDay = a.dayIndex.compareTo(b.dayIndex);
      if (byDay != 0) return byDay;
      final int byStart = a.startMinute.compareTo(b.startMinute);
      if (byStart != 0) return byStart;
      final int aZero = a is WeekTaskBlock && a.zeroDuration ? 1 : 0;
      final int bZero = b is WeekTaskBlock && b.zeroDuration ? 1 : 0;
      if (aZero != bZero) return aZero.compareTo(bZero);
      return a.order.compareTo(b.order);
    });
    return blocks;
  }

  static const int _dayMicros = 24 * 60 * 60 * 1000000;

  static int _microsOfMinute(double minute) => (minute * 60 * 1000000).round();

  static double _minutesOfMicros(int micros) => micros / (60 * 1000000);

  /// 逐日分配最多两行可见全天条；保留前一天可见行以维持连接，空位由当日
  /// 隐藏候选按任务稳定顺序补入。完整整日但当天被挤出的任务不绘制横条，
  /// 只在当天底部计入 `+N`。
  static _AllDayPackingResult _packAllDay(
    DateTime weekStart,
    List<_RawAllDay> raw,
  ) {
    final List<int> hiddenCounts = List<int>.filled(
      CalendarDateMath.daysPerWeek,
      0,
    );
    for (
      int dayIndex = 0;
      dayIndex < CalendarDateMath.daysPerWeek;
      dayIndex++
    ) {
      final List<_RawAllDay> candidates = <_RawAllDay>[
        for (final _RawAllDay run in raw)
          if (dayIndex >= run.startDayIndex && dayIndex < run.endDayIndex) run,
      ]..sort((_RawAllDay a, _RawAllDay b) => a.order.compareTo(b.order));

      final Map<int, _RawAllDay> chosen = <int, _RawAllDay>{};
      if (dayIndex > 0) {
        for (final _RawAllDay run in candidates) {
          final int? previousLane = run.visibleLanes[dayIndex - 1];
          if (previousLane != null) chosen[previousLane] = run;
        }
      }

      for (int lane = 0; lane < WeekTimeLayout.allDayVisibleLaneCount; lane++) {
        if (chosen.containsKey(lane)) continue;
        for (final _RawAllDay run in candidates) {
          if (chosen.containsValue(run)) continue;
          chosen[lane] = run;
          break;
        }
      }

      for (final MapEntry<int, _RawAllDay> entry in chosen.entries) {
        entry.value.visibleLanes[dayIndex] = entry.key;
      }
      hiddenCounts[dayIndex] = candidates.length - chosen.length;
    }

    final List<_RawAllDayBar> bars = <_RawAllDayBar>[];
    for (final _RawAllDay run in raw) {
      int? start;
      int? lane;
      for (
        int dayIndex = 0;
        dayIndex <= CalendarDateMath.daysPerWeek;
        dayIndex++
      ) {
        final int? current = dayIndex < CalendarDateMath.daysPerWeek
            ? run.visibleLanes[dayIndex]
            : null;
        if (start != null && (current == null || current != lane)) {
          bars.add(
            _RawAllDayBar(
              run: run,
              startDayIndex: start,
              endDayIndex: dayIndex,
              lane: lane!,
            ),
          );
          start = null;
          lane = null;
        }
        if (start == null && current != null) {
          start = dayIndex;
          lane = current;
        }
      }
    }

    bars.sort((_RawAllDayBar a, _RawAllDayBar b) {
      final int byStart = a.startDayIndex.compareTo(b.startDayIndex);
      if (byStart != 0) return byStart;
      final int byLane = a.lane.compareTo(b.lane);
      if (byLane != 0) return byLane;
      return a.run.order.compareTo(b.run.order);
    });

    int laneCount = 0;
    final List<WeekAllDaySegment> segments = <WeekAllDaySegment>[
      for (final _RawAllDayBar bar in bars)
        WeekAllDaySegment(
          task: bar.run.task,
          startDayIndex: bar.startDayIndex,
          endDayIndex: bar.endDayIndex,
          startDay: CalendarDateMath.addDays(weekStart, bar.startDayIndex),
          endDayExclusive: CalendarDateMath.addDays(weekStart, bar.endDayIndex),
          lane: bar.lane,
          continuesBefore:
              bar.run.continuesBefore &&
              bar.startDayIndex == bar.run.startDayIndex,
          continuesAfter:
              bar.run.continuesAfter && bar.endDayIndex == bar.run.endDayIndex,
          order: bar.run.order,
        ),
    ];
    for (final _RawAllDayBar bar in bars) {
      if (bar.lane + 1 > laneCount) laneCount = bar.lane + 1;
    }

    return _AllDayPackingResult(
      segments: List<WeekAllDaySegment>.unmodifiable(segments),
      hiddenCounts: List<int>.unmodifiable(hiddenCounts),
      laneCount: laneCount,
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

/// 边界扫描中的可合并块草稿；成员顺序即查询顺序。
class _BlockDraft {
  _BlockDraft({required this.members, required this.start, required this.end});

  final List<WeekTimeSegment> members;
  final int start;
  int end;

  bool get isOverlap => members.length > 1;

  bool sameMembers(List<WeekTimeSegment> other) {
    if (members.length != other.length) return false;
    for (int index = 0; index < members.length; index++) {
      if (members[index].task.id != other[index].task.id) return false;
    }
    return true;
  }
}

/// 计算过程中的可变片段。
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
}

/// 计算过程中的原始全天片段；可见行按天写入 [visibleLanes]。
class _RawAllDay {
  _RawAllDay({
    required this.task,
    required this.startDayIndex,
    required this.endDayIndex,
    required this.continuesBefore,
    required this.continuesAfter,
    required this.order,
  });

  final CalendarTask task;
  final int startDayIndex;
  final int endDayIndex;
  final bool continuesBefore;
  final bool continuesAfter;
  final int order;

  /// 每个日期列最终可见的纵向行；`null` 表示当天被隐藏。
  final List<int?> visibleLanes = List<int?>.filled(
    CalendarDateMath.daysPerWeek,
    null,
  );
}

/// 逐日分配后、按 task + lane 连续日合并的可见全天条。
class _RawAllDayBar {
  const _RawAllDayBar({
    required this.run,
    required this.startDayIndex,
    required this.endDayIndex,
    required this.lane,
  });

  final _RawAllDay run;
  final int startDayIndex;
  final int endDayIndex;
  final int lane;
}

/// 全天区逐日分配结果。
class _AllDayPackingResult {
  const _AllDayPackingResult({
    required this.segments,
    required this.hiddenCounts,
    required this.laneCount,
  });

  final List<WeekAllDaySegment> segments;
  final List<int> hiddenCounts;
  final int laneCount;
}
