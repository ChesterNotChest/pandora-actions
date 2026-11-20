# Test Plan

映射只表示计划与待确认关系；所有 `[ ]` 均不代表测试已存在、已运行或已通过。每个要求的计划方法优先扩展现有测试类，不新建 Batch；当前未实现的方法在 Coverage note 明示。

## backend--department

### Requirement: 部门记录标识名称与负责人

#### Scenario: 部门有负责人

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/DepartmentServiceTest.java::leaderAffiliationInvariant
- Assertion scope: 计划断言：该部门记录包含其标识、名称与负责人，负责人有效归属本部门且无团队
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 负责人引用有效用户

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/DepartmentServiceTest.java::leaderAffiliationInvariant
- Assertion scope: 计划断言：拒绝写入并报告该用户不存在，已有部门记录不被修改
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 负责人职位不是部门老总

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/DepartmentServiceTest.java::leaderAffiliationInvariant
- Assertion scope: 计划断言：返回 `VALIDATION_FAILED(leaderId)`，不写入部门；合法在职普通人或现任其他负责人可经任命调任并派生部门老总角色
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 未指定负责人

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/DepartmentServiceTest.java::leaderAffiliationInvariant
- Assertion scope: 计划断言：操作成功，部门负责人为空；不使任何非管理员或创始人自动获得该部门维护范围
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 负责人任命不改变职位

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/DepartmentServiceTest.java::leaderAffiliationInvariant
- Assertion scope: 计划断言：其角色按任命变为部门老总、团队清空，原负责人槽位被释放；不存在“任命不改职位”的独立资料写入口
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

### Requirement: 创始人创立部门并任命负责人

#### Scenario: 创始人创立部门

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/DepartmentServiceTest.java::appointmentRejectsRootsAllowsTransfers
- Assertion scope: 计划断言：该部门存在，被任命者成为该部门负责人并取得部门老总角色
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 管理员指定不合法负责人也不是豁免

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/DepartmentServiceTest.java::appointmentRejectsRootsAllowsTransfers
- Assertion scope: 计划断言：返回 `VALIDATION_FAILED(leaderId)`，不因全局能力放行；合法在职普通人或现任负责人可调任并释放原槽位；已离职/不存在用户按 `NOT_FOUND` 处理
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

### Requirement: 部门任命锁后使用最新用户与槽位事实

#### Scenario: 锁后职位不合格被拒

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserDepartureCascadeSqliteTest.java::appointmentUsesLatestSlot
- Assertion scope: 计划断言：已离职返回 `NOT_FOUND`，管理员/创始人返回 `VALIDATION_FAILED(leaderId)`；若只是已有其他负责人槽，则释放原槽后完成合法调任，不保存半写
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

### Requirement: 离职清空部门负责人并保留部门

#### Scenario: 任命先提交时离职清空负责人

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserDepartureCascadeSqliteTest.java::departureClearsDepartmentLeader
- Assertion scope: 计划断言：离职看到该负责人引用并将其置空，部门记录与离职用户归属字段保留；受影响任务按规则顺延
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

### Requirement: 部门逻辑删除即归档并保留任务

#### Scenario: 删除含团队的部门

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/DepartmentServiceTest.java::archiveDepartmentRetainsTasks
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationBusinessIntegrationTest.java::archiveClearsMembersAndAddsAdminRelation
- Assertion scope: 计划断言：部门及下属团队一并被标记为归档，不再计入有效部门数与团队数；全部成员（含离职人员）归属与槽位清空，任务保留原部门与状态，管理员从归档区只读
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

### Requirement: 部门业务异常按统一错误族映射

#### Scenario: 部门失败按操作条件映射

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/DepartmentControllerTest.java::departmentErrorMatrix
  - [ ] pandora_server/src/com/pandora/server/tests/DepartmentServiceTest.java::dirtyLeaderSlotNotAutoRepaired
- Assertion scope: 计划断言：返回对应稳定 code 和 HTTP 状态，并保持所列数据效果；并覆盖场景表列出的全部字段/结果组合
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 创建被拦截与不存在相区分

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/DepartmentControllerTest.java::departmentErrorMatrix
  - [ ] pandora_server/src/com/pandora/server/tests/DepartmentServiceTest.java::dirtyLeaderSlotNotAutoRepaired
- Assertion scope: 计划断言：前者返回 `NOT_FOUND`，后者返回 `FORBIDDEN`，两者 code 不同，且不透露部门负责人信息
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 负责人不存在拒绝写入

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/DepartmentControllerTest.java::departmentErrorMatrix
  - [ ] pandora_server/src/com/pandora/server/tests/DepartmentServiceTest.java::dirtyLeaderSlotNotAutoRepaired
- Assertion scope: 计划断言：返回 `NOT_FOUND`，不写入该部门，已有部门记录不被修改
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 字段非法先于授权

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/DepartmentControllerTest.java::departmentErrorMatrix
  - [ ] pandora_server/src/com/pandora/server/tests/DepartmentServiceTest.java::dirtyLeaderSlotNotAutoRepaired
- Assertion scope: 计划断言：返回 `VALIDATION_FAILED` 并指明字段，不进入目标读取或权限判定
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 基准无权不读目标

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/DepartmentControllerTest.java::departmentErrorMatrix
  - [ ] pandora_server/src/com/pandora/server/tests/DepartmentServiceTest.java::dirtyLeaderSlotNotAutoRepaired
- Assertion scope: 计划断言：先返回 `FORBIDDEN`，不读取部门或负责人
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 部门老总遇不存在部门

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/DepartmentControllerTest.java::departmentErrorMatrix
  - [ ] pandora_server/src/com/pandora/server/tests/DepartmentServiceTest.java::dirtyLeaderSlotNotAutoRepaired
- Assertion scope: 计划断言：返回 `FORBIDDEN`，不以 `NOT_FOUND` 泄露部门是否存在
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 管理员遇不存在部门

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/DepartmentControllerTest.java::departmentErrorMatrix
  - [ ] pandora_server/src/com/pandora/server/tests/DepartmentServiceTest.java::dirtyLeaderSlotNotAutoRepaired
- Assertion scope: 计划断言：返回 `NOT_FOUND`，不写入或归档任何部门
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 不合法负责人按校验失败处理

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/DepartmentControllerTest.java::departmentErrorMatrix
  - [ ] pandora_server/src/com/pandora/server/tests/DepartmentServiceTest.java::dirtyLeaderSlotNotAutoRepaired
- Assertion scope: 计划断言：返回 `VALIDATION_FAILED(400, leaderId)`，不写入部门；合法在职普通人或现任负责人可调任；离职/不存在用户按 `NOT_FOUND` 处理
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 目标不存在仍为 404

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/DepartmentControllerTest.java::departmentErrorMatrix
  - [ ] pandora_server/src/com/pandora/server/tests/DepartmentServiceTest.java::dirtyLeaderSlotNotAutoRepaired
- Assertion scope: 计划断言：仍返回 `NOT_FOUND`，不因负责人层级校验改为 400
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 持久化失败不改记录

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/DepartmentControllerTest.java::departmentErrorMatrix
  - [ ] pandora_server/src/com/pandora/server/tests/DepartmentServiceTest.java::dirtyLeaderSlotNotAutoRepaired
- Assertion scope: 计划断言：返回 `INTERNAL_ERROR` 且不含堆栈，名称、负责人、成员归属与受影响任务保持原值
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 历史脏槽位阻断而非自动修复

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/DepartmentControllerTest.java::departmentErrorMatrix
  - [ ] pandora_server/src/com/pandora/server/tests/DepartmentServiceTest.java::dirtyLeaderSlotNotAutoRepaired
- Assertion scope: 计划断言：返回 `STATE_CONFLICT` 并报告不变量，不静默清槽、不择一保留；读取同样不偷偷修复
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

### Requirement: 部门接口面

#### Scenario: 集合读取

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/DepartmentControllerTest.java::departmentEndpointsAndArchiveDelete
- Assertion scope: 计划断言：返回统一结构，数据字段为分页的未归档部门摘要集合
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 按名称过滤

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/DepartmentControllerTest.java::departmentEndpointsAndArchiveDelete
- Assertion scope: 计划断言：只返回未归档且部门名包含该片段的部门；无匹配时返回成功的空集合
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 创建与修改的端点分离

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/DepartmentControllerTest.java::departmentEndpointsAndArchiveDelete
- Assertion scope: 计划断言：前者返回 `FORBIDDEN`，后者在其负责该部门时放行
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 删除端点

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/DepartmentControllerTest.java::departmentEndpointsAndArchiveDelete
- Assertion scope: 计划断言：执行逻辑删除/归档，部门与团队失效、成员与槽清空、任务补管理员关联并保留原状态与历史；不物理删除任何记录
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

### Requirement: 部门归档保留任务与历史

#### Scenario: 归档保留任务

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/DepartmentServiceTest.java::archiveRetainsTasksAndClearsAffiliations
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationBusinessIntegrationTest.java::archiveEligibilityNoSuccessionNoBackfill
- Assertion scope: 计划断言：其任务仍存在且保留原状态、完成时间、创建人、历史负责人、关联与历史，不被删除或挂到其他部门；归档事务补入管理员关联
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 归档清空在职与离职成员归属

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/DepartmentServiceTest.java::archiveRetainsTasksAndClearsAffiliations
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationBusinessIntegrationTest.java::archiveEligibilityNoSuccessionNoBackfill
- Assertion scope: 计划断言：全部人员的部门/团队字段被清空、负责人槽被清空，包括离职人员；用户、任务与历史记录保留
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 归档只读且免普通顺延

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/DepartmentServiceTest.java::archiveRetainsTasksAndClearsAffiliations
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationBusinessIntegrationTest.java::archiveEligibilityNoSuccessionNoBackfill
- Assertion scope: 计划断言：管理员只读任务；系统不补入部门负责人/创始人作为普通负责人、不重审、不补投历史通知；归档管理员关联已在归档事务建立
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 归档幂等

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/DepartmentServiceTest.java::archiveRetainsTasksAndClearsAffiliations
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationBusinessIntegrationTest.java::archiveEligibilityNoSuccessionNoBackfill
- Assertion scope: 计划断言：部门只进入归档状态一次，团队、用户字段、管理员关联与任务数据不重复改写或报错；已归档任务历史负责人保持原值
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

### Requirement: 部门负责人槽与成员归属一致性

#### Scenario: 负责人必须属于本部门且无团队

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationInvariantConcurrencySqliteTest.java::deptLeaderSlotInvariant
  - [ ] pandora_server/src/com/pandora/server/tests/UserDepartureCascadeSqliteTest.java::moveAndRemoveReleaseLeaderSlot
- Assertion scope: 计划断言：该用户在职、部门 D、团队为空；若任一项不成立，则该槽位为非法状态并阻断迁移/写入
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 部门老总调任团队长释放部门槽

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationInvariantConcurrencySqliteTest.java::deptLeaderSlotInvariant
  - [ ] pandora_server/src/com/pandora/server/tests/UserDepartureCascadeSqliteTest.java::moveAndRemoveReleaseLeaderSlot
- Assertion scope: 计划断言：原部门负责人槽清空，团队与部门归属同事务写入，角色改为团队长，不允许同时保留两个领导槽
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 移除部门负责人清槽

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationInvariantConcurrencySqliteTest.java::deptLeaderSlotInvariant
  - [ ] pandora_server/src/com/pandora/server/tests/UserDepartureCascadeSqliteTest.java::moveAndRemoveReleaseLeaderSlot
- Assertion scope: 计划断言：部门负责人槽清空，旧团队/归属按规则清理，普通移动保留合法新归属；不能出现引用仍指向已离开用户
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 读取不修复历史槽位

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationInvariantConcurrencySqliteTest.java::deptLeaderSlotInvariant
  - [ ] pandora_server/src/com/pandora/server/tests/UserDepartureCascadeSqliteTest.java::moveAndRemoveReleaseLeaderSlot
- Assertion scope: 计划断言：只返回真实事实或明确异常，不自动改用户部门、团队或负责人字段；显式修正/迁移后才恢复合法
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

## backend--notification

### Requirement: 请求按处理权限投递而结果按任务相关性投递

#### Scenario: 部门老总与团队长共同收到请求

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::requestRecipientCurrentReviewer
  - [ ] pandora_server/src/com/pandora/server/tests/TaskNotificationServiceTest.java::resultRecipientsResponsibleAndAssignees
- Assertion scope: 计划断言：只有团队长（当前唯一审核人）建立请求收件关系；部门老总、同部门其他负责人、历史创建人及仅有查看权的关联人不因可见或更高层级收到请求
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 结果接收者去重

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::requestRecipientCurrentReviewer
  - [ ] pandora_server/src/com/pandora/server/tests/TaskNotificationServiceTest.java::resultRecipientsResponsibleAndAssignees
- Assertion scope: 计划断言：当前负责人仅收一条结果通知，仍可见的关联人收到通知，失去查看权者不建立本次新增关系；其既有历史关系保留并按当前权限脱敏
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 没有合法处理人

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::requestRecipientCurrentReviewer
  - [ ] pandora_server/src/com/pandora/server/tests/TaskNotificationServiceTest.java::resultRecipientsResponsibleAndAssignees
- Assertion scope: 计划断言：按当前任务负责人/创始人兜底继续解析，不自动通过、不新建审核轮次，也不为无权人员制造通知
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 创始人经部门锚点收到管理员任务的审核请求

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::requestRecipientCurrentReviewer
  - [ ] pandora_server/src/com/pandora/server/tests/TaskNotificationServiceTest.java::resultRecipientsResponsibleAndAssignees
- Assertion scope: 计划断言：创始人经任务所属部门组织锚点可查看该任务，并按“查看通过后的事件候选”建立审核请求关系；不新增多审核人
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 负责人顺延后请求改投新审核人

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::requestRecipientCurrentReviewer
  - [ ] pandora_server/src/com/pandora/server/tests/TaskNotificationServiceTest.java::resultRecipientsResponsibleAndAssignees
- Assertion scope: 计划断言：现有开放请求的当前收件资格切换到新审核人，旧审核人移出当前集合；不新增审核轮次、不自动处理、不改任务状态
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 历史创建人不是结果收件人

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::requestRecipientCurrentReviewer
  - [ ] pandora_server/src/com/pandora/server/tests/TaskNotificationServiceTest.java::resultRecipientsResponsibleAndAssignees
- Assertion scope: 计划断言：结果通知不投给该历史创建人；只有其按当前查看锚点重新成为有效关系时才可能因当前身份获得资格
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 自审结果包含本人且不生成请求

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::requestRecipientCurrentReviewer
  - [ ] pandora_server/src/com/pandora/server/tests/TaskNotificationServiceTest.java::resultRecipientsResponsibleAndAssignees
- Assertion scope: 计划断言：不生成待处理审核/验收请求；审核/验收结果集合仍包含当前负责人本人（即使其是实际操作者）和有效关联人，去重后各一条
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

### Requirement: 历史通知收件关系刷新且按当前权限脱敏

#### Scenario: 调离团队后历史通知仍存在

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::historyDeliveryActiveRefresh
- Assertion scope: 计划断言：历史关系行与读态保留，但被置无效并移出当前通知列表、未读与处理入口；响应不保留任务正文、名称、人员或目标入口
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 新任负责人不补发历史

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::historyDeliveryActiveRefresh
- Assertion scope: 计划断言：除部门归档外，现有相关事件可按当前规则为其增补有效收件关系；旧审核人移出有效集合；不得新建事件、重置旧读态/个人删除或伪造处理结果；归档任务不补投
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 目标已删除或不存在

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::historyDeliveryActiveRefresh
- Assertion scope: 计划断言：历史行与读态保留，但当前有效资格置无效并移出当前列表；旧页面只返回“相关内容已不可用”的中性说明，禁用目标访问，不返回任务名称、正文或敏感详情
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

### Requirement: 查看型事件仅投递给相关且当前可见的人

#### Scenario: 多种身份重叠与跨资源同号

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::commentRecipientUnion
- Assertion scope: 计划断言：同一事件只投递一条关系，排除本次作者和失权/离职人员，参与者仅从匹配 targetType 与 targetId 的有效评论获取
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 只读目标产生评论通知

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::commentRecipientUnion
- Assertion scope: 计划断言：评论与查看型通知同事务保存，不要求原文可编辑，不改变原文、任务状态或 AI 报告；归档任务只读，不产生新评论通知
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 任务评论收件人按当前负责人与评论者

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::commentRecipientUnion
- Assertion scope: 计划断言：收件候选为当前负责人、有效关联人和历史有效评论作者（去重、排除本次作者），失效关联人不新增；三人均须通过当前查看/在职/个人删除过滤
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 日志评论只取作者与历史评论者

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::commentRecipientUnion
- Assertion scope: 计划断言：日志作者及仍满足查看/在职的历史评论者获得候选，失权者不新增；不把任务负责人规则套到日志
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

### Requirement: 自审通过产生即时审核通过结果

#### Scenario: 免审创建即时通过

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskAutomaticApprovalNotificationTest.java::selfReviewAtomicEvents
- Assertion scope: 计划断言：任务进入进行中，当前负责人与有效关联人中仍在职且可查看者各收到一条审核通过通知；不产生审核申请
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 免审实际编辑即时通过

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskAutomaticApprovalNotificationTest.java::selfReviewAtomicEvents
- Assertion scope: 计划断言：每次实际业务变更产生一条审核通过结果，按变更后当前负责人与有效关联人投递；不产生内容更新或审核申请事件
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 无变化保存不通知

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskAutomaticApprovalNotificationTest.java::selfReviewAtomicEvents
- Assertion scope: 计划断言：不新增审核通过、审核申请或内容更新通知
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 免审重新提交隔离旧轮次

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskAutomaticApprovalNotificationTest.java::selfReviewAtomicEvents
- Assertion scope: 计划断言：任务进入进行中并仅产生一次新的通过结果，旧请求不能再次处理，不制造等待人工处理的新请求
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 即时通过通知失败回滚

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskAutomaticApprovalNotificationTest.java::selfReviewAtomicEvents
- Assertion scope: 计划断言：创建、实际编辑或重新提交连同通知整体回滚，不保留已变更业务或半条结果
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 最高层本人验收即时完成

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskAutomaticApprovalNotificationTest.java::selfReviewAtomicEvents
- Assertion scope: 计划断言：同事务生成一条 `TASK_CLOSED` 自动结果，向当前负责人与有效关联人中可查看者投递，不生成 `TASK_CLOSE_REQUESTED`；旧开放请求失效，失败整体回滚
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 最高层实际编辑待审核任务即时通过

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskAutomaticApprovalNotificationTest.java::selfReviewAtomicEvents
- Assertion scope: 计划断言：原子发布一次 `TASK_REVIEW_APPROVED` 自动结果并失效旧请求；不是当前审核人时保持待审核
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 普通当前审核人编辑待审核任务即时通过

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskAutomaticApprovalNotificationTest.java::selfReviewAtomicEvents
- Assertion scope: 计划断言：同样即时通过、失效旧请求并产生一次审核通过结果；只有实际编辑者不是当前审核人时才保持待审核
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 顺延不产生自审结果

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskAutomaticApprovalNotificationTest.java::selfReviewAtomicEvents
- Assertion scope: 计划断言：不产生审核通过/驳回/完成结果，不新建轮次，只刷新现有事件收件资格
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

### Requirement: 接收规则复用权威权限与关系事实

#### Scenario: 权限规则变化与候选完整性

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::candidateRulesReuseAuthoritativeFacts
- Assertion scope: 计划断言：新事件与刷新按当前判断投递，不被通知层复制的角色名单覆盖；历史事件保留读态，归档不补投
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

### Requirement: 通知列表与详情只按本人收件关系授权

#### Scenario: 无关系即不显示

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::activeRecipientListDetailParity
  - [ ] pandora_server/src/com/pandora/server/tests/TaskNotificationInboxContractTest.java::inactiveHistoryNotInCurrentInbox
- Assertion scope: 计划断言：列表不含该通知；知道通知标识也不能读取其详情或标为已读，不以目标权限代替收件关系
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 稳定分页和默认顺序

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::activeRecipientListDetailParity
  - [ ] pandora_server/src/com/pandora/server/tests/TaskNotificationInboxContractTest.java::inactiveHistoryNotInCurrentInbox
- Assertion scope: 计划断言：按通知标识倒序稳定排列，分页 total 与列表使用相同的有效收件谓词，处理状态不改变默认排序
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

### Requirement: 每人已读独立且未读统计不排除已处理

#### Scenario: 甲处理但乙未读

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::unreadOnlyActiveUnread
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationApiMysqlTest.java::markReadIdempotentAndProcessedUnread
- Assertion scope: 计划断言：乙仍有未读计数；甲的处理不会替乙清除红点或写入已读时间
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 已处理但资格仍有效仍计未读

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::unreadOnlyActiveUnread
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationApiMysqlTest.java::markReadIdempotentAndProcessedUnread
- Assertion scope: 计划断言：该通知继续计入未读与 UNREAD 集合，不因处理状态自动失效或自动标读
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 详情成功后标已读

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::unreadOnlyActiveUnread
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationApiMysqlTest.java::markReadIdempotentAndProcessedUnread
- Assertion scope: 计划断言：仅本人首次已读时间写入，重复提交不再次减数；详情或写入失败时保留真实未读状态
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 已建立未读快照的并发标读

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::unreadOnlyActiveUnread
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationApiMysqlTest.java::markReadIdempotentAndProcessedUnread
- Assertion scope: 计划断言：两次返回同一个非空首次已读时间，后者未读数反映已提交读态；其他收件人的读态保持独立，不返回更新前快照中的空时间
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

### Requirement: 公共发布与业务变更原子且去重

#### Scenario: 通知写入失败

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::publishAtomicAndRefreshExistingEvent
  - [ ] pandora_server/src/com/pandora/server/tests/TaskNotificationServiceTest.java::sameEventIdempotentRecipientRefresh
- Assertion scope: 计划断言：整次事务回滚，任务、请求结案、结果事件和关系均不留下半成功记录
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 重试已存在事件

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::publishAtomicAndRefreshExistingEvent
  - [ ] pandora_server/src/com/pandora/server/tests/TaskNotificationServiceTest.java::sameEventIdempotentRecipientRefresh
- Assertion scope: 计划断言：返回原事件，按当前规则重算有效收件关系：新合格者增补、不再合格者置无效并移出当前集合；不重复有效关系、不重置读态/个人删除/处理结果、不改变原发生时间
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

### Requirement: 查看型通知沿用原子发布和当前目标脱敏

#### Scenario: 日志或评论不可用与失权

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::viewEventReplayRefresh
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationJournalMaskingMysqlTest.java::viewEventMaskingAndReplay
- Assertion scope: 计划断言：历史关系行与读态保留，但当前有效资格置无效并移出列表/详情入口；返回中性说明和独立读态，隐藏评论 id 与目标敏感内容，禁止目标访问
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

### Requirement: 通知组合筛选在分页前执行

#### Scenario: 未读与评论跨页组合

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationApiMysqlTest.java::filterBeforePagingWithActivePredicate
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::activeFilterTotalAndUnread
- Assertion scope: 计划断言：只返回本人当前有效、未读的评论，total/last 为该交集，重复时间仍按 id 倒序，无漏项或其他收件人内容
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 当前处理权被撤销

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationApiMysqlTest.java::filterBeforePagingWithActivePredicate
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::activeFilterTotalAndUnread
- Assertion scope: 计划断言：该关系有效资格置无效并退出 ALL/UNREAD/PENDING 及未读计数；历史行与 readAt 保留，不自动减少历史处理记录；若仅请求已处理但收件资格未变，仍保留当前有效关系与读态
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

### Requirement: 人事与任务变化刷新收件关系并保留读态

#### Scenario: 人事变化新增合格收件人

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::deliveryActiveIntersection
  - [ ] pandora_server/src/com/pandora/server/tests/TaskNotificationInboxContractTest.java::refreshInboxWithoutReset
- Assertion scope: 计划断言：该任务相关既有通知按事件类型为其增补收件关系，已读与处理状态不被重置
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 任务变化刷新关联通知

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::deliveryActiveIntersection
  - [ ] pandora_server/src/com/pandora/server/tests/TaskNotificationInboxContractTest.java::refreshInboxWithoutReset
- Assertion scope: 计划断言：相关通知的有效收件集合按当前事实和事件类型有增有减，旧资格置无效，重复触发不产生重复关系
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 旧审核人移出有效集合

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::deliveryActiveIntersection
  - [ ] pandora_server/src/com/pandora/server/tests/TaskNotificationInboxContractTest.java::refreshInboxWithoutReset
- Assertion scope: 计划断言：其请求关系的有效资格置无效，不再出现在当前请求列表、未读与处理入口；历史行、`readAt` 与处理结果保留
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 负责人顺延切换现有请求收件资格

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::deliveryActiveIntersection
  - [ ] pandora_server/src/com/pandora/server/tests/TaskNotificationInboxContractTest.java::refreshInboxWithoutReset
- Assertion scope: 计划断言：同一开放请求按当前查看和当前唯一审核人筛选，新审核人未个人删除时获有效关系，旧审核人退出；不新建审核轮次、不改状态、不因新审核人同时是关联人而自动处理
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 通知交集条件逐项生效

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::deliveryActiveIntersection
  - [ ] pandora_server/src/com/pandora/server/tests/TaskNotificationInboxContractTest.java::refreshInboxWithoutReset
- Assertion scope: 计划断言：该用户不进入当前有效集合；只有查看、事件候选、在职、未删除四项同时满足才置有效
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 个人删除不被刷新复活

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::deliveryActiveIntersection
  - [ ] pandora_server/src/com/pandora/server/tests/TaskNotificationInboxContractTest.java::refreshInboxWithoutReset
- Assertion scope: 计划断言：`deletedAt` 保留，不因重新具备资格而恢复可见；其他收件人不受影响
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 幂等重放

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::deliveryActiveIntersection
  - [ ] pandora_server/src/com/pandora/server/tests/TaskNotificationInboxContractTest.java::refreshInboxWithoutReset
- Assertion scope: 计划断言：每个通知与用户至多一条关系，有效资格状态幂等收敛，不改变已读时间、个人删除或结案结果
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 归档免补投

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::deliveryActiveIntersection
  - [ ] pandora_server/src/com/pandora/server/tests/TaskNotificationInboxContractTest.java::refreshInboxWithoutReset
- Assertion scope: 计划断言：不新增历史通知收件关系、不触发普通负责人顺延；管理员只读任务与通知历史，非管理员按当前权限脱敏
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 日志作者和评论者人事变化刷新收件关系

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::journalPersonnelChangesRefreshRecipients
- Assertion scope: 计划断言：按日志当前查看、事件候选、在职与未个人删除重算收件关系，有增有减且保留读态、个人删除与共享处理历史；不新增事件或轮次，不修改同号任务，不对日志执行任务负责人顺延或部门锚点授权
- Coverage note: 计划在现有测试类中新增上述方法，参数化覆盖本场景；方法与断言待实现，映射保持 [ ]。

### Requirement: 归档任务通知只读脱敏

#### Scenario: 归档后不产生新通知

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::archiveMaskingAndNoBackfill
  - [ ] pandora_server/src/com/pandora/server/tests/TaskNotificationInboxContractTest.java::archiveInboxReadOnly
- Assertion scope: 计划断言：不新建请求/结果事件，不补投历史；开放请求按归档只读合同结案或保留历史结果，不产生可处理动作
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 非管理员历史通知脱敏

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::archiveMaskingAndNoBackfill
  - [ ] pandora_server/src/com/pandora/server/tests/TaskNotificationInboxContractTest.java::archiveInboxReadOnly
- Assertion scope: 计划断言：仅返回中性说明、通知时间、本人读态与历史处理状态，隐藏任务名称、正文、人员与跳转；管理员按归档区读取
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

### Requirement: 当前有效收件集合与单项访问一致

#### Scenario: 集合与单项一致

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::listDetailDeliveryActiveParity
- Assertion scope: 计划断言：只有当前有效关系同时出现在列表并允许读取详情；集合 total、详情与标读资格一致，未读额外按 `readAt` 统计；处理入口另按开放轮次与当前审核资格判断
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 旧收件关系不放行

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::listDetailDeliveryActiveParity
- Assertion scope: 计划断言：详情、标读和处理入口拒绝或脱敏，不凭历史行恢复当前资格
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 个人删除不复活且单项仍拒

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::listDetailDeliveryActiveParity
- Assertion scope: 计划断言：列表与详情均不恢复，`deletedAt` 保持；其他有效收件人与共享处理结果不变
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 任务和日志同号不混用

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::listDetailDeliveryActiveParity
- Assertion scope: 计划断言：以 targetType + targetId + 本人关系匹配，另一类不因同号或旧缓存放行
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 结果与日志通知读取不要求审核资格

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::readNotificationWithoutReviewEligibility
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationApiMysqlTest.java::readProcessAuthorizationSeparation
- Assertion scope: 计划断言：允许列表、详情与标读，未读只按本人 `readAt` 计算；不得仅因无审核资格拒绝读取，也不得因此获得处理开放请求的资格
- Coverage note: 计划在现有测试类中新增上述方法，参数化覆盖本场景；方法与断言待实现，映射保持 [ ]。

## backend--role-permission

### Requirement: 放行准则的语义

#### Scenario: 拦截准则

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/PermissionEvaluatorTest.java::hieSlfSemantics
- Assertion scope: 计划断言：该操作一律被拒绝，不因该用户与资源的关系而放行
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 资源本身关联人准则

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/PermissionEvaluatorTest.java::hieSlfSemantics
- Assertion scope: 计划断言：只比较该表规定的资源本身关联人；任务比较当前负责人而非历史创建人，部门与团队比较负责人，组织树只提供当前有效负责人事实
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

### Requirement: 权限矩阵决定放行结果

#### Scenario: 权限配置保留权威矩阵

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/PermissionMatrixSeedTest.java::taskMatrixAndResponsibleEdit
  - [ ] pandora_server/src/com/pandora/server/tests/PermissionEvaluatorTest.java::taskEditResponsibleOnly
- Assertion scope: 计划断言：放行准则与下表一致（完全放行 = `mng`，自己或下级 = `hie`，自己 = `slf`，创建者 = `crt`，拦截 = `stp`）；并覆盖场景表列出的全部字段/结果组合
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 员工修改他人创建的任务

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/PermissionMatrixSeedTest.java::taskMatrixAndResponsibleEdit
  - [ ] pandora_server/src/com/pandora/server/tests/PermissionEvaluatorTest.java::taskEditResponsibleOnly
- Assertion scope: 计划断言：系统拦截该操作；关联事实、更高职位、历史创建人或部门组织锚点本身都不授予编辑权
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 管理端可增改部门

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/PermissionMatrixSeedTest.java::taskMatrixAndResponsibleEdit
  - [ ] pandora_server/src/com/pandora/server/tests/PermissionEvaluatorTest.java::taskEditResponsibleOnly
- Assertion scope: 计划断言：系统放行；归档部门只读，不因完全放行准则获得编辑权
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 员工不能增改团队

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/PermissionMatrixSeedTest.java::taskMatrixAndResponsibleEdit
  - [ ] pandora_server/src/com/pandora/server/tests/PermissionEvaluatorTest.java::taskEditResponsibleOnly
- Assertion scope: 计划断言：系统按团队增改的拦截配置拒绝该操作
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

### Requirement: hier 由组织树锚点向上命中

#### Scenario: 职位较低且不在同一团队

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationSubordinateSqliteTest.java::anchorHierMatrix
  - [ ] pandora_server/src/com/pandora/server/tests/PermissionEvaluatorTest.java::rootPeerAndDepartmentAnchor
- Assertion scope: 计划断言：该员工仍是下级；其他部门的员工不是下级
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 团队长只管理本人团队员工

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationSubordinateSqliteTest.java::anchorHierMatrix
  - [ ] pandora_server/src/com/pandora/server/tests/PermissionEvaluatorTest.java::rootPeerAndDepartmentAnchor
- Assertion scope: 计划断言：只有本人负责团队内具有有效成员关系的员工算下级；同部门或单纯职位较低不构成授权
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 多组织与失效关系

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationSubordinateSqliteTest.java::anchorHierMatrix
  - [ ] pandora_server/src/com/pandora/server/tests/PermissionEvaluatorTest.java::rootPeerAndDepartmentAnchor
- Assertion scope: 计划断言：下级只按当前有效结构树判定，不保留曾隶属的多个组织，也不因曾经可见保留资格
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 同级不算下级

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationSubordinateSqliteTest.java::anchorHierMatrix
  - [ ] pandora_server/src/com/pandora/server/tests/PermissionEvaluatorTest.java::rootPeerAndDepartmentAnchor
- Assertion scope: 计划断言：二者同级，不互为下级；同等层级之间不能仅凭职位数值产生 hier 路径
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 人员锚点自身及上级命中

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationSubordinateSqliteTest.java::anchorHierMatrix
  - [ ] pandora_server/src/com/pandora/server/tests/PermissionEvaluatorTest.java::rootPeerAndDepartmentAnchor
- Assertion scope: 计划断言：命中该员工本人及其实际有效结构树祖先；是否经过团队、部门节点由其真实归属决定，不为候选池或部门直属成员虚构团队路径，不命中无关分支
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 部门直属成员的上级集合

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationSubordinateSqliteTest.java::anchorHierMatrix
  - [ ] pandora_server/src/com/pandora/server/tests/PermissionEvaluatorTest.java::rootPeerAndDepartmentAnchor
- Assertion scope: 计划断言：上级集合仅包含 D 的有效部门负责人及创始人、管理员；D 下各团队负责人、其他部门负责人和普通同事均不在该集合
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 候选池成员的上级集合

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationSubordinateSqliteTest.java::anchorHierMatrix
  - [ ] pandora_server/src/com/pandora/server/tests/PermissionEvaluatorTest.java::rootPeerAndDepartmentAnchor
- Assertion scope: 计划断言：该人员具有顶层直属成员锚点，上级集合仅包含创始人和管理员；任何部门负责人、团队负责人均不在该集合；本人仍可按人员锚点自身命中，离职人员不得以空归属取得该路径
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 团队成员上级集合与部门定位等价

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationSubordinateSqliteTest.java::anchorHierMatrix
  - [ ] pandora_server/src/com/pandora/server/tests/PermissionEvaluatorTest.java::rootPeerAndDepartmentAnchor
- Assertion scope: 计划断言：上级集合仅包含 T 的有效团队负责人、D 的有效部门负责人及创始人、管理员；按 T 所属部门或员工所属部门定位得到完全相同的集合；其他团队负责人和无关分支不命中
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 组织锚点命中负责人与上级

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationSubordinateSqliteTest.java::anchorHierMatrix
  - [ ] pandora_server/src/com/pandora/server/tests/PermissionEvaluatorTest.java::rootPeerAndDepartmentAnchor
- Assertion scope: 计划断言：D 锚点命中 D 的当前有效负责人、创始人与管理员；T 锚点命中 T 的当前有效负责人及其上方的 D 负责人、创始人与管理员；均不命中普通成员或无关分支负责人
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 根同级人员锚点不互为上级

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationSubordinateSqliteTest.java::anchorHierMatrix
  - [ ] pandora_server/src/com/pandora/server/tests/PermissionEvaluatorTest.java::rootPeerAndDepartmentAnchor
- Assertion scope: 计划断言：创始人路径不命中同级管理员，管理员路径也不命中同级创始人；以部门节点为锚点时二人都命中
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 负责人槽位位置不改变路径

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationSubordinateSqliteTest.java::anchorHierMatrix
  - [ ] pandora_server/src/com/pandora/server/tests/PermissionEvaluatorTest.java::rootPeerAndDepartmentAnchor
- Assertion scope: 计划断言：hier 仍按该槽位事实与用户实际归属判定，不因 UI 位置、目录可见性或缓存改变路径
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 权限组与职位枚举不产生路径

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationSubordinateSqliteTest.java::anchorHierMatrix
  - [ ] pandora_server/src/com/pandora/server/tests/PermissionEvaluatorTest.java::rootPeerAndDepartmentAnchor
- Assertion scope: 计划断言：不因职位数值、权限组名称或部门目录可见性取得 hier；不新增第二棵权限树或缓存授权图
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

### Requirement: 组织归属不得包含高于组织层级的人员

#### Scenario: 部门老总不能成为团队成员或负责人

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationInvariantConcurrencySqliteTest.java::leaderSlotTransferMatrix
  - [ ] pandora_server/src/com/pandora/server/tests/UserAffiliationSqliteTest.java::legalTransferReleasesOldSlot
- Assertion scope: 计划断言：同一事务先释放其部门负责人槽位与旧归属：普通成员栈派生员工，团队负责人槽派生团队长；不得保留部门负责人槽位兼任
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 创始人不能被纳入部门

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationInvariantConcurrencySqliteTest.java::leaderSlotTransferMatrix
  - [ ] pandora_server/src/com/pandora/server/tests/UserAffiliationSqliteTest.java::legalTransferReleasesOldSlot
- Assertion scope: 计划断言：服务端拒绝写入，该用户的全局权限不构成合法归属依据
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 部门负责人职位必须对应

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationInvariantConcurrencySqliteTest.java::leaderSlotTransferMatrix
  - [ ] pandora_server/src/com/pandora/server/tests/UserAffiliationSqliteTest.java::legalTransferReleasesOldSlot
- Assertion scope: 计划断言：返回 `VALIDATION_FAILED(leaderId)`，不写入部门负责人；合法在职普通人或现任负责人可经调任释放原槽位并派生部门老总；已离职/不存在用户按引用存在性拒绝
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 团队负责人职位必须对应

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationInvariantConcurrencySqliteTest.java::leaderSlotTransferMatrix
  - [ ] pandora_server/src/com/pandora/server/tests/UserAffiliationSqliteTest.java::legalTransferReleasesOldSlot
- Assertion scope: 计划断言：返回 `VALIDATION_FAILED(leaderId)`，不写入团队负责人；合法在职员工、团队长或现任部门老总可经调任释放原槽位并派生团队长；已离职/不存在用户按引用存在性拒绝
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 合法层级仍须有操作权限

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationInvariantConcurrencySqliteTest.java::leaderSlotTransferMatrix
  - [ ] pandora_server/src/com/pandora/server/tests/UserAffiliationSqliteTest.java::legalTransferReleasesOldSlot
- Assertion scope: 计划断言：即使目标人员符合团队层级，仍按组织范围拒绝操作
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 部门老总合法调任团队长

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationInvariantConcurrencySqliteTest.java::leaderSlotTransferMatrix
  - [ ] pandora_server/src/com/pandora/server/tests/UserAffiliationSqliteTest.java::legalTransferReleasesOldSlot
- Assertion scope: 计划断言：同一事务释放部门负责人槽、清空团队后的员工归属，再写团队与部门归属并派生团队长；不按“已有槽位/部门不同”拒绝
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 普通栈写入释放原领导槽

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationInvariantConcurrencySqliteTest.java::leaderSlotTransferMatrix
  - [ ] pandora_server/src/com/pandora/server/tests/UserAffiliationSqliteTest.java::legalTransferReleasesOldSlot
- Assertion scope: 计划断言：原负责人槽被释放、普通成员角色派生为员工，新归属符合单值与团队部门一致性；不能留下领导槽或旧角色
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

### Requirement: 任务审核资格独立核验当前审核人

#### Scenario: 队长审核员工任务

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskReviewTest.java::globalPermissionCannotReview
- Assertion scope: 计划断言：可按下级资格审核；同部门其他团队或其他部门员工的任务拒绝审核
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 部门老总只审核本部门下级任务

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskReviewTest.java::globalPermissionCannotReview
- Assertion scope: 计划断言：当前负责人须归属本人负责的有效部门；其他部门负责人被拒绝，实际审核仍复核任务状态
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 关联上级但操作者同级

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskReviewTest.java::globalPermissionCannotReview
- Assertion scope: 计划断言：因其不是当前审核人而拒绝审核，关联事实不改变结论
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 管理员审核创始人任务

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskReviewTest.java::globalPermissionCannotReview
- Assertion scope: 计划断言：因审核人解析不允许而拒绝，不以完全放行的一般编辑配置绕过资格
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 旧审核人不是当前审核人

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskReviewTest.java::globalPermissionCannotReview
- Assertion scope: 计划断言：按当前审核人拒绝，任务状态与旧处理记录不变，不因历史收件关系放行
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 多重身份当前审核人可审核

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskReviewTest.java::globalPermissionCannotReview
- Assertion scope: 计划断言：按当前审核人身份允许审核，不因关联人/历史创建人/根身份条款否决；仍须通过任务查看和状态校验
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

### Requirement: 权限判断接口只读且单资源与集合同源

#### Scenario: 单资源与集合一致

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/PermissionEvaluatorTest.java::singleSetParity
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationAccessEndToEndMysqlTest.java::readOnlyNoRepair
- Assertion scope: 计划断言：使用同一有效负责人/关联人人员锚点与部门组织锚点并集，单资源为 true 当且仅当该任务属于集合，分页 total 不因调用方向不同而改变
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 纯判断不写数据

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/PermissionEvaluatorTest.java::singleSetParity
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationAccessEndToEndMysqlTest.java::readOnlyNoRepair
- Assertion scope: 计划断言：任务、负责人、关联、通知、用户、部门与团队数据均不变，不产生顺延、收件关系或审计副作用；非法负责人只安全拒绝/明确报错
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 两类锚点调用同一 hier 原语

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/PermissionEvaluatorTest.java::singleSetParity
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationAccessEndToEndMysqlTest.java::readOnlyNoRepair
- Assertion scope: 计划断言：两者命中同一组织结构树原语；不出现 task 专属“创始人/老总直接允许”分支，也不以部门目录查看权冒充任务 hier
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 脏数据读取不修复

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/PermissionEvaluatorTest.java::singleSetParity
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationAccessEndToEndMysqlTest.java::readOnlyNoRepair
- Assertion scope: 计划断言：返回安全拒绝或明确异常，不自动写负责人、部门、槽位、关系或通知；修复必须走显式组织事实修正/迁移
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

### Requirement: 任命驱动角色与单一岗位

#### Scenario: 任命部门负责人

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserAffiliationSqliteTest.java::roleDerivationAndLegalTransfer
- Assertion scope: 计划断言：同一事务释放其团队负责人槽与团队归属，角色变为部门老总、部门归属为 D，权限按新角色与组织事实生效
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 任命团队负责人

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserAffiliationSqliteTest.java::roleDerivationAndLegalTransfer
- Assertion scope: 计划断言：同一事务释放其部门负责人槽并清空原团队状态，角色变为团队长、部门归属 D、团队归属 T，只保留一个负责人槽
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 人员资料不能改角色

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserAffiliationSqliteTest.java::roleDerivationAndLegalTransfer
- Assertion scope: 计划断言：请求按未知或只读字段拒绝，角色只能经组织任命变化
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 离任释放角色

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserAffiliationSqliteTest.java::roleDerivationAndLegalTransfer
- Assertion scope: 计划断言：清除对应负责人槽，不再按旧负责人角色取得权限；离职用户保留归属字段但无成员、hier、负责人资格
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

## backend--task-user

### Requirement: 任务用户关系记录两端标识

#### Scenario: 两端可识别

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskUserServiceTest.java::relationSourceWithoutNormalTakeover
- Assertion scope: 计划断言：能确定其任务、关联用户与来源，任务的创建者和当前负责人仍由任务记录表达，不把关联人当作负责人
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

### Requirement: 关系写入不能绕过任务审核

#### Scenario: 无权限修改关联

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskUserServiceTest.java::responsibleOnlyRelationWrite
  - [ ] pandora_server/src/com/pandora/server/tests/TaskUserRelationBoundaryTest.java::relationWriteReviewBoundary
- Assertion scope: 计划断言：拒绝变更，任务和已有关系均保持不变；有效关联人、审核人、历史创建人或管理员身份本身不放行
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 关联写入失败

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskUserServiceTest.java::responsibleOnlyRelationWrite
  - [ ] pandora_server/src/com/pandora/server/tests/TaskUserRelationBoundaryTest.java::relationWriteReviewBoundary
- Assertion scope: 计划断言：该次任务及关系创建整体失败，不留下只创建任务或部分关系的结果
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 关联人实际变化触发重判

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskUserServiceTest.java::responsibleOnlyRelationWrite
  - [ ] pandora_server/src/com/pandora/server/tests/TaskUserRelationBoundaryTest.java::relationWriteReviewBoundary
- Assertion scope: 计划断言：关联关系写入与任务状态重判在同一事务内完成；负责人本人是当前审核人则即时通过，否则进入待审核
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 关联人原样重放不触发重判

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskUserServiceTest.java::responsibleOnlyRelationWrite
  - [ ] pandora_server/src/com/pandora/server/tests/TaskUserRelationBoundaryTest.java::relationWriteReviewBoundary
- Assertion scope: 计划断言：按幂等成功处理，不触发任务重新判定，任务状态保持不变
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

### Requirement: 关联人替换独立于任务内容写入

#### Scenario: 仅替换关联人不提交内容

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskUserApiTest.java::assigneeReplacementIndependentOfContent
- Assertion scope: 计划断言：只调用 `PUT /api/tasks/{taskId}/assignees`，返回状态由当前审核人解析决定，原样重放时保持提交前状态
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 关联人写入不授予审核资格

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskUserApiTest.java::assigneeReplacementIndependentOfContent
- Assertion scope: 计划断言：该关联事实本身不授予审核或编辑资格；若同一次替换实际改变了进行中任务的关联人集合，任务状态按当前审核人规则重新判定，审核资格仍由动态审核人规则决定
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 关联人变化后响应返回重判状态

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskUserApiTest.java::assigneeReplacementIndependentOfContent
- Assertion scope: 计划断言：响应返回更新后的关联人集合和 `PENDING_REVIEW` 状态，任务内容、部门、负责人与起止时间不被该请求改写
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

### Requirement: 任务删除时关系失效且人事变化不删关系

#### Scenario: 任务删除联动失效

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskUserRelationBoundaryTest.java::relationLifecycleOnDeleteAndLeave
- Assertion scope: 计划断言：其所有有效关联在同一事务置为失效，原个人展示顺序清空，任务与关系行保留
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 用户离职联动失效

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskUserRelationBoundaryTest.java::relationLifecycleOnDeleteAndLeave
- Assertion scope: 计划断言：其任务关系行与展示顺序保留，但该用户不再因关系取得查看或编辑权；任务按负责人有效性判断是否触发顺延，关联人不自动接替负责人
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 外部权限矩阵直接变更

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskUserRelationBoundaryTest.java::relationLifecycleOnDeleteAndLeave
- Assertion scope: 计划断言：系统在受影响用户下一次业务读取前按当前事实重新判定，不依赖关系行上的静态失效标记，也不承诺外部 SQL 修改后立即同事务触发
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 权限恢复不自动复活

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskUserRelationBoundaryTest.java::relationLifecycleOnDeleteAndLeave
- Assertion scope: 计划断言：已失效关系不自动恢复，历史展示顺序也不自动恢复；负责人顺延不改变关联集合
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 显式重新关联可恢复

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskUserRelationBoundaryTest.java::relationLifecycleOnDeleteAndLeave
- Assertion scope: 计划断言：同一有效关系行可恢复，展示顺序初始为空；归档任务拒绝重新关联
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

### Requirement: 待验收与已完成任务仅在人工入口禁止关联替换

#### Scenario: 待关闭替换关联人

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskUserRelationBoundaryTest.java::frozenStatesAndInternalArchiveRelation
- Assertion scope: 计划断言：返回状态冲突，关联人与顺序保持不变；系统顺延、任务删除失效和归档管理员关联不受该人工入口限制
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

### Requirement: 任务关联人只读且负责人顺延不写关联

#### Scenario: 关联人不能编辑

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskPermissionTest.java::assigneeReadOnlyNoEdit
  - [ ] pandora_server/src/com/pandora/server/tests/TaskUserServiceTest.java::successionDoesNotWriteTaskUser
- Assertion scope: 计划断言：服务端按当前唯一维护主体拒绝，任务、关联与通知不变
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 跨部门关联不产生查看路径

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskPermissionTest.java::assigneeReadOnlyNoEdit
  - [ ] pandora_server/src/com/pandora/server/tests/TaskUserServiceTest.java::successionDoesNotWriteTaskUser
- Assertion scope: 计划断言：关系行按显式关联合同保留，但该关联身份不增加查看锚点；若该用户另为有效负责人或另有部门组织锚点，仍可按独立锚点查看
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 顺延不新增普通关联

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskPermissionTest.java::assigneeReadOnlyNoEdit
  - [ ] pandora_server/src/com/pandora/server/tests/TaskUserServiceTest.java::successionDoesNotWriteTaskUser
- Assertion scope: 计划断言：不新增普通 `task_user` 行，原有关系不变；查看权只来自新负责人人员锚点和部门组织锚点
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 创建人历史关联不授权

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskPermissionTest.java::assigneeReadOnlyNoEdit
  - [ ] pandora_server/src/com/pandora/server/tests/TaskUserServiceTest.java::successionDoesNotWriteTaskUser
- Assertion scope: 计划断言：不被视为当前有效关联人，不自动补回关系，不因历史关联获得查看/编辑
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 归档管理员关联实际建立

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskPermissionTest.java::assigneeReadOnlyNoEdit
  - [ ] pandora_server/src/com/pandora/server/tests/TaskUserServiceTest.java::successionDoesNotWriteTaskUser
- Assertion scope: 计划断言：每个任务都存在管理员的有效 `ARCHIVE_ADMIN` 关联；重复归档或重试不新增重复行，不改变普通关联和展示顺序
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

### Requirement: 归档先补管理员关联再只读

#### Scenario: 归档任务关联不可写

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskUserServiceTest.java::archiveAdminRelationIdempotent
  - [ ] pandora_server/src/com/pandora/server/tests/TaskUserRelationBoundaryTest.java::archiveRelationReadOnly
- Assertion scope: 计划断言：返回归档只读错误，关系、展示顺序与已读状态均不变
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 管理员关联实际建立

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskUserServiceTest.java::archiveAdminRelationIdempotent
  - [ ] pandora_server/src/com/pandora/server/tests/TaskUserRelationBoundaryTest.java::archiveRelationReadOnly
- Assertion scope: 计划断言：每个任务都有有效管理员归档关联；重复执行不新增重复行，旧关联与负责人字段保留
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 管理员只读不补普通关联

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskUserServiceTest.java::archiveAdminRelationIdempotent
  - [ ] pandora_server/src/com/pandora/server/tests/TaskUserRelationBoundaryTest.java::archiveRelationReadOnly
- Assertion scope: 计划断言：可读取保留的关联与历史，不触发普通负责人顺延，也不补投历史通知
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

## backend--task

### Requirement: 任务以总体为单位持久化

#### Scenario: 一条任务的完整记录

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskSchemaContractTest.java::taskOwnershipColumnsAndResponsibleDefaults
  - [ ] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::createWritesFixedDepartmentAndResponsible
- Assertion scope: 计划断言：其名称、创建者、所属部门、当前负责人、开始时间、结束时间、全天标记与状态均被记录，当前负责人等于创建者
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 完成时间

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskSchemaContractTest.java::taskOwnershipColumnsAndResponsibleDefaults
  - [ ] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::createWritesFixedDepartmentAndResponsible
- Assertion scope: 计划断言：其完成时间被记录为该任务从进行中转为已完成的时刻，驳回只恢复进行中且不记录完成时间
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

### Requirement: 任务状态

#### Scenario: 状态转换矩阵

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskLifecycleContractTest.java::responsibleStateMatrix
  - [ ] pandora_server/src/com/pandora/server/tests/TaskEditReviewMysqlTest.java::editSelfReviewAndFrozenStates
- Assertion scope: 计划断言：系统仅允许下表所列转换；并覆盖场景表列出的全部字段/结果组合
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 状态取值

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskLifecycleContractTest.java::responsibleStateMatrix
  - [ ] pandora_server/src/com/pandora/server/tests/TaskEditReviewMysqlTest.java::editSelfReviewAndFrozenStates
- Assertion scope: 计划断言：其状态属于上述五种，不将待审核伪装为进行中，也不将已驳回伪装为已完成
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 待审核不能直接完成

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskLifecycleContractTest.java::responsibleStateMatrix
  - [ ] pandora_server/src/com/pandora/server/tests/TaskEditReviewMysqlTest.java::editSelfReviewAndFrozenStates
- Assertion scope: 计划断言：拒绝该状态转换，审核动作仍须由当前唯一审核人执行
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 驳回后修改并重新提交

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskLifecycleContractTest.java::responsibleStateMatrix
  - [ ] pandora_server/src/com/pandora/server/tests/TaskEditReviewMysqlTest.java::editSelfReviewAndFrozenStates
- Assertion scope: 计划断言：保留同一任务标识、原文、部门与关联，按提交时审核人解析进入待审核或即时进行中
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 已通过任务编辑后重新判定

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskLifecycleContractTest.java::responsibleStateMatrix
  - [ ] pandora_server/src/com/pandora/server/tests/TaskEditReviewMysqlTest.java::editSelfReviewAndFrozenStates
- Assertion scope: 计划断言：当前负责人重新判定；本人是当前审核人时即时通过，否则回到待审核；不再按操作者职位免审
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 职位变化不追溯既有状态

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskLifecycleContractTest.java::responsibleStateMatrix
  - [ ] pandora_server/src/com/pandora/server/tests/TaskEditReviewMysqlTest.java::editSelfReviewAndFrozenStates
- Assertion scope: 计划断言：该任务既有状态保持不变；只有失效负责人才触发顺延，之后的重新提交、实际编辑或权限修正按变化后的当前事实重算
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 关联人与标签变更同样重新判定

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskLifecycleContractTest.java::responsibleStateMatrix
  - [ ] pandora_server/src/com/pandora/server/tests/TaskEditReviewMysqlTest.java::editSelfReviewAndFrozenStates
- Assertion scope: 计划断言：写入成功后按当前审核人重新判定；本人是审核人则即时通过，否则进入待审核
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 原样重放不触发重新判定

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskLifecycleContractTest.java::responsibleStateMatrix
  - [ ] pandora_server/src/com/pandora/server/tests/TaskEditReviewMysqlTest.java::editSelfReviewAndFrozenStates
- Assertion scope: 计划断言：按幂等成功处理，不触发重新提交判定，也不改变任务状态或通知
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 待关闭任务拒绝编辑类动作

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskLifecycleContractTest.java::responsibleStateMatrix
  - [ ] pandora_server/src/com/pandora/server/tests/TaskEditReviewMysqlTest.java::editSelfReviewAndFrozenStates
- Assertion scope: 计划断言：返回 `STATE_CONFLICT`，任务内容、关联人、标签、状态与完成时间均不变；审核仍可由当前审核人接受或驳回
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 已关闭任务是生命周期终点

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskLifecycleContractTest.java::responsibleStateMatrix
  - [ ] pandora_server/src/com/pandora/server/tests/TaskEditReviewMysqlTest.java::editSelfReviewAndFrozenStates
- Assertion scope: 计划断言：拒绝该请求并保持已完成，任务内容、完成时间、关联关系及标签关系均不变
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 已关闭任务仍可逻辑删除

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskLifecycleContractTest.java::responsibleStateMatrix
  - [ ] pandora_server/src/com/pandora/server/tests/TaskEditReviewMysqlTest.java::editSelfReviewAndFrozenStates
- Assertion scope: 计划断言：任务被标记为已删除并沿用既有删除合同，该操作不被当作编辑或重新打开
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 并发状态变化按锁内当前状态判定

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskLifecycleContractTest.java::responsibleStateMatrix
  - [ ] pandora_server/src/com/pandora/server/tests/TaskEditReviewMysqlTest.java::editSelfReviewAndFrozenStates
- Assertion scope: 计划断言：编辑按锁内当前状态判定：目标已删除返回 `NOT_FOUND`；状态不可编辑返回 `STATE_CONFLICT`；仍可编辑则按当前审核人重新判定
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 重判条件更新失败整体回滚

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskLifecycleContractTest.java::responsibleStateMatrix
  - [ ] pandora_server/src/com/pandora/server/tests/TaskEditReviewMysqlTest.java::editSelfReviewAndFrozenStates
- Assertion scope: 计划断言：整次编辑返回 `STATE_CONFLICT`，内容、关联人、标签及同事务审核/通知回滚，不留下半写
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 最高层有权编辑免审

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskLifecycleContractTest.java::responsibleStateMatrix
  - [ ] pandora_server/src/com/pandora/server/tests/TaskEditReviewMysqlTest.java::editSelfReviewAndFrozenStates
- Assertion scope: 计划断言：不再因职位层级自动免审；仅当其就是当前解析出的审核人时即时自审通过，否则仍进入或保持待审核
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 最高层实际编辑待审核任务

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskLifecycleContractTest.java::responsibleStateMatrix
  - [ ] pandora_server/src/com/pandora/server/tests/TaskEditReviewMysqlTest.java::editSelfReviewAndFrozenStates
- Assertion scope: 计划断言：转为进行中并发布自动通过结果、失效旧开放请求；不是当前审核人则保持待审核，旧请求不因此结案
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

### Requirement: 任务负责人申请验收进行中的任务

#### Scenario: 申请后审核通过

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskCloseContractTest.java::responsibleApplyAcceptance
  - [ ] pandora_server/src/com/pandora/server/tests/TaskClosedLifecycleSqliteTest.java::successorCanApplyAndClose
- Assertion scope: 计划断言：状态按 IN_PROGRESS → TO_BE_CLOSED → CLOSED 流转，只有通过时记录完成时间，任务与关联仍保留
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 申请后审核驳回

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskCloseContractTest.java::responsibleApplyAcceptance
  - [ ] pandora_server/src/com/pandora/server/tests/TaskClosedLifecycleSqliteTest.java::successorCanApplyAndClose
- Assertion scope: 计划断言：状态恢复 IN_PROGRESS，完成时间为空，内容与关联不变，可再次申请验收
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 禁止越权或重复申请

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskCloseContractTest.java::responsibleApplyAcceptance
  - [ ] pandora_server/src/com/pandora/server/tests/TaskClosedLifecycleSqliteTest.java::successorCanApplyAndClose
- Assertion scope: 计划断言：越权返回 FORBIDDEN，状态不适用返回 STATE_CONFLICT，不写入数据；当前审核人就是负责人时按自审规则处理
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 最高层创建者免审完成

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskCloseContractTest.java::responsibleApplyAcceptance
  - [ ] pandora_server/src/com/pandora/server/tests/TaskClosedLifecycleSqliteTest.java::successorCanApplyAndClose
- Assertion scope: 计划断言：直接 CLOSED、记录完成时间并发送自动完成结果；否则进入待验收；重复操作返回 STATE_CONFLICT，无权操作仍返回 FORBIDDEN
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 顺延后的负责人可申请验收

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskCloseContractTest.java::responsibleApplyAcceptance
  - [ ] pandora_server/src/com/pandora/server/tests/TaskClosedLifecycleSqliteTest.java::successorCanApplyAndClose
- Assertion scope: 计划断言：新负责人按当前审核人规则进入待验收或自审完成，旧创建人不能以一个已失效的历史身份抢先或重复申请
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

### Requirement: 任务查询先过滤后排序

#### Scenario: 过滤后再排序

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskPermissionPersonScopeTest.java::viewAnchorAndArchiveFilter
  - [ ] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::taskListMineAndArchiveBoundary
- Assertion scope: 计划断言：先得到该集合再排序，待审核、已驳回及归档任务不因排序需要被纳入该集合
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 日历范围只返回相交任务

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskPermissionPersonScopeTest.java::viewAnchorAndArchiveFilter
  - [ ] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::taskListMineAndArchiveBoundary
- Assertion scope: 计划断言：返回与该区间有任意时间交集、当前用户为有效负责人/关联人或命中部门组织锚点的可见未归档任务，完全落在区间外或已归档的任务不进入分页与总数
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 关键字过滤后分页

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskPermissionPersonScopeTest.java::viewAnchorAndArchiveFilter
  - [ ] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::taskListMineAndArchiveBoundary
- Assertion scope: 计划断言：名称或详情包含关键字的可见未归档任务进入结果，分页总数与过滤后的集合一致
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 进行中先于已关闭

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskPermissionPersonScopeTest.java::viewAnchorAndArchiveFilter
  - [ ] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::taskListMineAndArchiveBoundary
- Assertion scope: 计划断言：进行中任务排在已关闭任务之前，不因已关闭任务截止时间更近而反转
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 截止时间与创建时间

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskPermissionPersonScopeTest.java::viewAnchorAndArchiveFilter
  - [ ] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::taskListMineAndArchiveBoundary
- Assertion scope: 计划断言：结束时间较早者在前；结束时间相同时创建时间较新者在前
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 混合全天与普通任务按对外截止排序

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskPermissionPersonScopeTest.java::viewAnchorAndArchiveFilter
  - [ ] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::taskListMineAndArchiveBoundary
- Assertion scope: 计划断言：普通任务在前：全天任务对外截止为当日 `23:59:59.999`，晚于 `10:00`；两页顺序与整表一致，归档任务不参与排序
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 同日全天任务的有效截止相同

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskPermissionPersonScopeTest.java::viewAnchorAndArchiveFilter
  - [ ] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::taskListMineAndArchiveBoundary
- Assertion scope: 计划断言：视为同一有效截止，按创建时间新者先、再按 id 兜底
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 稳定兜底

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskPermissionPersonScopeTest.java::viewAnchorAndArchiveFilter
  - [ ] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::taskListMineAndArchiveBoundary
- Assertion scope: 计划断言：按任务 id 得到确定顺序，两次查询结果一致
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 排序不使用优先级

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskPermissionPersonScopeTest.java::viewAnchorAndArchiveFilter
  - [ ] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::taskListMineAndArchiveBoundary
- Assertion scope: 计划断言：其中没有优先级，任务也不因任何优先级取值改变次序
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

### Requirement: 有有效部门归属的成员可创建任务

#### Scenario: 普通员工创建任务

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::createRequiresEffectiveDepartment
  - [ ] pandora_server/src/com/pandora/server/tests/TaskContractMysqlTest.java::createResponsibleAndDepartmentDefaults
- Assertion scope: 计划断言：系统接受并保存，任务所属部门取创建者当前部门、负责人取创建者，按当前审核人进入待审核或即时进行中；有效关联人可按查看权限看到真实状态
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 最高层创建任务

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::createRequiresEffectiveDepartment
  - [ ] pandora_server/src/com/pandora/server/tests/TaskContractMysqlTest.java::createResponsibleAndDepartmentDefaults
- Assertion scope: 计划断言：任务所属部门为该选择值并固定、负责人为创建者；按当前审核人解析处理，解析为本人时即时自审通过
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 无部门普通人员不能创建

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::createRequiresEffectiveDepartment
  - [ ] pandora_server/src/com/pandora/server/tests/TaskContractMysqlTest.java::createResponsibleAndDepartmentDefaults
- Assertion scope: 计划断言：返回 `VALIDATION_FAILED(department)`，不创建任务，不生成无部门任务，也不以创始人/管理员的选择路径兜底
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

### Requirement: 上级可向下级无条件派发任务

#### Scenario: 上级派发

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::dispatchDoesNotGrantEditOrOwner
- Assertion scope: 计划断言：保存下级为显式关联人且不需要下级确认；任务按上级当前有效部门固定、负责人为上级，按当前审核人解析判定去向，不因派发自动通过，下级也不因此取得编辑权
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

### Requirement: 任务审核人按当前任务负责人与组织事实解析

#### Scenario: 部门老总与团队长创建任务需要审核

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskReviewTest.java::uniqueReviewerResolutionAfterSuccession
  - [ ] pandora_server/src/com/pandora/server/tests/TaskReviewPolicyPartitionTest.java::teamDeptFounderFallback
- Assertion scope: 计划断言：任务进入待审核，不因职位较高而免审
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 顶级职位创建任务免审

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskReviewTest.java::uniqueReviewerResolutionAfterSuccession
  - [ ] pandora_server/src/com/pandora/server/tests/TaskReviewPolicyPartitionTest.java::teamDeptFounderFallback
- Assertion scope: 计划断言：任务即时自审通过进入进行中；解析出他人时仍进入待审核。管理员负责人解析到创始人时由创始人审核
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 无实际上级账号不影响判定

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskReviewTest.java::uniqueReviewerResolutionAfterSuccession
  - [ ] pandora_server/src/com/pandora/server/tests/TaskReviewPolicyPartitionTest.java::teamDeptFounderFallback
- Assertion scope: 计划断言：仍按结构树负责人与创始人兜底解析，不因账号集合改变；不生成“缺少审核人”提示
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 审核范围不可配置

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskReviewTest.java::uniqueReviewerResolutionAfterSuccession
  - [ ] pandora_server/src/com/pandora/server/tests/TaskReviewPolicyPartitionTest.java::teamDeptFounderFallback
- Assertion scope: 计划断言：不存在审核起始层配置或调整入口，每次提交均按当前负责人和当前组织事实解析
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 当前负责人是普通团队成员

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskReviewTest.java::uniqueReviewerResolutionAfterSuccession
  - [ ] pandora_server/src/com/pandora/server/tests/TaskReviewPolicyPartitionTest.java::teamDeptFounderFallback
- Assertion scope: 计划断言：Z 团队负责人是唯一审核人；Z 空缺或离职时依次回退部门负责人、创始人，不选择同部门其他团队负责人
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 当前负责人是部门直属成员

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskReviewTest.java::uniqueReviewerResolutionAfterSuccession
  - [ ] pandora_server/src/com/pandora/server/tests/TaskReviewPolicyPartitionTest.java::teamDeptFounderFallback
- Assertion scope: 计划断言：部门有效负责人是唯一审核人；部门负责人空缺或离职时由创始人审核，不虚构团队负责人
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 当前负责人是部门负责人

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskReviewTest.java::uniqueReviewerResolutionAfterSuccession
  - [ ] pandora_server/src/com/pandora/server/tests/TaskReviewPolicyPartitionTest.java::teamDeptFounderFallback
- Assertion scope: 计划断言：不选择本人作为上级，由创始人审核
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 当前负责人是创始人

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskReviewTest.java::uniqueReviewerResolutionAfterSuccession
  - [ ] pandora_server/src/com/pandora/server/tests/TaskReviewPolicyPartitionTest.java::teamDeptFounderFallback
- Assertion scope: 计划断言：创始人兜底为本人，允许按实际操作者自审；管理员负责人仍由创始人审核
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 同部门换团队后审核人变化但负责人不变

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskReviewTest.java::uniqueReviewerResolutionAfterSuccession
  - [ ] pandora_server/src/com/pandora/server/tests/TaskReviewPolicyPartitionTest.java::teamDeptFounderFallback
- Assertion scope: 计划断言：任务负责人不替换，审核人按 Z 团队负责人、部门负责人、创始人顺序重新解析
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 离职顺延后创始人审核部门负责人

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskReviewTest.java::uniqueReviewerResolutionAfterSuccession
  - [ ] pandora_server/src/com/pandora/server/tests/TaskReviewPolicyPartitionTest.java::teamDeptFounderFallback
- Assertion scope: 计划断言：该部门负责人之上没有更近负责人，由创始人审核；不由原团队负责人或旧创建人审核
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 旧审核人不能继续审核

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskReviewTest.java::uniqueReviewerResolutionAfterSuccession
  - [ ] pandora_server/src/com/pandora/server/tests/TaskReviewPolicyPartitionTest.java::teamDeptFounderFallback
- Assertion scope: 计划断言：服务端按操作时当前审核人拒绝，任务状态与处理结果不变；旧通知或详情投影不放行
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

### Requirement: 上级审核是有状态约束的独立动作

#### Scenario: 上级通过

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskReviewTest.java::currentReviewerOnlyStateMachine
  - [ ] pandora_server/src/com/pandora/server/tests/TaskReviewPolicyPartitionTest.java::oldReviewerAndGlobalRoleDenied
- Assertion scope: 计划断言：任务原子转为进行中，已有任务—用户关系保持不变
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 上级驳回

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskReviewTest.java::currentReviewerOnlyStateMachine
  - [ ] pandora_server/src/com/pandora/server/tests/TaskReviewPolicyPartitionTest.java::oldReviewerAndGlobalRoleDenied
- Assertion scope: 计划断言：任务原子转为已驳回，原文及关联保留，不把驳回记录为完成
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 并发通过与驳回

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskReviewTest.java::currentReviewerOnlyStateMachine
  - [ ] pandora_server/src/com/pandora/server/tests/TaskReviewPolicyPartitionTest.java::oldReviewerAndGlobalRoleDenied
- Assertion scope: 计划断言：仅一个状态转换成功，另一请求得到明确状态冲突，不覆盖已完成的决定
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 一般编辑不能代替审核

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskReviewTest.java::currentReviewerOnlyStateMachine
  - [ ] pandora_server/src/com/pandora/server/tests/TaskReviewPolicyPartitionTest.java::oldReviewerAndGlobalRoleDenied
- Assertion scope: 计划断言：拒绝该状态变更；仅当其本人就是当前审核人时按自审通过处理，不以一般编辑权限绕过审核
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 没有实际上级账号不改变审核状态

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskReviewTest.java::currentReviewerOnlyStateMachine
  - [ ] pandora_server/src/com/pandora/server/tests/TaskReviewPolicyPartitionTest.java::oldReviewerAndGlobalRoleDenied
- Assertion scope: 计划断言：由创始人兜底审核，任务仍进入或保持待审核，不自动通过、不降级为无审核流程
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 已关闭任务不能被审核

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskReviewTest.java::currentReviewerOnlyStateMachine
  - [ ] pandora_server/src/com/pandora/server/tests/TaskReviewPolicyPartitionTest.java::oldReviewerAndGlobalRoleDenied
- Assertion scope: 计划断言：拒绝该状态转换，任务保持已关闭且内容与关联关系不变
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

### Requirement: 任务详情提供审核资格投影

#### Scenario: 待审核任务对合格上级可审核

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskReviewPolicyPartitionTest.java::reviewEligibleCurrentReviewer
  - [ ] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::reviewEligibleSerialization
- Assertion scope: 计划断言：`reviewEligible` 为 true，且不需要客户端扫描部门、团队或成员目录
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 本人不能审核自己的任务

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskReviewPolicyPartitionTest.java::reviewEligibleCurrentReviewer
  - [ ] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::reviewEligibleSerialization
- Assertion scope: 计划断言：`reviewEligible` 为 false；若创始人兜底或负责人本人就是审核人，则为 true 并允许自审
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 不可审核状态一律为 false

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskReviewPolicyPartitionTest.java::reviewEligibleCurrentReviewer
  - [ ] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::reviewEligibleSerialization
- Assertion scope: 计划断言：`reviewEligible` 为 false，不因职位、历史审核关系、归档管理员关联或负责人身份放行
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 待关闭任务对合格上级可审核

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskReviewPolicyPartitionTest.java::reviewEligibleCurrentReviewer
  - [ ] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::reviewEligibleSerialization
- Assertion scope: 计划断言：`reviewEligible` 为 true
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 组织范围外或创建者同级更高不授予审核

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskReviewPolicyPartitionTest.java::reviewEligibleCurrentReviewer
  - [ ] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::reviewEligibleSerialization
- Assertion scope: 计划断言：`reviewEligible` 为 false，投影不扩大审核范围
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 权限变化后实时重算

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskReviewPolicyPartitionTest.java::reviewEligibleCurrentReviewer
  - [ ] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::reviewEligibleSerialization
- Assertion scope: 计划断言：在独立组织/人事写命令已修正事实后，`reviewEligible` 只读重算并反映最新结果，不复用旧响应或组织缓存；查询本身不写库、不触发顺延，负责人非法时安全 false/明确错误
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 投影不是审核授权

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskReviewPolicyPartitionTest.java::reviewEligibleCurrentReviewer
  - [ ] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::reviewEligibleSerialization
- Assertion scope: 计划断言：服务端仍按当前唯一审核人拒绝，投影不改变实际授权，也不授予任务查看权
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

### Requirement: 任务审核流转原子产生通知事件

#### Scenario: 六种业务事件映射

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskAutomaticApprovalNotificationTest.java::selfReviewEventsAndSuccessionNoEvent
  - [ ] pandora_server/src/com/pandora/server/tests/TaskNotificationServiceTest.java::reviewEventRecipients
- Assertion scope: 计划断言：生成下表对应事件并按通知规格确定当前收件人；自审通过使用审核通过结果，同次初始或新增关联可独立产生关联通知，不另发内容更新；并覆盖场景表列出的全部字段/结果组合
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 失败和无变化不产生通知

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskAutomaticApprovalNotificationTest.java::selfReviewEventsAndSuccessionNoEvent
  - [ ] pandora_server/src/com/pandora/server/tests/TaskNotificationServiceTest.java::reviewEventRecipients
- Assertion scope: 计划断言：不留下新通知、收件关系或虚假处理记录；合法新增关联按查看型事件规则单独通知，不能误生成审核请求
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 顺延与人事变化不自动通过

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskAutomaticApprovalNotificationTest.java::selfReviewEventsAndSuccessionNoEvent
  - [ ] pandora_server/src/com/pandora/server/tests/TaskNotificationServiceTest.java::reviewEventRecipients
- Assertion scope: 计划断言：不产生审核通过/驳回或验收完成事件，不新建轮次，只刷新现有请求的当前收件资格
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

### Requirement: 删除受任务状态约束

#### Scenario: 待审核任务不能被删除

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskDeletionTest.java::responsibleOnlyDeleteByState
  - [ ] pandora_server/src/com/pandora/server/tests/TaskClosedLifecycleTest.java::closedAndArchivedDeleteBoundary
- Assertion scope: 计划断言：请求以状态冲突失败，任务仍可读取，状态仍为待审核，内容与关联关系不变
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 已驳回任务不能被删除

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskDeletionTest.java::responsibleOnlyDeleteByState
  - [ ] pandora_server/src/com/pandora/server/tests/TaskClosedLifecycleTest.java::closedAndArchivedDeleteBoundary
- Assertion scope: 计划断言：请求以状态冲突失败，任务仍为已驳回
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 进行中任务仍可删除

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskDeletionTest.java::responsibleOnlyDeleteByState
  - [ ] pandora_server/src/com/pandora/server/tests/TaskClosedLifecycleTest.java::closedAndArchivedDeleteBoundary
- Assertion scope: 计划断言：任务被标记为已删除并从集合与详情中消失，状态与完成时间保持原值
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 已关闭任务仍可删除

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskDeletionTest.java::responsibleOnlyDeleteByState
  - [ ] pandora_server/src/com/pandora/server/tests/TaskClosedLifecycleTest.java::closedAndArchivedDeleteBoundary
- Assertion scope: 计划断言：删除成功，终态与完成时间不被改写，该操作不被当作编辑或重新打开
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 无权者先被权限拒绝

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskDeletionTest.java::responsibleOnlyDeleteByState
  - [ ] pandora_server/src/com/pandora/server/tests/TaskClosedLifecycleTest.java::closedAndArchivedDeleteBoundary
- Assertion scope: 计划断言：返回无权，不因目标状态不同而暴露任务状态或是否存在；归档任务也不因管理员身份放行
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 负责人兼创始人仍可删除

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskDeletionTest.java::responsibleOnlyDeleteByState
  - [ ] pandora_server/src/com/pandora/server/tests/TaskClosedLifecycleTest.java::closedAndArchivedDeleteBoundary
- Assertion scope: 计划断言：按当前负责人身份允许，不因创始人/管理员身份条款否决；任务删除、状态和完成时间按既有删除合同处理
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

### Requirement: 任务集合读取支持我的任务过滤

#### Scenario: 我的任务只含我创建或我关联

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::mineByResponsibleAndValidAssignee
  - [ ] pandora_server/src/com/pandora/server/tests/TaskPermissionPersonScopeTest.java::mineScopeParity
- Assertion scope: 计划断言：列表只出现本人当前负责或作为有效关联且当前可查看的未归档任务；历史创建但不负责、不关联的任务不出现，分页 total 与列表同源
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 组合条件与总数同源

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::mineByResponsibleAndValidAssignee
  - [ ] pandora_server/src/com/pandora/server/tests/TaskPermissionPersonScopeTest.java::mineScopeParity
- Assertion scope: 计划断言：后续页沿用同一组条件直到末页，无重复记录，总数与取页由服务端同一结果判定
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 不提供参数时行为不变

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::mineByResponsibleAndValidAssignee
  - [ ] pandora_server/src/com/pandora/server/tests/TaskPermissionPersonScopeTest.java::mineScopeParity
- Assertion scope: 计划断言：仍按既有查看范围返回可查看任务，不因本次负责人模型扩大普通集合
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 历史事件类型参数不再生效

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::mineByResponsibleAndValidAssignee
  - [ ] pandora_server/src/com/pandora/server/tests/TaskPermissionPersonScopeTest.java::mineScopeParity
- Assertion scope: 计划断言：不改变负责人/关联人集合，也不以旧事件类型绕过当前查看与归档过滤
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 历史创建人不再出现在我的任务

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::mineByResponsibleAndValidAssignee
  - [ ] pandora_server/src/com/pandora/server/tests/TaskPermissionPersonScopeTest.java::mineScopeParity
- Assertion scope: 计划断言：该任务不出现在其“我的任务”、个人十大候选或普通任务集合中，除非其通过当前部门组织锚点另行获得查看权
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

### Requirement: 任务业务异常按统一错误族映射

#### Scenario: 任务失败按操作条件映射

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::taskErrorMatrixForResponsibleAndReviewer
  - [ ] pandora_server/src/com/pandora/server/tests/TaskWriteValidationHttpTest.java::ownershipFieldsAndDirtyDataErrors
- Assertion scope: 计划断言：返回对应稳定 code 和 HTTP 状态，并保持所列数据效果；并覆盖场景表列出的全部字段/结果组合
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 越界取值被拒

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::taskErrorMatrixForResponsibleAndReviewer
  - [ ] pandora_server/src/com/pandora/server/tests/TaskWriteValidationHttpTest.java::ownershipFieldsAndDirtyDataErrors
- Assertion scope: 计划断言：返回 `VALIDATION_FAILED` 并指明字段，任务与关联不被写入
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 无权限与不存在相区分

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::taskErrorMatrixForResponsibleAndReviewer
  - [ ] pandora_server/src/com/pandora/server/tests/TaskWriteValidationHttpTest.java::ownershipFieldsAndDirtyDataErrors
- Assertion scope: 计划断言：前者返回 `NOT_FOUND`，后者返回 `FORBIDDEN`，两者 code 不同，且无权限文案不透露任务内容
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 已关闭任务的动作按权限与状态分别失败

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::taskErrorMatrixForResponsibleAndReviewer
  - [ ] pandora_server/src/com/pandora/server/tests/TaskWriteValidationHttpTest.java::ownershipFieldsAndDirtyDataErrors
- Assertion scope: 计划断言：分别返回 `FORBIDDEN`、`NOT_FOUND`、`STATE_CONFLICT`，状态冲突时任务、关系与标签保持不变
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 待关闭任务的动作按状态失败

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::taskErrorMatrixForResponsibleAndReviewer
  - [ ] pandora_server/src/com/pandora/server/tests/TaskWriteValidationHttpTest.java::ownershipFieldsAndDirtyDataErrors
- Assertion scope: 计划断言：返回 `STATE_CONFLICT`，任务内容、关联、标签与状态保持不变；关闭审核接受/驳回仍可用
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 并发审核只有一个成功

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::taskErrorMatrixForResponsibleAndReviewer
  - [ ] pandora_server/src/com/pandora/server/tests/TaskWriteValidationHttpTest.java::ownershipFieldsAndDirtyDataErrors
- Assertion scope: 计划断言：一个请求成功转换，另一个返回 `STATE_CONFLICT`，已完成的决定不被覆盖
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 持久化失败不留半写

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::taskErrorMatrixForResponsibleAndReviewer
  - [ ] pandora_server/src/com/pandora/server/tests/TaskWriteValidationHttpTest.java::ownershipFieldsAndDirtyDataErrors
- Assertion scope: 计划断言：返回 `INTERNAL_ERROR`，整体回滚，不留下无关联、无负责人或通知半写任务，也不把失败伪装成成功
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 负责人非法由数据约束或冲突拒绝

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::taskErrorMatrixForResponsibleAndReviewer
  - [ ] pandora_server/src/com/pandora/server/tests/TaskWriteValidationHttpTest.java::ownershipFieldsAndDirtyDataErrors
- Assertion scope: 计划断言：返回 `VALIDATION_FAILED`/`STATE_CONFLICT` 并定位字段；不自动选人、不写入半套，读取仍不修复
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

### Requirement: 任务集合读取支持仅本人关联的过滤

#### Scenario: 返回我有效关联的任务，包括本人创建

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::associatedOnlyWithoutCreatorUnion
  - [ ] pandora_server/src/com/pandora/server/tests/TaskPermissionPersonScopeTest.java::associatedOnlyVisibleScopeParity
- Assertion scope: 计划断言：返回任务 A 和任务 B；不返回仅由本人历史创建但未关联、负责人已顺延的任务
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 关联关系失效后不再出现

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::associatedOnlyWithoutCreatorUnion
  - [ ] pandora_server/src/com/pandora/server/tests/TaskPermissionPersonScopeTest.java::associatedOnlyVisibleScopeParity
- Assertion scope: 计划断言：该任务不再进入集合，集合总数与分页同步减少；负责人身份若仍有效只按不传该参数的查看锚点决定是否可见
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 与状态过滤同时生效

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::associatedOnlyWithoutCreatorUnion
  - [ ] pandora_server/src/com/pandora/server/tests/TaskPermissionPersonScopeTest.java::associatedOnlyVisibleScopeParity
- Assertion scope: 计划断言：只有我有效关联、且状态为进行中或已关闭的任务进入集合，待审核与已驳回即使存在有效关联也不出现
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 不传参数时行为不变

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::associatedOnlyWithoutCreatorUnion
  - [ ] pandora_server/src/com/pandora/server/tests/TaskPermissionPersonScopeTest.java::associatedOnlyVisibleScopeParity
- Assertion scope: 计划断言：集合按当前查看锚点与权限范围返回，不因本参数新增收窄，也不恢复历史创建人可见旧口径
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

### Requirement: 每轮请求独立且全部入口处理统一结案

#### Scenario: 驳回后重新提交

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskReviewReopenerContractTest.java::responsibleResubmitCreatesNewRound
  - [ ] pandora_server/src/com/pandora/server/tests/TaskReviewPolicyPartitionTest.java::oldRoundCannotProcessNewRequest
- Assertion scope: 计划断言：新建一轮审核请求并按当前唯一审核人投递，旧请求保留原处理人、结果和所有人的独立读态，不重复激活旧收件关系
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 从普通详情处理

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskReviewReopenerContractTest.java::responsibleResubmitCreatesNewRound
  - [ ] pandora_server/src/com/pandora/server/tests/TaskReviewPolicyPartitionTest.java::oldRoundCannotProcessNewRequest
- Assertion scope: 计划断言：同一轮请求通知统一显示已处理，实际处理人据实记录，不遗漏结果通知
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 无历史请求记录的存量任务

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskReviewReopenerContractTest.java::responsibleResubmitCreatesNewRound
  - [ ] pandora_server/src/com/pandora/server/tests/TaskReviewPolicyPartitionTest.java::oldRoundCannotProcessNewRequest
- Assertion scope: 计划断言：按当前相关性发送结果通知，允许没有关联请求通知；不补造历史请求或给新负责人补发旧事件
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

### Requirement: 任务固定部门与负责人初始化

#### Scenario: 创建固定部门与负责人

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskSchemaContractTest.java::taskOwnershipColumnsAndResponsibleDefaults
  - [ ] pandora_server/src/com/pandora/server/tests/TaskWriteValidationHttpTest.java::readOnlyDepartmentAndResponsible
- Assertion scope: 计划断言：任务所属部门仍为 D、负责人仍按系统事实决定，创建者历史字段不变，任务不随人移动
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 负责人初始为创建人

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskSchemaContractTest.java::taskOwnershipColumnsAndResponsibleDefaults
  - [ ] pandora_server/src/com/pandora/server/tests/TaskWriteValidationHttpTest.java::readOnlyDepartmentAndResponsible
- Assertion scope: 计划断言：`responsible_user_id` 与 `creator_id` 相同，客户端不能通过创建载荷覆盖
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 编辑不能改部门或负责人

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskSchemaContractTest.java::taskOwnershipColumnsAndResponsibleDefaults
  - [ ] pandora_server/src/com/pandora/server/tests/TaskWriteValidationHttpTest.java::readOnlyDepartmentAndResponsible
- Assertion scope: 计划断言：请求按只读/非法字段拒绝，任务部门、创建者、当前负责人及既有关系不变
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 无部门普通人员被拒

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskSchemaContractTest.java::taskOwnershipColumnsAndResponsibleDefaults
  - [ ] pandora_server/src/com/pandora/server/tests/TaskWriteValidationHttpTest.java::readOnlyDepartmentAndResponsible
- Assertion scope: 计划断言：返回 `VALIDATION_FAILED(department)`，不创建任务，也不写入空部门或空负责人
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

### Requirement: 当前任务负责人唯一维护主体

#### Scenario: 负责人编辑内容和关联标签

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskPermissionTest.java::responsibleOnlyMaintenance
  - [ ] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::assigneeReviewerCreatorReadOnly
- Assertion scope: 计划断言：按状态机完成写入后重新判定审核，关联人集合与标签仍按既有合同独立保存
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 负责人重提和申请验收

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskPermissionTest.java::responsibleOnlyMaintenance
  - [ ] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::assigneeReviewerCreatorReadOnly
- Assertion scope: 计划断言：使用其当前负责人身份执行，不要求仍是历史创建人，也不因顺延继承而丧失生命周期资格
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 有效关联人只读

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskPermissionTest.java::responsibleOnlyMaintenance
  - [ ] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::assigneeReviewerCreatorReadOnly
- Assertion scope: 计划断言：可查看的任务详情正常返回但写操作返回 `FORBIDDEN`，任务数据不变
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 负责人兼关联人或根可编辑

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskPermissionTest.java::responsibleOnlyMaintenance
  - [ ] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::assigneeReviewerCreatorReadOnly
- Assertion scope: 计划断言：按当前负责人身份允许其合法维护，不因其他身份条款否决；业务状态、审核和其他权限边界不变
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 创建人历史身份不授编辑

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskPermissionTest.java::responsibleOnlyMaintenance
  - [ ] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::assigneeReviewerCreatorReadOnly
- Assertion scope: 计划断言：即使任务详情仍展示创建人历史，其编辑、查看、审核和结果通知资格均不因创建身份恢复
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 审核人不因审核获得编辑

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskPermissionTest.java::responsibleOnlyMaintenance
  - [ ] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::assigneeReviewerCreatorReadOnly
- Assertion scope: 计划断言：只能接受/驳回其当前轮次，不能编辑内容、关联、标签、重提或删除任务
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 无人工转交负责人入口

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskPermissionTest.java::responsibleOnlyMaintenance
  - [ ] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::assigneeReviewerCreatorReadOnly
- Assertion scope: 计划断言：不存在手工修改 `responsible_user_id`、转交负责人或选择新负责人的入口；负责人只由系统顺延替换
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

### Requirement: 任务查看锚点

#### Scenario: 有效负责人人员锚点

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskPermissionTest.java::personAndDepartmentAnchorUnion
  - [ ] pandora_server/src/com/pandora/server/tests/TaskPermissionPersonScopeTest.java::noCreatorAnchorAndCandidatePoolExcluded
- Assertion scope: 计划断言：该负责人本人及其组织树祖先可查看任务，祖先不因此获得编辑
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 有效关联人人员锚点

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskPermissionTest.java::personAndDepartmentAnchorUnion
  - [ ] pandora_server/src/com/pandora/server/tests/TaskPermissionPersonScopeTest.java::noCreatorAnchorAndCandidatePoolExcluded
- Assertion scope: 计划断言：关联人本人及其组织树祖先可查看任务；损坏或无关分支的关联人不提供锚点
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 部门组织锚点命中负责人与根

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskPermissionTest.java::personAndDepartmentAnchorUnion
  - [ ] pandora_server/src/com/pandora/server/tests/TaskPermissionPersonScopeTest.java::noCreatorAnchorAndCandidatePoolExcluded
- Assertion scope: 计划断言：D 的负责人和创始人/管理员经 D 组织锚点可查看任务，即使不是关联人；普通成员和其他团队负责人不命中
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 同部门普通成员不命中

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskPermissionTest.java::personAndDepartmentAnchorUnion
  - [ ] pandora_server/src/com/pandora/server/tests/TaskPermissionPersonScopeTest.java::noCreatorAnchorAndCandidatePoolExcluded
- Assertion scope: 计划断言：不能仅凭同部门归属查看任务；部门目录可见性和团队停用不授予任务权限
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 候选池普通成员不命中

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskPermissionTest.java::personAndDepartmentAnchorUnion
  - [ ] pandora_server/src/com/pandora/server/tests/TaskPermissionPersonScopeTest.java::noCreatorAnchorAndCandidatePoolExcluded
- Assertion scope: 计划断言：其顶层直属位置只使其在自身人员锚点查询中仅向上命中创始人/管理员，不命中任何部门任务的组织锚点
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 创建人历史锚点已废止

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskPermissionTest.java::personAndDepartmentAnchorUnion
  - [ ] pandora_server/src/com/pandora/server/tests/TaskPermissionPersonScopeTest.java::noCreatorAnchorAndCandidatePoolExcluded
- Assertion scope: 计划断言：不返回任务详情、不进入列表、不发送结果通知；合法部门锚点或有效关联关系可另行授权
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

### Requirement: 任务负责人有效性与自动顺延

#### Scenario: 负责人离职立即顺延部门负责人

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::responsibleSuccessionMatrix
  - [ ] pandora_server/src/com/pandora/server/tests/TaskPermissionTest.java::validAssigneeDoesNotBlockSuccession
- Assertion scope: 计划断言：同一事务把 `responsible_user_id` 替换为部门负责人，旧负责人失去任务权限，任务状态与历史不变
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 无部门负责人顺延创始人

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::responsibleSuccessionMatrix
  - [ ] pandora_server/src/com/pandora/server/tests/TaskPermissionTest.java::validAssigneeDoesNotBlockSuccession
- Assertion scope: 计划断言：把负责人替换为创始人；不选择普通成员、关联人或其他部门负责人
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 负责人跨部门调出不高于原部门

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::responsibleSuccessionMatrix
  - [ ] pandora_server/src/com/pandora/server/tests/TaskPermissionTest.java::validAssigneeDoesNotBlockSuccession
- Assertion scope: 计划断言：立即顺延到任务原部门负责人或创始人，不因仍有多少有效关联人而跳过
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 负责人成为根仍有效

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::responsibleSuccessionMatrix
  - [ ] pandora_server/src/com/pandora/server/tests/TaskPermissionTest.java::validAssigneeDoesNotBlockSuccession
- Assertion scope: 计划断言：当前负责人本来就是在职创始人或管理员，仍是有效负责人，不触发顺延；查看继续按人员锚点或部门组织锚点；不引入角色授予入口
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 有效关联人不阻止顺延

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::responsibleSuccessionMatrix
  - [ ] pandora_server/src/com/pandora/server/tests/TaskPermissionTest.java::validAssigneeDoesNotBlockSuccession
- Assertion scope: 计划断言：仍替换负责人字段，关联关系和展示顺序保留；任务查看由新负责人继续，而非由关联人自动变成编辑者
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 同部门换团队不顺延

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::responsibleSuccessionMatrix
  - [ ] pandora_server/src/com/pandora/server/tests/TaskPermissionTest.java::validAssigneeDoesNotBlockSuccession
- Assertion scope: 计划断言：负责人字段不变，只重算审核人与通知收件资格
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 复职不恢复旧负责人

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::responsibleSuccessionMatrix
  - [ ] pandora_server/src/com/pandora/server/tests/TaskPermissionTest.java::validAssigneeDoesNotBlockSuccession
- Assertion scope: 计划断言：不恢复其旧任务负责人身份；旧任务保持顺延结果，复职只按新归属参与未来事实
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 顺延后新部门负责人不自动抢回

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::responsibleSuccessionMatrix
  - [ ] pandora_server/src/com/pandora/server/tests/TaskPermissionTest.java::validAssigneeDoesNotBlockSuccession
- Assertion scope: 计划断言：现任创始人仍有效，不因新负责人到任自动反向顺延或改写任务
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 待验收与已完成也系统顺延

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::responsibleSuccessionMatrix
  - [ ] pandora_server/src/com/pandora/server/tests/TaskPermissionTest.java::validAssigneeDoesNotBlockSuccession
- Assertion scope: 计划断言：系统仍替换负责人，状态、完成时间、内容、关联与历史保持不变，人工编辑仍冻结
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 归档优先跳过顺延

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::responsibleSuccessionMatrix
  - [ ] pandora_server/src/com/pandora/server/tests/TaskPermissionTest.java::validAssigneeDoesNotBlockSuccession
- Assertion scope: 计划断言：先按归档合同保留任务原部门、状态与历史负责人，不执行普通顺延；归档事务补管理员实际关联
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 顺延不改生命周期字段

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::responsibleSuccessionMatrix
  - [ ] pandora_server/src/com/pandora/server/tests/TaskPermissionTest.java::validAssigneeDoesNotBlockSuccession
- Assertion scope: 计划断言：状态、完成时间、名称、详情、起止时间、标签、关联、审核轮次与历史均不变；用户部门/团队/角色与负责人槽不变，不产生组织任命或人事事件
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 顺延不新增普通关联人

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::responsibleSuccessionMatrix
  - [ ] pandora_server/src/com/pandora/server/tests/TaskPermissionTest.java::validAssigneeDoesNotBlockSuccession
- Assertion scope: 计划断言：只改 `responsible_user_id`，不新增普通 `task_user`、不复用归档管理员来源、不通知“新增关联”
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 顺延失败整体回滚

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::responsibleSuccessionMatrix
  - [ ] pandora_server/src/com/pandora/server/tests/TaskPermissionTest.java::validAssigneeDoesNotBlockSuccession
- Assertion scope: 计划断言：组织事实、任务负责人、任务关系与通知均不留下半写；整个事务回滚并保留修正前可重试状态
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

### Requirement: 任务负责人完整性不自动修复

#### Scenario: 负责人为空或引用不存在

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskSchemaContractTest.java::nonNullOwnershipAndMigrationCheck
  - [ ] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::dirtyOwnershipReadDoesNotRepair
- Assertion scope: 计划断言：阻断上线/写入并报告可定位数据，不把空负责人当无维护主体，也不在读取时随机选人
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 离职未顺延的脏数据

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskSchemaContractTest.java::nonNullOwnershipAndMigrationCheck
  - [ ] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::dirtyOwnershipReadDoesNotRepair
- Assertion scope: 计划断言：完整性检查失败并阻断切换或要求显式修复；读取不自动写库，也不把历史创建人回退成负责人
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 跨部门未顺延

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskSchemaContractTest.java::nonNullOwnershipAndMigrationCheck
  - [ ] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::dirtyOwnershipReadDoesNotRepair
- Assertion scope: 计划断言：视为未完成修正并报告异常，不按该负责人提供有效编辑/审核资格；显式修正后才恢复可维护状态
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 读取不偷偷修复

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskSchemaContractTest.java::nonNullOwnershipAndMigrationCheck
  - [ ] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::dirtyOwnershipReadDoesNotRepair
- Assertion scope: 计划断言：读取不改变任务、组织、关联或通知数据；按安全拒绝/异常报告处理，不产生顺延或通知副作用
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 归档历史负责人失效仍合法

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskPermissionTest.java::archivedHistoricalResponsibleRemainsValid
  - [ ] pandora_server/src/com/pandora/server/tests/DepartmentServiceTest.java::archiveSkipsResponsibleSuccession
- Assertion scope: 计划断言：允许归档只读访问；不因历史负责人当前失效判为脏数据，不顺延或改写原部门、创建人、负责人、状态和历史；普通编辑、审核和验收仍禁止
- Coverage note: 计划在现有测试类中新增上述方法，参数化覆盖本场景；方法与断言待实现，映射保持 [ ]。

### Requirement: 组织与人事变化触发任务修正

#### Scenario: 人员归属变化触发

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationBusinessIntegrationTest.java::taskCorrectionPipelineAndRollback
  - [ ] pandora_server/src/com/pandora/server/tests/TaskMutationAtomicityMysqlTest.java::organizationTaskNotificationAtomicity
- Assertion scope: 计划断言：受影响任务的负责人有效性、审核人和通知关系按当前事实修正，旧路径立即失权
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 负责人任免触发

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationBusinessIntegrationTest.java::taskCorrectionPipelineAndRollback
  - [ ] pandora_server/src/com/pandora/server/tests/TaskMutationAtomicityMysqlTest.java::organizationTaskNotificationAtomicity
- Assertion scope: 计划断言：其影响范围内的任务先检查负责人顺延，再重算当前唯一审核人，旧审核人收件资格失效
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 组织删除触发

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationBusinessIntegrationTest.java::taskCorrectionPipelineAndRollback
  - [ ] pandora_server/src/com/pandora/server/tests/TaskMutationAtomicityMysqlTest.java::organizationTaskNotificationAtomicity
- Assertion scope: 计划断言：部门归档跳过普通顺延并冻结任务；团队停用只清团队层，保留部门任务并触发审核/通知修正
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 任务创建与业务变化触发

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationBusinessIntegrationTest.java::taskCorrectionPipelineAndRollback
  - [ ] pandora_server/src/com/pandora/server/tests/TaskMutationAtomicityMysqlTest.java::organizationTaskNotificationAtomicity
- Assertion scope: 计划断言：同一事务写入业务事实并刷新收件关系，不能只更新页面投影或遗漏通知
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 重复并发幂等

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationBusinessIntegrationTest.java::taskCorrectionPipelineAndRollback
  - [ ] pandora_server/src/com/pandora/server/tests/TaskMutationAtomicityMysqlTest.java::organizationTaskNotificationAtomicity
- Assertion scope: 计划断言：每个任务/通知至多一条关系，负责人和审核资格幂等收敛，不重复事件、不重置读态/个人删除/处理结果
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 修正失败整体回滚

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationBusinessIntegrationTest.java::taskCorrectionPipelineAndRollback
  - [ ] pandora_server/src/com/pandora/server/tests/TaskMutationAtomicityMysqlTest.java::organizationTaskNotificationAtomicity
- Assertion scope: 计划断言：整体回滚，不留下组织已变而任务仍指旧负责人或通知仍投旧审核人的半写状态
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

### Requirement: 部门归档任务冻结且仅管理员读取

#### Scenario: 归档保留任务与状态

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::archiveFreezesTaskWithoutSuccession
  - [ ] pandora_server/src/com/pandora/server/tests/TaskDeletionTest.java::archiveReadOnlyAndAdminRelation
- Assertion scope: 计划断言：其任务仍保留原部门、状态、完成时间、创建者、历史负责人、原关联与历史，不被删除或转移；归档事务额外幂等补入管理员关联
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 归档任务只读

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::archiveFreezesTaskWithoutSuccession
  - [ ] pandora_server/src/com/pandora/server/tests/TaskDeletionTest.java::archiveReadOnlyAndAdminRelation
- Assertion scope: 计划断言：请求被拒绝，任务内容、状态、关联与历史不变；管理员也只能读取
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 仅管理员从归档区读取

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::archiveFreezesTaskWithoutSuccession
  - [ ] pandora_server/src/com/pandora/server/tests/TaskDeletionTest.java::archiveReadOnlyAndAdminRelation
- Assertion scope: 计划断言：管理员按归档区域取得部门任务只读列表；非管理员不取得归档任务详情、正文或通知敏感内容
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 团队停用不归档部门任务

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::archiveFreezesTaskWithoutSuccession
  - [ ] pandora_server/src/com/pandora/server/tests/TaskDeletionTest.java::archiveReadOnlyAndAdminRelation
- Assertion scope: 计划断言：团队及其成员关系失效、团队负责人槽清空，但部门任务不被归档、不改部门、不改变状态
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

## backend--task-history

### Requirement: 成功任务操作记录完整版本

#### Scenario: 首次成功写入与后续修改

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskHistoryMysqlTest.java::versionSnapshotsOwnershipFacts
- Assertion scope: 计划断言：保存各次完整结果，后续版本递增，旧版本不被修改；启用前缺失版本不补造
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 添加及移除后重加记录顺序

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskHistoryMysqlTest.java::versionSnapshotsOwnershipFacts
- Assertion scope: 计划断言：对应版本分别记录 B/A 与 A/B，详情和首标签主色遵循各版本顺序，不按标签 id 排序
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 版本记录当前归属事实

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskHistoryMysqlTest.java::versionSnapshotsOwnershipFacts
- Assertion scope: 计划断言：版本快照记录当时的 `department_id`、`creator_id`、`responsible_user_id` 与状态，供审计追溯；不把旧版本字段回写到当前任务
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 旧版本缺字段不推造

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskHistoryMysqlTest.java::versionSnapshotsOwnershipFacts
- Assertion scope: 计划断言：返回未知/空历史值并标记，不按当前任务、创建人或组织关系臆造旧快照
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

### Requirement: 恢复生成新版本并原子审计

#### Scenario: 恢复不带关系

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskHistoryMysqlTest.java::restorePreservesCurrentOwnershipAndStatus
- Assertion scope: 计划断言：当前关联人/标签保留，仅恢复可编辑内容，产生新版本与原格式系统日志；部门、创建者、创建时间与负责人保持当前值
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 无效关系与并发

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskHistoryMysqlTest.java::restorePreservesCurrentOwnershipAndStatus
- Assertion scope: 计划断言：明确提示并不修改任何任务、关系或版本，取消失效项对应勾选或刷新后可重试
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 恢复标签顺序与任务主色

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskHistoryMysqlTest.java::restorePreservesCurrentOwnershipAndStatus
- Assertion scope: 计划断言：恢复后为 B/A 且主色取 B，产生新版本；异常时原子回滚当前顺序和其他写入
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 恢复不覆盖归属与状态

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskHistoryMysqlTest.java::restorePreservesCurrentOwnershipAndStatus
- Assertion scope: 计划断言：请求被拒绝或整单不采用；当前部门、创建人、负责人、状态、完成时间和删除标记保持不变，恢复本身不写这些列
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 非当前负责人管理员只读

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskHistoryMysqlTest.java::restorePreservesCurrentOwnershipAndStatus
- Assertion scope: 计划断言：历史可读但恢复返回无权/只读，不因管理员身份或关联人身份绕过唯一维护主体
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 恢复后的审核仅按现行状态机

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskHistoryMysqlTest.java::restorePreservesCurrentOwnershipAndStatus
- Assertion scope: 计划断言：按实际操作者与当前唯一审核人执行既有审核/通知合同，状态变化只能由该合同产生；不把旧版本状态当作目标状态，也不因恢复自动通过或新建人工转交
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

## backend--tag-target

### Requirement: 标记写入遵循目标的完整编辑资格

#### Scenario: 查看不等于标记资格

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TagServiceTest.java::taskTagEditingUsesResponsibleAndReviewer
  - [ ] pandora_server/src/com/pandora/server/tests/TaskEditReviewMysqlTest.java::tagChangeCurrentReviewerReevaluation
- Assertion scope: 计划断言：不改变关系；权限不足返回 `FORBIDDEN`，业务状态或窗口不允许返回 `STATE_CONFLICT`
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 待关闭任务不可修改标签

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TagServiceTest.java::taskTagEditingUsesResponsibleAndReviewer
  - [ ] pandora_server/src/com/pandora/server/tests/TaskEditReviewMysqlTest.java::tagChangeCurrentReviewerReevaluation
- Assertion scope: 计划断言：返回 `STATE_CONFLICT`，标签关系、任务内容、关联人与状态均不变
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 日志正文与标签使用相同修改窗口

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TagServiceTest.java::taskTagEditingUsesResponsibleAndReviewer
  - [ ] pandora_server/src/com/pandora/server/tests/TaskEditReviewMysqlTest.java::tagChangeCurrentReviewerReevaluation
- Assertion scope: 计划断言：可添加或移除标签；仅有查看权限时只能阅读标签；越过窗口后与正文一起变为只读
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 当天日志正文与标签使用同一编辑状态

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TagServiceTest.java::taskTagEditingUsesResponsibleAndReviewer
  - [ ] pandora_server/src/com/pandora/server/tests/TaskEditReviewMysqlTest.java::tagChangeCurrentReviewerReevaluation
- Assertion scope: 计划断言：标签资格返回 false，写接口返回 `FORBIDDEN`，但用户仍可读取已有标签
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 刚补写的日志在窗口内仍可加标签

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TagServiceTest.java::taskTagEditingUsesResponsibleAndReviewer
  - [ ] pandora_server/src/com/pandora/server/tests/TaskEditReviewMysqlTest.java::tagChangeCurrentReviewerReevaluation
- Assertion scope: 计划断言：资格接口按创建时刻返回 true，写接口允许写入；越过窗口后两者一起失效，关系保持不变
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 跨业务日仍在创建窗口内可写

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TagServiceTest.java::taskTagEditingUsesResponsibleAndReviewer
  - [ ] pandora_server/src/com/pandora/server/tests/TaskEditReviewMysqlTest.java::tagChangeCurrentReviewerReevaluation
- Assertion scope: 计划断言：标签写入按创建时刻复核仍被允许，标记关系正常写入；超过 24 小时后按窗口拒绝，已有标签与正文不变
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 创建任务时随请求建立首次关系

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TagServiceTest.java::taskTagEditingUsesResponsibleAndReviewer
  - [ ] pandora_server/src/com/pandora/server/tests/TaskEditReviewMysqlTest.java::tagChangeCurrentReviewerReevaluation
- Assertion scope: 计划断言：任务与有序标记关系在同一事务内建立，不需要任务先取得 id 再调用普通标记接口；所选标签不扩大创建权限
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 任务标签实际变化触发重判

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TagServiceTest.java::taskTagEditingUsesResponsibleAndReviewer
  - [ ] pandora_server/src/com/pandora/server/tests/TaskEditReviewMysqlTest.java::tagChangeCurrentReviewerReevaluation
- Assertion scope: 计划断言：标签关系写入成功，任务即时通过并产生审核通过结果；操作者不是当前审核人时按编辑重判进入待审核，原文、关联人与 AI 报告不变
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 任务标签原样重放不触发重判

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TagServiceTest.java::taskTagEditingUsesResponsibleAndReviewer
  - [ ] pandora_server/src/com/pandora/server/tests/TaskEditReviewMysqlTest.java::tagChangeCurrentReviewerReevaluation
- Assertion scope: 计划断言：按幂等成功处理，不触发任务重新判定，任务状态保持不变
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 日志标签不触发任务状态

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TagServiceTest.java::taskTagEditingUsesResponsibleAndReviewer
  - [ ] pandora_server/src/com/pandora/server/tests/TaskEditReviewMysqlTest.java::tagChangeCurrentReviewerReevaluation
- Assertion scope: 计划断言：只改变日志—标签关系，不改变任何任务状态，也不触发任务审核
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 标签重判按锁内当前状态判定

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TagServiceTest.java::taskTagEditingUsesResponsibleAndReviewer
  - [ ] pandora_server/src/com/pandora/server/tests/TaskEditReviewMysqlTest.java::tagChangeCurrentReviewerReevaluation
- Assertion scope: 计划断言：按锁内当前状态判定：任务已不可编辑则返回 `STATE_CONFLICT`；任务仍为进行中则按当前任务负责人和实际操作者是否为当前审核人重判；不再按创建者职位或历史身份判定
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 标签重判条件更新失败整体回滚

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TagServiceTest.java::taskTagEditingUsesResponsibleAndReviewer
  - [ ] pandora_server/src/com/pandora/server/tests/TaskEditReviewMysqlTest.java::tagChangeCurrentReviewerReevaluation
- Assertion scope: 计划断言：整次标签写入返回 `STATE_CONFLICT`，标签关系与同事务成功审计回滚，不留下半写；失败审计仍按 `backend--admin-audit-log` 的独立事务合同追加
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

## backend--team

### Requirement: 团队记录标识名称与负责人

#### Scenario: 团队记录含可空负责人

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::teamLeaderAffiliationInvariant
- Assertion scope: 计划断言：该团队记录包含标识、名称、所属部门与可为空的负责人字段
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 负责人引用有效用户

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::teamLeaderAffiliationInvariant
- Assertion scope: 计划断言：拒绝写入并报告该用户不存在，已有团队记录不被修改
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 负责人职位不是团队长

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::teamLeaderAffiliationInvariant
- Assertion scope: 计划断言：返回 `VALIDATION_FAILED(leaderId)`，不写入团队；合法在职员工、现任部门老总或其他负责人可经调任释放原槽位并派生团队长
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 部门老总不能兼任团队负责人

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::teamLeaderAffiliationInvariant
- Assertion scope: 计划断言：返回 `VALIDATION_FAILED(leaderId)`，不写入团队；经组织调任端点显式先释放部门槽后可合法转任团队长
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 团队负责人归属必须匹配

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::teamLeaderAffiliationInvariant
- Assertion scope: 计划断言：该负责人槽视为非法，写入/迁移被拒绝并定位事实；读取只报告或安全拒绝，不自动改用户 team/dept 或清其他槽
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

### Requirement: 团队归属一个部门

#### Scenario: 团队具有明确部门

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::teamDepartmentRequiredAndImmutable
  - [ ] pandora_server/src/com/pandora/server/tests/TeamMaintainerConcurrencyMysqlTest.java::moveAndTeamCreateSerialize
- Assertion scope: 计划断言：必须指定一个已存在部门；缺失部门引用返回 `VALIDATION_FAILED`；不存在部门对无条件授权者返回 `NOT_FOUND`、对目标依赖授权者返回 `FORBIDDEN`，均不写入
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 团队部门为空或跨部门

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::teamDepartmentRequiredAndImmutable
  - [ ] pandora_server/src/com/pandora/server/tests/TeamMaintainerConcurrencyMysqlTest.java::moveAndTeamCreateSerialize
- Assertion scope: 计划断言：拒绝写入并报告相应字段；不允许以负责人或成员部门自动改写团队部门，也不允许团队改属其他部门
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 负责人有多个部门关系

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::teamDepartmentRequiredAndImmutable
  - [ ] pandora_server/src/com/pandora/server/tests/TeamMaintainerConcurrencyMysqlTest.java::moveAndTeamCreateSerialize
- Assertion scope: 计划断言：迁移后只保留一个当前有效部门且必须等于团队所属部门；团队仍按自身部门确定归属，不复制历史关系
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 创建团队与移除负责人部门关系并发交错

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::teamDepartmentRequiredAndImmutable
  - [ ] pandora_server/src/com/pandora/server/tests/TeamMaintainerConcurrencyMysqlTest.java::moveAndTeamCreateSerialize
- Assertion scope: 计划断言：两条路径按同一用户→部门→团队锁序串行；后进入者看到已提交状态，不得留下负责人不属于部门的团队
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 禁止团队改属

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::teamDepartmentRequiredAndImmutable
  - [ ] pandora_server/src/com/pandora/server/tests/TeamMaintainerConcurrencyMysqlTest.java::moveAndTeamCreateSerialize
- Assertion scope: 计划断言：返回 `FORBIDDEN`，团队所属部门及现有关系保持不变
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

### Requirement: 团队负责人及成员受组织层级与任命约束

#### Scenario: 不合法负责人被拒绝

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::rootRejectedDepartmentHeadTransferAllowed
- Assertion scope: 计划断言：返回 `VALIDATION_FAILED(400, leaderId)`，不写入团队；合法在职员工、现任部门老总或其他负责人可经调任并释放原槽
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 管理员指定不合法负责人也被拒绝

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::rootRejectedDepartmentHeadTransferAllowed
- Assertion scope: 计划断言：同样返回 `VALIDATION_FAILED`，不因管理员全局能力放行；现任部门老总可先释放部门槽后调任团队长
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 负责人任命不改变职位

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::rootRejectedDepartmentHeadTransferAllowed
- Assertion scope: 计划断言：其角色按任命变为团队长并取得团队维护范围；不存在“任命不改角色”的独立职位编辑路径
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 负责人为空不扩大维护范围

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::rootRejectedDepartmentHeadTransferAllowed
- Assertion scope: 计划断言：拒绝该操作，不因负责人为空而视为其负责人
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 目标不存在仍为 404

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::rootRejectedDepartmentHeadTransferAllowed
- Assertion scope: 计划断言：仍返回 `NOT_FOUND`，不因负责人层级校验改为 400
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 部门老总合法调任团队长

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::rootRejectedDepartmentHeadTransferAllowed
- Assertion scope: 计划断言：同一事务清空部门负责人槽、旧团队状态与团队归属，再写 T 和 D 并派生团队长；只保留一个负责人槽
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

### Requirement: 部门负责人创建团队并任命负责人

#### Scenario: 部门老总维护下属团队长

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::departmentHeadMaintainsTeam
- Assertion scope: 计划断言：允许操作；目标为合法在职成员时任命成功并派生团队长，同时释放其原负责人槽与不一致归属
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 越出本部门被拒绝

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::departmentHeadMaintainsTeam
- Assertion scope: 计划断言：返回 `FORBIDDEN`，团队及负责人保持原值
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 团队长不能自行任命或改属

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::departmentHeadMaintainsTeam
- Assertion scope: 计划断言：拒绝该操作，不以其为现任负责人而放行
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 团队长修改本人负责团队名称

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::departmentHeadMaintainsTeam
- Assertion scope: 计划断言：允许修改名称，负责人与所属部门保持原值；不因修改端点同时承载负责人字段而按任命拒绝
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

### Requirement: 团队任命锁后使用最新用户与槽位事实

#### Scenario: 锁后职位不合格被拒

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserDepartureCascadeSqliteTest.java::teamAppointmentUsesLatestSlot
- Assertion scope: 计划断言：已离职返回 `NOT_FOUND`，管理员/创始人返回 `VALIDATION_FAILED(leaderId)`；若只是现任部门老总或已有其他负责人槽，则释放原槽后完成团队调任，不保存半写
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

### Requirement: 离职清空团队负责人并保留团队

#### Scenario: 任命先提交时离职清空负责人

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserDepartureCascadeSqliteTest.java::departureClearsTeamLeader
- Assertion scope: 计划断言：离职看到该负责人引用并将其置空，团队记录与用户归属字段保留，受影响任务按当前事实修正
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

### Requirement: 团队模块提供组织关系事实

#### Scenario: 分别提供组织事实

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationModuleFactsTest.java::teamFactsAndLeaderSlot
- Assertion scope: 计划断言：得到显式所属部门、负责人、当前成员与历史关系，不把负责人自身归属复制成团队归属
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

### Requirement: 团队业务异常按统一错误族映射

#### Scenario: 团队失败按操作条件映射

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TeamControllerTest.java::teamErrorMatrixAndDirtySlotConflict
- Assertion scope: 计划断言：返回对应稳定 code 和 HTTP 状态，并保持所列数据效果；并覆盖场景表列出的全部字段/结果组合
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 员工创建被拦截

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TeamControllerTest.java::teamErrorMatrixAndDirtySlotConflict
- Assertion scope: 计划断言：返回 `FORBIDDEN`，不因其关联部门或团队而放行
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 负责人不存在拒绝写入

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TeamControllerTest.java::teamErrorMatrixAndDirtySlotConflict
- Assertion scope: 计划断言：返回 `NOT_FOUND`，不写入该团队，已有团队记录不被修改
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 字段非法先于授权

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TeamControllerTest.java::teamErrorMatrixAndDirtySlotConflict
- Assertion scope: 计划断言：返回 `VALIDATION_FAILED` 并指明字段，不进入目标读取或权限判定
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 基准无权不读目标

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TeamControllerTest.java::teamErrorMatrixAndDirtySlotConflict
- Assertion scope: 计划断言：先返回 `FORBIDDEN`，不读取部门或团队
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 部门老总遇不存在部门或团队

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TeamControllerTest.java::teamErrorMatrixAndDirtySlotConflict
- Assertion scope: 计划断言：返回 `FORBIDDEN`，不泄露目标存在性
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 管理员遇不存在目标

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TeamControllerTest.java::teamErrorMatrixAndDirtySlotConflict
- Assertion scope: 计划断言：返回 `NOT_FOUND`，不写入团队
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 不合法负责人按校验失败处理

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TeamControllerTest.java::teamErrorMatrixAndDirtySlotConflict
- Assertion scope: 计划断言：返回 `VALIDATION_FAILED(400, leaderId)` 或按引用不存在返回 `NOT_FOUND`；合法现任负责人可调任释放原槽
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 创建缺少部门

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TeamControllerTest.java::teamErrorMatrixAndDirtySlotConflict
- Assertion scope: 计划断言：返回 `VALIDATION_FAILED`，不创建团队
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 团队负责人与归属脏数据冲突

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TeamControllerTest.java::teamErrorMatrixAndDirtySlotConflict
- Assertion scope: 计划断言：返回 `STATE_CONFLICT` 并报告事实，不自动清槽或改归属；读取不修复
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

### Requirement: 团队停用不归档部门任务

#### Scenario: 停用团队只清理团队层

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::disableTeamKeepsDepartmentTasks
  - [ ] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::teamDisableNoTaskArchive
- Assertion scope: 计划断言：全部成员（含离职人员）失去团队字段，团队负责人槽清空，仍保留部门字段；部门与任务不变，既有通知按当前审核资格刷新且不新增事件
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 部门任务不被团队停用归档

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::disableTeamKeepsDepartmentTasks
  - [ ] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::teamDisableNoTaskArchive
- Assertion scope: 计划断言：任务仍按正常状态与权限读取，不进入归档区，不因团队停用失去部门归属
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 停用幂等且不改历史

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::disableTeamKeepsDepartmentTasks
  - [ ] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::teamDisableNoTaskArchive
- Assertion scope: 计划断言：只完成一次失效与清槽，历史关系、通知读态与处理结果不被重置
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

### Requirement: 团队负责人单一槽位

#### Scenario: 改任清空旧槽位

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::singleTeamLeaderAndTransfer
- Assertion scope: 计划断言：甲失去 T 的负责人槽，乙取得 T 的负责人槽，团队只有一个负责人
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 跨组织任命清空原槽位

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::singleTeamLeaderAndTransfer
- Assertion scope: 计划断言：乙原团队负责人槽被清空，乙只保留 T 的负责人槽与归属
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 普通成员栈释放领导角色

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::singleTeamLeaderAndTransfer
- Assertion scope: 计划断言：团队负责人槽和不再匹配的旧团队归属同事务释放，角色派生员工；新归属仍满足单值与部门一致性
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 团队负责人用户归属不匹配被拒

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::singleTeamLeaderAndTransfer
- Assertion scope: 计划断言：返回 `VALIDATION_FAILED` 并定位字段，不写入团队负责人或用户归属；合法调任须在同一事务重写 team/dept 并释放旧槽
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

### Requirement: 团队删除清团队保留部门

#### Scenario: 团队删除保部门与任务

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::deleteTeamClearsTeamKeepsDepartment
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationInvariantConcurrencySqliteTest.java::teamDeleteWithDepartmentArchiveConcurrency
- Assertion scope: 计划断言：团队成员团队字段与负责人槽清空、部门字段保留，原部门任务不归档、不改状态，团队记录保留为历史
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 团队删除后审核人重算

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::deleteTeamClearsTeamKeepsDepartment
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationInvariantConcurrencySqliteTest.java::teamDeleteWithDepartmentArchiveConcurrency
- Assertion scope: 计划断言：当前任务负责人若仍属部门不负顺延，审核人按部门负责人/创始人重算，通知关系刷新
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 团队删除幂等

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::deleteTeamClearsTeamKeepsDepartment
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationInvariantConcurrencySqliteTest.java::teamDeleteWithDepartmentArchiveConcurrency
- Assertion scope: 计划断言：只执行一次团队层清理；若部门已归档则按部门归档优先处理，任务仍保留、无普通顺延、无历史通知补投
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

## backend--user-department

### Requirement: 用户部门关系独立持久化

#### Scenario: 归属的两端

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserDepartmentServiceTest.java::singleDepartmentAuthority
- Assertion scope: 计划断言：用户表记录该部门标识，历史关系行记录用户与部门两端；读取以用户表当前值为准
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

### Requirement: 用户与部门的当前归属为单值

#### Scenario: 用户归属多个部门

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserDepartmentServiceTest.java::singleDepartmentReplacesOld
- Assertion scope: 计划断言：用户表只保留部门 B，部门 A 的关系行转为历史失效，旧团队/领导槽按不匹配规则释放，不产生两个有效归属
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 部门包含多名用户

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserDepartmentServiceTest.java::singleDepartmentReplacesOld
- Assertion scope: 计划断言：该部门关联这些用户，已有其他用户单一归属不被覆盖
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

### Requirement: 用户部门关系键与查询

#### Scenario: 重复关联

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserDepartmentControllerTest.java::departmentRelationQueries
  - [ ] pandora_server/src/com/pandora/server/tests/UserDepartmentServiceTest.java::historyAndInactiveDepartment
- Assertion scope: 计划断言：存储中仍只有一条对应历史行，用户当前部门仍为该部门
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 并发重复关联

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserDepartmentControllerTest.java::departmentRelationQueries
  - [ ] pandora_server/src/com/pandora/server/tests/UserDepartmentServiceTest.java::historyAndInactiveDepartment
- Assertion scope: 计划断言：两次都成功，用户表与历史表不产生重复有效来源，不返回唯一键冲突或 `STATE_CONFLICT`
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 关联端不存在

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserDepartmentControllerTest.java::departmentRelationQueries
  - [ ] pandora_server/src/com/pandora/server/tests/UserDepartmentServiceTest.java::historyAndInactiveDepartment
- Assertion scope: 计划断言：返回可定位失败，不新增关系或改变已有归属
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 双向查询一致

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserDepartmentControllerTest.java::departmentRelationQueries
  - [ ] pandora_server/src/com/pandora/server/tests/UserDepartmentServiceTest.java::historyAndInactiveDepartment
- Assertion scope: 计划断言：两个查询结果均包含该用户与部门，不根据查询方向改变归属事实
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 五职位可读且读取不授权写

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserDepartmentControllerTest.java::departmentRelationQueries
  - [ ] pandora_server/src/com/pandora/server/tests/UserDepartmentServiceTest.java::historyAndInactiveDepartment
- Assertion scope: 计划断言：放行读取；其中员工随后尝试写入仍按增改矩阵返回 `FORBIDDEN`
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 停用部门不进入有效关系

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserDepartmentControllerTest.java::departmentRelationQueries
  - [ ] pandora_server/src/com/pandora/server/tests/UserDepartmentServiceTest.java::historyAndInactiveDepartment
- Assertion scope: 计划断言：按用户端或部门端读取均不返回当前有效归属，历史行可审计但不授权
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 未认证或离职不可读

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserDepartmentControllerTest.java::departmentRelationQueries
  - [ ] pandora_server/src/com/pandora/server/tests/UserDepartmentServiceTest.java::historyAndInactiveDepartment
- Assertion scope: 计划断言：按共享认证边界拒绝，不返回当前关系集合
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

### Requirement: 部门成员受职位上限约束

#### Scenario: 管理员或创始人不能加入部门

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserDepartmentServiceTest.java::rootRejectedLeaderMovedReleasesSlot
- Assertion scope: 计划断言：返回 `VALIDATION_FAILED(400, userId)`，不写入关系，已有关系不变
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 管理员全局不是豁免

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserDepartmentServiceTest.java::rootRejectedLeaderMovedReleasesSlot
- Assertion scope: 计划断言：同样返回 `VALIDATION_FAILED`，不因管理员全局能力放行
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 目标不存在仍为 404

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserDepartmentServiceTest.java::rootRejectedLeaderMovedReleasesSlot
- Assertion scope: 计划断言：仍返回 `NOT_FOUND`，不因职位上限校验改为 400
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 现任负责人移入普通成员栈释放角色

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserDepartmentServiceTest.java::rootRejectedLeaderMovedReleasesSlot
- Assertion scope: 计划断言：系统先清空原负责人槽与团队归属，再写目标部门并派生员工角色；原岗位可暂空，不允许保留旧负责人权限
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

### Requirement: 用户部门关系按部门增改权限与本人负责部门范围维护

#### Scenario: 管理员或创始人维护任意部门成员

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserDepartmentServiceTest.java::departmentScopeAuthorization
- Assertion scope: 计划断言：按部门增改完全放行，用户表只保留目标部门；不匹配团队/负责人槽同事务释放
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 管理员指定高位成员被拒绝

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserDepartmentServiceTest.java::departmentScopeAuthorization
- Assertion scope: 计划断言：返回 `VALIDATION_FAILED(400, userId)`，不写入归属
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 部门老总维护本人负责部门

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserDepartmentServiceTest.java::departmentScopeAuthorization
- Assertion scope: 计划断言：本人负责部门内按 `dept` 增改准则放行；其他部门返回 `FORBIDDEN` 且保持不变
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 团队长和员工不能维护部门成员

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserDepartmentServiceTest.java::departmentScopeAuthorization
- Assertion scope: 计划断言：按部门增改拦截准则返回 `FORBIDDEN`，不因与目标用户关系放行
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

### Requirement: 移除用户部门关系按逻辑键与目标部门存在性

#### Scenario: 重复移除保持幂等

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserDepartmentServiceTest.java::removeClearsTeamAndLeaderSlot
- Assertion scope: 计划断言：返回成功，用户部门与团队为空、无负责人槽，其它归属不受影响
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 无条件授权者移除不存在部门

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserDepartmentServiceTest.java::removeClearsTeamAndLeaderSlot
- Assertion scope: 计划断言：返回 `NOT_FOUND`，不删除或改变任何关系
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 部门老总移除不存在部门

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserDepartmentServiceTest.java::removeClearsTeamAndLeaderSlot
- Assertion scope: 计划断言：先返回 `FORBIDDEN`，不以 `NOT_FOUND` 泄露部门是否存在
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

### Requirement: 部门关系维护不得破坏团队归属一致性

#### Scenario: 移除团队负责人或成员的必要部门归属

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserAffiliationSqliteTest.java::departmentMoveTeamConsistency
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationInvariantConcurrencySqliteTest.java::moveTeamCreateConcurrency
- Assertion scope: 计划断言：同一事务清空原团队归属与负责人槽，保留新部门；不阻止合法移动，也不留下跨部门团队关系
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 移除与团队创建并发交错

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserAffiliationSqliteTest.java::departmentMoveTeamConsistency
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationInvariantConcurrencySqliteTest.java::moveTeamCreateConcurrency
- Assertion scope: 计划断言：按同一用户/部门/团队锁序串行；后进入者看到已提交状态，不得同时留下新部门归属与原部门团队负责人
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

### Requirement: 离职停用部门成员关系并保留关系行

#### Scenario: 新增先提交时离职停用关系

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserDepartureCascadeSqliteTest.java::departureKeepsDepartmentFields
- Assertion scope: 计划断言：离职将当前归属标记失效，用户部门字段与关系行保留，负责人槽清空并触发任务修正
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 既有移除语义不变

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserDepartureCascadeSqliteTest.java::departureKeepsDepartmentFields
- Assertion scope: 计划断言：仍按本规格幂等、`FORBIDDEN`/`NOT_FOUND` 与团队一致性规则处理
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

### Requirement: 新增部门成员锁后校验状态与单值归属

#### Scenario: 锁后职位与状态为最新

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserLifecycleLockSqliteTest.java::memberAddUsesLatestUserFact
- Assertion scope: 计划断言：取得锁后按最新事实返回 `VALIDATION_FAILED(userId)` 或 `NOT_FOUND`，不写入关系
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

### Requirement: 用户—部门关系接口面

#### Scenario: 按用户端查询

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserDepartmentControllerTest.java::compatibilityEndpoints
- Assertion scope: 计划断言：返回该用户的单个当前部门与历史条目，当前条目最多一条
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 按部门端查询

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserDepartmentControllerTest.java::compatibilityEndpoints
- Assertion scope: 计划断言：返回该部门当前有效成员，与按用户端查询当前条目一致
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 查询端点必须给出恰好一端

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserDepartmentControllerTest.java::compatibilityEndpoints
- Assertion scope: 计划断言：返回 `VALIDATION_FAILED` 并指明缺失字段，不返回全量关系
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

### Requirement: 用户部门关系业务异常按统一错误族映射

#### Scenario: 用户部门关系失败按操作条件映射

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserDepartmentServiceTest.java::departmentRelationErrorMatrixAndDirtyState
- Assertion scope: 计划断言：返回对应稳定 code 和 HTTP 状态，并保持所列数据效果；并覆盖场景表列出的全部字段/结果组合
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 重复关联保持成功幂等

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserDepartmentServiceTest.java::departmentRelationErrorMatrixAndDirtyState
- Assertion scope: 计划断言：返回成功且存储中仍只有一条关系，不返回 `STATE_CONFLICT`
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 关联端不存在

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserDepartmentServiceTest.java::departmentRelationErrorMatrixAndDirtyState
- Assertion scope: 计划断言：返回 `NOT_FOUND`，不新增关系，也不改变已有关系
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 基准无权不读不存在部门

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserDepartmentServiceTest.java::departmentRelationErrorMatrixAndDirtyState
- Assertion scope: 计划断言：先返回 `FORBIDDEN`，不锁定或读取部门
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 部门老总遇不存在部门

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserDepartmentServiceTest.java::departmentRelationErrorMatrixAndDirtyState
- Assertion scope: 计划断言：返回 `FORBIDDEN`，不泄露部门是否存在
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 管理员遇不存在部门

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserDepartmentServiceTest.java::departmentRelationErrorMatrixAndDirtyState
- Assertion scope: 计划断言：返回 `NOT_FOUND`，不写入或移除关系
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 高位成员按校验失败处理

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserDepartmentServiceTest.java::departmentRelationErrorMatrixAndDirtyState
- Assertion scope: 计划断言：返回 `VALIDATION_FAILED(400, userId)`，不返回 `FORBIDDEN`，不写入关系
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 失败不改已有关系

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserDepartmentServiceTest.java::departmentRelationErrorMatrixAndDirtyState
- Assertion scope: 计划断言：返回 `INTERNAL_ERROR` 且不含堆栈，既有关系、用户归属、任务与通知保持原值
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

### Requirement: 部门分配以用户字段单值落库

#### Scenario: 拖拽与接口同源

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserDepartmentServiceTest.java::singleWriteAndDirtyMigration
  - [ ] pandora_server/src/com/pandora/server/tests/UserAffiliationSqliteTest.java::parallelMoveAndLeadSlotRelease
- Assertion scope: 计划断言：两条路径得到同一用户字段与历史结果，不产生重复有效归属
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 并发移动只留一个部门

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserDepartmentServiceTest.java::singleWriteAndDirtyMigration
  - [ ] pandora_server/src/com/pandora/server/tests/UserAffiliationSqliteTest.java::parallelMoveAndLeadSlotRelease
- Assertion scope: 计划断言：按用户行锁串行，最终用户表只有一个部门，历史行不产生两个有效记录，旧团队/槽已释放
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 非法输入拒绝

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserDepartmentServiceTest.java::singleWriteAndDirtyMigration
  - [ ] pandora_server/src/com/pandora/server/tests/UserAffiliationSqliteTest.java::parallelMoveAndLeadSlotRelease
- Assertion scope: 计划断言：返回校验/引用错误，不写用户字段、历史行或负责人槽
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 合法跨部门移动自动修正

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserDepartmentServiceTest.java::singleWriteAndDirtyMigration
  - [ ] pandora_server/src/com/pandora/server/tests/UserAffiliationSqliteTest.java::parallelMoveAndLeadSlotRelease
- Assertion scope: 计划断言：同一事务清空团队负责人槽与团队字段，写新部门，角色回员工，并触发受影响任务修正
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 历史脏数据阻迁移

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserDepartmentServiceTest.java::singleWriteAndDirtyMigration
  - [ ] pandora_server/src/com/pandora/server/tests/UserAffiliationSqliteTest.java::parallelMoveAndLeadSlotRelease
- Assertion scope: 计划断言：写入异常清单并阻断收紧约束，不自动择一、不静默清字段；读取不偷偷修复
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 读取不修复

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserDepartmentServiceTest.java::singleWriteAndDirtyMigration
  - [ ] pandora_server/src/com/pandora/server/tests/UserAffiliationSqliteTest.java::parallelMoveAndLeadSlotRelease
- Assertion scope: 计划断言：只返回真实事实或明确异常，不修改用户、部门、团队、任务或通知
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

## backend--user-team

### Requirement: 用户团队关系独立持久化

#### Scenario: 成员归属的两端

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserTeamServiceTest.java::singleTeamAuthority
- Assertion scope: 计划断言：用户表记录该团队标识，历史关系行记录用户与团队两端；读取以用户表当前值为准
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

### Requirement: 用户与团队的当前归属为单值

#### Scenario: 用户归属多个团队

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserTeamServiceTest.java::singleTeamReplacesOldDepartment
- Assertion scope: 计划断言：用户表只保留团队 B，部门同步为 B 的所属部门，团队 A 的关系行转为历史失效，旧负责人槽释放
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 团队包含多名用户

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserTeamServiceTest.java::singleTeamReplacesOldDepartment
- Assertion scope: 计划断言：该团队关联这些用户，已有其他用户单一团队归属不被覆盖
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

### Requirement: 用户团队关系键与查询

#### Scenario: 重复关联

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserTeamApiTest.java::teamRelationQueries
  - [ ] pandora_server/src/com/pandora/server/tests/UserTeamServiceTest.java::historyAndInactiveTeam
- Assertion scope: 计划断言：存储中仍只有一条对应历史行，用户当前团队仍为该团队
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 关联端不存在

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserTeamApiTest.java::teamRelationQueries
  - [ ] pandora_server/src/com/pandora/server/tests/UserTeamServiceTest.java::historyAndInactiveTeam
- Assertion scope: 计划断言：返回可定位失败信息，不新增关系或改变已有归属
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 双向查询一致

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserTeamApiTest.java::teamRelationQueries
  - [ ] pandora_server/src/com/pandora/server/tests/UserTeamServiceTest.java::historyAndInactiveTeam
- Assertion scope: 计划断言：两个查询结果均包含该用户与团队，不根据查询方向改变归属事实
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 停用节点不进入有效组织

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserTeamApiTest.java::teamRelationQueries
  - [ ] pandora_server/src/com/pandora/server/tests/UserTeamServiceTest.java::historyAndInactiveTeam
- Assertion scope: 计划断言：双向读取与计数都不返回当前有效归属，只返回仍有效的团队与部门；历史行可审计但不授权
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

### Requirement: 团队成员关系按组织范围与团队增改权限维护

#### Scenario: 团队长维护本团队成员

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserTeamPermissionTest.java::organizationScopeAndTeamMaintenance
- Assertion scope: 计划断言：目标成员写入本团队，其原团队关系与负责人槽按规则释放；该团队其他成员与其他团队不受影响
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 团队长不能维护其他团队

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserTeamPermissionTest.java::organizationScopeAndTeamMaintenance
- Assertion scope: 计划断言：返回 `FORBIDDEN`，即使两个团队属于同一部门也不放行
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 部门老总维护本人负责部门团队成员

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserTeamPermissionTest.java::organizationScopeAndTeamMaintenance
- Assertion scope: 计划断言：在团队增改准则放行时允许维护，原负责人槽与角色按普通成员规则释放；其他部门团队不放行
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 部门老总越出本人负责部门

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserTeamPermissionTest.java::organizationScopeAndTeamMaintenance
- Assertion scope: 计划断言：返回 `FORBIDDEN`，关系不变
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

### Requirement: 团队成员受职位上限约束

#### Scenario: 高位用户不能加入团队

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserTeamServiceTest.java::rootRejectedLeaderMovedReleasesSlot
- Assertion scope: 计划断言：返回 `VALIDATION_FAILED(400, userId)`，不写入关系，已有关系不变；现任部门老总/团队长可经先释放原槽后移入普通成员栈成为员工
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 管理员全局不是豁免

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserTeamServiceTest.java::rootRejectedLeaderMovedReleasesSlot
- Assertion scope: 计划断言：同样返回 `VALIDATION_FAILED`，不因管理员全局能力放行
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 目标不存在仍为 404

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserTeamServiceTest.java::rootRejectedLeaderMovedReleasesSlot
- Assertion scope: 计划断言：仍返回 `NOT_FOUND`，不因职位上限校验改为 400
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 兼任负责人按矩阵与实际范围判定

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserTeamServiceTest.java::rootRejectedLeaderMovedReleasesSlot
- Assertion scope: 计划断言：按团队增改矩阵、本人负责范围与成员规则判定；普通成员栈写入释放其原负责人槽并派生员工，负责人槽任命才派生团队长
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 负责人身份不能绕过职位上限

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserTeamServiceTest.java::rootRejectedLeaderMovedReleasesSlot
- Assertion scope: 计划断言：仍返回 `VALIDATION_FAILED(userId)`；现任部门老总/团队长只能经释放原槽后进入普通成员栈
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 现任负责人移入成员栈释放角色

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserTeamServiceTest.java::rootRejectedLeaderMovedReleasesSlot
- Assertion scope: 计划断言：系统先释放原负责人槽与旧归属，再写目标团队/部门并派生员工角色；不允许保留原负责人权限
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

### Requirement: 团队成员与部门归属保持一致

#### Scenario: 用户不属于团队所在部门

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserTeamServiceTest.java::teamWriteSetsDepartment
  - [ ] pandora_server/src/com/pandora/server/tests/UserAffiliationSqliteTest.java::teamAndDepartmentConsistency
- Assertion scope: 计划断言：系统在同一事务把部门设为团队所属部门，不要求先手工补建；若目标用户为管理员/创始人则拒绝
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 多部门成员加入团队

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserTeamServiceTest.java::teamWriteSetsDepartment
  - [ ] pandora_server/src/com/pandora/server/tests/UserAffiliationSqliteTest.java::teamAndDepartmentConsistency
- Assertion scope: 计划断言：迁移后只保留团队所属部门；新写入不再产生多部门，仍须按成员维护权限校验
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 加成员与移除部门归属并发

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserTeamServiceTest.java::teamWriteSetsDepartment
  - [ ] pandora_server/src/com/pandora/server/tests/UserAffiliationSqliteTest.java::teamAndDepartmentConsistency
- Assertion scope: 计划断言：共同锁定用户/部门/团队并串行；后进入者按当前事实处理，不产生有效成员缺少部门或领导槽错位
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

### Requirement: 已登录在职用户可读取完整有效组织架构

#### Scenario: 五种职位均可读

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserTeamApiTest.java::organizationReadAndWriteSeparation
- Assertion scope: 计划断言：按 `team:view` 放行，返回当前有效归属，不按维护范围裁剪
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 读取不授权写

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserTeamApiTest.java::organizationReadAndWriteSeparation
- Assertion scope: 计划断言：读取成功不改变维护资格，写请求仍按矩阵与组织范围返回 `FORBIDDEN`
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 未登录或离职不可读

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserTeamApiTest.java::organizationReadAndWriteSeparation
- Assertion scope: 计划断言：按共享认证边界拒绝，不返回组织架构
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 停用节点不进入有效组织

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserTeamApiTest.java::organizationReadAndWriteSeparation
- Assertion scope: 计划断言：双向读取与计数都不返回当前有效归属，只返回仍有效团队与部门
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

### Requirement: 移除成员关系按两端标识逻辑失效

#### Scenario: 移除有效关系

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserTeamRemovalSqliteTest.java::removeInvalidatesNotDeletes
- Assertion scope: 计划断言：用户团队字段清空、负责人槽释放、关系行失效保留，用户部门与其它历史保留
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 重复移除

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserTeamRemovalSqliteTest.java::removeInvalidatesNotDeletes
- Assertion scope: 计划断言：返回 `NOT_FOUND`，不幂等成功，也不影响任何其它关系
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

### Requirement: 成员新增幂等与历史失效行

#### Scenario: 移除后重新添加

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserTeamServiceTest.java::idempotentReAddAndHistory
- Assertion scope: 计划断言：新增成功并把用户团队字段设为该团队，历史行可恢复但不产生第二个有效来源
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 历史或联动失效行

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserTeamServiceTest.java::idempotentReAddAndHistory
- Assertion scope: 计划断言：读取与显式移除均按不存在处理；显式再次新增时可恢复为有效关系，权限恢复不自动恢复
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

### Requirement: 离职联动失效有效团队关系

#### Scenario: 新增先提交时离职联动失效

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserDepartureCascadeSqliteTest.java::departureKeepsTeamFieldsInvalidatesRights
- Assertion scope: 计划断言：当前归属被标记失效，用户字段与团队记录保留，负责人槽清空并触发任务修正
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 既有移除语义不变

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserDepartureCascadeSqliteTest.java::departureKeepsTeamFieldsInvalidatesRights
- Assertion scope: 计划断言：仍按本规格清空团队字段、释放槽位、失效历史行并返回 `NOT_FOUND`，不受离职内部清理影响
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

### Requirement: 团队删除或查看资格丧失时关系联动失效

#### Scenario: 团队删除联动失效

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserTeamServiceTest.java::deleteTeamClearsTeamKeepsDepartment
  - [ ] pandora_server/src/com/pandora/server/tests/RelationLifecycleSqliteTest.java::teamDeleteRelationLifecycle
- Assertion scope: 计划断言：全部成员（含离职人员）的团队字段被清空，负责人槽清空，历史关系失效保留，部门字段与任务不变
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 用户离职联动失效

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserTeamServiceTest.java::deleteTeamClearsTeamKeepsDepartment
  - [ ] pandora_server/src/com/pandora/server/tests/RelationLifecycleSqliteTest.java::teamDeleteRelationLifecycle
- Assertion scope: 计划断言：其团队字段保留但当前归属失效，不再参与成员/任务有效性判断，负责人槽释放
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 外部权限矩阵直接变更

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserTeamServiceTest.java::deleteTeamClearsTeamKeepsDepartment
  - [ ] pandora_server/src/com/pandora/server/tests/RelationLifecycleSqliteTest.java::teamDeleteRelationLifecycle
- Assertion scope: 计划断言：不因此删除或改写其团队归属；读取按当前团队查看规则与在职事实判定
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 权限恢复不自动复活

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserTeamServiceTest.java::deleteTeamClearsTeamKeepsDepartment
  - [ ] pandora_server/src/com/pandora/server/tests/RelationLifecycleSqliteTest.java::teamDeleteRelationLifecycle
- Assertion scope: 计划断言：原历史关系不自动恢复为有效归属
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 显式重新加入可恢复

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserTeamServiceTest.java::deleteTeamClearsTeamKeepsDepartment
  - [ ] pandora_server/src/com/pandora/server/tests/RelationLifecycleSqliteTest.java::teamDeleteRelationLifecycle
- Assertion scope: 计划断言：可恢复为有效归属；历史失效行按兼容规则处理
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 手动移除仍物理删除

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserTeamServiceTest.java::deleteTeamClearsTeamKeepsDepartment
  - [ ] pandora_server/src/com/pandora/server/tests/RelationLifecycleSqliteTest.java::teamDeleteRelationLifecycle
- Assertion scope: 计划断言：该关系行不被物理删除，而是置失效并保留；关系不存在或重复移除返回 `NOT_FOUND`
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 团队删除不归档部门任务

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserTeamServiceTest.java::deleteTeamClearsTeamKeepsDepartment
  - [ ] pandora_server/src/com/pandora/server/tests/RelationLifecycleSqliteTest.java::teamDeleteRelationLifecycle
- Assertion scope: 计划断言：部门任务保留原部门、状态和历史负责人；不进入归档区，不因团队成员失效而改写任务
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

### Requirement: 新增团队成员锁后校验状态层级与部门一致性

#### Scenario: 锁后职位与部门一致性为最新

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserLifecycleLockSqliteTest.java::teamAddUsesLatestFact
- Assertion scope: 计划断言：已离职返回 `NOT_FOUND`，管理员/创始人返回 `VALIDATION_FAILED`；若只是现任部门老总，则同事务释放部门槽后接纳并派生员工/团队长，不要求额外人工卸任，不留下半清理槽位
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

### Requirement: 用户团队关系业务异常按统一错误族映射

#### Scenario: 用户团队关系失败按操作条件映射

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserTeamServiceTest.java::teamRelationErrorMatrixAndDirtyState
- Assertion scope: 计划断言：返回对应稳定 code 和 HTTP 状态，并保持所列数据效果；并覆盖场景表列出的全部字段/结果组合
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 重复关联保持成功幂等

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserTeamServiceTest.java::teamRelationErrorMatrixAndDirtyState
- Assertion scope: 计划断言：返回成功且存储中仍只有一条关系，不返回 `STATE_CONFLICT`
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 关联端不存在

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserTeamServiceTest.java::teamRelationErrorMatrixAndDirtyState
- Assertion scope: 计划断言：返回 `NOT_FOUND`，不新增关系，也不改变已有关系
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 基准无权不读不存在团队

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserTeamServiceTest.java::teamRelationErrorMatrixAndDirtyState
- Assertion scope: 计划断言：先返回 `FORBIDDEN`，不读取团队或部门
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 目标依赖者遇不存在团队

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserTeamServiceTest.java::teamRelationErrorMatrixAndDirtyState
- Assertion scope: 计划断言：返回 `FORBIDDEN`，不泄露该团队是否存在
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 管理员遇不存在团队

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserTeamServiceTest.java::teamRelationErrorMatrixAndDirtyState
- Assertion scope: 计划断言：返回 `NOT_FOUND`，不新增或删除关系
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 高位成员按校验失败处理

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserTeamServiceTest.java::teamRelationErrorMatrixAndDirtyState
- Assertion scope: 计划断言：返回 `VALIDATION_FAILED(400, userId)`，不返回 `FORBIDDEN`，不写入关系；部门老总/团队长须先经合法调任释放原槽再作为普通成员
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 负责人范围拦截

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserTeamServiceTest.java::teamRelationErrorMatrixAndDirtyState
- Assertion scope: 计划断言：按资源本身关联人（负责人）事实返回 `FORBIDDEN`，不因双方部门归属相同而放行
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

### Requirement: 团队分配以用户字段单值落库

#### Scenario: 拖拽与接口同源

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserTeamServiceTest.java::singleWriteAndDirtyMigration
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationInvariantConcurrencySqliteTest.java::parallelTeamMoveAndSlotRelease
- Assertion scope: 计划断言：两条路径得到同一用户字段与历史结果，不产生重复有效归属
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 并发移动只留一个团队

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserTeamServiceTest.java::singleWriteAndDirtyMigration
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationInvariantConcurrencySqliteTest.java::parallelTeamMoveAndSlotRelease
- Assertion scope: 计划断言：按用户行锁串行，最终用户表只有一个团队与对应部门，历史行不产生两个有效记录
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 团队任命同步归属

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserTeamServiceTest.java::singleWriteAndDirtyMigration
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationInvariantConcurrencySqliteTest.java::parallelTeamMoveAndSlotRelease
- Assertion scope: 计划断言：其团队、部门与负责人槽在同一事务写入，角色变团队长，原部门/团队负责人槽释放
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 清空团队释放领导槽

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserTeamServiceTest.java::singleWriteAndDirtyMigration
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationInvariantConcurrencySqliteTest.java::parallelTeamMoveAndSlotRelease
- Assertion scope: 计划断言：团队负责人槽清空、部门字段按移动/离职规则保留或清空，角色回员工；不能留下引用已不在团队的负责人
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 历史团队脏数据阻迁移

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserTeamServiceTest.java::singleWriteAndDirtyMigration
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationInvariantConcurrencySqliteTest.java::parallelTeamMoveAndSlotRelease
- Assertion scope: 计划断言：写入异常清单并阻断收紧约束，不自动择一；普通读取不修复
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 非法输入拒绝

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserTeamServiceTest.java::singleWriteAndDirtyMigration
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationInvariantConcurrencySqliteTest.java::parallelTeamMoveAndSlotRelease
- Assertion scope: 计划断言：返回校验/引用错误，不写团队、部门、历史关系或负责人槽
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

## backend--user

### Requirement: 本人资料更新仅写三个字段

#### Scenario: 本人更新三个字段

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserControllerTest.java::selfProfileReadOnlyRoleAndAffiliation
- Assertion scope: 计划断言：只写这三个字段，其余字段（含生日、角色、部门、团队与负责人槽）保持原值
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 本人资料提交不改变身份或职位

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserControllerTest.java::selfProfileReadOnlyRoleAndAffiliation
- Assertion scope: 计划断言：整单返回 HTTP 400 与 `VALIDATION_FAILED`，三个可写字段也不写入；不得忽略后继续保存
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 管理员本人资料入口同样受限

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserControllerTest.java::selfProfileReadOnlyRoleAndAffiliation
- Assertion scope: 计划断言：同样整单拒绝；改身份字段只能走管理端允许的姓名/身份证字段，角色与归属只能走组织任命/移动
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

### Requirement: 人员新增与离职仅限管理员

#### Scenario: 管理员新增或办理离职

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::adminLifecycleAndTopLevelProtection
  - [ ] pandora_server/src/com/pandora/server/tests/UserIdCardMysqlTest.java::duplicateIdCardMessages
- Assertion scope: 计划断言：系统建立默认员工或执行离职（`DISABLED`），记录、归属字段、关联与通知历史保留，受影响任务进入修正
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 非管理员新增或办理离职

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::adminLifecycleAndTopLevelProtection
  - [ ] pandora_server/src/com/pandora/server/tests/UserIdCardMysqlTest.java::duplicateIdCardMessages
- Assertion scope: 计划断言：系统拦截该操作
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 删除即离职且无 DELETE

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::adminLifecycleAndTopLevelProtection
  - [ ] pandora_server/src/com/pandora/server/tests/UserIdCardMysqlTest.java::duplicateIdCardMessages
- Assertion scope: 计划断言：后端不存在人员物理删除端点；顶层离职被拒绝并保持原状态
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 创建重复身份证按在岗离职提示

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::adminLifecycleAndTopLevelProtection
  - [ ] pandora_server/src/com/pandora/server/tests/UserIdCardMysqlTest.java::duplicateIdCardMessages
- Assertion scope: 计划断言：在岗返回“已有此人（仍然在岗）”，离职返回“请为其办理复职（已离职）”并给出复职入口；不创建重复用户，不覆盖原资料
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

### Requirement: 完整的人员生命周期

#### Scenario: 覆盖完整生命周期

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::rehireClearsPool
- Assertion scope: 计划断言：覆盖录入、变更、离职与复职，不只是一个添加按钮
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 离职不删除记录

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::rehireClearsPool
- Assertion scope: 计划断言：其记录被标记为 `DISABLED` 并保留，部门/团队字段保留但不再参与权限判断
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

### Requirement: 离职在同一事务置状态并清理组织引用

#### Scenario: 离职一次清理全部引用

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserDepartureCascadeSqliteTest.java::departureAtomicCorrection
- Assertion scope: 计划断言：其状态为 `DISABLED`、负责人槽全部为空、会话撤销；任务关联与通知历史保留，用户归属字段保留，受影响任务按当前事实顺延
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 中途失败整体回滚

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserDepartureCascadeSqliteTest.java::departureAtomicCorrection
- Assertion scope: 计划断言：事务回滚，用户仍为办理前状态，负责人引用、归属字段、任务与通知全部保持办理前值
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

### Requirement: 离职按关系类型清理部门与团队引用

#### Scenario: 只失效有效团队关系

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserDepartureCascadeSqliteTest.java::departureKeepsFieldsInvalidatesRights
- Assertion scope: 计划断言：只清空负责人槽并令其归属失效读取，历史关系行与用户归属字段保留；任务负责人不以其离职状态继续有效
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

### Requirement: 离职无需改派且可重复清理

#### Scenario: 无需人工改派

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserDepartureCascadeSqliteTest.java::departureNoReassignAndIdempotent
- Assertion scope: 计划断言：离职直接成功并清空该负责人槽，不要求先改派；受影响任务按部门负责人/创始人顺序顺延
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 重复离职幂等清理遗留引用

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserDepartureCascadeSqliteTest.java::departureNoReassignAndIdempotent
- Assertion scope: 计划断言：再次清理成功且不报冲突；已失效归属不被复活，不产生重复有效关系或重复审核轮次
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

### Requirement: 用户读写采用用户资源权限

#### Scenario: 非管理员修改他人资料

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::profileWriteDoesNotChangeAffiliation
- Assertion scope: 计划断言：按用户增改的“自己”准则拦截，目标用户资料保持不变
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 查看他人资料

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::profileWriteDoesNotChangeAffiliation
- Assertion scope: 计划断言：按用户查看的“完全放行”准则放行
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 个人信息变更不覆盖归属

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::profileWriteDoesNotChangeAffiliation
- Assertion scope: 计划断言：已有部门、团队归属、角色、负责人槽与任务负责人保持不变
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

### Requirement: 角色只能经组织任命变化

#### Scenario: 非管理员持有普通编辑权也不能改职位

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserAffiliationSqliteTest.java::profileRoleFieldsRejected
- Assertion scope: 计划断言：该变更被拒绝，角色保持原值，不因普通资料编辑权限放行
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 职位不变的普通资料保存不受影响

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserAffiliationSqliteTest.java::profileRoleFieldsRejected
- Assertion scope: 计划断言：仍按普通资料编辑权限处理，不按角色变更要求管理员资格
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 管理员改职位仍受既有校验

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserAffiliationSqliteTest.java::profileRoleFieldsRejected
- Assertion scope: 计划断言：请求被拒绝；角色只能经合法组织任命产生，管理员也不能用资料编辑绕过
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 职位变更失败不留下半写

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserAffiliationSqliteTest.java::profileRoleFieldsRejected
- Assertion scope: 计划断言：本次事务整体回滚，角色、其它资料、组织关系与任务负责人保持提交前事实
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

### Requirement: 负责人由任命派生且槽位唯一

#### Scenario: 部门负责人改团队长被拒

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserAffiliationSqliteTest.java::singleLeaderSlotAndLegalTransfer
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationInvariantConcurrencySqliteTest.java::transferReleasesOldSlot
- Assertion scope: 计划断言：资料变更被拒绝，角色与部门负责人关系保持不变；通过组织调任先释放部门槽后可成为团队长
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 团队负责人改员工被拒

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserAffiliationSqliteTest.java::singleLeaderSlotAndLegalTransfer
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationInvariantConcurrencySqliteTest.java::transferReleasesOldSlot
- Assertion scope: 计划断言：拒绝资料变更，不自动移除其团队负责人身份；离任须走槽位清空/调任
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 负责人精确职位允许

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserAffiliationSqliteTest.java::singleLeaderSlotAndLegalTransfer
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationInvariantConcurrencySqliteTest.java::transferReleasesOldSlot
- Assertion scope: 计划断言：角色随任命变为部门老总或团队长，对应负责人关系成立，旧槽释放
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 负责人可空且可负责多个组织

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserAffiliationSqliteTest.java::singleLeaderSlotAndLegalTransfer
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationInvariantConcurrencySqliteTest.java::transferReleasesOldSlot
- Assertion scope: 计划断言：空负责人允许；同一时刻至多保留一个负责人槽，新任命释放旧槽，不保留多组织负责
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 部门老总合法调任团队长

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserAffiliationSqliteTest.java::singleLeaderSlotAndLegalTransfer
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationInvariantConcurrencySqliteTest.java::transferReleasesOldSlot
- Assertion scope: 计划断言：部门负责人槽释放、团队与部门归属重写、角色变团队长，任命成功而非以“已有槽/部门不同”拒绝
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

### Requirement: 组织任命不得产生多重归属或超限

#### Scenario: 团队成员晋升部门老总被拒

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserAffiliationSqliteTest.java::noMultipleAffiliationOrSlots
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationInvariantConcurrencySqliteTest.java::appointmentMoveLeaveRehireConcurrency
- Assertion scope: 计划断言：资料改角色被拒绝；若走合法部门任命，则先清团队槽与团队归属，再写部门负责人并成功
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 团队负责人晋升部门老总被拒

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserAffiliationSqliteTest.java::noMultipleAffiliationOrSlots
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationInvariantConcurrencySqliteTest.java::appointmentMoveLeaveRehireConcurrency
- Assertion scope: 计划断言：直接资料变更被拒绝；通过组织任命时同一事务清空团队负责人槽与团队归属，再写部门负责人，旧槽不得保留
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 普通部门成员晋升部门老总允许

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserAffiliationSqliteTest.java::noMultipleAffiliationOrSlots
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationInvariantConcurrencySqliteTest.java::appointmentMoveLeaveRehireConcurrency
- Assertion scope: 计划断言：任命成功，角色变为部门老总，原部门归属被新部门槽替换
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 部门成员晋升管理员被拒

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserAffiliationSqliteTest.java::noMultipleAffiliationOrSlots
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationInvariantConcurrencySqliteTest.java::appointmentMoveLeaveRehireConcurrency
- Assertion scope: 计划断言：拒绝资料变更；管理员、创始人角色不可经组织任命或资料编辑产生
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 无组织归属的职位变更允许

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserAffiliationSqliteTest.java::noMultipleAffiliationOrSlots
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationInvariantConcurrencySqliteTest.java::appointmentMoveLeaveRehireConcurrency
- Assertion scope: 计划断言：按任命写入新槽与角色，不因缺少归属额外拒绝
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 相同职位不触发兼容性检查

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserAffiliationSqliteTest.java::noMultipleAffiliationOrSlots
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationInvariantConcurrencySqliteTest.java::appointmentMoveLeaveRehireConcurrency
- Assertion scope: 计划断言：即使存在历史遗留不兼容关系，也不因本要求阻断资料保存，且不改写任何组织关系
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 拒绝不自动清理关系

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserAffiliationSqliteTest.java::noMultipleAffiliationOrSlots
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationInvariantConcurrencySqliteTest.java::appointmentMoveLeaveRehireConcurrency
- Assertion scope: 计划断言：原角色、其它用户资料、部门/团队/负责人关系与任务负责人仍在，未被自动删除或静默降级
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 失效关系不参与判定

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserAffiliationSqliteTest.java::noMultipleAffiliationOrSlots
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationInvariantConcurrencySqliteTest.java::appointmentMoveLeaveRehireConcurrency
- Assertion scope: 计划断言：该关系不作为拒绝依据，也不被自动恢复或改写
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

### Requirement: 用户详情返回有效部门与团队归属

#### Scenario: 返回真实有效归属

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::detailSingleDepartmentTeam
- Assertion scope: 计划断言：`department` 与 `team` 返回对应记录的真实标识与名称，团队条目含所属部门标识
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 不存在归属返回空数组

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::detailSingleDepartmentTeam
- Assertion scope: 计划断言：请求成功，两个归属均为 null，而不是多个空数组或失败
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 失效关系与失效组织不返回

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::detailSingleDepartmentTeam
- Assertion scope: 计划断言：该归属不出现在有效详情中，也不以其它名称补造
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 用户不存在先返回 404

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::detailSingleDepartmentTeam
- Assertion scope: 计划断言：返回 `NOT_FOUND`，不读取或返回任何归属
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 无查看权限先返回 403

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::detailSingleDepartmentTeam
- Assertion scope: 计划断言：返回 `FORBIDDEN`，不读取或返回任何归属
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 资料编辑请求不能改归属

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::detailSingleDepartmentTeam
- Assertion scope: 计划断言：该字段不被资料编辑采用，归属、角色与负责人保持不变
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 列表摘要不携带归属明细

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::detailSingleDepartmentTeam
- Assertion scope: 计划断言：摘要仍只有既有识别字段，不返回部门/团队对象
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 负责人关系不自动计为成员归属

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::detailSingleDepartmentTeam
- Assertion scope: 计划断言：详情不把负责人槽当普通成员归属；合法负责人槽应同时满足所属部门/团队不变量
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

### Requirement: 身份证号邮箱与生日的校验口径

#### Scenario: 身份证末位小写 x

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserIdCardMysqlTest.java::duplicateIdCardMessages
  - [ ] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::updateIdCardExcludesSelf
- Assertion scope: 计划断言：按大写 `X` 保存
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 身份证长度或字符非法

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserIdCardMysqlTest.java::duplicateIdCardMessages
  - [ ] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::updateIdCardExcludesSelf
- Assertion scope: 计划断言：返回 `VALIDATION_FAILED(idCard)`，不创建或变更记录
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 邮箱形状非法

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserIdCardMysqlTest.java::duplicateIdCardMessages
  - [ ] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::updateIdCardExcludesSelf
- Assertion scope: 计划断言：返回 `VALIDATION_FAILED(email)`
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 生日越界

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserIdCardMysqlTest.java::duplicateIdCardMessages
  - [ ] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::updateIdCardExcludesSelf
- Assertion scope: 计划断言：返回 `VALIDATION_FAILED(idCard)`；独立 birthday 字段按未知字段拒绝
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 容器为 UTC 时的业务当天

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserIdCardMysqlTest.java::duplicateIdCardMessages
  - [ ] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::updateIdCardExcludesSelf
- Assertion scope: 计划断言：按业务当天接受，不因 UTC 仍是前一日而拒绝
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 身份证号已被占用

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserIdCardMysqlTest.java::duplicateIdCardMessages
  - [ ] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::updateIdCardExcludesSelf
- Assertion scope: 计划断言：创建时在岗返回“已有此人（仍然在岗）”、离职返回“请为其办理复职（已离职）”；更新冲突返回 `STATE_CONFLICT`；均不创建重复用户、不静默覆盖既有记录
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 更新本人原身份证号允许

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserIdCardMysqlTest.java::duplicateIdCardMessages
  - [ ] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::updateIdCardExcludesSelf
- Assertion scope: 计划断言：不按重复拒绝，允许保存其它资料；查重排除当前用户，不把自己的原值判为他人占用
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 多人未登记身份证号

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserIdCardMysqlTest.java::duplicateIdCardMessages
  - [ ] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::updateIdCardExcludesSelf
- Assertion scope: 计划断言：唯一约束不生效，不因空值互相冲突
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

### Requirement: 组织任命锁后按最新状态与槽位校验

#### Scenario: 离职持锁时任命等待

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserLifecycleLockSqliteTest.java::appointmentUsesLatestState
- Assertion scope: 计划断言：任命等待同一用户锁；离职提交后按已离职用户拒绝，不写入负责人；组织/任务修正不半写
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

### Requirement: 用户记录职位联系信息与个人信息

#### Scenario: 用户的字段

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::userFieldsSingleAffiliation
  - [ ] pandora_server/src/com/pandora/server/tests/UserControllerTest.java::detailFieldsAndSingleAffiliation
- Assertion scope: 计划断言：返回姓名、身份证号、邮箱、生日、角色、单值部门/团队归属、电话号码、MBTI 与在岗状态，不含年龄字段
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 归属通过关系表表达

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::userFieldsSingleAffiliation
  - [ ] pandora_server/src/com/pandora/server/tests/UserControllerTest.java::detailFieldsAndSingleAffiliation
- Assertion scope: 计划断言：归属以用户表当前单值字段为权威，历史关系行只作兼容读与审计，不返回多个有效归属
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 未登记身份信息

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::userFieldsSingleAffiliation
  - [ ] pandora_server/src/com/pandora/server/tests/UserControllerTest.java::detailFieldsAndSingleAffiliation
- Assertion scope: 计划断言：详情中对应字段为空，而不是空串或占位值；画像上下文中的年龄显示「未填写」
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

### Requirement: 生命周期写入口在事务内锁定用户行

#### Scenario: 同一用户两个生命周期写串行

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserLifecycleLockSqliteTest.java::lifecycleLockInTransaction
- Assertion scope: 计划断言：后进入者在用户行锁上等待，取得锁后看到先提交事务的状态与槽位，不基于旧快照覆盖
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 锁必须在已有事务内

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserLifecycleLockSqliteTest.java::lifecycleLockInTransaction
- Assertion scope: 计划断言：取锁失败，不退化为进程内锁或静默空操作
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

### Requirement: 用户锁后使用数据库当前事实

#### Scenario: 锁后使用当前职位与状态

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserLifecycleLockSqliteTest.java::currentFactAfterUserLock
- Assertion scope: 计划断言：取得锁后按已提交的状态、部门/团队归属与负责人槽判定，不把锁前读到的旧值当作当前事实
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

### Requirement: 组织写锁序为用户、部门、团队

#### Scenario: 职位变更与任命串行

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationInvariantConcurrencySqliteTest.java::lockOrderUserDeptTeamTask
  - [ ] pandora_server/src/com/pandora/server/tests/UserLifecycleLockSqliteTest.java::appointmentAndTaskCorrectionSerialize
- Assertion scope: 计划断言：按用户→部门→团队→任务锁序串行，后进入者按已提交的槽位、归属与状态判定；不能留下多个负责人槽或组织/任务半写
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

### Requirement: 共享锁不改变授权与团队长边界

#### Scenario: 团队长边界不变

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserAffiliationSqliteTest.java::legalTransferSingleSlotAndNoPreexistingRole
  - [ ] pandora_server/src/com/pandora/server/tests/UserLifecycleLockSqliteTest.java::permissionsUnchangedByLock
- Assertion scope: 计划断言：仍按 `backend--team` 返回 `FORBIDDEN`，共享用户锁不扩大其权限
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

### Requirement: 职位集合与分层

#### Scenario: 职位取值

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/PositionTest.java::fixedRoleSetAndHierarchyLabels
  - [ ] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::roleLabelsDoNotCreateOrgPath
- Assertion scope: 计划断言：其角色为管理员、创始人、部门老总、团队长、员工其中之一
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 层级比较

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/PositionTest.java::fixedRoleSetAndHierarchyLabels
  - [ ] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::roleLabelsDoNotCreateOrgPath
- Assertion scope: 计划断言：管理员与创始人同级；其余上下级只按组织树路径判定，不用职位数值额外放行
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 管理员与创始人仍是两个取值

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/PositionTest.java::fixedRoleSetAndHierarchyLabels
  - [ ] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::roleLabelsDoNotCreateOrgPath
- Assertion scope: 计划断言：管理员与创始人是两个独立取值，不合并
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

### Requirement: 用户业务失败映射到稳定错误码

#### Scenario: 用户失败按操作条件映射

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserControllerTest.java::userErrorMatrix
  - [ ] pandora_server/src/com/pandora/server/tests/UserIdCardMysqlTest.java::duplicateIdCardMessages
- Assertion scope: 计划断言：返回对应稳定 code 和 HTTP 状态，并保持所列数据效果；并覆盖场景表列出的全部字段/结果组合
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 重置失败不交付新密码

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserControllerTest.java::userErrorMatrix
  - [ ] pandora_server/src/com/pandora/server/tests/UserIdCardMysqlTest.java::duplicateIdCardMessages
- Assertion scope: 计划断言：返回统一失败，原密码仍有效，不交付尚未生效的新密码
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 无权限与不存在分别处理

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserControllerTest.java::userErrorMatrix
  - [ ] pandora_server/src/com/pandora/server/tests/UserIdCardMysqlTest.java::duplicateIdCardMessages
- Assertion scope: 计划断言：分别返回 `FORBIDDEN` 与 `NOT_FOUND`，文案不返回目标资料或内部查询细节
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

### Requirement: 复职清空归属池

#### Scenario: 复职回到员工池

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::rehireClearsPoolAndDoesNotRestoreTaskOwner
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationInvariantConcurrencySqliteTest.java::rehireAppointmentConcurrency
- Assertion scope: 计划断言：用户状态恢复 `ENABLED`，部门/团队为空、无负责人槽、角色为员工，可由组织树重新分配
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 复职不恢复旧授权

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::rehireClearsPoolAndDoesNotRestoreTaskOwner
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationInvariantConcurrencySqliteTest.java::rehireAppointmentConcurrency
- Assertion scope: 计划断言：旧归属不自动生效，负责人槽不恢复，旧任务不把负责人改回复职人员；任务继续按顺延后的当前事实判断
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 重复复职幂等

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::rehireClearsPoolAndDoesNotRestoreTaskOwner
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationInvariantConcurrencySqliteTest.java::rehireAppointmentConcurrency
- Assertion scope: 计划断言：返回成功或明确的当前状态结果，不重复清空、不创建新用户、不改写历史
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 复职与任命或移动并发

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::rehireClearsPoolAndDoesNotRestoreTaskOwner
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationInvariantConcurrencySqliteTest.java::rehireAppointmentConcurrency
- Assertion scope: 计划断言：按用户行锁串行；后进入者看到已复职、清空归属或最新任命事实，最终状态满足单值/槽位不变量，不把旧任务负责人或旧组织恢复
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

### Requirement: 顶层用户只读且不可任职

#### Scenario: 顶层不能被纳入组织

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::rootReadOnlyNoDepartureNoOrg
- Assertion scope: 计划断言：操作被拒绝，顶层节点只保留只读展示，不写入归属或槽位
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 顶层不可离职

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::rootReadOnlyNoDepartureNoOrg
- Assertion scope: 计划断言：返回 `VALIDATION_FAILED`，账号状态与角色保持不变
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 只读区不授予额外权限

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::rootReadOnlyNoDepartureNoOrg
- Assertion scope: 计划断言：不提供角色/权限编辑或组织任命入口；任务维护与审核仍按当前负责人/当前审核人规则判定
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

### Requirement: 组织事实写入统一触发修正

#### Scenario: 人员移动触发任务修正

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationBusinessIntegrationTest.java::organizationFactCorrectionTransaction
  - [ ] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::moveLeaveRehireDeleteCorrection
- Assertion scope: 计划断言：旧领导槽与不匹配归属被释放，受影响任务的负责人有效性、审核人与通知关系按当前事实重算
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 负责人任免触发任务修正

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationBusinessIntegrationTest.java::organizationFactCorrectionTransaction
  - [ ] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::moveLeaveRehireDeleteCorrection
- Assertion scope: 计划断言：任务先检查负责人顺延，再重算当前审核人与收件资格；不改变任务状态或轮次
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 离职复职触发任务修正

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationBusinessIntegrationTest.java::organizationFactCorrectionTransaction
  - [ ] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::moveLeaveRehireDeleteCorrection
- Assertion scope: 计划断言：离职立即触发负责人顺延和通知刷新，复职不恢复旧任务负责人但触发当前事实重算；重复执行幂等
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 组织删除触发任务修正

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationBusinessIntegrationTest.java::organizationFactCorrectionTransaction
  - [ ] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::moveLeaveRehireDeleteCorrection
- Assertion scope: 计划断言：团队删除按普通组织变化重算且保留部门任务；部门归档跳过普通顺延、补管理员关联并冻结只读
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 修正失败整体回滚

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationBusinessIntegrationTest.java::organizationFactCorrectionTransaction
  - [ ] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::moveLeaveRehireDeleteCorrection
- Assertion scope: 计划断言：组织事实、用户归属、任务与通知整体回滚，不留下半写或旧审核人继续处理
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 读取不修复脏数据

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationBusinessIntegrationTest.java::organizationFactCorrectionTransaction
  - [ ] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::moveLeaveRehireDeleteCorrection
- Assertion scope: 计划断言：只报告/安全拒绝，不自动改字段、槽位、任务或通知；修复只走显式迁移或组织事实修正
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

## frontend--admin-shell

### Requirement: 管理端导航提供目标管理入口

#### Scenario: 目标管理入口可达

- Test/check:
  - [ ] pandora_actions/test/admin/shell/admin_nav_test.dart::归档任务只读不恢复任务导航
- Assertion scope: 计划断言：存在可进入目标管理页的入口，目标管理页仍可打开
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 不保留任务管理导航

- Test/check:
  - [ ] pandora_actions/test/admin/shell/admin_nav_test.dart::归档任务只读不恢复任务导航
- Assertion scope: 计划断言：不存在「任务管理」条目、普通 `/tasks` 路径或继续暗示任务管理的分组文案，也不保留置灰占位项；组织归档树的任务只读查阅不生成导航项
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 不扩大操作权限

- Test/check:
  - [ ] pandora_actions/test/admin/shell/admin_nav_test.dart::归档任务只读不恢复任务导航
- Assertion scope: 计划断言：页面内各项操作仍按 `backend--goal` 与职位权限矩阵判定，不因入口可达而放行
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

### Requirement: 管理端不提供任务管理入口、路由或页面

#### Scenario: 导航与页面不再提供任务管理

- Test/check:
  - [ ] pandora_actions/test/admin/shell/admin_routes_test.dart::归档任务只读例外与普通tasks路由隔离
  - [ ] pandora_actions/test/admin/shell/admin_nav_test.dart::归档任务只读不恢复任务导航
- Assertion scope: 计划断言：没有普通任务管理入口、普通任务页面或 `/tasks` 工作区路由；管理员仅可经组织归档树打开只读任务，普通任务列表、表单与写详情仍不可从 Web 打开
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 直接访问任务管理地址

- Test/check:
  - [ ] pandora_actions/test/admin/shell/admin_routes_test.dart::归档任务只读例外与普通tasks路由隔离
  - [ ] pandora_actions/test/admin/shell/admin_nav_test.dart::归档任务只读不恢复任务导航
- Assertion scope: 计划断言：显示工作区内的页面不存在状态，不显示任务内容，也不跳回首页冒充成功
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 手机端任务能力保留

- Test/check:
  - [ ] pandora_actions/test/admin/shell/admin_routes_test.dart::归档任务只读例外与普通tasks路由隔离
  - [ ] pandora_actions/test/admin/shell/admin_nav_test.dart::归档任务只读不恢复任务导航
- Assertion scope: 计划断言：这些能力及其权限判定继续存在，不因 Web 任务管理移除而改变
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 管理员归档树只读查阅任务

- Test/check:
  - [ ] pandora_actions/test/admin/shell/admin_routes_test.dart::归档任务只读例外与普通tasks路由隔离
  - [ ] pandora_actions/test/admin/shell/admin_nav_test.dart::归档任务只读不恢复任务导航
- Assertion scope: 计划断言：只读显示任务及其历史，不出现编辑、审核、验收、删除、关联、标签或负责人转交入口；该入口不是普通任务管理页面
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 非管理员不获得归档例外

- Test/check:
  - [ ] pandora_actions/test/admin/shell/admin_routes_test.dart::归档任务只读例外与普通tasks路由隔离
  - [ ] pandora_actions/test/admin/shell/admin_nav_test.dart::归档任务只读不恢复任务导航
- Assertion scope: 计划断言：返回无权/归档只读说明，不显示任务正文或普通任务页面；归档任务例外仅适用于管理员
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

## frontend--admin-organization

### Requirement: 组织架构以树形结构呈现

#### Scenario: 部门下展示团队

- Test/check:
  - [ ] pandora_actions/test/admin/organization/admin_organization_page_test.dart::负责人槽成员栈用户池拖拽
- Assertion scope: 计划断言：团队位于其所属部门节点下，部门与团队分别展示负责人槽、普通成员栈与真实当前成员；候选池与顶层只读区可见
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

### Requirement: 组织维护按横向组织范围限制

#### Scenario: 前端不能绕过后端资格

- Test/check:
  - [ ] pandora_actions/test/admin/organization/organization_controller_test.dart::组织事实与负责人调任
- Assertion scope: 计划断言：后端仍按相同范围与矩阵拒绝，不以拖拽可用性或按钮可见性作为唯一权限控制
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 部门老总维护本部门团队及负责人

- Test/check:
  - [ ] pandora_actions/test/admin/organization/organization_controller_test.dart::组织事实与负责人调任
- Assertion scope: 计划断言：在职位权限和源/目标范围允许时提供并执行操作，其他部门不提供
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 部门老总维护本部门普通成员

- Test/check:
  - [ ] pandora_actions/test/admin/organization/organization_controller_test.dart::组织事实与负责人调任
- Assertion scope: 计划断言：在职位权限允许时写入该用户部门归属，不匹配团队与领导槽同事务释放
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 部门老总维护本部门团队成员

- Test/check:
  - [ ] pandora_actions/test/admin/organization/organization_controller_test.dart::组织事实与负责人调任
- Assertion scope: 计划断言：在职位权限允许时写入团队与部门归属，不因团队另有负责人而被额外拒绝
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 部门老总越出本部门被拒绝

- Test/check:
  - [ ] pandora_actions/test/admin/organization/organization_controller_test.dart::组织事实与负责人调任
- Assertion scope: 计划断言：不提供对应入口，操作不能成功
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 团队长维护本团队成员

- Test/check:
  - [ ] pandora_actions/test/admin/organization/organization_controller_test.dart::组织事实与负责人调任
- Assertion scope: 计划断言：可把用户拖入或移出团队成员栈，不能创建团队、任命团队负责人或改变团队所属部门
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 团队长修改本人负责团队名称

- Test/check:
  - [ ] pandora_actions/test/admin/organization/organization_controller_test.dart::组织事实与负责人调任
- Assertion scope: 计划断言：提供独立名称修改入口并保存名称，不能同时创建团队、任命负责人或改变所属部门
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 团队长不能修改其他团队名称

- Test/check:
  - [ ] pandora_actions/test/admin/organization/organization_controller_test.dart::组织事实与负责人调任
- Assertion scope: 计划断言：不提供入口，操作不能成功
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 查看范围大于维护范围

- Test/check:
  - [ ] pandora_actions/test/admin/organization/organization_controller_test.dart::组织事实与负责人调任
- Assertion scope: 计划断言：组织树仍按查看权限呈现这些节点，只限制拖拽与编辑动作，不因任命区仅服务本部门而隐藏其他可见节点
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

### Requirement: 负责人字段可暂不指定

#### Scenario: 创建或修改组织时留空负责人

- Test/check:
  - [ ] pandora_actions/test/admin/organization/organization_policy_test.dart::负责人槽与合法调任
- Assertion scope: 计划断言：保存成功，负责人显示未任命，不因此赋予任何权限或改变角色
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 指定负责人仍严格校验

- Test/check:
  - [ ] pandora_actions/test/admin/organization/organization_policy_test.dart::负责人槽与合法调任
- Assertion scope: 计划断言：拒绝保存或给出对应字段失败，不写入组织或关系；合法现任负责人可经调任释放原槽后成功
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

### Requirement: 负责人任命与成员维护遵循部门归属一致性

#### Scenario: 负责人或成员缺少部门归属

- Test/check:
  - [ ] pandora_actions/test/admin/organization/organization_policy_test.dart::负责人槽与合法调任
- Assertion scope: 计划断言：系统在同一事务把部门设为团队所属部门并更新团队、释放旧槽，不显示“缺少部门”阻断合法操作
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

### Requirement: 组织成员与负责人遵循合法层级

#### Scenario: 部门成员候选只含合法层级

- Test/check:
  - [ ] pandora_actions/test/admin/organization/org_position_admission_test.dart::负责人候选与合法调任
- Assertion scope: 计划断言：管理员、创始人与未知层级不出现，部门老总、团队长与员工按条件展示
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 部门负责人候选只含部门老总

- Test/check:
  - [ ] pandora_actions/test/admin/organization/org_position_admission_test.dart::负责人候选与合法调任
- Assertion scope: 计划断言：合法在职普通人与现任其他负责人可出现并可经任命派生部门老总、释放原槽；管理员、创始人、已离职、未知层级不出现
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 团队成员候选只含合法层级

- Test/check:
  - [ ] pandora_actions/test/admin/organization/org_position_admission_test.dart::负责人候选与合法调任
- Assertion scope: 计划断言：管理员、创始人、已离职与未知层级不出现；现任部门老总可在具备源/目标授权时出现，提示卸任部门槽并派生员工；团队长与员工按条件展示，普通成员槽不保留领导角色
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 团队负责人候选只含团队长

- Test/check:
  - [ ] pandora_actions/test/admin/organization/org_position_admission_test.dart::负责人候选与合法调任
- Assertion scope: 计划断言：合法在职员工、团队长及现任部门老总可出现并可经调任释放原槽后派生团队长；管理员、创始人、已离职、未知层级不出现
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 部门老总兼任团队负责人不构成例外

- Test/check:
  - [ ] pandora_actions/test/admin/organization/org_position_admission_test.dart::负责人候选与合法调任
- Assertion scope: 计划断言：页面提示将释放其部门负责人槽并经调任转为团队长；不得同时保留两个负责人槽，也不作为 400 拒绝
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 管理员不能绕过层级

- Test/check:
  - [ ] pandora_actions/test/admin/organization/org_position_admission_test.dart::负责人候选与合法调任
- Assertion scope: 计划断言：不提供该拖拽目标，提交也不能成功；合法在职普通人或现任负责人可以拖入/调任并派生角色
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

### Requirement: 组织页维护部门成员关系

#### Scenario: 管理员补全部门与团队闭环

- Test/check:
  - [ ] pandora_actions/test/admin/organization/admin_organization_page_test.dart::负责人槽成员栈用户池拖拽
  - [ ] pandora_actions/test/admin/organization/organization_controller_test.dart::组织事实与负责人调任
- Assertion scope: 计划断言：用户先有部门、后有团队，团队部门与用户部门一致，页面人数与领导槽刷新
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 管理员移除部门成员

- Test/check:
  - [ ] pandora_actions/test/admin/organization/admin_organization_page_test.dart::负责人槽成员栈用户池拖拽
  - [ ] pandora_actions/test/admin/organization/organization_controller_test.dart::组织事实与负责人调任
- Assertion scope: 计划断言：该用户部门与团队归属清空、领导槽释放，其它组织与用户资料不变
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 部门老总维护本部门普通成员

- Test/check:
  - [ ] pandora_actions/test/admin/organization/admin_organization_page_test.dart::负责人槽成员栈用户池拖拽
  - [ ] pandora_actions/test/admin/organization/organization_controller_test.dart::组织事实与负责人调任
- Assertion scope: 计划断言：在职位权限允许时提供对应入口并完成维护，不因目标是普通成员而额外拒绝
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 部门老总不能维护其他部门

- Test/check:
  - [ ] pandora_actions/test/admin/organization/admin_organization_page_test.dart::负责人槽成员栈用户池拖拽
  - [ ] pandora_actions/test/admin/organization/organization_controller_test.dart::组织事实与负责人调任
- Assertion scope: 计划断言：不提供对应拖拽目标，操作不能成功
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 团队长不出现部门关系写入口

- Test/check:
  - [ ] pandora_actions/test/admin/organization/admin_organization_page_test.dart::负责人槽成员栈用户池拖拽
  - [ ] pandora_actions/test/admin/organization/organization_controller_test.dart::组织事实与负责人调任
- Assertion scope: 计划断言：不提供部门拖拽或移除入口，仅保留本人负责团队的成员维护入口
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

### Requirement: 成员候选按身份与真实关系筛选

#### Scenario: 按身份选择团队成员

- Test/check:
  - [ ] pandora_actions/test/admin/organization/org_position_admission_test.dart::负责人候选与合法调任
- Assertion scope: 计划断言：列表只显示符合当前筛选、合法层级且满足部门与负责范围的人员；未知层级与不合法人员不出现
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 搜索与筛选仍先排除不合格职位

- Test/check:
  - [ ] pandora_actions/test/admin/organization/org_position_admission_test.dart::负责人候选与合法调任
- Assertion scope: 计划断言：结果仍不包含目标组织层级不允许的人员，管理员和创始人不出现在可拖入候选
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 管理员也不能扩大候选

- Test/check:
  - [ ] pandora_actions/test/admin/organization/org_position_admission_test.dart::负责人候选与合法调任
- Assertion scope: 计划断言：管理员与创始人同样不出现；现任其他负责人若层级可调任则显示并明确释放原槽
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

### Requirement: 部门成员关系移除遵循团队一致性

#### Scenario: 移除仍负责团队的用户部门关系

- Test/check:
  - [ ] pandora_actions/test/admin/organization/admin_organization_page_test.dart::负责人槽成员栈用户池拖拽
  - [ ] pandora_actions/test/admin/organization/organization_controller_test.dart::组织事实与负责人调任
- Assertion scope: 计划断言：系统清空其团队负责人槽与团队归属，写入新部门；页面展示成功、新归属与空领导槽
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 移除仍加入团队的用户部门关系

- Test/check:
  - [ ] pandora_actions/test/admin/organization/admin_organization_page_test.dart::负责人槽成员栈用户池拖拽
  - [ ] pandora_actions/test/admin/organization/organization_controller_test.dart::组织事实与负责人调任
- Assertion scope: 计划断言：系统同时清空团队归属并保留新部门，不显示为失败
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

### Requirement: 团队成员候选来自真实部门成员

#### Scenario: 只显示部门内合法候选人

- Test/check:
  - [ ] pandora_actions/test/admin/organization/org_position_admission_test.dart::负责人候选与合法调任
- Assertion scope: 计划断言：候选为目标合法且可维护人员，排除管理员、创始人、已离职与未知层级；现任部门老总仅在源/目标授权时显示并提示卸任派生员工；已在其他团队者标记为将替换原团队
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 缺少部门归属的指引

- Test/check:
  - [ ] pandora_actions/test/admin/organization/org_position_admission_test.dart::负责人候选与合法调任
- Assertion scope: 计划断言：系统在同一事务设置团队所属部门，页面不显示“先补部门”阻断；若层级不合法则拒绝并说明
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

### Requirement: 组织操作按职位权限共同判定

#### Scenario: 修改名称不改变负责人

- Test/check:
  - [ ] pandora_actions/test/admin/organization/organization_policy_test.dart::组织范围与职位权限共同判定
  - [ ] pandora_actions/test/admin/organization/organization_controller_test.dart::负责人合法调任释放原槽
- Assertion scope: 计划断言：团队负责人与所属部门保持不变，且不因此取得任命负责人或创建团队的资格
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 部门老总修改本人负责部门

- Test/check:
  - [ ] pandora_actions/test/admin/organization/organization_policy_test.dart::组织范围与职位权限共同判定
  - [ ] pandora_actions/test/admin/organization/organization_controller_test.dart::负责人合法调任释放原槽
- Assertion scope: 计划断言：在职位权限允许时提供并执行该修改，负责人任命按槽位与层级规则；其他部门不提供
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 部门老总不能创建或删除部门

- Test/check:
  - [ ] pandora_actions/test/admin/organization/organization_policy_test.dart::组织范围与职位权限共同判定
  - [ ] pandora_actions/test/admin/organization/organization_controller_test.dart::负责人合法调任释放原槽
- Assertion scope: 计划断言：不提供创建或物理删除入口；逻辑删除即归档仅由符合资格的管理员/创始人执行
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 组织范围与职位权限共同判定

- Test/check:
  - [ ] pandora_actions/test/admin/organization/organization_policy_test.dart::组织范围与职位权限共同判定
  - [ ] pandora_actions/test/admin/organization/organization_controller_test.dart::负责人合法调任释放原槽
- Assertion scope: 计划断言：该操作不可用，两项条件必须同时满足
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 组织范围不改写其他资源权限

- Test/check:
  - [ ] pandora_actions/test/admin/organization/organization_policy_test.dart::组织范围与职位权限共同判定
  - [ ] pandora_actions/test/admin/organization/organization_controller_test.dart::负责人合法调任释放原槽
- Assertion scope: 计划断言：任务、日志等资源仍按各自既有权限判定，不因组织归属获得或失去跨部门权限
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

### Requirement: 组织树与当前节点操作采用清晰主从布局

#### Scenario: 选择团队并任命负责人

- Test/check:
  - [ ] pandora_actions/test/admin/organization/admin_organization_responsive_test.dart::组织树详情与用户池主从布局
- Assertion scope: 计划断言：当前团队明确，详情与任命表单保持连贯，字段、校验反馈及确认和取消动作可访问，不挤入额外窄栏或覆盖其他内容
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 工作区变窄或文字放大

- Test/check:
  - [ ] pandora_actions/test/admin/organization/admin_organization_responsive_test.dart::组织树详情与用户池主从布局
- Assertion scope: 计划断言：布局调整为可用的堆叠或独立编辑承载区，所选节点和浏览位置保留，不出现控件重叠或文字按钮被裁切
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

### Requirement: 组织与人员上下文双向进入并刷新

#### Scenario: 人员详情进入部门成员维护

- Test/check:
  - [ ] pandora_actions/test/admin/organization/admin_membership_router_flow_test.dart::组织人员上下文双向刷新
  - [ ] pandora_actions/test/admin/organization/admin_organization_page_test.dart::人员详情进入与返回
- Assertion scope: 计划断言：组织页直接选中该部门并提示当前用户，返回人员详情后归属重新读取
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 组织成员进入人员详情

- Test/check:
  - [ ] pandora_actions/test/admin/organization/admin_membership_router_flow_test.dart::组织人员上下文双向刷新
  - [ ] pandora_actions/test/admin/organization/admin_organization_page_test.dart::人员详情进入与返回
- Assertion scope: 计划断言：人员页直接打开该用户详情，而非列表默认首位
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 切换会话或返回

- Test/check:
  - [ ] pandora_actions/test/admin/organization/admin_membership_router_flow_test.dart::组织人员上下文双向刷新
  - [ ] pandora_actions/test/admin/organization/admin_organization_page_test.dart::人员详情进入与返回
- Assertion scope: 计划断言：旧响应不得覆盖新上下文，页面显示当前真实状态或明确说明
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

### Requirement: 负责人缺部门的可恢复错误

#### Scenario: 管理员修复负责人部门归属后再次提交

- Test/check:
  - [ ] pandora_actions/test/admin/organization/admin_organization_page_test.dart::负责人缺部门历史修复与合法移动
  - [ ] pandora_actions/test/admin/organization/organization_controller_test.dart::合法移动同步部门与槽释放
- Assertion scope: 计划断言：页面保留原表单，提供显式“按团队部门修正”确认；确认后再次提交原任命成功
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 无权限不提供恢复

- Test/check:
  - [ ] pandora_actions/test/admin/organization/admin_organization_page_test.dart::负责人缺部门历史修复与合法移动
  - [ ] pandora_actions/test/admin/organization/organization_controller_test.dart::合法移动同步部门与槽释放
- Assertion scope: 计划断言：只显示原校验失败与字段，不显示修正入口
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 层级不合法不提供恢复

- Test/check:
  - [ ] pandora_actions/test/admin/organization/admin_organization_page_test.dart::负责人缺部门历史修复与合法移动
  - [ ] pandora_actions/test/admin/organization/organization_controller_test.dart::合法移动同步部门与槽释放
- Assertion scope: 计划断言：不显示历史部门修正入口，管理员也不能通过恢复入口绕过授权；现任部门老总的合法调任按正常槽释放流程处理，不归入该修复入口
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 未指定或不存在目标

- Test/check:
  - [ ] pandora_actions/test/admin/organization/admin_organization_page_test.dart::负责人缺部门历史修复与合法移动
  - [ ] pandora_actions/test/admin/organization/organization_controller_test.dart::合法移动同步部门与槽释放
- Assertion scope: 计划断言：不生成人员/部门恢复项，不猜测目标
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 表单异步异常

- Test/check:
  - [ ] pandora_actions/test/admin/organization/admin_organization_page_test.dart::负责人缺部门历史修复与合法移动
  - [ ] pandora_actions/test/admin/organization/organization_controller_test.dart::合法移动同步部门与槽释放
- Assertion scope: 计划断言：页面接住异常并显示统一失败，保留字段与可重试动作，不显示无依据的部门修正
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

### Requirement: 部门成员读取的失败与空结果区分

#### Scenario: 空部门成员

- Test/check:
  - [ ] pandora_actions/test/admin/organization/admin_department_membership_test.dart::空成员与读取失败区分
- Assertion scope: 计划断言：显示暂无成员，不显示失败或重试
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 部门成员读取失败

- Test/check:
  - [ ] pandora_actions/test/admin/organization/admin_department_membership_test.dart::空成员与读取失败区分
- Assertion scope: 计划断言：显示真实失败与重试入口，不把空列表冒充成功
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

### Requirement: 组织维护人员字段统一使用职工树

#### Scenario: 团队成员候选仍受限制

- Test/check:
  - [ ] pandora_actions/test/admin/organization/organization_people_lookup_repository_test.dart::槽栈池候选与共享lookup隔离
  - [ ] pandora_actions/test/admin/organization/admin_organization_page_test.dart::负责人槽成员栈用户池拖拽
- Assertion scope: 计划断言：只能拖入目标合法且具备源/目标授权的真实候选；管理员、创始人、已离职/未知层级不出现，现任部门老总显示为可调任并提示卸任派生员工，不能因从其他部门树节点拖入而绕过授权
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 清空可选负责人

- Test/check:
  - [ ] pandora_actions/test/admin/organization/organization_people_lookup_repository_test.dart::槽栈池候选与共享lookup隔离
  - [ ] pandora_actions/test/admin/organization/admin_organization_page_test.dart::负责人槽成员栈用户池拖拽
- Assertion scope: 计划断言：草稿负责人为空，取消则保留原值，最终提交沿用负责人可空与角色释放合同
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 管理端按账号搜索

- Test/check:
  - [ ] pandora_actions/test/admin/organization/organization_people_lookup_repository_test.dart::槽栈池候选与共享lookup隔离
  - [ ] pandora_actions/test/admin/organization/admin_organization_page_test.dart::负责人槽成员栈用户池拖拽
- Assertion scope: 计划断言：仍可找到该候选，确认前后仍遵守原人员范围与草稿规则
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 空候选不能进入选择

- Test/check:
  - [ ] pandora_actions/test/admin/organization/organization_people_lookup_repository_test.dart::槽栈池候选与共享lookup隔离
  - [ ] pandora_actions/test/admin/organization/admin_organization_page_test.dart::负责人槽成员栈用户池拖拽
- Assertion scope: 计划断言：显示空候选说明且拖拽不可用，不打开只剩部门的树，已有可移除标签仍可清空
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

### Requirement: 用户池拖拽分配

#### Scenario: 拖入部门与团队

- Test/check:
  - [ ] pandora_actions/test/admin/organization/admin_organization_page_test.dart::负责人槽成员栈用户池拖拽
  - [ ] pandora_actions/test/admin/organization/organization_controller_test.dart::组织事实与负责人调任
- Assertion scope: 计划断言：第一次写入部门，第二次写入团队并保持部门一致，页面显示真实新归属与领导槽
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 拖回用户池

- Test/check:
  - [ ] pandora_actions/test/admin/organization/admin_organization_page_test.dart::负责人槽成员栈用户池拖拽
  - [ ] pandora_actions/test/admin/organization/organization_controller_test.dart::组织事实与负责人调任
- Assertion scope: 计划断言：该用户部门、团队与负责人槽按规则清空，任务按组织事实修正，其它组织不受影响
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 拖拽失败回滚

- Test/check:
  - [ ] pandora_actions/test/admin/organization/admin_organization_page_test.dart::负责人槽成员栈用户池拖拽
  - [ ] pandora_actions/test/admin/organization/organization_controller_test.dart::组织事实与负责人调任
- Assertion scope: 计划断言：本地显示恢复原节点与人数，不把失败显示为已移动或已释放槽位
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 拖拽不扩大权限

- Test/check:
  - [ ] pandora_actions/test/admin/organization/admin_organization_page_test.dart::负责人槽成员栈用户池拖拽
  - [ ] pandora_actions/test/admin/organization/organization_controller_test.dart::组织事实与负责人调任
- Assertion scope: 计划断言：不提供可投放目标，直接调用接口仍被服务端拒绝
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

### Requirement: 创始人管理员只读区

#### Scenario: 顶层只读展示

- Test/check:
  - [ ] pandora_actions/test/admin/organization/admin_organization_page_test.dart::顶层只读区
- Assertion scope: 计划断言：显示创始人、管理员及真实姓名/账号，不显示拖拽或编辑入口
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 顶层不能被拖拽

- Test/check:
  - [ ] pandora_actions/test/admin/organization/admin_organization_page_test.dart::顶层只读区
- Assertion scope: 计划断言：不提供投放目标，提交也被服务端拒绝
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 区域不授予额外权限

- Test/check:
  - [ ] pandora_actions/test/admin/organization/admin_organization_page_test.dart::顶层只读区
- Assertion scope: 计划断言：不新增任务查看、维护、审核或角色变更授权，任务仍按当前负责人/审核人规则判定
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

### Requirement: 部门归档树

#### Scenario: 管理员查看归档部门

- Test/check:
  - [ ] pandora_actions/test/admin/organization/admin_organization_page_test.dart::归档树只读任务
  - [ ] pandora_actions/test/admin/organization/organization_controller_test.dart::归档区禁止写与顺延
- Assertion scope: 计划断言：看到部门、团队与保留任务列表，任务原状态、历史负责人与历史可读
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 归档任务只读

- Test/check:
  - [ ] pandora_actions/test/admin/organization/admin_organization_page_test.dart::归档树只读任务
  - [ ] pandora_actions/test/admin/organization/organization_controller_test.dart::归档区禁止写与顺延
- Assertion scope: 计划断言：只提供阅读，不提供一般编辑、审核、验收、删除、关联、标签或转交负责人入口
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 非管理员不可见

- Test/check:
  - [ ] pandora_actions/test/admin/organization/admin_organization_page_test.dart::归档树只读任务
  - [ ] pandora_actions/test/admin/organization/organization_controller_test.dart::归档区禁止写与顺延
- Assertion scope: 计划断言：不显示归档树或任务，直接请求也被服务端拒绝
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 归档不补普通关联不补投

- Test/check:
  - [ ] pandora_actions/test/admin/organization/admin_organization_page_test.dart::归档树只读任务
  - [ ] pandora_actions/test/admin/organization/organization_controller_test.dart::归档区禁止写与顺延
- Assertion scope: 计划断言：不生成普通负责人顺延或普通关联，不补投历史通知，保留原读态与处理结果；归档管理员实际关联可见
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 归档清空成员归属

- Test/check:
  - [ ] pandora_actions/test/admin/organization/admin_organization_page_test.dart::归档树只读任务
  - [ ] pandora_actions/test/admin/organization/organization_controller_test.dart::归档区禁止写与顺延
- Assertion scope: 计划断言：该部门及下属团队不再显示当前成员或负责人，包含原离职人员；页面不缓存旧归属
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

## frontend--admin-personnel

### Requirement: 人员增删仅限管理员

#### Scenario: 管理员增删人员

- Test/check:
  - [ ] pandora_actions/test/admin/personnel/admin_personnel_page_test.dart::角色只读与复职提示
  - [ ] pandora_actions/test/admin/personnel/personnel_detail_controller_test.dart::单值归属与负责人槽
- Assertion scope: 计划断言：系统执行对应生命周期操作并保留记录，归属、任务与通知按服务端当前事实修正
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 非管理员增删人员

- Test/check:
  - [ ] pandora_actions/test/admin/personnel/admin_personnel_page_test.dart::角色只读与复职提示
  - [ ] pandora_actions/test/admin/personnel/personnel_detail_controller_test.dart::单值归属与负责人槽
- Assertion scope: 计划断言：系统拦截该操作，不提供对应入口
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

### Requirement: 人员页不提供角色变更控件

#### Scenario: 管理员看到职位变更控件

- Test/check:
  - [ ] pandora_actions/test/admin/personnel/admin_personnel_page_test.dart::角色只读与复职提示
- Assertion scope: 计划断言：角色为只读文本，提供“前往组织页任命”的说明性入口，不提供角色下拉、权限组编辑或直接归属输入
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 非管理员不提供职位变更

- Test/check:
  - [ ] pandora_actions/test/admin/personnel/admin_personnel_page_test.dart::角色只读与复职提示
- Assertion scope: 计划断言：角色字段只读，无角色、职位、权限组或负责人槽编辑入口
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 不新增解释性文案

- Test/check:
  - [ ] pandora_actions/test/admin/personnel/admin_personnel_page_test.dart::角色只读与复职提示
- Assertion scope: 计划断言：保留既有字段标签与只读语义，只提示角色由组织任命决定，不堆叠权限规则说明
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

### Requirement: 人员详情呈现部门与团队归属

#### Scenario: 展示多部门与多团队归属

- Test/check:
  - [ ] pandora_actions/test/admin/personnel/personnel_detail_controller_test.dart::单值归属与负责人槽
- Assertion scope: 计划断言：详情分别显示当前部门、当前团队与负责人槽，不把历史多归属合并为当前多值
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 空归属

- Test/check:
  - [ ] pandora_actions/test/admin/personnel/personnel_detail_controller_test.dart::单值归属与负责人槽
- Assertion scope: 计划断言：显示暂无归属，不提供失败重试
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 归属读取失败

- Test/check:
  - [ ] pandora_actions/test/admin/personnel/personnel_detail_controller_test.dart::单值归属与负责人槽
- Assertion scope: 计划断言：人员资料仍可查看，归属区域显示真实失败并可重试
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

### Requirement: 人员归属按授权进入维护入口

#### Scenario: 管理员进入部门维护

- Test/check:
  - [ ] pandora_actions/test/admin/personnel/personnel_membership_flow_test.dart::部门团队维护入口与负责人调任
- Assertion scope: 计划断言：组织页选中该部门并携带该人员上下文，返回后归属刷新
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 团队长进入本人团队

- Test/check:
  - [ ] pandora_actions/test/admin/personnel/personnel_membership_flow_test.dart::部门团队维护入口与负责人调任
- Assertion scope: 计划断言：进入该团队成员栈上下文，不能进入部门维护
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 无权不提供写动作

- Test/check:
  - [ ] pandora_actions/test/admin/personnel/personnel_membership_flow_test.dart::部门团队维护入口与负责人调任
- Assertion scope: 计划断言：只呈现真实归属，不提供部门或团队写入口
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 部门老总维护本部门普通成员

- Test/check:
  - [ ] pandora_actions/test/admin/personnel/personnel_membership_flow_test.dart::部门团队维护入口与负责人调任
- Assertion scope: 计划断言：可进入该部门成员维护，不因目标是普通成员而额外拒绝
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 部门老总维护本部门团队成员

- Test/check:
  - [ ] pandora_actions/test/admin/personnel/personnel_membership_flow_test.dart::部门团队维护入口与负责人调任
- Assertion scope: 计划断言：可进入该团队成员维护，不因团队另有负责人而额外拒绝
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 部门老总不能维护其他部门

- Test/check:
  - [ ] pandora_actions/test/admin/personnel/personnel_membership_flow_test.dart::部门团队维护入口与负责人调任
- Assertion scope: 计划断言：不提供该部门归属写入口
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 人员层级不合法不提供入口

- Test/check:
  - [ ] pandora_actions/test/admin/personnel/personnel_membership_flow_test.dart::部门团队维护入口与负责人调任
- Assertion scope: 计划断言：不提供对应部门或团队写入口，管理员操作时也不例外；现任部门老总进入团队入口时改为提示合法调任释放部门槽
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 组织归属预选排除不合法人员

- Test/check:
  - [ ] pandora_actions/test/admin/personnel/personnel_membership_flow_test.dart::部门团队维护入口与负责人调任
- Assertion scope: 计划断言：目标组织层级不合法的人员不进入可选结果，管理员操作时也不例外；合法现任负责人显示释放原槽提示
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

### Requirement: 人员资料字段校验与错误反馈

#### Scenario: 身份证位数不足

- Test/check:
  - [ ] pandora_actions/test/admin/personnel/personnel_validation_test.dart::身份证与字段错误
  - [ ] pandora_actions/test/admin/personnel/personnel_form_controller_test.dart::更新本人身份证不冲突
- Assertion scope: 计划断言：该字段旁呈现位数提示，不发起请求
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 身份证号必填

- Test/check:
  - [ ] pandora_actions/test/admin/personnel/personnel_validation_test.dart::身份证与字段错误
  - [ ] pandora_actions/test/admin/personnel/personnel_form_controller_test.dart::更新本人身份证不冲突
- Assertion scope: 计划断言：该字段旁呈现必填提示，不发起请求
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 身份证日期或校验位无效

- Test/check:
  - [ ] pandora_actions/test/admin/personnel/personnel_validation_test.dart::身份证与字段错误
  - [ ] pandora_actions/test/admin/personnel/personnel_form_controller_test.dart::更新本人身份证不冲突
- Assertion scope: 计划断言：该字段旁呈现对应错误，不发起请求
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 邮箱缺少域名点号

- Test/check:
  - [ ] pandora_actions/test/admin/personnel/personnel_validation_test.dart::身份证与字段错误
  - [ ] pandora_actions/test/admin/personnel/personnel_form_controller_test.dart::更新本人身份证不冲突
- Assertion scope: 计划断言：该字段旁呈现格式提示，不发起请求
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 生日选择未来日期

- Test/check:
  - [ ] pandora_actions/test/admin/personnel/personnel_validation_test.dart::身份证与字段错误
  - [ ] pandora_actions/test/admin/personnel/personnel_form_controller_test.dart::更新本人身份证不冲突
- Assertion scope: 计划断言：身份证号字段旁呈现日期无效提示，不发起请求
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 合法证件号推导生日

- Test/check:
  - [ ] pandora_actions/test/admin/personnel/personnel_validation_test.dart::身份证与字段错误
  - [ ] pandora_actions/test/admin/personnel/personnel_form_controller_test.dart::更新本人身份证不冲突
- Assertion scope: 计划断言：表单实时显示该证件号的出生日期，且没有可编辑的日期控件
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 字段错误就近显示且保留草稿

- Test/check:
  - [ ] pandora_actions/test/admin/personnel/personnel_validation_test.dart::身份证与字段错误
  - [ ] pandora_actions/test/admin/personnel/personnel_form_controller_test.dart::更新本人身份证不冲突
- Assertion scope: 计划断言：对应输入项旁显示服务端文案，其余已填内容保留；创建冲突按在岗/离职给出不同下一步
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 更新本人原身份证号不冲突

- Test/check:
  - [ ] pandora_actions/test/admin/personnel/personnel_validation_test.dart::身份证与字段错误
  - [ ] pandora_actions/test/admin/personnel/personnel_form_controller_test.dart::更新本人身份证不冲突
- Assertion scope: 计划断言：表单不显示重复提示、不发起冲突跳转，允许保存其它字段；查重排除当前人员
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

### Requirement: 人员表单登记身份证号邮箱与生日

#### Scenario: 只读推导生日

- Test/check:
  - [ ] pandora_actions/test/admin/personnel/personnel_form_controller_test.dart::只读生日与只读角色
- Assertion scope: 计划断言：表单显示推导生日，提交 payload 不包含 `birthday`，且没有独立日期控件
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 留空提交

- Test/check:
  - [ ] pandora_actions/test/admin/personnel/personnel_form_controller_test.dart::只读生日与只读角色
- Assertion scope: 计划断言：请求成功，邮箱为空，请求不包含 `birthday` 或角色/归属，也没有可独立留空或清除的生日输入项
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 不提交生日

- Test/check:
  - [ ] pandora_actions/test/admin/personnel/personnel_form_controller_test.dart::只读生日与只读角色
- Assertion scope: 计划断言：请求不携带 `birthday`，旧后端生日字段即使存在也不作为写入或展示依据
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 列表不出现身份证号

- Test/check:
  - [ ] pandora_actions/test/admin/personnel/personnel_form_controller_test.dart::只读生日与只读角色
- Assertion scope: 计划断言：列表行只有登录名、姓名、角色、电话、MBTI 与状态，不含身份证号；角色只读
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

### Requirement: 完整的人员生命周期

#### Scenario: 覆盖完整生命周期

- Test/check:
  - [ ] pandora_actions/test/admin/personnel/admin_personnel_page_test.dart::角色只读与复职提示
  - [ ] pandora_actions/test/admin/personnel/personnel_membership_flow_test.dart::复职清池与生命周期
- Assertion scope: 计划断言：覆盖录入、变更、离职与复职，不只是一个添加按钮
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 离职不删除记录

- Test/check:
  - [ ] pandora_actions/test/admin/personnel/admin_personnel_page_test.dart::角色只读与复职提示
  - [ ] pandora_actions/test/admin/personnel/personnel_membership_flow_test.dart::复职清池与生命周期
- Assertion scope: 计划断言：其记录被标记为 `DISABLED` 并保留，归属字段保留但不再作为有效归属展示
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

### Requirement: 新增人员后可继续分配归属

#### Scenario: 创建后继续分配

- Test/check:
  - [ ] pandora_actions/test/admin/personnel/personnel_membership_flow_test.dart::新增人员继续分配上下文
  - [ ] pandora_actions/test/admin/personnel/admin_personnel_page_test.dart::新建人员默认员工与跳转
- Assertion scope: 计划断言：组织页携带新人员标识进入可维护部门，返回后人员列表刷新
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 创建后稍后分配

- Test/check:
  - [ ] pandora_actions/test/admin/personnel/personnel_membership_flow_test.dart::新增人员继续分配上下文
  - [ ] pandora_actions/test/admin/personnel/admin_personnel_page_test.dart::新建人员默认员工与跳转
- Assertion scope: 计划断言：人员创建结果保留，列表可看到该人员，稍后仍可从详情进入合法的归属维护
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 新建管理员或创始人后继续分配

- Test/check:
  - [ ] pandora_actions/test/admin/personnel/personnel_membership_flow_test.dart::新增人员继续分配上下文
  - [ ] pandora_actions/test/admin/personnel/admin_personnel_page_test.dart::新建人员默认员工与跳转
- Assertion scope: 计划断言：不提供创建管理员/创始人的选项；新人员默认员工，顶层角色不可经创建流程产生
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 新建部门老总后继续分配

- Test/check:
  - [ ] pandora_actions/test/admin/personnel/personnel_membership_flow_test.dart::新增人员继续分配上下文
  - [ ] pandora_actions/test/admin/personnel/admin_personnel_page_test.dart::新建人员默认员工与跳转
- Assertion scope: 计划断言：仅提供合法部门/团队目标；部门老总角色须后续经部门负责人任命取得，不在创建时选择
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

### Requirement: 复职入口与重复身份证提示

#### Scenario: 离职人员复职

- Test/check:
  - [ ] pandora_actions/test/admin/personnel/admin_personnel_page_test.dart::角色只读与复职提示
- Assertion scope: 计划断言：用户恢复在职、归属清空、角色为员工，列表与详情刷新；密码不重置，旧任务负责人不恢复
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 新增命中在岗身份证

- Test/check:
  - [ ] pandora_actions/test/admin/personnel/admin_personnel_page_test.dart::角色只读与复职提示
- Assertion scope: 计划断言：表单提示“已有此人（仍然在岗）”，不创建重复人员，不跳转复职
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 新增命中离职身份证

- Test/check:
  - [ ] pandora_actions/test/admin/personnel/admin_personnel_page_test.dart::角色只读与复职提示
- Assertion scope: 计划断言：表单提示“请为其办理复职（已离职）”，提供复职确认入口，不创建重复人员
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

## frontend--field-notification

### Requirement: 历史失权与目标不可用显示脱敏占位

#### Scenario: 已阅读时权限被撤销

- Test/check:
  - [ ] pandora_actions/test/field/notifications/notification_pages_test.dart::通知有效资格刷新与脱敏
- Assertion scope: 计划断言：页面和列表均替换为“相关内容已无权查看”，不保留旧正文闪回；有效资格失效后该条移出当前列表，不恢复目标访问按钮
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 目标删除

- Test/check:
  - [ ] pandora_actions/test/field/notifications/notification_pages_test.dart::通知有效资格刷新与脱敏
- Assertion scope: 计划断言：非管理员显示相关内容已不可用/无权查看并禁用跳转；有效资格失效后移出当前列表；管理员对归档任务只读查看，不伪造空任务或处理成功
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

### Requirement: 详情下方快捷进入当前合法目标

#### Scenario: 从审核请求进入处理

- Test/check:
  - [ ] pandora_actions/test/field/notifications/notification_processing_test.dart::当前审核人处理入口
- Assertion scope: 计划断言：先进入该通知对应任务详情，再在既有操作区同意或驳回；通知详情自身没有一键审核或绕过确认的隐藏动作
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 仅失去处理权

- Test/check:
  - [ ] pandora_actions/test/field/notifications/notification_processing_test.dart::当前审核人处理入口
- Assertion scope: 计划断言：通知仍可阅读，按钮为查看任务，目标页不显示审核动作；不能沿用投递时的资格
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

### Requirement: 收件箱分隔行与组合筛选

#### Scenario: 不同时间和读态

- Test/check:
  - [ ] pandora_actions/test/field/notifications/notification_pages_test.dart::当前有效集合分隔行与组合筛选
  - [ ] pandora_actions/test/field/notifications/notification_list_state_test.dart::筛选刷新保读态与个人删除
- Assertion scope: 计划断言：仅后端 `delivery_active=true`、未个人删除且 `read_at` 为空的条目显示红点；右侧显示刚刚或几分钟/小时/天/月/年前，详情仍有精确时间；已处理未读可同时灰色并有红点
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 窄屏与筛选返回

- Test/check:
  - [ ] pandora_actions/test/field/notifications/notification_pages_test.dart::当前有效集合分隔行与组合筛选
  - [ ] pandora_actions/test/field/notifications/notification_list_state_test.dart::筛选刷新保读态与个人删除
- Assertion scope: 计划断言：筛选可访问不溢出，返回保持筛选和列表位置，GET/筛选不写已读，不把旧筛选迟到结果混入新列表
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

### Requirement: 收件关系刷新后的通知展示

#### Scenario: 新审核人看到既有事件

- Test/check:
  - [ ] pandora_actions/test/field/notifications/notification_task_request_test.dart::顺延后请求收件人与旧审核人移出
- Assertion scope: 计划断言：通知列表出现对应事件，已读为空、处理状态按原事件真实展示；不出现重复条目
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 刷新不重置已读

- Test/check:
  - [ ] pandora_actions/test/field/notifications/notification_task_request_test.dart::顺延后请求收件人与旧审核人移出
- Assertion scope: 计划断言：本人读态、个人删除状态、共享处理人、处理时间与结果保持不变，不重新标为未读
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 旧审核人移出列表

- Test/check:
  - [ ] pandora_actions/test/field/notifications/notification_task_request_test.dart::顺延后请求收件人与旧审核人移出
- Assertion scope: 计划断言：该通知从当前列表、未读与处理入口移除，历史关系与已读时间仍保留，不伪造处理结果
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 普通顺延补齐当前请求

- Test/check:
  - [ ] pandora_actions/test/field/notifications/notification_task_request_test.dart::顺延后请求收件人与旧审核人移出
- Assertion scope: 计划断言：列表按刷新后的当前审核人显示可处理请求，已读与历史处理状态保留；旧负责人/旧审核人不出现处理入口
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 归档不补投

- Test/check:
  - [ ] pandora_actions/test/field/notifications/notification_task_request_test.dart::顺延后请求收件人与旧审核人移出
- Assertion scope: 计划断言：不新增历史通知条目；管理员可读归档任务通知，非管理员按脱敏说明展示，均不提供任务写入口或普通顺延入口
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

## frontend--field-task-detail

### Requirement: 任务的可见属性

#### Scenario: 查看一个任务

- Test/check:
  - [ ] pandora_actions/test/field/task_detail/task_detail_page_test.dart::当前负责人只读与操作边界
- Assertion scope: 计划断言：可见其名称、所属部门、当前负责人、进度、详情、关联人、截止时间，不出现优先级或紧急程度，部门与负责人不可编辑
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 部门负责人经锚点打开非关联任务

- Test/check:
  - [ ] pandora_actions/test/field/task_detail/task_detail_page_test.dart::当前负责人只读与操作边界
- Assertion scope: 计划断言：服务端按部门组织锚点允许读取，详情正常展示；不因可查看而出现编辑入口，编辑仍只对当前负责人
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 时间精确到时分

- Test/check:
  - [ ] pandora_actions/test/field/task_detail/task_detail_page_test.dart::当前负责人只读与操作边界
- Assertion scope: 计划断言：开始与截止时间按 `YYYY.MM.DD 周X HH:mm` 显示到分钟，已完成任务的完成时间同样带时分
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 全天任务不显示时分

- Test/check:
  - [ ] pandora_actions/test/field/task_detail/task_detail_page_test.dart::当前负责人只读与操作边界
- Assertion scope: 计划断言：开始与截止只显示日期与星期，不出现 `HH:mm`；完成时间若已记录仍显示完整时分
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

### Requirement: 详情如实呈现状态与状态型进度

#### Scenario: 不按上级账号数量推断审核状态

- Test/check:
  - [ ] pandora_actions/test/field/task_detail/task_detail_controller_test.dart::唯一审核人自审与归档只读
- Assertion scope: 计划断言：按服务端当前唯一审核人投影显示真实状态，不扫描人员目录或提示缺少审核人，不把任务改为免审核
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 待审核不冒充进行中

- Test/check:
  - [ ] pandora_actions/test/field/task_detail/task_detail_controller_test.dart::唯一审核人自审与归档只读
- Assertion scope: 计划断言：状态保持待审核，不能用一般编辑直接改成进行中；实际执行人是当前审核人时按服务端即时通过与状态展示
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 已关闭任务没有后续动作

- Test/check:
  - [ ] pandora_actions/test/field/task_detail/task_detail_controller_test.dart::唯一审核人自审与归档只读
- Assertion scope: 计划断言：只呈现真实状态与只读内容，不提供一般编辑、重提、审核、验收、删除或关联人改动入口
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 进度不换算百分比

- Test/check:
  - [ ] pandora_actions/test/field/task_detail/task_detail_controller_test.dart::唯一审核人自审与归档只读
- Assertion scope: 计划断言：进度区域显示真实状态，不用零值、日志数或时间比例生成百分比
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

### Requirement: 删除入口按任务状态给出

#### Scenario: 待审核详情没有删除入口

- Test/check:
  - [ ] pandora_actions/test/field/task_detail/task_detail_page_test.dart::删除入口仅负责人可状态
- Assertion scope: 计划断言：操作区只有一般编辑，没有「删除任务」，也没有等价删除入口
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 已驳回详情没有删除入口

- Test/check:
  - [ ] pandora_actions/test/field/task_detail/task_detail_page_test.dart::删除入口仅负责人可状态
- Assertion scope: 计划断言：操作区只有修改并重新提交，没有「删除任务」
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 进行中与已关闭仍可删除

- Test/check:
  - [ ] pandora_actions/test/field/task_detail/task_detail_page_test.dart::删除入口仅负责人可状态
- Assertion scope: 计划断言：操作区出现「删除任务」，确认后按既有删除合同执行
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 服务端状态冲突不当作删除成功

- Test/check:
  - [ ] pandora_actions/test/field/task_detail/task_detail_page_test.dart::删除入口仅负责人可状态
- Assertion scope: 计划断言：页面保留详情并提示无法删除，任务不被移出列表或归档区
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

### Requirement: 展示关闭申请与审核动作

#### Scenario: 创建者申请关闭

- Test/check:
  - [ ] pandora_actions/test/field/task_detail/task_close_review_test.dart::负责人申请与唯一审核人处理
- Assertion scope: 计划断言：展示待验收且不显示完成时间，提示等待当前审核人
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 最高层创建者直接完成

- Test/check:
  - [ ] pandora_actions/test/field/task_detail/task_close_review_test.dart::负责人申请与唯一审核人处理
- Assertion scope: 计划断言：显示已完成及完成时间，不提示仍需上级审核
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 上级审核关闭申请

- Test/check:
  - [ ] pandora_actions/test/field/task_detail/task_close_review_test.dart::负责人申请与唯一审核人处理
- Assertion scope: 计划断言：如实显示已完成或进行中，反馈与实际结果一致
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

### Requirement: 审核资格预判失败只收窄不阻断详情

#### Scenario: 服务端投影为有权

- Test/check:
  - [ ] pandora_actions/test/field/task_detail/task_detail_controller_test.dart::唯一审核人自审与归档只读
- Assertion scope: 计划断言：显示接受与驳回动作，即使查看者就是当前负责人；不调用部门、团队、成员或人员目录接口
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 投影为无权或字段缺失

- Test/check:
  - [ ] pandora_actions/test/field/task_detail/task_detail_controller_test.dart::唯一审核人自审与归档只读
- Assertion scope: 计划断言：不显示接受与驳回动作，任务详情内容照常展示
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 本人和不可审核状态不显示审核

- Test/check:
  - [ ] pandora_actions/test/field/task_detail/task_detail_controller_test.dart::唯一审核人自审与归档只读
- Assertion scope: 计划断言：不显示接受或驳回动作，不把较高职位、历史审核身份或关联人当作审核资格
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 服务端拒绝审核

- Test/check:
  - [ ] pandora_actions/test/field/task_detail/task_detail_controller_test.dart::唯一审核人自审与归档只读
- Assertion scope: 计划断言：给出可行动失败提示，不把客户端投影当作授权或成功
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 组织范围读取失败仍展示详情

- Test/check:
  - [ ] pandora_actions/test/field/task_detail/task_detail_controller_test.dart::唯一审核人自审与归档只读
- Assertion scope: 计划断言：任务详情仍展示真实内容与状态；不显示接受或驳回动作，不显示无权限提示，不把失败当作有权或把任务改成免审核
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

### Requirement: 任务关联人选择复用职工树

#### Scenario: 新建与编辑共享交互

- Test/check:
  - [ ] pandora_actions/test/field/task_detail/task_detail_page_test.dart::关联人只读与负责人替换
- Assertion scope: 计划断言：现有草稿人员以标签保留，确认后回写草稿，取消不产生变更；有效关联人打开详情时只读，无选择入口
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

### Requirement: 任务详情按变更范围选择写入端点

#### Scenario: 仅修改关联人

- Test/check:
  - [ ] pandora_actions/test/field/task_detail/task_detail_controller_test.dart::负责人写入端点选择
- Assertion scope: 计划断言：保存只调用关联人端点，不触发内容编辑或重新提交；是否回到待审核由服务端判定，页面按返回状态呈现
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 仅修改关联人后回到待审核

- Test/check:
  - [ ] pandora_actions/test/field/task_detail/task_detail_controller_test.dart::负责人写入端点选择
- Assertion scope: 计划断言：页面与提示更新为待审核，不再显示进行中；不调用内容编辑或重新提交端点
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 仅修改关联人后保持进行中

- Test/check:
  - [ ] pandora_actions/test/field/task_detail/task_detail_controller_test.dart::负责人写入端点选择
- Assertion scope: 计划断言：页面保持进行中，提示状态取自服务端返回，不自行推断为待审核
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 有效关联人无写入入口

- Test/check:
  - [ ] pandora_actions/test/field/task_detail/task_detail_controller_test.dart::负责人写入端点选择
- Assertion scope: 计划断言：页面不显示编辑、重提、关联替换，服务端返回 `FORBIDDEN`，任务与关联不变
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

### Requirement: 通知来源详情绑定原请求轮次与处理记录

#### Scenario: 从当前请求通知执行同意

- Test/check:
  - [ ] pandora_actions/test/field/task_detail/task_detail_controller_test.dart::当前审核人轮次与旧请求隔离
- Assertion scope: 计划断言：使用既有审核操作区和确认交互，提交绑定原请求轮次；成功后展示服务端确认的处理人、时间及结果，不通过阅读通知模拟审核成功
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 旧请求页面遇到新轮次

- Test/check:
  - [ ] pandora_actions/test/field/task_detail/task_detail_controller_test.dart::当前审核人轮次与旧请求隔离
- Assertion scope: 计划断言：旧页面提交不会处理新轮次；冲突后重取通知与任务，显示旧请求结果并移除对应审核动作，不擅自换用新轮次重试
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 并发处理结果刷新

- Test/check:
  - [ ] pandora_actions/test/field/task_detail/task_detail_controller_test.dart::当前审核人轮次与旧请求隔离
- Assertion scope: 计划断言：页面不显示本人的假成功，也不清除其他收件人未读；刷新显示真实处理人和结果，可按通知来源返回
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 普通详情入口仍可处理

- Test/check:
  - [ ] pandora_actions/test/field/task_detail/task_detail_controller_test.dart::当前审核人轮次与旧请求隔离
- Assertion scope: 计划断言：沿用既有业务操作并由服务端结案对应通知；不强迫其先取得历史通知收件关系
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

### Requirement: 分阶段提交如实呈现结果

#### Scenario: 内容已保存而关联人失败

- Test/check:
  - [ ] pandora_actions/test/field/task_detail/task_detail_page_test.dart::分阶段写入结果展示
- Assertion scope: 计划断言：页面提示内容已保存、关联人更新未完成，保留关联人草稿并保持编辑态；重试时只调用关联人端点，不再次提交内容或重新提交
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 内容阶段已写入但刷新失败

- Test/check:
  - [ ] pandora_actions/test/field/task_detail/task_detail_page_test.dart::分阶段写入结果展示
- Assertion scope: 计划断言：页面提示该写入已经发生，不显示“数据没有变更”，也不把尚未核实的关联人状态说成已更新
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 已关闭任务没有编辑入口

- Test/check:
  - [ ] pandora_actions/test/field/task_detail/task_detail_page_test.dart::分阶段写入结果展示
- Assertion scope: 计划断言：只呈现真实状态与只读内容，不提供一般编辑、重提、审核、终止或关联人修改入口；服务端拒绝写请求时如实提示
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

### Requirement: 新建任务选择固定所属部门

#### Scenario: 普通创建人使用本人部门

- Test/check:
  - [ ] pandora_actions/test/field/task_detail/task_create_page_test.dart::部门固定与负责人默认为创建人
- Assertion scope: 计划断言：所属部门显示本人当前部门且只读，提交携带该部门并成功创建，负责人自动为创建人
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 顶层创建人显式选择

- Test/check:
  - [ ] pandora_actions/test/field/task_detail/task_create_page_test.dart::部门固定与负责人默认为创建人
- Assertion scope: 计划断言：提供有效部门选择器且必填，未选择时不允许提交；不能选择负责人
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 无部门普通人员不能提交

- Test/check:
  - [ ] pandora_actions/test/field/task_detail/task_create_page_test.dart::部门固定与负责人默认为创建人
- Assertion scope: 计划断言：页面提示先分配部门并禁用提交，不发送无部门创建请求
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

### Requirement: 归档任务详情只读

#### Scenario: 管理员只读查看归档任务

- Test/check:
  - [ ] pandora_actions/test/field/task_detail/task_detail_page_test.dart::归档任务只读
- Assertion scope: 计划断言：显示完整历史与状态，不显示任何写操作或普通负责人顺延结果
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 非管理员被拒

- Test/check:
  - [ ] pandora_actions/test/field/task_detail/task_detail_page_test.dart::归档任务只读
- Assertion scope: 计划断言：显示无权/归档只读说明，不返回任务正文、名称或关联人
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 旧操作入口消失

- Test/check:
  - [ ] pandora_actions/test/field/task_detail/task_detail_page_test.dart::归档任务只读
- Assertion scope: 计划断言：审核、验收、删除、关联人、标签、编辑与转交负责人入口均不出现，直接请求也被服务端拒绝
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

### Requirement: 当前负责人展示与无人工转交

#### Scenario: 展示当前负责人

- Test/check:
  - [ ] pandora_actions/test/field/task_detail/task_detail_page_test.dart::当前负责人只读与操作边界
  - [ ] pandora_actions/test/field/task_detail/task_detail_controller_test.dart::顺延后刷新与无转交
- Assertion scope: 计划断言：当前负责人作为只读字段展示，历史创建人若展示不获得任何操作资格
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 顺延后详情刷新

- Test/check:
  - [ ] pandora_actions/test/field/task_detail/task_detail_page_test.dart::当前负责人只读与操作边界
  - [ ] pandora_actions/test/field/task_detail/task_detail_controller_test.dart::顺延后刷新与无转交
- Assertion scope: 计划断言：负责人显示服务端新值，旧负责人失去编辑/审核/删除入口，任务状态与历史不变
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 无人工转交入口

- Test/check:
  - [ ] pandora_actions/test/field/task_detail/task_detail_page_test.dart::当前负责人只读与操作边界
  - [ ] pandora_actions/test/field/task_detail/task_detail_controller_test.dart::顺延后刷新与无转交
- Assertion scope: 计划断言：不存在修改/选择/转交负责人的控件或接口调用；负责人仅由系统顺延
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 旧创建人无操作

- Test/check:
  - [ ] pandora_actions/test/field/task_detail/task_detail_page_test.dart::当前负责人只读与操作边界
  - [ ] pandora_actions/test/field/task_detail/task_detail_controller_test.dart::顺延后刷新与无转交
- Assertion scope: 计划断言：若服务端不授权查看则显示无权；即使通过当前组织锚点可查看，也不出现编辑、重提、验收、审核或删除动作
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

## frontend--field-task-overview

### Requirement: 我的任务分页

#### Scenario: 默认只读我的任务

- Test/check:
  - [ ] pandora_actions/test/field/task_overview/task_overview_page_test.dart::我的任务按负责人与有效关联过滤
- Assertion scope: 计划断言：首次请求带 `mineOnly=true`，列表只出现本人当前负责或当前有效关联的未归档任务；下级创建且本人既非负责人也非关联人的任务、以及仅历史创建的任务不出现
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 多页任务

- Test/check:
  - [ ] pandora_actions/test/field/task_overview/task_overview_page_test.dart::我的任务按负责人与有效关联过滤
- Assertion scope: 计划断言：后续页沿用同一组条件直到末页，无重复记录，总数与取页由服务端同一结果判定
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 读取失败与权限失效

- Test/check:
  - [ ] pandora_actions/test/field/task_overview/task_overview_page_test.dart::我的任务按负责人与有效关联过滤
- Assertion scope: 计划断言：明确呈现失败并允许重试，不以空结果冒充成功，也不通过客户端扩大权限
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

### Requirement: 归档任务不进入员工端总表

#### Scenario: 归档任务从总表消失

- Test/check:
  - [ ] pandora_actions/test/field/task_overview/task_overview_page_test.dart::归档任务排除与团队停用
- Assertion scope: 计划断言：该任务不再出现在任何员工端列表、日历或首页集合，分页总数同步减少
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 团队停用不改变总表

- Test/check:
  - [ ] pandora_actions/test/field/task_overview/task_overview_page_test.dart::归档任务排除与团队停用
- Assertion scope: 计划断言：任务仍在员工端总表按原状态展示，不因团队成员变化被隐藏或归档
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 旧链接不打开写入口

- Test/check:
  - [ ] pandora_actions/test/field/task_overview/task_overview_page_test.dart::归档任务排除与团队停用
- Assertion scope: 计划断言：显示归档只读或无权说明，不显示编辑、审核、验收、删除或负责人转交入口
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

## frontend--people-lookup

### Requirement: 共享人员层级查找

#### Scenario: 部门直属成员

- Test/check:
  - [ ] pandora_actions/test/shared/people_lookup_page_test.dart::单值组织与候选池根层
- Assertion scope: 计划断言：通过部门全部人员仍可找到，不因没有团队而遗漏，也不伪造团队路径
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 其他人员

- Test/check:
  - [ ] pandora_actions/test/shared/people_lookup_page_test.dart::单值组织与候选池根层
- Assertion scope: 计划断言：管理员、创始人及无当前有效部门的在职人员可出现；候选池普通人员只按顶层直属展示，部门读取失败不冒充无部门或空列表
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 多组织与同页去重

- Test/check:
  - [ ] pandora_actions/test/shared/people_lookup_page_test.dart::单值组织与候选池根层
- Assertion scope: 计划断言：只展示其当前单一部门/团队归属，同一列表只显示一条人员行；历史多归属不复制为当前事实，也不伪造唯一归属
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 未提供人员点击回调

- Test/check:
  - [ ] pandora_actions/test/shared/people_lookup_page_test.dart::单值组织与候选池根层
- Assertion scope: 计划断言：可查询人员行没有业务导航动作或选中态；无权人员无点击动作且不弹提示，部门与团队行仍可逐级进入和返回
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 提供人员点击回调

- Test/check:
  - [ ] pandora_actions/test/shared/people_lookup_page_test.dart::单值组织与候选池根层
- Assertion scope: 计划断言：只调用一次回调并传入该人员的 `LookupPerson`，不弹出选择结果、不提交组织变更或任务负责人变更，人员查找状态留在原层级
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 回调不是授权范围

- Test/check:
  - [ ] pandora_actions/test/shared/people_lookup_page_test.dart::单值组织与候选池根层
- Assertion scope: 计划断言：它只过滤可见候选，不向回调或目标业务传递授权结论；任务维护、审核和结果通知仍由服务端当前事实决定
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

## standard--backend-data-model-common

### Requirement: 通知收件关系保留历史与独立有效资格

#### Scenario: 资格失效保留历史

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationMigrationMysqlTest.java::deliveryActiveHistoryConstraint
- Assertion scope: 计划断言：其关系行保留，`delivery_active` 置无效，`readAt` 与个人 `deletedAt` 不变
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 资格恢复不复活个人删除

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationMigrationMysqlTest.java::deliveryActiveHistoryConstraint
- Assertion scope: 计划断言：个人 `deletedAt` 保留，`delivery_active` 仍为无效，该关系不重新进入有效收件集合
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

### Requirement: 任务归属字段非空且单值

#### Scenario: 任务当前归属非空

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskSchemaContractTest.java::taskOwnershipColumnsAndResponsibleDefaults
- Assertion scope: 计划断言：其 `department_id` 与 `responsible_user_id` 均非空且引用真实记录，不出现无部门或无负责人任务
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 负责人只由系统顺延改写

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskSchemaContractTest.java::taskOwnershipColumnsAndResponsibleDefaults
- Assertion scope: 计划断言：拒绝/忽略该字段，负责人只在系统顺延事务中变化；任务版本不得被当作当前负责人来源
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 历史版本不约束当前事实

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskSchemaContractTest.java::taskOwnershipColumnsAndResponsibleDefaults
- Assertion scope: 计划断言：版本中的空部门/负责人或缺字段只作历史审计，不被应用到当前任务，也不通过读取触发顺延
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

### Requirement: 实体与关系只做逻辑删除并保留历史

#### Scenario: 删除即标记

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskSchemaContractTest.java::logicalDeleteOnlyConstraints
  - [ ] pandora_server/src/com/pandora/server/tests/RelationLifecycleSqliteTest.java::relationLogicalInvalidation
- Assertion scope: 计划断言：该记录被标记为已停用/失效，记录仍在存储中；部门归档同样不删除任务、团队或历史关系
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 数据访问层仅保留窄删除

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskSchemaContractTest.java::logicalDeleteOnlyConstraints
  - [ ] pandora_server/src/com/pandora/server/tests/RelationLifecycleSqliteTest.java::relationLogicalInvalidation
- Assertion scope: 计划断言：不存在针对实体表、用户—部门、用户—团队或任务—用户关系的物理删除方法；显式移除也只置失效
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 显式手动关系行物理移除

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskSchemaContractTest.java::logicalDeleteOnlyConstraints
  - [ ] pandora_server/src/com/pandora/server/tests/RelationLifecycleSqliteTest.java::relationLogicalInvalidation
- Assertion scope: 计划断言：关系行被置失效并保留，用户与团队/部门实体保留；不存在物理移除路径
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 自动失效不是物理删除

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskSchemaContractTest.java::logicalDeleteOnlyConstraints
  - [ ] pandora_server/src/com/pandora/server/tests/RelationLifecycleSqliteTest.java::relationLogicalInvalidation
- Assertion scope: 计划断言：关系行置失效并保留，不调用物理删除窄接口；任务负责人顺延也不新增/删除普通任务关联
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 评论无逻辑删除回退

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskSchemaContractTest.java::logicalDeleteOnlyConstraints
  - [ ] pandora_server/src/com/pandora/server/tests/RelationLifecycleSqliteTest.java::relationLogicalInvalidation
- Assertion scope: 计划断言：不提供删除、停用或恢复方法，公共逻辑删除约定不为禁删评论新增能力；旧 disabled 仅作不可写历史数据过滤标记
- Coverage note: 计划扩展现有测试类中的上述方法并参数化覆盖本要求；方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。
