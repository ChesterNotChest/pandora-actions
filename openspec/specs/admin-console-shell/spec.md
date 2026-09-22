# admin-console-shell Specification

## Purpose
TBD - created by archiving change define-admin-console-presentation. Update Purpose after archive.

## Requirements

### Requirement: 管理端采用左侧导航加右侧工作区
管理端 SHALL 采用左侧导航栏、右侧工作区的布局。

#### Scenario: 布局
- **WHEN** 进入管理端的任一页面
- **THEN** 左侧是导航栏，右侧是工作区

### Requirement: 管理端有首页并展示统计信息
管理端 SHALL 有一个首页，首页 SHALL 展示统计信息。

#### Scenario: 登录后进入首页
- **WHEN** 管理员登录管理端
- **THEN** 进入首页，其中展示统计信息

### Requirement: 导航按业务闭环组织
导航项 SHALL 按业务闭环组织。

具体如何划分闭环，需求方给出的措辞是「按闭环来组织即可」，即此处留给实现决定，不预先规定每一组包含哪些页面。

#### Scenario: 导航按闭环分组
- **WHEN** 检查左侧导航的分组
- **THEN** 各分组对应一条业务闭环，而不是按页面类型罗列
