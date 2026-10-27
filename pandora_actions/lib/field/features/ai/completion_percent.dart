/// AI 分析与目标员工页共用的整数完成率规则。
///
/// 分子/分母必须已经按同一业务口径（截止月、已关闭、进行中+已关闭）统计。
/// 分母为 0（无可执行任务）时返回 `null`，页面显示“暂无可统计任务”，
/// 绝不显示 0%。非零分母使用四舍五入到整数：1/3=33、2/3=67。
int? completionPercent(int completed, int executable) {
  if (executable <= 0) return null;
  final int safeCompleted = completed < 0
      ? 0
      : completed > executable
      ? executable
      : completed;
  return ((safeCompleted * 100) / executable).round();
}
