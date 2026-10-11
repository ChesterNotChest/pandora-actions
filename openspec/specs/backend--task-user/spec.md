# backend--task-user Specification

## Purpose

定义任务—用户关系这一张关联表的记录粒度、两端标识与多对多语义，供任务指定关联人和权限判定引用。本模块提供关联事实及受审核状态约束的关联写入合同，任务自身的字段与状态由 `backend--task` 承载。

## Requirements

### Requirement: 任务用户关系记录两端标识
系统 SHALL 独立持久化任务—用户关系，每条关系 SHALL 记录「任务 id、关联人 id」，分别指向任务与用户。关联人 SHALL NOT 与任务的创建者字段混为一谈。

#### Scenario: 两端可识别
- **WHEN** 读取一条任务—用户关系
- **THEN** 能确定其任务和关联用户，任务的创建者仍由任务记录表达

### Requirement: 任务与用户的关联为多对多
任务与用户之间的关联 SHALL 独立持久化，以支持一项任务对应多名用户、一名用户对应多项任务。

#### Scenario: 关联独立存储
- **WHEN** 为一项任务指定多名关联人
- **THEN** 每条「任务—用户」关联被记录，且不重复

#### Scenario: 一个任务多名关联人
- **WHEN** 为同一任务指定多名关联人
- **THEN** 系统接受该关联，且每名关联人都能在其任务列表中看到该任务

### Requirement: 任务用户关系键与查询
任务用户关系 SHALL 以「任务 id、关联人 id」作为逻辑唯一键；同一对标识 SHALL NOT 产生重复关系。写入时两端 SHALL 分别对应已存在的任务与用户记录，缺少任一端 SHALL 拒绝写入。按任一端查询 SHALL 得到该端的完整关系集合，供调用模块引用。

#### Scenario: 重复关联
- **WHEN** 同一对任务 id和关联人 id被重复提交
- **THEN** 存储中仍只有一条对应关系

#### Scenario: 关联端不存在
- **WHEN** 写入关系时任一端的记录不存在
- **THEN** 返回可定位的失败信息，不新增关系或改变已有关系

#### Scenario: 双向查询一致
- **WHEN** 分别按任务 id和关联人 id查询同一条关系
- **THEN** 两个查询结果均包含该关系，不根据查询方向改变归属事实

### Requirement: 关联上级与跨部门用户不受组织同级限制
任务关联 SHALL 允许指定上级或跨部门的用户，SHALL NOT 因职位高于创建者或没有共同部门而拒绝关系。此能力 SHALL NOT 免除任务增改权限和上级审核；关联人 SHALL NOT 自动成为审核人。

#### Scenario: 员工关联跨部门上级
- **WHEN** 员工创建任务并指定存在的跨部门上级用户为关联人
- **THEN** 接受该关联，任务按审核合同保持待审核，不因该关联自动通过

### Requirement: 关系写入不能绕过任务审核
新增或修改任务关联 SHALL 先核验操作者对所属任务的增改权限，并与对应任务变更一起保证成功或失败的一致性。写入关联 SHALL NOT 自行改变任务状态，SHALL NOT 授予关联人超出权限矩阵的编辑或审核能力。

#### Scenario: 无权限修改关联
- **WHEN** 操作者没有所属任务的增改权限而提交关联变更
- **THEN** 拒绝变更，任务和已有关系均保持不变

#### Scenario: 关联写入失败
- **WHEN** 创建任务并指定关联人，但关联端不存在或写入失败
- **THEN** 该次任务及关系创建整体失败，不留下只创建任务或部分关系的结果

### Requirement: 本人关联任务查询最多返回十条
任务用户模块 SHALL 支持按当前用户查询关联任务，按任务 id去重并核验任务查看权限，返回不超过十条真实任务及其审核状态。查询 SHALL NOT 将本人创建但未关联本人的任务当作本人关联任务。选择顺序沿用任务查询合同；顺序未定时 SHALL NOT 擅自新增一种排序口径。

#### Scenario: 有效关联少于十条
- **WHEN** 本人有四项可查看的关联任务，其中一项有重复输入
- **THEN** 返回四项去重后的任务，不伪造或重复补足十项

#### Scenario: 待审核任务不被伪装进行中
- **WHEN** 关联任务仍在待审核且用户有查看权限
- **THEN** 查询如实返回待审核状态，关联展示不代表任务已获执行许可

#### Scenario: 已驳回任务不被伪装已关闭
- **WHEN** 关联任务已被上级驳回且用户有查看权限
- **THEN** 查询如实返回已驳回状态，不将其显示为已关闭或已完成

## 边界与依赖

本表提供 `backend--role-permission` 的 `hie`、`slf` 关联事实，不在关系记录中添加审批人或审批状态。任务状态及审核业务合同由 `backend--task` 承载，审核资格引用职位层级；关系写入同时核验任务增改权限。关联修改后的再次审核及人员变动期间的审核有效性见 QUESTIONS.md Q-62。物理主外键和索引由后续实现按逻辑唯一键落实。

## CodeArts 关联

项目：爱与正义的火箭队（63a38a7675b34b5a8dfec42659837fe6）

| 模块 | 层级 | CodeArts 链接 | 本 SPEC 覆盖范围 |
|---|---|---|---|
| 任务-用户关系 | Epic | [71163525 任务—用户关系业务表模块](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163525) | 任务用户关系记录两端标识、任务与用户的关联为多对多、任务用户关系键与查询、关联上级与跨部门用户不受组织同级限制、关系写入不能绕过任务审核、本人关联任务查询最多返回十条 |
| 任务-用户关系 | Feature | [71163528 关联记录与唯一键](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163528) | 任务用户关系记录两端标识、任务与用户的关联为多对多、任务用户关系键与查询 |
| 任务-用户关系 | Story | [71163531 关联记录两端标识与多对多持久化](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163531) | 任务用户关系记录两端标识、任务与用户的关联为多对多 |
| 任务-用户关系 | Story | [71163534 两端唯一键、去重与双向查询](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163534) | 任务用户关系键与查询 |
| 任务-用户关系 | Feature | [71163538 关联写入的组织范围与审核边界](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163538) | 关联上级与跨部门用户不受组织同级限制、关系写入不能绕过任务审核 |
| 任务-用户关系 | Story | [71163542 可关联上级与跨部门用户且不免除审核](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163542) | 关联上级与跨部门用户不受组织同级限制 |
| 任务-用户关系 | Story | [71163545 关系写入核验权限并与任务变更同事务](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163545) | 关系写入不能绕过任务审核 |
| 任务-用户关系 | Feature | [71163547 本人关联任务查询与主页呈现](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163547) | 本人关联任务查询最多返回十条 |
| 任务-用户关系 | Story | [71163548 本人关联任务去重查询与主页前十条](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163548) | 本人关联任务查询最多返回十条 |
| 任务-用户关系 | Feature | [71163550 任务面与详情页的关联人呈现](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163550) | 任务用户关系记录两端标识、任务与用户的关联为多对多 |
| 任务-用户关系 | Story | [71163551 任务面保留两类关联任务与关联人事实](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163551) | 任务与用户的关联为多对多 |
| 任务-用户关系 | Story | [71163552 任务详情页可见关联人](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163552) | 任务用户关系记录两端标识 |
