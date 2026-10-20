import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';
import 'package:pandora_actions/field/features/calendar/calendar_clock.dart';
import 'package:pandora_actions/field/features/calendar/calendar_controller.dart';
import 'package:pandora_actions/field/features/calendar/calendar_layout.dart';
import 'package:pandora_actions/field/features/calendar/calendar_models.dart';
import 'package:pandora_actions/field/features/calendar/calendar_repository.dart';

import 'calendar_test_support.dart';

void main() {
  // 2026-09-15 是周二；业务时钟固定在东八区当天中午。
  final DateTime today = DateTime.utc(2026, 9, 15);

  CalendarController build(
    FakeCalendarRepository repository, {
    int dayPageSize = 20,
    int rangePageSize = 200,
    int maxRangePages = 10,
  }) => CalendarController(
    repository: repository,
    clock: fixedClock(today),
    dayPageSize: dayPageSize,
    rangePageSize: rangePageSize,
    maxRangePages: maxRangePages,
  );

  group('默认层级与月份导航', () {
    test('默认进入月视图，显示月份为业务当前月', () {
      final CalendarController controller = build(FakeCalendarRepository());

      expect(controller.level, CalendarLevel.month);
      expect(controller.today, DateTime.utc(2026, 9, 15));
      expect(controller.visibleMonth, DateTime.utc(2026, 9));
      expect(controller.selectedDay, DateTime.utc(2026, 9, 15));
      expect(controller.isCurrentMonth, isTrue);
      expect(controller.showsBackToCurrentMonth, isFalse);

      controller.dispose();
    });

    test('「回到本月」按需出现：非当前月才呈现，回到当前月后不再呈现', () {
      final CalendarController controller = build(FakeCalendarRepository());

      controller.showNextMonth();
      expect(controller.visibleMonth, DateTime.utc(2026, 10));
      expect(controller.showsBackToCurrentMonth, isTrue);

      controller.showPreviousMonth();
      expect(controller.visibleMonth, DateTime.utc(2026, 9));
      expect(controller.showsBackToCurrentMonth, isFalse);

      controller.showMonth(DateTime.utc(2027, 3));
      expect(controller.visibleMonth, DateTime.utc(2027, 3));
      expect(controller.showsBackToCurrentMonth, isTrue);

      controller.backToCurrentMonth();
      expect(controller.visibleMonth, DateTime.utc(2026, 9));
      expect(controller.showsBackToCurrentMonth, isFalse);

      controller.dispose();
    });

    test('年月面板确认后生效（未确认不会走到这里，由面板返回值保证）', () {
      final CalendarController controller = build(FakeCalendarRepository());

      controller.applyMonthSelection(2026, 12);
      expect(controller.visibleMonth, DateTime.utc(2026, 12));

      controller.dispose();
    });
  });

  group('月周日三级视图与逐级返回', () {
    test('月点日期进入所在周，周点日期进入该日，返回逐级回退', () {
      final CalendarController controller = build(FakeCalendarRepository());

      controller.openWeekFor(DateTime.utc(2026, 9, 10));
      expect(controller.level, CalendarLevel.week);
      expect(controller.weekStart, DateTime.utc(2026, 9, 7));
      expect(controller.weekEnd, DateTime.utc(2026, 9, 13));

      controller.openDay(DateTime.utc(2026, 9, 9));
      expect(controller.level, CalendarLevel.day);
      expect(controller.selectedDay, DateTime.utc(2026, 9, 9));
      // 进入日视图不改变所在周，返回时回到同一周。
      expect(controller.weekStart, DateTime.utc(2026, 9, 7));

      expect(controller.goBackOneLevel(), isTrue);
      expect(controller.level, CalendarLevel.week);
      expect(controller.weekStart, DateTime.utc(2026, 9, 7));

      expect(controller.goBackOneLevel(), isTrue);
      expect(controller.level, CalendarLevel.month);
      expect(controller.visibleMonth, DateTime.utc(2026, 9));

      // 月视图不再往上返回（交给系统返回退出页面）。
      expect(controller.goBackOneLevel(), isFalse);
      expect(controller.level, CalendarLevel.month);

      controller.dispose();
    });

    test('跨月的一周：日返回同一周，周返回最初进入的月份', () {
      final CalendarController controller = build(FakeCalendarRepository());

      controller.showMonth(DateTime.utc(2026, 9));
      // 2026-09-30 是周三，它所在周跨到 10 月。
      controller.openWeekFor(DateTime.utc(2026, 9, 30));
      expect(controller.weekStart, DateTime.utc(2026, 9, 28));
      expect(controller.weekEnd, DateTime.utc(2026, 10, 4));

      // 查看该周里 10 月的日期。
      controller.openDay(DateTime.utc(2026, 10, 1));
      expect(controller.selectedDay, DateTime.utc(2026, 10, 1));

      expect(controller.goBackOneLevel(), isTrue);
      expect(controller.level, CalendarLevel.week);
      expect(controller.weekStart, DateTime.utc(2026, 9, 28));

      expect(controller.goBackOneLevel(), isTrue);
      expect(controller.level, CalendarLevel.month);
      // 回到最初进入的 9 月，而不是所选日期所在的 10 月。
      expect(controller.visibleMonth, DateTime.utc(2026, 9));

      controller.dispose();
    });
  });

  group('范围读取（月 / 周）', () {
    test('月视图读取整月网格范围，因此相邻月份日期格也有真实数据', () async {
      final FakeCalendarRepository repository = FakeCalendarRepository();
      final CalendarController controller = build(repository);

      await controller.ensureLoaded();

      expect(repository.calls, 1);
      expect(repository.lastQuery.start, DateTime.utc(2026, 8, 31));
      expect(repository.lastQuery.end, DateTime.utc(2026, 10, 4));
      expect(controller.phase, CalendarPagePhase.ready);
      expect(controller.rangeTasks, isEmpty);

      controller.dispose();
    });

    test('周视图只读取本周七个自然日', () async {
      final FakeCalendarRepository repository = FakeCalendarRepository();
      final CalendarController controller = build(repository);

      controller.openWeekFor(DateTime.utc(2026, 9, 9));
      await controller.ensureLoaded();

      expect(repository.lastQuery.start, DateTime.utc(2026, 9, 7));
      expect(repository.lastQuery.end, DateTime.utc(2026, 9, 13));

      controller.dispose();
    });

    test('重复读取同一查询不重复请求（首屏一次、切回复用）', () async {
      final FakeCalendarRepository repository = FakeCalendarRepository();
      final CalendarController controller = build(repository);

      await controller.ensureLoaded();
      await controller.ensureLoaded();
      await controller.ensureLoaded();

      expect(repository.calls, 1);

      controller.dispose();
    });

    test('分页取到末页后合并，并按 backend--task 口径排序', () async {
      final FakeCalendarRepository repository = FakeCalendarRepository(
        <CalendarTask>[
          for (int index = 1; index <= 5; index++)
            calendarTask(
              't$index',
              '任务$index',
              DateTime.utc(2026, 9, 10),
              status: TaskStatus.ongoing,
              createdAt: DateTime.utc(2026, 9, index),
            ),
        ],
      );
      final CalendarController controller = build(repository, rangePageSize: 2);

      await controller.ensureLoaded();

      // 3 次分页（2 + 2 + 1），最后一页 hasMore = false。
      expect(repository.calls, 3);
      expect(
        repository.queries.map((CalendarQuery q) => q.offset).toList(),
        <int>[0, 2, 4],
      );
      expect(
        controller.rangeTasks.map((CalendarTask task) => task.id).toList(),
        <String>['t5', 't4', 't3', 't2', 't1'],
      );
      expect(controller.rangeTruncated, isFalse);

      controller.dispose();
    });

    test('始终还有下一页时如实标记「未全部载入」，不假装完整', () async {
      final FakeCalendarRepository repository = FakeCalendarRepository(
        <CalendarTask>[
          for (int index = 0; index < 10; index++)
            calendarTask(
              't$index',
              '任务$index',
              DateTime.utc(2026, 9, 10),
              status: TaskStatus.ongoing,
            ),
        ],
      );
      final CalendarController controller = build(
        repository,
        rangePageSize: 2,
        maxRangePages: 2,
      );

      await controller.ensureLoaded();

      expect(repository.calls, 2);
      expect(controller.rangeTruncated, isTrue);
      expect(controller.rangeTasks.length, 4);

      controller.dispose();
    });

    test('月格摘要按覆盖日归属，跨天任务在多天出现', () async {
      final FakeCalendarRepository repository = FakeCalendarRepository(
        <CalendarTask>[
          calendarTask(
            'span',
            '跨天任务',
            DateTime.utc(2026, 9, 10),
            end: DateTime.utc(2026, 9, 12),
            status: TaskStatus.ongoing,
            createdAt: DateTime.utc(2026, 9, 1),
          ),
          calendarTask(
            'closed',
            '已关闭任务',
            DateTime.utc(2026, 9, 11),
            status: TaskStatus.closed,
            createdAt: DateTime.utc(2026, 9, 2),
          ),
        ],
      );
      final CalendarController controller = build(repository);

      await controller.ensureLoaded();
      final Map<DateTime, MonthCellSummary> summaries =
          controller.monthSummaries;

      expect(
        summaries[DateTime.utc(2026, 9, 10)]!.rows.map(
          (CalendarTask t) => t.id,
        ),
        <String>['span'],
      );
      // 进行中先于已关闭。
      expect(
        summaries[DateTime.utc(2026, 9, 11)]!.rows.map(
          (CalendarTask t) => t.id,
        ),
        <String>['span', 'closed'],
      );
      expect(summaries[DateTime.utc(2026, 9, 13)]!.rows, isEmpty);

      controller.dispose();
    });

    test('刷新保留层级、所选日期与显示月份，并重新读取当前查询', () async {
      final FakeCalendarRepository repository = FakeCalendarRepository(
        <CalendarTask>[
          calendarTask(
            'old',
            '旧任务',
            DateTime.utc(2026, 9, 9),
            status: TaskStatus.ongoing,
          ),
        ],
      );
      final CalendarController controller = build(repository);

      controller.openWeekFor(DateTime.utc(2026, 9, 9));
      await controller.ensureLoaded();
      final Object keyBefore = controller.rangeKey;
      expect(controller.rangeTasks.single.id, 'old');

      repository.tasks = <CalendarTask>[
        calendarTask(
          'new',
          '新任务',
          DateTime.utc(2026, 9, 9),
          status: TaskStatus.ongoing,
        ),
      ];
      await controller.refresh();

      expect(controller.level, CalendarLevel.week);
      expect(controller.weekStart, DateTime.utc(2026, 9, 7));
      expect(controller.rangeKey, keyBefore);
      expect(controller.phase, CalendarPagePhase.ready);
      expect(
        controller.rangeTasks.map((CalendarTask task) => task.id).toList(),
        <String>['new'],
      );

      controller.dispose();
    });
  });

  group('失败与恢复', () {
    test('未连接默认实现时读取真实失败，并给出可呈现的说明', () async {
      final CalendarController controller = CalendarController(
        clock: fixedClock(today),
      );

      await controller.ensureLoaded();

      expect(controller.phase, CalendarPagePhase.failed);
      expect(controller.failure, isNotNull);
      expect(controller.failure!.kind, CalendarFailureKind.unavailable);
      expect(controller.failure!.code, 'BACKEND_UNAVAILABLE');
      expect(controller.failure!.message, contains('OpenAPI'));
      // 失败不会被空结果顶替成「成功但没数据」。
      expect(controller.rangeTasks, isEmpty);

      controller.dispose();
    });

    test('权限不足与读取失败分开呈现', () async {
      final FakeCalendarRepository repository = FakeCalendarRepository()
        ..failure = const CalendarFailure(
          CalendarFailureKind.denied,
          '当前账号没有查看任务的权限。',
          code: 'FORBIDDEN',
        );
      final CalendarController controller = build(repository);

      await controller.ensureLoaded();

      expect(controller.phase, CalendarPagePhase.denied);
      expect(controller.failure!.kind, CalendarFailureKind.denied);

      controller.dispose();
    });

    test('失败后重试（数据区重试）可恢复', () async {
      final FakeCalendarRepository repository = FakeCalendarRepository()
        ..failure = const CalendarUnavailable();
      final CalendarController controller = build(repository);

      await controller.ensureLoaded();
      expect(controller.phase, CalendarPagePhase.failed);

      repository
        ..failure = null
        ..tasks = <CalendarTask>[
          calendarTask(
            't',
            '任务',
            DateTime.utc(2026, 9, 9),
            status: TaskStatus.ongoing,
          ),
        ];
      await controller.retry();

      expect(controller.phase, CalendarPagePhase.ready);
      expect(controller.rangeTasks.single.id, 't');

      controller.dispose();
    });

    test('切换月份后旧响应返回也不改写当前月份的视图', () async {
      final FakeCalendarRepository repository = FakeCalendarRepository();
      final Completer<void> gate = Completer<void>();
      repository.gate = gate;
      final CalendarController controller = build(repository);

      final Future<void> september = controller.ensureLoaded();
      expect(controller.phase, CalendarPagePhase.loading);

      repository
        ..gate = null
        ..tasks = <CalendarTask>[
          calendarTask(
            'oct',
            '十月任务',
            DateTime.utc(2026, 10, 5),
            status: TaskStatus.ongoing,
          ),
        ];
      controller.showNextMonth();
      await controller.ensureLoaded();

      expect(controller.visibleMonth, DateTime.utc(2026, 10));
      expect(controller.phase, CalendarPagePhase.ready);
      expect(
        controller.rangeTasks.map((CalendarTask task) => task.id).toList(),
        <String>['oct'],
      );

      // 旧月份（9 月）的响应此刻才回来。
      gate.complete();
      await september;

      expect(controller.visibleMonth, DateTime.utc(2026, 10));
      expect(
        controller.rangeTasks.map((CalendarTask task) => task.id).toList(),
        <String>['oct'],
        reason: '旧月响应不得覆盖新月内容',
      );

      controller.dispose();
    });
  });

  group('可见性', () {
    test('不可见时不发起读取，重新可见时才读取', () async {
      final FakeCalendarRepository repository = FakeCalendarRepository();
      final CalendarController controller = build(repository);

      controller.setVisible(false);
      await controller.ensureLoaded();
      expect(repository.calls, 0);

      controller.setVisible(true);
      await pumpEventQueue();
      expect(repository.calls, 1);

      controller.dispose();
    });

    test('加载中离开可见范围：作废在途读取，不留常驻加载态', () async {
      final FakeCalendarRepository repository = FakeCalendarRepository();
      final Completer<void> gate = Completer<void>();
      repository.gate = gate;
      final CalendarController controller = build(repository);

      final Future<void> inFlight = controller.ensureLoaded();
      expect(controller.phase, CalendarPagePhase.loading);

      controller.setVisible(false);
      expect(controller.isVisible, isFalse);
      expect(controller.phase, isNot(CalendarPagePhase.loading));

      // 迟到响应不得回写。
      gate.complete();
      await inFlight;
      expect(controller.rangeTasks, isEmpty);

      repository.gate = null;
      controller.setVisible(true);
      await pumpEventQueue();
      expect(repository.calls, 2, reason: '重新可见后重新读取');

      controller.dispose();
    });
  });

  group('日视图按日期筛选与分页', () {
    FakeCalendarRepository fiveTasks() => FakeCalendarRepository(<CalendarTask>[
      for (int index = 1; index <= 5; index++)
        calendarTask(
          't$index',
          '任务$index',
          DateTime.utc(2026, 9, 9),
          status: TaskStatus.ongoing,
          createdAt: DateTime.utc(2026, 9, index),
        ),
      calendarTask(
        'other-day',
        '别的日期',
        DateTime.utc(2026, 9, 12),
        status: TaskStatus.ongoing,
        createdAt: DateTime.utc(2026, 9, 9),
      ),
    ]);

    test('只含所选日期，且按视口需求延续到该日完整任务', () async {
      final FakeCalendarRepository repository = fiveTasks();
      final CalendarController controller = build(repository, dayPageSize: 2);

      controller.openDay(DateTime.utc(2026, 9, 9));
      await controller.ensureLoaded();

      expect(repository.lastQuery.start, DateTime.utc(2026, 9, 9));
      expect(repository.lastQuery.end, DateTime.utc(2026, 9, 9));
      expect(controller.dayTasks.length, 2);
      expect(controller.dayHasMore, isTrue);
      expect(
        controller.dayTasks.map((CalendarTask task) => task.id).toList(),
        <String>['t5', 't4'],
      );

      await controller.loadMoreDay();
      expect(controller.dayTasks.length, 4);
      await controller.loadMoreDay();
      expect(controller.dayTasks.length, 5);
      expect(controller.dayHasMore, isFalse);
      expect(
        controller.dayTasks.map((CalendarTask task) => task.id).toList(),
        <String>['t5', 't4', 't3', 't2', 't1'],
      );
      // 别的日期任务不混入。
      expect(
        controller.dayTasks.any((CalendarTask task) => task.id == 'other-day'),
        isFalse,
      );

      // 已到末页：不再请求，也不重复呈现加载中。
      final int callsAtEnd = repository.calls;
      await controller.loadMoreDay();
      expect(repository.calls, callsAtEnd);

      controller.dispose();
    });

    test('下一页失败：已加载内容保留、不显示为已到末尾，重试只补下一页', () async {
      final FakeCalendarRepository repository = fiveTasks();
      final CalendarController controller = build(repository, dayPageSize: 2);

      controller.openDay(DateTime.utc(2026, 9, 9));
      await controller.ensureLoaded();
      expect(controller.dayTasks.length, 2);

      repository.failure = const CalendarUnavailable();
      await controller.loadMoreDay();

      expect(controller.dayTasks.length, 2, reason: '已加载内容保持');
      expect(controller.dayFailure, isNotNull);
      expect(controller.dayHasMore, isTrue, reason: '不显示为已到末尾');
      expect(controller.phase, CalendarPagePhase.ready);

      repository.failure = null;
      await controller.retryDay();

      expect(controller.dayTasks.length, 4);
      expect(controller.dayFailure, isNull);

      controller.dispose();
    });

    test('该日没有任务：空状态而不是失败或加载中', () async {
      final FakeCalendarRepository repository = FakeCalendarRepository();
      final CalendarController controller = build(repository);

      controller.openDay(DateTime.utc(2026, 9, 9));
      await controller.ensureLoaded();

      expect(controller.dayIsEmpty, isTrue);
      expect(controller.dayPhase, CalendarPagePhase.ready);
      expect(controller.dayTasks, isEmpty);
      expect(controller.dayFailure, isNull);

      controller.dispose();
    });

    test('日读取失败：失败态并可重试', () async {
      final FakeCalendarRepository repository = FakeCalendarRepository()
        ..failure = const CalendarUnavailable();
      final CalendarController controller = build(repository);

      controller.openDay(DateTime.utc(2026, 9, 9));
      await controller.ensureLoaded();

      expect(controller.dayPhase, CalendarPagePhase.failed);
      expect(controller.dayIsEmpty, isFalse);

      repository
        ..failure = null
        ..tasks = <CalendarTask>[
          calendarTask(
            't',
            '任务',
            DateTime.utc(2026, 9, 9),
            status: TaskStatus.ongoing,
          ),
        ];
      await controller.retryDay();

      expect(controller.dayPhase, CalendarPagePhase.ready);
      expect(controller.dayTasks.single.id, 't');

      controller.dispose();
    });

    test('切换到别的日期时作废旧的在途读取（过期响应不回写）', () async {
      final FakeCalendarRepository repository = fiveTasks();
      final Completer<void> gate = Completer<void>();
      repository.gate = gate;
      final CalendarController controller = build(repository, dayPageSize: 20);

      controller.openDay(DateTime.utc(2026, 9, 9));
      final Future<void> first = controller.ensureLoaded();

      repository.gate = null;
      controller.openDay(DateTime.utc(2026, 9, 12));
      await controller.ensureLoaded();

      expect(
        controller.dayTasks.map((CalendarTask task) => task.id).toList(),
        <String>['other-day'],
      );

      gate.complete();
      await first;

      expect(
        controller.dayTasks.map((CalendarTask task) => task.id).toList(),
        <String>['other-day'],
        reason: '旧日期的响应不得写回',
      );

      controller.dispose();
    });
  });

  group('业务时钟', () {
    test('「今天」按东八区业务日期判定，而不是客户端本地日期', () {
      // UTC 2026-09-14 20:00 = 东八区 2026-09-15 04:00。
      final CalendarController controller = CalendarController(
        repository: FakeCalendarRepository(),
        clock: CalendarClock(now: () => DateTime.utc(2026, 9, 14, 20)),
      );

      expect(controller.today, DateTime.utc(2026, 9, 15));
      expect(controller.visibleMonth, DateTime.utc(2026, 9));

      controller.dispose();
    });
  });

  group('面向用户的失败文案', () {
    test('只讲现象与下一步，不讲接口/契约/适配器等实现细节', () {
      const List<String> forbidden = <String>[
        '接口',
        '契约',
        '适配',
        'OpenAPI',
        '端点',
        '服务端',
        'paths',
        'DTO',
      ];

      for (final CalendarFailureKind kind in CalendarFailureKind.values) {
        final CalendarFailure failure = CalendarFailure(
          kind,
          '诊断：服务端 OpenAPI 尚未导出本页所需的 paths/schemas（保留在 message）',
          code: 'DIAGNOSTIC',
        );

        // 诊断信息留在 message，供日志、测试与联调定位。
        expect(failure.message, contains('OpenAPI'));
        expect(failure.userMessage, isNotEmpty);
        for (final String word in forbidden) {
          expect(
            failure.userMessage.contains(word),
            isFalse,
            reason: '${kind.name} 的用户文案不得出现「$word」',
          );
        }
      }
    });

    test('未连接数据源时：用户看到读取失败而不是成功或空日历', () async {
      final CalendarController controller = CalendarController(
        clock: fixedClock(today),
      );

      await controller.ensureLoaded();

      expect(controller.phase, CalendarPagePhase.failed);
      expect(controller.failure!.userMessage, '任务暂时读不到，请稍后重试');
      expect(controller.rangeTasks, isEmpty);

      controller.dispose();
    });
  });
}
