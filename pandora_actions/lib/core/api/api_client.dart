import 'dart:async';

import 'package:chopper/chopper.dart';
import 'package:flutter/foundation.dart';

import 'generated/openapi.swagger.dart';
import 'pinned_client.dart';

/// 契约生成的客户端的**唯一装配处**。
///
/// 生成物 `generated/openapi.swagger.dart` 是派生物，不手工修改；
/// base URL 与认证头这类"每次运行才定得下来"的东西放在这里。
///
/// 见 openspec/specs/api-contract/spec.md。
class ApiClient {
  ApiClient._(this.openapi);

  /// 契约客户端。各页面通过它调用接口，不自行拼 URL。
  final Openapi openapi;

  /// 构造一个带认证头的客户端。
  ///
  /// [readToken] 每次请求时才取值，而不是构造时取一次 —— 登录发生在
  /// 构造之后，且登出后必须立刻不再带旧令牌。
  static ApiClient create({required String? Function() readToken, String? baseUrl}) {
    final resolved = baseUrl ?? resolveBaseUrl();
    final client = Openapi.create(
      baseUrl: Uri.parse(resolved),
      // 部署目标是自签名证书，系统信任库不认 —— 移动端需要按指纹固定，
      // 否则握手就失败。见 pinned_client.dart。
      httpClient: createPinnedClient(resolved),
      interceptors: [_AuthInterceptor(readToken)],
    );
    return ApiClient._(client);
  }

  /// 解析 base URL。
  ///
  /// 优先取构建期注入的 `API_BASE_URL`；未注入时按运行平台取默认：
  ///
  /// - **Web**：同源。管理端由服务端在 `/admins` 下托管，员工端的 Web
  ///   构建同样由服务端托管，因此同源即可，且天然免 CORS。
  /// - **APK / 桌面**：没有"同源"可言，取部署目标。构建时用
  ///   `--dart-define=API_BASE_URL=...` 覆盖即可换环境。
  ///
  /// ⚠️ 部署目标用 IP 而非域名：阿里云拦截未备案域名（403
  /// Non-compliance ICP Filing），只能用 IP 访问，证书亦为自签名。
  /// 见 openspec/specs/transport-security。
  static String resolveBaseUrl() {
    const injected = String.fromEnvironment('API_BASE_URL');
    if (injected.isNotEmpty) return injected;
    if (kIsWeb) return Uri.base.origin;
    return 'https://8.153.105.132:8080';
  }
}

/// 把会话令牌注入每个请求的 `Authorization` 头。
///
/// 令牌为空时不加这个头 —— 服务端对未登录的处理是返回与业务接口同构的
/// 401 结构，客户端按同一套解析逻辑处理即可。
class _AuthInterceptor implements Interceptor {
  _AuthInterceptor(this._readToken);

  final String? Function() _readToken;

  @override
  FutureOr<Response<BodyType>> intercept<BodyType>(Chain<BodyType> chain) {
    final token = _readToken();
    if (token == null || token.isEmpty) return chain.proceed(chain.request);
    return chain.proceed(
      applyHeader(chain.request, 'Authorization', 'Bearer $token'),
    );
  }
}
