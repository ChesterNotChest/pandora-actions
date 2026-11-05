import 'dart:convert';

import '../../../core/theme/app_theme.dart';
import '../../../core/time/business_time.dart';
import 'audit_models.dart';
import 'audit_texts.dart';

/// 构造一条脱敏的系统日志复制文本。
///
/// 只使用已加载的 [AuditEntry] 白名单字段与已由服务端脱敏的 before/after 快照；
/// 不包含原始请求/响应、密码/token/证件/电话或完整长正文。快照按缩进 JSON 输出，
/// 与页面上的 JSON 树保持一致。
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
  buffer.writeln(
    '${AuditTexts.detailResult}：${entry.resultLabel}'
    '${entry.isTrigger ? '（${AuditTexts.triggerLabel}）' : ''}',
  );
  if (entry.isFailure) {
    buffer.writeln('${AuditTexts.detailErrorCode}：${entry.errorCode ?? '未提供'}');
    buffer.writeln(
      '${AuditTexts.detailErrorReason}：${entry.errorReason ?? '未提供'}',
    );
  }
  buffer.writeln('${AuditTexts.detailBeforeTitle}：');
  buffer.writeln(_prettyJson(entry.beforeJson));
  if (entry.beforeTruncated) {
    buffer.writeln(AuditTexts.beforeTruncatedNotice);
  }
  buffer.writeln('${AuditTexts.detailAfterTitle}：');
  if (entry.isFailure) {
    buffer.writeln(AuditTexts.detailAfterFailed);
  } else if (entry.isTrigger) {
    buffer.writeln(AuditTexts.detailAfterEmpty);
  } else {
    buffer.writeln(_prettyJson(entry.afterJson ?? const <String, dynamic>{}));
    if (entry.afterTruncated) {
      buffer.writeln(AuditTexts.afterTruncatedNotice);
    }
  }
  return buffer.toString().trimRight();
}

String _prettyJson(Map<String, dynamic> value) {
  if (value.isEmpty) return '{}';
  try {
    return const JsonEncoder.withIndent('  ').convert(value);
  } on Object {
    return value.toString();
  }
}
