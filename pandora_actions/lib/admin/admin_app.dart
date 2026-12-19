import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../core/auth/auth.dart';
import '../core/runtime/runtime_scope.dart';
import '../core/theme/app_theme.dart';
import '../core/theme/field_visual_style_store.dart';
import '../core/theme/visual_brightness.dart';
import '../core/ui/paper_density.dart';
import 'loading/admin_font_manifest_bootstrap.dart';
import 'shell/admin_setup_gate.dart';
import 'loading/admin_preparation_environment.dart';
import 'loading/admin_web_font_registry.dart';
import 'loading/admin_workspace_preparation_controller.dart';
import 'shell/admin_auth_adapter.dart';
import 'shell/admin_page_bindings.dart';
import 'shell/admin_page_dependencies.dart';
import 'shell/admin_routes.dart';
import 'shell/admin_session.dart';

/// Loads the versioned font manifest before the first admin login frame.
typedef AdminFontManifestLoader = Future<AdminWebFontManifest> Function();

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
    this.initialLocation,
    this.fontManifestLoader,
    this.preparation,
    this.visualBrightness,
  });

  final AdminSessionPort? session;

  /// 生产真实端口；为 null 时各页面使用显式失败的未连接默认实现。
  final AdminPageDependencies? dependencies;

  /// 是否由本应用负责释放 [dependencies]（入口创建自建 BackendApi 时为 true）。
  final bool ownsDependencies;
  final AdminPageBindings bindings;
  final AdminLoginPageBuilder? loginBuilder;
  final GoRouter? router;

  /// Initial application route. On Web this defaults to the browser document
  /// path (minus the `/admins` deployment prefix), so refreshing a nested
  /// archive/org link keeps the requested target. VM/widget tests default to
  /// [AdminRoutes.home].
  final String? initialLocation;

  /// Test seam; production Web defaults to `loadAdminWebFontManifest()`.
  final AdminFontManifestLoader? fontManifestLoader;

  /// Test seam; production creates one controller after the manifest is ready.
  final AdminWorkspacePreparation? preparation;
  final VisualBrightnessController? visualBrightness;

  @override
  State<AdminApp> createState() => _AdminAppState();
}

class _AdminAppState extends State<AdminApp> with WidgetsBindingObserver {
  late final VisualBrightnessController _brightness;
  late final bool _ownsBrightness;
  late final AdminSessionPort _session;
  late final AdminAccessGuard _guard;
  GoRouter? _router;
  late final AdminFontManifestLoader _fontManifestLoader;
  AuthSessionControllerAdminPort? _adapter;
  AdminWebFontManifest? _fontManifest;
  AdminWorkspacePreparation? _preparation;
  Object? _fontManifestError;
  RuntimeHandle? _runtime;
  bool _initialized = false;
  bool _admissionListening = false;
  bool _backgroundStarted = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _ownsBrightness = widget.visualBrightness == null;
    _brightness =
        widget.visualBrightness ??
        VisualBrightnessController(
          VisualBrightness.system,
          kIsWeb ? const SecureFieldVisualStyleStore() : null,
        );
    if (_ownsBrightness) unawaited(_brightness.restore());
    _fontManifestLoader =
        widget.fontManifestLoader ?? _defaultFontManifestLoader;
    _loadFontManifest();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final preparation = _preparation;
    preparation?.setPageVisible(state == AppLifecycleState.resumed);
    if (preparation is AdminWorkspacePreparationController) {
      preparation.refreshEnvironment();
    }
  }

  Future<AdminWebFontManifest> _defaultFontManifestLoader() {
    if (kIsWeb) return loadAdminWebFontManifest();
    // Widget tests and non-Web callers have no versioned Web manifest file.
    return Future<AdminWebFontManifest>.value(
      primaryOnlyAdminWebFontManifest(),
    );
  }

  Future<void> _loadFontManifest() async {
    if (mounted) {
      setState(() => _fontManifestError = null);
    }
    try {
      final manifest = await _fontManifestLoader();
      if (!mounted) return;
      setState(() {
        _fontManifest = manifest;
        _fontManifestError = null;
      });
      _ensurePreparationAndRouter();
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _fontManifest = null;
        _fontManifestError = error;
      });
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialized) return;
    _initialized = true;

    final injected = widget.session;
    final runtime = injected == null ? RuntimeScope.maybeOf(context) : null;
    _runtime = runtime;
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
    _ensurePreparationAndRouter();
  }

  /// Resolve the browser's real document path for the initial route.
  ///
  /// `AdminRoutes.router` receives an explicit location because GoRouter would
  /// otherwise keep its own `/` default in this entrypoint. Strip only the
  /// deployment prefix; the query is preserved for detail deep links.
  String get _initialLocation {
    final configured = widget.initialLocation;
    if (configured != null) return configured;
    if (!kIsWeb) return AdminRoutes.home;
    final uri = adminDocumentLocationUri();
    var path = uri.path;
    const base = '/admins';
    if (path == base) {
      path = '/';
    } else if (path.startsWith('$base/')) {
      path = path.substring(base.length);
    } else if (path.isEmpty) {
      path = '/';
    }
    if (!path.startsWith('/')) path = '/$path';
    return uri.hasQuery ? '$path?${uri.query}' : path;
  }

  void _ensurePreparationAndRouter() {
    final manifest = _fontManifest;
    if (!_initialized || manifest == null) return;
    final initialLocation = _initialLocation;
    adminPublishInitialLocation(initialLocation);

    _preparation ??=
        widget.preparation ??
        (kIsWeb
            ? AdminWorkspacePreparationController(
                fontRegistry: AdminWebFontRegistry(manifest: manifest),
                codePreparation: widget.bindings.codePreparation,
                isSaveData: adminSaveDataEnabled,
              )
            : _ImmediatePreparation(
                codePreparation: widget.bindings.codePreparation,
              ));
    _router ??=
        widget.router ??
        AdminRoutes.router(
          session: _session,
          guard: _guard,
          preparation: _preparation!,
          bindings: widget.bindings,
          loginBuilder: widget.loginBuilder ?? _runtimeLoginBuilder(_runtime),
          initialLocation: initialLocation,
          onLoginReady: _onLoginReady,
        );
    if (!_admissionListening) {
      _admissionListening = true;
      _guard.addListener(_handleAdmission);
    }
    _handleAdmission();
  }

  void _handleAdmission() {
    final preparation = _preparation;
    if (preparation == null || !_guard.allowsWorkspace) return;
    // Admission makes all remaining preparation work required, but it must not
    // create a second task when the login frame already started the one Future.
    preparation.markRequired();
    if (!_backgroundStarted) {
      _startPreparation(preparation);
    }
  }

  /// The login builder's first usable frame is the only background-start gate.
  /// The manifest bootstrap frame is intentionally not enough.
  void _onLoginReady() {
    final preparation = _preparation;
    if (preparation == null) return;
    adminMarkLoginReady();
    if (_backgroundStarted) return;
    _startPreparation(preparation);
  }

  void _startPreparation(AdminWorkspacePreparation preparation) {
    if (_backgroundStarted) return;
    _backgroundStarted = true;
    // The controller records resource failure and exposes retry; swallowing the
    // Future here only prevents an unhandled async error on the notification path.
    unawaited(preparation.ensurePrepared().catchError((_) {}));
  }

  /// 共享登录界面（唯一实现，见 frontend--client-entrypoints 契约 §6）。
  AdminLoginPageBuilder? _runtimeLoginBuilder(RuntimeHandle? runtime) {
    if (runtime == null) return null;
    return (BuildContext context) => SharedLoginPage(
      variant: LoginVariant.admin,
      onAuthenticated: (_) => GoRouter.of(context).go(AdminRoutes.goals),
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    if (_ownsBrightness) _brightness.dispose();
    if (_admissionListening) {
      _guard.removeListener(_handleAdmission);
    }
    _router?.dispose();
    _guard.dispose();
    _adapter?.dispose();
    if (widget.ownsDependencies) {
      widget.dependencies?.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => PaperDensityScope(
    density: const PaperDensity(),
    child: VisualBrightnessScope(
      controller: _brightness,
      child: ListenableBuilder(
        listenable: _brightness,
        builder: (context, _) => _buildApp(),
      ),
    ),
  );

  Widget _buildApp() {
    final manifest = _fontManifest;
    if (manifest == null) {
      return MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: AppTheme.of(Brightness.light, palette: AppColors.adminLight),
        darkTheme: AppTheme.dark(admin: true),
        themeMode: _brightness.themeMode,
        // A temporary Navigator would switch Web to single-entry history
        // and push a duplicate /admins/ before the router takes over.
        builder: (context, _) => AdminFontManifestBootstrap(
          error: _fontManifestError,
          onRetry: _loadFontManifest,
        ),
      );
    }
    _ensurePreparationAndRouter();
    final router = _router;
    if (router == null) {
      return MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: AppTheme.of(Brightness.light, palette: AppColors.adminLight),
        darkTheme: AppTheme.dark(admin: true),
        themeMode: _brightness.themeMode,
        // A temporary Navigator would switch Web to single-entry history
        // and push a duplicate /admins/ before the router takes over.
        builder: (context, _) =>
            AdminFontManifestBootstrap(onRetry: _loadFontManifest),
      );
    }
    final app = MaterialApp.router(
      title: 'Pandora Actions · 管理后台',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.of(
        Brightness.light,
        palette: AppColors.adminLight,
        fontFamilyFallback: manifest.fallbackFamilies,
      ),
      darkTheme: AppTheme.dark(
        admin: true,
        fontFamilyFallback: manifest.fallbackFamilies,
      ),
      themeMode: _brightness.themeMode,
      routerConfig: router,
      builder: (context, child) {
        final routed = AdminSessionScope(
          session: _session,
          guard: _guard,
          child: child ?? const SizedBox.shrink(),
        );
        final setup = widget.dependencies?.setup;
        return setup == null
            ? routed
            : AdminSetupGate(port: setup, child: routed);
      },
    );
    final dependencies = widget.dependencies;
    if (dependencies == null) return app;
    return AdminPageDependenciesScope(dependencies: dependencies, child: app);
  }
}

/// Non-Web widget-test seam. The production Web entrypoint always uses the
/// real controller; VM tests have no browser runtime to prepare, but they must
/// still load deferred page libraries through the bindings hook before ready.
class _ImmediatePreparation extends ChangeNotifier
    implements AdminWorkspacePreparation {
  _ImmediatePreparation({Future<void> Function()? codePreparation})
    : _codePreparation = codePreparation,
      _ready = codePreparation == null;

  final Future<void> Function()? _codePreparation;
  Future<void>? _preparation;
  Object? _error;
  bool _ready;

  @override
  bool get isReady => _ready;

  @override
  bool get isPreparing => _preparation != null && !_ready;

  @override
  Object? get error => _error;

  @override
  Future<void> ensurePrepared() {
    if (_ready) return Future<void>.value();
    return _preparation ??= _load();
  }

  Future<void> _load() async {
    try {
      await _codePreparation!();
      _ready = true;
      _error = null;
      _preparation = null;
      notifyListeners();
    } catch (error) {
      _error = error;
      _preparation = null;
      notifyListeners();
    }
  }

  @override
  Future<void> retry() {
    if (_ready) return Future<void>.value();
    _error = null;
    _preparation = null;
    return ensurePrepared();
  }

  @override
  void markRequired() {}

  @override
  void setPageVisible(bool visible) {}

  @override
  void setSaveData(bool saveData) {}
}
