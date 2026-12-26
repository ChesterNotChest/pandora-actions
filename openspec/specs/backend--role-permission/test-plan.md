# backend--role-permission Test Plan
Spec: [spec.md](spec.md)
## Current Mapping

### Requirement: 职位权限关系记录两端名称

#### Scenario: 配置记录可解释

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/RolePermissionTest/RolePermissionMysqlTest.java::authoritativeMatrixHasExactlySeventyFiveActiveCellsAndReadOnlyAuditResource
  - [X] pandora_server/src/com/pandora/server/tests/RolePermissionTest/PermissionMatrixSeedTest.java::替身逐格镜像种子中的任务与团队两列
- Assertion scope: 从 `role_permission` 按 role×operation×resource 读出准则并与期望表逐格比对（有效行数恰 75）；种子 SQL 行解析出的操作段与列值一致，记录可还原为「职位 + 准则/操作/资源」。

#### Scenario: 矩阵格展开为关系记录

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/RolePermissionTest/RolePermissionMysqlTest.java::authoritativeMatrixHasExactlySeventyFiveActiveCellsAndReadOnlyAuditResource
- Assertion scope: 逐格核对当前75条有效权限关系，并直接断言管理员用户查看的实体字符串为 mng:view:user。

### Requirement: 权限实体由三段组成

#### Scenario: 解析一条权限实体

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/RolePermissionTest/PermissionEvaluatorTest.java::parsesOnlyExactActiveTriples
  - [X] pandora_server/src/com/pandora/server/tests/RolePermissionTest/PermissionMatrixSeedTest.java::既有后缀含义不变
- Assertion scope: criterion×operation×resource 全组合拼接后 `PermissionRule.parse(name).entityName()` 回读相等；非法串（`jrpc`、`delete`、大写、前后空白、缺段、空串、null）一律抛 `IllegalArgumentException`。

### Requirement: 放行准则的语义

#### Scenario: 拦截准则

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/RolePermissionTest/PermissionEvaluatorTest.java::hieSlfSemantics
- Assertion scope: 计划断言：该操作一律被拒绝，不因该用户与资源的关系而放行

#### Scenario: 资源本身关联人准则

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/RolePermissionTest/PermissionEvaluatorTest.java::taskEditResponsibleOnly
  - [X] pandora_server/src/com/pandora/server/tests/RolePermissionTest/PermissionEvaluatorTest.java::rootPeerAndDepartmentAnchor
  - [X] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationRecordCommandsTest.java::teamLeadRenamesOwnTeamButCannotRenameForeignTeamOrAppoint
  - [X] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationRecordCommandsTest.java::nameOnlyRenamePreservesAppointmentsAndDoesNotCorrectResources
  - [X] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationRecordCommandsTest.java::missingWriteTargetsDistinguishGlobalAndScopedActors
  - [X] pandora_server/src/com/pandora/server/tests/RolePermissionTest/OrganizationCommandPermissionTest.java::departmentHeadIsScopedToOwnDepartment
- Assertion scope: 计划断言：只比较该表规定的资源本身关联人；任务比较当前负责人而非历史创建人，部门与团队比较负责人，组织树只提供当前有效负责人事实

### Requirement: 操作类别只有查看与增改

#### Scenario: 删除是逻辑删除

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskDeletionTest.java::completionPreservesTaskAndAssociations
  - [X] pandora_server/src/com/pandora/server/tests/TeamTest/TeamServiceTest.java::删除团队：置为停用，不做物理删除
- Assertion scope: 任务经验收进入已完成，记录、负责人和关联保留且不可再编辑；团队逻辑删除只停用，记录仍保留。

### Requirement: 资源后缀覆盖八类资源

#### Scenario: 后缀取值

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/RolePermissionTest/PermissionMatrixSeedTest.java::八个资源后缀均可解析，audt 仅用于审计读取
  - [X] pandora_server/src/com/pandora/server/tests/CustomerTest/CustomerPermissionMysqlTest.java::resourceSuffixesIncludeNewBusinessResources
  - [X] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractHttpTest.java::roleMatrix
- Assertion scope: 输入：解析任一权限实体。断言：其后缀属于既有八类或本规格新增矩阵明确登记的业务资源；`audt` 只用于操作审计查看。
- Coverage note: 后缀用例保留既有八类与 cust/memb，并补 ectr 集合和解析断言；audt 只读由“审计后缀可解析”用例覆盖，ectr 的授权矩阵由 `roleMatrix` 端到端覆盖。

#### Scenario: 既有后缀含义不变

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/RolePermissionTest/PermissionMatrixSeedTest.java::既有后缀含义不变
  - [X] pandora_server/src/com/pandora/server/tests/CustomerTest/CustomerPermissionMysqlTest.java::existingSuffixMeaningsRemainUnchanged
  - [X] pandora_server/src/com/pandora/server/tests/RolePermissionTest/PermissionMatrixSeedTest.java::existingResourceMeaningsUnchanged
- Assertion scope: 输入：解析 `hie:edit:task`、`slf:edit:jrnl` 或任一既有权限实体。断言：仍分别表示任务增改、本人日志增改等原语义，不因新增 `audt` 改变。

#### Scenario: 审计后缀可解析

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/RolePermissionTest/PermissionMatrixSeedTest.java::audt 种子只让管理员完全放行
  - [X] pandora_server/src/com/pandora/server/tests/CustomerTest/CustomerPermissionMysqlTest.java::auditSuffixRemainsReadOnly
  - [X] pandora_server/src/com/pandora/server/tests/RolePermissionTest/PermissionMatrixSeedTest.java::auditSuffixParsesAndSeedsAdminOnly
- Assertion scope: 输入：解析 `mng:view:audt`。断言：得到完全放行、查看、操作审计三段语义，并仅用于只读审计读取。

### Requirement: 客户权限矩阵增量

#### Scenario: 五职位矩阵与组织层级隔离

- Test/check:
  - [x] `pandora_server/src/com/pandora/server/tests/RolePermissionTest/RolePermissionMysqlTest.java::cust矩阵保留memb退役且组织层级隔离`
- Assertion scope: 创始人 cust mng；其他职位 cust slf/stp；`memb` 不再解析/授权；上级/管理员/审核身份不继承客户关联；未认证拒绝。
- Coverage note: 覆盖 V65 删除 memb 行。

### Requirement: 劳动合同权限矩阵增量

#### Scenario: 劳动合同五职位矩阵

- Test/check:
  - [x] `pandora_server/src/com/pandora/server/tests/RolePermissionTest/RolePermissionMysqlTest.java::laborContractMatrixUnaffectedByMembershipRetirement`
- Assertion scope: memb 退役后 ectr 五职位读取/新增/停用矩阵不变，仍只有管理员允许；客户关联和 Web 登录不扩大劳动合同权限。
- Coverage note: 在既有权限测试中补退役后的矩阵回归，不增加劳动合同能力。

### Requirement: 无下级时「自己或下级」退化为「自己」

#### Scenario: 员工行的退化

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/RolePermissionTest/PermissionEvaluatorTest.java::employeeHierarchyDegeneratesToSelfForEveryRelationship
- Assertion scope: 对 `ownedBy(employee)`、`ownedBy(peer)`、`lead+[employee]`、`null+[peer]` 四组事实，员工的 `hie` 结果与 `slf` 逐一相等。

### Requirement: 权限配置以职位与权限实体的对应关系存储

#### Scenario: 权限来源唯一

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/integration/TaskMergeCompositionMysqlTest.java::外部授权表失权：API 读前按当前用户重算，关系置失效并清顺序；恢复权限不自动复活
- Assertion scope: 直接改 `role_permission` 即改变判定：无权关系被置失效并清顺序，恢复权限不自动复活，放行结论来自配置表而非代码分支。

### Requirement: 权限矩阵决定放行结果

#### Scenario: 权限配置保留权威矩阵

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/RolePermissionTest/PermissionMatrixSeedTest.java::fakeMatrixMirrorsSeedForTaskAndTeam
  - [X] pandora_server/src/com/pandora/server/tests/RolePermissionTest/PermissionMatrixSeedTest.java::v50UpdatesExactlyTenTaskCellsAndLeavesNonTaskRowsUntouched
  - [X] pandora_server/src/com/pandora/server/tests/RolePermissionTest/PermissionMatrixSeedTest.java::taskMatrixAndResponsibleEdit
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskPermissionTest.java::taskMatrixStpAndMissingDenyEvenOwner
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskPermissionTest.java::viewScopeValidatesCrtSlfAffiliationAndRootWithoutDepartment
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskPermissionTest.java::taskMatrixGatesServiceCreateAndList
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskSearchSqliteTest.java::matrixScopeSingleAndSqlStayInLockstep
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskSearchSqliteTest.java::realRolePermissionRowsDriveTaskPermission
  - [X] pandora_server/src/com/pandora/server/tests/TaskHistoryTest/TaskHistoryMysqlTest.java::currentV50TaskMatrixIsHieForViewAndSlfForEditOnAllFiveRoles
- Assertion scope: 计划断言：放行准则与下表一致（完全放行 = `mng`，自己或下级 = `hie`，自己 = `slf`，创建者 = `crt`，拦截 = `stp`）

#### Scenario: 员工修改他人创建的任务

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/RolePermissionTest/PermissionEvaluatorTest.java::taskEditResponsibleOnly
  - [X] pandora_server/src/com/pandora/server/tests/RolePermissionTest/PermissionMatrixSeedTest.java::taskMatrixAndResponsibleEdit
- Assertion scope: 计划断言：系统拦截该操作；关联事实、更高职位、历史创建人或部门组织锚点本身都不授予编辑权

#### Scenario: 管理端可增改部门

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationRecordCommandsTest.java::founderCreatesDepartmentWithoutAppointment
  - [X] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationRecordCommandsTest.java::nameOnlyRenamePreservesAppointmentsAndDoesNotCorrectResources
- Assertion scope: 计划断言：系统放行；归档部门只读，不因完全放行准则获得编辑权
- Coverage note: 以上方法覆盖未归档部门创建及本人负责部门改名；归档部门改名的拒绝未在这两个方法中单列断言。

#### Scenario: 员工不能增改团队

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/RolePermissionTest/OrganizationCommandPermissionTest.java::employeeOwnerDoesNotGainTeamPermission
  - [X] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationRecordCommandsTest.java::unauthorizedCreationDoesNotReadTargets
- Assertion scope: 计划断言：系统按团队增改的拦截配置拒绝该操作

### Requirement: 校验顺序为字段、基准资格、目标引用

#### Scenario: 字段非法与无权并存

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationRecordCommandsTest.java::namesAndMissingDepartmentValidateBeforePermissionOrLookup
- Assertion scope: 员工提交空部门名或缺所属部门的团队创建请求先得到 VALIDATION_FAILED，组织仓储和人事命令零交互。

#### Scenario: 基准无权且目标不存在

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TeamTest/TeamServiceTest.java::创建团队：员工基准无权时先 FORBIDDEN，不读部门
  - [X] pandora_server/src/com/pandora/server/tests/UserTeamServiceTest.java::团队长遇不存在团队先 FORBIDDEN，不泄露 404
  - [X] pandora_server/src/com/pandora/server/tests/DepartmentTest/DepartmentServiceTest.java::修改部门：部门老总遇不存在部门先 FORBIDDEN
- Assertion scope: 上述用例对不存在的目标返回 FORBIDDEN（而非 404），并断言未发起目标查询，目标存在性不泄露。

#### Scenario: 管理员目标不存在

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationRecordCommandsTest.java::missingWriteTargetsDistinguishGlobalAndScopedActors
- Assertion scope: 管理员修改不存在部门得到 NOT_FOUND，改为受部门范围限制的操作者则得到 FORBIDDEN。

### Requirement: 同一职位资源操作只对应一个准则

#### Scenario: 重复配置

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/RolePermissionTest/RolePermissionMysqlTest.java::repeatedConfigurationIsIdempotentAndConflictingCriterionCannotOverwrite
- Assertion scope: 对 ADMIN `mng:view:goal` 连续两次 `configure` 后该行 id 不变、实体名仍为 `mng:view:goal`，只保留一条关系。

#### Scenario: 冲突配置

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/RolePermissionTest/RolePermissionMysqlTest.java::repeatedConfigurationIsIdempotentAndConflictingCriterionCannotOverwrite
- Assertion scope: 再配 `stp:view:goal` 抛 409 `STATE_CONFLICT`，原行 id 与 `permission_entity_name` 均未被覆盖。

### Requirement: 权限判定使用调用模块提供的资源事实

#### Scenario: 任务维护按当前负责人判定

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/RolePermissionTest/PermissionEvaluatorTest.java::criterionSeparatesDirectAndAssociatedUsers
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskPermissionTest.java::assigneeReadOnlyNoEdit
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskPermissionTest.java::responsibleOnlyMaintenance
- Assertion scope: 通用资源事实区分直接与关联人员；任务普通关联只可查看，维护只认当前负责人，管理员或创始人非负责人也不取得编辑资格。

#### Scenario: 部门老总修改本部门

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/DepartmentTest/DepartmentServiceTest.java::修改部门：部门老总改自己负责的部门被放行
  - [X] pandora_server/src/com/pandora/server/tests/DepartmentTest/DepartmentServiceTest.java::创建部门：部门老总即便有增改准则也不被放行
- Assertion scope: 同一 `crt:edit:dept` 配置下，负责人改本部门放行、创建部门仍被拒，业务前提不被合并的 `edit` 绕过。

### Requirement: 权限不足的拒绝不通过错误细节枚举无权对象

#### Scenario: 无权不枚举对象

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskServiceTest.java::forbiddenIsDistinctFromMissingAndLeaksNothing
  - [X] pandora_server/src/com/pandora/server/tests/AdminAuditLogTest/AuditFailureMysqlTest.java::failureReasonsAreStableAndSafe
- Assertion scope: 对两个不同无权任务返回同样的 FORBIDDEN 消息且不含各自任务名称；失败审计使用稳定安全原因。

#### Scenario: 认证与授权可区分

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskApiTest.java::malformedActorIsUnauthenticated
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskApiTest.java::missingActorIsUnauthenticated
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskApiTest.java::forbiddenFamily
- Assertion scope: 同一任务详情操作分别以缺失或无效凭据返回401 UNAUTHENTICATED，有效身份无权返回403 FORBIDDEN。

#### Scenario: 集合只含放行对象

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskServiceTest.java::集合读取：无权对象不入集合，总数按收窄后的范围给出
  - [X] pandora_server/src/com/pandora/server/tests/integration/OrganizationAccessEndToEndMysqlTest.java::真实 MySQL：任务列表、详情与审核按组织范围放行或拒绝
- Assertion scope: 列表 items 只含放行对象且 total 按收窄范围给出；端到端用例将实际 id 集合与预期 creator 集合整体比对，未逐对象返回错误明细。

### Requirement: hier 由组织树锚点向上命中

#### Scenario: 职位较低且不在同一团队

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/RolePermissionTest/OrganizationSubordinateSqliteTest.java::anchorHierMatrix
  - [X] pandora_server/src/com/pandora/server/tests/RolePermissionTest/PermissionEvaluatorTest.java::rootPeerAndDepartmentAnchor
- Assertion scope: 计划断言：该员工仍是下级；其他部门的员工不是下级

#### Scenario: 团队长只管理本人团队员工

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/RolePermissionTest/OrganizationSubordinateSqliteTest.java::anchorHierMatrix
- Assertion scope: 计划断言：只有本人负责团队内具有有效成员关系的员工算下级；同部门或单纯职位较低不构成授权

#### Scenario: 多组织与失效关系

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/RolePermissionTest/OrganizationSubordinateSqliteTest.java::anchorHierMatrix
  - [X] pandora_server/src/com/pandora/server/tests/RolePermissionTest/PermissionEvaluatorTest.java::rootPeerAndDepartmentAnchor
- Assertion scope: 计划断言：下级只按当前有效结构树判定，不保留曾隶属的多个组织，也不因曾经可见保留资格

#### Scenario: 同级不算下级

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/RolePermissionTest/PermissionEvaluatorTest.java::rootPeerAndDepartmentAnchor
- Assertion scope: 计划断言：二者同级，不互为下级；同等层级之间不能仅凭职位数值产生 hier 路径

#### Scenario: 人员锚点自身及上级命中

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/RolePermissionTest/PermissionEvaluatorTest.java::rootPeerAndDepartmentAnchor
- Assertion scope: 计划断言：命中该员工本人及其实际有效结构树祖先；是否经过团队、部门节点由其真实归属决定，不为候选池或部门直属成员虚构团队路径，不命中无关分支

#### Scenario: 部门直属成员的上级集合

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/RolePermissionTest/PermissionEvaluatorTest.java::rootPeerAndDepartmentAnchor
- Assertion scope: 计划断言：上级集合仅包含 D 的有效部门负责人及创始人、管理员；D 下各团队负责人、其他部门负责人和普通同事均不在该集合

#### Scenario: 候选池成员的上级集合

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/RolePermissionTest/PermissionEvaluatorTest.java::rootPeerAndDepartmentAnchor
- Assertion scope: 计划断言：该人员具有顶层直属成员锚点，上级集合仅包含创始人和管理员；任何部门负责人、团队负责人均不在该集合；本人仍可按人员锚点自身命中，离职人员不得以空归属取得该路径

#### Scenario: 团队成员上级集合与部门定位等价

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/RolePermissionTest/OrganizationSubordinateSqliteTest.java::anchorHierMatrix
- Assertion scope: 计划断言：上级集合仅包含 T 的有效团队负责人、D 的有效部门负责人及创始人、管理员；按 T 所属部门或员工所属部门定位得到完全相同的集合；其他团队负责人和无关分支不命中

#### Scenario: 组织锚点命中负责人与上级

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/RolePermissionTest/PermissionEvaluatorTest.java::rootPeerAndDepartmentAnchor
- Assertion scope: 计划断言：D 锚点命中 D 的当前有效负责人、创始人与管理员；T 锚点命中 T 的当前有效负责人及其上方的 D 负责人、创始人与管理员；均不命中普通成员或无关分支负责人

#### Scenario: 根同级人员锚点不互为上级

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/RolePermissionTest/PermissionEvaluatorTest.java::rootPeerAndDepartmentAnchor
- Assertion scope: 计划断言：创始人路径不命中同级管理员，管理员路径也不命中同级创始人；以部门节点为锚点时二人都命中

#### Scenario: 负责人槽位位置不改变路径

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/RolePermissionTest/OrganizationSubordinateSqliteTest.java::singleAffiliationAndOrganizationStatusAreAuthoritative
  - [X] pandora_server/src/com/pandora/server/tests/RolePermissionTest/PermissionEvaluatorTest.java::rootPeerAndDepartmentAnchor
- Assertion scope: 计划断言：hier 仍按该槽位事实与用户实际归属判定，不因 UI 位置、目录可见性或缓存改变路径
- Coverage note: 有有效负责人槽/组织锚点覆盖，但没有 UI 位置或目录可见性变化的直接断言。

#### Scenario: 权限组与职位枚举不产生路径

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/RolePermissionTest/OrganizationSubordinateSqliteTest.java::leadershipMembershipAndStatusChangesRevokeImmediately
  - [X] pandora_server/src/com/pandora/server/tests/RolePermissionTest/PermissionEvaluatorTest.java::rootPeerAndDepartmentAnchor
- Assertion scope: 计划断言：不因职位数值、权限组名称或部门目录可见性取得 hier；不新增第二棵权限树或缓存授权图
- Coverage note: rootPeerAndDepartmentAnchor 末尾把 dept10 负责人改为 DIRECT（仍为 EMPLOYEE）后实际负责人槽命中；旧 DEPT_HEAD 虽 Role 未变但不再 personAnchorHit，已证明职位名称/枚举等级本身不授 hier。部门目录 UI 可见性/第二权限树未单独构造，保留该部分 partial。

### Requirement: 组织归属不得包含高于组织层级的人员

#### Scenario: 部门老总不能成为团队成员或负责人

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::departmentCommands
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::teamCommands
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::organizationAuthorizationTopExcluded
- Assertion scope: 团队负责人调任另一部门负责人后旧团队槽为空，新部门/角色正确，团队为空；部门负责人跨部门调任团队长后旧部门槽为空，新部门、团队及角色正确；目标团队leaderId断言待补；管理员/创始人不能分配到部门/团队、任命为负责人或离职，字段和角色不变
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：同一事务先释放其部门负责人槽位与旧归属：普通成员栈派生员工，团队负责人槽派生团队长；不得保留部门负责人槽位兼任；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 创始人不能被纳入部门

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::organizationAuthorizationTopExcluded
- Assertion scope: 管理员/创始人不能分配到部门/团队、任命为负责人或离职，字段和角色不变
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：服务端拒绝写入，该用户的全局权限不构成合法归属依据；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 部门负责人职位必须对应

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::organizationAuthorizationTopExcluded
- Assertion scope: 管理员/创始人不能分配到部门/团队、任命为负责人或离职，字段和角色不变
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：返回 `VALIDATION_FAILED(userId)`，不写入部门负责人；合法在职普通人或现任负责人可经调任释放原槽位并派生部门老总；已离职/不存在用户按引用存在性拒绝；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 团队负责人职位必须对应

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::organizationAuthorizationTopExcluded
- Assertion scope: 管理员/创始人不能分配到部门/团队、任命为负责人或离职，字段和角色不变
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：返回 `VALIDATION_FAILED(userId)`，不写入团队负责人；合法在职员工、团队长或现任部门老总可经调任释放原槽位并派生团队长；已离职/不存在用户按引用存在性拒绝；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 合法层级仍须有操作权限

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::organizationAuthorizationSourceAndTarget
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::organizationAuthorizationTeamLeadOwnAndForeign
- Assertion scope: 部门老总不能把其他部门人员移入本人部门，源状态不变且无C调用；团队长可从池分配和移除本人团队员工，跨团队拒绝
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：即使目标人员符合团队层级，仍按组织范围拒绝操作；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 部门老总合法调任团队长

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::teamCommands
- Assertion scope: 部门老总经任命调任团队长，释放原部门槽并写新部门、团队及角色
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：同一事务释放部门负责人槽、清空团队后的员工归属，再写团队与部门归属并派生团队长；不按“已有槽位/部门不同”拒绝；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 普通栈写入释放原领导槽

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::departmentCommands
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::teamCommands
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::organizationAuthorizationTopExcluded
- Assertion scope: 团队负责人调任另一部门负责人后旧团队槽为空，新部门/角色正确，团队为空；部门负责人跨部门调任团队长后旧部门槽为空，新部门、团队及角色正确；目标团队leaderId断言待补；管理员/创始人不能分配到部门/团队、任命为负责人或离职，字段和角色不变
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：原负责人槽被释放、普通成员角色派生为员工，新归属符合单值与团队部门一致性；不能留下领导槽或旧角色；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

### Requirement: 用户权限不约束系统报告生成

#### Scenario: 系统自动生成

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/JournalTest/JournalReportBoundaryTest.java::saveReturnsBeforeModelAndOriginalIsAlreadyCommitted
  - [X] pandora_server/src/com/pandora/server/tests/JournalTest/JournalReportBoundaryTest.java::submitRunsOutsideOriginalTransactionAndFailureIsContained
- Assertion scope: 员工保存日志得 200、`saved=true`、`generation.accepted=true` 且原文已提交；生成在事务外投递，抛异常或队列拒绝仍保持原文落库。

#### Scenario: 用户直接增改

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AIReportTest/InsightServiceTest.java::报告只能由系统生成：写入只经端口，接口层没有通用增改入口
  - [X] pandora_server/src/com/pandora/server/tests/AIReportTest/AIReportControllerTest.java::重试端点没有持有者或日期参数，查询参数不能改写目标
- Assertion scope: 结构层断言报告写入只经端口、Controller 无通用增改入口，重试端点不接受可改写目标的参数；`airp` 的 `stp` 仅在种子层被断言。

### Requirement: 任务审核资格独立核验当前审核人

#### Scenario: 队长审核员工任务

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskReviewPolicyPartitionTest.java::reviewEligibleCurrentReviewer
- Assertion scope: 计划断言：可按下级资格审核；同部门其他团队或其他部门员工的任务拒绝审核

#### Scenario: 部门老总只审核本部门下级任务

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskReviewPolicyPartitionTest.java::reviewEligibleCurrentReviewer
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskPermissionTest.java::uniqueCurrentReviewerAndSelfReview
- Assertion scope: 计划断言：当前负责人须归属本人负责的有效部门；其他部门负责人被拒绝，实际审核仍复核任务状态

#### Scenario: 关联上级但操作者同级

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskReviewTest.java::peersCannotReviewEachOther
- Assertion scope: 计划断言：因其不是当前审核人而拒绝审核，关联事实不改变结论

#### Scenario: 管理员审核创始人任务

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskReviewTest.java::peersCannotReviewEachOther
- Assertion scope: 计划断言：因审核人解析不允许而拒绝，不以完全放行的一般编辑配置绕过资格

#### Scenario: 旧审核人不是当前审核人

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskReviewPolicyPartitionTest.java::oldReviewerAndGlobalRoleDenied
- Assertion scope: 计划断言：按当前审核人拒绝，任务状态与旧处理记录不变，不因历史收件关系放行

#### Scenario: 多重身份当前审核人可审核

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskPermissionTest.java::uniqueCurrentReviewerAndSelfReview
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskReviewTest.java::resubmitAfterSuccessionToFounderUsesCurrentOwnerSelfReview
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskServiceTest.java::topLevelCreatesInProgress
- Assertion scope: 计划断言：按当前审核人身份允许审核，不因关联人/历史创建人/根身份条款否决；仍须通过任务查看和状态校验

### Requirement: 日志条资源停用但保留历史数据

#### Scenario: 历史资源不能恢复业务入口

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/RolePermissionTest/RolePermissionMysqlTest.java::legacyResourceRemainsStoredButCannotBeConfiguredOrEvaluated
- Assertion scope: `jrpc` 行仍以 `disabled=true` 保留（计数为 1）；`configure("mng:view:jrpc")` 返回 400，`PermissionResource.valueOf("jrpc")` 抛 `IllegalArgumentException`，不可恢复为活动资源。

### Requirement: 评论授权不授予高职位代删

#### Scenario: 本人评论

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/integration/AnnotationMysqlTest.java::commentsRemainReadableAndHaveNoDeletionEndpointForAnyRole
  - [X] pandora_server/src/com/pandora/server/tests/CommentTest/CommentAppendOnlyContractTest.java::controllerServiceRepositoryAndEntityDoNotExposeDeletionOrRestoreCapabilities
- Assertion scope: 评论可读可发，但作者、管理员、创始人的 DELETE 均 404 且无 `canDelete` 能力；契约测试确认 Controller/Service/Repository/Entity 与旧路由均无删除或恢复方法。

### Requirement: 标签定义管理与目标标记分别授权

#### Scenario: 管理与选择分离

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/integration/AnnotationMysqlTest.java::definitionsAreFounderOnlyAndValidated
  - [X] pandora_server/src/com/pandora/server/tests/integration/AnnotationMysqlTest.java::targetResponsesIncludeFreshOrderedTags
  - [X] pandora_server/src/com/pandora/server/tests/TagTest/TagServiceTest.java::selectedRejectsActorWithoutTargetViewPermission
- Assertion scope: 非创始人（含管理员）标签 create/edit/delete 全 403，创始人可建；管理员为目标创建者时可给进行中任务增标签，详情与列表 tags 同步反映且按选择顺序返回。`selectedRejectsActorWithoutTargetViewPermission` 补选择侧的拒绝分支：员工对日志目标没有查看权时读取已选标签返回 `FORBIDDEN`/403，且不读取标签仓储，证明“读取已选标签继承目标查看权限”与标签定义管理权限相互独立。该用例的 Mock 范围为：`RolePermissionRepository` 返回员工 `hie:view:jrnl`、`UserFactsPort` 返回日志创建人且下属集合为空、`EntityManager` 返回目标日志；`TargetAccess`/`JournalAccess` 使用真实权限判定，标签仓储为 Mock 并断言零交互。该用例不验证管理员可增删标签的正向路径，正向路径由上述 MySQL 用例覆盖；也不以 HTTP 状态码为断言对象。

### Requirement: 管理端仅允许当前在职管理员准入

#### Scenario: 员工以有效凭据登录管理端

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AuthControllerTest.java::nonAdminsCannotLoginToWeb
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AuthServiceTest.java::employeeCannotLoginToAdminConsole
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/FrontendCredentialFlowMysqlTest.java::realSessionsConnectBusinessFlowsAndAreRevokedAfterPasswordResetAndLogout
- Assertion scope: 所有已认证职位中仅管理员获得 `GRANTED` Web 会话；其他职位返回 `403`、`adminAdmission=DENIED` 且不签发令牌；员工的员工端登录保持 `NOT_APPLICABLE`；真实 HTTP 流程中管理员会话可访问 `/api/admin/auth/me`，员工登录管理端被拒但员工端资料可用。

#### Scenario: 职位变化不使管理端会话失效

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AuthControllerTest.java::demotedAdminCannotRestoreWebSession
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AuthServiceTest.java::positionChangeDeniesAdminSession
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/FrontendCredentialFlowMysqlTest.java::realSessionsConnectBusinessFlowsAndAreRevokedAfterPasswordResetAndLogout
- Assertion scope: 管理员降为员工后，旧 Web 会话在 `/api/admin/auth/me`、`/api/users/active-count` 及会话校验中均返回 `403 DENIED`，不能凭旧会话继续访问。
- Coverage note: 场景名保留旧锚点；当前规格正文要求失权后拒绝准入，断言以该行为为准。

#### Scenario: 凭据错误与停用账号仍被拒绝

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AuthControllerTest.java::adminLoginFailuresAreIndistinguishable
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AuthServiceTest.java::credentialFailuresAreIndistinguishable
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AuthServiceTest.java::invalidOrDisabledCredentialsNeverReadPosition
- Assertion scope: 未知账号、错误密码与停用账号返回同一 `401 UNAUTHENTICATED`、同一文案，不返回 `adminAdmission` 或会话数据；失败路径不读取职位。

#### Scenario: 资源权限矩阵保持不变

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/CustomerTest/CustomerHttpTest.java::founderAndRelatedAdminHttp
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/FrontendCredentialFlowMysqlTest.java::adminBusinessDenialKeepsWebAdmission
- Assertion scope: 管理员用合法 `name` + `customerType=ENTERPRISE` 请求 `POST /api/customers` 返回 `403 FORBIDDEN`，错误字段不含 `adminAdmission`；同一真实 Web 会话随后访问 `/api/admin/auth/me` 仍成功，业务拒绝不等同于准入拒绝。
- Coverage note: `CustomerHttpTest` 使用测试认证令牌覆盖资源矩阵；新增真实会话用例覆盖准入保持。

### Requirement: Web 准入不赋予额外服务权限

#### Scenario: 员工登录与受限服务

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/FrontendCredentialFlowMysqlTest.java::realSessionsConnectBusinessFlowsAndAreRevokedAfterPasswordResetAndLogout
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/FrontendCredentialFlowMysqlTest.java::adminBusinessDenialKeepsWebAdmission
- Assertion scope: 员工端令牌访问 `/api/admin/auth/me` 被拒，但可访问 `/api/profile`；管理员 Web 会话创建客户仍被资源权限拒绝，随后管理端准入检查仍成功；登录成功不扩大业务权限。
- Coverage note: 员工端受限服务由员工端资料与管理员会话路径分别覆盖，未穷举所有资源操作。

### Requirement: 操作审计资源只读且仅管理员可查看

#### Scenario: 管理员读取审计

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AdminAuditLogTest/AuditLogApiTest.java::adminUsesMngViewAudt
  - [X] pandora_server/src/com/pandora/server/tests/AdminAuditLogTest/AuditLogApiTest.java::invalidDateRangeAndUnknownFilterReturn400
- Assertion scope: 管理员请求 `/api/audit-logs` 得 200、items 精确命中筛选且 page/size 为 0/20；接口自身的日期区间、action/targetType、size/page 约束仍返回 400 VALIDATION_FAILED 并指明字段。

#### Scenario: 非管理员被拒

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AdminAuditLogTest/AuditLogApiTest.java::founderAndOtherRolesDeniedByAudt
  - [X] pandora_server/src/com/pandora/server/tests/AdminAuditLogTest/AuditLogApiTest.java::nonAdminGetsForbiddenWithoutTotal
- Assertion scope: FOUNDER/DEPARTMENT_HEAD/TEAM_LEAD/EMPLOYEE 一律 403 `FORBIDDEN`，`data` 为空且 `data.total` 不存在，无记录数泄露。

#### Scenario: 无审计写入口

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AdminAuditLogTest/AuditLogApiTest.java::audtHasNoWriteResource
  - [X] pandora_server/src/com/pandora/server/tests/AdminAuditLogTest/AuditLogApiTest.java::noMutationEndpointIsExposed
- Assertion scope: `audt` 只有 `view` 资源、未配置 `edit`（缺省拦截），接口层不存在任何增改或删除审计的变更端点。

### Requirement: 同一请求批量权限判定复用单项规则且每资源一次

#### Scenario: 批量与单项权限对照一致

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationApiMysqlTest.java::batchResourcePermissionsMatchSingleRuleResultsAcrossRolesAndFacts
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskPermissionTest.java::personAndDepartmentAnchorUnion
  - [X] pandora_server/src/com/pandora/server/tests/CustomerTest/CustomerPermissionMysqlTest.java::founderSeesAllAndRelatedUserIsReadOnly
- Assertion scope: `batchResourcePermissionsMatchSingleRuleResultsAcrossRolesAndFacts` 对创始人、团队长、任务负责人、有效关联人与无关员工，逐项对照 `TaskPermission.canView`/`viewBatch`、`TargetAccess.canView`/`viewBatch`（任务与日志）、`JournalAccess.can`/`viewBatch`、`CustomerOperations.canView`/`canViewBatch`，并覆盖部门归档、日志停用、任务负责人 `app_user.status='DISABLED'`、客户授权撤销及 `managementCriterion` 复用下的 `canManage` 单项/预取准则一致。既有测试 `personAndDepartmentAnchorUnion` 验证人员/部门组织锚点并集单项结果，`founderSeesAllAndRelatedUserIsReadOnly` 验证创始人全量/关联人员只读与写操作拒绝。
- Coverage note: 批次对照覆盖创始人、团队长、员工及关联/非关联视角，未单列管理员与部门老总角色；对象级客户对照调用 `CustomerOperations.canView`/`canViewBatch`，未在本方法直接对照 `TargetAccess` 的 `CUSTOMER_LIAISON` 单项/批量返回值（由通知对接场景间接覆盖）。

#### Scenario: 同请求同资源只判定一次

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationApiMysqlTest.java::sameResourcePermissionEvaluatedOncePerRequestAndNextRequestReevaluates
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationApiMysqlTest.java::unreadPermissionQueryCountScalesWithDistinctResourcesAndChunksNotDuplicates
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationDeliveryRulesTest.java::readBatchTaskViewScopeResolvesActorOnce
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationDeliveryRulesTest.java::departedOrBlindRecipientsAreDenied
- Assertion scope: `sameResourcePermissionEvaluatedOncePerRequestAndNextRequestReevaluates` 断言同一任务两条事件下任务、有效关联、`role_permission` 各一次批量 SQL；`unreadPermissionQueryCountScalesWithDistinctResourcesAndChunksNotDuplicates` 以重复同资源通知对照基线断言查询总数与任务/有效关联/准则次数不增，500/501 分块仅使任务与有效关联集合查询按块增加，并断言多对接记录列表及空列表的 `from role_permission` 总数均为 3；`readBatchTaskViewScopeResolvesActorOnce` 断言同一 `ReadBatch` 重复取 `taskViewScope()` 只调用一次 `viewScopeWithCriterion` 且不走逐次 `viewCriterion`/`viewScope`；`departedOrBlindRecipientsAreDenied` 作为单项路径不在职/无查看权拒绝回归。
- Coverage note: 去重以 Hibernate SQL 次数和批次缓存调用断言，未直接统计每次 `TargetAccess.canView` 或 `CustomerOperations.canManage` 方法调用次数；`from role_permission` 仅断言总数 3，未按准则实体名分别核对。组织快照 `JdbcTemplate` 查询与 `@Primary TestUsers` 的用户事实读取不在 SQL 检查器计数内。

#### Scenario: 权限配置变化后下一请求生效

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationApiMysqlTest.java::nextRequestPicksUpPermissionConfigurationAndAuthorizationChanges
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationApiMysqlTest.java::customerLiaisonRequestEligibilityReadFromCurrentFacts
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationApiMysqlTest.java::sameResourcePermissionEvaluatedOncePerRequestAndNextRequestReevaluates
- Assertion scope: `nextRequestPicksUpPermissionConfigurationAndAuthorizationChanges` 在请求间将 `role_permission` 任务查看准则改为 `stp:view:task` 后断言列表排除与详情 403、恢复后重新可见；停用/恢复任务所属部门断言列表与详情同步变化；撤销/恢复客户授权断言对接结果通知的列表与详情同步变化。`customerLiaisonRequestEligibilityReadFromCurrentFacts` 断言创始人角色降级后对接请求从列表排除；`sameResourcePermissionEvaluatedOncePerRequestAndNextRequestReevaluates` 断言 `role_permission` 改为 `stp` 后下一请求未读/列表归零、详情 403，恢复配置后未读重新计入。
- Coverage note: 覆盖 `role_permission` 配置、部门状态归档/恢复与客户授权撤销/恢复的下一请求生效；未直接覆盖人员调岗、组织关系变化或 `app_user` 在职/离职/复职状态变更；通知读取路径的用户事实移除/恢复见 `backend--notification` 对应场景，其使用 `@Primary TestUsers` 内存事实。

## 缺口汇总
1. `mng:view:user` 的实体字符串未被断言：矩阵用例只比对 criterion 枚举与三列取值，未验证记录两端名称的拼接形式。
2. 替身矩阵仅比对 `task`/`team` 两列：`FakePermissionCriteria`/`MatrixRolePermissions` 手抄的 `user`、`jrnl`、`dept`、`airp`、`goal`、`audt` 六列与 `V2__role_permissions.sql`、`V33__audit_permission.sql` 漂移无断言。
3. 管理员修改部门的成功路径缺失：只有 `修改部门：管理员遇不存在部门返回 404`，`mng:edit:dept` 的「改」侧无正向用例。
4. 「字段非法 + 无权」组合缺失：现有 `VALIDATION_FAILED` 用例均由有权操作者提交，未证明字段校验先于基准授权且不读目标。
5. 无权拒绝的多对象一致性缺失：无「对多个对象逐个提交同一无权操作、断言结果完全一致」的枚举断言。
6. `UNAUTHENTICATED` 与 `FORBIDDEN` 无成对断言：两个 code 分属不同用例，同一请求下「无效凭据 vs 有效凭据无权」无对照。
7. `airp` 用户直接增改报告被 `FORBIDDEN` 拦截的断言缺失：`stp` 只在种子层与结构层被证明。
8. 「管理端会话 + 修改他人任务被拒」与「登录 Web + 调用受限服务 + 403」两条端到端链路均无单用例覆盖。
9. 定位符维护风险：`RolePermissionMysqlTest`、`PermissionEvaluatorTest`、`AuditLogApiTest`、`AnnotationMysqlTest`、`OrganizationAccessEndToEndMysqlTest`、`OrganizationSubordinateSqliteTest` 无 `@DisplayName`，只能引用方法名，改名后本文件引用会失效。

### Requirement: 任命驱动角色与单一岗位

#### Scenario: 任命部门负责人

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::departmentCommands
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::teamCommands
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::organizationAuthorizationTopExcluded
- Assertion scope: 团队负责人调任另一部门负责人后旧团队槽为空，新部门/角色正确，团队为空；部门负责人跨部门调任团队长后旧部门槽为空，新部门、团队及角色正确；目标团队leaderId断言待补；管理员/创始人不能分配到部门/团队、任命为负责人或离职，字段和角色不变
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：同一事务释放其团队负责人槽与团队归属，角色变为部门老总、部门归属为 D，权限按新角色与组织事实生效；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 任命团队负责人

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::departmentCommands
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::teamCommands
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::organizationAuthorizationTopExcluded
- Assertion scope: 团队负责人调任另一部门负责人后旧团队槽为空，新部门/角色正确，团队为空；部门负责人跨部门调任团队长后旧部门槽为空，新部门、团队及角色正确；目标团队leaderId断言待补；管理员/创始人不能分配到部门/团队、任命为负责人或离职，字段和角色不变
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：同一事务释放其部门负责人槽并清空原团队状态，角色变为团队长、部门归属 D、团队归属 T，只保留一个负责人槽；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 人员资料不能改角色

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelJsonTest.java::forbiddenFieldsIncludingNullAreRejected
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelHttpTest.java::unknownAndRetiredFieldsFailBeforeServices
- Assertion scope: 资料角色/归属字段及组织leader字段即使null也拒绝，团队改属字段拒绝；部门归属命令的teamId/position/role/leaderId/extra即使null也400并定位字段；部门改名leaderId仅断言400，团队改名deptId仅断言403，服务无交互，服务无交互
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：请求按未知或只读字段拒绝，角色只能经组织任命变化；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 离任释放角色

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::departmentCommands
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::teamCommands
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::organizationAuthorizationTopExcluded
- Assertion scope: 团队负责人调任另一部门负责人后旧团队槽为空，新部门/角色正确，团队为空；部门负责人跨部门调任团队长后旧部门槽为空，新部门、团队及角色正确；目标团队leaderId断言待补；管理员/创始人不能分配到部门/团队、任命为负责人或离职，字段和角色不变
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：清除对应负责人槽，不再按旧负责人角色取得权限；离职用户保留归属字段但无成员、hier、负责人资格；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

### Requirement: 权限判断接口只读且单资源与集合同源

#### Scenario: 单资源与集合一致

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/RolePermissionTest/PermissionEvaluatorTest.java::singleSetParity
- Assertion scope: 计划断言：使用同一有效负责人/关联人人员锚点与部门组织锚点并集，单资源为 true 当且仅当该任务属于集合，分页 total 不因调用方向不同而改变

#### Scenario: 纯判断不写数据

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationReadOnlyNoRepairMysqlTest.java::readOnlyNoRepair
- Assertion scope: 计划断言：任务、负责人、关联、通知、用户、部门与团队数据均不变，不产生顺延、收件关系或审计副作用；非法负责人只安全拒绝/明确报错
- Coverage note: OrganizationReadOnlyNoRepairMysqlTest::readOnlyNoRepair 真实 MySQL 回归对 task/task_user/notification/notification_user/app_user/department/team/business_audit_log/task_version/role_permission 十张表做前后全行全列快照，覆盖有效/离职/跨部门 owner、真实 permission/tree/matrix/currentReviewer/list；通知服务仍为 C 边界 mock，非完整 A/C app 链。

#### Scenario: 两类锚点调用同一 hier 原语

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/RolePermissionTest/PermissionEvaluatorTest.java::hieSlfSemantics
  - [X] python -c "from pathlib import Path; t=Path('pandora_server/src/com/pandora/server/services/TaskPermission.java').read_text(encoding='utf-8'); e=Path('pandora_server/src/com/pandora/server/services/PermissionEvaluator.java').read_text(encoding='utf-8'); x=Path('pandora_server/src/com/pandora/server/tests/RolePermissionTest/PermissionEvaluatorTest.java').read_text(encoding='utf-8'); v=t.split('public boolean canView',1)[1].split('public boolean isCurrentResponsible',1)[0]; a=e.split('public static boolean allows',1)[1].split('public static boolean canAudit',1)[0]; assert 'departmentAnchorHit' in v and 'personAnchorHit' in v; assert 'case hie -> anchorOrSelf' in a and 'anchorHit.test(actor.id(), anchor.id())' in e and 'Role' not in a; assert 'hieSlfSemantics' in x and 'PermissionCriterion.hie' in x; print('static anchor contract OK')"
- Assertion scope: 计划断言：两者命中同一组织结构树原语；不出现 task 专属“创始人/老总直接允许”分支，也不以部门目录查看权冒充任务 hier

#### Scenario: 脏数据读取不修复

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/RolePermissionTest/PermissionEvaluatorTest.java::singleSetParity
- Assertion scope: 计划断言：返回安全拒绝或明确异常，不自动写负责人、部门、槽位、关系或通知；修复必须走显式组织事实修正/迁移

#### Scenario: 已完成失效负责人不阻断有效锚点

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskPermissionTest.java::completedHistoricalResponsibleUsesCurrentVisibility
- Assertion scope: 计划断言：已完成负责人历史事实不被判脏数据，按既有锚点并集计算查看；失效负责人及其新上级不由该人员锚点获权；读取不改负责人
