import 'package:flutter/material.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';

/// Shared circular X; removes from this display configuration only.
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
    semanticLabel: '$actionLabel：$goalText',
    tooltip: '$actionLabel（只移出配置，不删除、不归档）',
    onPressed: onPressed,
    enabled: enabled,
    focusNode: focusNode,
  );
}
