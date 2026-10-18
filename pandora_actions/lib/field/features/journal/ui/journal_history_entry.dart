import 'package:flutter/material.dart';

import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';

/// 日志主页面首屏底部的「历史日志 · 查看全部」入口。
///
/// 规格「日志的新增与历史查询」：点它进入**独立历史列表子视图**；
/// 主页面本身不嵌入历史摘要列表，也不因此新增底部顶层入口。
class JournalHistoryEntry extends StatelessWidget {
  const JournalHistoryEntry({super.key, required this.onTap});

  /// 进入历史列表子视图。
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final AppColors colors = AppTheme.colors(context);
    final AppTextStyles text = AppTheme.text(context);
    return PaperCard(
      onTap: onTap,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpace.md,
        vertical: AppSpace.sm,
      ),
      child: Row(
        children: <Widget>[
          PaperIcon(
            PaperGlyph.list,
            size: AppIconSize.action,
            color: colors.inkMuted,
            semanticLabel: '历史日志',
          ),
          const SizedBox(width: AppSpace.iconText),
          Expanded(child: Text('历史日志 · 查看全部', style: text.nav)),
          PaperIcon(
            PaperGlyph.chevronRight,
            size: 20,
            color: colors.inkMuted,
            semanticLabel: '进入历史列表',
          ),
        ],
      ),
    );
  }
}
