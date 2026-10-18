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
  /// 低于此值时不再按比例压缩（否则输入区会缩到无法使用），改为整页纵向滚动。
  static const double minEditorExtent = 220;

  /// 布局约束不可有限取值时的兜底高度（例如无约束的测试容器）。
  static const double fallbackExtent = 640;

  /// 已引用任务堆叠区的最大高度；超出部分可纵向拖动查看。
  static const double referenceStackMaxHeight = 156;

  /// 历史列表分页大小。
  static const int historyPageSize = 20;

  /// 引用任务候选列表分页大小。
  static const int taskCandidatePageSize = 20;
}
