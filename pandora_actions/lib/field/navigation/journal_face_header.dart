import 'package:flutter/widgets.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';
import 'package:pandora_actions/field/navigation/journal_face.dart';
import 'package:pandora_actions/field/navigation/journal_faces_host.dart';

/// 日志入口两个面共用的**页眉切换动作**。
///
/// 规格 `frontend--field-navigation` 要求切换控件固定在正常页眉区域内，
/// 不再用右下角悬浮按钮覆盖正文。两个面根页面的 `PageHeader.actions` 都从这里
/// 取同一份动作，保证图标、文案与切换语义不会在两面之间漂移：
///
/// ```dart
/// header: PageHeader(actions: journalFaceHeaderActions(context)),
/// ```
///
/// 图标表示**切换后将到达的面**：日志面显示任务清单，十大任务面显示日志本；
/// tooltip 与无障碍名称同时给出「切换到个人十大任务」/「切换到日志」。
/// 这里只构造 `HeaderAction`，不持有面状态 —— 状态仍由 `FieldShell` 持有，
/// 通过 [FieldJournalFaceScope] 读取；因此不会引入第二套翻转状态，也不改变
/// [JournalFacesHost] 的 `IndexedStack` 保活、懒加载与草稿保留。
///
/// 返回空列表表示当前树上没有日志入口作用域（独立控件测试、无外壳页面），
/// 页面无需为适配测试另写分支。
///
/// [onOpenSubordinates] 给出时，日志面页眉额外出现「查看下级日志」入口
/// （`frontend--field-journal` 的「上级查看下级日志列表」）。标题切换动作仍是
/// 列表末位，保持固定切换位置不变；十大任务面不显示该入口。
List<HeaderAction> journalFaceHeaderActions(
  BuildContext context, {
  VoidCallback? onOpenSubordinates,
}) {
  final HeaderAction? action = journalFaceHeaderAction(context);
  final HeaderAction? subordinates = journalSubordinatesHeaderAction(
    context,
    onOpenSubordinates,
  );
  return <HeaderAction>[?subordinates, ?action];
}

/// 页眉「查看下级日志」动作；没有回调或不在日志面时返回 `null`。
///
/// 只表达入口，不判断当前用户是否有下属：范围由服务端按日志查看准则判定，
/// 客户端拿不到权限矩阵，也不应凭职位名推断。
HeaderAction? journalSubordinatesHeaderAction(
  BuildContext context,
  VoidCallback? onPressed,
) {
  if (onPressed == null) {
    return null;
  }
  final FieldJournalFaceScope? scope = FieldJournalFaceScope.maybeOf(context);
  if (scope != null && scope.face != JournalFace.journal) {
    return null;
  }
  return HeaderAction(
    glyph: PaperGlyph.person,
    semanticLabel: '查看下级日志',
    tooltip: '查看下级日志',
    onPressed: onPressed,
  );
}

/// 页眉切换动作；没有 [FieldJournalFaceScope] 时返回 `null`。
///
/// 文案与 [JournalFaceController.flipTooltip] 使用同一个
/// [JournalFaceTooltip] 来源，动作与控制器不会各说一套。
HeaderAction? journalFaceHeaderAction(BuildContext context) {
  final FieldJournalFaceScope? scope = FieldJournalFaceScope.maybeOf(context);
  if (scope == null) {
    return null;
  }
  final JournalFace current = scope.face;
  final JournalFace target = current == JournalFace.journal
      ? JournalFace.personalTopTasks
      : JournalFace.journal;
  final String label = JournalFaceTooltip.forFace(current);
  return HeaderAction(
    glyph: journalFaceTargetGlyph(current),
    semanticLabel: label,
    tooltip: label,
    onPressed: () => scope.controller.show(target),
  );
}

/// 页眉动作图标：表达切换后将到达的面，而不是装饰当前面。
PaperGlyph journalFaceTargetGlyph(JournalFace face) =>
    face == JournalFace.journal ? PaperGlyph.tasks : PaperGlyph.journal;
