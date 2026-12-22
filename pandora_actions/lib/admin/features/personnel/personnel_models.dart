// 人员管理的应用层视图数据。
//
// **这不是 API DTO，也不参与序列化**：生产入口已接入真实适配器；独立控件未注入时，页面不猜端点、
// 不手写请求/响应形状。这里只描述页面要呈现与提交的字段，真实适配器由服务端
// 派生契约生成后再实现（见 `.cache/frontend-implementation/contracts/frontend--admin-personnel.md`）。
//
// 字段闭集取自 `backend--user`「用户记录职位联系信息与个人信息」：
// 用户 id、姓名、身份证号、邮箱、生日、职位名、电话号码、MBTI。本轮**没有职称字段**，
// 部门与团队归属由关系表承载，不并入本页资料形状。年龄已删除：它是生日的派生值，
// 两者同存必然漂移。

import 'package:flutter/foundation.dart';

import 'employee_contract_models.dart';

/// 从人员工作区进入组织维护，携带当前人员及组织上下文。
typedef OpenOrganizationForPersonnel = Future<void> Function({
  String? userId,
  String? departmentId,
  String? teamId,
});

/// 职位名 —— `backend--user`「职位集合与分层」的固定五值闭集。
///
/// 层级：管理员 = 创始人 > 部门老总 > 团队长 > 员工；管理员与创始人是两个独立取值。
enum PositionName {
  /// 管理员 —— 用户资源完全放行。
  admin('管理员', 4),

  /// 创始人 —— 与管理员同级，但仍是独立取值。
  founder('创始人', 4),

  /// 部门老总。
  departmentHead('部门老总', 3),

  /// 团队长。
  teamLead('团队长', 2),

  /// 员工。
  staff('员工', 1);

  const PositionName(this.label, this.rank);

  /// 界面显示用的完整职位名。
  final String label;

  /// 层级序：仅用于比较上下级，不用于授权判定。
  final int rank;

  /// 是否为管理员取值。
  bool get isAdmin => this == PositionName.admin;

  /// 宽松解析后端既有字面量；无法识别返回 `null` —— 不猜测、不落到默认职位。
  static PositionName? tryParse(Object? raw) {
    if (raw is PositionName) return raw;
    if (raw == null) return null;

    final String text = raw.toString().trim();
    if (text.isEmpty) return null;

    for (final PositionName position in PositionName.values) {
      if (position.name == text || position.label == text) return position;
    }

    final String normalized = text
        .replaceAll(RegExp(r'[\s_\-]'), '')
        .toLowerCase();
    switch (normalized) {
      case 'admin':
      case 'administrator':
      case '管理员':
        return PositionName.admin;
      case 'founder':
      case '创始人':
        return PositionName.founder;
      case 'departmenthead':
      case 'depthead':
      case 'departmentmanager':
      case '部门老总':
      case '老总':
        return PositionName.departmentHead;
      case 'teamlead':
      case 'teamleader':
      case 'leader':
      case '团队长':
      case '队长':
        return PositionName.teamLead;
      case 'staff':
      case 'employee':
      case 'member':
      case '员工':
        return PositionName.staff;
      default:
        return null;
    }
  }
}

/// 人员状态 —— 「离职」以 `DISABLED` 表达，记录保留、不从存储移除。
enum PersonnelStatus {
  /// 在职。
  active('在职'),

  /// 已离职（后端字面量 `DISABLED`）。
  disabled('已离职');

  const PersonnelStatus(this.label);

  /// 界面显示用的状态名称。状态不得只靠颜色表意。
  final String label;

  /// 宽松解析后端既有字面量；无法识别返回 `null`，不把未知状态伪装成在职。
  static PersonnelStatus? tryParse(Object? raw) {
    if (raw is PersonnelStatus) return raw;
    if (raw == null) return null;

    final String text = raw.toString().trim();
    if (text.isEmpty) return null;

    for (final PersonnelStatus status in PersonnelStatus.values) {
      if (status.name == text || status.label == text) return status;
    }

    final String normalized = text
        .replaceAll(RegExp(r'[\s_\-]'), '')
        .toLowerCase();
    switch (normalized) {
      case 'active':
      case 'enabled':
      case '在职':
        return PersonnelStatus.active;
      case 'disabled':
      case 'inactive':
      case '离职':
      case '已离职':
      case '停用':
        return PersonnelStatus.disabled;
      default:
        return null;
    }
  }
}

/// MBTI —— 标准四维二分的**完整 16 型**。
///
/// `backend--user` 把 MBTI 列为用户记录字段但未列举取值，这里给出完整枚举作为
/// 合法输入集合，不额外添加“只允许某几型”的假限制；未填填写留空（`null`）。
enum MbtiType {
  istj('ISTJ'),
  isfj('ISFJ'),
  infj('INFJ'),
  intj('INTJ'),
  istp('ISTP'),
  isfp('ISFP'),
  infp('INFP'),
  intp('INTP'),
  estp('ESTP'),
  esfp('ESFP'),
  enfp('ENFP'),
  entp('ENTP'),
  estj('ESTJ'),
  esfj('ESFJ'),
  enfj('ENFJ'),
  entj('ENTJ');

  const MbtiType(this.label);

  /// 四字母类型名。
  final String label;

  /// 宽松解析（大小写与首尾空白不敏感）；未识别返回 `null`，不截断、不猜后缀。
  static MbtiType? tryParse(Object? raw) {
    if (raw is MbtiType) return raw;
    if (raw == null) return null;

    final String text = raw.toString().trim().toUpperCase();
    if (text.isEmpty) return null;

    for (final MbtiType type in MbtiType.values) {
      if (type.label == text) return type;
    }
    return null;
  }
}

/// 人员资料的读取形状（列表行与详情共用同一份字段闭集）。
@immutable
class Personnel {
  const Personnel({
    required this.id,
    required this.name,
    this.username = '',
    this.idCard = '',
    this.email = '',
    this.birthday,
    required this.position,
    required this.phone,
    this.mbti,
    this.status = PersonnelStatus.active,
  });

  /// 用户 id。
  final String id;

  /// 姓名 —— 身份字段，权限矩阵之外收紧为**仅管理员可改**。
  final String name;

  /// 登录名（新增人员时由管理员填写；服务端返回的稳定身份字段）。
  final String username;

  /// 身份证号 —— 身份字段，仅管理员可改。空串表示未登记；
  /// 只在详情呈现，列表不展示。
  final String idCard;

  /// 邮箱；空串表示未登记。
  final String email;

  /// 生日；`null` 表示未登记。资料更新中的 `null` 表示保留原值，
  /// 生日没有「清除」语义（与电话的空串清除不同）。
  final DateTime? birthday;

  /// 职位名。
  final PositionName position;

  /// 电话号码 —— 原样文本，不做整数转换，保留前导零与国际区号。
  /// 空串表示未填写。
  final String phone;

  /// MBTI；`null` 表示未填写。
  final MbtiType? mbti;

  /// 在职 / 已离职。离职只改状态，记录保留。
  final PersonnelStatus status;

  /// 是否已离职。
  bool get isDisabled => status == PersonnelStatus.disabled;

  bool get isRoot =>
      position == PositionName.admin || position == PositionName.founder;

  Personnel copyWith({
    String? id,
    String? name,
    String? username,
    String? idCard,
    String? email,
    DateTime? birthday,
    PositionName? position,
    String? phone,
    MbtiType? mbti,
    bool clearMbti = false,
    PersonnelStatus? status,
  }) {
    return Personnel(
      id: id ?? this.id,
      name: name ?? this.name,
      username: username ?? this.username,
      idCard: idCard ?? this.idCard,
      email: email ?? this.email,
      // 生日没有清除语义：copyWith 的 null 一律表示保留原值，
      // 不用 1900-01-01 等哨兵代替未填写。
      birthday: birthday ?? this.birthday,
      position: position ?? this.position,
      phone: phone ?? this.phone,
      mbti: clearMbti ? null : (mbti ?? this.mbti),
      status: status ?? this.status,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is Personnel &&
        other.id == id &&
        other.name == name &&
        other.username == username &&
        other.idCard == idCard &&
        other.email == email &&
        other.birthday == birthday &&
        other.position == position &&
        other.phone == phone &&
        other.mbti == mbti &&
        other.status == status;
  }

  @override
  int get hashCode => Object.hash(
    id,
    name,
    username,
    idCard,
    email,
    birthday,
    position,
    phone,
    mbti,
    status,
  );

  @override
  String toString() =>
      'Personnel($id, $name, $username, '
      '${idCard.isEmpty ? '未登记' : idCard}, '
      '${email.isEmpty ? '未登记' : email}, '
      '${birthday == null ? '未登记' : birthday.toString()}, '
      '${position.label}, $phone, '
      '${mbti?.label ?? '未填写'}, ${status.label})';
}

/// 人员写入形状（新增与变更共用）。
///
/// **没有密码字段**：`backend--user` 要求资料编辑不得接受或改写他人密码，
/// 初始密码由系统生成、重置是独立授权动作。这里用类型保证页面无法提交密码。
///
/// **没有生日字段**：生日只从身份证号推导，不是可独立提交的写入形状。
/// 创建时身份证号必填；编辑原空账号可保持原值；邮箱与电话可空并以空串表示清除。
@immutable
class PersonnelDraft {
  const PersonnelDraft({
    this.username = '',
    required this.name,
    this.idCard = '',
    this.email = '',
    required this.phone,
    this.mbti,
    this.firstContract,
  });

  /// 登录名：新增时服务端必填；编辑时身份字段不可改写，适配器不会提交它。
  final String username;

  /// 姓名与身份证号是身份字段：契约与管理端都只允许管理员改写。
  final String name;
  final String idCard;

  final String email;

  final String phone;
  final MbtiType? mbti;
  final EmployeeContractDraft? firstContract;

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is PersonnelDraft &&
        other.name == name &&
        other.username == username &&
        other.idCard == idCard &&
        other.email == email &&
        other.phone == phone &&
        other.mbti == mbti &&
        other.firstContract == firstContract;
  }

  @override
  int get hashCode =>
      Object.hash(username, name, idCard, email, phone, mbti, firstContract);

  @override
  String toString() =>
      'PersonnelDraft(hasFirstContract: ${firstContract != null})';
}

/// 系统生成的初始密码 / 重置密码 —— **一次性交付**。
///
/// 只允许在完成动作的那一次呈现给操作者用于交付；不得写入列表、详情、
/// 缓存或任何再次读出的路径。交付通道不使用邮箱或短信。
@immutable
class OneTimeCredential {
  const OneTimeCredential({required this.userId, required this.password});

  /// 交付对象。
  final String userId;

  /// 系统生成的密码原文（仅此一次可见）。
  final String password;

  /// 是否是一份可交付的凭据。
  bool get isUsable => password.trim().isNotEmpty;

  @override
  String toString() => 'OneTimeCredential($userId, <一次性凭据，不参与日志与回显>)';
}

/// 新增人员的结果：新记录 + 一次性初始密码。
@immutable
class PersonnelCreation {
  const PersonnelCreation({required this.personnel, required this.credential});

  final Personnel personnel;
  final OneTimeCredential credential;
}

/// 分页读取结果。
@immutable
class PersonnelSlice {
  const PersonnelSlice({
    required this.items,
    required this.hasMore,
    this.total,
  });

  final List<Personnel> items;

  /// 是否还有下一页 —— 末页由服务端显式给出，不以条数猜。
  final bool hasMore;

  /// 符合条件的总数（服务端给出时才有）。
  final int? total;
}

/// 列表状态筛选。
enum PersonnelStatusFilter {
  /// 全部（含已离职；离职记录保留且仍可查看）。
  all('全部'),

  /// 仅在职。
  active('在职'),

  /// 仅已离职。
  disabled('已离职');

  const PersonnelStatusFilter(this.label);

  final String label;

  /// 该筛选是否接受给定状态。
  bool accepts(PersonnelStatus status) {
    switch (this) {
      case PersonnelStatusFilter.all:
        return true;
      case PersonnelStatusFilter.active:
        return status == PersonnelStatus.active;
      case PersonnelStatusFilter.disabled:
        return status == PersonnelStatus.disabled;
    }
  }
}

enum PersonnelSortColumn { realName, position, username, phone, status }

enum PersonnelSortDirection { asc, desc }

/// 列表查询条件；指纹变化时分页控制器重建，避免新旧分页混在一起。
@immutable
class PersonnelQuery {
  const PersonnelQuery({
    this.keyword = '',
    this.status = PersonnelStatusFilter.all,
    this.nameContains = '',
    this.usernameContains = '',
    this.phoneContains = '',
    this.positions = const {},
    this.statuses = const {},
    this.sortBy,
    this.sortDirection,
  });

  /// 关键字 —— 服务端在姓名、登录名与电话号码上做不区分大小写的字面 OR。
  /// 页面只做首尾空白裁剪，不拆分关键词，也不搜索用户编号/职位。
  final String keyword;

  /// 提交给服务端前的规范化关键词：只裁剪首尾空白，保留内部字符原样。
  String get normalizedKeyword => keyword.trim();

  /// 状态筛选。
  final PersonnelStatusFilter status;

  final String nameContains;
  final String usernameContains;
  final String phoneContains;
  final Set<PositionName> positions;
  final Set<PersonnelStatus> statuses;
  final PersonnelSortColumn? sortBy;
  final PersonnelSortDirection? sortDirection;

  bool get isValid =>
      normalizedKeyword.runes.length <= 128 &&
      nameContains.trim().runes.length <= 32 &&
      usernameContains.trim().runes.length <= 64 &&
      phoneContains.trim().runes.length <= 32 &&
      ((sortBy == null) == (sortDirection == null));

  PersonnelQuery get normalized => copyWith(
    keyword: normalizedKeyword,
    nameContains: nameContains.trim(),
    usernameContains: usernameContains.trim(),
    phoneContains: phoneContains.trim(),
    positions: Set.unmodifiable(positions),
    statuses: Set.unmodifiable(statuses),
  );

  /// 是否带任何筛选条件。
  bool get hasFilters =>
      normalizedKeyword.isNotEmpty ||
      status != PersonnelStatusFilter.all ||
      nameContains.trim().isNotEmpty ||
      usernameContains.trim().isNotEmpty ||
      phoneContains.trim().isNotEmpty ||
      positions.isNotEmpty ||
      statuses.isNotEmpty;

  PersonnelQuery copyWith({
    String? keyword,
    PersonnelStatusFilter? status,
    String? nameContains,
    String? usernameContains,
    String? phoneContains,
    Set<PositionName>? positions,
    Set<PersonnelStatus>? statuses,
    PersonnelSortColumn? sortBy,
    PersonnelSortDirection? sortDirection,
    bool clearSort = false,
  }) {
    return PersonnelQuery(
      keyword: keyword ?? this.keyword,
      status: status ?? this.status,
      nameContains: nameContains ?? this.nameContains,
      usernameContains: usernameContains ?? this.usernameContains,
      phoneContains: phoneContains ?? this.phoneContains,
      positions: positions ?? this.positions,
      statuses: statuses ?? this.statuses,
      sortBy: clearSort ? null : (sortBy ?? this.sortBy),
      sortDirection: clearSort ? null : (sortDirection ?? this.sortDirection),
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is PersonnelQuery &&
        other.normalizedKeyword == normalizedKeyword &&
        other.status == status &&
        other.nameContains.trim() == nameContains.trim() &&
        other.usernameContains.trim() == usernameContains.trim() &&
        other.phoneContains.trim() == phoneContains.trim() &&
        setEquals(other.positions, positions) &&
        setEquals(other.statuses, statuses) &&
        other.sortBy == sortBy &&
        other.sortDirection == sortDirection;
  }

  @override
  int get hashCode => Object.hash(
    normalizedKeyword,
    status,
    nameContains.trim(),
    usernameContains.trim(),
    phoneContains.trim(),
    Object.hashAllUnordered(positions),
    Object.hashAllUnordered(statuses),
    sortBy,
    sortDirection,
  );

  @override
  String toString() => 'PersonnelQuery($normalizedKeyword, ${status.label})';
}

/// 当前操作者 —— 来自会话的身份与职位事实，**不是** 客户端授权结论。
///
/// 页面只用它决定「是否提供写动作入口」，服务端仍按 `backend--role-permission`
/// 独立授权；可见性不代替服务端校验。
@immutable
class PersonnelOperator {
  const PersonnelOperator({
    required this.id,
    required this.name,
    required this.position,
  });

  /// 身份未知（尚未接入会话，或会话未提供职位）。
  const PersonnelOperator.unknown() : id = '', name = '', position = null;

  final String id;
  final String name;
  final PositionName? position;

  /// 是否取得了职位事实。
  bool get isKnown => position != null;

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is PersonnelOperator &&
        other.id == id &&
        other.name == name &&
        other.position == position;
  }

  @override
  int get hashCode => Object.hash(id, name, position);
}

/// 本页的页面级权限事实，按 `backend--role-permission` 的 `user` 资源准则派生。
///
/// - `user` 看：矩阵对所有职位「完全放行」→ [canView] 为真，未认证由服务端统一拒绝，
///   页面不用「藏起来」代替认证；
/// - `user` 改：仅管理员「完全放行」，其余职位「自己」→ 在人员管理页面对他人资料
///   只读，[canManageOthers] 仅管理员为真；
/// - 重置他人密码的资格引用用户增改准则（`backend--role-permission` 边界），
///   因此 [canResetOthersPassword] 与 [canManageOthers] 一致，且仍是独立动作。
@immutable
class PersonnelAccess {
  const PersonnelAccess({
    required this.canView,
    required this.canManageOthers,
    required this.canResetOthersPassword,
  });

  /// 由操作者职位派生。
  factory PersonnelAccess.forOperator(PersonnelOperator viewer) {
    final bool admin = viewer.position?.isAdmin ?? false;
    return PersonnelAccess(
      canView: true,
      canManageOthers: admin,
      canResetOthersPassword: admin,
    );
  }

  /// 只读（可查看、不可管理他人）。
  static const PersonnelAccess readOnly = PersonnelAccess(
    canView: true,
    canManageOthers: false,
    canResetOthersPassword: false,
  );

  /// 明确无查看权限（服务端拒绝时由失败类型表达；这里供嵌入方显式声明）。
  static const PersonnelAccess denied = PersonnelAccess(
    canView: false,
    canManageOthers: false,
    canResetOthersPassword: false,
  );

  /// 是否可查看人员资料。
  final bool canView;

  /// 是否可新增、变更、停用**他人**记录。
  final bool canManageOthers;

  /// 是否可重置**他人**密码（独立授权动作）。
  final bool canResetOthersPassword;

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is PersonnelAccess &&
        other.canView == canView &&
        other.canManageOthers == canManageOthers &&
        other.canResetOthersPassword == canResetOthersPassword;
  }

  @override
  int get hashCode =>
      Object.hash(canView, canManageOthers, canResetOthersPassword);
}

/// 可定位到字段的校验/失败目标。
enum PersonnelField {
  username('登录名'),
  name('姓名'),
  idCard('身份证号'),
  email('邮箱'),
  birthday('生日'),
  position('职位'),
  phone('电话号码'),
  mbti('MBTI');

  const PersonnelField(this.label);

  final String label;
}

/// 本页失败类别 —— 与 `backend--user`「用户业务失败映射到稳定错误码」一一对应。
enum PersonnelFailureKind {
  /// 尚未连接真实后端（业务契约缺失时的显式失败，不是空结果）。
  backendUnavailable,

  /// 未认证 / 会话失效（`UNAUTHENTICATED`）。
  unauthenticated,

  /// 已认证但无权限（`FORBIDDEN`）。
  forbidden,

  /// 已认证但当前职位不再具备**管理端准入**（`frontend--admin-shell`「降级后退出管理端」）。
  ///
  /// 与普通业务 `FORBIDDEN` 分开：本类别由页面上报外壳清除管理端登录态并返回登录页，
  /// 普通权限不足不得上报（否则会误退出管理端）。
  admissionDenied,

  /// 目标不存在（`NOT_FOUND`）。
  notFound,

  /// 字段或取值非法（`VALIDATION_FAILED`）。
  validationFailed,

  /// 并发写入冲突（`STATE_CONFLICT`）。
  stateConflict,

  /// 频控拒绝（`RATE_LIMITED`）。
  rateLimited,

  /// 持久化或事务失败（`INTERNAL_ERROR`）。
  internalError,

  /// 读取超时。
  timeout,

  /// 请求已被取消 / 已被更新的请求取代（过期响应）。
  cancelled,
}

/// 页面统一失败类型。
///
/// 文案统一且不携带对象存在性、名称、数量或归属，避免通过错误细节枚举无权对象。
class PersonnelFailure implements Exception {
  const PersonnelFailure(
    this.kind, {
    this.message,
    this.fieldErrors = const <PersonnelField, String>{},
    this.contractFieldErrors = const <EmployeeContractField, String>{},
    this.existingPerson,
  });

  /// 失败类别。
  final PersonnelFailureKind kind;

  /// 可选的具体说明（仍不得暴露无权对象的细节）。
  final String? message;

  /// 字段级错误（`VALIDATION_FAILED` 时可用于表单定位）。
  final Map<PersonnelField, String> fieldErrors;
  final Map<EmployeeContractField, String> contractFieldErrors;

  /// Only an authorized duplicate-identity response may supply this person.
  final Personnel? existingPerson;

  /// 面向用户的统一文案。
  String get userMessage {
    final String? detail = message?.trim();
    if (detail != null && detail.isNotEmpty) return detail;
    switch (kind) {
      case PersonnelFailureKind.backendUnavailable:
        return '暂时无法访问人员数据，请稍后重试。';
      case PersonnelFailureKind.unauthenticated:
        return '登录状态已失效，请重新登录后再试。';
      case PersonnelFailureKind.forbidden:
        return '没有执行该操作的权限。';
      case PersonnelFailureKind.admissionDenied:
        return '管理端登录资格已失效，请重新登录。';
      case PersonnelFailureKind.notFound:
        return '该人员记录不存在或已被移除。';
      case PersonnelFailureKind.validationFailed:
        return '请检查表单中标出的内容。';
      case PersonnelFailureKind.stateConflict:
        return '该记录刚被其他操作修改，请刷新后重试。';
      case PersonnelFailureKind.rateLimited:
        return '操作过于频繁，请稍后再试。';
      case PersonnelFailureKind.internalError:
        return '服务暂时不可用，请稍后重试。';
      case PersonnelFailureKind.timeout:
        return '操作超时，请重试。';
      case PersonnelFailureKind.cancelled:
        return '操作已取消，请重试。';
    }
  }

  /// 是否属于「已认证但无权 / 未认证」——用于呈现权限态而非一般失败。
  bool get isDenied =>
      kind == PersonnelFailureKind.forbidden ||
      kind == PersonnelFailureKind.unauthenticated ||
      kind == PersonnelFailureKind.admissionDenied;

  /// 是否为「后端不可用」——联调未完成时的显式失败。
  bool get isUnavailable => kind == PersonnelFailureKind.backendUnavailable;

  /// 是否值得重试（不会因为重试而改变业务结论的失败不在此列）。
  bool get isRetryable {
    switch (kind) {
      case PersonnelFailureKind.backendUnavailable:
      case PersonnelFailureKind.internalError:
      case PersonnelFailureKind.timeout:
      case PersonnelFailureKind.stateConflict:
        return true;
      case PersonnelFailureKind.unauthenticated:
      case PersonnelFailureKind.forbidden:
      case PersonnelFailureKind.admissionDenied:
      case PersonnelFailureKind.notFound:
      case PersonnelFailureKind.validationFailed:
      case PersonnelFailureKind.rateLimited:
      case PersonnelFailureKind.cancelled:
        return false;
    }
  }

  @override
  String toString() => 'PersonnelFailure(${kind.name}: $userMessage)';
}
