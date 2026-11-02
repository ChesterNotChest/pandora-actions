import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/field/features/calendar/calendar_models.dart';
import 'package:pandora_actions/field/features/calendar/calendar_week_time_layout.dart';

import 'calendar_visual_fixtures_v3.dart';

/// 视觉夹具进入周布局的输入契约。
///
/// `calendar_visual_fixtures_v3.dart` 中的日期一律按业务墙钟 UTC 构造；
/// 该回归用例确保 `dayV3Tasks()` 的全天/零时长夹具不会因 local/UTC 混用
/// 生出零长度正片段，导致连通组峰值为 0、列选择为空。
void main() {
  test('weekThreeLane_visualDayFixture_localWallClockNormalized', () {
    final WeekTimeLayout layout = CalendarWeekTimeLayout.compute(
      weekStart: DateTime.utc(2026, 10, 12),
      tasks: dayV3Tasks(),
      minVisibleMinutes: 50,
    );
    // 全天区只有一行：两条重叠的整日任务里后到者被挤出，按天计入 +N。
    expect(layout.allDaySegments, hasLength(1));
    expect(layout.allDayHiddenCounts.any((int hidden) => hidden > 0), isTrue);
    expect(layout.segments, hasLength(2));
    expect(
      layout.segments.every((WeekTimeSegment segment) => segment.zeroDuration),
      isTrue,
      reason: 'dayV3Tasks 只有跨日全天与两个零时长标记，不得因 local/UTC 混用产生正时长段',
    );
    expect(layout.overlapBlocks, isEmpty);
    expect(
      layout.taskBlocks.where((WeekTaskBlock block) => !block.zeroDuration),
      isEmpty,
    );
  });

  test('weekThreeLane_visualDayFixture_computesWithBoundedColumns', () {
    final Map<String, List<CalendarTask>> fixtures =
        <String, List<CalendarTask>>{
          'day': dayV3Tasks(),
          'week': weekV3Tasks(),
          'weekTime': weekTimeV3Tasks(),
          'weekCrossDay': weekCrossDayV3Tasks(),
          'weekOverlap': weekOverlapV3Tasks(),
          'weekOverflow': weekOverflowV3Tasks(),
          'month': monthV3Tasks(),
          'monthSixWeeks': monthSixWeekV3Tasks(),
        };
    for (final MapEntry<String, List<CalendarTask>> entry in fixtures.entries) {
      final WeekTimeLayout layout = CalendarWeekTimeLayout.compute(
        weekStart: DateTime.utc(2026, 10, 12),
        tasks: entry.value,
        minVisibleMinutes: 50,
      );
      for (final WeekRenderBlock block in layout.blocks) {
        expect(
          block.columnIndex,
          lessThan(block.columnCount),
          reason: '${entry.key}: 日期 ${block.dayIndex}，活动数不应超过连通组峰值列宽',
        );
        expect(block.columnCount, inInclusiveRange(1, 3));
        expect(block.columnIndex, inInclusiveRange(0, 2));
      }
    }
  });
}
