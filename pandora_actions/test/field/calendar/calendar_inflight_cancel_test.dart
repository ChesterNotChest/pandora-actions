import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/field/features/calendar/calendar_models.dart';
import 'package:pandora_actions/field/features/calendar/calendar_repository.dart';

import 'calendar_test_support.dart';

/// 月视图分页读取的可取消性：第一页仍在途时页面变得不可见，
/// 返回后不得再发下一页（取消的是代次，不是底层请求）。
class _GatedPagingRepository implements FieldCalendarRepository {
  bool paged = false;
  Completer<void>? gate;
  final List<CalendarQuery> queries = <CalendarQuery>[];

  @override
  Future<CalendarTaskPage> readTasks(
    CalendarQuery query, {
    bool conditional = false,
  }) async {
    queries.add(query);
    final bool wasPaged = paged;
    final Completer<void>? pending = gate;
    if (wasPaged && pending != null) await pending.future;
    if (!wasPaged) {
      return CalendarTaskPage.empty;
    }
    if (query.offset == 0) {
      return const CalendarTaskPage(
        tasks: <CalendarTask>[],
        hasMore: true,
        total: 400,
      );
    }
    return CalendarTaskPage.empty;
  }
}

void main() {
  Future<void> settle(WidgetTester tester) async {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump();
  }

  /// 轮询触发月刷新，第一页挂起；返回此时已发出的第一页查询。
  Future<List<CalendarQuery>> startPagedRefresh(
    WidgetTester tester,
    _GatedPagingRepository repository,
  ) async {
    repository.queries.clear();
    repository.paged = true;
    repository.gate = Completer<void>();

    await tester.pump(const Duration(seconds: 15));
    await tester.pump();

    final List<CalendarQuery> firstPages = repository.queries
        .where((CalendarQuery query) => query.offset == 0)
        .toList(growable: false);
    expect(firstPages, isNotEmpty, reason: '轮询应先发出月视图第一页');
    return firstPages;
  }

  bool hasNextPageOf(
    _GatedPagingRepository repository,
    List<CalendarQuery> firstPages,
  ) {
    return repository.queries.any(
      (CalendarQuery query) =>
          query.offset > 0 &&
          firstPages.any(
            (CalendarQuery first) =>
                first.start == query.start && first.end == query.end,
          ),
    );
  }

  testWidgets('取消后重新进入月视图，旧读取不继续分页', (tester) async {
    final _GatedPagingRepository repository = _GatedPagingRepository();
    await pumpCalendarPage(tester, repository: repository);
    await settle(tester);
    final List<CalendarQuery> firstPages = await startPagedRefresh(
      tester,
      repository,
    );
    final Completer<void> oldGate = repository.gate!;

    await tester.tap(find.byKey(const ValueKey<String>('calendar-mode-week')));
    await settle(tester);
    repository.paged = false;
    repository.gate = null;
    await tester.tap(find.byKey(const ValueKey<String>('calendar-mode-month')));
    await settle(tester);
    expect(
      repository.queries
          .where(
            (query) =>
                query.offset == 0 &&
                firstPages.any(
                  (first) =>
                      first.start == query.start && first.end == query.end,
                ),
          )
          .length,
      greaterThan(firstPages.length),
    );
    oldGate.complete();
    await settle(tester);

    expect(hasNextPageOf(repository, firstPages), isFalse);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('月刷新第一页返回前切到周视图，不再请求下一页', (WidgetTester tester) async {
    final _GatedPagingRepository repository = _GatedPagingRepository();
    await pumpCalendarPage(tester, repository: repository);
    await settle(tester);

    final List<CalendarQuery> firstPages = await startPagedRefresh(
      tester,
      repository,
    );

    await tester.tap(find.byKey(const ValueKey<String>('calendar-mode-week')));
    await settle(tester);

    repository.gate!.complete();
    repository.gate = null;
    await settle(tester);
    await tester.pump(const Duration(seconds: 1));

    expect(
      hasNextPageOf(repository, firstPages),
      isFalse,
      reason: '切到周视图后，旧月视图不得继续发起后续分页',
    );

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('月刷新第一页返回前退到后台，不再请求下一页', (WidgetTester tester) async {
    addTearDown(
      () => tester.binding.handleAppLifecycleStateChanged(
        AppLifecycleState.resumed,
      ),
    );
    final _GatedPagingRepository repository = _GatedPagingRepository();
    await pumpCalendarPage(tester, repository: repository);
    await settle(tester);

    final List<CalendarQuery> firstPages = await startPagedRefresh(
      tester,
      repository,
    );

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await settle(tester);

    repository.gate!.complete();
    repository.gate = null;
    await settle(tester);
    await tester.pump(const Duration(seconds: 1));

    expect(
      hasNextPageOf(repository, firstPages),
      isFalse,
      reason: '退到后台后，旧月视图不得继续发起后续分页',
    );

    await tester.pumpWidget(const SizedBox.shrink());
  });
}
