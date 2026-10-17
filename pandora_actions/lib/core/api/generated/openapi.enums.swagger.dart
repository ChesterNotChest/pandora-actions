// coverage:ignore-file
// ignore_for_file: type=lint

import 'package:json_annotation/json_annotation.dart';
import 'package:collection/collection.dart';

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
