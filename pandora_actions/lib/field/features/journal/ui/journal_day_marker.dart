import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme.dart';

/// 共享日志日号标记：已保存日期浅绿填充，今天使用边框，选中状态另加内环。
///
/// 本控件只负责**视觉**；点击、Semantics 与按钮语义由调用方按真实回调决定：
/// * 日志首页日期格由整格点击承担（日期格本身进入当天日志/补写）；
/// * 目标员工月视图只在存在真实日志全文回调时，把日号作为独立动作；
/// * 没有真实回调时不得由本控件产生可点击语义。
class JournalDayMarker extends StatelessWidget {
  const JournalDayMarker({
    super.key,
    required this.day,
    required this.hasJournal,
    required this.isToday,
    this.isSelected = false,
    this.inMonth = true,
    this.diameter = 28,
  });

  /// 业务日期（只用 day 字段显示日号）。
  final DateTime day;

  /// 该业务日是否存在**已保存**日志；草稿不得传 true。
  final bool hasJournal;

  /// 是否业务今天。
  final bool isToday;

  /// 是否选中日期；与今天同时出现时两种视觉都保留。
  final bool isSelected;

  /// 是否属于当前显示月份（相邻月份日期用次要文字色）。
  final bool inMonth;

  /// 标记圆形直径；日志首页使用 36，共享月视图使用月视图日号行高。
  final double diameter;

  @override
  Widget build(BuildContext context) {
    final AppColors colors = AppTheme.colors(context);
    final AppTextStyles text = AppTheme.text(context);
    final double innerInset = isSelected ? 6 : 0;
    return SizedBox(
      width: diameter,
      height: diameter,
      child: DecoratedBox(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: hasJournal ? colors.mint : null,
          border: isToday ? Border.all(color: colors.ink, width: 1.5) : null,
        ),
        child: Center(
          child: Container(
            width: diameter - innerInset,
            height: diameter - innerInset,
            alignment: Alignment.center,
            decoration: isSelected
                ? BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: colors.focus, width: 2),
                  )
                : null,
            child: Text(
              '${day.day}',
              maxLines: 1,
              textAlign: TextAlign.center,
              style: text.body.copyWith(
                color: inMonth ? colors.ink : colors.inkMuted,
                fontWeight: hasJournal || isToday || isSelected || inMonth
                    ? FontWeight.w600
                    : FontWeight.w400,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
