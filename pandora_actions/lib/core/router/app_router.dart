import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_web_plugins/url_strategy.dart';

/// 路由基础设施 —— 员工端与管理端共用。
///
/// 本文件只提供两端都需要的公共能力。**各自的路由表由各自定义**：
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
  ///   路径路由 → /admins/orders/123
  ///   hash 路由 → /admins/#/orders/123
  ///
  /// 管理端选路径路由，因为后台地址常被复制粘贴分享。代价是服务端
  /// 必须实现 SPA 深链回退，否则直接访问深层地址会 404。
  ///
  /// 见 openspec/changes/bootstrap-scaffold/design.md 决策 D2。
  static void usePathRouting() => usePathUrlStrategy();

  /// **在 [usePathRouting] 之前调用**，捕获地址栏里的路径。
  ///
  /// 【为什么必须先取】
  /// 切到路径路由之后，引擎会把地址栏规整到它认定的初始路由（实测为 `/`），
  /// 那时再读 `Uri.base` 拿到的已经不是用户输入的地址了。深链能否停在原处，
  /// 就取决于这一步的先后。
  ///
  /// 【为什么不能用 GoRouter 的 initialLocation】
  /// 写死 `'/'` 会把地址栏盖掉；传 `null` 让它取引擎的 `defaultRouteName`，
  /// 而**实测本工程下它恒为 `'/'`**。两种写法后果相同：直接访问
  /// `/admins/tasks` 被拉回首页，页面内刷新也停不住 —— 而
  /// openspec/specs/admin-web-hosting 明确要求这两件事成立。
  ///
  /// ⚠️ [mountPath] 必须与构建时的 `--base-href`、以及服务端的挂载路径
  ///    （`AdminWebConfig.ADMIN_PATH`）一致。**三处成对修改**。
  ///    员工端挂在根下，用默认值即可。
  static String captureInitialLocation({String mountPath = '/'}) {
    if (!kIsWeb) return '/';
    var path = Uri.base.path;
    if (mountPath != '/' && path.startsWith(mountPath)) {
      path = path.substring(mountPath.length);
    }
    if (path.isEmpty) return '/';
    return path.startsWith('/') ? path : '/$path';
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
            Icon(Icons.search_off, size: 64, color: scheme.outline),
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
