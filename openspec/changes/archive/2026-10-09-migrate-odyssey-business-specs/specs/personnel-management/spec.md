# Spec Delta

## ADDED Requirements

### Requirement: 职称编辑入口
管理端人员管理页面 SHALL 只向管理员提供逐人编辑职称的入口，并 SHALL 以下拉框形式提供选择。职称取值与服务端权限限制 SHALL 引用 `backend--user`。

#### Scenario: 编辑入口唯一
- **WHEN** 需要修改某人的职称
- **THEN** 在管理端人员管理页面以下拉框编辑，无其它入口

#### Scenario: 非管理员没有职称编辑入口
- **WHEN** 非管理员用户查看人员管理页面
- **THEN** 页面不提供职称编辑入口

## MODIFIED Requirements

### Requirement: 组织架构以树形结构呈现
组织架构 SHALL 以树形结构呈现。树所用的人员与组织事实 SHALL 引用 `backend--user`、`backend--department`、`backend--team` 和两张用户归属关系表；团队部门归属 SHALL 使用团队模块提供的推导结果。

#### Scenario: 树形呈现
- **WHEN** 管理员查看组织架构
- **THEN** 以树形结构呈现上下级关系

## REMOVED Requirements

### Requirement: 人员增删仅限管理员

**Reason**: 按本次业务表分工迁移要求，移除旧承载位置，业务要求继续有效。

**Migration**: 迁至 backend--user；本变更 design.md 记录条款映射，未决项仍见 QUESTIONS.md。

### Requirement: 完整的人员生命周期

**Reason**: 按本次业务表分工迁移要求，移除旧承载位置，业务要求继续有效。

**Migration**: 迁至 backend--user；本变更 design.md 记录条款映射，未决项仍见 QUESTIONS.md。

### Requirement: 组织架构由上级建立并任命

**Reason**: 按本次业务表分工迁移要求，移除旧承载位置，业务要求继续有效。

**Migration**: 迁至 backend--department、backend--team、backend--user-team；本变更 design.md 记录条款映射，未决项仍见 QUESTIONS.md。

### Requirement: 组织架构的上下级越权

**Reason**: 按本次业务表分工迁移要求，移除旧承载位置，业务要求继续有效。

**Migration**: 迁至 backend--team、backend--user-team；本变更 design.md 记录条款映射，未决项仍见 QUESTIONS.md。
