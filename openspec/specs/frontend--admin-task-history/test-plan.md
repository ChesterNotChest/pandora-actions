# frontend--admin-task-history Test Plan

Spec: [spec.md](spec.md)

## Current Mapping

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
