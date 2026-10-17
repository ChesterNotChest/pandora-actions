import 'package:flutter/foundation.dart';

import 'task_models.dart';

/// 一次「加入名单」请求的失败原因。
enum TopTaskConfigError {
  /// 该任务已在名单中（名单内互不重复）。
  duplicate,

  /// 名单已满十条（不接受超过十条的名单，也不自动补位）。
  limitReached,

  /// 名单中没有该任务。
  notFound,
}

String describeTopTaskConfigError(TopTaskConfigError error) {
  switch (error) {
    case TopTaskConfigError.duplicate:
      return '该任务已在公司十大任务名单中。';
    case TopTaskConfigError.limitReached:
      return '公司十大任务最多十条：本次选择未被接受，名单保持原有十条，也不会自动替换任何条目。';
    case TopTaskConfigError.notFound:
      return '公司十大任务名单中没有该任务。';
  }
}

/// 公司十大任务的一条配置。
///
/// 只保存**任务标识、顺序与显示开关**：不向任务表增加「十大任务」字段，
/// 也不改写任务本身（名称、状态、关联人都留在任务上）。
@immutable
class CompanyTopTaskEntry {
  const CompanyTopTaskEntry({required this.taskId, this.visible = true});

  final String taskId;

  /// 主页是否显示该条。关闭显示**不**移出名单，仍可重新打开。
  final bool visible;

  CompanyTopTaskEntry copyWith({bool? visible}) =>
      CompanyTopTaskEntry(taskId: taskId, visible: visible ?? this.visible);

  @override
  bool operator ==(Object other) =>
      other is CompanyTopTaskEntry &&
      other.taskId == taskId &&
      other.visible == visible;

  @override
  int get hashCode => Object.hash(taskId, visible);

  @override
  String toString() => 'CompanyTopTaskEntry($taskId, visible: $visible)';
}

/// 公司十大任务的有序显示配置（有序列表即展示顺序）。
///
/// 规则全部为纯函数，便于在无网络条件下验证：
/// - 最多 [maxEntries] 条，互不重复，超过十条的请求**不被接受**；
/// - 移出后后续条目整体前移、保持相对顺序，不留空位、不自动补位；
/// - 已关闭任务只要显示开关仍开启就保留（状态由其自身如实展示）。
@immutable
class CompanyTopTaskConfig {
  const CompanyTopTaskConfig({this.entries = const <CompanyTopTaskEntry>[]});

  /// 名单上限：十条。
  static const int maxEntries = 10;

  final List<CompanyTopTaskEntry> entries;

  int get length => entries.length;

  bool get isEmpty => entries.isEmpty;

  bool get isFull => entries.length >= maxEntries;

  bool contains(String taskId) =>
      entries.any((CompanyTopTaskEntry e) => e.taskId == taskId);

  CompanyTopTaskEntry? entryOf(String taskId) {
    for (final CompanyTopTaskEntry entry in entries) {
      if (entry.taskId == taskId) return entry;
    }
    return null;
  }

  List<String> get taskIds =>
      entries.map((CompanyTopTaskEntry e) => e.taskId).toList(growable: false);

  /// 加入前的判定：重复与超过十条都在这里被拒绝。
  TopTaskConfigError? errorOfAdd(String taskId) {
    if (contains(taskId)) return TopTaskConfigError.duplicate;
    if (isFull) return TopTaskConfigError.limitReached;
    return null;
  }

  /// 加入一条；不满足规则时**原样返回**（调用方据此显示原因，名单不变）。
  CompanyTopTaskConfig tryAdd(String taskId, {bool visible = true}) {
    if (errorOfAdd(taskId) != null) return this;
    return CompanyTopTaskConfig(
      entries: <CompanyTopTaskEntry>[
        ...entries,
        CompanyTopTaskEntry(taskId: taskId, visible: visible),
      ],
    );
  }

  /// 移出：后续条目整体前移，保持相对顺序，不留空位。
  CompanyTopTaskConfig remove(String taskId) {
    if (!contains(taskId)) return this;
    return CompanyTopTaskConfig(
      entries: entries
          .where((CompanyTopTaskEntry e) => e.taskId != taskId)
          .toList(growable: false),
    );
  }

  /// 逐条设置显示开关（记录保留，可再打开）。
  CompanyTopTaskConfig setVisible(String taskId, bool visible) {
    if (!contains(taskId)) return this;
    return CompanyTopTaskConfig(
      entries: entries
          .map(
            (CompanyTopTaskEntry e) =>
                e.taskId == taskId ? e.copyWith(visible: visible) : e,
          )
          .toList(growable: false),
    );
  }

  /// 拖动重排。索引语义与 `ReorderableListView.onReorderItem` 一致：
  /// `newIndex` **已经**是移除旧位置之后的最终下标（不需再减一）。
  ///
  /// 释放后只更新本地顺序；持久化仍由保存动作完成。
  CompanyTopTaskConfig move(int oldIndex, int newIndex) {
    if (oldIndex < 0 || oldIndex >= entries.length) return this;
    int target = newIndex;
    if (target < 0) target = 0;
    if (target > entries.length - 1) target = entries.length - 1;
    if (target == oldIndex) return this;
    final List<CompanyTopTaskEntry> list = entries.toList();
    final CompanyTopTaskEntry moved = list.removeAt(oldIndex);
    list.insert(target, moved);
    return CompanyTopTaskConfig(
      entries: List<CompanyTopTaskEntry>.unmodifiable(list),
    );
  }

  /// 用一次勾选结果替换名单：原已入选条目保持相对顺序，新条目按选择顺序追加。
  ///
  /// 超过十条或包含重复标识时整体拒绝（返回 `null`），不产生半截名单。
  CompanyTopTaskConfig? replaceSelection(Iterable<String> selectedIds) {
    final List<String> unique = <String>[];
    for (final String id in selectedIds) {
      if (!unique.contains(id)) unique.add(id);
    }
    if (unique.length > maxEntries) return null;

    final List<CompanyTopTaskEntry> kept = entries
        .where((CompanyTopTaskEntry e) => unique.contains(e.taskId))
        .toList(growable: false);
    final List<CompanyTopTaskEntry> appended = unique
        .where((String id) => !contains(id))
        .map((String id) => CompanyTopTaskEntry(taskId: id))
        .toList(growable: false);

    return CompanyTopTaskConfig(
      entries: <CompanyTopTaskEntry>[...kept, ...appended],
    );
  }

  @override
  bool operator ==(Object other) {
    if (other is! CompanyTopTaskConfig) return false;
    if (other.entries.length != entries.length) return false;
    for (int i = 0; i < entries.length; i += 1) {
      if (entries[i] != other.entries[i]) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hashAll(entries);

  @override
  String toString() => 'CompanyTopTaskConfig(${entries.length} 条)';
}

/// 配置 + 已解析任务的可展示视图。
///
/// [tasks] 只包含**当前可读取**的任务：逻辑删除、或当前账号无权查看的任务不在其中。
/// 主页展示顺序由 [displayedTasks] 给出：按配置顺序、跳过显示开关关闭与不可用的
/// 条目，后续条目**整体前移**、保持相对顺序、不留中间空位，也**不自动补位**。
@immutable
class CompanyTopTasksView {
  const CompanyTopTasksView({
    required this.config,
    this.tasks = const <TaskView>[],
  });

  final CompanyTopTaskConfig config;

  /// 与配置标识对应的、当前可读取的任务（顺序不参与展示，展示顺序由配置决定）。
  final List<TaskView> tasks;

  TaskView? taskOf(String taskId) {
    for (final TaskView task in tasks) {
      if (task.id == taskId) {
        return task.logicallyDeleted ? null : task;
      }
    }
    return null;
  }

  bool isAvailable(String taskId) => taskOf(taskId) != null;

  /// 配置引用了但当前不可解析（已逻辑删除或无权查看）的任务标识。
  List<String> get unavailableTaskIds => config.taskIds
      .where((String id) => !isAvailable(id))
      .toList(growable: false);

  /// 主页实际展示的任务：顺序固定、无空位、条目数只减不补。
  List<TaskView> get displayedTasks {
    final List<TaskView> result = <TaskView>[];
    for (final CompanyTopTaskEntry entry in config.entries) {
      if (!entry.visible) continue;
      final TaskView? task = taskOf(entry.taskId);
      if (task != null) result.add(task);
    }
    return List<TaskView>.unmodifiable(result);
  }

  /// 与 [displayedTasks] 同序的配置条目（用于编号与显示开关回显）。
  List<CompanyTopTaskEntry> get displayedEntries => config.entries
      .where((CompanyTopTaskEntry e) => e.visible && isAvailable(e.taskId))
      .toList(growable: false);

  CompanyTopTasksView withConfig(CompanyTopTaskConfig next) =>
      CompanyTopTasksView(config: next, tasks: tasks);

  CompanyTopTasksView copyWith({
    CompanyTopTaskConfig? config,
    List<TaskView>? tasks,
  }) => CompanyTopTasksView(
    config: config ?? this.config,
    tasks: tasks ?? this.tasks,
  );

  @override
  String toString() =>
      'CompanyTopTasksView(${config.length} 条配置 / 展示 ${displayedTasks.length} 条)';
}
