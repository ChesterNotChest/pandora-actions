import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// 管理端职位。取值与 `backend--user` 的职位集合一致。
///
/// 本规格**不实现**“职位 → 管理端准入”的判定：准入由服务端签发并在管理端
/// 请求时给出结果，前端只如实展示与响应（见 [AdminSessionPort]）。
/// 因此本文件不含任何“哪些职位应放行”的前端授权分支：员工凭据通过并取得
/// 服务端准入后同样进入工作区，资源动作仍由权限矩阵判定。
enum AdminPosition {
  administrator('管理员'),
  founder('创始人'),
  departmentHead('部门老总'),
  teamLead('团队长'),
  employee('员工');

  const AdminPosition(this.label);

  /// 界面展示用的中文职位名。
  final String label;

  /// 会话声明的职位名 → 展示用枚举；只有 `AdminPosition` 的既有取值
  /// （枚举名或规格中的中文职位名）才被接受，其余一律返回 null。
  ///
  /// **不做任何字符串猜测**（不接受别名、大小写变体、分隔符变体或模糊匹配），
  /// 因为：
  /// - 管理端准入只取服务端事实 `AdminAdmission`（见 `core/auth`），前端不按职位名判定；
  /// - 无法识别的职位名不落到默认职位，页面因此按「身份未知」处理（不提供写入口）。
  static AdminPosition? tryParse(String? raw) {
    if (raw == null) return null;
    final text = raw.trim();
    if (text.isEmpty) return null;
    for (final value in AdminPosition.values) {
      if (value.name == text || value.label == text) return value;
    }
    return null;
  }
}

/// 当前管理端会话的本人信息。不承载任何凭据、令牌或口令。
@immutable
class AdminPrincipal {
  const AdminPrincipal({
    required this.userId,
    required this.displayName,
    required this.position,
  });

  final String userId;
  final String displayName;

  /// 当前职位事实；会话未给出可识别的职位名时为 null（不猜测）。
  ///
  /// 职位变化只更新身份事实，不单独使管理端登录态失效；资源动作按当前职位
  /// 的权限矩阵重新判定。
  final AdminPosition? position;

  @override
  bool operator ==(Object other) =>
      other is AdminPrincipal &&
      other.userId == userId &&
      other.displayName == displayName &&
      other.position == position;

  @override
  int get hashCode => Object.hash(userId, displayName, position);

  @override
  String toString() =>
      'AdminPrincipal(userId: $userId, displayName: $displayName, '
      'position: ${position?.name})';
}

/// 管理端准入状态。
enum AdminAdmissionStatus {
  /// 尚未取到结果（启动或重新校验中）。
  checking,

  /// 未登录管理端。
  unauthenticated,

  /// 已通过服务端管理端准入。
  admitted,

  /// 服务端明确拒绝管理端准入（前端不推断原因或职位）。
  deniedNotEligible,

  /// 已持有的管理端会话被服务端撤销或判定不可用。
  deniedDowngraded,

  /// 后端/适配器未连接，无法判定。此时**不得**进入工作区。
  unavailable;

  /// 是否为准入拒绝结果。
  bool get isDenied => this == deniedNotEligible || this == deniedDowngraded;
}

/// 管理端会话与准入的快照。
@immutable
class AdminSessionSnapshot {
  const AdminSessionSnapshot({
    required this.status,
    this.principal,
    this.message,
  });

  /// 由拒绝原因构造的快照（`message` 为可直接展示的中文说明）。
  factory AdminSessionSnapshot.deniedBy(
    AdminDenialReason reason, {
    AdminPrincipal? principal,
  }) {
    return AdminSessionSnapshot(
      status: reason.status,
      principal: principal,
      message: reason.message,
    );
  }

  static const AdminSessionSnapshot checking = AdminSessionSnapshot(
    status: AdminAdmissionStatus.checking,
  );

  static const AdminSessionSnapshot signedOut = AdminSessionSnapshot(
    status: AdminAdmissionStatus.unauthenticated,
  );

  static const AdminSessionSnapshot backendUnavailable = AdminSessionSnapshot(
    status: AdminAdmissionStatus.unavailable,
    message: '管理端登录暂不可用，请稍后重试。',
  );

  final AdminAdmissionStatus status;

  /// 已登录时的本人信息；未登录为空。
  final AdminPrincipal? principal;

  /// 可直接展示的原因说明；无说明时为 null。
  final String? message;

  bool get isAdmitted => status == AdminAdmissionStatus.admitted;

  bool get isDenied => status.isDenied;

  AdminSessionSnapshot copyWith({
    AdminAdmissionStatus? status,
    AdminPrincipal? principal,
    String? message,
  }) {
    return AdminSessionSnapshot(
      status: status ?? this.status,
      principal: principal ?? this.principal,
      message: message ?? this.message,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is AdminSessionSnapshot &&
      other.status == status &&
      other.principal == principal &&
      other.message == message;

  @override
  int get hashCode => Object.hash(status, principal, message);

  @override
  String toString() =>
      'AdminSessionSnapshot(status: ${status.name}, principal: $principal, message: $message)';
}

/// 管理端请求收到准入拒绝的原因。
///
/// 只有服务端明确拒绝管理端准入（例如通道或会话不可用）才走本通道；
/// 普通业务权限不足（已认证但无权）不属于本拒绝，不得据此退出管理端。
/// 前端不得仅凭职位名称推断本拒绝。
enum AdminDenialReason {
  /// 服务端在登录时明确拒绝管理端准入。
  notEligiblePosition(
    status: AdminAdmissionStatus.deniedNotEligible,
    message: '管理端登录未被接受，请重新登录。',
  ),

  /// 已持有的管理端会话被服务端撤销或判定不可用。
  downgradedToEmployee(
    status: AdminAdmissionStatus.deniedDowngraded,
    message: '管理端会话已失效，请重新登录。',
  );

  const AdminDenialReason({required this.status, required this.message});

  final AdminAdmissionStatus status;

  /// 可直接展示的中文说明。
  final String message;
}

/// 管理端会话与准入端口。
///
/// 生产实现由 `frontend--client-entrypoints` 的 `AuthRepository`/`AuthSession`
/// 适配而来（见 .cache/frontend-implementation/contracts/frontend--admin-shell.md）。
/// 测试可注入测试替身；测试替身只用于测试，不作为生产回退。
abstract interface class AdminSessionPort {
  /// 准入状态快照。外壳监听它以决定显示工作区还是返回登录页。
  ValueListenable<AdminSessionSnapshot> get snapshot;

  /// 主动向服务端复核当前会话的管理端准入。
  Future<AdminSessionSnapshot> refreshAdmission();

  /// 由请求方上报“准入被拒绝”（见 [AdminDenialReason]）。
  ///
  /// 上报只记录状态；清除登录态由外壳的 [AdminAccessGuard] 统一执行一次，
  /// 以保证只清管理端会话。
  Future<void> reportAdmissionDenied(AdminDenialReason reason);

  /// 仅清除管理端登录态并回到未登录状态。
  ///
  /// 实现 SHALL NOT 影响员工端会话与员工端路由。
  Future<void> clearAdminSession();
}

/// 用户主动退出管理端的动作端口。
///
/// 与 [AdminSessionPort.clearAdminSession] 分开：后者是准入拒绝后的本地清理，
/// 本动作则必须复用共享会话控制器的既有 `logout()` 流程——先让服务端撤销凭据，
/// 成功后才清除本机管理端会话；撤销未确认时保持登录，不得伪装退出完成。
///
/// 只有具备该动作的会话端口才在外壳中显示登出入口，避免提供没有服务端撤销的
/// 假退出。实现 SHALL NOT 影响员工端会话与员工端路由。
abstract interface class AdminLogoutPort {
  /// 完成一次用户主动退出；返回 false 表示撤销未确认，可重试。
  Future<bool> logout();
}

/// 未接入任何后端适配器时的默认端口：如实报告不可用，绝不自动进入工作区。
class UnconnectedAdminSessionPort implements AdminSessionPort {
  UnconnectedAdminSessionPort({this.message = defaultMessage})
    : _snapshot = ValueNotifier<AdminSessionSnapshot>(
        AdminSessionSnapshot(
          status: AdminAdmissionStatus.unavailable,
          message: message,
        ),
      );

  static const String defaultMessage = '管理端登录暂不可用，请稍后重试。';

  final String message;
  final ValueNotifier<AdminSessionSnapshot> _snapshot;

  @override
  ValueListenable<AdminSessionSnapshot> get snapshot => _snapshot;

  @override
  Future<AdminSessionSnapshot> refreshAdmission() async => _snapshot.value;

  @override
  Future<void> reportAdmissionDenied(AdminDenialReason reason) async {
    _snapshot.value = AdminSessionSnapshot.deniedBy(reason);
  }

  @override
  Future<void> clearAdminSession() async {
    _snapshot.value = AdminSessionSnapshot.signedOut;
  }
}

/// 登录页要展示的准入提示（拒绝原因或已退出管理端的说明）。
@immutable
class AdminAccessNotice {
  const AdminAccessNotice({required this.status, required this.message});

  final AdminAdmissionStatus status;
  final String message;

  @override
  bool operator ==(Object other) =>
      other is AdminAccessNotice &&
      other.status == status &&
      other.message == message;

  @override
  int get hashCode => Object.hash(status, message);

  @override
  String toString() =>
      'AdminAccessNotice(status: ${status.name}, message: $message)';
}

/// 管理端准入守卫：把端口状态翻译成“能否显示工作区”和一个可展示的提示。
///
/// 关键行为（对应主规格「管理端登录不按职位拦截」）：
/// - 收到服务端准入拒绝时记录提示，并调用
///   [AdminSessionPort.clearAdminSession] 清除管理端登录态（每个拒绝事件一次）；
/// - 职位变化本身不是拒绝，不得据此清除管理端登录态；
/// - 拒绝后即使适配器未成功清除，[allowsWorkspace] 也为 false（fail-closed），
///   工作区不再显示；
/// - 只清管理端会话：守卫从不触碰员工端会话与路由。
class AdminAccessGuard extends ChangeNotifier {
  AdminAccessGuard(this.session) {
    session.snapshot.addListener(_handleSnapshot);
    _handleSnapshot();
  }

  final AdminSessionPort session;

  AdminAccessNotice? _notice;
  AdminAdmissionStatus? _lastDeniedStatus;
  AdminSessionSnapshot? _lastSnapshot;
  bool _revoked = false;
  bool _disposed = false;

  AdminSessionSnapshot get snapshot => session.snapshot.value;

  bool get isAdmitted => snapshot.isAdmitted;

  /// 是否允许展示受保护的工作区。降级后为 false，直到重新准入。
  bool get allowsWorkspace => !_revoked && isAdmitted;

  /// 需要在登录页展示的原因；无则为 null。
  AdminAccessNotice? get notice => _notice;

  /// 清空提示（例如共用登录界面开始新的登录尝试时调用）。
  void clearNotice() {
    if (_notice == null) return;
    _notice = null;
    notifyListeners();
  }

  void _handleSnapshot() {
    if (_disposed) return;
    final value = session.snapshot.value;
    if (value == _lastSnapshot) return;
    _lastSnapshot = value;
    if (value.status.isDenied) {
      final isNewDenial = _lastDeniedStatus != value.status;
      _lastDeniedStatus = value.status;
      _revoked = true;
      if (isNewDenial) {
        _notice = AdminAccessNotice(
          status: value.status,
          message: value.message ?? _fallbackMessage(value.status),
        );
        unawaited(_clearAdminSession());
      }
    } else if (value.status == AdminAdmissionStatus.admitted) {
      _lastDeniedStatus = null;
      _revoked = false;
      _notice = null;
    } else {
      // checking / unauthenticated / unavailable：不构成拒绝，也不放行工作区。
      _lastDeniedStatus = null;
    }
    // 状态变化一律通知：外壳据此重画准入占位、路由据此重新判定。
    notifyListeners();
  }

  Future<void> _clearAdminSession() async {
    try {
      await session.clearAdminSession();
    } catch (_) {
      // 清除失败不伪装成功：_revoked 已为 true，工作区保持不可见，
      // 登录页继续显示拒绝原因。
    }
  }

  static String _fallbackMessage(AdminAdmissionStatus status) {
    for (final reason in AdminDenialReason.values) {
      if (reason.status == status) return reason.message;
    }
    return '无法登录管理端，请稍后重试。';
  }

  @override
  void dispose() {
    _disposed = true;
    session.snapshot.removeListener(_handleSnapshot);
    super.dispose();
  }
}

/// 把会话端口与准入守卫提供给工作区内的页面。
///
/// 页面读取职位时只用于界面提示，不替代服务端授权；收到准入拒绝时通过
/// [reportAdmissionDenied] 上报，由外壳统一清除管理端登录态。
class AdminSessionScope extends InheritedNotifier<AdminAccessGuard> {
  const AdminSessionScope({
    super.key,
    required this.session,
    required AdminAccessGuard guard,
    required super.child,
  }) : super(notifier: guard);

  final AdminSessionPort session;

  /// 建立依赖：守卫通知时调用方重建。
  static AdminSessionScope? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AdminSessionScope>();

  /// 不建立依赖，供事件回调使用。
  static AdminAccessGuard? guardOf(BuildContext context) =>
      context.getInheritedWidgetOfExactType<AdminSessionScope>()?.notifier;

  /// 不建立依赖，供事件回调使用。
  static AdminSessionPort? sessionOf(BuildContext context) =>
      context.getInheritedWidgetOfExactType<AdminSessionScope>()?.session;

  /// 上报准入拒绝。返回是否找到会话端口。
  static bool reportAdmissionDenied(
    BuildContext context,
    AdminDenialReason reason,
  ) {
    final port = sessionOf(context);
    if (port == null) return false;
    unawaited(port.reportAdmissionDenied(reason));
    return true;
  }

  @override
  bool updateShouldNotify(covariant AdminSessionScope oldWidget) =>
      super.updateShouldNotify(oldWidget) || oldWidget.session != session;
}
