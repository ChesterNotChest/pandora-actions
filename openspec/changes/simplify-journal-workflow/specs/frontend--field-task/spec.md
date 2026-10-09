## REMOVED Requirements

### Requirement: 任务的可见属性
**Reason**: 列表改为紧凑摘要，完整属性由独立详情页承载且进度暂隐藏。
**Migration**: 参见 frontend--field-task-detail，任务本身字段不变。

## MODIFIED Requirements

### Requirement: 任务页展示任务列表与详情
任务页 SHALL 以紧凑列表仅展示任务名称和现有详情字段，较长内容通过滚轮查看；点击任务 SHALL 进入独立完整详情页，不在列表中默认展开全部属性。

#### Scenario: 任务面内容
- **WHEN** 用户翻转至日志入口的任务页
- **THEN** 列表仅展示任务名称和详情文本，点击后进入完整详情页

## ADDED Requirements

### Requirement: 任务面保留两类关联任务
任务面 SHALL 展示与当前用户相关的公司任务和个人任务，不因日志面取消任务列表而取消任务面或排除任一来源。列表 SHALL NOT 展示任务进度，完整信息由详情页呈现。

#### Scenario: 两类任务保留
- **WHEN** 当前用户同时有关联公司任务与个人任务
- **THEN** 两类任务都在任务面可查看，不在日志面混合展示
