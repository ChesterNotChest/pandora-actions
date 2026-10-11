# backend--user-department Specification

## Purpose

定义用户—部门关系这一张关联表的两端标识和多对多归属，以独立记录支持同一用户加入多个部门。此表提供部门成员事实以及团队负责人的部门归属事实，部门实体的名称与负责人由部门表规格维护。

## Requirements

### Requirement: 用户部门关系独立持久化
系统 SHALL 独立持久化用户—部门关系，每条关系 SHALL 记录用户 id 与部门 id，分别对应用户和部门。

#### Scenario: 归属的两端
- **WHEN** 为一名用户记录部门归属
- **THEN** 用户—部门关系记录该用户和该部门的标识

### Requirement: 用户与部门的归属为多对多
用户与部门的归属 SHALL 为多对多，一名用户 SHALL 能归属多个部门，一个部门 SHALL 能包含多名用户。

#### Scenario: 用户归属多个部门
- **WHEN** 同一用户被设置为多个部门的成员
- **THEN** 各项部门归属由独立关系记录表达

#### Scenario: 部门包含多名用户
- **WHEN** 多名用户被设置为同一部门的成员
- **THEN** 该部门可以关联这些用户，已有成员关系不被覆盖

### Requirement: 用户部门关系键与查询
用户部门关系 SHALL 以「用户 id、部门 id」作为逻辑唯一键；同一对标识 SHALL NOT 产生重复关系。写入时两端 SHALL 分别对应已存在的用户与部门记录，缺少任一端 SHALL 拒绝写入。按任一端查询 SHALL 得到该端的完整关系集合，供调用模块引用。

#### Scenario: 重复关联
- **WHEN** 同一对用户 id和部门 id被重复提交
- **THEN** 存储中仍只有一条对应关系

#### Scenario: 关联端不存在
- **WHEN** 写入关系时任一端的记录不存在
- **THEN** 返回可定位的失败信息，不新增关系或改变已有关系

#### Scenario: 双向查询一致
- **WHEN** 分别按用户 id和部门 id查询同一条关系
- **THEN** 两个查询结果均包含该关系，不根据查询方向改变归属事实

## 边界与依赖

10 月 9 日材料字段清单中的用户「所在部门 id」按 Q-20 的多对多答复解释为本表，不恢复单值字段。团队归属依据负责人在本表中的部门关系推导，见 `backend--team`。Q-47 的任命前必须入部门仍未决；关系移除方式、负责人多部门时的具体展示和未明确的写权限留待后续详细化，不由现有实现反推。

## CodeArts 关联

项目：爱与正义的火箭队（63a38a7675b34b5a8dfec42659837fe6）

| 模块 | 层级 | CodeArts 链接 | 本 SPEC 覆盖范围 |
|---|---|---|---|
| 用户-部门关系 | Epic | [71163556 用户—部门关系业务表模块](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163556) | 用户部门关系独立持久化、用户与部门的归属为多对多、用户部门关系键与查询 |
| 用户-部门关系 | Feature | [71163559 多对多归属关系的建立与约束](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163559) | 用户部门关系独立持久化、用户与部门的归属为多对多、用户部门关系键与查询 |
| 用户-部门关系 | Story | [71163560 建立并保留用户—部门归属关系](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163560) | 用户部门关系独立持久化、用户与部门的归属为多对多、用户部门关系键与查询 |
| 用户-部门关系 | Story | [71163562 归属写入的两端存在性校验](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163562) | 用户部门关系键与查询 |
| 用户-部门关系 | Feature | [71163564 归属事实的按端查询与组织树呈现](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163564) | 用户部门关系键与查询 |
| 用户-部门关系 | Story | [71163567 按端查询归属事实并呈现组织树成员分段](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163567) | 用户部门关系键与查询 |
