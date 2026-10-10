# backend--team Specification

## Purpose

定义团队这一张实体表的标识、名称与负责人，以及由部门负责人在本部门范围内创建和任命的行为。团队没有部门字段，其部门归属经负责人和用户—部门关系推导；成员关系由独立用户—团队关系表维护。

## Requirements

### Requirement: 团队记录标识名称与负责人
系统 SHALL 持久化团队，每条团队记录 SHALL 包含团队 id、团队名与团队负责人 id。团队负责人 id SHALL 对应一名用户。

#### Scenario: 团队有负责人
- **WHEN** 一个团队被创建
- **THEN** 该团队记录中包含其标识、名称与负责人

#### Scenario: 负责人引用有效用户
- **WHEN** 创建或修改团队时指定的负责人用户不存在
- **THEN** 拒绝写入并报告该用户不存在，已有团队记录不被修改

### Requirement: 团队与部门之间没有硬关联
团队 SHALL NOT 持有指向部门的字段。一个团队归属哪个部门，SHALL 由**该团队负责人的所属部门**推导得出。


#### Scenario: 团队不持部门字段
- **WHEN** 检查团队的记录
- **THEN** 其中没有指向部门的字段

#### Scenario: 团队归属由负责人推导
- **WHEN** 需要知道一个团队属于哪个部门
- **THEN** 经 `backend--user-department` 读取该团队负责人所属的部门关系，不从团队本身读取部门 id

### Requirement: 部门负责人创建团队并任命负责人
部门负责人 SHALL 能在本部门内创建团队并任命团队负责人；团队查看与增改 SHALL 引用 `backend--role-permission` 中的 `team` 配置。

#### Scenario: 部门负责人创建团队
- **WHEN** 部门负责人在其部门内创建团队并任命团队负责人
- **THEN** 该团队存在

### Requirement: 组织架构的上下级越权
组织架构的建立与任命 SHALL 只在本级范围内进行，SHALL NOT 允许跨出本级。

#### Scenario: 不得操作其它部门
- **WHEN** 一名部门负责人尝试在其所属部门之外创建团队
- **THEN** 系统拦截该操作

### Requirement: 团队模块提供组织关系推导事实
团队模块 SHALL 以团队负责人及其用户—部门关系提供团队部门归属；组织层级 SHALL 依据人员、部门、团队及归属关系推导，SHALL NOT 依据部门对团队的硬包含关系。用户—团队模块负责成员关系，团队模块 SHALL NOT 用负责人字段替代成员关系。

#### Scenario: 团队归属由负责人决定
- **WHEN** 判定一个团队归属于哪个部门
- **THEN** 依据该团队负责人的所属部门，而不是团队自身持有的部门字段

#### Scenario: 负责人多部门归属保持原事实
- **WHEN** 团队负责人关联多个部门
- **THEN** 将这些部门关系提供给调用方，不自行写入或挑选团队部门字段

## 边界与依赖

团队成员见 `backend--user-team`，负责人部门关系见 `backend--user-department`，树形呈现仍见 `frontend--admin-organization`。团队权限使用 `backend--role-permission` 的权威团队列。Q-47 的任命前提继续未决，不把实现中「先加入部门」的要求写成正式约束。本表遵循 `backend--data-model-common` 的全局实体逻辑删除要求。

## CodeArts 关联

项目：爱与正义的火箭队（63a38a7675b34b5a8dfec42659837fe6）

| 模块 | 层级 | CodeArts 链接 | 本 SPEC 覆盖范围 |
|---|---|---|---|
| 团队 | Epic | [71163524 团队业务表模块](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163524) | 团队记录标识名称与负责人、团队与部门之间没有硬关联、部门负责人创建团队并任命负责人、组织架构的上下级越权、团队模块提供组织关系推导事实 |
| 团队 | Feature | [71163527 团队实体与归属事实](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163527) | 团队记录标识名称与负责人、团队与部门之间没有硬关联、团队模块提供组织关系推导事实 |
| 团队 | Story | [71163530 团队记录的标识、名称与负责人](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163530) | 团队记录标识名称与负责人 |
| 团队 | Story | [71163533 团队不持部门字段且归属经负责人推导](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163533) | 团队与部门之间没有硬关联 |
| 团队 | Story | [71163536 对外提供负责人与部门归属推导事实](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163536) | 团队模块提供组织关系推导事实 |
| 团队 | Feature | [71163537 本级创建与任命](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163537) | 部门负责人创建团队并任命负责人、组织架构的上下级越权 |
| 团队 | Story | [71163540 部门负责人本级创建团队并任命负责人](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163540) | 部门负责人创建团队并任命负责人、组织架构的上下级越权 |
