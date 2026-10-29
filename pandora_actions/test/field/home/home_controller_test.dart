import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/ui/task_status.dart';
import 'package:pandora_actions/field/features/home/home_controller.dart';
import 'package:pandora_actions/field/features/home/home_models.dart';
import 'package:pandora_actions/field/features/home/home_repository.dart';

/// 主页四格的读取边界：独立状态、独立重试、刷新保留旧数据、过期响应丢弃、
/// 十条上限、右上当天/未来过滤与右下单条今天日志。全部断言都对着**行为**，不镜像实现。
void main() {
  group('首屏读取', () {
    test('四格各自读取一次，各自呈现自己的数据', () async {
      final _FakeHomeRepository repo = _FakeHomeRepository()
        ..goals = <HomeGoalSummary>[_goal('g1'), _goal('g2')]
        ..companyTasks = <HomeTaskSummary>[
          _task('t1', dueAt: DateTime(2026, 9, 22)),
          _task('t2', status: TaskStatus.closed, dueAt: DateTime(2026, 9, 22)),
        ]
        ..related = <HomeTaskSummary>[_task('r1')]
        ..journals = <HomeJournalSummary>[
          _journal('j1', DateTime(2026, 9, 20)),
        ];
      final FieldHomeController controller = _controller(repo);

      await controller.loadAllIfNeeded();

      expect(repo.goalsCalls, 1);
      expect(repo.companyTaskCalls, 1);
      expect(repo.relatedCalls, 1);
      expect(repo.journalCalls, 1);
      expect(controller.companyGoals.status, HomeSectionStatus.ready);
      expect(
        controller.companyGoals.items.map((HomeGoalSummary g) => g.id),
        <String>['g1', 'g2'],
      );
      expect(
        controller.companyTasks.items.map((HomeTaskSummary t) => t.id),
        <String>['t1'],
        reason: '右上只保留进行中任务，已关闭任务不进入首页',
      );
      expect(controller.myRelatedTasks.items.single.id, 'r1');
      expect(controller.recentJournals.items.single.id, 'j1');
    });

    test('已加载过的格复用时不再重复请求', () async {
      final _FakeHomeRepository repo = _FakeHomeRepository()
        ..goals = <HomeGoalSummary>[_goal('g1')]
        ..companyTasks = <HomeTaskSummary>[
          _task('t1', dueAt: DateTime(2026, 9, 22)),
        ]
        ..related = <HomeTaskSummary>[_task('r1')]
        ..journals = <HomeJournalSummary>[
          _journal('j1', DateTime(2026, 9, 20)),
        ];
      final FieldHomeController controller = _controller(repo);

      await controller.loadAllIfNeeded();
      await controller.loadAllIfNeeded();

      expect(repo.goalsCalls, 1);
      expect(repo.companyTaskCalls, 1);
      expect(repo.relatedCalls, 1);
      expect(repo.journalCalls, 1);
    });

    test('成功返回空结果是真实空态，不是失败', () async {
      final _FakeHomeRepository repo = _FakeHomeRepository();
      final FieldHomeController controller = _controller(repo);

      await controller.loadAllIfNeeded();

      for (final HomeSectionId id in HomeSectionId.values) {
        final HomeSectionState<Object?> state = controller.stateOf(id);
        expect(state.status, HomeSectionStatus.empty, reason: id.name);
        expect(state.items, isEmpty);
        expect(state.errorMessage, isNull, reason: id.name);
        expect(state.refreshFailed, isFalse);
      }
    });

    test('未连接默认仓库：四格都真实失败，且不伪装成空结果', () async {
      final FieldHomeController controller = FieldHomeController(
        repository: const UnconnectedFieldHomeRepository(),
      );

      await controller.loadAllIfNeeded();

      for (final HomeSectionId id in HomeSectionId.values) {
        final HomeSectionState<Object?> state = controller.stateOf(id);
        expect(state.status, HomeSectionStatus.failed, reason: id.name);
        expect(state.failureKind, HomeFailureKind.unavailable, reason: id.name);
        // 页面文字：普通用户能懂的一句话，明确「现在读不到」，不含实现细节。
        expect(
          state.errorMessage,
          FieldHomeFailure.unavailableMessage,
          reason: id.name,
        );
        _expectNoImplementationJargon(state.errorMessage!, reason: id.name);
        // 诊断信息仍然保留，只是不进页面。
        expect(state.errorCode, 'BACKEND_UNAVAILABLE', reason: id.name);
        expect(state.errorCause, isA<FieldHomeUnavailable>(), reason: id.name);
        expect(state.status, isNot(HomeSectionStatus.empty), reason: id.name);
      }
    });

    test('未知异常不泄露内部细节：页面文案是产品文字，诊断保留原始异常', () async {
      final _FakeHomeRepository repo = _FakeHomeRepository()
        ..relatedError = StateError('内部细节 SECRET，表 task_user');
      final FieldHomeController controller = _controller(repo);

      await controller.load(HomeSectionId.myRelatedTasks);

      final HomeSectionState<HomeTaskSummary> state = controller.myRelatedTasks;
      expect(state.status, HomeSectionStatus.failed);
      expect(state.failureKind, HomeFailureKind.unknown);
      expect(state.errorMessage, FieldHomeFailure.unknownMessage);
      _expectNoImplementationJargon(state.errorMessage!);
      // 异常原文、类名、内部字段都不在页面文字里。
      expect(state.errorMessage, isNot(contains('SECRET')));
      expect(state.errorMessage, isNot(contains('StateError')));
      expect(state.errorMessage, isNot(contains('task_user')));
      // 原始异常只作诊断保留。
      expect(state.errorCause, isA<StateError>());
      expect(state.errorCode, isNull);
    });
  });

  group('四格互不替代', () {
    test('一格失败不阻止其他格展示，失败与空态可区分', () async {
      final _FakeHomeRepository repo = _FakeHomeRepository()
        ..goals =
            <HomeGoalSummary>[] // 成功空结果
        ..companyTasksError = const FieldHomeFailure(
          HomeFailureKind.unknown,
          '任务暂时读不到，请稍后重试。',
          code: 'INTERNAL_ERROR',
        )
        ..related = <HomeTaskSummary>[_task('r1')]
        ..journals = <HomeJournalSummary>[
          _journal('j1', DateTime(2026, 9, 20)),
        ];
      final FieldHomeController controller = _controller(repo);

      await controller.loadAllIfNeeded();

      expect(controller.companyGoals.status, HomeSectionStatus.empty);
      expect(controller.companyGoals.errorMessage, isNull);
      expect(controller.companyTasks.status, HomeSectionStatus.failed);
      expect(controller.companyTasks.errorMessage, '任务暂时读不到，请稍后重试。');
      // 错误码只作诊断，不参与页面文字。
      expect(controller.companyTasks.errorCode, 'INTERNAL_ERROR');
      expect(controller.myRelatedTasks.status, HomeSectionStatus.ready);
      expect(controller.recentJournals.status, HomeSectionStatus.ready);
      // 空态说明与失败说明不是同一句话。
      expect(
        HomeSectionId.companyGoals.emptyMessage,
        isNot(controller.companyTasks.errorMessage),
      );
    });

    test('权限不足按权限状态呈现，与一般读取失败分开', () async {
      final _FakeHomeRepository repo = _FakeHomeRepository()
        ..relatedError = const FieldHomeFailure(
          HomeFailureKind.denied,
          '没有查看这些任务的权限',
          code: 'FORBIDDEN',
        );
      final FieldHomeController controller = _controller(repo);

      await controller.loadAllIfNeeded();

      expect(controller.myRelatedTasks.status, HomeSectionStatus.denied);
      expect(controller.myRelatedTasks.failureKind, HomeFailureKind.denied);
    });

    test('重试只作用于该格，其他格内容与调用次数不变', () async {
      final _FakeHomeRepository repo = _FakeHomeRepository()
        ..goals = <HomeGoalSummary>[_goal('g1')]
        ..companyTasksError = const FieldHomeFailure(
          HomeFailureKind.unknown,
          '本次读取失败',
        )
        ..related = <HomeTaskSummary>[_task('r1')]
        ..journals = <HomeJournalSummary>[
          _journal('j1', DateTime(2026, 9, 20)),
        ];
      final FieldHomeController controller = _controller(repo);
      await controller.loadAllIfNeeded();
      expect(controller.companyTasks.status, HomeSectionStatus.failed);

      repo.companyTasksError = null;
      repo.companyTasks = <HomeTaskSummary>[
        _task('t1', dueAt: DateTime(2026, 9, 22)),
        _task('t2', dueAt: DateTime(2026, 9, 23)),
      ];
      await controller.retry(HomeSectionId.companyTasks);

      expect(controller.companyTasks.status, HomeSectionStatus.ready);
      expect(controller.companyTasks.items.length, 2);
      expect(repo.companyTaskCalls, 2);
      expect(repo.goalsCalls, 1);
      expect(repo.relatedCalls, 1);
      expect(repo.journalCalls, 1);
      expect(controller.companyGoals.items.single.id, 'g1');
      expect(controller.myRelatedTasks.items.single.id, 'r1');
      expect(controller.recentJournals.items.single.id, 'j1');
    });
  });

  group('刷新', () {
    test('刷新成功替换内容，并保持格内顺序', () async {
      final _FakeHomeRepository repo = _FakeHomeRepository()
        ..related = <HomeTaskSummary>[_task('r1')];
      final FieldHomeController controller = _controller(repo);
      await controller.loadAllIfNeeded();

      repo.related = <HomeTaskSummary>[_task('r9'), _task('r2')];
      await controller.refreshAll();

      expect(
        controller.myRelatedTasks.items.map((HomeTaskSummary t) => t.id),
        <String>['r9', 'r2'],
      );
    });

    test('刷新失败时保留已有有效内容，并明确标识本次失败', () async {
      final _FakeHomeRepository repo = _FakeHomeRepository()
        ..goals = <HomeGoalSummary>[_goal('g1')]
        ..companyTasks = <HomeTaskSummary>[
          _task('t1', dueAt: DateTime(2026, 9, 22)),
        ]
        ..related = <HomeTaskSummary>[_task('r1')]
        ..journals = <HomeJournalSummary>[
          _journal('j1', DateTime(2026, 9, 20)),
        ];
      final FieldHomeController controller = _controller(repo);
      await controller.loadAllIfNeeded();

      repo.goalsError = const FieldHomeFailure(
        HomeFailureKind.unknown,
        '本次刷新失败：网络不可达',
      );
      repo.companyTasksError = const FieldHomeFailure(
        HomeFailureKind.unknown,
        '本次刷新失败：网络不可达',
      );
      repo.relatedError = const FieldHomeFailure(
        HomeFailureKind.unknown,
        '本次刷新失败：网络不可达',
      );
      repo.journalError = const FieldHomeFailure(
        HomeFailureKind.unknown,
        '本次刷新失败：网络不可达',
      );
      await controller.refreshAll();

      expect(controller.isRefreshing, isFalse);
      for (final HomeSectionId id in HomeSectionId.values) {
        final HomeSectionState<Object?> state = controller.stateOf(id);
        expect(state.status, HomeSectionStatus.ready, reason: id.name);
        expect(state.items, isNotEmpty, reason: id.name);
        expect(state.refreshFailed, isTrue, reason: id.name);
        expect(state.errorMessage, contains('本次刷新失败'), reason: id.name);
        expect(state.isRefreshing, isFalse, reason: id.name);
      }
      // 旧内容没有被清空，也没有被标成已更新。
      expect(controller.companyGoals.items.single.id, 'g1');
      expect(controller.myRelatedTasks.items.single.id, 'r1');
    });

    test('首取就失败且无数据时，刷新失败仍按失败呈现（不是空态）', () async {
      final _FakeHomeRepository repo = _FakeHomeRepository()
        ..goalsError = const FieldHomeFailure(
          HomeFailureKind.unknown,
          '读取失败 A',
        );
      final FieldHomeController controller = _controller(repo);
      await controller.loadAllIfNeeded();

      await controller.refreshAll();

      expect(controller.companyGoals.status, HomeSectionStatus.failed);
      expect(controller.companyGoals.refreshFailed, isFalse);
      expect(controller.companyGoals.errorMessage, contains('读取失败 A'));
    });

    test('刷新进行中只呈现一次在途读取，不叠加并发请求', () async {
      final Completer<List<HomeTaskSummary>> gate =
          Completer<List<HomeTaskSummary>>();
      final _FakeHomeRepository repo = _FakeHomeRepository()
        ..related = <HomeTaskSummary>[_task('r1')];
      final FieldHomeController controller = _controller(repo);
      await controller.loadAllIfNeeded();

      repo.onRelated = () => gate.future;
      final Future<void> refresh = controller.refreshAll();
      expect(repo.relatedCalls, 2);
      // 同一格的在途读取被合并：刷新不再叠加一次。
      final Future<void> second = controller.retry(
        HomeSectionId.myRelatedTasks,
      );
      expect(repo.relatedCalls, 2);
      expect(controller.myRelatedTasks.items.single.id, 'r1');
      expect(controller.myRelatedTasks.isRefreshing, isTrue);

      gate.complete(<HomeTaskSummary>[_task('r7')]);
      await refresh;
      await second;
      expect(repo.relatedCalls, 2);
      expect(controller.myRelatedTasks.items.single.id, 'r7');
      expect(controller.isRefreshing, isFalse);
    });
  });

  group('过期与超时', () {
    test('切走再切回：旧响应被丢弃，新响应生效', () async {
      final Completer<List<HomeGoalSummary>> first =
          Completer<List<HomeGoalSummary>>();
      final Completer<List<HomeGoalSummary>> second =
          Completer<List<HomeGoalSummary>>();
      final _FakeHomeRepository repo = _FakeHomeRepository();
      final FieldHomeController controller = _controller(repo);
      repo.onGoals = () => first.future;

      final Future<void> stale = controller.load(HomeSectionId.companyGoals);
      expect(controller.companyGoals.status, HomeSectionStatus.loading);

      // 加载中离开可见范围：不留常驻加载态。
      controller.setVisible(false);
      expect(controller.companyGoals.status, HomeSectionStatus.idle);
      expect(controller.companyGoals.isBusy, isFalse);

      repo.onGoals = () => second.future;
      controller.setVisible(true);
      expect(repo.goalsCalls, 2);
      expect(controller.companyGoals.status, HomeSectionStatus.loading);

      second.complete(<HomeGoalSummary>[_goal('新结果')]);
      await controller.settled;
      expect(controller.companyGoals.items.single.id, '新结果');

      // 上一轮的迟到响应不得改写当前状态。
      first.complete(<HomeGoalSummary>[_goal('旧结果')]);
      await stale;
      expect(controller.companyGoals.items.single.id, '新结果');
      expect(controller.companyGoals.status, HomeSectionStatus.ready);
    });

    test('读取超时按失败处理，迟到响应不回写', () async {
      final Completer<List<HomeJournalSummary>> gate =
          Completer<List<HomeJournalSummary>>();
      final _FakeHomeRepository repo = _FakeHomeRepository();
      final FieldHomeController controller = FieldHomeController(
        repository: repo,
        clock: _FixedClock(DateTime(2026, 9, 20)),
        timeout: const Duration(milliseconds: 20),
      );
      repo.onJournals = () => gate.future;

      final Future<void> pending = controller.load(
        HomeSectionId.recentJournals,
      );
      await Future<void>.delayed(const Duration(milliseconds: 80));

      expect(controller.recentJournals.status, HomeSectionStatus.failed);
      expect(controller.recentJournals.failureKind, HomeFailureKind.timeout);
      expect(controller.recentJournals.errorMessage, contains('超时'));
      expect(controller.recentJournals.isBusy, isFalse);

      gate.complete(<HomeJournalSummary>[
        _journal('迟到', DateTime(2026, 9, 20)),
      ]);
      await pending;
      await controller.settled;

      expect(controller.recentJournals.status, HomeSectionStatus.failed);
      expect(controller.recentJournals.items, isEmpty);
    });

    test('销毁后不通知、不回写', () async {
      final Completer<List<HomeGoalSummary>> gate =
          Completer<List<HomeGoalSummary>>();
      final _FakeHomeRepository repo = _FakeHomeRepository();
      final FieldHomeController controller = _controller(repo);
      repo.onGoals = () => gate.future;
      int notifications = 0;
      controller.addListener(() => notifications++);

      final Future<void> pending = controller.load(HomeSectionId.companyGoals);
      controller.dispose();
      final int afterDispose = notifications;
      gate.complete(<HomeGoalSummary>[_goal('g1')]);
      await pending;

      expect(notifications, afterDispose);
      expect(controller.companyGoals.items, isEmpty);
    });
  });

  group('可见性', () {
    test('不可见时不发起请求，切回后加载其余格并强制刷新左下', () async {
      final _FakeHomeRepository repo = _FakeHomeRepository()
        ..goals = <HomeGoalSummary>[_goal('g1')]
        ..companyTasks = <HomeTaskSummary>[
          _task('t1', dueAt: DateTime(2026, 9, 22)),
        ]
        ..related = <HomeTaskSummary>[_task('r1')]
        ..journals = <HomeJournalSummary>[
          _journal('j1', DateTime(2026, 9, 20)),
        ];
      final FieldHomeController controller = _controller(repo);

      controller.setVisible(false);
      await controller.loadAllIfNeeded();
      expect(repo.goalsCalls, 0);
      expect(repo.companyTaskCalls, 0);
      expect(repo.relatedCalls, 0);
      expect(repo.journalCalls, 0);

      controller.setVisible(true);
      await controller.settled;
      expect(repo.goalsCalls, 1);
      expect(repo.companyTaskCalls, 1);
      expect(repo.relatedCalls, 1);
      expect(repo.journalCalls, 1);

      // 左下每次切回都重读（可能刚保存过 personal-top）；其余已有数据的格复用。
      controller.setVisible(false);
      controller.setVisible(true);
      await controller.settled;
      expect(repo.goalsCalls, 1);
      expect(repo.companyTaskCalls, 1);
      expect(repo.relatedCalls, 2);
      expect(repo.journalCalls, 1);
    });

    test('保存名单后切回首页：左下重读并展示新的手选顺序', () async {
      final _FakeHomeRepository repo = _FakeHomeRepository()
        ..related = <HomeTaskSummary>[_task('old')];
      final FieldHomeController controller = _controller(repo);
      await controller.loadAllIfNeeded();
      expect(controller.myRelatedTasks.items.single.id, 'old');

      // 模拟在个人十大任务面保存后切走再切回：服务端名单已变成新顺序，
      // 其中一条已关闭，页面只展示进行中且保持新顺序。
      repo.related = <HomeTaskSummary>[
        _task('new-1'),
        _task('new-closed', status: TaskStatus.closed),
        _task('new-2'),
      ];
      controller.setVisible(false);
      controller.setVisible(true);
      await controller.settled;

      expect(repo.relatedCalls, 2);
      expect(
        controller.myRelatedTasks.items.map((HomeTaskSummary t) => t.id),
        <String>['new-1', 'new-2'],
      );
    });

    test('跨天后切回强制重读右上/右下，左下也重读，左上保持', () async {
      final _MutableClock clock = _MutableClock(DateTime(2026, 9, 20));
      final _FakeHomeRepository repo = _FakeHomeRepository()
        ..goals = <HomeGoalSummary>[_goal('g1')]
        ..companyTasks = <HomeTaskSummary>[
          _task('t1', dueAt: DateTime(2026, 9, 21)),
        ]
        ..related = <HomeTaskSummary>[_task('r1')]
        ..journals = <HomeJournalSummary>[
          _journal('j1', DateTime(2026, 9, 20)),
        ];
      final FieldHomeController controller = FieldHomeController(
        repository: repo,
        clock: clock,
      );
      await controller.loadAllIfNeeded();
      expect(controller.recentJournals.items.single.id, 'j1');

      clock.value = DateTime(2026, 9, 21, 12);
      controller.setVisible(false);
      controller.setVisible(true);
      await controller.settled;

      expect(repo.goalsCalls, 1);
      expect(repo.relatedCalls, 2);
      expect(repo.companyTaskCalls, 2);
      expect(repo.journalCalls, 2);
      // 新的一天按今天重新过滤；昨天的日志不再展示。
      expect(controller.recentJournals.status, HomeSectionStatus.empty);
      expect(controller.companyTasks.items.single.id, 't1');
    });

    test('crossDayAndRefreshReloadNewToday', () async {
      final _MutableClock clock = _MutableClock(DateTime(2026, 9, 20));
      final _FakeHomeRepository repo = _FakeHomeRepository()
        ..journals = <HomeJournalSummary>[
          _journal('today-20', DateTime(2026, 9, 20)),
        ];
      final FieldHomeController controller = FieldHomeController(
        repository: repo,
        clock: clock,
      );
      await controller.loadAllIfNeeded();
      expect(controller.recentJournals.items.single.id, 'today-20');

      clock.value = DateTime(2026, 9, 21, 9);
      repo.journals = <HomeJournalSummary>[
        _journal('today-21', DateTime(2026, 9, 21)),
        _journal('old-20', DateTime(2026, 9, 20)),
      ];
      await controller.refreshAll();
      expect(controller.recentJournals.items.single.id, 'today-21');
      expect(
        controller.recentJournals.items.any(
          (HomeJournalSummary row) => row.id == 'old-20',
        ),
        isFalse,
      );
    });
  });

  group('每格数据口径', () {
    test('本人手选名单保持服务端顺序，只保留进行中，不补位', () async {
      final _FakeHomeRepository repo = _FakeHomeRepository()
        // 顺序故意“乱”：页面不得按状态或时间重排；中间的关闭项被过滤后
        // 后面的进行中项保持原相对顺序，不从候选或自动列表补位。
        ..related = <HomeTaskSummary>[
          _task('r1', dueAt: DateTime(2026, 9, 30)),
          _task('closed-1', status: TaskStatus.closed),
          _task('r2', dueAt: DateTime(2026, 9, 21)),
          _task('pending-1', status: TaskStatus.pendingReview),
          _task('r3', dueAt: DateTime(2026, 9, 25)),
        ];
      final FieldHomeController controller = _controller(repo);

      await controller.load(HomeSectionId.myRelatedTasks);

      expect(
        controller.myRelatedTasks.items.map((HomeTaskSummary t) => t.id),
        <String>['r1', 'r2', 'r3'],
        reason: '按保存顺序保留进行中项，过滤出的空位不补足',
      );
      expect(controller.myRelatedTasks.items.length, 3);
    });

    test('本人手选名单超过十条时只取前十条，不补位', () async {
      final _FakeHomeRepository repo = _FakeHomeRepository()
        ..related = <HomeTaskSummary>[
          for (int i = 1; i <= 12; i++)
            _task('r$i', dueAt: DateTime(2026, 9, 30 - i)),
        ];
      final FieldHomeController controller = _controller(repo);

      await controller.load(HomeSectionId.myRelatedTasks);

      expect(
        controller.myRelatedTasks.items.map((HomeTaskSummary t) => t.id),
        <String>['r1', 'r2', 'r3', 'r4', 'r5', 'r6', 'r7', 'r8', 'r9', 'r10'],
      );
    });

    test('关联任务不足十条时只展示已有条目', () async {
      final _FakeHomeRepository repo = _FakeHomeRepository()
        ..related = <HomeTaskSummary>[_task('r1'), _task('r2'), _task('r3')];
      final FieldHomeController controller = _controller(repo);

      await controller.load(HomeSectionId.myRelatedTasks);

      expect(controller.myRelatedTasks.items.length, 3);
      expect(controller.myRelatedTasks.status, HomeSectionStatus.ready);
    });

    test('右上只保留进行中且截止今天/未来的任务，保持服务端顺序，最多十条', () async {
      final _FakeHomeRepository repo = _FakeHomeRepository()
        ..companyTasks = <HomeTaskSummary>[
          _task('past', dueAt: DateTime(2026, 9, 19)),
          _task(
            'today-closed',
            status: TaskStatus.closed,
            dueAt: DateTime(2026, 9, 20),
          ),
          _task('no-due'),
          _task(
            'pending',
            status: TaskStatus.pendingReview,
            dueAt: DateTime(2026, 9, 20),
          ),
          for (int i = 1; i <= 10; i++)
            _task('future$i', dueAt: DateTime(2026, 9, 20 + i)),
        ];
      final FieldHomeController controller = _controller(repo);

      await controller.load(HomeSectionId.companyTasks);

      // 服务端已按截止时间升序返回；页面只过滤与截断，不重排。
      expect(
        controller.companyTasks.items.map((HomeTaskSummary t) => t.id),
        <String>[
          'future1',
          'future2',
          'future3',
          'future4',
          'future5',
          'future6',
          'future7',
          'future8',
          'future9',
          'future10',
        ],
      );
      expect(controller.companyTasks.items.length, 10);
      expect(
        controller.companyTasks.items.every(
          (HomeTaskSummary t) => t.status == TaskStatus.ongoing,
        ),
        isTrue,
      );
      expect(
        controller.companyTasks.items.map((HomeTaskSummary t) => t.id),
        isNot(contains('past')),
      );
      expect(
        controller.companyTasks.items.map((HomeTaskSummary t) => t.id),
        isNot(contains('no-due')),
      );
      expect(
        controller.companyTasks.items.map((HomeTaskSummary t) => t.id),
        isNot(contains('today-closed')),
      );
      expect(
        controller.companyTasks.items.map((HomeTaskSummary t) => t.id),
        isNot(contains('pending')),
      );
    });

    test('目标只展示进行中配置，归档项移除且不补位', () async {
      final _FakeHomeRepository repo = _FakeHomeRepository()
        ..goals = <HomeGoalSummary>[
          _goal('g1'),
          _goal('g2', state: HomeGoalState.archived),
          for (int i = 3; i <= 12; i++) _goal('g$i'),
        ];
      final FieldHomeController controller = _controller(repo);

      await controller.load(HomeSectionId.companyGoals);

      expect(controller.companyGoals.items.length, 10);
      expect(
        controller.companyGoals.items.map((HomeGoalSummary g) => g.id),
        <String>['g1', 'g3', 'g4', 'g5', 'g6', 'g7', 'g8', 'g9', 'g10', 'g11'],
      );
    });

    test('右下只展示今天的一条日志，历史与未来都不补位', () async {
      final _FakeHomeRepository repo = _FakeHomeRepository()
        ..journals = <HomeJournalSummary>[
          _journal('昨天', DateTime(2026, 9, 19)),
          _journal('今天', DateTime(2026, 9, 20)),
          _journal('明天', DateTime(2026, 9, 21)),
          _journal('更早', DateTime(2026, 8, 30)),
        ];
      final FieldHomeController controller = _controller(repo);

      await controller.load(HomeSectionId.recentJournals);

      expect(
        controller.recentJournals.items
            .map((HomeJournalSummary j) => j.id)
            .toList(),
        <String>['今天'],
      );
      expect(controller.recentJournals.items.length, 1);
    });

    test('今天没有日志时是友善空态，不拿历史补位', () async {
      final _FakeHomeRepository repo = _FakeHomeRepository()
        ..journals = <HomeJournalSummary>[
          _journal('d1', DateTime(2026, 9, 19)),
          _journal('d2', DateTime(2026, 9, 18)),
          _journal('d3', DateTime(2026, 8, 30)),
        ];
      final FieldHomeController controller = _controller(repo);

      await controller.load(HomeSectionId.recentJournals);

      expect(controller.recentJournals.status, HomeSectionStatus.empty);
      expect(controller.recentJournals.items, isEmpty);
      expect(HomeSectionId.recentJournals.emptyTitle, '今天还没有写日志');
      expect(HomeSectionId.recentJournals.emptyMessage, isNot(contains('缺失')));
    });
  });

  group('四格标识', () {
    test('标题与顺序固定为规格表格', () {
      expect(
        HomeSectionId.values.map((HomeSectionId id) => id.title).toList(),
        <String>['公司十大目标', '公司十大任务', '个人十大任务', '今天的日志'],
      );
    });

    test('每格空态说明各不相同、无旧口径标题、无实现细节', () {
      final Set<String> messages = HomeSectionId.values
          .map((HomeSectionId id) => id.emptyMessage)
          .toSet();
      expect(messages.length, HomeSectionId.values.length);
      for (final String message in messages) {
        expect(message.contains('优先级'), isFalse);
        expect(message.contains('重要紧急'), isFalse);
        _expectNoImplementationJargon(message);
      }
    });

    test('stateOf 与各自 typed 状态一致', () async {
      final _FakeHomeRepository repo = _FakeHomeRepository()
        ..goals = <HomeGoalSummary>[_goal('g1')];
      final FieldHomeController controller = _controller(repo);
      await controller.load(HomeSectionId.companyGoals);
      expect(controller.stateOf(HomeSectionId.companyGoals).items.length, 1);
      expect(
        controller.stateOf(HomeSectionId.companyTasks).status,
        HomeSectionStatus.idle,
      );
    });
  });
}

FieldHomeController _controller(_FakeHomeRepository repo) =>
    FieldHomeController(
      repository: repo,
      clock: _FixedClock(DateTime(2026, 9, 20)),
    );

/// 产品文案里**不得出现**的实现细节（接口/契约/生成客户端/替身/异常类名等）。
///
/// 与 `frontend--admin-task` 的失败文字用例同一口径，避免各页各写一套。
const List<String> _implementationJargon = <String>[
  '接口',
  '契约',
  'OpenAPI',
  'openapi',
  'paths',
  'schemas',
  'DTO',
  '端点',
  '适配',
  'Mock',
  'mock',
  '模拟',
  '替身',
  '服务端',
  'Exception',
  'StateError',
  'BACKEND_UNAVAILABLE',
];

void _expectNoImplementationJargon(String text, {String? reason}) {
  for (final String jargon in _implementationJargon) {
    expect(
      text.contains(jargon),
      isFalse,
      reason: reason == null ? jargon : '$reason: $jargon',
    );
  }
}

HomeGoalSummary _goal(
  String id, {
  HomeGoalState state = HomeGoalState.ongoing,
}) => HomeGoalSummary(id: id, text: '目标 $id', state: state);

HomeTaskSummary _task(
  String id, {
  TaskStatus status = TaskStatus.ongoing,
  DateTime? dueAt,
}) => HomeTaskSummary(id: id, title: '任务 $id', status: status, dueAt: dueAt);

HomeJournalSummary _journal(String id, DateTime date) =>
    HomeJournalSummary(id: id, businessDate: date, text: '$id 的日志原文');

class _FixedClock extends FieldHomeClock {
  const _FixedClock(this._now);

  final DateTime _now;

  @override
  DateTime now() => _now;
}

class _MutableClock extends FieldHomeClock {
  _MutableClock(this.value);

  DateTime value;

  @override
  DateTime now() => value;
}

/// 测试替身：每格可分别给出结果、失败或挂起的 Future，并记录调用次数。
class _FakeHomeRepository implements FieldHomeRepository {
  int goalsCalls = 0;
  int companyTaskCalls = 0;
  int relatedCalls = 0;
  int journalCalls = 0;

  List<HomeGoalSummary> goals = const <HomeGoalSummary>[];
  List<HomeTaskSummary> companyTasks = const <HomeTaskSummary>[];
  List<HomeTaskSummary> related = const <HomeTaskSummary>[];
  List<HomeJournalSummary> journals = const <HomeJournalSummary>[];

  Object? goalsError;
  Object? companyTasksError;
  Object? relatedError;
  Object? journalError;

  Future<List<HomeGoalSummary>> Function()? onGoals;
  Future<List<HomeTaskSummary>> Function()? onCompanyTasks;
  Future<List<HomeTaskSummary>> Function()? onRelated;
  Future<List<HomeJournalSummary>> Function()? onJournals;

  @override
  Future<List<HomeGoalSummary>> loadCompanyGoals() {
    goalsCalls++;
    if (onGoals != null) return onGoals!();
    if (goalsError != null) {
      return Future<List<HomeGoalSummary>>.error(goalsError!);
    }
    return Future<List<HomeGoalSummary>>.value(goals);
  }

  @override
  Future<List<HomeTaskSummary>> loadCompanyTopTasks() {
    companyTaskCalls++;
    if (onCompanyTasks != null) return onCompanyTasks!();
    if (companyTasksError != null) {
      return Future<List<HomeTaskSummary>>.error(companyTasksError!);
    }
    return Future<List<HomeTaskSummary>>.value(companyTasks);
  }

  @override
  Future<List<HomeTaskSummary>> loadMyRelatedTasks() {
    relatedCalls++;
    if (onRelated != null) return onRelated!();
    if (relatedError != null) {
      return Future<List<HomeTaskSummary>>.error(relatedError!);
    }
    return Future<List<HomeTaskSummary>>.value(related);
  }

  @override
  Future<List<HomeJournalSummary>> loadRecentJournals() {
    journalCalls++;
    if (onJournals != null) return onJournals!();
    if (journalError != null) {
      return Future<List<HomeJournalSummary>>.error(journalError!);
    }
    return Future<List<HomeJournalSummary>>.value(journals);
  }
}
