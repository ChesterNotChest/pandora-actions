# Test Plan

## backend--department

### Requirement: 创始人创立部门并任命负责人

#### Scenario: 创始人创立部门

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/DepartmentServiceTest.java::appointmentRejectsRootsAllowsTransfers
- Assertion scope: 计划断言：该部门存在，被任命者成为该部门负责人并取得部门老总角色；创建请求未携带负责人

#### Scenario: 管理员指定不合法负责人也不是豁免

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/DepartmentServiceTest.java::appointmentRejectsRootsAllowsTransfers
- Assertion scope: 计划断言：返回 `VALIDATION_FAILED(userId)`，不因全局能力放行；合法在职普通人或现任负责人可调任并释放原槽位；已离职/不存在用户按 `NOT_FOUND` 处理

### Requirement: 部门任命锁后使用最新用户与槽位事实

#### Scenario: 锁后职位不合格被拒

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserDepartureCascadeSqliteTest.java::appointmentUsesLatestSlot
- Assertion scope: 计划断言：已离职返回 `NOT_FOUND`，管理员/创始人返回 `VALIDATION_FAILED(userId)`；若只是已有其他负责人槽，则释放原槽后完成合法调任，不保存半写

### Requirement: 离职清空部门负责人并保留部门

#### Scenario: 任命先提交时离职清空负责人

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserDepartureCascadeSqliteTest.java::departureClearsDepartmentLeader
- Assertion scope: 计划断言：离职看到该负责人引用并将其置空，部门记录与离职用户归属字段保留；受影响任务按规则顺延

### Requirement: 部门逻辑删除即归档并保留任务

#### Scenario: 删除含团队的部门

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/DepartmentServiceTest.java::archiveDepartmentRetainsTasks
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationBusinessIntegrationTest.java::archiveClearsMembersWithoutTaskWrites
- Assertion scope: 计划断言：部门及下属团队一并被标记为归档，不再计入有效部门数与团队数；全部成员（含离职人员）归属与槽位清空，任务字段/关联行/disabled/历史保留，仅本部门任务个人顺序清空，管理员从归档区只读

### Requirement: 部门业务异常按统一错误族映射

#### Scenario: 部门失败按操作条件映射

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/DepartmentControllerTest.java::departmentErrorMatrix
  - [ ] pandora_server/src/com/pandora/server/tests/DepartmentServiceTest.java::dirtyLeaderSlotNotAutoRepaired
- Assertion scope: 计划断言：返回对应稳定 code 和 HTTP 状态，并保持所列数据效果

#### Scenario: 创建被拦截与不存在相区分

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/DepartmentControllerTest.java::departmentErrorMatrix
  - [ ] pandora_server/src/com/pandora/server/tests/DepartmentServiceTest.java::dirtyLeaderSlotNotAutoRepaired
- Assertion scope: 计划断言：前者返回 `NOT_FOUND`，后者返回 `FORBIDDEN`，两者 code 不同，且不透露部门负责人信息

#### Scenario: 负责人不存在拒绝写入

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/DepartmentControllerTest.java::departmentErrorMatrix
  - [ ] pandora_server/src/com/pandora/server/tests/DepartmentServiceTest.java::dirtyLeaderSlotNotAutoRepaired
- Assertion scope: 计划断言：返回 `NOT_FOUND`，不写入部门负责人，已有部门记录不被修改

#### Scenario: 字段非法先于授权

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/DepartmentControllerTest.java::departmentErrorMatrix
  - [ ] pandora_server/src/com/pandora/server/tests/DepartmentServiceTest.java::dirtyLeaderSlotNotAutoRepaired
- Assertion scope: 计划断言：返回 `VALIDATION_FAILED` 并指明字段，不进入目标读取或权限判定

#### Scenario: 基准无权不读目标

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/DepartmentControllerTest.java::departmentErrorMatrix
  - [ ] pandora_server/src/com/pandora/server/tests/DepartmentServiceTest.java::dirtyLeaderSlotNotAutoRepaired
- Assertion scope: 计划断言：先返回 `FORBIDDEN`，不读取部门或负责人

#### Scenario: 部门老总遇不存在部门

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/DepartmentControllerTest.java::departmentErrorMatrix
  - [ ] pandora_server/src/com/pandora/server/tests/DepartmentServiceTest.java::dirtyLeaderSlotNotAutoRepaired
- Assertion scope: 计划断言：返回 `FORBIDDEN`，不以 `NOT_FOUND` 泄露部门是否存在

#### Scenario: 管理员遇不存在部门

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/DepartmentControllerTest.java::departmentErrorMatrix
  - [ ] pandora_server/src/com/pandora/server/tests/DepartmentServiceTest.java::dirtyLeaderSlotNotAutoRepaired
- Assertion scope: 计划断言：返回 `NOT_FOUND`，不写入或归档任何部门

#### Scenario: 不合法负责人按校验失败处理

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/DepartmentControllerTest.java::departmentErrorMatrix
  - [ ] pandora_server/src/com/pandora/server/tests/DepartmentServiceTest.java::dirtyLeaderSlotNotAutoRepaired
- Assertion scope: 计划断言：返回 `VALIDATION_FAILED(400, userId)`，不写入部门负责人；合法在职普通人或现任负责人可调任；离职/不存在用户按 `NOT_FOUND` 处理

#### Scenario: 目标不存在仍为 404

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/DepartmentControllerTest.java::departmentErrorMatrix
  - [ ] pandora_server/src/com/pandora/server/tests/DepartmentServiceTest.java::dirtyLeaderSlotNotAutoRepaired
- Assertion scope: 计划断言：仍返回 `NOT_FOUND`，不因负责人层级校验改为 400

#### Scenario: 持久化失败不改记录

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/DepartmentControllerTest.java::departmentErrorMatrix
  - [ ] pandora_server/src/com/pandora/server/tests/DepartmentServiceTest.java::dirtyLeaderSlotNotAutoRepaired
- Assertion scope: 计划断言：返回 `INTERNAL_ERROR` 且不含堆栈，名称、负责人、成员归属与受影响任务保持原值

#### Scenario: 历史脏槽位阻断而非自动修复

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/DepartmentControllerTest.java::departmentErrorMatrix
  - [ ] pandora_server/src/com/pandora/server/tests/DepartmentServiceTest.java::dirtyLeaderSlotNotAutoRepaired
- Assertion scope: 计划断言：返回 `STATE_CONFLICT` 并报告不变量，不静默清槽、不择一保留；读取同样不偷偷修复

### Requirement: 部门接口面

#### Scenario: 集合读取

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/DepartmentControllerTest.java::departmentEndpointsAndArchiveDelete
- Assertion scope: 计划断言：返回统一结构，数据字段为分页的未归档部门摘要集合

#### Scenario: 按名称过滤

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/DepartmentControllerTest.java::departmentEndpointsAndArchiveDelete
- Assertion scope: 计划断言：只返回未归档且部门名包含该片段的部门；无匹配时返回成功的空集合

#### Scenario: 创建与修改的端点分离

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/DepartmentControllerTest.java::departmentEndpointsAndArchiveDelete
- Assertion scope: 计划断言：前者返回 `FORBIDDEN`，后者在其负责该部门时放行；两者均不写负责人

#### Scenario: 删除端点

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/DepartmentControllerTest.java::departmentEndpointsAndArchiveDelete
- Assertion scope: 计划断言：执行逻辑删除/归档，部门与团队失效、成员与槽清空、任务字段/关联行/disabled/历史保持不变，仅本部门任务个人顺序在同一事务清空；由部门删除派生归档，管理员只用独立只读查询访问；不物理删除任何记录

### Requirement: 部门负责人命令接口

#### Scenario: 任命部门负责人

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/DepartmentControllerTest.java::leaderCommandEndpoints
  - [ ] pandora_server/src/com/pandora/server/tests/DepartmentServiceTest.java::leaderCommandTransfersAndClears
- Assertion scope: 计划断言：目标部门负责人写入该用户，用户部门为本部门、团队为空、角色为部门老总，原槽位释放
- Coverage note: 本次新增/改写的断言；计划扩展现有测试类或新增同名方法，方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 改任部门负责人

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/DepartmentControllerTest.java::leaderCommandEndpoints
  - [ ] pandora_server/src/com/pandora/server/tests/DepartmentServiceTest.java::leaderCommandTransfersAndClears
- Assertion scope: 计划断言：甲的负责人槽清空并派生员工，乙取得唯一负责人槽；部门始终只有一个负责人
- Coverage note: 本次新增/改写的断言；计划扩展现有测试类或新增同名方法，方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 清空部门负责人

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/DepartmentControllerTest.java::leaderCommandEndpoints
  - [ ] pandora_server/src/com/pandora/server/tests/DepartmentServiceTest.java::leaderCommandTransfersAndClears
- Assertion scope: 计划断言：负责人槽清空，原负责人保留本部门归属、团队为空、角色为员工；重复清空幂等成功
- Coverage note: 本次新增/改写的断言；计划扩展现有测试类或新增同名方法，方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 创建与修改不写负责人

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/DepartmentControllerTest.java::leaderCommandEndpoints
  - [ ] pandora_server/src/com/pandora/server/tests/DepartmentServiceTest.java::leaderCommandTransfersAndClears
- Assertion scope: 计划断言：整单返回 400 `VALIDATION_FAILED(leaderId)`，不创建/修改部门，不静默忽略
- Coverage note: 本次新增/改写的断言；计划扩展现有测试类或新增同名方法，方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 负责人命令授权

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/DepartmentControllerTest.java::leaderCommandEndpoints
  - [ ] pandora_server/src/com/pandora/server/tests/DepartmentServiceTest.java::leaderCommandTransfersAndClears
- Assertion scope: 计划断言：前者在槽位与层级不变量满足时成功，后者返回 `FORBIDDEN`，不因旧部门/团队关系放行
- Coverage note: 本次新增/改写的断言；计划扩展现有测试类或新增同名方法，方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 负责人命令失败整体回滚

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/DepartmentControllerTest.java::leaderCommandEndpoints
  - [ ] pandora_server/src/com/pandora/server/tests/DepartmentServiceTest.java::leaderCommandTransfersAndClears
- Assertion scope: 计划断言：部门负责人、用户归属、角色、任务与通知全部回滚，不留下半写负责人
- Coverage note: 本次新增/改写的断言；计划扩展现有测试类或新增同名方法，方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

### Requirement: 部门归档保留任务与历史

#### Scenario: 归档保留任务

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/DepartmentServiceTest.java::archiveRetainsTasksAndClearsAffiliations
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationBusinessIntegrationTest.java::archiveEligibilityNoSuccessionNoBackfill
  - [X] pandora_server/src/com/pandora/server/tests/DepartmentServiceTest.java::archiveClearsDepartmentTaskDisplayOrdersInSameTransaction
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationBusinessIntegrationTest.java::archiveClearsDisplayOrdersAndKeepsRelations
- Assertion scope: 计划断言：其任务仍存在且保留原状态、完成时间、创建人、历史负责人、关联行/disabled与历史，不被删除或挂到其他部门；不改写任务字段、关联行或disabled，仅清空本部门任务个人顺序，不增加任务归档字段；仅清空本部门任务个人顺序，关联行/disabled/任务与历史保留
- Coverage note: DepartmentServiceTest::archiveClearsDepartmentTaskDisplayOrdersInSameTransaction 已执行，只验证 lock→cleaner→save，不真实事务；OrganizationBusinessIntegrationTest::archiveClearsDisplayOrdersAndKeepsRelations 仍未实现，保留 [ ]，因现有 legacy HTTP 全链 fixture 无 task_user 设置。

#### Scenario: 归档清空在职与离职成员归属

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/DepartmentServiceTest.java::archiveRetainsTasksAndClearsAffiliations
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationBusinessIntegrationTest.java::archiveEligibilityNoSuccessionNoBackfill
- Assertion scope: 计划断言：全部人员的部门/团队字段被清空、负责人槽被清空，包括离职人员；用户、任务与历史记录保留

#### Scenario: 归档只读且免普通顺延

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/DepartmentServiceTest.java::archiveRetainsTasksAndClearsAffiliations
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationBusinessIntegrationTest.java::archiveEligibilityNoSuccessionNoBackfill
- Assertion scope: 计划断言：管理员只读任务；系统不补入部门负责人/创始人作为普通负责人、不重审、不补投历史通知；管理员只用独立归档 getter 读取，不依赖任何管理员关联

#### Scenario: 归档幂等

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/DepartmentServiceTest.java::archiveRetainsTasksAndClearsAffiliations
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationBusinessIntegrationTest.java::archiveEligibilityNoSuccessionNoBackfill
- Assertion scope: 计划断言：部门只进入归档状态一次，团队和用户字段清理幂等，任务字段/关联行/disabled不被归档改写、仅个人顺序清空；已归档任务历史负责人保持原值

### Requirement: 部门负责人槽与成员归属一致性

#### Scenario: 负责人必须属于本部门且无团队

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationInvariantConcurrencySqliteTest.java::deptLeaderSlotInvariant
  - [ ] pandora_server/src/com/pandora/server/tests/UserDepartureCascadeSqliteTest.java::moveAndRemoveReleaseLeaderSlot
- Assertion scope: 计划断言：该用户在职、部门 D、团队为空；若任一项不成立，则该槽位为非法状态并阻断迁移/写入

#### Scenario: 部门老总调任团队长释放部门槽

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationInvariantConcurrencySqliteTest.java::deptLeaderSlotInvariant
  - [ ] pandora_server/src/com/pandora/server/tests/UserDepartureCascadeSqliteTest.java::moveAndRemoveReleaseLeaderSlot
- Assertion scope: 计划断言：原部门负责人槽清空，团队与部门归属同事务写入，角色改为团队长，不允许同时保留两个领导槽

#### Scenario: 移除部门负责人清槽

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationInvariantConcurrencySqliteTest.java::deptLeaderSlotInvariant
  - [ ] pandora_server/src/com/pandora/server/tests/UserDepartureCascadeSqliteTest.java::moveAndRemoveReleaseLeaderSlot
- Assertion scope: 计划断言：部门负责人槽清空，旧团队/归属按规则清理，普通移动保留合法新归属；不能出现引用仍指向已离开用户

#### Scenario: 读取不修复历史槽位

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationInvariantConcurrencySqliteTest.java::deptLeaderSlotInvariant
  - [ ] pandora_server/src/com/pandora/server/tests/UserDepartureCascadeSqliteTest.java::moveAndRemoveReleaseLeaderSlot
- Assertion scope: 计划断言：只返回真实事实或明确异常，不自动改用户部门、团队或负责人字段；显式修正/迁移后才恢复合法

### Requirement: 部门记录与负责人任命

#### Scenario: 部门有负责人

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/DepartmentServiceTest.java::leaderAffiliationInvariant
  - [ ] pandora_server/src/com/pandora/server/tests/DepartmentServiceTest.java::appointmentRejectsRootsAllowsTransfers
- Assertion scope: 计划断言：该部门记录包含其标识、名称与负责人，负责人有效归属本部门且无团队
- Coverage note: 本次新增/改写的断言；计划扩展现有测试类或新增同名方法，方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 负责人引用有效用户

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/DepartmentServiceTest.java::leaderAffiliationInvariant
  - [ ] pandora_server/src/com/pandora/server/tests/DepartmentServiceTest.java::appointmentRejectsRootsAllowsTransfers
- Assertion scope: 计划断言：拒绝写入并报告该用户不存在，已有部门记录与负责人不被修改
- Coverage note: 本次新增/改写的断言；计划扩展现有测试类或新增同名方法，方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 负责人职位不是部门老总

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/DepartmentServiceTest.java::leaderAffiliationInvariant
  - [ ] pandora_server/src/com/pandora/server/tests/DepartmentServiceTest.java::appointmentRejectsRootsAllowsTransfers
- Assertion scope: 计划断言：返回 `VALIDATION_FAILED(userId)`，不写入部门负责人；合法在职普通人或现任其他负责人可经任命调任并派生部门老总角色
- Coverage note: 本次新增/改写的断言；计划扩展现有测试类或新增同名方法，方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 未指定负责人

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/DepartmentServiceTest.java::leaderAffiliationInvariant
  - [ ] pandora_server/src/com/pandora/server/tests/DepartmentServiceTest.java::appointmentRejectsRootsAllowsTransfers
- Assertion scope: 计划断言：操作成功，部门负责人为空；不使任何非管理员或创始人自动获得该部门维护范围；创建/修改请求携带 `leaderId` 按非法字段拒绝
- Coverage note: 本次新增/改写的断言；计划扩展现有测试类或新增同名方法，方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 负责人任命派生部门老总

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/DepartmentServiceTest.java::leaderAffiliationInvariant
  - [ ] pandora_server/src/com/pandora/server/tests/DepartmentServiceTest.java::appointmentRejectsRootsAllowsTransfers
- Assertion scope: 计划断言：其角色按任命变为部门老总、团队清空，原负责人槽位被释放；不存在“任命不改职位”的独立资料写入口，也不存在部门 PUT 携带 leaderId 的旁路
- Coverage note: 本次新增/改写的断言；计划扩展现有测试类或新增同名方法，方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

## backend--role-permission

### Requirement: 组织归属不得包含高于组织层级的人员

#### Scenario: 部门老总不能成为团队成员或负责人

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationInvariantConcurrencySqliteTest.java::leaderSlotTransferMatrix
  - [ ] pandora_server/src/com/pandora/server/tests/UserAffiliationSqliteTest.java::legalTransferReleasesOldSlot
- Assertion scope: 计划断言：同一事务先释放其部门负责人槽位与旧归属：普通成员栈派生员工，团队负责人槽派生团队长；不得保留部门负责人槽位兼任

#### Scenario: 创始人不能被纳入部门

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationInvariantConcurrencySqliteTest.java::leaderSlotTransferMatrix
  - [ ] pandora_server/src/com/pandora/server/tests/UserAffiliationSqliteTest.java::legalTransferReleasesOldSlot
- Assertion scope: 计划断言：服务端拒绝写入，该用户的全局权限不构成合法归属依据

#### Scenario: 部门负责人职位必须对应

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationInvariantConcurrencySqliteTest.java::leaderSlotTransferMatrix
  - [ ] pandora_server/src/com/pandora/server/tests/UserAffiliationSqliteTest.java::legalTransferReleasesOldSlot
- Assertion scope: 计划断言：返回 `VALIDATION_FAILED(userId)`，不写入部门负责人；合法在职普通人或现任负责人可经调任释放原槽位并派生部门老总；已离职/不存在用户按引用存在性拒绝

#### Scenario: 团队负责人职位必须对应

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationInvariantConcurrencySqliteTest.java::leaderSlotTransferMatrix
  - [ ] pandora_server/src/com/pandora/server/tests/UserAffiliationSqliteTest.java::legalTransferReleasesOldSlot
- Assertion scope: 计划断言：返回 `VALIDATION_FAILED(userId)`，不写入团队负责人；合法在职员工、团队长或现任部门老总可经调任释放原槽位并派生团队长；已离职/不存在用户按引用存在性拒绝

#### Scenario: 合法层级仍须有操作权限

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationInvariantConcurrencySqliteTest.java::leaderSlotTransferMatrix
  - [ ] pandora_server/src/com/pandora/server/tests/UserAffiliationSqliteTest.java::legalTransferReleasesOldSlot
- Assertion scope: 计划断言：即使目标人员符合团队层级，仍按组织范围拒绝操作

#### Scenario: 部门老总合法调任团队长

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationInvariantConcurrencySqliteTest.java::leaderSlotTransferMatrix
  - [ ] pandora_server/src/com/pandora/server/tests/UserAffiliationSqliteTest.java::legalTransferReleasesOldSlot
- Assertion scope: 计划断言：同一事务释放部门负责人槽、清空团队后的员工归属，再写团队与部门归属并派生团队长；不按“已有槽位/部门不同”拒绝

#### Scenario: 普通栈写入释放原领导槽

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationInvariantConcurrencySqliteTest.java::leaderSlotTransferMatrix
  - [ ] pandora_server/src/com/pandora/server/tests/UserAffiliationSqliteTest.java::legalTransferReleasesOldSlot
- Assertion scope: 计划断言：原负责人槽被释放、普通成员角色派生为员工，新归属符合单值与团队部门一致性；不能留下领导槽或旧角色

### Requirement: 任命驱动角色与单一岗位

#### Scenario: 任命部门负责人

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserAffiliationSqliteTest.java::roleDerivationAndLegalTransfer
- Assertion scope: 计划断言：同一事务释放其团队负责人槽与团队归属，角色变为部门老总、部门归属为 D，权限按新角色与组织事实生效

#### Scenario: 任命团队负责人

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserAffiliationSqliteTest.java::roleDerivationAndLegalTransfer
- Assertion scope: 计划断言：同一事务释放其部门负责人槽并清空原团队状态，角色变为团队长、部门归属 D、团队归属 T，只保留一个负责人槽

#### Scenario: 人员资料不能改角色

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserAffiliationSqliteTest.java::roleDerivationAndLegalTransfer
- Assertion scope: 计划断言：请求按未知或只读字段拒绝，角色只能经组织任命变化

#### Scenario: 离任释放角色

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserAffiliationSqliteTest.java::roleDerivationAndLegalTransfer
- Assertion scope: 计划断言：清除对应负责人槽，不再按旧负责人角色取得权限；离职用户保留归属字段但无成员、hier、负责人资格

## backend--team

### Requirement: 团队归属一个部门

#### Scenario: 团队具有明确部门

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::teamDepartmentRequiredAndImmutable
  - [ ] pandora_server/src/com/pandora/server/tests/TeamMaintainerConcurrencyMysqlTest.java::moveAndTeamCreateSerialize
- Assertion scope: 计划断言：必须指定一个已存在部门；缺失部门引用返回 `VALIDATION_FAILED`；不存在部门对无条件授权者返回 `NOT_FOUND`、对目标依赖授权者返回 `FORBIDDEN`，均不写入

#### Scenario: 团队部门为空或跨部门

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::teamDepartmentRequiredAndImmutable
  - [ ] pandora_server/src/com/pandora/server/tests/TeamMaintainerConcurrencyMysqlTest.java::moveAndTeamCreateSerialize
- Assertion scope: 计划断言：拒绝写入并报告相应字段；不允许以负责人或成员部门自动改写团队部门，也不允许团队改属其他部门

#### Scenario: 负责人有多个部门关系

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::teamDepartmentRequiredAndImmutable
  - [ ] pandora_server/src/com/pandora/server/tests/TeamMaintainerConcurrencyMysqlTest.java::moveAndTeamCreateSerialize
- Assertion scope: 计划断言：裁决后用户只保留一个当前部门且必须等于团队所属部门；团队仍按自身部门确定归属，不读取旧关系表

#### Scenario: 创建团队与移除负责人部门关系并发交错

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::teamDepartmentRequiredAndImmutable
  - [ ] pandora_server/src/com/pandora/server/tests/TeamMaintainerConcurrencyMysqlTest.java::moveAndTeamCreateSerialize
- Assertion scope: 计划断言：两条路径按同一用户→部门→团队锁序串行；后进入者看到已提交状态，不得留下负责人不属于部门的团队

#### Scenario: 禁止团队改属

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::teamDepartmentRequiredAndImmutable
  - [ ] pandora_server/src/com/pandora/server/tests/TeamMaintainerConcurrencyMysqlTest.java::moveAndTeamCreateSerialize
- Assertion scope: 计划断言：返回 `FORBIDDEN`，团队所属部门及现有关系保持不变

### Requirement: 团队负责人及成员受组织层级与任命约束

#### Scenario: 不合法负责人被拒绝

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::rootRejectedDepartmentHeadTransferAllowed
- Assertion scope: 计划断言：返回 `VALIDATION_FAILED(400, userId)`，不写入团队；合法在职员工、现任部门老总或其他负责人可经调任并释放原槽

#### Scenario: 管理员指定不合法负责人也被拒绝

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::rootRejectedDepartmentHeadTransferAllowed
- Assertion scope: 计划断言：同样返回 `VALIDATION_FAILED`，不因管理员全局能力放行；现任部门老总可先释放部门槽后调任团队长

#### Scenario: 负责人任命不改变职位

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::rootRejectedDepartmentHeadTransferAllowed
- Assertion scope: 计划断言：其角色按任命变为团队长并取得团队维护范围；不存在“任命不改角色”的独立职位编辑路径

#### Scenario: 负责人为空不扩大维护范围

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::rootRejectedDepartmentHeadTransferAllowed
- Assertion scope: 计划断言：拒绝该操作，不因负责人为空而视为其负责人

#### Scenario: 目标不存在仍为 404

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::rootRejectedDepartmentHeadTransferAllowed
- Assertion scope: 计划断言：仍返回 `NOT_FOUND`，不因负责人层级校验改为 400

#### Scenario: 部门老总合法调任团队长

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::rootRejectedDepartmentHeadTransferAllowed
- Assertion scope: 计划断言：同一事务清空部门负责人槽、旧团队状态与团队归属，再写 T 和 D 并派生团队长；只保留一个负责人槽

### Requirement: 部门负责人创建团队并任命负责人

#### Scenario: 部门老总维护下属团队长

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::departmentHeadMaintainsTeam
- Assertion scope: 计划断言：允许操作；目标为合法在职成员时任命成功并派生团队长，同时释放其原负责人槽与不一致归属

#### Scenario: 越出本部门被拒绝

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::departmentHeadMaintainsTeam
- Assertion scope: 计划断言：返回 `FORBIDDEN`，团队及负责人保持原值

#### Scenario: 团队长不能自行任命或改属

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::departmentHeadMaintainsTeam
- Assertion scope: 计划断言：拒绝该操作，不以其为现任负责人而放行

#### Scenario: 团队长修改本人负责团队名称

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::departmentHeadMaintainsTeam
- Assertion scope: 计划断言：允许修改名称，负责人与所属部门保持原值；携带 `leaderId` 按非法字段拒绝，不再由修改端点承载任命

### Requirement: 团队任命锁后使用最新用户与槽位事实

#### Scenario: 锁后职位不合格被拒

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserDepartureCascadeSqliteTest.java::teamAppointmentUsesLatestSlot
- Assertion scope: 计划断言：已离职返回 `NOT_FOUND`，管理员/创始人返回 `VALIDATION_FAILED(userId)`；若只是现任部门老总或已有其他负责人槽，则释放原槽后完成团队调任，不保存半写

### Requirement: 离职清空团队负责人并保留团队

#### Scenario: 任命先提交时离职清空负责人

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserDepartureCascadeSqliteTest.java::departureClearsTeamLeader
- Assertion scope: 计划断言：离职看到该负责人引用并将其置空，团队记录与用户归属字段保留，受影响任务按当前事实修正

### Requirement: 团队模块提供组织关系事实

#### Scenario: 分别提供组织事实

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationModuleFactsTest.java::teamFactsAndLeaderSlot
- Assertion scope: 计划断言：得到显式所属部门、负责人与当前成员单值事实，不返回历史关系集合，不把负责人自身归属复制成团队归属

### Requirement: 团队业务异常按统一错误族映射

#### Scenario: 团队失败按操作条件映射

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TeamControllerTest.java::teamErrorMatrixAndDirtySlotConflict
- Assertion scope: 计划断言：返回对应稳定 code 和 HTTP 状态，并保持所列数据效果

#### Scenario: 员工创建被拦截

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TeamControllerTest.java::teamErrorMatrixAndDirtySlotConflict
- Assertion scope: 计划断言：返回 `FORBIDDEN`，不因其关联部门或团队而放行

#### Scenario: 负责人不存在拒绝写入

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TeamControllerTest.java::teamErrorMatrixAndDirtySlotConflict
- Assertion scope: 计划断言：返回 `NOT_FOUND`，不写入团队负责人，已有团队记录不被修改

#### Scenario: 字段非法先于授权

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TeamControllerTest.java::teamErrorMatrixAndDirtySlotConflict
- Assertion scope: 计划断言：返回 `VALIDATION_FAILED` 并指明字段，不进入目标读取或权限判定

#### Scenario: 基准无权不读目标

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TeamControllerTest.java::teamErrorMatrixAndDirtySlotConflict
- Assertion scope: 计划断言：先返回 `FORBIDDEN`，不读取部门或团队

#### Scenario: 部门老总遇不存在部门或团队

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TeamControllerTest.java::teamErrorMatrixAndDirtySlotConflict
- Assertion scope: 计划断言：返回 `FORBIDDEN`，不泄露目标存在性

#### Scenario: 管理员遇不存在目标

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TeamControllerTest.java::teamErrorMatrixAndDirtySlotConflict
- Assertion scope: 计划断言：返回 `NOT_FOUND`，不写入团队或负责人

#### Scenario: 不合法负责人按校验失败处理

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TeamControllerTest.java::teamErrorMatrixAndDirtySlotConflict
- Assertion scope: 计划断言：返回 `VALIDATION_FAILED(400, userId)` 或按引用不存在返回 `NOT_FOUND`；合法现任负责人可调任释放原槽

#### Scenario: 创建缺少部门

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TeamControllerTest.java::teamErrorMatrixAndDirtySlotConflict
- Assertion scope: 计划断言：返回 `VALIDATION_FAILED`，不创建团队

#### Scenario: 团队负责人与归属脏数据冲突

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TeamControllerTest.java::teamErrorMatrixAndDirtySlotConflict
- Assertion scope: 计划断言：返回 `STATE_CONFLICT` 并报告事实，不自动清槽或改归属；读取不修复

### Requirement: 团队负责人命令接口

#### Scenario: 任命团队负责人

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TeamControllerTest.java::leaderCommandEndpoints
  - [ ] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::leaderCommandTransfersAndClears
- Assertion scope: 计划断言：目标团队负责人写入该用户，用户部门为团队部门、团队为本团队、角色为团队长，原槽位释放
- Coverage note: 本次新增/改写的断言；计划扩展现有测试类或新增同名方法，方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 改任团队负责人

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TeamControllerTest.java::leaderCommandEndpoints
  - [ ] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::leaderCommandTransfersAndClears
- Assertion scope: 计划断言：甲的负责人槽清空并派生员工，乙取得唯一负责人槽；团队始终只有一个负责人
- Coverage note: 本次新增/改写的断言；计划扩展现有测试类或新增同名方法，方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 清空团队负责人

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TeamControllerTest.java::leaderCommandEndpoints
  - [ ] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::leaderCommandTransfersAndClears
- Assertion scope: 计划断言：负责人槽清空，原负责人保留团队与部门归属、角色为员工；重复清空幂等成功
- Coverage note: 本次新增/改写的断言；计划扩展现有测试类或新增同名方法，方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 创建与修改不写负责人

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TeamControllerTest.java::leaderCommandEndpoints
  - [ ] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::leaderCommandTransfersAndClears
- Assertion scope: 计划断言：整单返回 400 `VALIDATION_FAILED(leaderId)`，不创建/修改团队，不静默忽略
- Coverage note: 本次新增/改写的断言；计划扩展现有测试类或新增同名方法，方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 负责人命令授权

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TeamControllerTest.java::leaderCommandEndpoints
  - [ ] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::leaderCommandTransfersAndClears
- Assertion scope: 计划断言：前者在槽位与层级不变量满足时成功，后者返回 `FORBIDDEN`，不因旧关系或同部门放行
- Coverage note: 本次新增/改写的断言；计划扩展现有测试类或新增同名方法，方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 负责人命令失败整体回滚

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TeamControllerTest.java::leaderCommandEndpoints
  - [ ] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::leaderCommandTransfersAndClears
- Assertion scope: 计划断言：团队负责人、用户归属、角色、任务与通知全部回滚，不留下半写负责人
- Coverage note: 本次新增/改写的断言；计划扩展现有测试类或新增同名方法，方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

### Requirement: 团队停用不归档部门任务

#### Scenario: 停用团队只清理团队层

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::disableTeamKeepsDepartmentTasks
  - [ ] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::teamDisableNoTaskArchive
- Assertion scope: 计划断言：全部成员（含离职人员）失去团队字段，团队负责人槽清空，仍保留部门字段；部门与任务不变，既有通知按当前审核资格刷新且不新增事件

#### Scenario: 部门任务不被团队停用归档

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::disableTeamKeepsDepartmentTasks
  - [ ] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::teamDisableNoTaskArchive
- Assertion scope: 计划断言：任务仍按正常状态与权限读取，不进入归档区，不因团队停用失去部门归属

#### Scenario: 停用幂等且不改历史

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::disableTeamKeepsDepartmentTasks
  - [ ] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::teamDisableNoTaskArchive
- Assertion scope: 计划断言：只完成一次失效与清槽，历史关系、通知读态与处理结果不被重置

### Requirement: 团队负责人单一槽位

#### Scenario: 改任清空旧槽位

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::singleTeamLeaderAndTransfer
- Assertion scope: 计划断言：甲失去 T 的负责人槽，乙取得 T 的负责人槽，团队只有一个负责人

#### Scenario: 跨组织任命清空原槽位

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::singleTeamLeaderAndTransfer
- Assertion scope: 计划断言：乙原团队负责人槽被清空，乙只保留 T 的负责人槽与归属

#### Scenario: 普通成员栈释放领导角色

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::singleTeamLeaderAndTransfer
- Assertion scope: 计划断言：团队负责人槽和不再匹配的旧团队归属同事务释放，角色派生员工；新归属仍满足单值与部门一致性

#### Scenario: 团队负责人用户归属不匹配被拒

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::singleTeamLeaderAndTransfer
- Assertion scope: 计划断言：返回 `VALIDATION_FAILED` 并定位字段，不写入团队负责人或用户归属；合法调任须在同一事务重写 team/dept 并释放旧槽

### Requirement: 团队删除清团队保留部门

#### Scenario: 团队删除保部门与任务

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::deleteTeamClearsTeamKeepsDepartment
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationInvariantConcurrencySqliteTest.java::teamDeleteWithDepartmentArchiveConcurrency
- Assertion scope: 计划断言：团队成员团队字段与负责人槽清空、部门字段保留，原部门任务不归档、不改状态，团队记录保留为历史

#### Scenario: 团队删除后审核人重算

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::deleteTeamClearsTeamKeepsDepartment
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationInvariantConcurrencySqliteTest.java::teamDeleteWithDepartmentArchiveConcurrency
- Assertion scope: 计划断言：当前任务负责人若仍属部门不负顺延，审核人按部门负责人/创始人重算，通知关系刷新

#### Scenario: 团队删除幂等

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::deleteTeamClearsTeamKeepsDepartment
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationInvariantConcurrencySqliteTest.java::teamDeleteWithDepartmentArchiveConcurrency
- Assertion scope: 计划断言：只执行一次团队层清理；若部门已归档则按部门归档优先处理，任务仍保留、无普通顺延、无历史通知补投

### Requirement: 团队记录与负责人任命

#### Scenario: 团队记录含可空负责人

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::teamInvariantMatrix
  - [ ] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::rootRejectedDepartmentHeadTransferAllowed
- Assertion scope: 计划断言：该团队记录包含标识、名称、所属部门与可为空的负责人字段；创建请求不携带负责人
- Coverage note: 本次新增/改写的断言；计划扩展现有测试类或新增同名方法，方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 负责人引用有效用户

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::teamInvariantMatrix
  - [ ] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::rootRejectedDepartmentHeadTransferAllowed
- Assertion scope: 计划断言：拒绝写入并报告该用户不存在，已有团队记录与负责人不被修改
- Coverage note: 本次新增/改写的断言；计划扩展现有测试类或新增同名方法，方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 负责人职位不是团队长

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::teamInvariantMatrix
  - [ ] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::rootRejectedDepartmentHeadTransferAllowed
- Assertion scope: 计划断言：返回 `VALIDATION_FAILED(userId)`，不写入团队负责人；合法在职员工、现任部门老总或其他负责人可经调任释放原槽位并派生团队长
- Coverage note: 本次新增/改写的断言；计划扩展现有测试类或新增同名方法，方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 部门老总不能兼任团队负责人

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::teamInvariantMatrix
  - [ ] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::rootRejectedDepartmentHeadTransferAllowed
- Assertion scope: 计划断言：请求按非法字段拒绝；经团队负责人命令显式先释放部门槽后可合法转任团队长
- Coverage note: 本次新增/改写的断言；计划扩展现有测试类或新增同名方法，方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 团队负责人归属必须匹配

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::teamInvariantMatrix
  - [ ] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::rootRejectedDepartmentHeadTransferAllowed
- Assertion scope: 计划断言：该负责人槽视为非法，写入/迁移被拒绝并定位事实；读取只报告或安全拒绝，不自动改用户 team/dept 或清其他槽
- Coverage note: 本次新增/改写的断言；计划扩展现有测试类或新增同名方法，方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

## backend--user

### Requirement: 本人资料更新仅写三个字段

#### Scenario: 本人更新三个字段

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserControllerTest.java::selfProfileReadOnlyRoleAndAffiliation
- Assertion scope: 计划断言：只写这三个字段，其余字段（含生日、角色、部门、团队与负责人槽）保持原值

#### Scenario: 本人资料提交不改变身份或职位

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserControllerTest.java::selfProfileReadOnlyRoleAndAffiliation
- Assertion scope: 计划断言：整单返回 HTTP 400 与 `VALIDATION_FAILED`，三个可写字段也不写入；不得忽略后继续保存

#### Scenario: 管理员本人资料入口同样受限

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserControllerTest.java::selfProfileReadOnlyRoleAndAffiliation
- Assertion scope: 计划断言：同样整单拒绝；管理端人员资料入口仍可按既有权限修改姓名/身份证号，生日只能由身份证派生，角色与归属只能走组织任命/移动

### Requirement: 人员新增与离职仅限管理员

#### Scenario: 管理员新增或办理离职

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::adminLifecycleAndTopLevelProtection
  - [ ] pandora_server/src/com/pandora/server/tests/UserIdCardMysqlTest.java::duplicateIdCardMessages
- Assertion scope: 计划断言：系统建立默认员工或执行离职（`DISABLED`），记录、归属字段、关联与通知历史保留，受影响任务进入修正

#### Scenario: 非管理员新增或办理离职

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::adminLifecycleAndTopLevelProtection
  - [ ] pandora_server/src/com/pandora/server/tests/UserIdCardMysqlTest.java::duplicateIdCardMessages
- Assertion scope: 计划断言：系统拦截该操作

#### Scenario: 删除即离职且无 DELETE

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::adminLifecycleAndTopLevelProtection
  - [ ] pandora_server/src/com/pandora/server/tests/UserIdCardMysqlTest.java::duplicateIdCardMessages
- Assertion scope: 计划断言：后端不存在人员物理删除端点；顶层离职被拒绝并保持原状态

#### Scenario: 创建重复身份证按在岗离职提示

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::adminLifecycleAndTopLevelProtection
  - [ ] pandora_server/src/com/pandora/server/tests/UserIdCardMysqlTest.java::duplicateIdCardMessages
- Assertion scope: 计划断言：在岗返回“已有此人（仍然在岗）”，离职返回“请为其办理复职（已离职）”并给出复职入口；不创建重复用户，不覆盖原资料

### Requirement: 完整的人员生命周期

#### Scenario: 覆盖完整生命周期

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::rehireClearsPool
- Assertion scope: 计划断言：覆盖录入、变更、离职与复职，不只是一个添加按钮

#### Scenario: 离职不删除记录

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::rehireClearsPool
- Assertion scope: 计划断言：其记录被标记为 `DISABLED` 并保留，部门/团队字段保留但不再参与权限判断

### Requirement: 离职在同一事务置状态并清理组织引用

#### Scenario: 离职一次清理全部引用

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserDepartureCascadeSqliteTest.java::departureAtomicCorrection
- Assertion scope: 计划断言：其状态为 `DISABLED`、负责人槽全部为空、会话撤销；任务关联与通知历史保留，用户归属字段保留，受影响任务按当前事实顺延

#### Scenario: 中途失败整体回滚

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserDepartureCascadeSqliteTest.java::departureAtomicCorrection
- Assertion scope: 计划断言：事务回滚，用户仍为办理前状态，负责人引用、归属字段、任务与通知全部保持办理前值

### Requirement: 离职按关系类型清理部门与团队引用

#### Scenario: 只失效有效团队关系

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserDepartureCascadeSqliteTest.java::departureKeepsFieldsInvalidatesRights
- Assertion scope: 计划断言：只清空负责人槽并令其单值归属失效读取，用户归属字段与任务/通知历史保留；不读取、创建或复活旧关系行；任务负责人不以其离职状态继续有效

### Requirement: 离职无需改派且可重复清理

#### Scenario: 无需人工改派

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserDepartureCascadeSqliteTest.java::departureNoReassignAndIdempotent
- Assertion scope: 计划断言：离职直接成功并清空该负责人槽，不要求先改派；受影响任务按部门负责人/创始人顺序顺延

#### Scenario: 重复离职幂等清理遗留引用

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserDepartureCascadeSqliteTest.java::departureNoReassignAndIdempotent
- Assertion scope: 计划断言：再次清理成功且不报冲突；已失效归属不被复活，不产生重复有效关系或重复审核轮次

### Requirement: 用户读写采用用户资源权限

#### Scenario: 非管理员修改他人资料

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::profileWriteDoesNotChangeAffiliation
- Assertion scope: 计划断言：按用户增改的“自己”准则拦截，目标用户资料保持不变

#### Scenario: 查看他人资料

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::profileWriteDoesNotChangeAffiliation
- Assertion scope: 计划断言：按用户查看的“完全放行”准则放行

#### Scenario: 个人信息变更不覆盖归属

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::profileWriteDoesNotChangeAffiliation
- Assertion scope: 计划断言：已有部门、团队归属、角色、负责人槽与任务负责人保持不变

### Requirement: 角色只能经组织任命变化

#### Scenario: 非管理员持有普通编辑权也不能改职位

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserAffiliationSqliteTest.java::profileRoleFieldsRejected
- Assertion scope: 计划断言：该变更被拒绝，角色保持原值，不因普通资料编辑权限放行

#### Scenario: 职位不变的普通资料保存不受影响

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserAffiliationSqliteTest.java::profileRoleFieldsRejected
- Assertion scope: 计划断言：仍按普通资料编辑权限处理，不按角色变更要求管理员资格

#### Scenario: 管理员改职位仍受既有校验

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserAffiliationSqliteTest.java::profileRoleFieldsRejected
- Assertion scope: 计划断言：请求被拒绝；角色只能经合法组织任命产生，管理员也不能用资料编辑绕过

#### Scenario: 职位变更失败不留下半写

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserAffiliationSqliteTest.java::profileRoleFieldsRejected
- Assertion scope: 计划断言：本次事务整体回滚，角色、其它资料、组织关系与任务负责人保持提交前事实

### Requirement: 组织任命不得产生多重归属或超限

#### Scenario: 团队成员晋升部门老总被拒

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserAffiliationSqliteTest.java::noMultipleAffiliationOrSlots
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationInvariantConcurrencySqliteTest.java::appointmentMoveLeaveRehireConcurrency
- Assertion scope: 计划断言：资料改角色被拒绝；若走合法部门任命，则先清团队槽与团队归属，再写部门负责人并成功

#### Scenario: 团队负责人晋升部门老总被拒

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserAffiliationSqliteTest.java::noMultipleAffiliationOrSlots
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationInvariantConcurrencySqliteTest.java::appointmentMoveLeaveRehireConcurrency
- Assertion scope: 计划断言：直接资料变更被拒绝；通过组织任命时同一事务清空团队负责人槽与团队归属，再写部门负责人，旧槽不得保留

#### Scenario: 普通部门成员晋升部门老总允许

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserAffiliationSqliteTest.java::noMultipleAffiliationOrSlots
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationInvariantConcurrencySqliteTest.java::appointmentMoveLeaveRehireConcurrency
- Assertion scope: 计划断言：任命成功，角色变为部门老总，原部门归属被新部门槽替换

#### Scenario: 部门成员晋升管理员被拒

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserAffiliationSqliteTest.java::noMultipleAffiliationOrSlots
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationInvariantConcurrencySqliteTest.java::appointmentMoveLeaveRehireConcurrency
- Assertion scope: 计划断言：拒绝资料变更；管理员、创始人角色不可经组织任命或资料编辑产生

#### Scenario: 无组织归属的职位变更允许

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserAffiliationSqliteTest.java::noMultipleAffiliationOrSlots
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationInvariantConcurrencySqliteTest.java::appointmentMoveLeaveRehireConcurrency
- Assertion scope: 计划断言：按任命写入新槽与角色，不因缺少归属额外拒绝

#### Scenario: 相同职位不触发兼容性检查

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserAffiliationSqliteTest.java::noMultipleAffiliationOrSlots
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationInvariantConcurrencySqliteTest.java::appointmentMoveLeaveRehireConcurrency
- Assertion scope: 计划断言：即使存在历史遗留不兼容单值事实，也不因本要求阻断资料保存，且不改写任何组织关系、负责人槽或旧关系表

#### Scenario: 拒绝不自动清理关系

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserAffiliationSqliteTest.java::noMultipleAffiliationOrSlots
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationInvariantConcurrencySqliteTest.java::appointmentMoveLeaveRehireConcurrency
- Assertion scope: 计划断言：原角色、其它用户资料、部门/团队/负责人槽与任务负责人仍在，未被自动删除或静默降级

#### Scenario: 失效关系不参与判定

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserAffiliationSqliteTest.java::noMultipleAffiliationOrSlots
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationInvariantConcurrencySqliteTest.java::appointmentMoveLeaveRehireConcurrency
- Assertion scope: 计划断言：该事实不作为拒绝依据，也不被自动恢复或改写；目标 schema 不存在旧关系行可参与判定

### Requirement: 用户详情返回有效部门与团队归属

#### Scenario: 返回真实有效归属

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::detailSingleDepartmentTeam
- Assertion scope: 计划断言：`department` 与 `team` 返回对应记录的真实标识与名称，团队条目含所属部门标识

#### Scenario: 不存在归属返回空数组

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::detailSingleDepartmentTeam
- Assertion scope: 计划断言：请求成功，两个归属均为 null，而不是多个空数组或失败

#### Scenario: 失效关系与失效组织不返回

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::detailSingleDepartmentTeam
- Assertion scope: 计划断言：该归属不出现在有效详情中，也不以其它名称补造

#### Scenario: 用户不存在先返回 404

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::detailSingleDepartmentTeam
- Assertion scope: 计划断言：返回 `NOT_FOUND`，不读取或返回任何归属

#### Scenario: 无查看权限先返回 403

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::detailSingleDepartmentTeam
- Assertion scope: 计划断言：返回 `FORBIDDEN`，不读取或返回任何归属

#### Scenario: 资料编辑请求不能改归属

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::detailSingleDepartmentTeam
- Assertion scope: 计划断言：整单返回 400 `VALIDATION_FAILED`，资料、归属、角色与负责人均保持不变，不静默忽略后继续保存

#### Scenario: 列表摘要不携带归属明细

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::detailSingleDepartmentTeam
- Assertion scope: 计划断言：摘要只携带单个 `departmentId`/`teamId` 标识（可为 null），不返回部门/团队完整对象、负责人槽或多值数组；共享人员查找据此按单值分组

#### Scenario: 负责人关系不自动计为成员归属

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::detailSingleDepartmentTeam
- Assertion scope: 计划断言：详情不把负责人槽当普通成员归属；合法负责人槽应同时满足所属部门/团队不变量

### Requirement: 身份证号邮箱与生日的校验口径

#### Scenario: 身份证末位小写 x

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserIdCardMysqlTest.java::duplicateIdCardMessages
  - [ ] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::updateIdCardExcludesSelf
- Assertion scope: 计划断言：按大写 `X` 保存

#### Scenario: 身份证长度或字符非法

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserIdCardMysqlTest.java::duplicateIdCardMessages
  - [ ] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::updateIdCardExcludesSelf
- Assertion scope: 计划断言：返回 `VALIDATION_FAILED(idCard)`，不创建或变更记录

#### Scenario: 邮箱形状非法

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserIdCardMysqlTest.java::duplicateIdCardMessages
  - [ ] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::updateIdCardExcludesSelf
- Assertion scope: 计划断言：返回 `VALIDATION_FAILED(email)`

#### Scenario: 生日越界

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserIdCardMysqlTest.java::duplicateIdCardMessages
  - [ ] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::updateIdCardExcludesSelf
- Assertion scope: 计划断言：返回 `VALIDATION_FAILED(idCard)`；独立 birthday 字段按未知字段拒绝

#### Scenario: 容器为 UTC 时的业务当天

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserIdCardMysqlTest.java::duplicateIdCardMessages
  - [ ] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::updateIdCardExcludesSelf
- Assertion scope: 计划断言：按业务当天接受，不因 UTC 仍是前一日而拒绝

#### Scenario: 身份证号已被占用

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserIdCardMysqlTest.java::duplicateIdCardMessages
  - [ ] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::updateIdCardExcludesSelf
- Assertion scope: 计划断言：创建时在岗返回“已有此人（仍然在岗）”、离职返回“请为其办理复职（已离职）”；更新冲突返回 `STATE_CONFLICT`；均不创建重复用户、不静默覆盖既有记录

#### Scenario: 更新本人原身份证号允许

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserIdCardMysqlTest.java::duplicateIdCardMessages
  - [ ] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::updateIdCardExcludesSelf
- Assertion scope: 计划断言：不按重复拒绝，允许保存其它资料；查重排除当前用户，不把自己的原值判为他人占用

#### Scenario: 多人未登记身份证号

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserIdCardMysqlTest.java::duplicateIdCardMessages
  - [ ] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::updateIdCardExcludesSelf
- Assertion scope: 计划断言：唯一约束不生效，不因空值互相冲突

### Requirement: 组织任命锁后按最新状态与槽位校验

#### Scenario: 离职持锁时任命等待

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserLifecycleLockSqliteTest.java::appointmentUsesLatestState
- Assertion scope: 计划断言：任命等待同一用户锁；离职提交后按已离职用户拒绝，不写入负责人；组织/任务修正不半写

### Requirement: 用户记录职位联系信息与个人信息

#### Scenario: 用户的字段

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::userFieldsSingleAffiliation
  - [ ] pandora_server/src/com/pandora/server/tests/UserControllerTest.java::detailFieldsAndSingleAffiliation
- Assertion scope: 计划断言：返回姓名、身份证号、邮箱、生日、角色、单值部门/团队归属、电话号码、MBTI 与在岗状态，不含年龄字段

#### Scenario: 归属通过关系表表达

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::userFieldsSingleAffiliation
  - [ ] pandora_server/src/com/pandora/server/tests/UserControllerTest.java::detailFieldsAndSingleAffiliation
- Assertion scope: 计划断言：归属以 `app_user.department_id/team_id` 当前单值字段为唯一权威，不读取、不返回 `user_department`/`user_team` 关系行，也不返回多个有效归属

#### Scenario: 未登记身份信息

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::userFieldsSingleAffiliation
  - [ ] pandora_server/src/com/pandora/server/tests/UserControllerTest.java::detailFieldsAndSingleAffiliation
- Assertion scope: 计划断言：详情中对应字段为空，而不是空串或占位值；画像上下文中的年龄显示「未填写」

### Requirement: 生命周期写入口在事务内锁定用户行

#### Scenario: 同一用户两个生命周期写串行

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserLifecycleLockSqliteTest.java::lifecycleLockInTransaction
- Assertion scope: 计划断言：后进入者在用户行锁上等待，取得锁后看到先提交事务的状态与槽位，不基于旧快照覆盖

#### Scenario: 锁必须在已有事务内

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserLifecycleLockSqliteTest.java::lifecycleLockInTransaction
- Assertion scope: 计划断言：取锁失败，不退化为进程内锁或静默空操作

### Requirement: 用户锁后使用数据库当前事实

#### Scenario: 锁后使用当前职位与状态

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserLifecycleLockSqliteTest.java::currentFactAfterUserLock
- Assertion scope: 计划断言：取得锁后按已提交的状态、部门/团队归属与负责人槽判定，不把锁前读到的旧值当作当前事实

### Requirement: 组织写锁序为用户、部门、团队

#### Scenario: 职位变更与任命串行

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationInvariantConcurrencySqliteTest.java::lockOrderUserDeptTeamTask
  - [ ] pandora_server/src/com/pandora/server/tests/UserLifecycleLockSqliteTest.java::appointmentAndTaskCorrectionSerialize
- Assertion scope: 计划断言：按用户→部门→团队→任务锁序串行，后进入者按已提交的槽位、归属与状态判定；不能留下多个负责人槽或组织/任务半写

### Requirement: 共享锁不改变授权与团队长边界

#### Scenario: 团队长边界不变

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserAffiliationSqliteTest.java::legalTransferSingleSlotAndNoPreexistingRole
  - [ ] pandora_server/src/com/pandora/server/tests/UserLifecycleLockSqliteTest.java::permissionsUnchangedByLock
- Assertion scope: 计划断言：仍按 `backend--team` 返回 `FORBIDDEN`，共享用户锁不扩大其权限

### Requirement: 职位集合与分层

#### Scenario: 职位取值

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/PositionTest.java::fixedRoleSetAndHierarchyLabels
  - [ ] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::roleLabelsDoNotCreateOrgPath
- Assertion scope: 计划断言：其角色为管理员、创始人、部门老总、团队长、员工其中之一

#### Scenario: 层级比较

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/PositionTest.java::fixedRoleSetAndHierarchyLabels
  - [ ] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::roleLabelsDoNotCreateOrgPath
- Assertion scope: 计划断言：管理员与创始人同级；其余上下级只按组织树路径判定，不用职位数值额外放行

#### Scenario: 管理员与创始人仍是两个取值

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/PositionTest.java::fixedRoleSetAndHierarchyLabels
  - [ ] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::roleLabelsDoNotCreateOrgPath
- Assertion scope: 计划断言：管理员与创始人是两个独立取值，不合并

### Requirement: 用户业务失败映射到稳定错误码

#### Scenario: 用户失败按操作条件映射

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserControllerTest.java::userErrorMatrix
  - [ ] pandora_server/src/com/pandora/server/tests/UserIdCardMysqlTest.java::duplicateIdCardMessages
- Assertion scope: 计划断言：返回对应稳定 code 和 HTTP 状态，并保持所列数据效果

#### Scenario: 重置失败不交付新密码

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserControllerTest.java::userErrorMatrix
  - [ ] pandora_server/src/com/pandora/server/tests/UserIdCardMysqlTest.java::duplicateIdCardMessages
- Assertion scope: 计划断言：返回统一失败，原密码仍有效，不交付尚未生效的新密码

#### Scenario: 无权限与不存在分别处理

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserControllerTest.java::userErrorMatrix
  - [ ] pandora_server/src/com/pandora/server/tests/UserIdCardMysqlTest.java::duplicateIdCardMessages
- Assertion scope: 计划断言：分别返回 `FORBIDDEN` 与 `NOT_FOUND`，文案不返回目标资料或内部查询细节

### Requirement: 复职清空归属池

#### Scenario: 复职回到员工池

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::rehireClearsPoolAndDoesNotRestoreTaskOwner
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationInvariantConcurrencySqliteTest.java::rehireAppointmentConcurrency
- Assertion scope: 计划断言：用户状态恢复 `ENABLED`，部门/团队为空、无负责人槽、角色为员工，可由组织树重新分配

#### Scenario: 复职不恢复旧授权

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::rehireClearsPoolAndDoesNotRestoreTaskOwner
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationInvariantConcurrencySqliteTest.java::rehireAppointmentConcurrency
- Assertion scope: 计划断言：旧归属不自动生效，负责人槽不恢复，旧任务不把负责人改回复职人员；任务继续按顺延后的当前事实判断

#### Scenario: 重复复职幂等

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::rehireClearsPoolAndDoesNotRestoreTaskOwner
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationInvariantConcurrencySqliteTest.java::rehireAppointmentConcurrency
- Assertion scope: 计划断言：返回成功或明确的当前状态结果，不重复清空、不创建新用户、不改写历史

#### Scenario: 复职与任命或移动并发

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::rehireClearsPoolAndDoesNotRestoreTaskOwner
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationInvariantConcurrencySqliteTest.java::rehireAppointmentConcurrency
- Assertion scope: 计划断言：按用户行锁串行；后进入者看到已复职、清空归属或最新任命事实，最终状态满足单值/槽位不变量，不把旧任务负责人或旧组织恢复

#### Scenario: 复职不改变密码且旧会话不复活

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::reinstatePreservesPasswordAndRevokedSessions
- Assertion scope: 计划断言：密码凭据不变，原会话继续失效，用户可用原密码重新登录；忘记密码走已有重置接口，不随复职新建密码或发送初始凭据
- Coverage note: 计划方法，尚未实现；覆盖本场景的触发条件与结果断言。

### Requirement: 顶层用户只读且不可任职

#### Scenario: 顶层不能被纳入组织

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::rootReadOnlyNoDepartureNoOrg
- Assertion scope: 计划断言：操作被拒绝，顶层节点只保留只读展示，不写入归属或槽位

#### Scenario: 顶层不可离职

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::rootReadOnlyNoDepartureNoOrg
- Assertion scope: 计划断言：返回 `VALIDATION_FAILED`，账号状态与角色保持不变

#### Scenario: 只读区不授予额外权限

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::rootReadOnlyNoDepartureNoOrg
- Assertion scope: 计划断言：不提供角色/权限编辑或组织任命入口；任务维护与审核仍按当前负责人/当前审核人规则判定

### Requirement: 组织事实写入统一触发修正

#### Scenario: 人员移动触发任务修正

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationBusinessIntegrationTest.java::organizationFactCorrectionTransaction
  - [ ] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::moveLeaveRehireDeleteCorrection
- Assertion scope: 计划断言：旧领导槽与不匹配归属被释放，受影响任务的负责人有效性、审核人与通知关系按当前事实重算

#### Scenario: 负责人任免触发任务修正

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationBusinessIntegrationTest.java::organizationFactCorrectionTransaction
  - [ ] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::moveLeaveRehireDeleteCorrection
- Assertion scope: 计划断言：任务先检查负责人顺延，再重算当前审核人与收件资格；不改变任务状态或轮次

#### Scenario: 离职复职触发任务修正

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationBusinessIntegrationTest.java::organizationFactCorrectionTransaction
  - [ ] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::moveLeaveRehireDeleteCorrection
- Assertion scope: 计划断言：离职立即触发负责人顺延和通知刷新，复职不恢复旧任务负责人但触发当前事实重算；重复执行幂等

#### Scenario: 组织删除触发任务修正

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationBusinessIntegrationTest.java::organizationFactCorrectionTransaction
  - [ ] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::moveLeaveRehireDeleteCorrection
- Assertion scope: 计划断言：团队删除按普通组织变化重算且保留部门任务；部门归档只修改组织及人员事实，任务由所属部门删除派生归档并被普通 getter 排除，独立管理员查询只读，不执行任务自动修正

#### Scenario: 修正失败整体回滚

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationBusinessIntegrationTest.java::organizationFactCorrectionTransaction
  - [ ] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::moveLeaveRehireDeleteCorrection
- Assertion scope: 计划断言：组织事实、用户归属、任务与通知整体回滚，不留下半写或旧审核人继续处理

#### Scenario: 读取不修复脏数据

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationBusinessIntegrationTest.java::organizationFactCorrectionTransaction
  - [ ] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::moveLeaveRehireDeleteCorrection
- Assertion scope: 计划断言：只报告/安全拒绝，不自动改字段、槽位、任务或通知；修复只走显式迁移或组织事实修正

### Requirement: 人员列表与详情只暴露单值归属

#### Scenario: 列表摘要携带单值标识

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserControllerTest.java::summaryAndDetailSingleAffiliation
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationBusinessIntegrationTest.java::userListSingleAffiliation
- Assertion scope: 计划断言：每行只含单个 `departmentId`/`teamId` 与既有识别字段，可直接按部门/团队分组，不需要再调用旧关系接口
- Coverage note: 本次新增/改写的断言；计划扩展现有测试类或新增同名方法，方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 详情单个对象

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserControllerTest.java::summaryAndDetailSingleAffiliation
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationBusinessIntegrationTest.java::userListSingleAffiliation
- Assertion scope: 计划断言：`department` 与 `team` 各为单个对象，团队对象含 `deptId`；不出现 `departments`/`teams` 数组
- Coverage note: 本次新增/改写的断言；计划扩展现有测试类或新增同名方法，方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 空归属成功

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserControllerTest.java::summaryAndDetailSingleAffiliation
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationBusinessIntegrationTest.java::userListSingleAffiliation
- Assertion scope: 计划断言：摘要标识为 null、详情对象为 null，请求成功；不以空数组或旧关系行填充
- Coverage note: 本次新增/改写的断言；计划扩展现有测试类或新增同名方法，方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 归档或离职隐藏

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserControllerTest.java::summaryAndDetailSingleAffiliation
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationBusinessIntegrationTest.java::userListSingleAffiliation
- Assertion scope: 计划断言：有效列表与详情不返回该归属；任务、历史与审计仍保留，读取不自动修复
- Coverage note: 本次新增/改写的断言；计划扩展现有测试类或新增同名方法，方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 不查询旧关系表

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserControllerTest.java::summaryAndDetailSingleAffiliation
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationBusinessIntegrationTest.java::userListSingleAffiliation
- Assertion scope: 计划断言：只查询 `app_user` 单值字段和部门/团队实体，不出现 `user_department`/`user_team` 查询、DTO 关系集合或旧客户端 operation
- Coverage note: 本次新增/改写的断言；计划扩展现有测试类或新增同名方法，方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

### Requirement: 用户模块旧归属模型退役

#### Scenario: 用户资料不写归属

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserAffiliationSqliteTest.java::userModuleUsesSingleFieldsOnly
  - [ ] pandora_server/src/com/pandora/server/tests/TaskSchemaContractTest.java::legacyTablesAbsent
- Assertion scope: 计划断言：请求中的 `departmentId/teamId/departments/teams` 一律按非法字段拒绝，归属只经部门/团队命令写入
- Coverage note: 本次新增/改写的断言；计划扩展现有测试类或新增同名方法，方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 离职与复职只用单值字段

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserAffiliationSqliteTest.java::userModuleUsesSingleFieldsOnly
  - [ ] pandora_server/src/com/pandora/server/tests/TaskSchemaContractTest.java::legacyTablesAbsent
- Assertion scope: 计划断言：离职保留 `department_id/team_id` 但清负责人槽，复职清空两字段与残留槽；不读写任何旧关系行
- Coverage note: 本次新增/改写的断言；计划扩展现有测试类或新增同名方法，方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 启动校验旧模型

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserAffiliationSqliteTest.java::userModuleUsesSingleFieldsOnly
  - [ ] pandora_server/src/com/pandora/server/tests/TaskSchemaContractTest.java::legacyTablesAbsent
- Assertion scope: 计划断言：缺少单值列或仍存在 `user_department`/`user_team` 表时拒绝启动，不进入兼容模式
- Coverage note: 本次新增/改写的断言；计划扩展现有测试类或新增同名方法，方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 代码与契约无旧引用

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserAffiliationSqliteTest.java::userModuleUsesSingleFieldsOnly
  - [ ] pandora_server/src/com/pandora/server/tests/TaskSchemaContractTest.java::legacyTablesAbsent
- Assertion scope: 计划断言：不存在 `UserDepartment`/`UserTeam` 类型、旧仓储/服务、旧 API operation 或旧表 SQL
- Coverage note: 本次新增/改写的断言；计划扩展现有测试类或新增同名方法，方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

### Requirement: 组织与人员读取无修正副作用

#### Scenario: 用户与资料读取无写入

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserControllerTest.java::readsHaveNoSideEffects
  - [ ] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::taskReadsHaveNoReconcileWrites
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationBusinessIntegrationTest.java::legacyReadGateRemoved
- Assertion scope: 计划断言：不写用户、部门、团队、关系、任务或通知，不触发对账/修正；重复读取结果只随已提交事实变化
- Coverage note: 本次新增/改写的断言；计划扩展现有测试类或新增同名方法，方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 任务相关读取无写入

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserControllerTest.java::readsHaveNoSideEffects
  - [ ] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::taskReadsHaveNoReconcileWrites
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationBusinessIntegrationTest.java::legacyReadGateRemoved
- Assertion scope: 计划断言：不调用 `reconcileBeforeRead`，不补写 `task_user`、通知或负责人字段；无权限/脏数据只安全拒绝或报告
- Coverage note: 本次新增/改写的断言；计划扩展现有测试类或新增同名方法，方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 旧读前对账入口不存在

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserControllerTest.java::readsHaveNoSideEffects
  - [ ] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::taskReadsHaveNoReconcileWrites
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationBusinessIntegrationTest.java::legacyReadGateRemoved
- Assertion scope: 计划断言：不存在 `reconcileBeforeRead` 调用或写入型读前对账实现；旧 `UserTeamController` 等随旧模型删除
- Coverage note: 本次新增/改写的断言；计划扩展现有测试类或新增同名方法，方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 普通员工读取组织目录

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserControllerTest.java::readsHaveNoSideEffects
  - [ ] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::taskReadsHaveNoReconcileWrites
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationBusinessIntegrationTest.java::legacyReadGateRemoved
- Assertion scope: 计划断言：可读取当前有效组织与单值 `departmentId/teamId` 摘要，分页/筛选/权限与既有用户查看合同一致，不返回 `departments`/`teams` 完整数组
- Coverage note: 本次新增/改写的断言；计划扩展现有测试类或新增同名方法，方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 读取失败不自动修复

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserControllerTest.java::readsHaveNoSideEffects
  - [ ] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::taskReadsHaveNoReconcileWrites
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationBusinessIntegrationTest.java::legacyReadGateRemoved
- Assertion scope: 计划断言：只返回真实事实或明确错误，不写库、不补关系、不触发顺延或通知修正

### Requirement: 负责人任命派生角色且单一槽位

#### Scenario: 部门负责人改团队长被拒

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserAffiliationSqliteTest.java::roleDerivationAndLegalTransfer
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationInvariantConcurrencySqliteTest.java::leaderSlotTransferMatrix
- Assertion scope: 计划断言：资料变更被拒绝，角色与部门负责人关系保持不变；通过组织调任先释放部门槽后可成为团队长
- Coverage note: 本次新增/改写的断言；计划扩展现有测试类或新增同名方法，方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 团队负责人改员工被拒

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserAffiliationSqliteTest.java::roleDerivationAndLegalTransfer
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationInvariantConcurrencySqliteTest.java::leaderSlotTransferMatrix
- Assertion scope: 计划断言：拒绝资料变更，不自动移除其团队负责人身份；离任须走槽位清空/调任
- Coverage note: 本次新增/改写的断言；计划扩展现有测试类或新增同名方法，方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 负责人精确职位允许

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserAffiliationSqliteTest.java::roleDerivationAndLegalTransfer
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationInvariantConcurrencySqliteTest.java::leaderSlotTransferMatrix
- Assertion scope: 计划断言：角色随任命变为部门老总或团队长，对应负责人关系成立，旧槽释放
- Coverage note: 本次新增/改写的断言；计划扩展现有测试类或新增同名方法，方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 负责人可空且同一时刻仅一个槽位

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserAffiliationSqliteTest.java::roleDerivationAndLegalTransfer
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationInvariantConcurrencySqliteTest.java::leaderSlotTransferMatrix
- Assertion scope: 计划断言：空负责人允许；同一时刻至多保留一个负责人槽，新任命释放旧槽，不保留多组织负责
- Coverage note: 本次新增/改写的断言；计划扩展现有测试类或新增同名方法，方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 部门老总合法调任团队长

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserAffiliationSqliteTest.java::roleDerivationAndLegalTransfer
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationInvariantConcurrencySqliteTest.java::leaderSlotTransferMatrix
- Assertion scope: 计划断言：部门负责人槽释放、团队与部门归属重写、角色变团队长，任命成功而非以“已有槽/部门不同”拒绝
- Coverage note: 本次新增/改写的断言；计划扩展现有测试类或新增同名方法，方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

## backend--user-department

### Requirement: 单值部门归属为唯一权威

#### Scenario: 单值字段读取

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationBusinessIntegrationTest.java::singleDepartmentFieldIsAuthority
  - [ ] pandora_server/src/com/pandora/server/tests/UserAffiliationSqliteTest.java::noLegacyDepartmentTable
- Assertion scope: 计划断言：部门归属只来自 `app_user.department_id`，最多一个部门，不返回关系行数组或第二套部门集合
- Coverage note: 本次新增/改写的断言；计划扩展现有测试类或新增同名方法，方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 旧关系表不存在

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationBusinessIntegrationTest.java::singleDepartmentFieldIsAuthority
  - [ ] pandora_server/src/com/pandora/server/tests/UserAffiliationSqliteTest.java::noLegacyDepartmentTable
- Assertion scope: 计划断言：不存在 `user_department` 表、其索引、外键或关系行；任何查询该表的代码路径在启动检查或集成测试中失败
- Coverage note: 本次新增/改写的断言；计划扩展现有测试类或新增同名方法，方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 旧关系行不参与当前事实

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationBusinessIntegrationTest.java::singleDepartmentFieldIsAuthority
  - [ ] pandora_server/src/com/pandora/server/tests/UserAffiliationSqliteTest.java::noLegacyDepartmentTable
- Assertion scope: 计划断言：这些行只进入迁移审计与裁决，不被运行时读取、合并或回退为当前归属；迁移完成后表被删除
- Coverage note: 本次新增/改写的断言；计划扩展现有测试类或新增同名方法，方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

### Requirement: 部门归属命令

#### Scenario: 分配部门到直属普通栈

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserAffiliationSqliteTest.java::departmentCommandWritesSingleFieldAndReleasesSlots
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationBusinessIntegrationTest.java::departmentCommandClearsMismatchedTeam
  - [ ] pandora_server/src/com/pandora/server/tests/DepartmentServiceTest.java::departmentLeaderSameOrgDemotion
- Assertion scope: 计划断言：用户 `department_id` 写入该部门、`team_id` 为空、全部负责人槽释放、角色为员工，返回更新后的单值归属
- Coverage note: 本次新增/改写的断言；计划扩展现有测试类或新增同名方法，方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 同部门普通成员幂等

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserAffiliationSqliteTest.java::departmentCommandWritesSingleFieldAndReleasesSlots
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationBusinessIntegrationTest.java::departmentCommandClearsMismatchedTeam
  - [ ] pandora_server/src/com/pandora/server/tests/DepartmentServiceTest.java::departmentLeaderSameOrgDemotion
- Assertion scope: 计划断言：返回成功，不产生写库或修正副作用，不新增关系行
- Coverage note: 本次新增/改写的断言；计划扩展现有测试类或新增同名方法，方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 部门负责人同组织降任

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserAffiliationSqliteTest.java::departmentCommandWritesSingleFieldAndReleasesSlots
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationBusinessIntegrationTest.java::departmentCommandClearsMismatchedTeam
  - [ ] pandora_server/src/com/pandora/server/tests/DepartmentServiceTest.java::departmentLeaderSameOrgDemotion
- Assertion scope: 计划断言：这是真实降任：D 负责人槽释放、用户落 D 部门直属普通栈、team 为空、角色为员工，触发组织事实修正与通知刷新
- Coverage note: 本次新增/改写的断言；计划扩展现有测试类或新增同名方法，方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 团队成员拖到部门直属

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserAffiliationSqliteTest.java::departmentCommandWritesSingleFieldAndReleasesSlots
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationBusinessIntegrationTest.java::departmentCommandClearsMismatchedTeam
  - [ ] pandora_server/src/com/pandora/server/tests/DepartmentServiceTest.java::departmentLeaderSameOrgDemotion
- Assertion scope: 计划断言：用户 `team_id` 清空、部门仍为 D、角色为员工；若其仍是团队负责人则同时释放团队负责人槽，只经这一条命令完成
- Coverage note: 本次新增/改写的断言；计划扩展现有测试类或新增同名方法，方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 换部门清空不匹配团队

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserAffiliationSqliteTest.java::departmentCommandWritesSingleFieldAndReleasesSlots
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationBusinessIntegrationTest.java::departmentCommandClearsMismatchedTeam
  - [ ] pandora_server/src/com/pandora/server/tests/DepartmentServiceTest.java::departmentLeaderSameOrgDemotion
- Assertion scope: 计划断言：`department_id=D2`、`team_id` 清空，原部门/团队负责人槽如指向该用户则释放，事务内完成
- Coverage note: 本次新增/改写的断言；计划扩展现有测试类或新增同名方法，方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 移除部门回池

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserAffiliationSqliteTest.java::departmentCommandWritesSingleFieldAndReleasesSlots
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationBusinessIntegrationTest.java::departmentCommandClearsMismatchedTeam
  - [ ] pandora_server/src/com/pandora/server/tests/DepartmentServiceTest.java::departmentLeaderSameOrgDemotion
- Assertion scope: 计划断言：用户部门与团队均为空、全部负责人槽释放、角色为员工，重复清空完整目标状态仍成功且不重复修正
- Coverage note: 本次新增/改写的断言；计划扩展现有测试类或新增同名方法，方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 释放部门负责人槽

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserAffiliationSqliteTest.java::departmentCommandWritesSingleFieldAndReleasesSlots
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationBusinessIntegrationTest.java::departmentCommandClearsMismatchedTeam
  - [ ] pandora_server/src/com/pandora/server/tests/DepartmentServiceTest.java::departmentLeaderSameOrgDemotion
- Assertion scope: 计划断言：D1 负责人槽清空，用户只保留 D2 单值归属、team 为空，角色为员工；不允许保留两个部门或负责人槽
- Coverage note: 本次新增/改写的断言；计划扩展现有测试类或新增同名方法，方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 释放团队负责人槽

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserAffiliationSqliteTest.java::departmentCommandWritesSingleFieldAndReleasesSlots
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationBusinessIntegrationTest.java::departmentCommandClearsMismatchedTeam
  - [ ] pandora_server/src/com/pandora/server/tests/DepartmentServiceTest.java::departmentLeaderSameOrgDemotion
- Assertion scope: 计划断言：T1 负责人槽清空、旧团队归属清空，用户按目标部门直属普通成员保存，角色为员工
- Coverage note: 本次新增/改写的断言；计划扩展现有测试类或新增同名方法，方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 部门命令失败回滚

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserAffiliationSqliteTest.java::departmentCommandWritesSingleFieldAndReleasesSlots
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationBusinessIntegrationTest.java::departmentCommandClearsMismatchedTeam
  - [ ] pandora_server/src/com/pandora/server/tests/DepartmentServiceTest.java::departmentLeaderSameOrgDemotion
- Assertion scope: 计划断言：部门、团队、负责人槽、角色、任务与通知全部回滚，用户保持命令前完整状态
- Coverage note: 本次新增/改写的断言；计划扩展现有测试类或新增同名方法，方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 根用户拒绝

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserAffiliationSqliteTest.java::departmentCommandWritesSingleFieldAndReleasesSlots
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationBusinessIntegrationTest.java::departmentCommandClearsMismatchedTeam
  - [ ] pandora_server/src/com/pandora/server/tests/DepartmentServiceTest.java::departmentLeaderSameOrgDemotion
- Assertion scope: 计划断言：返回 `VALIDATION_FAILED(userId)`，不写入部门、团队或角色；顶层用户只能只读展示
- Coverage note: 本次新增/改写的断言；计划扩展现有测试类或新增同名方法，方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 归档部门拒绝

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserAffiliationSqliteTest.java::departmentCommandWritesSingleFieldAndReleasesSlots
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationBusinessIntegrationTest.java::departmentCommandClearsMismatchedTeam
  - [ ] pandora_server/src/com/pandora/server/tests/DepartmentServiceTest.java::departmentLeaderSameOrgDemotion
- Assertion scope: 计划断言：无条件授权者返回 `NOT_FOUND`，目标依赖授权者返回 `FORBIDDEN`，不写入归属
- Coverage note: 本次新增/改写的断言；计划扩展现有测试类或新增同名方法，方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 旧端点不可用

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserAffiliationSqliteTest.java::departmentCommandWritesSingleFieldAndReleasesSlots
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationBusinessIntegrationTest.java::departmentCommandClearsMismatchedTeam
  - [ ] pandora_server/src/com/pandora/server/tests/DepartmentServiceTest.java::departmentLeaderSameOrgDemotion
- Assertion scope: 计划断言：返回 404，不读取、写入或回退到用户字段/旧关系表；OpenAPI 与生成客户端不存在这些 operation
- Coverage note: 本次新增/改写的断言；计划扩展现有测试类或新增同名方法，方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 旧载荷拒绝

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserAffiliationSqliteTest.java::departmentCommandWritesSingleFieldAndReleasesSlots
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationBusinessIntegrationTest.java::departmentCommandClearsMismatchedTeam
  - [ ] pandora_server/src/com/pandora/server/tests/DepartmentServiceTest.java::departmentLeaderSameOrgDemotion
- Assertion scope: 计划断言：整单返回 400 `VALIDATION_FAILED` 并定位字段，不采用已知字段、不静默忽略
- Coverage note: 本次新增/改写的断言；计划扩展现有测试类或新增同名方法，方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 无双写

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserAffiliationSqliteTest.java::departmentCommandWritesSingleFieldAndReleasesSlots
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationBusinessIntegrationTest.java::departmentCommandClearsMismatchedTeam
  - [ ] pandora_server/src/com/pandora/server/tests/DepartmentServiceTest.java::departmentLeaderSameOrgDemotion
- Assertion scope: 计划断言：只写 `app_user.department_id`、`team_id=NULL` 与必要的负责人清理，不写任何关系表、不保留旧字段别名或双写补偿
- Coverage note: 本次新增/改写的断言；计划扩展现有测试类或新增同名方法，方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

### Requirement: 部门归属命令授权与错误

#### Scenario: 管理员全局维护

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationBusinessIntegrationTest.java::affiliationCommandAuthorizationMatrix
  - [ ] pandora_server/src/com/pandora/server/tests/UserAffiliationSqliteTest.java::affiliationCommandRollback
- Assertion scope: 计划断言：按命令不变量执行；不因旧关系表缺失或旧矩阵判断放行，仍拒绝根用户、归档部门和非法字段
- Coverage note: 本次新增/改写的断言；计划扩展现有测试类或新增同名方法，方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 部门老总维护本部门

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationBusinessIntegrationTest.java::affiliationCommandAuthorizationMatrix
  - [ ] pandora_server/src/com/pandora/server/tests/UserAffiliationSqliteTest.java::affiliationCommandRollback
- Assertion scope: 计划断言：在本部门范围内执行成功；写入后本部门成员事实与负责人槽一致
- Coverage note: 本次新增/改写的断言；计划扩展现有测试类或新增同名方法，方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 部门老总越界

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationBusinessIntegrationTest.java::affiliationCommandAuthorizationMatrix
  - [ ] pandora_server/src/com/pandora/server/tests/UserAffiliationSqliteTest.java::affiliationCommandRollback
- Assertion scope: 计划断言：返回 `FORBIDDEN`，不读取或改写目标归属，不泄露目标是否存在
- Coverage note: 本次新增/改写的断言；计划扩展现有测试类或新增同名方法，方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 团队长和员工拒绝

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationBusinessIntegrationTest.java::affiliationCommandAuthorizationMatrix
  - [ ] pandora_server/src/com/pandora/server/tests/UserAffiliationSqliteTest.java::affiliationCommandRollback
- Assertion scope: 计划断言：返回 `FORBIDDEN`，不因同团队、同部门或关联关系放行
- Coverage note: 本次新增/改写的断言；计划扩展现有测试类或新增同名方法，方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 目标用户不存在

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationBusinessIntegrationTest.java::affiliationCommandAuthorizationMatrix
  - [ ] pandora_server/src/com/pandora/server/tests/UserAffiliationSqliteTest.java::affiliationCommandRollback
- Assertion scope: 计划断言：返回 `NOT_FOUND`，不写入部门、团队或负责人槽
- Coverage note: 本次新增/改写的断言；计划扩展现有测试类或新增同名方法，方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 并发冲突回滚

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationBusinessIntegrationTest.java::affiliationCommandAuthorizationMatrix
  - [ ] pandora_server/src/com/pandora/server/tests/UserAffiliationSqliteTest.java::affiliationCommandRollback
- Assertion scope: 计划断言：按用户 → 部门 → 团队锁序串行；后进入者按已提交事实重判，失败者整体回滚，不留下多个负责人槽或部门/团队不一致
- Coverage note: 本次新增/改写的断言；计划扩展现有测试类或新增同名方法，方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 修正失败整体回滚

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationBusinessIntegrationTest.java::affiliationCommandAuthorizationMatrix
  - [ ] pandora_server/src/com/pandora/server/tests/UserAffiliationSqliteTest.java::affiliationCommandRollback
- Assertion scope: 计划断言：部门、团队、负责人槽、任务与通知全部回滚，不留下半写归属
- Coverage note: 本次新增/改写的断言；计划扩展现有测试类或新增同名方法，方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

### Requirement: 部门成员当前事实查询

#### Scenario: 按部门查询当前成员

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationBusinessIntegrationTest.java::departmentMembersFromUserField
  - [ ] pandora_server/src/com/pandora/server/tests/UserControllerTest.java::userDetailSingleDepartment
- Assertion scope: 计划断言：返回 `department_id` 等于该部门且在职的用户分页，条目含单个部门字段，不含关系行或第二部门
- Coverage note: 本次新增/改写的断言；计划扩展现有测试类或新增同名方法，方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 用户详情单值展示

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationBusinessIntegrationTest.java::departmentMembersFromUserField
  - [ ] pandora_server/src/com/pandora/server/tests/UserControllerTest.java::userDetailSingleDepartment
- Assertion scope: 计划断言：`department` 为单个对象或 null，`team` 为单个对象或 null，不返回 `departments`/`teams` 数组
- Coverage note: 本次新增/改写的断言；计划扩展现有测试类或新增同名方法，方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 旧查询不可用

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationBusinessIntegrationTest.java::departmentMembersFromUserField
  - [ ] pandora_server/src/com/pandora/server/tests/UserControllerTest.java::userDetailSingleDepartment
- Assertion scope: 计划断言：返回 404，不回退到用户字段、旧关系表或客户端缓存
- Coverage note: 本次新增/改写的断言；计划扩展现有测试类或新增同名方法，方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 归档部门成员不返回

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationBusinessIntegrationTest.java::departmentMembersFromUserField
  - [ ] pandora_server/src/com/pandora/server/tests/UserControllerTest.java::userDetailSingleDepartment
- Assertion scope: 计划断言：该用户不出现在部门成员查询与用户详情有效归属中；历史任务/审计仍保留
- Coverage note: 本次新增/改写的断言；计划扩展现有测试类或新增同名方法，方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 读取不授权写

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationBusinessIntegrationTest.java::departmentMembersFromUserField
  - [ ] pandora_server/src/com/pandora/server/tests/UserControllerTest.java::userDetailSingleDepartment
- Assertion scope: 计划断言：服务端仍按命令授权拒绝，读取事实不构成写入授权
- Coverage note: 本次新增/改写的断言；计划扩展现有测试类或新增同名方法，方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

### Requirement: 旧部门关系模型退役与审计迁移

#### Scenario: 导出旧行到审计

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/FeatTaskMigrationMysqlTest.java::legacyDepartmentTableExportedAndDropped
  - [ ] pandora_server/src/com/pandora/server/tests/TaskSchemaContractTest.java::legacyTablesAbsent
- Assertion scope: 计划断言：每行以 `business_audit_log` 记录保留用户、部门、旧状态与时间，审计写入成功后才允许后续 DDL
- Coverage note: 本次新增/改写的断言；计划扩展现有测试类或新增同名方法，方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 多部门异常未裁决中止

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/FeatTaskMigrationMysqlTest.java::legacyDepartmentTableExportedAndDropped
  - [ ] pandora_server/src/com/pandora/server/tests/TaskSchemaContractTest.java::legacyTablesAbsent
- Assertion scope: 计划断言：迁移在任何归属列收紧或删表前失败，报告用户与旧行，不自动择一
- Coverage note: 本次新增/改写的断言；计划扩展现有测试类或新增同名方法，方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 裁决后迁移成功并删表

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/FeatTaskMigrationMysqlTest.java::legacyDepartmentTableExportedAndDropped
  - [ ] pandora_server/src/com/pandora/server/tests/TaskSchemaContractTest.java::legacyTablesAbsent
- Assertion scope: 计划断言：单值部门写入、旧表导出、旧表删除、旧代码引用移除在同一发布序列完成；目标 schema 无 `user_department`
- Coverage note: 本次新增/改写的断言；计划扩展现有测试类或新增同名方法，方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 迁移失败不开放

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/FeatTaskMigrationMysqlTest.java::legacyDepartmentTableExportedAndDropped
  - [ ] pandora_server/src/com/pandora/server/tests/TaskSchemaContractTest.java::legacyTablesAbsent
- Assertion scope: 计划断言：应用启动失败或健康检查拒绝开放，不进入“旧表仍可读/新字段半写”的半模型状态
- Coverage note: 本次新增/改写的断言；计划扩展现有测试类或新增同名方法，方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 旧代码路径不存在

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/FeatTaskMigrationMysqlTest.java::legacyDepartmentTableExportedAndDropped
  - [ ] pandora_server/src/com/pandora/server/tests/TaskSchemaContractTest.java::legacyTablesAbsent
- Assertion scope: 计划断言：不存在 `UserDepartment`、`user_department`、`/api/user-departments` 或旧 operation 的运行时引用
- Coverage note: 本次新增/改写的断言；计划扩展现有测试类或新增同名方法，方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 启动检查旧表存在失败

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/FeatTaskMigrationMysqlTest.java::legacyDepartmentTableExportedAndDropped
  - [ ] pandora_server/src/com/pandora/server/tests/TaskSchemaContractTest.java::legacyTablesAbsent
- Assertion scope: 计划断言：启动检查失败并给出明确 schema 错误，不提供降级读取或兼容开关
- Coverage note: 本次新增/改写的断言；计划扩展现有测试类或新增同名方法，方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

## backend--user-team

### Requirement: 单值团队归属为唯一权威

#### Scenario: 单值字段读取

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationBusinessIntegrationTest.java::singleTeamFieldIsAuthority
  - [ ] pandora_server/src/com/pandora/server/tests/UserAffiliationSqliteTest.java::noLegacyTeamTable
- Assertion scope: 计划断言：团队归属只来自 `app_user.team_id`，最多一个团队，且团队所属部门等于用户部门；不返回关系行数组或第二套团队集合
- Coverage note: 本次新增/改写的断言；计划扩展现有测试类或新增同名方法，方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 旧关系表不存在

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationBusinessIntegrationTest.java::singleTeamFieldIsAuthority
  - [ ] pandora_server/src/com/pandora/server/tests/UserAffiliationSqliteTest.java::noLegacyTeamTable
- Assertion scope: 计划断言：不存在 `user_team` 表、其唯一键、索引或关系行；任何查询该表的代码路径在启动检查或集成测试中失败
- Coverage note: 本次新增/改写的断言；计划扩展现有测试类或新增同名方法，方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 旧关系行不参与当前事实

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationBusinessIntegrationTest.java::singleTeamFieldIsAuthority
  - [ ] pandora_server/src/com/pandora/server/tests/UserAffiliationSqliteTest.java::noLegacyTeamTable
- Assertion scope: 计划断言：这些行只进入迁移审计与裁决，不被运行时读取、合并或回退为当前归属；迁移完成后表被删除
- Coverage note: 本次新增/改写的断言；计划扩展现有测试类或新增同名方法，方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

### Requirement: 团队归属命令

#### Scenario: 分配团队到普通栈

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserAffiliationSqliteTest.java::teamCommandDerivesDepartmentAndReleasesSlots
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationBusinessIntegrationTest.java::teamCommandReplacesLeader
  - [ ] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::teamLeaderSameOrgDemotion
  - [ ] pandora_server/src/com/pandora/server/tests/UserAffiliationSqliteTest.java::deleteTeamLeavesDepartmentLeader
- Assertion scope: 计划断言：用户 `team_id` 写入该团队、`department_id` 派生为团队所属部门、全部负责人槽释放、角色为员工，返回更新后的单值归属
- Coverage note: 本次新增/改写的断言；计划扩展现有测试类或新增同名方法，方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 同团队普通成员幂等

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserAffiliationSqliteTest.java::teamCommandDerivesDepartmentAndReleasesSlots
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationBusinessIntegrationTest.java::teamCommandReplacesLeader
  - [ ] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::teamLeaderSameOrgDemotion
  - [ ] pandora_server/src/com/pandora/server/tests/UserAffiliationSqliteTest.java::deleteTeamLeavesDepartmentLeader
- Assertion scope: 计划断言：返回成功，不产生写库或修正副作用，不新增关系行
- Coverage note: 本次新增/改写的断言；计划扩展现有测试类或新增同名方法，方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 团队负责人同组织降任

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserAffiliationSqliteTest.java::teamCommandDerivesDepartmentAndReleasesSlots
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationBusinessIntegrationTest.java::teamCommandReplacesLeader
  - [ ] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::teamLeaderSameOrgDemotion
  - [ ] pandora_server/src/com/pandora/server/tests/UserAffiliationSqliteTest.java::deleteTeamLeavesDepartmentLeader
- Assertion scope: 计划断言：这是真实降任：T 负责人槽释放、用户落 T 团队普通栈、部门为 T 的部门、角色为员工，触发组织事实修正与通知刷新
- Coverage note: 本次新增/改写的断言；计划扩展现有测试类或新增同名方法，方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 部门负责人拖入团队普通栈

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserAffiliationSqliteTest.java::teamCommandDerivesDepartmentAndReleasesSlots
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationBusinessIntegrationTest.java::teamCommandReplacesLeader
  - [ ] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::teamLeaderSameOrgDemotion
  - [ ] pandora_server/src/com/pandora/server/tests/UserAffiliationSqliteTest.java::deleteTeamLeavesDepartmentLeader
- Assertion scope: 计划断言：D 负责人槽释放、用户 `department_id=D`、`team_id=T`、角色为员工；一条命令完成，不允许保留部门负责人槽
- Coverage note: 本次新增/改写的断言；计划扩展现有测试类或新增同名方法，方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 跨部门换团队派生部门

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserAffiliationSqliteTest.java::teamCommandDerivesDepartmentAndReleasesSlots
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationBusinessIntegrationTest.java::teamCommandReplacesLeader
  - [ ] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::teamLeaderSameOrgDemotion
  - [ ] pandora_server/src/com/pandora/server/tests/UserAffiliationSqliteTest.java::deleteTeamLeavesDepartmentLeader
- Assertion scope: 计划断言：同一事务写入 `department_id=D2` 与 `team_id=T2`，旧部门归属被替换，不保留两个部门或两个团队
- Coverage note: 本次新增/改写的断言；计划扩展现有测试类或新增同名方法，方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 移除团队保留部门

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserAffiliationSqliteTest.java::teamCommandDerivesDepartmentAndReleasesSlots
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationBusinessIntegrationTest.java::teamCommandReplacesLeader
  - [ ] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::teamLeaderSameOrgDemotion
  - [ ] pandora_server/src/com/pandora/server/tests/UserAffiliationSqliteTest.java::deleteTeamLeavesDepartmentLeader
- Assertion scope: 计划断言：`team_id` 为空、部门保留；若用户是团队负责人则释放该槽并派生员工；重复清空完整目标状态仍成功且不重复修正
- Coverage note: 本次新增/改写的断言；计划扩展现有测试类或新增同名方法，方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 空团队时部门负责人不被误降

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserAffiliationSqliteTest.java::teamCommandDerivesDepartmentAndReleasesSlots
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationBusinessIntegrationTest.java::teamCommandReplacesLeader
  - [ ] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::teamLeaderSameOrgDemotion
  - [ ] pandora_server/src/com/pandora/server/tests/UserAffiliationSqliteTest.java::deleteTeamLeavesDepartmentLeader
- Assertion scope: 计划断言：返回成功且为 no-op：部门负责人槽、部门和部门老总角色保持不变，不触发降任或通知修正
- Coverage note: 本次新增/改写的断言；计划扩展现有测试类或新增同名方法，方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 移除普通团队成员

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserAffiliationSqliteTest.java::teamCommandDerivesDepartmentAndReleasesSlots
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationBusinessIntegrationTest.java::teamCommandReplacesLeader
  - [ ] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::teamLeaderSameOrgDemotion
  - [ ] pandora_server/src/com/pandora/server/tests/UserAffiliationSqliteTest.java::deleteTeamLeavesDepartmentLeader
- Assertion scope: 计划断言：只清 `team_id`、保留部门、角色仍为员工；不释放部门负责人槽（该用户没有）
- Coverage note: 本次新增/改写的断言；计划扩展现有测试类或新增同名方法，方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 释放旧团队负责人槽

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserAffiliationSqliteTest.java::teamCommandDerivesDepartmentAndReleasesSlots
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationBusinessIntegrationTest.java::teamCommandReplacesLeader
  - [ ] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::teamLeaderSameOrgDemotion
  - [ ] pandora_server/src/com/pandora/server/tests/UserAffiliationSqliteTest.java::deleteTeamLeavesDepartmentLeader
- Assertion scope: 计划断言：T1 负责人槽释放，用户只保留 T2 与派生部门，角色为员工；普通团队命令不保留任何负责人槽
- Coverage note: 本次新增/改写的断言；计划扩展现有测试类或新增同名方法，方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 团队命令失败回滚

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserAffiliationSqliteTest.java::teamCommandDerivesDepartmentAndReleasesSlots
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationBusinessIntegrationTest.java::teamCommandReplacesLeader
  - [ ] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::teamLeaderSameOrgDemotion
  - [ ] pandora_server/src/com/pandora/server/tests/UserAffiliationSqliteTest.java::deleteTeamLeavesDepartmentLeader
- Assertion scope: 计划断言：团队、部门、负责人槽、角色、任务与通知全部回滚，用户保持命令前完整状态
- Coverage note: 本次新增/改写的断言；计划扩展现有测试类或新增同名方法，方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 根用户拒绝

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserAffiliationSqliteTest.java::teamCommandDerivesDepartmentAndReleasesSlots
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationBusinessIntegrationTest.java::teamCommandReplacesLeader
  - [ ] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::teamLeaderSameOrgDemotion
  - [ ] pandora_server/src/com/pandora/server/tests/UserAffiliationSqliteTest.java::deleteTeamLeavesDepartmentLeader
- Assertion scope: 计划断言：返回 `VALIDATION_FAILED(userId)`，不写入团队、部门或角色；顶层用户只能只读展示
- Coverage note: 本次新增/改写的断言；计划扩展现有测试类或新增同名方法，方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 归档团队拒绝

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserAffiliationSqliteTest.java::teamCommandDerivesDepartmentAndReleasesSlots
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationBusinessIntegrationTest.java::teamCommandReplacesLeader
  - [ ] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::teamLeaderSameOrgDemotion
  - [ ] pandora_server/src/com/pandora/server/tests/UserAffiliationSqliteTest.java::deleteTeamLeavesDepartmentLeader
- Assertion scope: 计划断言：无条件授权者返回 `NOT_FOUND`，目标依赖授权者返回 `FORBIDDEN`，不写入归属
- Coverage note: 本次新增/改写的断言；计划扩展现有测试类或新增同名方法，方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 旧端点不可用

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserAffiliationSqliteTest.java::teamCommandDerivesDepartmentAndReleasesSlots
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationBusinessIntegrationTest.java::teamCommandReplacesLeader
  - [ ] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::teamLeaderSameOrgDemotion
  - [ ] pandora_server/src/com/pandora/server/tests/UserAffiliationSqliteTest.java::deleteTeamLeavesDepartmentLeader
- Assertion scope: 计划断言：返回 404，不读取、写入或回退到用户字段/旧关系表；OpenAPI 与生成客户端不存在这些 operation
- Coverage note: 本次新增/改写的断言；计划扩展现有测试类或新增同名方法，方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 旧载荷拒绝

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserAffiliationSqliteTest.java::teamCommandDerivesDepartmentAndReleasesSlots
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationBusinessIntegrationTest.java::teamCommandReplacesLeader
  - [ ] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::teamLeaderSameOrgDemotion
  - [ ] pandora_server/src/com/pandora/server/tests/UserAffiliationSqliteTest.java::deleteTeamLeavesDepartmentLeader
- Assertion scope: 计划断言：整单返回 400 `VALIDATION_FAILED` 并定位字段，不采用已知字段、不静默忽略
- Coverage note: 本次新增/改写的断言；计划扩展现有测试类或新增同名方法，方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 无双写

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserAffiliationSqliteTest.java::teamCommandDerivesDepartmentAndReleasesSlots
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationBusinessIntegrationTest.java::teamCommandReplacesLeader
  - [ ] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::teamLeaderSameOrgDemotion
  - [ ] pandora_server/src/com/pandora/server/tests/UserAffiliationSqliteTest.java::deleteTeamLeavesDepartmentLeader
- Assertion scope: 计划断言：只写 `app_user.team_id`、必要的派生部门与负责人清理，不写任何关系表、不保留旧字段别名或双写补偿
- Coverage note: 本次新增/改写的断言；计划扩展现有测试类或新增同名方法，方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

### Requirement: 团队归属命令授权与错误

#### Scenario: 团队长维护本团队

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationBusinessIntegrationTest.java::teamCommandAuthorizationMatrix
  - [ ] pandora_server/src/com/pandora/server/tests/UserAffiliationSqliteTest.java::teamCommandRollback
- Assertion scope: 计划断言：在本团队范围内执行成功；写入后部门与团队一致，负责人槽不重复
- Coverage note: 本次新增/改写的断言；计划扩展现有测试类或新增同名方法，方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 团队长越界

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationBusinessIntegrationTest.java::teamCommandAuthorizationMatrix
  - [ ] pandora_server/src/com/pandora/server/tests/UserAffiliationSqliteTest.java::teamCommandRollback
- Assertion scope: 计划断言：返回 `FORBIDDEN`，不读取或改写目标归属，不因同部门放行
- Coverage note: 本次新增/改写的断言；计划扩展现有测试类或新增同名方法，方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 部门老总维护本部门团队

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationBusinessIntegrationTest.java::teamCommandAuthorizationMatrix
  - [ ] pandora_server/src/com/pandora/server/tests/UserAffiliationSqliteTest.java::teamCommandRollback
- Assertion scope: 计划断言：在部门范围内执行成功；跨部门团队返回 `FORBIDDEN`
- Coverage note: 本次新增/改写的断言；计划扩展现有测试类或新增同名方法，方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 员工拒绝

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationBusinessIntegrationTest.java::teamCommandAuthorizationMatrix
  - [ ] pandora_server/src/com/pandora/server/tests/UserAffiliationSqliteTest.java::teamCommandRollback
- Assertion scope: 计划断言：返回 `FORBIDDEN`，不因同团队或同部门放行
- Coverage note: 本次新增/改写的断言；计划扩展现有测试类或新增同名方法，方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 目标用户或团队不存在

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationBusinessIntegrationTest.java::teamCommandAuthorizationMatrix
  - [ ] pandora_server/src/com/pandora/server/tests/UserAffiliationSqliteTest.java::teamCommandRollback
- Assertion scope: 计划断言：返回 `NOT_FOUND`，不写入团队、部门或负责人槽
- Coverage note: 本次新增/改写的断言；计划扩展现有测试类或新增同名方法，方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 部门负责人经团队命令降任

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationBusinessIntegrationTest.java::teamCommandAuthorizationMatrix
  - [ ] pandora_server/src/com/pandora/server/tests/UserAffiliationSqliteTest.java::teamCommandRollback
- Assertion scope: 计划断言：同一命令释放其部门负责人槽、写目标团队与派生部门、角色为员工，不拒绝、不保留双槽；无需先调用 DELETE leader
- Coverage note: 本次新增/改写的断言；计划扩展现有测试类或新增同名方法，方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 负责人命令才可任命

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationBusinessIntegrationTest.java::teamCommandAuthorizationMatrix
  - [ ] pandora_server/src/com/pandora/server/tests/UserAffiliationSqliteTest.java::teamCommandRollback
- Assertion scope: 计划断言：该命令只落团队普通栈、角色为员工；负责人必须另行调用 `PUT /api/teams/{teamId}/leader`
- Coverage note: 本次新增/改写的断言；计划扩展现有测试类或新增同名方法，方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 并发冲突回滚

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationBusinessIntegrationTest.java::teamCommandAuthorizationMatrix
  - [ ] pandora_server/src/com/pandora/server/tests/UserAffiliationSqliteTest.java::teamCommandRollback
- Assertion scope: 计划断言：按用户 → 部门 → 团队锁序串行；后进入者按已提交事实重判，失败者整体回滚，不留下多个负责人槽或部门/团队不一致
- Coverage note: 本次新增/改写的断言；计划扩展现有测试类或新增同名方法，方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 修正失败整体回滚

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationBusinessIntegrationTest.java::teamCommandAuthorizationMatrix
  - [ ] pandora_server/src/com/pandora/server/tests/UserAffiliationSqliteTest.java::teamCommandRollback
- Assertion scope: 计划断言：团队、部门、负责人槽、任务与通知全部回滚，不留下半写归属
- Coverage note: 本次新增/改写的断言；计划扩展现有测试类或新增同名方法，方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

### Requirement: 团队成员当前事实查询

#### Scenario: 按团队查询当前成员

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationBusinessIntegrationTest.java::teamMembersFromUserField
  - [ ] pandora_server/src/com/pandora/server/tests/UserControllerTest.java::userDetailSingleTeam
- Assertion scope: 计划断言：返回 `team_id` 等于该团队且在职的用户分页，条目含单个团队与派生部门字段，不含关系行或第二团队
- Coverage note: 本次新增/改写的断言；计划扩展现有测试类或新增同名方法，方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 用户详情单值展示

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationBusinessIntegrationTest.java::teamMembersFromUserField
  - [ ] pandora_server/src/com/pandora/server/tests/UserControllerTest.java::userDetailSingleTeam
- Assertion scope: 计划断言：`team` 为单个对象或 null，且团队对象含所属部门标识；不返回 `teams` 数组
- Coverage note: 本次新增/改写的断言；计划扩展现有测试类或新增同名方法，方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 旧查询不可用

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationBusinessIntegrationTest.java::teamMembersFromUserField
  - [ ] pandora_server/src/com/pandora/server/tests/UserControllerTest.java::userDetailSingleTeam
- Assertion scope: 计划断言：返回 404，不回退到用户字段、旧关系表或客户端缓存
- Coverage note: 本次新增/改写的断言；计划扩展现有测试类或新增同名方法，方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 归档团队成员不返回

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationBusinessIntegrationTest.java::teamMembersFromUserField
  - [ ] pandora_server/src/com/pandora/server/tests/UserControllerTest.java::userDetailSingleTeam
- Assertion scope: 计划断言：该用户不出现在团队成员查询与用户详情有效归属中；历史任务/审计仍保留
- Coverage note: 本次新增/改写的断言；计划扩展现有测试类或新增同名方法，方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 读取不授权写

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationBusinessIntegrationTest.java::teamMembersFromUserField
  - [ ] pandora_server/src/com/pandora/server/tests/UserControllerTest.java::userDetailSingleTeam
- Assertion scope: 计划断言：服务端仍按命令授权拒绝，读取事实不构成写入授权
- Coverage note: 本次新增/改写的断言；计划扩展现有测试类或新增同名方法，方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

### Requirement: 旧团队关系模型退役与审计迁移

#### Scenario: 导出旧行到审计

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/FeatTaskMigrationMysqlTest.java::legacyTeamTableExportedAndDropped
  - [ ] pandora_server/src/com/pandora/server/tests/TaskSchemaContractTest.java::legacyTablesAbsent
- Assertion scope: 计划断言：每行以 `business_audit_log` 记录保留用户、团队、旧 disabled 与时间，审计写入成功后才允许后续 DDL
- Coverage note: 本次新增/改写的断言；计划扩展现有测试类或新增同名方法，方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 多团队异常未裁决中止

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/FeatTaskMigrationMysqlTest.java::legacyTeamTableExportedAndDropped
  - [ ] pandora_server/src/com/pandora/server/tests/TaskSchemaContractTest.java::legacyTablesAbsent
- Assertion scope: 计划断言：迁移在任何团队列收紧或删表前失败，报告用户与旧行，不自动择一
- Coverage note: 本次新增/改写的断言；计划扩展现有测试类或新增同名方法，方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 裁决后迁移成功并删表

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/FeatTaskMigrationMysqlTest.java::legacyTeamTableExportedAndDropped
  - [ ] pandora_server/src/com/pandora/server/tests/TaskSchemaContractTest.java::legacyTablesAbsent
- Assertion scope: 计划断言：单值团队写入、旧表导出、旧表删除、旧代码引用移除在同一发布序列完成；目标 schema 无 `user_team`
- Coverage note: 本次新增/改写的断言；计划扩展现有测试类或新增同名方法，方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 迁移失败不开放

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/FeatTaskMigrationMysqlTest.java::legacyTeamTableExportedAndDropped
  - [ ] pandora_server/src/com/pandora/server/tests/TaskSchemaContractTest.java::legacyTablesAbsent
- Assertion scope: 计划断言：应用启动失败或健康检查拒绝开放，不进入“旧表仍可读/新字段半写”的半模型状态
- Coverage note: 本次新增/改写的断言；计划扩展现有测试类或新增同名方法，方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 旧代码路径不存在

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/FeatTaskMigrationMysqlTest.java::legacyTeamTableExportedAndDropped
  - [ ] pandora_server/src/com/pandora/server/tests/TaskSchemaContractTest.java::legacyTablesAbsent
- Assertion scope: 计划断言：不存在 `UserTeam`、`user_team`、`/api/users/{userId}/teams` 或旧 operation 的运行时引用
- Coverage note: 本次新增/改写的断言；计划扩展现有测试类或新增同名方法，方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 启动检查旧表存在失败

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/FeatTaskMigrationMysqlTest.java::legacyTeamTableExportedAndDropped
  - [ ] pandora_server/src/com/pandora/server/tests/TaskSchemaContractTest.java::legacyTablesAbsent
- Assertion scope: 计划断言：启动检查失败并给出明确 schema 错误，不提供降级读取或兼容开关
- Coverage note: 本次新增/改写的断言；计划扩展现有测试类或新增同名方法，方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

## standard--backend-data-model-common

### Requirement: 旧归属模型一次性退役与审计导出

#### Scenario: 预检未裁决不进入 Flyway

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/FeatTaskMigrationMysqlTest.java::legacyAffiliationExportDecisionAndDrop
  - [ ] pandora_server/src/com/pandora/server/tests/TaskSchemaContractTest.java::migrationAnomalyAborts
  - [ ] pandora_server/src/com/pandora/server/tests/AuditTrailMysqlTest.java::systemMigrationActorRendered
- Assertion scope: 计划断言：预检退出非零，部署脚本不执行 Flyway；补齐裁决并重跑通过后才允许迁移
- Coverage note: 本次新增/改写的断言；计划扩展现有测试类或新增同名方法，方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 系统迁移 actor 审计可读

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/FeatTaskMigrationMysqlTest.java::legacyAffiliationExportDecisionAndDrop
  - [ ] pandora_server/src/com/pandora/server/tests/TaskSchemaContractTest.java::migrationAnomalyAborts
  - [ ] pandora_server/src/com/pandora/server/tests/AuditTrailMysqlTest.java::systemMigrationActorRendered
- Assertion scope: 计划断言：DTO 返回 `actorUserId=0`、`actorName='数据迁移'`、`actorPosition='SYSTEM'`，审计 UI 显示该快照名称/职位且不按真实用户查询；0 只是系统迁移 actor，不是账户、不参与登录/权限/组织/任务，部门管理与职级权限不因此扩展
- Coverage note: 本次新增/改写的断言；计划扩展现有测试类或新增同名方法，方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 导出成功后才删表

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/FeatTaskMigrationMysqlTest.java::legacyAffiliationExportDecisionAndDrop
  - [ ] pandora_server/src/com/pandora/server/tests/TaskSchemaContractTest.java::migrationAnomalyAborts
  - [ ] pandora_server/src/com/pandora/server/tests/AuditTrailMysqlTest.java::systemMigrationActorRendered
- Assertion scope: 计划断言：才允许继续单值回填与删表；任一行导出失败则不进入 DDL
- Coverage note: 本次新增/改写的断言；计划扩展现有测试类或新增同名方法，方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 异常未裁决中止

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/FeatTaskMigrationMysqlTest.java::legacyAffiliationExportDecisionAndDrop
  - [ ] pandora_server/src/com/pandora/server/tests/TaskSchemaContractTest.java::migrationAnomalyAborts
  - [ ] pandora_server/src/com/pandora/server/tests/AuditTrailMysqlTest.java::systemMigrationActorRendered
- Assertion scope: 计划断言：迁移在收紧约束前失败，输出可定位清单，不自动择一、不静默降级
- Coverage note: 本次新增/改写的断言；计划扩展现有测试类或新增同名方法，方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 裁决应用后退役

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/FeatTaskMigrationMysqlTest.java::legacyAffiliationExportDecisionAndDrop
  - [ ] pandora_server/src/com/pandora/server/tests/TaskSchemaContractTest.java::migrationAnomalyAborts
  - [ ] pandora_server/src/com/pandora/server/tests/AuditTrailMysqlTest.java::systemMigrationActorRendered
- Assertion scope: 计划断言：单值字段写入、旧表导出、旧表删除、旧代码引用移除在同一发布序列完成
- Coverage note: 本次新增/改写的断言；计划扩展现有测试类或新增同名方法，方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 半模型不开放

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/FeatTaskMigrationMysqlTest.java::legacyAffiliationExportDecisionAndDrop
  - [ ] pandora_server/src/com/pandora/server/tests/TaskSchemaContractTest.java::migrationAnomalyAborts
  - [ ] pandora_server/src/com/pandora/server/tests/AuditTrailMysqlTest.java::systemMigrationActorRendered
- Assertion scope: 计划断言：应用启动检查失败，不提供旧表读取、双写补偿或兼容开关
- Coverage note: 本次新增/改写的断言；计划扩展现有测试类或新增同名方法，方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 空库先建立不可变迁移基线

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/FeatTaskMigrationMysqlTest.java::preflightBootstrapsEmptyDatabase
- Assertion scope: 计划断言：部署流程在不开放应用的情况下先重放既有不可变迁移至 V48，再运行预检与 V49 至 V52；空集合导出成功且无须虚构裁决或创始人任务，最终旧表不存在、新 schema 合法，才允许启动应用
- Coverage note: 计划在现有迁移测试类中新增该方法，验证部署前置与前向迁移；断言和映射待实现、确认。

#### Scenario: 中断后只向前恢复

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/FeatTaskMigrationMysqlTest.java::preflightResumesPartialSchemaForward
- Assertion scope: 计划断言：保持应用关闭，预检按持久化导出审计、裁决与 Flyway 阶段识别已完成步骤，校验剩余事实并幂等续跑未完成的前向步骤；不要求重建已删除旧表、不重复导出审计、不恢复旧代码或双读双写，全部目标校验通过后才开放
- Coverage note: 计划在现有迁移测试类中新增该方法，验证部署前置与前向迁移；断言和映射待实现、确认。
