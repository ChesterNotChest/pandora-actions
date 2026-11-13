import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/ui/paper_ui.dart';

/// 月历日期导航使用的紧凑动作：图标在上、一行可见小字在下。
///
/// 与人员视图的「回到本月」样式一致：不使用文字按钮，图标与小字共用一个
/// 标准触点；小字只作可见提示，完整语义仍由 [semanticLabel] 与 [tooltip]
/// 提供。日期翻页箭头也复用本控件。
class CalendarCompactLabeledAction extends StatelessWidget {
  const CalendarCompactLabeledAction({
    super.key,
    required this.glyph,
    required this.label,
    required this.semanticLabel,
    required this.tooltip,
    required this.onPressed,
    this.width = 48,
    this.iconSize = 20,
    this.color,
  });

  final PaperGlyph glyph;
  final String label;
  final String semanticLabel;
  final String tooltip;
  final VoidCallback? onPressed;
  final double width;
  final double iconSize;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final AppColors colors = AppTheme.colors(context);
    final AppTextStyles text = AppTheme.text(context);
    final bool active = onPressed != null;
    final Color ink = active
        ? color ?? colors.ink
        : colors.inkMuted.withValues(alpha: 0.5);

    return Semantics(
      button: true,
      enabled: active,
      label: semanticLabel,
      hint: tooltip,
      child: Tooltip(
        message: tooltip,
        child: InkWell(
          borderRadius: AppRadius.fieldBorder,
          onTap: onPressed,
          child: SizedBox(
            width: width,
            height: 48,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                PaperIcon(glyph, size: iconSize, color: ink),
                const SizedBox(height: 1),
                MediaQuery.withClampedTextScaling(
                  maxScaleFactor: AppDims.iconLabelMaxScale,
                  child: ExcludeSemantics(
                    child: SizedBox(
                      width: width - 2,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          label,
                          maxLines: 1,
                          softWrap: false,
                          textAlign: TextAlign.center,
                          style: text.iconLabel.copyWith(color: ink),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
