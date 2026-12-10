import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/ui/field_page_frame.dart';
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

class _PartialFailureRepository implements FieldCalendarRepository {
  bool failSecondPage = false;
  bool cachedNewPage = false;
  Completer<void>? secondPageGate;
  int laterPageCalls = 0;

  @override
  Future<CalendarTaskPage> readTasks(
    CalendarQuery query, {
    bool conditional = false,
  }) async {
    if (query.offset == 0) {
      if (conditional && failSecondPage) cachedNewPage = true;
      return CalendarTaskPage(
        tasks: [
          calendarTask(
            '1',
            cachedNewPage ? '缓存的新任务' : '原任务',
            defaultBusinessToday,
          ),
        ],
        hasMore: true,
        notModified: conditional && !failSecondPage,
      );
    }
    if (query.offset > query.limit) laterPageCalls++;
    final gate = secondPageGate;
    if (conditional && gate != null) {
      await gate.future;
      return const CalendarTaskPage(tasks: [], hasMore: true);
    }
    if (conditional && failSecondPage) {
      throw const CalendarFailure(CalendarFailureKind.timeout, 'timeout');
    }
    return CalendarTaskPage(
      tasks: const [],
      hasMore: false,
      notModified: conditional,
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
    expect(find.textContaining('原任务'), findsWidgets);
    expect(find.text('读取超时，请重试'), findsNothing);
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
    await tester.pump(const Duration(seconds: 6));
    await settle(tester);
    expect(repository.calls, greaterThan(count));
    count = repository.calls;
    await tester.pump(const Duration(seconds: 110));
    await settle(tester);
    expect(repository.calls, count);
    await tester.pump(const Duration(seconds: 10));
    await settle(tester);
    expect(repository.calls, greaterThan(count));
    count = repository.calls;
    await tester.pump(const Duration(seconds: 110));
    await settle(tester);
    expect(repository.calls, count);
    repository.failure = null;
    repository.unchanged = true;
    await tester.pump(const Duration(seconds: 10));
    await settle(tester);
    expect(repository.calls, greaterThan(count));
    expect(find.textContaining('原任务'), findsWidgets);
    expect(find.text('读取超时，请重试'), findsNothing);
    count = repository.calls;
    await tester.pump(const Duration(seconds: 16));
    await settle(tester);
    expect(repository.calls, greaterThan(count));
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('部分分页已更新但后页失败，随后全304仍发布完整范围', (tester) async {
    final repository = _PartialFailureRepository();
    await pumpCalendarPage(tester, repository: repository);
    await settle(tester);
    expect(find.textContaining('原任务'), findsWidgets);
    repository.failSecondPage = true;
    await tester.pump(const Duration(seconds: 16));
    await settle(tester);
    expect(find.textContaining('原任务'), findsWidgets);
    expect(find.textContaining('缓存的新任务'), findsNothing);
    repository.failSecondPage = false;
    await tester.pump(const Duration(seconds: 31));
    await settle(tester);
    expect(find.textContaining('缓存的新任务'), findsWidgets);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('耗时成功后从完成时刻重新计时', (tester) async {
    final repository = _PollingRepository();
    await pumpCalendarPage(tester, repository: repository);
    await settle(tester);
    final gate = Completer<void>();
    repository.gate = gate;
    await tester.pump(const Duration(seconds: 16));
    await tester.pump();
    final during = repository.calls;
    await tester.pump(const Duration(seconds: 5));
    expect(repository.calls, during);
    repository.gate = null;
    gate.complete();
    await settle(tester);
    final completed = repository.calls;
    await tester.pump(const Duration(seconds: 13));
    await settle(tester);
    expect(repository.calls, completed);
    await tester.pump(const Duration(seconds: 2));
    await settle(tester);
    expect(repository.calls, greaterThan(completed));
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('退避期间主动完整刷新不受阻且成功后重置计时', (tester) async {
    final repository = _PollingRepository();
    await pumpCalendarPage(tester, repository: repository);
    await settle(tester);
    repository.failure = const CalendarFailure(
      CalendarFailureKind.network,
      'offline',
    );
    await tester.pump(const Duration(seconds: 16));
    await settle(tester);
    repository.failure = null;
    repository.intents.clear();
    await tester
        .widget<FieldPageFrame>(find.byType(FieldPageFrame))
        .onRefresh!();
    await settle(tester);
    expect(repository.intents, isNotEmpty);
    expect(repository.intents.every((conditional) => !conditional), isTrue);
    final count = repository.calls;
    await tester.pump(const Duration(seconds: 13));
    await settle(tester);
    expect(repository.calls, count);
    await tester.pump(const Duration(seconds: 3));
    await settle(tester);
    expect(repository.calls, greaterThan(count));
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('范围超时后旧轮次停止分页且重试发布缓存', (tester) async {
    final repository = _PartialFailureRepository();
    await pumpCalendarPage(tester, repository: repository);
    await settle(tester);
    final gate = Completer<void>();
    repository.failSecondPage = true;
    repository.secondPageGate = gate;
    await tester.pump(const Duration(seconds: 16));
    await tester.pump();
    await tester.pump(const Duration(seconds: 11));
    await settle(tester);
    expect(find.textContaining('原任务'), findsWidgets);
    repository.secondPageGate = null;
    repository.failSecondPage = false;
    gate.complete();
    await settle(tester);
    expect(repository.laterPageCalls, 0);
    await tester.pump(const Duration(seconds: 31));
    await settle(tester);
    expect(find.textContaining('缓存的新任务'), findsWidgets);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
