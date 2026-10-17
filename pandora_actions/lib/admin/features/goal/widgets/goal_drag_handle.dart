import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';

/// 展示配置已入选行左侧的三横线拖动把手（管理端）。
///
/// 与 `standard--frontend-visual-style` 的名单编辑区约定一致：三横线把手位于行左侧、
/// 主文字色轮廓、圆形 X 位于行右侧；这里沿用公共的把手外观与手势独占标记
/// （[DragHandleGate] / [DragHandleClaim]），不另建一套配色。
///
/// 本控件比公共 [ReorderHandle] 多出两点**管理端规格要求**的能力：
/// 键盘方向键重排与辅助技术自定义动作（上移/下移），因为管理端是鼠标键盘语境，
/// 规格要求「提供无障碍名称、键盘与辅助技术等价重排能力」。
/// 真正的重排仍由外层 `ReorderableListView` 承担（拖动时标明当前条目与落点）。
class GoalDragHandle extends StatefulWidget {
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

  @override
  State<GoalDragHandle> createState() => _GoalDragHandleState();
}

class _GoalDragHandleState extends State<GoalDragHandle> {
  FocusNode? _internalNode;
  bool _claimed = false;
  bool _hovered = false;
  bool _pressed = false;
  bool _focused = false;

  FocusNode get _node =>
      widget.focusNode ??
      (_internalNode ??= FocusNode(debugLabel: 'GoalDragHandle'));

  void _claim(bool value) {
    if (_claimed == value) {
      return;
    }
    setState(() => _claimed = value);
    if (value) {
      DragHandleClaim.instance.claim();
    } else {
      DragHandleClaim.instance.release();
    }
  }

  @override
  void dispose() {
    // 手势中途被移除也要释放独占，避免其它手势被永久挡住。
    if (_claimed) {
      DragHandleClaim.instance.release();
    }
    _internalNode?.dispose();
    super.dispose();
  }

  void _move(int delta) {
    if (!widget.enabled) {
      return;
    }
    if (delta < 0) {
      widget.onMoveUp?.call();
    } else {
      widget.onMoveDown?.call();
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppColors colors = AppTheme.colors(context);
    final Color idle = widget.enabled
        ? colors.ink
        : colors.inkMuted.withValues(alpha: 0.4);
    final Color background = !widget.enabled
        ? Colors.transparent
        : _pressed
        ? colors.coralAccent.withValues(alpha: 0.30)
        : _hovered
        ? colors.butter.withValues(alpha: 0.45)
        : Colors.transparent;

    final Map<CustomSemanticsAction, VoidCallback> customActions =
        <CustomSemanticsAction, VoidCallback>{
          if (widget.onMoveUp != null)
            const CustomSemanticsAction(label: '上移'): () => _move(-1),
          if (widget.onMoveDown != null)
            const CustomSemanticsAction(label: '下移'): () => _move(1),
        };

    return ReorderableDragStartListener(
      index: widget.index,
      enabled: widget.enabled,
      child: DragHandleGate(
        claimed: _claimed,
        child: Semantics(
          label: '拖动排序：${widget.goalText}',
          hint: '按住后上下拖动调整顺序；键盘可用上下方向键移动',
          enabled: widget.enabled,
          customSemanticsActions: customActions,
          child: MouseRegion(
            cursor: widget.enabled
                ? SystemMouseCursors.grab
                : SystemMouseCursors.forbidden,
            onEnter: (_) => setState(() => _hovered = true),
            onExit: (_) => setState(() => _hovered = false),
            child: Listener(
              onPointerDown: (_) {
                setState(() => _pressed = true);
                _claim(true);
              },
              onPointerUp: (_) {
                setState(() => _pressed = false);
                _claim(false);
              },
              onPointerCancel: (_) {
                setState(() => _pressed = false);
                _claim(false);
              },
              child: FocusableActionDetector(
                enabled: widget.enabled,
                focusNode: _node,
                onShowFocusHighlight: (bool value) {
                  if (_focused != value) {
                    setState(() => _focused = value);
                  }
                },
                shortcuts: const <ShortcutActivator, Intent>{
                  SingleActivator(LogicalKeyboardKey.arrowUp): _ReorderIntent(
                    -1,
                  ),
                  SingleActivator(LogicalKeyboardKey.arrowDown): _ReorderIntent(
                    1,
                  ),
                },
                actions: <Type, Action<Intent>>{
                  _ReorderIntent: CallbackAction<_ReorderIntent>(
                    onInvoke: (_ReorderIntent intent) {
                      _move(intent.delta);
                      return null;
                    },
                  ),
                },
                child: Container(
                  width: widget.hitSize,
                  height: widget.hitSize,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: background,
                    borderRadius: BorderRadius.circular(AppRadius.field),
                    border: _focused && widget.enabled
                        ? Border.all(
                            color: colors.focus,
                            width: AppStroke.strong,
                          )
                        : null,
                  ),
                  child: PaperIcon(
                    PaperGlyph.dragHandle,
                    size: widget.iconSize,
                    color: idle,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ReorderIntent extends Intent {
  const _ReorderIntent(this.delta);

  final int delta;
}
