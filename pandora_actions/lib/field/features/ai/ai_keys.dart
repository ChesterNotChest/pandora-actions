import 'package:flutter/widgets.dart';
import 'package:pandora_actions/core/ui/task_status.dart';

import 'ai_analysis_models.dart';

/// 页面内用于测试与集成断言的稳定 Key。
///
/// 放在这里的理由：`paper_ui` 的公共控件可能用 `CustomPainter` 绘制文字
/// （例如 [OverflowText] 的自动滚动），测试不能假定报告文本一定以 `Text`
/// widget 出现在树上。因此把「哪一段原文交给了哪个区域」用 Key 固定下来，
/// 让行为断言落在页面自身的选择与状态上，而不是公共控件的内部实现。
class AiKeys {
  const AiKeys._();

  static const Key objectiveTaskCard = Key('ai-objective-task');
  static const Key objectiveJournalCard = Key('ai-objective-journal');
  static const Key completionRateValue = Key('ai-completion-rate-value');

  /// 任务统计区域的月份切换入口（打开年月选择控件）。
  static const Key monthSwitch = Key('ai-month-switch');
  static const Key reportArea = Key('ai-report-area');
  static const Key generationFailureBanner = Key('ai-generation-failure');

  /// 最近一次生成仍在进行中的中性提示。
  static const Key generationInProgressBanner = Key(
    'ai-generation-in-progress',
  );

  /// 最近一次尝试没有可展示内容的中性提示。
  static const Key generationNoContentBanner = Key('ai-generation-no-content');

  /// 「本次生成失败」提示内的重试入口（仅服务端资格允许时出现）。
  static const Key generationRetryButton = Key('ai-generation-retry');

  /// 重试动作自身未成功的提示条。
  static const Key generationRetryFailureBanner = Key(
    'ai-generation-retry-failure',
  );
  static const Key refreshFailureBanner = Key('ai-refresh-failure');
  static const Key reportDateLine = Key('ai-report-date');

  /// 本月截止任务的状态计数文字（四种状态各一个）。
  static Key statusCount(TaskStatus status) =>
      Key('ai-status-count-${status.name}');

  /// 本月截止任务的状态计数单元（每种状态一个等宽单元）。
  static Key statusCell(TaskStatus status) =>
      Key('ai-status-cell-${status.name}');

  static Key section(AiSection section) => Key('ai-section-${section.name}');

  static Key sectionToggle(AiSection section) =>
      Key('ai-section-toggle-${section.name}');

  static Key sectionSummary(AiSection section) =>
      Key('ai-section-summary-${section.name}');

  static Key sectionFull(AiSection section) =>
      Key('ai-section-full-${section.name}');

  /// 全文列表中的一个条目区域（序号从 1 起）。
  ///
  /// 摘要与全文不会同时出现；摘要仍有 [sectionSummary] 这个稳定 key。
  static Key reportItem(AiSection section, int ordinal) =>
      Key('ai-report-item-${section.name}-$ordinal');

  static Key sectionMissing(AiSection section) =>
      Key('ai-section-missing-${section.name}');

  static Key sectionAbsent(AiSection section) =>
      Key('ai-section-absent-${section.name}');
}
