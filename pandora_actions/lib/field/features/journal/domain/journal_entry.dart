import 'package:flutter/foundation.dart';

import 'journal_day.dart';
import 'journal_draft.dart';
import 'journal_task_ref.dart';

/// 日志的 AI 报告状态。
///
/// `backend--journal`：原文保存独立于报告生成；报告失败是**独立结果**，
/// 不回滚原文，也不把保存结果改成失败。页面据此分别反馈。
enum JournalReportState {
  /// 尚未请求生成。
  notRequested,

  /// 生成中。
  generating,

  /// 已生成。
  ready,

  /// 生成失败（原文仍在）。
  failed,
}

/// 一条个人日志的页面视图。
///
/// 不是 API DTO，不序列化：真实适配器负责把服务端响应映射成这里的视图数据。
@immutable
class JournalEntry {
  const JournalEntry({
    required this.id,
    required this.businessDate,
    required this.workedText,
    required this.planText,
    this.references = const <JournalTaskRef>[],
    this.reportState = JournalReportState.notRequested,
    this.reportMessage,
  });

  /// 日志标识（改写当天日志时保持不变，不产生第二条）。
  final String id;

  /// 业务日期（东八区，日粒度）。
  final DateTime businessDate;

  /// 当天工作原文。
  final String workedText;

  /// 后续计划原文。
  final String planText;

  /// 手动引用的任务。
  final List<JournalTaskRef> references;

  /// AI 报告状态。
  final JournalReportState reportState;

  /// 报告失败的说明（仅 [JournalReportState.failed] 时有意义）。
  final String? reportMessage;

  /// 报告是否生成失败（原文已保存，可在历史中只读查看）。
  bool get hasReportFailure => reportState == JournalReportState.failed;

  /// 是否属于某个业务日。
  bool isSameBusinessDate(DateTime day) =>
      JournalBusinessDay.isSameDay(businessDate, day);

  /// 转成编辑草稿（当天编辑区读取已有日志时使用）。
  JournalDraft toDraft() => JournalDraft(
    workedText: workedText,
    planText: planText,
    references: references,
  );

  @override
  String toString() =>
      'JournalEntry($id, ${businessDate.year}-'
      '${businessDate.month}-${businessDate.day})';
}

/// 历史列表条目（摘要，不含完整原文）。
///
/// `preview` 由服务端摘要投影给出；没有就不显示，不由页面推测或编造内容。
@immutable
class JournalSummary {
  const JournalSummary({
    required this.id,
    required this.businessDate,
    this.preview,
  });

  /// 日志标识，用于打开只读全文。
  final String id;

  /// 业务日期（东八区，日粒度）——列表按它倒序。
  final DateTime businessDate;

  /// 摘要文字（可为空）。
  final String? preview;

  @override
  String toString() => 'JournalSummary($id)';
}
