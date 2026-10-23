import 'package:flutter/foundation.dart';
import 'package:pandora_actions/core/ui/task_status.dart';

/// 个人十大任务的业务上限。
///
/// 只约束**已入选名单**：候选读取、日周月视图的任务浏览都不套用它
/// （见 `openspec/specs/frontend--field-personal-top-tasks/spec.md`「名单最多十条」
/// 与 `backend--task-user`「候选读取分页返回全量」）。
const int kPersonalTopTasksMaxCount = 10;

/// 个人十大任务条目的视图数据。
///
/// 这是**应用层视图数据**，不是 API DTO：不序列化、不带端点或响应字段名。
/// 名单条目与候选条目共用同一形状，因此「已入选条目同样在候选列表中」不需要
/// 两套映射，列表行也只需要一种紧凑呈现。
@immutable
class PersonalTopTaskSummary {
  const PersonalTopTaskSummary({
    required this.taskId,
    required this.title,
    this.status,
    this.statusLabel,
    this.tagColorHex,
  });

  /// 任务标识。详情跳转与顺序持久化都以它为准，不用标题代替。
  final String taskId;
  final String? tagColorHex;

  /// 任务标题。展示、无障碍名称与详情跳转入口都用它。
  final String title;

  /// 已识别的四状态之一；`null` 表示读取到的是本应用未识别的状态文字。
  final TaskStatus? status;

  /// 读取到的状态原文。仅在 [status] 为 `null` 时用于如实显示，不猜测成四状态之一。
  final String? statusLabel;

  /// 状态显示文字：识别成功用四状态名称，未识别用原文，都没有才写「状态未知」。
  String get displayStatusLabel {
    final TaskStatus? known = status;
    if (known != null) {
      return known.label;
    }
    final String? raw = statusLabel;
    if (raw == null || raw.trim().isEmpty) {
      return '状态未知';
    }
    return raw.trim();
  }

  /// 不依赖颜色的状态说明（无障碍与「不只靠颜色表意」共用）。
  String get statusSemanticLabel => '状态：$displayStatusLabel';

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) {
      return true;
    }
    return other is PersonalTopTaskSummary &&
        other.taskId == taskId &&
        other.title == title &&
        other.status == status &&
        other.statusLabel == statusLabel &&
        other.tagColorHex == tagColorHex;
  }

  @override
  int get hashCode =>
      Object.hash(taskId, title, status, statusLabel, tagColorHex);

  @override
  String toString() => 'PersonalTopTaskSummary($taskId, $title)';
}

/// 本人已保存的个人十大任务名单（按展示顺序）。
@immutable
class PersonalTopTasksSnapshot {
  const PersonalTopTasksSnapshot({required this.entries});

  /// 已按本人展示顺序排列；只含**当前仍然有效关联且可查看**的任务。
  ///
  /// 关联被移除的任务不会出现在这里：页面据此不再展示它，其顺序条目一并消失，
  /// 不残留空位。
  final List<PersonalTopTaskSummary> entries;

  static const PersonalTopTasksSnapshot empty = PersonalTopTasksSnapshot(
    entries: <PersonalTopTaskSummary>[],
  );

  bool get isEmpty => entries.isEmpty;

  @override
  String toString() => 'PersonalTopTasksSnapshot(${entries.length} 项)';
}

/// 候选任务的一页读取结果。
@immutable
class PersonalTopTasksCandidatePage {
  const PersonalTopTasksCandidatePage({
    required this.items,
    required this.hasMore,
    this.total,
  });

  /// 本页条目：本人全部有效关联且可查看的任务中的一段，含已入选条目。
  final List<PersonalTopTaskSummary> items;

  /// 末页判据由读取结果**显式**给出：不以条数猜末页，也不因名单已满而截断。
  final bool hasMore;

  /// 可选总数；仅用于展示，不参与末页判定。
  final int? total;

  @override
  String toString() =>
      'PersonalTopTasksCandidatePage(${items.length} 项, hasMore: $hasMore)';
}
