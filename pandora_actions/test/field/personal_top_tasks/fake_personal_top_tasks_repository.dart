import 'dart:async';
import 'dart:math' as math;

import 'package:pandora_actions/core/ui/task_status.dart';
import 'package:pandora_actions/field/features/personal_top_tasks/personal_top_tasks_models.dart';
import 'package:pandora_actions/field/features/personal_top_tasks/personal_top_tasks_repository.dart';

/// 测试替身：只由测试显式注入，绝不作为生产回退。
///
/// 它如实模拟端口的三件事：读取本人名单、分页读取候选、原子保存。
/// 失败、挂起（[readGate]/[saveGate]）、服务端回显顺序都由测试按需设置。
class FakePersonalTopTasksRepository implements PersonalTopTasksRepository {
  FakePersonalTopTasksRepository({
    List<PersonalTopTaskSummary> saved = const <PersonalTopTaskSummary>[],
    List<PersonalTopTaskSummary> candidates = const <PersonalTopTaskSummary>[],
  }) : _saved = List<PersonalTopTaskSummary>.of(saved),
       _candidates = List<PersonalTopTaskSummary>.of(candidates);

  List<PersonalTopTaskSummary> _saved;
  final List<PersonalTopTaskSummary> _candidates;

  /// 名单读取次数（用于验证去重、重试与可见性）。
  int readCount = 0;

  /// 候选分页的每次 offset（用于验证按视口加载、不重复请求同一页）。
  final List<int> candidateOffsets = <int>[];

  /// 每次保存提交的顺序（用于验证原子保存与顺序来源）。
  final List<List<String>> saveCalls = <List<String>>[];

  PersonalTopTasksFailure? readFailure;
  PersonalTopTasksFailure? candidateFailure;
  PersonalTopTasksFailure? saveFailure;

  /// 服务端保存后回显的顺序；为 `null` 时回显提交顺序。
  List<String>? saveEchoOrder;

  /// 挂起读取/保存，用于在途状态与迟到响应测试。
  Completer<void>? readGate;
  Completer<void>? saveGate;

  List<PersonalTopTaskSummary> get saved =>
      List<PersonalTopTaskSummary>.unmodifiable(_saved);

  void setSaved(List<PersonalTopTaskSummary> entries) {
    _saved = List<PersonalTopTaskSummary>.of(entries);
  }

  @override
  Future<PersonalTopTasksSnapshot> readMyTopTasks() async {
    readCount++;
    final Completer<void>? gate = readGate;
    if (gate != null) {
      await gate.future;
    }
    final PersonalTopTasksFailure? failure = readFailure;
    if (failure != null) {
      throw failure;
    }
    return PersonalTopTasksSnapshot(
      entries: List<PersonalTopTaskSummary>.of(_saved),
    );
  }

  @override
  Future<PersonalTopTasksCandidatePage> readCandidates({
    required int offset,
    required int limit,
  }) async {
    candidateOffsets.add(offset);
    final PersonalTopTasksFailure? failure = candidateFailure;
    if (failure != null) {
      throw failure;
    }
    final int start = math.max(0, offset);
    if (start >= _candidates.length) {
      return const PersonalTopTasksCandidatePage(
        items: <PersonalTopTaskSummary>[],
        hasMore: false,
      );
    }
    final int end = math.min(start + limit, _candidates.length);
    return PersonalTopTasksCandidatePage(
      items: _candidates.sublist(start, end),
      hasMore: end < _candidates.length,
      total: _candidates.length,
    );
  }

  @override
  Future<PersonalTopTasksSnapshot> saveMyTopTasks(
    List<String> orderedTaskIds,
  ) async {
    saveCalls.add(List<String>.of(orderedTaskIds));
    final Completer<void>? gate = saveGate;
    if (gate != null) {
      await gate.future;
    }
    final PersonalTopTasksFailure? failure = saveFailure;
    if (failure != null) {
      throw failure;
    }
    final Map<String, PersonalTopTaskSummary> known =
        <String, PersonalTopTaskSummary>{
          for (final PersonalTopTaskSummary item in _candidates)
            item.taskId: item,
          for (final PersonalTopTaskSummary item in _saved) item.taskId: item,
        };
    final List<String> order = saveEchoOrder ?? orderedTaskIds;
    _saved = <PersonalTopTaskSummary>[
      for (final String taskId in order)
        if (known[taskId] != null) known[taskId]!,
    ];
    return PersonalTopTasksSnapshot(
      entries: List<PersonalTopTaskSummary>.of(_saved),
    );
  }
}

/// 进行中的任务条目。
PersonalTopTaskSummary ongoingTask(String taskId, {String? title}) {
  return PersonalTopTaskSummary(
    taskId: taskId,
    title: title ?? '任务 $taskId',
    status: TaskStatus.ongoing,
  );
}

/// 已关闭的任务条目（用于验证「已关闭任务不自动替换」）。
PersonalTopTaskSummary closedTask(String taskId, {String? title}) {
  return PersonalTopTaskSummary(
    taskId: taskId,
    title: title ?? '任务 $taskId',
    status: TaskStatus.closed,
  );
}

/// 状态文字无法识别的任务条目（用于验证按原文显示、不猜测状态）。
PersonalTopTaskSummary unknownStatusTask(
  String taskId, {
  required String statusLabel,
  String? title,
}) {
  return PersonalTopTaskSummary(
    taskId: taskId,
    title: title ?? '任务 $taskId',
    statusLabel: statusLabel,
  );
}

/// 生成 [count] 条进行中任务（id 形如 `t1`..`tN`）。
List<PersonalTopTaskSummary> manyTasks(int count, {int startAt = 1}) {
  return <PersonalTopTaskSummary>[
    for (int i = startAt; i < startAt + count; i++) ongoingTask('t$i'),
  ];
}

/// 取条目的任务 id 序列，便于断言顺序。
List<String> idsOf(List<PersonalTopTaskSummary> items) => <String>[
  for (final PersonalTopTaskSummary item in items) item.taskId,
];
