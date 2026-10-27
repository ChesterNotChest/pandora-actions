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
  static const String resultFilterLabel = '结果';
  static const String pageSizeLabel = '每页条数';
  static const String allActions = '全部动作';
  static const String allTargets = '全部目标';
  static const String applyLabel = '应用筛选';
  static const String resetLabel = '重置';

  static const String timeColumn = '时刻';
  static const String actorColumn = '操作者';
  static const String actionColumn = '动作';
  static const String resultColumn = '结果';
  static const String targetColumn = '目标';
  static const String detailToggle = '详情';
  static const String detailCollapse = '收起';

  static const String successLabel = '成功';
  static const String failureLabel = '失败';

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

  static const String detailTitle = '操作详情';
  static const String detailActor = '操作者';
  static const String detailAction = '动作';
  static const String detailTarget = '目标';
  static const String detailRelated = '关联';
  static const String detailBusinessTime = '业务时间';
  static const String detailUtcTime = 'UTC 毫秒';
  static const String detailResult = '结果';
  static const String detailErrorCode = '失败码';
  static const String detailErrorReason = '失败原因';
  static const String detailFieldsTitle = '结构化详情';
  static const String detailNoFields = '暂无详情';
  static const String detailsTruncatedNotice = '部分详情已截断';
  static const String detailTruncatedSuffix = '（已截断）';
  static const String copyLabel = '复制记录';
  static const String copiedMessage = '已复制';
  static const String copyFailedMessage = '复制失败，请重试';

  static const String statsTitle = '最近 52 周操作结果';
  static const String statsLoading = '正在读取最近 52 周统计';
  static const String statsErrorTitle = '统计读取失败';
  static const String statsRetryLabel = '重新读取统计';
  static const String statsSummaryTitle = '最近 52 周';
  static const String statsTotalLabel = '总操作';
  static const String statsSuccessLabel = '成功';
  static const String statsFailureLabel = '失败';
  static const String legendNone = '无操作';
  static const String legendSuccess = '成功';
  static const String legendFailure = '失败';
  static const String legendMixed = '好坏参半';

  static String countSummary({required int total}) => '当前筛选共 $total 条';

  static String pageLabel(int page) => '第 ${page + 1} 页';

  static String detailFieldLabel(String key) => switch (key) {
    'changedFields' => '修改字段',
    'username' => '登录名',
    'credentialReset' => '凭据已重置',
    'name' => '名称',
    'status' => '状态',
    'memberRole' => '成员角色',
    'title' => '标题',
    'sectionKeys' => '配置分区',
    'itemCount' => '条目数',
    'dueDate' => '截止日期',
    'assigneeCount' => '关联人数',
    'addedCount' => '新增人数',
    'removedCount' => '移除人数',
    'businessDate' => '业务日期',
    'contentSummary' => '内容摘要',
    'referenceCount' => '引用数',
    'initialTagCount' => '初始标签数',
    'color' => '颜色',
    'tagName' => '标签名',
    'commentId' => '评论 id',
    'taskCount' => '任务数',
    'changedOrder' => '顺序变化',
    _ => key,
  };

  static String wallCellText({
    required String date,
    required int success,
    required int failed,
    required int total,
    required String status,
  }) => '业务日期 $date；成功 $success；失败 $failed；总数 $total；状态：$status';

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
