import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';

import 'core/auth/auth_repository.dart';
import 'core/auth/session_store.dart';
import 'core/runtime/runtime.dart';
import 'field/field_app.dart';

/// 员工端入口。
///
/// 构建：
///   flutter build apk -t lib/main_field.dart
///
/// 本文件只包含员工端代码：共享部分来自 `core/`，员工端界面来自 `field/`，
/// 绝不 import `admin/`。管理端代码因此不会进入员工端产物。
///
/// 入口负责：绑定初始化、Web 路径路由、运行时信息、会话控制器，
/// 并把它们注入 [RuntimeScope]。启动**不预取**任何登录后页面的业务数据。
Future<void> main() async {
  final runtime = await startFieldRuntime();
  runApp(fieldAppRoot(runtime));
}

/// 创建员工端运行时依赖（不调用 `runApp`，便于测试与集成复用）。
///
/// [repositoryFactory] 是接真实鉴权适配器的唯一注入口；省略时使用未连接
/// 实现（登录、退出、校验都明确失败，绝不伪登录）。
/// [isWeb] 是可注入的平台事实（默认取编译期常量）；员工端发布形态为原生 APK，
/// 因此默认没有 Web 基础路径。
Future<RuntimeHandle> startFieldRuntime({
  AuthRepositoryFactory? repositoryFactory,
  SessionStore? sessionStore,
  Map<String, String> defines = RuntimeDefines.all,
  DateTime Function()? clock,
  bool restoreSessionOnStart = true,
  bool confirmRestoredFieldSession = true,
  bool initializeBindings = true,
  bool usePathRouting = true,
  bool isWeb = kIsWeb,
}) {
  return ClientBootstrap.start(
    ClientEndpoint.field,
    repositoryFactory: repositoryFactory,
    sessionStore: sessionStore,
    defines: defines,
    clock: clock,
    restoreSessionOnStart: restoreSessionOnStart,
    confirmRestoredFieldSession: confirmRestoredFieldSession,
    initializeBindings: initializeBindings,
    usePathRouting: usePathRouting,
    isWeb: isWeb,
  );
}

/// 员工端应用根（运行时上下文 + 员工端外壳）。
Widget fieldAppRoot(RuntimeHandle runtime) =>
    RuntimeScope(handle: runtime, child: const FieldApp());
