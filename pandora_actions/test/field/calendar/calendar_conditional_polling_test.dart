import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/field/features/calendar/calendar_models.dart';
import 'package:pandora_actions/field/features/calendar/calendar_repository.dart';

import 'calendar_test_support.dart';

class _PollingRepository extends FakeCalendarRepository {
  _PollingRepository()
    : super([calendarTask('1', '原任务', defaultBusinessToday)]);
  final intents = <bool>[];
  bool unchanged = false;

  @override
  Future<CalendarTaskPage> readTasks(
    CalendarQuery query, {
    bool conditional = false,
  }) async {
    intents.add(conditional);
    final page = await super.readTasks(query, conditional: conditional);
    return CalendarTaskPage(
      tasks: page.tasks,
      hasMore: page.hasMore,
      total: page.total,
      notModified: conditional && unchanged,
    );
  }
}

void main() {
  Future<void> settle(WidgetTester tester) async {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump();
  }

  testWidgets('定时轮询使用条件读取且无变化保留任务', (tester) async {
    final repository = _PollingRepository();
    await pumpCalendarPage(tester, repository: repository);
    await settle(tester);
    expect(repository.intents, isNotEmpty);
    expect(repository.intents.every((value) => !value), isTrue);
    repository.intents.clear();
    repository.unchanged = true;
    await tester.pump(const Duration(seconds: 16));
    await settle(tester);
    expect(repository.intents, isNotEmpty);
    expect(repository.intents.every((value) => value), isTrue);
    expect(find.textContaining('原任务'), findsWidgets);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('拒绝访问后停止轮询', (tester) async {
    final repository = _PollingRepository();
    await pumpCalendarPage(tester, repository: repository);
    await settle(tester);
    repository.failure = const CalendarFailure(
      CalendarFailureKind.denied,
      'denied',
    );
    await tester.pump(const Duration(seconds: 16));
    await settle(tester);
    final count = repository.calls;
    await tester.pump(const Duration(seconds: 90));
    await settle(tester);
    expect(repository.calls, count);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('网络失败退避并在成功后恢复', (tester) async {
    final repository = _PollingRepository();
    await pumpCalendarPage(tester, repository: repository);
    await settle(tester);
    repository.failure = const CalendarFailure(
      CalendarFailureKind.timeout,
      'timeout',
    );
    await tester.pump(const Duration(seconds: 16));
    await settle(tester);
    var count = repository.calls;
    await tester.pump(const Duration(seconds: 27));
    await settle(tester);
    expect(repository.calls, count);
    await tester.pump(const Duration(seconds: 3));
    await settle(tester);
    expect(repository.calls, greaterThan(count));
    count = repository.calls;
    await tester.pump(const Duration(seconds: 54));
    await settle(tester);
    expect(repository.calls, count);
    repository.failure = null;
    await tester.pump(const Duration(seconds: 6));
    await settle(tester);
    expect(repository.calls, greaterThan(count));
    count = repository.calls;
    await tester.pump(const Duration(seconds: 16));
    await settle(tester);
    expect(repository.calls, greaterThan(count));
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
