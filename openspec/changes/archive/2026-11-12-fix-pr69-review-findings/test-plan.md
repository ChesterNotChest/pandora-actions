# Test Plan

本次回溯重建计划；不代表原实施前已有 Anvil 审阅。[X] 仅表示核对源码的映射，不代表运行。未确认的覆盖保持缺口。

## backend--task-history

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

## frontend--admin-organization

### Requirement: 组织维护人员字段统一使用职工树

#### Scenario: 团队成员候选仍受限制

- Test/check:
  - [ ] pandora_actions/test/pr69_scenario_coverage_test.dart::团队成员候选仍受限制
- Assertion scope: 计划断言：只能选择原业务允许的真实候选，不能因进入其他部门树节点选入不合格人员
- Coverage note: 此具名测试尚未创建，尚未确认现有用例能完整替代；覆盖缺口保留。

#### Scenario: 清空可选负责人

- Test/check:
  - [ ] pandora_actions/test/pr69_scenario_coverage_test.dart::清空可选负责人
- Assertion scope: 计划断言：草稿负责人为空，取消则保留原值，最终提交沿用负责人可空合同
- Coverage note: 此具名测试尚未创建，尚未确认现有用例能完整替代；覆盖缺口保留。

#### Scenario: 管理端按账号搜索

- Test/check:
  - [ ] pandora_actions/test/pr69_scenario_coverage_test.dart::管理端按账号搜索
- Assertion scope: 计划断言：仍可找到该候选，确认前后仍遵守原人员范围与草稿规则
- Coverage note: 此具名测试尚未创建，尚未确认现有用例能完整替代；覆盖缺口保留。

#### Scenario: 空候选不能进入选择

- Test/check:
  - [ ] pandora_actions/test/pr69_scenario_coverage_test.dart::空候选不能进入选择
- Assertion scope: 计划断言：显示字段的空候选说明且选择按钮禁用，不打开只剩部门的树，已有可移除标签仍可清空
- Coverage note: 此具名测试尚未创建，尚未确认现有用例能完整替代；覆盖缺口保留。

## frontend--admin-task-history

### Requirement: 三列任务历史与可恢复版本

#### Scenario: 选择任务和版本

- Test/check:
  - [X] pandora_actions/test/admin/ui_audit/task_history_behavior_test.dart::三列等宽且空选择无提示，选任务不自动选版本
  - [X] pandora_actions/test/admin/ui_audit/task_history_behavior_test.dart::任务切换后旧时间线响应不可覆盖新任务
- Assertion scope: 三列等宽、初始留白、不自动选版；旧任务响应不覆盖新任务。
- Coverage note: 真实版本空态以及窄屏、服务端分页和元数据完整阅读未由这些断言完整覆盖。

#### Scenario: 详情在途切换任务

- Test/check:
  - [X] pandora_actions/test/admin/ui_audit/task_history_behavior_test.dart::详情在途切换任务，旧响应不留下加载或覆盖未选版本的空白
- Assertion scope: 旧详情迟到不能覆盖 B，B 未选版本无加载、无恢复动作；选版后可恢复。
- Coverage note: 未直接断言旧错误分支，另有搜索迟到失败用例。

#### Scenario: 详情失败后重置搜索

- Test/check:
  - [X] pandora_actions/test/admin/ui_audit/task_history_behavior_test.dart::详情失败后搜索清除错误和无效重试目标
  - [X] pandora_actions/test/admin/ui_audit/task_history_behavior_test.dart::搜索作废在途详情，迟到失败不恢复错误或加载
- Assertion scope: 旧错误/重试/加载清除，迟到失败不恢复；未选版本无旧版本。

## frontend--field-task-detail

### Requirement: 任务详情提供独立评论区

#### Scenario: 已关闭任务评论

- Test/check:
  - [ ] pandora_actions/test/pr69_scenario_coverage_test.dart::已关闭任务评论
- Assertion scope: 计划断言：任务原有编辑入口仍被禁止，评论区仍可发表，且本人和他人评论均无删除动作
- Coverage note: 此具名测试尚未创建，尚未确认现有用例能完整替代；覆盖缺口保留。

#### Scenario: 独立失败

- Test/check:
  - [ ] pandora_actions/test/pr69_scenario_coverage_test.dart::独立失败
- Assertion scope: 计划断言：任务仍可阅读，评论区展示重试，未提交评论和任务草稿不丢失
- Coverage note: 此具名测试尚未创建，尚未确认现有用例能完整替代；覆盖缺口保留。

#### Scenario: 新旧任务评论均不可删除

- Test/check:
  - [ ] pandora_actions/test/pr69_scenario_coverage_test.dart::新旧任务评论均不可删除
- Assertion scope: 计划断言：仅可阅读与继续发表，无删除或逻辑删除回退入口
- Coverage note: 此具名测试尚未创建，尚未确认现有用例能完整替代；覆盖缺口保留。

### Requirement: 任务详情支持多标签且独立保存标记

#### Scenario: 多标签保存

- Test/check:
  - [ ] pandora_actions/test/pr69_scenario_coverage_test.dart::多标签保存
- Assertion scope: 计划断言：显示服务端确认的顺序并以首标签着色，任务内容不变；任务状态按服务端返回呈现（实际标签变化可能进入待审核），标记失败不丢失任务编辑草稿
- Coverage note: 此具名测试尚未创建，尚未确认现有用例能完整替代；覆盖缺口保留。

#### Scenario: 新建任务随创建一次提交标签

- Test/check:
  - [ ] pandora_actions/test/pr69_scenario_coverage_test.dart::新建任务随创建一次提交标签
- Assertion scope: 计划断言：创建请求一次携带两个标签标识，成功后直接进入任务详情，不再补发普通标记接口请求
- Coverage note: 此具名测试尚未创建，尚未确认现有用例能完整替代；覆盖缺口保留。

#### Scenario: 初始标签失败不产生重复任务

- Test/check:
  - [ ] pandora_actions/test/pr69_scenario_coverage_test.dart::初始标签失败不产生重复任务
- Assertion scope: 计划断言：页面保留原表单与已选标签并显示失败，不把任务当作已创建，也不触发第二次创建
- Coverage note: 此具名测试尚未创建，尚未确认现有用例能完整替代；覆盖缺口保留。

### Requirement: 任务的可见属性

#### Scenario: 查看一个任务

- Test/check:
  - [ ] pandora_actions/test/pr69_scenario_coverage_test.dart::查看一个任务
- Assertion scope: 计划断言：可见其名称、进度、详情、关联人、截止时间，不出现优先级或紧急程度
- Coverage note: 此具名测试尚未创建，尚未确认现有用例能完整替代；覆盖缺口保留。

#### Scenario: 时间精确到时分

- Test/check:
  - [ ] pandora_actions/test/pr69_scenario_coverage_test.dart::时间精确到时分
- Assertion scope: 计划断言：开始与截止时间按 `YYYY.MM.DD 周X HH:mm` 显示到分钟，已完成任务的完成时间同样带时分
- Coverage note: 此具名测试尚未创建，尚未确认现有用例能完整替代；覆盖缺口保留。

#### Scenario: 全天任务不显示时分

- Test/check:
  - [ ] pandora_actions/test/pr69_scenario_coverage_test.dart::全天任务不显示时分
- Assertion scope: 计划断言：开始与截止只显示日期与星期，不出现 `HH:mm`；完成时间若已记录仍显示完整时分
- Coverage note: 此具名测试尚未创建，尚未确认现有用例能完整替代；覆盖缺口保留。

### Requirement: 详情如实呈现状态与状态型进度

#### Scenario: 不按上级账号数量推断审核状态

- Test/check:
  - [ ] pandora_actions/test/pr69_scenario_coverage_test.dart::不按上级账号数量推断审核状态
- Assertion scope: 计划断言：如实显示待审核，不扫描人员目录或提示缺少审核人，不将任务改为免审核
- Coverage note: 此具名测试尚未创建，尚未确认现有用例能完整替代；覆盖缺口保留。

#### Scenario: 待审核不冒充进行中

- Test/check:
  - [ ] pandora_actions/test/pr69_scenario_coverage_test.dart::待审核不冒充进行中
- Assertion scope: 计划断言：状态保持待审核，不能用一般编辑直接改成进行中
- Coverage note: 此具名测试尚未创建，尚未确认现有用例能完整替代；覆盖缺口保留。

#### Scenario: 已关闭任务没有后续动作

- Test/check:
  - [ ] pandora_actions/test/pr69_scenario_coverage_test.dart::已关闭任务没有后续动作
- Assertion scope: 计划断言：只呈现真实状态与只读内容，不提供一般编辑、重提、审核、终止或关联人改动入口；有权限时仅保留既有逻辑删除
- Coverage note: 此具名测试尚未创建，尚未确认现有用例能完整替代；覆盖缺口保留。

#### Scenario: 进度不换算百分比

- Test/check:
  - [ ] pandora_actions/test/pr69_scenario_coverage_test.dart::进度不换算百分比
- Assertion scope: 计划断言：进度区域显示真实状态，不用零值、日志数或时间比例生成百分比
- Coverage note: 此具名测试尚未创建，尚未确认现有用例能完整替代；覆盖缺口保留。

### Requirement: 分阶段提交如实呈现结果

#### Scenario: 内容已保存而关联人失败

- Test/check:
  - [ ] pandora_actions/test/pr69_scenario_coverage_test.dart::内容已保存而关联人失败
- Assertion scope: 计划断言：页面提示内容已保存、关联人更新未完成，保留关联人草稿并保持编辑态；重试时只调用关联人端点，不再次提交内容或重新提交
- Coverage note: 此具名测试尚未创建，尚未确认现有用例能完整替代；覆盖缺口保留。

#### Scenario: 内容阶段已写入但刷新失败

- Test/check:
  - [ ] pandora_actions/test/pr69_scenario_coverage_test.dart::内容阶段已写入但刷新失败
- Assertion scope: 计划断言：页面提示该写入已经发生，不显示「数据没有变更」，也不把尚未核实的关联人状态说成已更新
- Coverage note: 此具名测试尚未创建，尚未确认现有用例能完整替代；覆盖缺口保留。

#### Scenario: 已关闭任务没有编辑入口

- Test/check:
  - [ ] pandora_actions/test/pr69_scenario_coverage_test.dart::已关闭任务没有编辑入口
- Assertion scope: 计划断言：只呈现真实状态与只读内容，不提供一般编辑、重提、审核、终止或关联人修改入口；服务端拒绝写请求时如实提示
- Coverage note: 此具名测试尚未创建，尚未确认现有用例能完整替代；覆盖缺口保留。

### Requirement: 删除入口按任务状态给出

#### Scenario: 待审核详情没有删除入口

- Test/check:
  - [ ] pandora_actions/test/pr69_scenario_coverage_test.dart::待审核详情没有删除入口
- Assertion scope: 计划断言：操作区只有一般编辑，没有「删除任务」，也没有等价删除入口
- Coverage note: 此具名测试尚未创建，尚未确认现有用例能完整替代；覆盖缺口保留。

#### Scenario: 已驳回详情没有删除入口

- Test/check:
  - [ ] pandora_actions/test/pr69_scenario_coverage_test.dart::已驳回详情没有删除入口
- Assertion scope: 计划断言：操作区只有修改并重新提交，没有「删除任务」
- Coverage note: 此具名测试尚未创建，尚未确认现有用例能完整替代；覆盖缺口保留。

#### Scenario: 进行中与已关闭仍可删除

- Test/check:
  - [ ] pandora_actions/test/pr69_scenario_coverage_test.dart::进行中与已关闭仍可删除
- Assertion scope: 计划断言：操作区出现「删除任务」，确认后按既有删除合同执行
- Coverage note: 此具名测试尚未创建，尚未确认现有用例能完整替代；覆盖缺口保留。

#### Scenario: 服务端状态冲突不当作删除成功

- Test/check:
  - [ ] pandora_actions/test/pr69_scenario_coverage_test.dart::服务端状态冲突不当作删除成功
- Assertion scope: 计划断言：页面保留详情并提示无法删除，任务不被移出列表
- Coverage note: 此具名测试尚未创建，尚未确认现有用例能完整替代；覆盖缺口保留。

### Requirement: 审核资格预判失败只收窄不阻断详情

#### Scenario: 服务端投影为有权

- Test/check:
  - [ ] pandora_actions/test/pr69_scenario_coverage_test.dart::服务端投影为有权
- Assertion scope: 计划断言：显示接受与驳回动作，不调用部门、团队、成员或人员目录接口
- Coverage note: 此具名测试尚未创建，尚未确认现有用例能完整替代；覆盖缺口保留。

#### Scenario: 投影为无权或字段缺失

- Test/check:
  - [ ] pandora_actions/test/pr69_scenario_coverage_test.dart::投影为无权或字段缺失
- Assertion scope: 计划断言：不显示接受与驳回动作，任务详情内容照常展示
- Coverage note: 此具名测试尚未创建，尚未确认现有用例能完整替代；覆盖缺口保留。

#### Scenario: 本人和不可审核状态不显示审核

- Test/check:
  - [ ] pandora_actions/test/pr69_scenario_coverage_test.dart::本人和不可审核状态不显示审核
- Assertion scope: 计划断言：不显示接受或驳回动作，不把职位较高当作审核资格
- Coverage note: 此具名测试尚未创建，尚未确认现有用例能完整替代；覆盖缺口保留。

#### Scenario: 服务端拒绝审核

- Test/check:
  - [ ] pandora_actions/test/pr69_scenario_coverage_test.dart::服务端拒绝审核
- Assertion scope: 计划断言：给出可行动的失败提示，不把客户端投影当作授权或成功
- Coverage note: 此具名测试尚未创建，尚未确认现有用例能完整替代；覆盖缺口保留。

#### Scenario: 组织范围读取失败仍展示详情

- Test/check:
  - [ ] pandora_actions/test/pr69_scenario_coverage_test.dart::组织范围读取失败仍展示详情
- Assertion scope: 计划断言：任务详情仍展示真实内容与状态；不显示接受或驳回动作，不显示无权限提示，不把失败当作有权或把任务改成免审核；数据库/查询异常不在此保证范围内，按既有服务端错误处理
- Coverage note: 此具名测试尚未创建，尚未确认现有用例能完整替代；覆盖缺口保留。
