# frontend--field-task Specification

## Purpose

日志入口另一面的任务页面，展示任务列表、详情与可见属性；任务持久化及业务规则由 backend--task 承载。

## Scope

- 规格类型：单页面。
- 对应对象：员工端任务页。
- 实现状态：规格已确认；当前 master 未实现业务页面。

## Requirements

### Requirement: 任务的可见属性
任务 SHALL 具有名称、进度、详情、关联人、截止时间、紧急程度。

#### Scenario: 查看一个任务
- **WHEN** 用户查看任一任务
- **THEN** 可见其名称、进度、详情、关联人、截止时间与紧急程度

### Requirement: 任务页展示任务列表与详情
任务页 SHALL 展示任务列表与任务详情。

#### Scenario: 任务面内容
- **WHEN** 用户翻转至日志入口的任务页
- **THEN** 页面展示任务列表与任务详情

## Related Specifications

- [任务规则](../backend--task/spec.md)
- [日志与任务页之间的导航](../frontend--field-navigation/spec.md)
