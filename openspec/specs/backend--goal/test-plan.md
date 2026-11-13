# backend--goal Test Plan

Spec: [spec.md](spec.md)

## Current Mapping

### Requirement: 目标记录原文创建者编辑时间和状态

#### Scenario: 目标内容可识别

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/GoalServiceUnitTest.java::readingReturnsIdentityContentCreatorTimeAndState`
- Assertion scope: 读取目标时返回 id、原文、创建者、编辑时间与进行中状态。

#### Scenario: 创建者不存在

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/GoalContractPlanTest.java::test_创建者不存在`
- Assertion scope: 计划验证写入失败，不生成孤立目标。
- Coverage note: 测试位置为计划项，尚未创建或确认；尚无已核对的断言。

#### Scenario: 状态取值受两态约束

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/GoalContractPlanTest.java::test_状态取值受两态约束`
- Assertion scope: 计划验证拒绝写入，既有记录不变。
- Coverage note: 测试位置为计划项，尚未创建或确认；尚无已核对的断言。

### Requirement: 目标编辑保留身份并记录时间

#### Scenario: 修改原文

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/GoalServiceUnitTest.java::editChangesContentAndTimeButPreservesIdentity`
- Assertion scope: 修改目标原文后编辑时间更新，id 和创建者不变。

#### Scenario: 归档目标

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/GoalServiceUnitTest.java::archivePreservesGoalIdentityAndCompactsConfiguredSlots`
- Assertion scope: 归档后状态、编辑时间更新，目标 id、原文与创建者保持不变。

#### Scenario: 修改失败

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/GoalServiceUnitTest.java::rejectedEditLeavesExistingGoalUnchanged`
  - [X] `pandora_server/src/com/pandora/server/tests/GoalMysqlTest.java::httpUsesTrustedIdentityAndRejectsInvalidRequestsWithoutMutation`
  - [ ] `pandora_server/src/com/pandora/server/tests/GoalContractPlanTest.java::test_修改失败`
- Assertion scope: 已确认：空内容或无权修改失败后目标与原对象相同；单元测试也验证空内容拒绝前后目标不变。 计划验证原有内容、状态、创建者和最近编辑时间保持不变。
- Coverage note: 其余计划位置尚未创建或确认；已确认测试不一定覆盖完整场景。

### Requirement: 已归档目标退出未结束集合并与展示配置同事务生效

#### Scenario: 归档后不在未结束集合

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/GoalContractPlanTest.java::test_归档后不在未结束集合`
- Assertion scope: 计划验证该目标不出现。
- Coverage note: 测试位置为计划项，尚未创建或确认；尚无已核对的断言。

#### Scenario: 归档与展示配置一致

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/GoalContractPlanTest.java::test_归档与展示配置一致`
- Assertion scope: 计划验证状态变更与展示配置的变更同时提交，不出现半完成状态，也不自动补入其它目标。
- Coverage note: 测试位置为计划项，尚未创建或确认；尚无已核对的断言。

### Requirement: 目标读写采用目标资源权限

#### Scenario: 普通员工读取

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/GoalMysqlTest.java::permissionsIdentityStateAndLogicalDeletion`
- Assertion scope: 所有角色可读取目标，员工可读取已归档目标。

#### Scenario: 创始人编辑

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/GoalMysqlTest.java::permissionsIdentityStateAndLogicalDeletion`
  - [ ] `pandora_server/src/com/pandora/server/tests/GoalContractPlanTest.java::test_创始人编辑`
- Assertion scope: 已确认：创始人编辑成功且创建者不变。 计划验证按目标增改的完全放行配置允许保存。
- Coverage note: 其余计划位置尚未创建或确认；已确认测试不一定覆盖完整场景。

#### Scenario: 老总编辑

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/GoalMysqlTest.java::permissionsIdentityStateAndLogicalDeletion`
- Assertion scope: 非管理员与创始人的角色编辑、归档、删除和创建均返回 403，原记录不变。

#### Scenario: 查看与增改分开判定

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/GoalContractPlanTest.java::test_查看与增改分开判定`
- Assertion scope: 计划验证可以查看，但不因此获得编辑、归档或恢复能力。
- Coverage note: 测试位置为计划项，尚未创建或确认；尚无已核对的断言。

### Requirement: 公司十大动向使用目标记录

#### Scenario: 编辑大动向内容

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/GoalContractPlanTest.java::test_编辑大动向内容`
- Assertion scope: 计划验证变动落在目标记录，任务表和任务—用户关系不被改写。
- Coverage note: 测试位置为计划项，尚未创建或确认；尚无已核对的断言。

#### Scenario: 设置公司十大目标

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/GoalContractPlanTest.java::test_设置公司十大目标`
- Assertion scope: 计划验证保存独立的有序配置，目标记录本身不新增首页标记或顺序字段。
- Coverage note: 测试位置为计划项，尚未创建或确认；尚无已核对的断言。

#### Scenario: 已归档或删除目标不自动补位

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/GoalServiceUnitTest.java::archivePreservesGoalIdentityAndCompactsConfiguredSlots`
  - [X] `pandora_server/src/com/pandora/server/tests/GoalServiceUnitTest.java::disablingConfiguredGoalCompactsWithoutSelectingReplacement`
  - [X] `pandora_server/src/com/pandora/server/tests/GoalMysqlTest.java::orderedConfigurationValidationAndCompaction`
- Assertion scope: 归档或逻辑删除已配置目标后，后续槽位前移，其余槽位清空且不自动补位；数据库测试核对最终展示列表。

### Requirement: 目标集合读取与目标数计数

#### Scenario: 归档仍计入目标数

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/GoalMysqlTest.java::permissionsIdentityStateAndLogicalDeletion`
- Assertion scope: 归档前后目标总数相同。

#### Scenario: 逻辑删除与空集合

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/GoalServiceUnitTest.java::emptyGoalCollectionReturnsZeroAndAnEmptyLastPage`
  - [X] `pandora_server/src/com/pandora/server/tests/GoalMysqlTest.java::permissionsIdentityStateAndLogicalDeletion`
  - [ ] `pandora_server/src/com/pandora/server/tests/GoalContractPlanTest.java::test_逻辑删除与空集合`
- Assertion scope: 空集合返回零与空末页；数据库测试断言逻辑删除后数量减少且详情不可读。
- Coverage note: 尚需验证真实数据库中无目标时的成功空集合。

#### Scenario: 集合分页稳定

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/GoalMysqlTest.java::stableDatabasePaginationAndFiltering`
  - [ ] `pandora_server/src/com/pandora/server/tests/GoalContractPlanTest.java::test_集合分页稳定`
- Assertion scope: 已确认：重复读取首页相同，逐页结果无重复且总数一致，超大页为空。 计划验证顺序一致，跨页不重不漏，分页结束判据见 `standard--api-read-pattern`。
- Coverage note: 其余计划位置尚未创建或确认；已确认测试不一定覆盖完整场景。

### Requirement: 目标业务异常按统一错误族映射

#### Scenario: 目标失败按操作条件映射

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/GoalContractPlanTest.java::test_目标失败按操作条件映射`
- Assertion scope: 计划验证返回对应稳定 code 和 HTTP 状态，并保持所列数据效果。
- Coverage note: 测试位置为计划项，尚未创建或确认；尚无已核对的断言。

#### Scenario: 展示配置重复或超量

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/GoalServiceUnitTest.java::duplicateAndOversizedConfigurationAreRejectedBeforeChanges`
  - [X] `pandora_server/src/com/pandora/server/tests/GoalMysqlTest.java::orderedConfigurationValidationAndCompaction`
- Assertion scope: 重复或超过十项返回 400 与 VALIDATION_FAILED，目标、配置根和槽位仓储未被访问；数据库测试确认既有主页配置不变。

#### Scenario: 归档事务失败整体回滚

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/GoalMysqlTest.java::rollbackRestoresStateTimestampAndConfiguration`
  - [ ] `pandora_server/src/com/pandora/server/tests/GoalContractPlanTest.java::test_归档事务失败整体回滚`
- Assertion scope: 已确认：模拟事务失败后目标及展示配置与原值相同。 计划验证返回 `INTERNAL_ERROR`，状态与展示配置都保持原值，不留下半完成状态。
- Coverage note: 其余计划位置尚未创建或确认；已确认测试不一定覆盖完整场景。

#### Scenario: 无权与不存在相区分

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/GoalServiceUnitTest.java::missingGoalAndForbiddenEditHaveDifferentSafeErrors`
- Assertion scope: 不存在的目标返回 404 NOT_FOUND；有读取权限但无编辑权限的目标返回 403 FORBIDDEN，错误消息不含目标原文。
- Coverage note: 使用模拟授权和仓储；真实角色矩阵由权限及 MySQL 测试覆盖。
