/// 两端共用的鉴权与会话 API。
///
/// 页面与外壳只 import 本文件（或其中的具体文件），不要直接消费
/// `core/api/generated/**` 的响应对象。
library;

export 'auth_repository.dart';
export 'auth_route_guard.dart';
export 'auth_session.dart';
export 'auth_session_controller.dart';
export 'login/shared_login_page.dart';
export 'session_gate.dart';
export 'session_store.dart';
export 'session_user.dart';
