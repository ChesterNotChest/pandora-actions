// coverage:ignore-file
// ignore_for_file: type=lint

import 'package:json_annotation/json_annotation.dart';
import 'package:collection/collection.dart';

enum CommentWriteTargetType {
  @JsonValue(null)
  swaggerGeneratedUnknown(null),

  @JsonValue('TASK')
  task('TASK'),
  @JsonValue('JOURNAL')
  journal('JOURNAL');

  final String? value;

  const CommentWriteTargetType(this.value);
}

enum GoalViewState {
  @JsonValue(null)
  swaggerGeneratedUnknown(null),

  @JsonValue('IN_PROGRESS')
  inProgress('IN_PROGRESS'),
  @JsonValue('ARCHIVED')
  archived('ARCHIVED');

  final String? value;

  const GoalViewState(this.value);
}

enum TaskDetailResponseSource {
  @JsonValue(null)
  swaggerGeneratedUnknown(null),

  @JsonValue('COMPANY')
  company('COMPANY'),
  @JsonValue('PERSONAL')
  personal('PERSONAL');

  final String? value;

  const TaskDetailResponseSource(this.value);
}

enum TaskDetailResponseStatus {
  @JsonValue(null)
  swaggerGeneratedUnknown(null),

  @JsonValue('PENDING_REVIEW')
  pendingReview('PENDING_REVIEW'),
  @JsonValue('REJECTED')
  rejected('REJECTED'),
  @JsonValue('IN_PROGRESS')
  inProgress('IN_PROGRESS'),
  @JsonValue('CLOSED')
  closed('CLOSED');

  final String? value;

  const TaskDetailResponseStatus(this.value);
}

enum TaskReviewRequestDecision {
  @JsonValue(null)
  swaggerGeneratedUnknown(null),

  @JsonValue('ACCEPT')
  accept('ACCEPT'),
  @JsonValue('REJECT')
  reject('REJECT');

  final String? value;

  const TaskReviewRequestDecision(this.value);
}

enum TaskSummaryResponseSource {
  @JsonValue(null)
  swaggerGeneratedUnknown(null),

  @JsonValue('COMPANY')
  company('COMPANY'),
  @JsonValue('PERSONAL')
  personal('PERSONAL');

  final String? value;

  const TaskSummaryResponseSource(this.value);
}

enum TaskSummaryResponseStatus {
  @JsonValue(null)
  swaggerGeneratedUnknown(null),

  @JsonValue('PENDING_REVIEW')
  pendingReview('PENDING_REVIEW'),
  @JsonValue('REJECTED')
  rejected('REJECTED'),
  @JsonValue('IN_PROGRESS')
  inProgress('IN_PROGRESS'),
  @JsonValue('CLOSED')
  closed('CLOSED');

  final String? value;

  const TaskSummaryResponseStatus(this.value);
}

enum ApiCommentsGetTargetType {
  @JsonValue(null)
  swaggerGeneratedUnknown(null),

  @JsonValue('TASK')
  task('TASK'),
  @JsonValue('JOURNAL')
  journal('JOURNAL');

  final String? value;

  const ApiCommentsGetTargetType(this.value);
}

enum ApiGoalsGetState {
  @JsonValue(null)
  swaggerGeneratedUnknown(null),

  @JsonValue('IN_PROGRESS')
  inProgress('IN_PROGRESS'),
  @JsonValue('ARCHIVED')
  archived('ARCHIVED');

  final String? value;

  const ApiGoalsGetState(this.value);
}

enum ApiTargetsTargetTypeTargetIdTagEditableGetTargetType {
  @JsonValue(null)
  swaggerGeneratedUnknown(null),

  @JsonValue('TASK')
  task('TASK'),
  @JsonValue('JOURNAL')
  journal('JOURNAL');

  final String? value;

  const ApiTargetsTargetTypeTargetIdTagEditableGetTargetType(this.value);
}

enum ApiTargetsTargetTypeTargetIdTagsGetTargetType {
  @JsonValue(null)
  swaggerGeneratedUnknown(null),

  @JsonValue('TASK')
  task('TASK'),
  @JsonValue('JOURNAL')
  journal('JOURNAL');

  final String? value;

  const ApiTargetsTargetTypeTargetIdTagsGetTargetType(this.value);
}

enum ApiTargetsTargetTypeTargetIdTagsTagIdDeleteTargetType {
  @JsonValue(null)
  swaggerGeneratedUnknown(null),

  @JsonValue('TASK')
  task('TASK'),
  @JsonValue('JOURNAL')
  journal('JOURNAL');

  final String? value;

  const ApiTargetsTargetTypeTargetIdTagsTagIdDeleteTargetType(this.value);
}

enum ApiTargetsTargetTypeTargetIdTagsTagIdPutTargetType {
  @JsonValue(null)
  swaggerGeneratedUnknown(null),

  @JsonValue('TASK')
  task('TASK'),
  @JsonValue('JOURNAL')
  journal('JOURNAL');

  final String? value;

  const ApiTargetsTargetTypeTargetIdTagsTagIdPutTargetType(this.value);
}
