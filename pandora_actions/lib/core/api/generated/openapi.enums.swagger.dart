// coverage:ignore-file
// ignore_for_file: type=lint

import 'package:json_annotation/json_annotation.dart';
import 'package:collection/collection.dart';

enum CurrentUserRole {
  @JsonValue(null)
  swaggerGeneratedUnknown(null),

  @JsonValue('ADMIN')
  admin('ADMIN'),
  @JsonValue('FOUNDER')
  founder('FOUNDER'),
  @JsonValue('DEPARTMENT_HEAD')
  departmentHead('DEPARTMENT_HEAD'),
  @JsonValue('TEAM_LEAD')
  teamLead('TEAM_LEAD'),
  @JsonValue('EMPLOYEE')
  employee('EMPLOYEE');

  final String? value;

  const CurrentUserRole(this.value);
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

enum LoginResultRole {
  @JsonValue(null)
  swaggerGeneratedUnknown(null),

  @JsonValue('ADMIN')
  admin('ADMIN'),
  @JsonValue('FOUNDER')
  founder('FOUNDER'),
  @JsonValue('DEPARTMENT_HEAD')
  departmentHead('DEPARTMENT_HEAD'),
  @JsonValue('TEAM_LEAD')
  teamLead('TEAM_LEAD'),
  @JsonValue('EMPLOYEE')
  employee('EMPLOYEE');

  final String? value;

  const LoginResultRole(this.value);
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
