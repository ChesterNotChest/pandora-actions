import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/field/features/calendar/calendar_metrics.dart';
import 'package:pandora_actions/field/pages/field_calendar_page.dart';

import 'calendar_test_support.dart';

/// 月视图 15 秒轮询：只在「页面可见 + 月层级」时计时，
/// 不可见或切到周/日视图必须立即停止，避免后台请求。
void main() {
  Future<void> settle(WidgetTester tester) async {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump();
  }

  testWidgets('月视图可见时每 15 秒静默刷新一次', (WidgetTester tester) async {
    final FakeCalendarRepository repository = FakeCalendarRepository();
    await pumpCalendarPage(tester, repository: repository);
    await settle(tester);

    final int baseline = repository.calls;
    expect(baseline, greaterThan(0), reason: '首次进入仍需正常读取');

    // 不足 15 秒不刷新。
    await tester.pump(const Duration(seconds: 10));
    await settle(tester);
    expect(repository.calls, baseline);

    // 跨过一个周期后静默重读，旧内容不被清空。
    await tester.pump(const Duration(seconds: 6));
    await settle(tester);
    expect(repository.calls, greaterThan(baseline));

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 30));
    expect(tester.takeException(), isNull);
  });

  testWidgets('切到日视图后停止轮询', (WidgetTester tester) async {
    final repository = FakeCalendarRepository();
    await pumpCalendarPage(tester, repository: repository);
    await settle(tester);
    await tester.tap(find.byKey(const ValueKey<String>('calendar-mode-day')));
    await settle(tester);
    final afterSwitch = repository.calls;
    await tester.pump(const Duration(seconds: 30));
    await settle(tester);
    expect(repository.calls, afterSwitch, reason: '日视图不参与月视图轮询');
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('切到周视图后停止轮询', (WidgetTester tester) async {
    final FakeCalendarRepository repository = FakeCalendarRepository();
    await pumpCalendarPage(tester, repository: repository);
    await settle(tester);

    await tester.tap(find.byKey(const ValueKey<String>('calendar-mode-week')));
    await settle(tester);
    final int afterSwitch = repository.calls;

    await tester.pump(const Duration(seconds: 15));
    await settle(tester);
    expect(repository.calls, afterSwitch, reason: '周视图不参与月视图轮询');

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('轮询和重新进入月视图都展示更新后的任务', (WidgetTester tester) async {
    final FakeCalendarRepository repository = FakeCalendarRepository();
    await pumpCalendarPage(tester, repository: repository);
    await settle(tester);

    repository.tasks = [calendarTask('1', '轮询后的任务', defaultBusinessToday)];
    await tester.pump(const Duration(seconds: 16));
    await settle(tester);
    expect(find.textContaining('轮询后的任务'), findsWidgets);

    await tester.tap(find.byKey(const ValueKey<String>('calendar-mode-week')));
    await settle(tester);
    repository.tasks = [calendarTask('2', '返回后的任务', defaultBusinessToday)];
    await tester.tap(find.byKey(const ValueKey<String>('calendar-mode-month')));
    await settle(tester);
    expect(find.textContaining('返回后的任务'), findsWidgets);
    expect(find.textContaining('轮询后的任务'), findsNothing);

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('轮询和返回月视图读取期间保留已有任务', (WidgetTester tester) async {
    final FakeCalendarRepository repository = FakeCalendarRepository([
      calendarTask('1', '原有任务', defaultBusinessToday),
    ]);
    await pumpCalendarPage(tester, repository: repository);
    await settle(tester);
    expect(find.textContaining('原有任务'), findsWidgets);

    repository.gate = Completer<void>();
    repository.tasks = [calendarTask('2', '轮询新任务', defaultBusinessToday)];
    await tester.pump(const Duration(seconds: 16));
    await tester.pump();
    expect(find.textContaining('原有任务'), findsWidgets);
    repository.gate!.complete();
    repository.gate = null;
    await settle(tester);
    expect(find.textContaining('轮询新任务'), findsWidgets);

    await tester.tap(find.byKey(const ValueKey<String>('calendar-mode-week')));
    await settle(tester);
    repository.gate = Completer<void>();
    repository.tasks = [calendarTask('3', '返回新任务', defaultBusinessToday)];
    await tester.tap(find.byKey(const ValueKey<String>('calendar-mode-month')));
    await settle(tester);
    expect(find.textContaining('轮询新任务'), findsWidgets);
    repository.gate!.complete();
    repository.gate = null;
    await settle(tester);
    expect(find.textContaining('返回新任务'), findsWidgets);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('月视图静默轮询保留滚动位置', (WidgetTester tester) async {
    final FakeCalendarRepository repository = FakeCalendarRepository();
    await pumpCalendarPage(tester, repository: repository);
    await settle(tester);
    final Finder grid = find.byKey(CalendarKeys.monthGrid);
    await tester.drag(grid, const Offset(0, -180));
    await settle(tester);
    final ScrollableState scroll = tester.state<ScrollableState>(
      find.descendant(of: grid, matching: find.byType(Scrollable)).first,
    );
    final double before = scroll.position.pixels;
    expect(before, isNot(0));
    await tester.pump(const Duration(seconds: 16));
    await settle(tester);
    expect(scroll.position.pixels, closeTo(before, .01));
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('页面不可见时不启动轮询', (WidgetTester tester) async {
    final FakeCalendarRepository repository = FakeCalendarRepository();
    await pumpCalendarPage(tester, repository: repository, visible: false);
    await settle(tester);

    final int baseline = repository.calls;
    await tester.pump(const Duration(seconds: 45));
    await settle(tester);
    expect(repository.calls, baseline);

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('被详情遮挡时切后台再恢复，不重启月视图轮询', (WidgetTester tester) async {
    final FakeCalendarRepository repository = FakeCalendarRepository();
    await pumpCalendarPage(tester, repository: repository);
    await settle(tester);

    final NavigatorState navigator = Navigator.of(
      tester.element(find.byType(FieldCalendarPage)),
    );
    unawaited(
      navigator.push<void>(
        MaterialPageRoute<void>(
          builder: (_) => const Scaffold(body: Center(child: Text('任务详情'))),
        ),
      ),
    );
    await settle(tester);
    final int covered = repository.calls;

    // 组合场景：详情覆盖期间切到后台，再恢复前台。
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await settle(tester);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await settle(tester);

    await tester.pump(const Duration(seconds: 16));
    await settle(tester);
    expect(repository.calls, covered, reason: '详情仍覆盖时恢复前台不得重启月视图轮询');

    repository.tasks = [calendarTask('3', '回到页面的新任务', defaultBusinessToday)];
    navigator.pop();
    await settle(tester);
    expect(find.textContaining('回到页面的新任务'), findsWidgets);
    final int afterResume = repository.calls;
    await tester.pump(const Duration(seconds: 15));
    await settle(tester);
    expect(
      repository.calls,
      greaterThan(afterResume),
      reason: '真正回到月视图后应重新开始轮询',
    );

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 30));
    expect(tester.takeException(), isNull);
  });

  testWidgets('应用在后台时首次构建不发起读取', (WidgetTester tester) async {
    addTearDown(
      () => tester.binding.handleAppLifecycleStateChanged(
        AppLifecycleState.resumed,
      ),
    );
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);

    final FakeCalendarRepository repository = FakeCalendarRepository();
    await pumpCalendarPage(tester, repository: repository);
    await settle(tester);

    expect(repository.calls, 0, reason: '后台首帧不应先发一次随后被作废的读取');

    // 回到前台且页面可见后才读取。
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await settle(tester);
    expect(repository.calls, greaterThan(0), reason: '恢复前台后应正常读取');

    await tester.pumpWidget(const SizedBox.shrink());
  });
}
