import 'package:flutter/widgets.dart';

import '../auth/auth_repository.dart';
import '../auth/auth_session_controller.dart';
import '../auth/session_store.dart';
import '../time/business_time.dart';
import 'runtime_info.dart';

/// 一次启动的运行时依赖集合。
///
/// 入口在 `runApp` 之前创建它，[RuntimeScope] 把它交给整棵组件树；
/// 页面通过 `RuntimeScope.of(context)` 取用，不自行 new 仓库或控制器。
class RuntimeHandle {
  const RuntimeHandle({
    required this.info,
    required this.authRepository,
    required this.session,
    required this.sessionStore,
    this.businessApiConnected = false,
    this.initialSessionValidation,
  });

  final RuntimeInfo info;

  /// 本次启动的会话恢复与服务端校验结果；未登录或未启用校验返回null。
  /// 业务预加载必须等待明确成功，不能凭本机会话记录放行。
  final Future<AuthValidationOutcome?>? initialSessionValidation;

  /// 鉴权端口。生产入口在配置了 `PANDORA_API_BASE_URL` 时注入基于 generated
  /// 客户端的真实实现；未配置时仍是明确失败的 [UnavailableAuthRepository]。
  final AuthRepository authRepository;

  /// 本入口是否已接真实业务 API。由这次启动实际创建的仓库判定，而不是按
  /// 编译期常量猜测。
  final bool businessApiConnected;

  /// 本入口的会话控制器（员工端与管理端各自独立）。
  final AuthSessionController session;

  final SessionStore sessionStore;

  /// 本次构建配置的业务时区（来自 `PANDORA_TIME_ZONE`）。
  ///
  /// 认证过期等绝对时刻仍使用 UTC；页面显示与业务日期换算使用本值。
  BusinessTime get businessTime => info.businessTime;

  void dispose() {
    session.dispose();
  }
}

/// 把 [RuntimeHandle] 注入组件树。
///
/// 必须包在 `MaterialApp` 之上（两个入口已经这样做了），
/// 这样任何页面、守卫与对话框都能取到同一个会话控制器。
///
/// 本类只做依赖注入，不监听会话变化：需要随会话重建的组件请使用
/// `ListenableBuilder(listenable: session)` 或把 `session` 交给 go_router 的
/// `refreshListenable`。
class RuntimeScope extends InheritedWidget {
  const RuntimeScope({super.key, required this.handle, required super.child});

  final RuntimeHandle handle;

  static RuntimeHandle of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<RuntimeScope>();
    if (scope == null) {
      throw FlutterError(
        'RuntimeScope 未安装：入口必须用 RuntimeScope(handle: ..., child: ...) '
        '包裹应用根（见 lib/main_field.dart / lib/main_admin.dart）。',
      );
    }
    return scope.handle;
  }

  static RuntimeHandle? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<RuntimeScope>()?.handle;

  static AuthSessionController sessionOf(BuildContext context) =>
      of(context).session;

  static AuthRepository repositoryOf(BuildContext context) =>
      of(context).authRepository;

  static RuntimeInfo infoOf(BuildContext context) => of(context).info;

  @override
  bool updateShouldNotify(RuntimeScope oldWidget) =>
      !identical(oldWidget.handle, handle);
}

extension RuntimeScopeX on BuildContext {
  /// 当前入口的运行时依赖。
  RuntimeHandle get runtime => RuntimeScope.of(this);

  /// 当前入口的会话控制器。
  AuthSessionController get authSession => RuntimeScope.sessionOf(this);
}
