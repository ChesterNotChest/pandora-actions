// coverage:ignore-file
// ignore_for_file: type=lint

import 'package:json_annotation/json_annotation.dart';
import 'package:collection/collection.dart';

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
