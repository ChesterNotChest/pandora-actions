import 'package:flutter/foundation.dart';

import 'package:pandora_actions/core/ui/task_status.dart';

/// 日志里引用的一条任务。
///
/// 这是页面视图数据，不是 API DTO。任务状态复用 `core/ui` 的 [TaskStatus]
/// （`backend--task` 是状态的唯一来源），解析不出来时**保留原文**，不用默认状态
/// 掩盖未知情况。起止日期只是任务的次级信息，可为空。
@immutable
class JournalTaskRef {
  const JournalTaskRef({
    required this.taskId,
    required this.title,
    this.status,
    this.unknownStatusLabel,
    this.startDate,
    this.endDate,
  });

  /// 任务标识（引用关系保留在原任务上，不因日志改写而复制任务）。
  final String taskId;

  /// 任务标题（主日志的标签内单行滚动；选择页允许自然换行）。
  final String title;

  /// 已识别的任务状态；无法识别时为 null，改看 [unknownStatusLabel]。
  final TaskStatus? status;

  /// 无法识别时后端给出的状态原文（如实显示，不猜测、不落到默认状态）。
  final String? unknownStatusLabel;

  /// 任务开始日期（次级信息，可为空）。
  final DateTime? startDate;

  /// 任务结束日期（次级信息，可为空）。
  final DateTime? endDate;

  /// 与颜色无关的状态文字（不靠色相表意）。
  String get statusLabel => status?.label ?? unknownStatusLabel ?? '状态未提供';

  JournalTaskRef copyWith({
    String? title,
    TaskStatus? status,
    String? unknownStatusLabel,
    DateTime? startDate,
    DateTime? endDate,
  }) {
    return JournalTaskRef(
      taskId: taskId,
      title: title ?? this.title,
      status: status ?? this.status,
      unknownStatusLabel: unknownStatusLabel ?? this.unknownStatusLabel,
      startDate: startDate ?? this.startDate,
      endDate: endDate ?? this.endDate,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is JournalTaskRef &&
        other.taskId == taskId &&
        other.title == title &&
        other.status == status &&
        other.unknownStatusLabel == unknownStatusLabel &&
        other.startDate == startDate &&
        other.endDate == endDate;
  }

  @override
  int get hashCode => Object.hash(
    taskId,
    title,
    status,
    unknownStatusLabel,
    startDate,
    endDate,
  );

  @override
  String toString() => 'JournalTaskRef($taskId, $title)';
}
