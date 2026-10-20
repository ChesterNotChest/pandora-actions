import 'dart:async';

import 'package:pandora_actions/admin/features/goal/goal_models.dart';
import 'package:pandora_actions/admin/features/goal/goal_repository.dart';

/// 显式测试替身：**只在测试中使用**，不是生产回退路径。
///
/// 它按 `backend--goal` 的合同语义模拟服务端：目标池只含进行中目标，
/// 归档与展示配置在同一次调用内一致生效，写入成功返回权威结果。
/// 任何失败都由测试显式设置，绝不静默成功。
class FakeAdminGoalRepository implements AdminGoalRepository {
  FakeAdminGoalRepository({
    AdminGoalAccess? access,
    List<AdminGoal>? ongoing,
    List<AdminGoal>? archived,
    List<String>? configIds,
  }) : access =
           access ??
           const AdminGoalAccess(
             role: AdminGoalRole.admin,
             canView: true,
             canEdit: true,
             viewerId: 'u-admin',
             viewerName: '测试管理员',
           ),
       ongoing = List<AdminGoal>.of(ongoing ?? const <AdminGoal>[]),
       archived = List<AdminGoal>.of(archived ?? const <AdminGoal>[]),
       _configIds = List<String>.of(configIds ?? const <String>[]);

  /// 固定时刻，供断言日期格式（`2026.09.01 周二`）。
  static final DateTime now = DateTime(2026, 9, 1, 9, 30);

  AdminGoalAccess access;
  final List<AdminGoal> ongoing;
  final List<AdminGoal> archived;
  List<String> _configIds;

  List<String> get configIds => List<String>.unmodifiable(_configIds);

  /// 模拟「另一位管理员在服务端改了配置」：不经过页面写入路径。
  void setServerConfig(List<String> ids) => _configIds = List<String>.of(ids);

  GoalFailure? accessFailure;
  GoalFailure? ongoingFailure;
  GoalFailure? archivedFailure;
  GoalFailure? configReadFailure;
  GoalFailure? createFailure;
  GoalFailure? updateFailure;
  GoalFailure? archiveFailure;
  GoalFailure? saveFailure;

  /// 强制 `hasMore`，用于分页断言（正常按剩余条数推导）。
  bool ongoingHasMore = false;
  bool archivedHasMore = false;

  /// 一次性闸门：只挡住**第一次**目标池读取，用于验证过期响应不回写。
  Completer<void>? firstOngoingGate;

  /// 一次性闸门：挡住下一次目标池读取，用于验证刷新中发生写入时，
  /// 失效刷新不会把「正在刷新」永久留在界面上。
  Completer<void>? nextOngoingGate;

  /// 一次性闸门：挡住下一次展示配置读取（刷新/恢复）。
  Completer<void>? nextConfigReadGate;

  /// 一次性闸门：挡住下一次展示配置保存，用于验证保存期间的草稿互斥。
  Completer<void>? nextSaveGate;

  int accessCalls = 0;
  int ongoingCalls = 0;
  int archivedCalls = 0;
  int configReadCalls = 0;
  int createCalls = 0;
  int updateCalls = 0;
  int archiveCalls = 0;
  int saveConfigCalls = 0;

  int? lastOngoingOffset;
  int? lastOngoingLimit;
  final List<int> ongoingOffsets = <int>[];
  String? lastCreatedText;
  String? lastUpdatedGoalId;
  String? lastUpdatedText;
  String? lastArchivedGoalId;
  List<String> lastArchiveConfigIds = const <String>[];
  List<String> lastSavedConfigIds = const <String>[];

  int _nextId = 900;

  List<AdminGoal> _resolveConfig() => <AdminGoal>[
    for (final String id in _configIds) ...<AdminGoal>[
      ...ongoing.where((AdminGoal goal) => goal.id == id),
      ...archived.where((AdminGoal goal) => goal.id == id),
    ],
  ];

  @override
  Future<AdminGoalAccess> loadAccess() async {
    accessCalls++;
    final GoalFailure? failure = accessFailure;
    if (failure != null) {
      throw failure;
    }
    return access;
  }

  @override
  Future<GoalPage> listOngoingGoals({int offset = 0, int limit = 20}) async {
    ongoingCalls++;
    lastOngoingOffset = offset;
    lastOngoingLimit = limit;
    ongoingOffsets.add(offset);
    final Completer<void>? gate = firstOngoingGate;
    if (gate != null) {
      firstOngoingGate = null;
      await gate.future;
    }
    final Completer<void>? nextGate = nextOngoingGate;
    if (nextGate != null) {
      nextOngoingGate = null;
      await nextGate.future;
    }
    final GoalFailure? failure = ongoingFailure;
    if (failure != null) {
      throw failure;
    }
    final List<AdminGoal> slice = ongoing
        .skip(offset)
        .take(limit)
        .toList(growable: false);
    return GoalPage(
      items: slice,
      hasMore: ongoingHasMore || offset + slice.length < ongoing.length,
      total: ongoing.length,
    );
  }

  @override
  Future<GoalPage> listArchivedGoals({int offset = 0, int limit = 20}) async {
    archivedCalls++;
    final GoalFailure? failure = archivedFailure;
    if (failure != null) {
      throw failure;
    }
    final List<AdminGoal> slice = archived
        .skip(offset)
        .take(limit)
        .toList(growable: false);
    return GoalPage(
      items: slice,
      hasMore: archivedHasMore || offset + slice.length < archived.length,
      total: archived.length,
    );
  }

  @override
  Future<List<AdminGoal>> loadDisplayConfig() async {
    configReadCalls++;
    final Completer<void>? gate = nextConfigReadGate;
    if (gate != null) {
      nextConfigReadGate = null;
      await gate.future;
    }
    final GoalFailure? failure = configReadFailure;
    if (failure != null) {
      throw failure;
    }
    return _resolveConfig();
  }

  @override
  Future<AdminGoal> createGoal(String text) async {
    createCalls++;
    lastCreatedText = text;
    final GoalFailure? failure = createFailure;
    if (failure != null) {
      throw failure;
    }
    final AdminGoal created = AdminGoal(
      id: 'g${_nextId++}',
      text: text,
      creatorId: access.viewerId ?? 'u-admin',
      creatorName: access.viewerName ?? '测试管理员',
      lastEditedAt: now,
      status: GoalStatus.ongoing,
    );
    ongoing.insert(0, created);
    return created;
  }

  @override
  Future<AdminGoal> updateGoalText({
    required String goalId,
    required String text,
  }) async {
    updateCalls++;
    lastUpdatedGoalId = goalId;
    lastUpdatedText = text;
    final GoalFailure? failure = updateFailure;
    if (failure != null) {
      throw failure;
    }
    final int index = ongoing.indexWhere((AdminGoal goal) => goal.id == goalId);
    if (index < 0) {
      throw const GoalFailure(GoalFailureKind.notFound, '目标不存在');
    }
    final AdminGoal updated = ongoing[index].copyWith(
      text: text,
      lastEditedAt: now,
    );
    ongoing[index] = updated;
    return updated;
  }

  @override
  Future<GoalArchiveOutcome> archiveGoal({required String goalId}) async {
    archiveCalls++;
    lastArchivedGoalId = goalId;
    final GoalFailure? failure = archiveFailure;
    if (failure != null) {
      throw failure;
    }
    final int index = ongoing.indexWhere((AdminGoal goal) => goal.id == goalId);
    if (index < 0) {
      throw const GoalFailure(GoalFailureKind.notFound, '目标不存在');
    }
    final AdminGoal archivedGoal = ongoing
        .removeAt(index)
        .copyWith(status: GoalStatus.archived, lastEditedAt: now);
    archived.insert(0, archivedGoal);
    _configIds = <String>[
      for (final id in _configIds)
        if (id != goalId) id,
    ];
    lastArchiveConfigIds = List<String>.of(_configIds);
    return GoalArchiveOutcome(
      archivedGoal: archivedGoal,
      displayConfig: _resolveConfig(),
    );
  }

  @override
  Future<List<AdminGoal>> saveDisplayConfig(List<String> goalIds) async {
    saveConfigCalls++;
    lastSavedConfigIds = List<String>.of(goalIds);
    final Completer<void>? gate = nextSaveGate;
    if (gate != null) {
      nextSaveGate = null;
      await gate.future;
    }
    final GoalFailure? failure = saveFailure;
    if (failure != null) {
      throw failure;
    }
    if (goalIds.length > 10) {
      throw const GoalFailure(GoalFailureKind.validation, '公司十大目标最多十条');
    }
    if (goalIds.toSet().length != goalIds.length) {
      throw const GoalFailure(GoalFailureKind.validation, '目标不能重复');
    }
    _configIds = List<String>.of(goalIds);
    return _resolveConfig();
  }
}

/// 构造一条测试目标（默认进行中）。
AdminGoal fakeGoal(
  String id, {
  String? text,
  String creatorName = '张三',
  String creatorId = 'u-1',
  GoalStatus status = GoalStatus.ongoing,
  DateTime? lastEditedAt,
}) {
  return AdminGoal(
    id: id,
    text: text ?? '目标原文 $id',
    creatorId: creatorId,
    creatorName: creatorName,
    lastEditedAt: lastEditedAt ?? FakeAdminGoalRepository.now,
    status: status,
  );
}
