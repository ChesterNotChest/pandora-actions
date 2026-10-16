import 'package:flutter/foundation.dart';

import '../core/api/generated/openapi.swagger.dart';

/// 管理端独立会话；不读取或清除员工端凭据。
class AdminSession extends ChangeNotifier {
  AdminSession(this.api);

  final Openapi api;
  String? _token;
  String? message;
  bool get signedIn => _token != null;

  Future<bool> login(int userId, String password) async {
    message = null;
    final response = await api.apiAdminAuthLoginPost(
      body: LoginRequest(userId: userId, password: password.split('')),
    );
    final token = response.body?.data?.token;
    if (!response.isSuccessful ||
        response.body?.success != true ||
        token == null ||
        token.isEmpty) {
      _token = null;
      message = response.statusCode == 403 ? '没有管理端登录资格' : '登录失败，请检查账号和密码';
      notifyListeners();
      return false;
    }
    _token = token;
    notifyListeners();
    return true;
  }

  /// 在受保护页面请求前向后端核验当前职位，不采用客户端旧职位。
  Future<bool> checkAdmission() async {
    final token = _token;
    if (token == null) return false;
    final response = await api.apiAdminAuthMeGet(
      authorization: 'Bearer $token',
    );
    // 忽略已经退出或被另一次登录替换的请求结果。
    if (_token != token) return false;
    if (response.statusCode == 401 || response.statusCode == 403) {
      _token = null;
      message = response.statusCode == 403 ? '没有管理端登录资格' : '登录已失效，请重新登录';
      notifyListeners();
      return false;
    }
    if (!response.isSuccessful || response.body?.success != true) {
      throw StateError('管理端身份核验失败');
    }
    return true;
  }
}
