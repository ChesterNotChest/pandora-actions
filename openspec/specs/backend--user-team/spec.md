# backend--user-team Specification

## Purpose

定义用户表 `team_id` 的单值团队归属，以及团队分配、移动和移除命令。团队所属部门与负责人由团队表维护，人员归属不替代负责人槽；命令同步部门归属、释放旧负责人槽，并保持任命派生职位一致。组织关系查看不授予写权限，维护按当前组织范围与权限校验。旧用户—团队关系表及其运行时接口退役。

## Requirements

### Requirement: 单值团队归属为唯一权威
系统 应当（SHALL） 以 `app_user.team_id` 作为用户当前团队的唯一持久化权威；每名在职普通用户最多一个团队，团队非空时其 `department_id` 必须（MUST） 等于团队所属部门。目标 结构 不得（SHALL NOT） 存在 `user_team` 表、关系行、关系实体或第二套团队归属读写路径；团队成员、用户详情、组织树、权限锚点与任务团队锚点 必须（MUST） 全部从该字段派生。团队停用/删除时该字段清空；离职按用户生命周期保留字段但使其失效。

#### Scenario: 单值字段读取
- **WHEN** 读取任一用户详情或按团队读取当前成员
- **THEN** 团队归属只来自 `app_user.team_id`，最多一个团队，且团队所属部门等于用户部门；不返回关系行数组或第二套团队集合

#### Scenario: 旧关系表不存在
- **WHEN** 检查目标数据库 结构
- **THEN** 不存在 `user_team` 表、其唯一键、索引或关系行；任何查询该表的代码路径在启动检查或集成测试中失败

#### Scenario: 旧关系行不参与当前事实
- **WHEN** 迁移前存在多条 `user_team` 行
- **THEN** 这些行只进入迁移审计与裁决，不被运行时读取、合并或回退为当前归属；迁移完成后表被删除

### Requirement: 团队归属命令
系统 应当（SHALL） 只通过 `PUT/DELETE /api/users/{userId}/team` 写入或清空团队，请求体只接受 `teamId`。`PUT` 目标状态固定为团队普通栈：写 team、派生部门、释放全部负责人槽、角色员工；同团队但仍有负责人槽属真实降任。`DELETE` 只清 team、保留部门并按最终槽位派生角色。仅完整目标已成立时幂等。资料更新/创建不得直接写 team 字段。

#### Scenario: 分配团队到普通栈
- **WHEN** 有权操作者对合法在职普通用户提交 `PUT /api/users/{userId}/team` 与有效 `teamId`
- **THEN** 用户 `team_id` 写入该团队、`department_id` 派生为团队所属部门、全部负责人槽释放、角色为员工，返回更新后的单值归属

#### Scenario: 同团队普通成员幂等
- **WHEN** 用户已属于目标团队、部门等于团队部门、无任何负责人槽且角色为员工，操作者重复提交同一 `teamId`
- **THEN** 返回成功，不产生写库或修正副作用，不新增关系行

#### Scenario: 团队负责人同组织降任
- **WHEN** 用户是团队 T 负责人，操作者对其提交同一团队 T 的 `PUT /api/users/{userId}/team`
- **THEN** 这是真实降任：T 负责人槽释放、用户落 T 团队普通栈、部门为 T 的部门、角色为员工，触发组织事实修正与通知刷新

#### Scenario: 部门负责人拖入团队普通栈
- **WHEN** 用户是部门 D 负责人，操作者将其提交到 D 下团队 T 的 `PUT /api/users/{userId}/team`
- **THEN** D 负责人槽释放、用户 `department_id=D`、`team_id=T`、角色为员工；一条命令完成，不允许保留部门负责人槽

#### Scenario: 跨部门换团队派生部门
- **WHEN** 用户原属部门 D1、无团队，操作者将其分配到 D2 下团队 T2
- **THEN** 同一事务写入 `department_id=D2` 与 `team_id=T2`，旧部门归属被替换，不保留两个部门或两个团队

#### Scenario: 移除团队保留部门
- **WHEN** 有权操作者对有团队的用户提交 `DELETE /api/users/{userId}/team`
- **THEN** `team_id` 为空、部门保留；若用户是团队负责人则释放该槽并派生员工；重复清空完整目标状态仍成功且不重复修正

#### Scenario: 空团队时部门负责人不被误降
- **WHEN** 用户 团队为空但仍是部门负责人，操作者提交 `DELETE /api/users/{userId}/team`
- **THEN** 返回成功且为 无变化操作：部门负责人槽、部门和部门老总角色保持不变，不触发降任或通知修正

#### Scenario: 移除普通团队成员
- **WHEN** 用户是团队普通成员，操作者提交 `DELETE /api/users/{userId}/team`
- **THEN** 只清 `team_id`、保留部门、角色仍为员工；不释放部门负责人槽（该用户没有）

#### Scenario: 释放旧团队负责人槽
- **WHEN** 用户是团队 T1 负责人，被团队命令移动到团队 T2
- **THEN** T1 负责人槽释放，用户只保留 T2 与派生部门，角色为员工；普通团队命令不保留任何负责人槽

#### Scenario: 团队命令失败回滚
- **WHEN** 团队命令在释放负责人槽、写用户字段、任务顺延或通知刷新任一步失败
- **THEN** 团队、部门、负责人槽、角色、任务与通知全部回滚，用户保持命令前完整状态

#### Scenario: 根用户拒绝
- **WHEN** 操作者尝试对创始人或管理员提交团队归属命令
- **THEN** 返回 `VALIDATION_FAILED(userId)`，不写入团队、部门或角色；顶层用户只能只读展示

#### Scenario: 归档团队拒绝
- **WHEN** 目标 `teamId` 已停用/归档或不存在
- **THEN** 无条件授权者返回 `NOT_FOUND`，目标依赖授权者返回 `FORBIDDEN`，不写入归属

#### Scenario: 旧端点不可用
- **WHEN** 调用 `GET/POST/DELETE /api/teams/{teamId}/members` 或 `GET /api/users/{userId}/teams`
- **THEN** 返回 404，不读取、写入或回退到用户字段/旧关系表；OpenAPI 与生成客户端不存在这些 操作定义

#### Scenario: 旧载荷拒绝
- **WHEN** 团队命令请求携带 `departmentId`、`position`、`role`、`leaderId` 或未知字段，或资料更新携带 `teamId`
- **THEN** 整单返回 400 `VALIDATION_FAILED` 并定位字段，不采用已知字段、不静默忽略

#### Scenario: 无双写
- **WHEN** 授权操作者成功执行团队命令
- **THEN** 只写 `app_user.team_id`、必要的派生部门与负责人清理，不写任何关系表、不保留旧字段别名或双写补偿

### Requirement: 团队归属命令授权与错误
团队归属命令 应当（SHALL） 同时校验操作者对源团队/部门与目标团队/部门的范围：管理员、创始人可维护任意合法团队；目标团队负责人可维护本团队；目标部门老总可维护本部门团队；源团队负责人/源部门老总在其范围内可移出成员。团队长与员工 禁止（MUST NOT） 维护非本人负责团队。目标用户 必须（MUST） 存在且在职、非创始人/管理员；现任部门老总可经命令释放部门负责人槽后落团队普通栈，不要求预先卸任。目标团队 必须（MUST） 存在且未停用，所属部门 必须（MUST） 有效。字段校验先于目标读取，基准无权不泄露目标存在性；并发失败、不变量冲突或修正失败 应当（SHALL） 整体回滚。

#### Scenario: 团队长维护本团队
- **WHEN** 团队长对本团队合法成员或候选池普通用户提交团队归属命令
- **THEN** 在本团队范围内执行成功；写入后部门与团队一致，负责人槽不重复

#### Scenario: 团队长越界
- **WHEN** 团队长对其他负责人的团队提交团队归属命令
- **THEN** 返回 `FORBIDDEN`，不读取或改写目标归属，不因同部门放行

#### Scenario: 部门老总维护本部门团队
- **WHEN** 部门老总对本部门内团队提交团队归属命令
- **THEN** 在部门范围内执行成功；跨部门团队返回 `FORBIDDEN`

#### Scenario: 员工拒绝
- **WHEN** 员工提交团队归属命令
- **THEN** 返回 `FORBIDDEN`，不因同团队或同部门放行

#### Scenario: 目标用户或团队不存在
- **WHEN** 授权建立后目标用户不存在/已离职，或目标团队不存在/已停用
- **THEN** 返回 `NOT_FOUND`，不写入团队、部门或负责人槽

#### Scenario: 部门负责人经团队命令降任
- **WHEN** 有权操作者把仍有部门负责人槽的用户写入目标团队普通栈
- **THEN** 同一命令释放其部门负责人槽、写目标团队与派生部门、角色为员工，不拒绝、不保留双槽；无需先调用 DELETE 负责人

#### Scenario: 负责人命令才可任命
- **WHEN** 操作者希望用户成为团队负责人，却调用普通 `PUT /api/users/{userId}/team`
- **THEN** 该命令只落团队普通栈、角色为员工；负责人必须另行调用 `PUT /api/teams/{teamId}/leader`

#### Scenario: 并发冲突回滚
- **WHEN** 两个团队/部门命令并发修改同一用户或同一负责人槽
- **THEN** 按用户 → 部门 → 团队锁序串行；后进入者按已提交事实重判，失败者整体回滚，不留下多个负责人槽或部门/团队不一致

#### Scenario: 修正失败整体回滚
- **WHEN** 团队写入成功但任务顺延、审核资格重算或通知刷新失败
- **THEN** 团队、部门、负责人槽、任务与通知全部回滚，不留下半写归属

### Requirement: 团队成员当前事实查询
团队成员查询 应当（SHALL） 由用户单值字段派生，只提供 `GET /api/users?teamId={teamId}` 与用户详情/列表中的单个团队；不得再提供按团队或用户返回关系集合的旧接口。查询 应当（SHALL） 只返回未停用团队与未归档部门下的在职成员，团队停用、部门归档、用户离职或字段为空者不返回；查看 应当（SHALL） 只读，不授予写入或命令资格。

#### Scenario: 按团队查询当前成员
- **WHEN** 已登录在职用户请求 `GET /api/users?teamId={teamId}`
- **THEN** 返回 `team_id` 等于该团队且在职的用户分页，条目含单个团队与派生部门字段，不含关系行或第二团队

#### Scenario: 用户详情单值展示
- **WHEN** 读取用户详情
- **THEN** `team` 为单个对象或 null，且团队对象含所属部门标识；不返回 `teams` 数组

#### Scenario: 旧查询不可用
- **WHEN** 请求 `GET /api/users/{userId}/teams` 或 `GET /api/teams/{teamId}/members`
- **THEN** 返回 404，不回退到用户字段、旧关系表或客户端缓存

#### Scenario: 归档团队成员不返回
- **WHEN** 团队已停用或所属部门已归档，或用户已离职
- **THEN** 该用户不出现在团队成员查询与用户详情有效归属中；历史任务/审计仍保留

#### Scenario: 读取不授权写
- **WHEN** 只有查看权限的用户读取团队成员后直接调用团队命令
- **THEN** 服务端仍按命令授权拒绝，读取事实不构成写入授权

### Requirement: 旧团队关系模型退役与审计迁移
旧团队归属模型必须（MUST）一次性退役。全部旧行及其状态、时间先保存在既有审计通道；多归属、无有效部门、团队部门不一致或负责人槽失配等异常必须逐项裁决。裁决仅允许 `USE_TEAM`、`CLEAR`、`BLOCK` 等已声明结果；未裁决、禁止继续或任何审计写入失败时必须阻止后续迁移，不自动择一。单值事实及约束校验成功后才删除旧表，保留恢复所需裁决和账本直至退役完成，再清理临时数据。目标系统不得保留旧运行时接口、旧模型访问、双读双写或兼容回退。任一阶段失败或旧表仍在时禁止开放应用；历史业务记录和审计不受影响。具体脚本、迁移版本和发布步骤只在设计与交接说明中规定。

#### Scenario: 导出旧行到审计
- **WHEN** 迁移预检发现 `user_team` 行
- **THEN** 每行以 `business_audit_log` 记录保留用户、团队、旧 disabled 与时间，审计写入成功后才允许后续结构变更

#### Scenario: 多团队异常未裁决中止
- **WHEN** 同一用户存在多条有效旧团队行且没有裁决
- **THEN** 迁移在任何团队列收紧或删表前失败，报告用户与旧行，不自动择一

#### Scenario: 裁决后迁移成功并删表
- **WHEN** 所有异常都有明确裁决且应用校验通过
- **THEN** 单值团队写入、旧表导出、旧表删除、旧代码引用移除在同一发布序列完成；目标 结构 无 `user_team`

#### Scenario: 迁移失败不开放
- **WHEN** 导出、裁决、约束收紧或删表任一步失败
- **THEN** 应用启动失败或健康检查拒绝开放，不进入“旧表仍可读/新字段半写”的半模型状态

#### Scenario: 旧代码路径不存在
- **WHEN** 搜索生产代码、OpenAPI、生成客户端与测试
- **THEN** 不存在 `UserTeam`、`user_team`、`/api/users/{userId}/teams` 或旧 操作定义 的运行时引用

#### Scenario: 启动检查旧表存在失败
- **WHEN** 应用启动时目标 结构 仍存在 `user_team` 或缺少 `app_user.team_id`
- **THEN** 启动检查失败并给出明确 结构 错误，不提供降级读取或兼容开关

## 边界与依赖

当前团队归属仅由 `app_user.team_id` 表达，必须与团队所在部门及用户 `department_id` 一致。组织关系读取不授予维护资格；团队命令按本规格的有效来源、目标组织和操作者范围校验，不能通过普通资料入口写入。分配或移除在同一事务内同步部门字段、释放原负责人槽并派生职位，实际变更后接入任务和通知修正。离职保留字段但退出有效资格，复职回池，组织删除清理对应字段；不再存在可物理删除或置 `disabled` 的用户—团队关系行。锁序和生命周期见 backend--user 与 backend--team。下方 CodeArts 链接仅保留旧模型追踪，不构成当前多对多合同。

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
