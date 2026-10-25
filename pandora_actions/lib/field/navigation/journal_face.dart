import 'package:flutter/widgets.dart';

/// 日志入口的两个面。
///
/// 同一个底部入口（[FieldBranch.journal]）承载两个面，由两面根页面正常页眉中的
/// 切换动作互切：日志页归 `frontend--field-journal`，个人十大任务面归
/// `frontend--field-personal-top-tasks`。本规格只约束**两面关系与切换控件**。
enum JournalFace {
  /// 日志页：本人月历 + 近三天摘要；历史入口只在保留路由/深链中。
  journal,

  /// 个人十大任务面。
  personalTopTasks,
}

/// 双面切换动作的文案（Tooltip / 无障碍名称）。
///
/// 单独成类是因为它同时被页眉动作、控制器与测试使用：文案只在这里定义一次，
/// 不会出现「控制器说一套、页眉显示另一套」。
class JournalFaceTooltip {
  const JournalFaceTooltip._();

  /// [face] 这一面上按下翻转后将到达的说明，简短且两面互不相同。
  static String forFace(JournalFace face) =>
      face == JournalFace.journal ? '切换到个人十大任务' : '切换到日志';

  /// 该文案指向的目标面名称（供无障碍与日志使用）。
  static String targetLabelFor(JournalFace face) =>
      face == JournalFace.journal ? '个人十大任务' : '日志';
}

/// 日志两面之间的翻转状态。
///
/// 由外壳持有并向下提供，**不用导航重建来实现翻转**：两面各自的草稿、
/// 滚动位置与已加载数据必须保留（`frontend--design-language`「刷新保留上下文
/// 与未保存编辑」与日志规格「从历史列表返回保留草稿」都依赖这一点）。
class JournalFaceController extends ChangeNotifier {
  JournalFaceController({JournalFace initial = JournalFace.journal})
    : _face = initial;

  JournalFace _face;

  JournalFace get value => _face;

  JournalFace get other => _face == JournalFace.journal
      ? JournalFace.personalTopTasks
      : JournalFace.journal;

  /// 页眉切换动作的文字说明：指出**切换后将到达哪个面**。
  ///
  /// 两面文案互不相同且简短；不让用户只凭一个 ↔ 图标去猜作用。
  String get flipTooltip => JournalFaceTooltip.forFace(_face);

  /// 说明切换后到达的面，用于无障碍标签与提示。
  String get otherFaceLabel => JournalFaceTooltip.targetLabelFor(_face);

  void toggle() => show(other);

  void show(JournalFace face) {
    if (_face == face) return;
    _face = face;
    notifyListeners();
  }
}
