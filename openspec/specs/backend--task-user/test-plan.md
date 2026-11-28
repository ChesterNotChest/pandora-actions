# backend--task-user Test Plan

Spec: [spec.md](spec.md)

## Current Mapping

### Requirement: 任务用户关系记录两端标识

#### Scenario: 两端可识别

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserTest/TaskUserServiceTest.java::queriesFromBothEndsAgree
- Assertion scope: 计划断言：能确定其任务、关联用户与来源，任务的创建者和当前负责人仍由任务记录表达，不把关联人当作负责人

### Requirement: 任务与用户的关联为多对多

#### Scenario: 关联独立存储

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserTest/TaskUserServiceTest.java::replacesAssigneeSetAsAWhole
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserTest/TaskUserServiceTest.java::queriesFromBothEndsAgree
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskServiceTest.java::creationWithAssigneesWritesRelations
- Assertion scope: 一项任务可同时关联多名用户，关系独立按任务—用户对写入；按任一端查询均能取得该关系。

#### Scenario: 一个任务多名关联人

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserTest/TaskUserServiceTest.java::replacesAssigneeSetAsAWhole
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserTest/TaskUserServiceTest.java::listingAssigneesRequiresViewPermission
- Assertion scope: 同一任务写入多名关联人后，关联人读取返回全部有效用户。
- Coverage note: 现有用例没有让多名关联人分别读取任务列表；单名关联人经关联获得可见性由 `associationGrantsViewOnTaskCreatedByHigherRole` 覆盖。

### Requirement: 任务用户关系键与查询

#### Scenario: 重复关联

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserTest/TaskUserServiceTest.java::deduplicatesRepeatedAssignees
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserTest/TaskUserServiceTest.java::reEnablesTheSameRelationRow
- Assertion scope: 同一用户重复提交按一条处理且幂等成功；重新关联复活原关系行，不产生第二条同键记录。

#### Scenario: 关联端不存在

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserTest/TaskUserServiceTest.java::rejectsUnknownAssignee
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserTest/TaskUserServiceTest.java::rejectsUnknownTask
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskServiceTest.java::creationWithUnknownAssigneeWritesNothing
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserTest/TaskUserForeignKeyMigrationMysqlTest.java::orphanTaskReferenceBlocksMigrationWithoutDeletingData
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserTest/TaskUserForeignKeyMigrationMysqlTest.java::orphanUserReferenceBlocksMigrationWithoutDeletingData
- Assertion scope: 应用层对未知任务/用户返回 `NOT_FOUND`，创建任务时关联端不存在不会留下半截任务；数据库层拒绝两端孤立引用并在迁移失败时保留原数据。

#### Scenario: 双向查询一致

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserTest/TaskUserServiceTest.java::queriesFromBothEndsAgree
- Assertion scope: 按任务查询与按用户查询得到同一批有效关系，不因查询方向改变归属事实。

### Requirement: 关联上级与跨部门用户不受组织同级限制

#### Scenario: 员工关联跨部门上级

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserTest/TaskUserServiceTest.java::associationGrantsViewOnTaskCreatedByHigherRole
  - [X] pandora_server/src/com/pandora/server/tests/integration/TaskMergeCompositionMysqlTest.java::realModulesComposeAcrossOrganizationAndTasks
- Assertion scope: 员工创建的待审核任务可关联更高职位用户，关联不自动通过审核；关联人按查看权限读取任务。
- Coverage note: 现有测试验证更高职位关联与审核状态保持，但没有显式构造“跨部门”组织关系；跨部门不复核职位/共同部门的拒绝路径仍缺独立断言。

### Requirement: 关系写入不能绕过任务审核

#### Scenario: 无权限修改关联

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserTest/TaskUserServiceTest.java::rejectsRelationWriteWithoutEditPermission
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserTest/TaskUserServiceTest.java::relationWriteDoesNotChangeTaskStatus
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserTest/TaskUserServiceTest.java::toBeClosedTaskCannotReplaceAssignees
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserTest/TaskUserRelationBoundaryTest.java::relationWriteReviewBoundary
- Assertion scope: 计划断言：拒绝变更，任务和已有关系均保持不变；有效关联人、审核人、历史创建人或管理员身份本身不放行

#### Scenario: 关联写入失败

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserTest/TaskUserServiceTest.java::rejectsRelationWriteWithoutEditPermission
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserTest/TaskUserServiceTest.java::relationWriteDoesNotChangeTaskStatus
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserTest/TaskUserServiceTest.java::toBeClosedTaskCannotReplaceAssignees
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserTest/TaskUserRelationBoundaryTest.java::relationWriteReviewBoundary
- Assertion scope: 计划断言：该次任务及关系创建整体失败，不留下只创建任务或部分关系的结果

#### Scenario: 关联人实际变化触发重判

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserTest/TaskUserServiceTest.java::rejectsRelationWriteWithoutEditPermission
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserTest/TaskUserServiceTest.java::relationWriteDoesNotChangeTaskStatus
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserTest/TaskUserServiceTest.java::toBeClosedTaskCannotReplaceAssignees
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserTest/TaskUserRelationBoundaryTest.java::relationWriteReviewBoundary
- Assertion scope: 计划断言：关联关系写入与任务状态重判在同一事务内完成；负责人本人是当前审核人则即时通过，否则进入待审核

#### Scenario: 关联人原样重放不触发重判

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserTest/TaskUserServiceTest.java::rejectsRelationWriteWithoutEditPermission
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserTest/TaskUserServiceTest.java::relationWriteDoesNotChangeTaskStatus
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserTest/TaskUserServiceTest.java::toBeClosedTaskCannotReplaceAssignees
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserTest/TaskUserRelationBoundaryTest.java::relationWriteReviewBoundary
- Assertion scope: 计划断言：按幂等成功处理，不触发任务重新判定，任务状态保持不变

### Requirement: 关联人替换独立于任务内容写入

#### Scenario: 仅替换关联人不提交内容

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserTest/TaskUserServiceTest.java::replacesAssigneeSetAsAWhole
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserTest/TaskUserServiceTest.java::relationWriteDoesNotChangeTaskStatus
- Assertion scope: 计划断言：只调用 `PUT /api/tasks/{taskId}/assignees`，返回状态由当前审核人解析决定，原样重放时保持提交前状态

#### Scenario: 关联人写入不授予审核资格

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserTest/TaskUserServiceTest.java::replacesAssigneeSetAsAWhole
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserTest/TaskUserServiceTest.java::relationWriteDoesNotChangeTaskStatus
- Assertion scope: 计划断言：该关联事实本身不授予审核或编辑资格；若同一次替换实际改变了进行中任务的关联人集合，任务状态按当前审核人规则重新判定，审核资格仍由动态审核人规则决定

#### Scenario: 关联人变化后响应返回重判状态

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserTest/TaskUserServiceTest.java::replacesAssigneeSetAsAWhole
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserTest/TaskUserServiceTest.java::relationWriteDoesNotChangeTaskStatus
- Assertion scope: 计划断言：响应返回更新后的关联人集合和 `PENDING_REVIEW` 状态，任务内容、部门、负责人与起止时间不被该请求改写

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
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskClosedLifecycleTest.java::closedTaskRejectsAllLifecycleMutations
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskClosedLifecycleSqliteTest.java::failedMutationsRollBackWithoutChangingTaskOrRelations
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserTest/TaskUserApiTest.java::closedTaskAssigneePutIsStateConflict
- Assertion scope: 已关闭任务关联人替换返回 `STATE_CONFLICT`，任务内容、状态与既有关系回滚不变，不触发重新提交或审核。

### Requirement: 本人关联任务查询最多返回十条

#### Scenario: 有效关联少于十条

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserTest/TaskUserServiceTest.java::homeReturnsFewerThanTenWhenFewerAreAssigned
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserTest/TaskUserServiceTest.java::deduplicatesRepeatedAssignees
- Assertion scope: 旧 `/assigned/home` 对不足十条的关联任务返回实际条数，不伪造或重复补足十项；重复关联按一条处理。
- Coverage note: “四项任务且其中一项重复输入”的组合没有在同一用例中构造，去重与不足十条分别断言。

#### Scenario: 待审核任务不被伪装进行中

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserTest/TaskUserServiceTest.java::homeKeepsPendingAndRejectedStatusesTruthful
- Assertion scope: 有关联且有查看权限的待审核任务如实返回 `PENDING_REVIEW`，不显示为进行中。

#### Scenario: 已驳回任务不被伪装已关闭

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserTest/TaskUserServiceTest.java::homeKeepsPendingAndRejectedStatusesTruthful
- Assertion scope: 已驳回任务如实返回 `REJECTED`，不显示为已关闭或已完成。

#### Scenario: 候选不受十条限制

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserTest/TaskUserServiceTest.java::candidatesPageThroughEverything
- Assertion scope: 超过十条的关联任务通过候选分页全部可达，不被旧 `/assigned/home` 的十条上限截断。

### Requirement: 首页公司十大任务按业务时区与截止时间读取

#### Scenario: 身份只取当前登录用户

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskUpcomingHomeSqliteTest.java::filtersSortsAndLimitsInRealSql
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserTest/TaskUserServiceTest.java::upcomingHomeOnlyKeepsInProgressAndOrdersByDeadline
- Assertion scope: 计划断言：服务端按凭据解析当前用户并只查询该用户的有效关联，忽略任何客户端自报用户标识

#### Scenario: 业务时区跨日边界

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserTest/TaskUserServiceTest.java::upcomingHomeHonorsEastEightMidnightBoundary
- Assertion scope: 计划断言：十五日任务被排除，十六日零点与十七日任务入选

#### Scenario: 今天已过的时刻仍属于今天

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserTest/TaskUserServiceTest.java::upcomingHomeUsesBusinessDayStartNotCurrentInstant
- Assertion scope: 计划断言：该任务仍出现在公司十大任务中，不因时刻已过被排除

#### Scenario: 进行中按截止时间排序

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserTest/TaskUserServiceTest.java::upcomingHomeOnlyKeepsInProgressAndOrdersByDeadline
- Assertion scope: 计划断言：只返回进行中任务，按截止时间与 id 排序；状态筛选发生在截取前十条之前

#### Scenario: 超过十条先过滤排序再截断

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserTest/TaskUserServiceTest.java::upcomingHomeFiltersAndSortsBeforeLimit
- Assertion scope: 计划断言：先排除不合格任务并排序，再返回最早的十条，不因先截断而漏掉合格任务

#### Scenario: 不足十条返回实际条数

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserTest/TaskUserServiceTest.java::upcomingHomeReturnsActualCountBelowLimit
- Assertion scope: 计划断言：返回两条真实任务，不补足十条

#### Scenario: 无效关联、删除任务与无权限均排除

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserTest/TaskUserServiceTest.java::upcomingHomeOnlyKeepsActiveAssignedAndViewableTasks
- Assertion scope: 计划断言：这些任务均不出现在公司十大任务中

#### Scenario: 原左下接口语义不变

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserTest/TaskUserServiceTest.java::homeKeepsPendingAndRejectedStatusesTruthful
- Assertion scope: 计划断言：旧接口仍按四键排序返回本人关联任务，右上仅返回按截止时间与 id 排序的进行中任务；首页左下使用本人手选名单

### Requirement: 个人十大任务候选读取分页返回全量

#### Scenario: 候选超过十条

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserTest/TaskUserServiceTest.java::candidatesPageThroughEverything
- Assertion scope: 十五项可查看关联任务分页返回全部，不因个人名单上限只返回十条。

#### Scenario: 候选分页不重不漏

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserTest/TaskUserServiceTest.java::candidatesPageThroughEverything
  - [X] pandora_server/src/com/pandora/server/tests/integration/TaskMergeCompositionMysqlTest.java::realModulesComposeAcrossOrganizationAndTasks
- Assertion scope: 各页 `total`、`last` 与条目数符合分页合同，页并集无重复、无遗漏；未重复读取同一页并比较有序结果，重复请求顺序稳定性未断言。
- Coverage note: 分页集合完整性已覆盖；重复请求顺序稳定性仍为缺口。

#### Scenario: 无权不入候选

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserTest/TaskUserServiceTest.java::unviewableAssignedTasksAreExcluded
  - [X] pandora_server/src/com/pandora/server/tests/integration/TaskMergeCompositionMysqlTest.java::realModulesComposeAcrossOrganizationAndTasks
- Assertion scope: 有有效关联但无任务查看权限时，候选 `total` 不包含该任务；关系失效后候选也移除该任务。

### Requirement: 个人十大任务展示顺序存于任务—用户关系

#### Scenario: 顺序唯一与最多十条

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserTest/TaskUserServiceTest.java::rejectsMoreThanTenEntries
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserTest/TaskUserServiceTest.java::duplicateOrderWithinRequestIsValidationFailure
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserTest/TaskUserServiceTest.java::rejectsMalformedEntries
- Assertion scope: 超过十条、同次提交重复顺序、越界顺序与重复任务均被拒绝；超过十条时原名单保持不变。

#### Scenario: 空值不入选

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserTest/TaskUserServiceTest.java::cancelingDisplayKeepsTheRelation
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserTest/TaskUserServiceTest.java::selectsAndReordersPersonalTop
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserTest/TaskUserRelationBoundaryTest.java::replacePersonalTopAcceptsEmptyAndTenItemBoundaries
- Assertion scope: 只读取 `displayOrder` 非空的关系；取消展示后顺序为空，个人名单不再包含该任务。

#### Scenario: 换设备一致

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserTest/TaskUserServiceTest.java::selectsAndReordersPersonalTop
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserTest/TaskUserApiTest.java::personalTopReturnsOrderAndTask
- Assertion scope: 保存的顺序写回关系行并由后续读取按同一顺序返回；API 响应包含展示顺序与任务摘要。
- Coverage note: 现有测试在同一持久层实例内读回，未重启 JVM 或用第二台设备验证；跨设备一致性仍依赖关系表持久化。

### Requirement: 个人名单写入只改本人展示顺序

#### Scenario: 普通员工无任务编辑权也能选择

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserTest/TaskUserServiceTest.java::writingPersonalTopDoesNotRequireTaskEditPermission
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserTest/TaskUserApiTest.java::replacePersonalTopHandsEntriesToService
- Assertion scope: 只要本人有效关联且可查看即可入选；不要求任务编辑权，API 将完整条目交给服务层。

#### Scenario: 无查看权限不入名单

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserTest/TaskUserServiceTest.java::rejectsUnviewableTask
- Assertion scope: 有关联但无查看权限时返回 `FORBIDDEN`；该用例未比较失败后的原名单与顺序。
- Coverage note: 拒绝错误码已覆盖；失败后名单与顺序保持仍为缺口。

#### Scenario: 完整名单替换

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserTest/TaskUserServiceTest.java::replacementClearsOmittedPreferencesButKeepsAssociations
- Assertion scope: 新名单只保留乙并将乙置于第一时，甲的展示顺序清空，甲乙关联事实均保留。

#### Scenario: 冲突原子失败

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserTest/TaskUserServiceTest.java::duplicateOrderWithinRequestIsValidationFailure
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserTest/TaskUserServiceTest.java::rejectsMoreThanTenEntries
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserTest/TaskUserServiceTest.java::concurrentDisplayOrderConflictMapsToStateConflict
- Assertion scope: 重复顺序与超过十条均整次失败并保持原名单；并发顺序冲突映射为 `STATE_CONFLICT`，不冒成 500。
- Coverage note: 并发冲突用例只断言稳定错误码，没有在失败后再次读取并断言原名单逐项不变；原名单保持的强断言由重复顺序与超十条用例覆盖。

#### Scenario: 取消展示保留关联

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserTest/TaskUserServiceTest.java::cancelingDisplayKeepsTheRelation
- Assertion scope: 移出名单只清空展示顺序，关系行仍有效，关联事实保留。

#### Scenario: 关联失效清偏好

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserTest/TaskUserServiceTest.java::removingAssigneeClearsItsDisplayOrder
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserTest/TaskUserServiceTest.java::disabledRelationDisappearsFromPersonalTop
- Assertion scope: 移除关联或关系置失效时同一操作清空展示顺序；个人名单不再展示该任务。

### Requirement: 任务用户关系异常映射区分关联与展示偏好

#### Scenario: 关系失败按操作条件映射

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserTest/TaskUserApiTest.java::notFoundFamily
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserTest/TaskUserApiTest.java::forbiddenFamily
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserTest/TaskUserApiTest.java::stateConflictFamily
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserTest/TaskUserApiTest.java::validationFamily
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserTest/TaskUserApiTest.java::unexpectedIsInternalErrorWithoutLeaks
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserTest/TaskUserApiTest.java::moreThanTenEntriesIsRejectedBeforeService
- Assertion scope: 404、403、409、400、500 使用稳定 code 与统一响应体；缺字段、超十条等在进入服务层前被拦下；500 不泄露堆栈。

#### Scenario: 重复关联与重复展示顺序不同

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserTest/TaskUserServiceTest.java::deduplicatesRepeatedAssignees
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserTest/TaskUserServiceTest.java::duplicateOrderWithinRequestIsValidationFailure
- Assertion scope: 重复业务关联幂等成功；同次个人名单提交中的重复展示顺序返回 `VALIDATION_FAILED`，原名单保持。

#### Scenario: 并发写入冲突

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserTest/TaskUserServiceTest.java::concurrentDisplayOrderConflictMapsToStateConflict
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserTest/TaskUserApiTest.java::stateConflictFamily
- Assertion scope: `concurrentDisplayOrderConflictMapsToStateConflict` 注入顺序唯一约束冲突并断言 `STATE_CONFLICT`；HTTP 用例只验证预设异常映射。二者均未构造“关联在校验后失效”的交错，也未比较本次提交失败后的名单状态。
- Coverage note: 顺序冲突错误码与 HTTP 映射已覆盖；关联在校验后失效的交错及失败后名单保持仍为缺口。

#### Scenario: 个人选择不检查任务编辑权

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserTest/TaskUserServiceTest.java::writingPersonalTopDoesNotRequireTaskEditPermission
- Assertion scope: 普通员工选择本人有效关联且可查看的任务时不因缺少任务编辑权返回 `FORBIDDEN`，按个人名单合同保存。

## 2026-10-29 关闭审批补充验证

- 关闭申请进入 TO_BE_CLOSED，不记录完成时间；上级通过进入 CLOSED，驳回恢复 IN_PROGRESS。
- 待关闭不可编辑、替换关联人、修改标签、逻辑删除或重复申请；内容、关联和完成率口径保持一致。
- 首页审核提醒与总表筛选包含待关闭，前端 API 能解析新状态；统计网格支持五状态。
- 证据与运行限制见 `openspec/changes/add-task-close-review/verification.md`；MySQL 迁移与并发用例须在可用测试库执行，不以本地 SQLite 代替。

### Requirement: 待验收与已完成任务仅在人工入口禁止关联替换

#### Scenario: 待关闭替换关联人

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserTest/TaskUserServiceTest.java::toBeClosedTaskCannotReplaceAssignees
- Assertion scope: 计划断言：返回状态冲突，关联人与顺序保持不变；待验收的系统顺延不写关联；已完成跳过顺延；归档不插入管理员关联，任务不进入普通 getter

### Requirement: 任务完成与人事变化不删除关联

#### Scenario: 任务完成保留关联与顺序

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserTest/TaskUserRelationBoundaryTest.java::completionPreservesAssociationsAndOrder
- Assertion scope: 计划断言：原任务、全部关联及 displayOrder 保留，负责人固定为完成时值；按现有权限和状态筛选读取，不额外停用关系

#### Scenario: 用户离职联动失效

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/integration/OrganizationTaskNotificationSqliteTest.java::departureRestorePoolTeamDisableAndCompletedBoundary
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserTest/TaskUserServiceTest.java::completionTeamDisableLeaveAndReadDoNotClearDisplayOrders
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserTest/TaskUserServiceTest.java::explicitRemovalDoesNotReactivateOnPersonnelChange
- Assertion scope: 计划断言：其任务关系行与展示顺序保留，但该用户不再因关系取得查看或编辑权；任务按负责人有效性判断是否触发顺延，关联人不自动接替负责人

#### Scenario: 外部权限矩阵直接变更

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserTest/TaskUserServiceTest.java::retainedAssociationRegainsEligibilityWithoutReassignment
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserTest/TaskUserServiceTest.java::explicitRemovalDoesNotReactivateOnPersonnelChange
- Assertion scope: 计划断言：系统在受影响用户下一次业务读取前按当前事实重新判定，不依赖关系行上的静态失效标记，也不承诺外部 SQL 修改后立即同事务触发

#### Scenario: 保留关联随当前资格恢复

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/integration/TaskPersonnelBusinessPathsMysqlTest.java::ordinaryAssociationMovedToAnotherDepartmentDoesNotGrantNewAnchorButRestoresOnReturn
  - [X] pandora_server/src/com/pandora/server/tests/integration/TaskPersonnelBusinessPathsMysqlTest.java::responsibleRestoreKeepsPasswordPoolAndAssociationWithoutReclaiming
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserTest/TaskUserServiceTest.java::retainedAssociationRegainsEligibilityWithoutReassignment
- Assertion scope: 计划断言：既有关系与顺序继续生效，无须重新关联；只恢复该关联提供的查看锚点，不恢复已顺延的任务负责人或编辑权 真实业务路径补充：普通关联跨部门或离职失效，返回原部门后原行恢复查看资格，关联行仍恰好一条，不恢复任务维护权。

#### Scenario: 显式移除不因人事恢复

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserTest/TaskUserServiceTest.java::explicitRemovalDoesNotReactivateOnPersonnelChange
- Assertion scope: 计划断言：已显式失效的关联不自动恢复；若无其他有效查看锚点，须由当前负责人在可编辑状态下显式重新关联

#### Scenario: 显式重新关联可恢复

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserTest/TaskUserServiceTest.java::reEnablesTheSameRelationRow
- Assertion scope: 计划断言：同一被显式移除的关系行可恢复，展示顺序初始为空；归档任务因普通 getter 排除而不能重新关联；此操作不改变任务负责人

### Requirement: 任务关联人只读且负责人顺延不写关联

#### Scenario: 关联人不能编辑

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/integration/TaskPersonnelBusinessPathsMysqlTest.java::ordinaryAssociationMovedToAnotherDepartmentDoesNotGrantNewAnchorButRestoresOnReturn
  - [X] pandora_server/src/com/pandora/server/tests/integration/TaskPersonnelBusinessPathsMysqlTest.java::responsibleRestoreKeepsPasswordPoolAndAssociationWithoutReclaiming
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskPermissionTest.java::assigneeReadOnlyNoEdit
  - [X] pandora_server/src/com/pandora/server/tests/TaskHistoryTest/TaskHistoryMysqlTest.java::responsibleSuccessionAppendsExactlyOneVersion
  - [X] pandora_server/src/com/pandora/server/tests/TaskHistoryTest/TaskHistoryMysqlTest.java::responsibleSuccessionFallsBackToFounderAndFailureRollsBack
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskReviewTest.java::resubmitAfterSuccessionToFounderUsesCurrentOwnerSelfReview
- Assertion scope: 计划断言：服务端按当前唯一维护主体拒绝，任务、关联与通知不变 真实业务路径补充：当前关联人以及复职后恢复普通关联的原负责人都能查看但编辑被拒绝，负责人字段不被夺回。

#### Scenario: 跨部门关联不产生查看路径

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/integration/TaskPersonnelBusinessPathsMysqlTest.java::ordinaryAssociationMovedToAnotherDepartmentDoesNotGrantNewAnchorButRestoresOnReturn
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskPermissionTest.java::assigneeReadOnlyNoEdit
  - [X] pandora_server/src/com/pandora/server/tests/TaskHistoryTest/TaskHistoryMysqlTest.java::responsibleSuccessionAppendsExactlyOneVersion
  - [X] pandora_server/src/com/pandora/server/tests/TaskHistoryTest/TaskHistoryMysqlTest.java::responsibleSuccessionFallsBackToFounderAndFailureRollsBack
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskReviewTest.java::resubmitAfterSuccessionToFounderUsesCurrentOwnerSelfReview
- Assertion scope: 计划断言：关系行按显式关联合同保留，但该关联身份不增加查看锚点；若该用户另为有效负责人或另有部门组织锚点，仍可按独立锚点查看 真实业务路径补充：关联人调往他部门并成为团队长，本人与新下属仍不能查看原任务；回原部门后仅普通关联恢复查看，任务负责人不变。

#### Scenario: 顺延不新增普通关联

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskPermissionTest.java::assigneeReadOnlyNoEdit
  - [X] pandora_server/src/com/pandora/server/tests/TaskHistoryTest/TaskHistoryMysqlTest.java::responsibleSuccessionAppendsExactlyOneVersion
  - [X] pandora_server/src/com/pandora/server/tests/TaskHistoryTest/TaskHistoryMysqlTest.java::responsibleSuccessionFallsBackToFounderAndFailureRollsBack
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskReviewTest.java::resubmitAfterSuccessionToFounderUsesCurrentOwnerSelfReview
- Assertion scope: 计划断言：不新增普通 `task_user` 行，原有关系不变；查看权只来自新负责人人员锚点和部门组织锚点

#### Scenario: 创建人历史关联不授权

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskPermissionTest.java::assigneeReadOnlyNoEdit
  - [X] pandora_server/src/com/pandora/server/tests/TaskHistoryTest/TaskHistoryMysqlTest.java::responsibleSuccessionAppendsExactlyOneVersion
  - [X] pandora_server/src/com/pandora/server/tests/TaskHistoryTest/TaskHistoryMysqlTest.java::responsibleSuccessionFallsBackToFounderAndFailureRollsBack
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskReviewTest.java::resubmitAfterSuccessionToFounderUsesCurrentOwnerSelfReview
- Assertion scope: 计划断言：不被视为当前有效关联人，不自动补回关系，不因历史关联获得查看/编辑

#### Scenario: 原负责人返回不恢复维护身份

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/integration/TaskPersonnelBusinessPathsMysqlTest.java::restoredResponsibleWithoutAssociationNeedsNormalAssigneeMaintenance
  - [X] pandora_server/src/com/pandora/server/tests/integration/TaskPersonnelBusinessPathsMysqlTest.java::responsibleRestoreKeepsPasswordPoolAndAssociationWithoutReclaiming
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskReviewTest.java::resubmitAfterSuccessionToFounderUsesCurrentOwnerSelfReview
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserTest/TaskUserServiceTest.java::retainedAssociationRegainsEligibilityWithoutReassignment
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserTest/TaskUserServiceTest.java::explicitRemovalDoesNotReactivateOnPersonnelChange
- Assertion scope: 计划断言：不恢复原负责人身份，也不自动新增其关联；当前负责人可在任务可编辑时手动将其加入关联人，加入后仅提供查看锚点 真实业务路径补充：离职、复职、回原部门完整流程中负责人保持接任者，保留的普通关联恢复查看而不重复添加，原负责人编辑仍被拒绝。 真实业务路径补充：原本无普通关联的负责人离职顺延、复职回原部门后不能读写旧任务，当前负责人正常添加普通关联后只恢复查看，负责人仍为接任者。

### Requirement: 归档关联保留且仅由独立只读查询访问

#### Scenario: 归档任务关联不可写

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskClosedLifecycleSqliteTest.java::archivedTaskPreservesExistingRelationsAndRejectsWrites
- Assertion scope: 计划断言：普通 getter 不返回该任务，各写操作均不执行，原关联行/disabled保持不变；归档时 display_order 已清空，写操作不恢复；不新增个人偏好专用的归档授权分支
- Coverage note: TaskClosedLifecycleSqliteTest::archivedTaskPreservesExistingRelationsAndRejectsWrites 已改真实 DepartmentService 路径，断言关联行/disabled 保留、display_order 为 NULL，并保留拒绝写/只读断言。

#### Scenario: 归档不建立管理员关联

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/integration/TaskPersonnelBusinessPathsMysqlTest.java::departmentArchiveFreezesActiveAndClosedTasksAndClearsPersonalTop
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskClosedLifecycleSqliteTest.java::archivedTaskOnlyUsesAdministratorReadProjection
- Assertion scope: 计划断言：task_user 行数、用户集合、来源及 disabled 完全不因归档改变；仅该部门任务 display_order 在归档事务置空；不插入管理员行，管理员只读访问不依赖 task_user 关系 真实业务路径补充：管理员从归档入口查阅前后普通关联快照保持，不补管理员关联，也不改写原关联 disabled。
- Coverage note: 归档不建立管理员行；清序保留关系行/disabled 由 TaskClosedLifecycleSqliteTest::archivedTaskClearsDisplayOrdersButKeepsRelations 覆盖。

#### Scenario: 管理员只读不补普通关联

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskClosedLifecycleSqliteTest.java::archivedTaskOnlyUsesAdministratorReadProjection
- Assertion scope: 计划断言：仅通过独立归档 getter 读取既有关联及历史，不调用关联写入、顺延或通知工作

#### Scenario: 归档清空并释放个人顺序

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/integration/TaskPersonnelBusinessPathsMysqlTest.java::departmentArchiveFreezesActiveAndClosedTasksAndClearsPersonalTop
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskArchiveWriteSerializationMysqlTest.java::departmentArchiveClearsDisplayOrdersAndFreesSlots
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserTest/TaskUserServiceTest.java::archiveCleanupKeepsRowsAndReleasesUniqueSlots
- Assertion scope: 计划断言：部门归档事务清空本部门全部任务非空 task_user.display_order，释放 1..10；task_user 行、disabled、任务、历史、审核与通知保持，顺序位可由新活跃任务复用；既有手工名单替换/显式解除关联的正常清 order 路径不变 真实业务路径补充：通过真实个人名单接口置入后，部门归档清空 display_order 且名单移出任务，原普通关联行仍保留。
- Coverage note: 已执行：TaskArchiveWriteSerializationMysqlTest::departmentArchiveClearsDisplayOrdersAndFreesSlots、TaskUserServiceTest::archiveCleanupKeepsRowsAndReleasesUniqueSlots。TaskUser 生命周期测试只在组织 facts 变化后调用 B 读取，不是完整 A 离职/团队写入口。

#### Scenario: 归档清序仅限部门归档且失败回滚

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskArchiveWriteSerializationMysqlTest.java::departmentArchiveOrderCleanupRollsBackAndIsIdempotent
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserTest/TaskUserServiceTest.java::completionTeamDisableLeaveAndReadDoNotClearDisplayOrders
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskClosedLifecycleSqliteTest.java::archivedTaskClearsDisplayOrdersButKeepsRelationsRollback
- Assertion scope: 计划断言：清序在部门归档同一事务/既有部门锁内完成，失败整体回滚；重复归档幂等；完成、团队停用/删除、离职/调岗、普通读取均不清个人顺序，不改任务、历史、审核或通知；既有手工名单替换/显式解除关联正常清 order 不受影响
- Coverage note: 已执行：TaskArchiveWriteSerializationMysqlTest::departmentArchiveOrderCleanupRollsBackAndIsIdempotent、TaskUserServiceTest::completionTeamDisableLeaveAndReadDoNotClearDisplayOrders。未覆盖完整 A 写入口或全链。 同时由 TaskClosedLifecycleSqliteTest::archivedTaskClearsDisplayOrdersButKeepsRelationsRollback 覆盖 SQLite 真实回滚。
