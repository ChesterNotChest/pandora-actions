import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../core/auth/auth.dart';
import '../core/runtime/runtime_scope.dart';
import '../core/theme/app_theme.dart';
import 'shell/admin_auth_adapter.dart';
import 'shell/admin_page_bindings.dart';
import 'shell/admin_page_dependencies.dart';
import 'shell/admin_routes.dart';
import 'shell/admin_session.dart';

/// 管理端应用根。入口文件为 `lib/main_admin.dart`。
///
/// 构建：`flutter build web -t lib/main_admin.dart
///        --base-href=/admins/ --no-web-resources-cdn`
///
/// - 应用内路由不重复 `/admins` 前缀，部署前缀由 `--base-href` 统一处理。
/// - 未取得服务端准入（未登录、认证失败、服务端拒绝或后端未连接）时
///   不展示工作区；职位本身不是登录门槛。
/// - 不导入员工端任何代码：本入口的产物不含员工端页面与路由。
///
/// 依赖解析顺序（全部可注入，`const AdminApp()` 可直接用于测试）：
/// 1. [session]：显式注入的会话端口（测试）；
/// 2. 否则读 `RuntimeScope`（`main_admin.dart` 的 `adminAppRoot` 已包），
///    用 [AuthSessionControllerAdminPort] 适配共享的 `AuthSessionController`；
/// 3. 都没有时用 [UnconnectedAdminSessionPort]：如实报不可用，绝不进入工作区。
///
/// 登录路由同理：未显式注入 [loginBuilder] 时使用共享登录界面
/// `SharedLoginPage(variant: LoginVariant.admin)`；无 `RuntimeScope` 时显示
/// `AdminLoginGate` 的现状说明，不提供第二套登录表单。
class AdminApp extends StatefulWidget {
  const AdminApp({
    super.key,
    this.session,
    this.dependencies,
    this.ownsDependencies = false,
    this.bindings = AdminPageBindings.production,
    this.loginBuilder,
    this.router,
    this.initialLocation = AdminRoutes.home,
  });

  final AdminSessionPort? session;

  /// 生产真实端口；为 null 时各页面使用显式失败的未连接默认实现。
  final AdminPageDependencies? dependencies;

  /// 是否由本应用负责释放 [dependencies]（入口创建自建 BackendApi 时为 true）。
  final bool ownsDependencies;
  final AdminPageBindings bindings;
  final AdminLoginPageBuilder? loginBuilder;
  final GoRouter? router;
  final String initialLocation;

  @override
  State<AdminApp> createState() => _AdminAppState();
}

class _AdminAppState extends State<AdminApp> {
  late final AdminSessionPort _session;
  late final AdminAccessGuard _guard;
  late final GoRouter _router;
  AuthSessionControllerAdminPort? _adapter;
  bool _initialized = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialized) return;
    _initialized = true;

    final injected = widget.session;
    final runtime = injected == null ? RuntimeScope.maybeOf(context) : null;
    if (injected != null) {
      _session = injected;
    } else if (runtime != null) {
      final adapter = AuthSessionControllerAdminPort(runtime.session);
      _adapter = adapter;
      _session = adapter;
    } else {
      _session = UnconnectedAdminSessionPort();
    }
    _guard = AdminAccessGuard(_session);
    _router =
        widget.router ??
        AdminRoutes.router(
          session: _session,
          guard: _guard,
          bindings: widget.bindings,
          loginBuilder: widget.loginBuilder ?? _runtimeLoginBuilder(runtime),
          initialLocation: widget.initialLocation,
        );
  }

  /// 共享登录界面（唯一实现，见 frontend--client-entrypoints 契约 §6）。
  AdminLoginPageBuilder? _runtimeLoginBuilder(RuntimeHandle? runtime) {
    if (runtime == null) return null;
    return (BuildContext context) => SharedLoginPage(
      variant: LoginVariant.admin,
      onAuthenticated: (_) => GoRouter.of(context).go(AdminRoutes.home),
    );
  }

  @override
  void dispose() {
    _router.dispose();
    _guard.dispose();
    _adapter?.dispose();
    if (widget.ownsDependencies) {
      widget.dependencies?.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final app = MaterialApp.router(
      title: 'Pandora Actions · 管理后台',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.of(Brightness.light, palette: AppColors.adminLight),
      darkTheme: AppTheme.dark(),
      routerConfig: _router,
      builder: (context, child) => AdminSessionScope(
        session: _session,
        guard: _guard,
        child: child ?? const SizedBox.shrink(),
      ),
    );
    final dependencies = widget.dependencies;
    if (dependencies == null) return app;
    return AdminPageDependenciesScope(dependencies: dependencies, child: app);
  }
}
