import 'package:flutter/foundation.dart';

/// 目标生命周期 —— 直接对应 `backend--goal` 的两态，**不是**任务状态。
///
/// 目标只有「进行中」「已归档」两种取值；本页（归档目标）只呈现 [archived]。
/// 这里刻意不复用任务的待审核 / 已驳回 / 已关闭，也不为其配色。
enum GoalLifecycle {
  ongoing('进行中'),
  archived('已归档');

  const GoalLifecycle(this.label);

  /// 面向界面的状态名称（必须与状态一并显示，颜色不单独表意）。
  final String label;
}

/// 目标创建者引用。
///
/// 后端只保证创建者标识存在（`backend--goal`）；显示名可能未随摘要返回。
/// [name] 缺失时界面显示 [id] 这一真实标识，**不编造姓名**。
@immutable
class GoalCreator {
  const GoalCreator({required this.id, this.name});

  final String id;
  final String? name;

  /// 可供展示的创建者文字：有姓名用姓名，否则退回标识。
  String get label {
    final trimmed = name?.trim();
    if (trimmed != null && trimmed.isNotEmpty) return trimmed;
    return id;
  }

  @override
  bool operator ==(Object other) =>
      other is GoalCreator && other.id == id && other.name == name;

  @override
  int get hashCode => Object.hash(id, name);

  @override
  String toString() => 'GoalCreator($id, $name)';
}

/// 归档目标列表的摘要视图数据。
///
/// 这是**页面自有视图模型**：不是 API DTO，不序列化、不含端点字段名。
/// 字段与 `frontend--admin-goal-archive` 的列表要求一致：目标原文、创建者、最近编辑时间。
@immutable
class GoalSummary {
  const GoalSummary({
    required this.goalId,
    required this.text,
    required this.creator,
    required this.lastEditedAt,
    this.lifecycle = GoalLifecycle.archived,
  });

  /// 目标标识（与集合读取、详情读取共用同一标识）。
  final String goalId;

  /// 目标原文。
  final String text;

  final GoalCreator creator;

  /// 最近编辑时间（服务端在成功保存时记录，见 `backend--goal`）。
  final DateTime lastEditedAt;

  /// 服务端返回的状态。本页只展示 [GoalLifecycle.archived]。
  final GoalLifecycle lifecycle;

  bool get isArchived => lifecycle == GoalLifecycle.archived;

  GoalSummary copyWith({
    String? goalId,
    String? text,
    GoalCreator? creator,
    DateTime? lastEditedAt,
    GoalLifecycle? lifecycle,
  }) {
    return GoalSummary(
      goalId: goalId ?? this.goalId,
      text: text ?? this.text,
      creator: creator ?? this.creator,
      lastEditedAt: lastEditedAt ?? this.lastEditedAt,
      lifecycle: lifecycle ?? this.lifecycle,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is GoalSummary &&
      other.goalId == goalId &&
      other.text == text &&
      other.creator == creator &&
      other.lastEditedAt == lastEditedAt &&
      other.lifecycle == lifecycle;

  @override
  int get hashCode =>
      Object.hash(goalId, text, creator, lastEditedAt, lifecycle);

  @override
  String toString() => 'GoalSummary($goalId, ${lifecycle.name})';
}

/// 归档目标的分页查询条件。
///
/// 查询状态恒为 [status]（已归档）：本页不提供任何其它状态的查询入口。
/// 权限按 `backend--role-permission` 的 `goal` **查看**准则判定，
/// 增改权限不是本查询的前提，因此这里没有、也不允许出现编辑相关条件。
@immutable
class GoalArchiveQuery {
  const GoalArchiveQuery({required this.offset, required this.limit});

  /// 本页唯一允许查询的状态。
  static const GoalLifecycle status = GoalLifecycle.archived;

  final int offset;
  final int limit;

  /// 下一页：按**服务端已消费**的条数推进（本地过滤不影响翻页位置）。
  GoalArchiveQuery nextPage({required int consumedItems}) {
    return GoalArchiveQuery(offset: offset + consumedItems, limit: limit);
  }

  @override
  bool operator ==(Object other) =>
      other is GoalArchiveQuery &&
      other.offset == offset &&
      other.limit == limit;

  @override
  int get hashCode => Object.hash(offset, limit, status);

  @override
  String toString() =>
      'GoalArchiveQuery(offset: $offset, limit: $limit, status: ${status.name})';
}
