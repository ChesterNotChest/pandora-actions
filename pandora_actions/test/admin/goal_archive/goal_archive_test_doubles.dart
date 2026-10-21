import 'dart:async';

import 'package:pandora_actions/admin/features/goal_archive/goal_archive_models.dart';
import 'package:pandora_actions/admin/features/goal_archive/goal_archive_repository.dart';

/// 测试替身：按脚本顺序返回分页结果，并记录每一次读请求。
///
/// **仅用于测试**：生产默认实现是 `UnavailableGoalArchiveRepository`（显式失败），
/// 不存在任何测试替身回退路径。
class ScriptedGoalArchiveRepository implements GoalArchiveRepository {
  ScriptedGoalArchiveRepository(this.responses);

  /// 依次消费；用尽后重复最后一条。
  final List<GoalArchiveReadResult> responses;

  final List<GoalArchiveQuery> queries = <GoalArchiveQuery>[];

  int get callCount => queries.length;

  GoalArchiveQuery get lastQuery => queries.last;

  @override
  Future<GoalArchiveReadResult> readArchivedGoals(
    GoalArchiveQuery query,
  ) async {
    queries.add(query);
    final int index = queries.length - 1;
    if (responses.isEmpty) {
      return const GoalArchiveReadFailure(
        GoalArchiveFailureKind.backendUnavailable,
        message: '测试未提供任何响应',
      );
    }
    return index < responses.length ? responses[index] : responses.last;
  }
}

/// 可挂起的替身：用于「在途请求 / 过期响应 / 合并请求」这类时序验证。
class PendingGoalArchiveRepository implements GoalArchiveRepository {
  final List<GoalArchiveQuery> queries = <GoalArchiveQuery>[];
  final List<Completer<GoalArchiveReadResult>> completers =
      <Completer<GoalArchiveReadResult>>[];

  int get callCount => queries.length;

  @override
  Future<GoalArchiveReadResult> readArchivedGoals(GoalArchiveQuery query) {
    queries.add(query);
    final Completer<GoalArchiveReadResult> completer =
        Completer<GoalArchiveReadResult>();
    completers.add(completer);
    return completer.future;
  }

  void completeAt(int index, GoalArchiveReadResult result) {
    completers[index].complete(result);
  }
}

/// 构造一条已归档目标摘要（测试数据只用于测试，不进生产代码）。
GoalSummary archivedGoal(
  String id, {
  String? text,
  String? creatorName,
  String creatorId = 'u-001',
  DateTime? lastEditedAt,
}) {
  return GoalSummary(
    goalId: id,
    text: text ?? '归档目标 $id',
    creator: GoalCreator(id: creatorId, name: creatorName),
    lastEditedAt: lastEditedAt ?? DateTime(2026, 9, 1, 10, 30),
  );
}

/// 构造一条进行中目标摘要：用于验证「进行中目标绝不出现在归档页」。
GoalSummary ongoingGoal(String id, {String? text}) {
  return GoalSummary(
    goalId: id,
    text: text ?? '进行中目标 $id',
    creator: const GoalCreator(id: 'u-001'),
    lastEditedAt: DateTime(2026, 9, 2, 9),
    lifecycle: GoalLifecycle.ongoing,
  );
}

/// 一次成功的分页读取。
GoalArchiveReadSuccess readPage(
  List<GoalSummary> items, {
  required bool hasMore,
  int? total,
}) {
  return GoalArchiveReadSuccess(items: items, hasMore: hasMore, total: total);
}

/// 一次失败的分页读取。
GoalArchiveReadFailure readFailure(
  GoalArchiveFailureKind kind, {
  String? message,
}) {
  return GoalArchiveReadFailure(kind, message: message);
}

/// 让挂起的 Future 与微任务队列推进（`onViewportChanged` 触发的加载不返回 Future）。
Future<void> settleMicrotasks() => Future<void>.delayed(Duration.zero);
