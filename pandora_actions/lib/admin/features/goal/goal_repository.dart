import 'goal_models.dart';

/// 管理端目标页的应用层端口（repository）。
///
/// 这是页面自有的可注入边界，**不是** API DTO、不做序列化，也不猜端点：
/// 业务 OpenAPI 当前为空，真实适配器必须在服务端派生契约到位后，
/// 基于两端共用的生成客户端实现（见 coverage 的未完成项）。
///
/// 契约约定：
/// - 读取失败必须抛 [GoalFailure]（或由页面归一化的其它异常），
///   空结果只能是成功的空集合，不得用假数据充当结果；
/// - 写入成功必须返回后端权威结果，页面据此收敛本地状态；
/// - 权限判定在服务端完成，页面只按返回的 [AdminGoalAccess] 做展示裁剪，
///   并在本地再次按职位拦截管理/创始以外的写入。
abstract class AdminGoalRepository {
  /// 当前查看者的职位与放行事实（管理端准入 ≠ 目标增改放行）。
  Future<AdminGoalAccess> loadAccess();

  /// 目标池：只含「进行中」目标，按稳定键排序，分页由 [GoalPage.hasMore] 显式给出。
  Future<GoalPage> listOngoingGoals({int offset = 0, int limit = 20});

  /// 归档目标页：只含「已归档」目标；查看准则放行即可，不要求增改权限。
  Future<GoalPage> listArchivedGoals({int offset = 0, int limit = 20});

  /// 公司十大目标的有效展示配置（按序、只含进行中目标）。
  Future<List<AdminGoal>> loadDisplayConfig();

  /// 新建目标；创建者由服务端按认证身份记录。
  Future<AdminGoal> createGoal(String text);

  /// 编辑目标原文；目标标识与创建者保持不变，最近编辑时间由服务端更新。
  Future<AdminGoal> updateGoalText({
    required String goalId,
    required String text,
  });

  /// 归档进行中目标。
  ///
  /// [displayConfigIds] 是归档后应生效的完整有序名单：状态变更与该配置变更
  /// 必须在**同一次提交**内一致生效（不留「已归档仍占位」或「已移出但状态未改」），
  /// 也不自动补入其它目标。返回值是这次提交后的权威结果。
  Future<GoalArchiveOutcome> archiveGoal({
    required String goalId,
    required List<String> displayConfigIds,
  });

  /// 保存展示配置（最多十条、互不重复）；返回保存后的权威顺序。
  Future<List<AdminGoal>> saveDisplayConfig(List<String> goalIds);
}

/// 默认实现：未连接真实后端。
///
/// 每一次调用都显式失败，绝不返回空集合、占位目标或假成功。
/// 页面默认可 `const` 持有它，测试注入显式替身（替身仅存在于测试，不作为生产回退）。
class UnavailableAdminGoalRepository implements AdminGoalRepository {
  const UnavailableAdminGoalRepository();

  static const BackendUnavailableException readFailure =
      BackendUnavailableException(BackendUnavailableException.readMessage);

  static const BackendUnavailableException writeFailure =
      BackendUnavailableException(BackendUnavailableException.writeMessage);

  @override
  Future<AdminGoalAccess> loadAccess() async => throw readFailure;

  @override
  Future<GoalPage> listOngoingGoals({int offset = 0, int limit = 20}) async =>
      throw readFailure;

  @override
  Future<GoalPage> listArchivedGoals({int offset = 0, int limit = 20}) async =>
      throw readFailure;

  @override
  Future<List<AdminGoal>> loadDisplayConfig() async => throw readFailure;

  @override
  Future<AdminGoal> createGoal(String text) async => throw writeFailure;

  @override
  Future<AdminGoal> updateGoalText({
    required String goalId,
    required String text,
  }) async => throw writeFailure;

  @override
  Future<GoalArchiveOutcome> archiveGoal({
    required String goalId,
    required List<String> displayConfigIds,
  }) async => throw writeFailure;

  @override
  Future<List<AdminGoal>> saveDisplayConfig(List<String> goalIds) async =>
      throw writeFailure;
}
