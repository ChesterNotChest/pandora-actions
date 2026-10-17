import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';

/// Shared handle appearance/gesture ownership with admin reorder actions.
class GoalDragHandle extends StatelessWidget {
  const GoalDragHandle({
    super.key,
    required this.index,
    required this.goalText,
    this.onMoveUp,
    this.onMoveDown,
    this.enabled = true,
    this.focusNode,
    this.iconSize = AppIconSize.action,
    this.hitSize = 44,
  });

  /// 在展示配置中的位置（`ReorderableListView` 的 index）。
  final int index;
  final String goalText;
  final VoidCallback? onMoveUp;
  final VoidCallback? onMoveDown;
  final bool enabled;
  final FocusNode? focusNode;
  final double iconSize;
  final double hitSize;

  KeyEventResult _onKeyEvent(FocusNode node, KeyEvent event) {
    if (!enabled || event is KeyUpEvent) return KeyEventResult.ignored;
    if (event.logicalKey == LogicalKeyboardKey.arrowUp) {
      onMoveUp?.call();
      return KeyEventResult.handled;
    }
    if (event.logicalKey == LogicalKeyboardKey.arrowDown) {
      onMoveDown?.call();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Semantics(
      customSemanticsActions: <CustomSemanticsAction, VoidCallback>{
        if (enabled && onMoveUp != null)
          const CustomSemanticsAction(label: '上移'): onMoveUp!,
        if (enabled && onMoveDown != null)
          const CustomSemanticsAction(label: '下移'): onMoveDown!,
      },
      child: Focus(
        canRequestFocus: false,
        skipTraversal: true,
        onKeyEvent: _onKeyEvent,
        child: ReorderableDragStartListener(
          index: index,
          enabled: enabled,
          child: ReorderHandle(
            index: index,
            enabled: enabled,
            focusNode: focusNode,
            semanticLabel: '拖动排序：$goalText',
            iconSize: iconSize,
            hitSize: hitSize,
          ),
        ),
      ),
    ),
  );
}
