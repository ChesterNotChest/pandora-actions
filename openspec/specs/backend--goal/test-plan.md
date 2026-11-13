# backend--goal Test Plan

Spec: [spec.md](spec.md)

## Current Mapping

### Requirement: 目标记录原文创建者编辑时间和状态

#### Scenario: 目标内容可识别

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/GoalContractPlanTest.java::test_目标内容可识别`
- Assertion scope: 计划验证返回其标识、原文、创建者、最近编辑时间和「进行中」或「已归档」状态。
- Coverage note: 测试位置为计划项，尚未创建或确认；尚无已核对的断言。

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
  - [ ] `pandora_server/src/com/pandora/server/tests/GoalContractPlanTest.java::test_修改原文`
- Assertion scope: 计划验证更新原文和最近编辑时间，目标标识及创建者保持不变。
- Coverage note: 测试位置为计划项，尚未创建或确认；尚无已核对的断言。

#### Scenario: 归档目标

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/GoalContractPlanTest.java::test_归档目标`
- Assertion scope: 计划验证状态变为已归档，目标标识、原文及创建者保持不变，最近编辑时间更新。
- Coverage note: 测试位置为计划项，尚未创建或确认；尚无已核对的断言。

#### Scenario: 修改失败

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/GoalMysqlTest.java::httpUsesTrustedIdentityAndRejectsInvalidRequestsWithoutMutation`
  - [ ] `pandora_server/src/com/pandora/server/tests/GoalContractPlanTest.java::test_修改失败`
- Assertion scope: 已确认：空内容或无权修改失败后目标与原对象相同。 计划验证原有内容、状态、创建者和最近编辑时间保持不变。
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
  - [ ] `pandora_server/src/com/pandora/server/tests/GoalContractPlanTest.java::test_普通员工读取`
- Assertion scope: 已确认：所有角色可读取目标，员工可读取已归档目标。 计划验证按完全放行的查看配置返回内容。
- Coverage note: 其余计划位置尚未创建或确认；已确认测试不一定覆盖完整场景。

#### Scenario: 创始人编辑

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/GoalMysqlTest.java::permissionsIdentityStateAndLogicalDeletion`
  - [ ] `pandora_server/src/com/pandora/server/tests/GoalContractPlanTest.java::test_创始人编辑`
- Assertion scope: 已确认：创始人编辑成功且创建者不变。 计划验证按目标增改的完全放行配置允许保存。
- Coverage note: 其余计划位置尚未创建或确认；已确认测试不一定覆盖完整场景。

#### Scenario: 老总编辑

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/GoalMysqlTest.java::permissionsIdentityStateAndLogicalDeletion`
  - [ ] `pandora_server/src/com/pandora/server/tests/GoalContractPlanTest.java::test_老总编辑`
- Assertion scope: 已确认：非管理员与创始人的角色编辑、归档、删除和创建均返回 403，原记录不变。 计划验证按目标增改的拦截配置拒绝，记录保持不变。
- Coverage note: 其余计划位置尚未创建或确认；已确认测试不一定覆盖完整场景。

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
  - [ ] `pandora_server/src/com/pandora/server/tests/GoalContractPlanTest.java::test_已归档或删除目标不自动补位`
- Assertion scope: 计划验证主页列表移除该目标，其后条目整体前移，不留空位且不自动选择其他目标补足十条。
- Coverage note: 测试位置为计划项，尚未创建或确认；尚无已核对的断言。

### Requirement: 目标集合读取与目标数计数

#### Scenario: 归档仍计入目标数

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/GoalMysqlTest.java::permissionsIdentityStateAndLogicalDeletion`
  - [ ] `pandora_server/src/com/pandora/server/tests/GoalContractPlanTest.java::test_归档仍计入目标数`
- Assertion scope: 已确认：归档前后目标总数相同。 计划验证目标数不减少，因为它仍是一条未被逻辑删除的目标记录。
- Coverage note: 其余计划位置尚未创建或确认；已确认测试不一定覆盖完整场景。

#### Scenario: 逻辑删除与空集合

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/GoalContractPlanTest.java::test_逻辑删除与空集合`
- Assertion scope: 计划验证计数不含被逻辑删除者；无目标时返回零与成功空集合，不返回占位或虚构数据。
- Coverage note: 测试位置为计划项，尚未创建或确认；尚无已核对的断言。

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
  - [X] `pandora_server/src/com/pandora/server/tests/GoalMysqlTest.java::orderedConfigurationValidationAndCompaction`
  - [ ] `pandora_server/src/com/pandora/server/tests/GoalContractPlanTest.java::test_展示配置重复或超量`
- Assertion scope: 已确认：重复或超过十项配置返回 400，配置不变。 计划验证返回 `VALIDATION_FAILED`，名单与目标记录均保持不变。
- Coverage note: 其余计划位置尚未创建或确认；已确认测试不一定覆盖完整场景。

#### Scenario: 归档事务失败整体回滚

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/GoalMysqlTest.java::rollbackRestoresStateTimestampAndConfiguration`
  - [ ] `pandora_server/src/com/pandora/server/tests/GoalContractPlanTest.java::test_归档事务失败整体回滚`
- Assertion scope: 已确认：模拟事务失败后目标及展示配置与原值相同。 计划验证返回 `INTERNAL_ERROR`，状态与展示配置都保持原值，不留下半完成状态。
- Coverage note: 其余计划位置尚未创建或确认；已确认测试不一定覆盖完整场景。

#### Scenario: 无权与不存在相区分

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/GoalContractPlanTest.java::test_无权与不存在相区分`
- Assertion scope: 计划验证前者返回 `NOT_FOUND`，后者返回 `FORBIDDEN`，两者 code 不同，且不透露目标原文。
- Coverage note: 测试位置为计划项，尚未创建或确认；尚无已核对的断言。
