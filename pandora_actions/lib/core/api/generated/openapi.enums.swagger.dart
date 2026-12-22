// coverage:ignore-file
// ignore_for_file: type=lint

import 'package:json_annotation/json_annotation.dart';
import 'package:collection/collection.dart';

enum AuditLogItemAction {
  @JsonValue(null)
  swaggerGeneratedUnknown(null),

  @JsonValue('PROFILE_UPDATE')
  profileUpdate('PROFILE_UPDATE'),
  @JsonValue('OWN_PASSWORD_CHANGE')
  ownPasswordChange('OWN_PASSWORD_CHANGE'),
  @JsonValue('USER_CREATE')
  userCreate('USER_CREATE'),
  @JsonValue('USER_UPDATE')
  userUpdate('USER_UPDATE'),
  @JsonValue('USER_DISABLE')
  userDisable('USER_DISABLE'),
  @JsonValue('USER_RESTORE')
  userRestore('USER_RESTORE'),
  @JsonValue('LEGACY_AFFILIATION_EXPORT')
  legacyAffiliationExport('LEGACY_AFFILIATION_EXPORT'),
  @JsonValue('USER_PASSWORD_RESET')
  userPasswordReset('USER_PASSWORD_RESET'),
  @JsonValue('DEPARTMENT_CREATE')
  departmentCreate('DEPARTMENT_CREATE'),
  @JsonValue('DEPARTMENT_UPDATE')
  departmentUpdate('DEPARTMENT_UPDATE'),
  @JsonValue('DEPARTMENT_DISABLE')
  departmentDisable('DEPARTMENT_DISABLE'),
  @JsonValue('DEPARTMENT_MEMBER_ADD')
  departmentMemberAdd('DEPARTMENT_MEMBER_ADD'),
  @JsonValue('DEPARTMENT_MEMBER_REMOVE')
  departmentMemberRemove('DEPARTMENT_MEMBER_REMOVE'),
  @JsonValue('TEAM_CREATE')
  teamCreate('TEAM_CREATE'),
  @JsonValue('TEAM_UPDATE')
  teamUpdate('TEAM_UPDATE'),
  @JsonValue('TEAM_DISABLE')
  teamDisable('TEAM_DISABLE'),
  @JsonValue('TEAM_MEMBER_ADD')
  teamMemberAdd('TEAM_MEMBER_ADD'),
  @JsonValue('TEAM_MEMBER_REMOVE')
  teamMemberRemove('TEAM_MEMBER_REMOVE'),
  @JsonValue('GOAL_CREATE')
  goalCreate('GOAL_CREATE'),
  @JsonValue('GOAL_UPDATE')
  goalUpdate('GOAL_UPDATE'),
  @JsonValue('GOAL_ARCHIVE')
  goalArchive('GOAL_ARCHIVE'),
  @JsonValue('GOAL_DISABLE')
  goalDisable('GOAL_DISABLE'),
  @JsonValue('GOAL_HOME_UPDATE')
  goalHomeUpdate('GOAL_HOME_UPDATE'),
  @JsonValue('CUSTOMER_CREATE')
  customerCreate('CUSTOMER_CREATE'),
  @JsonValue('CUSTOMER_IMPORT')
  customerImport('CUSTOMER_IMPORT'),
  @JsonValue('CUSTOMER_UPDATE')
  customerUpdate('CUSTOMER_UPDATE'),
  @JsonValue('CUSTOMER_LIAISON_CREATE')
  customerLiaisonCreate('CUSTOMER_LIAISON_CREATE'),
  @JsonValue('CUSTOMER_LIAISON_REVIEW')
  customerLiaisonReview('CUSTOMER_LIAISON_REVIEW'),
  @JsonValue('MEMBERSHIP_CREATE')
  membershipCreate('MEMBERSHIP_CREATE'),
  @JsonValue('MEMBERSHIP_UPDATE')
  membershipUpdate('MEMBERSHIP_UPDATE'),
  @JsonValue('CUSTOMER_MEMBERSHIP_ADD')
  customerMembershipAdd('CUSTOMER_MEMBERSHIP_ADD'),
  @JsonValue('CUSTOMER_MEMBERSHIP_REMOVE')
  customerMembershipRemove('CUSTOMER_MEMBERSHIP_REMOVE'),
  @JsonValue('CUSTOMER_USER_SET')
  customerUserSet('CUSTOMER_USER_SET'),
  @JsonValue('CUSTOMER_USER_REMOVE')
  customerUserRemove('CUSTOMER_USER_REMOVE'),
  @JsonValue('CUSTOMER_TASK_BIND')
  customerTaskBind('CUSTOMER_TASK_BIND'),
  @JsonValue('CUSTOMER_TASK_UNBIND')
  customerTaskUnbind('CUSTOMER_TASK_UNBIND'),
  @JsonValue('EMPLOYEE_CONTRACT_CREATE')
  employeeContractCreate('EMPLOYEE_CONTRACT_CREATE'),
  @JsonValue('EMPLOYEE_CONTRACT_DISABLE')
  employeeContractDisable('EMPLOYEE_CONTRACT_DISABLE'),
  @JsonValue('EMPLOYEE_CONTRACT_UPLOAD')
  employeeContractUpload('EMPLOYEE_CONTRACT_UPLOAD'),
  @JsonValue('TASK_CREATE')
  taskCreate('TASK_CREATE'),
  @JsonValue('TASK_UPDATE')
  taskUpdate('TASK_UPDATE'),
  @JsonValue('TASK_RESPONSIBLE_SUCCESSION')
  taskResponsibleSuccession('TASK_RESPONSIBLE_SUCCESSION'),
  @JsonValue('TASK_HANDOVER_REQUEST')
  taskHandoverRequest('TASK_HANDOVER_REQUEST'),
  @JsonValue('TASK_HANDOVER_REVIEW')
  taskHandoverReview('TASK_HANDOVER_REVIEW'),
  @JsonValue('TASK_REVIEW')
  taskReview('TASK_REVIEW'),
  @JsonValue('TASK_RESUBMIT')
  taskResubmit('TASK_RESUBMIT'),
  @JsonValue('TASK_TERMINATE')
  taskTerminate('TASK_TERMINATE'),
  @JsonValue('TASK_ASSIGNEES_REPLACE')
  taskAssigneesReplace('TASK_ASSIGNEES_REPLACE'),
  @JsonValue('TASK_RESTORE')
  taskRestore('TASK_RESTORE'),
  @JsonValue('PERSONAL_TOP_TASKS_UPDATE')
  personalTopTasksUpdate('PERSONAL_TOP_TASKS_UPDATE'),
  @JsonValue('JOURNAL_CREATE')
  journalCreate('JOURNAL_CREATE'),
  @JsonValue('JOURNAL_UPDATE')
  journalUpdate('JOURNAL_UPDATE'),
  @JsonValue('JOURNAL_BACKFILL')
  journalBackfill('JOURNAL_BACKFILL'),
  @JsonValue('TAG_CREATE')
  tagCreate('TAG_CREATE'),
  @JsonValue('TAG_UPDATE')
  tagUpdate('TAG_UPDATE'),
  @JsonValue('TAG_DISABLE')
  tagDisable('TAG_DISABLE'),
  @JsonValue('TAG_TARGET_ADD')
  tagTargetAdd('TAG_TARGET_ADD'),
  @JsonValue('TAG_TARGET_REMOVE')
  tagTargetRemove('TAG_TARGET_REMOVE'),
  @JsonValue('COMMENT_CREATE')
  commentCreate('COMMENT_CREATE'),
  @JsonValue('COMMENT_DELETE')
  commentDelete('COMMENT_DELETE');

  final String? value;

  const AuditLogItemAction(this.value);
}

enum AuditLogItemRelatedType {
  @JsonValue(null)
  swaggerGeneratedUnknown(null),

  @JsonValue('USER')
  user('USER'),
  @JsonValue('TAG')
  tag('TAG'),
  @JsonValue('TASK')
  task('TASK'),
  @JsonValue('JOURNAL')
  journal('JOURNAL');

  final String? value;

  const AuditLogItemRelatedType(this.value);
}

enum AuditLogItemTargetType {
  @JsonValue(null)
  swaggerGeneratedUnknown(null),

  @JsonValue('USER')
  user('USER'),
  @JsonValue('DEPARTMENT')
  department('DEPARTMENT'),
  @JsonValue('TEAM')
  team('TEAM'),
  @JsonValue('GOAL')
  goal('GOAL'),
  @JsonValue('GOAL_HOME')
  goalHome('GOAL_HOME'),
  @JsonValue('TASK')
  task('TASK'),
  @JsonValue('JOURNAL')
  journal('JOURNAL'),
  @JsonValue('TAG')
  tag('TAG'),
  @JsonValue('COMMENT')
  comment('COMMENT'),
  @JsonValue('CUSTOMER')
  customer('CUSTOMER'),
  @JsonValue('MEMBERSHIP')
  membership('MEMBERSHIP'),
  @JsonValue('CUSTOMER_USER')
  customerUser('CUSTOMER_USER'),
  @JsonValue('EMPLOYEE_CONTRACT')
  employeeContract('EMPLOYEE_CONTRACT');

  final String? value;

  const AuditLogItemTargetType(this.value);
}

enum CommentWriteTargetType {
  @JsonValue(null)
  swaggerGeneratedUnknown(null),

  @JsonValue('TASK')
  task('TASK'),
  @JsonValue('JOURNAL')
  journal('JOURNAL'),
  @JsonValue('CUSTOMER_LIAISON')
  customerLiaison('CUSTOMER_LIAISON');

  final String? value;

  const CommentWriteTargetType(this.value);
}

enum CustomerCreateRequestCustomerType {
  @JsonValue(null)
  swaggerGeneratedUnknown(null),

  @JsonValue('ENTERPRISE')
  enterprise('ENTERPRISE'),
  @JsonValue('PERSONAL')
  personal('PERSONAL');

  final String? value;

  const CustomerCreateRequestCustomerType(this.value);
}

enum CustomerDetailCustomerType {
  @JsonValue(null)
  swaggerGeneratedUnknown(null),

  @JsonValue('ENTERPRISE')
  enterprise('ENTERPRISE'),
  @JsonValue('PERSONAL')
  personal('PERSONAL');

  final String? value;

  const CustomerDetailCustomerType(this.value);
}

enum CustomerImportExistingCustomerType {
  @JsonValue(null)
  swaggerGeneratedUnknown(null),

  @JsonValue('ENTERPRISE')
  enterprise('ENTERPRISE'),
  @JsonValue('PERSONAL')
  personal('PERSONAL');

  final String? value;

  const CustomerImportExistingCustomerType(this.value);
}

enum CustomerImportFieldsCustomerType {
  @JsonValue(null)
  swaggerGeneratedUnknown(null),

  @JsonValue('ENTERPRISE')
  enterprise('ENTERPRISE'),
  @JsonValue('PERSONAL')
  personal('PERSONAL');

  final String? value;

  const CustomerImportFieldsCustomerType(this.value);
}

enum CustomerImportPreviewRowStatus {
  @JsonValue(null)
  swaggerGeneratedUnknown(null),

  @JsonValue('CREATE')
  create('CREATE'),
  @JsonValue('UPDATE')
  update('UPDATE'),
  @JsonValue('SKIP')
  skip('SKIP'),
  @JsonValue('CONFLICT')
  conflict('CONFLICT');

  final String? value;

  const CustomerImportPreviewRowStatus(this.value);
}

enum CustomerLiaisonStatus {
  @JsonValue(null)
  swaggerGeneratedUnknown(null),

  @JsonValue('PENDING')
  pending('PENDING'),
  @JsonValue('APPROVED')
  approved('APPROVED'),
  @JsonValue('REJECTED')
  rejected('REJECTED');

  final String? value;

  const CustomerLiaisonStatus(this.value);
}

enum CustomerLiaisonReviewRequestDecision {
  @JsonValue(null)
  swaggerGeneratedUnknown(null),

  @JsonValue('ACCEPT')
  accept('ACCEPT'),
  @JsonValue('REJECT')
  reject('REJECT');

  final String? value;

  const CustomerLiaisonReviewRequestDecision(this.value);
}

enum CustomerSummaryCustomerType {
  @JsonValue(null)
  swaggerGeneratedUnknown(null),

  @JsonValue('ENTERPRISE')
  enterprise('ENTERPRISE'),
  @JsonValue('PERSONAL')
  personal('PERSONAL');

  final String? value;

  const CustomerSummaryCustomerType(this.value);
}

enum CustomerUpdateRequestCustomerType {
  @JsonValue(null)
  swaggerGeneratedUnknown(null),

  @JsonValue('ENTERPRISE')
  enterprise('ENTERPRISE'),
  @JsonValue('PERSONAL')
  personal('PERSONAL');

  final String? value;

  const CustomerUpdateRequestCustomerType(this.value);
}

enum EmployeeContractReminderItemKind {
  @JsonValue(null)
  swaggerGeneratedUnknown(null),

  @JsonValue('EXPIRING')
  expiring('EXPIRING'),
  @JsonValue('EXPIRED')
  expired('EXPIRED'),
  @JsonValue('NO_CONTRACT')
  noContract('NO_CONTRACT'),
  @JsonValue('NO_VALID_CONTRACT')
  noValidContract('NO_VALID_CONTRACT');

  final String? value;

  const EmployeeContractReminderItemKind(this.value);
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

enum HandoverReviewDecision {
  @JsonValue(null)
  swaggerGeneratedUnknown(null),

  @JsonValue('ACCEPT')
  accept('ACCEPT'),
  @JsonValue('REJECT')
  reject('REJECT');

  final String? value;

  const HandoverReviewDecision(this.value);
}

enum HolidayCalendarDayViewKind {
  @JsonValue(null)
  swaggerGeneratedUnknown(null),

  @JsonValue('HOLIDAY_REST')
  holidayRest('HOLIDAY_REST'),
  @JsonValue('MAKEUP_WORK')
  makeupWork('MAKEUP_WORK'),
  @JsonValue('REGULAR_WORK')
  regularWork('REGULAR_WORK'),
  @JsonValue('WEEKEND_REST')
  weekendRest('WEEKEND_REST'),
  @JsonValue('UNKNOWN')
  unknown('UNKNOWN');

  final String? value;

  const HolidayCalendarDayViewKind(this.value);
}

enum NotificationDetailEventType {
  @JsonValue(null)
  swaggerGeneratedUnknown(null),

  @JsonValue('TASK_REVIEW_REQUESTED')
  taskReviewRequested('TASK_REVIEW_REQUESTED'),
  @JsonValue('TASK_CLOSE_REQUESTED')
  taskCloseRequested('TASK_CLOSE_REQUESTED'),
  @JsonValue('TASK_HANDOVER_REQUESTED')
  taskHandoverRequested('TASK_HANDOVER_REQUESTED'),
  @JsonValue('TASK_REVIEW_APPROVED')
  taskReviewApproved('TASK_REVIEW_APPROVED'),
  @JsonValue('TASK_REVIEW_REJECTED')
  taskReviewRejected('TASK_REVIEW_REJECTED'),
  @JsonValue('TASK_CLOSED')
  taskClosed('TASK_CLOSED'),
  @JsonValue('TASK_CLOSE_REJECTED')
  taskCloseRejected('TASK_CLOSE_REJECTED'),
  @JsonValue('TASK_COMMENT_CREATED')
  taskCommentCreated('TASK_COMMENT_CREATED'),
  @JsonValue('JOURNAL_COMMENT_CREATED')
  journalCommentCreated('JOURNAL_COMMENT_CREATED'),
  @JsonValue('TASK_ASSIGNED')
  taskAssigned('TASK_ASSIGNED'),
  @JsonValue('TASK_CONTENT_UPDATED')
  taskContentUpdated('TASK_CONTENT_UPDATED'),
  @JsonValue('CUSTOMER_LIAISON_REQUESTED')
  customerLiaisonRequested('CUSTOMER_LIAISON_REQUESTED'),
  @JsonValue('CUSTOMER_LIAISON_APPROVED')
  customerLiaisonApproved('CUSTOMER_LIAISON_APPROVED'),
  @JsonValue('CUSTOMER_LIAISON_REJECTED')
  customerLiaisonRejected('CUSTOMER_LIAISON_REJECTED');

  final String? value;

  const NotificationDetailEventType(this.value);
}

enum NotificationDetailResolutionState {
  @JsonValue(null)
  swaggerGeneratedUnknown(null),

  @JsonValue('OPEN')
  open('OPEN'),
  @JsonValue('APPROVED')
  approved('APPROVED'),
  @JsonValue('REJECTED')
  rejected('REJECTED'),
  @JsonValue('SUPERSEDED')
  superseded('SUPERSEDED'),
  @JsonValue('NOT_REQUIRED')
  notRequired('NOT_REQUIRED');

  final String? value;

  const NotificationDetailResolutionState(this.value);
}

enum NotificationSummaryEventType {
  @JsonValue(null)
  swaggerGeneratedUnknown(null),

  @JsonValue('TASK_REVIEW_REQUESTED')
  taskReviewRequested('TASK_REVIEW_REQUESTED'),
  @JsonValue('TASK_CLOSE_REQUESTED')
  taskCloseRequested('TASK_CLOSE_REQUESTED'),
  @JsonValue('TASK_HANDOVER_REQUESTED')
  taskHandoverRequested('TASK_HANDOVER_REQUESTED'),
  @JsonValue('TASK_REVIEW_APPROVED')
  taskReviewApproved('TASK_REVIEW_APPROVED'),
  @JsonValue('TASK_REVIEW_REJECTED')
  taskReviewRejected('TASK_REVIEW_REJECTED'),
  @JsonValue('TASK_CLOSED')
  taskClosed('TASK_CLOSED'),
  @JsonValue('TASK_CLOSE_REJECTED')
  taskCloseRejected('TASK_CLOSE_REJECTED'),
  @JsonValue('TASK_COMMENT_CREATED')
  taskCommentCreated('TASK_COMMENT_CREATED'),
  @JsonValue('JOURNAL_COMMENT_CREATED')
  journalCommentCreated('JOURNAL_COMMENT_CREATED'),
  @JsonValue('TASK_ASSIGNED')
  taskAssigned('TASK_ASSIGNED'),
  @JsonValue('TASK_CONTENT_UPDATED')
  taskContentUpdated('TASK_CONTENT_UPDATED'),
  @JsonValue('CUSTOMER_LIAISON_REQUESTED')
  customerLiaisonRequested('CUSTOMER_LIAISON_REQUESTED'),
  @JsonValue('CUSTOMER_LIAISON_APPROVED')
  customerLiaisonApproved('CUSTOMER_LIAISON_APPROVED'),
  @JsonValue('CUSTOMER_LIAISON_REJECTED')
  customerLiaisonRejected('CUSTOMER_LIAISON_REJECTED');

  final String? value;

  const NotificationSummaryEventType(this.value);
}

enum NotificationSummaryResolutionState {
  @JsonValue(null)
  swaggerGeneratedUnknown(null),

  @JsonValue('OPEN')
  open('OPEN'),
  @JsonValue('APPROVED')
  approved('APPROVED'),
  @JsonValue('REJECTED')
  rejected('REJECTED'),
  @JsonValue('SUPERSEDED')
  superseded('SUPERSEDED'),
  @JsonValue('NOT_REQUIRED')
  notRequired('NOT_REQUIRED');

  final String? value;

  const NotificationSummaryResolutionState(this.value);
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
  closed('CLOSED'),
  @JsonValue('TO_BE_CLOSED')
  toBeClosed('TO_BE_CLOSED');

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
  closed('CLOSED'),
  @JsonValue('TO_BE_CLOSED')
  toBeClosed('TO_BE_CLOSED');

  final String? value;

  const TaskSummaryResponseStatus(this.value);
}

enum ApiCommentsGetTargetType {
  @JsonValue(null)
  swaggerGeneratedUnknown(null),

  @JsonValue('TASK')
  task('TASK'),
  @JsonValue('JOURNAL')
  journal('JOURNAL'),
  @JsonValue('CUSTOMER_LIAISON')
  customerLiaison('CUSTOMER_LIAISON');

  final String? value;

  const ApiCommentsGetTargetType(this.value);
}

enum ApiCustomersDirectoryGetCustomerType {
  @JsonValue(null)
  swaggerGeneratedUnknown(null),

  @JsonValue('ENTERPRISE')
  enterprise('ENTERPRISE'),
  @JsonValue('PERSONAL')
  personal('PERSONAL');

  final String? value;

  const ApiCustomersDirectoryGetCustomerType(this.value);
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

enum ApiNotificationsGetFilter {
  @JsonValue(null)
  swaggerGeneratedUnknown(null),

  @JsonValue('ALL')
  all('ALL'),
  @JsonValue('UNREAD')
  unread('UNREAD'),
  @JsonValue('PENDING')
  pending('PENDING');

  final String? value;

  const ApiNotificationsGetFilter(this.value);
}

enum ApiNotificationsGetCategory {
  @JsonValue(null)
  swaggerGeneratedUnknown(null),

  @JsonValue('ALL')
  all('ALL'),
  @JsonValue('REVIEW')
  review('REVIEW'),
  @JsonValue('COMMENT')
  comment('COMMENT'),
  @JsonValue('UPDATE')
  update('UPDATE');

  final String? value;

  const ApiNotificationsGetCategory(this.value);
}

enum ApiTargetsTargetTypeTargetIdTagEditableGetTargetType {
  @JsonValue(null)
  swaggerGeneratedUnknown(null),

  @JsonValue('TASK')
  task('TASK'),
  @JsonValue('JOURNAL')
  journal('JOURNAL'),
  @JsonValue('CUSTOMER_LIAISON')
  customerLiaison('CUSTOMER_LIAISON');

  final String? value;

  const ApiTargetsTargetTypeTargetIdTagEditableGetTargetType(this.value);
}

enum ApiTargetsTargetTypeTargetIdTagsGetTargetType {
  @JsonValue(null)
  swaggerGeneratedUnknown(null),

  @JsonValue('TASK')
  task('TASK'),
  @JsonValue('JOURNAL')
  journal('JOURNAL'),
  @JsonValue('CUSTOMER_LIAISON')
  customerLiaison('CUSTOMER_LIAISON');

  final String? value;

  const ApiTargetsTargetTypeTargetIdTagsGetTargetType(this.value);
}

enum ApiTargetsTargetTypeTargetIdTagsOrderPutTargetType {
  @JsonValue(null)
  swaggerGeneratedUnknown(null),

  @JsonValue('TASK')
  task('TASK'),
  @JsonValue('JOURNAL')
  journal('JOURNAL'),
  @JsonValue('CUSTOMER_LIAISON')
  customerLiaison('CUSTOMER_LIAISON');

  final String? value;

  const ApiTargetsTargetTypeTargetIdTagsOrderPutTargetType(this.value);
}

enum ApiTargetsTargetTypeTargetIdTagsTagIdDeleteTargetType {
  @JsonValue(null)
  swaggerGeneratedUnknown(null),

  @JsonValue('TASK')
  task('TASK'),
  @JsonValue('JOURNAL')
  journal('JOURNAL'),
  @JsonValue('CUSTOMER_LIAISON')
  customerLiaison('CUSTOMER_LIAISON');

  final String? value;

  const ApiTargetsTargetTypeTargetIdTagsTagIdDeleteTargetType(this.value);
}

enum ApiTargetsTargetTypeTargetIdTagsTagIdPutTargetType {
  @JsonValue(null)
  swaggerGeneratedUnknown(null),

  @JsonValue('TASK')
  task('TASK'),
  @JsonValue('JOURNAL')
  journal('JOURNAL'),
  @JsonValue('CUSTOMER_LIAISON')
  customerLiaison('CUSTOMER_LIAISON');

  final String? value;

  const ApiTargetsTargetTypeTargetIdTagsTagIdPutTargetType(this.value);
}
