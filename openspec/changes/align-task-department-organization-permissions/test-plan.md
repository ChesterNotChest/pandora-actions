# Test Plan

## backend--department

### Requirement: 部门记录标识名称与负责人

#### Scenario: 部门有负责人

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/DepartmentServiceTest.java::adminCreatesDepartment
  - [ ] pandora_server/src/com/pandora/server/tests/DepartmentControllerTest.java::detailCarriesLeaderName
- Assertion scope: 该部门记录中包含其标识、名称与负责人
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 负责人引用有效用户

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/DepartmentServiceTest.java::createDepartmentWithUnknownLeaderIsRejected
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationBusinessIntegrationTest.java::authorizationAndUnknownLeaderNeverWrite
- Assertion scope: 拒绝写入并报告该用户不存在，已有部门记录不被修改
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 负责人职位不是部门老总

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/DepartmentServiceTest.java::createDepartmentRejectsNonDepartmentHeadLeaders
  - [ ] pandora_server/src/com/pandora/server/tests/DepartmentServiceTest.java::updateDepartmentRejectsNonDepartmentHeadLeader
- Assertion scope: 返回 `VALIDATION_FAILED`（HTTP 400）并指明 `leaderId`，不写入部门；合法在职普通成员或现任其他负责人可经任命调任并派生部门老总角色；已离职/不存在用户按引用存在性返回 `NOT_FOUND`
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 未指定负责人

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/DepartmentServiceTest.java::createDepartmentWithoutLeaderIsAllowed
  - [ ] pandora_server/src/com/pandora/server/tests/DepartmentServiceTest.java::detailWithoutLeaderHasNoFabricatedName
- Assertion scope: 操作成功，部门负责人为空；该空值不使任何非管理员或创始人自动获得该部门的维护范围
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 负责人任命不改变职位

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserAffiliationSqliteTest.java::positionLimitUsesMemberUpperBoundAndExactLeaderFacts
- Assertion scope: 其角色按任命变为部门老总，旧负责人槽位被清空；不存在“任命不改职位”的独立职位编辑路径
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

### Requirement: 创始人创立部门并任命负责人

#### Scenario: 创始人创立部门

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/DepartmentServiceTest.java::adminCreatesDepartment
  - [ ] pandora_server/src/com/pandora/server/tests/DepartmentServiceTest.java::departmentHeadCannotCreateDepartment
- Assertion scope: 该部门存在，被任命者成为该部门负责人并取得部门老总角色
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 管理员指定不合法负责人也不是豁免

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/DepartmentServiceTest.java::createDepartmentRejectsNonDepartmentHeadLeaders
- Assertion scope: 返回 `VALIDATION_FAILED`（HTTP 400）并指明 `leaderId`，不因全局能力放行；合法在职普通成员或现任其他负责人可调任并释放原槽位；已离职/不存在用户按 `NOT_FOUND` 处理
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

### Requirement: 部门任命锁后使用最新用户与槽位事实

#### Scenario: 锁后职位不合格被拒

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserDepartureCascadeSqliteTest.java::positionChangeHoldingLockForcesAppointmentToSeeLatestRole
- Assertion scope: 已离职返回 `NOT_FOUND`，管理员/创始人返回 `VALIDATION_FAILED(leaderId)`；若只是已有其他负责人槽位，则释放原槽位后完成调任，不保存半写
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

### Requirement: 离职清空部门负责人并保留部门

#### Scenario: 任命先提交时离职清空负责人

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserDepartureCascadeSqliteTest.java::organizationWritesCommittedBeforeDepartureAreCleaned
  - [ ] pandora_server/src/com/pandora/server/tests/UserDepartureCascadeSqliteTest.java::disableCascadesAllReferencesAndKeepsEntities
- Assertion scope: 离职看到该负责人引用并将其置空，部门记录与离职用户归属字段保留
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

### Requirement: 部门逻辑删除递归清理组织归属

#### Scenario: 删除含团队的部门

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/DepartmentServiceTest.java::deleteDepartmentCascadesToSubordinateTeams
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationBusinessIntegrationTest.java::cascadeSoftDeletePreservesRelationsAndOtherDepartment
  - [ ] pandora_server/src/com/pandora/server/tests/RelationLifecycleSqliteTest.java::departmentDeletionDisablesMembershipsOfItsTeams
  - [ ] pandora_server/src/com/pandora/server/tests/RelationLifecycleSqliteTest.java::invalidDepartmentIdDoesNotDisableUnrelatedMembership
- Assertion scope: 部门及下属团队标记失效，不再计入有效组织数；全部成员的部门、团队归属与负责人槽位清空；组织、人员和历史关系行保留，任务、日志及其既有数据不变；失败整体回滚，重复操作不产生额外写入
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

## backend--role-permission

### Requirement: 放行准则的语义

#### Scenario: 拦截准则

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskPermissionTest.java::拦截准则：即便是自己的任务或已关联的任务也拒绝
  - [ ] pandora_server/src/com/pandora/server/tests/PermissionEvaluatorTest.java::criterionSeparatesDirectAndAssociatedUsers
- Assertion scope: 该操作一律被拒绝，不因该用户与资源的关系而放行
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 资源本身关联人准则

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskPermissionTest.java::创建者准则：只认创建者，关联人不因 crt 放行
  - [ ] pandora_server/src/com/pandora/server/tests/DepartmentServiceTest.java::修改部门：部门老总改自己负责的部门被放行
- Assertion scope: 只比较该表规定的资源本身关联人，经成员关联产生的关联人不被放行；任务比较创建者，部门与团队比较负责人，且组织树只提供当前有效负责人事实
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

### Requirement: hier 由组织树锚点向上命中

#### Scenario: 职位较低且不在同一团队

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationSubordinateSqliteTest.java::departmentIncludesDirectAndBothTeamMembersButNotOtherDepartment
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationAccessEndToEndMysqlTest.java::真实 MySQL：生产 UserFactsAdapter 精确解析三类组织范围
- Assertion scope: 该员工仍是下级；其他部门的员工不是下级
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 团队长只管理本人团队员工

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationSubordinateSqliteTest.java::teamLeadExcludesOtherTeamEvenInSameDepartment
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationAccessEndToEndMysqlTest.java::真实 MySQL：生产 UserFactsAdapter 精确解析三类组织范围
- Assertion scope: 只有本人负责团队内具有有效成员关系的员工算下级；同部门或单纯职位较低不构成授权
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 多组织与失效关系

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationSubordinateSqliteTest.java::multipleDepartmentsAreUnionAndRevokedRelationsDoNotAuthorize
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationSubordinateSqliteTest.java::leadershipMembershipAndStatusChangesRevokeImmediately
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationAccessEndToEndMysqlTest.java::真实 MySQL：组织外关联或撤销关系时详情可读但 reviewEligible=false
- Assertion scope: 下级只按当前有效结构树判定，不保留曾隶属的多个组织，也不因曾经可见保留资格
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 同级不算下级

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/PermissionEvaluatorTest.java::hierarchyRequiresScopedFactsAndDoesNotIncludePeers
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationAccessEndToEndMysqlTest.java::真实 MySQL：任务列表、详情与审核按组织范围放行或拒绝
- Assertion scope: 二者同级，不互为下级；同等层级之间不能仅凭职位数值产生 hier 路径
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 人员锚点自身及上级命中

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/PermissionBoundaryContractTest.java::testHierPersonAnchorMatchesSelfAndAncestors
- Assertion scope: 命中该员工本人及其实际有效结构树祖先；是否经过团队、部门节点由其真实归属决定，不为候选池或部门直属成员虚构团队路径，不命中无关分支
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 部门直属成员的上级集合

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationSubordinateSqliteTest.java::departmentIncludesDirectAndBothTeamMembersButNotOtherDepartment
- Assertion scope: 上级集合仅包含 D 的有效部门负责人及创始人、管理员；D 下各团队负责人、其他部门负责人和普通同事均不在该集合
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 候选池成员的上级集合

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/PermissionBoundaryContractTest.java::testPoolPersonAnchorHasOnlyTopLevelSuperiors
- Assertion scope: 该人员具有顶层直属成员锚点，上级集合仅包含创始人和管理员；任何部门负责人、团队负责人均不在该集合；本人仍可按人员锚点自身命中，离职人员不得以空归属取得该路径
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 团队成员的上级集合与部门定位等价

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationSubordinateSqliteTest.java::teamLeadExcludesOtherTeamEvenInSameDepartment
  - [ ] pandora_server/src/com/pandora/server/tests/PermissionBoundaryContractTest.java::testTeamMemberDepartmentPathsResolveSameSuperiors
- Assertion scope: 上级集合仅包含 T 的有效团队负责人、D 的有效部门负责人及创始人、管理员；按 T 所属部门或员工所属部门定位得到完全相同的集合；D 内其他团队负责人、其他部门负责人和普通同事均不在集合，空缺或离职的负责人均跳过
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 组织锚点命中负责人与上级

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/PermissionBoundaryContractTest.java::testHierOrganizationAnchorsHitResponsibleNodes
- Assertion scope: D 锚点命中 D 的当前有效负责人、创始人与管理员；T 锚点命中 T 的当前有效负责人及其上方的 D 负责人、创始人与管理员；均不命中普通成员或无关分支负责人，任一空缺或离职的负责人均不命中
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 根同级人员锚点不互为上级

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/PermissionBoundaryContractTest.java::testHierRootPeersDoNotIncludeEachOther
- Assertion scope: 创始人路径不命中同级管理员，管理员路径也不命中同级创始人；以部门节点为锚点时二者均命中
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 权限组与职位枚举不产生路径

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/PermissionBoundaryContractTest.java::testHierIgnoresPermissionGroupOnly
- Assertion scope: 不因职位数值、权限组名称或部门目录可见性取得 hier；不新增第二棵权限树或缓存授权图
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

### Requirement: 组织归属不得包含高于组织层级的人员

#### Scenario: 部门老总不能成为团队成员或负责人

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserTeamServiceTest.java::团队成员职位上限为团队长：高位目标400且零写，低职位允许
  - [ ] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::创建团队：非团队长不能作为负责人，失败零写
- Assertion scope: 服务端先释放其部门负责人槽位：普通成员栈派生员工，团队负责人槽派生团队长；不得同时保留部门负责人与团队负责人/成员身份
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 创始人不能被纳入部门

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserDepartmentServiceTest.java::新增：部门成员职位上限为部门老总，高位目标400且零写，低职位允许
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationBusinessIntegrationTest.java::highLevelTargetsReturn400AndDepartmentHeadKeepsOwnScope
- Assertion scope: 服务端拒绝写入，该用户的全局权限不构成合法归属依据
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 部门负责人职位必须对应

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/DepartmentServiceTest.java::创建部门：非部门老总不能作为负责人，失败零写
  - [ ] pandora_server/src/com/pandora/server/tests/DepartmentServiceTest.java::修改部门：非部门老总不能作为负责人，失败零写
- Assertion scope: 返回 `VALIDATION_FAILED`，不写入部门负责人；合法在职普通成员或现任其他负责人可经任命调任并派生部门老总角色；已离职/不存在用户按引用存在性拒绝
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 团队负责人职位必须对应

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::创建团队：非团队长不能作为负责人，失败零写
  - [ ] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::修改团队：非团队长不能作为负责人，失败零写
- Assertion scope: 返回 `VALIDATION_FAILED`，不写入团队负责人；合法在职成员（含现任部门老总/其他负责人）可经调任释放原槽位并派生团队长角色；已离职/不存在用户按引用存在性拒绝
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 合法层级仍须有操作权限

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserTeamServiceTest.java::团队长不能维护其他负责人所负责的团队，即使同部门
  - [ ] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::修改团队：团队长不能修改其他团队
- Assertion scope: 即使目标人员符合团队层级，仍按组织范围拒绝操作
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

### Requirement: 权限判断接口只读且单资源与集合同源

#### Scenario: 单资源与集合一致

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/PermissionBoundaryContractTest.java::testTaskPermissionQueriesArePureAndScopeConsistent
- Assertion scope: 两者使用同一当前组织事实、资源锚点和业务约束；单资源允许当且仅当集合包含该对象，分页与计数同源
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 纯判断不写数据

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/PermissionBoundaryContractTest.java::testTaskPermissionQueriesArePureAndScopeConsistent
- Assertion scope: 任务、关联、通知、用户、部门与团队数据均不变，不产生接管关系、收件关系或审计副作用
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 两类锚点调用同一 hier 原语

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/PermissionBoundaryContractTest.java::testTaskVisibilityUsesOneAnchorPrimitive
- Assertion scope: 两类锚点调用同一组织结构树原语，命中自身及有效祖先；不复制资源专属层级算法，不因目录查看权而放行，不确定任务额外锚点组合
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

### Requirement: 任命驱动角色与单一岗位

#### Scenario: 任命部门负责人

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/PermissionBoundaryContractTest.java::testAppointmentDerivesRoleAndReleasesPriorSlot
- Assertion scope: 该用户角色变为部门老总、部门归属为 D、原团队或负责人槽位被清空，权限按新角色与组织事实生效
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 任命团队负责人

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/PermissionBoundaryContractTest.java::testAppointmentDerivesRoleAndReleasesPriorSlot
- Assertion scope: 该用户角色保持团队长、部门归属为 D、团队归属为 T，原其他部门/团队负责人槽位被清空
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 人员资料不能改角色

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/PermissionBoundaryContractTest.java::testAppointmentDerivesRoleAndReleasesPriorSlot
- Assertion scope: 请求按未知或只读字段拒绝，角色只能经组织任命变化
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 离任释放角色

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/PermissionBoundaryContractTest.java::testAppointmentDerivesRoleAndReleasesPriorSlot
- Assertion scope: 其负责人槽位清空，不再按旧负责人角色取得权限；离职用户保留归属字段但不参与成员、hier 或负责人资格判断
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

## backend--task

### Requirement: 任务以总体为单位持久化

#### Scenario: 一条任务的完整记录

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskLifecycleContractTest.java::taskRecordKeepsNameCreatorTimesAllDayAndStatus
  - [ ] pandora_server/src/com/pandora/server/tests/TaskSchemaContractTest.java::任务表与实体没有来源、进度、优先级列，状态检查含五态
- Assertion scope: 其名称、创建者、所属部门、开始时间、结束时间、全天标记与状态均被记录
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 完成时间

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskCloseReviewTest.java::approvalClosesOnlyAfterReviewAndPreservesRelations
  - [ ] pandora_server/src/com/pandora/server/tests/TaskCloseReviewTest.java::rejectionRestoresExecutionAndAllowsAnotherRequest
  - [ ] pandora_server/src/com/pandora/server/tests/TaskLifecycleContractTest.java::closureApprovalRecordsFixedClockInstant
- Assertion scope: 其完成时间被记录为该任务从进行中转为「已关闭」的时刻，审核驳回只记录为已驳回，不记录完成时间
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

### Requirement: 任务所属部门在创建时固定

#### Scenario: 创建固定部门

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::testTaskDepartmentFixedAndRequired
- Assertion scope: 任务所属部门仍为 D，创建人仍是原创建者，任务不随人移动
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 编辑不能改部门

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::testTaskDepartmentFixedAndRequired
- Assertion scope: 返回 `VALIDATION_FAILED` 或拒绝该字段，任务部门、创建人及既有关系不变
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 无部门普通人员被拒

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::testTaskDepartmentFixedAndRequired
- Assertion scope: 返回 `VALIDATION_FAILED(department)`，不创建任务，不产生无部门任务
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

## backend--team

### Requirement: 团队记录标识名称与负责人

#### Scenario: 团队记录含可空负责人

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::创建团队：负责人缺省或为 null 时允许暂不任命
  - [ ] pandora_server/src/com/pandora/server/tests/TeamControllerTest.java::创建：未提供负责人时允许暂不任命
- Assertion scope: 该团队记录中包含其标识、名称、所属部门与可为空的负责人字段
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 负责人引用有效用户

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::创建团队：负责人不存在时拒绝
- Assertion scope: 拒绝写入并报告该用户不存在，已有团队记录不被修改
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 负责人职位不是团队长

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::创建团队：非团队长不能作为负责人，失败零写
  - [ ] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::修改团队：非团队长不能作为负责人，失败零写
- Assertion scope: 返回 `VALIDATION_FAILED` 并指明 `leaderId`，不写入团队；合法在职员工、现任部门老总或其他负责人可经调任释放原槽位并派生团队长；已离职/不存在用户按 `NOT_FOUND` 处理
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 部门老总不能兼任团队负责人

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::创建团队：非团队长不能作为负责人，失败零写
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationBusinessIntegrationTest.java::highLevelTargetsReturn400AndDepartmentHeadKeepsOwnScope
- Assertion scope: 在同一事务先释放其原部门负责人槽位，再设置新团队及所属部门并派生团队长角色；不得兼任，失败整体回滚
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

### Requirement: 团队归属一个部门

#### Scenario: 团队具有明确部门

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::创建团队：缺少所属部门时拒绝，并指明字段
  - [ ] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::创建团队：部门不存在时拒绝
  - [ ] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::创建团队：部门老总遇不存在部门先 FORBIDDEN，不泄露 404
- Assertion scope: 必须指定一个已存在部门；缺失部门引用返回 VALIDATION_FAILED；不存在的部门对无条件授权者返回 NOT_FOUND、对目标依赖授权者返回 FORBIDDEN，均不写入团队
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 负责人有多个部门关系

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::testTeamUsesExplicitDepartmentNotLeaderAffiliation
- Assertion scope: 迁移后只保留一个当前有效部门，且必须等于团队所属部门；团队仍按自身所属部门确定唯一归属，不复制历史关系
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 创建团队与移除负责人部门关系并发交错

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationInvariantConcurrencySqliteTest.java::并发交错：移除先持锁→创建等待并看到已移除关系，最终无团队
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationInvariantConcurrencySqliteTest.java::并发交错：创建先持锁→移除等待并看到团队负责人，最终保留关系且拒绝移除
- Assertion scope: 两条路径按同一部门/用户锁串行；后进入者看到已提交状态，不得留下负责人不属于部门的团队
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 禁止团队改属

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::修改团队：请求携带部门标识按改属拒绝，管理员也不例外
  - [ ] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::修改团队：团队长不能改属
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationBusinessIntegrationTest.java::departmentHeadAndTeamAssignmentBoundaries
- Assertion scope: 返回 `FORBIDDEN`，团队所属部门及现有关系保持不变
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

### Requirement: 团队负责人及成员受组织层级与任命约束

#### Scenario: 不合法负责人被拒绝

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::创建团队：非团队长不能作为负责人，失败零写
  - [ ] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::修改团队：非团队长不能作为负责人，失败零写
- Assertion scope: 返回 `VALIDATION_FAILED`（HTTP 400）并指明 `leaderId`，不返回 `FORBIDDEN`，不写入团队；合法在职员工、现任部门老总或其他负责人可经调任释放原槽位并派生团队长
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 管理员指定不合法负责人也被拒绝

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::创建团队：非团队长不能作为负责人，失败零写
  - [ ] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::修改团队：非团队长不能作为负责人，失败零写
- Assertion scope: 同样返回 `VALIDATION_FAILED`，不因管理员全局能力而放行；现任部门老总可释放原部门槽位后调任团队长
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 负责人任命不改变职位

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::testAppointmentDerivesTeamLeadRole
- Assertion scope: 其角色按任命变为团队长并取得团队维护权限；不存在“任命不改角色”的独立职位编辑路径
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 负责人为空不扩大维护范围

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::testLeaderlessTeamRejectsNonAdminMaintenance
- Assertion scope: 拒绝该操作，不因负责人为空而视为其负责人
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 目标不存在仍为 404

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::创建团队：负责人不存在时拒绝
- Assertion scope: 仍返回 `NOT_FOUND`（HTTP 404），不因负责人层级校验改为 400
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

### Requirement: 部门负责人创建团队并任命负责人

#### Scenario: 部门老总维护下属团队长

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::修改团队：部门老总可在本人负责部门内任命负责人
  - [ ] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::创建团队：负责人已属该部门时写入成功
- Assertion scope: 允许操作，目标为合法在职成员时任命成功并派生团队长角色，同时清空其原负责人槽位与不一致归属
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 越出本部门被拒绝

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::创建团队：部门老总不能在别人负责的部门下建团队
  - [ ] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::修改团队：部门老总不能修改其他部门团队
- Assertion scope: 返回 FORBIDDEN，团队及负责人保持原值
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 团队长不能自行任命或改属

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::创建团队：团队长基准无权时先 FORBIDDEN，不读部门
  - [ ] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::修改团队：团队长改任负责人被拒绝，不查询目标用户
  - [ ] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::修改团队：团队长清空负责人被拒绝
  - [ ] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::修改团队：团队长不能改属
  - [ ] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::修改团队：团队长不能修改其他团队
- Assertion scope: 拒绝该操作，不以其为现任负责人而放行
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 团队长修改本人负责团队名称

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::修改团队：团队长可改本人负责团队名称，负责人未变不按任命拒绝
- Assertion scope: 允许修改名称，负责人与所属部门保持原值；不因修改端点同时承载负责人字段而按任命拒绝
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

### Requirement: 团队业务异常按统一错误族映射

#### Scenario: 团队失败按操作条件映射

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::创建团队：缺少所属部门时拒绝，并指明字段
  - [ ] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::创建团队：部门不存在时拒绝
  - [ ] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::创建团队：员工被拦截，不因其关联部门而放行
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationBusinessIntegrationTest.java::cascadeDatabaseFailureRollsBackDepartmentAndTeam
- Assertion scope: 返回对应稳定 code 和 HTTP 状态，并保持所列数据效果
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 员工创建被拦截

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::创建团队：员工被拦截，不因其关联部门而放行
  - [ ] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::创建团队：员工基准无权时先 FORBIDDEN，不读部门
- Assertion scope: 返回 `FORBIDDEN`，不因其关联部门或团队而放行
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 负责人不存在拒绝写入

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::创建团队：负责人不存在时拒绝
- Assertion scope: 返回 `NOT_FOUND`，不写入该团队，已有团队记录不被修改
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 字段非法先于授权

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TeamControllerTest.java::创建：团队名为空映射为 400
  - [ ] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::创建团队：缺少所属部门时拒绝，并指明字段
- Assertion scope: 返回 `VALIDATION_FAILED` 并指明字段，不进入目标读取或权限判定
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 基准无权不读目标

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::创建团队：员工基准无权时先 FORBIDDEN，不读部门
  - [ ] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::创建团队：团队长基准无权时先 FORBIDDEN，不读部门
  - [ ] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::修改团队：员工基准无权时先 FORBIDDEN，不读团队
  - [ ] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::readTeamsRejectsWithoutViewBeforeQuery
  - [ ] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::readTeamRejectsWithoutViewBeforeLookup
- Assertion scope: 先返回 `FORBIDDEN`，不读取部门或团队
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 部门老总遇不存在部门或团队

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::创建团队：部门老总遇不存在部门先 FORBIDDEN，不泄露 404
  - [ ] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::修改团队：部门老总遇不存在团队先 FORBIDDEN
- Assertion scope: 返回 `FORBIDDEN`，不泄露目标存在性
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 管理员遇不存在目标

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::修改团队：管理员遇不存在团队返回 404
  - [ ] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::创建团队：部门不存在时拒绝
- Assertion scope: 返回 `NOT_FOUND`，不写入团队
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 不合法负责人按校验失败处理

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::创建团队：非团队长不能作为负责人，失败零写
  - [ ] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::修改团队：非团队长不能作为负责人，失败零写
- Assertion scope: 返回 `VALIDATION_FAILED`（HTTP 400）并指明 `leaderId`，不返回 `FORBIDDEN`，不写入团队；合法在职员工、现任部门老总或其他负责人可调任；离职/不存在用户按 `NOT_FOUND` 处理
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 创建缺少部门

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TeamControllerTest.java::创建：缺少所属部门映射为 400，并指明字段
  - [ ] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::创建团队：缺少所属部门时拒绝，并指明字段
- Assertion scope: 返回 VALIDATION_FAILED，不创建团队
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

### Requirement: 团队任命锁后使用最新用户与槽位事实

#### Scenario: 锁后职位不合格被拒

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TeamMaintainerConcurrencyMysqlTest.java::testAppointmentUsesLockedCurrentUser
- Assertion scope: 已离职返回 `NOT_FOUND`，管理员/创始人返回 `VALIDATION_FAILED(leaderId)`；若只是现任部门老总或已有其他负责人槽位，则释放原槽位后完成团队调任，不保存半写
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

### Requirement: 离职清空团队负责人并保留团队

#### Scenario: 任命先提交时离职清空负责人

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserDepartureCascadeSqliteTest.java::离职一次清理：部门/团队关系、全部负责人引用清空，用户与组织记录保留
- Assertion scope: 离职看到该负责人引用并将其置空，团队记录与用户归属字段保留
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

### Requirement: 团队模块提供组织关系事实

#### Scenario: 分别提供组织事实

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationModuleFactsTest.java::团队存在、所属部门与负责人取自团队服务的窄事实
  - [ ] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::内部事实：读取有效团队不触发鉴权，且只返回窄记录
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationPortAdaptersTest.java::成员端口经团队服务取部门有效团队，再查本领域关系表
- Assertion scope: 得到显式所属部门、负责人、当前成员与历史关系，不把负责人自身归属复制成团队归属
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

### Requirement: 团队逻辑删除清理本层归属

#### Scenario: 团队删除清理在职与离职人员

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::logicalDeleteClearsCurrentAndFormerMemberTeamAffiliations
- Assertion scope: 团队失效，全部成员团队字段清空、部门字段保留，负责人槽位清空且现任负责人恢复员工角色；历史记录保留，部门与任务数据不变
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

### Requirement: 团队负责人单一槽位

#### Scenario: 改任清空旧槽位

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::testTeamLeaderSlotTransferReleasesPrior
- Assertion scope: 甲失去 T 的负责人槽位，乙取得 T 的负责人槽位，团队只有一个负责人
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 跨组织任命清空原槽位

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::testTeamLeaderSlotTransferReleasesPrior
- Assertion scope: 乙原团队负责人槽位被清空，乙只保留 T 的负责人槽位与归属
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

## backend--user

### Requirement: 用户记录职位联系信息与个人信息

#### Scenario: 用户的字段

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::readShapesCarryNoPassword
  - [ ] pandora_server/src/com/pandora/server/tests/UserControllerTest.java::detailExposesProfileFieldsWithoutAge
- Assertion scope: 返回姓名、身份证号、邮箱、生日、角色、单值部门/团队归属、电话号码、MBTI 与在岗状态，不含年龄字段
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 归属通过关系表表达

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserAffiliationSqliteTest.java::真实关系：详情只投影有效成员归属，停用关系/停用组织不返回，负责人事实单独给出
  - [ ] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::detailReturnsActiveAffiliationProjection
- Assertion scope: 归属以用户表当前单值字段为权威，历史关系行只作兼容读与审计，不返回多个有效归属
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 未登记身份信息

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::unregisteredIdentityFieldsStayNullInDetail
  - [ ] pandora_server/src/com/pandora/server/tests/UserControllerTest.java::detailWithoutIdentityFieldsKeepsThemNull
- Assertion scope: 详情中对应字段为空，而不是空串或占位值；画像上下文中的年龄显示「未填写」
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

### Requirement: 本人资料更新仅写三个字段

#### Scenario: 本人更新三个字段

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::blankTextClearsAndSelfUpdateKeepsBirthday
  - [ ] pandora_server/src/com/pandora/server/tests/UserControllerTest.java::blankTextClearsOverHttp
- Assertion scope: 只写这三个字段，其余字段（含生日、角色与归属）保持原值
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 本人资料提交不改变身份或职位

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::selfUpdateOffersNoPositionField
  - [ ] pandora_server/src/com/pandora/server/tests/UserRequestJsonContractTest.java::unknownFieldsOnSelfUpdateAreRejected
- Assertion scope: 整单返回 HTTP 400 与 `VALIDATION_FAILED`，三个可写字段也不写入；不得忽略未声明字段后继续保存
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 管理员本人资料入口同样受限

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserControllerTest.java::selfUpdateWithIdentityFieldsRejectsEntireRequest
- Assertion scope: 同样整单拒绝；改身份字段只能走管理端允许的姓名/身份证字段，角色与归属只能走组织任命/移动
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

### Requirement: 生命周期写入口在事务内锁定用户行

#### Scenario: 同一用户两个生命周期写串行

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserLifecycleLockSqliteTest.java::同一用户两事务串行；后进入者在锁后看到对方提交，不读到旧职位/状态
- Assertion scope: 后进入者在用户行锁上等待，取得锁后看到先提交事务的状态与槽位，不基于旧快照覆盖
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 锁必须在已有事务内

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserLifecycleLockSqliteTest.java::锁必须在已有事务内，MANDATORY 不退化为进程内锁
- Assertion scope: 取锁失败，不退化为进程内锁或静默空操作
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

### Requirement: 用户锁后使用数据库当前事实

#### Scenario: 锁后使用当前职位与状态

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserDepartureCascadeSqliteTest.java::职位变更持用户锁时任命等待，提交后按锁后新职位拒绝任命
  - [ ] pandora_server/src/com/pandora/server/tests/UserLifecycleLockSqliteTest.java::同一用户两事务串行；后进入者在锁后看到对方提交，不读到旧职位/状态
- Assertion scope: 取得锁后按已提交的状态、归属与槽位判定，不把锁前读到的旧值当作当前事实
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

### Requirement: 组织写锁序为用户、部门、团队

#### Scenario: 职位变更与任命串行

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserDepartureCascadeSqliteTest.java::职位变更持用户锁时任命等待，提交后按锁后新职位拒绝任命
- Assertion scope: 两者按同一用户行锁串行，后进入者按先提交的槽位与状态判定；产生多个负责人槽位时拒绝，均不留下半写状态
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

### Requirement: 共享锁不改变授权与团队长边界

#### Scenario: 团队长边界不变

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserTeamPermissionTest.java::团队长只在本人负责团队上放行
  - [ ] pandora_server/src/com/pandora/server/tests/UserTeamServiceTest.java::团队长不能维护其他负责人所负责的团队，即使同部门
- Assertion scope: 仍按 `backend--team` 返回 `FORBIDDEN`，共享用户锁不扩大其权限
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

### Requirement: 组织任命锁后按最新状态与槽位校验

#### Scenario: 离职持锁时任命等待

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserDepartureCascadeSqliteTest.java::离职持用户锁时部门任命等待，提交后按已离职负责人拒绝
  - [ ] pandora_server/src/com/pandora/server/tests/UserDepartureCascadeSqliteTest.java::离职持用户锁时团队任命等待，提交后按已离职负责人拒绝
- Assertion scope: 任命等待同一用户锁；离职提交后按已离职用户拒绝，不写入负责人
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

### Requirement: 职位集合与分层

#### Scenario: 职位取值

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::invalidPositionIsValidationFailure
- Assertion scope: 其角色为管理员、创始人、部门老总、团队长、员工其中之一
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 层级比较

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/PositionTest.java::levelsFollowTheDeclaredHierarchy
  - [ ] pandora_server/src/com/pandora/server/tests/UserAffiliationSqliteTest.java::真实关系：普通成员上限不变，负责人必须精确匹配且可空/可负责多个组织
- Assertion scope: 管理员与创始人同级；其余上下级只按组织树路径判定，不用职位数值额外放行
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 管理员与创始人仍是两个取值

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/PositionTest.java::adminAndFounderRemainDistinctValues
  - [ ] pandora_server/src/com/pandora/server/tests/BootstrapAdminRunnerTest.java::空库且配置完整：建立管理员，库中只有散列
  - [ ] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::invalidPositionIsValidationFailure
- Assertion scope: 管理员与创始人是两个独立取值，不合并
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

### Requirement: 人员新增与离职仅限管理员

#### Scenario: 管理员新增或办理离职

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::adminCreatesUserWithGeneratedPassword
  - [ ] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::disableKeepsRecord
- Assertion scope: 系统建立默认员工或执行离职（`DISABLED`），记录保留
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 非管理员新增或办理离职

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::createIsAdministratorOnly
  - [ ] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::nonAdminCannotDisableOrResetPassword
  - [ ] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::createIsAdministratorOnly
  - [ ] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::nonAdminCannotDisableOrResetPassword
- Assertion scope: 系统拦截该操作
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 删除即离职且无 DELETE

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::disableKeepsRecord
- Assertion scope: 后端不存在人员物理删除端点；顶层用户离职被拒绝并保持原状态
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

### Requirement: 完整的人员生命周期

#### Scenario: 覆盖完整生命周期

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/FrontendCredentialFlowMysqlTest.java::realSessionsConnectBusinessFlowsAndAreRevokedAfterPasswordResetAndLogout
  - [ ] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::adminCreatesUserWithGeneratedPassword
- Assertion scope: 覆盖录入、变更、离职与复职，不只是一个添加按钮
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 离职不删除记录

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::disableKeepsRecord
  - [ ] pandora_server/src/com/pandora/server/tests/UserDepartureCascadeSqliteTest.java::离职一次清理：部门/团队关系、全部负责人引用清空，用户与组织记录保留
- Assertion scope: 其记录被标记为 `DISABLED` 并保留，部门/团队字段保留但不再参与权限判断
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

### Requirement: 离职在同一事务置状态并清理组织引用

#### Scenario: 离职一次清理全部引用

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserDepartureCascadeSqliteTest.java::离职一次清理：部门/团队关系、全部负责人引用清空，用户与组织记录保留
- Assertion scope: 其状态为 `DISABLED`、负责人槽位全部为空、会话撤销；任务关联与通知历史保留，用户归属字段保留
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 中途失败整体回滚

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserDepartureCascadeSqliteTest.java::事务内注入失败：用户状态、部门/团队关系与负责人引用全部回滚
- Assertion scope: 事务回滚，用户仍为办理前状态，负责人引用与归属字段全部保持办理前值
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

### Requirement: 离职按关系类型清理部门与团队引用

#### Scenario: 只失效有效团队关系

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserDepartureCascadeSqliteTest.java::离职一次清理：部门/团队关系、全部负责人引用清空，用户与组织记录保留
- Assertion scope: 只清空负责人槽位并令其归属失效读取，历史关系行与用户归属字段保留
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

### Requirement: 离职无需改派且可重复清理

#### Scenario: 无需人工改派

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserDepartureCascadeSqliteTest.java::组织先提交时离职随后清理：部门成员与团队成员均被移除
  - [ ] pandora_server/src/com/pandora/server/tests/UserDepartureCascadeSqliteTest.java::离职一次清理：部门/团队关系、全部负责人引用清空，用户与组织记录保留
- Assertion scope: 离职直接成功并清空该负责人槽位，不要求先改派
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 重复离职幂等清理遗留引用

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserDepartureCascadeSqliteTest.java::重复离职：再次清理离职后遗留的有效关系与负责人引用，且不复活历史行
  - [ ] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::repeatedDisableCascadesAgain
  - [ ] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::repeatedDisableCascadesAgain
- Assertion scope: 再次清理成功且不报冲突；已失效归属不被复活，不产生重复有效关系
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

### Requirement: 用户读写采用用户资源权限

#### Scenario: 非管理员修改他人资料

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::updateOthersIsForbiddenForNonAdmin
- Assertion scope: 按用户增改的「自己」准则拦截，目标用户资料保持不变
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 查看他人资料

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::anyoneCanViewAnotherProfile
- Assertion scope: 按用户查看的「完全放行」准则放行
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 个人信息变更不覆盖归属

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::profileUpdatesCarryNoAffiliationFields
- Assertion scope: 已有部门、团队归属、角色与负责人槽位保持不变
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

### Requirement: 角色只能经组织任命变化

#### Scenario: 非管理员持有普通编辑权也不能改职位

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::explicitMngEditDoesNotGrantPositionChange
- Assertion scope: 该变更被拒绝，角色保持原值，不因普通资料编辑权限放行
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 职位不变的普通资料保存不受影响

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::explicitMngEditDoesNotGrantPositionChange
- Assertion scope: 仍按普通资料编辑权限处理，不按角色变更要求管理员资格
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 管理员改职位仍受既有校验

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::positionChangeRequiresAdmin
  - [ ] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::invalidPositionIsValidationFailure
- Assertion scope: 请求被拒绝；角色只能经合法组织任命产生，管理员也不能用资料编辑绕过
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 职位变更失败不留下半写

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::positionChangeRejectedWhenTeamAffiliationExceedsLimit
  - [ ] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::leaderExactPositionChangeRejectedAtomically
- Assertion scope: 本次事务整体回滚，角色、其它资料与组织关系保持提交前事实
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

### Requirement: 负责人由任命派生且槽位唯一

#### Scenario: 部门负责人改团队长被拒

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::leaderExactPositionChangeRejectedAtomically
  - [ ] pandora_server/src/com/pandora/server/tests/UserAffiliationSqliteTest.java::真实关系：普通成员上限不变，负责人必须精确匹配且可空/可负责多个组织
- Assertion scope: 资料变更被拒绝，角色与部门负责人关系保持不变；只有在清空部门槽位后经团队任命才可成为团队长
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 团队负责人改员工被拒

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserAffiliationSqliteTest.java::真实关系：普通成员上限不变，负责人必须精确匹配且可空/可负责多个组织
  - [ ] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::leaderExactPositionChangeRejectedAtomically
- Assertion scope: 拒绝资料变更，不自动移除其团队负责人身份
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 负责人精确职位允许

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::positionChangeAllowedWhenOrganizationFits
  - [ ] pandora_server/src/com/pandora/server/tests/UserAffiliationSqliteTest.java::真实关系：普通成员上限不变，负责人必须精确匹配且可空/可负责多个组织
- Assertion scope: 角色随任命变为部门老总或团队长，对应负责人关系成立
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 负责人可空且可负责多个组织

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserAffiliationSqliteTest.java::真实关系：普通成员上限不变，负责人必须精确匹配且可空/可负责多个组织
- Assertion scope: 空负责人允许；多个同层负责人槽位被拒绝并清空原槽位，不保留多组织负责
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

### Requirement: 组织任命不得产生多重归属或超限

#### Scenario: 团队成员晋升部门老总被拒

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::positionChangeRejectedWhenTeamAffiliationExceedsLimit
  - [ ] pandora_server/src/com/pandora/server/tests/UserAffiliationSqliteTest.java::真实关系：普通成员上限不变，负责人必须精确匹配且可空/可负责多个组织
- Assertion scope: 任命先清空其团队归属，再写入部门负责人槽位；不能在不清理原团队归属时完成任命
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 团队负责人晋升部门老总被拒

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserAffiliationSqliteTest.java::真实关系：普通成员上限不变，负责人必须精确匹配且可空/可负责多个组织
- Assertion scope: 同一事务清空其原团队负责人槽位与团队归属，再写入部门负责人；旧槽位不得保留
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 普通部门成员晋升部门老总允许

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserAffiliationSqliteTest.java::真实关系：普通成员上限不变，负责人必须精确匹配且可空/可负责多个组织
  - [ ] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::positionChangeAllowedWhenOrganizationFits
- Assertion scope: 任命成功，角色变为部门老总，原部门归属被新部门槽位替换
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 部门成员晋升管理员被拒

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserAffiliationSqliteTest.java::真实关系：普通成员上限不变，负责人必须精确匹配且可空/可负责多个组织
- Assertion scope: 拒绝资料变更；管理员、创始人角色不可经组织任命或资料编辑产生
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 无组织归属的职位变更允许

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::positionChangeAllowedWhenOrganizationFits
  - [ ] pandora_server/src/com/pandora/server/tests/UserAffiliationSqliteTest.java::真实关系：普通成员上限不变，负责人必须精确匹配且可空/可负责多个组织
- Assertion scope: 按任命写入新槽位与角色，不因缺少归属额外拒绝
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 相同职位不触发兼容性检查

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::samePositionSkipsOrganizationCheck
- Assertion scope: 即使存在历史遗留的不兼容关系，也不因本要求阻断本次资料保存，且不改写任何组织关系
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 拒绝不自动清理关系

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::leaderExactPositionChangeRejectedAtomically
- Assertion scope: 原角色、其它用户资料与所有部门/团队/负责人关系仍在，未被自动删除或静默降级
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 失效关系不参与判定

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserAffiliationSqliteTest.java::真实关系：已停用的部门/团队关系不参与详情投影与职位上限判定
  - [ ] pandora_server/src/com/pandora/server/tests/UserAffiliationSqliteTest.java::真实关系：详情只投影有效成员归属，停用关系/停用组织不返回，负责人事实单独给出
- Assertion scope: 该关系不作为角色变更的拒绝依据，也不被改写
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

### Requirement: 用户详情返回有效部门与团队归属

#### Scenario: 返回真实有效归属

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::detailReturnsActiveAffiliationProjection
  - [ ] pandora_server/src/com/pandora/server/tests/UserControllerTest.java::detailReturnsAffiliationProjectionOverHttp
- Assertion scope: `department` 与 `team` 返回对应记录的真实标识与名称，团队条目含所属部门标识
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 不存在归属返回空数组

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::detailWithoutAffiliationsReturnsEmptyArrays
  - [ ] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::detailWithoutAffiliationsReturnsEmptyArrays
- Assertion scope: 请求成功，两个归属均为 null，而不是多个空数组或失败
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 失效关系与失效组织不返回

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserAffiliationSqliteTest.java::真实关系：详情只投影有效成员归属，停用关系/停用组织不返回，负责人事实单独给出
- Assertion scope: 该归属不出现在有效详情中，也不以其它名称补造
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 用户不存在先返回 404

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::missingUserDoesNotReadAffiliations
  - [ ] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::missingUserIsNotFound
- Assertion scope: 返回 `NOT_FOUND`，不读取或返回任何归属
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 无查看权限先返回 403

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::detailRequiresViewPermissionBeforeAffiliationRead
- Assertion scope: 返回 `FORBIDDEN`，不读取或返回任何归属
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 资料编辑请求不能改归属

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::profileUpdatesCarryNoAffiliationFields
- Assertion scope: 该字段不被资料编辑采用，归属与角色保持不变
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 列表摘要不携带归属明细

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::summaryCarriesNoAffiliationFields
  - [ ] pandora_server/src/com/pandora/server/tests/UserControllerTest.java::listAllStatusOverHttp
- Assertion scope: 摘要仍只有既有识别字段，不返回部门/团队对象
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 负责人关系不自动计为成员归属

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserAffiliationSqliteTest.java::真实关系：详情只投影有效成员归属，停用关系/停用组织不返回，负责人事实单独给出
- Assertion scope: 详情不把负责人槽位当普通成员归属；负责人事实只用于组织维护与权限判定
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

### Requirement: 用户业务失败映射到稳定错误码

#### Scenario: 用户失败按操作条件映射

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::duplicateUsernameIsConflict
  - [ ] pandora_server/src/com/pandora/server/tests/UserControllerTest.java::positionChangeRejectedOverHttp
  - [ ] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::invalidPositionIsValidationFailure
- Assertion scope: 返回对应稳定 code 和 HTTP 状态，并保持所列数据效果
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 重置失败不交付新密码

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::resetMissingUserDeliversNothing
  - [ ] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::failedPasswordChangeChangesNothing
  - [ ] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::resetMissingUserDeliversNothing
- Assertion scope: 返回统一失败，原密码仍有效，不交付尚未生效的新密码
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 无权限与不存在分别处理

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::missingUserIsNotFound
  - [ ] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::detailRequiresViewPermissionBeforeAffiliationRead
  - [ ] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::updateOthersIsForbiddenForNonAdmin
- Assertion scope: 分别返回 `FORBIDDEN` 与 `NOT_FOUND`，文案不返回目标资料或内部查询细节
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

### Requirement: 身份证号邮箱与生日的校验口径

#### Scenario: 身份证末位小写 x

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::identityAndEmailValidation
- Assertion scope: 按大写 `X` 保存
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 身份证长度或字符非法

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::identityAndEmailValidation
- Assertion scope: 返回 `VALIDATION_FAILED(idCard)`，不创建或变更记录
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 邮箱形状非法

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::identityAndEmailValidation
- Assertion scope: 返回 `VALIDATION_FAILED(email)`
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 生日越界

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::idCardBirthdayTodayUsesBusinessZone
- Assertion scope: 返回 `VALIDATION_FAILED(idCard)`；独立 birthday 字段按未知字段拒绝
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 容器为 UTC 时的业务当天

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::idCardBirthdayTodayUsesBusinessZone
- Assertion scope: 按业务当天接受，不因 UTC 仍是前一日而拒绝
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 身份证号已被占用

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::identityAndEmailValidation
  - [ ] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::nonAdminIdentityChangeForbidsBeforeUniquenessCheck
- Assertion scope: 创建时在岗返回“已有此人（仍然在岗）”、离职返回“请为其办理复职（已离职）”；更新冲突返回 `STATE_CONFLICT`；均不创建重复用户、不静默覆盖既有记录
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 更新本人原身份证号允许

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::testUpdateSelfIdCardAllowed
- Assertion scope: 不按重复拒绝，允许保存其它资料；查重排除当前用户，不把自己的原值判为他人占用
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 多人未登记身份证号

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserIdCardMysqlTest.java::真库：多个 NULL 身份证号可并存，非 NULL 重复触发唯一约束
- Assertion scope: 唯一约束不生效，不因空值互相冲突
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

### Requirement: 复职清空归属池

#### Scenario: 复职回到员工池

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::testReactivationClearsAffiliations
- Assertion scope: 用户状态恢复 `ENABLED`，部门/团队为空、无负责人槽位、角色为员工，可由组织树重新分配
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 复职不恢复旧授权

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::testReactivationClearsAffiliations
- Assertion scope: 旧归属不自动生效，负责人槽位不恢复；任务参与人有效性按复职后的新归属重新判断
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 重复复职幂等

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::testReactivationClearsAffiliations
- Assertion scope: 返回成功或明确的当前状态结果，不重复清空、不创建新用户、不改写历史
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

### Requirement: 顶层用户只读且不可任职

#### Scenario: 顶层不能被纳入组织

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::testTopLevelUsersCannotJoinOrLeave
- Assertion scope: 操作被拒绝，顶层节点只保留只读展示，不写入归属或槽位
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 顶层不可离职

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::testTopLevelUsersCannotJoinOrLeave
- Assertion scope: 返回 `VALIDATION_FAILED`，账号状态与角色保持不变
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 只读区不授予额外权限

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::testTopLevelUsersCannotJoinOrLeave
- Assertion scope: 不提供角色/权限编辑或组织任命入口；任务审核与查看仍按 `backend--task` 的当前规则判定
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

## backend--user-department

### Requirement: 用户部门关系独立持久化

#### Scenario: 归属的两端

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserDepartmentServiceTest.java::readByUser
  - [ ] pandora_server/src/com/pandora/server/tests/UserDepartmentServiceTest.java::readByDepartment
- Assertion scope: 用户表记录该部门标识，历史关系行记录用户与部门两端；读取以用户表当前值为准
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

### Requirement: 用户与部门的当前归属为单值

#### Scenario: 用户归属多个部门

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserDepartmentServiceTest.java::readByUser
- Assertion scope: 用户表只保留部门 B，部门 A 的关系行转为历史失效，不产生两个有效归属
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 部门包含多名用户

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserDepartmentServiceTest.java::readByDepartment
- Assertion scope: 该部门关联这些用户，已有其他用户的单一归属不被覆盖
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

### Requirement: 用户部门关系键与查询

#### Scenario: 重复关联

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserDepartmentServiceTest.java::addIsIdempotent
- Assertion scope: 存储中仍只有一条对应历史行，用户当前部门仍为该部门
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 并发重复关联

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationBusinessIntegrationTest.java::idempotentRelationsAndTeamConsistency
- Assertion scope: 两次都成功，用户表与历史表不产生重复有效来源，不返回唯一键冲突或 `STATE_CONFLICT`
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 关联端不存在

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserDepartmentServiceTest.java::addRejectsUnknownUser
  - [ ] pandora_server/src/com/pandora/server/tests/UserDepartmentControllerTest.java::addWithUnknownEndIsNotFound
- Assertion scope: 返回可定位的失败信息，不新增关系或改变已有归属
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 双向查询一致

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserDepartmentServiceTest.java::readByUser
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationBusinessIntegrationTest.java::memberFactBlocksRemovalAndRelationsAreBidirectional
- Assertion scope: 两个查询结果均包含该用户与部门，不根据查询方向改变归属事实
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 五职位可读且读取不授权写

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserDepartmentServiceTest.java::readWorksForAllFiveRoles
  - [ ] pandora_server/src/com/pandora/server/tests/UserDepartmentServiceTest.java::readDoesNotGrantWrite
- Assertion scope: 放行读取；其中员工随后尝试写入仍按增改矩阵返回 `FORBIDDEN`
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 停用部门不进入有效关系

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserDepartmentServiceTest.java::userBelongsToDepartmentOnlyCountsEnabledRelations
  - [ ] pandora_server/src/com/pandora/server/tests/UserAffiliationSqliteTest.java::projectsOnlyActiveMemberAffiliations
- Assertion scope: 按用户端或部门端读取均不返回当前有效归属，历史行可审计但不授权
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 未认证或离职不可读

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserDepartmentServiceTest.java::readRejectsUnauthenticatedActor
- Assertion scope: 按共享认证边界拒绝，不返回当前关系集合
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

### Requirement: 部门成员受职位上限约束

#### Scenario: 管理员或创始人不能加入部门

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserDepartmentServiceTest.java::departmentMemberPositionCeiling
- Assertion scope: 返回 `VALIDATION_FAILED`（HTTP 400）并指明 `userId`，不写入关系，已有关系不变
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 管理员全局不是豁免

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserDepartmentServiceTest.java::departmentMemberPositionCeiling
- Assertion scope: 同样返回 `VALIDATION_FAILED`，不因管理员全局能力而放行
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 目标不存在仍为 404

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserDepartmentServiceTest.java::addRejectsUnknownUser
  - [ ] pandora_server/src/com/pandora/server/tests/UserDepartmentServiceTest.java::adminAddMissingDepartmentIsNotFound
- Assertion scope: 仍返回 `NOT_FOUND`（HTTP 404），不因职位上限校验改为 400
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 现任负责人移入普通成员栈释放角色

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserDepartmentServiceTest.java::testMovingCurrentLeaderToDepartmentMemberReleasesRole
- Assertion scope: 系统先清空其原负责人槽位与团队归属，再写目标部门并派生员工角色；原岗位可暂空，不允许保留旧负责人权限
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

### Requirement: 用户部门关系按部门增改权限与本人负责部门范围维护

#### Scenario: 管理员或创始人维护任意部门成员

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserDepartmentServiceTest.java::departmentMemberPositionCeiling
  - [ ] pandora_server/src/com/pandora/server/tests/UserDepartmentServiceTest.java::addIsIdempotent
- Assertion scope: 按部门增改的完全放行准则允许操作，用户表只保留目标部门
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 管理员指定高位成员被拒绝

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserDepartmentServiceTest.java::departmentMemberPositionCeiling
- Assertion scope: 返回 `VALIDATION_FAILED`（HTTP 400）并指明 `userId`，不写入归属
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 部门老总维护本人负责部门

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserDepartmentServiceTest.java::departmentHeadMaintainsOrdinaryMemberInOwnDepartment
- Assertion scope: 本人负责部门内按 `dept` 增改准则放行；其他部门返回 `FORBIDDEN` 且保持不变
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 团队长和员工不能维护部门成员

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserDepartmentServiceTest.java::staffCannotMaintainRelation
- Assertion scope: 按部门增改的拦截准则返回 `FORBIDDEN`，不因与目标用户的关系而放行
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

### Requirement: 移除用户部门关系按逻辑键与目标部门存在性

#### Scenario: 重复移除保持幂等

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserDepartmentServiceTest.java::removeMissingRelationSucceeds
  - [ ] pandora_server/src/com/pandora/server/tests/UserDepartmentServiceTest.java::removeAlreadyDisabledSucceeds
- Assertion scope: 返回成功，用户部门为空，其它归属不受影响
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 无条件授权者移除不存在部门

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserDepartmentServiceTest.java::removeRejectsMissingDepartment
- Assertion scope: 返回 `NOT_FOUND`，不删除或改变任何关系
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 部门老总移除不存在部门

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserDepartmentServiceTest.java::departmentHeadRemoveMissingDepartmentIsForbidden
- Assertion scope: 先返回 `FORBIDDEN`，不以 `NOT_FOUND` 泄露部门是否存在
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

### Requirement: 部门关系维护不得破坏团队归属一致性

#### Scenario: 移除团队负责人或成员的必要部门归属

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserDepartmentServiceTest.java::removeBlockedWhenTeamConsistencyBreaks
  - [ ] pandora_server/src/com/pandora/server/tests/UserDepartmentControllerTest.java::removeBlockedByTeamConsistency
- Assertion scope: 系统在同一事务清空其原团队归属，保留新部门；不阻止人员移动，也不留下跨部门团队关系
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 移除与团队创建并发交错

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationBusinessIntegrationTest.java::idempotentRelationsAndTeamConsistency
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationConcurrencyMysqlTest.java::removalSeesDependencyCommittedWhileItWaitsForDepartment
- Assertion scope: 两条路径按同一用户/部门锁串行；后进入者看到已提交状态，不得同时留下新部门归属与原部门团队负责人
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

### Requirement: 离职停用部门成员关系并保留关系行

#### Scenario: 新增先提交时离职停用关系

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserDepartureCascadeSqliteTest.java::organizationWritesCommittedBeforeDepartureAreCleaned
- Assertion scope: 离职将当前归属标记为失效，用户部门字段与关系行保留
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 既有移除语义不变

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserDepartmentServiceTest.java::removeDisablesRelation
  - [ ] pandora_server/src/com/pandora/server/tests/UserDepartmentServiceTest.java::removeHighLevelHistoricalRelationIsNotBlocked
- Assertion scope: 仍按本规格既有幂等、`FORBIDDEN`/`NOT_FOUND` 与团队一致性规则处理
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

### Requirement: 新增部门成员锁后校验状态与单值归属

#### Scenario: 锁后职位与状态为最新

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserDepartmentServiceTest.java::addLocksTargetUserBeforeDepartment
  - [ ] pandora_server/src/com/pandora/server/tests/UserDepartureCascadeSqliteTest.java::positionChangeHoldingLockForcesAppointmentToSeeLatestRole
- Assertion scope: 取得锁后按最新事实返回 `VALIDATION_FAILED(userId)` 或 `NOT_FOUND`，不写入关系
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

### Requirement: 用户—部门关系接口面

#### Scenario: 按用户端查询

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserDepartmentControllerTest.java::readByUserReturnsRelations
  - [ ] pandora_server/src/com/pandora/server/tests/UserDepartmentServiceTest.java::readByUser
- Assertion scope: 返回该用户的单个当前部门与历史条目，当前条目最多一条
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 按部门端查询

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserDepartmentServiceTest.java::readByDepartment
- Assertion scope: 返回该部门当前有效成员，与按用户端查询的当前条目一致
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 查询端点必须给出恰好一端

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserDepartmentServiceTest.java::readRequiresOneEnd
  - [ ] pandora_server/src/com/pandora/server/tests/UserDepartmentServiceTest.java::readRejectsBothEnds
  - [ ] pandora_server/src/com/pandora/server/tests/UserDepartmentControllerTest.java::readWithoutAnyEndIsValidationFailure
- Assertion scope: 返回 `VALIDATION_FAILED` 并指明缺失字段，不返回全量关系
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

### Requirement: 部门分配以用户字段单值落库

#### Scenario: 拖拽与接口同源

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserDepartmentServiceTest.java::testDepartmentAssignmentWritesSingleUserField
- Assertion scope: 两条路径得到同一用户字段与历史结果，不产生重复有效归属
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 并发移动只留一个部门

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserDepartmentServiceTest.java::testDepartmentAssignmentWritesSingleUserField
- Assertion scope: 按用户行锁串行，最终用户表只有一个部门，历史行不产生两个有效记录
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

## backend--user-team

### Requirement: 用户团队关系独立持久化

#### Scenario: 成员归属的两端

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserTeamServiceTest.java::queriesFromBothEndsAgree
- Assertion scope: 用户表记录该团队标识，历史关系行记录用户与团队两端；读取以用户表当前值为准
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

### Requirement: 用户与团队的当前归属为单值

#### Scenario: 用户归属多个团队

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserTeamServiceTest.java::queriesFromBothEndsAgree
- Assertion scope: 用户表只保留团队 B，部门同步为 B 的所属部门，团队 A 的关系行转为历史失效
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 团队包含多名用户

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserTeamServiceTest.java::membersPagingHasExplicitEnd
- Assertion scope: 该团队关联这些用户，已有其他用户的单一团队归属不被覆盖
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

### Requirement: 用户团队关系键与查询

#### Scenario: 重复关联

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserTeamServiceTest.java::duplicateAddIsIdempotent
- Assertion scope: 存储中仍只有一条对应历史行，用户当前团队仍为该团队
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 关联端不存在

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserTeamServiceTest.java::unknownUserIsNotFound
  - [ ] pandora_server/src/com/pandora/server/tests/UserTeamServiceTest.java::unknownTeamIsNotFoundForAdmin
- Assertion scope: 返回可定位的失败信息，不新增关系或改变已有归属
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 双向查询一致

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserTeamServiceTest.java::queriesFromBothEndsAgree
  - [ ] pandora_server/src/com/pandora/server/tests/UserTeamServiceTest.java::removedMemberDisappearsFromBothDirections
  - [ ] pandora_server/src/com/pandora/server/tests/UserTeamServiceTest.java::bothReadDirectionsAcceptFivePointPageSizes
  - [ ] pandora_server/src/com/pandora/server/tests/UserTeamServiceTest.java::bothReadDirectionsRejectInvalidPaging
- Assertion scope: 两个查询结果均包含该用户与团队，不根据查询方向改变归属事实
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

### Requirement: 已登录在职用户可读取完整有效组织架构

#### Scenario: 五种职位均可读

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserTeamServiceTest.java::allFiveRolesCanReadBothDirections
- Assertion scope: 按 `team:view` 放行，返回当前有效归属，不按维护范围裁剪
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 读取不授权写

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserTeamServiceTest.java::readDoesNotGrantWrite
- Assertion scope: 读取成功不改变维护资格，写请求仍按矩阵与组织范围返回 `FORBIDDEN`
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 未登录或离职不可读

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserTeamServiceTest.java::readStillRejectsWhenMatrixSaysStop
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationBusinessIntegrationTest.java::defaultAuthenticationAdapterRejectsAllIdentities
- Assertion scope: 按共享认证边界拒绝，不返回组织架构
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 停用节点不进入有效组织

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationBusinessIntegrationTest.java::cascadeSoftDeletePreservesRelationsAndOtherDepartment
- Assertion scope: 双向读取与计数都不返回当前有效归属，只返回仍有效的团队与部门
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

### Requirement: 移除成员关系按两端标识逻辑失效

#### Scenario: 移除有效关系

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserTeamServiceTest.java::removalPhysicallyDeletesOnlyTargetRelation
  - [ ] pandora_server/src/com/pandora/server/tests/UserTeamServiceTest.java::removalOfHighLevelHistoricalMemberIsNotBlocked
- Assertion scope: 用户团队字段被清空，关系行失效保留，用户、团队及该用户与其它团队的历史保留
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 重复移除

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserTeamServiceTest.java::duplicateRemoveReturnsNotFound
  - [ ] pandora_server/src/com/pandora/server/tests/UserTeamServiceTest.java::removingAbsentRelationIsNotFound
- Assertion scope: 返回 `NOT_FOUND`，不幂等成功，也不影响任何其它关系
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

### Requirement: 成员新增幂等与历史失效行

#### Scenario: 移除后重新添加

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserTeamServiceTest.java::readdingMemberCreatesNewRelationRow
- Assertion scope: 新增成功并把用户团队字段设为该团队，历史行可恢复但不产生第二个有效来源
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 历史或联动失效行

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserTeamServiceTest.java::legacyDisabledRowIsTreatedAsAbsentAndRevivedByAdd
- Assertion scope: 读取与显式移除均按不存在处理；显式再次新增时可恢复为有效关系，权限恢复不自动恢复
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

### Requirement: 团队成员关系按组织范围与团队增改权限维护

#### Scenario: 团队长维护本团队成员

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserTeamServiceTest.java::teamLeadMaintainsOwnTeam
- Assertion scope: 目标成员写入本团队，其原团队关系与负责人槽位按规则释放；该团队其他成员与其他团队不受影响
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 团队长不能维护其他团队

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserTeamServiceTest.java::teamLeadCannotMaintainAnotherTeam
- Assertion scope: 返回 FORBIDDEN，即使两个团队属于同一部门也不放行
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 部门老总维护本人负责部门团队成员

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserTeamServiceTest.java::departmentHeadMaintainsOrdinaryMembersInOwnDepartment
- Assertion scope: 在团队增改准则放行时允许维护，原负责人槽位与角色按普通成员规则释放；其他部门团队不放行
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 部门老总越出本人负责部门

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserTeamServiceTest.java::departmentHeadCannotMaintainOtherDepartment
- Assertion scope: 返回 `FORBIDDEN`，关系不变
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

### Requirement: 团队成员受职位上限约束

#### Scenario: 高位用户不能加入团队

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserTeamServiceTest.java::teamMemberPositionCeiling
- Assertion scope: 返回 `VALIDATION_FAILED`（HTTP 400）并指明 `userId`，不写入关系，已有关系不变；现任部门老总/团队长可经先释放原槽位后移入普通成员栈，角色为员工
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 管理员全局不是豁免

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserTeamServiceTest.java::teamMemberPositionCeiling
- Assertion scope: 同样返回 `VALIDATION_FAILED`，不因管理员全局能力而放行
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 目标不存在仍为 404

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserTeamServiceTest.java::unknownUserIsNotFound
- Assertion scope: 仍返回 `NOT_FOUND`（HTTP 404），不因职位上限校验改为 400
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 兼任负责人按矩阵与实际范围判定

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserTeamServiceTest.java::employeeTeamOwnerDoesNotGainTeamLeadPermission
- Assertion scope: 按团队增改矩阵、本人负责部门/团队范围与成员规则判定；普通成员栈写入释放其原负责人槽位并派生员工，负责人槽任命才派生团队长
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 负责人身份不能绕过职位上限

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserTeamServiceTest.java::teamMemberPositionCeiling
- Assertion scope: 仍返回 `VALIDATION_FAILED(userId)`，不因负责人身份放行；现任部门老总/团队长只能经释放原槽位后进入普通成员栈
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 现任负责人移入成员栈释放角色

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserTeamServiceTest.java::testMovingCurrentLeaderToTeamMemberReleasesRole
- Assertion scope: 系统先释放原负责人槽位与旧归属，再写目标团队/部门并派生员工角色；不允许保留原部门负责人或团队负责人权限
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

### Requirement: 团队成员与部门归属保持一致

#### Scenario: 用户不属于团队所在部门

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserTeamServiceTest.java::memberOutsideTeamDepartmentIsRejected
  - [ ] pandora_server/src/com/pandora/server/tests/UserTeamServiceTest.java::teamWithoutDepartmentIsRejected
- Assertion scope: 系统在同一事务把部门设为团队所属部门，不要求先手工补建；若目标用户为管理员/创始人则拒绝
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 多部门成员加入团队

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserTeamServiceTest.java::memberWithAnyMatchingDepartmentIsAccepted
- Assertion scope: 迁移后只保留团队所属部门；新写入不再产生多部门，仍须按成员维护权限校验
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 加成员与移除部门归属并发

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationBusinessIntegrationTest.java::idempotentRelationsAndTeamConsistency
- Assertion scope: 共同锁定对应用户/部门并串行；后进入者按当前事实处理，不产生有效成员缺少部门归属的状态
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

### Requirement: 离职联动失效有效团队关系

#### Scenario: 新增先提交时离职联动失效

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserDepartureCascadeSqliteTest.java::organizationWritesCommittedBeforeDepartureAreCleaned
- Assertion scope: 当前归属被标记失效，用户字段与团队记录保留
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 既有移除语义不变

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserTeamServiceTest.java::removalPhysicallyDeletesOnlyTargetRelation
- Assertion scope: 仍按本规格清空字段、失效历史行并返回 `NOT_FOUND`，不受离职内部清理影响
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

### Requirement: 团队删除或查看资格丧失时关系联动失效

#### Scenario: 团队删除联动失效

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::deleteTeamDisablesIt
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationBusinessIntegrationTest.java::cascadeSoftDeletePreservesRelationsAndOtherDepartment
  - [ ] pandora_server/src/com/pandora/server/tests/RelationLifecycleSqliteTest.java::teamDeletionDisablesMembership
  - [ ] pandora_server/src/com/pandora/server/tests/RelationLifecycleSqliteTest.java::invalidTeamIdDoesNotDisableUnrelatedMembership
- Assertion scope: 全部成员（含离职人员）的团队字段被清空，历史关系失效保留，团队与用户记录保留
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 用户离职联动失效

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserDepartureCascadeSqliteTest.java::disableCascadesAllReferencesAndKeepsEntities
- Assertion scope: 其团队字段保留但当前归属失效，不再参与成员判断
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 外部权限矩阵直接变更

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserTeamServiceTest.java::readStillRejectsWhenMatrixSaysStop
- Assertion scope: 不因此删除或改写其团队归属；读取按当前团队查看规则与在职事实判定
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 权限恢复不自动复活

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserTeamServiceTest.java::testPermissionRecoveryDoesNotReactivateTeamRelation
- Assertion scope: 原历史关系不自动恢复为有效归属
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 显式重新加入可恢复

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserTeamServiceTest.java::legacyDisabledRowIsTreatedAsAbsentAndRevivedByAdd
- Assertion scope: 可恢复为有效归属；历史失效行按兼容规则处理
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 手动移除仍物理删除

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserTeamServiceTest.java::removalPhysicallyDeletesOnlyTargetRelation
- Assertion scope: 该关系行不被物理删除，而是置为失效并保留；关系不存在或重复移除返回 `NOT_FOUND`
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

### Requirement: 新增团队成员锁后校验状态层级与部门一致性

#### Scenario: 锁后职位与部门一致性为最新

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserTeamServiceTest.java::addMemberLocksTargetUserBeforeDepartment
  - [ ] pandora_server/src/com/pandora/server/tests/UserDepartureCascadeSqliteTest.java::positionChangeHoldingLockForcesAppointmentToSeeLatestRole
- Assertion scope: 取得锁后按最新事实返回 `VALIDATION_FAILED` 或 `NOT_FOUND`，不写入关系
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

### Requirement: 团队分配以用户字段单值落库

#### Scenario: 拖拽与接口同源

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserTeamServiceTest.java::testTeamAssignmentWritesSingleUserField
- Assertion scope: 两条路径得到同一用户字段与历史结果，不产生重复有效归属
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 并发移动只留一个团队

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserTeamServiceTest.java::testTeamAssignmentWritesSingleUserField
- Assertion scope: 按用户行锁串行，最终用户表只有一个团队与对应部门，历史行不产生两个有效记录
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 团队任命同步归属

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserTeamServiceTest.java::testTeamAssignmentWritesSingleUserField
- Assertion scope: 其团队字段、部门字段与团队负责人槽位在同一事务写入，角色变为团队长，原槽位清空
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

## frontend--admin-organization

### Requirement: 组织架构以树形结构呈现

#### Scenario: 部门下展示团队

- Test/check:
  - [ ] pandora_actions/test/admin/organization/admin_organization_page_test.dart::部门下展示团队、负责人与成员关系
  - [ ] pandora_actions/test/admin/organization/admin_organization_page_test.dart::展开团队后给出负责人与成员摘要
- Assertion scope: 团队位于其所属部门节点下，部门与团队分别展示负责人空位、普通成员栈与真实当前成员
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

### Requirement: 组织维护按横向组织范围限制

#### Scenario: 前端不能绕过后端资格

- Test/check:
  - [ ] pandora_actions/test/admin/organization/admin_organization_page_test.dart::后端拒绝维护时如实显示失败，不显示成功
  - [ ] pandora_actions/test/api_admin/organization/backend_organization_repository_test.dart::服务端 403 原样成为 AppFailure.forbidden
- Assertion scope: 后端仍按相同范围与矩阵拒绝，不以拖拽可用性或按钮可见性作为唯一权限控制
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 部门老总维护本部门团队及负责人

- Test/check:
  - [ ] pandora_actions/test/admin/organization/admin_organization_page_test.dart::部门老总：维护本人部门记录、团队、负责人和成员
  - [ ] pandora_actions/test/admin/organization/organization_policy_test.dart::维护本人负责部门内的部门记录、团队与成员
- Assertion scope: 在职位权限允许时提供并执行对应操作，其他部门不提供
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 部门老总维护本部门普通成员

- Test/check:
  - [ ] pandora_actions/test/admin/organization/admin_department_membership_test.dart::维护本人负责部门的团队负责人与普通成员
  - [ ] pandora_actions/test/admin/organization/organization_department_membership_controller_test.dart::部门老总可维护本部门普通成员，管理员/创始人仍受职位上限拒绝
- Assertion scope: 在职位权限允许时写入该用户部门归属，不因目标是普通成员而被额外拒绝
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 部门老总维护本部门团队成员

- Test/check:
  - [ ] pandora_actions/test/admin/organization/admin_department_membership_test.dart::部门老总可维护本部门团队成员，候选不含部门老总
  - [ ] pandora_actions/test/admin/organization/organization_department_membership_controller_test.dart::部门老总可维护本人负责部门下的团队成员
- Assertion scope: 在职位权限允许时写入团队与部门归属，不因团队另有负责人而被额外拒绝
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 部门老总越出本部门被拒绝

- Test/check:
  - [ ] pandora_actions/test/admin/organization/admin_organization_page_test.dart::部门老总：其他部门节点仍可见但没有维护入口
  - [ ] pandora_actions/test/admin/organization/organization_policy_test.dart::只维护本人负责部门，不维护其他部门
  - [ ] pandora_actions/test/admin/organization/organization_controller_test.dart::部门老总可编辑本人负责部门，但不能创建、删除或编辑其他部门
- Assertion scope: 不提供对应入口，操作不能成功
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 团队长维护本团队成员

- Test/check:
  - [ ] pandora_actions/test/admin/organization/admin_department_membership_test.dart::团队长只维护自己负责团队的成员
  - [ ] pandora_actions/test/admin/organization/admin_organization_page_test.dart::团队长：维护本人团队名称与成员，不创建团队/不任命负责人
- Assertion scope: 可把用户拖入或移出团队成员栈，不能创建团队、任命团队负责人或改变团队所属部门
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 团队长修改本人负责团队名称

- Test/check:
  - [ ] pandora_actions/test/admin/organization/admin_organization_page_test.dart::团队长修改本人负责团队名称并保留负责人
  - [ ] pandora_actions/test/admin/organization/organization_controller_test.dart::团队长修改本人负责团队名称并保留负责人
- Assertion scope: 提供独立的名称修改入口并保存名称，不能同时创建团队、任命负责人或改变团队所属部门
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 团队长不能修改其他团队名称

- Test/check:
  - [ ] pandora_actions/test/admin/organization/admin_organization_page_test.dart::团队长：其他团队（含同部门）没有改名或成员维护入口
  - [ ] pandora_actions/test/admin/organization/organization_controller_test.dart::团队长不能改其他团队，也不能串带任命
- Assertion scope: 不提供入口，操作不能成功
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 查看范围大于维护范围

- Test/check:
  - [ ] pandora_actions/test/admin/organization/admin_organization_page_test.dart::部门老总：其他部门节点仍可见但没有维护入口
- Assertion scope: 组织树仍按查看权限呈现这些节点，只限制拖拽与编辑动作，不因任命区仅服务本部门而隐藏其他可见节点
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

### Requirement: 组织操作按职位权限共同判定

#### Scenario: 修改名称不改变负责人

- Test/check:
  - [ ] pandora_actions/test/admin/organization/admin_organization_page_test.dart::团队长修改本人负责团队名称并保留负责人
  - [ ] pandora_actions/test/admin/organization/organization_controller_test.dart::团队长修改本人负责团队名称并保留负责人
  - [ ] pandora_actions/test/admin/organization/organization_controller_test.dart::管理员与部门老总改名沿用当前负责人
- Assertion scope: 团队负责人与所属部门保持不变，且不因此取得任命负责人或创建团队的资格
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 部门老总修改本人负责部门

- Test/check:
  - [ ] pandora_actions/test/admin/organization/admin_organization_page_test.dart::部门老总修改本人负责部门名称与负责人
  - [ ] pandora_actions/test/admin/organization/organization_controller_test.dart::部门老总可编辑本人负责部门，但不能创建、删除或编辑其他部门
- Assertion scope: 在职位权限允许时提供并执行该修改，负责人任命按槽位与层级规则；其他部门不提供
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 部门老总不能创建或删除部门

- Test/check:
  - [ ] pandora_actions/test/admin/organization/admin_organization_page_test.dart::部门老总：维护本人部门记录、团队、负责人和成员
  - [ ] pandora_actions/test/admin/organization/organization_policy_test.dart::维护本人负责部门内的部门记录、团队与成员
  - [ ] pandora_actions/test/admin/organization/organization_controller_test.dart::部门老总可编辑本人负责部门，但不能创建、删除或编辑其他部门
- Assertion scope: 不提供创建或物理删除入口；逻辑删除即归档仅由符合资格的管理员/创始人执行
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 组织范围与职位权限共同判定

- Test/check:
  - [ ] pandora_actions/test/admin/organization/admin_organization_page_test.dart::部门老总：其他部门节点仍可见但没有维护入口
  - [ ] pandora_actions/test/admin/organization/organization_controller_test.dart::部门老总不能被指定为团队负责人或团队成员
  - [ ] pandora_actions/test/admin/organization/organization_policy_test.dart::只维护本人负责部门，不维护其他部门
- Assertion scope: 该操作不可用，两项条件必须同时满足
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 组织范围不改写其他资源权限

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationAccessEndToEndMysqlTest.java::taskReadsAndReviewsUseProductionOrganizationScope
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationAccessEndToEndMysqlTest.java::journalReadsUseProductionOrganizationScope
- Assertion scope: 任务、日志等资源仍按各自既有权限判定，不因组织归属获得或失去跨部门权限
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

### Requirement: 负责人字段可暂不指定

#### Scenario: 创建或修改组织时留空负责人

- Test/check:
  - [ ] pandora_actions/test/admin/organization/admin_organization_page_test.dart::无负责人候选时仍可留空创建团队
  - [ ] pandora_actions/test/admin/organization/admin_organization_page_test.dart::无部门负责人候选时仍可留空创建部门
  - [ ] pandora_actions/test/admin/organization/organization_controller_test.dart::部门与团队负责人均可留空
- Assertion scope: 保存成功，负责人显示未任命，不因此赋予任何权限或改变角色
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 指定负责人仍严格校验

- Test/check:
  - [ ] pandora_actions/test/admin/organization/organization_controller_test.dart::新建部门：指定的负责人必须存在
  - [ ] pandora_actions/test/admin/organization/organization_controller_test.dart::指定不存在或超过团队层级的负责人仍拒绝创建
  - [ ] pandora_actions/test/admin/organization/admin_organization_page_test.dart::任命负责人：部门一致性不满足时前端拒绝且不调用仓库
- Assertion scope: 拒绝保存并给出对应字段错误；合法在职人员若已有其他负责人槽位或不同归属，应按授权调任、释放旧槽并设置新归属，不因旧槽位或旧部门本身拒绝
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

### Requirement: 负责人任命与成员维护遵循部门归属一致性

#### Scenario: 负责人或成员缺少部门归属

- Test/check:
  - [ ] pandora_actions/test/admin/organization/organization_controller_test.dart::新建团队：负责人缺少团队所属部门关系时拒绝
  - [ ] pandora_actions/test/admin/organization/organization_controller_test.dart::成员新增：必填、重复成员与部门一致性
  - [ ] pandora_actions/test/admin/organization/admin_organization_page_test.dart::任命负责人：部门一致性不满足时前端拒绝且不调用仓库
- Assertion scope: 系统在同一事务把部门设为团队所属部门并更新团队，不显示“缺少部门”阻断操作
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

### Requirement: 组织成员与负责人遵循合法层级

#### Scenario: 部门成员候选只含合法层级

- Test/check:
  - [ ] pandora_actions/test/admin/organization/organization_department_membership_controller_test.dart::候选先排除超出组织层级的人员，成员与负责人候选分开
  - [ ] pandora_actions/test/admin/organization/organization_policy_test.dart::候选与新增仍受职位上限约束
- Assertion scope: 管理员、创始人与未知层级不出现，部门老总、团队长与员工按条件展示
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 部门负责人候选只含部门老总

- Test/check:
  - [ ] pandora_actions/test/admin/organization/admin_department_membership_test.dart::部门负责人候选仅部门老总
  - [ ] pandora_actions/test/admin/organization/admin_organization_page_test.dart::部门老总修改本人负责部门名称与负责人
  - [ ] pandora_actions/test/admin/organization/organization_policy_test.dart::部门负责人仅部门老总
- Assertion scope: 合法在职普通成员与团队长可出现并可经任命派生部门老总，现任其他负责人也可出现并由调任释放原槽位；管理员、创始人、已离职、未知层级不出现
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 团队成员候选只含合法层级

- Test/check:
  - [ ] pandora_actions/test/admin/organization/admin_department_membership_test.dart::团队成员候选只来自部门成员，且排除高位人员
  - [ ] pandora_actions/test/admin/organization/organization_controller_test.dart::成员候选排除现有成员与超过团队层级的人员
  - [ ] pandora_actions/test/admin/organization/organization_policy_test.dart::普通成员上限独立于负责人资格
- Assertion scope: 管理员、创始人、部门老总与未知层级不出现，团队长与员工按条件展示
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 团队负责人候选只含团队长

- Test/check:
  - [ ] pandora_actions/test/admin/organization/admin_department_membership_test.dart::团队负责人候选仅团队长
  - [ ] pandora_actions/test/admin/organization/organization_policy_test.dart::团队负责人仅团队长
- Assertion scope: 合法在职员工、团队长及现任部门老总可出现并可经调任释放原槽位后派生团队长；管理员、创始人、已离职、未知层级不出现
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 部门老总兼任团队负责人不构成例外

- Test/check:
  - [ ] pandora_actions/test/admin/organization/organization_policy_test.dart::既有高位关系仍可展示，但新增与负责人候选不放行
- Assertion scope: 页面提示将释放其部门负责人槽位并经调任转为团队长；不得同时保留两个负责人槽位，也不作为 400 拒绝
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 管理员不能绕过层级

- Test/check:
  - [ ] pandora_actions/test/admin/organization/organization_controller_test.dart::管理员与创始人不能被指定为部门负责人
  - [ ] pandora_actions/test/admin/organization/organization_controller_test.dart::部门老总不能被指定为团队负责人或团队成员
  - [ ] pandora_actions/test/admin/organization/organization_policy_test.dart::候选与新增仍受职位上限约束
- Assertion scope: 不提供该拖拽目标，提交也不能成功；合法在职普通成员或现任其他负责人可以拖入/调任并派生角色
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

### Requirement: 组织树与当前节点操作采用清晰主从布局

#### Scenario: 选择团队并任命负责人

- Test/check:
  - [ ] pandora_actions/test/admin/organization/admin_organization_page_test.dart::管理员：部门与团队的维护入口齐备
  - [ ] pandora_actions/test/admin/organization/admin_organization_page_test.dart::任命负责人：部门一致性不满足时前端拒绝且不调用仓库
  - [ ] pandora_actions/test/admin/organization/admin_membership_visual_audit_test.dart::组织团队页 $tone：成员维护入口与布局
- Assertion scope: 当前团队明确，详情与任命表单保持连贯，字段、校验反馈及确认和取消动作可访问，不挤入额外窄栏或覆盖其他内容
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 工作区变窄或文字放大

- Test/check:
  - [ ] pandora_actions/test/admin/organization/admin_organization_page_test.dart::窄屏改为上下堆叠且不出现溢出
  - [ ] pandora_actions/test/admin/organization/admin_organization_page_test.dart::文字放大后改为上下堆叠且不裁切控件
  - [ ] pandora_actions/test/admin/organization/admin_organization_responsive_test.dart::800×600、1.5 字号：身份与动作重排，整页滚动后详情动作可达
  - [ ] pandora_actions/test/admin/organization/admin_organization_responsive_test.dart::1024×768：上下主从布局中详情动作与成员滚动可达
- Assertion scope: 布局调整为可用的堆叠或独立编辑承载区，所选节点和浏览位置保留，不出现控件重叠或文字按钮被裁切
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

### Requirement: 组织页维护部门成员关系

#### Scenario: 管理员补全部门与团队闭环

- Test/check:
  - [ ] pandora_actions/test/admin/organization/admin_department_membership_test.dart::管理员：部门加入 -> 团队加入 -> 团队移除 -> 部门移除
- Assertion scope: 用户先有部门、后有团队，团队部门与用户部门一致，页面人数刷新
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 管理员移除部门成员

- Test/check:
  - [ ] pandora_actions/test/admin/organization/admin_department_membership_test.dart::管理员：部门加入 -> 团队加入 -> 团队移除 -> 部门移除
  - [ ] pandora_actions/test/admin/organization/organization_department_membership_controller_test.dart::移除部门成员：成功刷新并不再出现在部门成员
- Assertion scope: 该用户部门与团队归属清空，其它组织与用户资料不变
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 部门老总维护本部门普通成员

- Test/check:
  - [ ] pandora_actions/test/admin/organization/admin_department_membership_test.dart::维护本人负责部门的团队负责人与普通成员
  - [ ] pandora_actions/test/admin/organization/organization_department_membership_controller_test.dart::部门老总可维护本部门普通成员，管理员/创始人仍受职位上限拒绝
- Assertion scope: 在职位权限允许时提供对应入口并完成维护，不因目标是普通成员而被额外拒绝
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 部门老总不能维护其他部门

- Test/check:
  - [ ] pandora_actions/test/admin/organization/admin_department_membership_test.dart::部门老总的部门成员行可维护普通成员，其他部门无入口
  - [ ] pandora_actions/test/admin/organization/admin_organization_page_test.dart::部门老总：其他部门节点仍可见但没有维护入口
- Assertion scope: 不提供对应拖拽目标，操作不能成功
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 团队长不出现部门关系写入口

- Test/check:
  - [ ] pandora_actions/test/admin/organization/admin_department_membership_test.dart::团队长与员工看不到部门关系写入口
  - [ ] pandora_actions/test/admin/organization/organization_department_membership_controller_test.dart::团队长没有部门关系写资格
- Assertion scope: 不提供部门拖拽或移除入口，仅保留本人负责团队的成员维护入口
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

### Requirement: 成员候选按身份与真实关系筛选

#### Scenario: 按身份选择团队成员

- Test/check:
  - [ ] pandora_actions/test/admin/organization/admin_department_membership_test.dart::团队成员可按身份筛选，未知身份不在候选
- Assertion scope: 列表只显示符合当前筛选、合法层级且满足部门与负责范围的人员，未知层级与不合法人员不出现；旧选项若不可见则不能被误提交
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 搜索与筛选仍先排除不合格职位

- Test/check:
  - [ ] pandora_actions/test/admin/organization/organization_department_membership_controller_test.dart::候选先排除超出组织层级的人员，成员与负责人候选分开
  - [ ] pandora_actions/test/admin/organization/organization_people_lookup_repository_test.dart::管理端按账号搜索，回填部门后仍保留账号并遵守候选交集
- Assertion scope: 结果仍不包含目标组织层级不允许的人员
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 管理员也不能扩大候选

- Test/check:
  - [ ] pandora_actions/test/admin/organization/admin_department_membership_test.dart::团队成员候选只来自部门成员，且排除高位人员
  - [ ] pandora_actions/test/admin/organization/organization_controller_test.dart::管理员与创始人不能被加入部门
  - [ ] pandora_actions/test/admin/organization/organization_policy_test.dart::候选与新增仍受职位上限约束
- Assertion scope: 管理员、创始人与部门老总同样不出现
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

### Requirement: 部门成员关系移除遵循团队一致性

#### Scenario: 移除仍负责团队的用户部门关系

- Test/check:
  - [ ] pandora_actions/test/admin/organization/admin_department_membership_test.dart::400 破坏团队一致性：保留表单并显示先移除团队关系/更换负责人指引
  - [ ] pandora_actions/test/admin/organization/organization_department_membership_controller_test.dart::400 破坏团队一致性：保留关系并映射为先移除团队/更换负责人
- Assertion scope: 系统清空其团队负责人槽位与团队归属，写入新部门；页面展示成功与新归属
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 移除仍加入团队的用户部门关系

- Test/check:
  - [ ] pandora_actions/test/admin/organization/admin_department_membership_test.dart::移除仍加入团队的用户：确认时预提示，失败后仍保留
- Assertion scope: 系统同时清空团队归属并保留新部门，不显示为失败
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

### Requirement: 团队成员候选来自真实部门成员

#### Scenario: 只显示部门内合法候选人

- Test/check:
  - [ ] pandora_actions/test/admin/organization/admin_department_membership_test.dart::团队成员候选只来自部门成员，且排除高位人员
  - [ ] pandora_actions/test/admin/organization/organization_controller_test.dart::成员候选排除现有成员与超过团队层级的人员
- Assertion scope: 候选为合法层级人员，排除管理员、创始人、部门老总与未知层级；已在其他团队者标记为将替换原团队
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 缺少部门归属的指引

- Test/check:
  - [ ] pandora_actions/test/admin/organization/organization_department_membership_controller_test.dart::人员没有部门时回落到可维护部门并保留提示
  - [ ] pandora_actions/test/admin/organization/admin_organization_page_test.dart::任命负责人：部门一致性不满足时前端拒绝且不调用仓库
- Assertion scope: 系统在同一事务设置团队所属部门，页面不显示“先补部门”阻断；若层级不合法则拒绝并说明
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

### Requirement: 组织与人员上下文双向进入并刷新

#### Scenario: 人员详情进入部门成员维护

- Test/check:
  - [ ] pandora_actions/test/admin/organization/admin_membership_router_flow_test.dart::人员详情进入组织维护，返回按钮可取回并刷新原人员详情
  - [ ] pandora_actions/test/admin/organization/admin_department_membership_test.dart::按部门上下文进入而非默认首节点
- Assertion scope: 组织页直接选中该部门并提示当前用户，返回人员详情后归属重新读取
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 组织成员进入人员详情

- Test/check:
  - [ ] pandora_actions/test/admin/organization/admin_department_membership_test.dart::成员行打开人员详情，返回后刷新组织数据
- Assertion scope: 人员页直接打开该用户详情，而非列表默认首位
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 切换会话或返回

- Test/check:
  - [ ] pandora_actions/test/admin/organization/admin_department_membership_test.dart::会话标识变化时重建控制器并重新读取
  - [ ] pandora_actions/test/admin/organization/admin_membership_router_flow_test.dart::同一用户职位变化会重建组织页并重新读取
  - [ ] pandora_actions/test/admin/organization/organization_department_membership_controller_test.dart::控制器释放后迟到的读取不写回旧数据
  - [ ] pandora_actions/test/admin/organization/admin_department_membership_test.dart::目标节点不存在时明确说明并回退
- Assertion scope: 旧响应不得覆盖新上下文，页面显示当前真实状态或明确说明
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

### Requirement: 负责人缺部门的可恢复错误

#### Scenario: 管理员修复负责人部门归属后再次提交

- Test/check:
  - [ ] pandora_actions/test/admin/organization/admin_department_membership_test.dart::管理员确认加入部门后可再次提交原任命
  - [ ] pandora_actions/test/admin/organization/organization_department_membership_controller_test.dart::负责人缺部门时仅管理员/创始人获得明确恢复项
- Assertion scope: 页面保留原表单，提供显式“按团队部门修正”确认；确认后再次提交原任命成功
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 无权限不提供恢复

- Test/check:
  - [ ] pandora_actions/test/admin/organization/organization_policy_test.dart::没有任何维护资格
  - [ ] pandora_actions/test/admin/organization/organization_department_membership_controller_test.dart::部门老总可为本人部门合法团队长恢复，但不能为高位人员恢复
- Assertion scope: 只显示原校验失败与字段，不显示修正入口
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 层级不合法不提供恢复

- Test/check:
  - [ ] pandora_actions/test/admin/organization/organization_department_membership_controller_test.dart::部门老总可为本人部门合法团队长恢复，但不能为高位人员恢复
- Assertion scope: 不显示修正入口，管理员也不能通过恢复入口绕过层级
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 未指定或不存在目标

- Test/check:
  - [ ] pandora_actions/test/admin/organization/organization_department_membership_controller_test.dart::未指定/不存在团队不生成恢复项
- Assertion scope: 不生成人员/部门恢复项，不猜测目标
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 表单异步异常

- Test/check:
  - [ ] pandora_actions/test/admin/organization/admin_department_membership_test.dart::表单接住异步异常，保留输入与失败说明
- Assertion scope: 页面接住异常并显示统一失败，保留字段与可重试动作，不显示无依据的部门修正
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

### Requirement: 部门成员读取的失败与空结果区分

#### Scenario: 空部门成员

- Test/check:
  - [ ] pandora_actions/test/admin/organization/admin_department_membership_test.dart::空部门成员显示空结果且不提供失败重试
- Assertion scope: 显示暂无成员，不显示失败或重试
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 部门成员读取失败

- Test/check:
  - [ ] pandora_actions/test/admin/organization/admin_organization_page_test.dart::读取失败后可由数据区重试恢复
  - [ ] pandora_actions/test/admin/organization/organization_controller_test.dart::空结果是成功的空集合（不是失败）
- Assertion scope: 显示真实失败与重试入口，不把空列表冒充成功
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

### Requirement: 组织维护人员字段统一使用职工树

#### Scenario: 团队成员候选仍受限制

- Test/check:
  - [ ] pandora_actions/test/admin/organization/admin_department_membership_test.dart::团队成员候选只来自部门成员，且排除高位人员
  - [ ] pandora_actions/test/admin/organization/organization_people_lookup_repository_test.dart::管理端按账号搜索，回填部门后仍保留账号并遵守候选交集
- Assertion scope: 只能拖入原业务允许的真实候选，不能因从其他部门树节点拖入而绕过层级
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 清空可选负责人

- Test/check:
  - [ ] pandora_actions/test/admin/organization/organization_empty_picker_test.dart::空候选显示字段说明、禁用选择且可清空已有可选负责人
- Assertion scope: 草稿负责人为空，取消则保留原值，最终提交沿用负责人可空与角色释放合同
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 管理端按账号搜索

- Test/check:
  - [ ] pandora_actions/test/admin/organization/organization_people_lookup_repository_test.dart::管理端按账号搜索，回填部门后仍保留账号并遵守候选交集
- Assertion scope: 仍可找到该候选，确认前后仍遵守原人员范围与草稿规则
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 空候选不能进入选择

- Test/check:
  - [ ] pandora_actions/test/admin/organization/organization_empty_picker_test.dart::空候选显示字段说明、禁用选择且可清空已有可选负责人
- Assertion scope: 显示空候选说明且拖拽不可用，不打开只剩部门的树，已有可移除标签仍可清空
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

### Requirement: 用户池拖拽分配

#### Scenario: 拖入部门与团队

- Test/check:
  - [ ] pandora_actions/test/admin/organization/admin_organization_page_test.dart::testDragDropAssignsAndClears
- Assertion scope: 第一次写入部门，第二次写入团队并保持部门一致；页面显示真实新归属
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 拖回用户池

- Test/check:
  - [ ] pandora_actions/test/admin/organization/admin_organization_page_test.dart::testDragDropAssignsAndClears
- Assertion scope: 该用户部门、团队与负责人槽位按规则清空，其它组织不受影响
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 拖拽失败回滚

- Test/check:
  - [ ] pandora_actions/test/admin/organization/admin_organization_page_test.dart::testDragDropAssignsAndClears
- Assertion scope: 本地显示恢复原节点与人数，不把失败显示为已移动
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 拖拽不扩大权限

- Test/check:
  - [ ] pandora_actions/test/admin/organization/admin_organization_page_test.dart::testDragDropAssignsAndClears
- Assertion scope: 不提供可投放目标，直接调用接口仍被服务端拒绝
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

### Requirement: 创始人管理员只读区

#### Scenario: 顶层只读展示

- Test/check:
  - [ ] pandora_actions/test/admin/organization/admin_organization_page_test.dart::testTopLevelReadOnlyArea
- Assertion scope: 显示创始人、管理员及其真实姓名/账号，不显示拖拽或编辑入口
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 顶层不能被拖拽

- Test/check:
  - [ ] pandora_actions/test/admin/organization/admin_organization_page_test.dart::testTopLevelReadOnlyArea
- Assertion scope: 不提供投放目标，提交也被服务端拒绝
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 区域不授予额外权限

- Test/check:
  - [ ] pandora_actions/test/admin/organization/admin_organization_page_test.dart::testTopLevelReadOnlyArea
- Assertion scope: 不新增任务查看、审核或角色变更授权，任务仍按当前规则判定
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

## frontend--admin-personnel

### Requirement: 人员增删仅限管理员

#### Scenario: 管理员增删人员

- Test/check:
  - [ ] pandora_actions/test/admin/personnel/admin_personnel_page_test.dart::提交成功后一次性交付初始密码，关闭后不再显示
  - [ ] pandora_actions/test/admin/personnel/admin_personnel_page_test.dart::确认后标记为已离职并保留记录，界面同步状态
- Assertion scope: 系统执行对应生命周期操作并保留记录
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 非管理员增删人员

- Test/check:
  - [ ] pandora_actions/test/admin/personnel/admin_personnel_page_test.dart::非管理员看不到任何写入口，详情只读
  - [ ] pandora_actions/test/admin/personnel/personnel_form_controller_test.dart::非管理员提交被拦截，不调用 repository
- Assertion scope: 系统拦截该操作，不提供对应入口
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

### Requirement: 人员页不提供角色变更控件

#### Scenario: 管理员看到职位变更控件

- Test/check:
  - [ ] pandora_actions/test/admin/personnel/personnel_form_dialog_test.dart::新建表单：只对必要的结构检查给出错误文字且不调用数据层
  - [ ] pandora_actions/test/admin/personnel/admin_personnel_page_test.dart::提交成功后一次性交付初始密码，关闭后不再显示
  - [ ] pandora_actions/test/admin/personnel/personnel_form_controller_test.dart::编辑模式预填原值，提交走变更而不是新增
- Assertion scope: 角色为只读文本，提供“前往组织页任命”的说明性入口，不提供角色下拉或权限组编辑
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 非管理员不提供职位变更

- Test/check:
  - [ ] pandora_actions/test/admin/personnel/admin_personnel_page_test.dart::非管理员看不到任何写入口，详情只读
  - [ ] pandora_actions/test/admin/personnel/personnel_models_test.dart::部门老总可查看他人但不可写、不可重置
- Assertion scope: 角色字段只读，无角色、职位或权限组编辑入口
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 不新增解释性文案

- Test/check:
  - [ ] pandora_actions/test/admin/personnel/personnel_form_dialog_test.dart::职位字段周边不新增授权差异解释文案
- Assertion scope: 保留既有字段标签与只读语义，不堆叠权限规则说明；只提示角色由组织任命决定
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

### Requirement: 完整的人员生命周期

#### Scenario: 覆盖完整生命周期

- Test/check:
  - [ ] pandora_actions/test/admin/personnel/admin_personnel_page_test.dart::提交成功后一次性交付初始密码，关闭后不再显示
  - [ ] pandora_actions/test/admin/personnel/admin_personnel_page_test.dart::管理员变更资料走独立表单，不含密码字段
  - [ ] pandora_actions/test/admin/personnel/admin_personnel_page_test.dart::确认后标记为已离职并保留记录，界面同步状态
  - [ ] pandora_actions/test/admin/personnel/admin_personnel_page_test.dart::管理员确认后重置并一次性交付新密码，详情此后不回显
- Assertion scope: 覆盖录入、变更、离职与复职，不只是一个添加按钮
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 离职不删除记录

- Test/check:
  - [ ] pandora_actions/test/admin/personnel/admin_personnel_page_test.dart::确认后标记为已离职并保留记录，界面同步状态
  - [ ] pandora_actions/test/admin/personnel/personnel_detail_controller_test.dart::管理员离职成功后记录仍在且状态为已离职
- Assertion scope: 其记录被标记为 `DISABLED` 并保留，归属字段保留但不再作为有效归属展示
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

### Requirement: 人员详情呈现部门与团队归属

#### Scenario: 展示多部门与多团队归属

- Test/check:
  - [ ] pandora_actions/test/admin/personnel/personnel_membership_flow_test.dart::展示多部门与多团队归属，不覆盖多对多关系
- Assertion scope: 详情分别显示当前部门、当前团队与负责人槽位，不把历史多归属合并为当前多值
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 空归属

- Test/check:
  - [ ] pandora_actions/test/admin/personnel/personnel_membership_flow_test.dart::空归属显示成功空结果与分配入口，不提供失败重试
- Assertion scope: 显示暂无归属，不提供失败重试
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 归属读取失败

- Test/check:
  - [ ] pandora_actions/test/admin/personnel/personnel_membership_flow_test.dart::归属读取失败显示真实失败并可重试恢复
- Assertion scope: 人员资料仍可查看，归属区域显示真实失败并可重试
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

### Requirement: 人员归属按授权进入维护入口

#### Scenario: 管理员进入部门维护

- Test/check:
  - [ ] pandora_actions/test/admin/personnel/personnel_membership_flow_test.dart::展示真实多部门/团队角色，并可携带用户与节点进入维护
  - [ ] pandora_actions/test/admin/organization/admin_membership_router_flow_test.dart::人员详情进入组织维护，返回按钮可取回并刷新原人员详情
- Assertion scope: 组织页选中该部门并携带该人员上下文，返回后归属刷新
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 团队长进入本人团队

- Test/check:
  - [ ] pandora_actions/test/admin/personnel/personnel_membership_flow_test.dart::团队长对本人负责团队显示成员维护入口
- Assertion scope: 进入该团队成员栈上下文，不能进入部门维护
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 无权不提供写动作

- Test/check:
  - [ ] pandora_actions/test/admin/personnel/personnel_membership_flow_test.dart::无维护资格时只呈现归属文本，不提供部门或团队写入口
  - [ ] pandora_actions/test/admin/personnel/admin_personnel_page_test.dart::非管理员看不到任何写入口，详情只读
- Assertion scope: 只呈现真实归属，不提供部门或团队写入口
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 部门老总维护本部门普通成员

- Test/check:
  - [ ] pandora_actions/test/admin/personnel/personnel_membership_flow_test.dart::部门老总可维护本人负责部门的普通成员
- Assertion scope: 可进入该部门成员维护，不因目标是普通成员而被额外拒绝
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 部门老总维护本部门团队成员

- Test/check:
  - [ ] pandora_actions/test/admin/personnel/personnel_membership_flow_test.dart::部门老总可维护本部门团队的普通成员
- Assertion scope: 可进入该团队成员维护，不因团队另有负责人而被额外拒绝
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 部门老总不能维护其他部门

- Test/check:
  - [ ] pandora_actions/test/admin/personnel/personnel_membership_flow_test.dart::部门老总对其他部门的归属不提供写入口
- Assertion scope: 不提供该部门归属写入口
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 人员层级不合法不提供入口

- Test/check:
  - [ ] pandora_actions/test/admin/personnel/personnel_membership_flow_test.dart::管理员/创始人目标不提供部门或团队维护入口
  - [ ] pandora_actions/test/admin/personnel/personnel_membership_flow_test.dart::部门老总目标只提供部门入口，不提供团队入口
- Assertion scope: 不提供对应部门或团队写入口，管理员操作时也不例外
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 组织归属预选排除不合法人员

- Test/check:
  - [ ] pandora_actions/test/admin/organization/organization_department_membership_controller_test.dart::候选先排除超出组织层级的人员，成员与负责人候选分开
- Assertion scope: 目标组织层级不合法的人员不进入可选结果，管理员操作时也不例外
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

### Requirement: 新增人员后可继续分配归属

#### Scenario: 创建后继续分配

- Test/check:
  - [ ] pandora_actions/test/admin/personnel/personnel_membership_flow_test.dart::创建成功交付密码后可继续进入组织分配
- Assertion scope: 组织页携带新人员标识进入可维护部门，返回后人员列表刷新
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 创建后稍后分配

- Test/check:
  - [ ] pandora_actions/test/admin/personnel/personnel_membership_flow_test.dart::选择稍后分配不影响人员创建结果
- Assertion scope: 人员创建结果保留，列表可看到该人员，稍后仍可从详情进入合法的归属维护
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 新建管理员或创始人后继续分配

- Test/check:
  - [ ] pandora_actions/test/admin/personnel/personnel_membership_flow_test.dart::管理员创建后不提供继续分配入口
  - [ ] pandora_actions/test/admin/personnel/personnel_membership_flow_test.dart::创始人创建后不提供继续分配入口
- Assertion scope: 不提供创建管理员/创始人的选项；新人员默认员工，顶层角色不可经创建流程产生
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 新建部门老总后继续分配

- Test/check:
  - [ ] pandora_actions/test/admin/personnel/personnel_membership_flow_test.dart::部门老总创建后只提供部门继续分配
- Assertion scope: 仅提供合法部门/团队目标；部门老总角色须后续经部门负责人任命取得，不在创建时选择
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

### Requirement: 人员资料字段校验与错误反馈

#### Scenario: 身份证位数不足

- Test/check:
  - [ ] pandora_actions/test/admin/personnel/admin_personnel_page_test.dart::testPersonnelPageUnderNewRules
- Assertion scope: 该字段旁呈现位数提示，不发起请求
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 身份证号必填

- Test/check:
  - [ ] pandora_actions/test/admin/personnel/admin_personnel_page_test.dart::testPersonnelPageUnderNewRules
- Assertion scope: 该字段旁呈现必填提示，不发起请求
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 身份证日期或校验位无效

- Test/check:
  - [ ] pandora_actions/test/admin/personnel/admin_personnel_page_test.dart::testPersonnelPageUnderNewRules
- Assertion scope: 该字段旁呈现对应错误，不发起请求
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 邮箱缺少域名点号

- Test/check:
  - [ ] pandora_actions/test/admin/personnel/admin_personnel_page_test.dart::testPersonnelPageUnderNewRules
- Assertion scope: 该字段旁呈现格式提示，不发起请求
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 生日选择未来日期

- Test/check:
  - [ ] pandora_actions/test/admin/personnel/admin_personnel_page_test.dart::testPersonnelPageUnderNewRules
- Assertion scope: 身份证号字段旁呈现日期无效提示，不发起请求
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 合法证件号推导生日

- Test/check:
  - [ ] pandora_actions/test/admin/personnel/admin_personnel_page_test.dart::testPersonnelPageUnderNewRules
- Assertion scope: 表单实时显示该证件号的出生日期，且没有可编辑的日期控件
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 字段错误就近显示且保留草稿

- Test/check:
  - [ ] pandora_actions/test/admin/personnel/admin_personnel_page_test.dart::testPersonnelPageUnderNewRules
- Assertion scope: 对应输入项旁显示服务端文案，其余已填内容保留；创建冲突按在岗/离职给出不同下一步
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 更新本人原身份证号不冲突

- Test/check:
  - [ ] pandora_actions/test/admin/personnel/admin_personnel_page_test.dart::testEditKeepsOwnIdCard
- Assertion scope: 表单不显示重复提示、不发起冲突跳转，允许保存其它字段；查重排除当前人员
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

### Requirement: 人员表单登记身份证号邮箱与生日

#### Scenario: 只读推导生日

- Test/check:
  - [ ] pandora_actions/test/admin/personnel/admin_personnel_page_test.dart::testPersonnelPageUnderNewRules
- Assertion scope: 表单显示推导生日，提交 payload 不包含 `birthday`，且没有独立日期控件
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 留空提交

- Test/check:
  - [ ] pandora_actions/test/admin/personnel/admin_personnel_page_test.dart::testPersonnelPageUnderNewRules
- Assertion scope: 请求成功，邮箱为空，请求不包含 `birthday`，也没有可独立留空或清除的生日输入项
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 不提交生日

- Test/check:
  - [ ] pandora_actions/test/admin/personnel/admin_personnel_page_test.dart::testPersonnelPageUnderNewRules
- Assertion scope: 请求不携带 `birthday`，旧后端生日字段即使存在也不作为写入或展示依据
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 列表不出现身份证号

- Test/check:
  - [ ] pandora_actions/test/admin/personnel/admin_personnel_page_test.dart::testPersonnelPageUnderNewRules
- Assertion scope: 列表行只有登录名、姓名、角色、电话、MBTI 与状态，不含身份证号；角色只读
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

### Requirement: 复职入口与重复身份证提示

#### Scenario: 离职人员复职

- Test/check:
  - [ ] pandora_actions/test/admin/personnel/admin_personnel_page_test.dart::testReactivationAndDuplicateIdPrompts
- Assertion scope: 用户恢复在职、归属清空、角色为员工，列表与详情刷新；密码不重置
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 新增命中在岗身份证

- Test/check:
  - [ ] pandora_actions/test/admin/personnel/admin_personnel_page_test.dart::testReactivationAndDuplicateIdPrompts
- Assertion scope: 表单提示“已有此人（仍然在岗）”，不创建重复人员，不跳转复职
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 新增命中离职身份证

- Test/check:
  - [ ] pandora_actions/test/admin/personnel/admin_personnel_page_test.dart::testReactivationAndDuplicateIdPrompts
- Assertion scope: 表单提示“请为其办理复职（已离职）”，提供复职确认入口，不创建重复人员
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

## frontend--field-task-detail

### Requirement: 新建任务选择固定所属部门

#### Scenario: 普通创建人使用本人部门

- Test/check:
  - [ ] pandora_actions/test/field/task_detail/task_detail_page_test.dart::testCreateTaskRequiresDepartment
- Assertion scope: 所属部门显示本人当前部门且只读，提交携带该部门并成功创建
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 顶层创建人显式选择

- Test/check:
  - [ ] pandora_actions/test/field/task_detail/task_detail_page_test.dart::testCreateTaskRequiresDepartment
- Assertion scope: 提供有效部门选择器且必填，未选择时不允许提交
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 无部门普通人员不能提交

- Test/check:
  - [ ] pandora_actions/test/field/task_detail/task_detail_page_test.dart::testCreateTaskRequiresDepartment
- Assertion scope: 页面提示先分配部门并禁用提交，不发送无部门创建请求
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

## frontend--people-lookup

### Requirement: 共享人员层级查找

#### Scenario: 部门直属成员

- Test/check:
  - [ ] pandora_actions/test/shared/people_lookup_page_test.dart::departmentDirectMembersRemainVisible
- Assertion scope: 通过部门全部人员仍可找到，不因没有团队而遗漏
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 其他人员

- Test/check:
  - [ ] pandora_actions/test/shared/people_lookup_api_repository_test.dart::其他人员只包含管理员创始人及无有效部门人员，部门关系失败不冒充无部门
- Assertion scope: 管理员、创始人及无当前有效部门的在职人员可出现；部门关系读取失败不冒充无部门或空列表
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 多组织与同页去重

- Test/check:
  - [ ] pandora_actions/test/shared/people_lookup_page_test.dart::逐级进入返回、限定候选去重、最底层点击人员不执行操作
  - [ ] pandora_actions/test/shared/people_lookup_api_repository_test.dart::真实请求逐级加载部门团队成员，按业务候选范围过滤并按id去重
- Assertion scope: 迁移后只展示其当前单一部门/团队归属，同一列表只显示一条人员行；历史多归属不复制为当前事实，也不伪造唯一归属
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 未提供人员点击回调

- Test/check:
  - [ ] pandora_actions/test/shared/people_lookup_page_test.dart::withoutOnPersonTapPersonRowsRemainReadOnlyNoFakeSemantics
- Assertion scope: 可查询人员行没有业务导航动作或选中态；无权人员无点击动作且不弹提示，部门与团队行仍可逐级进入和返回
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 提供人员点击回调

- Test/check:
  - [ ] pandora_actions/test/shared/people_lookup_page_test.dart::onPersonTapFiresOnceWithLookupPerson
- Assertion scope: 只调用一次回调并传入该人员的 `LookupPerson`，不弹出选择结果、不提交组织变更，人员查找状态留在原层级
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 回调不是授权范围

- Test/check:
  - [ ] pandora_actions/test/shared/people_lookup_page_test.dart::allowedPersonIdsOnlyNarrowsCandidatesNotAuthorizes
  - [ ] pandora_actions/test/field/person_calendar/person_calendar_permission_test.dart::callbackPayloadAloneCannotAuthorizeTargetData
- Assertion scope: 它只过滤可见候选，不向回调或目标业务传递授权结论；目标数据仍由服务端授权决定
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

## standard--backend-data-model-common

### Requirement: 实体与关系只做逻辑删除并保留历史

#### Scenario: 删除即标记

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/DailyItemMysqlTest.java::deleteKeepsPhysicalRowAndHidesFromRange
- Assertion scope: 该记录被标记为已停用/失效，记录仍在存储中；部门归档同样不删除任务、团队或历史关系
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 数据访问层仅保留窄删除

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserTeamRepositoryContractTest.java::repositoryExposesOnlyNarrowPhysicalDelete
- Assertion scope: 不存在针对实体表、用户—部门或用户—团队关系的物理删除方法；显式移除也只置失效
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 显式手动关系行物理移除

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserTeamRemovalSqliteTest.java::physicalDeleteIsScopedAndReportsAbsence
- Assertion scope: 关系行被置为失效并保留，用户与团队/部门实体保留；不存在物理移除路径
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 自动失效不是物理删除

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/RelationLifecycleSqliteTest.java::teamDeletionDisablesMembership
- Assertion scope: 关系行置为失效并保留，不调用物理删除窄接口
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。

#### Scenario: 评论无逻辑删除回退

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/CommentAppendOnlyContractTest.java::controllerServiceRepositoryAndEntityDoNotExposeDeletionOrRestoreCapabilities
- Assertion scope: 不提供删除、停用或恢复方法，公共逻辑删除约定不为禁删评论新增能力；旧 disabled 仅作不可写的历史数据过滤标记
- Coverage note: 复用既有测试类；所列断言为本次计划，需修改或补充后确认，当前未执行。
