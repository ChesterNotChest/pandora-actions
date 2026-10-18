import 'package:flutter/foundation.dart';

import 'package:pandora_actions/core/ui/task_status.dart';

/// 日志里引用的一条任务。
///
/// 这是页面视图数据，不是 API DTO，不序列化。任务状态复用 `core/ui` 的
/// [TaskStatus]（`backend--task` 是状态的唯一来源），解析不出来时**保留原文**，
/// 不用默认状态掩盖未知情况。
@immutable
class JournalTaskRef {
  const JournalTaskRef({
    required this.taskId,
    required this.title,
    this.status,
    this.unknownStatusLabel,
  });

  /// 任务标识（引用关系保留在原任务上，不因日志改写而复制任务）。
  final String taskId;

  /// 任务标题（单行呈现，放不下时自动滚动并可按住拖动查看）。
  final String title;

  /// 已识别的任务状态；无法识别时为 null，改看 [unknownStatusLabel]。
  final TaskStatus? status;

  /// 无法识别时后端给出的状态原文（如实显示，不猜测、不落到默认状态）。
  final String? unknownStatusLabel;

  /// 与颜色无关的状态文字（不靠色相表意）。
  String get statusLabel => status?.label ?? unknownStatusLabel ?? '状态未提供';

  JournalTaskRef copyWith({
    String? title,
    TaskStatus? status,
    String? unknownStatusLabel,
  }) {
    return JournalTaskRef(
      taskId: taskId,
      title: title ?? this.title,
      status: status ?? this.status,
      unknownStatusLabel: unknownStatusLabel ?? this.unknownStatusLabel,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is JournalTaskRef &&
        other.taskId == taskId &&
        other.title == title &&
        other.status == status &&
        other.unknownStatusLabel == unknownStatusLabel;
  }

  @override
  int get hashCode => Object.hash(taskId, title, status, unknownStatusLabel);

  @override
  String toString() => 'JournalTaskRef($taskId, $title)';
}
