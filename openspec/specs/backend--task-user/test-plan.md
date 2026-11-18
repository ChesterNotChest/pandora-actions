# backend--task-user Test Plan

Spec: [spec.md](spec.md)

## Current Mapping

### Requirement: 任务用户关系记录两端标识

#### Scenario: 两端可识别

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserServiceTest.java::queriesFromBothEndsAgree
  - [X] pandora_server/src/com/pandora/server/tests/TaskMergeCompositionMysqlTest.java::realModulesComposeAcrossOrganizationAndTasks
- Assertion scope: 关系可按任务端和用户端读出同一对标识；任务详情分别返回创建者与关联人标识，创建者不由关联人字段替代。

### Requirement: 任务与用户的关联为多对多

#### Scenario: 关联独立存储

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserServiceTest.java::replacesAssigneeSetAsAWhole
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserServiceTest.java::queriesFromBothEndsAgree
  - [X] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::creationWithAssigneesWritesRelations
- Assertion scope: 一项任务可同时关联多名用户，关系独立按任务—用户对写入；按任一端查询均能取得该关系。

#### Scenario: 一个任务多名关联人

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserServiceTest.java::replacesAssigneeSetAsAWhole
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserServiceTest.java::listingAssigneesRequiresViewPermission
- Assertion scope: 同一任务写入多名关联人后，关联人读取返回全部有效用户。
- Coverage note: 现有用例没有让多名关联人分别读取任务列表；单名关联人经关联获得可见性由 `associationGrantsViewOnTaskCreatedByHigherRole` 覆盖。

### Requirement: 任务用户关系键与查询

#### Scenario: 重复关联

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserServiceTest.java::deduplicatesRepeatedAssignees
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserServiceTest.java::reEnablesTheSameRelationRow
- Assertion scope: 同一用户重复提交按一条处理且幂等成功；重新关联复活原关系行，不产生第二条同键记录。

#### Scenario: 关联端不存在

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserServiceTest.java::rejectsUnknownAssignee
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserServiceTest.java::rejectsUnknownTask
  - [X] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::creationWithUnknownAssigneeWritesNothing
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserForeignKeyMigrationMysqlTest.java::orphanTaskReferenceBlocksMigrationWithoutDeletingData
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserForeignKeyMigrationMysqlTest.java::orphanUserReferenceBlocksMigrationWithoutDeletingData
- Assertion scope: 应用层对未知任务/用户返回 `NOT_FOUND`，创建任务时关联端不存在不会留下半截任务；数据库层拒绝两端孤立引用并在迁移失败时保留原数据。

#### Scenario: 双向查询一致

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserServiceTest.java::queriesFromBothEndsAgree
- Assertion scope: 按任务查询与按用户查询得到同一批有效关系，不因查询方向改变归属事实。

### Requirement: 关联上级与跨部门用户不受组织同级限制

#### Scenario: 员工关联跨部门上级

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserServiceTest.java::associationGrantsViewOnTaskCreatedByHigherRole
  - [X] pandora_server/src/com/pandora/server/tests/TaskMergeCompositionMysqlTest.java::realModulesComposeAcrossOrganizationAndTasks
- Assertion scope: 员工创建的待审核任务可关联更高职位用户，关联不自动通过审核；关联人按查看权限读取任务。
- Coverage note: 现有测试验证更高职位关联与审核状态保持，但没有显式构造“跨部门”组织关系；跨部门不复核职位/共同部门的拒绝路径仍缺独立断言。

### Requirement: 关系写入不能绕过任务审核

#### Scenario: 无权限修改关联

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserServiceTest.java::rejectsRelationWriteWithoutEditPermission
- Assertion scope: 无任务增改权限时返回 `FORBIDDEN`，已有有效关联人集合不变。
- Coverage note: 该用例只断言错误码与关联人集合，未单独比较任务内容或任务状态；不把“关系未变”外推为任务所有字段均未变。

#### Scenario: 关联写入失败

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::creationWithUnknownAssigneeWritesNothing
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserServiceTest.java::rejectsUnknownAssignee
  - [ ] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::assigneeRelationWriteFailureRollsBackTask
- Assertion scope: 创建时关联端不存在返回 `NOT_FOUND` 且任务仓储为空；替换时关联人不存在返回 `NOT_FOUND` 且不写入关系；真实关系保存失败后任务与关系整体回滚尚无断言，计划用例将覆盖。
- Coverage note: 现有两个用例分别覆盖创建前关联端校验与替换前关联人校验；关系保存中途失败的提交边界标为 `[ ]`，不声称已覆盖。

#### Scenario: 关联人实际变化触发重判

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::assigneeChangeReopensReview
  - [X] pandora_server/src/com/pandora/server/tests/TaskEditReviewMysqlTest.java::editingAssigneesReopensReview
  - [X] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::topLevelTaskStaysInProgressWhenAssigneesChange
  - [X] pandora_server/src/com/pandora/server/tests/TaskRelationConcurrencyMysqlTest.java::taskClosedWhileWaitingForUserLockIsRejected
  - [X] pandora_server/src/com/pandora/server/tests/TaskRelationConcurrencyMysqlTest.java::assigneeReplayComparesCurrentSetInsideTaskLock
  - [X] pandora_server/src/com/pandora/server/tests/TaskRelationConcurrencyMysqlTest.java::newActiveAssigneeAfterPreLockReadIsRejected
  - [ ] pandora_server/src/com/pandora/server/tests/TaskEditReviewMysqlTest.java::assigneeRejudgeAndRelationCommitAtomically
- Assertion scope: 集合实际变化后，需要审核的创建者回到待审核，免审创建者保持进行中；并发关闭时关系不被半写；`assigneeReplayComparesCurrentSetInsideTaskLock` 断言等锁期间集合被改变后，锁内比较识别为编辑并触发重判；`newActiveAssigneeAfterPreLockReadIsRejected` 断言锁后出现未加生命周期锁的新关联人时整次拒绝并保持并发关系。
- Coverage note: 集合变化、锁内比较与新关联人拒绝已覆盖；同一事务成功提交的显式断言仍未创建，标为 `[ ]`。

#### Scenario: 关联人原样重放不触发重判

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::unchangedAssigneeSetDoesNotRejudge
  - [X] pandora_server/src/com/pandora/server/tests/TaskEditReviewMysqlTest.java::editingAssigneesReopensReview
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserServiceTest.java::replacesAssigneeSetAsAWhole
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserServiceTest.java::deduplicatesRepeatedAssignees
  - [ ] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::assigneeOrderOrDuplicateDoesNotRejudge
- Assertion scope: 同一集合原样重放保持进行中；关系层换序重放 `changed=false`，重复项被去重；任务层换序/重复的端到端状态断言尚未创建。
- Coverage note: 关系层换序/去重已覆盖；端到端任务状态断言标为 `[ ]`。

### Requirement: 关联人替换独立于任务内容写入

#### Scenario: 仅替换关联人不提交内容

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserServiceTest.java::relationWriteDoesNotChangeTaskStatus
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserServiceTest.java::replacesAssigneeSetAsAWhole
  - [X] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::assigneeChangeReopensReview
  - [X] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::assigneeChangesDoNotResubmitPendingOrRejectedTasks
  - [X] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::departmentHeadCanReplaceAssigneesThroughAssociation
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserApiTest.java::assigneesReadAndWrite
  - [X] pandora_server/src/com/pandora/server/tests/TaskEditReviewMysqlTest.java::editingAssigneesReopensReview
- Assertion scope: 关系层断言整组替换的关联人与 `changed`；任务层断言集合变化后的状态去向，待审核/已驳回不被隐式重开；`editingAssigneesReopensReview` 断言关联人端点不改写名称、详情、开始/截止时间；`departmentHeadCanReplaceAssigneesThroughAssociation` 断言有增改权限的关联人可整组替换；HTTP 层只断言关联人端点与响应字段。
- Coverage note: `relationWriteDoesNotChangeTaskStatus` 使用免审创建者，只证明最终仍为进行中，不能区分“未执行重判”与“重判后同值”；不能把它当作关系层无审核副作用的证明。内容/起止时间不变已由 `editingAssigneesReopensReview` 覆盖。

#### Scenario: 关联人写入不授予审核资格

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::associationDoesNotGrantCreatorCriterionActions
  - [X] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::creationQualificationCannotBeRaisedByAssignees
  - [X] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::topLevelTaskStaysInProgressWhenAssigneesChange
  - [X] pandora_server/src/com/pandora/server/tests/TaskEditReviewMysqlTest.java::editingAssigneesReopensReview
- Assertion scope: 成为关联人不能获得超出权限矩阵的编辑/审核资格：团队长在创建者准则下不能越权；部门老总经关联可获得增改权（见 `departmentHeadCanReplaceAssigneesThroughAssociation`）；同一次替换实际改变需要审核创建者的集合时仍按任务规则重判。
- Coverage note: 权限断言覆盖特定角色与准则，不把团队长负例外推为所有角色均不能获得编辑资格；状态断言由其他 rows 覆盖。

#### Scenario: 关联人变化后响应返回重判状态

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::assigneeChangeReopensReview
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserApiTest.java::assigneesReadAndWrite
  - [X] pandora_server/src/com/pandora/server/tests/TaskEditReviewMysqlTest.java::editingAssigneesReopensReview
- Assertion scope: 进行中任务集合实际变化且创建者需要审核时，服务层用例断言关联人与 `PENDING_REVIEW`；MySQL 用例断言返回状态、重放状态及关联人端点不改写名称/详情/起止时间；HTTP 用例使用预设响应，只断言接口形状与状态字段。
- Coverage note: HTTP 用例不能替代服务端重判；MySQL 用例未显式断言关联人集合，关联人字段由服务层用例补足；内容/起止时间不变已由 MySQL 用例断言。

### Requirement: 分阶段写入保留已成功阶段

#### Scenario: 内容与关联人分两次写入

- Test/check:
  - [X] pandora_actions/test/field/task_detail/task_detail_page_test.dart::部分成功如实说明内容已保存、关联人更新未完成
- Assertion scope: 客户端在内容阶段成功、关联人阶段失败时区分“内容已保存、关联人未完成”，不把整次保存报成未写入或整体成功；页面用例只检查提示、草稿入口与调用序列，未比较保存前后的关联人集合。
- Coverage note: 关联人保持第二阶段提交前集合尚未断言（fake 保留旧集合不能替代测试断言）；后端也没有单独的分阶段 API 集成测试。

#### Scenario: 第一步 2xx 后解析失败

- Test/check:
  - [X] pandora_actions/test/api_field/task_detail_api_test.dart::编辑内容 2xx 但响应无法解析：标明写入已发生且不再发写请求
  - [X] pandora_actions/test/api_field/task_detail_api_test.dart::重新提交 2xx 但响应无法解析：标明写入已发生且不再发关联人请求
- Assertion scope: 内容或重新提交返回 2xx 后即使响应无法解析，也按写入已发生处理，不报告数据未变更，且不自动重发写请求。

#### Scenario: 已关闭任务禁止关系编辑

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskClosedLifecycleTest.java::closedTaskRejectsAllLifecycleMutations
  - [X] pandora_server/src/com/pandora/server/tests/TaskClosedLifecycleSqliteTest.java::failedMutationsRollBackWithoutChangingTaskOrRelations
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserApiTest.java::closedTaskAssigneePutIsStateConflict
- Assertion scope: 已关闭任务关联人替换返回 `STATE_CONFLICT`，任务内容、状态与既有关系回滚不变，不触发重新提交或审核。

### Requirement: 本人关联任务查询最多返回十条

#### Scenario: 有效关联少于十条

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserServiceTest.java::homeReturnsFewerThanTenWhenFewerAreAssigned
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserServiceTest.java::deduplicatesRepeatedAssignees
- Assertion scope: 旧 `/assigned/home` 对不足十条的关联任务返回实际条数，不伪造或重复补足十项；重复关联按一条处理。
- Coverage note: “四项任务且其中一项重复输入”的组合没有在同一用例中构造，去重与不足十条分别断言。

#### Scenario: 待审核任务不被伪装进行中

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserServiceTest.java::homeKeepsPendingAndRejectedStatusesTruthful
- Assertion scope: 有关联且有查看权限的待审核任务如实返回 `PENDING_REVIEW`，不显示为进行中。

#### Scenario: 已驳回任务不被伪装已关闭

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserServiceTest.java::homeKeepsPendingAndRejectedStatusesTruthful
- Assertion scope: 已驳回任务如实返回 `REJECTED`，不显示为已关闭或已完成。

#### Scenario: 候选不受十条限制

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserServiceTest.java::candidatesPageThroughEverything
- Assertion scope: 超过十条的关联任务通过候选分页全部可达，不被旧 `/assigned/home` 的十条上限截断。

### Requirement: 首页公司十大任务按业务时区与截止时间读取

#### Scenario: 身份只取当前登录用户

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserApiTest.java::upcomingHomeUsesCurrentActorAndUnifiedEnvelope
- Assertion scope: 控制器不接收用户标识或分页参数，身份只从共享认证凭据解析；响应为统一 `ApiResponse<List<TaskSummaryResponse>>`。

#### Scenario: 业务时区跨日边界

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserServiceTest.java::upcomingHomeHonorsEastEightMidnightBoundary
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserServiceTest.java::upcomingHomeUsesBusinessDayStartNotCurrentInstant
- Assertion scope: 按 `+08:00` 业务日零点换算瞬时；前一天 23:59:59 排除，当天 00:00 与未来任务入选。

#### Scenario: 今天已过的时刻仍属于今天

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserServiceTest.java::upcomingHomeUsesBusinessDayStartNotCurrentInstant
- Assertion scope: 固定当天 10:00 时，当天 08:00 截止的进行中任务仍入选。

#### Scenario: 进行中按截止时间排序

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserServiceTest.java::upcomingHomeOnlyKeepsInProgressAndOrdersByDeadline
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserServiceTest.java::upcomingHomeFiltersStatusBeforeLimit
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserRepositoryContractTest.java::upcomingHomeQueriesFilterStatusBeforeOrderingByDeadline
  - [X] pandora_server/src/com/pandora/server/tests/TaskUpcomingHomeSqliteTest.java::filtersSortsAndLimitsInRealSql
- Assertion scope: 只返回 `IN_PROGRESS`，按截止时间升序、同截止时间按 id 升序；状态/权限过滤发生在截取前十条之前，SQL 中状态条件先于 `ORDER BY` 与 `LIMIT`。

#### Scenario: 超过十条先过滤排序再截断

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserServiceTest.java::upcomingHomeFiltersAndSortsBeforeLimit
  - [X] pandora_server/src/com/pandora/server/tests/TaskUpcomingHomeSqliteTest.java::filtersSortsAndLimitsInRealSql
- Assertion scope: 先排除昨日、删除、无权限与失效关联等不合格任务，再排序取最早十条；过滤后的结果不受先截断影响。

#### Scenario: 不足十条返回实际条数

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserServiceTest.java::upcomingHomeReturnsActualCountBelowLimit
- Assertion scope: 过滤后仅剩进行中任务时返回实际条数，不补足十条，也不拿其它状态补位。

#### Scenario: 无效关联、删除任务与无权限均排除

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserServiceTest.java::upcomingHomeOnlyKeepsActiveAssignedAndViewableTasks
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserServiceTest.java::upcomingHomeNeverIncludesUnassociatedTasks
  - [X] pandora_server/src/com/pandora/server/tests/TaskUpcomingHomeSqliteTest.java::filtersSortsAndLimitsInRealSql
- Assertion scope: 未关联、关联失效、任务逻辑删除、无查看权限与昨日任务均不出现在右上。

#### Scenario: 原左下接口语义不变

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserServiceTest.java::upcomingHomeOnlyKeepsInProgressAndOrdersByDeadline
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserRepositoryContractTest.java::assignedTaskQueriesReuseTaskOrdering
- Assertion scope: 旧 `/assigned/home` 仍返回全部状态并按进行中优先的四键排序；右上只返回按截止时间与 id 排序的进行中任务，两者互不改写。首页左下已改为 personal-top 名单。

### Requirement: 个人十大任务候选读取分页返回全量

#### Scenario: 候选超过十条

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserServiceTest.java::candidatesPageThroughEverything
- Assertion scope: 十五项可查看关联任务分页返回全部，不因个人名单上限只返回十条。

#### Scenario: 候选分页不重不漏

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserServiceTest.java::candidatesPageThroughEverything
  - [X] pandora_server/src/com/pandora/server/tests/TaskMergeCompositionMysqlTest.java::realModulesComposeAcrossOrganizationAndTasks
- Assertion scope: 各页 `total`、`last` 与条目数符合分页合同，页并集无重复、无遗漏；未重复读取同一页并比较有序结果，重复请求顺序稳定性未断言。
- Coverage note: 分页集合完整性已覆盖；重复请求顺序稳定性仍为缺口。

#### Scenario: 无权不入候选

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserServiceTest.java::unviewableAssignedTasksAreExcluded
  - [X] pandora_server/src/com/pandora/server/tests/TaskMergeCompositionMysqlTest.java::realModulesComposeAcrossOrganizationAndTasks
- Assertion scope: 有有效关联但无任务查看权限时，候选 `total` 不包含该任务；关系失效后候选也移除该任务。

### Requirement: 个人十大任务展示顺序存于任务—用户关系

#### Scenario: 顺序唯一与最多十条

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserServiceTest.java::rejectsMoreThanTenEntries
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserServiceTest.java::duplicateOrderWithinRequestIsValidationFailure
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserServiceTest.java::rejectsMalformedEntries
- Assertion scope: 超过十条、同次提交重复顺序、越界顺序与重复任务均被拒绝；超过十条时原名单保持不变。

#### Scenario: 空值不入选

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserServiceTest.java::cancelingDisplayKeepsTheRelation
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserServiceTest.java::selectsAndReordersPersonalTop
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserRelationBoundaryTest.java::replacePersonalTopAcceptsEmptyAndTenItemBoundaries
- Assertion scope: 只读取 `displayOrder` 非空的关系；取消展示后顺序为空，个人名单不再包含该任务。

#### Scenario: 换设备一致

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserServiceTest.java::selectsAndReordersPersonalTop
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserApiTest.java::personalTopReturnsOrderAndTask
- Assertion scope: 保存的顺序写回关系行并由后续读取按同一顺序返回；API 响应包含展示顺序与任务摘要。
- Coverage note: 现有测试在同一持久层实例内读回，未重启 JVM 或用第二台设备验证；跨设备一致性仍依赖关系表持久化。

### Requirement: 个人名单写入只改本人展示顺序

#### Scenario: 普通员工无任务编辑权也能选择

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserServiceTest.java::writingPersonalTopDoesNotRequireTaskEditPermission
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserApiTest.java::replacePersonalTopHandsEntriesToService
- Assertion scope: 只要本人有效关联且可查看即可入选；不要求任务编辑权，API 将完整条目交给服务层。

#### Scenario: 无查看权限不入名单

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserServiceTest.java::rejectsUnviewableTask
- Assertion scope: 有关联但无查看权限时返回 `FORBIDDEN`；该用例未比较失败后的原名单与顺序。
- Coverage note: 拒绝错误码已覆盖；失败后名单与顺序保持仍为缺口。

#### Scenario: 完整名单替换

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserServiceTest.java::replacementClearsOmittedPreferencesButKeepsAssociations
- Assertion scope: 新名单只保留乙并将乙置于第一时，甲的展示顺序清空，甲乙关联事实均保留。

#### Scenario: 冲突原子失败

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserServiceTest.java::duplicateOrderWithinRequestIsValidationFailure
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserServiceTest.java::rejectsMoreThanTenEntries
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserServiceTest.java::concurrentDisplayOrderConflictMapsToStateConflict
- Assertion scope: 重复顺序与超过十条均整次失败并保持原名单；并发顺序冲突映射为 `STATE_CONFLICT`，不冒成 500。
- Coverage note: 并发冲突用例只断言稳定错误码，没有在失败后再次读取并断言原名单逐项不变；原名单保持的强断言由重复顺序与超十条用例覆盖。

#### Scenario: 取消展示保留关联

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserServiceTest.java::cancelingDisplayKeepsTheRelation
- Assertion scope: 移出名单只清空展示顺序，关系行仍有效，关联事实保留。

#### Scenario: 关联失效清偏好

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserServiceTest.java::removingAssigneeClearsItsDisplayOrder
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserServiceTest.java::disabledRelationDisappearsFromPersonalTop
- Assertion scope: 移除关联或关系置失效时同一操作清空展示顺序；个人名单不再展示该任务。

### Requirement: 任务删除或查看资格丧失时关系联动失效

#### Scenario: 任务删除联动失效

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskClosedLifecycleSqliteTest.java::taskDeletionInvalidatesRelationsAndClearsDisplayOrder
  - [X] pandora_server/src/com/pandora/server/tests/RelationLifecycleSqliteTest.java::taskDeletionInvalidatesAndClearsOrder
- Assertion scope: 任务逻辑删除在同一事务停用全部有效关系并清空展示顺序；关系行与任务行保留，不做物理删除。

#### Scenario: 用户离职联动失效

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskRelationConcurrencyMysqlTest.java::replaceAssigneesAndDepartureDoNotDeadlockOrLeaveActiveRelation
- Assertion scope: 离职与关联替换并发时不死锁，提交后不留下已离职用户的有效 `task_user` 关系。
- Coverage note: 现有用例覆盖离职并发后的最终状态，没有单独断言离职事务内展示顺序清空；顺序清空由 `disableActiveByUserId` 的同一 SQL 与其他生命周期测试共同约束。

#### Scenario: 外部权限矩阵直接变更

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/RelationLifecycleSqliteTest.java::reconcileDisablesLostViewAndDoesNotRevive
  - [X] pandora_server/src/com/pandora/server/tests/TaskMergeCompositionMysqlTest.java::apiReadReconcilesCurrentUserAfterExternalMatrixChange
- Assertion scope: 应用外修改权限矩阵后，用户下一次业务读取前通过事务性重算真正停用失权关系并清空展示顺序，不只做读取过滤。

#### Scenario: 权限恢复不自动复活

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/RelationLifecycleSqliteTest.java::reconcileDisablesLostViewAndDoesNotRevive
  - [X] pandora_server/src/com/pandora/server/tests/TaskMergeCompositionMysqlTest.java::apiReadReconcilesCurrentUserAfterExternalMatrixChange
- Assertion scope: 恢复查看权限但不显式重新关联时，关系仍失效、展示顺序仍为空、个人名单仍不包含该任务。

#### Scenario: 显式重新关联可恢复

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/RelationLifecycleSqliteTest.java::reconcileDisablesLostViewAndDoesNotRevive
  - [X] pandora_server/src/com/pandora/server/tests/TaskMergeCompositionMysqlTest.java::apiReadReconcilesCurrentUserAfterExternalMatrixChange
- Assertion scope: 显式重新关联后同一关系行恢复有效，展示顺序初始为空，不恢复旧偏好。

### Requirement: 任务用户关系异常映射区分关联与展示偏好

#### Scenario: 关系失败按操作条件映射

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserApiTest.java::notFoundFamily
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserApiTest.java::forbiddenFamily
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserApiTest.java::stateConflictFamily
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserApiTest.java::validationFamily
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserApiTest.java::unexpectedIsInternalErrorWithoutLeaks
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserApiTest.java::moreThanTenEntriesIsRejectedBeforeService
- Assertion scope: 404、403、409、400、500 使用稳定 code 与统一响应体；缺字段、超十条等在进入服务层前被拦下；500 不泄露堆栈。

#### Scenario: 重复关联与重复展示顺序不同

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserServiceTest.java::deduplicatesRepeatedAssignees
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserServiceTest.java::duplicateOrderWithinRequestIsValidationFailure
- Assertion scope: 重复业务关联幂等成功；同次个人名单提交中的重复展示顺序返回 `VALIDATION_FAILED`，原名单保持。

#### Scenario: 并发写入冲突

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserServiceTest.java::concurrentDisplayOrderConflictMapsToStateConflict
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserApiTest.java::stateConflictFamily
- Assertion scope: `concurrentDisplayOrderConflictMapsToStateConflict` 注入顺序唯一约束冲突并断言 `STATE_CONFLICT`；HTTP 用例只验证预设异常映射。二者均未构造“关联在校验后失效”的交错，也未比较本次提交失败后的名单状态。
- Coverage note: 顺序冲突错误码与 HTTP 映射已覆盖；关联在校验后失效的交错及失败后名单保持仍为缺口。

#### Scenario: 个人选择不检查任务编辑权

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserServiceTest.java::writingPersonalTopDoesNotRequireTaskEditPermission
- Assertion scope: 普通员工选择本人有效关联且可查看的任务时不因缺少任务编辑权返回 `FORBIDDEN`，按个人名单合同保存。

## 2026-10-29 关闭审批补充验证

- 关闭申请进入 TO_BE_CLOSED，不记录完成时间；上级通过进入 CLOSED，驳回恢复 IN_PROGRESS。
- 待关闭不可编辑、替换关联人、修改标签、逻辑删除或重复申请；内容、关联和完成率口径保持一致。
- 首页审核提醒与总表筛选包含待关闭，前端 API 能解析新状态；统计网格支持五状态。
- 证据与运行限制见 `openspec/changes/add-task-close-review/verification.md`；MySQL 迁移与并发用例须在可用测试库执行，不以本地 SQLite 代替。

### Requirement: 待关闭任务关联保持且不可替换

#### Scenario: 待关闭替换关联人

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserServiceTest.java::toBeClosedTaskCannotReplaceAssignees
- Assertion scope: 待关闭任务替换关联人返回 409 STATE_CONFLICT，既有关系保持不变。
- Coverage note: 只覆盖服务层拒绝；关联人端点的 HTTP 409 映射未单独断言。

