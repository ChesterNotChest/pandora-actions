# Test Plan

本文件逐项映射当前规格场景。`[ ]` 表示实现与断言待确认；新增定位为计划方法，尚未实现。测试执行结果另行记录。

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
- Assertion scope: 计划断言：部门及下属团队一并被标记为归档，不再计入有效部门数与团队数；全部成员（含离职人员）归属与槽位清空，任务保留原部门与状态，管理员从归档区只读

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
- Assertion scope: 计划断言：执行逻辑删除/归档，部门与团队失效、成员与槽清空、任务及原关联保持不变，由部门删除派生归档，管理员只用独立只读查询访问；不物理删除任何记录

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
- Assertion scope: 计划断言：其任务仍存在且保留原状态、完成时间、创建人、历史负责人、关联与历史，不被删除或挂到其他部门；不改写任务或关联，不增加任务归档字段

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
- Assertion scope: 计划断言：部门只进入归档状态一次，团队和用户字段清理幂等，任务及关联不被归档改写；已归档任务历史负责人保持原值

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

## backend--notification

### Requirement: 通知事件与个人收件关系独立保存

#### Scenario: 同一事件投递多人

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskNotificationServiceTest.java::requestRecipientsUseSharedEventAndIndependentRelations
- Assertion scope: 计划断言：仅保存一个通知事件和三条不重复的收件关系；三人经各自请求读取同一事件及共享处理结果，各有独立已读时间，不向终端推送事件副本
- Coverage note: 计划方法，尚未实现；一个事件三条去重关系和三份独立读态，请求读取共享事件，无终端推送副本。

#### Scenario: 处理人信息留存

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::processingSnapshotRequiresCurrentRecipientEligibility
- Assertion scope: 计划断言：请求事件保存处理人的稳定标识、处理时显示名、处理时间及同意/驳回结果；只有通过资源查看、事件细筛及本人有效收件关系校验的收件人才能在详情查看这些信息，不依赖处理人后来是否改名
- Coverage note: 计划方法，尚未实现；处理快照不随处理人改名改变，当前无权用户不得读取处理快照。

### Requirement: 请求按处理权限投递而结果按任务相关性投递

#### Scenario: 部门老总与团队长共同收到请求

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::requestRecipientCurrentReviewer
  - [ ] pandora_server/src/com/pandora/server/tests/TaskNotificationServiceTest.java::resultRecipientsResponsibleAndAssignees
- Assertion scope: 计划断言：只有团队长（当前唯一审核人）建立请求收件关系；部门老总、同部门其他负责人、历史创建人及仅有查看权的关联人不因可见或更高层级收到请求

#### Scenario: 结果接收者去重

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::requestRecipientCurrentReviewer
  - [ ] pandora_server/src/com/pandora/server/tests/TaskNotificationServiceTest.java::resultRecipientsResponsibleAndAssignees
- Assertion scope: 计划断言：当前负责人仅有一条结果收件关系，仍可见的有效关联人可请求读取；失去查看权者不建立本次新增关系，其既有历史行保留但不提供列表条目、详情或未读资格

#### Scenario: 没有合法处理人

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::requestRecipientCurrentReviewer
  - [ ] pandora_server/src/com/pandora/server/tests/TaskNotificationServiceTest.java::resultRecipientsResponsibleAndAssignees
- Assertion scope: 计划断言：按当前任务负责人/创始人兜底继续解析，不自动通过、不新建审核轮次，也不为无权人员制造通知

#### Scenario: 创始人经部门锚点收到管理员任务的审核请求

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::requestRecipientCurrentReviewer
  - [ ] pandora_server/src/com/pandora/server/tests/TaskNotificationServiceTest.java::resultRecipientsResponsibleAndAssignees
- Assertion scope: 计划断言：创始人经任务所属部门组织锚点可查看该任务，并按“查看通过后的事件候选”建立审核请求关系；不新增多审核人

#### Scenario: 负责人顺延后请求改投新审核人

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::requestRecipientCurrentReviewer
  - [ ] pandora_server/src/com/pandora/server/tests/TaskNotificationServiceTest.java::resultRecipientsResponsibleAndAssignees
- Assertion scope: 计划断言：现有开放请求的当前收件资格切换到新审核人，旧审核人移出当前集合；不新增审核轮次、不自动处理、不改任务状态

#### Scenario: 历史创建人不是结果收件人

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::requestRecipientCurrentReviewer
  - [ ] pandora_server/src/com/pandora/server/tests/TaskNotificationServiceTest.java::resultRecipientsResponsibleAndAssignees
- Assertion scope: 计划断言：结果通知不投给该历史创建人；只有其按当前查看锚点重新成为有效关系时才可能因当前身份获得资格

#### Scenario: 自审结果包含本人且不生成请求

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::requestRecipientCurrentReviewer
  - [ ] pandora_server/src/com/pandora/server/tests/TaskNotificationServiceTest.java::resultRecipientsResponsibleAndAssignees
- Assertion scope: 计划断言：不生成待处理审核/验收请求；审核/验收结果集合仍包含当前负责人本人（即使其是实际操作者）和有效关联人，去重后各一条

### Requirement: 历史通知收件关系按当前权限刷新

#### Scenario: 调离团队后历史通知仍存在

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::historyDeliveryActiveRefresh
- Assertion scope: 计划断言：历史关系行与读态保留，当前事件细筛不通过而退出列表、未读与处理入口；不写资格字段或个人删除时间，不返回任务正文、名称、人员或目标入口

- Coverage note: 计划方法与本轮修正规则对应，尚未实现；实现时核对完整前置与断言。

#### Scenario: 新任负责人不补发历史

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::historyDeliveryActiveRefresh
- Assertion scope: 计划断言：除部门归档外，现有相关事件可按当前规则为其增补有效收件关系；旧审核人移出有效集合；不得新建事件、重置旧读态/个人删除或伪造处理结果；归档任务不补投

- Coverage note: 计划方法与本轮修正规则对应，尚未实现；实现时核对完整前置与断言。

#### Scenario: 目标已删除或不存在

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::historyDeliveryActiveRefresh
- Assertion scope: 计划断言：保留历史行与读态，当前请求的资源权限判断不通过即排除列表、total 与未读，详情与标读拒绝；不返回通知详情或本人读态，不以历史行或旧内容替代权限判断

- Coverage note: 计划方法与本轮修正规则对应，尚未实现；实现时核对完整前置与断言。

### Requirement: 查看型事件仅投递给相关且当前可见的人

#### Scenario: 多种身份重叠与跨资源同号

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::commentRecipientUnion
- Assertion scope: 计划断言：同一事件只投递一条关系，排除本次作者和失权/离职人员，参与者仅从匹配 targetType 与 targetId 的有效评论获取

#### Scenario: 只读目标产生评论通知

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::commentRecipientUnion
- Assertion scope: 计划断言：评论与查看型通知同事务保存，不要求原文可编辑，不改变原文、任务状态或 AI 报告；归档任务只读，不产生新评论通知

#### Scenario: 任务评论收件人按当前负责人与评论者

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::commentRecipientUnion
- Assertion scope: 计划断言：收件候选为当前负责人、有效关联人和历史有效评论作者（去重、排除本次作者），失效关联人不新增；三人均须通过当前查看/在职/个人删除过滤

#### Scenario: 日志评论只取作者与历史评论者

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::commentRecipientUnion
- Assertion scope: 计划断言：日志作者及仍满足查看/在职的历史评论者获得候选，失权者不新增；不把任务负责人规则套到日志

### Requirement: 自审通过产生即时审核通过结果

#### Scenario: 免审创建即时通过

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskAutomaticApprovalNotificationTest.java::selfReviewAtomicEvents
- Assertion scope: 计划断言：任务进入进行中，当前负责人与有效关联人中仍在职且可查看者各收到一条审核通过通知；不产生审核申请

#### Scenario: 免审实际编辑即时通过

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskAutomaticApprovalNotificationTest.java::selfReviewAtomicEvents
- Assertion scope: 计划断言：每次实际业务变更产生一条审核通过结果，按变更后当前负责人与有效关联人投递；不产生内容更新或审核申请事件

#### Scenario: 无变化保存不通知

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskAutomaticApprovalNotificationTest.java::selfReviewAtomicEvents
- Assertion scope: 计划断言：不新增审核通过、审核申请或内容更新通知

#### Scenario: 免审重新提交隔离旧轮次

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskAutomaticApprovalNotificationTest.java::selfReviewAtomicEvents
- Assertion scope: 计划断言：任务进入进行中并仅产生一次新的通过结果，旧请求不能再次处理，不制造等待人工处理的新请求

#### Scenario: 即时通过通知失败回滚

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskAutomaticApprovalNotificationTest.java::selfReviewAtomicEvents
- Assertion scope: 计划断言：创建、实际编辑或重新提交连同通知整体回滚，不保留已变更业务或半条结果

#### Scenario: 最高层本人验收即时完成

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskAutomaticApprovalNotificationTest.java::selfReviewAtomicEvents
- Assertion scope: 计划断言：同事务生成一条 `TASK_CLOSED` 自动结果，向当前负责人与有效关联人中可查看者投递，不生成 `TASK_CLOSE_REQUESTED`；旧开放请求失效，失败整体回滚

#### Scenario: 最高层实际编辑待审核任务即时通过

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskAutomaticApprovalNotificationTest.java::selfReviewAtomicEvents
- Assertion scope: 计划断言：原子发布一次 `TASK_REVIEW_APPROVED` 自动结果并失效旧请求；不是当前审核人时保持待审核

#### Scenario: 非负责人审核人不能编辑触发自审

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskAutomaticApprovalNotificationTest.java::nonOwnerReviewerCannotEdit
- Assertion scope: 计划断言：返回 `FORBIDDEN`，内容、状态、轮次和通知均不改变；只能通过审核动作接受或驳回，不以审核身份取得编辑权或触发自审

#### Scenario: 顺延不产生自审结果

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskAutomaticApprovalNotificationTest.java::selfReviewAtomicEvents
- Assertion scope: 计划断言：不产生审核通过/驳回/完成结果，不新建轮次，只刷新现有事件收件资格

### Requirement: 接收规则复用权威权限与关系事实

#### Scenario: 权限规则变化与候选完整性

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::candidateRulesReuseAuthoritativeFacts
- Assertion scope: 计划断言：新事件与刷新按当前判断投递，不被通知层复制的角色名单覆盖；历史事件保留读态，归档不补投

#### Scenario: 四类事件分别细筛且不扩大查看权

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskNotificationServiceTest.java::twoStageEventCandidateMatrix
- Assertion scope: 计划断言：先逐人执行对应资源的纯查看权限判断；通过者再按表中规则建立请求、结果、任务评论或日志评论收件集合，评论去重并排除本次作者，结果保留自审负责人本人；仅有查看权者不因可见收到全部事件，失权/离职候选不进入集合，历史创建人不凭历史身份成为任务结果候选，日志评论不套用任务负责人候选
- Coverage note: 计划方法，尚未实现；四类事件参数化覆盖审核人、负责人、关联人、评论者与旁观者；共享权限先于细筛，评论排除作者，结果保留自审本人。

### Requirement: 同一请求的处理结果对全部收件人共享

#### Scenario: 两名审核人并发提交

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::sameReviewerConcurrentResolutionOnce
- Assertion scope: 计划断言：只有当前唯一审核人的合法请求能提交，旧审核人按当前资格拒绝；同一审核人重复并发处理也至多成功一次，不重复结案或产生矛盾结果，失败请求不增加通知读取资格
- Coverage note: 计划方法，尚未实现；同一审核人并发相反决策仅一项提交，结果原子一致，冲突不增加通知资格。

#### Scenario: 从普通任务入口处理

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::taskEntryProcessingDoesNotBypassInboxEligibility
- Assertion scope: 计划断言：该轮请求保存真实处理人、时间及结果，按现行两步模式刷新相关事件收件关系；通知列表和详情仍需本人有效关系，不因任务处理资格产生单独读取旁路
- Coverage note: 计划方法，尚未实现；普通任务入口处理与关系修正按现行合同执行，处理能力不产生通知旁路，不补造历史处理事实。

### Requirement: 通知访问统一校验资源权限与本人有效收件关系

#### Scenario: 无关系即不显示

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::activeRecipientListDetailParity
  - [ ] pandora_server/src/com/pandora/server/tests/TaskNotificationInboxContractTest.java::inactiveHistoryNotInCurrentInbox
- Assertion scope: 计划断言：列表不含该通知；知道通知标识也不能读取其详情或标为已读，不以目标权限代替收件关系

#### Scenario: 稳定分页和默认顺序

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::activeRecipientListDetailParity
  - [ ] pandora_server/src/com/pandora/server/tests/TaskNotificationInboxContractTest.java::inactiveHistoryNotInCurrentInbox
- Assertion scope: 计划断言：按通知标识倒序稳定排列，分页 total 与列表使用相同的有效收件谓词，处理状态不改变默认排序

### Requirement: 每人已读独立且未读统计不排除已处理

#### Scenario: 甲处理但乙未读

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::unreadOnlyActiveUnread
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationApiMysqlTest.java::markReadIdempotentAndProcessedUnread
- Assertion scope: 计划断言：乙仍有未读计数；甲的处理不会替乙清除红点或写入已读时间

#### Scenario: 已处理但资格仍有效仍计未读

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::unreadOnlyActiveUnread
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationApiMysqlTest.java::markReadIdempotentAndProcessedUnread
- Assertion scope: 计划断言：该通知继续计入未读与 UNREAD 集合，不因处理状态自动失效或自动标读

#### Scenario: 详情成功后标已读

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::unreadOnlyActiveUnread
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationApiMysqlTest.java::markReadIdempotentAndProcessedUnread
- Assertion scope: 计划断言：仅本人首次已读时间写入，重复提交不再次减数；详情或写入失败时保留真实未读状态

#### Scenario: 已建立未读快照的并发标读

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::unreadOnlyActiveUnread
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationApiMysqlTest.java::markReadIdempotentAndProcessedUnread
- Assertion scope: 计划断言：两次返回同一个非空首次已读时间，后者未读数反映已提交读态；其他收件人的读态保持独立，不返回更新前快照中的空时间

### Requirement: 公共发布与业务变更原子且去重

#### Scenario: 通知写入失败

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::publishAtomicAndRefreshExistingEvent
  - [ ] pandora_server/src/com/pandora/server/tests/TaskNotificationServiceTest.java::sameEventIdempotentRecipientRefresh
- Assertion scope: 计划断言：整次事务回滚，任务、请求结案、结果事件和关系均不留下半成功记录

#### Scenario: 重试已存在事件

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::publishAtomicAndRefreshExistingEvent
  - [ ] pandora_server/src/com/pandora/server/tests/TaskNotificationServiceTest.java::sameEventIdempotentRecipientRefresh
- Assertion scope: 计划断言：返回原事件，按当前规则补齐新合格者的缺失关系，不再合格者退出当前可见集合但历史行不改；不重复关系、不重置读态/个人删除/处理结果、不改变原发生时间

### Requirement: 查看型通知沿用原子发布和当前目标权限

#### Scenario: 日志或评论不可用与失权

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::viewEventReplayRefresh
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationJournalMaskingMysqlTest.java::viewEventMaskingAndReplay
- Assertion scope: 计划断言：历史关系行与读态保留，当前资源权限或事件条件不通过而退出列表/详情入口；详情与标读按同一权限条件拒绝，不返回通知详情、读态或目标内容

- Coverage note: 计划方法与本轮修正规则对应，尚未实现；实现时核对完整前置与断言。

### Requirement: 通知组合筛选在分页前执行

#### Scenario: 未读与评论跨页组合

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationApiMysqlTest.java::filterBeforePagingWithActivePredicate
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::activeFilterTotalAndUnread
- Assertion scope: 计划断言：只返回本人当前有效、未读的评论，total/last 为该交集，重复时间仍按 id 倒序，无漏项或其他收件人内容

#### Scenario: 当前处理权被撤销

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationApiMysqlTest.java::filterBeforePagingWithActivePredicate
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::activeFilterTotalAndUnread
- Assertion scope: 计划断言：当前权限或事件细筛不通过的通知退出 ALL/UNREAD/PENDING 及未读计数；历史行与 readAt 保留，不写资格字段、不自动减少历史处理记录；若仅请求已处理但收件资格未变，仍保留当前可见关系与读态

### Requirement: 通知采用请求式权限与收件关系模型

#### Scenario: 没有有效收件关系不能请求读取

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationApiMysqlTest.java::requestRequiresCurrentRecipientRelation
- Assertion scope: 计划断言：既有通知接口的列表、total 和未读均排除该条，详情与标读拒绝；不因请求而建立或恢复关系，不返回脱敏详情或历史读态
- Coverage note: 计划方法，尚未实现；参数化覆盖无关系、个人删除；各集合和单项一致，请求前后关系行及读态不变。

#### Scenario: 资源失权时历史关系不提供回退

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationApiMysqlTest.java::resourceDenialHasNoMaskedDetailFallback
- Assertion scope: 计划断言：第一阶段即排除该用户，不以事件候选、旧收件行、通知快照或缓存恢复详情；列表、total、未读、详情和标读结果一致，查询不改写关系与读态
- Coverage note: 计划方法，尚未实现；任务与日志保留旧关系但撤销查看权；不返回成功脱敏详情、读态或快照内容，查询无副作用。

#### Scenario: 查看通过后仍须事件细筛

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationApiMysqlTest.java::visibleResourceStillRequiresEventCandidate
- Assertion scope: 计划断言：第二阶段排除该请求通知，历史关系不放行，列表、total、未读、详情和标读均不可见；同一人作为有效关联人仍可依结果或评论事件的各自候选规则读取对应通知
- Coverage note: 计划方法，尚未实现；保持资源可见和有效关联，撤销审核资格；请求通知不可见，结果和评论按各自候选仍可见。

#### Scenario: 归档后历史有效未读关系仍不进入查询集合

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationApiMysqlTest.java::archivedUnreadRelationsExcludedWithoutWrites
- Assertion scope: 计划断言：普通任务 getter 无法取得目标，以上列表与计数均排除该通知，详情和标读拒绝；不调用管理员归档 getter，不新增事件或刷新收件关系，原关系、`readAt`、个人删除及共享处理结果全部不变
- Coverage note: 计划方法，尚未实现；预置审核及评论有效未读关系后归档；验收 ALL/UNREAD/PENDING、total、未读数、详情和标读，比较数据库快照保证关系、读态与处理字段不变，不调用归档 getter。

### Requirement: 人事与任务变化刷新收件关系并保留读态

#### Scenario: 人事变化新增合格收件人

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::deliveryActiveIntersection
  - [ ] pandora_server/src/com/pandora/server/tests/TaskNotificationInboxContractTest.java::refreshInboxWithoutReset
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::journalPersonnelChangesRefreshRecipients
- Assertion scope: 计划断言：该任务相关既有通知按事件类型为其增补收件关系，已读与处理状态不被重置

#### Scenario: 任务变化刷新关联通知

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::deliveryActiveIntersection
  - [ ] pandora_server/src/com/pandora/server/tests/TaskNotificationInboxContractTest.java::refreshInboxWithoutReset
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::journalPersonnelChangesRefreshRecipients
- Assertion scope: 计划断言：相关通知的当前可见收件集合按当前事实和事件类型有增有减，新合格者补齐缺失关系，不再合格者在请求时排除；重复触发不产生重复关系

#### Scenario: 旧审核人移出有效集合

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::deliveryActiveIntersection
  - [ ] pandora_server/src/com/pandora/server/tests/TaskNotificationInboxContractTest.java::refreshInboxWithoutReset
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::journalPersonnelChangesRefreshRecipients
- Assertion scope: 计划断言：其当前请求事件细筛不通过，不再出现在列表、未读与处理入口；历史关系行、`readAt`、个人删除及处理结果不改写

#### Scenario: 负责人顺延切换现有请求收件资格

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::deliveryActiveIntersection
  - [ ] pandora_server/src/com/pandora/server/tests/TaskNotificationInboxContractTest.java::refreshInboxWithoutReset
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::journalPersonnelChangesRefreshRecipients
- Assertion scope: 计划断言：同一开放请求按当前查看和当前唯一审核人筛选，新审核人未个人删除时获有效关系，旧审核人退出；不新建审核轮次、不改状态、不因新审核人同时是关联人而自动处理

#### Scenario: 通知交集条件逐项生效

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::deliveryActiveIntersection
  - [ ] pandora_server/src/com/pandora/server/tests/TaskNotificationInboxContractTest.java::refreshInboxWithoutReset
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::journalPersonnelChangesRefreshRecipients
- Assertion scope: 计划断言：该用户不进入当前可见集合；只有查看、事件候选、在职和本人存在且未删除的关系同时满足才可请求读取，不写入派生资格状态

#### Scenario: 个人删除不被刷新复活

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::deliveryActiveIntersection
  - [ ] pandora_server/src/com/pandora/server/tests/TaskNotificationInboxContractTest.java::refreshInboxWithoutReset
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::journalPersonnelChangesRefreshRecipients
- Assertion scope: 计划断言：`deletedAt` 保留，不因重新具备资格而恢复可见；其他收件人不受影响

#### Scenario: 幂等重放

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::deliveryActiveIntersection
  - [ ] pandora_server/src/com/pandora/server/tests/TaskNotificationInboxContractTest.java::refreshInboxWithoutReset
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::journalPersonnelChangesRefreshRecipients
- Assertion scope: 计划断言：每个通知与用户至多一条关系，当前可见集合按同一权限与事件规则幂等收敛，不改变已读时间、个人删除或结案结果

#### Scenario: 归档免补投

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::deliveryActiveIntersection
  - [ ] pandora_server/src/com/pandora/server/tests/TaskNotificationInboxContractTest.java::refreshInboxWithoutReset
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::journalPersonnelChangesRefreshRecipients
- Assertion scope: 计划断言：归档不触发新通知或历史补投，不触发普通负责人顺延；所有人读取既有通知均沿用资源查看与事件候选判断，不额外返回归档通知脱敏详情

#### Scenario: 日志作者和评论者人事变化刷新收件关系

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::deliveryActiveIntersection
  - [ ] pandora_server/src/com/pandora/server/tests/TaskNotificationInboxContractTest.java::refreshInboxWithoutReset
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::journalPersonnelChangesRefreshRecipients
- Assertion scope: 计划断言：按日志当前查看、事件候选、在职与未个人删除重算收件关系，有增有减且保留读态、个人删除与共享处理历史；不新增事件或轮次，不修改同号任务，不对日志执行任务负责人顺延或部门锚点授权

### Requirement: 归档不触发通知且访问沿用现有权限

#### Scenario: 归档后不产生新通知

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::archiveNoRefreshAndNoBackfill
  - [ ] pandora_server/src/com/pandora/server/tests/TaskNotificationInboxContractTest.java::archiveInboxReadOnly
- Assertion scope: 计划断言：不调用该任务的通知刷新，不新建事件、轮次或收件投递，不伪造结案；原通知、收件关系与读态保持不变；读取走普通资源查看，不借用归档 getter 放行

- Coverage note: 计划方法与本轮修正规则对应，尚未实现；实现时核对完整前置与断言。

#### Scenario: 归档通知不增加权限例外

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::archiveNoRefreshAndNoBackfill
  - [ ] pandora_server/src/com/pandora/server/tests/TaskNotificationInboxContractTest.java::archiveInboxReadOnly
- Assertion scope: 计划断言：均按当前资源查看权限与事件候选范围判断；不满足则拒绝，既有关系和读态保留但不额外返回中性详情或本人读态

- Coverage note: 计划方法与本轮修正规则对应，尚未实现；实现时核对完整前置与断言。

### Requirement: 当前有效收件集合与单项访问一致

#### Scenario: 集合与单项一致

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::listDetailDeliveryActiveParity
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::readNotificationWithoutReviewEligibility
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationApiMysqlTest.java::readProcessAuthorizationSeparation
- Assertion scope: 计划断言：只有当前有效关系同时出现在列表并允许读取详情；集合 total、详情与标读资格一致，未读额外按 `readAt` 统计；处理入口另按开放轮次与当前审核资格判断

#### Scenario: 旧收件关系不放行

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::listDetailDeliveryActiveParity
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::readNotificationWithoutReviewEligibility
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationApiMysqlTest.java::readProcessAuthorizationSeparation
- Assertion scope: 计划断言：详情、标读和处理入口按现有权限拒绝，不凭历史行恢复当前资格，也不另提供脱敏详情

#### Scenario: 个人删除不复活且单项仍拒

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::listDetailDeliveryActiveParity
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::readNotificationWithoutReviewEligibility
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationApiMysqlTest.java::readProcessAuthorizationSeparation
- Assertion scope: 计划断言：列表与详情均不恢复，`deletedAt` 保持；其他有效收件人与共享处理结果不变

#### Scenario: 任务和日志同号不混用

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::listDetailDeliveryActiveParity
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::readNotificationWithoutReviewEligibility
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationApiMysqlTest.java::readProcessAuthorizationSeparation
- Assertion scope: 计划断言：以 targetType + targetId + 本人关系匹配，另一类不因同号或旧缓存放行

#### Scenario: 结果与日志通知读取不要求审核资格

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::listDetailDeliveryActiveParity
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::readNotificationWithoutReviewEligibility
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationApiMysqlTest.java::readProcessAuthorizationSeparation
- Assertion scope: 计划断言：允许列表、详情与标读，未读只按本人 `readAt` 计算；不得仅因无审核资格拒绝读取，也不得因此获得处理开放请求的资格

## backend--role-permission

### Requirement: 放行准则的语义

#### Scenario: 拦截准则

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/PermissionEvaluatorTest.java::hieSlfSemantics
- Assertion scope: 计划断言：该操作一律被拒绝，不因该用户与资源的关系而放行

#### Scenario: 资源本身关联人准则

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/PermissionEvaluatorTest.java::hieSlfSemantics
- Assertion scope: 计划断言：只比较该表规定的资源本身关联人；任务比较当前负责人而非历史创建人，部门与团队比较负责人，组织树只提供当前有效负责人事实

### Requirement: 权限矩阵决定放行结果

#### Scenario: 权限配置保留权威矩阵

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/PermissionMatrixSeedTest.java::taskMatrixAndResponsibleEdit
  - [ ] pandora_server/src/com/pandora/server/tests/PermissionEvaluatorTest.java::taskEditResponsibleOnly
- Assertion scope: 计划断言：放行准则与下表一致（完全放行 = `mng`，自己或下级 = `hie`，自己 = `slf`，创建者 = `crt`，拦截 = `stp`）

#### Scenario: 员工修改他人创建的任务

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/PermissionMatrixSeedTest.java::taskMatrixAndResponsibleEdit
  - [ ] pandora_server/src/com/pandora/server/tests/PermissionEvaluatorTest.java::taskEditResponsibleOnly
- Assertion scope: 计划断言：系统拦截该操作；关联事实、更高职位、历史创建人或部门组织锚点本身都不授予编辑权

#### Scenario: 管理端可增改部门

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/PermissionMatrixSeedTest.java::taskMatrixAndResponsibleEdit
  - [ ] pandora_server/src/com/pandora/server/tests/PermissionEvaluatorTest.java::taskEditResponsibleOnly
- Assertion scope: 计划断言：系统放行；归档部门只读，不因完全放行准则获得编辑权

#### Scenario: 员工不能增改团队

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/PermissionMatrixSeedTest.java::taskMatrixAndResponsibleEdit
  - [ ] pandora_server/src/com/pandora/server/tests/PermissionEvaluatorTest.java::taskEditResponsibleOnly
- Assertion scope: 计划断言：系统按团队增改的拦截配置拒绝该操作

### Requirement: hier 由组织树锚点向上命中

#### Scenario: 职位较低且不在同一团队

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationSubordinateSqliteTest.java::anchorHierMatrix
  - [ ] pandora_server/src/com/pandora/server/tests/PermissionEvaluatorTest.java::rootPeerAndDepartmentAnchor
- Assertion scope: 计划断言：该员工仍是下级；其他部门的员工不是下级

#### Scenario: 团队长只管理本人团队员工

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationSubordinateSqliteTest.java::anchorHierMatrix
  - [ ] pandora_server/src/com/pandora/server/tests/PermissionEvaluatorTest.java::rootPeerAndDepartmentAnchor
- Assertion scope: 计划断言：只有本人负责团队内具有有效成员关系的员工算下级；同部门或单纯职位较低不构成授权

#### Scenario: 多组织与失效关系

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationSubordinateSqliteTest.java::anchorHierMatrix
  - [ ] pandora_server/src/com/pandora/server/tests/PermissionEvaluatorTest.java::rootPeerAndDepartmentAnchor
- Assertion scope: 计划断言：下级只按当前有效结构树判定，不保留曾隶属的多个组织，也不因曾经可见保留资格

#### Scenario: 同级不算下级

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationSubordinateSqliteTest.java::anchorHierMatrix
  - [ ] pandora_server/src/com/pandora/server/tests/PermissionEvaluatorTest.java::rootPeerAndDepartmentAnchor
- Assertion scope: 计划断言：二者同级，不互为下级；同等层级之间不能仅凭职位数值产生 hier 路径

#### Scenario: 人员锚点自身及上级命中

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationSubordinateSqliteTest.java::anchorHierMatrix
  - [ ] pandora_server/src/com/pandora/server/tests/PermissionEvaluatorTest.java::rootPeerAndDepartmentAnchor
- Assertion scope: 计划断言：命中该员工本人及其实际有效结构树祖先；是否经过团队、部门节点由其真实归属决定，不为候选池或部门直属成员虚构团队路径，不命中无关分支

#### Scenario: 部门直属成员的上级集合

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationSubordinateSqliteTest.java::anchorHierMatrix
  - [ ] pandora_server/src/com/pandora/server/tests/PermissionEvaluatorTest.java::rootPeerAndDepartmentAnchor
- Assertion scope: 计划断言：上级集合仅包含 D 的有效部门负责人及创始人、管理员；D 下各团队负责人、其他部门负责人和普通同事均不在该集合

#### Scenario: 候选池成员的上级集合

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationSubordinateSqliteTest.java::anchorHierMatrix
  - [ ] pandora_server/src/com/pandora/server/tests/PermissionEvaluatorTest.java::rootPeerAndDepartmentAnchor
- Assertion scope: 计划断言：该人员具有顶层直属成员锚点，上级集合仅包含创始人和管理员；任何部门负责人、团队负责人均不在该集合；本人仍可按人员锚点自身命中，离职人员不得以空归属取得该路径

#### Scenario: 团队成员上级集合与部门定位等价

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationSubordinateSqliteTest.java::anchorHierMatrix
  - [ ] pandora_server/src/com/pandora/server/tests/PermissionEvaluatorTest.java::rootPeerAndDepartmentAnchor
- Assertion scope: 计划断言：上级集合仅包含 T 的有效团队负责人、D 的有效部门负责人及创始人、管理员；按 T 所属部门或员工所属部门定位得到完全相同的集合；其他团队负责人和无关分支不命中

#### Scenario: 组织锚点命中负责人与上级

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationSubordinateSqliteTest.java::anchorHierMatrix
  - [ ] pandora_server/src/com/pandora/server/tests/PermissionEvaluatorTest.java::rootPeerAndDepartmentAnchor
- Assertion scope: 计划断言：D 锚点命中 D 的当前有效负责人、创始人与管理员；T 锚点命中 T 的当前有效负责人及其上方的 D 负责人、创始人与管理员；均不命中普通成员或无关分支负责人

#### Scenario: 根同级人员锚点不互为上级

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationSubordinateSqliteTest.java::anchorHierMatrix
  - [ ] pandora_server/src/com/pandora/server/tests/PermissionEvaluatorTest.java::rootPeerAndDepartmentAnchor
- Assertion scope: 计划断言：创始人路径不命中同级管理员，管理员路径也不命中同级创始人；以部门节点为锚点时二人都命中

#### Scenario: 负责人槽位位置不改变路径

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationSubordinateSqliteTest.java::anchorHierMatrix
  - [ ] pandora_server/src/com/pandora/server/tests/PermissionEvaluatorTest.java::rootPeerAndDepartmentAnchor
- Assertion scope: 计划断言：hier 仍按该槽位事实与用户实际归属判定，不因 UI 位置、目录可见性或缓存改变路径

#### Scenario: 权限组与职位枚举不产生路径

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationSubordinateSqliteTest.java::anchorHierMatrix
  - [ ] pandora_server/src/com/pandora/server/tests/PermissionEvaluatorTest.java::rootPeerAndDepartmentAnchor
- Assertion scope: 计划断言：不因职位数值、权限组名称或部门目录可见性取得 hier；不新增第二棵权限树或缓存授权图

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

### Requirement: 任务审核资格独立核验当前审核人

#### Scenario: 队长审核员工任务

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskReviewTest.java::globalPermissionCannotReview
- Assertion scope: 计划断言：可按下级资格审核；同部门其他团队或其他部门员工的任务拒绝审核

#### Scenario: 部门老总只审核本部门下级任务

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskReviewTest.java::globalPermissionCannotReview
- Assertion scope: 计划断言：当前负责人须归属本人负责的有效部门；其他部门负责人被拒绝，实际审核仍复核任务状态

#### Scenario: 关联上级但操作者同级

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskReviewTest.java::globalPermissionCannotReview
- Assertion scope: 计划断言：因其不是当前审核人而拒绝审核，关联事实不改变结论

#### Scenario: 管理员审核创始人任务

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskReviewTest.java::globalPermissionCannotReview
- Assertion scope: 计划断言：因审核人解析不允许而拒绝，不以完全放行的一般编辑配置绕过资格

#### Scenario: 旧审核人不是当前审核人

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskReviewTest.java::globalPermissionCannotReview
- Assertion scope: 计划断言：按当前审核人拒绝，任务状态与旧处理记录不变，不因历史收件关系放行

#### Scenario: 多重身份当前审核人可审核

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskReviewTest.java::globalPermissionCannotReview
- Assertion scope: 计划断言：按当前审核人身份允许审核，不因关联人/历史创建人/根身份条款否决；仍须通过任务查看和状态校验

### Requirement: 权限判断接口只读且单资源与集合同源

#### Scenario: 单资源与集合一致

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/PermissionEvaluatorTest.java::singleSetParity
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationAccessEndToEndMysqlTest.java::readOnlyNoRepair
- Assertion scope: 计划断言：使用同一有效负责人/关联人人员锚点与部门组织锚点并集，单资源为 true 当且仅当该任务属于集合，分页 total 不因调用方向不同而改变

#### Scenario: 纯判断不写数据

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/PermissionEvaluatorTest.java::singleSetParity
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationAccessEndToEndMysqlTest.java::readOnlyNoRepair
- Assertion scope: 计划断言：任务、负责人、关联、通知、用户、部门与团队数据均不变，不产生顺延、收件关系或审计副作用；非法负责人只安全拒绝/明确报错

#### Scenario: 两类锚点调用同一 hier 原语

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/PermissionEvaluatorTest.java::singleSetParity
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationAccessEndToEndMysqlTest.java::readOnlyNoRepair
- Assertion scope: 计划断言：两者命中同一组织结构树原语；不出现 task 专属“创始人/老总直接允许”分支，也不以部门目录查看权冒充任务 hier

#### Scenario: 脏数据读取不修复

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/PermissionEvaluatorTest.java::singleSetParity
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationAccessEndToEndMysqlTest.java::readOnlyNoRepair
- Assertion scope: 计划断言：返回安全拒绝或明确异常，不自动写负责人、部门、槽位、关系或通知；修复必须走显式组织事实修正/迁移

#### Scenario: 已完成失效负责人不阻断有效锚点

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskPermissionTest.java::completedHistoricalResponsibleUsesCurrentVisibility
- Assertion scope: 计划断言：已完成负责人历史事实不被判脏数据，按既有锚点并集计算查看；失效负责人及其新上级不由该人员锚点获权；读取不改负责人

- Coverage note: 计划方法与本轮修正规则对应，尚未实现；实现时核对完整前置与断言。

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

## backend--tag-target

### Requirement: 标记写入遵循目标的完整编辑资格

#### Scenario: 查看不等于标记资格

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TagServiceTest.java::taskTagEditingUsesResponsibleAndReviewer
  - [ ] pandora_server/src/com/pandora/server/tests/TaskEditReviewMysqlTest.java::tagChangeCurrentReviewerReevaluation
- Assertion scope: 计划断言：不改变关系；权限不足返回 `FORBIDDEN`，业务状态或窗口不允许返回 `STATE_CONFLICT`

#### Scenario: 待关闭任务不可修改标签

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TagServiceTest.java::taskTagEditingUsesResponsibleAndReviewer
  - [ ] pandora_server/src/com/pandora/server/tests/TaskEditReviewMysqlTest.java::tagChangeCurrentReviewerReevaluation
- Assertion scope: 计划断言：返回 `STATE_CONFLICT`，标签关系、任务内容、关联人与状态均不变

#### Scenario: 日志正文与标签使用相同修改窗口

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TagServiceTest.java::taskTagEditingUsesResponsibleAndReviewer
  - [ ] pandora_server/src/com/pandora/server/tests/TaskEditReviewMysqlTest.java::tagChangeCurrentReviewerReevaluation
- Assertion scope: 计划断言：可添加或移除标签；仅有查看权限时只能阅读标签；越过窗口后与正文一起变为只读

#### Scenario: 当天日志正文与标签使用同一编辑状态

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TagServiceTest.java::taskTagEditingUsesResponsibleAndReviewer
  - [ ] pandora_server/src/com/pandora/server/tests/TaskEditReviewMysqlTest.java::tagChangeCurrentReviewerReevaluation
- Assertion scope: 计划断言：标签资格返回 false，写接口返回 `FORBIDDEN`，但用户仍可读取已有标签

#### Scenario: 刚补写的日志在窗口内仍可加标签

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TagServiceTest.java::taskTagEditingUsesResponsibleAndReviewer
  - [ ] pandora_server/src/com/pandora/server/tests/TaskEditReviewMysqlTest.java::tagChangeCurrentReviewerReevaluation
- Assertion scope: 计划断言：资格接口按创建时刻返回 true，写接口允许写入；越过窗口后两者一起失效，关系保持不变

#### Scenario: 跨业务日仍在创建窗口内可写

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TagServiceTest.java::taskTagEditingUsesResponsibleAndReviewer
  - [ ] pandora_server/src/com/pandora/server/tests/TaskEditReviewMysqlTest.java::tagChangeCurrentReviewerReevaluation
- Assertion scope: 计划断言：标签写入按创建时刻复核仍被允许，标记关系正常写入；超过 24 小时后按窗口拒绝，已有标签与正文不变

#### Scenario: 创建任务时随请求建立首次关系

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TagServiceTest.java::taskTagEditingUsesResponsibleAndReviewer
  - [ ] pandora_server/src/com/pandora/server/tests/TaskEditReviewMysqlTest.java::tagChangeCurrentReviewerReevaluation
- Assertion scope: 计划断言：任务与有序标记关系在同一事务内建立，不需要任务先取得 id 再调用普通标记接口；所选标签不扩大创建权限

#### Scenario: 任务标签实际变化触发重判

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TagServiceTest.java::taskTagEditingUsesResponsibleAndReviewer
  - [ ] pandora_server/src/com/pandora/server/tests/TaskEditReviewMysqlTest.java::tagChangeCurrentReviewerReevaluation
- Assertion scope: 计划断言：标签关系写入成功，任务即时通过并产生审核通过结果；操作者不是当前审核人时按编辑重判进入待审核，原文、关联人与 AI 报告不变

#### Scenario: 任务标签原样重放不触发重判

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TagServiceTest.java::taskTagEditingUsesResponsibleAndReviewer
  - [ ] pandora_server/src/com/pandora/server/tests/TaskEditReviewMysqlTest.java::tagChangeCurrentReviewerReevaluation
- Assertion scope: 计划断言：按幂等成功处理，不触发任务重新判定，任务状态保持不变

#### Scenario: 日志标签不触发任务状态

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TagServiceTest.java::taskTagEditingUsesResponsibleAndReviewer
  - [ ] pandora_server/src/com/pandora/server/tests/TaskEditReviewMysqlTest.java::tagChangeCurrentReviewerReevaluation
- Assertion scope: 计划断言：只改变日志—标签关系，不改变任何任务状态，也不触发任务审核

#### Scenario: 标签重判按锁内当前状态判定

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TagServiceTest.java::taskTagEditingUsesResponsibleAndReviewer
  - [ ] pandora_server/src/com/pandora/server/tests/TaskEditReviewMysqlTest.java::tagChangeCurrentReviewerReevaluation
- Assertion scope: 计划断言：按锁内当前状态判定：任务已不可编辑则返回 `STATE_CONFLICT`；任务仍为进行中则按当前任务负责人和实际操作者是否为当前审核人重判；不再按创建者职位或历史身份判定

#### Scenario: 标签重判条件更新失败整体回滚

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TagServiceTest.java::taskTagEditingUsesResponsibleAndReviewer
  - [ ] pandora_server/src/com/pandora/server/tests/TaskEditReviewMysqlTest.java::tagChangeCurrentReviewerReevaluation
- Assertion scope: 计划断言：整次标签写入返回 `STATE_CONFLICT`，标签关系与同事务成功审计回滚，不留下半写；失败审计仍按 `backend--admin-audit-log` 的独立事务合同追加

## backend--task

### Requirement: 任务独立删除字段与接口完整退役

#### Scenario: 新迁移直接移除任务删除列

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskSchemaContractTest.java::taskDisabledColumnIsRetired
- Assertion scope: 计划断言：`task.disabled` 不存在，任务主键、状态、完成时间、负责人及关系保留；不新增替代删除字段，也不改写已执行迁移
- Coverage note: 计划方法，尚未实现；覆盖任务独立删除列及调用链完整退役。

#### Scenario: 任务实体与仓储无删除标记依赖

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskRepositoryQueryContractTest.java::taskQueriesHaveNoDisabledPredicate
- Assertion scope: 计划断言：不存在任务 `disabled` 字段、`disable()`/`isDisabled()`、任务表删除标记谓词或 `findByIdAndDisabledFalse*` 方法；已完成任务按当前权限和状态筛选读取
- Coverage note: 计划方法，尚未实现；覆盖任务独立删除列及调用链完整退役。

#### Scenario: 独立删除接口与客户端同时移除

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskOpenApiContractTest.java::taskDeleteOperationIsAbsent
- Assertion scope: 计划断言：不注册任务 DELETE 操作，不存在 TaskService.disable 或客户端独立删除方法；旧请求不能执行成功或转接验收，任务与关联保持不变
- Coverage note: 计划方法，尚未实现；覆盖任务独立删除列及调用链完整退役。

#### Scenario: 完成不执行删除级联

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskCloseContractTest.java::completionPreservesAssociationsAndOrder
- Assertion scope: 计划断言：任务删除专用的 `disableTaskRelationsForTask` 调用链及 `TASK_DISABLE` 发布路径已移除，不设置 `task_user.disabled` 或清空 `display_order`；负责人固定、任务和关联保留，其他业务的关联失效按原合同保留
- Coverage note: 计划方法，尚未实现；覆盖任务独立删除列及调用链完整退役。

#### Scenario: 测试及种子不恢复旧删除能力

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskSchemaContractTest.java::currentFixturesDoNotRestoreTaskDisabled
- Assertion scope: 计划断言：当前任务模型不定义或读取 `task.disabled`，不保留“已完成后删除成功、关联失效或任务消失”的成功断言；已完成不可编辑及任务完成保留关系的测试按本轮合同设计
- Coverage note: 计划方法，尚未实现；覆盖任务独立删除列及调用链完整退役。

### Requirement: 显式个人排序先于分页

#### Scenario: 跨页置顶与过滤

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::completedTasksRemainInStateFilteredQueries
- Assertion scope: 计划断言：符合全部筛选的置顶任务出现在未置顶任务之前，组内原四键稳定；不符合筛选或失权或不满足状态条件的任务不返回，total与分页不重不漏
- Coverage note: 计划方法，尚未实现；核对完成不构成独立删除及共用访问资格。

#### Scenario: 其他视图不变

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::completedTasksRemainInStateFilteredQueries
- Assertion scope: 计划断言：原四键与原授权集合不受A置顶影响，不伪造其他用户置顶状态；个人十大任务的顺序不变
- Coverage note: 计划方法，尚未实现；核对完成不构成独立删除及共用访问资格。

### Requirement: 任务集合按目标人员有效关联过滤

#### Scenario: 上级查看目标人员的月任务

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::completedTasksRemainInStateFilteredQueries
- Assertion scope: 计划断言：只返回员工A有效关联且查看者本来可见的任务，分页与 total 同源，状态、时间与排序口径不变
- Coverage note: 计划方法，尚未实现；核对完成不构成独立删除及共用访问资格。

#### Scenario: 未关联的任务不混入

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::completedTasksRemainInStateFilteredQueries
- Assertion scope: 计划断言：只返回后者，不因目标人员是创建人而纳入前者
- Coverage note: 计划方法，尚未实现；核对完成不构成独立删除及共用访问资格。

#### Scenario: 目标人员无任务

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::completedTasksRemainInStateFilteredQueries
- Assertion scope: 计划断言：返回成功的空分页与 `total=0`，不返回他人任务补齐
- Coverage note: 计划方法，尚未实现；核对完成不构成独立删除及共用访问资格。

#### Scenario: 参数冲突

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::completedTasksRemainInStateFilteredQueries
- Assertion scope: 计划断言：返回 `VALIDATION_FAILED`，不读取任务集合
- Coverage note: 计划方法，尚未实现；核对完成不构成独立删除及共用访问资格。

#### Scenario: 旧调用不变

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::completedTasksRemainInStateFilteredQueries
- Assertion scope: 计划断言：既有 `associatedOnly`、权限范围、状态、日期、排序和分页行为保持不变
- Coverage note: 计划方法，尚未实现；核对完成不构成独立删除及共用访问资格。

### Requirement: 任务筛选、total 与分页使用同一集合

#### Scenario: 状态、关键词与日期同时 AND

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::completedTasksRemainInStateFilteredQueries
- Assertion scope: 计划断言：只有同时满足查看范围、状态边界、关键词与日期交集的任务进入集合
- Coverage note: 计划方法，尚未实现；核对完成不构成独立删除及共用访问资格。

#### Scenario: total 与分页同一集合

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::completedTasksRemainInStateFilteredQueries
- Assertion scope: 计划断言：各页来自同一过滤后集合，`total` 是该集合总数，跨页不重不漏
- Coverage note: 计划方法，尚未实现；核对完成不构成独立删除及共用访问资格。

### Requirement: 完成率分子仅统计已关闭任务

#### Scenario: 审核驳回不增加完成任务数

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::completedTasksRemainInStateFilteredQueries
- Assertion scope: 计划断言：该任务状态为已驳回，不增加完成率分子
- Coverage note: 计划方法，尚未实现；核对完成不构成独立删除及共用访问资格。

#### Scenario: 完成率排除未进入执行的任务

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::completedTasksRemainInStateFilteredQueries
- Assertion scope: 计划断言：分母为零并显示暂无可统计任务，不将这些任务算作未完成
- Coverage note: 计划方法，尚未实现；核对完成不构成独立删除及共用访问资格。

#### Scenario: 完成率按截止月份归属

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::completedTasksRemainInStateFilteredQueries
- Assertion scope: 计划断言：该任务计入本月分母，并按当前状态决定是否计入分子
- Coverage note: 计划方法，尚未实现；核对完成不构成独立删除及共用访问资格。

#### Scenario: 不传月份取配置业务时区当前年月

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::completedTasksRemainInStateFilteredQueries
- Assertion scope: 计划断言：统计月为配置业务时区的当前年月，统计范围仍是全公司
- Coverage note: 计划方法，尚未实现；核对完成不构成独立删除及共用访问资格。

#### Scenario: 公司完成率跨创建者且不按可见范围收窄

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::completedTasksRemainInStateFilteredQueries
- Assertion scope: 计划断言：公司完成率仍统计全部按本段状态口径纳入的任务，不按调用者可见范围、创建者或关联人收窄
- Coverage note: 计划方法，尚未实现；核对完成不构成独立删除及共用访问资格。

#### Scenario: 历史月份仍是公司范围

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::completedTasksRemainInStateFilteredQueries
- Assertion scope: 计划断言：返回该配置业务时区自然月的全公司聚合，不因月份或调用者改变范围
- Coverage note: 计划方法，尚未实现；核对完成不构成独立删除及共用访问资格。

#### Scenario: 公司聚合与个人 AI 任务统计相互独立

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::completedTasksRemainInStateFilteredQueries
- Assertion scope: 计划断言：公司接口统计全公司，个人 AI 页只统计本人有效关联且可查看任务；两者不互相替代，也不新增个人接口
- Coverage note: 计划方法，尚未实现；核对完成不构成独立删除及共用访问资格。

#### Scenario: 非法月份被拒

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::completedTasksRemainInStateFilteredQueries
- Assertion scope: 计划断言：返回 `VALIDATION_FAILED` 并指明 `month`，不返回统计结果
- Coverage note: 计划方法，尚未实现；核对完成不构成独立删除及共用访问资格。

### Requirement: 任务以总体为单位持久化

#### Scenario: 一条任务的完整记录

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskSchemaContractTest.java::taskOwnershipColumnsAndResponsibleDefaults
  - [ ] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::createWritesFixedDepartmentAndResponsible
- Assertion scope: 计划断言：其名称、创建者、所属部门、当前负责人、开始时间、结束时间、全天标记与状态均被记录，当前负责人等于创建者

#### Scenario: 完成时间

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskSchemaContractTest.java::taskOwnershipColumnsAndResponsibleDefaults
  - [ ] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::createWritesFixedDepartmentAndResponsible
- Assertion scope: 计划断言：其完成时间被记录为该任务从进行中转为已完成的时刻，驳回只恢复进行中且不记录完成时间

### Requirement: 任务负责人申请验收进行中的任务

#### Scenario: 申请后审核通过

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskCloseContractTest.java::responsibleApplyAcceptance
  - [ ] pandora_server/src/com/pandora/server/tests/TaskClosedLifecycleSqliteTest.java::successorCanApplyAndClose
- Assertion scope: 计划断言：状态按 IN_PROGRESS → TO_BE_CLOSED → CLOSED 流转，只有通过时记录完成时间，任务与关联仍保留

#### Scenario: 申请后审核驳回

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskCloseContractTest.java::responsibleApplyAcceptance
  - [ ] pandora_server/src/com/pandora/server/tests/TaskClosedLifecycleSqliteTest.java::successorCanApplyAndClose
- Assertion scope: 计划断言：状态恢复 IN_PROGRESS，完成时间为空，内容与关联不变，可再次申请验收

#### Scenario: 禁止越权或重复申请

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskCloseContractTest.java::responsibleApplyAcceptance
  - [ ] pandora_server/src/com/pandora/server/tests/TaskClosedLifecycleSqliteTest.java::successorCanApplyAndClose
- Assertion scope: 计划断言：越权返回 FORBIDDEN，状态不适用返回 STATE_CONFLICT，不写入数据；当前审核人就是负责人时按自审规则处理

#### Scenario: 最高层创建者免审完成

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskCloseContractTest.java::responsibleApplyAcceptance
  - [ ] pandora_server/src/com/pandora/server/tests/TaskClosedLifecycleSqliteTest.java::successorCanApplyAndClose
- Assertion scope: 计划断言：直接 CLOSED、记录完成时间并发送自动完成结果；否则进入待验收；重复操作返回 STATE_CONFLICT，无权操作仍返回 FORBIDDEN

#### Scenario: 顺延后的负责人可申请验收

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskCloseContractTest.java::responsibleApplyAcceptance
  - [ ] pandora_server/src/com/pandora/server/tests/TaskClosedLifecycleSqliteTest.java::successorCanApplyAndClose
- Assertion scope: 计划断言：新负责人按当前审核人规则进入待验收或自审完成，旧创建人不能以一个已失效的历史身份抢先或重复申请

### Requirement: 任务查询先过滤后排序

#### Scenario: 过滤后再排序

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskPermissionPersonScopeTest.java::viewAnchorAndArchiveFilter
  - [ ] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::taskListMineAndArchiveBoundary
- Assertion scope: 计划断言：先得到该集合再排序，待审核、已驳回及归档任务不因排序需要被纳入该集合

#### Scenario: 日历范围只返回相交任务

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskPermissionPersonScopeTest.java::viewAnchorAndArchiveFilter
  - [ ] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::taskListMineAndArchiveBoundary
- Assertion scope: 计划断言：返回与该区间有任意时间交集、当前用户为有效负责人/关联人或命中部门组织锚点的可见未归档任务，完全落在区间外或已归档的任务不进入分页与总数

#### Scenario: 关键字过滤后分页

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskPermissionPersonScopeTest.java::viewAnchorAndArchiveFilter
  - [ ] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::taskListMineAndArchiveBoundary
- Assertion scope: 计划断言：名称或详情包含关键字的可见未归档任务进入结果，分页总数与过滤后的集合一致

#### Scenario: 进行中先于已关闭

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskPermissionPersonScopeTest.java::viewAnchorAndArchiveFilter
  - [ ] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::taskListMineAndArchiveBoundary
- Assertion scope: 计划断言：进行中任务排在已关闭任务之前，不因已关闭任务截止时间更近而反转

#### Scenario: 截止时间与创建时间

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskPermissionPersonScopeTest.java::viewAnchorAndArchiveFilter
  - [ ] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::taskListMineAndArchiveBoundary
- Assertion scope: 计划断言：结束时间较早者在前；结束时间相同时创建时间较新者在前

#### Scenario: 混合全天与普通任务按对外截止排序

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskPermissionPersonScopeTest.java::viewAnchorAndArchiveFilter
  - [ ] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::taskListMineAndArchiveBoundary
- Assertion scope: 计划断言：普通任务在前：全天任务对外截止为当日 `23:59:59.999`，晚于 `10:00`；两页顺序与整表一致，归档任务不参与排序

#### Scenario: 同日全天任务的有效截止相同

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskPermissionPersonScopeTest.java::viewAnchorAndArchiveFilter
  - [ ] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::taskListMineAndArchiveBoundary
- Assertion scope: 计划断言：视为同一有效截止，按创建时间新者先、再按 id 兜底

#### Scenario: 稳定兜底

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskPermissionPersonScopeTest.java::viewAnchorAndArchiveFilter
  - [ ] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::taskListMineAndArchiveBoundary
- Assertion scope: 计划断言：按任务 id 得到确定顺序，两次查询结果一致

#### Scenario: 排序不使用优先级

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskPermissionPersonScopeTest.java::viewAnchorAndArchiveFilter
  - [ ] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::taskListMineAndArchiveBoundary
- Assertion scope: 计划断言：其中没有优先级，任务也不因任何优先级取值改变次序

### Requirement: 有有效部门归属的成员可创建任务

#### Scenario: 普通员工创建任务

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::createRequiresEffectiveDepartment
  - [ ] pandora_server/src/com/pandora/server/tests/TaskContractMysqlTest.java::createResponsibleAndDepartmentDefaults
  - [ ] pandora_server/src/com/pandora/server/tests/TaskWriteValidationHttpTest.java::rootMustChooseValidDepartment
- Assertion scope: 计划断言：服务端取创建者当前部门；提交不同部门时整单返回 `VALIDATION_FAILED(departmentId)`；合法创建时负责人取创建者，按当前审核人进入待审核或即时进行中，有效关联人可按查看权限看到真实状态

#### Scenario: 最高层创建任务

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::createRequiresEffectiveDepartment
  - [ ] pandora_server/src/com/pandora/server/tests/TaskContractMysqlTest.java::createResponsibleAndDepartmentDefaults
  - [ ] pandora_server/src/com/pandora/server/tests/TaskWriteValidationHttpTest.java::rootMustChooseValidDepartment
- Assertion scope: 计划断言：任务所属部门为该选择值并固定、负责人为创建者；省略、显式 null 或指向归档/不存在部门时返回 `VALIDATION_FAILED(departmentId)`；按当前审核人解析处理，解析为本人时即时自审通过

#### Scenario: 无部门普通人员不能创建

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::createRequiresEffectiveDepartment
  - [ ] pandora_server/src/com/pandora/server/tests/TaskContractMysqlTest.java::createResponsibleAndDepartmentDefaults
  - [ ] pandora_server/src/com/pandora/server/tests/TaskWriteValidationHttpTest.java::rootMustChooseValidDepartment
- Assertion scope: 计划断言：一律返回 `VALIDATION_FAILED(departmentId)`，不创建任务或关联、不发起审核或通知；客户端指定部门不能补足本人部门资格，也不使用创始人/管理员的选择路径

#### Scenario: 普通创建人伪造部门被拒

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::createRequiresEffectiveDepartment
  - [ ] pandora_server/src/com/pandora/server/tests/TaskContractMysqlTest.java::createResponsibleAndDepartmentDefaults
  - [ ] pandora_server/src/com/pandora/server/tests/TaskWriteValidationHttpTest.java::rootMustChooseValidDepartment
- Assertion scope: 计划断言：返回 `VALIDATION_FAILED(departmentId)`，不写任务；部门不能由客户端自由选择
- Coverage note: 本次新增/改写的断言；计划扩展现有测试类或新增同名方法，方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 负责人字段不可提交

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::createRequiresEffectiveDepartment
  - [ ] pandora_server/src/com/pandora/server/tests/TaskContractMysqlTest.java::createResponsibleAndDepartmentDefaults
  - [ ] pandora_server/src/com/pandora/server/tests/TaskWriteValidationHttpTest.java::rootMustChooseValidDepartment
- Assertion scope: 计划断言：整单按非法字段拒绝，负责人只能初始化为创建者
- Coverage note: 本次新增/改写的断言；计划扩展现有测试类或新增同名方法，方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

### Requirement: 上级可向下级无条件派发任务

#### Scenario: 上级派发

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::dispatchDoesNotGrantEditOrOwner
- Assertion scope: 计划断言：保存下级为显式关联人且不需要下级确认；任务按上级当前有效部门固定、负责人为上级，按当前审核人解析判定去向，不因派发自动通过，下级也不因此取得编辑权

#### Scenario: 顶层用户显式选择部门派发

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::rootDispatchUsesExplicitDepartment
- Assertion scope: 计划断言：创建任务所属部门为 D 且固定，创建人及初始负责人为实际派发人，下级只建立显式关联；不读取顶层用户的空部门充当任务归属，审核与通知沿用当前规则
- Coverage note: 计划方法，尚未实现；覆盖创建/派发请求资格、部门取值与拒绝时无半写。

#### Scenario: 无部门顶层用户拒绝空部门请求

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::rootCreateAndDispatchRejectMissingOrNullDepartment
- Assertion scope: 计划断言：返回 VALIDATION_FAILED(departmentId)，整单不写任务、关联、版本、审核轮次或通知，不从下级部门、旧任务、历史关联或默认部门推导
- Coverage note: 计划方法，尚未实现；覆盖创建/派发请求资格、部门取值与拒绝时无半写。

#### Scenario: 无部门员工不能用显式部门绕过资格

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::unaffiliatedEmployeeCannotCreateOrDispatchWithSuppliedDepartment
- Assertion scope: 计划断言：仍返回 VALIDATION_FAILED(departmentId)，不创建任务、不写关联或通知；普通人员不能使用顶层用户的显式选部门路径，须先取得有效部门归属
- Coverage note: 计划方法，尚未实现；覆盖创建/派发请求资格、部门取值与拒绝时无半写。

### Requirement: 任务审核人按当前任务负责人与组织事实解析

#### Scenario: 部门老总与团队长创建任务需要审核

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskReviewTest.java::uniqueReviewerResolutionAfterSuccession
  - [ ] pandora_server/src/com/pandora/server/tests/TaskReviewPolicyPartitionTest.java::teamDeptFounderFallback
- Assertion scope: 计划断言：任务进入待审核，不因职位较高而免审

#### Scenario: 顶级职位创建任务免审

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskReviewTest.java::uniqueReviewerResolutionAfterSuccession
  - [ ] pandora_server/src/com/pandora/server/tests/TaskReviewPolicyPartitionTest.java::teamDeptFounderFallback
- Assertion scope: 计划断言：任务即时自审通过进入进行中；解析出他人时仍进入待审核。管理员负责人解析到创始人时由创始人审核

#### Scenario: 无实际上级账号不影响判定

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskReviewTest.java::uniqueReviewerResolutionAfterSuccession
  - [ ] pandora_server/src/com/pandora/server/tests/TaskReviewPolicyPartitionTest.java::teamDeptFounderFallback
- Assertion scope: 计划断言：仍按结构树负责人与创始人兜底解析，不因账号集合改变；不生成“缺少审核人”提示

#### Scenario: 审核范围不可配置

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskReviewTest.java::uniqueReviewerResolutionAfterSuccession
  - [ ] pandora_server/src/com/pandora/server/tests/TaskReviewPolicyPartitionTest.java::teamDeptFounderFallback
- Assertion scope: 计划断言：不存在审核起始层配置或调整入口，每次提交均按当前负责人和当前组织事实解析

#### Scenario: 当前负责人是普通团队成员

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskReviewTest.java::uniqueReviewerResolutionAfterSuccession
  - [ ] pandora_server/src/com/pandora/server/tests/TaskReviewPolicyPartitionTest.java::teamDeptFounderFallback
- Assertion scope: 计划断言：Z 团队负责人是唯一审核人；Z 空缺或离职时依次回退部门负责人、创始人，不选择同部门其他团队负责人

#### Scenario: 当前负责人是部门直属成员

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskReviewTest.java::uniqueReviewerResolutionAfterSuccession
  - [ ] pandora_server/src/com/pandora/server/tests/TaskReviewPolicyPartitionTest.java::teamDeptFounderFallback
- Assertion scope: 计划断言：部门有效负责人是唯一审核人；部门负责人空缺或离职时由创始人审核，不虚构团队负责人

#### Scenario: 当前负责人是部门负责人

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskReviewTest.java::uniqueReviewerResolutionAfterSuccession
  - [ ] pandora_server/src/com/pandora/server/tests/TaskReviewPolicyPartitionTest.java::teamDeptFounderFallback
- Assertion scope: 计划断言：不选择本人作为上级，由创始人审核

#### Scenario: 当前负责人是创始人

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskReviewTest.java::uniqueReviewerResolutionAfterSuccession
  - [ ] pandora_server/src/com/pandora/server/tests/TaskReviewPolicyPartitionTest.java::teamDeptFounderFallback
- Assertion scope: 计划断言：创始人兜底为本人，允许按实际操作者自审；管理员负责人仍由创始人审核

#### Scenario: 同部门换团队后审核人变化但负责人不变

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskReviewTest.java::uniqueReviewerResolutionAfterSuccession
  - [ ] pandora_server/src/com/pandora/server/tests/TaskReviewPolicyPartitionTest.java::teamDeptFounderFallback
- Assertion scope: 计划断言：任务负责人不替换，审核人按 Z 团队负责人、部门负责人、创始人顺序重新解析

#### Scenario: 离职顺延后创始人审核部门负责人

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskReviewTest.java::uniqueReviewerResolutionAfterSuccession
  - [ ] pandora_server/src/com/pandora/server/tests/TaskReviewPolicyPartitionTest.java::teamDeptFounderFallback
- Assertion scope: 计划断言：该部门负责人之上没有更近负责人，由创始人审核；不由原团队负责人或旧创建人审核

#### Scenario: 旧审核人不能继续审核

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskReviewTest.java::uniqueReviewerResolutionAfterSuccession
  - [ ] pandora_server/src/com/pandora/server/tests/TaskReviewPolicyPartitionTest.java::teamDeptFounderFallback
- Assertion scope: 计划断言：服务端按操作时当前审核人拒绝，任务状态与处理结果不变；旧通知或详情投影不放行

### Requirement: 上级审核是有状态约束的独立动作

#### Scenario: 上级通过

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskReviewTest.java::currentReviewerOnlyStateMachine
  - [ ] pandora_server/src/com/pandora/server/tests/TaskReviewPolicyPartitionTest.java::oldReviewerAndGlobalRoleDenied
- Assertion scope: 计划断言：任务原子转为进行中，已有任务—用户关系保持不变

#### Scenario: 上级驳回

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskReviewTest.java::currentReviewerOnlyStateMachine
  - [ ] pandora_server/src/com/pandora/server/tests/TaskReviewPolicyPartitionTest.java::oldReviewerAndGlobalRoleDenied
- Assertion scope: 计划断言：任务原子转为已驳回，原文及关联保留，不把驳回记录为完成

#### Scenario: 并发通过与驳回

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskReviewTest.java::currentReviewerOnlyStateMachine
  - [ ] pandora_server/src/com/pandora/server/tests/TaskReviewPolicyPartitionTest.java::oldReviewerAndGlobalRoleDenied
- Assertion scope: 计划断言：仅一个状态转换成功，另一请求得到明确状态冲突，不覆盖已完成的决定

#### Scenario: 一般编辑不能代替审核

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskReviewTest.java::currentReviewerOnlyStateMachine
  - [ ] pandora_server/src/com/pandora/server/tests/TaskReviewPolicyPartitionTest.java::oldReviewerAndGlobalRoleDenied
- Assertion scope: 计划断言：拒绝该状态变更；仅当其本人就是当前审核人时按自审通过处理，不以一般编辑权限绕过审核

#### Scenario: 没有实际上级账号不改变审核状态

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskReviewTest.java::currentReviewerOnlyStateMachine
  - [ ] pandora_server/src/com/pandora/server/tests/TaskReviewPolicyPartitionTest.java::oldReviewerAndGlobalRoleDenied
- Assertion scope: 计划断言：由创始人兜底审核，任务仍进入或保持待审核，不自动通过、不降级为无审核流程

#### Scenario: 已关闭任务不能被审核

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskReviewTest.java::currentReviewerOnlyStateMachine
  - [ ] pandora_server/src/com/pandora/server/tests/TaskReviewPolicyPartitionTest.java::oldReviewerAndGlobalRoleDenied
- Assertion scope: 计划断言：拒绝该状态转换，任务保持已关闭且内容与关联关系不变

### Requirement: 任务详情提供审核资格投影

#### Scenario: 待审核任务对合格上级可审核

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskReviewPolicyPartitionTest.java::reviewEligibleCurrentReviewer
  - [ ] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::reviewEligibleSerialization
- Assertion scope: 计划断言：`reviewEligible` 为 true，且不需要客户端扫描部门、团队或成员目录

#### Scenario: 本人不能审核自己的任务

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskReviewPolicyPartitionTest.java::reviewEligibleCurrentReviewer
  - [ ] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::reviewEligibleSerialization
- Assertion scope: 计划断言：`reviewEligible` 为 false；若创始人兜底或负责人本人就是审核人，则为 true 并允许自审

#### Scenario: 不可审核状态一律为 false

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskReviewPolicyPartitionTest.java::reviewEligibleCurrentReviewer
  - [ ] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::reviewEligibleSerialization
- Assertion scope: 计划断言：`reviewEligible` 为 false，不因职位、历史审核关系或负责人身份放行；归档任务不通过普通 getter 返回

#### Scenario: 待关闭任务对合格上级可审核

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskReviewPolicyPartitionTest.java::reviewEligibleCurrentReviewer
  - [ ] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::reviewEligibleSerialization
- Assertion scope: 计划断言：`reviewEligible` 为 true

#### Scenario: 组织范围外或创建者同级更高不授予审核

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskReviewPolicyPartitionTest.java::reviewEligibleCurrentReviewer
  - [ ] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::reviewEligibleSerialization
- Assertion scope: 计划断言：`reviewEligible` 为 false，投影不扩大审核范围

#### Scenario: 权限变化后实时重算

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskReviewPolicyPartitionTest.java::reviewEligibleCurrentReviewer
  - [ ] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::reviewEligibleSerialization
- Assertion scope: 计划断言：在独立组织/人事写命令已修正事实后，`reviewEligible` 只读重算并反映最新结果，不复用旧响应或组织缓存；查询本身不写库、不触发顺延，负责人非法时安全 false/明确错误

#### Scenario: 投影不是审核授权

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskReviewPolicyPartitionTest.java::reviewEligibleCurrentReviewer
  - [ ] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::reviewEligibleSerialization
- Assertion scope: 计划断言：服务端仍按当前唯一审核人拒绝，投影不改变实际授权，也不授予任务查看权

### Requirement: 任务审核流转原子产生通知事件

#### Scenario: 六种业务事件映射

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskAutomaticApprovalNotificationTest.java::selfReviewEventsAndSuccessionNoEvent
  - [ ] pandora_server/src/com/pandora/server/tests/TaskNotificationServiceTest.java::reviewEventRecipients
- Assertion scope: 计划断言：生成下表对应事件并按通知规格确定当前收件人；自审通过使用审核通过结果，同次初始或新增关联可独立产生关联通知，不另发内容更新

#### Scenario: 失败和无变化不产生通知

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskAutomaticApprovalNotificationTest.java::selfReviewEventsAndSuccessionNoEvent
  - [ ] pandora_server/src/com/pandora/server/tests/TaskNotificationServiceTest.java::reviewEventRecipients
- Assertion scope: 计划断言：不留下新通知、收件关系或虚假处理记录；合法新增关联按查看型事件规则单独通知，不能误生成审核请求

#### Scenario: 顺延与人事变化不自动通过

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskAutomaticApprovalNotificationTest.java::selfReviewEventsAndSuccessionNoEvent
  - [ ] pandora_server/src/com/pandora/server/tests/TaskNotificationServiceTest.java::reviewEventRecipients
- Assertion scope: 计划断言：不产生审核通过/驳回或验收完成事件，不新建轮次，只刷新现有请求的当前收件资格

### Requirement: 任务逻辑删除等同进入已完成

#### Scenario: 待审核任务不能被删除

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskDeletionTest.java::completionPreservesTaskAndAssociations
  - [ ] pandora_server/src/com/pandora/server/tests/TaskClosedLifecycleTest.java::completionPreservesTaskAndAssociations
- Assertion scope: 计划断言：拒绝请求，任务仍为待审核，内容、负责人及关联保持不变

- Coverage note: 计划方法与本轮修正规则对应，尚未实现；实现时核对完整前置与断言。

#### Scenario: 已驳回任务不能被删除

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskDeletionTest.java::completionPreservesTaskAndAssociations
  - [ ] pandora_server/src/com/pandora/server/tests/TaskClosedLifecycleTest.java::completionPreservesTaskAndAssociations
- Assertion scope: 计划断言：拒绝请求，任务仍为已驳回，不能绕过修改并重新提交

- Coverage note: 计划方法与本轮修正规则对应，尚未实现；实现时核对完整前置与断言。

#### Scenario: 进行中任务只经验收完成

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskDeletionTest.java::completionPreservesTaskAndAssociations
  - [ ] pandora_server/src/com/pandora/server/tests/TaskClosedLifecycleTest.java::completionPreservesTaskAndAssociations
- Assertion scope: 计划断言：按既有验收流程进入待验收，或实际操作者等于当前审核人时直接进入已完成；记录完成时间的时机、审核与通知沿用验收合同，不设置删除标记、不停用关联

- Coverage note: 计划方法与本轮修正规则对应，尚未实现；实现时核对完整前置与断言。

#### Scenario: 已完成任务不存在再次删除

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskDeletionTest.java::completionPreservesTaskAndAssociations
  - [ ] pandora_server/src/com/pandora/server/tests/TaskClosedLifecycleTest.java::completionPreservesTaskAndAssociations
- Assertion scope: 计划断言：拒绝请求，原任务、负责人、状态、完成时间、关联与个人名单顺序保持不变，任务仍可按当前查看权限读取

- Coverage note: 计划方法与本轮修正规则对应，尚未实现；实现时核对完整前置与断言。

#### Scenario: 无权者先被权限拒绝

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskDeletionTest.java::completionPreservesTaskAndAssociations
  - [ ] pandora_server/src/com/pandora/server/tests/TaskClosedLifecycleTest.java::completionPreservesTaskAndAssociations
- Assertion scope: 计划断言：返回无权，不因身份取得申请验收资格，也不存在独立删除能力

- Coverage note: 计划方法与本轮修正规则对应，尚未实现；实现时核对完整前置与断言。

#### Scenario: 最高层负责人完成仍沿用验收

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskDeletionTest.java::completionPreservesTaskAndAssociations
  - [ ] pandora_server/src/com/pandora/server/tests/TaskClosedLifecycleTest.java::completionPreservesTaskAndAssociations
- Assertion scope: 计划断言：按当前负责人资格与动态审核人执行验收合同；若进入已完成则保留任务与关联，不产生独立删除结果

- Coverage note: 计划方法与本轮修正规则对应，尚未实现；实现时核对完整前置与断言。

### Requirement: 任务业务异常按统一错误族映射

#### Scenario: 任务失败按操作条件映射

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::taskErrorMatrixForResponsibleAndReviewer
  - [ ] pandora_server/src/com/pandora/server/tests/TaskWriteValidationHttpTest.java::ownershipFieldsAndDirtyDataErrors
- Assertion scope: 计划断言：返回对应稳定 code 和 HTTP 状态，并保持所列数据效果

#### Scenario: 越界取值被拒

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::taskErrorMatrixForResponsibleAndReviewer
  - [ ] pandora_server/src/com/pandora/server/tests/TaskWriteValidationHttpTest.java::ownershipFieldsAndDirtyDataErrors
- Assertion scope: 计划断言：返回 `VALIDATION_FAILED` 并指明字段，任务与关联不被写入

#### Scenario: 无权限与不存在相区分

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::taskErrorMatrixForResponsibleAndReviewer
  - [ ] pandora_server/src/com/pandora/server/tests/TaskWriteValidationHttpTest.java::ownershipFieldsAndDirtyDataErrors
- Assertion scope: 计划断言：前者返回 `NOT_FOUND`，后者返回 `FORBIDDEN`，两者 code 不同，且无权限文案不透露任务内容

#### Scenario: 已关闭任务的动作按权限与状态分别失败

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::taskErrorMatrixForResponsibleAndReviewer
  - [ ] pandora_server/src/com/pandora/server/tests/TaskWriteValidationHttpTest.java::ownershipFieldsAndDirtyDataErrors
- Assertion scope: 计划断言：分别返回 `FORBIDDEN`、`NOT_FOUND`、`STATE_CONFLICT`，状态冲突时任务、关系与标签保持不变

#### Scenario: 待关闭任务的动作按状态失败

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::taskErrorMatrixForResponsibleAndReviewer
  - [ ] pandora_server/src/com/pandora/server/tests/TaskWriteValidationHttpTest.java::ownershipFieldsAndDirtyDataErrors
- Assertion scope: 计划断言：返回 `STATE_CONFLICT`，任务内容、关联、标签与状态保持不变；关闭审核接受/驳回仍可用

#### Scenario: 并发审核只有一个成功

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::taskErrorMatrixForResponsibleAndReviewer
  - [ ] pandora_server/src/com/pandora/server/tests/TaskWriteValidationHttpTest.java::ownershipFieldsAndDirtyDataErrors
- Assertion scope: 计划断言：一个请求成功转换，另一个返回 `STATE_CONFLICT`，已完成的决定不被覆盖

#### Scenario: 持久化失败不留半写

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::taskErrorMatrixForResponsibleAndReviewer
  - [ ] pandora_server/src/com/pandora/server/tests/TaskWriteValidationHttpTest.java::ownershipFieldsAndDirtyDataErrors
- Assertion scope: 计划断言：返回 `INTERNAL_ERROR`，整体回滚，不留下无关联、无负责人或通知半写任务，也不把失败伪装成成功

#### Scenario: 负责人非法由数据约束或冲突拒绝

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::taskErrorMatrixForResponsibleAndReviewer
  - [ ] pandora_server/src/com/pandora/server/tests/TaskWriteValidationHttpTest.java::ownershipFieldsAndDirtyDataErrors
- Assertion scope: 计划断言：返回明确校验/冲突且不写入半套；已完成或归档任务保留存在但已失效的负责人属于合法历史事实，读取不修复

### Requirement: 任务集合读取支持仅本人关联的过滤

#### Scenario: 返回我有效关联的任务，包括本人创建

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::associatedOnlyWithoutCreatorUnion
  - [ ] pandora_server/src/com/pandora/server/tests/TaskPermissionPersonScopeTest.java::associatedOnlyVisibleScopeParity
- Assertion scope: 计划断言：返回任务 A 和任务 B；不返回仅由本人历史创建但未关联、负责人已顺延的任务

#### Scenario: 关联关系失效后不再出现

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::associatedOnlyWithoutCreatorUnion
  - [ ] pandora_server/src/com/pandora/server/tests/TaskPermissionPersonScopeTest.java::associatedOnlyVisibleScopeParity
- Assertion scope: 计划断言：该任务不再进入集合，集合总数与分页同步减少；负责人身份若仍有效只按不传该参数的查看锚点决定是否可见

#### Scenario: 与状态过滤同时生效

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::associatedOnlyWithoutCreatorUnion
  - [ ] pandora_server/src/com/pandora/server/tests/TaskPermissionPersonScopeTest.java::associatedOnlyVisibleScopeParity
- Assertion scope: 计划断言：只有我有效关联、且状态为进行中或已关闭的任务进入集合，待审核与已驳回即使存在有效关联也不出现

#### Scenario: 不传参数时行为不变

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::associatedOnlyWithoutCreatorUnion
  - [ ] pandora_server/src/com/pandora/server/tests/TaskPermissionPersonScopeTest.java::associatedOnlyVisibleScopeParity
- Assertion scope: 计划断言：集合按当前查看锚点与权限范围返回，不因本参数新增收窄，也不恢复历史创建人可见旧口径

### Requirement: 每轮请求独立且全部入口处理统一结案

#### Scenario: 驳回后重新提交

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskReviewReopenerContractTest.java::responsibleResubmitCreatesNewRound
  - [ ] pandora_server/src/com/pandora/server/tests/TaskReviewPolicyPartitionTest.java::oldRoundCannotProcessNewRequest
- Assertion scope: 计划断言：新建一轮审核请求并按当前唯一审核人投递，旧请求保留原处理人、结果和所有人的独立读态，不重复激活旧收件关系

#### Scenario: 从普通详情处理

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskReviewReopenerContractTest.java::responsibleResubmitCreatesNewRound
  - [ ] pandora_server/src/com/pandora/server/tests/TaskReviewPolicyPartitionTest.java::oldRoundCannotProcessNewRequest
- Assertion scope: 计划断言：同一轮请求通知统一显示已处理，实际处理人据实记录，不遗漏结果通知

#### Scenario: 无历史请求记录的存量任务

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskReviewReopenerContractTest.java::responsibleResubmitCreatesNewRound
  - [ ] pandora_server/src/com/pandora/server/tests/TaskReviewPolicyPartitionTest.java::oldRoundCannotProcessNewRequest
- Assertion scope: 计划断言：按当前相关性发送结果通知，允许没有关联请求通知；不补造历史请求或给新负责人补发旧事件

### Requirement: 任务固定部门与负责人初始化

#### Scenario: 创建固定部门与负责人

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskSchemaContractTest.java::taskOwnershipColumnsAndResponsibleDefaults
  - [ ] pandora_server/src/com/pandora/server/tests/TaskWriteValidationHttpTest.java::readOnlyDepartmentAndResponsible
- Assertion scope: 计划断言：任务所属部门仍为 D、负责人仍按系统事实决定，创建者历史字段不变，任务不随人移动

#### Scenario: 负责人初始为创建人

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskSchemaContractTest.java::taskOwnershipColumnsAndResponsibleDefaults
  - [ ] pandora_server/src/com/pandora/server/tests/TaskWriteValidationHttpTest.java::readOnlyDepartmentAndResponsible
- Assertion scope: 计划断言：`responsible_user_id` 与 `creator_id` 相同，客户端不能通过创建载荷覆盖

#### Scenario: 编辑不能改部门或负责人

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskSchemaContractTest.java::taskOwnershipColumnsAndResponsibleDefaults
  - [ ] pandora_server/src/com/pandora/server/tests/TaskWriteValidationHttpTest.java::readOnlyDepartmentAndResponsible
- Assertion scope: 计划断言：请求按只读/非法字段拒绝，任务部门、创建者、当前负责人及既有关系不变

#### Scenario: 无部门普通人员被拒

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskSchemaContractTest.java::taskOwnershipColumnsAndResponsibleDefaults
  - [ ] pandora_server/src/com/pandora/server/tests/TaskWriteValidationHttpTest.java::readOnlyDepartmentAndResponsible
- Assertion scope: 计划断言：返回 `VALIDATION_FAILED(departmentId)`，不创建任务，也不写入空部门或空负责人

### Requirement: 当前任务负责人唯一维护主体

#### Scenario: 负责人编辑内容和关联标签

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskPermissionTest.java::responsibleOnlyMaintenance
  - [ ] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::assigneeReviewerCreatorReadOnly
- Assertion scope: 计划断言：按状态机完成写入后重新判定审核，关联人集合与标签仍按既有合同独立保存

#### Scenario: 负责人重提和申请验收

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskPermissionTest.java::responsibleOnlyMaintenance
  - [ ] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::assigneeReviewerCreatorReadOnly
- Assertion scope: 计划断言：使用其当前负责人身份执行，不要求仍是历史创建人，也不因顺延继承而丧失生命周期资格

#### Scenario: 有效关联人只读

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskPermissionTest.java::responsibleOnlyMaintenance
  - [ ] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::assigneeReviewerCreatorReadOnly
- Assertion scope: 计划断言：可查看的任务详情正常返回，但上述仍提供的维护接口均返回 `FORBIDDEN`，内容、状态、关联、标签及通知不变；独立任务 DELETE 不属于这些接口，其未注册由退役场景单独检查

#### Scenario: 负责人兼关联人或根可编辑

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskPermissionTest.java::responsibleOnlyMaintenance
  - [ ] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::assigneeReviewerCreatorReadOnly
- Assertion scope: 计划断言：按当前负责人身份允许其合法维护，不因其他身份条款否决；业务状态、审核和其他权限边界不变

#### Scenario: 创建人历史身份不授编辑

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskPermissionTest.java::responsibleOnlyMaintenance
  - [ ] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::assigneeReviewerCreatorReadOnly
- Assertion scope: 计划断言：即使任务详情仍展示创建人历史，其编辑、查看、审核和结果通知资格均不因创建身份恢复

#### Scenario: 审核人不因审核获得编辑

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskPermissionTest.java::responsibleOnlyMaintenance
  - [ ] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::assigneeReviewerCreatorReadOnly
- Assertion scope: 计划断言：只能接受/驳回其当前轮次，不能编辑内容、关联、标签、重提或申请验收

#### Scenario: 无人工转交负责人入口

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskPermissionTest.java::responsibleOnlyMaintenance
  - [ ] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::assigneeReviewerCreatorReadOnly
- Assertion scope: 计划断言：不存在手工修改 `responsible_user_id`、转交负责人或选择新负责人的入口；负责人只由系统顺延替换

### Requirement: 任务查看锚点

#### Scenario: 有效负责人人员锚点

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskPermissionTest.java::personAndDepartmentAnchorUnion
  - [ ] pandora_server/src/com/pandora/server/tests/TaskPermissionPersonScopeTest.java::noCreatorAnchorAndCandidatePoolExcluded
- Assertion scope: 计划断言：该负责人本人及其组织树祖先可查看任务，祖先不因此获得编辑

#### Scenario: 有效关联人人员锚点

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskPermissionTest.java::personAndDepartmentAnchorUnion
  - [ ] pandora_server/src/com/pandora/server/tests/TaskPermissionPersonScopeTest.java::noCreatorAnchorAndCandidatePoolExcluded
- Assertion scope: 计划断言：关联人本人及其组织树祖先可查看任务；损坏或无关分支的关联人不提供锚点

#### Scenario: 部门组织锚点命中负责人与根

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskPermissionTest.java::personAndDepartmentAnchorUnion
  - [ ] pandora_server/src/com/pandora/server/tests/TaskPermissionPersonScopeTest.java::noCreatorAnchorAndCandidatePoolExcluded
- Assertion scope: 计划断言：D 的负责人和创始人/管理员经 D 组织锚点可查看任务，即使不是关联人；普通成员和其他团队负责人不命中

#### Scenario: 同部门普通成员不命中

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskPermissionTest.java::personAndDepartmentAnchorUnion
  - [ ] pandora_server/src/com/pandora/server/tests/TaskPermissionPersonScopeTest.java::noCreatorAnchorAndCandidatePoolExcluded
- Assertion scope: 计划断言：不能仅凭同部门归属查看任务；部门目录可见性和团队停用不授予任务权限

#### Scenario: 候选池普通成员不命中

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskPermissionTest.java::personAndDepartmentAnchorUnion
  - [ ] pandora_server/src/com/pandora/server/tests/TaskPermissionPersonScopeTest.java::noCreatorAnchorAndCandidatePoolExcluded
- Assertion scope: 计划断言：其顶层直属位置只使其在自身人员锚点查询中仅向上命中创始人/管理员，不命中任何部门任务的组织锚点

#### Scenario: 创建人历史锚点已废止

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskPermissionTest.java::personAndDepartmentAnchorUnion
  - [ ] pandora_server/src/com/pandora/server/tests/TaskPermissionPersonScopeTest.java::noCreatorAnchorAndCandidatePoolExcluded
- Assertion scope: 计划断言：不返回任务详情、不进入列表、不发送结果通知；合法部门锚点或有效关联关系可另行授权

### Requirement: 任务负责人有效性与自动顺延

#### Scenario: 负责人离职立即顺延部门负责人

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::responsibleSuccessionMatrix
  - [ ] pandora_server/src/com/pandora/server/tests/TaskPermissionTest.java::validAssigneeDoesNotBlockSuccession
- Assertion scope: 计划断言：同一事务把 `responsible_user_id` 替换为部门负责人并只追加一条不可变版本记录，旧负责人失去任务权限，任务状态与已有版本不变

#### Scenario: 无部门负责人顺延创始人

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::responsibleSuccessionMatrix
  - [ ] pandora_server/src/com/pandora/server/tests/TaskPermissionTest.java::validAssigneeDoesNotBlockSuccession
- Assertion scope: 计划断言：把负责人替换为创始人；不选择普通成员、关联人或其他部门负责人

#### Scenario: 负责人跨部门调出不高于原部门

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::responsibleSuccessionMatrix
  - [ ] pandora_server/src/com/pandora/server/tests/TaskPermissionTest.java::validAssigneeDoesNotBlockSuccession
- Assertion scope: 计划断言：立即顺延到任务原部门负责人或创始人，不因仍有多少有效关联人而跳过

#### Scenario: 负责人成为根仍有效

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::responsibleSuccessionMatrix
  - [ ] pandora_server/src/com/pandora/server/tests/TaskPermissionTest.java::validAssigneeDoesNotBlockSuccession
- Assertion scope: 计划断言：其仍是有效负责人，不触发顺延；查看继续按人员锚点或部门组织锚点

#### Scenario: 有效关联人不阻止顺延

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::responsibleSuccessionMatrix
  - [ ] pandora_server/src/com/pandora/server/tests/TaskPermissionTest.java::validAssigneeDoesNotBlockSuccession
- Assertion scope: 计划断言：仍替换负责人字段，关联关系和展示顺序保留；任务查看由新负责人继续，而非由关联人自动变成编辑者

#### Scenario: 同部门换团队不顺延

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::responsibleSuccessionMatrix
  - [ ] pandora_server/src/com/pandora/server/tests/TaskPermissionTest.java::validAssigneeDoesNotBlockSuccession
- Assertion scope: 计划断言：负责人字段不变，只重算审核人与通知收件资格

#### Scenario: 复职不恢复旧负责人

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::responsibleSuccessionMatrix
  - [ ] pandora_server/src/com/pandora/server/tests/TaskPermissionTest.java::validAssigneeDoesNotBlockSuccession
- Assertion scope: 计划断言：不恢复其旧任务负责人身份；旧任务保持顺延结果，复职只按新归属参与未来事实

#### Scenario: 顺延后新部门负责人不自动抢回

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::responsibleSuccessionMatrix
  - [ ] pandora_server/src/com/pandora/server/tests/TaskPermissionTest.java::validAssigneeDoesNotBlockSuccession
- Assertion scope: 计划断言：现任创始人仍有效，不因新负责人到任自动反向顺延或改写任务

#### Scenario: 待验收仍系统顺延

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::responsibleSuccessionMatrix
  - [ ] pandora_server/src/com/pandora/server/tests/TaskPermissionTest.java::validAssigneeDoesNotBlockSuccession
- Assertion scope: 计划断言：系统替换负责人并在同一事务只追加一条不可变版本记录，状态、完成时间、内容、关联与已有版本不变，人工编辑仍冻结；验收驳回后由新负责人维护进行中任务

- Coverage note: 计划方法与本轮修正规则对应，尚未实现；实现时核对完整前置与断言。

#### Scenario: 归档优先跳过顺延

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::responsibleSuccessionMatrix
  - [ ] pandora_server/src/com/pandora/server/tests/TaskPermissionTest.java::validAssigneeDoesNotBlockSuccession
- Assertion scope: 计划断言：先按归档合同保留任务原部门、状态与历史负责人，不执行普通顺延；归档由部门删除派生，不写任务或关联，普通 getter 排除该任务

#### Scenario: 顺延不改生命周期字段

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::responsibleSuccessionMatrix
  - [ ] pandora_server/src/com/pandora/server/tests/TaskPermissionTest.java::validAssigneeDoesNotBlockSuccession
- Assertion scope: 计划断言：状态、完成时间、名称、详情、起止时间、标签、关联、审核轮次与已有版本均不变，只在同一事务追加一条不可变版本记录；用户组织事实不变，不产生组织任命或人事事件

#### Scenario: 顺延不新增普通关联人

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::responsibleSuccessionMatrix
  - [ ] pandora_server/src/com/pandora/server/tests/TaskPermissionTest.java::validAssigneeDoesNotBlockSuccession
- Assertion scope: 计划断言：只改 `responsible_user_id`，不新增普通 `task_user`、不新增归档来源、不通知“新增关联”

#### Scenario: 顺延失败整体回滚

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::responsibleSuccessionMatrix
  - [ ] pandora_server/src/com/pandora/server/tests/TaskPermissionTest.java::validAssigneeDoesNotBlockSuccession
- Assertion scope: 计划断言：包含版本追加在内的任一步失败，组织事实、任务负责人、任务关系、版本与通知均不留下半写；整个事务回滚，不保留本次新增版本，并保留修正前可重试状态

#### Scenario: 已完成负责人离职不顺延

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::completedTaskResponsibleIsFrozen
- Assertion scope: 计划断言：任务负责人仍为 X，状态与完成时间不变；X 的查看资格按现有在职与组织规则过滤，不为其补关联或另设查看例外

- Coverage note: 计划方法与本轮修正规则对应，尚未实现；实现时核对完整前置与断言。

#### Scenario: 已完成负责人跨部门调动不顺延

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::completedTaskResponsibleIsFrozen
- Assertion scope: 计划断言：负责人字段仍为 X，现有部门匹配过滤使 X 及其新上级不能凭该人员锚点查看；原部门组织锚点继续按既有规则授权

- Coverage note: 计划方法与本轮修正规则对应，尚未实现；实现时核对完整前置与断言。

#### Scenario: 完成与离职并发按锁内状态

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::completedTaskResponsibleIsFrozen
- Assertion scope: 计划断言：完成先提交时后续修正跳过顺延并保留完成时负责人；顺延先提交时完成操作按锁内当前负责人和审核资格重验，若合法完成则固定该负责人；不得完成后再改负责人

- Coverage note: 计划方法与本轮修正规则对应，尚未实现；实现时核对完整前置与断言。

### Requirement: 任务负责人完整性不自动修复

#### Scenario: 负责人为空或引用不存在

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskSchemaContractTest.java::nonNullOwnershipAndMigrationCheck
  - [ ] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::dirtyOwnershipReadDoesNotRepair
  - [ ] pandora_server/src/com/pandora/server/tests/TaskPermissionTest.java::archivedHistoricalResponsibleRemainsValid
- Assertion scope: 计划断言：阻断上线/写入并报告可定位数据，不把空负责人当无维护主体，也不在读取时随机选人

#### Scenario: 离职未顺延的脏数据

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskSchemaContractTest.java::nonNullOwnershipAndMigrationCheck
  - [ ] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::dirtyOwnershipReadDoesNotRepair
  - [ ] pandora_server/src/com/pandora/server/tests/TaskPermissionTest.java::archivedHistoricalResponsibleRemainsValid
- Assertion scope: 计划断言：完整性检查失败并阻断切换或要求显式修复；读取不自动写库，也不把历史创建人回退成负责人

#### Scenario: 跨部门未顺延

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskSchemaContractTest.java::nonNullOwnershipAndMigrationCheck
  - [ ] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::dirtyOwnershipReadDoesNotRepair
  - [ ] pandora_server/src/com/pandora/server/tests/TaskPermissionTest.java::archivedHistoricalResponsibleRemainsValid
- Assertion scope: 计划断言：视为未完成修正并报告异常，不按该负责人提供有效编辑/审核资格；显式修正后才恢复可维护状态

#### Scenario: 读取不偷偷修复

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskSchemaContractTest.java::nonNullOwnershipAndMigrationCheck
  - [ ] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::dirtyOwnershipReadDoesNotRepair
  - [ ] pandora_server/src/com/pandora/server/tests/TaskPermissionTest.java::archivedHistoricalResponsibleRemainsValid
- Assertion scope: 计划断言：读取不改变任务、组织、关联或通知数据；按安全拒绝/异常报告处理，不产生顺延或通知副作用

#### Scenario: 归档历史负责人失效仍合法

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskSchemaContractTest.java::nonNullOwnershipAndMigrationCheck
  - [ ] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::dirtyOwnershipReadDoesNotRepair
  - [ ] pandora_server/src/com/pandora/server/tests/TaskPermissionTest.java::archivedHistoricalResponsibleRemainsValid
- Assertion scope: 计划断言：允许归档只读访问；不因历史负责人当前失效判为脏数据，不顺延或改写原部门、创建人、负责人、状态和历史；普通编辑、审核和验收仍禁止

#### Scenario: 已完成历史负责人失效仍合法

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::completedTaskResponsibleIsFrozen
- Assertion scope: 计划断言：该记录合法，负责人不变，不因未顺延阻断检查或读取；查看由当前有效锚点决定，无权者不得读取

- Coverage note: 计划方法与本轮修正规则对应，尚未实现；实现时核对完整前置与断言。

### Requirement: 组织与人事变化触发任务修正

#### Scenario: 人员归属变化触发

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationBusinessIntegrationTest.java::taskCorrectionPipelineAndRollback
  - [ ] pandora_server/src/com/pandora/server/tests/TaskMutationAtomicityMysqlTest.java::organizationTaskNotificationAtomicity
- Assertion scope: 计划断言：受影响任务的负责人有效性、审核人和通知关系按当前事实修正，旧路径立即失权

#### Scenario: 负责人任免触发

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationBusinessIntegrationTest.java::taskCorrectionPipelineAndRollback
  - [ ] pandora_server/src/com/pandora/server/tests/TaskMutationAtomicityMysqlTest.java::organizationTaskNotificationAtomicity
- Assertion scope: 计划断言：其影响范围内的任务先检查负责人顺延，再重算当前唯一审核人，旧审核人收件资格失效

#### Scenario: 组织删除触发

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationBusinessIntegrationTest.java::taskCorrectionPipelineAndRollback
  - [ ] pandora_server/src/com/pandora/server/tests/TaskMutationAtomicityMysqlTest.java::organizationTaskNotificationAtomicity
- Assertion scope: 计划断言：部门归档跳过普通顺延并冻结任务；团队停用只清团队层，保留部门任务并触发审核/通知修正

#### Scenario: 任务创建与业务变化触发

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationBusinessIntegrationTest.java::taskCorrectionPipelineAndRollback
  - [ ] pandora_server/src/com/pandora/server/tests/TaskMutationAtomicityMysqlTest.java::organizationTaskNotificationAtomicity
- Assertion scope: 计划断言：同一事务写入业务事实并刷新收件关系，不能只更新页面投影或遗漏通知

#### Scenario: 重复并发幂等

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationBusinessIntegrationTest.java::taskCorrectionPipelineAndRollback
  - [ ] pandora_server/src/com/pandora/server/tests/TaskMutationAtomicityMysqlTest.java::organizationTaskNotificationAtomicity
- Assertion scope: 计划断言：每个任务/通知至多一条关系，负责人和审核资格幂等收敛；同一次实际顺延只追加一条不可变版本，重复/并发修正未再次改变负责人不追加；不重复事件、不重置读态/个人删除/处理结果

#### Scenario: 修正失败整体回滚

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationBusinessIntegrationTest.java::taskCorrectionPipelineAndRollback
  - [ ] pandora_server/src/com/pandora/server/tests/TaskMutationAtomicityMysqlTest.java::organizationTaskNotificationAtomicity
- Assertion scope: 计划断言：整体回滚，不留下组织已变而任务仍指旧负责人或通知仍投旧审核人的半写状态

### Requirement: 部门归档任务冻结且仅管理员读取

#### Scenario: 归档保留任务与状态

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::archiveFreezesTaskWithoutSuccession
  - [ ] pandora_server/src/com/pandora/server/tests/TaskDeletionTest.java::archiveDerivedGetterReadOnly
- Assertion scope: 计划断言：仅因所属部门的删除事实，其任务被视为归档；任务行、原状态、负责人、原关联及历史均不改写，不新增归档字段或管理员关联

#### Scenario: 归档任务只读

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::archiveFreezesTaskWithoutSuccession
  - [ ] pandora_server/src/com/pandora/server/tests/TaskDeletionTest.java::archiveDerivedGetterReadOnly
- Assertion scope: 计划断言：普通 getter 无法取得该任务，写入不执行；管理员归档 getter 仅返回只读数据，不能转交普通写流程，所有任务及关联字段不变

#### Scenario: 仅管理员从归档区读取

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::archiveFreezesTaskWithoutSuccession
  - [ ] pandora_server/src/com/pandora/server/tests/TaskDeletionTest.java::archiveDerivedGetterReadOnly
- Assertion scope: 计划断言：管理员经独立只读查询取得部门及组织树，在部门节点读取该部门的归档任务；非管理员在查询前被拒绝，不能凭关联身份或历史权限调用

#### Scenario: 团队停用不归档部门任务

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::archiveFreezesTaskWithoutSuccession
  - [ ] pandora_server/src/com/pandora/server/tests/TaskDeletionTest.java::archiveDerivedGetterReadOnly
- Assertion scope: 计划断言：仅清理团队层人员归属与负责人槽；同部门任务仍可由普通 getter 按现有权限查询，不因团队删除归档

#### Scenario: 普通 getter 覆盖所有读取形态

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::normalGettersExcludeArchivedDepartmentTasks
- Assertion scope: 计划断言：归档后普通 getter 的全部形态均排除该部门任务；不能由总数、直接 id、批量查询或无状态筛选绕过，管理员的普通查询也不例外
- Coverage note: 计划方法，尚未实现；覆盖本场景的触发条件与结果断言。

#### Scenario: 自动工作不调用归档 getter

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::archivedTasksNeverEnterAutomaticWork
- Assertion scope: 计划断言：归档任务不进入候选，不调用其顺延、审核重算、通知刷新等自动写工作；不读取管理员归档 getter，不改变状态、轮次、负责人、关联或通知历史
- Coverage note: 计划方法，尚未实现；覆盖本场景的触发条件与结果断言。

#### Scenario: 归档与任务写入并发

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationConcurrencyMysqlTest.java::departmentArchiveSerializesTaskWrites
- Assertion scope: 计划断言：按同一一致性边界串行或重新校验；删除提交后不能以先前取得的普通任务对象继续写入，最终归档任务只保留删除前已提交的事实
- Coverage note: 计划方法，尚未实现；覆盖本场景的触发条件与结果断言。

### Requirement: 任务旧归属与旧创建者契约退役

#### Scenario: 编辑携带归属字段被拒

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::legacyTaskAffiliationParamsRejected
  - [ ] pandora_server/src/com/pandora/server/tests/TaskWriteValidationHttpTest.java::legacyOwnerAndDepartmentFieldsRejected
- Assertion scope: 计划断言：整单返回 400，不写入任何字段；任务部门、负责人、创建人与状态保持原值
- Coverage note: 本次新增/改写的断言；计划扩展现有测试类或新增同名方法，方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 创建人与负责人均可筛选

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::creatorAndResponsibleFiltersIntersectVisibleScope
- Assertion scope: 计划断言：分别按历史创建人、当前负责人过滤，组合时取交集；筛选只收窄当前普通可见集合，分页与 total 使用相同条件
- Coverage note: 计划方法，尚未实现；覆盖本场景的触发条件与结果断言。

#### Scenario: 详情不返回旧数组

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::legacyTaskAffiliationParamsRejected
  - [ ] pandora_server/src/com/pandora/server/tests/TaskWriteValidationHttpTest.java::legacyOwnerAndDepartmentFieldsRejected
- Assertion scope: 计划断言：只含单个 departmentId、creatorId、responsibleUserId；不返回 departments、teams、负责人数组或旧关系集合
- Coverage note: 本次新增/改写的断言；计划扩展现有测试类或新增同名方法，方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 客户端无旧调用

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::legacyTaskAffiliationParamsRejected
  - [ ] pandora_server/src/com/pandora/server/tests/TaskWriteValidationHttpTest.java::legacyOwnerAndDepartmentFieldsRejected
- Assertion scope: 计划断言：写请求不发送禁止的归属/负责人字段，无人工转交 operation；列表支持 creatorId 与 responsibleUserId 筛选，不再发送 eventType
- Coverage note: 本次新增/改写的断言；计划扩展现有测试类或新增同名方法，方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 筛选不恢复历史创建人权限

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::identityFiltersDoNotGrantVisibility
- Assertion scope: 计划断言：即使筛选 creatorId 为本人或 responsibleUserId 为历史负责人，普通 getter 也不返回无权或归档任务，不因参数获得额外权限
- Coverage note: 计划方法，尚未实现；覆盖本场景的触发条件与结果断言。

#### Scenario: 旧事件筛选参数被拒

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::taskEventTypeFilterRejected
- Assertion scope: 计划断言：返回 400 并定位参数；不把合法的 creatorId 或 responsibleUserId 查询参数视为任务写入字段
- Coverage note: 计划方法，尚未实现；覆盖本场景的触发条件与结果断言。

### Requirement: 任务状态与动作约束

#### Scenario: 状态转换矩阵

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskReviewTest.java::currentReviewerOnlyStateMachine
  - [ ] pandora_server/src/com/pandora/server/tests/TaskLifecycleContractTest.java::responsibleStateMatrix
- Assertion scope: 计划断言：系统仅允许下表所列转换

#### Scenario: 状态取值

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskReviewTest.java::currentReviewerOnlyStateMachine
  - [ ] pandora_server/src/com/pandora/server/tests/TaskLifecycleContractTest.java::responsibleStateMatrix
- Assertion scope: 计划断言：其状态属于上述五种，不将待审核伪装为进行中，也不将已驳回伪装为已完成
- Coverage note: 本次新增/改写的断言；计划扩展现有测试类或新增同名方法，方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 待审核不能直接完成

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskReviewTest.java::currentReviewerOnlyStateMachine
  - [ ] pandora_server/src/com/pandora/server/tests/TaskLifecycleContractTest.java::responsibleStateMatrix
- Assertion scope: 计划断言：拒绝该状态转换，审核动作仍须由当前唯一审核人执行
- Coverage note: 本次新增/改写的断言；计划扩展现有测试类或新增同名方法，方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 驳回后修改并重新提交

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskReviewTest.java::currentReviewerOnlyStateMachine
  - [ ] pandora_server/src/com/pandora/server/tests/TaskLifecycleContractTest.java::responsibleStateMatrix
- Assertion scope: 计划断言：保留同一任务标识、原文、部门与关联，按提交时审核人解析进入待审核或即时进行中
- Coverage note: 本次新增/改写的断言；计划扩展现有测试类或新增同名方法，方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 已通过任务编辑后重新判定

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskReviewTest.java::currentReviewerOnlyStateMachine
  - [ ] pandora_server/src/com/pandora/server/tests/TaskLifecycleContractTest.java::responsibleStateMatrix
- Assertion scope: 计划断言：当前负责人重新判定；本人是当前审核人时即时通过，否则回到待审核；不再按操作者职位免审
- Coverage note: 本次新增/改写的断言；计划扩展现有测试类或新增同名方法，方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 职位变化不追溯既有状态

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskReviewTest.java::currentReviewerOnlyStateMachine
  - [ ] pandora_server/src/com/pandora/server/tests/TaskLifecycleContractTest.java::responsibleStateMatrix
- Assertion scope: 计划断言：该任务既有状态保持不变；只有未完成且未归档任务的失效负责人才触发顺延，之后的重新提交、实际编辑或权限修正按变化后的当前事实重算

#### Scenario: 关联人与标签变更同样重新判定

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskReviewTest.java::currentReviewerOnlyStateMachine
  - [ ] pandora_server/src/com/pandora/server/tests/TaskLifecycleContractTest.java::responsibleStateMatrix
- Assertion scope: 计划断言：写入成功后按当前审核人重新判定；本人是审核人则即时通过，否则进入待审核
- Coverage note: 本次新增/改写的断言；计划扩展现有测试类或新增同名方法，方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 原样重放不触发重新判定

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskReviewTest.java::currentReviewerOnlyStateMachine
  - [ ] pandora_server/src/com/pandora/server/tests/TaskLifecycleContractTest.java::responsibleStateMatrix
- Assertion scope: 计划断言：按幂等成功处理，不触发重新提交判定，也不改变任务状态或通知
- Coverage note: 本次新增/改写的断言；计划扩展现有测试类或新增同名方法，方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 待关闭任务拒绝编辑类动作

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskReviewTest.java::currentReviewerOnlyStateMachine
  - [ ] pandora_server/src/com/pandora/server/tests/TaskLifecycleContractTest.java::responsibleStateMatrix
- Assertion scope: 计划断言：返回 `STATE_CONFLICT`，任务内容、关联人、标签、状态与完成时间均不变；审核仍可由当前审核人接受或驳回
- Coverage note: 本次新增/改写的断言；计划扩展现有测试类或新增同名方法，方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 已关闭任务是生命周期终点

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskReviewTest.java::currentReviewerOnlyStateMachine
  - [ ] pandora_server/src/com/pandora/server/tests/TaskLifecycleContractTest.java::responsibleStateMatrix
- Assertion scope: 计划断言：拒绝请求并保持已完成，负责人、内容、完成时间、关联关系、标签和历史均不变

#### Scenario: 已完成即逻辑删除终点且保留记录

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskReviewTest.java::currentReviewerOnlyStateMachine
  - [ ] pandora_server/src/com/pandora/server/tests/TaskLifecycleContractTest.java::responsibleStateMatrix
- Assertion scope: 计划断言：任务按已完成状态和当前查看权限正常读取；再次删除被拒绝，不设置删除标记、不停用关联、不清空个人名单顺序

- Coverage note: 计划方法与本轮修正规则对应，尚未实现；实现时核对完整前置与断言。

#### Scenario: 并发状态变化按锁内当前状态判定

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskReviewTest.java::currentReviewerOnlyStateMachine
  - [ ] pandora_server/src/com/pandora/server/tests/TaskLifecycleContractTest.java::responsibleStateMatrix
- Assertion scope: 计划断言：按锁内当前状态判定，已完成或其他不可编辑状态返回 `STATE_CONFLICT`；完成不返回任务已删除，也不把负责人顺延到完成之后

#### Scenario: 重判条件更新失败整体回滚

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskReviewTest.java::currentReviewerOnlyStateMachine
  - [ ] pandora_server/src/com/pandora/server/tests/TaskLifecycleContractTest.java::responsibleStateMatrix
- Assertion scope: 计划断言：整次编辑返回 `STATE_CONFLICT`，内容、关联人、标签及同事务审核/通知回滚，不留下半写
- Coverage note: 本次新增/改写的断言；计划扩展现有测试类或新增同名方法，方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 最高层不因职位免审

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskReviewTest.java::currentReviewerOnlyStateMachine
  - [ ] pandora_server/src/com/pandora/server/tests/TaskLifecycleContractTest.java::responsibleStateMatrix
- Assertion scope: 计划断言：不再因职位层级自动免审；仅当其就是当前解析出的审核人时即时自审通过，否则仍进入或保持待审核
- Coverage note: 本次新增/改写的断言；计划扩展现有测试类或新增同名方法，方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 最高层编辑待审核任务按当前审核人判定

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskReviewTest.java::currentReviewerOnlyStateMachine
  - [ ] pandora_server/src/com/pandora/server/tests/TaskLifecycleContractTest.java::responsibleStateMatrix
- Assertion scope: 计划断言：转为进行中并发布自动通过结果、失效旧开放请求；不是当前审核人则保持待审核，旧请求不因此结案
- Coverage note: 本次新增/改写的断言；计划扩展现有测试类或新增同名方法，方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

### Requirement: 我的任务按当前负责人与有效关联过滤

#### Scenario: 我的任务只含当前负责人或有效关联

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::taskListMineAndArchiveBoundary
  - [ ] pandora_server/src/com/pandora/server/tests/TaskPermissionPersonScopeTest.java::viewAnchorAndArchiveFilter
- Assertion scope: 计划断言：列表只出现本人当前负责或作为有效关联且当前可查看的未归档任务；仅历史创建但不负责、不关联的任务不出现，分页 total 与列表同源
- Coverage note: 本次新增/改写的断言；计划扩展现有测试类或新增同名方法，方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 组合条件与总数同源

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::taskListMineAndArchiveBoundary
  - [ ] pandora_server/src/com/pandora/server/tests/TaskPermissionPersonScopeTest.java::viewAnchorAndArchiveFilter
- Assertion scope: 计划断言：后续页沿用同一组条件直到末页，无重复记录，总数与取页由服务端同一结果判定
- Coverage note: 本次新增/改写的断言；计划扩展现有测试类或新增同名方法，方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 不提供参数时行为不变

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::taskListMineAndArchiveBoundary
  - [ ] pandora_server/src/com/pandora/server/tests/TaskPermissionPersonScopeTest.java::viewAnchorAndArchiveFilter
- Assertion scope: 计划断言：仍按既有查看范围返回可查看任务，不因本次负责人模型扩大普通集合
- Coverage note: 本次新增/改写的断言；计划扩展现有测试类或新增同名方法，方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 我的任务可叠加创建人与负责人筛选

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::mineAndIdentityFiltersSharePaginationPredicate
- Assertion scope: 计划断言：在本人当前负责或有效关联且可见的集合内按历史创建人与当前负责人继续取交集，分页和 total 同源；eventType 仍返回 400，不因允许筛选恢复历史创建人权限
- Coverage note: 计划方法，尚未实现；覆盖本场景的触发条件与结果断言。

#### Scenario: 历史创建人不再入选

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::taskListMineAndArchiveBoundary
  - [ ] pandora_server/src/com/pandora/server/tests/TaskPermissionPersonScopeTest.java::viewAnchorAndArchiveFilter
- Assertion scope: 计划断言：该任务不出现在其“我的任务”、个人十大候选或普通任务集合中，除非其通过当前部门组织锚点另行获得查看权
- Coverage note: 本次新增/改写的断言；计划扩展现有测试类或新增同名方法，方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

## backend--task-history

### Requirement: 成功任务操作记录完整版本

#### Scenario: 首次成功写入与后续修改

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskHistoryMysqlTest.java::versionSnapshotsOwnershipFacts
- Assertion scope: 计划断言：保存各次完整结果，后续版本递增，旧版本不被修改；启用前缺失版本不补造

#### Scenario: 添加及移除后重加记录顺序

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskHistoryMysqlTest.java::versionSnapshotsOwnershipFacts
- Assertion scope: 计划断言：对应版本分别记录 B/A 与 A/B，详情和首标签主色遵循各版本顺序，不按标签 id 排序

#### Scenario: 版本记录当前归属事实

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskHistoryMysqlTest.java::versionSnapshotsOwnershipFacts
  - [ ] pandora_server/src/com/pandora/server/tests/TaskHistoryMysqlTest.java::responsibleSuccessionAppendsExactlyOneVersion
- Assertion scope: 计划断言：版本快照记录当时的 `department_id`、`creator_id`、`responsible_user_id` 与状态；每次实际顺延在同一事务只追加一个不可变版本，旧版本完整保留；重复/并发修正未再次改变负责人不追加，失败回滚新增版本；已完成或归档任务不因修正追加版本，不把旧版本字段回写到当前任务
- Coverage note: responsibleSuccessionAppendsExactlyOneVersion 为待实现方法，需覆盖首次顺延、重复/并发修正、版本追加失败回滚及已完成/归档跳过，未执行。

#### Scenario: 旧版本缺字段不推造

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskHistoryMysqlTest.java::versionSnapshotsOwnershipFacts
- Assertion scope: 计划断言：返回未知/空历史值并标记，不按当前任务、创建人或组织关系臆造旧快照

### Requirement: 恢复生成新版本并原子审计

#### Scenario: 恢复不带关系

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskHistoryMysqlTest.java::restorePreservesCurrentOwnershipAndStatus
- Assertion scope: 计划断言：当前关联人/标签保留，仅恢复可编辑内容，产生新版本与原格式系统日志；部门、创建者、创建时间与负责人保持当前值

#### Scenario: 无效关系与并发

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskHistoryMysqlTest.java::restorePreservesCurrentOwnershipAndStatus
- Assertion scope: 计划断言：明确提示并不修改任何任务、关系或版本，取消失效项对应勾选或刷新后可重试

#### Scenario: 恢复标签顺序与任务主色

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskHistoryMysqlTest.java::restorePreservesCurrentOwnershipAndStatus
- Assertion scope: 计划断言：恢复后为 B/A 且主色取 B，产生新版本；异常时原子回滚当前顺序和其他写入

#### Scenario: 恢复不覆盖归属与状态

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskHistoryMysqlTest.java::restorePreservesCurrentOwnershipAndStatus
- Assertion scope: 计划断言：请求被拒绝或整单不采用；当前部门、创建人、负责人、状态和完成时间保持不变，恢复本身不写这些列

#### Scenario: 非当前负责人管理员只读

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskHistoryMysqlTest.java::restorePreservesCurrentOwnershipAndStatus
- Assertion scope: 计划断言：历史可读但恢复返回无权/只读，不因管理员身份或关联人身份绕过唯一维护主体

#### Scenario: 恢复后的审核仅按现行状态机

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskHistoryMysqlTest.java::restorePreservesCurrentOwnershipAndStatus
- Assertion scope: 计划断言：按实际操作者与当前唯一审核人执行既有审核/通知合同，状态变化只能由该合同产生；不把旧版本状态当作目标状态，也不因恢复自动通过或新建人工转交

#### Scenario: 归档历史使用独立只读查询

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskHistoryMysqlTest.java::archiveHistoryUsesDedicatedReadOnlyGetter
- Assertion scope: 计划断言：归档阅读只走管理员独立只读 getter，不触发版本记录、恢复、审核或通知；普通恢复 getter 取不到归档任务，任务、版本与负责人保持不变
- Coverage note: 计划方法，尚未实现；覆盖归档历史读取及旧链接恢复拒绝。


## backend--task-user

### Requirement: 首页公司十大任务按业务时区与截止时间读取

#### Scenario: 身份只取当前登录用户

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::upcomingHomeUsesInProgressState
- Assertion scope: 计划断言：服务端按凭据解析当前用户并只查询该用户的有效关联，忽略任何客户端自报用户标识
- Coverage note: 计划方法，尚未实现；核对完成不构成独立删除及共用访问资格。

#### Scenario: 业务时区跨日边界

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::upcomingHomeUsesInProgressState
- Assertion scope: 计划断言：十五日任务被排除，十六日零点与十七日任务入选
- Coverage note: 计划方法，尚未实现；核对完成不构成独立删除及共用访问资格。

#### Scenario: 今天已过的时刻仍属于今天

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::upcomingHomeUsesInProgressState
- Assertion scope: 计划断言：该任务仍出现在公司十大任务中，不因时刻已过被排除
- Coverage note: 计划方法，尚未实现；核对完成不构成独立删除及共用访问资格。

#### Scenario: 进行中按截止时间排序

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::upcomingHomeUsesInProgressState
- Assertion scope: 计划断言：只返回进行中任务，按截止时间与 id 排序；状态筛选发生在截取前十条之前
- Coverage note: 计划方法，尚未实现；核对完成不构成独立删除及共用访问资格。

#### Scenario: 超过十条先过滤排序再截断

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::upcomingHomeUsesInProgressState
- Assertion scope: 计划断言：先排除不合格任务并排序，再返回最早的十条，不因先截断而漏掉合格任务
- Coverage note: 计划方法，尚未实现；核对完成不构成独立删除及共用访问资格。

#### Scenario: 不足十条返回实际条数

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::upcomingHomeUsesInProgressState
- Assertion scope: 计划断言：返回两条真实任务，不补足十条
- Coverage note: 计划方法，尚未实现；核对完成不构成独立删除及共用访问资格。

#### Scenario: 无效关联、删除任务与无权限均排除

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::upcomingHomeUsesInProgressState
- Assertion scope: 计划断言：这些任务均不出现在公司十大任务中
- Coverage note: 计划方法，尚未实现；核对完成不构成独立删除及共用访问资格。

#### Scenario: 原左下接口语义不变

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::upcomingHomeUsesInProgressState
- Assertion scope: 计划断言：旧接口仍按四键排序返回本人关联任务，右上仅返回按截止时间与 id 排序的进行中任务；首页左下使用本人手选名单
- Coverage note: 计划方法，尚未实现；核对完成不构成独立删除及共用访问资格。

### Requirement: 任务用户关系记录两端标识

#### Scenario: 两端可识别

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskUserServiceTest.java::relationSourceWithoutNormalTakeover
- Assertion scope: 计划断言：能确定其任务、关联用户与来源，任务的创建者和当前负责人仍由任务记录表达，不把关联人当作负责人

### Requirement: 关系写入不能绕过任务审核

#### Scenario: 无权限修改关联

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskUserServiceTest.java::responsibleOnlyRelationWrite
  - [ ] pandora_server/src/com/pandora/server/tests/TaskUserRelationBoundaryTest.java::relationWriteReviewBoundary
- Assertion scope: 计划断言：拒绝变更，任务和已有关系均保持不变；有效关联人、审核人、历史创建人或管理员身份本身不放行

#### Scenario: 关联写入失败

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskUserServiceTest.java::responsibleOnlyRelationWrite
  - [ ] pandora_server/src/com/pandora/server/tests/TaskUserRelationBoundaryTest.java::relationWriteReviewBoundary
- Assertion scope: 计划断言：该次任务及关系创建整体失败，不留下只创建任务或部分关系的结果

#### Scenario: 关联人实际变化触发重判

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskUserServiceTest.java::responsibleOnlyRelationWrite
  - [ ] pandora_server/src/com/pandora/server/tests/TaskUserRelationBoundaryTest.java::relationWriteReviewBoundary
- Assertion scope: 计划断言：关联关系写入与任务状态重判在同一事务内完成；负责人本人是当前审核人则即时通过，否则进入待审核

#### Scenario: 关联人原样重放不触发重判

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskUserServiceTest.java::responsibleOnlyRelationWrite
  - [ ] pandora_server/src/com/pandora/server/tests/TaskUserRelationBoundaryTest.java::relationWriteReviewBoundary
- Assertion scope: 计划断言：按幂等成功处理，不触发任务重新判定，任务状态保持不变

### Requirement: 关联人替换独立于任务内容写入

#### Scenario: 仅替换关联人不提交内容

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskUserApiTest.java::assigneeReplacementIndependentOfContent
- Assertion scope: 计划断言：只调用 `PUT /api/tasks/{taskId}/assignees`，返回状态由当前审核人解析决定，原样重放时保持提交前状态

#### Scenario: 关联人写入不授予审核资格

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskUserApiTest.java::assigneeReplacementIndependentOfContent
- Assertion scope: 计划断言：该关联事实本身不授予审核或编辑资格；若同一次替换实际改变了进行中任务的关联人集合，任务状态按当前审核人规则重新判定，审核资格仍由动态审核人规则决定

#### Scenario: 关联人变化后响应返回重判状态

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskUserApiTest.java::assigneeReplacementIndependentOfContent
- Assertion scope: 计划断言：响应返回更新后的关联人集合和 `PENDING_REVIEW` 状态，任务内容、部门、负责人与起止时间不被该请求改写

### Requirement: 任务完成与人事变化不删除关联

#### Scenario: 任务完成保留关联与顺序

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskUserRelationBoundaryTest.java::completionPreservesAssociationsAndOrder
- Assertion scope: 计划断言：原任务、全部关联及 displayOrder 保留，负责人固定为完成时值；按现有权限和状态筛选读取，不额外停用关系

- Coverage note: 计划方法与本轮修正规则对应，尚未实现；实现时核对完整前置与断言。

#### Scenario: 用户离职联动失效

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskUserRelationBoundaryTest.java::relationLifecycleOnDeleteAndLeave
- Assertion scope: 计划断言：其任务关系行与展示顺序保留，但该用户不再因关系取得查看或编辑权；任务按负责人有效性判断是否触发顺延，关联人不自动接替负责人

- Coverage note: 计划方法与本轮修正规则对应，尚未实现；实现时核对完整前置与断言。

#### Scenario: 外部权限矩阵直接变更

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskUserRelationBoundaryTest.java::relationLifecycleOnDeleteAndLeave
- Assertion scope: 计划断言：系统在受影响用户下一次业务读取前按当前事实重新判定，不依赖关系行上的静态失效标记，也不承诺外部 SQL 修改后立即同事务触发

- Coverage note: 计划方法与本轮修正规则对应，尚未实现；实现时核对完整前置与断言。

#### Scenario: 保留关联随当前资格恢复

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskUserServiceTest.java::retainedAssociationRegainsEligibilityWithoutReassignment
- Assertion scope: 计划断言：既有关系与顺序继续生效，无须重新关联；只恢复该关联提供的查看锚点，不恢复已顺延的任务负责人或编辑权
- Coverage note: 计划方法，尚未实现；覆盖本场景的触发条件与结果断言。

#### Scenario: 显式重新关联可恢复

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskUserRelationBoundaryTest.java::relationLifecycleOnDeleteAndLeave
- Assertion scope: 计划断言：同一被显式移除的关系行可恢复，展示顺序初始为空；归档任务因普通 getter 排除而不能重新关联；此操作不改变任务负责人

- Coverage note: 计划方法与本轮修正规则对应，尚未实现；实现时核对完整前置与断言。

#### Scenario: 显式移除不因人事恢复

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskUserServiceTest.java::explicitRemovalDoesNotReactivateOnPersonnelChange
- Assertion scope: 计划断言：已显式失效的关联不自动恢复；若无其他有效查看锚点，须由当前负责人在可编辑状态下显式重新关联
- Coverage note: 计划方法，尚未实现；覆盖本场景的触发条件与结果断言。

### Requirement: 待验收与已完成任务仅在人工入口禁止关联替换

#### Scenario: 待关闭替换关联人

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskUserRelationBoundaryTest.java::frozenStatesAndArchiveGetters
- Assertion scope: 计划断言：返回状态冲突，关联人与顺序保持不变；待验收的系统顺延不写关联；已完成跳过顺延；归档不插入管理员关联，任务不进入普通 getter

### Requirement: 任务关联人只读且负责人顺延不写关联

#### Scenario: 关联人不能编辑

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskPermissionTest.java::assigneeReadOnlyNoEdit
  - [ ] pandora_server/src/com/pandora/server/tests/TaskUserServiceTest.java::successionDoesNotWriteTaskUser
- Assertion scope: 计划断言：服务端按当前唯一维护主体拒绝，任务、关联与通知不变

#### Scenario: 跨部门关联不产生查看路径

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskPermissionTest.java::assigneeReadOnlyNoEdit
  - [ ] pandora_server/src/com/pandora/server/tests/TaskUserServiceTest.java::successionDoesNotWriteTaskUser
- Assertion scope: 计划断言：关系行按显式关联合同保留，但该关联身份不增加查看锚点；若该用户另为有效负责人或另有部门组织锚点，仍可按独立锚点查看

#### Scenario: 顺延不新增普通关联

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskPermissionTest.java::assigneeReadOnlyNoEdit
  - [ ] pandora_server/src/com/pandora/server/tests/TaskUserServiceTest.java::successionDoesNotWriteTaskUser
- Assertion scope: 计划断言：不新增普通 `task_user` 行，原有关系不变；查看权只来自新负责人人员锚点和部门组织锚点

#### Scenario: 创建人历史关联不授权

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskPermissionTest.java::assigneeReadOnlyNoEdit
  - [ ] pandora_server/src/com/pandora/server/tests/TaskUserServiceTest.java::successionDoesNotWriteTaskUser
- Assertion scope: 计划断言：不被视为当前有效关联人，不自动补回关系，不因历史关联获得查看/编辑

#### Scenario: 原负责人返回不恢复维护身份

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskUserServiceTest.java::returningFormerResponsibleRequiresExplicitAssociation
- Assertion scope: 计划断言：不恢复原负责人身份，也不自动新增其关联；当前负责人可在任务可编辑时手动将其加入关联人，加入后仅提供查看锚点
- Coverage note: 计划方法，尚未实现；覆盖本场景的触发条件与结果断言。

### Requirement: 归档关联保留且仅由独立只读查询访问

#### Scenario: 归档任务关联不可写

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskUserServiceTest.java::archivePreservesOriginalAssociations
  - [ ] pandora_server/src/com/pandora/server/tests/TaskUserRelationBoundaryTest.java::archiveRelationReadOnly
- Assertion scope: 计划断言：普通 getter 不返回该任务，各写操作均不执行，原关联与顺序保持不变；不新增个人偏好专用的归档授权分支

#### Scenario: 归档不建立管理员关联

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskUserServiceTest.java::archiveDoesNotWriteTaskUserRows
- Assertion scope: 计划断言：task_user 行数、用户集合、来源及展示顺序完全不因归档改变，不插入管理员行；管理员只读访问不依赖 task_user 关系
- Coverage note: 计划方法，尚未实现；覆盖本场景的触发条件与结果断言。

#### Scenario: 管理员只读不补普通关联

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskUserServiceTest.java::archivePreservesOriginalAssociations
  - [ ] pandora_server/src/com/pandora/server/tests/TaskUserRelationBoundaryTest.java::archiveRelationReadOnly
- Assertion scope: 计划断言：仅通过独立归档 getter 读取既有关联及历史，不调用关联写入、顺延或通知工作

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

## frontend--admin-organization

### Requirement: 组织架构以树形结构呈现

#### Scenario: 部门下展示团队

- Test/check:
  - [ ] pandora_actions/test/admin/organization/admin_organization_page_test.dart::负责人槽成员栈用户池拖拽
- Assertion scope: 计划断言：团队位于其所属部门节点下，部门与团队分别展示负责人槽、普通成员栈与真实当前成员；候选池与顶层只读区可见

### Requirement: 组织维护按横向组织范围限制

#### Scenario: 前端不能绕过后端资格

- Test/check:
  - [ ] pandora_actions/test/admin/organization/organization_controller_test.dart::组织事实与负责人调任
- Assertion scope: 计划断言：后端仍按相同范围与矩阵拒绝，不以拖拽可用性或按钮可见性作为唯一权限控制

#### Scenario: 部门老总维护本部门团队及负责人

- Test/check:
  - [ ] pandora_actions/test/admin/organization/organization_controller_test.dart::组织事实与负责人调任
- Assertion scope: 计划断言：在职位权限和源/目标范围允许时提供并执行操作，其他部门不提供

#### Scenario: 部门老总维护本部门普通成员

- Test/check:
  - [ ] pandora_actions/test/admin/organization/organization_controller_test.dart::组织事实与负责人调任
- Assertion scope: 计划断言：在职位权限允许时写入该用户部门归属，不匹配团队与领导槽同事务释放

#### Scenario: 部门老总维护本部门团队成员

- Test/check:
  - [ ] pandora_actions/test/admin/organization/organization_controller_test.dart::组织事实与负责人调任
- Assertion scope: 计划断言：在职位权限允许时写入团队与部门归属，不因团队另有负责人而被额外拒绝

#### Scenario: 部门老总越出本部门被拒绝

- Test/check:
  - [ ] pandora_actions/test/admin/organization/organization_controller_test.dart::组织事实与负责人调任
- Assertion scope: 计划断言：不提供对应入口，操作不能成功

#### Scenario: 团队长维护本团队成员

- Test/check:
  - [ ] pandora_actions/test/admin/organization/organization_controller_test.dart::组织事实与负责人调任
- Assertion scope: 计划断言：可把用户拖入或移出团队成员栈，不能创建团队、任命团队负责人或改变团队所属部门

#### Scenario: 团队长修改本人负责团队名称

- Test/check:
  - [ ] pandora_actions/test/admin/organization/organization_controller_test.dart::组织事实与负责人调任
- Assertion scope: 计划断言：提供独立名称修改入口并保存名称，不能同时创建团队、任命负责人或改变所属部门

#### Scenario: 团队长不能修改其他团队名称

- Test/check:
  - [ ] pandora_actions/test/admin/organization/organization_controller_test.dart::组织事实与负责人调任
- Assertion scope: 计划断言：不提供入口，操作不能成功

#### Scenario: 查看范围大于维护范围

- Test/check:
  - [ ] pandora_actions/test/admin/organization/organization_controller_test.dart::组织事实与负责人调任
- Assertion scope: 计划断言：组织树仍按查看权限呈现这些节点，只限制拖拽与编辑动作，不因任命区仅服务本部门而隐藏其他可见节点

### Requirement: 负责人字段可暂不指定

#### Scenario: 创建或修改组织时留空负责人

- Test/check:
  - [ ] pandora_actions/test/admin/organization/organization_policy_test.dart::负责人槽与合法调任
- Assertion scope: 计划断言：请求不携带负责人并保存成功，负责人显示未任命；随后可经独立负责人命令任命或保持为空

#### Scenario: 指定负责人仍严格校验

- Test/check:
  - [ ] pandora_actions/test/admin/organization/organization_policy_test.dart::负责人槽与合法调任
- Assertion scope: 计划断言：拒绝命令或给出对应字段失败，不写入负责人或归属；合法现任负责人可经调任释放原槽后成功

#### Scenario: 旧负责人载荷拒绝

- Test/check:
  - [ ] pandora_actions/test/admin/organization/organization_policy_test.dart::负责人槽与合法调任
- Assertion scope: 计划断言：页面不组装该字段，直接提交也返回 400 `VALIDATION_FAILED(leaderId)`，不静默忽略
- Coverage note: 本次新增/改写的断言；计划扩展现有测试类或新增同名方法，方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

### Requirement: 负责人任命与成员维护遵循部门归属一致性

#### Scenario: 负责人或成员缺少部门归属

- Test/check:
  - [ ] pandora_actions/test/admin/organization/organization_policy_test.dart::负责人槽与合法调任
- Assertion scope: 计划断言：系统在同一事务把部门设为团队所属部门并更新团队、释放旧槽，不显示“缺少部门”阻断合法操作

### Requirement: 组织成员与负责人遵循合法层级

#### Scenario: 部门成员候选只含合法层级

- Test/check:
  - [ ] pandora_actions/test/admin/organization/org_position_admission_test.dart::负责人候选与合法调任
- Assertion scope: 计划断言：管理员、创始人与未知层级不出现，部门老总、团队长与员工按条件展示

#### Scenario: 部门负责人候选只含部门老总

- Test/check:
  - [ ] pandora_actions/test/admin/organization/org_position_admission_test.dart::负责人候选与合法调任
- Assertion scope: 计划断言：合法在职普通人与现任其他负责人可出现并可经任命派生部门老总、释放原槽；管理员、创始人、已离职、未知层级不出现

#### Scenario: 团队成员候选只含合法层级

- Test/check:
  - [ ] pandora_actions/test/admin/organization/org_position_admission_test.dart::负责人候选与合法调任
- Assertion scope: 计划断言：管理员、创始人、已离职与未知层级不出现；现任部门老总可在具备源/目标授权时出现，提示卸任部门槽并派生员工；团队长与员工按条件展示，普通成员槽不保留领导角色

#### Scenario: 团队负责人候选只含团队长

- Test/check:
  - [ ] pandora_actions/test/admin/organization/org_position_admission_test.dart::负责人候选与合法调任
- Assertion scope: 计划断言：合法在职员工、团队长及现任部门老总可出现并可经调任释放原槽后派生团队长；管理员、创始人、已离职、未知层级不出现

#### Scenario: 部门老总兼任团队负责人不构成例外

- Test/check:
  - [ ] pandora_actions/test/admin/organization/org_position_admission_test.dart::负责人候选与合法调任
- Assertion scope: 计划断言：页面提示将释放其部门负责人槽并经调任转为团队长；不得同时保留两个负责人槽，也不作为 400 拒绝

#### Scenario: 管理员不能绕过层级

- Test/check:
  - [ ] pandora_actions/test/admin/organization/org_position_admission_test.dart::负责人候选与合法调任
- Assertion scope: 计划断言：不提供该拖拽目标，提交也不能成功；合法在职普通人或现任负责人可以拖入/调任并派生角色

### Requirement: 组织页维护部门成员关系

#### Scenario: 管理员补全部门与团队闭环

- Test/check:
  - [ ] pandora_actions/test/admin/organization/admin_organization_page_test.dart::负责人槽成员栈用户池拖拽
  - [ ] pandora_actions/test/admin/organization/organization_controller_test.dart::组织事实与负责人调任
- Assertion scope: 计划断言：用户先有部门、后有团队，团队部门与用户部门一致，页面人数与领导槽刷新

#### Scenario: 管理员移除部门成员

- Test/check:
  - [ ] pandora_actions/test/admin/organization/admin_organization_page_test.dart::负责人槽成员栈用户池拖拽
  - [ ] pandora_actions/test/admin/organization/organization_controller_test.dart::组织事实与负责人调任
- Assertion scope: 计划断言：该用户部门与团队归属清空、领导槽释放，其它组织与用户资料不变

#### Scenario: 部门老总维护本部门普通成员

- Test/check:
  - [ ] pandora_actions/test/admin/organization/admin_organization_page_test.dart::负责人槽成员栈用户池拖拽
  - [ ] pandora_actions/test/admin/organization/organization_controller_test.dart::组织事实与负责人调任
- Assertion scope: 计划断言：在职位权限允许时提供对应入口并完成维护，不因目标是普通成员而额外拒绝

#### Scenario: 部门老总不能维护其他部门

- Test/check:
  - [ ] pandora_actions/test/admin/organization/admin_organization_page_test.dart::负责人槽成员栈用户池拖拽
  - [ ] pandora_actions/test/admin/organization/organization_controller_test.dart::组织事实与负责人调任
- Assertion scope: 计划断言：不提供对应拖拽目标，操作不能成功

#### Scenario: 团队长不出现部门关系写入口

- Test/check:
  - [ ] pandora_actions/test/admin/organization/admin_organization_page_test.dart::负责人槽成员栈用户池拖拽
  - [ ] pandora_actions/test/admin/organization/organization_controller_test.dart::组织事实与负责人调任
- Assertion scope: 计划断言：不提供部门拖拽或移除入口，仅保留本人负责团队的成员维护入口

### Requirement: 成员候选按身份与真实关系筛选

#### Scenario: 按身份选择团队成员

- Test/check:
  - [ ] pandora_actions/test/admin/organization/org_position_admission_test.dart::负责人候选与合法调任
- Assertion scope: 计划断言：列表只显示符合当前筛选、合法层级且满足部门与负责范围的人员；未知层级与不合法人员不出现

#### Scenario: 搜索与筛选仍先排除不合格职位

- Test/check:
  - [ ] pandora_actions/test/admin/organization/org_position_admission_test.dart::负责人候选与合法调任
- Assertion scope: 计划断言：结果仍不包含目标组织层级不允许的人员，管理员和创始人不出现在可拖入候选

#### Scenario: 管理员也不能扩大候选

- Test/check:
  - [ ] pandora_actions/test/admin/organization/org_position_admission_test.dart::负责人候选与合法调任
- Assertion scope: 计划断言：管理员与创始人同样不出现；现任其他负责人若层级可调任则显示并明确释放原槽

### Requirement: 部门成员关系移除遵循团队一致性

#### Scenario: 移除仍负责团队的用户部门关系

- Test/check:
  - [ ] pandora_actions/test/admin/organization/admin_organization_page_test.dart::负责人槽成员栈用户池拖拽
  - [ ] pandora_actions/test/admin/organization/organization_controller_test.dart::组织事实与负责人调任
- Assertion scope: 计划断言：系统清空其团队负责人槽与团队归属，写入新部门；页面展示成功、新归属与空领导槽

#### Scenario: 移除仍加入团队的用户部门关系

- Test/check:
  - [ ] pandora_actions/test/admin/organization/admin_organization_page_test.dart::负责人槽成员栈用户池拖拽
  - [ ] pandora_actions/test/admin/organization/organization_controller_test.dart::组织事实与负责人调任
- Assertion scope: 计划断言：系统同时清空团队归属并保留新部门，不显示为失败

### Requirement: 团队成员候选来自真实部门成员

#### Scenario: 只显示部门内合法候选人

- Test/check:
  - [ ] pandora_actions/test/admin/organization/org_position_admission_test.dart::负责人候选与合法调任
- Assertion scope: 计划断言：候选为目标合法且可维护人员，排除管理员、创始人、已离职与未知层级；现任部门老总仅在源/目标授权时显示并提示卸任派生员工；已在其他团队者标记为将替换原团队

#### Scenario: 缺少部门归属的指引

- Test/check:
  - [ ] pandora_actions/test/admin/organization/org_position_admission_test.dart::负责人候选与合法调任
- Assertion scope: 计划断言：系统在同一事务设置团队所属部门，页面不显示“先补部门”阻断；若层级不合法则拒绝并说明

### Requirement: 组织操作按职位权限共同判定

#### Scenario: 修改名称不改变负责人

- Test/check:
  - [ ] pandora_actions/test/admin/organization/organization_policy_test.dart::组织范围与职位权限共同判定
  - [ ] pandora_actions/test/admin/organization/organization_controller_test.dart::负责人合法调任释放原槽
- Assertion scope: 计划断言：团队负责人与所属部门保持不变，且不因此取得任命负责人或创建团队的资格

#### Scenario: 部门老总修改本人负责部门

- Test/check:
  - [ ] pandora_actions/test/admin/organization/organization_policy_test.dart::组织范围与职位权限共同判定
  - [ ] pandora_actions/test/admin/organization/organization_controller_test.dart::负责人合法调任释放原槽
- Assertion scope: 计划断言：在职位权限允许时提供并执行该修改，负责人任命按槽位与层级规则；其他部门不提供

#### Scenario: 部门老总不能创建或删除部门

- Test/check:
  - [ ] pandora_actions/test/admin/organization/organization_policy_test.dart::组织范围与职位权限共同判定
  - [ ] pandora_actions/test/admin/organization/organization_controller_test.dart::负责人合法调任释放原槽
- Assertion scope: 计划断言：不提供创建或物理删除入口；逻辑删除即归档仅由符合资格的管理员/创始人执行

#### Scenario: 组织范围与职位权限共同判定

- Test/check:
  - [ ] pandora_actions/test/admin/organization/organization_policy_test.dart::组织范围与职位权限共同判定
  - [ ] pandora_actions/test/admin/organization/organization_controller_test.dart::负责人合法调任释放原槽
- Assertion scope: 计划断言：该操作不可用，两项条件必须同时满足

#### Scenario: 组织范围不改写其他资源权限

- Test/check:
  - [ ] pandora_actions/test/admin/organization/organization_policy_test.dart::组织范围与职位权限共同判定
  - [ ] pandora_actions/test/admin/organization/organization_controller_test.dart::负责人合法调任释放原槽
- Assertion scope: 计划断言：任务、日志等资源仍按各自既有权限判定，不因组织归属获得或失去跨部门权限

### Requirement: 组织树与当前节点操作采用清晰主从布局

#### Scenario: 选择团队并任命负责人

- Test/check:
  - [ ] pandora_actions/test/admin/organization/admin_organization_responsive_test.dart::组织树详情与用户池主从布局
- Assertion scope: 计划断言：当前团队明确，详情与任命表单保持连贯，字段、校验反馈及确认和取消动作可访问，不挤入额外窄栏或覆盖其他内容

#### Scenario: 工作区变窄或文字放大

- Test/check:
  - [ ] pandora_actions/test/admin/organization/admin_organization_responsive_test.dart::组织树详情与用户池主从布局
- Assertion scope: 计划断言：布局调整为可用的堆叠或独立编辑承载区，所选节点和浏览位置保留，不出现控件重叠或文字按钮被裁切

### Requirement: 组织与人员上下文双向进入并刷新

#### Scenario: 人员详情进入部门成员维护

- Test/check:
  - [ ] pandora_actions/test/admin/organization/admin_membership_router_flow_test.dart::组织人员上下文双向刷新
  - [ ] pandora_actions/test/admin/organization/admin_organization_page_test.dart::人员详情进入与返回
- Assertion scope: 计划断言：组织页直接选中该部门并提示当前用户，返回人员详情后归属重新读取

#### Scenario: 组织成员进入人员详情

- Test/check:
  - [ ] pandora_actions/test/admin/organization/admin_membership_router_flow_test.dart::组织人员上下文双向刷新
  - [ ] pandora_actions/test/admin/organization/admin_organization_page_test.dart::人员详情进入与返回
- Assertion scope: 计划断言：人员页直接打开该用户详情，而非列表默认首位

#### Scenario: 切换会话或返回

- Test/check:
  - [ ] pandora_actions/test/admin/organization/admin_membership_router_flow_test.dart::组织人员上下文双向刷新
  - [ ] pandora_actions/test/admin/organization/admin_organization_page_test.dart::人员详情进入与返回
- Assertion scope: 计划断言：旧响应不得覆盖新上下文，页面显示当前真实状态或明确说明

### Requirement: 负责人缺部门的可恢复错误

#### Scenario: 管理员修复负责人部门归属后再次提交

- Test/check:
  - [ ] pandora_actions/test/admin/organization/admin_organization_page_test.dart::负责人缺部门历史修复与合法移动
  - [ ] pandora_actions/test/admin/organization/organization_controller_test.dart::合法移动同步部门与槽释放
- Assertion scope: 计划断言：页面保留原表单并显示冲突，重新读取真实负责人槽后再次提交；不读取或修复旧关系行，也不自动重试原命令

#### Scenario: 无权限不提供恢复

- Test/check:
  - [ ] pandora_actions/test/admin/organization/admin_organization_page_test.dart::负责人缺部门历史修复与合法移动
  - [ ] pandora_actions/test/admin/organization/organization_controller_test.dart::合法移动同步部门与槽释放
- Assertion scope: 计划断言：只显示原校验失败与字段，不显示旧关系修正入口

#### Scenario: 层级不合法不提供恢复

- Test/check:
  - [ ] pandora_actions/test/admin/organization/admin_organization_page_test.dart::负责人缺部门历史修复与合法移动
  - [ ] pandora_actions/test/admin/organization/organization_controller_test.dart::合法移动同步部门与槽释放
- Assertion scope: 计划断言：不显示旧关系修正入口，管理员也不能通过恢复入口绕过授权；现任部门老总的合法调任按负责人命令槽释放流程处理

#### Scenario: 未指定或不存在目标

- Test/check:
  - [ ] pandora_actions/test/admin/organization/admin_organization_page_test.dart::负责人缺部门历史修复与合法移动
  - [ ] pandora_actions/test/admin/organization/organization_controller_test.dart::合法移动同步部门与槽释放
- Assertion scope: 计划断言：不生成人员/部门恢复项，不猜测目标

#### Scenario: 表单异步异常

- Test/check:
  - [ ] pandora_actions/test/admin/organization/admin_organization_page_test.dart::负责人缺部门历史修复与合法移动
  - [ ] pandora_actions/test/admin/organization/organization_controller_test.dart::合法移动同步部门与槽释放
- Assertion scope: 计划断言：页面接住异常并显示统一失败，保留字段与可重试动作，不显示无依据的旧关系修正

### Requirement: 部门成员读取的失败与空结果区分

#### Scenario: 空部门成员

- Test/check:
  - [ ] pandora_actions/test/admin/organization/admin_department_membership_test.dart::空成员与读取失败区分
- Assertion scope: 计划断言：显示暂无成员，不显示失败或重试

#### Scenario: 部门成员读取失败

- Test/check:
  - [ ] pandora_actions/test/admin/organization/admin_department_membership_test.dart::空成员与读取失败区分
- Assertion scope: 计划断言：显示真实失败与重试入口，不把空列表冒充成功，不回退旧关系接口

### Requirement: 组织维护人员字段统一使用职工树

#### Scenario: 团队成员候选仍受限制

- Test/check:
  - [ ] pandora_actions/test/admin/organization/organization_people_lookup_repository_test.dart::槽栈池候选与共享lookup隔离
  - [ ] pandora_actions/test/admin/organization/admin_organization_page_test.dart::负责人槽成员栈用户池拖拽
- Assertion scope: 计划断言：只能拖入目标合法且具备源/目标授权的真实候选；管理员、创始人、已离职/未知层级不出现，现任部门老总显示为可调任并提示卸任派生员工，不能因从其他部门树节点拖入而绕过授权

#### Scenario: 清空可选负责人

- Test/check:
  - [ ] pandora_actions/test/admin/organization/organization_people_lookup_repository_test.dart::槽栈池候选与共享lookup隔离
  - [ ] pandora_actions/test/admin/organization/admin_organization_page_test.dart::负责人槽成员栈用户池拖拽
- Assertion scope: 计划断言：草稿负责人为空，取消则保留原值，最终提交沿用负责人可空与角色释放合同

#### Scenario: 管理端按账号搜索

- Test/check:
  - [ ] pandora_actions/test/admin/organization/organization_people_lookup_repository_test.dart::槽栈池候选与共享lookup隔离
  - [ ] pandora_actions/test/admin/organization/admin_organization_page_test.dart::负责人槽成员栈用户池拖拽
- Assertion scope: 计划断言：仍可找到该候选，确认前后仍遵守原人员范围与草稿规则

#### Scenario: 空候选不能进入选择

- Test/check:
  - [ ] pandora_actions/test/admin/organization/organization_people_lookup_repository_test.dart::槽栈池候选与共享lookup隔离
  - [ ] pandora_actions/test/admin/organization/admin_organization_page_test.dart::负责人槽成员栈用户池拖拽
- Assertion scope: 计划断言：显示空候选说明且拖拽不可用，不打开只剩部门的树，已有可移除标签仍可清空

### Requirement: 组织页只读单值归属与命令写入

#### Scenario: 组织树由单值字段构建

- Test/check:
  - [ ] pandora_actions/test/api_admin/organization/backend_organization_repository_test.dart::loadsSingleAffiliationAndCallsCommands
  - [ ] pandora_actions/test/api_admin/organization/backend_organization_repository_test.dart::leaderToMemberStackSingleCommand
  - [ ] pandora_actions/test/organization_contract_test.dart::noLegacyAffiliationRepositoryCalls
- Assertion scope: 计划断言：部门/团队负责人来自详情，成员来自用户列表 `departmentId/teamId`，不请求旧关系接口；同一用户只出现在其当前单值节点
- Coverage note: 本次新增/改写的断言；计划扩展现有测试类或新增同名方法，方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 部门成员拖拽调用归属命令

- Test/check:
  - [ ] pandora_actions/test/api_admin/organization/backend_organization_repository_test.dart::loadsSingleAffiliationAndCallsCommands
  - [ ] pandora_actions/test/api_admin/organization/backend_organization_repository_test.dart::leaderToMemberStackSingleCommand
  - [ ] pandora_actions/test/organization_contract_test.dart::noLegacyAffiliationRepositoryCalls
- Assertion scope: 计划断言：页面调用部门归属命令，成功后重新读取单值事实；失败保留原树并显示错误，不写旧关系
- Coverage note: 本次新增/改写的断言；计划扩展现有测试类或新增同名方法，方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 团队成员拖拽调用团队命令

- Test/check:
  - [ ] pandora_actions/test/api_admin/organization/backend_organization_repository_test.dart::loadsSingleAffiliationAndCallsCommands
  - [ ] pandora_actions/test/api_admin/organization/backend_organization_repository_test.dart::leaderToMemberStackSingleCommand
  - [ ] pandora_actions/test/organization_contract_test.dart::noLegacyAffiliationRepositoryCalls
- Assertion scope: 计划断言：页面调用团队归属命令，服务端同时派生部门；成功后刷新成员与负责人槽，失败不本地伪造归属
- Coverage note: 本次新增/改写的断言；计划扩展现有测试类或新增同名方法，方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 负责人拖入同组织普通栈

- Test/check:
  - [ ] pandora_actions/test/api_admin/organization/backend_organization_repository_test.dart::loadsSingleAffiliationAndCallsCommands
  - [ ] pandora_actions/test/api_admin/organization/backend_organization_repository_test.dart::leaderToMemberStackSingleCommand
  - [ ] pandora_actions/test/organization_contract_test.dart::noLegacyAffiliationRepositoryCalls
- Assertion scope: 计划断言：页面只发送一条 `PUT /api/users/{userId}/department` 或 `PUT /api/users/{userId}/team`；该命令释放原负责人槽、写直属/团队普通栈、角色员工，页面不先 DELETE leader 再 PUT，也不显示半移动中间态
- Coverage note: 本次新增/改写的断言；计划扩展现有测试类或新增同名方法，方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 负责人槽调用负责人命令

- Test/check:
  - [ ] pandora_actions/test/api_admin/organization/backend_organization_repository_test.dart::loadsSingleAffiliationAndCallsCommands
  - [ ] pandora_actions/test/api_admin/organization/backend_organization_repository_test.dart::leaderToMemberStackSingleCommand
  - [ ] pandora_actions/test/organization_contract_test.dart::noLegacyAffiliationRepositoryCalls
- Assertion scope: 计划断言：页面调用 `PUT/DELETE .../leader`，不修改创建/名称表单的负责人字段；成功后刷新角色与槽位
- Coverage note: 本次新增/改写的断言；计划扩展现有测试类或新增同名方法，方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 降任失败单命令回滚

- Test/check:
  - [ ] pandora_actions/test/api_admin/organization/backend_organization_repository_test.dart::loadsSingleAffiliationAndCallsCommands
  - [ ] pandora_actions/test/api_admin/organization/backend_organization_repository_test.dart::leaderToMemberStackSingleCommand
  - [ ] pandora_actions/test/organization_contract_test.dart::noLegacyAffiliationRepositoryCalls
- Assertion scope: 计划断言：页面恢复原节点、负责人槽与人数，不重试第二次命令、不在客户端拼装 DELETE+PUT，原归属保持不变
- Coverage note: 本次新增/改写的断言；计划扩展现有测试类或新增同名方法，方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 旧接口失败不回退

- Test/check:
  - [ ] pandora_actions/test/api_admin/organization/backend_organization_repository_test.dart::loadsSingleAffiliationAndCallsCommands
  - [ ] pandora_actions/test/api_admin/organization/backend_organization_repository_test.dart::leaderToMemberStackSingleCommand
  - [ ] pandora_actions/test/organization_contract_test.dart::noLegacyAffiliationRepositoryCalls
- Assertion scope: 计划断言：显示明确失败并停止操作，不使用缓存、旧关系表或双写补偿恢复组织树
- Coverage note: 本次新增/改写的断言；计划扩展现有测试类或新增同名方法，方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

### Requirement: 用户池拖拽分配

#### Scenario: 拖入部门与团队

- Test/check:
  - [ ] pandora_actions/test/admin/organization/admin_organization_page_test.dart::负责人槽成员栈用户池拖拽
  - [ ] pandora_actions/test/admin/organization/organization_controller_test.dart::组织事实与负责人调任
- Assertion scope: 计划断言：第一次写入部门，第二次写入团队并保持部门一致，页面显示真实新归属与领导槽

#### Scenario: 拖回用户池

- Test/check:
  - [ ] pandora_actions/test/admin/organization/admin_organization_page_test.dart::负责人槽成员栈用户池拖拽
  - [ ] pandora_actions/test/admin/organization/organization_controller_test.dart::组织事实与负责人调任
- Assertion scope: 计划断言：该用户部门、团队与负责人槽按规则清空，任务按组织事实修正，其它组织不受影响

#### Scenario: 拖拽失败回滚

- Test/check:
  - [ ] pandora_actions/test/admin/organization/admin_organization_page_test.dart::负责人槽成员栈用户池拖拽
  - [ ] pandora_actions/test/admin/organization/organization_controller_test.dart::组织事实与负责人调任
- Assertion scope: 计划断言：本地显示恢复原节点与人数，不把失败显示为已移动或已释放槽位

#### Scenario: 拖拽不扩大权限

- Test/check:
  - [ ] pandora_actions/test/admin/organization/admin_organization_page_test.dart::负责人槽成员栈用户池拖拽
  - [ ] pandora_actions/test/admin/organization/organization_controller_test.dart::组织事实与负责人调任
- Assertion scope: 计划断言：不提供可投放目标，直接调用接口仍被服务端拒绝

### Requirement: 创始人管理员只读区

#### Scenario: 顶层只读展示

- Test/check:
  - [ ] pandora_actions/test/admin/organization/admin_organization_page_test.dart::顶层只读区
- Assertion scope: 计划断言：显示创始人、管理员及真实姓名/账号，不显示拖拽或编辑入口

#### Scenario: 顶层不能被拖拽

- Test/check:
  - [ ] pandora_actions/test/admin/organization/admin_organization_page_test.dart::顶层只读区
- Assertion scope: 计划断言：不提供投放目标，提交也被服务端拒绝

#### Scenario: 区域不授予额外权限

- Test/check:
  - [ ] pandora_actions/test/admin/organization/admin_organization_page_test.dart::顶层只读区
- Assertion scope: 计划断言：不新增任务查看、维护、审核或角色变更授权，任务仍按当前负责人/审核人规则判定

### Requirement: 部门归档树

#### Scenario: 管理员查看归档部门

- Test/check:
  - [ ] pandora_actions/test/admin/organization/admin_organization_page_test.dart::归档树只读任务
  - [ ] pandora_actions/test/admin/organization/organization_controller_test.dart::归档区禁止写与顺延
- Assertion scope: 计划断言：按原组织树显示已删除的部门与组织，并在部门节点列出归档任务及原状态、历史负责人和历史，不在团队节点挂任务

#### Scenario: 归档任务只读

- Test/check:
  - [ ] pandora_actions/test/admin/organization/admin_organization_page_test.dart::归档树只读任务
  - [ ] pandora_actions/test/admin/organization/organization_controller_test.dart::归档区禁止写与顺延
- Assertion scope: 计划断言：只调用归档只读查询并提供阅读，不提供编辑、审核、验收、关联、标签、置顶、排序或转交负责人入口

#### Scenario: 非管理员不可见

- Test/check:
  - [ ] pandora_actions/test/admin/organization/admin_organization_page_test.dart::归档树只读任务
  - [ ] pandora_actions/test/admin/organization/organization_controller_test.dart::归档区禁止写与顺延
- Assertion scope: 计划断言：不显示归档树或任务；服务端凭据校验拒绝查询，不能靠前端显示控制或自报管理员身份放行

#### Scenario: 归档读取不触发自动工作

- Test/check:
  - [ ] pandora_actions/test/admin/organization/admin_organization_page_test.dart::归档树只读任务
  - [ ] pandora_actions/test/admin/organization/organization_controller_test.dart::归档区禁止写与顺延
- Assertion scope: 计划断言：不写任务或关联，不执行负责人顺延、审核重算或通知刷新，不新增通知或补投历史

#### Scenario: 归档清空成员归属

- Test/check:
  - [ ] pandora_actions/test/admin/organization/admin_organization_page_test.dart::归档树只读任务
  - [ ] pandora_actions/test/admin/organization/organization_controller_test.dart::归档区禁止写与顺延
- Assertion scope: 计划断言：该部门及下属团队不再显示当前成员或负责人，包含原离职人员；页面不缓存旧归属

## frontend--admin-personnel

### Requirement: 人员增删仅限管理员

#### Scenario: 管理员增删人员

- Test/check:
  - [ ] pandora_actions/test/admin/personnel/admin_personnel_page_test.dart::角色只读与复职提示
  - [ ] pandora_actions/test/admin/personnel/personnel_detail_controller_test.dart::单值归属与负责人槽
- Assertion scope: 计划断言：系统执行对应生命周期操作并保留记录，归属、任务与通知按服务端当前事实修正

#### Scenario: 非管理员增删人员

- Test/check:
  - [ ] pandora_actions/test/admin/personnel/admin_personnel_page_test.dart::角色只读与复职提示
  - [ ] pandora_actions/test/admin/personnel/personnel_detail_controller_test.dart::单值归属与负责人槽
- Assertion scope: 计划断言：系统拦截该操作，不提供对应入口

### Requirement: 人员归属按授权进入维护入口

#### Scenario: 管理员进入部门维护

- Test/check:
  - [ ] pandora_actions/test/admin/personnel/personnel_membership_flow_test.dart::部门团队维护入口与负责人调任
- Assertion scope: 计划断言：组织页选中该部门并携带该人员上下文，返回后归属刷新

#### Scenario: 团队长进入本人团队

- Test/check:
  - [ ] pandora_actions/test/admin/personnel/personnel_membership_flow_test.dart::部门团队维护入口与负责人调任
- Assertion scope: 计划断言：进入该团队成员栈上下文，不能进入部门维护

#### Scenario: 无权不提供写动作

- Test/check:
  - [ ] pandora_actions/test/admin/personnel/personnel_membership_flow_test.dart::部门团队维护入口与负责人调任
- Assertion scope: 计划断言：只呈现真实归属，不提供部门或团队写入口

#### Scenario: 部门老总维护本部门普通成员

- Test/check:
  - [ ] pandora_actions/test/admin/personnel/personnel_membership_flow_test.dart::部门团队维护入口与负责人调任
- Assertion scope: 计划断言：可进入该部门成员维护，不因目标是普通成员而额外拒绝

#### Scenario: 部门老总维护本部门团队成员

- Test/check:
  - [ ] pandora_actions/test/admin/personnel/personnel_membership_flow_test.dart::部门团队维护入口与负责人调任
- Assertion scope: 计划断言：可进入该团队成员维护，不因团队另有负责人而额外拒绝

#### Scenario: 部门老总不能维护其他部门

- Test/check:
  - [ ] pandora_actions/test/admin/personnel/personnel_membership_flow_test.dart::部门团队维护入口与负责人调任
- Assertion scope: 计划断言：不提供该部门归属写入口

#### Scenario: 人员层级不合法不提供入口

- Test/check:
  - [ ] pandora_actions/test/admin/personnel/personnel_membership_flow_test.dart::部门团队维护入口与负责人调任
- Assertion scope: 计划断言：不提供对应部门或团队写入口，管理员操作时也不例外；现任部门老总进入团队入口时改为提示合法调任释放部门槽

#### Scenario: 组织归属预选排除不合法人员

- Test/check:
  - [ ] pandora_actions/test/admin/personnel/personnel_membership_flow_test.dart::部门团队维护入口与负责人调任
- Assertion scope: 计划断言：目标组织层级不合法的人员不进入可选结果，管理员操作时也不例外；合法现任负责人显示释放原槽提示

### Requirement: 人员资料字段校验与错误反馈

#### Scenario: 身份证位数不足

- Test/check:
  - [ ] pandora_actions/test/admin/personnel/personnel_validation_test.dart::身份证与字段错误
  - [ ] pandora_actions/test/admin/personnel/personnel_form_controller_test.dart::更新本人身份证不冲突
- Assertion scope: 计划断言：该字段旁呈现位数提示，不发起请求

#### Scenario: 身份证号必填

- Test/check:
  - [ ] pandora_actions/test/admin/personnel/personnel_validation_test.dart::身份证与字段错误
  - [ ] pandora_actions/test/admin/personnel/personnel_form_controller_test.dart::更新本人身份证不冲突
- Assertion scope: 计划断言：该字段旁呈现必填提示，不发起请求

#### Scenario: 身份证日期或校验位无效

- Test/check:
  - [ ] pandora_actions/test/admin/personnel/personnel_validation_test.dart::身份证与字段错误
  - [ ] pandora_actions/test/admin/personnel/personnel_form_controller_test.dart::更新本人身份证不冲突
- Assertion scope: 计划断言：该字段旁呈现对应错误，不发起请求

#### Scenario: 邮箱缺少域名点号

- Test/check:
  - [ ] pandora_actions/test/admin/personnel/personnel_validation_test.dart::身份证与字段错误
  - [ ] pandora_actions/test/admin/personnel/personnel_form_controller_test.dart::更新本人身份证不冲突
- Assertion scope: 计划断言：该字段旁呈现格式提示，不发起请求

#### Scenario: 生日选择未来日期

- Test/check:
  - [ ] pandora_actions/test/admin/personnel/personnel_validation_test.dart::身份证与字段错误
  - [ ] pandora_actions/test/admin/personnel/personnel_form_controller_test.dart::更新本人身份证不冲突
- Assertion scope: 计划断言：身份证号字段旁呈现日期无效提示，不发起请求

#### Scenario: 合法证件号推导生日

- Test/check:
  - [ ] pandora_actions/test/admin/personnel/personnel_validation_test.dart::身份证与字段错误
  - [ ] pandora_actions/test/admin/personnel/personnel_form_controller_test.dart::更新本人身份证不冲突
- Assertion scope: 计划断言：表单实时显示该证件号的出生日期，且没有可编辑的日期控件

#### Scenario: 字段错误就近显示且保留草稿

- Test/check:
  - [ ] pandora_actions/test/admin/personnel/personnel_validation_test.dart::身份证与字段错误
  - [ ] pandora_actions/test/admin/personnel/personnel_form_controller_test.dart::更新本人身份证不冲突
- Assertion scope: 计划断言：对应输入项旁显示服务端文案，其余已填内容保留；创建冲突按在岗/离职给出不同下一步

#### Scenario: 更新本人原身份证号不冲突

- Test/check:
  - [ ] pandora_actions/test/admin/personnel/personnel_validation_test.dart::身份证与字段错误
  - [ ] pandora_actions/test/admin/personnel/personnel_form_controller_test.dart::更新本人身份证不冲突
- Assertion scope: 计划断言：表单不显示重复提示、不发起冲突跳转，允许保存其它字段；查重排除当前人员

### Requirement: 人员表单登记身份证号邮箱与生日

#### Scenario: 只读推导生日

- Test/check:
  - [ ] pandora_actions/test/admin/personnel/personnel_form_controller_test.dart::只读生日与只读角色
- Assertion scope: 计划断言：表单显示推导生日，提交 payload 不包含 `birthday`，且没有独立日期控件

#### Scenario: 留空提交

- Test/check:
  - [ ] pandora_actions/test/admin/personnel/personnel_form_controller_test.dart::只读生日与只读角色
- Assertion scope: 计划断言：请求成功，邮箱为空，请求不包含 `birthday` 或角色/归属，也没有可独立留空或清除的生日输入项

#### Scenario: 不提交生日

- Test/check:
  - [ ] pandora_actions/test/admin/personnel/personnel_form_controller_test.dart::只读生日与只读角色
- Assertion scope: 计划断言：请求不携带 `birthday`，旧后端生日字段即使存在也不作为写入或展示依据

#### Scenario: 列表不出现身份证号

- Test/check:
  - [ ] pandora_actions/test/admin/personnel/personnel_form_controller_test.dart::只读生日与只读角色
- Assertion scope: 计划断言：列表行只有登录名、姓名、角色、电话、MBTI 与状态，不含身份证号；角色只读

### Requirement: 完整的人员生命周期

#### Scenario: 覆盖完整生命周期

- Test/check:
  - [ ] pandora_actions/test/admin/personnel/admin_personnel_page_test.dart::角色只读与复职提示
  - [ ] pandora_actions/test/admin/personnel/personnel_membership_flow_test.dart::复职清池与生命周期
- Assertion scope: 计划断言：覆盖录入、变更、离职与复职，不只是一个添加按钮

#### Scenario: 离职不删除记录

- Test/check:
  - [ ] pandora_actions/test/admin/personnel/admin_personnel_page_test.dart::角色只读与复职提示
  - [ ] pandora_actions/test/admin/personnel/personnel_membership_flow_test.dart::复职清池与生命周期
- Assertion scope: 计划断言：其记录被标记为 `DISABLED` 并保留，归属字段保留但不再作为有效归属展示

### Requirement: 新增人员后可继续分配归属

#### Scenario: 创建后继续分配

- Test/check:
  - [ ] pandora_actions/test/admin/personnel/personnel_membership_flow_test.dart::新增人员继续分配上下文
  - [ ] pandora_actions/test/admin/personnel/admin_personnel_page_test.dart::新建人员默认员工与跳转
- Assertion scope: 计划断言：组织页携带新人员标识进入可维护部门，返回后人员列表刷新

#### Scenario: 创建后稍后分配

- Test/check:
  - [ ] pandora_actions/test/admin/personnel/personnel_membership_flow_test.dart::新增人员继续分配上下文
  - [ ] pandora_actions/test/admin/personnel/admin_personnel_page_test.dart::新建人员默认员工与跳转
- Assertion scope: 计划断言：人员创建结果保留，列表可看到该人员，稍后仍可从详情进入合法的归属维护

#### Scenario: 新建管理员或创始人后继续分配

- Test/check:
  - [ ] pandora_actions/test/admin/personnel/personnel_membership_flow_test.dart::新增人员继续分配上下文
  - [ ] pandora_actions/test/admin/personnel/admin_personnel_page_test.dart::新建人员默认员工与跳转
- Assertion scope: 计划断言：不提供创建管理员/创始人的选项；新人员默认员工，顶层角色不可经创建流程产生

#### Scenario: 新建部门老总后继续分配

- Test/check:
  - [ ] pandora_actions/test/admin/personnel/personnel_membership_flow_test.dart::新增人员继续分配上下文
  - [ ] pandora_actions/test/admin/personnel/admin_personnel_page_test.dart::新建人员默认员工与跳转
- Assertion scope: 计划断言：仅提供合法部门/团队目标；部门老总角色须后续经部门负责人任命取得，不在创建时选择

### Requirement: 复职入口与重复身份证提示

#### Scenario: 离职人员复职

- Test/check:
  - [ ] pandora_actions/test/admin/personnel/admin_personnel_page_test.dart::角色只读与复职提示
- Assertion scope: 计划断言：用户恢复在职、归属清空、角色为员工，列表与详情刷新；密码不重置，旧任务负责人不恢复

#### Scenario: 新增命中在岗身份证

- Test/check:
  - [ ] pandora_actions/test/admin/personnel/admin_personnel_page_test.dart::角色只读与复职提示
- Assertion scope: 计划断言：表单提示“已有此人（仍然在岗）”，不创建重复人员，不跳转复职

#### Scenario: 新增命中离职身份证

- Test/check:
  - [ ] pandora_actions/test/admin/personnel/admin_personnel_page_test.dart::角色只读与复职提示
- Assertion scope: 计划断言：表单提示“请为其办理复职（已离职）”，提供复职确认入口，不创建重复人员

### Requirement: 人员页归属只读且写入只走组织命令

#### Scenario: 人员表单无归属写字段

- Test/check:
  - [ ] pandora_actions/test/api_admin/personnel/backend_personnel_repository_test.dart::affiliationReadOnlyAndOrgCommandEntry
  - [ ] pandora_actions/test/organization_contract_test.dart::personnelProfileRejectsAffiliationFields
- Assertion scope: 计划断言：部门/团队只读展示或仅提供组织页入口，不出现直接归属输入，提交载荷不含归属字段
- Coverage note: 本次新增/改写的断言；计划扩展现有测试类或新增同名方法，方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 旧归属载荷被拒

- Test/check:
  - [ ] pandora_actions/test/api_admin/personnel/backend_personnel_repository_test.dart::affiliationReadOnlyAndOrgCommandEntry
  - [ ] pandora_actions/test/organization_contract_test.dart::personnelProfileRejectsAffiliationFields
- Assertion scope: 计划断言：服务端返回 400 `VALIDATION_FAILED`，页面显示字段错误并保留草稿，不重试旧接口
- Coverage note: 本次新增/改写的断言；计划扩展现有测试类或新增同名方法，方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 复职后回组织页分配

- Test/check:
  - [ ] pandora_actions/test/api_admin/personnel/backend_personnel_repository_test.dart::affiliationReadOnlyAndOrgCommandEntry
  - [ ] pandora_actions/test/organization_contract_test.dart::personnelProfileRejectsAffiliationFields
- Assertion scope: 计划断言：人员页显示归属为空，提供进入组织页的路径；不自动恢复旧部门/团队或旧负责人槽
- Coverage note: 本次新增/改写的断言；计划扩展现有测试类或新增同名方法，方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

### Requirement: 人员详情呈现单值部门与团队

#### Scenario: 展示单值部门与团队

- Test/check:
  - [ ] pandora_actions/test/api_admin/personnel/backend_personnel_repository_test.dart::singleAffiliationDetail
  - [ ] pandora_actions/test/admin/personnel/personnel_membership_flow_test.dart::singleAffiliationDetail
- Assertion scope: 计划断言：详情分别显示当前部门、当前团队与负责人槽，不展示多值数组、旧关系行或把负责人槽当成员归属
- Coverage note: 本次新增/改写的断言；计划扩展现有测试类或新增同名方法，方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 空归属

- Test/check:
  - [ ] pandora_actions/test/api_admin/personnel/backend_personnel_repository_test.dart::singleAffiliationDetail
  - [ ] pandora_actions/test/admin/personnel/personnel_membership_flow_test.dart::singleAffiliationDetail
- Assertion scope: 计划断言：显示暂无归属，不提供失败重试
- Coverage note: 本次新增/改写的断言；计划扩展现有测试类或新增同名方法，方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 归属读取失败

- Test/check:
  - [ ] pandora_actions/test/api_admin/personnel/backend_personnel_repository_test.dart::singleAffiliationDetail
  - [ ] pandora_actions/test/admin/personnel/personnel_membership_flow_test.dart::singleAffiliationDetail
- Assertion scope: 计划断言：人员资料仍可查看，归属区域显示真实失败并可重试，不回退旧关系接口或缓存
- Coverage note: 本次新增/改写的断言；计划扩展现有测试类或新增同名方法，方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

### Requirement: 人员页角色只读且无变更控件

#### Scenario: 管理员看到只读角色

- Test/check:
  - [ ] pandora_actions/test/api_admin/personnel/backend_personnel_repository_test.dart::roleReadOnly
  - [ ] pandora_actions/test/admin/personnel/personnel_membership_flow_test.dart::roleReadOnlyNoControl
- Assertion scope: 计划断言：角色为只读文本，提供“前往组织页任命”的说明性入口，不提供角色下拉、权限组编辑或直接归属输入
- Coverage note: 本次新增/改写的断言；计划扩展现有测试类或新增同名方法，方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 非管理员不提供职位变更

- Test/check:
  - [ ] pandora_actions/test/api_admin/personnel/backend_personnel_repository_test.dart::roleReadOnly
  - [ ] pandora_actions/test/admin/personnel/personnel_membership_flow_test.dart::roleReadOnlyNoControl
- Assertion scope: 计划断言：角色字段只读，无角色、职位、权限组或负责人槽编辑入口
- Coverage note: 本次新增/改写的断言；计划扩展现有测试类或新增同名方法，方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 不新增解释性文案

- Test/check:
  - [ ] pandora_actions/test/api_admin/personnel/backend_personnel_repository_test.dart::roleReadOnly
  - [ ] pandora_actions/test/admin/personnel/personnel_membership_flow_test.dart::roleReadOnlyNoControl
- Assertion scope: 计划断言：保留既有字段标签与只读语义，只提示角色由组织任命决定，不堆叠权限规则说明
- Coverage note: 本次新增/改写的断言；计划扩展现有测试类或新增同名方法，方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

## frontend--admin-shell

### Requirement: 管理端导航提供目标管理入口

#### Scenario: 目标管理入口可达

- Test/check:
  - [ ] pandora_actions/test/admin/shell/admin_nav_test.dart::归档任务只读不恢复任务导航
- Assertion scope: 计划断言：存在可进入目标管理页的入口，目标管理页仍可打开

#### Scenario: 不保留任务管理导航

- Test/check:
  - [ ] pandora_actions/test/admin/shell/admin_nav_test.dart::归档任务只读不恢复任务导航
- Assertion scope: 计划断言：不存在「任务管理」条目、普通 `/tasks` 路径或继续暗示任务管理的分组文案，也不保留置灰占位项；组织归档树的任务只读查阅不生成导航项

#### Scenario: 不扩大操作权限

- Test/check:
  - [ ] pandora_actions/test/admin/shell/admin_nav_test.dart::归档任务只读不恢复任务导航
- Assertion scope: 计划断言：页面内各项操作仍按 `backend--goal` 与职位权限矩阵判定，不因入口可达而放行

### Requirement: 管理端不提供任务管理入口、路由或页面

#### Scenario: 导航与页面不再提供任务管理

- Test/check:
  - [ ] pandora_actions/test/admin/shell/admin_routes_test.dart::归档任务只读例外与普通tasks路由隔离
  - [ ] pandora_actions/test/admin/shell/admin_nav_test.dart::归档任务只读不恢复任务导航
- Assertion scope: 计划断言：没有普通任务管理入口、普通任务页面或 `/tasks` 工作区路由；管理员仅可经组织归档树打开只读任务，普通任务列表、表单与写详情仍不可从 Web 打开

#### Scenario: 直接访问任务管理地址

- Test/check:
  - [ ] pandora_actions/test/admin/shell/admin_routes_test.dart::归档任务只读例外与普通tasks路由隔离
  - [ ] pandora_actions/test/admin/shell/admin_nav_test.dart::归档任务只读不恢复任务导航
- Assertion scope: 计划断言：显示工作区内的页面不存在状态，不显示任务内容，也不跳回首页冒充成功

#### Scenario: 手机端任务能力保留

- Test/check:
  - [ ] pandora_actions/test/admin/shell/admin_routes_test.dart::归档任务只读例外与普通tasks路由隔离
  - [ ] pandora_actions/test/admin/shell/admin_nav_test.dart::归档任务只读不恢复任务导航
- Assertion scope: 计划断言：这些能力及其权限判定继续存在，不因 Web 任务管理移除而改变

#### Scenario: 管理员归档树只读查阅任务

- Test/check:
  - [ ] pandora_actions/test/admin/shell/admin_routes_test.dart::归档任务只读例外与普通tasks路由隔离
  - [ ] pandora_actions/test/admin/shell/admin_nav_test.dart::归档任务只读不恢复任务导航
- Assertion scope: 计划断言：只读显示任务及其历史，不出现编辑、审核、验收、删除、关联、标签或负责人转交入口；该入口不是普通任务管理页面

#### Scenario: 非管理员不获得归档例外

- Test/check:
  - [ ] pandora_actions/test/admin/shell/admin_routes_test.dart::归档任务只读例外与普通tasks路由隔离
  - [ ] pandora_actions/test/admin/shell/admin_nav_test.dart::归档任务只读不恢复任务导航
- Assertion scope: 计划断言：返回无权/归档只读说明，不显示任务正文或普通任务页面；归档任务例外仅适用于管理员

## frontend--field-notification

### Requirement: 通知列表按时间展示事件摘要

#### Scenario: 请求和结果按时间混排

- Test/check:
  - [ ] pandora_actions/test/field/notifications/notification_pages_test.dart::requestOnlyInboxUsesExistingInterfaces
- Assertion scope: 计划断言：仅展示服务端通过资源权限与事件细筛返回的本人通知，按时间顺序混排并显示对应标题与摘要，不套用任务总表布局，不额外通过推送或旁路补入条目
- Coverage note: 计划方法，尚未实现；请求既有接口，顺序正确，无推送订阅、平行查询或旧缓存补入。

#### Scenario: 空与失败不同

- Test/check:
  - [ ] pandora_actions/test/field/notifications/notification_pages_test.dart::requestEmptyAndFailureRemainDistinct
- Assertion scope: 计划断言：空集合显示“暂无通知”，失败显示可重试错误；失败不显示空态，不把历史通知数改成零
- Coverage note: 计划方法，尚未实现；成功空结果与请求失败分别呈现空态和重试错误，不回退历史内容。

### Requirement: 审核结果使用统一工作变动提示

#### Scenario: 创建和编辑审核通过文案一致

- Test/check:
  - [ ] pandora_actions/test/field/notifications/notification_list_state_test.dart::通知结果失权不返回脱敏详情
- Assertion scope: 计划断言：列表及详情均展示对应任务名称和统一审核通过正文，不展示内容更新提醒或待处理动作
- Coverage note: 计划方法，尚未实现；核对完成不构成独立删除及共用访问资格。

#### Scenario: 成功关闭提示工作动向

- Test/check:
  - [ ] pandora_actions/test/field/notifications/notification_list_state_test.dart::通知结果失权不返回脱敏详情
- Assertion scope: 计划断言：列表及详情均展示对应任务名称和统一关闭成功正文
- Coverage note: 计划方法，尚未实现；核对完成不构成独立删除及共用访问资格。

#### Scenario: 失权结果通知不泄露任务

- Test/check:
  - [ ] pandora_actions/test/field/notifications/notification_list_state_test.dart::通知结果失权不返回脱敏详情
- Assertion scope: 计划断言：从当前集合移除并拒绝详情读取，不另提供脱敏通知记录，不显示旧名称或从旧正文恢复任务名称
- Coverage note: 计划方法，尚未实现；核对完成不构成独立删除及共用访问资格。

### Requirement: 通知失权沿用当前权限判断

#### Scenario: 已阅读时权限被撤销

- Test/check:
  - [ ] pandora_actions/test/field/notifications/notification_pages_test.dart::通知有效资格刷新与脱敏
- Assertion scope: 计划断言：该条移出当前列表并清除旧正文，详情按权限拒绝，只给通用失败反馈，不展示额外脱敏通知记录

- Coverage note: 计划方法与本轮修正规则对应，尚未实现；实现时核对完整前置与断言。

#### Scenario: 目标删除

- Test/check:
  - [ ] pandora_actions/test/field/notifications/notification_pages_test.dart::通知有效资格刷新与脱敏
- Assertion scope: 计划断言：按服务端共用权限结果移除或拒绝，不基于管理员/非管理员身份另造通知访问入口；任务完成不视为目标消失

- Coverage note: 计划方法与本轮修正规则对应，尚未实现；实现时核对完整前置与断言。

### Requirement: 详情下方快捷进入当前合法目标

#### Scenario: 从审核请求进入处理

- Test/check:
  - [ ] pandora_actions/test/field/notifications/notification_processing_test.dart::当前审核人处理入口
- Assertion scope: 计划断言：先进入该通知对应任务详情，再在既有操作区同意或驳回；通知详情自身没有一键审核或绕过确认的隐藏动作

#### Scenario: 仅失去处理权

- Test/check:
  - [ ] pandora_actions/test/field/notifications/notification_processing_test.dart::当前审核人处理入口
- Assertion scope: 计划断言：仅当仍满足该事件当前收件条件时可读通知并显示查看任务；不再符合事件候选时移出通知集合，不能只凭任务可见保留旧请求

### Requirement: 收件箱分隔行与组合筛选

#### Scenario: 不同时间和读态

- Test/check:
  - [ ] pandora_actions/test/field/notifications/notification_pages_test.dart::当前有效集合分隔行与组合筛选
  - [ ] pandora_actions/test/field/notifications/notification_list_state_test.dart::筛选刷新保读态与个人删除
- Assertion scope: 计划断言：在服务端返回的当前可见通知集合内，仅本人关系 `read_at` 为空的条目显示红点；右侧显示刚刚或几分钟/小时/天/月/年前，详情仍有精确时间；已处理未读可同时灰色并有红点，失权或关系无效条目不由旧缓存恢复

#### Scenario: 窄屏与筛选返回

- Test/check:
  - [ ] pandora_actions/test/field/notifications/notification_pages_test.dart::当前有效集合分隔行与组合筛选
  - [ ] pandora_actions/test/field/notifications/notification_list_state_test.dart::筛选刷新保读态与个人删除
- Assertion scope: 计划断言：筛选可访问不溢出，返回保持筛选和列表位置，GET/筛选不写已读，不把旧筛选迟到结果混入新列表

### Requirement: 收件关系刷新后的通知展示

#### Scenario: 新审核人看到既有事件

- Test/check:
  - [ ] pandora_actions/test/field/notifications/notification_task_request_test.dart::顺延后请求收件人与旧审核人移出
- Assertion scope: 计划断言：下一次请求通知列表时出现对应事件，新关系的已读为空、处理状态按原事件真实展示；不出现重复条目，已存在关系的读态不重置

#### Scenario: 刷新不重置已读

- Test/check:
  - [ ] pandora_actions/test/field/notifications/notification_task_request_test.dart::顺延后请求收件人与旧审核人移出
- Assertion scope: 计划断言：本人读态、个人删除状态、共享处理人、处理时间与结果保持不变，不重新标为未读

#### Scenario: 旧审核人移出列表

- Test/check:
  - [ ] pandora_actions/test/field/notifications/notification_task_request_test.dart::顺延后请求收件人与旧审核人移出
- Assertion scope: 计划断言：该通知从当前列表、未读与处理入口移除，历史关系与已读时间仍保留，不伪造处理结果

#### Scenario: 普通顺延补齐当前请求

- Test/check:
  - [ ] pandora_actions/test/field/notifications/notification_task_request_test.dart::顺延后请求收件人与旧审核人移出
- Assertion scope: 计划断言：列表按刷新后的当前审核人显示可处理请求，已读与历史处理状态保留；旧负责人/旧审核人不出现处理入口

#### Scenario: 归档不补投

- Test/check:
  - [ ] pandora_actions/test/field/notifications/notification_task_request_test.dart::顺延后请求收件人与旧审核人移出
- Assertion scope: 计划断言：归档不新建事件或刷新收件关系；既有任务通知因普通 getter 不返回目标而从本次列表、未读与详情中排除，原通知关系与读态保留；管理员身份不使通知接口改用归档 getter

## frontend--field-task-detail

### Requirement: 任务的可见属性

#### Scenario: 查看一个任务

- Test/check:
  - [ ] pandora_actions/test/field/task_detail/task_detail_page_test.dart::当前负责人只读与操作边界
- Assertion scope: 计划断言：可见其名称、所属部门、当前负责人、进度、详情、关联人、截止时间，不出现优先级或紧急程度，部门与负责人不可编辑

#### Scenario: 部门负责人经锚点打开非关联任务

- Test/check:
  - [ ] pandora_actions/test/field/task_detail/task_detail_page_test.dart::当前负责人只读与操作边界
- Assertion scope: 计划断言：服务端按部门组织锚点允许读取，详情正常展示；不因可查看而出现编辑入口，编辑仍只对当前负责人

#### Scenario: 时间精确到时分

- Test/check:
  - [ ] pandora_actions/test/field/task_detail/task_detail_page_test.dart::当前负责人只读与操作边界
- Assertion scope: 计划断言：开始与截止时间按 `YYYY.MM.DD 周X HH:mm` 显示到分钟，已完成任务的完成时间同样带时分

#### Scenario: 全天任务不显示时分

- Test/check:
  - [ ] pandora_actions/test/field/task_detail/task_detail_page_test.dart::当前负责人只读与操作边界
- Assertion scope: 计划断言：开始与截止只显示日期与星期，不出现 `HH:mm`；完成时间若已记录仍显示完整时分

### Requirement: 详情如实呈现状态与状态型进度

#### Scenario: 不按上级账号数量推断审核状态

- Test/check:
  - [ ] pandora_actions/test/field/task_detail/task_detail_controller_test.dart::唯一审核人自审与归档只读
- Assertion scope: 计划断言：按服务端当前唯一审核人投影显示真实状态，不扫描人员目录或提示缺少审核人，不把任务改为免审核

#### Scenario: 待审核不冒充进行中

- Test/check:
  - [ ] pandora_actions/test/field/task_detail/task_detail_controller_test.dart::唯一审核人自审与归档只读
- Assertion scope: 计划断言：状态保持待审核，不能用一般编辑直接改成进行中；实际执行人是当前审核人时按服务端即时通过与状态展示

#### Scenario: 已关闭任务没有后续动作

- Test/check:
  - [ ] pandora_actions/test/field/task_detail/task_detail_controller_test.dart::唯一审核人自审与归档只读
- Assertion scope: 计划断言：只呈现真实状态与只读内容，不提供一般编辑、重提、审核、验收、删除或关联人改动入口

#### Scenario: 进度不换算百分比

- Test/check:
  - [ ] pandora_actions/test/field/task_detail/task_detail_controller_test.dart::唯一审核人自审与归档只读
- Assertion scope: 计划断言：进度区域显示真实状态，不用零值、日志数或时间比例生成百分比

### Requirement: 任务完成沿用验收且无独立删除入口

#### Scenario: 待审核详情没有删除入口

- Test/check:
  - [ ] pandora_actions/test/field/task_detail/task_detail_page_test.dart::任务完成无独立删除入口
- Assertion scope: 计划断言：操作区只有一般编辑，没有「删除任务」，也没有等价删除入口

- Coverage note: 计划方法与本轮修正规则对应，尚未实现；实现时核对完整前置与断言。

#### Scenario: 已驳回详情没有删除入口

- Test/check:
  - [ ] pandora_actions/test/field/task_detail/task_detail_page_test.dart::任务完成无独立删除入口
- Assertion scope: 计划断言：操作区只有修改并重新提交，没有「删除任务」

- Coverage note: 计划方法与本轮修正规则对应，尚未实现；实现时核对完整前置与断言。

#### Scenario: 进行中申请验收而已完成只读

- Test/check:
  - [ ] pandora_actions/test/field/task_detail/task_detail_page_test.dart::任务完成无独立删除入口
- Assertion scope: 计划断言：进行中只提供既有申请验收动作；已完成只读，两个页面均无独立删除入口，不调用独立删除接口

- Coverage note: 计划方法与本轮修正规则对应，尚未实现；实现时核对完整前置与断言。

#### Scenario: 状态冲突不当作任务消失

- Test/check:
  - [ ] pandora_actions/test/field/task_detail/task_detail_page_test.dart::任务完成无独立删除入口
- Assertion scope: 计划断言：保留当前详情并刷新真实状态，不把任务当作已删除或移出列表

- Coverage note: 计划方法与本轮修正规则对应，尚未实现；实现时核对完整前置与断言。

### Requirement: 展示关闭申请与审核动作

#### Scenario: 创建者申请关闭

- Test/check:
  - [ ] pandora_actions/test/field/task_detail/task_close_review_test.dart::负责人申请与唯一审核人处理
- Assertion scope: 计划断言：展示待验收且不显示完成时间，提示等待当前审核人

#### Scenario: 最高层创建者直接完成

- Test/check:
  - [ ] pandora_actions/test/field/task_detail/task_close_review_test.dart::负责人申请与唯一审核人处理
- Assertion scope: 计划断言：显示已完成及完成时间，不提示仍需上级审核

#### Scenario: 上级审核关闭申请

- Test/check:
  - [ ] pandora_actions/test/field/task_detail/task_close_review_test.dart::负责人申请与唯一审核人处理
- Assertion scope: 计划断言：如实显示已完成或进行中，反馈与实际结果一致

### Requirement: 审核资格预判失败只收窄不阻断详情

#### Scenario: 服务端投影为有权

- Test/check:
  - [ ] pandora_actions/test/field/task_detail/task_detail_controller_test.dart::唯一审核人自审与归档只读
- Assertion scope: 计划断言：显示接受与驳回动作，即使查看者就是当前负责人；不调用部门、团队、成员或人员目录接口

#### Scenario: 投影为无权或字段缺失

- Test/check:
  - [ ] pandora_actions/test/field/task_detail/task_detail_controller_test.dart::唯一审核人自审与归档只读
- Assertion scope: 计划断言：不显示接受与驳回动作，任务详情内容照常展示；不尝试旧端点、旧缓存或客户端职位推断

#### Scenario: 本人和不可审核状态不显示审核

- Test/check:
  - [ ] pandora_actions/test/field/task_detail/task_detail_controller_test.dart::唯一审核人自审与归档只读
- Assertion scope: 计划断言：不显示接受或驳回动作，不把较高职位、历史审核身份或关联人当作审核资格

#### Scenario: 服务端拒绝审核

- Test/check:
  - [ ] pandora_actions/test/field/task_detail/task_detail_controller_test.dart::唯一审核人自审与归档只读
- Assertion scope: 计划断言：给出可行动失败提示，不把客户端投影当作授权或成功

#### Scenario: 组织范围读取失败仍展示详情

- Test/check:
  - [ ] pandora_actions/test/field/task_detail/task_detail_controller_test.dart::唯一审核人自审与归档只读
- Assertion scope: 计划断言：任务详情仍展示真实内容与状态；不显示接受或驳回动作，不显示无权限提示，不把失败当作有权或把任务改成免审核

### Requirement: 任务关联人选择复用职工树

#### Scenario: 新建与编辑共享交互

- Test/check:
  - [ ] pandora_actions/test/field/task_detail/task_detail_page_test.dart::关联人只读与负责人替换
- Assertion scope: 计划断言：现有草稿人员以标签保留，确认后回写草稿，取消不产生变更；有效关联人打开详情时只读，无选择入口

### Requirement: 任务详情按变更范围选择写入端点

#### Scenario: 仅修改关联人

- Test/check:
  - [ ] pandora_actions/test/field/task_detail/task_detail_controller_test.dart::负责人写入端点选择
- Assertion scope: 计划断言：保存只调用关联人端点，不触发内容编辑或重新提交；是否回到待审核由服务端判定，页面按返回状态呈现

#### Scenario: 仅修改关联人后回到待审核

- Test/check:
  - [ ] pandora_actions/test/field/task_detail/task_detail_controller_test.dart::负责人写入端点选择
- Assertion scope: 计划断言：页面与提示更新为待审核，不再显示进行中；不调用内容编辑或重新提交端点

#### Scenario: 仅修改关联人后保持进行中

- Test/check:
  - [ ] pandora_actions/test/field/task_detail/task_detail_controller_test.dart::负责人写入端点选择
- Assertion scope: 计划断言：页面保持进行中，提示状态取自服务端返回，不自行推断为待审核

#### Scenario: 有效关联人无写入入口

- Test/check:
  - [ ] pandora_actions/test/field/task_detail/task_detail_controller_test.dart::负责人写入端点选择
- Assertion scope: 计划断言：页面不显示编辑、重提、关联替换，服务端返回 `FORBIDDEN`，任务与关联不变

### Requirement: 通知来源详情绑定原请求轮次与处理记录

#### Scenario: 从当前请求通知执行同意

- Test/check:
  - [ ] pandora_actions/test/field/task_detail/task_detail_controller_test.dart::当前审核人轮次与旧请求隔离
- Assertion scope: 计划断言：使用既有审核操作区和确认交互，提交绑定原请求轮次；成功后展示服务端确认的处理人、时间及结果，不通过阅读通知模拟审核成功

#### Scenario: 旧请求页面遇到新轮次

- Test/check:
  - [ ] pandora_actions/test/field/task_detail/task_detail_controller_test.dart::当前审核人轮次与旧请求隔离
- Assertion scope: 计划断言：旧页面提交不会处理新轮次；冲突后重取通知与任务，显示旧请求结果并移除对应审核动作，不擅自换用新轮次重试

#### Scenario: 并发处理结果刷新

- Test/check:
  - [ ] pandora_actions/test/field/task_detail/task_detail_controller_test.dart::当前审核人轮次与旧请求隔离
- Assertion scope: 计划断言：页面不显示本人的假成功，也不清除其他收件人未读；刷新显示真实处理人和结果，可按通知来源返回

#### Scenario: 普通详情入口仍可处理

- Test/check:
  - [ ] pandora_actions/test/field/task_detail/task_detail_controller_test.dart::当前审核人轮次与旧请求隔离
- Assertion scope: 计划断言：沿用既有业务操作并由服务端结案对应通知；不强迫其先取得历史通知收件关系

### Requirement: 分阶段提交如实呈现结果

#### Scenario: 内容已保存而关联人失败

- Test/check:
  - [ ] pandora_actions/test/field/task_detail/task_detail_page_test.dart::分阶段写入结果展示
- Assertion scope: 计划断言：页面提示内容已保存、关联人更新未完成，保留关联人草稿并保持编辑态；重试时只调用关联人端点，不再次提交内容或重新提交

#### Scenario: 内容阶段已写入但刷新失败

- Test/check:
  - [ ] pandora_actions/test/field/task_detail/task_detail_page_test.dart::分阶段写入结果展示
- Assertion scope: 计划断言：页面提示该写入已经发生，不显示“数据没有变更”，也不把尚未核实的关联人状态说成已更新

#### Scenario: 已关闭任务没有编辑入口

- Test/check:
  - [ ] pandora_actions/test/field/task_detail/task_detail_page_test.dart::分阶段写入结果展示
- Assertion scope: 计划断言：只呈现真实状态与只读内容，不提供一般编辑、重提、审核、终止或关联人修改入口；服务端拒绝写请求时如实提示

### Requirement: 新建任务选择固定所属部门

#### Scenario: 普通创建人使用本人部门

- Test/check:
  - [ ] pandora_actions/test/field/task_detail/task_create_page_test.dart::部门固定与负责人默认为创建人
- Assertion scope: 计划断言：所属部门显示本人当前部门且只读，提交 `departmentId` 与本人部门一致并成功创建，负责人自动为创建人

#### Scenario: 顶层创建人显式选择

- Test/check:
  - [ ] pandora_actions/test/field/task_detail/task_create_page_test.dart::部门固定与负责人默认为创建人
- Assertion scope: 计划断言：提供有效部门选择器且必填，以 `departmentId` 提交；未选择或值为 null 时不允许提交，创建/派发都须提交该部门；不能选择负责人

#### Scenario: 无部门普通人员不能提交

- Test/check:
  - [ ] pandora_actions/test/field/task_detail/task_create_page_test.dart::部门固定与负责人默认为创建人
- Assertion scope: 计划断言：页面提示先分配部门并禁用创建/派发提交，不发送相关请求；不能通过填写 departmentId 绕过，直接请求仍被服务端拒绝

#### Scenario: 旧负责人或部门载荷拒绝

- Test/check:
  - [ ] pandora_actions/test/field/task_detail/task_create_page_test.dart::部门固定与负责人默认为创建人
- Assertion scope: 计划断言：服务端返回 400，页面显示字段错误并保留草稿；不静默丢弃、不重试旧接口
- Coverage note: 本次新增/改写的断言；计划扩展现有测试类或新增同名方法，方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 不调用旧归属接口

- Test/check:
  - [ ] pandora_actions/test/field/task_detail/task_create_page_test.dart::部门固定与负责人默认为创建人
- Assertion scope: 计划断言：只调用任务与用户列表新契约，不调用 `/api/user-departments`、`/api/users/{userId}/teams` 或团队关系写接口
- Coverage note: 本次新增/改写的断言；计划扩展现有测试类或新增同名方法，方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

### Requirement: 归档任务详情只读

#### Scenario: 管理员只读查看归档任务

- Test/check:
  - [ ] pandora_actions/test/field/task_detail/task_detail_page_test.dart::归档任务只读
- Assertion scope: 计划断言：通过管理员独立归档只读查询显示完整历史与状态，不调用普通任务 getter、不执行任何自动工作，不显示写操作或顺延结果

#### Scenario: 非管理员被拒

- Test/check:
  - [ ] pandora_actions/test/field/task_detail/task_detail_page_test.dart::归档任务只读
- Assertion scope: 计划断言：显示无权/归档只读说明，不返回任务正文、名称或关联人

#### Scenario: 旧操作入口消失

- Test/check:
  - [ ] pandora_actions/test/field/task_detail/task_detail_page_test.dart::归档任务只读
- Assertion scope: 计划断言：审核、验收、删除、关联人、标签、编辑与转交负责人入口均不出现，直接请求也被服务端拒绝

### Requirement: 当前负责人展示与无人工转交

#### Scenario: 展示当前负责人

- Test/check:
  - [ ] pandora_actions/test/field/task_detail/task_detail_page_test.dart::当前负责人只读与操作边界
  - [ ] pandora_actions/test/field/task_detail/task_detail_controller_test.dart::顺延后刷新与无转交
- Assertion scope: 计划断言：当前负责人作为只读字段展示，历史创建人若展示不获得任何操作资格

#### Scenario: 顺延后详情刷新

- Test/check:
  - [ ] pandora_actions/test/field/task_detail/task_detail_page_test.dart::当前负责人只读与操作边界
  - [ ] pandora_actions/test/field/task_detail/task_detail_controller_test.dart::顺延后刷新与无转交
- Assertion scope: 计划断言：负责人显示服务端新值，旧负责人失去编辑/审核/删除入口，任务状态与历史不变

#### Scenario: 无人工转交入口

- Test/check:
  - [ ] pandora_actions/test/field/task_detail/task_detail_page_test.dart::当前负责人只读与操作边界
  - [ ] pandora_actions/test/field/task_detail/task_detail_controller_test.dart::顺延后刷新与无转交
- Assertion scope: 计划断言：不存在修改/选择/转交负责人的控件或接口调用；负责人仅由系统顺延

#### Scenario: 旧创建人无操作

- Test/check:
  - [ ] pandora_actions/test/field/task_detail/task_detail_page_test.dart::当前负责人只读与操作边界
  - [ ] pandora_actions/test/field/task_detail/task_detail_controller_test.dart::顺延后刷新与无转交
- Assertion scope: 计划断言：若服务端不授权查看则显示无权；即使通过当前组织锚点可查看，也不出现编辑、重提、验收、审核或删除动作

#### Scenario: 已完成负责人保持完成时值

- Test/check:
  - [ ] pandora_actions/test/field/task_detail/task_detail_page_test.dart::已完成任务负责人固定且只读
- Assertion scope: 计划断言：仍显示完成时负责人，页面只读；无权人员按既有权限被拒绝，不把保留负责人当作授权

- Coverage note: 计划方法与本轮修正规则对应，尚未实现；实现时核对完整前置与断言。

## frontend--field-task-overview

### Requirement: 我的任务分页

#### Scenario: 默认只读我的任务

- Test/check:
  - [ ] pandora_actions/test/field/task_overview/task_overview_page_test.dart::我的任务按负责人与有效关联过滤
- Assertion scope: 计划断言：首次请求带 `mineOnly=true`，列表只出现本人当前负责或当前有效关联的未归档任务；下级创建且本人既非负责人也非关联人的任务、以及仅历史创建的任务不出现

#### Scenario: 多页任务

- Test/check:
  - [ ] pandora_actions/test/field/task_overview/task_overview_page_test.dart::我的任务按负责人与有效关联过滤
- Assertion scope: 计划断言：后续页沿用同一组条件直到末页，无重复记录，总数与取页由服务端同一结果判定

#### Scenario: 读取失败与权限失效

- Test/check:
  - [ ] pandora_actions/test/field/task_overview/task_overview_page_test.dart::我的任务按负责人与有效关联过滤
- Assertion scope: 计划断言：明确呈现失败并允许重试，不以空结果冒充成功，也不通过客户端扩大权限

### Requirement: 归档任务不进入员工端总表

#### Scenario: 归档任务从总表消失

- Test/check:
  - [ ] pandora_actions/test/field/task_overview/task_overview_page_test.dart::归档任务排除与团队停用
- Assertion scope: 计划断言：该任务不再出现在任何员工端列表、日历或首页集合，分页总数同步减少

#### Scenario: 团队停用不改变总表

- Test/check:
  - [ ] pandora_actions/test/field/task_overview/task_overview_page_test.dart::归档任务排除与团队停用
- Assertion scope: 计划断言：任务仍在员工端总表按原状态展示，不因团队成员变化被隐藏或归档

#### Scenario: 旧链接不打开写入口

- Test/check:
  - [ ] pandora_actions/test/field/task_overview/task_overview_page_test.dart::归档任务排除与团队停用
- Assertion scope: 计划断言：显示归档只读或无权说明，不显示编辑、审核、验收、删除或负责人转交入口

### Requirement: 创建人与当前负责人分别筛选

#### Scenario: 两种人物条件组合及分页

- Test/check:
  - [ ] pandora_actions/test/field/task_overview/task_overview_page_test.dart::创建人与负责人组合筛选沿用分页条件
- Assertion scope: 计划断言：按历史创建人与当前负责人分别发送参数，同时选择则取交集，后续页沿用条件；任务归属与负责人均不改写
- Coverage note: 计划方法，尚未实现；覆盖本场景的触发条件与结果断言。

#### Scenario: 无权或归档任务不因筛选出现

- Test/check:
  - [ ] pandora_actions/test/field/task_overview/task_overview_page_test.dart::人物筛选不授予查看或归档访问
- Assertion scope: 计划断言：服务端普通 getter 不返回该任务，前端不补入历史缓存，不因筛选扩大默认我的任务或普通可见集合
- Coverage note: 计划方法，尚未实现；覆盖本场景的触发条件与结果断言。

## frontend--people-lookup

### Requirement: 共享人员层级查找

#### Scenario: 部门直属成员

- Test/check:
  - [ ] pandora_actions/test/shared/people_lookup_page_test.dart::单值组织与候选池根层
- Assertion scope: 计划断言：通过部门全部人员仍可找到，不因没有团队而遗漏，也不伪造团队路径

#### Scenario: 其他人员

- Test/check:
  - [ ] pandora_actions/test/shared/people_lookup_page_test.dart::单值组织与候选池根层
- Assertion scope: 计划断言：管理员、创始人及无当前有效部门的在职人员可出现；候选池普通人员只按顶层直属展示，用户列表读取失败不冒充无部门或空列表

#### Scenario: 多组织与同页去重

- Test/check:
  - [ ] pandora_actions/test/shared/people_lookup_page_test.dart::单值组织与候选池根层
- Assertion scope: 计划断言：只展示其当前单一部门/团队归属，同一列表只显示一条人员行；不读取旧关系行，也不伪造唯一归属

#### Scenario: 未提供人员点击回调

- Test/check:
  - [ ] pandora_actions/test/shared/people_lookup_page_test.dart::单值组织与候选池根层
- Assertion scope: 计划断言：可查询人员行没有业务导航动作或选中态；无权人员无点击动作且不弹提示，部门与团队行仍可逐级进入和返回

#### Scenario: 提供人员点击回调

- Test/check:
  - [ ] pandora_actions/test/shared/people_lookup_page_test.dart::单值组织与候选池根层
- Assertion scope: 计划断言：只调用一次回调并传入该人员的 `LookupPerson`，不弹出选择结果、不提交组织变更或任务负责人变更，人员查找状态留在原层级

#### Scenario: 回调不是授权范围

- Test/check:
  - [ ] pandora_actions/test/shared/people_lookup_page_test.dart::单值组织与候选池根层
- Assertion scope: 计划断言：它只过滤可见候选，不向回调或目标业务传递授权结论；任务维护、审核和结果通知仍由服务端当前事实决定

#### Scenario: 不调用旧关系接口

- Test/check:
  - [ ] pandora_actions/test/shared/people_lookup_page_test.dart::单值组织与候选池根层
- Assertion scope: 计划断言：只使用用户列表单值标识与部门/团队列表，不调用旧关系或成员接口；旧接口 404 不被 fallback 或缓存掩盖
- Coverage note: 本次新增/改写的断言；计划扩展现有测试类或新增同名方法，方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 归档与失效组织

- Test/check:
  - [ ] pandora_actions/test/shared/people_lookup_page_test.dart::单值组织与候选池根层
- Assertion scope: 计划断言：该节点/人员不出现在当前有效组织结果；历史任务与审计不进入查找选择器
- Coverage note: 本次新增/改写的断言；计划扩展现有测试类或新增同名方法，方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

## standard--backend-data-access

### Requirement: 一个表一个文件

#### Scenario: 一一对应

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskSchemaContractTest.java::activeTablesHaveEntityAndRepository
- Assertion scope: 计划断言：每张当前表都有且仅有一个对应的仓储文件与实体文件；已退役的 `user_department`/`user_team` 不在当前表清单，也不得要求实体/仓储文件
- Coverage note: 本次新增/改写的断言；计划扩展现有测试类或新增同名方法，方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 关联表不例外

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskSchemaContractTest.java::activeTablesHaveEntityAndRepository
- Assertion scope: 计划断言：它们各自有独立的仓储与实体文件（如 `task_user`），未被并入两侧任何一方；已退役关联表不得作为当前反例保留文件
- Coverage note: 本次新增/改写的断言；计划扩展现有测试类或新增同名方法，方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 不承载单表访问的文件不是例外

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskSchemaContractTest.java::activeTablesHaveEntityAndRepository
- Assertion scope: 计划断言：只有基类（如 `LogicalRepository`）与 `package-info` 这类基础设施文件；旧 `UserDepartment*`/`UserTeam*` 仓储文件不存在
- Coverage note: 本次新增/改写的断言；计划扩展现有测试类或新增同名方法，方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

### Requirement: 任务普通与归档 getter 分离

#### Scenario: 普通仓储不能读到归档任务

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::normalGettersExcludeArchivedDepartmentTasks
- Assertion scope: 计划断言：所有普通 getter 均排除所属部门已删除的任务，包含管理员使用普通查询的情况；团队删除或任务完成本身不构成归档
- Coverage note: 计划方法，尚未实现；覆盖本场景的触发条件与结果断言。

#### Scenario: 管理员归档查询身份校验

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskPermissionTest.java::archiveGetterRequiresAuthenticatedAdministrator
- Assertion scope: 计划断言：在读取归档任务前拒绝；只有真实管理员身份可调用，不能由自报角色或普通任务权限代替
- Coverage note: 计划方法，尚未实现；覆盖本场景的触发条件与结果断言。

#### Scenario: 归档 getter 只返回派生归档任务

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::archiveGettersExcludeOrdinaryDepartmentTasks
- Assertion scope: 计划断言：集合及计数只包含所属部门已逻辑删除的归档任务，单项查询不返回普通任务；团队删除和任务完成均不使任务进入归档结果
- Coverage note: 计划方法，尚未实现；混合有效/已删除部门、已删团队与已完成任务，归档单项、集合和计数仅返回部门已删除的任务。

#### Scenario: 归档只读结果不进入自动工作

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::archiveReadResultsNeverEnterAutomaticWrites
- Assertion scope: 计划断言：不调用普通任务 getter 或返回可继续写入的任务实体，不触发顺延、审核、通知或其他自动写工作；自动工作调用链不能反向使用归档 getter
- Coverage note: 计划方法，尚未实现；覆盖本场景的触发条件与结果断言。

## standard--backend-data-model-common

### Requirement: 通知收件关系保留历史且资格按当前事实派生

#### Scenario: 资格失效保留历史

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationMigrationMysqlTest.java::deliveryActiveHistoryConstraint
- Assertion scope: 计划断言：其历史关系、`readAt` 与个人 `deletedAt` 不变，当前请求按资源权限或事件细筛排除该关系，不另写资格字段

#### Scenario: 资格恢复不复活个人删除

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationMigrationMysqlTest.java::deliveryActiveHistoryConstraint
- Assertion scope: 计划断言：个人 `deletedAt` 保留，该关系不重新进入当前可见集合；不得清空删除时间或另插重复关系绕过个人删除

### Requirement: 任务归属字段非空且单值

#### Scenario: 任务当前归属非空

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskSchemaContractTest.java::taskOwnershipColumnsAndResponsibleDefaults
- Assertion scope: 计划断言：其 `department_id` 与 `responsible_user_id` 均非空且引用真实记录，不出现无部门或无负责人任务

#### Scenario: 负责人只由系统顺延改写

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskSchemaContractTest.java::taskOwnershipColumnsAndResponsibleDefaults
- Assertion scope: 计划断言：整单返回 400 `VALIDATION_FAILED`，其它字段也不写入；负责人只在创建初始或未完成且未归档的系统顺延事务中写入，已完成不可改写，任务版本不得被当作当前负责人来源

#### Scenario: 历史版本不约束当前事实

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskSchemaContractTest.java::taskOwnershipColumnsAndResponsibleDefaults
- Assertion scope: 计划断言：版本中的空部门/负责人或缺字段只作历史审计，不被应用到当前任务，也不通过读取触发顺延

### Requirement: 实体与关系只做逻辑删除并保留历史

#### Scenario: 删除即标记

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskSchemaContractTest.java::logicalDeleteOnlyConstraints
  - [ ] pandora_server/src/com/pandora/server/tests/RelationLifecycleSqliteTest.java::relationLogicalInvalidation
- Assertion scope: 计划断言：按该实体的业务合同处理：任务进入已完成且保留负责人、关联和个人顺序，不设置独立删除标记；其他允许停用的实体才置失效，记录仍在存储中；部门归档不删除任务或业务历史

#### Scenario: 数据访问层仅保留窄删除

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskSchemaContractTest.java::logicalDeleteOnlyConstraints
  - [ ] pandora_server/src/com/pandora/server/tests/RelationLifecycleSqliteTest.java::relationLogicalInvalidation
- Assertion scope: 计划断言：不存在针对业务实体表或 `task_user` 的物理删除方法；显式移除也只置失效

#### Scenario: 显式手动关系行物理移除

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskSchemaContractTest.java::logicalDeleteOnlyConstraints
  - [ ] pandora_server/src/com/pandora/server/tests/RelationLifecycleSqliteTest.java::relationLogicalInvalidation
- Assertion scope: 计划断言：关系行被置失效并保留，用户与任务实体保留；不存在业务实体物理移除路径

#### Scenario: 自动失效不是物理删除

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskSchemaContractTest.java::logicalDeleteOnlyConstraints
  - [ ] pandora_server/src/com/pandora/server/tests/RelationLifecycleSqliteTest.java::relationLogicalInvalidation
- Assertion scope: 计划断言：任务关联、通知收件关系与历史行按各自合同保留；任务负责人顺延也不新增/删除普通任务关联

#### Scenario: 旧归属表退役是模型退役例外

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskSchemaContractTest.java::logicalDeleteOnlyConstraints
  - [ ] pandora_server/src/com/pandora/server/tests/RelationLifecycleSqliteTest.java::relationLogicalInvalidation
- Assertion scope: 计划断言：两张旧表允许被 `DROP`，其历史只保留在 `business_audit_log`；业务实体、任务关联、通知与任务版本不被物理删除
- Coverage note: 本次新增/改写的断言；计划扩展现有测试类或新增同名方法，方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 评论无逻辑删除回退

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskSchemaContractTest.java::logicalDeleteOnlyConstraints
  - [ ] pandora_server/src/com/pandora/server/tests/RelationLifecycleSqliteTest.java::relationLogicalInvalidation
- Assertion scope: 计划断言：不提供删除、停用或恢复方法，公共逻辑删除约定不为禁删评论新增能力；旧 disabled 仅作不可写历史数据过滤标记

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

### Requirement: 目标 schema 与契约启动校验

#### Scenario: 任务删除列不属于目标 schema

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskSchemaContractTest.java::taskDisabledColumnIsRetired
- Assertion scope: 计划断言：`task.disabled` 不存在，Task 无对应字段或方法，任务删除接口未注册；其他实体与任务关联自身的失效字段不被本次退役误删
- Coverage note: 计划方法，尚未实现；覆盖任务独立删除列及调用链完整退役。

#### Scenario: 新列缺失阻止启动

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskSchemaContractTest.java::startupSchemaContractRejectsLegacyAndHalfModel
  - [ ] pandora_actions/test/organization_contract_test.dart::runtimeContractHasNoLegacyOperations
- Assertion scope: 计划断言：启动失败并报告缺失列，不开放业务接口
- Coverage note: 本次新增/改写的断言；计划扩展现有测试类或新增同名方法，方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 旧表存在阻止启动

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskSchemaContractTest.java::startupSchemaContractRejectsLegacyAndHalfModel
  - [ ] pandora_actions/test/organization_contract_test.dart::runtimeContractHasNoLegacyOperations
- Assertion scope: 计划断言：启动失败并报告模型未退役，不注册旧路由、不读取旧表
- Coverage note: 本次新增/改写的断言；计划扩展现有测试类或新增同名方法，方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 旧契约入口未注册

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskSchemaContractTest.java::startupSchemaContractRejectsLegacyAndHalfModel
  - [ ] pandora_actions/test/organization_contract_test.dart::runtimeContractHasNoLegacyOperations
- Assertion scope: 计划断言：旧 `/api/user-departments`、`/api/users/{userId}/teams`、团队成员写接口及其 operation 不存在；旧客户端调用返回 404，不被别名或 fallback 接管
- Coverage note: 本次新增/改写的断言；计划扩展现有测试类或新增同名方法，方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 校验只读

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskSchemaContractTest.java::startupSchemaContractRejectsLegacyAndHalfModel
  - [ ] pandora_actions/test/organization_contract_test.dart::runtimeContractHasNoLegacyOperations
- Assertion scope: 计划断言：只报告并停止启动，不修改 schema、不回填字段、不触发任务/通知修正
- Coverage note: 本次新增/改写的断言；计划扩展现有测试类或新增同名方法，方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

### Requirement: 任务归档仅由部门逻辑删除派生

#### Scenario: 归档无任务写入及独立字段

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskSchemaContractTest.java::archiveDerivedOnlyFromDepartmentDeletion
- Assertion scope: 计划断言：任务归档完全由 task.department_id 指向的部门删除事实派生，不增加归档列，不写 task 或 task_user；其他组织逻辑删除字段保留
- Coverage note: 计划方法，尚未实现；覆盖本场景的触发条件与结果断言。

#### Scenario: 完成与归档独立

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::completedAndArchivedAreIndependentFacts
- Assertion scope: 计划断言：前者仅已完成而未归档，后者均为归档且状态保持原值；归档不强制完成，完成也不触发归档
- Coverage note: 计划方法，尚未实现；覆盖本场景的触发条件与结果断言。
