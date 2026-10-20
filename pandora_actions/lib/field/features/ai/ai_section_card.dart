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
/// * 字段缺失或整份报告缺席时如实呈现，不用其他板块内容顶替、不编造内容。
class AiSectionCard extends StatelessWidget {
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
  Widget build(BuildContext context) {
    final AppTextStyles styles = AppTheme.text(context);
    final String? raw = report?.rawText(section);
    final bool hasContent = report?.hasContent(section) ?? false;
    final AiReportBlocks blocks = hasContent
        ? parseAiReportText(raw)
        : AiReportBlocks.empty;

    return PaperCard(
      key: AiKeys.section(section),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(child: Text(section.label, style: styles.section)),
              if (hasContent && blocks.summary != null)
                PaperButton(
                  key: AiKeys.sectionToggle(section),
                  label: expanded
                      ? AiCopy.collapseSection
                      : AiCopy.expandSection,
                  variant: PaperButtonVariant.secondary,
                  icon: expanded
                      ? PaperGlyph.chevronDown
                      : PaperGlyph.chevronRight,
                  semanticHint:
                      '${section.label}：'
                      '${expanded ? AiCopy.collapseSection : AiCopy.expandSection}',
                  onPressed: onToggle,
                ),
            ],
          ),
          const SizedBox(height: AppSpace.sm),
          if (report == null)
            Text(
              absentMessage ?? AiCopy.noReport,
              key: AiKeys.sectionAbsent(section),
              style: styles.body,
            )
          else if (!hasContent || blocks.summary == null)
            Text(
              // 只说明「该板块内容缺失」，不写后端字段名一类的契约细节。
              AiCopy.sectionMissingMessage,
              key: AiKeys.sectionMissing(section),
              style: styles.body,
            )
          else if (expanded)
            AiReportBody(key: AiKeys.sectionFull(section), blocks: blocks)
          else
            AiTextRegion(
              key: AiKeys.sectionSummary(section),
              text: blocks.summary!,
              semanticsLabel: '${section.label}摘要',
            ),
        ],
      ),
    );
  }
}
