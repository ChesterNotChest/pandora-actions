import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/ui/paper_ui.dart';
import 'profile_models.dart';

/// 当月「是否保存过日志」的二值热图（东八区自然月，周一起始）。
///
/// 规格口径（frontend--field-profile「展示活跃度与工作量」）：
/// * 有日志记 1、无日志记 0，同一天的后续编辑不重复增加；
/// * **不**按日志字数或其它强度着色，也不使用任务完成率之类的替代指标。
///
/// 每个日格用三重方式表达状态，不依赖颜色单独表意：
/// 已保存 = 柔和黄底 + 内容表面外框 + ✓ 形状 + 语义标签「… 已保存日志」；
/// 未保存 = 内容表面 + 轻线 + 语义标签「… 未保存日志」。悬停/长按有日期提示。
class ProfileActivityHeatmap extends StatelessWidget {
  const ProfileActivityHeatmap({super.key, required this.stats});

  final ProfileMonthlyStats stats;

  /// 日格 widget 的稳定 Key（元素复用按日定位）。
  static Key cellKey(int day) => ValueKey<String>('profile-activity-cell-$day');

  /// 日格的稳定 Key：`profile-activity-day-<日>`（语义标签与测试定位）。
  static Key dayKey(int day) => ValueKey<String>('profile-activity-day-$day');

  @override
  Widget build(BuildContext context) {
    final AppTextStyles text = AppTheme.text(context);
    final ProfileMonth month = stats.month;

    // 周一起始：1 日之前的空位 = 该日 weekday - 1。
    final int leading = month.firstDay.weekday - DateTime.monday;
    final List<Widget?> cells = <Widget?>[
      for (int i = 0; i < leading; i++) null,
      for (int day = 1; day <= month.daysInMonth; day++)
        _ActivityDayCell(
          key: cellKey(day),
          month: month,
          day: day,
          saved: stats.hasLogOn(day),
        ),
    ];
    while (cells.length % 7 != 0) {
      cells.add(null);
    }

    final List<Widget> rows = <Widget>[];
    for (int start = 0; start < cells.length; start += 7) {
      final List<Widget?> week = cells.sublist(start, start + 7);
      rows.add(
        Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpace.xxs / 2),
          child: Row(
            children: <Widget>[
              for (final Widget? cell in week)
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpace.xxs / 2,
                    ),
                    child: cell ?? const SizedBox(height: 32),
                  ),
                ),
            ],
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          children: <Widget>[
            for (
              int weekday = DateTime.monday;
              weekday <= DateTime.sunday;
              weekday++
            )
              Expanded(
                child: Center(
                  child: Text(_weekdayShort(weekday), style: text.dense),
                ),
              ),
          ],
        ),
        const SizedBox(height: AppSpace.xxs),
        ...rows,
      ],
    );
  }

  static String _weekdayShort(int weekday) {
    final String label = AppDate.weekdayLabel(weekday);
    return label.startsWith('周') ? label.substring(1) : label;
  }
}

class _ActivityDayCell extends StatelessWidget {
  const _ActivityDayCell({
    super.key,
    required this.month,
    required this.day,
    required this.saved,
  });

  final ProfileMonth month;
  final int day;
  final bool saved;

  @override
  Widget build(BuildContext context) {
    final AppColors colors = AppTheme.colors(context);
    final AppTextStyles text = AppTheme.text(context);
    final DateTime date = DateTime(month.year, month.month, day);
    final String label = '${AppDate.day(date)} ${saved ? '已保存日志' : '未保存日志'}';

    return Semantics(
      key: ProfileActivityHeatmap.dayKey(day),
      label: label,
      child: Tooltip(
        message: label,
        child: Container(
          height: 32,
          decoration: BoxDecoration(
            color: saved ? colors.butter : colors.surface,
            borderRadius: AppRadius.chipBorder,
            border: Border.all(
              color: saved ? colors.ink : colors.hairline,
              width: AppStroke.hair,
            ),
          ),
          alignment: Alignment.center,
          // 已保存：✓ 形状 + 日期；未保存：只有日期与轻线外框。
          // 两者都不靠颜色单独表意，语义标签同时给出完整日期与状态。
          child: saved
              ? Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    PaperIcon(PaperGlyph.check, size: 16, color: colors.ink),
                    Text('$day', style: text.dense.copyWith(height: 1)),
                  ],
                )
              : Text('$day', style: text.dense.copyWith(height: 1)),
        ),
      ),
    );
  }
}
