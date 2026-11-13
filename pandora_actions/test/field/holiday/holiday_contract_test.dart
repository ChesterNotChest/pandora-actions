import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/field/features/holiday/holiday_models.dart';
import 'package:pandora_actions/field/features/holiday/holiday_repository.dart';

import 'support.dart';

void main() {
  final DateTime from = DateTime.utc(2026, 10, 1);
  final DateTime to = DateTime.utc(2026, 10, 4);

  test('完整区间按日期归一、排序并通过校验', () {
    final List<HolidayCalendarDay> validated = validateHolidayCalendarRange(
      from: from,
      toExclusive: to,
      days: <HolidayCalendarDay>[
        holidayDay(DateTime.utc(2026, 10, 3), HolidayCalendarKind.weekendRest),
        holidayDay(from, HolidayCalendarKind.holidayRest),
        holidayDay(DateTime.utc(2026, 10, 2), HolidayCalendarKind.regularWork),
      ],
    );

    expect(validated.map((day) => day.date), <DateTime>[
      DateTime.utc(2026, 10, 1),
      DateTime.utc(2026, 10, 2),
      DateTime.utc(2026, 10, 3),
    ]);
  });

  test('缺日、重复和窗口外日期都拒绝整份响应', () {
    for (final List<HolidayCalendarDay> invalid in <List<HolidayCalendarDay>>[
      <HolidayCalendarDay>[
        holidayDay(from, HolidayCalendarKind.holidayRest),
        holidayDay(DateTime.utc(2026, 10, 2), HolidayCalendarKind.regularWork),
      ],
      <HolidayCalendarDay>[
        holidayDay(from, HolidayCalendarKind.holidayRest),
        holidayDay(from, HolidayCalendarKind.makeupWork),
        holidayDay(DateTime.utc(2026, 10, 2), HolidayCalendarKind.regularWork),
      ],
      completeHolidayRange(from: from, toExclusive: to)..add(
        holidayDay(DateTime.utc(2026, 10, 4), HolidayCalendarKind.weekendRest),
      ),
    ]) {
      expect(
        () => validateHolidayCalendarRange(
          from: from,
          toExclusive: to,
          days: invalid,
        ),
        throwsA(isA<HolidayCalendarDataException>()),
      );
    }
  });
}
