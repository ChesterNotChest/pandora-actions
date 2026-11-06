import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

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
}
