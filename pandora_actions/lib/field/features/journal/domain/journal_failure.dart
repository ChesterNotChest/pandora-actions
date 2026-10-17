import 'package:flutter/foundation.dart';

import 'journal_draft.dart';

/// 日志失败类别。
///
/// 与 `backend--journal` 的稳定错误族一一对应，但**不**在页面里拼 HTTP 状态码：
/// 页面只按类别决定「重试 / 提示 / 拒绝」，真实映射由后续生成的客户端适配器完成。
enum JournalFailureKind {
  /// 尚未连接真实数据适配器（本页默认状态，不是空结果）。
  backendUnavailable,

  /// 无权限（对应 `FORBIDDEN`）。
  permissionDenied,

  /// 目标日志不存在（对应 `NOT_FOUND`）。
  notFound,

  /// 已跨过东八区业务日界、或服务端按写入时的业务日期拒绝（对应 `STATE_CONFLICT`）。
  dayChanged,

  /// 入参校验失败（对应 `VALIDATION_FAILED`）。
  validationFailed,

  /// 原文已保存、报告生成失败（对应 `AI_UPSTREAM_FAILED`，不代表保存失败）。
  reportFailed,

  /// 其它状态冲突（对应 `STATE_CONFLICT` 的其它成因）。
  conflict,

  /// 未归类的失败（对应 `INTERNAL_ERROR` 等）。
  unexpected,
}

/// 日志读写失败。
///
/// `message` 必须是可直接呈现给用户的文字说明（失败不得只靠颜色表达）。
@immutable
class JournalFailure implements Exception {
  const JournalFailure(
    this.kind,
    this.message, {
    this.fieldMessages = const <JournalField, String>{},
  });

  /// 失败类别。
  final JournalFailureKind kind;

  /// 面向用户的失败说明。
  final String message;

  /// 可定位到字段的失败文字（入参校验失败时使用）。
  final Map<JournalField, String> fieldMessages;

  /// 是否值得重试（未连接、超时类与未知错误可重试；权限与校验不该盲目重试）。
  bool get isRetryable =>
      kind == JournalFailureKind.backendUnavailable ||
      kind == JournalFailureKind.conflict ||
      kind == JournalFailureKind.reportFailed ||
      kind == JournalFailureKind.unexpected;

  /// 是否权限类失败（页面据此呈现「没有访问权限」而不是「读取失败」）。
  bool get isPermissionDenied => kind == JournalFailureKind.permissionDenied;

  @override
  String toString() => 'JournalFailure(${kind.name}): $message';
}

/// 未连接真实数据源时的统一失败。
///
/// 页面默认就是这一条：**显式失败**，绝不用空列表或示例内容伪装成读到了数据。
/// 面向用户的文字只讲「现在读不到」，不暴露契约、适配器、端点这类实现细节；
/// 技术原因由 [JournalFailure.kind]（`backendUnavailable`）承载，供开发与集成核对。
const JournalFailure journalBackendUnavailable = JournalFailure(
  JournalFailureKind.backendUnavailable,
  '日志暂时无法读取，请稍后重试。',
);

/// 把任意错误转成可呈现的文字（未识别的错误也不能静默）。
///
/// 产品提示只讲用户能做的事，不打印异常类型、堆栈或实现细节。
String journalErrorMessage(Object? error) {
  if (error is JournalFailure) return error.message;
  if (error == null) return '';
  return '日志操作失败，请稍后重试。';
}
