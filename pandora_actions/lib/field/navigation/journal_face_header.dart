import 'package:flutter/widgets.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';
import 'package:pandora_actions/field/navigation/journal_face.dart';
import 'package:pandora_actions/field/navigation/journal_faces_host.dart';

/// 日志面只保留页面自己的创建/人员动作；十大任务面提供返回日志动作。
/// 无外壳作用域时不显示切换按钮。
List<HeaderAction> journalFaceHeaderActions(BuildContext context) {
  final HeaderAction? action = journalFaceHeaderAction(context);
  return action == null ? const <HeaderAction>[] : <HeaderAction>[action];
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
