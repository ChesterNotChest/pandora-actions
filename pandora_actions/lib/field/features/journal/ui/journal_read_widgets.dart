import 'package:flutter/material.dart';

import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';

import '../domain/journal_entry.dart';
import '../domain/journal_task_ref.dart';
import 'journal_status_banner.dart';

/// 已保存日志的只读正文卡（全文页与补写成功后的只读态共用）。
class JournalReadBodyCard extends StatelessWidget {
  const JournalReadBodyCard({super.key, required this.body});

  final String body;

  @override
  Widget build(BuildContext context) {
    final AppTextStyles text = AppTheme.text(context);
    return CheerfulPanel(
      style: CheerfulPanelStyle.journalBody,
      child: PaperCard(
        key: const Key('journal-read-body-card'),
        hairline: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            CheerfulMarker(child: Text('正文', style: text.dense)),
            const SizedBox(height: AppSpace.xs),
            ReadOnlyText(
              // 原文不 trim：空白也是用户输入的一部分；只在字符为空时如实提示。
              body.isEmpty ? '（正文为空）' : body,
              style: text.body,
            ),
          ],
        ),
      ),
    );
  }
}

/// 只读引用任务行（打开既有任务详情，不改变引用）。
class JournalReadReferenceRow extends StatelessWidget {
  const JournalReadReferenceRow({
    super.key,
    required this.reference,
    this.onOpenTask,
  });

  final JournalTaskRef reference;
  final VoidCallback? onOpenTask;

  @override
  Widget build(BuildContext context) {
    final AppTextStyles text = AppTheme.text(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpace.xxs),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onOpenTask,
        child: Row(
          children: <Widget>[
            Expanded(
              child: OverflowText(
                reference.title,
                style: text.body,
                semanticsLabel: '引用任务 ${reference.title}',
              ),
            ),
            const SizedBox(width: AppSpace.xs),
            if (reference.status != null)
              TaskStatusChip(status: reference.status!)
            else
              Text(reference.statusLabel, style: text.dense),
          ],
        ),
      ),
    );
  }
}

/// 已保存日志的报告失败提示：原文仍可读，失败独立呈现。
class JournalReadReportBanner extends StatelessWidget {
  const JournalReadReportBanner({super.key, required this.entry});

  final JournalEntry entry;

  @override
  Widget build(BuildContext context) => JournalStatusBanner(
    tone: JournalBannerTone.warning,
    glyph: PaperGlyph.ai,
    message:
        'AI 报告暂时无法生成：'
        '${entry.reportMessage ?? '未提供失败说明'}。'
        '日志原文已保存。',
  );
}
