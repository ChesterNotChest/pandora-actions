import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';

import 'admin/admin_app.dart';
import 'admin/shell/admin_backend_dependencies.dart';
import 'core/auth/auth_repository.dart';
import 'core/auth/session_store.dart';
import 'core/runtime/runtime.dart';

/// 管理端入口。
///
/// 构建：
///   flutter build web -t lib/main_admin.dart \
///     --release --base-href=/admins/ --no-web-resources-cdn
///
/// ⚠️ 两个参数都不可省略：
/// - `--base-href=/admins/` 必须与服务端挂载路径一致，否则静态资源 404
/// - `--no-web-resources-cdn` 阻止渲染引擎走 Google CDN，否则内网不可用
/// - `--release` 是正式发布的唯一构建模式（禁止 debug/profile 充当发布件）
///
/// 本文件只包含管理端代码：共享部分来自 `core/`，管理端界面来自 `admin/`，
/// 绝不 import `field/`。
///
/// 启动只加载当前入口需要的引擎、字体与资源：不预取组织、人员、任务等
/// 登录后页面的业务数据（见 frontend--client-entrypoints）。
Future<void> main() async {
  final runtime = await startAdminRuntime();
  runApp(adminAppRoot(runtime));
}

/// 创建管理端运行时依赖（不调用 `runApp`，便于测试与集成复用）。
///
/// 管理端会话独立于员工端：准入结论与降级只影响管理端存储键。
/// [isWeb] 是可注入的平台事实（默认取编译期常量），管理端发布形态为 Web，
/// 测试可据此断言默认基础路径 `/admins/`。
Future<RuntimeHandle> startAdminRuntime({
  AuthRepositoryFactory? repositoryFactory,
  SessionStore? sessionStore,
  Map<String, String> defines = RuntimeDefines.all,
  DateTime Function()? clock,
  bool restoreSessionOnStart = true,
  bool initializeBindings = true,
  bool usePathRouting = true,
  bool isWeb = kIsWeb,
}) {
  return ClientBootstrap.start(
    ClientEndpoint.admin,
    repositoryFactory: repositoryFactory,
    sessionStore: sessionStore,
    defines: defines,
    clock: clock,
    restoreSessionOnStart: restoreSessionOnStart,
    initializeBindings: initializeBindings,
    usePathRouting: usePathRouting,
    isWeb: isWeb,
  );
}

/// 管理端应用根（运行时上下文 + 管理端外壳 + 真实业务端口）。
///
/// 只有配置了 `PANDORA_API_BASE_URL` 时才创建真实适配器；否则页面保留
/// 显式不可用默认实现，不伪造数据。
Widget adminAppRoot(RuntimeHandle runtime) {
  final dependencies = AdminBackendDependencies.tryCreate(runtime);
  return RuntimeScope(
    handle: runtime,
    child: AdminApp(
      dependencies: dependencies,
      ownsDependencies: dependencies != null,
    ),
  );
}
