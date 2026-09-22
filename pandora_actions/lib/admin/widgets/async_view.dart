import 'package:flutter/material.dart';

/// 加载中 / 出错 / 空 —— 一次异步取数的三种落空方式。
///
/// 三者是同一件事的三个面：都表示「现在没有内容可看」。收在一个组件里，
/// 免得四个页面各写一种转圈样式、各写一句空态文案。
///
/// [error] 非空优先于 [loading]：失败之后转圈没有意义，用户要的是那句话
/// 和重试按钮。
class AsyncView extends StatelessWidget {
  const AsyncView({
    super.key,
    required this.loading,
    required this.error,
    required this.isEmpty,
    required this.child,
    this.onRetry,
    this.emptyText = '暂无数据',
    this.emptyHint,
    this.emptyIcon = Icons.inbox_outlined,
  });

  final bool loading;

  /// 失败文案；为 null 表示这次取数是成功的。
  final String? error;

  final bool isEmpty;
  final Widget child;

  /// 出错时的重试回调。给出即显示「重试」按钮。
  final VoidCallback? onRetry;

  final String emptyText;
  final String? emptyHint;
  final IconData emptyIcon;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    if (loading) {
      return const Center(child: CircularProgressIndicator());
    }

    final message = error;
    if (message != null) {
      return Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.error_outline, size: 48, color: scheme.error),
              const SizedBox(height: 12),
              Text(
                message,
                textAlign: TextAlign.center,
                style: TextStyle(color: scheme.error),
              ),
              if (onRetry != null) ...[
                const SizedBox(height: 16),
                OutlinedButton.icon(
                  onPressed: onRetry,
                  icon: const Icon(Icons.refresh, size: 18),
                  label: const Text('重试'),
                ),
              ],
            ],
          ),
        ),
      );
    }

    if (isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(emptyIcon, size: 48, color: scheme.outline),
            const SizedBox(height: 12),
            Text(emptyText, style: TextStyle(color: scheme.outline)),
            if (emptyHint != null) ...[
              const SizedBox(height: 6),
              Text(
                emptyHint!,
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12, color: scheme.outline),
              ),
            ],
          ],
        ),
      );
    }

    return child;
  }
}
