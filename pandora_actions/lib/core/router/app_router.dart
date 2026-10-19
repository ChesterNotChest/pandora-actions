import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_web_plugins/url_strategy.dart';
import 'package:go_router/go_router.dart';

import '../ui/paper_ui.dart';

/// 两端共用的路由路径常量。
///
/// 只放"两端同名同义"的位置；各端的路由表仍由各自 owner 定义。
/// 应用内路径**不得**重复 `/admins` 前缀：基础路径由构建参数
/// `--base-href=/admins/` 提供。
class AppRoutes {
  const AppRoutes._();

  static const String root = '/';

  /// 登录页。员工端与管理端各自挂同一路径，界面用
  /// `SharedLoginPage(variant: ...)` 区分。
  static const String login = '/login';

  static bool isLoginLocation(String location) =>
      location == login ||
      location.startsWith('$login/') ||
      location.startsWith('$login?');
}

/// 路由基础设施 —— 员工端与管理端共用。
///
/// 本文件只提供两端都需要的通用能力。**各自的路由表由各自定义**：
/// - 员工端：`lib/field/field_app.dart`
/// - 管理端：`lib/admin/admin_app.dart`
///
/// 两端路由不共享，因为它们的页面集合完全不同，且共享路由会破坏
/// 「一个入口的产物不含另一端代码」这条约束。
class AppRouter {
  const AppRouter._();

  /// 启用路径路由（而非 hash 路由）。
  ///
  /// 区别在浏览器地址栏：
  ///   路径路由 → /admins/system
  ///   hash 路由 → /admins/#/system
  ///
  /// 管理端选路径路由，因为后台地址常被复制粘贴分享。代价是服务端
  /// 必须实现 SPA 深链回退，否则直接访问深层地址会 404。
  ///
  /// 仅在 Web 生效：原生端与测试环境调用它是空操作（原生没有地址栏，
  /// 也不存在 Web 的 URL 策略实现）。
  static void usePathRouting() {
    if (!kIsWeb) {
      return;
    }
    usePathUrlStrategy();
  }

  /// 用两端共用的默认值组装 [GoRouter]。
  ///
  /// 各端只管传自己的 [routes]；未匹配路由统一落到 [NotFoundPage]，
  /// 会话变化通过 [refreshListenable]（传 `AuthSessionController`）触发重判。
  static GoRouter createRouter({
    required List<RouteBase> routes,
    String initialLocation = AppRoutes.root,
    GoRouterRedirect? redirect,
    Listenable? refreshListenable,
    String? restorationScopeId,
    bool debugLogDiagnostics = false,
    GoRouterWidgetBuilder? errorBuilder,
  }) {
    return GoRouter(
      routes: routes,
      initialLocation: initialLocation,
      redirect: redirect,
      refreshListenable: refreshListenable,
      restorationScopeId: restorationScopeId,
      debugLogDiagnostics: debugLogDiagnostics,
      errorBuilder: errorBuilder ?? defaultErrorBuilder,
    );
  }

  static GoRouterWidgetBuilder get defaultErrorBuilder =>
      (context, state) => NotFoundPage(location: state.uri.toString());

  /// 当前位置（含查询串）。
  static String currentLocation(BuildContext context) =>
      GoRouterState.of(context).uri.toString();

  static bool canPop(BuildContext context) => context.canPop();

  /// 返回上一页；没有可返回的历史时回到首页。
  static void back(BuildContext context) {
    if (context.canPop()) {
      context.pop();
      return;
    }
    context.go(AppRoutes.root);
  }
}

/// 未匹配到任何路由时的兜底页，两端共用。
class NotFoundPage extends StatelessWidget {
  const NotFoundPage({super.key, required this.location});

  final String location;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        backgroundColor: scheme.surfaceContainerHighest,
        title: const Text('页面不存在'),
      ),
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const PaperIcon(
              PaperGlyph.search,
              size: 64,
              semanticLabel: '页面不存在',
            ),
            const SizedBox(height: 16),
            const Text('找不到该页面', style: TextStyle(fontSize: 20)),
            const SizedBox(height: 8),
            SelectableText(
              location,
              style: TextStyle(fontSize: 14, color: scheme.outline),
            ),
          ],
        ),
      ),
    );
  }
}
