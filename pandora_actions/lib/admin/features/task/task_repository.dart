import 'package:pandora_actions/core/ui/paper_ui.dart';

import 'company_top_task_config.dart';
import 'task_failures.dart';
import 'task_models.dart';

/// 管理端任务页的应用层端口。
///
/// 这是**页面自己的应用层边界**，不是 API 客户端，也不是请求 DTO：方法名表达
/// 业务意图，不映射 HTTP 路径，不做序列化。具体业务 API 适配仍按 Q-96 后置，因此本仓库
/// 不猜端点、不写请求体；真实适配（契约生成客户端）是明确的未完成项。
///
/// 实现方必须遵守：
/// - 读取结果按 `backend--task` 的口径先过滤后排序（见 [TaskOrdering]）；
/// - 一般编辑（[updateTask]）**不得**改写任务状态；
/// - 删除为逻辑删除（[deleteTask]）；
/// - 审核（[reviewTask]）只作用于待审核任务，并由服务端核验严格上级资格；
/// - 未实现/未接入时抛出 [TaskFailure]（默认实现抛 [BackendUnavailable]），
///   **不得**返回空结果或演示数据冒充成功。
abstract class AdminTaskRepository {
  /// 管理端任务列表：先按 [query] 过滤，再按已确认口径排序，分页返回。
  Future<PageResult<TaskView>> listTasks(
    TaskListQuery query, {
    required int offset,
    required int limit,
  });

  /// 按标识读取单个任务（不存在 → `NOT_FOUND`）。
  Future<TaskView> readTask(String taskId);

  /// 新建任务：状态由服务端按审核起始层配置判定（待审核或进行中）。
  Future<TaskMutationResult> createTask(TaskDraft draft);

  /// 一般编辑：只改内容，不改状态（改写状态须由服务端以 `STATE_CONFLICT` 拒绝）。
  Future<TaskMutationResult> updateTask(String taskId, TaskDraft draft);

  /// 重新提交：已驳回任务修改重提，或已通过任务关键内容变更后重新判定审核。
  Future<TaskMutationResult> resubmitTask(String taskId, TaskDraft draft);

  /// 创建者终止进行中的任务（沿用既有标记完成动作，记录完成时间）。
  Future<TaskMutationResult> terminateTask(String taskId);

  /// 有资格的上级接受或驳回待审核任务。
  Future<TaskMutationResult> reviewTask(
    String taskId,
    TaskReviewDecision decision,
  );

  /// 逻辑删除任务（不物理移除存储记录）。
  Future<void> deleteTask(String taskId);

  /// 可关联的公司成员（任务—用户关系为多对多）。
  Future<List<TaskAssignee>> listAssignableMembers();

  /// 公司十大任务的候选：**全公司范围**任务，分页读取，不套个人十条上限。
  Future<PageResult<TaskView>> listCompanyTaskCandidates(
    TaskCandidateQuery query, {
    required int offset,
    required int limit,
  });

  /// 读取公司十大任务配置及其已解析任务。
  Future<CompanyTopTasksView> readCompanyTopTasks();

  /// 保存公司十大任务配置：只写任务标识、顺序与显示开关，不写回任务表。
  Future<CompanyTopTasksView> saveCompanyTopTasks(CompanyTopTaskConfig config);
}

/// 未连接真实后端的默认实现：每个方法都显式失败。
///
/// 页面在未注入 repository 时使用它，因此默认状态是**真实的失败提示**，
/// 而不是空列表、假数据或假成功。真实适配接入后由外层注入即可，页面不改。
class UnavailableAdminTaskRepository implements AdminTaskRepository {
  const UnavailableAdminTaskRepository();

  static const BackendUnavailable failure = BackendUnavailable();

  Future<T> _fail<T>() async {
    throw failure;
  }

  @override
  Future<PageResult<TaskView>> listTasks(
    TaskListQuery query, {
    required int offset,
    required int limit,
  }) => _fail<PageResult<TaskView>>();

  @override
  Future<TaskView> readTask(String taskId) => _fail<TaskView>();

  @override
  Future<TaskMutationResult> createTask(TaskDraft draft) =>
      _fail<TaskMutationResult>();

  @override
  Future<TaskMutationResult> updateTask(String taskId, TaskDraft draft) =>
      _fail<TaskMutationResult>();

  @override
  Future<TaskMutationResult> resubmitTask(String taskId, TaskDraft draft) =>
      _fail<TaskMutationResult>();

  @override
  Future<TaskMutationResult> terminateTask(String taskId) =>
      _fail<TaskMutationResult>();

  @override
  Future<TaskMutationResult> reviewTask(
    String taskId,
    TaskReviewDecision decision,
  ) => _fail<TaskMutationResult>();

  @override
  Future<void> deleteTask(String taskId) => _fail<void>();

  @override
  Future<List<TaskAssignee>> listAssignableMembers() =>
      _fail<List<TaskAssignee>>();

  @override
  Future<PageResult<TaskView>> listCompanyTaskCandidates(
    TaskCandidateQuery query, {
    required int offset,
    required int limit,
  }) => _fail<PageResult<TaskView>>();

  @override
  Future<CompanyTopTasksView> readCompanyTopTasks() =>
      _fail<CompanyTopTasksView>();

  @override
  Future<CompanyTopTasksView> saveCompanyTopTasks(
    CompanyTopTaskConfig config,
  ) => _fail<CompanyTopTasksView>();
}
