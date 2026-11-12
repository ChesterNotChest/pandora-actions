# backend--task-history Test Plan

Spec: [spec.md](spec.md)

## Current Mapping

### Requirement: 成功任务操作记录完整版本

#### Scenario: 首次成功写入与后续修改

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskHistoryMysqlTest.java::recordsImmutableVersionsAndDeduplicates
- Assertion scope: 创建后版本递增、重复去重、旧名称不变、版本分页数量。
- Coverage note: 未直接构造启用前存量任务；未确认所有快照字段及失败/评论/个人名单不产生版本的完整组合。

#### Scenario: 添加及移除后重加记录顺序

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskHistoryMysqlTest.java::tagHistoryPreservesSelectionOrderAcrossReaddAndRestore
- Assertion scope: 快照 B/A、移除重加 A/B、历史不变，恢复主色 B。

### Requirement: 任务历史仅管理员可访问

#### Scenario: 非管理员访问

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskHistoryMysqlTest.java::rejectsFounderAndCrossTaskVersion
  - [X] pandora_server/src/com/pandora/server/tests/TaskHistoryMysqlTest.java::httpRequiresAuthenticationAndAdministrator
- Assertion scope: 创始人读取及恢复均 FORBIDDEN、跨任务拒绝；未认证/创始人 HTTP 读取被拒绝。
- Coverage note: 未直接断言普通员工或所有拒绝响应不含数量或快照字段。

### Requirement: 恢复生成新版本并原子审计

#### Scenario: 恢复不带关系

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskHistoryMysqlTest.java::restoreAppendsVersionAndOneSafeAudit
  - [X] pandora_server/src/com/pandora/server/tests/TaskHistoryMysqlTest.java::invalidPeopleBlockSelectedRestoreButUncheckedKeepsCurrent
  - [X] pandora_server/src/com/pandora/server/tests/TaskHistoryMysqlTest.java::restoresAllDayOriginalTimeOfDayAndPreservesCreator
- Assertion scope: 只恢复内容且产生新版本、单次脱敏审计与来源号；不恢复失效人员，保持创建者/时间与全天原时分。
- Coverage note: 未确认两个 false 时非空当前标签与关联人均逐项保持的组合断言。

#### Scenario: 无效关系与并发

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskHistoryMysqlTest.java::invalidPeopleBlockSelectedRestoreButUncheckedKeepsCurrent
  - [X] pandora_server/src/com/pandora/server/tests/TaskHistoryMysqlTest.java::invalidTagsBlockSelectedRestoreAndRollback
  - [X] pandora_server/src/com/pandora/server/tests/TaskHistoryMysqlTest.java::staleTokenRejectsWithoutPartialWrite
  - [X] pandora_server/src/com/pandora/server/tests/TaskHistoryMysqlTest.java::concurrentRestoresUsingSameTokenHaveExactlyOneWinner
- Assertion scope: 失效人员/标签与过期令牌拒绝，任务版本不部分写入，取消失效勾选可重试，同令牌并发仅一成功。
- Coverage note: 未确认失效标签提示的具体名称断言。

#### Scenario: 恢复标签顺序与任务主色

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskHistoryMysqlTest.java::tagHistoryPreservesSelectionOrderAcrossReaddAndRestore
  - [X] pandora_server/src/com/pandora/server/tests/TaskHistoryMysqlTest.java::lateRestoreFailureRollsBackTagReordering
- Assertion scope: 集合相同顺序不同仍恢复 B/A 主色 B，单版本/成功审计；晚失败回滚顺序、版本及成功审计。
