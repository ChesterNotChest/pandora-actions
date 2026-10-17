/// 员工端底部导航的五个栏。
///
/// 五个栏是需求上限：`frontend--field-navigation` 规定「存在五个入口，
/// 分别对应主页、视图、日志、AI 分析、我的」，且「不新增底部顶层入口」。
/// 日志入口的两个面共用 [journal]，故这里**只有五个值**——把面写成栏会
/// 立刻变成第六个入口。
enum FieldBranch {
  /// 主页。
  home,

  /// 视图（日历月/周/日）。页面归 `frontend--field-calendar`。
  calendar,

  /// 日志入口（含日志页与个人十大任务两个面）。
  journal,

  /// AI 分析。页面归 `frontend--field-ai`。
  ai,

  /// 我的。页面归 `frontend--field-profile`。
  profile,
}
