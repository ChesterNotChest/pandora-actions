import 'field_branch.dart';

/// 员工端全部路由字符串的**唯一权威**。
///
/// 其它 owner 的页面一律引用这里的常量，不各自手写路径字面量：
/// 路径写错时表现为「点了没反应 / 落到 404」，很难在评审中发现。
///
/// 约定（见 `.cache/frontend-implementation/AGENT-INSTRUCTIONS.md` 第 10 条与
/// `openspec/specs/frontend--field-navigation/spec.md`）：
///
/// * 底部顶层入口**恰好五个**：主页、视图、日志、AI 分析、我的。
/// * 个人十大任务归**视图栏**：`/calendar/personal-top-tasks`。它不是第六个
///   入口，任务选择列表仍是**页内**子流程，没有独立路由。
/// * 日志只有日志页与历史子路由，不再承载个人十大任务面。
/// * 日志历史与只读全文是日志的**子路由**，不占底部导航位。
/// * 「我的」的修改信息 / 修改密码是同一页面的**页内分区**路由
///   （`/profile/edit`、`/profile/password`），同样不是新入口。
/// * 应用内路径不重复书写部署前缀；管理端前缀由管理端自己处理，员工端不涉及。
class FieldRoutes {
  const FieldRoutes._();

  /// 共用登录页。实现归 `frontend--client-entrypoints`，
  /// 本规格把它登记进来，供未登录跳转与深链回退使用；不在此实现登录逻辑。
  static const String login = '/login';

  /// 主页（底部入口 1）。
  static const String home = '/';
  static const String notifications = '/notifications';
  static const String notificationDetail = '/notifications/:notificationId';

  /// 视图页（底部入口 2）—— 月/周/日三级视图归 `frontend--field-calendar`。
  static const String calendar = '/calendar';
  static const String taskOverview = '/calendar/tasks';

  /// 个人十大任务，归**视图栏**，由视图页眉进入。
  ///
  /// 它是视图栏内的子路由，不是第六个顶层入口；任务选择列表仍是该页的
  /// **页内**子流程。返回动作与系统返回都落回 [calendar]。
  static const String calendarPersonalTopTasks = '/calendar/personal-top-tasks';

  /// 旧日志栏深链。保留为兼容入口，路由层把它重定向到
  /// [calendarPersonalTopTasks]；新代码不得再用它作为目标位置。
  static const String legacyJournalPersonalTopTasks =
      '/journal/personal-top-tasks';

  /// 个人十大任务新路径的历史别名，保留给既有调用方。
  ///
  /// 语义已改为视图栏；新代码请优先使用 [calendarPersonalTopTasks]。
  static const String journalPersonalTopTasks = calendarPersonalTopTasks;

  /// 首页待审核入口复用既有总表，并预选待审核状态。
  ///
  /// 仍由 [taskOverview] 同一个页面/路由提供，查询参数只作为初始筛选；
  /// 不新增审核队列或独立列表页。审核人需要看到下级创建的任务，因此入口
  /// 显式带 `scope=visible`（全部可见），不受默认「我的任务」口径收窄。
  static const String taskOverviewPendingReview =
      '$taskOverview?status=PENDING_REVIEW&status=TO_BE_CLOSED&scope=visible';

  /// 日志页（底部入口 3）—— 当天编辑归 `frontend--field-journal`。
  static const String journal = '/journal';

  /// 日志历史列表子视图（日期倒序、分页）。不预取：只有用户进入才读取。
  static const String journalHistory = '/journal/history';

  /// 下级日志列表子视图（上级查看下级、不含本人）。与历史列表同栏、同为子路由。
  static const String journalSubordinates = '/journal/subordinates';

  /// 日志只读全文子路由。历史列表与首页日志摘要共用它。
  static const String journalHistoryDetail = '/journal/history/:id';

  /// AI 分析页（底部入口 4）。
  static const String ai = '/ai';

  /// 我的页（底部入口 5）。
  static const String profile = '/profile';
  static const String customers = '/customers';
  static const String customerDetail = '/customers/:customerId';

  static String customerDetailPath(int id) => '/customers/$id';

  /// 我的页的页内分区：修改个人信息。**不是**新的顶层入口。
  static const String profileEdit = '/profile/edit';

  /// 我的页的页内分区：修改本人密码。
  static const String profilePassword = '/profile/password';

  /// 目标员工日历覆盖层（`/people/:personId/calendar`）。
  ///
  /// 不是第六个底部入口：它是根 Navigator 上的 overlay；从人员查找进入，
  /// 返回后仍回到原查找层级。深链没有姓名摘要时页眉使用中性「员工视图」。
  static const String personCalendar = '/people/:personId/calendar';

  /// 任务完整详情，归 `frontend--field-task-detail`。不是顶层页。
  static const String taskDetail = '/task/:id';

  /// 新建任务。必须排在参数路由之前注册，避免被 `:id` 吞掉。
  static const String taskCreate = '/task/new';

  /// 目标员工日历的具体路径。
  static String personCalendarPath(String personId) =>
      '/people/${Uri.encodeComponent(personId)}/calendar';

  /// 任务详情的具体路径，供主页、个人十大任务面等处的标题点击使用。
  static String taskDetailPath(String taskId) => '/task/$taskId';

  /// 日志只读全文的具体路径，供历史列表与首页摘要点击使用。
  static String journalDetailPath(String journalId) =>
      '/journal/history/$journalId';

  /// 五个「栏根」：底部导航每一项自身对应的页面。
  static const List<String> topLevel = <String>[
    home,
    calendar,
    journal,
    ai,
    profile,
  ];

  /// 外壳需要保活的全部栏根。
  ///
  /// 个人十大任务位于视图栏的 Navigator 栈内，不是栏根；它随视图栏一起
  /// 保活（见 `FieldCalendarBranchHost`）。
  static const List<String> shellRoots = <String>[
    home,
    calendar,
    journal,
    ai,
    profile,
  ];

  /// 该位置是否是日志入口自身的页面根。
  ///
  /// 个人十大任务已迁到视图栏，不再是日志面根。
  static bool isJournalFaceRoot(String location) => location == journal;

  /// 由路径前缀判断它属于哪个栏。
  ///
  /// 注意顺序：主页是 `/`，若先做前缀匹配会把所有路径都判成主页；
  /// 它必须是精确匹配。
  ///
  /// 任务详情 `/task/:id` 不属于任何栏：它盖在**来源栏**之上，
  /// 由 `FieldShell` 记住来源栏并据此返回，不在此处臆测。
  static FieldBranch? branchOf(String location) {
    if (location == home) return FieldBranch.home;
    // 旧日志深链在路由层会重定向到视图栏；位置判断也按重定向后的归属处理。
    if (location == legacyJournalPersonalTopTasks) return FieldBranch.calendar;
    if (_isUnder(location, calendar)) return FieldBranch.calendar;
    if (_isUnder(location, journal)) return FieldBranch.journal;
    if (_isUnder(location, ai)) return FieldBranch.ai;
    if (_isUnder(location, profile)) return FieldBranch.profile;
    return null;
  }

  /// [location] 是否等于 [root] 或位于其下。
  ///
  /// 用 `/` 边界而不是裸 `startsWith`：否则 `/journal` 会误吞 `/journalX`。
  static bool _isUnder(String location, String root) =>
      location == root || location.startsWith('$root/');
}
