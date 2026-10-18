import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'paper_icon.dart';

/// 页眉或其他位置的图标动作。
///
/// `semanticLabel` 必填：图形含义不明确时必须能被准确读出；`tooltip` 提供
/// 可发现的简短文字说明（悬停、长按、聚焦均可发现），不常驻显示中文按钮文字。
class PaperIconButton extends StatefulWidget {
  const PaperIconButton({
    super.key,
    required this.glyph,
    required this.semanticLabel,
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

    Widget icon = Container(
      width: widget.hitSize,
      height: widget.hitSize,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: overlay, shape: BoxShape.circle),
      child: PaperIcon(widget.glyph, size: widget.size, color: stroke),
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
