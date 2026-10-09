# frontend--admin-personnel Specification

## Purpose

人员列表、完整生命周期、增删权限，以及管理员逐人以下拉框修改职称的页面约束。职称取值由用户表规格承载。

## Scope

- 规格类型：单页面。
- 对应对象：管理端人员管理页。
- 实现状态：规格已确认；当前 master 未实现业务页面。

## Requirements

### Requirement: 职称只由管理员编辑
职称 SHALL 只能由管理员在管理端的人员管理页面逐人编辑，SHALL 以下拉框形式提供选择。

#### Scenario: 编辑入口唯一
- **WHEN** 需要修改某人的职称
- **THEN** 在管理端人员管理页面以下拉框编辑，无其它入口

#### Scenario: 本人不能改
- **WHEN** 一名非管理员用户尝试修改职称
- **THEN** 系统拦截

### Requirement: 人员增删仅限管理员
人员的添加与删除 SHALL 只由具备管理员角色的人员执行，SHALL NOT 允许其余角色执行。

#### Scenario: 管理员增删人员
- **WHEN** 管理员添加或删除一名人员
- **THEN** 系统执行该操作

#### Scenario: 非管理员增删人员
- **WHEN** 非管理员角色的用户尝试添加或删除人员
- **THEN** 系统拦截该操作

### Requirement: 完整的人员生命周期
人员管理 SHALL 覆盖完整的人员生命周期，SHALL NOT 只提供一个示意性的添加按钮。

「离职」SHALL 以 `DISABLED` 表达，SHALL NOT 从存储中移除该人员的记录。

> 需求材料自述没有对公司的运作（人员录入、人员离职等）作过说明，并反问是否只需一个示意按钮。答复选了完整生命周期，同时把「离职」的语义定在 `DISABLED` 上。

#### Scenario: 覆盖完整生命周期
- **WHEN** 检查人员管理提供的能力
- **THEN** 覆盖人员的录入、变更与离职，不只是一个添加按钮

#### Scenario: 离职不删除记录
- **WHEN** 一名人员离职
- **THEN** 其记录被标记为 `DISABLED` 并保留

### Requirement: 人员管理以列表形式呈现
人员管理 SHALL 以列表形式呈现。当前阶段以可用性优先。

#### Scenario: 列表形态
- **WHEN** 管理员进入人员管理
- **THEN** 人员以列表形式呈现
