# frontend--admin-organization Specification

## Purpose

管理端组织架构页面以树形呈现人员、部门、团队及其关系。部门与团队的创建、任命和本级操作范围由对应后端表合同承载，页面使用这些事实，不构造部门硬包含团队或职称晋升层级。

## Scope

- 规格类型：单页面。
- 对应对象：管理端组织架构页。
- 实现状态：本次对齐规格，未实施页面。

## Requirements

### Requirement: 组织架构以树形结构呈现
组织架构 SHALL 以树形结构呈现。树所用的人员与组织事实 SHALL 引用 `backend--user`、`backend--department`、`backend--team` 和两张用户归属关系表；团队部门归属 SHALL 使用团队模块提供的推导结果。

#### Scenario: 树形呈现
- **WHEN** 管理员查看组织架构
- **THEN** 以树形结构呈现上下级关系
