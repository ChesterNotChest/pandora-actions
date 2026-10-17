/// AI 分析页面向用户的全部文案。
///
/// 两条硬规则（集成审查）：
///
/// 1. 只出现固定标签、口径说明与如实的状态文字，**不含**任何分析结论、
///    建议、画像或评分 —— 那些只能来自报告原文；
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

  static const String completionRateLabel = '本月完成率';

  /// 分母为零时的显示文字（规格指定，不得显示 `0%`）。
  static const String noStatableTasks = '暂无可统计任务';

  /// 完成率口径说明 —— 与 `backend--task` 一致，用户可据此核对数字。
  static String completionRateCaption(String monthLabel) =>
      '按当前自然月（$monthLabel）东八区截止日期归属；'
      '分子为已关闭，分母为进行中 + 已关闭；待审核与已驳回不计入。';

  static const String monthlyDueTitle = '本月截止任务';

  static const String monthlyDueEmpty = '本月暂无截止任务。';

  static const String nearestDueLabel = '最近截止';

  static const String noOngoingDue = '暂无进行中任务的截止时间';

  static const String journalRecordedInMonthLabel = '本月已记录';

  static String journalRecordedInMonth(int days) => '$days 天';

  static const String journalNoneInMonth = '本月暂无日志记录';

  static const String journalLatestLabel = '最近记录';

  static const String journalNoneAtAll = '暂无日志记录';

  static const String journalTodayRecorded = '今天已记录日志';

  static const String journalTodayMissing = '今天尚未记录日志';

  static const String objectiveSourceCaption = '以上数据由系统中的任务与日志记录计算得出，无需另行录入。';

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

  /// 生成失败时，说明下方内容属于哪一次成功生成。
  static String generationFailedOldReport(String formattedDate) =>
      '下方报告为 $formattedDate 生成，不是本次生成的结果。';

  /// 生成失败且没有任何可读报告时的说明。
  static const String generationFailedNoReport = '本次生成失败，当前没有可读取的报告。';

  /// 生成失败仅作如实呈现：Q-79 已暂缓手动生成与失败重生。
  static const String generationRetryNotOffered = '报告由系统自动生成，无需手动触发。';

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
