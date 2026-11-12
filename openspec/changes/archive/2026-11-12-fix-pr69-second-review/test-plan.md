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
  - [ ] pandora_actions/test/admin/ui_audit/task_history_behavior_test.dart::列表刷新失败后恢复在途禁用重试，成功后释放交互
  - [ ] pandora_actions/test/admin/ui_audit/task_history_behavior_test.dart::列表刷新失败后恢复在途禁用重试，失败后释放交互
  - [ ] pandora_actions/test/admin/ui_audit/task_history_behavior_test.dart::版本列表失败重试在恢复期间禁用
- Assertion scope: 模拟首次恢复后的列表失败并保留上下文；再次延迟恢复时重试 disabled、仓库读取次数不变；成功和失败后 saving 清除、搜索与恢复按钮重新启用。版本列表错误态与延迟恢复并存时版本重试禁用。
- Coverage note: 计划新增源码；最后一项若无法由公开交互构造则保留待确认，不用私有状态注入冒充真实交互。选择失效后 finally 释放的防御分支需静态检查，真实端到端未覆盖。
