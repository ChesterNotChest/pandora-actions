import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/admin/features/goal_archive/goal_archive_controller.dart';
import 'package:pandora_actions/admin/features/goal_archive/goal_archive_models.dart';
import 'package:pandora_actions/admin/features/goal_archive/goal_archive_repository.dart';

import 'goal_archive_test_doubles.dart';

/// 抛异常的适配器（可选风格）：验证控制器把异常映射为可识别的失败分类。
class _ThrowingRepository implements GoalArchiveRepository {
  const _ThrowingRepository(this.error);

  final Object error;

  @override
  Future<GoalArchiveReadResult> readArchivedGoals(
    GoalArchiveQuery query,
  ) async {
    throw error;
  }
}

void main() {
  group('归档页状态机：只归档、空、失败、权限', () {
    test('首屏只呈现已归档目标：进行中目标被排除，查询状态恒为已归档', () async {
      final ScriptedGoalArchiveRepository repo = ScriptedGoalArchiveRepository(
        <GoalArchiveReadResult>[
          readPage(
            <GoalSummary>[
              archivedGoal('g-1', text: '归档原文一'),
              ongoingGoal('g-2', text: '进行中原文'),
              archivedGoal('g-3', text: '归档原文三'),
            ],
            hasMore: false,
            total: 2,
          ),
        ],
      );
      final GoalArchiveController controller = GoalArchiveController(
        repository: repo,
      );
      await controller.loadInitial();

      expect(controller.phase, GoalArchivePhase.ready);
      expect(controller.items.map((GoalSummary goal) => goal.goalId), <String>[
        'g-1',
        'g-3',
      ]);
      expect(
        controller.items.every((GoalSummary goal) => goal.isArchived),
        isTrue,
      );
      expect(controller.total, 2);
      expect(controller.loadedPages, 1);
      expect(controller.hasMore, isFalse);
      expect(repo.callCount, 1);
      expect(GoalArchiveQuery.status, GoalLifecycle.archived);
      expect(repo.lastQuery.offset, 0);
      expect(repo.lastQuery.limit, 20);
      controller.dispose();
    });

    test('成功的空集合是空态，不是失败，也不回落到进行中数据', () async {
      final ScriptedGoalArchiveRepository repo = ScriptedGoalArchiveRepository(
        <GoalArchiveReadResult>[
          readPage(const <GoalSummary>[], hasMore: false, total: 0),
        ],
      );
      final GoalArchiveController controller = GoalArchiveController(
        repository: repo,
      );
      await controller.loadInitial();

      expect(controller.phase, GoalArchivePhase.empty);
      expect(controller.items, isEmpty);
      expect(controller.failure, isNull);
      expect(controller.hasMore, isFalse);
      controller.dispose();
    });

    test('默认未连接数据源：显式失败，不用空结果冒充成功', () async {
      final GoalArchiveController controller = GoalArchiveController(
        repository: const UnavailableGoalArchiveRepository(),
      );
      await controller.loadInitial();

      expect(controller.phase, GoalArchivePhase.failed);
      expect(controller.phase, isNot(GoalArchivePhase.empty));
      expect(
        controller.failure?.kind,
        GoalArchiveFailureKind.backendUnavailable,
      );
      expect(
        controller.failure?.description,
        UnavailableGoalArchiveRepository.unavailableMessage,
      );
      expect(controller.items, isEmpty);
      controller.dispose();
    });

    test('权限拒绝与准入拒绝是两种可区分的失败，都不返回数据', () async {
      final GoalArchiveController viewDenied = GoalArchiveController(
        repository: ScriptedGoalArchiveRepository(<GoalArchiveReadResult>[
          readFailure(
            GoalArchiveFailureKind.goalViewDenied,
            message: '目标查看准则拒绝',
          ),
        ]),
      );
      await viewDenied.loadInitial();
      expect(viewDenied.phase, GoalArchivePhase.denied);
      expect(viewDenied.failure?.kind, GoalArchiveFailureKind.goalViewDenied);
      expect(viewDenied.items, isEmpty);

      final GoalArchiveController admissionDenied = GoalArchiveController(
        repository: ScriptedGoalArchiveRepository(<GoalArchiveReadResult>[
          readFailure(
            GoalArchiveFailureKind.adminAdmissionDenied,
            message: '管理端准入拒绝',
          ),
        ]),
      );
      await admissionDenied.loadInitial();
      expect(admissionDenied.phase, GoalArchivePhase.denied);
      expect(
        admissionDenied.failure?.kind,
        GoalArchiveFailureKind.adminAdmissionDenied,
      );
      expect(admissionDenied.failure?.kind, isNot(viewDenied.failure?.kind));

      viewDenied.dispose();
      admissionDenied.dispose();
    });

    test('未认证属于可识别的拒绝；普通网络失败不属于权限拒绝', () async {
      final GoalArchiveController unauthenticated = GoalArchiveController(
        repository: ScriptedGoalArchiveRepository(<GoalArchiveReadResult>[
          readFailure(GoalArchiveFailureKind.unauthenticated),
        ]),
      );
      await unauthenticated.loadInitial();
      expect(unauthenticated.phase, GoalArchivePhase.denied);

      final GoalArchiveController network = GoalArchiveController(
        repository: ScriptedGoalArchiveRepository(<GoalArchiveReadResult>[
          readFailure(GoalArchiveFailureKind.network, message: '网络不可达'),
        ]),
      );
      await network.loadInitial();
      expect(network.phase, GoalArchivePhase.failed);
      expect(network.failure?.description, '网络不可达');

      unauthenticated.dispose();
      network.dispose();
    });

    test('适配器抛出的失败按分类映射；未预期异常不泄露内部文本', () async {
      final GoalArchiveController timeout = GoalArchiveController(
        repository: const _ThrowingRepository(
          GoalArchiveException(GoalArchiveFailureKind.timeout, message: '读取超时'),
        ),
      );
      await timeout.loadInitial();
      expect(timeout.phase, GoalArchivePhase.failed);
      expect(timeout.failure?.kind, GoalArchiveFailureKind.timeout);
      expect(timeout.failure?.description, '读取超时');

      final GoalArchiveController boom = GoalArchiveController(
        repository: _ThrowingRepository(StateError('boom-internal-detail')),
      );
      await boom.loadInitial();
      expect(boom.phase, GoalArchivePhase.failed);
      expect(boom.failure?.kind, GoalArchiveFailureKind.unknown);
      expect(
        boom.failure?.description,
        isNot(contains('boom-internal-detail')),
      );

      timeout.dispose();
      boom.dispose();
    });

    test('整页失败后可重试成功', () async {
      final ScriptedGoalArchiveRepository repo = ScriptedGoalArchiveRepository(
        <GoalArchiveReadResult>[
          readFailure(GoalArchiveFailureKind.network, message: '网络不可达'),
          readPage(
            <GoalSummary>[archivedGoal('g-1')],
            hasMore: false,
            total: 1,
          ),
        ],
      );
      final GoalArchiveController controller = GoalArchiveController(
        repository: repo,
      );
      await controller.loadInitial();
      expect(controller.phase, GoalArchivePhase.failed);

      await controller.retry();
      expect(controller.phase, GoalArchivePhase.ready);
      expect(controller.items.length, 1);
      expect(controller.failure, isNull);
      controller.dispose();
    });
  });

  group('分页：末页判据、去重与追加失败', () {
    test('末页判据来自服务端：hasMore=false 后不再请求', () async {
      final ScriptedGoalArchiveRepository repo = ScriptedGoalArchiveRepository(
        <GoalArchiveReadResult>[
          readPage(
            List<GoalSummary>.generate(20, (int i) => archivedGoal('p1-$i')),
            hasMore: true,
            total: 22,
          ),
          readPage(
            <GoalSummary>[archivedGoal('p2-0'), archivedGoal('p2-1')],
            hasMore: false,
            total: 22,
          ),
        ],
      );
      final GoalArchiveController controller = GoalArchiveController(
        repository: repo,
      );
      await controller.loadInitial();
      expect(controller.items.length, 20);
      expect(controller.hasMore, isTrue);

      await controller.loadMore();
      expect(repo.callCount, 2);
      expect(repo.lastQuery.offset, 20);
      expect(controller.items.length, 22);
      expect(controller.loadedPages, 2);
      expect(controller.hasMore, isFalse);

      await controller.loadMore();
      expect(repo.callCount, 2, reason: '已到末尾不应再请求');
      controller.dispose();
    });

    test('一页只有一条但服务端说还有更多：继续按需请求，不按条数判末页', () async {
      final ScriptedGoalArchiveRepository repo = ScriptedGoalArchiveRepository(
        <GoalArchiveReadResult>[
          readPage(<GoalSummary>[archivedGoal('a')], hasMore: true, total: 2),
          readPage(<GoalSummary>[archivedGoal('b')], hasMore: false, total: 2),
        ],
      );
      final GoalArchiveController controller = GoalArchiveController(
        repository: repo,
      );
      await controller.loadInitial();
      expect(controller.hasMore, isTrue);

      await controller.loadMore();
      expect(repo.callCount, 2);
      expect(controller.items.map((GoalSummary goal) => goal.goalId), <String>[
        'a',
        'b',
      ]);
      expect(controller.hasMore, isFalse);
      controller.dispose();
    });

    test('跨页去重；offset 按服务端已消费条数推进（含被本地过滤的进行中目标）', () async {
      final ScriptedGoalArchiveRepository repo = ScriptedGoalArchiveRepository(
        <GoalArchiveReadResult>[
          readPage(
            <GoalSummary>[
              archivedGoal('g-1'),
              ongoingGoal('g-2'),
              archivedGoal('g-3'),
            ],
            hasMore: true,
            total: 4,
          ),
          readPage(
            <GoalSummary>[archivedGoal('g-1'), archivedGoal('g-4')],
            hasMore: false,
            total: 4,
          ),
        ],
      );
      final GoalArchiveController controller = GoalArchiveController(
        repository: repo,
      );
      await controller.loadInitial();
      expect(controller.items.map((GoalSummary goal) => goal.goalId), <String>[
        'g-1',
        'g-3',
      ]);

      await controller.loadMore();
      expect(repo.lastQuery.offset, 3, reason: '按服务端返回条数推进，不受本地过滤影响');
      expect(controller.items.map((GoalSummary goal) => goal.goalId), <String>[
        'g-1',
        'g-3',
        'g-4',
      ]);
      controller.dispose();
    });

    test('追加失败：保留已加载内容、不显示为已到末尾、可重试续取', () async {
      final ScriptedGoalArchiveRepository repo = ScriptedGoalArchiveRepository(
        <GoalArchiveReadResult>[
          readPage(
            List<GoalSummary>.generate(20, (int i) => archivedGoal('p1-$i')),
            hasMore: true,
            total: 21,
          ),
          readFailure(GoalArchiveFailureKind.network, message: '网络不可达'),
          readPage(
            <GoalSummary>[archivedGoal('p2-0')],
            hasMore: false,
            total: 21,
          ),
        ],
      );
      final GoalArchiveController controller = GoalArchiveController(
        repository: repo,
      );
      await controller.loadInitial();
      await controller.loadMore();

      expect(controller.items.length, 20);
      expect(controller.loadMoreFailure?.kind, GoalArchiveFailureKind.network);
      expect(controller.hasMore, isTrue, reason: '追加失败不得显示为已到末尾');
      expect(controller.phase, GoalArchivePhase.ready);

      controller.onViewportChanged(
        scrollOffset: 100000,
        viewportExtent: 600,
        loadedExtent: 2000,
      );
      await settleMicrotasks();
      expect(repo.callCount, 2, reason: '追加失败后不自动叠加请求，须显式重试');

      await controller.retry();
      expect(repo.callCount, 3);
      expect(controller.items.length, 21);
      expect(controller.loadMoreFailure, isNull);
      expect(controller.hasMore, isFalse);
      controller.dispose();
    });

    test('服务端返回空页却仍标记还有更多：停止自动续取，且不谎报末页', () async {
      final ScriptedGoalArchiveRepository repo = ScriptedGoalArchiveRepository(
        <GoalArchiveReadResult>[
          readPage(<GoalSummary>[archivedGoal('g-1')], hasMore: true, total: 5),
          readPage(const <GoalSummary>[], hasMore: true, total: 5),
        ],
      );
      final GoalArchiveController controller = GoalArchiveController(
        repository: repo,
      );
      await controller.loadInitial();
      await controller.loadMore();

      expect(controller.items.length, 1);
      expect(controller.hasMore, isTrue, reason: '服务端仍说还有更多，不以条数改写为末页');

      controller.onViewportChanged(
        scrollOffset: 100000,
        viewportExtent: 600,
        loadedExtent: 2000,
      );
      await settleMicrotasks();
      expect(repo.callCount, 2, reason: '不发起无进展的重复请求');
      controller.dispose();
    });

    test('视口接近已加载末尾才请求下一页', () async {
      final ScriptedGoalArchiveRepository repo = ScriptedGoalArchiveRepository(
        <GoalArchiveReadResult>[
          readPage(
            List<GoalSummary>.generate(20, (int i) => archivedGoal('p1-$i')),
            hasMore: true,
            total: 40,
          ),
          readPage(
            List<GoalSummary>.generate(20, (int i) => archivedGoal('p2-$i')),
            hasMore: false,
            total: 40,
          ),
        ],
      );
      final GoalArchiveController controller = GoalArchiveController(
        repository: repo,
        pageSize: 20,
        prefetchDistance: 400,
      );
      await controller.loadInitial();

      controller.onViewportChanged(
        scrollOffset: 900,
        viewportExtent: 600,
        loadedExtent: 2000,
      );
      await settleMicrotasks();
      expect(repo.callCount, 1, reason: '距末尾 500 > 400：不预取');

      controller.onViewportChanged(
        scrollOffset: 1100,
        viewportExtent: 600,
        loadedExtent: 2000,
      );
      await settleMicrotasks();
      expect(repo.callCount, 2, reason: '距末尾 300 ≤ 400：请求下一页');
      expect(controller.items.length, 40);
      controller.dispose();
    });
  });

  group('刷新、可见性与过期响应', () {
    test('刷新：首批重建并作废旧轮次后续页，不混合新旧分页', () async {
      final ScriptedGoalArchiveRepository repo = ScriptedGoalArchiveRepository(
        <GoalArchiveReadResult>[
          readPage(
            <GoalSummary>[archivedGoal('old-1'), archivedGoal('old-2')],
            hasMore: true,
            total: 3,
          ),
          readPage(
            <GoalSummary>[archivedGoal('new-1')],
            hasMore: false,
            total: 1,
          ),
        ],
      );
      final GoalArchiveController controller = GoalArchiveController(
        repository: repo,
      );
      await controller.loadInitial();
      await controller.refresh();

      expect(repo.lastQuery.offset, 0);
      expect(controller.items.map((GoalSummary goal) => goal.goalId), <String>[
        'new-1',
      ]);
      expect(controller.loadedPages, 1);
      expect(controller.hasMore, isFalse);
      expect(controller.isRefreshing, isFalse);
      controller.dispose();
    });

    test('刷新失败：不展示上一次归档结果（清空 + 失败态），成功刷新后恢复', () async {
      final ScriptedGoalArchiveRepository
      repo = ScriptedGoalArchiveRepository(<GoalArchiveReadResult>[
        readPage(<GoalSummary>[archivedGoal('g-1')], hasMore: false, total: 1),
        readFailure(GoalArchiveFailureKind.server, message: '服务端返回失败'),
        readPage(<GoalSummary>[archivedGoal('g-9')], hasMore: false, total: 1),
      ]);
      final GoalArchiveController controller = GoalArchiveController(
        repository: repo,
      );
      await controller.loadInitial();
      expect(controller.items.map((GoalSummary goal) => goal.goalId), <String>[
        'g-1',
      ]);
      expect(controller.total, 1);

      await controller.refresh();

      // 本页规格：查询失败 SHALL NOT 显示过期或虚构的归档数据 —— 旧行与旧计数都不得留下。
      expect(controller.items, isEmpty, reason: '刷新失败后不展示上一次归档结果');
      expect(controller.total, isNull, reason: '失败不保留旧计数');
      expect(controller.hasMore, isFalse);
      expect(controller.loadedPages, 0);
      // 也 SHALL NOT 冒充空态：空态只在成功且确无归档目标时出现。
      expect(controller.phase, GoalArchivePhase.failed);
      expect(controller.phase, isNot(GoalArchivePhase.empty));
      expect(controller.failure?.kind, GoalArchiveFailureKind.server);
      expect(controller.failure?.description, '服务端返回失败');
      expect(controller.isRefreshing, isFalse);

      // 恢复读取入口：刷新/重试都可重新查询并恢复内容。
      await controller.refresh();
      expect(controller.items.map((GoalSummary goal) => goal.goalId), <String>[
        'g-9',
      ]);
      expect(controller.phase, GoalArchivePhase.ready);
      expect(controller.failure, isNull);
      controller.dispose();
    });

    test('刷新失败后重试：重新查询成功即恢复内容', () async {
      final ScriptedGoalArchiveRepository
      repo = ScriptedGoalArchiveRepository(<GoalArchiveReadResult>[
        readPage(<GoalSummary>[archivedGoal('g-1')], hasMore: false, total: 1),
        readFailure(GoalArchiveFailureKind.network, message: '网络不可达'),
        readPage(<GoalSummary>[archivedGoal('g-2')], hasMore: false, total: 1),
      ]);
      final GoalArchiveController controller = GoalArchiveController(
        repository: repo,
      );
      await controller.loadInitial();
      await controller.refresh();
      expect(controller.items, isEmpty);
      expect(controller.phase, GoalArchivePhase.failed);

      await controller.retry();
      expect(repo.callCount, 3);
      expect(controller.items.map((GoalSummary goal) => goal.goalId), <String>[
        'g-2',
      ]);
      expect(controller.phase, GoalArchivePhase.ready);
      expect(controller.failure, isNull);
      controller.dispose();
    });

    test('页面不可见时不请求；恢复可见后读取并如实结束加载态', () async {
      final PendingGoalArchiveRepository repo = PendingGoalArchiveRepository();
      final GoalArchiveController controller = GoalArchiveController(
        repository: repo,
      );

      controller.setVisible(false);
      await controller.loadInitial();
      expect(repo.callCount, 0);
      expect(controller.phase, GoalArchivePhase.idle);
      expect(controller.isVisible, isFalse);

      controller.setVisible(true);
      await settleMicrotasks();
      expect(repo.callCount, 1);
      expect(controller.phase, GoalArchivePhase.loading);

      repo.completeAt(
        0,
        readPage(<GoalSummary>[archivedGoal('g-1')], hasMore: false, total: 1),
      );
      await settleMicrotasks();
      expect(controller.phase, GoalArchivePhase.ready);
      expect(controller.items.length, 1);
      controller.dispose();
    });

    test('离开可见范围会作废在途结果：迟到响应不回写', () async {
      final PendingGoalArchiveRepository repo = PendingGoalArchiveRepository();
      final GoalArchiveController controller = GoalArchiveController(
        repository: repo,
      );

      final Future<void> first = controller.loadInitial();
      await settleMicrotasks();
      expect(repo.callCount, 1);

      controller.setVisible(false);
      expect(controller.phase, GoalArchivePhase.idle);

      controller.setVisible(true);
      await settleMicrotasks();
      expect(repo.callCount, 2);

      repo.completeAt(
        0,
        readPage(<GoalSummary>[archivedGoal('stale')], hasMore: false),
      );
      await settleMicrotasks();
      expect(controller.items, isEmpty, reason: '被作废轮次的响应不得回写');
      expect(controller.phase, isNot(GoalArchivePhase.ready));

      repo.completeAt(
        1,
        readPage(<GoalSummary>[archivedGoal('fresh')], hasMore: false),
      );
      await settleMicrotasks();
      expect(controller.items.map((GoalSummary goal) => goal.goalId), <String>[
        'fresh',
      ]);
      expect(controller.phase, GoalArchivePhase.ready);

      await first;
      controller.dispose();
    });

    test('首屏在途时触发刷新：合并为同一次读取，不叠加并发请求', () async {
      final PendingGoalArchiveRepository repo = PendingGoalArchiveRepository();
      final GoalArchiveController controller = GoalArchiveController(
        repository: repo,
      );

      unawaited(controller.loadInitial());
      await settleMicrotasks();
      unawaited(controller.refresh());
      await settleMicrotasks();
      expect(repo.callCount, 1, reason: '同一查询不叠加并发请求');

      repo.completeAt(
        0,
        readPage(<GoalSummary>[archivedGoal('g-1')], hasMore: false, total: 1),
      );
      await settleMicrotasks();
      expect(controller.items.length, 1);
      expect(controller.isRefreshing, isFalse);
      expect(controller.phase, GoalArchivePhase.ready);
      controller.dispose();
    });

    test('切回续上：已加载时不重复请求同一页', () async {
      final ScriptedGoalArchiveRepository repo = ScriptedGoalArchiveRepository(
        <GoalArchiveReadResult>[
          readPage(
            <GoalSummary>[archivedGoal('g-1')],
            hasMore: false,
            total: 1,
          ),
        ],
      );
      final GoalArchiveController controller = GoalArchiveController(
        repository: repo,
      );
      await controller.loadInitial();
      await controller.loadInitial();
      expect(repo.callCount, 1);
      expect(controller.items.length, 1);
      controller.dispose();
    });

    test('dispose 后迟到响应不回写、不再通知', () async {
      final PendingGoalArchiveRepository repo = PendingGoalArchiveRepository();
      final GoalArchiveController controller = GoalArchiveController(
        repository: repo,
      );
      int notifications = 0;
      controller.addListener(() => notifications += 1);

      unawaited(controller.loadInitial());
      await settleMicrotasks();
      final int beforeDispose = notifications;
      expect(beforeDispose, greaterThan(0));

      controller.dispose();
      repo.completeAt(
        0,
        readPage(<GoalSummary>[archivedGoal('late')], hasMore: false),
      );
      await settleMicrotasks();

      expect(notifications, beforeDispose);
      expect(controller.items, isEmpty);
    });
  });
}
