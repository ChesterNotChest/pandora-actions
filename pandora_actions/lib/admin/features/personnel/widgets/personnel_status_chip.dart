import 'package:flutter/material.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';

import '../personnel_models.dart';

/// 在职 / 已离职标签 —— 图标 + 完整文字 + 底色，颜色不单独表意。
///
/// 状态文字取自 [PersonnelStatus.label]（`DISABLED` → 「已离职」），
/// 列表与详情共用同一呈现，避免同一状态出现两种外观。
class PersonnelStatusChip extends StatelessWidget {
  const PersonnelStatusChip({super.key, required this.status});

  final PersonnelStatus status;

  @override
  Widget build(BuildContext context) {
    final AppColors colors = AppTheme.colors(context);
    final AppTextStyles text = AppTheme.text(context);
    final bool disabled = status == PersonnelStatus.disabled;

    if (colors.isAdminLight) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox.square(
            dimension: 6,
            child: ColoredBox(
              color: disabled ? colors.redMark : colors.greenMark,
            ),
          ),
          const SizedBox(width: 6),
          Flexible(child: Text(status.label, style: text.nav)),
        ],
      );
    }
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpace.xs,
          vertical: AppSpace.xxs,
        ),
        decoration: BoxDecoration(
          color: Color.alphaBlend(
            (disabled ? colors.coral : colors.mint).withValues(alpha: 0.6),
            colors.surface,
          ),
          borderRadius: AppRadius.chipBorder,
          border: Border.all(color: colors.hairline, width: AppStroke.hair),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            PaperIcon(
              disabled ? PaperGlyph.remove : PaperGlyph.check,
              size: 16,
            ),
            const SizedBox(width: AppSpace.xxs),
            // 列宽被放大字号压到「已离职」放不下时换行，保留图标、完整文字
            // 与语义；不缩小字号也不裁切。
            Flexible(child: Text(status.label, style: text.nav)),
          ],
        ),
      ),
    );
  }
}
