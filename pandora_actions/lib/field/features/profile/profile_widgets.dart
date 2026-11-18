import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/ui/paper_ui.dart';

// 「我的」页的**页面级组合件**（全部由公共组件组合而成，不复制其实现）。
//
// 公共视觉与交互一律取自 `core/ui/paper_ui.dart`（frontend--design-language owner，
// 已发布）：PaperCard/PaperButton/PaperIcon/AsyncRegion/PageHeader/PaperTextField/
// ReadOnlyText/OverflowText/PaperSectionTitle/FieldPageFrame/PullToRefresh。
// 本文件只放本页特有的排布（信息行、动作行、只读语义、提示条）：不写颜色常量、
// 不另建刷新容器、不复制全文/溢出组件，也不自绘按钮或图标。

/// 信息行：左标签 + 右值（[ReadOnlyText]，长文本完整可读不截断）。
///
/// 只读字段不再显示常驻「只读」彩块；不可编辑的事实改由**非可见语义**
/// （`Semantics.hint`）和必要的 [Tooltip] 表达。实际权限不变，行内仍没有
/// 任何编辑控件。
class ProfileInfoRow extends StatelessWidget {
  const ProfileInfoRow({
    super.key,
    required this.label,
    required this.value,
    this.readOnly = false,
    this.readOnlyHint,
    this.valueKey,
  });

  final String label;
  final String value;
  final bool readOnly;
  final String? readOnlyHint;
  final Key? valueKey;

  @override
  Widget build(BuildContext context) {
    final AppTextStyles text = AppTheme.text(context);
    Widget content = Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        SizedBox(width: 88, child: Text(label, style: text.dense)),
        Expanded(
          child: ReadOnlyText(value, key: valueKey, style: text.body),
        ),
      ],
    );

    if (readOnly) {
      content = MergeSemantics(
        child: Semantics(hint: readOnlyHint ?? '只读字段，不能修改', child: content),
      );
      if (readOnlyHint != null) {
        // 悬停/长按可发现原因；语义已由上面的 Semantics 提供，避免重复播报。
        content = Tooltip(
          message: readOnlyHint!,
          excludeFromSemantics: true,
          child: content,
        );
      }
    }

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpace.xxs),
      child: content,
    );
  }
}

/// 可点击的入口行（图标 + 文案 + 说明 + 右向箭头），整卡可点。
///
/// 用 [PaperCard] 的 `onTap` 而不是自绘 InkWell：按下/悬停反馈、键盘焦点与语义
/// 都由公共卡片提供，不另写一套按压效果。
class ProfileActionRow extends StatelessWidget {
  const ProfileActionRow({
    super.key,
    required this.glyph,
    required this.label,
    required this.onTap,
    this.description,
    this.trailing,
  });

  final PaperGlyph glyph;
  final String label;
  final String? description;
  final VoidCallback? onTap;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final AppColors colors = AppTheme.colors(context);
    final AppTextStyles text = AppTheme.text(context);
    return PaperCard(
      onTap: onTap,
      semanticLabel: label,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpace.sm,
        vertical: AppSpace.sm,
      ),
      child: Row(
        children: <Widget>[
          PaperIcon(glyph, size: AppIconSize.action, color: colors.ink),
          const SizedBox(width: AppSpace.iconText),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(label, style: text.body),
                if (description != null) Text(description!, style: text.dense),
              ],
            ),
          ),
          trailing ??
              PaperIcon(
                PaperGlyph.chevronRight,
                size: AppIconSize.action,
                color: colors.inkMuted,
              ),
        ],
      ),
    );
  }
}

/// 页面提示条：**由公共组件组合**而成（`PaperCard` + `PaperIcon` + `ReadOnlyText`
/// + `PaperButton`），不复制它们的实现。
///
/// 失败提示**必须**同时有文字：颜色或图标不单独表意；动作是普通胶囊按钮。
class ProfileNotice extends StatelessWidget {
  const ProfileNotice({
    super.key,
    required this.message,
    this.title,
    this.glyph = PaperGlyph.info,
    this.isError = false,
    this.actionLabel,
    this.actionKey,
    this.onAction,
  });

  final String message;
  final String? title;
  final PaperGlyph glyph;
  final bool isError;
  final String? actionLabel;
  final Key? actionKey;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final AppColors colors = AppTheme.colors(context);
    final AppTextStyles text = AppTheme.text(context);
    final Color accent = isError ? colors.danger : colors.ink;

    return PaperCard(
      emphasized: isError,
      color: isError ? colors.surface : colors.mint,
      padding: const EdgeInsets.all(AppSpace.sm),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          PaperIcon(glyph, size: AppIconSize.action, color: accent),
          const SizedBox(width: AppSpace.iconText),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                if (title != null) ...<Widget>[
                  Text(
                    title!,
                    style: text.body.copyWith(
                      color: accent,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: AppSpace.xxs),
                ],
                ReadOnlyText(message, style: text.dense),
                if (onAction != null && actionLabel != null) ...<Widget>[
                  const SizedBox(height: AppSpace.xs),
                  PaperButton(
                    key: actionKey,
                    label: actionLabel!,
                    variant: PaperButtonVariant.secondary,
                    onPressed: onAction,
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
