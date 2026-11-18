import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/field/features/calendar/calendar_metrics.dart';
import 'package:pandora_actions/field/features/calendar/calendar_models.dart';
import 'package:pandora_actions/field/features/holiday/holiday_models.dart';
import 'package:pandora_actions/field/features/holiday/holiday_store.dart';

import '../holiday/support.dart';
import 'calendar_test_support.dart';

void main() {
  testWidgets('员工端任务月视图显示休/班，任务条仍在', (WidgetTester tester) async {
    final DateTime rest = DateTime.utc(2026, 9, 15);
    final DateTime makeup = DateTime.utc(2026, 9, 19);
    final DateTime weekend = DateTime.utc(2026, 9, 20);
    final FakeCalendarRepository tasks = FakeCalendarRepository(<CalendarTask>[
      calendarTask('t1', '任务一', DateTime.utc(2026, 9, 15, 1)),
    ]);
    final store = HolidayCalendarStore(
      repository: FakeHolidayCalendarRepository(
        days: <DateTime, HolidayCalendarDay>{
          rest: holidayDay(rest, HolidayCalendarKind.holidayRest),
          makeup: holidayDay(makeup, HolidayCalendarKind.makeupWork),
        },
      ),
    );
    addTearDown(store.dispose);
    await store.ensureRange(DateTime.utc(2026, 9), DateTime.utc(2026, 10));

    await pumpCalendarPage(
      tester,
      repository: tasks,
      holidayCalendarStore: store,
    );

    expect(find.byKey(CalendarKeys.holidayBadge(rest)), findsOneWidget);
    expect(find.byKey(CalendarKeys.holidayBadge(makeup)), findsOneWidget);
    expect(find.byKey(CalendarKeys.holidayBadge(weekend)), findsNothing);
    expect(find.byKey(CalendarKeys.monthTaskBar('t1', rest)), findsOneWidget);

    final AppColors colors = AppTheme.colors(
      tester.element(find.byKey(CalendarKeys.monthGrid)),
    );
    Color? dateColor(DateTime day) => tester
        .widget<Text>(
          find.descendant(
            of: find.byKey(CalendarKeys.dayCell(day)),
            matching: find.text('${day.day}'),
          ),
        )
        .style
        ?.color;
    // 周末色只由星期决定：补班周六和普通周日同为较淡主题色，工作日休息
    // 仍使用主文字色，与首页/日志/人员日历一致。
    expect(dateColor(makeup), colors.inkMuted);
    expect(dateColor(weekend), colors.inkMuted);
    expect(dateColor(rest), colors.ink);
    expect(tester.takeException(), isNull);
  });

  testWidgets('公共日历失败时员工端月视图仍显示任务且无标记', (WidgetTester tester) async {
    final DateTime rest = DateTime.utc(2026, 9, 15);
    final FakeCalendarRepository tasks = FakeCalendarRepository(<CalendarTask>[
      calendarTask('t1', '任务一', DateTime.utc(2026, 9, 15, 1)),
    ]);
    final store = HolidayCalendarStore(
      repository: FakeHolidayCalendarRepository(failure: StateError('offline')),
    );
    addTearDown(store.dispose);

    await pumpCalendarPage(
      tester,
      repository: tasks,
      holidayCalendarStore: store,
    );

    expect(find.byKey(CalendarKeys.holidayBadge(rest)), findsNothing);
    expect(find.byKey(CalendarKeys.monthTaskBar('t1', rest)), findsOneWidget);
    expect(find.text('任务一'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('跨月连续滚动后新月份日期按实际日期显示标记', (WidgetTester tester) async {
    final DateTime octoberRest = DateTime.utc(2026, 10, 1);
    final store = HolidayCalendarStore(
      repository: FakeHolidayCalendarRepository(
        days: <DateTime, HolidayCalendarDay>{
          octoberRest: holidayDay(octoberRest, HolidayCalendarKind.holidayRest),
        },
      ),
    );
    addTearDown(store.dispose);

    await pumpCalendarPage(
      tester,
      repository: FakeCalendarRepository(),
      holidayCalendarStore: store,
    );
    await tester.drag(
      find.byKey(CalendarKeys.monthGrid),
      const Offset(0, -250),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(CalendarKeys.holidayBadge(octoberRest)), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('连续滚动期间旧区间响应迟到不回退共享日期标记', (WidgetTester tester) async {
    final DateTime sharedDate = DateTime.utc(2026, 10, 1);
    final repository = _LateOldRangeHolidayRepository(sharedDate);
    final store = HolidayCalendarStore(repository: repository);
    addTearDown(store.dispose);
    addTearDown(() {
      if (!repository.oldRangeGate.isCompleted) {
        repository.oldRangeGate.complete();
      }
    });

    await pumpCalendarPage(
      tester,
      repository: FakeCalendarRepository(),
      holidayCalendarStore: store,
    );
    for (int i = 0; i < 10 && repository.reads.isEmpty; i++) {
      await tester.pump(const Duration(milliseconds: 20));
    }
    expect(repository.reads, hasLength(1), reason: '首屏应先发起旧区间请求');

    await tester.drag(
      find.byKey(CalendarKeys.monthGrid),
      const Offset(0, -250),
    );
    await tester.pumpAndSettle();
    expect(repository.reads.length, greaterThan(1), reason: '连续滚动应发起新区间请求');

    final Finder badge = find.byKey(CalendarKeys.holidayBadge(sharedDate));
    expect(badge, findsOneWidget);
    expect(
      find.descendant(of: badge, matching: find.text('班')),
      findsOneWidget,
      reason: '新区间返回后共享日期应显示补班',
    );

    repository.oldRangeGate.complete();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(badge, findsOneWidget);
    expect(
      find.descendant(of: badge, matching: find.text('班')),
      findsOneWidget,
      reason: '旧区间迟到不得把共享日期回退为休息',
    );
    expect(find.descendant(of: badge, matching: find.text('休')), findsNothing);
    expect(tester.takeException(), isNull);
  });
}

class _LateOldRangeHolidayRepository extends FakeHolidayCalendarRepository {
  _LateOldRangeHolidayRepository(this.sharedDate);

  final DateTime sharedDate;
  final Completer<void> oldRangeGate = Completer<void>();

  @override
  Future<List<HolidayCalendarDay>> readRange({
    required DateTime from,
    required DateTime toExclusive,
  }) async {
    reads.add((from: from, toExclusive: toExclusive));
    if (reads.length == 1) {
      await oldRangeGate.future;
      return completeHolidayRange(
        from: from,
        toExclusive: toExclusive,
        overrides: <DateTime, HolidayCalendarDay>{
          sharedDate: holidayDay(sharedDate, HolidayCalendarKind.holidayRest),
        },
      );
    }
    return completeHolidayRange(
      from: from,
      toExclusive: toExclusive,
      overrides: <DateTime, HolidayCalendarDay>{
        sharedDate: holidayDay(sharedDate, HolidayCalendarKind.makeupWork),
      },
    );
  }
}
