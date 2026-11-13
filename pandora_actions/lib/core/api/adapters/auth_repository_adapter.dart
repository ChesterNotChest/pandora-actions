import '../../auth/auth_repository.dart';
import '../../auth/auth_session.dart';
import '../../auth/session_user.dart';
import '../../errors/app_failure.dart';
import '../../runtime/client_endpoint.dart';
import '../../runtime/runtime_info.dart';
import '../backend_api.dart';
import '../generated/openapi.swagger.dart' as generated;

/// 鉴权适配器工厂。
///
/// 生产默认路径由 [ClientBootstrap] 调用本工厂：只要配置了合法的
/// `PANDORA_API_BASE_URL`，返回的就是基于 generated 客户端的真实实现；
/// 未配置时仍返回 [UnavailableAuthRepository]，让页面如实失败，绝不伪登录。
/// 独立控件测试不安装 `RuntimeScope` 时仍可注入不可用实现。
class AuthRepositoryAdapter {
  const AuthRepositoryAdapter._();

  /// 编译期是否配置了后端地址。运行时实际是否可用以 [create] 的返回类型为准。
  static bool get isContractConnected =>
      _usableBaseUrl(Uri.tryParse(RuntimeDefines.apiBaseUrl.trim()));

  /// 未配置后端地址时的开发记录原因；不出现在用户可见文案里。
  static const String pendingReason = '未配置 PANDORA_API_BASE_URL，鉴权适配器不可用';

  /// 创建当前入口的鉴权端口。
  ///
  /// 必须在 [RuntimeInfo.endpoint] 上创建，保证两端会话与准入隔离。
  static AuthRepository create(RuntimeInfo info) {
    final baseUrl = info.apiBaseUrl;
    if (!_usableBaseUrl(baseUrl)) {
      return UnavailableAuthRepository(
        endpoint: info.endpoint,
        reason: pendingReason,
      );
    }
    return BackendAuthRepository(
      endpoint: info.endpoint,
      api: BackendApi(baseUrl: baseUrl!, token: () => null),
    );
  }

  static bool _usableBaseUrl(Uri? value) =>
      value != null &&
      (value.scheme == 'http' || value.scheme == 'https') &&
      value.host.isNotEmpty;
}

/// 基于服务端同源 OpenAPI 生成客户端的鉴权实现。
///
/// 所有请求走 [BackendApi.invoke]：只接受 `success=true` 的 `data`，错误按
/// 401/403/传输失败分类。生成 DTO 只在本文件内使用，页面与会话层不感知。
class BackendAuthRepository implements AuthRepository {
  factory BackendAuthRepository({
    required ClientEndpoint endpoint,
    required BackendApi api,
  }) => BackendAuthRepository._(endpoint: endpoint, api: api);

  BackendAuthRepository._({required this.endpoint, required this._api});

  final BackendApi _api;

  @override
  final ClientEndpoint endpoint;

  @override
  Future<AuthSession> login({
    required String username,
    required String password,
  }) async {
    final body = generated.LoginRequest(username: username, password: password);
    final dynamic data = await _api.invoke(
      (client, _) => endpoint.isAdmin
          ? client.apiAdminAuthLoginPost(body: body)
          : client.apiAuthLoginPost(body: body),
    );
    return _sessionFromLogin(data, adminConsole: endpoint.isAdmin);
  }

  @override
  Future<void> logout(AuthSession session) async {
    await _api.invoke(
      (client, _) =>
          client.apiAuthLogoutPost(authorization: _authorization(session)),
    );
  }

  @override
  Future<AuthSession> refreshSession(AuthSession session) async {
    try {
      final dynamic data = await _api.invoke(
        (client, _) => endpoint.isAdmin
            ? client.apiAdminAuthMeGet(authorization: _authorization(session))
            : client.apiAuthMeGet(authorization: _authorization(session)),
      );
      final map = _map(data, '会话校验结果');
      final user = _sessionUser(map['user']);
      final expiresAt = _dateTime(map['expiresAt']) ?? session.expiresAt;
      return AuthSession(
        endpoint: endpoint,
        token: session.token,
        refreshToken: session.refreshToken,
        user: user,
        issuedAt: session.issuedAt,
        expiresAt: expiresAt,
        adminAdmission: endpoint.isAdmin
            ? _admission(map['adminAdmission'], adminConsole: true)
            : AdminAdmission.notApplicable,
      );
    } on AppFailure catch (failure) {
      // 访问凭据到期时 /me 返回 401；员工端改用长期刷新凭据换取新的
      // 访问凭据。刷新凭据本身被撤销时仍按 401 失败，不伪造登录。
      final refreshToken = session.refreshToken;
      if (endpoint.isAdmin ||
          !failure.requiresReauthentication ||
          refreshToken == null ||
          refreshToken.isEmpty) {
        rethrow;
      }
      return _refreshAccessToken(session, refreshToken);
    }
  }

  Future<AuthSession> _refreshAccessToken(
    AuthSession previous,
    String refreshToken,
  ) async {
    final dynamic data = await _api.invoke(
      (client, _) => client.apiAuthRefreshPost(
        authorization: _authorizationForToken(refreshToken),
      ),
    );
    return _sessionFromLogin(
      data,
      adminConsole: false,
      previous: previous,
      issuedAt: DateTime.now().toUtc(),
    );
  }

  AuthSession _sessionFromLogin(
    dynamic data, {
    required bool adminConsole,
    AuthSession? previous,
    DateTime? issuedAt,
  }) {
    final map = _map(data, '登录结果');
    final token = _requiredString(map['token'], 'token');
    final user = _sessionUser(map['user']);
    final refreshToken = _string(map['refreshToken']) ?? previous?.refreshToken;
    return AuthSession(
      endpoint: endpoint,
      token: token,
      refreshToken: refreshToken == null || refreshToken.isEmpty
          ? null
          : refreshToken,
      user: user,
      issuedAt: issuedAt ?? DateTime.now().toUtc(),
      expiresAt: _dateTime(map['expiresAt']),
      adminAdmission: adminConsole
          ? _admission(map['adminAdmission'], adminConsole: true)
          : AdminAdmission.notApplicable,
    );
  }

  static SessionUser _sessionUser(dynamic value) {
    final map = _map(value, '当前身份');
    final id = _requiredString(map['userId'], 'user.userId');
    final username = _requiredString(map['username'], 'user.username');
    final realName = _string(map['realName']) ?? username;
    return SessionUser(
      id: id,
      username: username,
      displayName: realName.isEmpty ? username : realName,
      positionName: _string(map['position']),
    );
  }

  static AdminAdmission _admission(
    dynamic value, {
    required bool adminConsole,
  }) {
    final raw = _string(value)?.trim().toUpperCase();
    return switch (raw) {
      'GRANTED' => AdminAdmission.granted,
      'DENIED' => AdminAdmission.denied,
      'NOT_APPLICABLE' => AdminAdmission.notApplicable,
      _ =>
        adminConsole
            ? AdminAdmission.unavailable
            : AdminAdmission.notApplicable,
    };
  }

  static Map<String, dynamic> _map(dynamic value, String what) {
    if (value is Map) {
      return <String, dynamic>{
        for (final entry in value.entries) entry.key.toString(): entry.value,
      };
    }
    throw AppFailure.malformedResponse(developerDetail: '$what不是 JSON 对象');
  }

  static String _requiredString(dynamic value, String field) {
    final text = _string(value);
    if (text == null || text.isEmpty) {
      throw AppFailure.malformedResponse(developerDetail: '响应缺少 $field');
    }
    return text;
  }

  static String? _string(dynamic value) => value == null ? null : '$value';

  static DateTime? _dateTime(dynamic value) {
    if (value is DateTime) {
      return value.toUtc();
    }
    if (value is String && value.isNotEmpty) {
      return DateTime.tryParse(value)?.toUtc();
    }
    return null;
  }

  static String _authorization(AuthSession session) =>
      _authorizationForToken(session.token);

  static String _authorizationForToken(String rawToken) {
    final token = rawToken.trim();
    if (token.toLowerCase().startsWith('bearer ')) {
      return token;
    }
    return 'Bearer $token';
  }
}
