import 'package:pandora_actions/core/ui/paper_ui.dart';

import 'task_failures.dart';
import 'task_models.dart';

/// 管理端任务页的应用层端口。
///
/// 这是**页面自己的应用层边界**，不是 API 客户端，也不是请求 DTO：方法名表达
/// 业务意图，不映射 HTTP 路径，不做序列化。真实 API 调用与生成 DTO 转换
/// 收在独立适配器中，由生产入口装配；页面不猜端点或直接构造请求体。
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

  /// 新建任务：服务端仅对管理员、创始人免审核，其余职位进入待审核。
  Future<TaskMutationResult> createTask(TaskDraft draft);

  /// 一般编辑：保存内容与关联人，不改状态（改写状态须由服务端以
  /// `STATE_CONFLICT` 拒绝）。内容与关联人同时变化时分两次提交，不宣称
  /// 原子成功；仅关联人变化必须使用 [replaceAssignees]。
  Future<TaskMutationResult> updateTask(String taskId, TaskDraft draft);

  /// 仅替换关联人：只调用关联人端点，不改任务内容、不触发重新判定或审核。
  Future<TaskMutationResult> replaceAssignees(
    String taskId,
    List<String> relatedUserIds,
  );

  /// 重新提交：已驳回任务修改关键内容后重提。只改关联人不得走这里；
  /// 已通过任务的关键内容变更走 [updateTask]，由服务端重新判定审核。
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
  Future<TaskMutationResult> replaceAssignees(
    String taskId,
    List<String> relatedUserIds,
  ) => _fail<TaskMutationResult>();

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
}
