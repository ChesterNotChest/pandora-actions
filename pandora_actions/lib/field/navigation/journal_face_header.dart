import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';
import 'package:pandora_actions/field/navigation/field_routes.dart';
import 'package:pandora_actions/field/navigation/journal_face.dart';
import 'package:pandora_actions/field/navigation/journal_faces_host.dart';

/// 「个人十大任务」面根页眉的**回落动作**。
///
/// 入口方向只有一条：视图页眉的「个人十大任务」（`FieldPageActions` 里按路由
/// 连栏带面切过去）。日志页眉不再提供翻转动作，避免同一入口出现在两个页面上；
/// 而个人十大任务面仍需要一条回到日志页的可见动作，它就落在这个面根的正常
/// `PageHeader` 内：
///
/// ```dart
/// header: PageHeader(actions: journalFaceHeaderActions(context)),
/// ```
///
/// 图标表示**切换后将到达的面**：十大任务面显示日志本；tooltip 与无障碍名称
/// 给出「切换到日志」。这里只构造 `HeaderAction`，不持有面状态 —— 状态仍由
/// `FieldShell` 持有，通过 [FieldJournalFaceScope] 读取；因此不会引入第二套
/// 翻转状态。
///
/// 返回空列表表示当前树上没有日志入口作用域（独立控件测试、无外壳页面），
/// 页面无需为适配测试另写分支。
///
/// [onOpenSubordinates] 给出时，日志面页眉额外出现「查看下级日志」入口
/// （`frontend--field-journal` 的「上级查看下级日志列表」）。十大任务面不显示
/// 该入口，只保留回到日志的回落动作。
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

/// 日志面页眉的**非翻转**动作：只保留「查看下级日志」。
///
/// 日志页眉不出现「切换到个人十大任务」—— 该入口只在视图页眉，以及十大任务
/// 面根页眉的回落动作里；同一入口不出现在两个页面上。下级日志入口不换面，
/// 仍留在日志页眉。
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

/// 十大任务面根的回落动作：只有「切换到日志」一个方向。
///
/// 日志面与没有作用域时返回 `null` —— 「个人十大任务」的入口只在视图页眉，
/// 日志页眉不再提供翻转动作，同一入口不会出现在两个页面上。
///
/// 有 `GoRouter` 时按路由回到 `/journal`，让地址栏与呈现的面保持一致；
/// 独立控件测试（没有路由器）退化为只改面，不引入第二条导航路径。
HeaderAction? journalFaceHeaderAction(BuildContext context) {
  final FieldJournalFaceScope? scope = FieldJournalFaceScope.maybeOf(context);
  if (scope == null || scope.face == JournalFace.journal) {
    return null;
  }
  final GoRouter? router = GoRouter.maybeOf(context);
  final String label = JournalFaceTooltip.forFace(scope.face);
  return HeaderAction(
    glyph: journalFaceTargetGlyph(scope.face),
    semanticLabel: label,
    tooltip: label,
    onPressed: () {
      if (router != null) {
        router.go(FieldRoutes.journal);
      } else {
        scope.controller.show(JournalFace.journal);
      }
    },
  );
}

/// 页眉动作图标：表达切换后将到达的面，而不是装饰当前面。
PaperGlyph journalFaceTargetGlyph(JournalFace face) =>
    face == JournalFace.journal ? PaperGlyph.tasks : PaperGlyph.journal;
