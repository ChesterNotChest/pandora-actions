import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../api/api_client.dart';
import '../api/generated/openapi.swagger.dart';

/// 会话：谁登录了、令牌是什么。
///
/// 令牌与当前用户都持久化，使刷新页面或重开 App 不必重新登录。存储用
/// `flutter_secure_storage`：Web 上落到 WebCrypto 加密后的 localStorage，
/// Android 上落到 Keystore。
///
/// ⚠️ 令牌是**不透明令牌**，客户端不解析其内容，只原样回送。到期由服务端
/// 判定，过期后接口返回 401，会话据此清空（见 [handleUnauthorized]）。
class Session extends ChangeNotifier {
  Session({FlutterSecureStorage? storage, String? baseUrl})
      : _storage = storage ?? const FlutterSecureStorage() {
    // 在构造体内建客户端：闭包要捕捉 this，而初始化列表里访问不到实例成员。
    _api = ApiClient.create(
      // 每次请求现取令牌：登录在构造之后发生，登出后也必须立刻失效。
      readToken: () => _token,
      baseUrl: baseUrl,
    );
  }

  static const _tokenKey = 'pandora.token';

  final FlutterSecureStorage _storage;
  late final ApiClient _api;

  /// 契约客户端。页面一律经此调用接口。
  Openapi get api => _api.openapi;

  String? _token;
  CurrentUser? _user;

  String? get token => _token;
  CurrentUser? get user => _user;
  bool get isLoggedIn => _token != null && _token!.isNotEmpty;

  /// 从持久化存储恢复会话。启动时调用一次。
  ///
  /// 恢复出的令牌未必仍然有效，故随后拉一次 `/api/auth/me` 确认；
  /// 失败即视为未登录，清空即可，不作为错误上报。
  Future<void> restore() async {
    try {
      _token = await _storage.read(key: _tokenKey);
    } catch (_) {
      // 存储不可用（隐私模式、权限被拒）时按未登录处理，不影响启动。
      _token = null;
    }
    if (!isLoggedIn) {
      notifyListeners();
      return;
    }
    try {
      final res = await api.apiAuthMeGet();
      _user = res.body?.data;
      if (_user == null) await _clear();
    } catch (_) {
      await _clear();
    }
    notifyListeners();
  }

  /// 登录。成功返回 null，失败返回给用户看的一句话。
  Future<String?> login(String username, String password) async {
    try {
      final res = await api.apiAuthLoginPost(
        body: LoginRequest(username: username, password: password),
      );
      final data = res.body?.data;
      final token = data?.token;
      if (token == null || token.isEmpty) {
        return res.body?.error?.message ?? '登录失败';
      }
      _token = token;
      _user = data?.user;
      try {
        await _storage.write(key: _tokenKey, value: token);
      } catch (_) {
        // 写不进去不影响本次会话，只是下次要重新登录。
      }
      notifyListeners();
      return null;
    } catch (e) {
      return '无法连接服务端：$e';
    }
  }

  Future<void> logout() async {
    await _clear();
    notifyListeners();
  }

  /// 接口返回 401 时调用 —— 令牌已失效，清空会话回到登录页。
  Future<void> handleUnauthorized() async {
    if (!isLoggedIn) return;
    await _clear();
    notifyListeners();
  }

  /// 当前用户信息有变更（如改了头像或职称）后就地更新，省一次请求。
  void updateUser(CurrentUser? user) {
    if (user == null) return;
    _user = user;
    notifyListeners();
  }

  Future<void> _clear() async {
    _token = null;
    _user = null;
    try {
      await _storage.delete(key: _tokenKey);
    } catch (_) {
      // 删不掉也要把内存里的清掉 —— 那才是这次会话的依据。
    }
  }
}
