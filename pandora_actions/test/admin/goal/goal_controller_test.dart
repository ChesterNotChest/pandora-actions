import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/admin/features/goal/goal_controller.dart';
import 'package:pandora_actions/admin/features/goal/goal_models.dart';
import 'package:pandora_actions/admin/features/goal/goal_repository.dart';

import 'fake_goal_repository.dart';

List<String> _ids(List<AdminGoal> goals) =>
    goals.map((AdminGoal goal) => goal.id).toList(growable: false);

/// 记录目标池重读的分页窗口，并可模拟空结果或第二批失败。
class _GoalReconcileRepository extends FakeAdminGoalRepository {
  _GoalReconcileRepository({super.ongoing});

  final List<int> reconcileLimits = <int>[];
  final List<int> reconcileOffsets = <int>[];
  bool recordReconcileReads = false;
  bool returnEmptyOnReconcile = false;
  int? failReconcileReadAt;

  int _reconcileReads = 0;

  @override
  Future<GoalPage> listOngoingGoals({int offset = 0, int limit = 20}) async {
    if (recordReconcileReads) {
      _reconcileReads += 1;
      reconcileLimits.add(limit);
      reconcileOffsets.add(offset);
      if (failReconcileReadAt == _reconcileReads) {
        throw const GoalFailure(GoalFailureKind.network, '第二批复读失败');
      }
      if (returnEmptyOnReconcile) {
        return const GoalPage(items: <AdminGoal>[], hasMore: false, total: 0);
      }
    }
    return super.listOngoingGoals(offset: offset, limit: limit);
  }
}

void main() {
  group('两栏读取状态', () {
    test('未接入数据源：两栏各自报失败，且不呈现任何假数据', () async {
      final AdminGoalController controller = AdminGoalController(
        repository: const UnavailableAdminGoalRepository(),
      );
      addTearDown(controller.dispose);

      await controller.load();

      expect(controller.poolPhase, GoalListPhase.failed);
      expect(controller.configPhase, GoalListPhase.failed);
      expect(controller.poolFailure?.isUnavailable, isTrue);
      expect(controller.configFailure?.isUnavailable, isTrue);
      expect(controller.poolGoals, isEmpty);
      expect(controller.configDraftGoals, isEmpty);
      expect(controller.accessResolved, isFalse);
      expect(controller.canEdit, isFalse);
      expect(controller.canConfigure, isFalse);
    });

    test('一栏失败不替代另一栏：配置读取失败时目标池仍可用', () async {
      final FakeAdminGoalRepository repository =
          FakeAdminGoalRepository(ongoing: <AdminGoal>[fakeGoal('g1')])
            ..configReadFailure = const GoalFailure(
              GoalFailureKind.unexpected,
              '配置读取失败',
            );
      final AdminGoalController controller = AdminGoalController(
        repository: repository,
      );
      addTearDown(controller.dispose);

      await controller.load();

      expect(controller.poolPhase, GoalListPhase.ready);
      expect(_ids(controller.poolGoals), <String>['g1']);
      expect(controller.configPhase, GoalListPhase.failed);
      expect(controller.configFailure?.message, '配置读取失败');
    });

    test('一栏为空是成功的空，不是失败', () async {
      final FakeAdminGoalRepository repository = FakeAdminGoalRepository();
      final AdminGoalController controller = AdminGoalController(
        repository: repository,
      );
      addTearDown(controller.dispose);

      await controller.load();

      expect(controller.poolPhase, GoalListPhase.ready);
      expect(controller.poolIsEmpty, isTrue);
      expect(controller.poolFailure, isNull);
      expect(controller.configPhase, GoalListPhase.ready);
      expect(controller.configDraftGoals, isEmpty);
      expect(controller.configFailure, isNull);
    });

    test('无查看权限时两栏都进入权限态，且不发出数据请求', () async {
      final FakeAdminGoalRepository repository = FakeAdminGoalRepository(
        access: const AdminGoalAccess(
          role: AdminGoalRole.employee,
          canView: false,
          canEdit: false,
        ),
        ongoing: <AdminGoal>[fakeGoal('g1')],
      );
      final AdminGoalController controller = AdminGoalController(
        repository: repository,
      );
      addTearDown(controller.dispose);

      await controller.load();

      expect(controller.poolPhase, GoalListPhase.denied);
      expect(controller.configPhase, GoalListPhase.denied);
      expect(repository.ongoingCalls, 0);
      expect(repository.configReadCalls, 0);
    });

    test('目标池不呈现已归档目标（即使上游混入）', () async {
      final FakeAdminGoalRepository repository = FakeAdminGoalRepository(
        ongoing: <AdminGoal>[
          fakeGoal('g1'),
          fakeGoal('g2', status: GoalStatus.archived),
        ],
      );
      final AdminGoalController controller = AdminGoalController(
        repository: repository,
      );
      addTearDown(controller.dispose);

      await controller.load();

      expect(_ids(controller.poolGoals), <String>['g1']);
    });

    test('首屏只读一次，重复调用不叠加请求', () async {
      final FakeAdminGoalRepository repository = FakeAdminGoalRepository(
        ongoing: <AdminGoal>[fakeGoal('g1')],
      );
      final AdminGoalController controller = AdminGoalController(
        repository: repository,
      );
      addTearDown(controller.dispose);

      await controller.load();
      final int calls = repository.ongoingCalls;
      await controller.load();

      expect(repository.ongoingCalls, calls);
    });
  });

  group('展示配置：选取与排序', () {
    test('显式选取去重且同一目标只出现一次', () async {
      final FakeAdminGoalRepository repository = FakeAdminGoalRepository(
        ongoing: <AdminGoal>[fakeGoal('g1'), fakeGoal('g2'), fakeGoal('g3')],
      );
      final AdminGoalController controller = AdminGoalController(
        repository: repository,
      );
      addTearDown(controller.dispose);
      await controller.load();

      expect(
        controller.applyConfigSelection(<String>['g2', 'g1', 'g2']),
        isTrue,
      );
      expect(controller.configDraftIds, <String>['g2', 'g1']);
      expect(controller.configDirty, isTrue);
      expect(_ids(controller.configDraftGoals), <String>['g2', 'g1']);
    });

    test('超过十条不被接受，名单保持不变', () async {
      final FakeAdminGoalRepository repository = FakeAdminGoalRepository(
        ongoing: List<AdminGoal>.generate(12, (int i) => fakeGoal('g${i + 1}')),
      );
      final AdminGoalController controller = AdminGoalController(
        repository: repository,
      );
      addTearDown(controller.dispose);
      await controller.load();

      expect(controller.applyConfigSelection(<String>['g1', 'g2']), isTrue);
      final bool accepted = controller.applyConfigSelection(
        List<String>.generate(11, (int i) => 'g${i + 1}'),
      );

      expect(accepted, isFalse);
      expect(controller.configEditFailure?.message, contains('十条'));
      expect(controller.configDraftIds, <String>['g1', 'g2']);
    });

    test('只能选取进行中的目标', () async {
      final FakeAdminGoalRepository repository = FakeAdminGoalRepository(
        ongoing: <AdminGoal>[fakeGoal('g1')],
        archived: <AdminGoal>[fakeGoal('a1', status: GoalStatus.archived)],
      );
      final AdminGoalController controller = AdminGoalController(
        repository: repository,
      );
      addTearDown(controller.dispose);
      await controller.load();

      expect(controller.applyConfigSelection(<String>['a1']), isFalse);
      expect(controller.configEditFailure?.message, contains('进行中'));
      expect(controller.configDraftIds, isEmpty);
    });

    test('已达十条时不再接受新增并给出原因', () async {
      final FakeAdminGoalRepository repository = FakeAdminGoalRepository(
        ongoing: List<AdminGoal>.generate(11, (int i) => fakeGoal('g${i + 1}')),
      );
      final AdminGoalController controller = AdminGoalController(
        repository: repository,
      );
      addTearDown(controller.dispose);
      await controller.load();

      expect(
        controller.applyConfigSelection(
          List<String>.generate(10, (int i) => 'g${i + 1}'),
        ),
        isTrue,
      );
      expect(controller.configSlots, 0);
      expect(controller.canAddMoreToConfig, isFalse);
      expect(controller.addToConfig('g11'), isFalse);
      expect(controller.configEditFailure?.message, contains('最多十条'));
      expect(controller.configDraftIds, hasLength(10));
    });

    test('拖动与键盘重排只改草稿顺序', () async {
      final FakeAdminGoalRepository repository = FakeAdminGoalRepository(
        ongoing: <AdminGoal>[fakeGoal('g1'), fakeGoal('g2'), fakeGoal('g3')],
        configIds: <String>['g1', 'g2', 'g3'],
      );
      final AdminGoalController controller = AdminGoalController(
        repository: repository,
      );
      addTearDown(controller.dispose);
      await controller.load();

      expect(controller.moveConfigEntry(2, 0), isTrue);
      expect(controller.configDraftIds, <String>['g3', 'g1', 'g2']);
      expect(controller.moveConfigEntryBy(0, 1), isTrue);
      expect(controller.configDraftIds, <String>['g1', 'g3', 'g2']);
      expect(controller.moveConfigEntry(0, 9), isFalse);
      expect(controller.configDraftIds, <String>['g1', 'g3', 'g2']);
      expect(repository.saveConfigCalls, 0);
    });
  });

  group('展示配置：保存与草稿', () {
    test('保存成功以保存结果收敛，草稿不再脏', () async {
      final FakeAdminGoalRepository repository = FakeAdminGoalRepository(
        ongoing: <AdminGoal>[fakeGoal('g1'), fakeGoal('g2')],
        configIds: <String>['g1', 'g2'],
      );
      final AdminGoalController controller = AdminGoalController(
        repository: repository,
      );
      addTearDown(controller.dispose);
      await controller.load();

      controller.moveConfigEntry(0, 1);
      expect(controller.configDirty, isTrue);
      expect(await controller.saveConfig(), isTrue);

      expect(repository.lastSavedConfigIds, <String>['g2', 'g1']);
      expect(controller.configDirty, isFalse);
      expect(controller.configDraftIds, <String>['g2', 'g1']);
      expect(controller.configWriteFailure, isNull);
    });

    test('无修改时不重复提交', () async {
      final FakeAdminGoalRepository repository = FakeAdminGoalRepository(
        ongoing: <AdminGoal>[fakeGoal('g1')],
        configIds: <String>['g1'],
      );
      final AdminGoalController controller = AdminGoalController(
        repository: repository,
      );
      addTearDown(controller.dispose);
      await controller.load();

      expect(await controller.saveConfig(), isTrue);
      expect(repository.saveConfigCalls, 0);
    });

    test('保存失败保留修改并明确提示未保存', () async {
      final FakeAdminGoalRepository repository =
          FakeAdminGoalRepository(
              ongoing: <AdminGoal>[fakeGoal('g1'), fakeGoal('g2')],
              configIds: <String>['g1', 'g2'],
            )
            ..saveFailure = const BackendUnavailableException(
              BackendUnavailableException.writeMessage,
            );
      final AdminGoalController controller = AdminGoalController(
        repository: repository,
      );
      addTearDown(controller.dispose);
      await controller.load();

      controller.removeFromConfig('g1');
      final bool saved = await controller.saveConfig();

      expect(saved, isFalse);
      expect(controller.configDirty, isTrue);
      expect(controller.configDraftIds, <String>['g2']);
      expect(
        controller.configWriteFailure?.message,
        BackendUnavailableException.writeMessage,
      );
    });

    test('撤销修改回到已保存顺序', () async {
      final FakeAdminGoalRepository repository = FakeAdminGoalRepository(
        ongoing: <AdminGoal>[fakeGoal('g1'), fakeGoal('g2')],
        configIds: <String>['g1', 'g2'],
      );
      final AdminGoalController controller = AdminGoalController(
        repository: repository,
      );
      addTearDown(controller.dispose);
      await controller.load();

      controller.moveConfigEntry(0, 1);
      expect(controller.configDirty, isTrue);
      controller.revertConfigDraft();

      expect(controller.configDirty, isFalse);
      expect(controller.configDraftIds, <String>['g1', 'g2']);
    });

    test('刷新不覆盖未保存草稿，并如实提示配置已在别处更新', () async {
      final FakeAdminGoalRepository repository = FakeAdminGoalRepository(
        ongoing: <AdminGoal>[fakeGoal('g1'), fakeGoal('g2'), fakeGoal('g3')],
        configIds: <String>['g1', 'g2'],
      );
      final AdminGoalController controller = AdminGoalController(
        repository: repository,
      );
      addTearDown(controller.dispose);
      await controller.load();

      controller.removeFromConfig('g1');
      repository.setServerConfig(<String>['g2', 'g3']);
      await controller.refreshConfig();

      expect(controller.configDraftIds, <String>['g2']);
      expect(controller.configSavedIds, <String>['g2', 'g3']);
      expect(controller.configDirty, isTrue);
      expect(controller.configWriteFailure?.kind, GoalFailureKind.conflict);
      expect(controller.configWriteFailure?.message, contains('未保存修改已保留'));
    });

    test('版本冲突后重新读取配置可恢复，草稿保留且再次保存成功', () async {
      final FakeAdminGoalRepository repository = FakeAdminGoalRepository(
        ongoing: <AdminGoal>[fakeGoal('g1'), fakeGoal('g2'), fakeGoal('g3')],
        configIds: <String>['g1', 'g2'],
      );
      final AdminGoalController controller = AdminGoalController(
        repository: repository,
      );
      addTearDown(controller.dispose);
      await controller.load();

      controller.removeFromConfig('g1');
      repository.saveFailure = const GoalFailure(
        GoalFailureKind.conflict,
        '配置已在别处更新',
      );

      expect(await controller.saveConfig(), isFalse);
      expect(controller.configDirty, isTrue);
      expect(controller.configRecoveryNeeded, isTrue);
      expect(controller.configDraftIds, <String>['g2']);

      repository.saveFailure = null;
      repository.setServerConfig(<String>['g2', 'g3']);
      await controller.refreshConfig();

      expect(controller.configRecoveryNeeded, isFalse);
      expect(controller.configDirty, isTrue);
      expect(controller.configDraftIds, <String>['g2']);
      expect(controller.configSavedIds, <String>['g2', 'g3']);

      expect(await controller.saveConfig(), isTrue);
      expect(repository.lastSavedConfigIds, <String>['g2']);
      expect(controller.configDirty, isFalse);
      expect(controller.configWriteFailure, isNull);
    });

    test('保存期间不允许再改草稿，成功后不会吞掉后续修改', () async {
      final FakeAdminGoalRepository repository = FakeAdminGoalRepository(
        ongoing: <AdminGoal>[fakeGoal('g1'), fakeGoal('g2')],
        configIds: <String>['g1', 'g2'],
      );
      final AdminGoalController controller = AdminGoalController(
        repository: repository,
      );
      addTearDown(controller.dispose);
      await controller.load();

      controller.removeFromConfig('g1');
      final Completer<void> gate = Completer<void>();
      repository.nextSaveGate = gate;
      final Future<bool> saving = controller.saveConfig();
      await pumpEventQueue();

      expect(controller.configWriteBusy, isTrue);
      expect(controller.canMutateConfigDraft, isFalse);
      expect(controller.removeFromConfig('g2'), isFalse);
      expect(controller.configDraftIds, <String>['g2']);

      gate.complete();
      expect(await saving, isTrue);
      expect(controller.configDraftIds, <String>['g2']);
      expect(controller.configDirty, isFalse);
      expect(repository.lastSavedConfigIds, <String>['g2']);
    });

    test('刷新被写入作废时收掉刷新标记', () async {
      final FakeAdminGoalRepository repository = FakeAdminGoalRepository(
        ongoing: <AdminGoal>[fakeGoal('g1')],
        configIds: <String>['g1'],
      );
      final AdminGoalController controller = AdminGoalController(
        repository: repository,
      );
      addTearDown(controller.dispose);
      await controller.load();

      final Completer<void> gate = Completer<void>();
      repository.nextConfigReadGate = gate;
      final Future<void> refreshing = controller.refreshConfig();
      await pumpEventQueue();
      expect(controller.configRefreshing, isTrue);

      expect(await controller.archiveGoal('g1'), isTrue);
      gate.complete();
      await refreshing;
      expect(controller.configRefreshing, isFalse);
    });

    test('刷新被目标池写入作废时收掉刷新标记', () async {
      final FakeAdminGoalRepository repository = FakeAdminGoalRepository(
        ongoing: <AdminGoal>[fakeGoal('g1')],
      );
      final AdminGoalController controller = AdminGoalController(
        repository: repository,
      );
      addTearDown(controller.dispose);
      await controller.load();

      final Completer<void> gate = Completer<void>();
      repository.nextOngoingGate = gate;
      final Future<void> refreshing = controller.refreshPool();
      await pumpEventQueue();
      expect(controller.poolRefreshing, isTrue);

      expect(await controller.archiveGoal('g1'), isTrue);
      gate.complete();
      await refreshing;
      expect(controller.poolRefreshing, isFalse);
    });

    test('刷新时配置顺序未变则不制造「已在别处更新」，草稿仍保留', () async {
      final FakeAdminGoalRepository repository = FakeAdminGoalRepository(
        ongoing: <AdminGoal>[fakeGoal('g1'), fakeGoal('g2')],
        configIds: <String>['g1', 'g2'],
      );
      final AdminGoalController controller = AdminGoalController(
        repository: repository,
      );
      addTearDown(controller.dispose);
      await controller.load();

      controller.removeFromConfig('g1');
      await controller.refreshConfig();

      expect(controller.configDraftIds, <String>['g2']);
      expect(controller.configSavedIds, <String>['g1', 'g2']);
      expect(controller.configDirty, isTrue);
      expect(controller.configWriteFailure, isNull);
    });
  });

  group('归档与展示配置一致生效', () {
    test('归档把状态变更与配置变更放在同一次提交，且不自动补位', () async {
      final FakeAdminGoalRepository repository = FakeAdminGoalRepository(
        ongoing: <AdminGoal>[fakeGoal('g1'), fakeGoal('g2'), fakeGoal('g3')],
        configIds: <String>['g2', 'g1'],
      );
      final AdminGoalController controller = AdminGoalController(
        repository: repository,
      );
      addTearDown(controller.dispose);
      await controller.load();

      final bool archived = await controller.archiveGoal('g2');

      expect(archived, isTrue);
      expect(repository.archiveCalls, 1);
      expect(repository.lastArchivedGoalId, 'g2');
      // 提交的名单是「剔除被归档目标后的紧凑名单」。
      expect(repository.lastArchiveConfigIds, <String>['g1']);
      // 目标池移除该目标，其余不变。
      expect(_ids(controller.poolGoals), <String>['g1', 'g3']);
      // 展示配置同步紧凑前移，且没有自动补入其它目标。
      expect(controller.configDraftIds, <String>['g1']);
      expect(controller.configSelectedCount, 1);
      expect(controller.configDirty, isFalse);
    });

    test('归档失败时目标池与展示配置都不改变', () async {
      final FakeAdminGoalRepository repository =
          FakeAdminGoalRepository(
              ongoing: <AdminGoal>[fakeGoal('g1'), fakeGoal('g2')],
              configIds: <String>['g2', 'g1'],
            )
            ..archiveFailure = const GoalFailure(
              GoalFailureKind.conflict,
              '归档与展示配置的并发提交冲突',
            );
      final AdminGoalController controller = AdminGoalController(
        repository: repository,
      );
      addTearDown(controller.dispose);
      await controller.load();

      final bool archived = await controller.archiveGoal('g2');

      expect(archived, isFalse);
      expect(_ids(controller.poolGoals), <String>['g1', 'g2']);
      expect(controller.configDraftIds, <String>['g2', 'g1']);
      expect(controller.actionFailure?.message, contains('并发提交冲突'));
      expect(controller.actionFailureGoalId, 'g2');
      expect(controller.archiveFailure?.message, contains('并发提交冲突'));
    });

    test('归档成功与重新尝试都会清空上次的归档失败提示', () async {
      final FakeAdminGoalRepository repository =
          FakeAdminGoalRepository(
              ongoing: <AdminGoal>[fakeGoal('g1'), fakeGoal('g2')],
            )
            ..archiveFailure = const GoalFailure(
              GoalFailureKind.conflict,
              '归档与展示配置的并发提交冲突',
            );
      final AdminGoalController controller = AdminGoalController(
        repository: repository,
      );
      addTearDown(controller.dispose);
      await controller.load();

      expect(await controller.archiveGoal('g1'), isFalse);
      expect(controller.archiveFailure, isNotNull);

      repository.archiveFailure = null;
      expect(await controller.archiveGoal('g1'), isTrue);
      expect(controller.archiveFailure, isNull);
      expect(controller.actionFailure, isNull);
    });

    test('编辑失败不冒充归档失败（目标池行内不出现归档提示）', () async {
      final FakeAdminGoalRepository repository = FakeAdminGoalRepository(
        ongoing: <AdminGoal>[fakeGoal('g1')],
      )..updateFailure = const GoalFailure(GoalFailureKind.validation, '原文不合法');
      final AdminGoalController controller = AdminGoalController(
        repository: repository,
      );
      addTearDown(controller.dispose);
      await controller.load();

      expect(await controller.updateGoalText(goalId: 'g1', text: '改'), isFalse);
      expect(controller.actionFailure?.message, '原文不合法');
      expect(controller.archiveFailure, isNull);
    });

    test('未在配置中的目标归档不改动配置名单', () async {
      final FakeAdminGoalRepository repository = FakeAdminGoalRepository(
        ongoing: <AdminGoal>[fakeGoal('g1'), fakeGoal('g2')],
        configIds: <String>['g1'],
      );
      final AdminGoalController controller = AdminGoalController(
        repository: repository,
      );
      addTearDown(controller.dispose);
      await controller.load();

      expect(await controller.archiveGoal('g2'), isTrue);
      expect(repository.lastArchiveConfigIds, <String>['g1']);
      expect(controller.configDraftIds, <String>['g1']);
    });

    test('归档成功时保留未保存草稿，只移除被归档目标', () async {
      final FakeAdminGoalRepository repository = FakeAdminGoalRepository(
        ongoing: <AdminGoal>[fakeGoal('g1'), fakeGoal('g2'), fakeGoal('g3')],
        configIds: <String>['g1', 'g2', 'g3'],
      );
      final AdminGoalController controller = AdminGoalController(
        repository: repository,
      );
      addTearDown(controller.dispose);
      await controller.load();

      // 先制造一个未保存草稿：移出 g2，顺序变为 g1、g3。
      controller.removeFromConfig('g2');
      expect(controller.configDirty, isTrue);

      // 归档草稿中的 g1；服务端权威配置变为 g2、g3。
      expect(await controller.archiveGoal('g1'), isTrue);

      expect(controller.configSavedIds, <String>['g2', 'g3']);
      expect(controller.configDraftIds, <String>['g3']);
      expect(controller.configDirty, isTrue);

      expect(await controller.saveConfig(), isTrue);
      expect(repository.lastSavedConfigIds, <String>['g3']);
    });

    test('写入成功但目标池重读失败时保留已确认结果并如实提示', () async {
      final FakeAdminGoalRepository repository = FakeAdminGoalRepository(
        ongoing: <AdminGoal>[fakeGoal('g1')],
      );
      final AdminGoalController controller = AdminGoalController(
        repository: repository,
      );
      addTearDown(controller.dispose);
      await controller.load();

      repository.ongoingFailure = const GoalFailure(
        GoalFailureKind.network,
        '列表暂时不可用',
      );

      expect(await controller.createGoal('重读失败的新目标'), isTrue);
      expect(controller.actionFailure, isNull);
      expect(controller.poolReconcileFailure?.message, '列表暂时不可用');
      expect(
        controller.poolGoals.map((AdminGoal goal) => goal.text),
        contains('重读失败的新目标'),
      );
    });

    test('归档成功但目标池重读失败时展示配置仍同步移除并如实提示', () async {
      final FakeAdminGoalRepository repository = FakeAdminGoalRepository(
        ongoing: <AdminGoal>[fakeGoal('g1'), fakeGoal('g2')],
        configIds: <String>['g1', 'g2'],
      );
      final AdminGoalController controller = AdminGoalController(
        repository: repository,
      );
      addTearDown(controller.dispose);
      await controller.load();

      repository.ongoingFailure = const GoalFailure(
        GoalFailureKind.network,
        '列表暂时不可用',
      );

      expect(await controller.archiveGoal('g1'), isTrue);
      expect(_ids(controller.poolGoals), <String>['g2']);
      expect(controller.configSavedIds, <String>['g2']);
      expect(controller.archiveFailure, isNull);
      expect(controller.poolReconcileFailure?.message, '列表暂时不可用');
    });

    test('归档成功后归档页数据源包含该目标', () async {
      final FakeAdminGoalRepository repository = FakeAdminGoalRepository(
        ongoing: <AdminGoal>[fakeGoal('g1')],
      );
      final AdminGoalController controller = AdminGoalController(
        repository: repository,
      );
      addTearDown(controller.dispose);
      await controller.load();

      await controller.archiveGoal('g1');

      final GoalPage archived = await repository.listArchivedGoals();
      expect(_ids(archived.items), <String>['g1']);
      expect(archived.items.single.status, GoalStatus.archived);
    });
  });

  group('写入权限', () {
    test('部门老总不发任何写请求，本地即拒绝', () async {
      final FakeAdminGoalRepository repository = FakeAdminGoalRepository(
        access: const AdminGoalAccess(
          role: AdminGoalRole.departmentHead,
          canView: true,
          canEdit: true,
        ),
        ongoing: <AdminGoal>[fakeGoal('g1')],
        configIds: <String>['g1'],
      );
      final AdminGoalController controller = AdminGoalController(
        repository: repository,
      );
      addTearDown(controller.dispose);
      await controller.load();

      expect(controller.canEdit, isFalse);
      expect(controller.canConfigure, isFalse);
      expect(await controller.createGoal('新目标'), isFalse);
      expect(await controller.updateGoalText(goalId: 'g1', text: '改'), isFalse);
      expect(await controller.archiveGoal('g1'), isFalse);
      expect(controller.addToConfig('g1'), isFalse);
      expect(controller.removeFromConfig('g1'), isFalse);
      expect(await controller.saveConfig(), isFalse);

      expect(repository.createCalls, 0);
      expect(repository.updateCalls, 0);
      expect(repository.archiveCalls, 0);
      expect(repository.saveConfigCalls, 0);
      expect(controller.configDraftIds, <String>['g1']);
    });

    test('创始人可写', () async {
      final FakeAdminGoalRepository repository = FakeAdminGoalRepository(
        access: const AdminGoalAccess(
          role: AdminGoalRole.founder,
          canView: true,
          canEdit: true,
        ),
        ongoing: <AdminGoal>[fakeGoal('g1')],
      );
      final AdminGoalController controller = AdminGoalController(
        repository: repository,
      );
      addTearDown(controller.dispose);
      await controller.load();

      expect(controller.canEdit, isTrue);
      expect(await controller.createGoal('创始人新建'), isTrue);
    });

    test('身份未确认时不呈现写能力，也不发写请求', () async {
      final FakeAdminGoalRepository repository =
          FakeAdminGoalRepository(ongoing: <AdminGoal>[fakeGoal('g1')])
            ..accessFailure = const BackendUnavailableException(
              BackendUnavailableException.readMessage,
            );
      final AdminGoalController controller = AdminGoalController(
        repository: repository,
      );
      addTearDown(controller.dispose);
      await controller.load();

      expect(controller.accessResolved, isFalse);
      expect(controller.accessFailure?.isUnavailable, isTrue);
      expect(await controller.createGoal('新目标'), isFalse);
      expect(repository.createCalls, 0);
    });
  });

  group('表单校验与失败保留', () {
    test('空白原文被本地拒绝，不调用端口', () async {
      final FakeAdminGoalRepository repository = FakeAdminGoalRepository(
        ongoing: <AdminGoal>[fakeGoal('g1')],
      );
      final AdminGoalController controller = AdminGoalController(
        repository: repository,
      );
      addTearDown(controller.dispose);
      await controller.load();

      expect(await controller.createGoal('   '), isFalse);
      expect(repository.createCalls, 0);
      expect(controller.actionFailure?.kind, GoalFailureKind.validation);
      expect(controller.actionFailure?.message, '请输入目标原文');
    });

    test('创建成功去掉首尾空白并加入目标池', () async {
      final FakeAdminGoalRepository repository = FakeAdminGoalRepository(
        ongoing: <AdminGoal>[fakeGoal('g1')],
      );
      final AdminGoalController controller = AdminGoalController(
        repository: repository,
      );
      addTearDown(controller.dispose);
      await controller.load();

      expect(await controller.createGoal('  新目标原文  '), isTrue);
      expect(repository.lastCreatedText, '新目标原文');
      expect(controller.poolGoals.first.text, '新目标原文');
      expect(controller.actionFailure, isNull);
    });

    test('创建失败时目标池不变并保留失败文字', () async {
      final FakeAdminGoalRepository repository =
          FakeAdminGoalRepository(ongoing: <AdminGoal>[fakeGoal('g1')])
            ..createFailure = const BackendUnavailableException(
              BackendUnavailableException.writeMessage,
            );
      final AdminGoalController controller = AdminGoalController(
        repository: repository,
      );
      addTearDown(controller.dispose);
      await controller.load();

      expect(await controller.createGoal('新目标'), isFalse);
      expect(_ids(controller.poolGoals), <String>['g1']);
      expect(controller.actionFailure?.isUnavailable, isTrue);
    });

    test('编辑失败保留既有原文与顺序', () async {
      final FakeAdminGoalRepository repository = FakeAdminGoalRepository(
        ongoing: <AdminGoal>[
          fakeGoal('g1', text: '原一'),
          fakeGoal('g2', text: '原二'),
        ],
      )..updateFailure = const GoalFailure(GoalFailureKind.validation, '原文不合法');
      final AdminGoalController controller = AdminGoalController(
        repository: repository,
      );
      addTearDown(controller.dispose);
      await controller.load();

      expect(
        await controller.updateGoalText(goalId: 'g1', text: '修改后'),
        isFalse,
      );
      expect(
        controller.poolGoals.map((AdminGoal goal) => goal.text).toList(),
        <String>['原一', '原二'],
      );
      expect(controller.actionFailure?.message, '原文不合法');
    });

    test('编辑成功更新原文而标识与创建者不变', () async {
      final FakeAdminGoalRepository repository = FakeAdminGoalRepository(
        ongoing: <AdminGoal>[fakeGoal('g1', text: '原一', creatorName: '张三')],
      );
      final AdminGoalController controller = AdminGoalController(
        repository: repository,
      );
      addTearDown(controller.dispose);
      await controller.load();

      expect(
        await controller.updateGoalText(goalId: 'g1', text: '修改后'),
        isTrue,
      );
      expect(controller.poolGoals.single.id, 'g1');
      expect(controller.poolGoals.single.text, '修改后');
      expect(controller.poolGoals.single.creatorName, '张三');
    });
  });

  group('分页与过期响应', () {
    test('加载更多追加下一页并给出明确末页', () async {
      final FakeAdminGoalRepository repository = FakeAdminGoalRepository(
        ongoing: List<AdminGoal>.generate(25, (int i) => fakeGoal('g${i + 1}')),
      );
      final AdminGoalController controller = AdminGoalController(
        repository: repository,
        pageSize: 20,
      );
      addTearDown(controller.dispose);
      await controller.load();

      expect(controller.poolGoals, hasLength(20));
      expect(controller.poolHasMore, isTrue);

      await controller.loadMorePool();

      expect(controller.poolGoals, hasLength(25));
      expect(controller.poolHasMore, isFalse);
      expect(controller.poolMoreFailure, isNull);
    });

    test('按服务端已消费条数翻页：上游混入已归档记录也不重复或漏页', () async {
      final List<AdminGoal> mixed = <AdminGoal>[
        fakeGoal('a1', status: GoalStatus.archived),
        fakeGoal('a2', status: GoalStatus.archived),
        fakeGoal('a3', status: GoalStatus.archived),
        ...List<AdminGoal>.generate(27, (int i) => fakeGoal('g${i + 1}')),
      ];
      final FakeAdminGoalRepository repository = FakeAdminGoalRepository(
        ongoing: mixed,
      );
      final AdminGoalController controller = AdminGoalController(
        repository: repository,
        pageSize: 20,
      );
      addTearDown(controller.dispose);
      await controller.load();

      expect(controller.poolGoals, hasLength(17));
      expect(controller.poolHasMore, isTrue);

      await controller.loadMorePool();

      expect(repository.ongoingOffsets, <int>[0, 20]);
      expect(controller.poolHasMore, isFalse);
      expect(controller.poolGoals, hasLength(27));
      expect(
        controller.poolGoals.any((AdminGoal goal) => goal.id.startsWith('a')),
        isFalse,
      );
      expect(
        controller.poolGoals.map((AdminGoal goal) => goal.id).toSet(),
        hasLength(27),
      );
    });

    test('选择器读取完全部分页，后页候选与已选目标都可保留', () async {
      final FakeAdminGoalRepository repository = FakeAdminGoalRepository(
        ongoing: List<AdminGoal>.generate(45, (int i) => fakeGoal('g${i + 1}')),
        configIds: <String>['g41'],
      );
      final AdminGoalController controller = AdminGoalController(
        repository: repository,
        pageSize: 20,
      );
      addTearDown(controller.dispose);
      await controller.load();

      expect(controller.poolHasMore, isTrue);
      expect(controller.configDraftIds, <String>['g41']);

      expect(await controller.ensurePoolComplete(), isTrue);

      expect(repository.ongoingOffsets, <int>[0, 20, 40]);
      expect(controller.poolHasMore, isFalse);
      expect(controller.poolGoals, hasLength(45));
      expect(
        controller.poolGoals.map((AdminGoal goal) => goal.id),
        contains('g45'),
      );
      expect(controller.configDraftIds, <String>['g41']);
    });

    test('加载更多失败保留已加载内容且不显示为已到末尾', () async {
      final FakeAdminGoalRepository repository = FakeAdminGoalRepository(
        ongoing: List<AdminGoal>.generate(25, (int i) => fakeGoal('g${i + 1}')),
      );
      final AdminGoalController controller = AdminGoalController(
        repository: repository,
        pageSize: 20,
      );
      addTearDown(controller.dispose);
      await controller.load();

      repository.ongoingFailure = const GoalFailure(
        GoalFailureKind.unexpected,
        '网络失败',
      );
      await controller.loadMorePool();

      expect(controller.poolGoals, hasLength(20));
      expect(controller.poolMoreFailure?.message, '网络失败');
      expect(controller.poolHasMore, isTrue);
    });

    test('刷新作废旧世代：迟到的旧响应不回写', () async {
      final Completer<void> gate = Completer<void>();
      final FakeAdminGoalRepository repository = FakeAdminGoalRepository(
        ongoing: <AdminGoal>[fakeGoal('g1')],
      )..firstOngoingGate = gate;
      final AdminGoalController controller = AdminGoalController(
        repository: repository,
      );
      addTearDown(controller.dispose);

      final Future<void> loading = controller.load();
      // 让首屏读取真正走到「被闸门挡住的目标池读取」，否则闸门会被 refreshPool 的
      // 新请求抢先消费，测试自己把自己锁死（这不是行为断言，是接线）。
      await pumpEventQueue();
      expect(repository.ongoingCalls, 1);

      repository.ongoing
        ..clear()
        ..add(fakeGoal('g9'));
      await controller.refreshPool();
      expect(_ids(controller.poolGoals), <String>['g9']);

      gate.complete();
      await loading;

      expect(_ids(controller.poolGoals), <String>['g9']);
      expect(controller.poolPhase, GoalListPhase.ready);
    });

    test('dispose 后迟到的响应不写状态也不通知', () async {
      final Completer<void> gate = Completer<void>();
      final FakeAdminGoalRepository repository = FakeAdminGoalRepository(
        ongoing: <AdminGoal>[fakeGoal('g1')],
      )..firstOngoingGate = gate;
      final AdminGoalController controller = AdminGoalController(
        repository: repository,
      );

      final Future<void> loading = controller.load();
      // 先让目标池读取真正在途（被闸门挡住），再释放页面：迟到的正是这一次响应。
      await pumpEventQueue();
      expect(repository.ongoingCalls, 1);

      controller.dispose();
      gate.complete();

      await loading; // 不应抛出，也不应在 dispose 后写状态或通知监听者
    });
  });

  group('目标池重读：超过100条与末页', () {
    test('超过100条时按不超过100分批重读，保留已加载窗口并正确续页', () async {
      final _GoalReconcileRepository repository = _GoalReconcileRepository(
        ongoing: List<AdminGoal>.generate(
          250,
          (int i) => fakeGoal('g${i + 1}'),
        ),
      );
      final AdminGoalController controller = AdminGoalController(
        repository: repository,
        pageSize: 20,
      );
      addTearDown(controller.dispose);

      await controller.load();
      for (int i = 0; i < 5; i++) {
        await controller.loadMorePool();
      }
      expect(controller.poolGoals, hasLength(120));
      expect(controller.poolHasMore, isTrue);

      repository.recordReconcileReads = true;
      expect(await controller.createGoal('超过一百条后的新目标'), isTrue);
      repository.recordReconcileReads = false;

      expect(repository.reconcileLimits, <int>[100, 21]);
      expect(repository.reconcileOffsets, <int>[0, 100]);
      expect(
        repository.reconcileLimits.every((int limit) => limit <= 100),
        isTrue,
      );
      expect(controller.poolGoals, hasLength(121));
      expect(controller.poolGoals.first.id, 'g900');
      expect(
        controller.poolGoals.map((AdminGoal goal) => goal.id).toSet(),
        hasLength(121),
      );
      expect(controller.poolHasMore, isTrue);
      expect(controller.poolReconcileFailure, isNull);

      await controller.loadMorePool();
      expect(repository.lastOngoingOffset, 121);
      expect(controller.poolGoals, hasLength(141));
      expect(
        controller.poolGoals.map((AdminGoal goal) => goal.id).toSet(),
        hasLength(141),
      );
    });

    test('重读数据少于已加载长度且顺序变化时，按新顺序缩短并标记末页', () async {
      final _GoalReconcileRepository repository = _GoalReconcileRepository(
        ongoing: List<AdminGoal>.generate(
          150,
          (int i) => fakeGoal('g${i + 1}'),
        ),
      );
      final AdminGoalController controller = AdminGoalController(
        repository: repository,
        pageSize: 20,
      );
      addTearDown(controller.dispose);

      await controller.load();
      expect(await controller.ensurePoolComplete(), isTrue);
      expect(controller.poolGoals, hasLength(150));

      repository.ongoing
        ..clear()
        ..addAll(<AdminGoal>[for (int i = 60; i >= 1; i -= 1) fakeGoal('g$i')]);
      repository.recordReconcileReads = true;
      expect(await controller.createGoal('缩短后的新目标'), isTrue);
      repository.recordReconcileReads = false;

      expect(repository.reconcileLimits, <int>[100]);
      expect(repository.reconcileOffsets, <int>[0]);
      expect(controller.poolGoals, hasLength(61));
      expect(controller.poolGoals.first.id, 'g900');
      expect(
        controller.poolGoals.skip(1).map((AdminGoal goal) => goal.id).toList(),
        <String>[for (int i = 60; i >= 1; i -= 1) 'g$i'],
      );
      expect(controller.poolHasMore, isFalse);
      expect(controller.poolTotal, 61);
      expect(controller.poolReconcileFailure, isNull);
    });

    test('重读返回零条是成功空池，不保留旧内容也不报失败', () async {
      final _GoalReconcileRepository repository = _GoalReconcileRepository(
        ongoing: <AdminGoal>[fakeGoal('g1'), fakeGoal('g2')],
      );
      final AdminGoalController controller = AdminGoalController(
        repository: repository,
        pageSize: 20,
      );
      addTearDown(controller.dispose);

      await controller.load();
      expect(controller.poolGoals, hasLength(2));

      repository
        ..recordReconcileReads = true
        ..returnEmptyOnReconcile = true;
      expect(await controller.createGoal('新目标'), isTrue);
      repository.recordReconcileReads = false;

      expect(repository.reconcileLimits, <int>[20]);
      expect(controller.poolGoals, isEmpty);
      expect(controller.poolHasMore, isFalse);
      expect(controller.poolTotal, 0);
      expect(controller.poolReconcileFailure, isNull);
      expect(controller.poolPhase, GoalListPhase.ready);
      expect(controller.poolIsEmpty, isTrue);
    });

    test('分批重读中途失败时不提交半批，保留原池与本地已确认结果', () async {
      final _GoalReconcileRepository repository = _GoalReconcileRepository(
        ongoing: List<AdminGoal>.generate(
          250,
          (int i) => fakeGoal('g${i + 1}'),
        ),
      );
      final AdminGoalController controller = AdminGoalController(
        repository: repository,
        pageSize: 20,
      );
      addTearDown(controller.dispose);

      await controller.load();
      for (int i = 0; i < 5; i++) {
        await controller.loadMorePool();
      }
      expect(controller.poolGoals, hasLength(120));

      repository
        ..recordReconcileReads = true
        ..failReconcileReadAt = 2;
      expect(await controller.createGoal('第二批复读失败的新目标'), isTrue);
      repository.recordReconcileReads = false;

      expect(repository.reconcileLimits, <int>[100, 21]);
      expect(controller.poolGoals, hasLength(121));
      expect(
        controller.poolGoals.map((AdminGoal goal) => goal.id),
        contains('g900'),
      );
      expect(
        controller.poolGoals.map((AdminGoal goal) => goal.id).toSet(),
        hasLength(121),
      );
      expect(controller.poolHasMore, isTrue);
      expect(controller.poolReconcileFailure?.message, '第二批复读失败');
    });
  });
}
