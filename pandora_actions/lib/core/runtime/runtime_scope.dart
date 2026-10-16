import 'package:flutter/widgets.dart';

import '../auth/auth_repository.dart';
import '../auth/auth_session_controller.dart';
import '../auth/session_store.dart';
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
  });

  final RuntimeInfo info;

  /// 鉴权端口。生产默认是未连接实现（明确失败），由父在契约就绪后注入真实适配器。
  final AuthRepository authRepository;

  /// 本入口的会话控制器（员工端与管理端各自独立）。
  final AuthSessionController session;

  final SessionStore sessionStore;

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
  const RuntimeScope({
    super.key,
    required this.handle,
    required super.child,
  });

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
