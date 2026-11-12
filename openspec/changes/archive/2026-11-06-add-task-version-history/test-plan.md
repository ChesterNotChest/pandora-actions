# Test Plan

本次回溯重建计划；不代表原实施前已有 Anvil 审阅。[X] 仅表示核对源码的映射，不代表运行。未确认的覆盖保持缺口。

## backend--task-history

### Requirement: 成功任务操作记录完整版本

#### Scenario: 首次成功写入与后续修改

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskHistoryMysqlTest.java::recordsImmutableVersionsAndDeduplicates
- Assertion scope: 创建后版本递增、重复去重、旧名称不变、版本分页数量。
- Coverage note: 未直接构造启用前存量任务；未确认所有快照字段及失败/评论/个人名单不产生版本的完整组合。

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

## frontend--admin-shell

### Requirement: 仅管理员提供独立任务历史入口

#### Scenario: 管理员导航

- Test/check:
  - [X] pandora_actions/test/admin/shell/admin_nav_test.dart::六个条目包含独立任务历史入口，顺序与路径固定
  - [X] pandora_actions/test/admin/shell/admin_nav_test.dart::四个基础条目对五种已认证职位一致可见，系统日志仅管理员可见
- Assertion scope: 导航项及路径包含 task-history，遍历五种职位仅 administrator 能看到任务历史/系统日志，其他基础导航保持。
- Coverage note: 未直接从非管理员深链进入任务历史页面并断言敏感数据为空；导航可见性不代替路由/API 鉴权。

## frontend--admin-task-history

### Requirement: 三列任务历史与可恢复版本

#### Scenario: 选择任务和版本

- Test/check:
  - [X] pandora_actions/test/admin/ui_audit/task_history_behavior_test.dart::三列等宽且空选择无提示，选任务不自动选版本
  - [X] pandora_actions/test/admin/ui_audit/task_history_behavior_test.dart::任务切换后旧时间线响应不可覆盖新任务
- Assertion scope: 三列等宽、初始留白、不自动选版；旧任务响应不覆盖新任务。
- Coverage note: 真实版本空态以及窄屏、服务端分页和元数据完整阅读未由这些断言完整覆盖。

### Requirement: 明确确认恢复选项及结果

#### Scenario: 确认及取消

- Test/check:
  - [X] pandora_actions/test/admin/ui_audit/task_history_behavior_test.dart::取消不请求，默认不恢复关系，勾选项独立传递
  - [X] pandora_actions/test/admin/ui_audit/task_history_behavior_test.dart::恢复失败保留上下文，不显示成功，允许刷新重试
- Assertion scope: 取消无请求、默认不恢复关系、独立勾选，成功显示新版本；失败留上下文且无成功提示。
- Coverage note: 成功来源关系与最新令牌刷新未直接确认。
