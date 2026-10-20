/// AI 分析页面向用户的全部文案。
///
/// 两条硬规则（集成审查）：
///
/// 1. 只出现固定标签与如实的状态文字，**不含**任何分析结论、建议、画像或评分
///    —— 那些只能来自报告原文；
/// 2. 只写普通用户能直接理解的话：**不出现**接口 / 适配器 / 契约 / OpenAPI /
///    Mock / 后端字段名一类实现状态。技术细节只写进代码注释、`AppFailure.cause` /
///    `developerDetail` 与 coverage。
class AiCopy {
  const AiCopy._();

  // ---- 客观数据 ----

  /// 客观数据里的任务卡片标题。
  static const String taskCardTitle = '任务';

  /// 客观数据里的日志卡片标题。
  static const String journalCardTitle = '日志';

  static const String completionRateLabel = '完成率';

  /// 分母为零时的显示文字（规格指定，不得显示 `0%`）。
  static const String noStatableTasks = '暂无可统计任务';

  /// 所选任务统计月份的月份入口提示（入口位于任务统计区域）。
  static const String monthSwitchHint = '切换任务统计月份';

  static const String monthlyDueTitle = '截止任务';

  static const String monthlyDueEmpty = '该月暂无截止任务。';

  static const String nearestDueLabel = '最近截止';

  static const String noOngoingDue = '该月暂无进行中任务的截止时间';

  static const String journalRecordedInMonthLabel = '本月已记录';

  static String journalRecordedInMonth(int days) => '$days 天';

  static const String journalNoneInMonth = '本月暂无日志记录';

  static const String journalLatestLabel = '最近记录';

  static const String journalNoneAtAll = '暂无日志记录';

  static const String journalTodayRecorded = '今天已记录日志';

  static const String journalTodayMissing = '今天尚未记录日志';

  // ---- 报告 ----

  static const String reportTitle = '分析报告';

  static String reportDate(String formattedDate) => '报告日期 $formattedDate';

  /// 当天（目标用户）没有报告时，三个板块如实呈现的内容。
  static const String noReport = '没有报告';

  /// 报告缺少某个板块内容时的如实说明。
  ///
  /// 不写后端字段名（那是契约细节，产品界面不出现）。
  static const String sectionMissingMessage = '该板块内容缺失。';

  static const String expandSection = '展开全文';

  static const String collapseSection = '收起';

  static const String generationFailedTitle = '本次生成失败';

  static const String generationInProgressTitle = '报告生成中';

  /// 已有旧报告时，说明新报告仍在生成，下方不是本次结果。
  static String generationInProgressOldReport(String formattedDate) =>
      '新报告正在生成，下方为 $formattedDate 的报告。';

  static const String generationInProgressNoReport = 'AI 报告正在生成，稍后刷新即可查看。';

  /// 生成中时三个板块的占位说明（不能用「没有报告」顶替）。
  static const String sectionGenerating = '报告生成中，稍后刷新查看。';

  static const String generationNoContentTitle = '本次分析没有可展示内容';
  static const String generationNoContentMessage =
      '本次分析没有生成可展示的内容；稍后刷新可查看是否有新结果。';
  static const String sectionNoContent = '本次分析没有可展示内容。';

  /// 生成失败时，说明下方内容属于哪一次成功生成。
  static String generationFailedOldReport(String formattedDate) =>
      '下方报告为 $formattedDate 生成，不是本次生成的结果。';

  /// 生成失败且没有任何可读报告时的说明。
  static const String generationFailedNoReport = '本次生成失败，当前没有可读取的报告。';

  /// 仅当服务端派生资格允许时出现的失败生成重试入口。
  static const String generationRetryLabel = '重试';

  /// 重试动作本身未成功时的提示标题。
  static const String generationRetryFailedTitle = '重试未成功';

  /// 重试超时的普通说明。
  static const String retryTimeoutMessage = '重试超时，请稍后再试。';

  /// 重试出现未归类失败时的普通说明。
  static const String retryFailedFallbackMessage = '重试未成功，请稍后再试。';

  // ---- 读取状态 ----

  static const String loadingLabel = '正在读取 AI 分析数据';

  static const String loadFailedTitle = '读取失败';

  /// 读取失败的兜底说明（普通用户可理解；未预期异常也复用它）。
  static const String loadFailedFallbackMessage = '数据加载失败，请重试。';

  /// 后端暂不可用时的统一说明。
  ///
  /// 未连接实现也用它：接口 / 适配器 / 契约状态属于技术细节，
  /// 只写进 `developerDetail`，不进用户可见文案。
  static const String serviceUnavailableMessage = '服务暂时不可用，请稍后重试。';

  /// 读取超时的说明。
  static const String readTimeoutMessage = '读取超时，请稍后重试。';

  /// 本轮读取被取消（页面离开或已被新一轮接管）的说明。
  static const String readCancelledMessage = '读取已取消。';

  static const String retryLabel = '重新读取';

  static const String deniedTitle = '没有访问权限';

  static const String deniedMessage = '当前账号没有查看该用户 AI 分析内容的权限。';
}
