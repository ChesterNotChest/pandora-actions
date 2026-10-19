/// 日志页的版面比例与列表参数。
///
/// 只放**本页自己的版面决策**：颜色、字号、圆角、笔宽与日期格式一律取
/// `core/theme` 的语义角色，不在这里复制第二套视觉常量。
class JournalLayout {
  const JournalLayout._();

  /// v3 已确认版式中，正文编辑卡占可用内容高度的比例。
  ///
  /// 引用任务在卡片外以可换行 Tag 呈现，所以卡片本身约 60%；加上引用区后，
  /// 整块“正文 + 引用”编辑空间仍在七成上下。卡片有独立正文滚动区，操作永远
  /// 固定在卡片底部，长引用不会挤掉正文和保存动作。
  static const double bodyCardViewportFraction = 0.60;

  /// 小屏 / 软键盘 / 系统字号放大时的编辑卡下限。
  static const double minEditorExtent = 220;

  /// 布局约束不可有限取值时的兜底高度（例如无约束的测试容器）。
  static const double fallbackExtent = 640;

  /// 已引用任务内容区的**固定运行高度**。
  ///
  /// 112 = 两整行 44dp 触控槽（88）加 24dp 下一行露出，提示还可以继续滑动；
  /// 不随引用条数变化，空态也占同一高度，避免区域忽高忽低把历史入口推走。
  /// 360×800 小屏与 1.3 字号下仍能完整显示两行 Tag，不靠压缩字号换取空间。
  static const double referenceAreaHeight = 112;

  /// 兼容旧名：原“最大高度”现在就是固定运行高度。
  static const double referenceTagAreaMaxHeight = referenceAreaHeight;

  /// 单个引用 Tag 的固定布局槽高，内含至少 44dp 的移除触控区。
  ///
  /// 视觉胶囊可以比槽更矮（约 32–36dp），但点击/移除/读屏命中的外包络
  /// 不得小于该值，槽内垂直居中以缩小的视觉换取更轻的密度。
  static const double referenceTagSlotHeight = 44;

  /// 单个引用 Tag 的最大宽度；长任务名在 Tag 内单行横拖/自动滚动看全。
  static const double referenceTagMaxWidth = 200;

  /// 引用选择页顶部已选 Tag 区域的固定高度。
  static const double pickerSelectedTagMaxHeight = 110;

  /// 历史列表分页大小。
  static const int historyPageSize = 20;

  /// 引用任务候选列表分页大小。
  static const int taskCandidatePageSize = 20;
}
