import 'package:flutter/foundation.dart';

import 'journal_draft.dart';
import 'journal_entry.dart';
import 'journal_failure.dart';
import 'journal_page.dart';
import 'journal_subordinate.dart';
import 'journal_task_ref.dart';

/// 日志的应用层数据端口（页面自有视图数据，**不是** API DTO，不序列化）。
///
/// 生产入口已接入真实适配器，本端口隔离页面与「服务端派生契约 + 生成客户端」。
/// 未注入来源时使用 [UnavailableJournalRepository] 显式失败。
///
/// 实现方（后续适配器）必须遵守：
/// * 每人每天至多一条：`saveTodayJournal` 对当天已有记录做**更新**，不新建第二条；
/// * 历史补写的创建使用日期入口，已有历史日志通过 [JournalRewriteRepository] 按标识提交；
/// * 业务日期以东八区服务端判据为准，客户端日期不作为写入判据；
/// * 原文保存成功后报告生成失败，必须通过 [JournalSaveResult.reportState] 返回，
///   不得抛异常，也不得把保存结果改成失败；原文保存失败才抛 [JournalFailure]。
abstract interface class JournalRepository {
  /// 读取当前东八区业务日、本人的当天日志。
  ///
  /// 当天还没有日志时返回 `null`（这是真实的「今天未写」，不是错误，也不伪造记录）。
  Future<JournalEntry?> loadTodayJournal();

  /// 按标识读取一条日志全文（历史与当天共用；只读）。
  ///
  /// 不存在时抛 [JournalFailureKind.notFound]；无查看权限时抛
  /// [JournalFailureKind.permissionDenied]。
  Future<JournalEntry> loadJournal(String journalId);

  /// 本人历史日志摘要：按业务日期倒序、分页。
  ///
  /// [offset]/[limit] 为分页位置与页大小；`hasMore` 必须由后端显式给出。
  Future<JournalPage<JournalSummary>> listJournalHistory({
    required int offset,
    required int limit,
  });

  /// 下级日志：可见范围内排除本人，按业务日期倒序、分页。
  ///
  /// 范围由服务端按日志查看准则（自己及下属）判定，客户端**不**自行推断下属，
  /// 也不把本人日志补进结果。日期缺省为最近十个业务日。
  Future<JournalPage<SubordinateJournalSummary>> listSubordinateJournals({
    required int offset,
    required int limit,
    String? creatorKeyword,
    DateTime? start,
    DateTime? end,
  });

  /// 保存当天日志：今天没有则新建、已有则更新同一条。
  ///
  /// [initialTagIds] 只在本次确为创建时由页面传入；更新时必须省略，服务端
  /// 对已存在日志收到非空初始标签返回冲突。非当前业务日期的写入必须被服务端
  /// 拒绝，实现方映射为 [JournalFailureKind.dayChanged]。
  Future<JournalSaveResult> saveTodayJournal(
    JournalDraft draft, {
    List<int>? initialTagIds,
  });

  /// 可引用的本人任务：本人有效关联且可查看（分页）。
  ///
  /// 依赖 `backend--task-user` 的关联事实与 `backend--task` 的查看权限；
  /// 本页不新增权限规则，也不把创建者身份当作关联资格。
  Future<JournalPage<JournalTaskRef>> listReferenceableTasks({
    required int offset,
    required int limit,
  });
}

/// 保存当天日志的结果。
///
/// 原文保存结果与报告生成结果是**两个独立事实**：报告失败时 [entry] 仍然有效，
/// 页面分别反馈，不回滚、不重发。
@immutable
class JournalSaveResult {
  const JournalSaveResult({
    required this.entry,
    this.reportState = JournalReportState.notRequested,
    this.reportMessage,
  });

  /// 保存后的日志（当天同一条，id 不变）。
  final JournalEntry entry;

  /// AI 报告生成状态。
  final JournalReportState reportState;

  /// 报告失败说明。
  final String? reportMessage;

  /// 原文已保存但报告生成失败。
  bool get reportFailed => reportState == JournalReportState.failed;

  /// 原文已保存，报告后台任务已受理、仍在生成。
  bool get reportGenerating => reportState == JournalReportState.generating;
}

/// 未连接真实数据适配器时的默认实现：**每个方法都显式失败**。
///
/// 存在的意义是把「后端还没接」如实暴露成失败态，而不是让页面显示空列表、
/// 空日志或保存成功。任何生产回退到演示数据的行为都必须改这里，因此这里
/// 除了失败没有任何其它分支。
class UnavailableJournalRepository implements JournalRepository {
  const UnavailableJournalRepository();

  @override
  Future<JournalEntry?> loadTodayJournal() =>
      Future<JournalEntry?>.error(journalBackendUnavailable);

  @override
  Future<JournalEntry> loadJournal(String journalId) =>
      Future<JournalEntry>.error(journalBackendUnavailable);

  @override
  Future<JournalPage<JournalSummary>> listJournalHistory({
    required int offset,
    required int limit,
  }) => Future<JournalPage<JournalSummary>>.error(journalBackendUnavailable);

  @override
  Future<JournalPage<SubordinateJournalSummary>> listSubordinateJournals({
    required int offset,
    required int limit,
    String? creatorKeyword,
    DateTime? start,
    DateTime? end,
  }) => Future<JournalPage<SubordinateJournalSummary>>.error(
    journalBackendUnavailable,
  );

  @override
  Future<JournalSaveResult> saveTodayJournal(
    JournalDraft draft, {
    List<int>? initialTagIds,
  }) => Future<JournalSaveResult>.error(journalBackendUnavailable);

  @override
  Future<JournalPage<JournalTaskRef>> listReferenceableTasks({
    required int offset,
    required int limit,
  }) => Future<JournalPage<JournalTaskRef>>.error(journalBackendUnavailable);
}

/// 按标识修改已有日志；日期与归属由服务端复核。
abstract interface class JournalRewriteRepository {
  Future<JournalSaveResult> rewriteJournal(String id, JournalDraft draft);
}

/// 按指定业务日期读取；历史日期的保存只用于首次补写创建。
abstract interface class JournalDateRepository {
  Future<JournalEntry?> loadJournalForDate(DateTime date);
  Future<JournalSaveResult> saveJournalForDate(
    DateTime date,
    JournalDraft draft, {
    List<int>? initialTagIds,
  });
}

/// 本人日志月历的集合读取；只返回已保存的日志摘要。
abstract interface class JournalMonthRepository {
  Future<List<JournalSummary>> loadJournalMonth(DateTime month);
}

/// 目标人员日志月历读取；`creatorId` 必须是服务端授权的目标人员。
///
/// 实现方不得回退读取本人日志。权限拒绝原样传递，由页面做整页无权限处理。
abstract interface class JournalMonthForPersonRepository {
  Future<List<JournalSummary>> loadJournalMonthForPerson(
    DateTime month,
    String creatorId,
  );
}

/// A notification source must discard cached private content on denial.
abstract interface class NotificationBoundJournalRepository
    implements JournalRepository {}
