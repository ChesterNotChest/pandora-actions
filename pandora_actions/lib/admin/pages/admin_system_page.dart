import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

/// 管理端二级路由 —— 系统信息页。
///
/// 存在两个目的：
/// 1. 作为二级路由的占位，验证 `/admins/system` 可被直接访问与刷新
/// 2. 承载与领域无关的运行时信息，任何后台都需要
class AdminSystemPage extends StatelessWidget {
  const AdminSystemPage({super.key});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final rows = <(String, String)>[
      ('运行平台', kIsWeb ? 'Web' : defaultTargetPlatform.name),
      ('构建模式', kReleaseMode ? 'release' : (kProfileMode ? 'profile' : 'debug')),
      ('渲染器', kIsWeb ? 'CanvasKit / skwasm' : '原生'),
    ];

    return Scaffold(
      appBar: AppBar(
        backgroundColor: scheme.primaryContainer,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => context.go('/'),
        ),
        title: const Text('系统信息'),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('运行时信息',
                    style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: 16),
                for (final (label, value) in rows)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Row(
                      children: [
                        SizedBox(
                          width: 120,
                          child: Text(label,
                              style: TextStyle(color: scheme.outline)),
                        ),
                        Expanded(
                          child: SelectableText(
                            value,
                            style: const TextStyle(fontWeight: FontWeight.w500),
                          ),
                        ),
                      ],
                    ),
                  ),
                const SizedBox(height: 24),
                const Text(
                  '提示：本页可通过地址栏直接访问与刷新，'
                  '用于验证服务端的 SPA 深链回退。',
                  style: TextStyle(fontSize: 12),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
