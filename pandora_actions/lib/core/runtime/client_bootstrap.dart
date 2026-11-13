import 'dart:async';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/widgets.dart';

import '../api/adapters/auth_repository_adapter.dart';
import '../auth/auth_repository.dart';
import '../auth/auth_session_controller.dart';
import '../auth/session_store.dart';
import '../router/app_router.dart';
import 'client_endpoint.dart';
import 'runtime_info.dart';
import 'runtime_scope.dart';

/// 入口启动流程：绑定、路由策略、运行时信息、会话控制器。
///
/// 刻意保持"零业务请求"：启动只读取本机会话记录（本地安全存储），
/// 不预取组织、人员、任务等登录后页面的数据（见
/// frontend--client-entrypoints「管理端以发布构建加载当前页面所需资源」）。
class ClientBootstrap {
  const ClientBootstrap._();

  /// 创建运行时依赖并（可选）开始恢复本机会话。
  ///
  /// [repositoryFactory] 是测试与集成注入的入口；为 null 时使用
  /// [AuthRepositoryAdapter.create]：配置了合法 `PANDORA_API_BASE_URL` 就
  /// 返回真实 generated 客户端实现，未配置才返回明确失败的不可用实现。
  ///
  /// [isWeb] 与 [isRelease]/[isProfile] 一样是可注入的平台事实（默认取编译期常量），
  /// 用于在测试里验证 Web 部署属性（管理端默认基础路径 `/admins/`）。
  ///
  /// 员工端从安全存储恢复出会话后，默认再向服务端确认一次：访问凭据
  /// 已到期时用长期刷新凭据换取新访问凭据并持久化，已撤销但仍留在本机
  /// 的凭据也会立即失效。确认不阻塞首帧，也不读取任何登录后的业务数据；
  /// 管理端保持原有确认路径。
  static Future<RuntimeHandle> start(
    ClientEndpoint endpoint, {
    AuthRepositoryFactory? repositoryFactory,
    SessionStore? sessionStore,
    Map<String, String> defines = RuntimeDefines.all,
    DateTime Function()? clock,
    bool restoreSessionOnStart = true,
    bool confirmRestoredFieldSession = true,
    bool initializeBindings = true,
    bool usePathRouting = true,
    bool isWeb = kIsWeb,
  }) async {
    if (initializeBindings) {
      WidgetsFlutterBinding.ensureInitialized();
    }
    if (usePathRouting) {
      // 仅 Web 生效；原生与测试环境为空操作。
      AppRouter.usePathRouting();
    }

    final info = RuntimeInfo.resolve(
      endpoint: endpoint,
      defines: defines,
      isWeb: isWeb,
      startedAt: clock?.call(),
    );
    final repository =
        repositoryFactory?.call(info) ?? AuthRepositoryAdapter.create(info);
    final store = sessionStore ?? const SecureSessionStore();
    final session = AuthSessionController(
      endpoint: endpoint,
      repository: repository,
      store: store,
      clock: clock,
    );

    final handle = RuntimeHandle(
      info: info,
      authRepository: repository,
      businessApiConnected: repository is BackendAuthRepository,
      session: session,
      sessionStore: store,
    );
    if (restoreSessionOnStart) {
      // 不阻塞首帧：登录页必须尽快可用；恢复完成后由 refreshListenable 重新判定。
      unawaited(
        session.restore().then((_) {
          if (endpoint != ClientEndpoint.field ||
              !confirmRestoredFieldSession ||
              !session.isSignedIn ||
              repository is UnavailableAuthRepository) {
            return;
          }
          // 确认成功会把顺延后的 expiresAt 写回安全存储；服务端已撤销或
          // 过期时由控制器清除本机会话并回到登录页。不能把失败伪造成登录。
          unawaited(session.validateSession());
        }),
      );
    }
    return handle;
  }

  /// 编译期是否配置了后端地址；运行时请优先读
  /// `RuntimeHandle.businessApiConnected`（它反映本次启动实际注入的仓库）。
  static bool get isBusinessApiConnected =>
      AuthRepositoryAdapter.isContractConnected;
}
