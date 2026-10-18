import 'package:flutter/material.dart';

import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';

/// 状态提示的语气。
enum JournalBannerTone {
  /// 中性说明（进行中等）。
  info,

  /// 成功结果。
  success,

  /// 需要注意（报告失败、内容将被覆盖等）。
  warning,

  /// 失败与拒绝。
  danger,
}

/// 日志页的文字反馈条。
///
/// 失败与结果**必须**有文字说明，颜色只做辅助（`standard--frontend-visual-style`
/// 与 `frontend--design-language`：不靠色相单独表意），因此这里同时给出图标与文字。
class JournalStatusBanner extends StatelessWidget {
  const JournalStatusBanner({
    super.key,
    required this.message,
    this.tone = JournalBannerTone.info,
    this.glyph,
  });

  /// 面向用户的说明文字（必填）。
  final String message;

  /// 语气（决定底色角色与图标）。
  final JournalBannerTone tone;

  /// 覆盖默认图标。
  final PaperGlyph? glyph;

  @override
  Widget build(BuildContext context) {
    final AppColors colors = AppTheme.colors(context);
    final AppTextStyles text = AppTheme.text(context);
    final Color toneColor = switch (tone) {
      JournalBannerTone.info => colors.sky,
      JournalBannerTone.success => colors.mint,
      JournalBannerTone.warning => colors.butter,
      JournalBannerTone.danger => colors.coral,
    };
    final Color ink = tone == JournalBannerTone.danger
        ? colors.danger
        : colors.ink;
    final PaperGlyph icon =
        glyph ??
        switch (tone) {
          JournalBannerTone.info => PaperGlyph.info,
          JournalBannerTone.success => PaperGlyph.check,
          JournalBannerTone.warning => PaperGlyph.warning,
          JournalBannerTone.danger => PaperGlyph.warning,
        };
    final String semanticsLabel = switch (tone) {
      JournalBannerTone.info => '提示',
      JournalBannerTone.success => '成功',
      JournalBannerTone.warning => '注意',
      JournalBannerTone.danger => '失败',
    };
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpace.sm),
      decoration: BoxDecoration(
        color: toneColor,
        borderRadius: BorderRadius.circular(AppRadius.field),
        border: Border.all(color: colors.hairline, width: AppStroke.hair),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          PaperIcon(icon, size: 20, color: ink, semanticLabel: semanticsLabel),
          const SizedBox(width: AppSpace.iconText),
          Expanded(
            child: Text(message, style: text.dense.copyWith(color: ink)),
          ),
        ],
      ),
    );
  }
}
