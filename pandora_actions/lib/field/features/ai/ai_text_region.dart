import 'package:flutter/material.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';

import 'ai_analysis_models.dart';
import 'ai_keys.dart';
import 'ai_report_text.dart';

/// 摘要预览区域的可用高度上限。
///
/// 取值由公共排版基线推导（正文行高 × 行数），不新造字号或行高档位。
/// 它只是**滚动区域高度**，不是行数截断：区域内的文字可以完整滚动读完，
/// 不做省略号裁切。
double get _previewRegionHeight => AppDims.bodySize * AppDims.bodyHeight * 3;

/// 展开全文区域的可用高度上限（同样只是滚动区域高度）。
double get _expandedRegionHeight => AppDims.bodySize * AppDims.bodyHeight * 12;

/// 报告文本的呈现区。
///
/// 溢出处理完全交给 `frontend--design-language` 的公共组件，本页不自建第二套：
///
/// * 单行内容（不含换行）→ [OverflowText]：宽度超出时自动滚动，手指按住可左右拖动；
///   宽度未超出时不滚动、也不出现「还能拖」的提示；
/// * 多行内容 → [ReadOnlyText]：放在独立纵向可滚动区域内完整可读，隐藏滚动条外观，
///   绝不以省略号或限制行数截断。
///
/// 传进来的 [text] 必须是原文（或原文中某个要点的**完整**文本）；本组件不做任何
/// 截断、拼接或摘要生成。
class AiTextRegion extends StatelessWidget {
  const AiTextRegion({
    super.key,
    required this.text,
    this.expanded = false,
    this.semanticsLabel,
    this.itemExpanded,
    this.onToggleItem,
    this.itemFocusNode,
  });

  final String text;

  /// 展开状态只决定多行可滚动区域的高度，不改变内容本身。
  ///
  /// 条目级的展开状态使用 [itemExpanded]，两者互不替代。
  final bool expanded;

  final String? semanticsLabel;

  /// 条目是否展开；`null` 表示该区域不是可切换条目（如纯段落摘要/正文）。
  final bool? itemExpanded;

  /// 条目激活回调；与 [itemExpanded] 同时非空时才进入条目交互模式。
  final VoidCallback? onToggleItem;

  /// 由板块状态持有的稳定焦点节点，保证键盘激活后焦点不丢失。
  final FocusNode? itemFocusNode;

  bool get _isInteractiveItem =>
      itemExpanded != null && onToggleItem != null && !text.contains('\n');

  @override
  Widget build(BuildContext context) {
    final AppTextStyles styles = AppTheme.text(context);
    if (_isInteractiveItem) {
      final bool expandedItem = itemExpanded!;
      final String label = semanticsLabel == null
          ? text
          : '$semanticsLabel：$text';
      return _AiExpandableText(
        expanded: expandedItem,
        semanticsLabel: label,
        onToggle: onToggleItem!,
        focusNode: itemFocusNode,
        child: expandedItem
            ? Text(text, style: styles.body, softWrap: true)
            : OverflowText(
                text,
                style: styles.body,
                maxLines: 1,
                semanticsLabel: semanticsLabel,
                onTap: onToggleItem,
              ),
      );
    }
    if (!text.contains('\n')) {
      return OverflowText(
        text,
        style: styles.body,
        maxLines: 1,
        semanticsLabel: semanticsLabel,
      );
    }
    return ReadOnlyText(
      text,
      style: styles.body,
      maxHeight: expanded ? _expandedRegionHeight : _previewRegionHeight,
      selectable: true,
    );
  }
}

/// 条目交互外壳：唯一语义节点、键盘激活与焦点环。
///
/// 折叠态的触摸点击由内部 [OverflowText.onTap] 处理（保留其拖动/点击阈值），
/// 展开态由外层 [GestureDetector] 处理；两者最终都只调用同一个 [onToggle]。
class _AiExpandableText extends StatefulWidget {
  const _AiExpandableText({
    required this.expanded,
    required this.semanticsLabel,
    required this.onToggle,
    required this.focusNode,
    required this.child,
  });

  final bool expanded;
  final String semanticsLabel;
  final VoidCallback onToggle;
  final FocusNode? focusNode;
  final Widget child;

  @override
  State<_AiExpandableText> createState() => _AiExpandableTextState();
}

class _AiExpandableTextState extends State<_AiExpandableText> {
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final AppColors colors = AppTheme.colors(context);
    Widget content = widget.child;
    if (widget.expanded) {
      content = GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onToggle,
        child: content,
      );
    }
    if (_focused) {
      content = DecoratedBox(
        position: DecorationPosition.foreground,
        decoration: BoxDecoration(
          border: Border.all(color: colors.focus, width: AppStroke.strong),
          borderRadius: BorderRadius.circular(AppRadius.chip),
        ),
        child: content,
      );
    }
    return Semantics(
      container: true,
      button: true,
      expanded: widget.expanded,
      label: widget.semanticsLabel,
      onTap: widget.onToggle,
      excludeSemantics: true,
      child: FocusableActionDetector(
        focusNode: widget.focusNode,
        mouseCursor: SystemMouseCursors.click,
        onShowFocusHighlight: (bool value) {
          if (_focused != value) setState(() => _focused = value);
        },
        actions: <Type, Action<Intent>>{
          ActivateIntent: CallbackAction<ActivateIntent>(
            onInvoke: (ActivateIntent intent) {
              widget.onToggle();
              return null;
            },
          ),
          ButtonActivateIntent: CallbackAction<ButtonActivateIntent>(
            onInvoke: (ButtonActivateIntent intent) {
              widget.onToggle();
              return null;
            },
          ),
        },
        child: content,
      ),
    );
  }
}

/// 展开全文时的条目 / 段落容器。
///
/// 全文以「板块标题 + 条目 / 段落」组织：`- ` 行逐个呈现为条目（序号与原顺序一致），
/// 其余行按原文保留为段落，不生成新的语义小节。超出可用高度时用 [OverflowStack]
/// 提供独立纵向拖动；滚动条外观与发现性提示按公共组件规则按需出现。
class AiReportBody extends StatelessWidget {
  const AiReportBody({
    super.key,
    required this.section,
    required this.blocks,
    required this.expandedItems,
    required this.onToggleItem,
    required this.focusNodeFor,
  });

  final AiSection section;
  final AiReportBlocks blocks;
  final Set<int> expandedItems;
  final ValueChanged<int> onToggleItem;
  final FocusNode Function(int ordinal) focusNodeFor;

  @override
  Widget build(BuildContext context) {
    final AppTextStyles styles = AppTheme.text(context);

    if (blocks.isEmpty) {
      return const SizedBox.shrink();
    }

    // 纯段落内容：整体作为多行文本块呈现，保留原文段落，不伪造条目结构。
    if (!blocks.hasItems) {
      return ReadOnlyText(
        blocks.raw,
        style: styles.body,
        maxHeight: _expandedRegionHeight,
        selectable: true,
      );
    }

    return OverflowStack(
      maxHeight: _expandedRegionHeight,
      children: <Widget>[
        for (final AiTextBlock block in blocks.blocks)
          if (block is AiBulletItem)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                SizedBox(
                  width: AppSpace.lg,
                  child: Text('${block.ordinal}.', style: styles.dense),
                ),
                Expanded(
                  child: AiTextRegion(
                    key: AiKeys.reportItem(section, block.ordinal),
                    text: block.text,
                    semanticsLabel: '第 ${block.ordinal} 条',
                    itemExpanded: expandedItems.contains(block.ordinal),
                    onToggleItem: () => onToggleItem(block.ordinal),
                    itemFocusNode: focusNodeFor(block.ordinal),
                  ),
                ),
              ],
            )
          else
            Text(block.text, style: styles.body),
      ],
    );
  }
}
