import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/field/features/calendar/calendar_metrics.dart';
import 'package:pandora_actions/field/features/holiday/holiday_models.dart';
import 'package:pandora_actions/field/features/holiday/holiday_store.dart';
import 'package:pandora_actions/field/pages/field_home_page.dart';

import '../holiday/support.dart';
import 'home_test_support.dart';

void main() {
  testWidgets('返回首页时重读已过期节假日标记', (tester) async {
    final day = DateTime.utc(2026, 11, 5);
    DateTime now = DateTime.utc(2026, 11, 1);
    final repository = FakeHolidayCalendarRepository();
    final store = HolidayCalendarStore(
      repository: repository,
      clock: () => now,
    );
    addTearDown(store.dispose);
    await pumpHome(tester, holidayCalendarStore: store, withDownloads: true);
    expect(find.byKey(CalendarKeys.holidayBadge(day)), findsNothing);
    final navigator = Navigator.of(tester.element(find.byType(FieldHomePage)));
    unawaited(
      navigator.push<void>(
        MaterialPageRoute<void>(
          builder: (_) => const Scaffold(body: Text('详情')),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    final int before = repository.reads.length;
    repository.days[day] = holidayDay(day, HolidayCalendarKind.holidayRest);
    now = now.add(const Duration(hours: 2));
    navigator.pop();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump();
    expect(repository.reads.length, greaterThan(before));
    expect(find.byKey(CalendarKeys.holidayBadge(day)), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
