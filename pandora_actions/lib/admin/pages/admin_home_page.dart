import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

/// 管理端首页 —— 占位页。
///
/// 需求文档尚在分析中，此处刻意不引入任何业务假设。
///
/// ⚠️ 管理端必须在应用内提供搜索能力：浏览器原生 Ctrl+F 对 Flutter Web
/// 无效（页面文字渲染在 canvas 上，不存在于 DOM 中，经实测确认）。
/// 见 openspec/changes/archive/2026-09-19-bootstrap-scaffold/design.md 技术验证结论 3.5。
class AdminHomePage extends StatelessWidget {
  const AdminHomePage({super.key});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        backgroundColor: scheme.primaryContainer,
        title: const Text('Pandora Actions · 管理后台'),
        actions: [
          TextButton.icon(
            onPressed: () => context.go('/system'),
            icon: const Icon(Icons.info_outline, size: 18),
            label: const Text('系统信息'),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.dashboard_outlined, size: 64, color: scheme.primary),
              const SizedBox(height: 16),
              Text('管理后台', style: Theme.of(context).textTheme.headlineSmall),
              const SizedBox(height: 8),
              const Text(
                '脚手架占位页。业务功能待需求分析返回后填充。',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 24),
              OutlinedButton(
                onPressed: () => context.go('/system'),
                child: const Text('前往二级路由（验证深链）'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
