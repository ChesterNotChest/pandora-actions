# frontend--admin-organization Specification

## Purpose

管理端组织架构页面以树形呈现人员、部门、团队及其关系。部门与团队的创建、任命与组织操作由对应后端表合同承载：部门与团队是并列的组织维度，团队不绑定部门，页面 SHALL NOT 因团队没有部门归属而隐藏它，也不构造部门硬包含团队或职称晋升层级。

## Scope

- 规格类型：单页面。
- 对应对象：管理端组织架构页。
- 实现状态：本次对齐规格，未实施页面。

## Requirements

### Requirement: 组织架构以树形结构呈现
组织架构 SHALL 以树形结构呈现。树所用的人员与组织事实 SHALL 引用 `backend--user`、`backend--department`、`backend--team` 和两张用户归属关系表。部门与团队 SHALL 作为并列的组织维度呈现：SHALL 能显示独立部门与独立团队，团队 SHALL NOT 因没有部门归属、推导不出部门归属或负责人关联多个部门而被隐藏、省略或替换为部门节点。团队负责人事实与成员关系 SHALL 分别引用 `backend--team` 与 `backend--user-team`，不要求为呈现补齐团队的部门归属。

#### Scenario: 树形呈现
- **WHEN** 管理员查看组织架构
- **THEN** 以树形结构呈现上下级关系，部门节点与团队节点各自独立

#### Scenario: 独立团队仍然呈现
- **WHEN** 一个团队没有部门归属或推导不出部门归属
- **THEN** 该团队仍以其负责人和成员事实在树中呈现，不被隐藏或省略

#### Scenario: 部门成员维护遵循后端权限
- **WHEN** 管理端提供新增或移除部门成员的操作
- **THEN** 页面按 `backend--user-department` 的维护结果呈现，不因按钮可见而绕过目标部门的 `dept` 增改准则

#### Scenario: 负责人多部门不折叠团队
- **WHEN** 团队负责人关联多个部门
- **THEN** 这些部门关系按负责人自身的事实呈现，团队不因此被复制、隐藏或挑选单一部门归属

## CodeArts 关联

项目：爱与正义的火箭队（63a38a7675b34b5a8dfec42659837fe6）

| 模块 | 层级 | CodeArts 链接 | 本 SPEC 覆盖范围 |
|---|---|---|---|
| 用户 | Epic | [71163316 用户业务表模块](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163316) | 组织架构以树形结构呈现（用户 段） |
| 用户 | Feature | [71163319 人员身份与个人信息](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163319) | 组织架构以树形结构呈现 |
| 用户 | Story | [71163328 查看人员资料](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163328) | 组织架构以树形结构呈现 |
| 部门 | Epic | [71163523 部门业务表模块](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163523) | 组织架构以树形结构呈现（部门 段） |
| 部门 | Feature | [71163541 组织架构树的部门分段](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163541) | 组织架构以树形结构呈现 |
| 部门 | Story | [71163544 组织架构树的部门节点与负责人呈现](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163544) | 组织架构以树形结构呈现 |
| 用户-部门关系 | Epic | [71163556 用户—部门关系业务表模块](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163556) | 组织架构以树形结构呈现（用户-部门关系 段） |
| 用户-部门关系 | Feature | [71163564 归属事实的按端查询与组织树呈现](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163564) | 组织架构以树形结构呈现 |
| 用户-部门关系 | Story | [71163567 按端查询归属事实并呈现组织树成员分段](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163567) | 组织架构以树形结构呈现 |
| 团队 | Epic | [71163524 团队业务表模块](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163524) | 组织架构以树形结构呈现（团队 段） |
| 团队 | Feature | [71163543 组织树中的团队呈现](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163543) | 组织架构以树形结构呈现 |
| 团队 | Story | [71163546 组织架构树中的团队节点与归属呈现](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163546) | 组织架构以树形结构呈现 |
| 用户-团队关系 | Epic | [71163555 用户—团队关系业务表模块](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163555) | 组织架构以树形结构呈现（用户-团队关系 段） |
| 用户-团队关系 | Feature | [71163566 关系键、双向查询与组织树成员归属](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163566) | 组织架构以树形结构呈现 |
| 用户-团队关系 | Story | [71163568 关系键唯一、双向查询与组织树成员呈现](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163568) | 组织架构以树形结构呈现 |
