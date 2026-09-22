import 'package:flutter/material.dart';

/// 工作区里一页的骨架：标题行 + 主体。
///
/// 左侧导航由外壳 [AdminShell] 提供，故页面只管自己那一块 —— 标题、右上角的
/// 动作、以及下面的内容。四个页面共用这一个骨架，免得各写一套间距与标题层级。
class AdminPageScaffold extends StatelessWidget {
  const AdminPageScaffold({
    super.key,
    required this.title,
    required this.child,
    this.description,
    this.actions = const <Widget>[],
  });

  final String title;

  /// 标题下的一行说明。用来交代本页是这条闭环里的哪一步。
  final String? description;

  /// 右上角的动作按钮。
  final List<Widget> actions;

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 20, 24, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: theme.textTheme.headlineSmall),
                    if (description != null) ...[
                      const SizedBox(height: 4),
                      Text(
                        description!,
                        style: theme.textTheme.bodySmall
                            ?.copyWith(color: theme.colorScheme.outline),
                      ),
                    ],
                  ],
                ),
              ),
              if (actions.isNotEmpty) ...[
                const SizedBox(width: 16),
                Wrap(spacing: 8, children: actions),
              ],
            ],
          ),
          const SizedBox(height: 16),
          Expanded(child: child),
        ],
      ),
    );
  }
}
