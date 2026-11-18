import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'paper_icon.dart';

/// 页眉或其他位置的操作图标按钮。
///
/// `semanticLabel` 必填：图形含义不明确时必须能被准确读出；`tooltip` 提供
/// 可发现的简短文字说明（悬停、长按、聚焦均可发现）。
///
/// 传入 [label] 后在图形下方显示一行短小字，覆盖所有操作图标：页眉动作、
/// 清除、删除、移出、显隐、日期翻页等。小字与图标共用 [hitSize] 命中范围，
/// 按可用高度自适应图标与字号；它只是可见提示，完整名称仍由
/// [semanticLabel] 和 [tooltip] 承担，读屏不会重复朗读两次。
class PaperIconButton extends StatefulWidget {
  const PaperIconButton({
    super.key,
    required this.glyph,
    required this.semanticLabel,
    this.label,
    this.onPressed,
    this.tooltip,
    this.size = AppIconSize.action,
    this.hitSize = AppIconSize.headerHit,
    this.enabled = true,
    this.focusNode,
    this.autofocus = false,
    this.color,
  });

  final PaperGlyph glyph;

  /// 准确的无障碍名称。
  final String semanticLabel;

  /// 图形底部的一行可见小字；为空时保持纯图标。
  ///
  /// 使用两到四个字的动作短标签（如「返回」「清除」「移出」）。更长的
  /// 名称由 [semanticLabel] 与 [tooltip] 承担，不把整句塞进按钮。
  final String? label;

  final VoidCallback? onPressed;

  /// 含义不明确时可发现的简短文字说明。
  final String? tooltip;

  final double size;
  final double hitSize;
  final bool enabled;
  final FocusNode? focusNode;
  final bool autofocus;
  final Color? color;

  @override
  State<PaperIconButton> createState() => _PaperIconButtonState();
}

class _PaperIconButtonState extends State<PaperIconButton> {
  bool _hovered = false;
  bool _pressed = false;
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final AppColors colors = AppTheme.colors(context);
    final bool active = widget.enabled && widget.onPressed != null;
    final Color stroke = !active
        ? colors.inkMuted.withValues(alpha: 0.5)
        : widget.color ?? colors.ink;

    final Color overlay = !active
        ? Colors.transparent
        : _pressed
        ? colors.coralAccent.withValues(alpha: 0.30)
        : _hovered
        ? colors.butter.withValues(alpha: 0.45)
        : Colors.transparent;

    final String? label = widget.label?.trim();
    // 操作图标一律在图形下方保留小字。命中范围较小时同步收紧图标与字号，
    // 而不是删除标签；低于 28 的触点无法同时容纳图形和文字，调用方应先
    // 把命中范围扩到至少 28。
    final bool showsLabel =
        label != null && label.isNotEmpty && widget.hitSize >= 28;
    final bool compact = widget.hitSize < AppIconSize.headerHit;
    final double glyphSize = compact
        ? math.min(widget.size, widget.hitSize * 0.55)
        : widget.size;
    final int labelLength = label?.runes.length ?? 0;
    final double labelSize = compact
        ? AppDims.iconLabelCompactSize
        : labelLength > 3
        ? AppDims.iconLabelCompactSize
        : AppDims.iconLabelSize;
    final double maxScale = compact
        ? AppDims.iconLabelCompactMaxScale
        : AppDims.iconLabelMaxScale;

    Widget icon = Container(
      width: widget.hitSize,
      height: widget.hitSize,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: overlay, shape: BoxShape.circle),
      child: showsLabel
          ? Column(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                PaperIcon(widget.glyph, size: glyphSize, color: stroke),
                const SizedBox(height: 1),
                MediaQuery.withClampedTextScaling(
                  maxScaleFactor: maxScale,
                  child: ExcludeSemantics(
                    child: Text(
                      label,
                      maxLines: 1,
                      softWrap: false,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: AppTheme.text(context).iconLabel
                          .copyWith(fontSize: labelSize, color: stroke),
                    ),
                  ),
                ),
              ],
            )
          : PaperIcon(widget.glyph, size: widget.size, color: stroke),
    );

    if (_focused && active) {
      icon = DecoratedBox(
        position: DecorationPosition.foreground,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(color: colors.focus, width: AppStroke.strong),
        ),
        child: icon,
      );
    }

    Widget result = Semantics(
      button: true,
      enabled: active,
      label: widget.semanticLabel,
      hint: widget.tooltip,
      child: FocusableActionDetector(
        enabled: active,
        focusNode: widget.focusNode,
        autofocus: widget.autofocus,
        onShowFocusHighlight: (bool value) {
          if (_focused != value) setState(() => _focused = value);
        },
        onShowHoverHighlight: (bool value) {
          if (_hovered != value) setState(() => _hovered = value);
        },
        actions: <Type, Action<Intent>>{
          ActivateIntent: CallbackAction<ActivateIntent>(
            onInvoke: (ActivateIntent intent) {
              widget.onPressed?.call();
              return null;
            },
          ),
        },
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: active ? (_) => setState(() => _pressed = true) : null,
          onTapCancel: active ? () => setState(() => _pressed = false) : null,
          onTapUp: active ? (_) => setState(() => _pressed = false) : null,
          onTap: active ? widget.onPressed : null,
          child: icon,
        ),
      ),
    );

    if (widget.tooltip != null) {
      result = Tooltip(message: widget.tooltip!, child: result);
    }
    return result;
  }
}
