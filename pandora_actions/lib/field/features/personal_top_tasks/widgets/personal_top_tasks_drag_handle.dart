import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';

/// 已入选名单行**左侧**的三横线拖动把手。
///
/// 外观、悬停/按压/焦点状态、命中范围，以及「本次手势由把手独占（下拉刷新与
/// 标题跳转让位）」的声明都来自公共 [ReorderHandle]（`frontend--design-language`
/// 的手势仲裁实现），本控件不复制第二套。
///
/// 本控件只补两件公共控件不承担的规格要求：
///
/// * 触摸**长按**、鼠标**按住**把手后才开始拖动
///   （`ReorderableDelayedDragStartListener`），普通滚动与点击不受影响；
/// * 键盘与辅助技术的等价重排：聚焦把手后用 ↑/↓ 上移或下移一位，
///   并额外提供「上移一位 / 下移一位」自定义语义动作。
class PersonalTopTasksDragHandle extends StatefulWidget {
  const PersonalTopTasksDragHandle({
    super.key,
    required this.taskId,
    required this.title,
    required this.index,
    required this.enabled,
    required this.onMoveUp,
    required this.onMoveDown,
    this.color,
  });

  final String taskId;
  final String title;

  /// 该行当前在名单中的位置（从 0 开始）。
  final int index;

  /// 是否已可拖动（布局完成且处于编辑模式）。
  final bool enabled;

  final VoidCallback? onMoveUp;
  final VoidCallback? onMoveDown;

  /// 名单行标签底色上的可读图标色；为空时沿用主题主文字色。
  final Color? color;

  @override
  State<PersonalTopTasksDragHandle> createState() =>
      _PersonalTopTasksDragHandleState();
}

class _PersonalTopTasksDragHandleState
    extends State<PersonalTopTasksDragHandle> {
  /// 键盘等价重排：聚焦把手后，↑/↓ 上移或下移一位。
  ///
  /// 返回 `handled` 以阻止方向键落到列表滚动上，避免「重排的同时滚动」。
  KeyEventResult _onKeyEvent(FocusNode node, KeyEvent event) {
    if (event is KeyUpEvent) {
      return KeyEventResult.ignored;
    }
    final LogicalKeyboardKey key = event.logicalKey;
    if (key == LogicalKeyboardKey.arrowUp) {
      widget.onMoveUp?.call();
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.arrowDown) {
      widget.onMoveDown?.call();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    final String position = '第 ${widget.index + 1} 项';
    return MergeSemantics(
      child: Semantics(
        customSemanticsActions: <CustomSemanticsAction, VoidCallback>{
          const CustomSemanticsAction(label: '上移一位'): () =>
              widget.onMoveUp?.call(),
          const CustomSemanticsAction(label: '下移一位'): () =>
              widget.onMoveDown?.call(),
        },
        child: Focus(
          // 只让按键事件上浮到本节点；Tab 停靠点仍是下面的公共把手本身。
          canRequestFocus: false,
          skipTraversal: true,
          onKeyEvent: _onKeyEvent,
          child: ReorderableDelayedDragStartListener(
            key: Key('personal-top-tasks-handle-${widget.taskId}'),
            index: widget.index,
            enabled: widget.enabled,
            // 不包 `Tooltip`：`Tooltip` 默认用长按触发，它的
            // `LongPressGestureRecognizer` 会在长按超时那一刻抢走本次手势，
            // 于是「长按把手开始拖动」永远不发生。把手的可发现性由公共
            // `ReorderHandle` 自己提供（语义名称 + 提示、悬停指针与按压/焦点态），
            // 与管理端公司十大目标编辑区保持一致。
            child: ReorderHandle(
              index: widget.index,
              enabled: widget.enabled,
              semanticLabel: '拖动排序：${widget.title}（$position）',
              color: widget.color,
            ),
          ),
        ),
      ),
    );
  }
}
