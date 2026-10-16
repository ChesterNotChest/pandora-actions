import 'dart:async';

import 'package:pandora_actions/admin/features/home/admin_home_models.dart';
import 'package:pandora_actions/admin/features/home/admin_home_repository.dart';

/// 管理端首页读取端口的测试替身 —— **只用于测试**，不是生产回退。
///
/// 能力：
/// - 每个指标独立的返回值（真实零就是 0）；
/// - `errors`：让某个来源抛异常（连接失败 / 权限拒绝 / 任意错误）；
/// - `gates`：让某个来源的读取悬停，用于测试加载中、刷新与过期响应；
/// - `callCounts`：断言每项被请求的次数（重复请求会在这里暴露）。
///
/// 返回值在**调用时快照**：这样「旧世代迟到响应」与「新世代响应」可以携带不同数据。
class FakeAdminHomeRepository implements AdminHomeRepository {
  FakeAdminHomeRepository({
    this.activeHeadcount = 0,
    this.departmentCount = 0,
    this.teamCount = 0,
    this.goalCount = 0,
    this.wallBuilder,
  });

  int activeHeadcount;
  int departmentCount;
  int teamCount;
  int goalCount;

  /// 绿墙读数构造；为 `null` 时返回「覆盖请求窗口且无日志」的读数。
  JournalWallRead Function(DateTime from, DateTime to)? wallBuilder;

  /// 各来源要抛出的异常。
  final Map<HomeMetricId, Object> errors = <HomeMetricId, Object>{};

  /// 非空时该来源的读取会等待放行。
  final Map<HomeMetricId, Completer<void>> gates =
      <HomeMetricId, Completer<void>>{};

  final Map<HomeMetricId, int> callCounts = <HomeMetricId, int>{};

  DateTime? lastWallFrom;
  DateTime? lastWallTo;

  int callCountOf(HomeMetricId id) => callCounts[id] ?? 0;

  int totalCalls() =>
      callCounts.values.fold<int>(0, (int sum, int value) => sum + value);

  Future<void> _enter(HomeMetricId id) async {
    callCounts[id] = callCountOf(id) + 1;
    final Completer<void>? gate = gates[id];
    if (gate != null) {
      await gate.future;
    }
    final Object? error = errors[id];
    if (error != null) {
      throw error;
    }
  }

  @override
  Future<int> readActiveHeadcount() async {
    final int snapshot = activeHeadcount;
    await _enter(HomeMetricId.activeHeadcount);
    return snapshot;
  }

  @override
  Future<int> readDepartmentCount() async {
    final int snapshot = departmentCount;
    await _enter(HomeMetricId.departmentCount);
    return snapshot;
  }

  @override
  Future<int> readTeamCount() async {
    final int snapshot = teamCount;
    await _enter(HomeMetricId.teamCount);
    return snapshot;
  }

  @override
  Future<int> readGoalCount() async {
    final int snapshot = goalCount;
    await _enter(HomeMetricId.goalCount);
    return snapshot;
  }

  @override
  Future<JournalWallRead> readJournalDailyCounts({
    required DateTime from,
    required DateTime to,
  }) async {
    lastWallFrom = from;
    lastWallTo = to;
    final JournalWallRead snapshot = wallBuilder?.call(from, to) ??
        JournalWallRead(
          from: from,
          to: to,
          days: const <JournalDayCount>[],
        );
    await _enter(HomeMetricId.journalWall);
    return snapshot;
  }
}

/// 让所有已排队的微任务与零延时任务跑完（测试里替代 `pumpAndSettle` 的纯 Dart 版本）。
Future<void> settleAsync([int turns = 6]) async {
  for (int i = 0; i < turns; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}
