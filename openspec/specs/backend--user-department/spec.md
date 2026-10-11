# backend--user-department Specification

## Purpose

定义用户—部门关系这一张关联表的两端标识和多对多归属，以独立记录支持同一用户加入多个部门。此表提供部门成员事实；负责人自身的部门关系也取自本表，但 SHALL NOT 被当作团队的必需归属。部门实体的名称与负责人由部门表规格维护。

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

### Requirement: 用户部门关系业务异常按统一错误族映射
本表 SHALL 把可预期的失败映射到 `backend--server-foundation` 的稳定错误码。同一对「用户 id、部门 id」的重复提交 SHALL 保持本规格的幂等成功语义，SHALL NOT 被改成 `STATE_CONFLICT`；本表未定义状态机，不产生其它状态冲突。

#### Scenario: 用户部门关系失败按操作条件映射
- **WHEN** 关系写入出现下表所列失败
- **THEN** 返回对应稳定 code 和 HTTP 状态，并保持所列数据效果

| code | HTTP | 触发条件 | 结果约束 |
|---|---|---|---|
| `VALIDATION_FAILED` | 400 | 缺少用户 id 或部门 id、标识格式非法 | 指明失败字段，不写入关系 |
| `NOT_FOUND` | 404 | 写入时任一端（用户或部门）记录不存在 | 拒绝写入，不新增关系、不改变已有关系，不暴露内部细节 |
| `FORBIDDEN` | 403 | 调用方按既定权限拒绝本次写入 | 拒绝且关系不变；写入权限范围见 `QUESTIONS.md` Q-71，本条不发明权限实体或判据 |
| `INTERNAL_ERROR` | 500 | 写入或事务提交失败 | 不返回堆栈或异常类名；关系集合保持原值 |

#### Scenario: 重复关联保持成功幂等
- **WHEN** 同一对用户 id 与部门 id 被重复提交
- **THEN** 返回成功且存储中仍只有一条关系，不返回 `STATE_CONFLICT`

#### Scenario: 关联端不存在
- **WHEN** 写入关系时用户端或部门端任一记录不存在
- **THEN** 返回 `NOT_FOUND`，不新增关系，也不改变已有关系

#### Scenario: 失败不改已有关系
- **WHEN** 关系写入在提交阶段失败
- **THEN** 返回 `INTERNAL_ERROR` 且不含堆栈，既有关系集合保持原值

## 边界与依赖

用户的部门归属由本表的多对多关系表达。本表与 `backend--user-team` 相互独立，加入部门 SHALL NOT 成为加入团队、任命团队负责人或创建团队的前提；团队不绑定部门，负责人自身的部门关系只是该负责人的事实，见 `backend--team`。关系移除方式、负责人多部门时的具体展示和未明确的写权限留待后续详细化，不由现有实现反推。

## CodeArts 关联

项目：爱与正义的火箭队（63a38a7675b34b5a8dfec42659837fe6）

| 模块 | 层级 | CodeArts 链接 | 本 SPEC 覆盖范围 |
|---|---|---|---|
| 用户-部门关系 | Epic | [71163556 用户—部门关系业务表模块](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163556) | 用户部门关系独立持久化、用户与部门的归属为多对多、用户部门关系键与查询（用户-部门关系 段） |
| 用户-部门关系 | Feature | [71163559 多对多归属关系的建立与约束](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163559) | 用户部门关系独立持久化、用户与部门的归属为多对多、用户部门关系键与查询 |
| 用户-部门关系 | Story | [71163560 建立并保留用户—部门归属关系](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163560) | 用户部门关系独立持久化、用户与部门的归属为多对多、用户部门关系键与查询 |
| 用户-部门关系 | Story | [71163562 归属写入的两端存在性校验](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163562) | 用户部门关系键与查询 |
| 用户-部门关系 | Feature | [71163564 归属事实的按端查询与组织树呈现](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163564) | 用户部门关系键与查询 |
| 用户-部门关系 | Story | [71163567 按端查询归属事实并呈现组织树成员分段](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163567) | 用户部门关系键与查询 |
| 公共能力 | Epic | [71163317 公共能力模块（非业务表）](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163317) | 用户部门关系业务异常按统一错误族映射（公共能力 段） |
| 公共能力 | Feature | [71163320 服务端基础与公共数据约束](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163320) | 用户部门关系业务异常按统一错误族映射 |
| 公共能力 | Story | [71163326 统一响应体与集中异常处理](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163326) | 用户部门关系业务异常按统一错误族映射 |
