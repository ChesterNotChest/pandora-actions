import 'package:flutter/material.dart';

import 'package:pandora_actions/core/theme/app_theme.dart';

/// 当天日志页眉中的业务日期。
///
/// 规格「当天编辑与历史阅读分区」：日期按统一日粒度格式 `YYYY.MM.DD 周X`
/// 显示当天日期，**右侧不保留修改按钮**（修改与重写是编辑区里的动作）。
/// v3 版式只在页面页眉显示一次日期，不在正文卡片或历史入口重复。
class JournalDateBar extends StatelessWidget {
  const JournalDateBar({super.key, required this.businessDate});

  /// 本页正在编辑的东八区业务日。
  final DateTime businessDate;

  @override
  Widget build(BuildContext context) {
    final AppTextStyles text = AppTheme.text(context);
    return Padding(
      // 页眉外框只有 4：补 12 后与正文 16 的页面边距对齐。
      padding: const EdgeInsets.only(left: AppSpace.sm),
      child: Text(
        AppDate.day(businessDate),
        style: text.body.copyWith(fontWeight: FontWeight.w600),
        semanticsLabel: '日志日期 ${AppDate.day(businessDate)}',
        maxLines: 1,
        softWrap: false,
        overflow: TextOverflow.ellipsis,
      ),
    );
  }
}
