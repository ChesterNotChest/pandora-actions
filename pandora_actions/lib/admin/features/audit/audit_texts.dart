import 'audit_models.dart';

/// 系统日志页的界面文字（唯一来源，便于测试引用同一份文案）。
///
/// 这里只描述页面实际状态与数据字段，不解释权限矩阵、查询机制或交付细节。
class AuditTexts {
  const AuditTexts._();

  static const String pageContext = '系统日志';
  static const String filterTitle = '筛选';

  static const String startDateLabel = '开始日期';
  static const String endDateLabel = '结束日期';
  static const String actorLabel = '操作者姓名';
  static const String actorHint = '输入姓名关键词';
  static const String actionLabel = '动作';
  static const String targetTypeLabel = '目标类型';
  static const String allActions = '全部动作';
  static const String allTargets = '全部目标';
  static const String applyLabel = '应用筛选';
  static const String resetLabel = '重置';

  static const String timeColumn = '时刻';
  static const String actorColumn = '操作者';
  static const String actionColumn = '动作';
  static const String targetColumn = '目标';

  static const String targetPrefix = '目标：';
  static const String relatedPrefix = '关联：';

  static const String loadingLabel = '正在读取系统日志';
  static const String emptyTitle = '没有符合条件的系统日志';
  static const String emptyMessage = '可以调整日期或其他筛选条件后再试。';
  static const String errorTitle = '读取失败';
  static const String deniedTitle = '没有查看权限';
  static const String deniedMessage = '当前账号没有查看系统日志的权限。';
  static const String admissionDeniedTitle = '无法使用管理端';
  static const String admissionDeniedMessage = '当前账号暂时无法使用管理端，请重新登录或联系管理员。';
  static const String unauthenticatedTitle = '登录状态已失效';
  static const String unauthenticatedMessage = '请重新登录管理端后再查看系统日志。';
  static const String returnHomeLabel = '返回首页';
  static const String retryLabel = '重新读取';

  static const String previousPageLabel = '上一页';
  static const String nextPageLabel = '下一页';
  static const String lastPageLabel = '已到最后一页';

  static String countSummary({required int total}) => '共 $total 条';

  static String deniedTitleOf(AuditFailureKind kind) => switch (kind) {
    AuditFailureKind.admissionDenied => admissionDeniedTitle,
    AuditFailureKind.unauthenticated => unauthenticatedTitle,
    _ => deniedTitle,
  };

  static String deniedMessageOf(AuditFailureKind kind) => switch (kind) {
    AuditFailureKind.admissionDenied => admissionDeniedMessage,
    AuditFailureKind.unauthenticated => unauthenticatedMessage,
    _ => deniedMessage,
  };
}
