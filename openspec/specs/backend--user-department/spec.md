# backend--user-department Specification

## Purpose

定义用户—部门关系的两端标识与多对多归属。本表记录用户自身部门关系，团队所属部门由团队实体显式关联。部门老总仅能在本人负责部门范围内维护成员关系，范围内查看与增改由部门权限矩阵决定；部门成员受职位上限约束，不因组织归属改变职位或矩阵。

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

### Requirement: 部门成员受职位上限约束
部门成员 SHALL NOT 为管理员或创始人；该上限引用 `backend--role-permission` 的「组织归属不得包含高于组织层级的人员」。只设上限，不要求部门成员恰为部门老总；加入部门 SHALL NOT 改变其职位或权限矩阵。新增关系时 SHALL 校验目标职位；移除关系保持本规格既有语义，不因本规则改变。用于选择部门成员的候选集合 SHALL 按同一上限过滤；候选过滤不构成授权。

#### Scenario: 管理员或创始人不能加入部门
- **WHEN** 有部门成员维护资格的操作者把管理员或创始人加入部门
- **THEN** 返回 `VALIDATION_FAILED`（HTTP 400）并指明 `userId`，不写入关系，已有关系不变

#### Scenario: 管理员全局不是豁免
- **WHEN** 管理员把管理员或创始人加入任意部门
- **THEN** 同样返回 `VALIDATION_FAILED`，不因管理员全局能力而放行

#### Scenario: 目标不存在仍为 404
- **WHEN** 新增关系时指定的用户不存在，无论其预期职位为何
- **THEN** 仍返回 `NOT_FOUND`（HTTP 404），不因职位上限校验改为 400

### Requirement: 用户部门关系按部门增改权限与本人负责部门范围维护
新增或移除用户—部门关系 SHALL 按 `backend--role-permission` 中目标部门的 `dept` 增改准则判定，并同时受本人负责部门范围限制：管理员与创始人 SHALL 能维护任意部门的成员关系，但目标职位仍须满足本规格的职位上限，管理员或创始人的全局能力 SHALL NOT 豁免该上限；部门老总 SHALL 只能维护本人负责部门的成员关系（包括普通成员），范围内是否放行由 `dept` 增改准则决定；团队长与员工 SHALL 被拒绝。关系维护 SHALL NOT 使用一般用户资料编辑权限，也 SHALL NOT 因操作者与目标用户同级、上下级或同团队而扩大范围。新增关系时目标用户 SHALL NOT 为管理员或创始人；移除关系保持本规格既有语义，不因本规则改变。关系读取 SHALL 仍按 `dept` 查看准则判定，组织范围 SHALL NOT 改变可见范围。

移除关系 SHALL 以「用户 id、部门 id」逻辑唯一键定位；关系不存在时 SHALL 保持成功且不改变其它归属，重复移除 SHALL NOT 产生错误或删除其它关系。

#### Scenario: 管理员或创始人维护任意部门成员
- **WHEN** 管理员或创始人为任意已存在部门新增或移除一名职位不高于部门层级的用户归属
- **THEN** 按部门增改的完全放行准则允许操作

#### Scenario: 管理员指定高位成员被拒绝
- **WHEN** 管理员或创始人为任意部门新增管理员或创始人为成员
- **THEN** 返回 `VALIDATION_FAILED`（HTTP 400）并指明 `userId`，不写入关系

#### Scenario: 部门老总维护本人负责部门
- **WHEN** 部门老总分别请求维护本人负责部门和非本人负责部门的成员关系
- **THEN** 本人负责部门内、目标职位不高于部门层级的成员关系按 `dept` 增改准则放行；其他部门返回 `FORBIDDEN` 且保持不变

#### Scenario: 团队长和员工不能维护部门成员
- **WHEN** 团队长或员工请求新增或移除用户—部门关系
- **THEN** 按部门增改的拦截准则返回 `FORBIDDEN`，不因与目标用户的关系而放行

#### Scenario: 重复移除保持幂等
- **WHEN** 重复移除同一条用户—部门关系
- **THEN** 返回成功，目标关系保持不存在，其它部门归属不受影响

### Requirement: 部门关系维护不得破坏团队归属一致性
用户作为团队负责人或成员期间，其用户—部门关系 SHALL 包含团队所属部门。移除部门关系若破坏该约束 SHALL 返回 `VALIDATION_FAILED`，保持原关系不变；完全放行的权限准则 SHALL NOT 绕过该业务约束。

#### Scenario: 移除团队负责人或成员的必要部门归属
- **WHEN** 用户仍负责或加入该部门下团队，操作者请求移除其对应部门关系
- **THEN** 拒绝移除，已有部门关系和团队关系保持不变

### Requirement: 用户部门关系业务异常按统一错误族映射
本表 SHALL 把可预期的失败映射到 `standard--backend-server-foundation` 的稳定错误码。同一对「用户 id、部门 id」的重复提交 SHALL 保持本规格的幂等成功语义，SHALL NOT 被改成 `STATE_CONFLICT`；本表未定义状态机，不产生其它状态冲突。

#### Scenario: 用户部门关系失败按操作条件映射
- **WHEN** 关系写入出现下表所列失败
- **THEN** 返回对应稳定 code 和 HTTP 状态，并保持所列数据效果

| code | HTTP | 触发条件 | 结果约束 |
|---|---|---|---|
| `VALIDATION_FAILED` | 400 | 缺少用户 id 或部门 id、标识格式非法、指定用户职位为管理员或创始人，或移除关系将破坏团队负责人或成员的部门一致性 | 指明失败字段（职位超上限为 `userId`），不写入关系 |
| `NOT_FOUND` | 404 | 写入时任一端（用户或部门）记录不存在 | 拒绝写入，不新增关系、不改变已有关系，不暴露内部细节 |
| `FORBIDDEN` | 403 | 调用方不满足目标部门的 `dept` 增改准则，或部门老总越出本人负责部门 | 拒绝且关系不变，不通过用户资料编辑权限绕过；目标职位超上限不归入本行 |
| `INTERNAL_ERROR` | 500 | 写入或事务提交失败 | 不返回堆栈或异常类名；关系集合保持原值 |

#### Scenario: 重复关联保持成功幂等
- **WHEN** 同一对用户 id 与部门 id 被重复提交
- **THEN** 返回成功且存储中仍只有一条关系，不返回 `STATE_CONFLICT`

#### Scenario: 关联端不存在
- **WHEN** 写入关系时用户端或部门端任一记录不存在
- **THEN** 返回 `NOT_FOUND`，不新增关系，也不改变已有关系

#### Scenario: 高位成员按校验失败处理
- **WHEN** 有部门增改权限的操作者新增管理员或创始人为部门成员
- **THEN** 返回 `VALIDATION_FAILED`（HTTP 400）并指明 `userId`，不返回 `FORBIDDEN`，不写入关系

#### Scenario: 失败不改已有关系
- **WHEN** 关系写入在提交阶段失败
- **THEN** 返回 `INTERNAL_ERROR` 且不含堆栈，既有关系集合保持原值

### Requirement: 用户—部门关系接口面

用户—部门关系模块 SHALL 以 `/api/user-departments` 为前缀暴露接口，全部接口 SHALL 返回统一结构的响应体，SHALL NOT 直接返回持久化实体。接口集合为：

| 方法 | 路径 | 用途 |
|---|---|---|
| `GET` | `/api/user-departments?userId={userId}` | 按用户端读取其部门归属集合 |
| `GET` | `/api/user-departments?deptId={deptId}` | 按部门端读取其成员归属集合 |
| `POST` | `/api/user-departments` | 新增一条用户—部门归属关系 |
| `DELETE` | `/api/user-departments?userId={userId}&deptId={deptId}` | 移除一条用户—部门归属关系 |

查询 SHALL 按任一端给出该端的完整关系集合，两个方向对同一条关系 SHALL 给出一致结果。

#### Scenario: 按用户端查询
- **WHEN** 请求 `GET /api/user-departments?userId={userId}`
- **THEN** 返回该用户的全部部门归属，条目含用户标识与部门标识

#### Scenario: 按部门端查询
- **WHEN** 请求 `GET /api/user-departments?deptId={deptId}`
- **THEN** 返回该部门的全部成员归属，与按用户端查询同一条关系时结果一致

#### Scenario: 查询端点必须给出恰好一端
- **WHEN** 请求既未给出用户标识也未给出部门标识
- **THEN** 返回 `VALIDATION_FAILED` 并指明缺失字段，不返回全量关系

### Requirement: 关系维护在接口层的幂等语义

新增与移除关系 SHALL 保持本规格既有的幂等成功语义：同一对「用户标识、部门标识」被重复新增 SHALL 返回成功且存储中仍只有一条关系，SHALL NOT 返回 `STATE_CONFLICT`；重复移除同一条关系 SHALL 返回成功且目标关系保持不存在，其它部门归属不受影响。

#### Scenario: 重复新增
- **WHEN** 同一对用户标识与部门标识被连续提交两次新增
- **THEN** 两次都返回成功，存储中仍只有一条关系

#### Scenario: 重复移除
- **WHEN** 同一对用户标识与部门标识被连续提交两次移除
- **THEN** 两次都返回成功，目标关系保持不存在，其它关系不受影响

#### Scenario: 移除不存在的关系
- **WHEN** 请求移除一对本就不存在的关系
- **THEN** 返回成功，不新增也不改变任何关系

### Requirement: 关系写入失败与一致性冲突在接口层的表达

关系写入 SHALL 按本规格既有的业务异常映射返回：缺少任一端标识或标识格式非法、指定用户职位为管理员或创始人 SHALL 返回 `VALIDATION_FAILED`；写入时任一端记录不存在 SHALL 返回 `NOT_FOUND`；不满足目标部门的增改准则或部门老总越出本人负责部门 SHALL 返回 `FORBIDDEN`。移除关系将破坏团队负责人或成员的部门一致性时 SHALL 返回 `VALIDATION_FAILED`，并在字段级说明中指向被破坏的归属，SHALL NOT 以先移除再报错的方式留下已改变的关系。

#### Scenario: 关联端不存在
- **WHEN** 新增关系时用户端或部门端任一记录不存在
- **THEN** 返回 `NOT_FOUND`，不新增关系也不改变已有关系

#### Scenario: 缺少标识
- **WHEN** 新增关系未给出用户标识或部门标识
- **THEN** 返回 `VALIDATION_FAILED` 并指明缺失字段，不写入关系

#### Scenario: 移除破坏团队一致性
- **WHEN** 用户仍负责或加入该部门下属团队，操作者请求移除其对应部门关系
- **THEN** 返回 `VALIDATION_FAILED`，已有部门关系与团队关系均保持不变

#### Scenario: 越权维护被拒绝
- **WHEN** 团队长或员工请求新增或移除用户—部门关系
- **THEN** 返回 `FORBIDDEN`，关系不变，不因与目标用户的关系而放行

### Requirement: 关系校验通过所属模块取得外部事实
接口 SHALL 在 OpenAPI 中声明 Authorization 请求头，用户引用 SHALL 使用共享用户事实的 64 位整数标识。

用户—部门关系模块 SHALL 通过共享认证取得操作者，通过用户模块取得有效用户事实，通过团队成员模块取得成员归属事实，SHALL NOT 自行实现用户或用户—团队关系存储。外部依赖不可用时 SHALL 明确报错，SHALL NOT 将不可用解释为不存在成员关系。

#### Scenario: 团队成员事实未接入
- **WHEN** 移除部门关系需要查询团队成员归属，而该外部服务未接入
- **THEN** 系统报告依赖不可用，不据此删除关系


## 边界与依赖

本表继续表达用户自身多对多部门归属，团队所属部门引用 backend--team 的显式关联。部门老总仅以本人负责部门事实核验范围，范围内查看与增改由 `dept` 权限矩阵决定；部门成员不得为管理员或创始人，引用 `backend--role-permission` 的「组织归属不得包含高于组织层级的人员」。关系维护不使用一般用户资料编辑权限，不改变任务或审核权限。任命负责人、加入团队及移除部门关系均须保持团队与用户部门归属一致；不以自动新增、删除或转移部门关系替代校验。移除关系保持本规格既有语义，不因职位上限改变。

## CodeArts 关联

本次组织层级、维护范围、管理端准入或对齐流程调整尚未同步到 CodeArts；以下保留既有追踪链接，不代表远端条目已更新。

接口级要求尚未录入 CodeArts：用户—部门关系接口面、关系维护在接口层的幂等语义、关系写入失败与一致性冲突在接口层的表达；以下仅列出已存在的关联，未覆盖部分以本段为准。

项目：爱与正义的火箭队（63a38a7675b34b5a8dfec42659837fe6）

| 模块 | 层级 | CodeArts 链接 | 本 SPEC 覆盖范围 |
|---|---|---|---|
| 用户-部门关系 | Epic | [71163556 部门成员关系管理](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163556) | 用户部门关系独立持久化、用户与部门的归属为多对多、用户部门关系键与查询、用户部门关系按部门增改权限与本人负责部门范围维护（用户-部门关系 段） |
| 用户-部门关系 | Feature | [71163559 多对多归属关系的建立与约束](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163559) | 用户部门关系独立持久化、用户与部门的归属为多对多、用户部门关系键与查询、用户部门关系按部门增改权限与本人负责部门范围维护 |
| 用户-部门关系 | Story | [71163560 按部门权限维护用户部门关系](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163560) | 用户部门关系独立持久化、用户与部门的归属为多对多、用户部门关系键与查询、用户部门关系按部门增改权限与本人负责部门范围维护 |
| 用户-部门关系 | Story | [71163562 归属写入的两端存在性校验](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163562) | 用户部门关系键与查询 |
| 用户-部门关系 | Feature | [71163564 部门成员查询与组织架构展示](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163564) | 用户部门关系键与查询 |
| 用户-部门关系 | Story | [71163567 查询部门成员关系并展示组织架构](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163567) | 用户部门关系键与查询 |
| 公共能力 | Epic | [71163317 公共基础与工程规范](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163317) | 用户部门关系业务异常按统一错误族映射（公共能力 段） |
| 公共能力 | Feature | [71163320 服务端基础与公共数据约束](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163320) | 用户部门关系业务异常按统一错误族映射 |
| 公共能力 | Story | [71163326 统一响应体与集中异常处理](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163326) | 用户部门关系业务异常按统一错误族映射 |
