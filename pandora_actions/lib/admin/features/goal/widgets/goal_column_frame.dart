import 'package:flutter/material.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';

/// 管理端目标页的列区外框：标题 + 动作 + 内容区 + 底部区。
///
/// 外框高度由父级（两栏等高布局）统一给定：内容多少、空态、加载与失败
/// 都不改变外框高度，内容在内容区内滚动或分页。
class GoalColumnFrame extends StatelessWidget {
  const GoalColumnFrame({
    super.key,
    required this.title,
    required this.body,
    this.titleSuffix,
    this.subtitle,
    this.actions = const <Widget>[],
    this.footer,
  });

  /// 列区可见标题（目标池一栏必须是「目标池」）。
  final String title;

  /// 标题旁的数量摘要等上下文，不替代标题。
  final String? titleSuffix;
  final String? subtitle;
  final List<Widget> actions;

  /// 内容区（超出时在内容区内滚动）。
  final Widget body;

  /// 底部区：保存、分页、状态说明等。
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    final colors = AppTheme.colors(context);
    final text = AppTheme.text(context);
    return PaperCard(
      clip: true,
      padding: const EdgeInsets.all(AppSpace.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: AppSpace.sm,
            runSpacing: AppSpace.xs,
            children: <Widget>[
              // 标题与数量摘要可换行：窄列 + 1.3 字号时，固定单行会把
              // 「展示配置 · 已选 6/10」顶出列区 24 像素。
              Wrap(
                spacing: AppSpace.xs,
                runSpacing: AppSpace.xxs,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: <Widget>[
                  Semantics(
                    header: true,
                    child: Text(title, style: text.section),
                  ),
                  if (titleSuffix != null)
                    Text(
                      titleSuffix!,
                      style: text.dense.copyWith(color: colors.inkMuted),
                    ),
                ],
              ),
              if (actions.isNotEmpty)
                Wrap(
                  spacing: AppSpace.xs,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: actions,
                ),
            ],
          ),
          if (subtitle != null)
            Padding(
              padding: const EdgeInsets.only(top: AppSpace.xxs),
              child: Text(
                subtitle!,
                style: text.dense.copyWith(color: colors.inkMuted),
              ),
            ),
          const SizedBox(height: AppSpace.sm),
          Expanded(child: body),
          if (footer != null) ...<Widget>[
            const SizedBox(height: AppSpace.sm),
            footer!,
          ],
        ],
      ),
    );
  }
}
