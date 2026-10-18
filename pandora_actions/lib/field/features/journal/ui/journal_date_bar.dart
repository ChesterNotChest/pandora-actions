import 'package:flutter/material.dart';

import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';

/// 当天日志的正文日期栏。
///
/// 规格「当天编辑与历史阅读分区」：日期栏按统一日粒度格式 `YYYY.MM.DD 周X`
/// 显示当天日期，**右侧不保留修改按钮**（修改与重写是编辑区里的动作）。
/// 日期格式一律取 [AppDate]，页面不自己拼第二套写法。
class JournalDateBar extends StatelessWidget {
  const JournalDateBar({super.key, required this.businessDate});

  /// 本页正在编辑的东八区业务日。
  final DateTime businessDate;

  @override
  Widget build(BuildContext context) {
    final AppColors colors = AppTheme.colors(context);
    final AppTextStyles text = AppTheme.text(context);
    return Row(
      children: <Widget>[
        PaperIcon(
          PaperGlyph.journal,
          size: 20,
          color: colors.inkMuted,
          semanticLabel: '当天日志',
        ),
        const SizedBox(width: AppSpace.iconText),
        Expanded(
          child: Text(
            AppDate.day(businessDate),
            style: text.section,
            semanticsLabel: '日志日期 ${AppDate.day(businessDate)}',
          ),
        ),
        // 规格明确：日期栏右侧不保留修改按钮，这里刻意不放置任何动作。
      ],
    );
  }
}
