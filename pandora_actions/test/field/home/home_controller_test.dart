import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/ui/task_status.dart';
import 'package:pandora_actions/field/features/home/home_controller.dart';
import 'package:pandora_actions/field/features/home/home_models.dart';
import 'package:pandora_actions/field/features/home/home_repository.dart';

/// 两个公司摘要的读取边界：独立状态、独立重试、刷新保留旧数据、过期响应丢弃、
/// 十条上限、目标归档过滤与公司任务顺序。个人任务和日志已从首页移除。
void main() {
  group('首屏读取', () {
    test('两区各自读取一次，各自呈现自己的数据', () async {
      final _FakeHomeRepository repo = _FakeHomeRepository()
        ..goals = <HomeGoalSummary>[_goal('g1'), _goal('g2')]
        ..companyTasks = <HomeTaskSummary>[
          _task('t1', dueAt: DateTime(2026, 9, 22)),
          _task('t2', dueAt: DateTime(2026, 9, 23)),
        ];
      final FieldHomeController controller = _controller(repo);

      await controller.loadAllIfNeeded();

      expect(repo.goalsCalls, 1);
      expect(repo.companyTaskCalls, 1);
      expect(controller.companyGoals.status, HomeSectionStatus.ready);
      expect(
        controller.companyGoals.items.map((HomeGoalSummary g) => g.id),
        <String>['g1', 'g2'],
      );
      expect(
        controller.companyTasks.items.map((HomeTaskSummary t) => t.id),
        <String>['t1', 't2'],
      );
    });

    test('已加载过的区复用时不再重复请求', () async {
      final _FakeHomeRepository repo = _FakeHomeRepository()
        ..goals = <HomeGoalSummary>[_goal('g1')]
        ..companyTasks = <HomeTaskSummary>[
          _task('t1', dueAt: DateTime(2026, 9, 22)),
        ];
      final FieldHomeController controller = _controller(repo);

      await controller.loadAllIfNeeded();
      await controller.loadAllIfNeeded();

      expect(repo.goalsCalls, 1);
      expect(repo.companyTaskCalls, 1);
    });

    test('成功返回空结果是真实空态，不是失败', () async {
      final _FakeHomeRepository repo = _FakeHomeRepository();
      final FieldHomeController controller = _controller(repo);

      await controller.loadAllIfNeeded();

      for (final HomeSectionId id in HomeSectionId.values) {
        final HomeSectionState<Object?> state = controller.stateOf(id);
        expect(state.status, HomeSectionStatus.empty, reason: id.name);
        expect(state.items, isEmpty, reason: id.name);
        expect(state.errorMessage, isNull, reason: id.name);
        expect(state.refreshFailed, isFalse, reason: id.name);
      }
    });

    test('未连接默认仓库：两区都真实失败，且不伪装成空结果', () async {
      final FieldHomeController controller = FieldHomeController(
        repository: const UnconnectedFieldHomeRepository(),
      );

      await controller.loadAllIfNeeded();

      for (final HomeSectionId id in HomeSectionId.values) {
        final HomeSectionState<Object?> state = controller.stateOf(id);
        expect(state.status, HomeSectionStatus.failed, reason: id.name);
        expect(state.failureKind, HomeFailureKind.unavailable, reason: id.name);
        expect(
          state.errorMessage,
          FieldHomeFailure.unavailableMessage,
          reason: id.name,
        );
        _expectNoImplementationJargon(state.errorMessage!, reason: id.name);
        expect(state.errorCode, 'BACKEND_UNAVAILABLE', reason: id.name);
        expect(state.errorCause, isA<FieldHomeUnavailable>(), reason: id.name);
        expect(state.status, isNot(HomeSectionStatus.empty), reason: id.name);
      }
    });

    test('未知异常不泄露内部细节：页面文案是产品文字，诊断保留原始异常', () async {
      final _FakeHomeRepository repo = _FakeHomeRepository()
        ..onCompanyTasks = () => Future<List<HomeTaskSummary>>.error(
          StateError('内部细节 SECRET，表 task_user'),
        );
      final FieldHomeController controller = _controller(repo);

      await controller.load(HomeSectionId.companyTasks);

      final HomeSectionState<HomeTaskSummary> state = controller.companyTasks;
      expect(state.status, HomeSectionStatus.failed);
      expect(state.failureKind, HomeFailureKind.unknown);
      expect(state.errorMessage, FieldHomeFailure.unknownMessage);
      _expectNoImplementationJargon(state.errorMessage!);
      expect(state.errorMessage, isNot(contains('SECRET')));
      expect(state.errorMessage, isNot(contains('StateError')));
      expect(state.errorMessage, isNot(contains('task_user')));
      expect(state.errorCause, isA<StateError>());
      expect(state.errorCode, isNull);
    });
  });

  group('两区互不替代', () {
    test('一区失败不阻止另一区展示，失败与空态可区分', () async {
      final _FakeHomeRepository repo = _FakeHomeRepository()
        ..goals = <HomeGoalSummary>[]
        ..companyTasksError = const FieldHomeFailure(
          HomeFailureKind.unknown,
          '任务暂时读不到，请稍后重试。',
          code: 'INTERNAL_ERROR',
        );
      final FieldHomeController controller = _controller(repo);

      await controller.loadAllIfNeeded();

      expect(controller.companyGoals.status, HomeSectionStatus.empty);
      expect(controller.companyGoals.errorMessage, isNull);
      expect(controller.companyTasks.status, HomeSectionStatus.failed);
      expect(controller.companyTasks.errorMessage, '任务暂时读不到，请稍后重试。');
      expect(controller.companyTasks.errorCode, 'INTERNAL_ERROR');
      expect(
        HomeSectionId.companyGoals.emptyMessage,
        isNot(controller.companyTasks.errorMessage),
      );
    });

    test('权限不足按权限状态呈现，与一般读取失败分开', () async {
      final _FakeHomeRepository repo = _FakeHomeRepository()
        ..companyTasksError = const FieldHomeFailure(
          HomeFailureKind.denied,
          '没有查看这些任务的权限',
          code: 'FORBIDDEN',
        );
      final FieldHomeController controller = _controller(repo);

      await controller.loadAllIfNeeded();

      expect(controller.companyTasks.status, HomeSectionStatus.denied);
      expect(controller.companyTasks.failureKind, HomeFailureKind.denied);
    });

    test('重试只作用于该区，其他区内容与调用次数不变', () async {
      final _FakeHomeRepository repo = _FakeHomeRepository()
        ..goals = <HomeGoalSummary>[_goal('g1')]
        ..companyTasksError = const FieldHomeFailure(
          HomeFailureKind.unknown,
          '本次读取失败',
        );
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
      expect(controller.companyGoals.items.single.id, 'g1');
    });
  });

  group('刷新', () {
    test('刷新成功替换内容，并保持服务端顺序', () async {
      final _FakeHomeRepository repo = _FakeHomeRepository()
        ..companyTasks = <HomeTaskSummary>[_task('t1')];
      final FieldHomeController controller = _controller(repo);
      await controller.loadAllIfNeeded();

      repo.companyTasks = <HomeTaskSummary>[_task('t9'), _task('t2')];
      await controller.refreshAll();

      expect(
        controller.companyTasks.items.map((HomeTaskSummary t) => t.id),
        <String>['t9', 't2'],
      );
    });

    test('刷新失败时保留已有有效内容，并明确标识本次失败', () async {
      final _FakeHomeRepository repo = _FakeHomeRepository()
        ..goals = <HomeGoalSummary>[_goal('g1')]
        ..companyTasks = <HomeTaskSummary>[
          _task('t1', dueAt: DateTime(2026, 9, 22)),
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
      expect(controller.companyGoals.items.single.id, 'g1');
      expect(controller.companyTasks.items.single.id, 't1');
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
        ..companyTasks = <HomeTaskSummary>[_task('t1')];
      final FieldHomeController controller = _controller(repo);
      await controller.loadAllIfNeeded();

      repo.companyTasksGate = gate;
      final Future<void> refresh = controller.refreshAll();
      expect(repo.companyTaskCalls, 2);
      final Future<void> second = controller.retry(HomeSectionId.companyTasks);
      expect(repo.companyTaskCalls, 2);
      expect(controller.companyTasks.items.single.id, 't1');
      expect(controller.companyTasks.isRefreshing, isTrue);

      gate.complete(<HomeTaskSummary>[_task('t7')]);
      await refresh;
      await second;
      expect(repo.companyTaskCalls, 2);
      expect(controller.companyTasks.items.single.id, 't7');
      expect(controller.isRefreshing, isFalse);
    });
  });

  group('跨天重新可见', () {
    test('失败后切回仅重读失败槽位，空结果同日复用', () async {
      final repo = _FakeHomeRepository()
        ..companyTasksError = const FieldHomeFailure(
          HomeFailureKind.unknown,
          '读取失败',
        );
      final controller = _controller(repo);
      addTearDown(controller.dispose);
      await controller.loadAllIfNeeded();
      expect(controller.companyGoals.status, HomeSectionStatus.empty);
      expect(controller.companyTasks.status, HomeSectionStatus.failed);
      repo.companyTasksError = null;
      controller.setVisible(false);
      controller.setVisible(true);
      await pumpEventQueue(times: 5);
      expect(repo.goalsCalls, 1);
      expect(repo.companyTaskCalls, 2);
      expect(controller.companyTasks.status, HomeSectionStatus.empty);
    });
    test('跨天后重新可见会重读公司重要事项并按新业务日过滤', () async {
      final _TestClock clock = _TestClock(DateTime(2026, 9, 20, 12));
      final _FakeHomeRepository repo = _FakeHomeRepository()
        ..companyTasks = <HomeTaskSummary>[
          _task('today', dueAt: DateTime(2026, 9, 20)),
          _task('future', dueAt: DateTime(2026, 9, 22)),
        ];
      final FieldHomeController controller = FieldHomeController(
        repository: repo,
        clock: clock,
      );
      addTearDown(controller.dispose);
      await controller.loadAllIfNeeded();
      expect(
        controller.companyTasks.items.map((HomeTaskSummary t) => t.id),
        <String>['today', 'future'],
      );

      // 同一天重新可见不重复读取。
      controller.setVisible(false);
      controller.setVisible(true);
      await pumpEventQueue(times: 5);
      expect(repo.companyTaskCalls, 1);

      clock.advance(const Duration(days: 1));
      controller.setVisible(false);
      controller.setVisible(true);
      await pumpEventQueue(times: 5);

      expect(repo.companyTaskCalls, 2, reason: '跨天重新可见必须重读公司任务');
      expect(
        controller.companyTasks.items.map((HomeTaskSummary t) => t.id),
        <String>['future'],
        reason: '新业务日下昨天到期的任务不再展示',
      );
      expect(repo.goalsCalls, 1, reason: '公司目标只在首次加载，不随公司任务跨天重读');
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

      controller.setVisible(false);
      expect(controller.companyGoals.status, HomeSectionStatus.idle);
      expect(controller.companyGoals.isRefreshing, isFalse);

      repo.onGoals = () => second.future;
      controller.setVisible(true);
      expect(repo.goalsCalls, 2);
      expect(controller.companyGoals.status, HomeSectionStatus.loading);

      second.complete(<HomeGoalSummary>[_goal('新结果')]);
      await pumpEventQueue(times: 5);
      expect(controller.companyGoals.items.single.id, '新结果');

      first.complete(<HomeGoalSummary>[_goal('旧结果')]);
      await stale;
      expect(controller.companyGoals.items.single.id, '新结果');
      expect(controller.companyGoals.status, HomeSectionStatus.ready);
    });

    test('读取超时按失败处理，迟到响应不回写', () async {
      final Completer<List<HomeGoalSummary>> gate =
          Completer<List<HomeGoalSummary>>();
      final _FakeHomeRepository repo = _FakeHomeRepository()..goalsGate = gate;
      final FieldHomeController controller = FieldHomeController(
        repository: repo,
        timeout: const Duration(milliseconds: 20),
      );

      final Future<void> pending = controller.load(HomeSectionId.companyGoals);
      await Future<void>.delayed(const Duration(milliseconds: 80));

      expect(controller.companyGoals.status, HomeSectionStatus.failed);
      expect(controller.companyGoals.failureKind, HomeFailureKind.timeout);
      expect(controller.companyGoals.errorMessage, contains('超时'));
      expect(controller.companyGoals.isRefreshing, isFalse);

      gate.complete(<HomeGoalSummary>[_goal('迟到')]);
      await pending;

      expect(controller.companyGoals.status, HomeSectionStatus.failed);
      expect(controller.companyGoals.items, isEmpty);
    });

    test('销毁后不通知、不回写', () async {
      final Completer<List<HomeGoalSummary>> gate =
          Completer<List<HomeGoalSummary>>();
      final _FakeHomeRepository repo = _FakeHomeRepository()..goalsGate = gate;
      final FieldHomeController controller = _controller(repo);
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
    test('不可见时不发起请求', () async {
      final _FakeHomeRepository repo = _FakeHomeRepository()
        ..goals = <HomeGoalSummary>[_goal('g1')]
        ..companyTasks = <HomeTaskSummary>[_task('t1')];
      final FieldHomeController controller = _controller(repo);

      controller.setVisible(false);
      await controller.loadAllIfNeeded();

      expect(repo.goalsCalls, 0);
      expect(repo.companyTaskCalls, 0);
    });
  });

  group('每区数据口径', () {
    test('公司重要事项先过滤进行中与非空今天/未来截止，再截取前十条', () async {
      final _FakeHomeRepository repo = _FakeHomeRepository()
        ..companyTasks = <HomeTaskSummary>[
          _task(
            'closed-first',
            status: TaskStatus.closed,
            dueAt: DateTime(2026, 9, 25),
          ),
          const HomeTaskSummary(
            id: 'no-due',
            title: '任务 no-due',
            status: TaskStatus.ongoing,
          ),
          _task('past-first', dueAt: DateTime(2026, 9, 19)),
          for (int i = 1; i <= 12; i++)
            _task(
              'e$i',
              dueAt: i == 1 ? DateTime(2026, 9, 20) : DateTime(2026, 9, 20 + i),
            ),
        ];
      final FieldHomeController controller = _controller(repo);

      await controller.load(HomeSectionId.companyTasks);

      expect(
        controller.companyTasks.items.map((HomeTaskSummary t) => t.id),
        <String>['e1', 'e2', 'e3', 'e4', 'e5', 'e6', 'e7', 'e8', 'e9', 'e10'],
        reason: '先过滤非进行中、无截止和过期项，再截取前十条；服务端顺序不变',
      );
      expect(controller.companyTasks.items.length, 10);
    });

    test('公司任务超过十条时只取前十条，不补位', () async {
      final _FakeHomeRepository repo = _FakeHomeRepository()
        ..companyTasks = <HomeTaskSummary>[
          for (int i = 1; i <= 12; i++)
            _task('t$i', dueAt: DateTime(2026, 9, 20 + i)),
        ];
      final FieldHomeController controller = _controller(repo);

      await controller.load(HomeSectionId.companyTasks);

      expect(
        controller.companyTasks.items.map((HomeTaskSummary t) => t.id),
        <String>['t1', 't2', 't3', 't4', 't5', 't6', 't7', 't8', 't9', 't10'],
      );
    });

    test('公司任务不足十条时只展示已有条目', () async {
      final _FakeHomeRepository repo = _FakeHomeRepository()
        ..companyTasks = <HomeTaskSummary>[
          _task('t1'),
          _task('t2'),
          _task('t3'),
        ];
      final FieldHomeController controller = _controller(repo);

      await controller.load(HomeSectionId.companyTasks);

      expect(controller.companyTasks.items.length, 3);
      expect(controller.companyTasks.status, HomeSectionStatus.ready);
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

    test('公司任务保留服务端顺序和截止日期字段', () async {
      final _FakeHomeRepository repo = _FakeHomeRepository()
        ..companyTasks = <HomeTaskSummary>[
          _task('t1', dueAt: DateTime(2026, 9, 30)),
          _task('t2', dueAt: DateTime(2026, 9, 21)),
        ];
      final FieldHomeController controller = _controller(repo);

      await controller.load(HomeSectionId.companyTasks);

      expect(
        controller.companyTasks.items.map((HomeTaskSummary t) => t.id),
        <String>['t1', 't2'],
      );
      expect(controller.companyTasks.items.first.dueAt, DateTime(2026, 9, 30));
    });
  });

  group('两区标识', () {
    test('标题与顺序固定为两区规格', () {
      expect(
        HomeSectionId.values.map((HomeSectionId id) => id.title).toList(),
        <String>['公司十大目标', '公司十大重要事项'],
      );
    });

    test('两区空态说明不同、无旧口径标题、无实现细节', () {
      final Set<String> messages = HomeSectionId.values
          .map((HomeSectionId id) => id.emptyMessage)
          .toSet();
      expect(messages.length, HomeSectionId.values.length);
      for (final String message in messages) {
        expect(message.contains('优先级'), isFalse);
        expect(message.contains('重要紧急'), isFalse);
        expect(message.contains('四宫格'), isFalse);
        _expectNoImplementationJargon(message);
      }
    });

    test('stateOf 与各自 typed 状态一致', () async {
      final _FakeHomeRepository repo = _FakeHomeRepository()
        ..goals = <HomeGoalSummary>[_goal('g1')];
      final FieldHomeController controller = _controller(repo);
      await controller.load(HomeSectionId.companyGoals);

      expect(
        identical(
          controller.stateOf(HomeSectionId.companyGoals),
          controller.companyGoals,
        ),
        isTrue,
      );
      expect(
        identical(
          controller.stateOf(HomeSectionId.companyTasks),
          controller.companyTasks,
        ),
        isTrue,
      );
    });
  });
}

FieldHomeController _controller(_FakeHomeRepository repo) =>
    FieldHomeController(
      repository: repo,
      clock: _TestClock(DateTime(2026, 9, 20)),
    );

void _expectNoImplementationJargon(String message, {String? reason}) {
  for (final String forbidden in <String>[
    'Repository',
    'HTTP',
    'JSON',
    'null',
    'Exception',
    'task_user',
  ]) {
    expect(message, isNot(contains(forbidden)), reason: reason);
  }
}

class _FakeHomeRepository implements FieldHomeRepository {
  List<HomeGoalSummary> goals = const <HomeGoalSummary>[];
  List<HomeTaskSummary> companyTasks = const <HomeTaskSummary>[];
  Object? goalsError;
  Object? companyTasksError;
  Completer<List<HomeGoalSummary>>? goalsGate;
  Completer<List<HomeTaskSummary>>? companyTasksGate;
  Future<List<HomeGoalSummary>> Function()? onGoals;
  Future<List<HomeTaskSummary>> Function()? onCompanyTasks;
  int goalsCalls = 0;
  int companyTaskCalls = 0;

  Future<List<T>> _answer<T>(
    List<T> data,
    Object? error,
    Completer<List<T>>? gate,
  ) {
    if (gate != null) return gate.future;
    if (error != null) return Future<List<T>>.error(error);
    return Future<List<T>>.value(data);
  }

  @override
  Future<List<HomeGoalSummary>> loadCompanyGoals() {
    goalsCalls++;
    final handler = onGoals;
    if (handler != null) return handler();
    return _answer<HomeGoalSummary>(goals, goalsError, goalsGate);
  }

  @override
  Future<List<HomeTaskSummary>> loadCompanyTopTasks() {
    companyTaskCalls++;
    final handler = onCompanyTasks;
    if (handler != null) return handler();
    return _answer<HomeTaskSummary>(
      companyTasks,
      companyTasksError,
      companyTasksGate,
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
}) => HomeTaskSummary(
  id: id,
  title: '任务 $id',
  status: status,
  dueAt: dueAt ?? DateTime(2026, 9, 22),
);

class _TestClock extends FieldHomeClock {
  _TestClock(this._current);

  DateTime _current;

  void advance(Duration duration) => _current = _current.add(duration);

  @override
  DateTime now() => _current;
}
