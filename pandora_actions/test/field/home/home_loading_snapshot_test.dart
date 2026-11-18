import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/field/features/calendar/calendar_metrics.dart';
import 'package:pandora_actions/field/features/daily_plans/daily_plan_models.dart';
import 'package:pandora_actions/field/features/daily_plans/daily_plans_section.dart';
import 'package:pandora_actions/field/features/home/home_greeting_header.dart';
import 'package:pandora_actions/field/features/home/home_grid.dart';
import 'package:pandora_actions/field/pages/field_home_page.dart';

import '../daily_plans/support.dart';
import 'home_test_support.dart';

void main() {
  testWidgets('首次读取较慢时首页摘要与月历网格仍可见且不整页加载', (WidgetTester tester) async {
    final FakeDailyPlansRepository daily = FakeDailyPlansRepository();
    final Completer<List<DailyPlan>> gate = Completer<List<DailyPlan>>();
    daily.onRead = (_, _) => gate.future;

    await pumpHome(tester, dailyRepository: daily, withDownloads: true);

    expect(find.byType(HomeSummaryStrip), findsOneWidget);
    expect(find.byType(HomeGreetingHeader), findsOneWidget);
    expect(find.byKey(FieldHomePage.notificationBellKey), findsOneWidget);
    expect(find.text('事件纪'), findsOneWidget);
    expect(find.text('任务看板'), findsOneWidget);
    expect(find.byKey(DailyPlansKeys.calendar), findsOneWidget);
    expect(
      find.byKey(CalendarKeys.monthGrid),
      findsOneWidget,
      reason: '每日事项读取挂起时月历网格仍应可见',
    );
    expect(find.byKey(DailyPlansKeys.status), findsOneWidget);
    expect(find.text('正在读取本月每日事项…'), findsOneWidget);
    expect(
      find.byType(CircularProgressIndicator),
      findsOneWidget,
      reason: '唯一的进度指示器应属于每日事项轻量状态',
    );
    expect(
      find.descendant(
        of: find.byKey(DailyPlansKeys.status),
        matching: find.byType(CircularProgressIndicator),
      ),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);

    gate.complete(const <DailyPlan>[]);
    await tester.pumpAndSettle();
    expect(find.byKey(DailyPlansKeys.status), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('刷新进行中保留旧条目与+n且首页摘要月历仍可见', (WidgetTester tester) async {
    final FakeDailyPlansRepository daily = FakeDailyPlansRepository(
      plans: <DailyPlan>[
        testPlan(1, DateTime.utc(2026, 11, 5, 9), content: '第一条'),
        testPlan(2, DateTime.utc(2026, 11, 5, 10), content: '第二条'),
        testPlan(3, DateTime.utc(2026, 11, 5, 11), content: '第三条'),
      ],
    );
    await pumpHome(tester, dailyRepository: daily, withDownloads: true);
    expect(find.byKey(DailyPlansKeys.bar(1)), findsOneWidget);
    expect(find.byKey(DailyPlansKeys.bar(2)), findsOneWidget);
    expect(find.text('+1'), findsOneWidget);

    final Completer<List<DailyPlan>> gate = Completer<List<DailyPlan>>();
    daily.onRead = (_, _) => gate.future;
    final DailyPlansSectionState section = tester.state<DailyPlansSectionState>(
      find.byType(DailyPlansSection),
    );
    final Future<void> refreshing = section.widget.controller.refresh();
    await tester.pump();

    expect(find.byKey(DailyPlansKeys.bar(1)), findsOneWidget);
    expect(find.byKey(DailyPlansKeys.bar(2)), findsOneWidget);
    expect(find.byKey(DailyPlansKeys.bar(3)), findsNothing);
    expect(find.text('+1'), findsOneWidget);
    expect(find.byKey(DailyPlansKeys.status), findsOneWidget);
    expect(find.text('正在刷新本月每日事项…'), findsOneWidget);
    expect(find.byType(HomeSummaryStrip), findsOneWidget);
    expect(find.byType(HomeGreetingHeader), findsOneWidget);
    expect(find.byKey(FieldHomePage.notificationBellKey), findsOneWidget);
    expect(find.byKey(DailyPlansKeys.calendar), findsOneWidget);
    expect(find.byKey(CalendarKeys.monthGrid), findsOneWidget);
    expect(
      find.byType(CircularProgressIndicator),
      findsOneWidget,
      reason: '刷新中唯一的进度指示器应属于每日事项区域，而不是整页加载',
    );
    expect(
      find.descendant(
        of: find.byKey(DailyPlansKeys.status),
        matching: find.byType(CircularProgressIndicator),
      ),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);

    gate.complete(daily.plans);
    await refreshing;
    await tester.pumpAndSettle();
    expect(find.byKey(DailyPlansKeys.status), findsNothing);
    expect(find.byKey(DailyPlansKeys.bar(1)), findsOneWidget);
    expect(find.text('+1'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
