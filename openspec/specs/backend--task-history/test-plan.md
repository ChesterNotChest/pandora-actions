# backend--task-history Test Plan

Spec: [spec.md](spec.md)

## Current Mapping

### Requirement: 成功任务操作记录完整版本

#### Scenario: 首次成功写入与后续修改

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskHistoryTest/TaskHistoryMysqlTest.java::recordsImmutableVersionsAndDeduplicates
  - [X] pandora_server/src/com/pandora/server/tests/TaskHistoryTest/TaskHistoryMysqlTest.java::versionChainCoversCreateEditReviewAndResubmitThroughAuditRecorder
- Assertion scope: 计划断言：保存各次完整结果，后续版本递增，旧版本不被修改；启用前缺失版本不补造

#### Scenario: 添加及移除后重加记录顺序

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskHistoryTest/TaskHistoryMysqlTest.java::tagHistoryPreservesSelectionOrderAcrossReaddAndRestore
- Assertion scope: 计划断言：对应版本分别记录 B/A 与 A/B，详情和首标签主色遵循各版本顺序，不按标签 id 排序

#### Scenario: 版本记录当前归属事实

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskHistoryTest/TaskHistoryMysqlTest.java::recordsImmutableVersionsAndDeduplicates
  - [X] pandora_server/src/com/pandora/server/tests/TaskHistoryTest/TaskHistoryMysqlTest.java::responsibleSuccessionAppendsExactlyOneVersion
- Assertion scope: 计划断言：版本快照记录当时的 `department_id`、`creator_id`、`responsible_user_id` 与状态；每次实际顺延在同一事务只追加一个不可变版本，旧版本完整保留；重复/并发修正未再次改变负责人不追加，失败回滚新增版本；已完成或归档任务不因修正追加版本，不把旧版本字段回写到当前任务

#### Scenario: 旧版本缺字段不推造

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskHistoryTest/TaskHistoryMysqlTest.java::responsibleSuccessionAppendsExactlyOneVersion
  - [X] pandora_server/src/com/pandora/server/tests/TaskHistoryTest/TaskHistoryMysqlTest.java::versionChainCoversCreateEditReviewAndResubmitThroughAuditRecorder
- Assertion scope: 计划断言：返回未知/空历史值并标记，不按当前任务、创建人或组织关系臆造旧快照

### Requirement: 任务历史仅管理员可访问

#### Scenario: 非管理员访问

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskHistoryTest/TaskHistoryMysqlTest.java::rejectsFounderAndCrossTaskVersion
  - [X] pandora_server/src/com/pandora/server/tests/TaskHistoryTest/TaskHistoryMysqlTest.java::httpRequiresAuthenticationAndAdministrator
- Assertion scope: 创始人读取及恢复均 FORBIDDEN、跨任务拒绝；未认证/创始人 HTTP 读取被拒绝。
- Coverage note: 未直接断言普通员工或所有拒绝响应不含数量或快照字段。

### Requirement: 恢复生成新版本并原子审计

#### Scenario: 恢复不带关系

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskHistoryTest/TaskHistoryMysqlTest.java::restoreAppendsVersionAndOneSafeAudit
- Assertion scope: 计划断言：当前关联人/标签保留，仅恢复可编辑内容，产生新版本与原格式系统日志；部门、创建者、创建时间与负责人保持当前值

#### Scenario: 无效关系与并发

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskHistoryTest/TaskHistoryMysqlTest.java::invalidPeopleBlockSelectedRestoreButUncheckedKeepsCurrent
  - [X] pandora_server/src/com/pandora/server/tests/TaskHistoryTest/TaskHistoryMysqlTest.java::restoreFailureRollsBackAndConcurrentSameTokenHasSingleWinner
- Assertion scope: 计划断言：明确提示并不修改任何任务、关系或版本，取消失效项对应勾选或刷新后可重试

#### Scenario: 恢复标签顺序与任务主色

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskHistoryTest/TaskHistoryMysqlTest.java::tagHistoryPreservesSelectionOrderAcrossReaddAndRestore
  - [X] pandora_server/src/com/pandora/server/tests/TaskHistoryTest/TaskHistoryMysqlTest.java::restoreAppendsVersionAndOneSafeAudit
- Assertion scope: 计划断言：恢复后为 B/A 且主色取 B，产生新版本；异常时原子回滚当前顺序和其他写入

#### Scenario: 恢复不覆盖归属与状态

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskHistoryTest/TaskHistoryMysqlTest.java::restoreOldUnknownOwnershipKeepsCurrentDepartmentAndResponsible
- Assertion scope: 计划断言：请求被拒绝或整单不采用；当前部门、创建人、负责人、状态和完成时间保持不变，恢复本身不写这些列

#### Scenario: 非当前负责人管理员只读

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskHistoryTest/TaskHistoryMysqlTest.java::administratorWhoIsNotCurrentResponsibleCannotRestoreEmployeeTask
- Assertion scope: 计划断言：历史可读但恢复返回无权/只读，不因管理员身份或关联人身份绕过唯一维护主体

#### Scenario: 恢复后的审核仅按现行状态机

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskHistoryTest/TaskHistoryMysqlTest.java::restoreOldUnknownOwnershipKeepsCurrentDepartmentAndResponsible
  - [X] pandora_server/src/com/pandora/server/tests/TaskHistoryTest/TaskHistoryMysqlTest.java::restoreRequiresAdminAndCurrentResponsibleWhileArchiveUsesDedicatedReadOnlyRoute
- Assertion scope: 计划断言：按实际操作者与当前唯一审核人执行既有审核/通知合同，状态变化只能由该合同产生；不把旧版本状态当作目标状态，也不因恢复自动通过或新建人工转交

#### Scenario: 归档历史使用独立只读查询

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskHistoryTest/TaskHistoryMysqlTest.java::restoreRequiresAdminAndCurrentResponsibleWhileArchiveUsesDedicatedReadOnlyRoute
- Assertion scope: 计划断言：归档阅读只走管理员独立只读 getter，不触发版本记录、恢复、审核或通知；普通恢复 getter 取不到归档任务，任务、版本与负责人保持不变

### Requirement: 交接版本与审计分离

#### Scenario: 通过记录一次真实变更

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskHistoryTest/TaskHandoverHistoryMysqlTest.java::通过记录一次真实变更
  - [X] pandora_server/src/com/pandora/server/tests/AdminAuditLogTest/TaskHandoverAuditMysqlTest.java::人工交接动作准确留痕
- Assertion scope: 新版本记录 X 及真实审核操作者，旧版本不变；审计可关联原申请，重复接受不再追加
- Coverage note: 交接场景映射；本行核对范围见 Assertion scope。

#### Scenario: 未通过只留下后台记录

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskHistoryTest/TaskHandoverHistoryMysqlTest.java::未通过只留下后台记录
  - [X] pandora_server/src/com/pandora/server/tests/AdminAuditLogTest/TaskHandoverAuditMysqlTest.java::人工交接动作准确留痕
- Assertion scope: 任务内容、负责人、状态、轮次及版本数量均不变，后台记录真实申请与决定，不以事件作者或时间猜测处理人
- Coverage note: 交接场景映射；本行核对范围见 Assertion scope。

#### Scenario: 恢复旧版本不恢复旧责任

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskHistoryTest/TaskHandoverHistoryMysqlTest.java::恢复旧版本不恢复旧责任
- Assertion scope: 按原恢复范围恢复内容，负责人仍为 X，不恢复旧交接或旧审核决定
- Coverage note: 交接场景映射；本行核对范围见 Assertion scope。
