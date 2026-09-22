# personnel-management Specification

## Purpose
TBD - created by archiving change define-admin-console-presentation. Update Purpose after archive.

## Requirements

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

### Requirement: 组织架构以树形结构呈现
组织架构 SHALL 以**树形结构**呈现。

树的构成 SHALL 依据人员、部门与团队三者的关系，SHALL NOT 依据「部门包含团队」这类硬性包含关系 —— 团队与部门之间没有硬关联，一个团队归属哪个部门，由该团队负责人的所属部门决定。

#### Scenario: 树形呈现
- **WHEN** 管理员查看组织架构
- **THEN** 以树形结构呈现上下级关系

#### Scenario: 团队归属由负责人决定
- **WHEN** 判定一个团队归属于哪个部门
- **THEN** 依据该团队负责人的所属部门，而不是团队自身持有的部门字段

### Requirement: 组织架构由上级建立并任命
组织架构 SHALL 由上级对下级逐级建立：创始人 SHALL 能创立部门并任命部门负责人；部门负责人 SHALL 能在本部门内创建团队并任命团队负责人；团队负责人 SHALL 能将人员加入本团队。

#### Scenario: 创始人创立部门
- **WHEN** 创始人创立一个部门并任命该部门负责人
- **THEN** 该部门存在，且被任命者成为该部门负责人

#### Scenario: 部门负责人创建团队
- **WHEN** 部门负责人在其部门内创建团队并任命团队负责人
- **THEN** 该团队存在

#### Scenario: 团队负责人加入成员
- **WHEN** 团队负责人将一名人员加入其团队
- **THEN** 该人员归属该团队

### Requirement: 组织架构的上下级越权
组织架构的建立与任命 SHALL 只在本级范围内进行，SHALL NOT 允许跨出本级。

#### Scenario: 不得操作其它部门
- **WHEN** 一名部门负责人尝试在其所属部门之外创建团队
- **THEN** 系统拦截该操作
