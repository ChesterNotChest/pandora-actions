import 'package:flutter/widgets.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';
import 'package:pandora_actions/field/navigation/journal_face.dart';
import 'package:pandora_actions/field/navigation/journal_faces_host.dart';

/// 日志面提供下级日志入口，个人十大任务面提供返回日志动作。
/// 日志面额外保留查看下级日志入口；无外壳作用域时不显示切换按钮。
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

/// 日志面的查看下级日志动作，不包含切换动作。
List<HeaderAction> journalSubordinatesHeaderActions(
  BuildContext context,
  VoidCallback? onOpenSubordinates,
) {
  final HeaderAction? subordinates = journalSubordinatesHeaderAction(
    context,
    onOpenSubordinates,
  );
  return subordinates == null
      ? const <HeaderAction>[]
      : <HeaderAction>[subordinates];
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

/// 仅任务面提供返回日志动作，只改面、不换路由，保留两面状态。
HeaderAction? journalFaceHeaderAction(BuildContext context) {
  final FieldJournalFaceScope? scope = FieldJournalFaceScope.maybeOf(context);
  if (scope == null || scope.face == JournalFace.journal) {
    return null;
  }
  final String label = JournalFaceTooltip.forFace(scope.face);
  return HeaderAction(
    glyph: journalFaceTargetGlyph(scope.face),
    semanticLabel: label,
    tooltip: label,
    onPressed: () => scope.controller.show(JournalFace.journal),
  );
}

/// 页眉动作图标：表达切换后将到达的面，而不是装饰当前面。
PaperGlyph journalFaceTargetGlyph(JournalFace face) =>
    face == JournalFace.journal ? PaperGlyph.tasks : PaperGlyph.journal;
