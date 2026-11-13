import 'package:flutter/foundation.dart';

import '../runtime/client_endpoint.dart';
import 'session_user.dart';

/// 管理端准入结论。
///
/// 结论只能来自后端（登录结果或后续请求结果）；前端**不得**按角色名、
/// 职位名称或导航可见性推断。除 [granted] 外都不得进入管理端工作区。
enum AdminAdmission {
  /// 后端明确准入。
  granted,

  /// 后端明确拒绝：凭据正确但职位不具备管理端资格。
  denied,

  /// 后端未给出准入结论（契约未就绪、字段缺失）→ 失败关闭。
  unavailable,

  /// 员工端会话不适用管理端准入。
  notApplicable;

  bool get allowsAdminWorkspace => this == AdminAdmission.granted;

  bool get isApplicable => this != AdminAdmission.notApplicable;

  static AdminAdmission? tryParse(String? name) {
    if (name == null || name.isEmpty) {
      return null;
    }
    for (final value in values) {
      if (value.name == name) {
        return value;
      }
    }
    return null;
  }
}

/// 一次登录产生的会话。
///
/// [token] 是短期访问凭据，[refreshToken] 是员工端长期刷新凭据。两者都只
/// 允许写入本机安全存储，禁止进入日志、界面、异常消息与 [toString] 输出。
@immutable
class AuthSession {
  const AuthSession({
    required this.endpoint,
    required this.token,
    required this.user,
    required this.issuedAt,
    this.expiresAt,
    this.adminAdmission = AdminAdmission.notApplicable,
    this.refreshToken,
  });

  final ClientEndpoint endpoint;

  /// 短期访问凭据；到期后由 [refreshToken] 换取新的访问凭据。
  final String token;

  /// 员工端长期刷新凭据；管理端与历史会话为空。
  ///
  /// 与 [token] 一样只允许写入本机安全存储，禁止进入日志、界面或异常消息。
  final String? refreshToken;

  final SessionUser user;
  final DateTime issuedAt;
  final DateTime? expiresAt;
  final AdminAdmission adminAdmission;

  bool get isAdminSession => endpoint.isAdmin;

  /// 只有管理端会话且后端准入为 [AdminAdmission.granted] 时才可进入工作区。
  bool get canEnterAdminWorkspace =>
      endpoint.isAdmin && adminAdmission.allowsAdminWorkspace;

  bool isExpiredAt(DateTime now) {
    final expiry = expiresAt;
    return expiry != null && !now.isBefore(expiry);
  }

  AuthSession copyWith({
    String? token,
    String? refreshToken,
    SessionUser? user,
    DateTime? expiresAt,
    AdminAdmission? adminAdmission,
  }) {
    return AuthSession(
      endpoint: endpoint,
      token: token ?? this.token,
      refreshToken: refreshToken ?? this.refreshToken,
      user: user ?? this.user,
      issuedAt: issuedAt,
      expiresAt: expiresAt ?? this.expiresAt,
      adminAdmission: adminAdmission ?? this.adminAdmission,
    );
  }

  /// 本机会话存储格式（不是 API DTO）。
  ///
  /// 含凭据，只允许交给 [SessionStore]；不得打印或展示。
  Map<String, Object?> toStorageJson() => <String, Object?>{
    'endpoint': endpoint.name,
    'token': token,
    if (refreshToken != null && refreshToken!.isNotEmpty)
      'refreshToken': refreshToken,
    'issuedAt': issuedAt.toUtc().toIso8601String(),
    if (expiresAt != null) 'expiresAt': expiresAt!.toUtc().toIso8601String(),
    'adminAdmission': adminAdmission.name,
    'user': user.toStorageJson(),
  };

  /// 解析本机会话记录；缺失或非法时抛 [FormatException]。
  static AuthSession fromStorageJson(Map<String, Object?> json) {
    final endpoint = ClientEndpoint.tryParse(_asString(json['endpoint']));
    if (endpoint == null) {
      throw const FormatException('会话记录缺少入口标识');
    }
    final token = _asString(json['token']);
    if (token == null || token.isEmpty) {
      throw const FormatException('会话记录缺少凭据');
    }
    final userJson = json['user'];
    if (userJson is! Map) {
      throw const FormatException('会话记录缺少用户信息');
    }
    return AuthSession(
      endpoint: endpoint,
      token: token,
      refreshToken: _asString(json['refreshToken']),
      user: SessionUser.fromStorageJson(Map<String, Object?>.from(userJson)),
      issuedAt:
          _parseTime(json['issuedAt']) ??
          DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
      expiresAt: _parseTime(json['expiresAt']),
      // 管理端记录若缺少准入结论，按失败关闭处理，不默认放行。
      adminAdmission:
          AdminAdmission.tryParse(_asString(json['adminAdmission'])) ??
          (endpoint.isAdmin
              ? AdminAdmission.unavailable
              : AdminAdmission.notApplicable),
    );
  }

  static String? _asString(Object? value) => value is String ? value : null;

  static DateTime? _parseTime(Object? value) =>
      value is String ? DateTime.tryParse(value) : null;

  @override
  bool operator ==(Object other) =>
      other is AuthSession &&
      other.endpoint == endpoint &&
      other.token == token &&
      other.refreshToken == refreshToken &&
      other.user == user &&
      other.issuedAt == issuedAt &&
      other.expiresAt == expiresAt &&
      other.adminAdmission == adminAdmission;

  @override
  int get hashCode => Object.hash(
    endpoint,
    token,
    refreshToken,
    user,
    issuedAt,
    expiresAt,
    adminAdmission,
  );

  /// 凭据已脱敏：不得输出访问令牌或刷新令牌。
  @override
  String toString() =>
      'AuthSession(${endpoint.name}, user: ${user.id}, '
      'refreshable: ${refreshToken != null}, token: <redacted>)';
}
