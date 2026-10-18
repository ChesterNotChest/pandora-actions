/// 管理端目标（公司十大目标 / 目标池）的应用层视图模型与失败类型。
///
/// 这里**不是** API DTO，也不参与任何序列化：页面自有端口返回这些视图数据，
/// 真实适配器由后端契约到位后基于生成客户端实现（当前为空，见 coverage 未完成项）。
library;

import 'package:flutter/foundation.dart';

/// 目标状态。目标只有「进行中」「已归档」两态。
///
/// 明确**不是**任务的四状态（待审核 / 已驳回 / 进行中 / 已关闭）：
/// 页面不得借用任务状态表达目标，也不得新增审批态。
enum GoalStatus {
  ongoing('进行中'),
  archived('已归档');

  const GoalStatus(this.label);

  /// 完整状态名称，必须与状态一起显示，不靠颜色单独表意。
  final String label;

  bool get isOngoing => this == GoalStatus.ongoing;
}

/// 一条目标的展示视图模型。
///
/// 字段只覆盖 `backend--goal` 已确认的目标原文、创建者、最近编辑时间与两态状态；
/// 不引入期限、紧急度等未确认字段。
@immutable
class AdminGoal {
  const AdminGoal({
    required this.id,
    required this.text,
    required this.creatorId,
    required this.creatorName,
    required this.lastEditedAt,
    required this.status,
  });

  final String id;
  final String text;
  final String creatorId;

  /// 创建者显示名（由适配器解析；页面不猜、不拼假名）。
  final String creatorName;
  final DateTime lastEditedAt;
  final GoalStatus status;

  bool get isOngoing => status.isOngoing;

  AdminGoal copyWith({
    String? text,
    String? creatorName,
    DateTime? lastEditedAt,
    GoalStatus? status,
  }) {
    return AdminGoal(
      id: id,
      text: text ?? this.text,
      creatorId: creatorId,
      creatorName: creatorName ?? this.creatorName,
      lastEditedAt: lastEditedAt ?? this.lastEditedAt,
      status: status ?? this.status,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AdminGoal &&
          other.id == id &&
          other.text == text &&
          other.creatorId == creatorId &&
          other.creatorName == creatorName &&
          other.lastEditedAt == lastEditedAt &&
          other.status == status;

  @override
  int get hashCode =>
      Object.hash(id, text, creatorId, creatorName, lastEditedAt, status);

  @override
  String toString() => 'AdminGoal($id, ${status.label})';
}

/// 一页目标集合。
///
/// [hasMore] 由后端显式给出，页面不以条数猜末页。
@immutable
class GoalPage {
  const GoalPage({required this.items, required this.hasMore, this.total});

  static const GoalPage empty = GoalPage(items: <AdminGoal>[], hasMore: false);

  final List<AdminGoal> items;
  final bool hasMore;
  final int? total;
}

/// 归档一次提交的结果：状态变更与展示配置在同一事务内生效后的权威结果。
@immutable
class GoalArchiveOutcome {
  const GoalArchiveOutcome({
    required this.archivedGoal,
    required this.displayConfig,
  });

  final AdminGoal archivedGoal;

  /// 归档提交后仍有效的展示配置（已按序、已剔除被归档目标、紧凑无空位）。
  final List<AdminGoal> displayConfig;
}

/// 职位（应用层展示语义）。
///
/// 与 `backend--user` 的职位集合同名；这里的取值只用于**页面展示裁剪**，
/// 真实放行一律以服务端按 `backend--role-permission` 的判定为准。
enum AdminGoalRole {
  admin('管理员'),
  founder('创始人'),
  departmentHead('部门老总'),
  teamLead('团队长'),
  employee('员工'),
  unknown('未知职位');

  const AdminGoalRole(this.label);

  final String label;

  /// 宽松解析服务端职位名（中文标签或既有英文名）；无法识别返回 null。
  static AdminGoalRole? tryParse(Object? raw) {
    if (raw is AdminGoalRole) return raw;
    if (raw == null) return null;
    final text = raw.toString().trim();
    if (text.isEmpty) return null;
    for (final role in AdminGoalRole.values) {
      if (role.label == text || role.name == text) return role;
    }
    final normalized = text.replaceAll(RegExp(r'[\s_\-]'), '').toLowerCase();
    switch (normalized) {
      case 'admin':
      case 'administrator':
      case '管理员':
        return AdminGoalRole.admin;
      case 'founder':
      case '创始人':
        return AdminGoalRole.founder;
      case 'depthead':
      case 'departmenthead':
      case '部门老总':
        return AdminGoalRole.departmentHead;
      case 'teamlead':
      case 'teamleader':
      case '团队长':
        return AdminGoalRole.teamLead;
      case 'staff':
      case 'employee':
      case '员工':
        return AdminGoalRole.employee;
      default:
        return null;
    }
  }
}

/// 当前查看者对目标资源的放行事实（由适配器/会话提供）。
@immutable
class AdminGoalAccess {
  const AdminGoalAccess({
    required this.role,
    required this.canView,
    required this.canEdit,
    this.viewerId,
    this.viewerName,
  });

  /// 尚未确认身份与放行事实时的未知态：既不查看也不写入。
  const AdminGoalAccess.unknown()
    : role = AdminGoalRole.unknown,
      canView = false,
      canEdit = false,
      viewerId = null,
      viewerName = null;

  final AdminGoalRole role;
  final bool canView;

  /// 目标增改（新建 / 编辑原文 / 归档 / 展示配置）。
  final bool canEdit;
  final String? viewerId;
  final String? viewerName;

  bool get isKnown => role != AdminGoalRole.unknown;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AdminGoalAccess &&
          other.role == role &&
          other.canView == canView &&
          other.canEdit == canEdit &&
          other.viewerId == viewerId &&
          other.viewerName == viewerName;

  @override
  int get hashCode => Object.hash(role, canView, canEdit, viewerId, viewerName);
}

/// 职位 → 目标资源能力的页面级裁剪。
///
/// 依据 `backend--role-permission` 矩阵的 `goal` 列：五种职位均可查看；
/// 仅管理员与创始人可增改（部门老总、团队长、员工为拦截）。
/// 这是**展示裁剪与本地拒绝**，绝不替代服务端授权：不因页面可达而放行。
class GoalPermissionPolicy {
  const GoalPermissionPolicy._();

  static bool roleMayView(AdminGoalRole role) => role != AdminGoalRole.unknown;

  static bool roleMayEdit(AdminGoalRole role) =>
      role == AdminGoalRole.admin || role == AdminGoalRole.founder;

  /// 把适配器给出的放行事实按职位再裁剪一次：
  /// 已确认身份且获查看 → 可查看；获增改且职位在管理/创始范围 → 可配置与写入。
  static AdminGoalAccess effective(AdminGoalAccess raw) {
    final known = raw.isKnown;
    return AdminGoalAccess(
      role: raw.role,
      canView: raw.canView && known && roleMayView(raw.role),
      canEdit: raw.canEdit && known && roleMayEdit(raw.role),
      viewerId: raw.viewerId,
      viewerName: raw.viewerName,
    );
  }
}

/// 一段数据区（池 / 展示配置 / 归档列表）的读取阶段。
enum GoalListPhase { idle, loading, ready, failed, denied }

/// 失败分类。语义与 `standard--backend-server-foundation` 的错误族对齐，
/// 但这里是页面自有的应用层分类，不是后端 code 的复制品。
enum GoalFailureKind {
  /// 未接入真实后端适配器：必须显式失败，不能当空结果或成功。
  backendUnavailable,
  unauthenticated,
  denied,
  notFound,
  validation,
  conflict,
  network,
  unexpected,
}

/// 可展示的失败：既有分类也有明确文字（失败必须同时有文字说明）。
@immutable
class GoalFailure implements Exception {
  const GoalFailure(this.kind, this.message, {this.fieldErrors = const {}});

  final GoalFailureKind kind;
  final String message;

  /// 字段级错误（如目标原文缺失），用于聚焦到具体输入项。
  final Map<String, String> fieldErrors;

  bool get isDenied =>
      kind == GoalFailureKind.denied || kind == GoalFailureKind.unauthenticated;

  bool get isUnavailable => kind == GoalFailureKind.backendUnavailable;

  /// 把任意异常归一化为可展示失败，不向界面泄漏堆栈或异常类名。
  static GoalFailure from(Object error) {
    if (error is GoalFailure) {
      return error;
    }
    return const GoalFailure(GoalFailureKind.unexpected, '操作未能完成，请稍后重试');
  }

  @override
  String toString() => 'GoalFailure(${kind.name}): $message';
}

/// 默认（未接入数据源）实现抛出的失败。
///
/// 页面默认实现只报这一个失败：不返回空集合、不返回假数据、不假装保存成功。
/// 对外文字保持产品口径（说明「暂时读不到/存不上」），不向用户暴露接入方式与实现细节。
class BackendUnavailableException extends GoalFailure {
  const BackendUnavailableException([String message = defaultMessage])
    : super(GoalFailureKind.backendUnavailable, message);

  static const String defaultMessage = '暂时无法完成该操作，请稍后重试';

  static const String readMessage = '暂时无法读取目标数据，请稍后重试';

  static const String writeMessage = '暂时无法保存目标数据，请稍后重试';
}

/// 目标原文校验：只按已确认的「原文缺失」判定，不新增未确认的长度限制。
class GoalTextValidator {
  const GoalTextValidator._();

  static const String emptyMessage = '请输入目标原文';

  static String? validate(String? value) {
    if (value == null || value.trim().isEmpty) {
      return emptyMessage;
    }
    return null;
  }
}

/// 展示配置的本地规则：最多十条、单一出现、紧凑前移、不自动补位。
///
/// 纯函数，便于独立于控件验证；真实约束仍以后端 `VALIDATION_FAILED` 为准。
class GoalDisplayConfigPolicy {
  const GoalDisplayConfigPolicy._();

  /// 公司十大目标最多十条。
  static const int maxEntries = 10;

  /// 移出一条后的紧凑名单：后续条目整体前移，不留中间空位，
  /// **不**自动选择其它目标补足十条。
  static List<String> without(List<String> ids, String removedId) {
    return <String>[
      for (final id in ids)
        if (id != removedId) id,
    ];
  }

  /// 去重保序，并剔除不再是「进行中」的目标标识。
  static List<String> sanitize(
    List<String> ids, {
    required Set<String> selectableIds,
  }) {
    final seen = <String>{};
    final result = <String>[];
    for (final id in ids) {
      if (selectableIds.contains(id) && seen.add(id)) {
        result.add(id);
      }
    }
    return result;
  }

  /// 名单是否合法：不超过十条且无重复。
  static bool isValidSelection(List<String> ids) {
    if (ids.length > maxEntries) {
      return false;
    }
    return ids.toSet().length == ids.length;
  }

  /// 在保持既有顺序的前提下追加新选目标（已选中的不再重复）。
  static List<String> appendNew(List<String> current, Iterable<String> added) {
    final result = <String>[...current];
    for (final id in added) {
      if (!result.contains(id)) {
        result.add(id);
      }
    }
    return result;
  }

  /// 拖动/键盘重排：把 [from] 移到 [to]（同一列表内，越界返回 null）。
  static List<String>? reorder(List<String> ids, int from, int to) {
    if (from < 0 || from >= ids.length) {
      return null;
    }
    if (to < 0 || to >= ids.length) {
      return null;
    }
    if (from == to) {
      return List<String>.from(ids);
    }
    final result = List<String>.from(ids);
    final moved = result.removeAt(from);
    result.insert(to, moved);
    return result;
  }
}
