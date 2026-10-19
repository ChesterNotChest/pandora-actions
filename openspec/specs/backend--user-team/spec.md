# backend--user-team Specification

## Purpose

定义用户—团队关系的两端标识、多对多成员归属，以及部门老总、团队长在各自组织范围内按权限矩阵维护团队成员关系的行为。成员移除按「用户 id、团队 id」物理删除关系行；团队所属部门与负责人由团队表维护，成员关系不替代负责人字段。已登录在职用户按团队查看准则读取完整有效组织关系，查看不按维护范围裁剪且不授予写权限；维护仍由团队增改矩阵与组织范围交集决定。团队成员受职位上限约束，不因组织归属改变职位或矩阵。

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

### Requirement: 团队成员关系按组织范围与团队增改权限维护
团队长 SHALL 能为本人负责团队新增或移除成员关系，SHALL NOT 维护其他负责人所负责团队的成员。部门老总 SHALL 能维护本人负责部门内团队的成员关系（包括普通成员），SHALL NOT 维护其他部门的团队。管理员与创始人 SHALL 保留全局组织维护能力，但目标成员职位仍须满足本规格的职位上限，管理员或创始人的全局能力 SHALL NOT 豁免该上限；员工 SHALL 被拒绝。上述维护 SHALL 同时满足团队增改权限矩阵与组织范围；成员维护 SHALL NOT 授予用户资料、任务或审核的额外权限，也不因操作者是部门负责人或团队负责人而改变其职位或权限矩阵。

#### Scenario: 团队长维护本团队成员
- **WHEN** 团队长为本人负责团队新增或移除成员关系
- **THEN** 允许维护目标关系，其余团队归属不受影响

#### Scenario: 团队长不能维护其他团队
- **WHEN** 团队长维护其他负责人所负责团队的成员
- **THEN** 返回 FORBIDDEN，即使两个团队属于同一部门也不放行

#### Scenario: 部门老总维护本人负责部门团队成员
- **WHEN** 部门老总为本部门内团队新增或移除普通成员
- **THEN** 在团队增改准则放行时允许维护，其他部门团队不放行

#### Scenario: 部门老总越出本人负责部门
- **WHEN** 部门老总维护其他部门团队的成员
- **THEN** 返回 `FORBIDDEN`，关系不变

### Requirement: 团队成员受职位上限约束
团队成员 SHALL NOT 为管理员、创始人或部门老总；该上限引用 `backend--role-permission` 的「组织归属不得包含高于组织层级的人员」。只设上限，不要求成员恰为团队长；加入团队 SHALL NOT 改变其职位或权限矩阵。用于选择团队成员的候选集合 SHALL 按同一上限过滤；候选过滤不构成授权。团队负责人的职位上限见 `backend--team`。

#### Scenario: 高位用户不能加入团队
- **WHEN** 有团队成员维护资格的操作者把管理员、创始人或部门老总加入团队
- **THEN** 返回 `VALIDATION_FAILED`（HTTP 400）并指明 `userId`，不写入关系，已有关系不变

#### Scenario: 管理员全局不是豁免
- **WHEN** 管理员把管理员、创始人或部门老总加入任意团队
- **THEN** 同样返回 `VALIDATION_FAILED`，不因管理员全局能力而放行

#### Scenario: 目标不存在仍为 404
- **WHEN** 新增成员关系时指定的用户不存在，无论其预期职位为何
- **THEN** 仍返回 `NOT_FOUND`（HTTP 404），不因职位上限校验改为 400

### Requirement: 团队成员与部门归属保持一致
成员的用户—部门关系 SHALL 包含团队所属部门；新增或修改成员关系时 SHALL 校验该约束。不满足时 SHALL 返回 `VALIDATION_FAILED` 且保持原关系不变。用户仍可归属多个部门与多个团队，每项团队归属均须满足一致性约束。

#### Scenario: 用户不属于团队所在部门
- **WHEN** 为尚无团队所在部门归属的用户新增团队成员关系
- **THEN** 拒绝写入，不自动补建用户—部门关系

#### Scenario: 多部门成员加入团队
- **WHEN** 用户归属多个部门且其中包含团队所属部门
- **THEN** 满足部门一致性条件，仍须按成员维护权限校验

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

### Requirement: 已登录在职用户可读取完整有效组织架构
已登录且在职的用户 SHALL 能读取完整的有效组织架构展示信息。用户—团队关系读取 SHALL 沿 `team:view` 准则判定；当前权限矩阵对五职位均放行，因此全体已登录在职用户可读取完整有效关系。读取 SHALL NOT 因组织维护范围、负责人身份、成员维护资格或查询方向而裁剪；用户—部门关系读取沿 `dept:view`，其接口面与字段见 `backend--user-department`。读取结果仅用于组织展示，SHALL NOT 授予新增、移除、任命、维护或其它资源的写权限；维护仍 SHALL 同时满足团队增改权限矩阵与组织范围。

#### Scenario: 五种职位均可读
- **WHEN** 五种职位的已登录在职用户按团队或用户端读取成员关系
- **THEN** 按 `team:view` 放行，返回完整有效关系，不按维护范围裁剪

#### Scenario: 读取不授权写
- **WHEN** 无团队维护资格的员工读取完整组织架构后尝试新增或移除成员
- **THEN** 读取成功不改变维护资格，写请求仍按矩阵与组织范围返回 `FORBIDDEN`

#### Scenario: 未登录或离职不可读
- **WHEN** 未认证或已离职用户请求读取
- **THEN** 按共享认证边界拒绝，不返回组织架构

### Requirement: 移除成员关系按两端标识物理删除
移除一条有效成员关系 SHALL 在单次原子操作中按「用户 id、团队 id」物理删除对应关系行，并以删除影响行数判定该有效关系是否存在。删除前 SHALL 保持团队存在性与成员维护资格校验；无维护资格 SHALL 返回 `FORBIDDEN` 且不删除关系。目标有效关系不存在（含重复移除）时 SHALL 返回 `NOT_FOUND`，SHALL NOT 以幂等成功代替。删除 SHALL 只移除目标关系行，SHALL NOT 删除用户、团队或该用户与其它团队的关系，也 SHALL NOT 改变其它关系。

重复添加同一对标识 SHALL 继续保持幂等成功；成员被移除后重新添加 SHALL 新建一条关系，不复用已删除的关系行。历史 `disabled=true` 行 SHALL 仅作兼容数据处理：读取与移除均不视为有效关系，再次新增时可按既有兼容规则恢复；本变更 SHALL NOT 为新的移除写入 `disabled=true`。

#### Scenario: 移除有效关系
- **WHEN** 团队长移除本人负责团队中的一条有效成员关系
- **THEN** 该关系行被物理删除，用户、团队及该用户与其它团队的关系保留

#### Scenario: 重复移除
- **WHEN** 对同一对用户 id与团队 id 的已移除关系再次执行移除
- **THEN** 返回 `NOT_FOUND`，不幂等成功，也不影响任何其它关系

#### Scenario: 移除后重新添加
- **WHEN** 一条关系被移除后重新添加同一对用户 id与团队 id
- **THEN** 新增成功并新建关系行，不复用已删除的关系行

#### Scenario: 历史失效行
- **WHEN** 存储中残留一条 `disabled=true` 的历史关系行
- **THEN** 读取与移除均按不存在处理；再次新增时恢复为有效关系

### Requirement: 用户团队关系业务异常按统一错误族映射
本表 SHALL 把可预期的失败映射到 `standard--backend-server-foundation` 的稳定错误码；成员操作的权限不足 SHALL 被拒绝且不枚举无权团队。同一对「用户 id、团队 id」的重复新增 SHALL 保持本规格的幂等成功语义，SHALL NOT 被改成 `STATE_CONFLICT`；重复移除 SHALL 返回 `NOT_FOUND`。

#### Scenario: 用户团队关系失败按操作条件映射
- **WHEN** 关系写入或移除出现下表所列失败
- **THEN** 返回对应稳定 code 和 HTTP 状态，并保持所列数据效果

| code | HTTP | 触发条件 | 结果约束 |
|---|---|---|---|
| `VALIDATION_FAILED` | 400 | 缺少用户 id 或团队 id、标识格式非法、目标用户职位为管理员、创始人或部门老总，或成员缺少团队所在部门的用户—部门关系 | 指明失败字段（职位超上限为 `userId`），不写入关系 |
| `NOT_FOUND` | 404 | 写入时任一端（用户或团队）记录不存在；移除时目标有效关系不存在（含重复移除） | 拒绝写入或删除，不新增关系、不改变已有关系，不暴露内部细节 |
| `FORBIDDEN` | 403 | 部门老总维护非本人负责部门团队；团队长维护非本人负责团队；员工维护成员关系 | 拒绝且关系不变，不枚举无权团队；目标职位超上限不归入本行 |
| `INTERNAL_ERROR` | 500 | 写入或事务提交失败 | 不返回堆栈或异常类名；关系集合保持原值 |

#### Scenario: 重复关联保持成功幂等
- **WHEN** 同一对用户 id 与团队 id 被重复提交
- **THEN** 返回成功且存储中仍只有一条关系，不返回 `STATE_CONFLICT`

#### Scenario: 关联端不存在
- **WHEN** 写入关系时用户端或团队端任一记录不存在
- **THEN** 返回 `NOT_FOUND`，不新增关系，也不改变已有关系

#### Scenario: 高位成员按校验失败处理
- **WHEN** 有团队成员维护资格的操作者新增管理员、创始人或部门老总为成员
- **THEN** 返回 `VALIDATION_FAILED`（HTTP 400）并指明 `userId`，不返回 `FORBIDDEN`，不写入关系

#### Scenario: 负责人范围拦截
- **WHEN** 团队长向其他负责人所负责的团队添加成员
- **THEN** 按资源本身关联人（负责人）事实返回 `FORBIDDEN`，不因双方部门归属相同而放行

## 边界与依赖

维护资格同时引用 backend--role-permission 的团队增改准则与本规格的组织范围：部门老总限本人负责部门，团队长限本人负责团队；团队成员职位上限引用同规格的「组织归属不得包含高于组织层级的人员」。成员关系读取按本规格「已登录在职用户可读取完整有效组织架构」判定，组织范围不改变可见范围，读取不授予维护资格。用户—团队与用户—部门仍为独立多对多关系，但成员必须归属团队所在部门。成员关系维护不自动新增或移除用户—部门关系，也不改变任务或审核权限。移除成员关系只物理删除目标关系行，不删除用户或团队实体，其生命周期见 backend--user、backend--team；本规则不改变该物理删除语义。

## CodeArts 关联

本次组织层级、维护范围、读取资格、管理端准入或对齐流程调整尚未同步到 CodeArts；以下保留既有追踪链接，不代表远端条目已更新。

项目：爱与正义的火箭队（63a38a7675b34b5a8dfec42659837fe6）

| 模块 | 层级 | CodeArts 链接 | 本 SPEC 覆盖范围 |
|---|---|---|---|
| 用户-团队关系 | Epic | [71163555 团队成员关系管理](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163555) | 用户团队关系独立持久化、用户与团队的归属为多对多、团队成员关系按组织范围与团队增改权限维护、用户团队关系键与查询、移除成员关系按两端标识物理删除（用户-团队关系 段） |
| 用户-团队关系 | Feature | [71163557 团队成员归属记录与多对多](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163557) | 用户团队关系独立持久化、用户与团队的归属为多对多 |
| 用户-团队关系 | Story | [71163561 记录团队成员归属与多对多事实](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163561) | 用户团队关系独立持久化、用户与团队的归属为多对多 |
| 用户-团队关系 | Feature | [71163563 团队负责人加入本团队人员](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163563) | 团队成员关系按组织范围与团队增改权限维护 |
| 用户-团队关系 | Story | [71163565 团队负责人维护本团队成员](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163565) | 团队成员关系按组织范围与团队增改权限维护、移除成员关系按两端标识物理删除 |
| 用户-团队关系 | Feature | [71163566 团队成员关系查询与组织架构展示](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163566) | 用户团队关系键与查询 |
| 用户-团队关系 | Story | [71163568 双向查询团队成员关系并展示组织架构](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163568) | 用户团队关系键与查询 |
| 公共能力 | Epic | [71163317 公共基础与工程规范](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163317) | 用户团队关系业务异常按统一错误族映射（公共能力 段） |
| 公共能力 | Feature | [71163320 服务端基础与公共数据约束](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163320) | 用户团队关系业务异常按统一错误族映射 |
| 公共能力 | Story | [71163326 统一响应体与集中异常处理](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163326) | 用户团队关系业务异常按统一错误族映射 |
