import 'admin_home_models.dart';

/// 后端业务接口尚未连接时抛出的**真实失败**。
///
/// 具体业务 API 适配仍按 Q-96 后置（`QUESTIONS.md` Q-96），尚未绑定页面的数据与操作端口：
/// 默认适配器必须抛本异常，而**不是**返回 0、空集合或假成功。
/// [defaultMessage] 会显示给普通管理用户，因此用业务语言描述原因与「不造假」的承诺，
/// 接口适配后置的具体原因留在本注释与 coverage 里。
class BackendUnavailable implements Exception {
  const BackendUnavailable([this.message = defaultMessage]);

  static const String defaultMessage = '后端数据接口尚未接入，该指标暂不可用；不会显示模拟数据。';

  final String message;

  @override
  String toString() => 'BackendUnavailable: $message';
}

/// 服务端按权限拒绝该来源的读取（对应稳定错误码 `FORBIDDEN`）。
///
/// 未来真实适配器必须把「已认证但无权」映射到这里，与读取失败区分开：
/// 无权限不是 0，也不是「暂无数据」。
class MetricDenied implements Exception {
  const MetricDenied([this.message = defaultMessage]);

  static const String defaultMessage = '当前账号没有查看该指标的权限。';

  final String message;

  @override
  String toString() => 'MetricDenied: $message';
}

/// 管理端首页的应用层读取端口。
///
/// 边界（与 `AGENT-INSTRUCTIONS` / `frontend--admin-home` 规格一致）：
/// - **不是** API DTO：不定义端点、不做 JSON 序列化，只表达页面需要的视图数据；
/// - 五项计数分别由对应来源模块负责（`backend--user` 在岗人数、
///   `backend--department` 部门数、`backend--team` 团队数、`backend--goal` 目标数、
///   `backend--journal` 绿墙按日聚合），首页只在读取时跨来源聚合；
/// - 不建立统计表、汇总实体或缓存快照：实现方每次调用都向来源模块要真实计数。
///
/// 契约要求（适配器实现方必须满足）：
/// - 计数为真实计数；真实零返回 0，读取失败抛异常（**不返回 0**）；
/// - `readActiveHeadcount` 排除标记 `DISABLED` 的离职用户；
/// - `readDepartmentCount` / `readTeamCount` / `readGoalCount` 只计未逻辑删除的记录，
///   目标数中「已归档」是状态而不是逻辑删除，仍计入；
/// - `readJournalDailyCounts` 返回按服务端东八区业务日期聚合后的每日条数，
///   同一创建人同一业务日期只计一次（复用「创建人 id、日期」唯一键），
///   只计未逻辑删除且已保存原文的日志；不得返回单条原文、创建人明细或任何可定位到个人的记录；
///   可见范围按 `backend--role-permission` 的 `jrnl` 查看准则判定，不扩大该范围；
///   若服务端把聚合分页或限制最大区间，由适配器合并/换算后在 [JournalWallRead.from]
///   与 [JournalWallRead.to] 中声明**实际覆盖**的范围。
abstract interface class AdminHomeRepository {
  /// `backend--user`：当前可查看范围内未标记 `DISABLED` 的用户记录数。
  Future<int> readActiveHeadcount();

  /// `backend--department`：未逻辑删除的部门记录数。
  Future<int> readDepartmentCount();

  /// `backend--team`：未逻辑删除的团队记录数（按团队记录计数）。
  Future<int> readTeamCount();

  /// `backend--goal`：未逻辑删除的目标记录数（已归档仍计入）。
  Future<int> readGoalCount();

  /// `backend--journal`：按业务日期聚合的每日有效日志条数。
  Future<JournalWallRead> readJournalDailyCounts({
    required DateTime from,
    required DateTime to,
  });
}

/// 未连接任何后端适配器时的默认实现：五个来源全部显式失败。
///
/// 生产路径绝不用它冒充数据；测试用明确的测试替身注入 [AdminHomeRepository]。
class UnconnectedAdminHomeRepository implements AdminHomeRepository {
  const UnconnectedAdminHomeRepository();

  @override
  Future<int> readActiveHeadcount() async => throw const BackendUnavailable();

  @override
  Future<int> readDepartmentCount() async => throw const BackendUnavailable();

  @override
  Future<int> readTeamCount() async => throw const BackendUnavailable();

  @override
  Future<int> readGoalCount() async => throw const BackendUnavailable();

  @override
  Future<JournalWallRead> readJournalDailyCounts({
    required DateTime from,
    required DateTime to,
  }) async => throw const BackendUnavailable();
}
