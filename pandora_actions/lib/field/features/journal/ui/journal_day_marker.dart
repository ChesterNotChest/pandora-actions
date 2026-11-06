import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme.dart';

/// 日志首页与目标员工月历共用的唯一日号 marker。
///
/// 只负责两种视觉事实：已保存日志 = 浅绿填充；业务今天 = 描边。二者可同时
/// 出现。选中状态由日期格/读屏语义表达，marker 内不再画内环、inset 或第二圈，
/// 因此不会缩放/截断数字。点击与 Semantics 由持有真实回调的调用方决定；
/// 没有真实回调时本控件不产生任何可点击语义。
class JournalDayMarker extends StatelessWidget {
  const JournalDayMarker({
    super.key,
    required this.day,
    required this.hasJournal,
    required this.isToday,
    this.inMonth = true,
    this.diameter = 28,
    this.fontSize,
    this.weekendDateColor,
    this.adjacentWeekendDateColor,
  });

  /// 业务日期（只使用 day 字段显示日号）。
  final DateTime day;

  /// 该业务日是否存在**已保存**日志；草稿不得传 true。
  final bool hasJournal;

  /// 是否业务今天。
  final bool isToday;

  /// 是否属于当前显示月份（相邻月份日期用次要文字色）。
  final bool inMonth;

  /// 标记圆形直径；日志首页 36，共享月视图使用月视图日号行高。
  final double diameter;

  /// 目标详情 compact 月/周可显式传 11dp；null 保持原 body 字号。
  final double? fontSize;

  /// 本月周六/周日文字色；null 使用主题的次要文字色（较淡）。
  final Color? weekendDateColor;

  /// 相邻月周六/周日文字色；null 使用更淡的次要文字色。
  final Color? adjacentWeekendDateColor;

  @override
  Widget build(BuildContext context) {
    final AppColors colors = AppTheme.colors(context);
    final AppTextStyles text = AppTheme.text(context);
    final bool weekend =
        day.weekday == DateTime.saturday || day.weekday == DateTime.sunday;
    final Color dateColor = !inMonth
        ? (weekend
              ? (adjacentWeekendDateColor ??
                    colors.inkMuted.withValues(alpha: 0.7))
              : colors.inkMuted)
        : (weekend ? (weekendDateColor ?? colors.inkMuted) : colors.ink);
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
          child: Text(
            '${day.day}',
            maxLines: 1,
            softWrap: false,
            textAlign: TextAlign.center,
            style: text.body.copyWith(
              color: dateColor,
              fontSize: fontSize,
              height: fontSize == null ? null : 1,
              fontWeight: hasJournal || isToday || inMonth
                  ? FontWeight.w600
                  : FontWeight.w400,
            ),
          ),
        ),
      ),
    );
  }
}
