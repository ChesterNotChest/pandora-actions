import 'cheerful_art.dart';
import 'cheerful_stationery.dart';

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'paper_button.dart';
import 'paper_icon.dart';

/// 空状态 / 引导块 —— 纸面卡片风格的一致空位。
///
/// 只承载「这里为什么是空的」与一个可选动作；不填充占位条目，
/// 也不因为没有数据就把区域做成不可下拉（刷新能力由外层容器保证）。
class PaperEmptyState extends StatelessWidget {
  const PaperEmptyState({
    super.key,
    this.title = '暂无数据',
    this.message,
    this.glyph = PaperGlyph.overflowVertical,
    this.action,
    this.compact = false,
  });

  final String title;
  final String? message;
  final PaperGlyph glyph;
  final Widget? action;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final AppColors colors = AppTheme.colors(context);
    final AppTextStyles text = AppTheme.text(context);

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        PaperIcon(glyph, size: AppIconSize.navigation, color: colors.inkMuted),
        SizedBox(height: compact ? AppSpace.xxs : AppSpace.xs),
        Text(title, textAlign: TextAlign.center, style: text.nav),
        if (message != null) ...<Widget>[
          const SizedBox(height: AppSpace.xxs),
          Text(message!, textAlign: TextAlign.center, style: text.dense),
        ],
        if (action != null) ...<Widget>[
          const SizedBox(height: AppSpace.sm),
          action!,
        ],
      ],
    );
  }
}

/// 区块标题 —— `20 / 600 / 1.3`，两端一致。
class PaperSectionTitle extends StatelessWidget {
  const PaperSectionTitle(
    this.title, {
    super.key,
    this.trailing,
    this.subtitle,
    this.illustrated = false,
  });

  final String title;
  final Widget? trailing;
  final String? subtitle;
  final bool illustrated;

  @override
  Widget build(BuildContext context) {
    final AppTextStyles text = AppTheme.text(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.xs),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Semantics(
                  header: true,
                  child: CheerfulMarker(
                    child: Text(title, style: text.section),
                  ),
                ),
                ?(subtitle == null ? null : Text(subtitle!, style: text.dense)),
              ],
            ),
          ),
          if (illustrated &&
              trailing == null &&
              CheerfulPanel.of(context) != null &&
              CheerfulSkin.enabled(context) &&
              MediaQuery.sizeOf(context).width >= 360 &&
              MediaQuery.textScalerOf(context).scale(1) <= 1.3)
            const CheerfulArt(size: Size(36, 27)),
          ?trailing,
        ],
      ),
    );
  }
}

/// 两种操作的对话框（确认 / 取消）—— 统一胶囊按钮与明确动作文字。
///
/// 危险动作必须给出明确文字（不能只靠珊瑚色），并在文字中说明后果。
Future<bool> showPaperConfirmDialog(
  BuildContext context, {
  required String title,
  required String message,
  String confirmLabel = '确定',
  String cancelLabel = '取消',
  bool danger = false,
}) async {
  final AppTextStyles text = AppTheme.text(context);
  final bool? result = await showDialog<bool>(
    context: context,
    builder: (BuildContext context) => AlertDialog(
      title: Text(title),
      content: SingleChildScrollView(child: Text(message, style: text.body)),
      actions: <Widget>[
        PaperButton(
          label: cancelLabel,
          variant: PaperButtonVariant.secondary,
          onPressed: () => Navigator.of(context).pop(false),
        ),
        PaperButton(
          label: confirmLabel,
          variant: danger
              ? PaperButtonVariant.danger
              : PaperButtonVariant.primary,
          onPressed: () => Navigator.of(context).pop(true),
        ),
      ],
    ),
  );
  return result ?? false;
}
