# frontend--admin-organization Specification

## Purpose

管理端组织架构页按部门、下属团队、团队负责人及成员呈现树形关系。部门老总直接维护本人负责部门下的团队及负责人，团队长维护本人负责团队成员；组织关系维护及任命不扩大资料、任务或审核权限。

## Scope

- 规格类型：单页面。
- 对应对象：管理端组织架构页。
- 实现状态：本次对齐规格，未实施页面。

本规格的视觉呈现 SHALL 采用 `standard--frontend-visual-style` 定义的色彩角色、文字层级、尺寸档位、图标系列及组件状态；本规格负责页面内容、业务动作与页面布局，公共视觉定义由该标准集中维护。

## Requirements

### Requirement: 组织架构以树形结构呈现
组织架构 SHALL 按部门、其下团队、团队负责人及成员以树形呈现。团队部门归属 SHALL 引用 backend--team 的显式关联，负责人和成员 SHALL 分别引用团队实体及 backend--user-team，用户自身部门关系引用 backend--user-department。SHALL NOT 从负责人的多部门关系猜测或复制团队归属。

页面 SHALL 按后端资格提供关系维护及负责人任命入口：管理员与创始人保留全局组织维护能力；部门老总仅维护本人负责部门下的团队及负责人，不直接维护普通成员；团队长仅维护本人负责团队成员，不创建团队、任命负责人或改属部门。任何角色 SHALL NOT 获得已有团队改属部门的入口；后端亦须拒绝改属请求。负责人任命与成员维护 SHALL 遵循团队与用户部门归属一致性校验，失败时如实提示，不自动补建部门关系。查看范围仍按既有查看权限，SHALL NOT 将维护范围等同于可见范围。

#### Scenario: 部门下展示团队
- **WHEN** 查看组织架构
- **THEN** 团队位于其所属部门节点下，展示真实负责人及成员关系

#### Scenario: 部门老总维护下属团队长
- **WHEN** 部门老总维护组织关系
- **THEN** 仅可维护本人负责部门下的团队及负责人，不直接维护普通成员或其他部门团队

#### Scenario: 团队长维护本团队成员
- **WHEN** 团队长登录管理端并维护本人负责团队
- **THEN** 可新增或移除成员关系，不能维护其他团队或任命团队负责人

#### Scenario: 前端不能绕过后端资格
- **WHEN** 直接请求页面未提供的组织操作
- **THEN** 后端仍按相同范围拒绝，不以按钮可见性作为唯一权限控制

已有无部门团队不纳入本次迁移及兼容展示范围，编码阶段由数据库清洗处理；本次不执行数据库清洗，也不猜测团队部门归属。部门逻辑删除后，其下团队一并逻辑删除，组织树不再将其作为有效部门或团队展示。

## CodeArts 关联

本次组织层级、维护范围、管理端准入或对齐流程调整尚未同步到 CodeArts；以下保留既有追踪链接，不代表远端条目已更新。

项目：爱与正义的火箭队（63a38a7675b34b5a8dfec42659837fe6）

| 模块 | 层级 | CodeArts 链接 | 本 SPEC 覆盖范围 |
|---|---|---|---|
| 用户 | Epic | [71163316 用户管理](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163316) | 组织架构以树形结构呈现（用户 段） |
| 用户 | Feature | [71163319 人员身份与个人信息](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163319) | 组织架构以树形结构呈现 |
| 用户 | Story | [71163328 查看人员资料](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163328) | 组织架构以树形结构呈现 |
| 部门 | Epic | [71163523 部门管理](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163523) | 组织架构以树形结构呈现（部门 段） |
| 部门 | Feature | [71163541 组织架构树的部门分段](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163541) | 组织架构以树形结构呈现 |
| 部门 | Story | [71163544 组织架构树的部门节点与负责人呈现](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163544) | 组织架构以树形结构呈现 |
| 用户-部门关系 | Epic | [71163556 部门成员关系管理](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163556) | 组织架构以树形结构呈现（用户-部门关系 段） |
| 用户-部门关系 | Feature | [71163564 部门成员查询与组织架构展示](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163564) | 组织架构以树形结构呈现 |
| 用户-部门关系 | Story | [71163567 查询部门成员关系并展示组织架构](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163567) | 组织架构以树形结构呈现 |
| 团队 | Epic | [71163524 团队管理](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163524) | 组织架构以树形结构呈现（团队 段） |
| 团队 | Feature | [71163543 组织树中的团队呈现](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163543) | 组织架构以树形结构呈现 |
| 团队 | Story | [71163546 在组织架构中展示团队与负责人](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163546) | 组织架构以树形结构呈现 |
| 用户-团队关系 | Epic | [71163555 团队成员关系管理](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163555) | 组织架构以树形结构呈现（用户-团队关系 段） |
| 用户-团队关系 | Feature | [71163566 团队成员关系查询与组织架构展示](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163566) | 组织架构以树形结构呈现 |
| 用户-团队关系 | Story | [71163568 双向查询团队成员关系并展示组织架构](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163568) | 组织架构以树形结构呈现 |
