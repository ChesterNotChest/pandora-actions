import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme.dart';
import '../holiday_models.dart';

/// 月历日期旁的「休／班」小徽标。
///
/// 视觉合同（四处月历一致）：
/// * 休：仅日期旁红字，无边框、无底色；
/// * 班：实心红圆 + 固定白字，无额外边框；浅色/深色主题都保持白色。
///
/// 只负责视觉：非交互、独立于日期格的点击与日志日号动作。读屏语义由持有
/// 日期格的父级统一提供，徽标本身 [ExcludeSemantics]，避免同一日期被朗读两次。
///
/// 徽标尺寸随文字尺度轻微增长但受 `1.3` 上限约束；极端窄格用 [FittedBox]
/// 保证单个汉字不被裁切。颜色只表达标记类型，不参与周末颜色判断。
class CalendarHolidayBadge extends StatelessWidget {
  const CalendarHolidayBadge({
    super.key,
    required this.mark,
    this.compact = false,
  });

  final CalendarHolidayMark mark;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final AppColors colors = AppTheme.colors(context);
    final AppTextStyles text = AppTheme.text(context);
    final double scale = MediaQuery.textScalerOf(context)
        .scale(1)
        .clamp(1.0, 1.3);

    // 「班」固定白字：深色主题的 onError 是深色，不能作为这里的文字色。
    final Color labelColor = mark == CalendarHolidayMark.rest
        ? colors.danger
        : Colors.white;
    final TextStyle labelStyle = text.dense.copyWith(
      color: labelColor,
      fontSize: compact ? 9 : 9.5,
      height: 1,
      fontWeight: FontWeight.w700,
    );
    final Widget label = FittedBox(
      fit: BoxFit.scaleDown,
      child: Text(mark.label, maxLines: 1, softWrap: false, style: labelStyle),
    );

    if (mark == CalendarHolidayMark.rest) {
      // 透明文字槽：没有背景、圆角或描边；槽宽高只用于保持原徽标占位。
      return IgnorePointer(
        child: ExcludeSemantics(
          child: SizedBox(
            width: (compact ? 11 : 12) * scale,
            height: (compact ? 13 : 14) * scale,
            child: label,
          ),
        ),
      );
    }

    final double diameter = (compact ? 12 : 13) * scale;
    return IgnorePointer(
      child: ExcludeSemantics(
        child: Container(
          width: diameter,
          height: diameter,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: colors.danger,
            shape: BoxShape.circle,
          ),
          child: label,
        ),
      ),
    );
  }
}
