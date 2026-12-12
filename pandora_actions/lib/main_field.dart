import 'dart:async';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';

import 'core/auth/auth_repository.dart';
import 'core/auth/auth_session.dart';
import 'core/auth/auth_session_controller.dart';
import 'field/api/field_backend_dependencies.dart';
import 'field/api/field_data_sources.dart';
import 'field/features/notifications/push/emas_push_bootstrap.dart';
import 'field/splash/field_home_preload.dart';
import 'core/auth/session_store.dart';
import 'core/runtime/runtime.dart';
import 'core/theme/visual_brightness.dart';
import 'field/field_app.dart';
import 'field/splash/field_splash_screen.dart';
import 'field/style/field_visual_style.dart';
import 'field/style/field_visual_style_store.dart';

/// 员工端入口。
///
/// 构建：
///   flutter build apk -t lib/main_field.dart
///
/// 本文件只包含员工端代码：共享部分来自 `core/`，员工端界面来自 `field/`，
/// 绝不 import `admin/`。管理端代码因此不会进入员工端产物。
///
/// 入口负责：绑定初始化、Web 路径路由、运行时信息、会话控制器，
/// 并把它们注入 [RuntimeScope]。开屏仅在恢复会话经服务端确认后预加载首页首屏与未读数。
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // 只安装推送点击桥并回收冷启动 payload；未登录不注册/不绑定，失败不阻止启动。
  // 不阻塞 runApp：payload 先由原生一次性槽保留，桥就绪后由 FieldApp 的
  // taps listener 统一消费，避免测试/平台通道异常拖住整个启动。
  unawaited(EmasPushBootstrap.initialize());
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
///
/// [splashMinimum] 是开屏最短停留时长；默认 3 秒，测试可传 [Duration.zero]。
Widget fieldAppRoot(
  RuntimeHandle runtime, {
  Duration splashMinimum = fieldSplashMinimumDuration,
  FieldDataSources Function(RuntimeHandle runtime)? dataSourcesFactory,
}) => RuntimeScope(
  handle: runtime,
  child: _FieldVisualStyleRoot(
    key: ObjectKey(runtime),
    runtime: runtime,
    splashMinimum: splashMinimum,
    dataSourcesFactory: dataSourcesFactory,
  ),
);

/// 生产入口持有本机偏好；FieldApp 本身仍支持无插件的程序注入。
class _FieldVisualStyleRoot extends StatefulWidget {
  const _FieldVisualStyleRoot({
    super.key,
    required this.runtime,
    required this.splashMinimum,
    this.dataSourcesFactory,
  });
  final RuntimeHandle runtime;
  final FieldDataSources Function(RuntimeHandle runtime)? dataSourcesFactory;
  final Duration splashMinimum;
  @override
  State<_FieldVisualStyleRoot> createState() => _FieldVisualStyleRootState();
}

class _FieldVisualStyleRootState extends State<_FieldVisualStyleRoot> {
  late final FieldVisualStyleController _style;
  late final VisualBrightnessController _brightness;
  late final DateTime _splashStartedAt;
  bool _styleReady = false;
  bool _splashElapsed = false;
  FieldBackendDependencies? _startupBackend;
  FieldHomePreload? _injectedPreload;
  String? _preloadKey;
  static String? _sessionKey(AuthSession? s) => s == null
      ? null
      : '${s.endpoint.name}\u0000${s.user.id}\u0000${s.refreshToken ?? s.token}';

  Future<void> _prepareHome() async {
    final outcome = await widget.runtime.initialSessionValidation;
    if (!mounted ||
        (_splashElapsed && _styleReady) ||
        outcome is! AuthValidationValid ||
        !identical(widget.runtime.session.session, outcome.session)) {
      return;
    }
    _preloadKey = _sessionKey(outcome.session);
    final factory = widget.dataSourcesFactory;
    if (factory != null) {
      _injectedPreload = FieldHomePreload(
        factory(widget.runtime),
        widget.runtime.businessTime,
      );
    } else {
      _startupBackend = FieldBackendDependencies.tryCreate(
        widget.runtime,
        preloadHome: true,
      );
    }
  }

  FieldBackendDependencies? _takeBackend(RuntimeHandle runtime) {
    final prepared = _startupBackend;
    _startupBackend = null;
    if (_preloadKey == _sessionKey(runtime.session.session)) return prepared;
    prepared?.dispose();
    return null;
  }

  FieldDataSources _takeInjectedSources(RuntimeHandle runtime) {
    final prepared = _injectedPreload;
    if (prepared != null &&
        _preloadKey == _sessionKey(runtime.session.session)) {
      // 只在当前启动会话移交一次，后续重新登录创建全新数据源。
      _preloadKey = null;
      return prepared.sources;
    }
    return widget.dataSourcesFactory!(runtime);
  }

  @override
  void initState() {
    super.initState();
    _splashStartedAt = DateTime.now();
    const store = SecureFieldVisualStyleStore();
    _style = FieldVisualStyleController(null, store);
    _brightness = VisualBrightnessController(VisualBrightness.system, store);
    Future.wait<void>(<Future<void>>[_style.restore(), _brightness.restore()])
        .then((_) {
          if (mounted) setState(() => _styleReady = true);
        });
    _waitSplashMinimum();
    _prepareHome();
  }

  /// 开屏至少停留 [fieldSplashMinimumDuration]；主题恢复更慢时继续等主题。
  Future<void> _waitSplashMinimum() async {
    final Duration remaining = remainingSplashDelay(
      startedAt: _splashStartedAt,
      now: DateTime.now(),
      minimum: widget.splashMinimum,
    );
    if (remaining > Duration.zero) {
      await Future<void>.delayed(remaining);
    }
    if (mounted) setState(() => _splashElapsed = true);
  }

  @override
  void dispose() {
    _startupBackend?.dispose();
    _injectedPreload?.dispose();
    _style.dispose();
    _brightness.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_styleReady && _splashElapsed) {
      return FieldApp(
        visualStyle: _style,
        visualBrightness: _brightness,
        backendDependenciesFactory: _takeBackend,
        dataSourcesFactory: widget.dataSourcesFactory == null
            ? null
            : _takeInjectedSources,
      );
    }
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: _style.value.theme(Brightness.light),
      darkTheme: _style.value.theme(Brightness.dark),
      themeMode: _brightness.value.themeMode,
      home: const FieldSplashScreen(),
    );
  }
}
