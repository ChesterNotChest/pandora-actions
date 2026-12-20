import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'cheerful_stationery.dart';
import 'cheerful_sketch_border.dart';
import 'cheerful_art.dart';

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
    this.outerBorder = false,
    this.borderRadius,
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

  /// 管理端页面最外层卡片的轮廓。
  final bool outerBorder;

  /// 显式指定独立卡片的圆角，默认沿用主题的面板样式。
  final BorderRadius? borderRadius;

  @override
  State<PaperCard> createState() => _PaperCardState();
}

class _PaperCardState extends State<PaperCard> {
  bool _hovered = false;
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final AppColors colors = AppTheme.colors(context);
    final BorderRadius radius =
        widget.borderRadius ?? colors.panelRadius(AppRadius.cardBorder);
    final showTopRule =
        colors.isAdminLight &&
        widget.outerBorder &&
        radius == BorderRadius.zero;

    final bool interactive = widget.onTap != null;
    final Color base = widget.color ?? colors.surface;
    final bool sketchBorder =
        CheerfulSkin.enabled(context) && widget.hairline && !widget.emphasized;
    final insets = (widget.padding ?? const EdgeInsets.all(AppSpace.md))
        .resolve(Directionality.of(context));
    final detailedFrame =
        MediaQuery.sizeOf(context).width >= 360 &&
        MediaQuery.textScalerOf(context).scale(1) <= 1.3 &&
        insets.left >= 8 &&
        insets.right >= 8 &&
        insets.top >= 8 &&
        insets.bottom >= 8;
    final frameStyle = !detailedFrame
        ? CheerfulFrameStyle.safe
        : CheerfulPanel.of(context)?.frameVariant ??
              switch (CheerfulArtScope.of(context)) {
                CheerfulMotif.checklist ||
                CheerfulMotif.envelope ||
                CheerfulMotif.letter => CheerfulFrameStyle.ticket,
                CheerfulMotif.journal ||
                CheerfulMotif.calendar ||
                CheerfulMotif.bookmark => CheerfulFrameStyle.notebook,
                CheerfulMotif.bulb ||
                CheerfulMotif.portrait => CheerfulFrameStyle.stitched,
                CheerfulMotif.coffee ||
                CheerfulMotif.leaf => CheerfulFrameStyle.scalloped,
                CheerfulMotif.cat ||
                CheerfulMotif.signpost ||
                CheerfulMotif.pencil ||
                CheerfulMotif.ruler => CheerfulFrameStyle.folded,
              };
    // 按下有即时反馈；悬停只做轻微提示，不改变层级判断。
    final Color background = !interactive
        ? base
        : _pressed
        ? Color.alphaBlend(colors.coralAccent.withValues(alpha: 0.14), base)
        : _hovered
        ? Color.alphaBlend(colors.butter.withValues(alpha: 0.28), base)
        : base;

    final BoxBorder? border = widget.outerBorder
        ? Border.all(
            color: colors.isAdminLight
                ? colors.hairline
                : const Color(0xFF939393),
            width: 1,
          )
        : widget.emphasized
        ? Border.all(color: colors.ink, width: AppStroke.strong)
        : widget.hairline
        ? Border.all(
            color: sketchBorder ? Colors.transparent : colors.hairline,
            width: AppStroke.hair,
          )
        : null;

    Widget content = Padding(
      padding: widget.padding ?? const EdgeInsets.all(AppSpace.md),
      child: widget.child,
    );
    if (widget.color == null && widget.padding == null) {
      content = CheerfulCardTrim(enabled: !sketchBorder, child: content);
    }
    Widget card = AnimatedContainer(
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : const Duration(milliseconds: 90),
      curve: Curves.easeOut,
      height: widget.height,
      width: widget.width,
      decoration: BoxDecoration(
        color: sketchBorder ? Colors.transparent : background,
        borderRadius: radius,
        border: border,
        boxShadow: sketchBorder
            ? null
            : CheerfulSkin.enabled(context)
            ? <BoxShadow>[
                BoxShadow(
                  color: colors.ink.withValues(alpha: .055),
                  blurRadius: 1,
                  offset: const Offset(0, 2),
                ),
              ]
            : null,
      ),
      // Paint the top rule over the outline without taking space from the
      // table or changing the height of the scroll viewport.
      foregroundDecoration: showTopRule
          ? BoxDecoration(
              border: Border(
                top: BorderSide(
                  color: colors.ink.withValues(alpha: .92),
                  width: 1.4,
                ),
              ),
            )
          : widget.outerBorder
          ? const BoxDecoration()
          : null,
      clipBehavior: widget.clip ? Clip.antiAlias : Clip.none,
      child: content,
    );

    // Keep this wrapper stable when switching themes; the child retains its state.
    card = CustomPaint(
      painter: sketchBorder
          ? CheerfulSketchFramePainter(
              colors.ink.withValues(alpha: .82),
              style: frameStyle,
              cornerSpace:
                  (insets.top < insets.right ? insets.top : insets.right)
                      .clamp(0.0, 18.0)
                      .toDouble(),
              fillColor: background,
              accent: widget.color == null ? stationeryTint(context) : null,
            )
          : null,
      child: card,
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
