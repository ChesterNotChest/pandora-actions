// 任务详情页的**应用层端口**。
//
// 端口由页面自己定义（AGENT-INSTRUCTIONS 第 8/5 条）：具体 API 调用收在独立适配器，
// 因此这里不写端点、不写请求 DTO、不做序列化。生产入口已注入基于生成客户端的
// 真实适配器；未配置来源时，默认实现 [UnavailableTaskDetailRepository] 对每个方法
// **显式失败**（BackendUnavailable），既不返回空任务，也不假装写入成功。

import 'task_detail_models.dart';

/// 任务详情读写端口。
///
/// 写动作返回**服务端给出的新视图**：任务新状态由服务端按状态机判定
/// （审核资格、创建者当前职位、并发冲突），页面据实呈现，不本地猜测新状态。
abstract interface class TaskDetailRepository {
  /// 读取任务详情。权限不足/不存在/失败都以 [TaskDetailFailure] 区分返回。
  Future<TaskDetailView> loadTask(String taskId);

  /// 创建任务。创建者由服务端从凭据判定；状态由服务端审核策略判定。
  Future<TaskDetailView> createTask(TaskDetailDraft draft);

  /// 一般编辑：保存名称、详情、起止时间与关联人，不直接指定状态。
  ///
  /// 已通过任务在内容变化后是否重新判定由服务端执行；关联人与标签变化同样是
  /// 编辑，服务端按同一规则决定是否回到待审核。
  Future<TaskDetailView> editTask(String taskId, TaskDetailDraft draft);

  /// 审核接受：待审核 → 进行中。仅严格高于创建者职位的上级有资格。
  Future<TaskDetailView> acceptTask(String taskId);

  /// 审核驳回：待审核 → 已驳回。**不记录完成时间**，也不等于任务完成。
  Future<TaskDetailView> rejectTask(String taskId);

  /// 修改并重新提交：仅管理员、创始人免审核，状态由服务端按创建者当前职位返回。
  ///
  /// 只有关键内容变化时才应调用；仅改关联人不得走这里。
  Future<TaskDetailView> resubmitTask(String taskId, TaskDetailDraft draft);

  /// 整组替换关联人，返回更新后的任务详情。
  ///
  /// 关联人也是任务编辑：集合真的变化后，服务端按同一规则重新判定，
  /// 进行中且创建者需要审核时会回到待审核；原样重放不改变状态。
  Future<TaskDetailView> replaceAssignees(
    String taskId,
    List<TaskPerson> assignees,
  );

  /// 逻辑删除。服务端保留记录并使其不再出现在任务读取中。
  Future<void> deleteTask(String taskId);

  /// 申请关闭（兼容 terminate 路径）：进行中 → 待关闭，不记录完成时间。
  Future<TaskDetailView> terminateTask(String taskId);
}

/// 未连接真实契约时的默认实现：每个方法都**明确报不可用**。
///
/// 这不是「空实现」的占位：它保证页面在缺少适配器时显示真实失败，而不是
/// 渲染一份空任务、空关联人或假的成功结果。真实适配完成后由集成方注入。
class UnavailableTaskDetailRepository implements TaskDetailRepository {
  const UnavailableTaskDetailRepository();

  @override
  Future<TaskDetailView> loadTask(String taskId) =>
      Future<TaskDetailView>.error(TaskDetailFailure.unavailable);

  @override
  Future<TaskDetailView> createTask(TaskDetailDraft draft) =>
      Future<TaskDetailView>.error(TaskDetailFailure.unavailable);

  @override
  Future<TaskDetailView> editTask(String taskId, TaskDetailDraft draft) =>
      Future<TaskDetailView>.error(TaskDetailFailure.unavailable);

  @override
  Future<TaskDetailView> acceptTask(String taskId) =>
      Future<TaskDetailView>.error(TaskDetailFailure.unavailable);

  @override
  Future<TaskDetailView> rejectTask(String taskId) =>
      Future<TaskDetailView>.error(TaskDetailFailure.unavailable);

  @override
  Future<TaskDetailView> resubmitTask(String taskId, TaskDetailDraft draft) =>
      Future<TaskDetailView>.error(TaskDetailFailure.unavailable);

  @override
  Future<TaskDetailView> replaceAssignees(
    String taskId,
    List<TaskPerson> assignees,
  ) => Future<TaskDetailView>.error(TaskDetailFailure.unavailable);

  @override
  Future<void> deleteTask(String taskId) =>
      Future<void>.error(TaskDetailFailure.unavailable);

  @override
  Future<TaskDetailView> terminateTask(String taskId) =>
      Future<TaskDetailView>.error(TaskDetailFailure.unavailable);
}

/// 关联人候选读取端口（编辑任务关联人时使用）。
///
/// 与任务详情分开：关联人候选来自人员目录，属于另一份读取关注点，且必须
/// 只返回「本人有效关联且可查看」的对象（`backend--task-user`）。分页/搜索
/// 形状由真实契约确定，本端口只声明页面需要的最小能力。
abstract interface class TaskAssigneeDirectory {
  Future<List<TaskPerson>> searchAssignable(String query);
}

/// 未连接人员目录时的默认实现：**显式失败**。
///
/// 返回空列表会被读成「没有可选人员」，那是把「能力未接入」伪装成真实的空结果，
/// 因此这里必须报失败。
class UnavailableTaskAssigneeDirectory implements TaskAssigneeDirectory {
  const UnavailableTaskAssigneeDirectory();

  @override
  Future<List<TaskPerson>> searchAssignable(String query) =>
      Future<List<TaskPerson>>.error(TaskDetailFailure.unavailable);
}

/// A task review bound to the original notification request, never a newer round.
abstract interface class TaskRequestReviewRepository {
  Future<TaskDetailView> reviewRequest(
    String taskId,
    int requestNotificationId,
    bool accept,
  );
}

abstract interface class NotificationBoundTaskRepository
    implements TaskDetailRepository {}
