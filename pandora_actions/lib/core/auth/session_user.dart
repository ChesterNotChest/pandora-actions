import 'package:flutter/foundation.dart';

/// 当前会话用户（只承载界面需要的展示字段，不承载业务实体）。
///
/// 含 `password`、凭据、令牌的对象一律不得进入本类。
@immutable
class SessionUser {
  const SessionUser({
    required this.id,
    required this.username,
    required this.displayName,
    this.positionName,
    this.departmentName,
    this.isActive = true,
  });

  final String id;

  /// 登录账号（展示用途，不是凭据）。
  final String username;

  final String displayName;

  /// 职位名称。**仅用于展示**：管理端准入由后端结论决定（见 AdminAdmission）。
  final String? positionName;

  final String? departmentName;

  /// 是否在职。缺失时按在职处理，不伪造离职状态。
  final bool isActive;

  SessionUser copyWith({
    String? id,
    String? username,
    String? displayName,
    String? positionName,
    String? departmentName,
    bool? isActive,
  }) {
    return SessionUser(
      id: id ?? this.id,
      username: username ?? this.username,
      displayName: displayName ?? this.displayName,
      positionName: positionName ?? this.positionName,
      departmentName: departmentName ?? this.departmentName,
      isActive: isActive ?? this.isActive,
    );
  }

  /// 本机会话存储格式（不是 API DTO，不含业务实体字段）。
  Map<String, Object?> toStorageJson() => <String, Object?>{
        'id': id,
        'username': username,
        'displayName': displayName,
        if (positionName != null) 'positionName': positionName,
        if (departmentName != null) 'departmentName': departmentName,
        'isActive': isActive,
      };

  /// 解析本机存储内容；字段缺失或非法时抛 [FormatException]。
  static SessionUser fromStorageJson(Map<String, Object?> json) {
    final id = _asNonEmptyString(json['id']);
    final username = _asNonEmptyString(json['username']);
    if (id == null) {
      throw const FormatException('会话用户缺少 id');
    }
    if (username == null) {
      throw const FormatException('会话用户缺少账号');
    }
    return SessionUser(
      id: id,
      username: username,
      displayName: _asNonEmptyString(json['displayName']) ?? username,
      positionName: _asNonEmptyString(json['positionName']),
      departmentName: _asNonEmptyString(json['departmentName']),
      isActive: json['isActive'] != false,
    );
  }

  static String? _asNonEmptyString(Object? value) =>
      value is String && value.isNotEmpty ? value : null;

  @override
  bool operator ==(Object other) =>
      other is SessionUser &&
      other.id == id &&
      other.username == username &&
      other.displayName == displayName &&
      other.positionName == positionName &&
      other.departmentName == departmentName &&
      other.isActive == isActive;

  @override
  int get hashCode => Object.hash(
        id,
        username,
        displayName,
        positionName,
        departmentName,
        isActive,
      );

  @override
  String toString() => 'SessionUser($id, $username)';
}
