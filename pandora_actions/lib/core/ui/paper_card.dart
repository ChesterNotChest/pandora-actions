import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// 信息卡片 —— 内容表面、主文字色文字、圆角 `20`。
///
/// 普通分隔为轻线，重点容器采用 `2` 像素主文字色轮廓（[emphasized]）。
class PaperCard extends StatefulWidget {
  const PaperCard({
    super.key,
    required this.child,
    this.padding,
    this.onTap,
    this.emphasized = false,
    this.clip = false,
    this.height,
    this.width,
    this.color,
    this.hairline = true,
    this.semanticLabel,
  });

  final Widget child;
  final EdgeInsetsGeometry? padding;

  /// 整卡可点时的回调（例如进入任务详情）。
  final VoidCallback? onTap;

  /// `true` → `2` 像素主文字色重点轮廓；`false` → 轻线。
  final bool emphasized;

  final bool clip;
  final double? height;
  final double? width;
  final Color? color;

  /// 未重点强调时是否绘制轻分隔轮廓。
  final bool hairline;

  final String? semanticLabel;

  @override
  State<PaperCard> createState() => _PaperCardState();
}

class _PaperCardState extends State<PaperCard> {
  bool _hovered = false;
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final AppColors colors = AppTheme.colors(context);
    final BorderRadius radius = colors.isAdminLight
        ? BorderRadius.circular(28)
        : AppRadius.cardBorder;

    final bool interactive = widget.onTap != null;
    final Color base = widget.color ?? colors.surface;
    // 按下有即时反馈；悬停只做轻微提示，不改变层级判断。
    final Color background = !interactive
        ? base
        : _pressed
        ? Color.alphaBlend(colors.coralAccent.withValues(alpha: 0.14), base)
        : _hovered
        ? Color.alphaBlend(colors.butter.withValues(alpha: 0.28), base)
        : base;

    final BoxBorder? border = widget.emphasized
        ? Border.all(color: colors.ink, width: AppStroke.strong)
        : widget.hairline && !colors.isAdminLight
        ? Border.all(color: colors.hairline, width: AppStroke.hair)
        : null;

    Widget content = Padding(
      padding: widget.padding ?? const EdgeInsets.all(AppSpace.md),
      child: widget.child,
    );
    Widget card = AnimatedContainer(
      duration: const Duration(milliseconds: 90),
      curve: Curves.easeOut,
      height: widget.height,
      width: widget.width,
      decoration: BoxDecoration(
        color: background,
        borderRadius: radius,
        border: border,
        boxShadow: colors.isAdminLight
            ? const <BoxShadow>[
                BoxShadow(
                  color: Color(0x06657B69),
                  blurRadius: 24,
                  offset: Offset(0, 10),
                ),
              ]
            : null,
      ),
      clipBehavior: widget.clip ? Clip.antiAlias : Clip.none,
      child: content,
    );

    if (interactive) {
      // 语义节点放在**最外层**，中间隔着 GestureDetector / FocusableActionDetector
      // 也不会被合并掉。无标签时不额外包一层，避免产生空语义节点。
      final Widget tappable = FocusableActionDetector(
        onShowHoverHighlight: (bool value) {
          if (_hovered != value) setState(() => _hovered = value);
        },
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (_) => setState(() => _pressed = true),
          onTapCancel: () => setState(() => _pressed = false),
          onTapUp: (_) => setState(() => _pressed = false),
          onTap: widget.onTap,
          child: card,
        ),
      );
      card = widget.semanticLabel == null
          ? tappable
          : Semantics(
              button: true,
              container: true,
              label: widget.semanticLabel,
              child: tappable,
            );
    }

    return card;
  }
}
