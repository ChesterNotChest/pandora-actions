import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/errors/app_failure.dart';
import 'package:pandora_actions/field/features/daily_plans/daily_plan_models.dart';

import 'support.dart';

void main() {
  group('每日事项时刻合同', () {
    test('表单固定业务日零点并编码为前一日16:00Z', () {
      final DateTime instant = DailyPlanTimes.instantForDate(
        testBusinessTime,
        DateTime.utc(2026, 11, 6),
      );
      expect(
        DailyPlanTimes.encodeInstant(testBusinessTime, instant),
        '2026-11-05T16:00:00.000Z',
      );
    });

    test('仅改内容也使用业务日零点而不是保留旧时刻', () {
      final DateTime start = DailyPlanTimes.instantForDate(
        testBusinessTime,
        DateTime.utc(2026, 11, 5),
      );
      expect(
        DailyPlanTimes.encodeInstant(testBusinessTime, start),
        '2026-11-04T16:00:00.000Z',
      );
    });

    test('拖动保留14:30:45.123且只改年月日', () {
      final DateTime original = testInstant(2026, 11, 5, 14, 30, 45, 123);
      final DateTime moved = DailyPlanTimes.moveToDate(
        testBusinessTime,
        original,
        DateTime.utc(2026, 11, 6),
      );
      expect(
        DailyPlanTimes.encodeInstant(testBusinessTime, moved),
        '2026-11-06T06:30:45.123Z',
      );
      final DateTime wall = testBusinessTime.toWall(moved);
      expect(wall, DateTime.utc(2026, 11, 6, 14, 30, 45, 123));
    });

    test('业务日期按东八区切分而不是设备本地日期', () {
      final DateTime plan = testInstant(2026, 11, 6, 0, 0);
      expect(testBusinessTime.dateOfInstant(plan), DateTime.utc(2026, 11, 6));
      expect(
        testBusinessTime.dateOfInstant(
          DateTime.utc(2026, 11, 5, 15, 59, 59, 999),
        ),
        DateTime.utc(2026, 11, 5),
      );
    });

    test('月查询为左闭右开业务边界', () {
      final range = DailyPlanTimes.monthRange(
        testBusinessTime,
        DateTime.utc(2026, 11),
      );
      expect(range.start, DateTime.utc(2026, 10, 31, 16));
      expect(range.end, DateTime.utc(2026, 11, 30, 16));
      expect(range.end, isNot(range.start));
    });
  });

  group('每日事项领域边界', () {
    test('模型只含 id content startInstant', () {
      final DailyPlan plan = testPlan(
        1,
        DateTime.utc(2026, 11, 5, 14, 30),
        content: '只属于我',
      );
      expect(plan.id, 1);
      expect(plan.content, '只属于我');
      expect(plan.startInstant, testInstant(2026, 11, 5, 14, 30));
      expect(plan.copyWith(content: '修改').content, '修改');
      expect(plan.copyWith(content: '修改').startInstant, plan.startInstant);
    });

    test('空白内容识别为无内容', () {
      expect(
        draftFor(DateTime.utc(2026, 11, 6), content: '   ').hasContent,
        isFalse,
      );
      expect(
        draftFor(DateTime.utc(2026, 11, 6), content: ' 事项 ').normalizedContent,
        '事项',
      );
    });

    test('失败对象不泄露技术细节并区分权限', () {
      final DailyPlansFailure denied = DailyPlansFailure.from(
        AppFailure.forbidden(),
      );
      expect(denied.kind, DailyPlansFailureKind.denied);
      expect(denied.userMessage.contains('权限'), isTrue);
      final DailyPlansFailure network = DailyPlansFailure.from(
        AppFailure.network(),
      );
      expect(network.kind, DailyPlansFailureKind.network);
      expect(network.userMessage.contains('网络'), isTrue);
    });
  });
}
