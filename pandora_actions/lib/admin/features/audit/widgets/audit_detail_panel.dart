import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/time/business_time.dart';
import '../../../../core/ui/paper_ui.dart';
import '../audit_copy_text.dart';
import '../audit_models.dart';
import '../audit_texts.dart';
import 'audit_json_tree.dart';

/// 一条系统日志的展开详情。
///
/// 只使用已加载行数据，不发起额外请求；展示业务时间、UTC 毫秒、结果、
/// 安全失败原因，以及按统一 JSON 树渲染的 before_json / after_json。
/// 复制只生成脱敏文本，不复制原始请求/响应。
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

  static Key beforeKey(String id) => ValueKey<String>('audit-before-$id');

  static Key afterKey(String id) => ValueKey<String>('audit-after-$id');

  static Key triggerKey(String id) => ValueKey<String>('audit-trigger-$id');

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
      color: colors.surface,
      padding: const EdgeInsets.fromLTRB(
        AppSpace.md,
        AppSpace.sm,
        AppSpace.md,
        AppSpace.md,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          LayoutBuilder(
            builder: (context, constraints) {
              final sections = <Widget>[
                Column(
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
                    _DetailLine(
                      label: '操作者职位',
                      value: entry.actorPositionLabel,
                    ),
                    _DetailLine(
                      label: AuditTexts.detailAction,
                      value: entry.actionLabel,
                    ),
                    _DetailLine(
                      label: AuditTexts.detailTarget,
                      value: entry.targetLabel,
                    ),
                    if (entry.relatedLabel != null)
                      _DetailLine(
                        label: AuditTexts.detailRelated,
                        value: entry.relatedLabel!,
                      ),
                    _DetailLine(
                      label: AuditTexts.detailBusinessTime,
                      value: wall,
                    ),
                    _DetailLine(label: AuditTexts.detailUtcTime, value: utc),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        SizedBox(
                          width: 88,
                          child: Text(
                            AuditTexts.detailResult,
                            style: styles.dense.copyWith(
                              color: colors.inkMuted,
                            ),
                          ),
                        ),
                        const SizedBox(width: AppSpace.xs),
                        Expanded(
                          child: Wrap(
                            crossAxisAlignment: WrapCrossAlignment.center,
                            spacing: AppSpace.xs,
                            runSpacing: AppSpace.xxs,
                            children: <Widget>[
                              Text(entry.resultLabel, style: styles.dense),
                              if (entry.isTrigger)
                                Container(
                                  key: triggerKey(entry.id),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: AppSpace.sm,
                                    vertical: 1,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Color.alphaBlend(
                                      colors.butter.withValues(alpha: 0.65),
                                      colors.surface,
                                    ),
                                    borderRadius: colors.panelRadius(
                                      AppRadius.chipBorder,
                                    ),
                                    border: Border.all(
                                      color: colors.hairline,
                                      width: AppStroke.hair,
                                    ),
                                  ),
                                  child: Text(
                                    AuditTexts.triggerLabel,
                                    style: styles.dense.copyWith(
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    if (entry.isFailure) ...<Widget>[
                      _DetailLine(
                        label: AuditTexts.detailErrorReason,
                        value: entry.errorReason ?? '未提供',
                      ),
                    ],
                  ],
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    const SizedBox(height: AppSpace.sm),
                    _SnapshotSection(
                      key: beforeKey(entry.id),
                      title: AuditTexts.detailBeforeTitle,
                      truncated: entry.beforeTruncated,
                      truncatedNotice: AuditTexts.beforeTruncatedNotice,
                      child: AuditJsonTree(
                        side: 'before',
                        data: entry.beforeJson,
                        compareData: entry.afterJson ?? const {},
                        showDiff:
                            !entry.isTrigger &&
                            !entry.isFailure &&
                            !entry.beforeTruncated &&
                            !entry.afterTruncated,
                        emptyLabel: AuditTexts.detailBeforeEmpty,
                      ),
                    ),
                  ],
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    const SizedBox(height: AppSpace.sm),
                    _SnapshotSection(
                      key: afterKey(entry.id),
                      title: AuditTexts.detailAfterTitle,
                      truncated: entry.afterTruncated,
                      truncatedNotice: AuditTexts.afterTruncatedNotice,
                      child: entry.isFailure
                          ? Text(
                              AuditTexts.detailAfterFailed,
                              style: styles.dense.copyWith(
                                color: colors.inkMuted,
                              ),
                            )
                          : entry.isTrigger
                          ? Text(
                              AuditTexts.detailAfterEmpty,
                              style: styles.dense.copyWith(
                                color: colors.inkMuted,
                              ),
                            )
                          : AuditJsonTree(
                              side: 'after',
                              compareData: entry.beforeJson,
                              showDiff:
                                  !entry.beforeTruncated &&
                                  !entry.afterTruncated,
                              data:
                                  entry.afterJson ?? const <String, dynamic>{},
                              emptyLabel: AuditTexts.detailAfterEmpty,
                            ),
                    ),
                  ],
                ),
              ];
              // 三栏详情需要足够的横向空间；浏览器字号或缩放放大后按同比例
              // 提高门槛，提前改为单栏纵向阅读，避免快照列被挤到不可读。
              final TextScaler scaler = MediaQuery.textScalerOf(context);
              final double textScale =
                  (scaler.scale(AppDims.denseSize) / AppDims.denseSize).clamp(
                    1.0,
                    2.0,
                  );
              if (constraints.maxWidth < 900 * textScale) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: sections,
                );
              }
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Expanded(flex: 3, child: sections[0]),
                  const SizedBox(width: 28),
                  Expanded(flex: 4, child: sections[1]),
                  const SizedBox(width: 28),
                  Expanded(flex: 4, child: sections[2]),
                ],
              );
            },
          ),
          const SizedBox(height: AppSpace.md),
          PaperButton(
            key: copyKey(entry.id),
            label: AuditTexts.copyLabel,
            variant: PaperButtonVariant.secondary,
            onPressed: _copy,
            semanticHint: '复制该条记录的脱敏文本',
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

class _SnapshotSection extends StatelessWidget {
  const _SnapshotSection({
    super.key,
    required this.title,
    required this.truncated,
    required this.truncatedNotice,
    required this.child,
  });

  final String title;
  final bool truncated;
  final String truncatedNotice;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final AppColors colors = AppTheme.colors(context);
    final AppTextStyles styles = AppTheme.text(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(title, style: styles.body.copyWith(fontWeight: FontWeight.w700)),
        const SizedBox(height: AppSpace.xxs),
        Container(
          width: double.infinity,
          padding: colors.isAdminLight
              ? EdgeInsets.zero
              : const EdgeInsets.all(16),
          decoration: colors.isAdminLight
              ? null
              : BoxDecoration(
                  color: colors.lilac,
                  borderRadius: colors.panelRadius(BorderRadius.circular(16)),
                  border: Border.all(color: colors.hairline),
                ),
          child: child,
        ),
        if (truncated) ...<Widget>[
          const SizedBox(height: AppSpace.xs),
          Text(
            truncatedNotice,
            style: styles.dense.copyWith(color: colors.danger),
          ),
        ],
      ],
    );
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
            width: 88,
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
