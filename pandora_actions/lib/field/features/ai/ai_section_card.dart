import 'package:flutter/material.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';

import 'ai_analysis_models.dart';
import 'ai_copy.dart';
import 'ai_keys.dart';
import 'ai_report_text.dart';
import 'ai_text_region.dart';

/// 一个分析板块：标题 + 摘要预览 + 本板块独立的展开 / 收起。
///
/// 行为（`frontend--field-ai` Requirement「默认摘要并独立展开全文」）：
///
/// * 初始显示摘要 —— 对应字段原文**首个要点的完整文本**，不截断、不加省略号；
/// * 「展开全文」在当前页面展开该板块的完整原文，并提供该板块自己的「收起」；
/// * 展开 / 收起只改变本板块，多个板块可同时保持展开，互不联动；
/// * 字段缺失或整份报告缺席时如实呈现，不用其他板块内容顶替、不编造内容；
/// * 每个 `- ` 条目可单独点击展开为换行全文、再次点击收起；摘要首条与全文
///   序号 1 条目共享同一状态；纯段落不获得条目级交互。
class AiSectionCard extends StatefulWidget {
  const AiSectionCard({
    super.key,
    required this.section,
    required this.report,
    required this.expanded,
    required this.onToggle,
    this.absentMessage,
  });

  final AiSection section;

  /// 当前报告；`null` 表示「没有报告」这一成功的缺席状态。
  final AiReport? report;

  final bool expanded;

  final VoidCallback onToggle;

  /// 报告缺席时的说明；生成中/无内容时由页面替换，默认「没有报告」。
  final String? absentMessage;

  @override
  State<AiSectionCard> createState() => _AiSectionCardState();
}

class _AiSectionCardState extends State<AiSectionCard> {
  /// 已展开的要点序号；摘要首条与全文序号 1 条目共用 1。
  final Set<int> _expandedItems = <int>{};

  /// 按序号复用焦点节点，使摘要/全文切换与键盘激活后焦点保持。
  final Map<int, FocusNode> _itemFocusNodes = <int, FocusNode>{};

  @override
  void didUpdateWidget(covariant AiSectionCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    final bool reportChanged =
        oldWidget.section != widget.section ||
        oldWidget.report?.reportDate != widget.report?.reportDate ||
        oldWidget.report?.rawText(widget.section) !=
            widget.report?.rawText(widget.section) ||
        (oldWidget.report == null) != (widget.report == null);
    if (reportChanged) {
      _expandedItems.clear();
    }
  }

  @override
  void dispose() {
    for (final FocusNode focusNode in _itemFocusNodes.values) {
      focusNode.dispose();
    }
    super.dispose();
  }

  FocusNode _focusNodeFor(int ordinal) => _itemFocusNodes.putIfAbsent(
    ordinal,
    () => FocusNode(debugLabel: 'ai-item-${widget.section.name}-$ordinal'),
  );

  void _toggleItem(int ordinal) {
    if (!mounted) return;
    setState(() {
      if (!_expandedItems.remove(ordinal)) {
        _expandedItems.add(ordinal);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final AppTextStyles styles = AppTheme.text(context);
    final String? raw = widget.report?.rawText(widget.section);
    final bool hasContent = widget.report?.hasContent(widget.section) ?? false;
    final AiReportBlocks blocks = hasContent
        ? parseAiReportText(raw)
        : AiReportBlocks.empty;
    final bool summaryIsItem = blocks.hasItems;

    return CheerfulPanel(
      style: switch (widget.section) {
        AiSection.portrait => CheerfulPanelStyle.aiPortrait,
        AiSection.recentAdvice => CheerfulPanelStyle.aiAdvice,
        AiSection.careerAdvice => CheerfulPanelStyle.aiCareer,
      },
      child: PaperCard(
        key: AiKeys.section(widget.section),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Expanded(
                  child: CheerfulIllustratedRow(
                    child: CheerfulMarker(
                      child: Text(widget.section.label, style: styles.section),
                    ),
                  ),
                ),
                if (hasContent && blocks.summary != null)
                  PaperButton(
                    key: AiKeys.sectionToggle(widget.section),
                    label: widget.expanded
                        ? AiCopy.collapseSection
                        : AiCopy.expandSection,
                    variant: PaperButtonVariant.secondary,
                    icon: widget.expanded
                        ? PaperGlyph.chevronDown
                        : PaperGlyph.chevronRight,
                    semanticHint:
                        '${widget.section.label}：'
                        '${widget.expanded ? AiCopy.collapseSection : AiCopy.expandSection}',
                    onPressed: widget.onToggle,
                  ),
              ],
            ),
            const SizedBox(height: AppSpace.sm),
            if (widget.report == null)
              Text(
                widget.absentMessage ?? AiCopy.noReport,
                key: AiKeys.sectionAbsent(widget.section),
                style: styles.body,
              )
            else if (!hasContent || blocks.summary == null)
              Text(
                // 只说明「该板块内容缺失」，不写后端字段名一类的契约细节。
                AiCopy.sectionMissingMessage,
                key: AiKeys.sectionMissing(widget.section),
                style: styles.body,
              )
            else if (widget.expanded)
              AiReportBody(
                key: AiKeys.sectionFull(widget.section),
                section: widget.section,
                blocks: blocks,
                expandedItems: _expandedItems,
                onToggleItem: _toggleItem,
                focusNodeFor: _focusNodeFor,
              )
            else
              AiTextRegion(
                key: AiKeys.sectionSummary(widget.section),
                text: blocks.summary!,
                semanticsLabel: '${widget.section.label}摘要',
                itemExpanded: summaryIsItem ? _expandedItems.contains(1) : null,
                onToggleItem: summaryIsItem ? () => _toggleItem(1) : null,
                itemFocusNode: summaryIsItem ? _focusNodeFor(1) : null,
              ),
          ],
        ),
      ),
    );
  }
}
