import '../../../core/theme/app_theme.dart';
import '../../../core/time/business_time.dart';
import 'audit_models.dart';
import 'audit_texts.dart';

/// 构造一条脱敏的系统日志复制文本。
///
/// 只使用已加载的 [AuditEntry] 白名单字段与已过滤的 [AuditDetail]；不包含原始
/// JSON、请求/响应、前后差异、密码/token/证件/电话或完整长正文。
String buildAuditCopyText(AuditEntry entry, BusinessTime businessTime) {
  final String businessTimeText = AppDate.dateTime(
    businessTime.parseInstant(entry.occurredAt),
  );
  final String utcText = businessTime.instantToApi(entry.occurredAt);
  final StringBuffer buffer = StringBuffer()
    ..writeln('系统日志 #${entry.id}')
    ..writeln('${AuditTexts.detailBusinessTime}：$businessTimeText')
    ..writeln('${AuditTexts.detailUtcTime}：$utcText')
    ..writeln(
      '${AuditTexts.detailActor}：${entry.actorDisplayName}'
      '（${entry.actorPositionLabel}，id=${entry.actorUserId}）',
    )
    ..writeln(
      '${AuditTexts.detailAction}：${entry.actionLabel}（${entry.actionCode}）',
    )
    ..writeln('${AuditTexts.detailTarget}：${entry.targetLabel}');
  final String? related = entry.relatedLabel;
  if (related != null) {
    buffer.writeln('${AuditTexts.detailRelated}：$related');
  }
  buffer.writeln('${AuditTexts.detailResult}：${entry.resultLabel}');
  if (entry.isFailure) {
    buffer.writeln('${AuditTexts.detailErrorCode}：${entry.errorCode ?? '未提供'}');
    buffer.writeln(
      '${AuditTexts.detailErrorReason}：${entry.errorReason ?? '未提供'}',
    );
  }
  buffer.writeln('${AuditTexts.detailFieldsTitle}：');
  if (entry.details.isEmpty) {
    buffer.writeln('- ${AuditTexts.detailNoFields}');
  } else {
    for (final AuditDetail detail in entry.details) {
      buffer.writeln(
        '- ${AuditTexts.detailFieldLabel(detail.key)}'
        '（${detail.key}）：${detail.displayValue}',
      );
    }
  }
  if (entry.detailsTruncated) {
    buffer.writeln(AuditTexts.detailsTruncatedNotice);
  }
  return buffer.toString().trimRight();
}
