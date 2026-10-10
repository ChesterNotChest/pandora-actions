# frontend--admin-home Specification

## Purpose

管理员登录后的首页和统计信息。跨页面布局与导航由 frontend--admin-shell 承载，本次不发明统计指标。

## Scope

- 规格类型：单页面。
- 对应对象：管理端首页。
- 实现状态：规格已确认；当前 master 仅有占位页。

## Requirements

### Requirement: 管理端有首页并展示统计信息
管理端 SHALL 有一个首页，首页 SHALL 展示统计信息。

#### Scenario: 登录后进入首页
- **WHEN** 管理员登录管理端
- **THEN** 进入首页，其中展示统计信息

## CodeArts 关联

项目：爱与正义的火箭队（63a38a7675b34b5a8dfec42659837fe6）

| 模块 | 层级 | CodeArts 链接 | 本 SPEC 覆盖范围 |
|---|---|---|---|
| 任务 | Epic | [71163452 任务业务表模块](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163452) | 管理端有首页并展示统计信息 |
| 任务 | Feature | [71163504 管理端任务管理、公司十大任务与首页统计](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163504) | 管理端有首页并展示统计信息 |
| 任务 | Story | [71163510 管理端首页展示统计信息](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163510) | 管理端有首页并展示统计信息 |
