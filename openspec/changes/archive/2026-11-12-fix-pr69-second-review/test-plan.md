# Test Plan

## frontend--admin-task-history

### Requirement: 明确确认恢复选项及结果

#### Scenario: 确认及取消

- Test/check:
  - [X] pandora_actions/test/admin/ui_audit/task_history_behavior_test.dart::取消不请求，默认不恢复关系，勾选项独立传递
  - [X] pandora_actions/test/admin/ui_audit/task_history_behavior_test.dart::恢复失败保留上下文，不显示成功，允许刷新重试
- Assertion scope: 取消不请求，选项默认 false 且独立传递；失败保留上下文、无成功提示。
- Coverage note: 成功来源关系、刷新令牌的完整断言未确认，保留缺口。

#### Scenario: 恢复期间列表重试互斥

- Test/check:
  - [X] pandora_actions/test/admin/ui_audit/task_history_behavior_test.dart::列表刷新失败后恢复在途禁用重试，${fails ? '失败' : '成功'}后释放交互
- Assertion scope: 循环 fails=false/true 生成成功与失败两例；首次恢复后列表失败保留详情，再次延迟恢复时任务重试禁用、点击不增加 tasks 读取、恢复提交次数为2、搜索禁用；请求结束搜索/重试启用，失败时恢复按钮可再用，成功时显示 V3；随后重试可恢复列表。
- Coverage note: 未构造版本/详情错误态与恢复请求并存的真实交互；选择失效后 finally 释放的防御分支、成功来源关系及真实端到端仍无直接运行断言。
