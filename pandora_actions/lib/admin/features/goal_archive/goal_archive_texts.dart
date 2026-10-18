import 'goal_archive_repository.dart';

/// 归档目标页的界面文字（唯一来源，便于测试引用同一份文案）。
///
/// 文字只描述真实状态：未连接就说未连接，失败就说失败，
/// 不使用「已加载完成」一类与事实不符的结论。
class GoalArchiveTexts {
  const GoalArchiveTexts._();

  /// 页眉上下文：本页正在阅读的对象集合（不是栏目名/页面类型标题）。
  static const String pageContext = '已归档目标';

  /// 只读标记：本页不提供编辑、删除或恢复。
  static const String readOnlyBadge = '只读';

  static const String emptyTitle = '暂无已归档目标';
  static const String emptyMessage = '目标被归档后会出现在这里；本页不展示进行中的目标，也不填充占位数据。';

  static const String errorTitle = '读取失败';
  static const String deniedTitle = '没有目标查看权限';
  static const String deniedMessage =
      '归档查询按目标的查看准则判定，与增改权限无关；本次请求被拒绝，未返回任何归档目标。';
  static const String admissionDeniedTitle = '没有管理端访问资格';
  static const String admissionDeniedMessage =
      '管理端准入未通过；准入与目标查看是两项独立判定。请以管理员、创始人、部门老总或团队长的身份登录后重试。';
  static const String unauthenticatedTitle = '登录状态已失效';
  static const String unauthenticatedMessage = '请重新登录管理端后再读取归档目标。';

  /// 列表页脚。
  static const String loadMoreFailedLabel = '加载失败';
  static const String loadingMoreLabel = '正在加载';
  static const String endLabel = '没有更多了';

  /// 有旧内容时的刷新进行中提示（不遮挡旧内容）。
  static const String refreshingLabel = '正在重新读取…';

  /// 数据区的重新读取入口（管理端鼠标键盘语境；页眉不放刷新按钮）。
  static const String refreshLabel = '重新读取';

  static const String columnText = '目标原文';
  static const String columnCreator = '创建者';
  static const String columnEditedAt = '最近编辑';

  static const String creatorPrefix = '创建者：';
  static const String editedAtPrefix = '最近编辑：';

  /// 已加载条数摘要。
  static String countSummary({int? total, required int loaded}) {
    if (total == null) return '已加载 $loaded 条';
    return '共 $total 条 · 已加载 $loaded 条';
  }

  /// 整页失败时的说明。
  ///
  /// 初次查询与刷新失败同样适用：本页失败时**不展示**上一次归档结果，
  /// 因此这里不给「上次结果仍可读」一类提示（见 controller 的 `_applyFirstPageFailure`）。
  static String failureMessage(GoalArchiveFailure? failure) {
    if (failure == null) return '未取得归档目标。';
    return failure.description;
  }

  /// 按失败分类给出拒绝态的标题（权限 / 准入 / 未认证互不混同）。
  static String deniedTitleOf(GoalArchiveFailureKind kind) {
    return switch (kind) {
      GoalArchiveFailureKind.goalViewDenied => deniedTitle,
      GoalArchiveFailureKind.adminAdmissionDenied => admissionDeniedTitle,
      GoalArchiveFailureKind.unauthenticated => unauthenticatedTitle,
      _ => deniedTitle,
    };
  }

  /// 按失败分类给出拒绝态的说明。
  static String deniedMessageOf(GoalArchiveFailure failure) {
    return switch (failure.kind) {
      GoalArchiveFailureKind.goalViewDenied => deniedMessage,
      GoalArchiveFailureKind.adminAdmissionDenied => admissionDeniedMessage,
      GoalArchiveFailureKind.unauthenticated => unauthenticatedMessage,
      _ => failure.description,
    };
  }
}
