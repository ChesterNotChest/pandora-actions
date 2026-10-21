import 'organization_drafts.dart';
import 'organization_failure.dart';
import 'organization_models.dart';

/// 组织架构页的**应用层端口**：页面只依赖这个接口，不依赖任何 HTTP 客户端、
/// 端点或序列化形状。
///
/// - 真实实现的适配器由服务端派生契约生成后再映射到这里的应用层形状；
///   具体 API 调用收在独立适配器，因此默认实现是 [UnconnectedOrganizationRepository]，
///   它显式抛出 `AppFailure(kind: backendUnavailable)`，绝不返回空数据冒充成功。
/// - 读取必须按查看权限返回**可见**组织节点，并按负责人事实返回负责人；
///   维护范围不得被当成查看范围（`frontend--admin-organization` Requirement 1）。
/// - 用户—部门关系（`backend--user-department`）如随读取一并提供，用于部门一致性
///   校验：能确定不一致时页面直接拒绝且不自动补建关系；无法确定时提交，由后端判定。
/// - 失败一律用共享失败类型 `AppFailure`（`core/errors/app_failure.dart`）表达；
///   服务端明确的稳定错误码由适配器映射（可用 [OrganizationFailures.fromBackendCode]）。
abstract class OrganizationRepository {
  /// 读取会话身份与可见组织树（含可选用户目录）。
  ///
  /// 失败抛共享失败 `AppFailure`；空组织树是**成功**结果
  /// （`OrganizationSnapshot.isEmpty`）。
  Future<OrganizationOverview> loadOverview();

  /// 新建部门并任命部门负责人（管理员/创始人）。
  Future<void> createDepartment(NewDepartmentDraft draft);

  /// 修改部门名称与负责人。
  Future<void> updateDepartment(DepartmentUpdateDraft draft);

  /// 逻辑删除部门：其下团队一并逻辑删除，不改属其他部门。
  Future<void> deleteDepartment(DepartmentDeletion deletion);

  /// 在指定部门下新建团队并任命负责人（团队不得改属部门）。
  Future<void> createTeam(NewTeamDraft draft);

  /// 修改团队名称与（可空的）负责人；团队所属部门不可变更。
  Future<void> updateTeam(TeamUpdateDraft draft);

  /// 逻辑删除团队；不删除用户、成员关系或任务记录。
  Future<void> deleteTeam(TeamDeletion deletion);

  /// 任命/更换团队负责人。
  Future<void> assignTeamLeader(LeaderAssignment assignment);

  /// 新增团队成员关系（重复关联按后端幂等成功语义处理）。
  Future<void> addTeamMember(MemberAddition addition);

  /// 移除团队成员关系（不删除用户或团队记录）。
  Future<void> removeTeamMember(MemberRemoval removal);

  /// 新增用户—部门关系（多对多按「用户 + 部门」对写入）。
  Future<void> addDepartmentMember(DepartmentMemberAddition addition);

  /// 按「用户 + 部门」对移除部门关系；不自动补建或转移其它关系。
  Future<void> removeDepartmentMember(DepartmentMemberRemoval removal);
}

/// 未连接真实后端的默认端口实现：每个方法都真实失败。
///
/// 仅用于生产默认值；测试必须注入显式测试替身，不得把本类当作回退数据源。
class UnconnectedOrganizationRepository implements OrganizationRepository {
  const UnconnectedOrganizationRepository();

  /// 依赖状态说明：**仅供诊断与 coverage 记录使用，不得进入任何界面文案**
  /// （用户看到的失败说明是 [OrganizationFailures.backendUnavailableMessage]）。
  static const String dependencyNote =
      '未注入真实组织适配器（无 RuntimeScope 或未配置 PANDORA_API_BASE_URL）。';

  Future<T> _unavailable<T>() async =>
      throw OrganizationFailures.backendUnavailable;

  @override
  Future<OrganizationOverview> loadOverview() => _unavailable();

  @override
  Future<void> createDepartment(NewDepartmentDraft draft) => _unavailable();

  @override
  Future<void> updateDepartment(DepartmentUpdateDraft draft) => _unavailable();

  @override
  Future<void> deleteDepartment(DepartmentDeletion deletion) => _unavailable();

  @override
  Future<void> createTeam(NewTeamDraft draft) => _unavailable();

  @override
  Future<void> updateTeam(TeamUpdateDraft draft) => _unavailable();

  @override
  Future<void> deleteTeam(TeamDeletion deletion) => _unavailable();

  @override
  Future<void> assignTeamLeader(LeaderAssignment assignment) => _unavailable();

  @override
  Future<void> addTeamMember(MemberAddition addition) => _unavailable();

  @override
  Future<void> removeTeamMember(MemberRemoval removal) => _unavailable();

  @override
  Future<void> addDepartmentMember(DepartmentMemberAddition addition) =>
      _unavailable();

  @override
  Future<void> removeDepartmentMember(DepartmentMemberRemoval removal) =>
      _unavailable();
}
