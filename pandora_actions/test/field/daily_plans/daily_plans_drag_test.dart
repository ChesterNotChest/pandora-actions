import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/field/features/calendar/calendar_continuous_month_view.dart';
import 'package:pandora_actions/field/features/daily_plans/daily_plan_models.dart';
import 'package:pandora_actions/field/features/daily_plans/daily_plans_controller.dart';

import 'page_support.dart';
import 'support.dart';

Future<TestGesture> _longPress(WidgetTester tester, Finder source) async {
  final TestGesture gesture = await tester.startGesture(
    tester.getCenter(source),
  );
  await tester.pump(kLongPressTimeout + const Duration(milliseconds: 80));
  return gesture;
}

Future<void> _release(
  WidgetTester tester,
  TestGesture gesture,
  Offset target,
) async {
  await gesture.moveTo(target);
  await tester.pump(const Duration(milliseconds: 80));
  await gesture.up();
  await tester.pump(const Duration(milliseconds: 120));
  await tester.pump(const Duration(milliseconds: 120));
}

void main() {
  testWidgets('浮窗拖动期间刷新移除事项仍保留源至手势结束', (tester) async {
    final repo = FakeDailyPlansRepository(
      plans: [
        testPlan(1, DateTime.utc(2026, 11, 5, 9)),
        testPlan(2, DateTime.utc(2026, 11, 5, 10)),
        testPlan(3, DateTime.utc(2026, 11, 5, 11)),
      ],
    );
    final controller = await pumpDailySection(tester, repository: repo);
    await tester.tap(
      find.byKey(DailyPlansKeys.hiddenHint(DateTime.utc(2026, 11, 5))),
    );
    await tester.pumpAndSettle();
    final gesture = await _longPress(
      tester,
      find.byKey(DailyPlansKeys.hiddenItem(3)),
    );
    repo.plans.removeWhere((item) => item.id == 3);
    await controller.refresh();
    await tester.pump();
    expect(find.byKey(DailyPlansKeys.hiddenItem(3)), findsOneWidget);
    await gesture.cancel();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byKey(DailyPlansKeys.hiddenMenu), findsNothing);
    expect(repo.updates, isEmpty);
  });
  testWidgets('改期在途时再次拖动提示等待且不重复请求', (tester) async {
    final plan = testPlan(1, DateTime.utc(2026, 11, 5, 9));
    final repo = FakeDailyPlansRepository(plans: [plan]);
    final controller = await pumpDailySection(tester, repository: repo);
    final pending = Completer<DailyPlan>();
    repo.onUpdate = (id, content, instant) => pending.future;
    final first = controller.move(plan, DateTime.utc(2026, 11, 6));
    await tester.pump();
    final gesture = await _longPress(tester, find.byKey(DailyPlansKeys.bar(1)));
    final target = tester.getCenter(
      find.byKey(DailyPlansKeys.dayTarget(DateTime.utc(2026, 11, 7))),
    );
    await _release(tester, gesture, target);
    expect(repo.updates, hasLength(1));
    expect(find.text('该事项正在保存，请稍后再试。'), findsOneWidget);
    expect(controller.plansOnDay(DateTime.utc(2026, 11, 6)).single.id, 1);
    pending.complete(
      plan.copyWith(startInstant: testInstant(2026, 11, 6, 9, 0)),
    );
    await first;
  });
  testWidgets('长按可见条目拖到目标日期只改年月日并保留14:30:45.123', (WidgetTester tester) async {
    final plan = testPlan(
      1,
      DateTime.utc(2026, 11, 5, 14, 30, 45, 123),
      content: '拖动我',
    );
    final repo = FakeDailyPlansRepository(plans: <DailyPlan>[plan]);
    final controller = await pumpDailySection(tester, repository: repo);
    final TestGesture gesture = await _longPress(
      tester,
      find.byKey(DailyPlansKeys.bar(1)),
    );
    final Offset target = tester.getCenter(
      find.byKey(DailyPlansKeys.dayTarget(DateTime.utc(2026, 11, 6))),
    );
    await _release(tester, gesture, target);
    expect(repo.updates, hasLength(1));
    expect(
      DailyPlanTimes.encodeInstant(
        controller.businessTime,
        repo.updates.single.startInstant!,
      ),
      '2026-11-06T06:30:45.123Z',
    );
    expect(find.byKey(DailyPlansKeys.bar(1)), findsOneWidget);
  });

  testWidgets('取消拖动不发请求且停止边缘滚动', (WidgetTester tester) async {
    final plan = testPlan(
      1,
      DateTime.utc(2026, 11, 5, 14, 30, 45, 123),
      content: '取消我',
    );
    final repo = FakeDailyPlansRepository(plans: <DailyPlan>[plan]);
    await pumpDailySection(tester, repository: repo);
    final String before = tester
        .widget<Text>(find.byKey(DailyPlansKeys.monthLabel))
        .data!;
    final TestGesture gesture = await _longPress(
      tester,
      find.byKey(DailyPlansKeys.bar(1)),
    );
    await gesture.moveTo(const Offset(195, 830));
    await tester.pump(const Duration(milliseconds: 300));
    await gesture.cancel();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(seconds: 1));
    expect(repo.updates, isEmpty);
    expect(find.byKey(DailyPlansKeys.bar(1)), findsOneWidget);
    expect(
      tester.widget<Text>(find.byKey(DailyPlansKeys.monthLabel)).data,
      before,
    );
  });

  testWidgets('更新失败回滚日期并显示可读错误', (WidgetTester tester) async {
    final plan = testPlan(
      1,
      DateTime.utc(2026, 11, 5, 14, 30, 45, 123),
      content: '失败回滚',
    );
    final repo = FakeDailyPlansRepository(plans: <DailyPlan>[plan])
      ..onUpdate = (_, _, _) => Future<DailyPlan>.error(
        const DailyPlansFailure(
          DailyPlansFailureKind.network,
          '网络不可用，请检查连接后重试。',
        ),
      );
    await pumpDailySection(tester, repository: repo);
    final TestGesture gesture = await _longPress(
      tester,
      find.byKey(DailyPlansKeys.bar(1)),
    );
    final Offset target = tester.getCenter(
      find.byKey(DailyPlansKeys.dayTarget(DateTime.utc(2026, 11, 6))),
    );
    await _release(tester, gesture, target);
    await tester.pump(const Duration(milliseconds: 300));
    expect(repo.updates, hasLength(1));
    expect(find.byKey(DailyPlansKeys.bar(1)), findsOneWidget);
    expect(find.textContaining('网络不可用'), findsOneWidget);
  });

  testWidgets('浮窗拖出仅视觉隐藏源Draggable保持挂载且边缘连续更新', (WidgetTester tester) async {
    final repo = FakeDailyPlansRepository(
      plans: <DailyPlan>[
        testPlan(1, DateTime.utc(2026, 11, 5, 9), content: '第一条'),
        testPlan(2, DateTime.utc(2026, 11, 5, 10), content: '第二条'),
        testPlan(
          3,
          DateTime.utc(2026, 11, 5, 14, 30, 45, 123),
          content: '隐藏拖动',
        ),
      ],
    );
    await pumpDailySection(tester, repository: repo);
    await tester.tap(
      find.byKey(DailyPlansKeys.hiddenHint(DateTime.utc(2026, 11, 5))),
    );
    await tester.pumpAndSettle();
    final Finder hidden = find.byKey(DailyPlansKeys.hiddenItem(3));
    expect(hidden, findsOneWidget);
    final TestGesture gesture = await _longPress(tester, hidden);
    await tester.pump();
    expect(find.byKey(DailyPlansKeys.hiddenMenu), findsOneWidget);
    final String before = tester
        .widget<Text>(find.byKey(DailyPlansKeys.monthLabel))
        .data!;
    await gesture.moveTo(const Offset(195, 830));
    for (int i = 0; i < 120; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    final String after = tester
        .widget<Text>(find.byKey(DailyPlansKeys.monthLabel))
        .data!;
    expect(after, isNot(before), reason: '拖动边缘应自动滚动跨月');

    final CalendarContinuousMonthViewState calendarState = tester.state(
      find.byType(CalendarContinuousMonthView),
    );
    final DateTime? expectedDay = calendarState.dayAtGlobalOffset(
      const Offset(195, 830),
    );
    expect(expectedDay, isNotNull);
    expect(expectedDay!.month, isNot(11), reason: '指尖已随自动滚动进入新月份');

    // 手指保持静止，不再重新命中 DragTarget；释放仍应提交当前布局下的日期。
    await gesture.up();
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pump(const Duration(milliseconds: 200));
    expect(repo.updates, hasLength(1));
    final DateTime updatedWall = testBusinessTime.toWall(
      repo.updates.single.startInstant!,
    );
    expect(
      DateTime.utc(updatedWall.year, updatedWall.month, updatedWall.day),
      expectedDay,
    );
    expect(updatedWall.hour, 14);
    expect(updatedWall.minute, 30);
    expect(updatedWall.second, 45);
    expect(updatedWall.millisecond, 123);
    expect(find.byKey(DailyPlansKeys.hiddenMenu), findsNothing);
  });

  testWidgets('释放在日历外不发PATCH并保留原位', (WidgetTester tester) async {
    final plan = testPlan(
      1,
      DateTime.utc(2026, 11, 5, 14, 30, 45, 123),
      content: '拖到日历外',
    );
    final repo = FakeDailyPlansRepository(plans: <DailyPlan>[plan]);
    await pumpDailySection(tester, repository: repo);
    final TestGesture gesture = await _longPress(
      tester,
      find.byKey(DailyPlansKeys.bar(1)),
    );
    await gesture.moveTo(const Offset(5, 5));
    await tester.pump(const Duration(milliseconds: 80));
    await gesture.up();
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pump(const Duration(milliseconds: 200));
    expect(repo.updates, isEmpty);
    expect(find.byKey(DailyPlansKeys.bar(1)), findsOneWidget);
  });

  testWidgets('取消拖动清理边缘timer并卸载浮窗', (WidgetTester tester) async {
    final repo = FakeDailyPlansRepository(
      plans: <DailyPlan>[
        testPlan(1, DateTime.utc(2026, 11, 5, 9), content: '第一条'),
        testPlan(2, DateTime.utc(2026, 11, 5, 10), content: '第二条'),
        testPlan(3, DateTime.utc(2026, 11, 5, 11), content: '隐藏'),
      ],
    );
    await pumpDailySection(tester, repository: repo);
    await tester.tap(
      find.byKey(DailyPlansKeys.hiddenHint(DateTime.utc(2026, 11, 5))),
    );
    await tester.pumpAndSettle();
    final TestGesture gesture = await _longPress(
      tester,
      find.byKey(DailyPlansKeys.hiddenItem(3)),
    );
    await gesture.moveTo(const Offset(195, 830));
    await tester.pump(const Duration(milliseconds: 200));
    await gesture.cancel();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byKey(DailyPlansKeys.hiddenMenu), findsNothing);
    expect(repo.updates, isEmpty);
  });

  testWidgets('拖动中不可见停止边缘timer且不提交', (WidgetTester tester) async {
    final ValueNotifier<bool> visible = ValueNotifier<bool>(true);
    addTearDown(visible.dispose);
    final repo = FakeDailyPlansRepository(
      plans: <DailyPlan>[
        testPlan(
          1,
          DateTime.utc(2026, 11, 5, 14, 30, 45, 123),
          content: '可见性拖动',
        ),
      ],
    );
    await pumpDailySection(tester, repository: repo, visibility: visible);
    final TestGesture gesture = await _longPress(
      tester,
      find.byKey(DailyPlansKeys.bar(1)),
    );
    await gesture.moveTo(const Offset(195, 830));
    await tester.pump(const Duration(milliseconds: 120));
    visible.value = false;
    await tester.pump();
    final String afterHide = tester
        .widget<Text>(find.byKey(DailyPlansKeys.monthLabel))
        .data!;
    await tester.pump(const Duration(seconds: 1));
    expect(
      tester.widget<Text>(find.byKey(DailyPlansKeys.monthLabel)).data,
      afterHide,
    );
    expect(repo.updates, isEmpty);
    await gesture.cancel();
    await tester.pump();
  });

  testWidgets('拖动中会话变化销毁源并清理timer', (WidgetTester tester) async {
    final ValueNotifier<int> session = ValueNotifier<int>(0);
    addTearDown(session.dispose);
    final repo = FakeDailyPlansRepository(
      plans: <DailyPlan>[
        testPlan(
          1,
          DateTime.utc(2026, 11, 5, 14, 30, 45, 123),
          content: '会话拖动',
        ),
      ],
    );
    final DailyPlansController controller = await pumpDailySection(
      tester,
      repository: repo,
      sessionGeneration: session,
    );
    final TestGesture gesture = await _longPress(
      tester,
      find.byKey(DailyPlansKeys.bar(1)),
    );
    await gesture.moveTo(const Offset(195, 830));
    await tester.pump(const Duration(milliseconds: 120));
    controller.updateSession('user-b');
    session.value = 1;
    await tester.pump();
    final String afterSwitch = tester
        .widget<Text>(find.byKey(DailyPlansKeys.monthLabel))
        .data!;
    await tester.pump(const Duration(seconds: 1));
    expect(
      tester.widget<Text>(find.byKey(DailyPlansKeys.monthLabel)).data,
      afterSwitch,
    );
    expect(repo.updates, isEmpty);
    await gesture.cancel();
    await tester.pump();
  });
}
