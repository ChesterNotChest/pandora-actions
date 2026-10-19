import 'package:flutter/foundation.dart';
import 'package:pandora_actions/core/ui/task_status.dart';

import 'ai_month.dart';

/// AI 分析报告的三个板块。
///
/// 三个板块 SHALL 分别对应 `backend--ai-report` 固定的 `portrait`、
/// `recentAdvice`、`careerAdvice` 三个字段，不合并、不拆分、不另立板块；
/// [fieldName] 逐字对应该键名，页面不从别处取名、不增加第四个板块。
enum AiSection {
  /// 个人画像 —— `portrait`。
  portrait('个人画像', 'portrait'),

  /// 近期建议 —— `recentAdvice`。
  recentAdvice('近期建议', 'recentAdvice'),

  /// 职业规划建议 —— `careerAdvice`。
  careerAdvice('职业规划建议', 'careerAdvice');

  const AiSection(this.label, this.fieldName);

  /// 板块标题（页面唯一来源，测试与呈现共用）。
  final String label;

  /// 后端固定字段名，逐字一致。
  final String fieldName;
}

/// 一份 AI 分析报告 —— 页面自有的视图值类型，**不是** API DTO，不序列化。
///
/// [reportDate] 是报告归属的业务日期（服务端 `reportDate`），不是落库时间戳
/// `generatedAt`，也不是页面读取时间；跨午夜落库不改变归属日期。
@immutable
class AiReport {
  const AiReport({
    required this.reportDate,
    this.portrait,
    this.recentAdvice,
    this.careerAdvice,
  });

  final AiDay reportDate;

  /// `portrait` 原文；`null` 或仅空白表示该字段缺失。
  final String? portrait;

  /// `recentAdvice` 原文；`null` 或仅空白表示该字段缺失。
  final String? recentAdvice;

  /// `careerAdvice` 原文；`null` 或仅空白表示该字段缺失。
  final String? careerAdvice;

  /// 该板块字段的原始文本，不做任何加工。
  String? rawText(AiSection section) {
    switch (section) {
      case AiSection.portrait:
        return portrait;
      case AiSection.recentAdvice:
        return recentAdvice;
      case AiSection.careerAdvice:
        return careerAdvice;
    }
  }

  /// 该板块是否有可呈现的原文。
  ///
  /// 只有空白字符同样按缺失处理：字段取值按合同是非空字符串，
  /// 空白值说明后端未给出内容，页面如实呈现缺失而不是显示空白块。
  bool hasContent(AiSection section) {
    final String? text = rawText(section);
    return text != null && text.trim().isNotEmpty;
  }
}

/// 读取结果中的最近一次生成尝试状态。
///
/// 与服务端 `lastAttempt.outcome` 一一对应；`absent` 表示没有尝试记录。
/// [inProgress] 只表示后台任务已受理/执行中，**不等同于已生成**。
enum AiGenerationState { absent, inProgress, succeeded, failed, noContent }

/// 「本次生成失败」这一事实 —— 与「没有报告」是可区分的两种状态。
///
/// 生成主体仍是系统（日志保存后自动触发）；页面只在服务端派生资格
/// [AiAnalysisSnapshot.canRetry] 为 `true` 时，为本人当日最近一次失败提供
/// 一次主动重试，不提供任意手动生成。
@immutable
class AiGenerationFailure {
  const AiGenerationFailure({required this.message, this.code, this.failedAt});

  /// 面向用户的失败说明，不得为空串。
  final String message;

  /// `standard--backend-server-foundation` 稳定错误码（如 `AI_UPSTREAM_FAILED`）。
  final String? code;

  /// 失败发生时所归属的业务日期（若可确定）。
  final AiDay? failedAt;
}

/// 一条任务记录 —— 客观数据的原料，页面自有视图值类型，不序列化。
///
/// 只要呈现与统计所需的字段：状态、起止时间。任务的创建、审核、终止等写动作
/// 不属于本页（AI 分析页只读）。
@immutable
class AiTaskRecord {
  const AiTaskRecord({
    required this.id,
    required this.title,
    required this.status,
    this.startAt,
    this.dueAt,
  });

  final String id;
  final String title;

  /// 任务状态（`backend--task` 的四个状态，显示语义见 [TaskStatus]）。
  final TaskStatus status;

  /// 开始时间。
  final DateTime? startAt;

  /// 结束（截止）时间 —— 完成率按它归属月份。
  final DateTime? dueAt;
}

/// 一条日志记录 —— 客观数据的原料。
///
/// 报告输入是日志**原文**；本页只统计「记录情况」，不承载也不改写原文。
@immutable
class AiJournalRecord {
  const AiJournalRecord({required this.id, required this.date});

  final String id;

  /// 该条日志所属的东八自然日（每人每天一条）。
  final AiDay date;
}

/// 一次读取的结果 —— 客观数据原料与报告状态，页面自有视图值类型。
///
/// [report] 为 `null` 表示「没有报告」这一**成功的缺席状态**，
/// 与 [generationFailure]（本次生成失败）以及抛出的读取失败三者互相区分。
/// [canRetry] 是服务端派生的重试资格，只有「本人当日最近一次生成失败」才为
/// `true`；页面不得按日期、持有者或报告内容自行推断。
@immutable
class AiAnalysisSnapshot {
  const AiAnalysisSnapshot({
    this.tasks = const <AiTaskRecord>[],
    this.journals = const <AiJournalRecord>[],
    this.report,
    this.generationFailure,
    this.generationState = AiGenerationState.absent,
    this.canRetry = false,
  });

  final List<AiTaskRecord> tasks;
  final List<AiJournalRecord> journals;
  final AiReport? report;
  final AiGenerationFailure? generationFailure;

  /// 最近一次生成尝试的状态；`inProgress` 不得显示为已生成。
  final AiGenerationState generationState;

  /// 服务端派生的生成重试资格；前端只消费，不自行计算。
  final bool canRetry;

  bool get hasReport => report != null;

  bool get generationInProgress =>
      generationState == AiGenerationState.inProgress;

  bool get generationNoContent =>
      generationState == AiGenerationState.noContent;

  /// 用一次重试返回的报告状态替换报告区，保留任务与日志原料。
  ///
  /// 重试只更新报告状态；任务统计与日志记录不受本次动作影响。
  AiAnalysisSnapshot applyRetryResult(AiRetryResult result) {
    return AiAnalysisSnapshot(
      tasks: tasks,
      journals: journals,
      report: result.report,
      generationFailure: result.generationFailure,
      generationState: result.generationState,
      canRetry: result.canRetry,
    );
  }
}

/// 一次主动重试的返回结果 —— 只承载报告状态，不携带任务/日志。
///
/// 对应报告重试合同返回的读取结果：服务端按认证确定本人与今天，前端不传
/// holder、date 或请求体；[canRetry] 同样以服务端派生值为准。
@immutable
class AiRetryResult {
  const AiRetryResult({
    this.report,
    this.generationFailure,
    this.generationState = AiGenerationState.absent,
    this.canRetry = false,
  });

  final AiReport? report;
  final AiGenerationFailure? generationFailure;
  final AiGenerationState generationState;
  final bool canRetry;
}
