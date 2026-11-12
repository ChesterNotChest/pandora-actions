# Test Plan

本次回溯重建计划；不代表原实施前已有 Anvil 审阅。[X] 仅表示核对源码的映射，不代表运行。未确认的覆盖保持缺口。

## backend--notification

### Requirement: 免审转换产生即时审核通过结果

#### Scenario: 免审创建即时通过

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/Pr69ScenarioCoverageTest.java::免审创建即时通过
- Assertion scope: 计划断言：任务进入进行中，创建者与有效关联人中当前仍在职且可查看者各收到一条审核通过通知；不产生审核申请
- Coverage note: 此具名测试尚未创建，尚未确认现有用例能完整替代；覆盖缺口保留。

#### Scenario: 免审实际编辑即时通过

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/Pr69ScenarioCoverageTest.java::免审实际编辑即时通过
- Assertion scope: 计划断言：每次实际业务变更产生一条审核通过结果，按变更后相关人投递；不产生内容更新或审核申请事件
- Coverage note: 此具名测试尚未创建，尚未确认现有用例能完整替代；覆盖缺口保留。

#### Scenario: 无变化保存不通知

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/Pr69ScenarioCoverageTest.java::无变化保存不通知
- Assertion scope: 计划断言：不新增审核通过、审核申请或内容更新通知
- Coverage note: 此具名测试尚未创建，尚未确认现有用例能完整替代；覆盖缺口保留。

#### Scenario: 免审重新提交隔离旧轮次

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/Pr69ScenarioCoverageTest.java::免审重新提交隔离旧轮次
- Assertion scope: 计划断言：任务进入进行中并仅产生一次新的通过结果，旧请求不能再次处理，不制造等待人工处理的新请求
- Coverage note: 此具名测试尚未创建，尚未确认现有用例能完整替代；覆盖缺口保留。

#### Scenario: 即时通过通知失败回滚

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/Pr69ScenarioCoverageTest.java::即时通过通知失败回滚
- Assertion scope: 计划断言：创建、实际编辑或重新提交连同通知整体回滚，不保留已变更业务或半条结果
- Coverage note: 此具名测试尚未创建，尚未确认现有用例能完整替代；覆盖缺口保留。

#### Scenario: 最高层本人验收即时完成

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/Pr69ScenarioCoverageTest.java::最高层本人验收即时完成
- Assertion scope: 计划断言：同事务生成一条 TASK_CLOSED 自动通过结果，向既有相关且可查看人员投递，不生成 TASK_CLOSE_REQUESTED；旧开放请求失效，业务或通知失败均整体回滚
- Coverage note: 此具名测试尚未创建，尚未确认现有用例能完整替代；覆盖缺口保留。

#### Scenario: 最高层实际编辑待审核任务即时通过

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/Pr69ScenarioCoverageTest.java::最高层实际编辑待审核任务即时通过
- Assertion scope: 计划断言：原子发布一次 TASK_REVIEW_APPROVED 自动结果并失效旧请求，普通待审核编辑不套用此豁免
- Coverage note: 此具名测试尚未创建，尚未确认现有用例能完整替代；覆盖缺口保留。

## backend--task

### Requirement: 任务状态

#### Scenario: 状态转换矩阵

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/Pr69ScenarioCoverageTest.java::状态转换矩阵
- Assertion scope: 计划断言：系统仅允许下表所列转换
- Coverage note: 此具名测试尚未创建，尚未确认现有用例能完整替代；覆盖缺口保留。

#### Scenario: 状态取值

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/Pr69ScenarioCoverageTest.java::状态取值
- Assertion scope: 计划断言：其状态属于上述五种，不将待审核伪装为进行中，也不将已驳回伪装为已完成
- Coverage note: 此具名测试尚未创建，尚未确认现有用例能完整替代；覆盖缺口保留。

#### Scenario: 待审核不能直接完成

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/Pr69ScenarioCoverageTest.java::待审核不能直接完成
- Assertion scope: 计划断言：拒绝该状态转换，审核动作仍须由有资格的上级执行
- Coverage note: 此具名测试尚未创建，尚未确认现有用例能完整替代；覆盖缺口保留。

#### Scenario: 驳回后修改并重新提交

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/Pr69ScenarioCoverageTest.java::驳回后修改并重新提交
- Assertion scope: 计划断言：保留同一任务标识、原文及关联，并按提交时创建者的当前职位判定进入待审核或进行中
- Coverage note: 此具名测试尚未创建，尚未确认现有用例能完整替代；覆盖缺口保留。

#### Scenario: 已通过任务编辑后重新判定

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/Pr69ScenarioCoverageTest.java::已通过任务编辑后重新判定
- Assertion scope: 计划断言：按编辑操作者与创建者的当前职位重新判定，最高层操作者免审；其余按创建者职位判断，需要审核则进入待审核，否则保持进行中
- Coverage note: 此具名测试尚未创建，尚未确认现有用例能完整替代；覆盖缺口保留。

#### Scenario: 职位变化不追溯既有状态

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/Pr69ScenarioCoverageTest.java::职位变化不追溯既有状态
- Assertion scope: 计划断言：该任务既有状态保持不变，只有之后的重新提交或实际编辑按变化后的当前职位判定
- Coverage note: 此具名测试尚未创建，尚未确认现有用例能完整替代；覆盖缺口保留。

#### Scenario: 关联人与标签变更同样重新判定

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/Pr69ScenarioCoverageTest.java::关联人与标签变更同样重新判定
- Assertion scope: 计划断言：写入成功后最高层操作者免审；其余按创建者当前职位重新判定，需要审核则回到待审核，否则保持进行中
- Coverage note: 此具名测试尚未创建，尚未确认现有用例能完整替代；覆盖缺口保留。

#### Scenario: 原样重放不触发重新判定

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/Pr69ScenarioCoverageTest.java::原样重放不触发重新判定
- Assertion scope: 计划断言：按幂等成功处理，不触发重新提交判定，也不改变任务状态
- Coverage note: 此具名测试尚未创建，尚未确认现有用例能完整替代；覆盖缺口保留。

#### Scenario: 待关闭任务拒绝编辑类动作

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/Pr69ScenarioCoverageTest.java::待关闭任务拒绝编辑类动作
- Assertion scope: 计划断言：返回 `STATE_CONFLICT`，任务内容、关联人、标签、状态与完成时间均不变；关闭审核仍可由严格上级接受或驳回
- Coverage note: 此具名测试尚未创建，尚未确认现有用例能完整替代；覆盖缺口保留。

#### Scenario: 已关闭任务是生命周期终点

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/Pr69ScenarioCoverageTest.java::已关闭任务是生命周期终点
- Assertion scope: 计划断言：拒绝该请求并保持已完成，任务内容、完成时间、关联关系及标签关系均不变
- Coverage note: 此具名测试尚未创建，尚未确认现有用例能完整替代；覆盖缺口保留。

#### Scenario: 已关闭任务仍可逻辑删除

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/Pr69ScenarioCoverageTest.java::已关闭任务仍可逻辑删除
- Assertion scope: 计划断言：任务被标记为已删除并沿用既有删除合同，该操作不被当作编辑或重新打开
- Coverage note: 此具名测试尚未创建，尚未确认现有用例能完整替代；覆盖缺口保留。

#### Scenario: 并发状态变化按锁内当前状态判定

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/Pr69ScenarioCoverageTest.java::并发状态变化按锁内当前状态判定
- Assertion scope: 计划断言：编辑按锁内当前状态判定，不复用锁前快照：目标已被逻辑删除则按既有合同返回 `NOT_FOUND`；目标仍存在但状态已不可编辑则返回 `STATE_CONFLICT`；任务仍为进行中则按创建者当前职位重新判定，符合条件时进入待审核
- Coverage note: 此具名测试尚未创建，尚未确认现有用例能完整替代；覆盖缺口保留。

#### Scenario: 重判条件更新失败整体回滚

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/Pr69ScenarioCoverageTest.java::重判条件更新失败整体回滚
- Assertion scope: 计划断言：整次编辑返回 `STATE_CONFLICT`，内容、关联人、标签及同事务成功审计回滚，不留下半写；失败审计仍按 `backend--admin-audit-log` 的独立事务合同追加；已提交的状态动作不被覆盖
- Coverage note: 此具名测试尚未创建，尚未确认现有用例能完整替代；覆盖缺口保留。

#### Scenario: 最高层有权编辑免审

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/Pr69ScenarioCoverageTest.java::最高层有权编辑免审
- Assertion scope: 计划断言：保持进行中并产生自动通过结果，不因创建者职位较低进入待审核；权限、不可编辑状态、无变化幂等规则不变
- Coverage note: 此具名测试尚未创建，尚未确认现有用例能完整替代；覆盖缺口保留。

#### Scenario: 最高层实际编辑待审核任务

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/Pr69ScenarioCoverageTest.java::最高层实际编辑待审核任务
- Assertion scope: 计划断言：转为进行中并发布自动通过结果、失效旧开放请求；普通操作者及无变化保存不因此自动通过
- Coverage note: 此具名测试尚未创建，尚未确认现有用例能完整替代；覆盖缺口保留。

### Requirement: 创建者申请关闭进行中的任务

#### Scenario: 申请后审核通过

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/Pr69ScenarioCoverageTest.java::申请后审核通过
- Assertion scope: 计划断言：状态按 IN_PROGRESS → TO_BE_CLOSED → CLOSED 流转，只有通过时记录完成时间，任务与关联仍保留
- Coverage note: 此具名测试尚未创建，尚未确认现有用例能完整替代；覆盖缺口保留。

#### Scenario: 申请后审核驳回

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/Pr69ScenarioCoverageTest.java::申请后审核驳回
- Assertion scope: 计划断言：状态恢复 IN_PROGRESS，完成时间为空，内容与关联不变，可再次申请验收
- Coverage note: 此具名测试尚未创建，尚未确认现有用例能完整替代；覆盖缺口保留。

#### Scenario: 禁止越权或重复申请

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/Pr69ScenarioCoverageTest.java::禁止越权或重复申请
- Assertion scope: 计划断言：越权返回 FORBIDDEN，状态不适用返回 STATE_CONFLICT，不写入数据
- Coverage note: 此具名测试尚未创建，尚未确认现有用例能完整替代；覆盖缺口保留。

#### Scenario: 最高层创建者免审完成

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/Pr69ScenarioCoverageTest.java::最高层创建者免审完成
- Assertion scope: 计划断言：直接 CLOSED、记录完成时间并发送自动完成结果；重复操作返回 STATE_CONFLICT，无权操作仍返回 FORBIDDEN
- Coverage note: 此具名测试尚未创建，尚未确认现有用例能完整替代；覆盖缺口保留。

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

## frontend--field-task-detail

### Requirement: 展示关闭申请与审核动作

#### Scenario: 创建者申请关闭

- Test/check:
  - [ ] pandora_actions/test/pr69_scenario_coverage_test.dart::创建者申请关闭
- Assertion scope: 计划断言：展示待验收且不显示完成时间，提示等待审核
- Coverage note: 此具名测试尚未创建，尚未确认现有用例能完整替代；覆盖缺口保留。

#### Scenario: 最高层创建者直接完成

- Test/check:
  - [ ] pandora_actions/test/pr69_scenario_coverage_test.dart::最高层创建者直接完成
- Assertion scope: 计划断言：显示已完成及完成时间，不提示仍需上级审核
- Coverage note: 此具名测试尚未创建，尚未确认现有用例能完整替代；覆盖缺口保留。

#### Scenario: 上级审核关闭申请

- Test/check:
  - [ ] pandora_actions/test/pr69_scenario_coverage_test.dart::上级审核关闭申请
- Assertion scope: 计划断言：如实显示已完成或进行中，反馈与实际结果一致
- Coverage note: 此具名测试尚未创建，尚未确认现有用例能完整替代；覆盖缺口保留。

### Requirement: 任务关联人选择复用职工树

#### Scenario: 新建与编辑共享交互

- Test/check:
  - [ ] pandora_actions/test/pr69_scenario_coverage_test.dart::新建与编辑共享交互
- Assertion scope: 计划断言：现有草稿人员以标签保留，确认后回写草稿，取消不产生变更
- Coverage note: 此具名测试尚未创建，尚未确认现有用例能完整替代；覆盖缺口保留。

## frontend--people-lookup

### Requirement: 职工树选择模式与可移除已选标签

#### Scenario: 跨团队多选及移除

- Test/check:
  - [ ] pandora_actions/test/pr69_scenario_coverage_test.dart::跨团队多选及移除
- Assertion scope: 计划断言：其余选择保留，列表勾选与标签同步，确认仅返回剩余人员
- Coverage note: 此具名测试尚未创建，尚未确认现有用例能完整替代；覆盖缺口保留。

#### Scenario: 单选及取消

- Test/check:
  - [ ] pandora_actions/test/pr69_scenario_coverage_test.dart::单选及取消
- Assertion scope: 计划断言：树内只保留乙标签，但原表单仍保留甲；确认空选择才清空原字段
- Coverage note: 此具名测试尚未创建，尚未确认现有用例能完整替代；覆盖缺口保留。

#### Scenario: 浏览与选人权限分离

- Test/check:
  - [ ] pandora_actions/test/pr69_scenario_coverage_test.dart::浏览与选人权限分离
- Assertion scope: 计划断言：选择模式仍允许选择，纯浏览仍按原业务权限灰显，不能据此扩大写权限
- Coverage note: 此具名测试尚未创建，尚未确认现有用例能完整替代；覆盖缺口保留。

### Requirement: 人员树路径可点击定位祖先层级

#### Scenario: 点击部门路径

- Test/check:
  - [ ] pandora_actions/test/pr69_scenario_coverage_test.dart::点击部门路径
- Assertion scope: 计划断言：返回该部门菜单、保留已选人员，旧团队请求不覆盖部门结果
- Coverage note: 此具名测试尚未创建，尚未确认现有用例能完整替代；覆盖缺口保留。
