import 'package:flutter/foundation.dart';

/// 系统日志的固定动作码。
///
/// 取值与 `backend--admin-audit-log` / design D9 的动作覆盖表一一对应；
/// 页面只按这里的友好名称呈现，不显示请求体、差异或其它自由文本。
enum AuditAction {
  legacyAffiliationExport('LEGACY_AFFILIATION_EXPORT', '组织归属迁移'),
  profileUpdate('PROFILE_UPDATE', '修改个人资料'),
  ownPasswordChange('OWN_PASSWORD_CHANGE', '修改本人密码'),
  userCreate('USER_CREATE', '新增人员'),
  userUpdate('USER_UPDATE', '修改人员'),
  userDisable('USER_DISABLE', '停用人员'),
  userRestore('USER_RESTORE', '复职人员'),
  customerCreate('CUSTOMER_CREATE', '新增客户'),
  customerUpdate('CUSTOMER_UPDATE', '修改客户'),
  membershipCreate('MEMBERSHIP_CREATE', '新增会员类型'),
  membershipUpdate('MEMBERSHIP_UPDATE', '修改会员类型'),
  customerMembershipCreate('CUSTOMER_MEMBERSHIP_CREATE', '新增客户会员'),
  customerMembershipUpdate('CUSTOMER_MEMBERSHIP_UPDATE', '修改客户会员'),
  customerUserSet('CUSTOMER_USER_SET', '设置客户关联人员'),
  customerUserRemove('CUSTOMER_USER_REMOVE', '移除客户关联人员'),
  customerTaskBind('CUSTOMER_TASK_BIND', '关联客户任务'),
  customerTaskUnbind('CUSTOMER_TASK_UNBIND', '解除客户任务关联'),
  employeeContractCreate('EMPLOYEE_CONTRACT_CREATE', '新增劳动合同'),
  employeeContractDisable('EMPLOYEE_CONTRACT_DISABLE', '停用劳动合同'),
  employeeContractUpload('EMPLOYEE_CONTRACT_UPLOAD', '上传劳动合同附件'),
  taskResponsibleSuccession('TASK_RESPONSIBLE_SUCCESSION', '交接任务负责人'),
  userPasswordReset('USER_PASSWORD_RESET', '重置人员密码'),
  departmentCreate('DEPARTMENT_CREATE', '新增部门'),
  departmentUpdate('DEPARTMENT_UPDATE', '修改部门'),
  departmentDisable('DEPARTMENT_DISABLE', '停用部门'),
  departmentMemberAdd('DEPARTMENT_MEMBER_ADD', '添加部门成员'),
  departmentMemberRemove('DEPARTMENT_MEMBER_REMOVE', '移除部门成员'),
  teamCreate('TEAM_CREATE', '新增团队'),
  teamUpdate('TEAM_UPDATE', '修改团队'),
  teamDisable('TEAM_DISABLE', '停用团队'),
  teamMemberAdd('TEAM_MEMBER_ADD', '添加团队成员'),
  teamMemberRemove('TEAM_MEMBER_REMOVE', '移除团队成员'),
  goalCreate('GOAL_CREATE', '新增目标'),
  goalUpdate('GOAL_UPDATE', '修改目标'),
  goalArchive('GOAL_ARCHIVE', '归档目标'),
  goalDisable('GOAL_DISABLE', '停用目标'),
  goalHomeUpdate('GOAL_HOME_UPDATE', '修改目标首页配置'),
  taskCreate('TASK_CREATE', '创建任务'),
  taskUpdate('TASK_UPDATE', '修改任务'),
  taskReview('TASK_REVIEW', '审核任务'),
  taskHandoverRequest('TASK_HANDOVER_REQUEST', '申请任务交接'),
  taskHandoverReview('TASK_HANDOVER_REVIEW', '审核任务交接'),
  taskResubmit('TASK_RESUBMIT', '重提任务'),
  taskTerminate('TASK_TERMINATE', '申请验收任务'),
  taskAssigneesReplace('TASK_ASSIGNEES_REPLACE', '替换任务关联人'),
  taskRestore('TASK_RESTORE', '恢复任务版本'),
  personalTopTasksUpdate('PERSONAL_TOP_TASKS_UPDATE', '保存个人十大任务顺序'),
  journalCreate('JOURNAL_CREATE', '创建日志'),
  journalUpdate('JOURNAL_UPDATE', '修改日志'),
  journalBackfill('JOURNAL_BACKFILL', '补写日志'),
  tagCreate('TAG_CREATE', '新增标签'),
  tagUpdate('TAG_UPDATE', '修改标签'),
  tagDisable('TAG_DISABLE', '删除标签'),
  tagTargetAdd('TAG_TARGET_ADD', '添加标签'),
  tagTargetRemove('TAG_TARGET_REMOVE', '移除标签'),
  commentCreate('COMMENT_CREATE', '发表评论'),
  commentDelete('COMMENT_DELETE', '删除评论');

  const AuditAction(this.code, this.label);

  /// 服务端固定动作码。
  final String code;

  /// 面向管理员的简短动作名称。
  final String label;

  /// 精确匹配固定码；未识别返回 `null`，不猜测、不截断。
  static AuditAction? tryParse(Object? raw) {
    if (raw is AuditAction) return raw;
    final String text = raw?.toString().trim() ?? '';
    if (text.isEmpty) return null;
    for (final AuditAction action in values) {
      if (action.code == text) return action;
    }
    return null;
  }

  /// 记录里的动作码 → 友好名称；未知码如实显示服务端码，而不是伪造动作。
  static String labelOf(String code) {
    final AuditAction? known = tryParse(code);
    if (known != null) return known.label;
    final String text = code.trim();
    return text.isEmpty ? '未知动作' : text;
  }
}

/// 系统日志的目标类型闭集。
enum AuditTargetType {
  user('USER', '人员'),
  department('DEPARTMENT', '部门'),
  team('TEAM', '团队'),
  goal('GOAL', '目标'),
  goalHome('GOAL_HOME', '目标首页'),
  task('TASK', '任务'),
  journal('JOURNAL', '日志'),
  tag('TAG', '标签'),
  comment('COMMENT', '评论'),
  customer('CUSTOMER', '客户'),
  membership('MEMBERSHIP', '会员类型'),
  customerMembership('CUSTOMER_MEMBERSHIP', '客户会员'),
  customerUser('CUSTOMER_USER', '客户关联人员'),
  employeeContract('EMPLOYEE_CONTRACT', '劳动合同');

  const AuditTargetType(this.code, this.label);

  final String code;
  final String label;

  static AuditTargetType? tryParse(Object? raw) {
    if (raw is AuditTargetType) return raw;
    final String text = raw?.toString().trim() ?? '';
    if (text.isEmpty) return null;
    for (final AuditTargetType type in values) {
      if (type.code == text) return type;
    }
    return null;
  }

  static String labelOf(String code) {
    final AuditTargetType? known = tryParse(code);
    if (known != null) return known.label;
    final String text = code.trim();
    return text.isEmpty ? '未知目标' : text;
  }
}

/// 关联对象类型闭集（成员关联人员、标签关系关联标签、评论关联任务/日志）。
enum AuditRelatedType {
  user('USER', '人员'),
  tag('TAG', '标签'),
  task('TASK', '任务'),
  journal('JOURNAL', '日志');

  const AuditRelatedType(this.code, this.label);

  final String code;
  final String label;

  static AuditRelatedType? tryParse(Object? raw) {
    if (raw is AuditRelatedType) return raw;
    final String text = raw?.toString().trim() ?? '';
    if (text.isEmpty) return null;
    for (final AuditRelatedType type in values) {
      if (type.code == text) return type;
    }
    return null;
  }

  static String labelOf(String code) {
    final AuditRelatedType? known = tryParse(code);
    if (known != null) return known.label;
    final String text = code.trim();
    return text.isEmpty ? '未知关联' : text;
  }
}

/// 系统日志结果筛选。
///
/// 服务端以可选布尔 `success` 表达；全部结果时省略该参数。前端不增加
/// `onlyFailed` 之类的重复语义。
enum AuditResultFilter {
  all('全部', null),
  success('成功', true),
  failure('失败', false);

  const AuditResultFilter(this.label, this.successValue);

  final String label;

  /// `null` 表示全部；否则为发送给服务端的 `success` 值。
  final bool? successValue;

  static AuditResultFilter tryParse(Object? raw) {
    if (raw is AuditResultFilter) return raw;
    final String text = raw?.toString().trim() ?? '';
    for (final AuditResultFilter value in values) {
      if (value.name == text || value.label == text) return value;
    }
    return all;
  }
}

/// 一条系统日志的页面视图模型。
///
/// 这是**页面自有模型**，字段闭集与已审 spec 一致：稳定 id、发生时刻、操作者
/// 快照、动作、目标/关联、结果、安全失败原因、操作前/操作后 JSON 快照与各自的
/// 截断标志。快照已由服务端脱敏；页面只负责按 JSON 树展示，不再维护第二份
/// 字段白名单。没有密码、token、证件、电话或完整正文。
@immutable
class AuditEntry {
  const AuditEntry({
    required this.id,
    required this.occurredAt,
    required this.actorUserId,
    required this.actorName,
    required this.actorPosition,
    required this.actionCode,
    required this.targetTypeCode,
    this.targetId,
    this.relatedTypeCode,
    this.relatedId,
    this.success = true,
    this.errorCode,
    this.errorReason,
    this.beforeJson = const <String, dynamic>{},
    this.afterJson,
    this.beforeTruncated = false,
    this.afterTruncated = false,
  });

  /// 审计记录 id（服务端稳定标识，仅用于列表 key 与排重）。
  final String id;

  /// 发生时刻（UTC 瞬时，毫秒精度）。
  final DateTime occurredAt;

  final String actorUserId;
  final String actorName;

  /// 操作者职位快照；历史记录不随人员资料变化。
  final String actorPosition;

  final String actionCode;
  final String targetTypeCode;
  final String? targetId;
  final String? relatedTypeCode;
  final String? relatedId;

  /// 业务写入是否成功；成功/失败都必须展示文字语义。
  final bool success;

  /// 失败时的稳定安全码；成功记录应为空。
  final String? errorCode;

  /// 失败时的安全原因；成功记录应为空。
  final String? errorReason;

  /// 操作前 JSON 快照；创建操作为空对象。
  final Map<String, dynamic> beforeJson;

  /// 操作后 JSON 快照；`null` 表示触发式操作（成功记录没有可观察的新状态）。
  /// 失败记录的 after 同样为空，但由 [success] 区分，不按触发式展示。
  final Map<String, dynamic>? afterJson;

  /// 服务端是否截断了操作前快照。
  final bool beforeTruncated;

  /// 服务端是否截断了操作后快照。
  final bool afterTruncated;

  bool get isFailure => !success;

  /// 成功且没有操作后快照：触发式操作。
  bool get isTrigger => success && (afterJson == null || afterJson!.isEmpty);

  bool get hasBefore => beforeJson.isNotEmpty;

  String get resultLabel => success ? '成功' : '失败';

  /// 操作者显示名：姓名缺失时退回真实 id，不编造姓名。
  String get actorDisplayName {
    final String name = actorName.trim();
    return name.isEmpty ? actorUserId : name;
  }

  /// 职位快照显示文字：缺失时如实写「职位未知」。
  String get actorPositionLabel {
    final String position = actorPosition.trim();
    return position.isEmpty ? '职位未知' : position;
  }

  String get actionLabel => AuditAction.labelOf(actionCode);

  String get targetTypeLabel => AuditTargetType.labelOf(targetTypeCode);

  /// 目标显示值，例如「人员 #42」；GOAL_HOME 与创建失败允许没有 id。
  String get targetLabel {
    final String id = targetId?.trim() ?? '';
    return id.isEmpty ? targetTypeLabel : '$targetTypeLabel #$id';
  }

  /// 关联目标显示值；无关联时为 `null`。
  String? get relatedLabel {
    final String type = relatedTypeCode?.trim() ?? '';
    if (type.isEmpty) return null;
    final String label = AuditRelatedType.labelOf(type);
    final String id = relatedId?.trim() ?? '';
    return id.isEmpty ? label : '$label #$id';
  }

  @override
  bool operator ==(Object other) =>
      other is AuditEntry &&
      other.id == id &&
      other.occurredAt == occurredAt &&
      other.actorUserId == actorUserId &&
      other.actorName == actorName &&
      other.actorPosition == actorPosition &&
      other.actionCode == actionCode &&
      other.targetTypeCode == targetTypeCode &&
      other.targetId == targetId &&
      other.relatedTypeCode == relatedTypeCode &&
      other.relatedId == relatedId &&
      other.success == success &&
      other.errorCode == errorCode &&
      other.errorReason == errorReason &&
      other.beforeTruncated == beforeTruncated &&
      other.afterTruncated == afterTruncated &&
      mapEquals(other.beforeJson, beforeJson) &&
      _sameJson(other.afterJson, afterJson);

  @override
  int get hashCode => Object.hash(
    id,
    occurredAt,
    actorUserId,
    actorName,
    actorPosition,
    actionCode,
    targetTypeCode,
    targetId,
    relatedTypeCode,
    relatedId,
    success,
    errorCode,
    errorReason,
    beforeTruncated,
    afterTruncated,
    beforeJson.length,
    afterJson?.length,
  );

  static bool _sameJson(Map<String, dynamic>? a, Map<String, dynamic>? b) {
    if (identical(a, b)) return true;
    if (a == null || b == null) return a == null && b == null;
    return mapEquals(a, b);
  }

  @override
  String toString() =>
      'AuditEntry($id, ${actionCode.trim()}, ${targetTypeCode.trim()}, '
      '${success ? 'success' : 'failure'})';
}

/// 系统日志筛选草稿。
///
/// 日期为业务日历日（UTC 标记、仅年月日），不是 UTC 瞬时；时刻展示统一经
/// `BusinessTime` 换算。`keyword` 只保存用户输入，发送前才去首尾空白。
@immutable
class AuditFilters {
  const AuditFilters({
    this.start,
    this.end,
    this.keyword = '',
    this.action,
    this.targetType,
    this.result = AuditResultFilter.all,
  });

  final DateTime? start;
  final DateTime? end;
  final String keyword;
  final AuditAction? action;
  final AuditTargetType? targetType;
  final AuditResultFilter result;

  String get normalizedKeyword => keyword.trim();

  AuditFilters normalized() => AuditFilters(
    start: start == null ? null : _dateOnly(start!),
    end: end == null ? null : _dateOnly(end!),
    keyword: normalizedKeyword,
    action: action,
    targetType: targetType,
    result: result,
  );

  static DateTime _dateOnly(DateTime value) =>
      DateTime.utc(value.year, value.month, value.day);

  @override
  bool operator ==(Object other) =>
      other is AuditFilters &&
      other.start == start &&
      other.end == end &&
      other.normalizedKeyword == normalizedKeyword &&
      other.action == action &&
      other.targetType == targetType &&
      other.result == result;

  @override
  int get hashCode =>
      Object.hash(start, end, normalizedKeyword, action, targetType, result);

  @override
  String toString() =>
      'AuditFilters(${start?.toIso8601String()}, ${end?.toIso8601String()}, '
      'keyword: ${normalizedKeyword.isEmpty ? '-' : 'present'}, '
      'action: ${action?.code ?? '-'}, target: ${targetType?.code ?? '-'}, '
      'result: ${result.name})';
}

/// 一次系统日志分页查询。
///
/// `page` 从 0 开始，`size` 默认 20、最多 100；日期区间是闭区间的业务日历日。
@immutable
class AuditQuery {
  const AuditQuery({
    required this.filters,
    this.page = 0,
    this.size = defaultPageSize,
  });

  static const int defaultPageSize = 20;
  static const int maxPageSize = 100;

  /// 页面只允许这三档；服务端仍接受 1–100。
  static const List<int> pageSizeOptions = <int>[20, 50, 100];

  final AuditFilters filters;
  final int page;
  final int size;

  AuditQuery withPage(int page) =>
      AuditQuery(filters: filters, page: page, size: size);

  AuditQuery withSize(int size) =>
      AuditQuery(filters: filters, page: 0, size: size);

  @override
  bool operator ==(Object other) =>
      other is AuditQuery &&
      other.filters == filters &&
      other.page == page &&
      other.size == size;

  @override
  int get hashCode => Object.hash(filters, page, size);

  @override
  String toString() => 'AuditQuery($filters, page: $page, size: $size)';
}

/// 服务端一页系统日志。
@immutable
class AuditPage {
  const AuditPage({
    required this.items,
    required this.page,
    required this.size,
    required this.total,
    required this.last,
  });

  /// 按服务端稳定排序原样呈现，不在本地重排。
  final List<AuditEntry> items;

  final int page;
  final int size;
  final int total;

  /// 服务端显式末页判据；不以本页条数猜末页。
  final bool last;

  bool get isEmpty => items.isEmpty;

  @override
  bool operator ==(Object other) =>
      other is AuditPage &&
      other.page == page &&
      other.size == size &&
      other.total == total &&
      other.last == last &&
      _sameItems(other.items, items);

  @override
  int get hashCode => Object.hash(page, size, total, last, items.length);

  static bool _sameItems(List<AuditEntry> a, List<AuditEntry> b) {
    if (identical(a, b)) return true;
    if (a.length != b.length) return false;
    for (int i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  @override
  String toString() =>
      'AuditPage(${items.length} items, page: $page, total: $total, last: $last)';
}

/// 系统日志读取的失败分类。
///
/// 权限拒绝、准入拒绝、未认证、未连接、网络与读取失败必须可区分，不把失败
/// 冒充成空列表。
enum AuditFailureKind {
  /// 服务端 `FORBIDDEN`：当前账号没有 `mng:view:audt`。
  forbidden,

  /// 管理端准入被拒（例如会话降级）。
  admissionDenied,

  /// 凭据缺失或失效。
  unauthenticated,

  /// 未连接真实数据源。
  backendUnavailable,

  network,
  timeout,
  server,
  validation,
  malformedResponse,
  unknown;

  bool get isDenied =>
      this == forbidden || this == admissionDenied || this == unauthenticated;
}

/// 一次系统日志读取失败的如实描述。
@immutable
class AuditFailure implements Exception {
  const AuditFailure(this.kind, {this.message});

  final AuditFailureKind kind;
  final String? message;

  String get description {
    final String? custom = message?.trim();
    if (custom != null && custom.isNotEmpty) return custom;
    return switch (kind) {
      AuditFailureKind.forbidden => '当前账号没有查看系统日志的权限。',
      AuditFailureKind.admissionDenied => '当前账号暂时无法使用管理端。',
      AuditFailureKind.unauthenticated => '登录状态已失效，请重新登录。',
      AuditFailureKind.backendUnavailable => '系统日志暂时无法读取，请稍后重试。',
      AuditFailureKind.network => '网络不可用，请稍后重试。',
      AuditFailureKind.timeout => '读取时间过长，请稍后重试。',
      AuditFailureKind.server => '服务暂时不可用，请稍后重试。',
      AuditFailureKind.validation => '筛选条件未通过校验。',
      AuditFailureKind.malformedResponse => '服务返回的数据无法识别，请稍后重试。',
      AuditFailureKind.unknown => '读取系统日志失败，请稍后重试。',
    };
  }

  @override
  String toString() => 'AuditFailure(${kind.name}, $message)';
}
