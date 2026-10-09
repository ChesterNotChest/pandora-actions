# personnel-management Specification

## Purpose

管理端人员与组织页面的呈现：人员列表、依据人员关系的组织架构树，以及管理员逐人选择职称的下拉框入口。人员生命周期和组织写操作由相应 backend-- 表规格承载；本次保留既有页面边界。

## Requirements

### Requirement: 人员管理以列表形式呈现
人员管理 SHALL 以列表形式呈现。当前阶段以可用性优先。

#### Scenario: 列表形态
- **WHEN** 管理员进入人员管理
- **THEN** 人员以列表形式呈现

### Requirement: 组织架构以树形结构呈现
组织架构 SHALL 以树形结构呈现。树所用的人员与组织事实 SHALL 引用 `backend--user`、`backend--department`、`backend--team` 和两张用户归属关系表；团队部门归属 SHALL 使用团队模块提供的推导结果。

#### Scenario: 树形呈现
- **WHEN** 管理员查看组织架构
- **THEN** 以树形结构呈现上下级关系

### Requirement: 职称编辑入口
管理端人员管理页面 SHALL 只向管理员提供逐人编辑职称的入口，并 SHALL 以下拉框形式提供选择。职称取值与服务端权限限制 SHALL 引用 `backend--user`。

#### Scenario: 编辑入口唯一
- **WHEN** 需要修改某人的职称
- **THEN** 在管理端人员管理页面以下拉框编辑，无其它入口

#### Scenario: 非管理员没有职称编辑入口
- **WHEN** 非管理员用户查看人员管理页面
- **THEN** 页面不提供职称编辑入口
