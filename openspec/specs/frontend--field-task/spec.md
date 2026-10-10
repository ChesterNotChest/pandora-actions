# frontend--field-task Specification

## Purpose

员工端任务面保留名称和详情的紧凑列表，点击进入完整详情页。公司及个人关联任务均保留，并如实使用后端四状态审核合同；列表不新增替代进度算法，具体进度展示由详情页及待定统计口径承载。

## Scope

- 规格类型：单页面。
- 对应对象：员工端任务列表页（名称和详情的紧凑列表）。
- 实现状态：规格已确认；当前 master 未实现业务页面。

## Requirements

### Requirement: 任务页展示任务列表与详情
任务页 SHALL 以紧凑列表仅展示任务名称和现有详情字段，较长内容通过滚轮查看；点击任务 SHALL 进入独立完整详情页，不在列表中默认展开全部属性。

#### Scenario: 任务面内容
- **WHEN** 用户翻转至日志入口的任务页
- **THEN** 列表仅展示任务名称和详情文本，点击后进入完整详情页

### Requirement: 任务面保留两类关联任务
任务面 SHALL 展示与当前用户相关的公司任务和个人任务，不因日志面取消任务列表而取消任务面或排除任一来源。列表保持名称与详情的紧凑展示，进度及其他完整信息由详情页按已确认口径呈现。

#### Scenario: 两类任务保留
- **WHEN** 当前用户同时有关联公司任务与个人任务
- **THEN** 两类任务都在任务面可查看，不在日志面混合展示

## Related Specifications

- [任务规则](../backend--task/spec.md)
- [日志与任务页之间的导航](../frontend--field-navigation/spec.md)
- [完整任务详情页](../frontend--field-task-detail/spec.md)
