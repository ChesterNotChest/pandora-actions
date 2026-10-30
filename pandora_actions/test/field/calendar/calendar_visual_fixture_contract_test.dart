import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';
import 'package:pandora_actions/field/features/calendar/calendar_models.dart';

import 'calendar_visual_fixtures_v3.dart';

void main() {
  test('日历视觉夹具仅使用实际视图允许的任务状态', () {
    final Map<String, List<CalendarTask>> fixtures = {
      'month': monthV3Tasks(),
      'monthSixWeeks': monthSixWeekV3Tasks(),
      'week': weekV3Tasks(),
      'weekTime': weekTimeV3Tasks(),
      'weekCrossDay': weekCrossDayV3Tasks(),
      'weekOverlap': weekOverlapV3Tasks(),
      'weekOverflow': weekOverflowV3Tasks(),
      'day': dayV3Tasks(),
    };
    for (final fixture in fixtures.entries) {
      for (final task in fixture.value) {
        expect(
          task.status,
          isIn([TaskStatus.ongoing, TaskStatus.toBeClosed, TaskStatus.closed]),
          reason: '${fixture.key}: ${task.id} 不应作为可显示日历任务',
        );
      }
    }
  });
}
