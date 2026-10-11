# frontend--admin-task Specification

## Purpose

管理端任务页面提供原有完整增删改查及两端一致的来源判定，并为员工端主页设置公司十大任务的选取、展示顺序与显示方式。具体任务数据仍由 backend--task 承载，设置权限与显示机制暂待后续确认。

## Scope

- 规格类型：单页面。
- 对应对象：管理端任务管理页（完整任务管理及公司十大任务设置）。
- 实现状态：规格已确认；当前 master 未实现业务页面。

## Requirements

### Requirement: 管理端提供任务的完整增删改查
管理端 SHALL 提供任务的完整增删改查，SHALL NOT 只提供「公司 10 大重要事项管理」这一项能力。

由管理端创建的任务，其来源的判定与员工端创建任务一致 —— 由创建者与查看者的关系决定，不由「是在哪一端创建的」决定。

#### Scenario: 管理端可完整操作任务
- **WHEN** 管理员在管理端操作任务
- **THEN** 可以新增、查看、修改与删除任务

#### Scenario: 两端创建任务无差别
- **WHEN** 同一名用户分别在管理端与员工端创建任务
- **THEN** 两项任务的来源判定规则相同

### Requirement: 管理端设置公司十大任务
管理端任务页面 SHALL 提供为员工端主页设置“公司十大任务”的能力：从全公司范围的任务中手动选择最多十条，指定其展示顺序和显示方式。员工端主页 SHALL 使用这份设置，不自动替换为个人收到任务的前十条。

本次 SHALL NOT 定义设置权限、存储字段、接口或关闭、删除等任务状态的具体显示机制；相关显示由管理端设置，具体机制后续确认。既有任务完整增删改查及两端一致的来源判定 SHALL 保留，不因增加这项设置而缩减。

#### Scenario: 手动选择与排序
- **WHEN** 在管理端设置公司十大任务
- **THEN** 可手动选定最多十条公司范围任务，指定主页展示顺序和显示方式

#### Scenario: 超过十条
- **WHEN** 尝试将十一条任务同时设为公司十大任务
- **THEN** 设置不接受超过十条的名单

#### Scenario: 保留原任务管理
- **WHEN** 公司十大任务设置能力加入管理端
- **THEN** 原任务增删改查与来源判定要求保持不变

## CodeArts 关联

项目：爱与正义的火箭队（63a38a7675b34b5a8dfec42659837fe6）

| 模块 | 层级 | CodeArts 链接 | 本 SPEC 覆盖范围 |
|---|---|---|---|
| 任务 | Epic | [71163452 任务业务表模块](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163452) | 管理端提供任务的完整增删改查、管理端设置公司十大任务 |
| 任务 | Feature | [71163504 管理端任务管理、公司十大任务与首页统计](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163504) | 管理端提供任务的完整增删改查、管理端设置公司十大任务 |
| 任务 | Story | [71163506 管理端任务完整增删改查](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163506) | 管理端提供任务的完整增删改查 |
| 任务 | Story | [71163508 公司十大任务设置与主页呈现闭环](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163508) | 管理端设置公司十大任务 |
