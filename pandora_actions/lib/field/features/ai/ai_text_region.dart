import 'package:flutter/material.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';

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
  });

  final String text;

  /// 展开状态只决定可滚动区域的高度，不改变内容本身。
  final bool expanded;

  final String? semanticsLabel;

  @override
  Widget build(BuildContext context) {
    final AppTextStyles styles = AppTheme.text(context);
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

/// 展开全文时的条目 / 段落容器。
///
/// 全文以「板块标题 + 条目 / 段落」组织：`- ` 行逐个呈现为条目（序号与原顺序一致），
/// 其余行按原文保留为段落，不生成新的语义小节。超出可用高度时用 [OverflowStack]
/// 提供独立纵向拖动；滚动条外观与发现性提示按公共组件规则按需出现。
class AiReportBody extends StatelessWidget {
  const AiReportBody({super.key, required this.blocks});

  final AiReportBlocks blocks;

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
                    key: ValueKey<String>('ai-item-${block.ordinal}'),
                    text: block.text,
                    semanticsLabel: '第 ${block.ordinal} 条',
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
