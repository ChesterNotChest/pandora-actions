/// 日志页的版面比例与列表参数。
///
/// 只放**本页自己的版面决策**：颜色、字号、圆角、笔宽与日期格式一律取
/// `core/theme` 的语义角色，不在这里复制第二套视觉常量。
class JournalLayout {
  const JournalLayout._();

  /// 当天编辑区占可用内容高度的比例。
  ///
  /// SPEC「当天编辑与历史阅读分区」：常规首屏编辑区约占可用内容高度（扣除安全区、
  /// 页眉与底部导航后）的 70%，首屏底部露出「历史日志 · 查看全部」入口。
  static const double editorViewportFraction = 0.70;

  /// 小屏 / 软键盘 / 系统字号放大时的编辑区下限。
  ///
  /// 编辑区只是**下限**约束：内容（两段原文、引用、提示与操作）更多时由整页
  /// 纵向滚动，不再把卡片钉死在这个高度里裁切内容。
  static const double minEditorExtent = 220;

  /// 布局约束不可有限取值时的兜底高度（例如无约束的测试容器）。
  static const double fallbackExtent = 640;

  /// 3 条及以上引用的堆叠区上限；超出部分可纵向拖动查看。
  ///
  /// 引用只有 1–2 条时不设上限，按真实行高自然展开，避免为了预留
  /// 「以后可能更多」的空白而挤压两段原文。
  static const double referenceStackMaxHeight = 112;

  /// 引用达到该条数后才给堆叠区设上限（1–2 条自然展开）。
  static const int referenceStackCapAt = 3;

  /// 历史列表分页大小。
  static const int historyPageSize = 20;

  /// 引用任务候选列表分页大小。
  static const int taskCandidatePageSize = 20;
}
