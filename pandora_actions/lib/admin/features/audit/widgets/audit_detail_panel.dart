import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/time/business_time.dart';
import '../../../../core/ui/paper_ui.dart';
import '../audit_copy_text.dart';
import '../audit_models.dart';
import '../audit_texts.dart';

/// 一条系统日志的展开详情。
///
/// 只使用已加载行数据，不发起额外请求；展示业务时间、UTC 毫秒、结果、
/// 安全失败原因和白名单结构化详情。复制只生成脱敏结构化文本，不复制原始
/// JSON、请求/响应或前后差异。
class AuditDetailPanel extends StatelessWidget {
  const AuditDetailPanel({
    super.key,
    required this.entry,
    required this.businessTime,
  });

  final AuditEntry entry;
  final BusinessTime businessTime;

  static Key panelKey(String id) => ValueKey<String>('audit-detail-panel-$id');

  static Key copyKey(String id) => ValueKey<String>('audit-copy-$id');

  @override
  Widget build(BuildContext context) {
    final AppColors colors = AppTheme.colors(context);
    final AppTextStyles styles = AppTheme.text(context);
    final String wall = AppDate.dateTime(
      businessTime.parseInstant(entry.occurredAt),
    );
    final String utc = businessTime.instantToApi(entry.occurredAt);
    return Container(
      key: panelKey(entry.id),
      width: double.infinity,
      color: colors.paper,
      padding: const EdgeInsets.fromLTRB(
        AppSpace.md,
        AppSpace.sm,
        AppSpace.md,
        AppSpace.md,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            AuditTexts.detailTitle,
            style: styles.body.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: AppSpace.xs),
          _DetailLine(
            label: AuditTexts.detailActor,
            value: entry.actorDisplayName,
          ),
          _DetailLine(label: '操作者职位', value: entry.actorPositionLabel),
          _DetailLine(label: AuditTexts.detailAction, value: entry.actionLabel),
          _DetailLine(label: AuditTexts.detailTarget, value: entry.targetLabel),
          if (entry.relatedLabel != null)
            _DetailLine(
              label: AuditTexts.detailRelated,
              value: entry.relatedLabel!,
            ),
          _DetailLine(label: AuditTexts.detailBusinessTime, value: wall),
          _DetailLine(label: AuditTexts.detailUtcTime, value: utc),
          _DetailLine(label: AuditTexts.detailResult, value: entry.resultLabel),
          if (entry.isFailure) ...<Widget>[
            _DetailLine(
              label: AuditTexts.detailErrorCode,
              value: entry.errorCode ?? '未提供',
            ),
            _DetailLine(
              label: AuditTexts.detailErrorReason,
              value: entry.errorReason ?? '未提供',
            ),
          ],
          const SizedBox(height: AppSpace.sm),
          Text(
            AuditTexts.detailFieldsTitle,
            style: styles.body.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: AppSpace.xxs),
          if (entry.details.isEmpty)
            Text(
              AuditTexts.detailNoFields,
              style: styles.dense.copyWith(color: colors.inkMuted),
            )
          else
            for (final AuditDetail detail in entry.details)
              _DetailLine(
                label:
                    '${AuditTexts.detailFieldLabel(detail.key)}（${detail.key}）',
                value: detail.displayValue,
              ),
          if (entry.detailsTruncated) ...<Widget>[
            const SizedBox(height: AppSpace.xs),
            Text(
              AuditTexts.detailsTruncatedNotice,
              style: styles.dense.copyWith(color: colors.danger),
            ),
          ],
          const SizedBox(height: AppSpace.md),
          PaperButton(
            key: copyKey(entry.id),
            label: AuditTexts.copyLabel,
            variant: PaperButtonVariant.secondary,
            onPressed: _copy,
            semanticHint: '复制该条记录的脱敏结构化文本',
          ),
        ],
      ),
    );
  }

  Future<void> _copy() async {
    try {
      await Clipboard.setData(
        ClipboardData(text: buildAuditCopyText(entry, businessTime)),
      );
    } on Object {
      // 复制不可用时保持无操作；不伪造“已复制”的成功提示。
    }
  }
}

class _DetailLine extends StatelessWidget {
  const _DetailLine({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final AppColors colors = AppTheme.colors(context);
    final AppTextStyles styles = AppTheme.text(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.xxs),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          SizedBox(
            width: 128,
            child: Text(
              label,
              style: styles.dense.copyWith(color: colors.inkMuted),
            ),
          ),
          const SizedBox(width: AppSpace.xs),
          Expanded(child: Text(value, style: styles.dense)),
        ],
      ),
    );
  }
}
