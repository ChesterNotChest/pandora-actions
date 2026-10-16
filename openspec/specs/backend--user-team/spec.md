# backend--user-team Specification

## Purpose

定义用户—团队关系这一张关联表的用户与团队标识、多对多成员归属，以及团队负责人将人员加入本团队的行为。团队的名称与负责人由团队表规格负责，部门与团队是两个独立的组织维度，成员关系不会代替团队负责人的实体字段，也不以部门归属为前提。

## Requirements

### Requirement: 用户团队关系独立持久化
系统 SHALL 独立持久化用户—团队关系，每条关系 SHALL 记录用户 id 与团队 id，分别对应用户和团队。

#### Scenario: 成员归属的两端
- **WHEN** 为一名用户记录团队归属
- **THEN** 用户—团队关系记录该用户和该团队的标识

### Requirement: 用户与团队的归属为多对多
用户与团队的归属 SHALL 为多对多，一名用户 SHALL 能归属多个团队，一个团队 SHALL 能包含多名用户。

#### Scenario: 用户归属多个团队
- **WHEN** 同一用户被设置为多个团队的成员
- **THEN** 各项团队归属由独立关系记录表达

#### Scenario: 团队包含多名用户
- **WHEN** 多名用户被设置为同一团队的成员
- **THEN** 该团队可以关联这些用户，已有成员关系不被覆盖

### Requirement: 团队负责人将人员加入本团队
团队负责人 SHALL 能将人员加入本团队，访问判定 SHALL 引用 `backend--role-permission` 的团队增改配置并使用团队负责人事实。成员操作 SHALL NOT 以部门归属、部门成员关系或「本级」范围作为前提：用户—部门关系与用户—团队关系相互独立、均为多对多，加入团队不要求先属于某个部门。

#### Scenario: 团队负责人加入成员
- **WHEN** 团队负责人将一名人员加入其团队
- **THEN** 该人员归属该团队，不要求该人员与该负责人同属一个部门

#### Scenario: 其他团队按负责人事实拦截
- **WHEN** 团队负责人以负责人身份尝试为其他负责人所负责的团队添加成员
- **THEN** 按团队增改配置的资源本身关联人（负责人）事实拦截该操作，判据不是部门归属范围

### Requirement: 用户团队关系键与查询
用户团队关系 SHALL 以「用户 id、团队 id」作为逻辑唯一键；同一对标识 SHALL NOT 产生重复关系。写入时两端 SHALL 分别对应已存在的用户与团队记录，缺少任一端 SHALL 拒绝写入。按任一端查询 SHALL 得到该端的完整关系集合，供调用模块引用。

#### Scenario: 重复关联
- **WHEN** 同一对用户 id和团队 id被重复提交
- **THEN** 存储中仍只有一条对应关系

#### Scenario: 关联端不存在
- **WHEN** 写入关系时任一端的记录不存在
- **THEN** 返回可定位的失败信息，不新增关系或改变已有关系

#### Scenario: 双向查询一致
- **WHEN** 分别按用户 id和团队 id查询同一条关系
- **THEN** 两个查询结果均包含该关系，不根据查询方向改变归属事实

### Requirement: 用户团队关系业务异常按统一错误族映射
本表 SHALL 把可预期的失败映射到 `standard--backend-server-foundation` 的稳定错误码；成员操作的权限不足 SHALL 被拒绝且不枚举无权团队。同一对「用户 id、团队 id」的重复提交 SHALL 保持本规格的幂等成功语义，SHALL NOT 被改成 `STATE_CONFLICT`；缺少部门归属 SHALL NOT 被映射为任何失败。

#### Scenario: 用户团队关系失败按操作条件映射
- **WHEN** 关系写入出现下表所列失败
- **THEN** 返回对应稳定 code 和 HTTP 状态，并保持所列数据效果

| code | HTTP | 触发条件 | 结果约束 |
|---|---|---|---|
| `VALIDATION_FAILED` | 400 | 缺少用户 id 或团队 id、标识格式非法 | 指明失败字段，不写入关系 |
| `NOT_FOUND` | 404 | 写入时任一端（用户或团队）记录不存在 | 拒绝写入，不新增关系、不改变已有关系，不暴露内部细节 |
| `FORBIDDEN` | 403 | 团队长或员工为其他负责人所负责的团队添加成员，按 `team` 增改的资源本身关联人（负责人）事实或拦截准则被拒 | 判据是负责人事实，不引入部门归属或「本级」范围，文案不枚举无权团队 |
| `INTERNAL_ERROR` | 500 | 写入或事务提交失败 | 不返回堆栈或异常类名；关系集合保持原值 |

#### Scenario: 重复关联保持成功幂等
- **WHEN** 同一对用户 id 与团队 id 被重复提交
- **THEN** 返回成功且存储中仍只有一条关系，不返回 `STATE_CONFLICT`

#### Scenario: 关联端不存在
- **WHEN** 写入关系时用户端或团队端任一记录不存在
- **THEN** 返回 `NOT_FOUND`，不新增关系，也不改变已有关系

#### Scenario: 负责人事实拦截不引入部门范围
- **WHEN** 团队负责人为其他负责人所负责的团队添加成员
- **THEN** 按资源本身关联人（负责人）事实返回 `FORBIDDEN`，不因双方部门归属相同而放行

## 边界与依赖

本表成员操作引用 `backend--role-permission` 的权威团队列与负责人事实，不以部门归属或本级范围为前提。本轮已决：用户—部门关系与用户—团队关系相互独立、均为多对多，加入团队不设「先入本部门」前提。未指定的关系移除方式不补写。用户与团队实体的生命周期分别见 `backend--user`、`backend--team`。

## CodeArts 关联

项目：爱与正义的火箭队（63a38a7675b34b5a8dfec42659837fe6）

| 模块 | 层级 | CodeArts 链接 | 本 SPEC 覆盖范围 |
|---|---|---|---|
| 用户-团队关系 | Epic | [71163555 用户—团队关系业务表模块](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163555) | 用户团队关系独立持久化、用户与团队的归属为多对多、团队负责人将人员加入本团队、用户团队关系键与查询（用户-团队关系 段） |
| 用户-团队关系 | Feature | [71163557 团队成员归属记录与多对多](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163557) | 用户团队关系独立持久化、用户与团队的归属为多对多 |
| 用户-团队关系 | Story | [71163561 记录团队成员归属与多对多事实](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163561) | 用户团队关系独立持久化、用户与团队的归属为多对多 |
| 用户-团队关系 | Feature | [71163563 团队负责人加入本团队人员](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163563) | 团队负责人将人员加入本团队 |
| 用户-团队关系 | Story | [71163565 团队负责人加入成员并受本级范围约束](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163565) | 团队负责人将人员加入本团队 |
| 用户-团队关系 | Feature | [71163566 关系键、双向查询与组织树成员归属](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163566) | 用户团队关系键与查询 |
| 用户-团队关系 | Story | [71163568 关系键唯一、双向查询与组织树成员呈现](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163568) | 用户团队关系键与查询 |
| 公共能力 | Epic | [71163317 公共能力模块（非业务表）](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163317) | 用户团队关系业务异常按统一错误族映射（公共能力 段） |
| 公共能力 | Feature | [71163320 服务端基础与公共数据约束](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163320) | 用户团队关系业务异常按统一错误族映射 |
| 公共能力 | Story | [71163326 统一响应体与集中异常处理](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163326) | 用户团队关系业务异常按统一错误族映射 |
