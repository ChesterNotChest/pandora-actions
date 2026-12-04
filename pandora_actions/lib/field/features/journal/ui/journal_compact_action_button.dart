import 'package:flutter/material.dart';

import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/ui/paper_button.dart';

/// 日志页局部使用的紧凑次要胶囊动作。
///
/// 视觉高约 32dp、左右 12dp、无图标；外层仍提供 48dp 透明命中区以及悬停、
/// 按压和键盘焦点反馈。文字不设 `maxLines`，放大字号时胶囊随文字长高而不裁字，
/// 也不主动撑满整行。卡通主题复用共享文字按钮的 40dp 紧凑外观。
class JournalCompactActionButton extends StatefulWidget {
  const JournalCompactActionButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.pillKey,
    this.semanticHint,
    this.tooltip,
  });

  /// 明确的动作文字。
  final String label;

  /// 为 null 时禁用，不接收点击、键盘激活或悬停反馈。
  final VoidCallback? onPressed;

  /// 可选的可视胶囊 Key（外层命中区的 Key 由调用方给）。
  final Key? pillKey;

  /// 辅助技术提示（例如动作会放弃什么）。
  final String? semanticHint;

  /// 可发现说明；为 null 时不包 Tooltip。
  final String? tooltip;

  @override
  State<JournalCompactActionButton> createState() =>
      _JournalCompactActionButtonState();
}

class _JournalCompactActionButtonState
    extends State<JournalCompactActionButton> {
  bool _hovered = false;
  bool _pressed = false;
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    if (CheerfulSkin.enabled(context)) {
      Widget button = PaperButton(
        key: widget.pillKey,
        label: widget.label,
        onPressed: widget.onPressed,
        variant: PaperButtonVariant.secondary,
        height: 40,
        semanticHint: widget.semanticHint,
      );
      if (widget.tooltip != null) {
        button = Tooltip(message: widget.tooltip!, child: button);
      }
      return button;
    }
    final AppColors colors = AppTheme.colors(context);
    final AppTextStyles text = AppTheme.text(context);
    final bool enabled = widget.onPressed != null;
    final Color foreground = enabled
        ? colors.ink
        : colors.inkMuted.withValues(alpha: 0.65);
    final Color border = !enabled
        ? colors.inkMuted.withValues(alpha: 0.5)
        : _focused
        ? colors.focus
        : colors.ink;
    final Color fill = !enabled
        ? colors.paper
        : _pressed
        ? colors.coralAccent.withValues(alpha: 0.18)
        : _hovered
        ? colors.butter.withValues(alpha: 0.22)
        : colors.paper;

    final Widget pill = AnimatedContainer(
      key: widget.pillKey,
      duration: const Duration(milliseconds: 90),
      curve: Curves.easeOut,
      constraints: const BoxConstraints(minHeight: 32),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: fill,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: border,
          width: _focused ? AppStroke.strong : AppStroke.hair,
        ),
      ),
      child: Text(widget.label, style: text.nav.copyWith(color: foreground)),
    );

    Widget content = Semantics(
      button: true,
      enabled: enabled,
      label: widget.label,
      hint: widget.semanticHint,
      child: FocusableActionDetector(
        enabled: enabled,
        onShowHoverHighlight: (bool value) {
          if (_hovered != value) setState(() => _hovered = value);
        },
        onShowFocusHighlight: (bool value) {
          if (_focused != value) setState(() => _focused = value);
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
          onTapDown: enabled ? (_) => setState(() => _pressed = true) : null,
          onTapCancel: enabled ? () => setState(() => _pressed = false) : null,
          onTapUp: enabled ? (_) => setState(() => _pressed = false) : null,
          onTap: enabled ? widget.onPressed : null,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: AppIconSize.headerHit),
            child: Center(widthFactor: 1, child: pill),
          ),
        ),
      ),
    );

    if (widget.tooltip != null) {
      content = Tooltip(message: widget.tooltip!, child: content);
    }
    return content;
  }
}
