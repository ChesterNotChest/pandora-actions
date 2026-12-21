import 'package:flutter/material.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';

/// Shared X; removes from this display configuration only.
class GoalRemoveButton extends StatelessWidget {
  const GoalRemoveButton({
    super.key,
    required this.goalText,
    this.onPressed,
    this.enabled = true,
    this.focusNode,
    this.actionLabel = '从公司十大目标移出',
  });

  final String goalText;
  final VoidCallback? onPressed;
  final bool enabled;
  final FocusNode? focusNode;
  final String actionLabel;

  @override
  Widget build(BuildContext context) => PaperIconButton(
    glyph: PaperGlyph.remove,
    color: AppTheme.colors(context).isAdminLight
        ? AppTheme.colors(context).redIcon
        : null,
    semanticLabel: '$actionLabel：$goalText',
    tooltip: actionLabel,
    onPressed: onPressed,
    enabled: enabled,
    focusNode: focusNode,
  );
}
