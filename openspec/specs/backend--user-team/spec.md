# backend--user-team Specification

## Purpose

定义用户—团队关系这一张关联表的用户与团队标识、多对多成员归属，以及团队负责人将人员加入本团队的行为。团队的名称、负责人和部门推导由团队表规格负责，成员关系不会代替团队负责人的实体字段。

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
团队负责人 SHALL 能将人员加入本团队，访问判定 SHALL 引用 `backend--role-permission` 的团队增改配置并使用团队负责人事实。组织架构的建立与任命 SHALL 只在本级范围内进行，SHALL NOT 允许跨出本级。

#### Scenario: 团队负责人加入成员
- **WHEN** 团队负责人将一名人员加入其团队
- **THEN** 该人员归属该团队

#### Scenario: 加入成员限于本级
- **WHEN** 团队负责人以负责人身份尝试为其他负责人所负责的团队添加成员
- **THEN** 系统按本级范围约束拦截该操作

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

## 边界与依赖

本表成员操作引用 `backend--role-permission` 的权威团队列与本级范围约束。未指定的关系移除方式不补写。用户与团队实体的生命周期分别见 `backend--user`、`backend--team`。

## CodeArts 关联

项目：爱与正义的火箭队（63a38a7675b34b5a8dfec42659837fe6）

| 模块 | 层级 | CodeArts 链接 | 本 SPEC 覆盖范围 |
|---|---|---|---|
| 用户-团队关系 | Epic | [71163555 用户—团队关系业务表模块](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163555) | 用户团队关系独立持久化、用户与团队的归属为多对多、团队负责人将人员加入本团队、用户团队关系键与查询 |
| 用户-团队关系 | Feature | [71163557 团队成员归属记录与多对多](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163557) | 用户团队关系独立持久化、用户与团队的归属为多对多 |
| 用户-团队关系 | Story | [71163561 记录团队成员归属与多对多事实](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163561) | 用户团队关系独立持久化、用户与团队的归属为多对多 |
| 用户-团队关系 | Feature | [71163563 团队负责人加入本团队人员](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163563) | 团队负责人将人员加入本团队 |
| 用户-团队关系 | Story | [71163565 团队负责人加入成员并受本级范围约束](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163565) | 团队负责人将人员加入本团队 |
| 用户-团队关系 | Feature | [71163566 关系键、双向查询与组织树成员归属](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163566) | 用户团队关系键与查询 |
| 用户-团队关系 | Story | [71163568 关系键唯一、双向查询与组织树成员呈现](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163568) | 用户团队关系键与查询 |
