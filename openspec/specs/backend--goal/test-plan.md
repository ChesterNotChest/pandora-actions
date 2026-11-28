# backend--goal Test Plan

Spec: [spec.md](spec.md)

## Current Mapping

### Requirement: 目标记录原文创建者编辑时间和状态

#### Scenario: 目标内容可识别

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/GoalTest/GoalServiceUnitTest.java::readingReturnsIdentityContentCreatorTimeAndState`
- Assertion scope: 读取目标时返回 id、原文、创建者、编辑时间与进行中状态。

#### Scenario: 创建者不存在

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/GoalTest/GoalServiceBoundaryTest.java::createRejectsMissingCreatorBeforeWritingAndAcceptsExistingCreator`
  - [X] `pandora_server/src/com/pandora/server/tests/GoalTest/GoalMysqlTest.java::createRejectsUnknownCreatorWithoutPersistingOrphanGoal`
- Assertion scope: 生产装配下 `GoalService.create` 在写入前通过 `UserFacts.exists` 校验创建者；不存在返回 `NOT_FOUND` 且不调用 `goals.save`。真实 MySQL 用例用不存在的 creator id 调用服务，确认目标行数不变、不生成孤立目标；存在创建者时仍成功创建。
- Coverage note: 认证入口 `PermissionService.currentActor` 已经过 `UserFactsPort.find` 只返回在职用户，正常 HTTP 路径在进入目标服务前就会以 401 拒绝失效/停用身份；本次补的是服务层独立校验，防止直接服务调用绕过认证入口。`GoalService` 只保留必需 `UserFacts` 的单一构造器，没有跳过校验的旁路。未新增数据库外键：用户生命周期是逻辑停用、正常应用路径不物理删除用户；若要求抵御库外硬删除的绝对并发保证，需要另行授权的 schema 变更。

#### Scenario: 状态取值受两态约束

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/GoalTest/GoalMysqlTest.java::goalStateIsRestrictedToTwoValuesByDatabase`
  - [X] `pandora_server/src/com/pandora/server/tests/GoalTest/GoalMysqlTest.java::httpUsesTrustedIdentityAndRejectsInvalidRequestsWithoutMutation`
- Assertion scope: 数据库 CHECK 约束拒绝 `CLOSED` 等两态外状态且原记录保持；HTTP 对非法 `state` 参数返回 400。公开写接口不接收状态字段，状态只由创建/归档路径设置。

### Requirement: 目标编辑保留身份并记录时间

#### Scenario: 修改原文

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/GoalTest/GoalServiceUnitTest.java::editChangesContentAndTimeButPreservesIdentity`
- Assertion scope: 修改目标原文后编辑时间更新，id、创建者与状态不变。

#### Scenario: 归档目标

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/GoalTest/GoalServiceUnitTest.java::archivePreservesGoalIdentityAndCompactsConfiguredSlots`
- Assertion scope: 归档后状态、编辑时间更新，目标 id、原文与创建者保持不变。

#### Scenario: 修改失败

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/GoalTest/GoalServiceUnitTest.java::rejectedEditLeavesExistingGoalUnchanged`
  - [X] `pandora_server/src/com/pandora/server/tests/GoalTest/GoalMysqlTest.java::httpUsesTrustedIdentityAndRejectsInvalidRequestsWithoutMutation`
- Assertion scope: 空白原文被拒绝且既有目标不变；HTTP 空白内容返回 400，原目标保持不变。

### Requirement: 已归档目标退出未结束集合并与展示配置同事务生效

#### Scenario: 归档后不在未结束集合

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/GoalTest/GoalMysqlTest.java::permissionsIdentityStateAndLogicalDeletion`
  - [X] `pandora_server/src/com/pandora/server/tests/GoalTest/GoalMysqlTest.java::stableDatabasePaginationAndFiltering`
- Assertion scope: 归档后 `ARCHIVED` 集合包含该目标、`IN_PROGRESS` 集合不包含；逻辑删除后默认集合不再包含；数据库分页的 `ARCHIVED` 过滤只返回已归档目标。

#### Scenario: 归档与展示配置一致

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/GoalTest/GoalMysqlTest.java::competingArchiveAndConfigurationCannotLeaveArchivedReference`
  - [X] `pandora_server/src/com/pandora/server/tests/GoalTest/GoalMysqlTest.java::orderedConfigurationValidationAndCompaction`
- Assertion scope: 并发归档与配置只有一个成功（另一个 409）；成功后主页 revision 前进且不残留已归档引用；归档会压实槽位但不自动补入其它目标。

### Requirement: 目标读写采用目标资源权限

#### Scenario: 普通员工读取

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/GoalTest/GoalMysqlTest.java::permissionsIdentityStateAndLogicalDeletion`
- Assertion scope: 五种职位均可读取目标，员工可读取已归档目标。

#### Scenario: 创始人编辑

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/GoalTest/GoalMysqlTest.java::permissionsIdentityStateAndLogicalDeletion`
- Assertion scope: 创始人编辑成功且创建者保持不变。

#### Scenario: 老总编辑

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/GoalTest/GoalMysqlTest.java::permissionsIdentityStateAndLogicalDeletion`
- Assertion scope: 部门老总、团队长和员工编辑、归档、逻辑删除、创建均返回 403，原记录不变。

#### Scenario: 查看与增改分开判定

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/GoalTest/GoalServiceUnitTest.java::viewAndEditPermissionsAreIndependent`
  - [X] `pandora_server/src/com/pandora/server/tests/GoalTest/GoalFirstLoginAuthorizationTest.java::firstEmployeeLoginStillCannotEditEvenWithForgedRoleHeader`
  - [X] `pandora_server/src/com/pandora/server/tests/GoalTest/GoalMysqlTest.java::permissionsIdentityStateAndLogicalDeletion`
- Assertion scope: 同一操作者查看成功，但编辑/归档/逻辑删除/主页配置均 403，且不进入锁或写路径；首次登录员工伪造 `X-Role: ADMIN` 仍被 `goal` 的 `stp:edit` 配置拒绝，不访问目标仓储；MySQL 用例覆盖五职位查看、管理员/创始人编辑、其他职位写入被拒。

### Requirement: 公司十大动向使用目标记录

#### Scenario: 编辑大动向内容

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/GoalTest/GoalMysqlTest.java::goalWritesDoNotTouchTaskTables`
- Assertion scope: 目标创建、修改、归档前后 `task` 与 `task_user` 行数不变，变动只落在目标记录。

#### Scenario: 设置公司十大目标

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/GoalTest/GoalServiceBoundaryTest.java::configureEmptyAndTenItemBoundariesSucceed`
  - [X] `pandora_server/src/com/pandora/server/tests/GoalTest/GoalMysqlTest.java::orderedConfigurationValidationAndCompaction`
- Assertion scope: 指定顺序保存到独立主页槽位（10 个位置），目标记录本身不承载首页标记或顺序字段；配置条数 `0/1/5/9/10` 均成功并按序占位，重复、超量、不存在目标被拒。

#### Scenario: 已归档或删除目标不自动补位

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/GoalTest/GoalServiceUnitTest.java::archivePreservesGoalIdentityAndCompactsConfiguredSlots`
  - [X] `pandora_server/src/com/pandora/server/tests/GoalTest/GoalServiceUnitTest.java::disablingConfiguredGoalCompactsWithoutSelectingReplacement`
  - [X] `pandora_server/src/com/pandora/server/tests/GoalTest/GoalMysqlTest.java::orderedConfigurationValidationAndCompaction`
- Assertion scope: 归档或逻辑删除已配置目标后，后续槽位前移，其余槽位清空且不自动补位；数据库测试核对最终展示列表。

### Requirement: 目标集合读取与目标数计数

#### Scenario: 归档仍计入目标数

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/GoalTest/GoalMysqlTest.java::permissionsIdentityStateAndLogicalDeletion`
- Assertion scope: 归档前后目标总数相同；逻辑删除后才减少。

#### Scenario: 逻辑删除与空集合

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/GoalTest/GoalServiceUnitTest.java::emptyGoalCollectionReturnsZeroAndAnEmptyLastPage`
  - [X] `pandora_server/src/com/pandora/server/tests/GoalTest/GoalMysqlTest.java::permissionsIdentityStateAndLogicalDeletion`
- Assertion scope: 空集合返回零与空末页；数据库测试断言逻辑删除后数量减少且详情不可读。
- Coverage note: 真实数据库在完全没有目标时的成功空集合仍无专测；单元用例覆盖 zero/空末页。

#### Scenario: 集合分页稳定

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/GoalTest/GoalServiceUnitTest.java::pageRejectsNegativePageAndOutOfRangeSize`
  - [X] `pandora_server/src/com/pandora/server/tests/GoalTest/GoalServiceBoundaryTest.java::pageRejectsOperationWithoutViewPermissionBeforeCounting`
  - [X] `pandora_server/src/com/pandora/server/tests/GoalTest/GoalServiceUnitTest.java::pageAcceptsBoundarySizesAndEmptyTotal`
  - [X] `pandora_server/src/com/pandora/server/tests/GoalTest/GoalServiceUnitTest.java::pageSendsFivePointSizesToRepositoryAndComputesExactLastPage`
  - [X] `pandora_server/src/com/pandora/server/tests/GoalTest/GoalServiceUnitTest.java::pageUsesStateFilterAndMarksExactLastBoundary`
  - [X] `pandora_server/src/com/pandora/server/tests/GoalTest/GoalServiceUnitTest.java::pageReturnsEmptyBeyondLastPageWithoutQueryingRepository`
  - [X] `pandora_server/src/com/pandora/server/tests/GoalTest/GoalMysqlTest.java::stableDatabasePaginationAndFiltering`
- Assertion scope: `page<0`、`size<1`/`size>100` 返回 400 且不查仓储；`size=1/2/50/99/100` 五点均接受并原样传给 `PageRequest`，空集合返回 total=0、空 items、last=true；超出末页返回空 items、保留 total、last=true 且不再查仓储；精确末页 last=true；state 过滤传入 count/page；数据库连续读取顺序一致、跨页不重不漏。

### Requirement: 目标业务异常按统一错误族映射

#### Scenario: 目标失败按操作条件映射

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/GoalTest/GoalServiceUnitTest.java::createRejectsBlankContentBeforeWrite`
  - [X] `pandora_server/src/com/pandora/server/tests/GoalTest/GoalServiceUnitTest.java::pageRejectsNegativePageAndOutOfRangeSize`
  - [X] `pandora_server/src/com/pandora/server/tests/GoalTest/GoalServiceUnitTest.java::configureRejectsNonPositiveOrNullGoalIdsBeforeChanges`
  - [X] `pandora_server/src/com/pandora/server/tests/GoalTest/GoalServiceUnitTest.java::missingGoalAndForbiddenEditHaveDifferentSafeErrors`
  - [X] `pandora_server/src/com/pandora/server/tests/GoalTest/GoalServiceUnitTest.java::archiveRejectsStaleRevisionAndArchivedGoal`
  - [X] `pandora_server/src/com/pandora/server/tests/GoalTest/GoalMysqlTest.java::httpUsesTrustedIdentityAndRejectsInvalidRequestsWithoutMutation`
- Assertion scope: 400 覆盖空白原文、非法分页与非法配置 id；404 覆盖不存在目标；403 覆盖无权增改且不泄露原文；409 覆盖 revision 冲突与已归档再归档；HTTP 用例覆盖非法 state 与无权写。
- Coverage note: `INTERNAL_ERROR` 的 HTTP 500 统一映射未在目标模块直接断言；事务回滚数据效果见“归档事务失败整体回滚”。

#### Scenario: 展示配置重复或超量

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/GoalTest/GoalServiceUnitTest.java::duplicateAndOversizedConfigurationAreRejectedBeforeChanges`
  - [X] `pandora_server/src/com/pandora/server/tests/GoalTest/GoalServiceUnitTest.java::configureRejectsNonPositiveOrNullGoalIdsBeforeChanges`
  - [X] `pandora_server/src/com/pandora/server/tests/GoalTest/GoalMysqlTest.java::orderedConfigurationValidationAndCompaction`
- Assertion scope: 重复、超过十项、0/负数/null 目标均返回 400 与 `VALIDATION_FAILED`，且业务仓储未被访问；数据库测试确认既有主页配置不变。

#### Scenario: 归档事务失败整体回滚

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/GoalTest/GoalMysqlTest.java::rollbackRestoresStateTimestampAndConfiguration`
- Assertion scope: 模拟事务后续失败后，目标状态、原文、编辑时间与主页配置都保持原值，不出现半完成状态。
- Coverage note: 用例验证数据回滚；未断言 HTTP 500 `INTERNAL_ERROR` 的响应映射。

#### Scenario: 无权与不存在相区分

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/GoalTest/GoalServiceUnitTest.java::missingGoalAndForbiddenEditHaveDifferentSafeErrors`
- Assertion scope: 不存在的目标返回 404 `NOT_FOUND`；有读取权限但无编辑权限的目标返回 403 `FORBIDDEN`，错误消息不含目标原文。
- Coverage note: 使用模拟授权和仓储；真实角色矩阵由权限及 MySQL 测试覆盖。
