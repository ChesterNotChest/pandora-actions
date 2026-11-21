# Spec Delta

## REMOVED Requirements

### Requirement: 用户团队关系独立持久化
Reason: 多对多 `user_team` 关系表退役，目标 schema 不再有该表；单值 `app_user.team_id` 是唯一团队归属权威，禁止关系行与用户字段双读双写。
Migration: 由 `app_user.team_id` 与 `PUT/DELETE /api/users/{userId}/team` 命令替代；旧表数据在迁移前导出到既有 `business_audit_log` 审计通道后删除，旧模型、仓储、服务、控制器、DTO、OpenAPI、生成客户端和测试一并退役。

### Requirement: 用户与团队的归属为多对多
Reason: 目标模型规定一名用户最多一个当前团队；多团队历史事实只作为迁移输入，不得在目标运行时保留为第二套归属。
Migration: 迁移前导出旧多值事实并逐人裁决为单一 `team_id` 或清空；异常未裁决时迁移中止。新合同见“单值团队归属为唯一权威”。

### Requirement: 团队成员关系按组织范围与团队增改权限维护
Reason: 该要求以团队成员关系写入为动作；新模型只允许显式团队归属命令，授权按源/目标团队与部门范围判定。
Migration: 授权迁至 `PUT/DELETE /api/users/{userId}/team`；旧 POST/DELETE `/api/teams/{teamId}/members` 删除且返回 404。

### Requirement: 团队成员受职位上限约束
Reason: 旧要求围绕成员关系新增校验；新模型没有关系写入，职位上限由团队归属命令、负责人命令与迁移裁决统一执行。
Migration: 团队成员只允许团队长、员工；管理员、创始人、部门老总不得作为普通团队成员。校验点迁至团队命令与负责人命令。

### Requirement: 团队成员与部门归属保持一致
Reason: 关系表允许成员与部门关系独立变化，目标模型把团队与部门放在同一用户行；一致性由团队命令在同一事务写入，不再通过关系校验表达。
Migration: `PUT /api/users/{userId}/team` 同时写 `department_id=team.dept_id` 与 `team_id`；`DELETE` 只清团队、保留部门；旧关系表不参与。

### Requirement: 用户团队关系键与查询
Reason: `(user_id, team_id)` 关系键、双向关系查询和关系行 upsert 属于被退役模型；目标 schema 不保留该逻辑键或查询入口。
Migration: 团队成员查询改由 `GET /api/users?teamId={teamId}` 与用户详情单值字段派生；旧 `GET /api/users/{userId}/teams` 与 `GET /api/teams/{teamId}/members` 删除并返回 404。

### Requirement: 已登录在职用户可读取完整有效组织架构
Reason: 旧要求以读取 `user_team` 关系集合为语义；目标组织架构由用户单值字段与部门/团队实体派生，不存在关系集合读取。
Migration: 组织树、人员查找与用户详情统一读取 `app_user.department_id/team_id`；只返回有效组织与在职用户；旧关系读取路径删除。

### Requirement: 移除成员关系按两端标识物理删除
Reason: 目标模型没有可删除的团队成员关系行；移除团队归属是用户字段命令，不能保留“物理删除关系”例外。
Migration: `DELETE /api/users/{userId}/team` 清空当前团队并释放团队负责人槽；重复清空幂等；不删除用户、部门或团队实体。

### Requirement: 成员新增幂等与历史失效行
Reason: 历史 `disabled=true` 关系行是旧模型兼容产物；目标 schema 不保留关系行，幂等按命令目标状态判断。
Migration: 团队命令重复提交同一团队为成功且不重复写入；旧失效行只作为迁移审计输入，不参与运行时读取或恢复。

### Requirement: 新增团队成员先锁用户再锁部门
Reason: 旧关系写入锁序随关系模型退役；团队命令统一锁定用户、部门、团队、任务与通知修正。
Migration: 锁序为用户 → 部门 → 团队 → 任务；旧 `UserTeamService` 及其锁入口删除，测试改由归属命令并发测试覆盖。

### Requirement: 新增团队成员锁后校验职位与部门一致性
Reason: 旧要求以新增关系为语义；新命令锁后校验用户状态、职位、团队/部门状态和单值不变量，不再写关系行。
Migration: 校验迁至 `PUT /api/users/{userId}/team`；团队命令同时派生部门，失败整体回滚，不留下无部门团队成员。

### Requirement: 离职联动失效有效团队关系
Reason: 目标模型没有 `user_team` 关系行；离职保留用户单值团队字段用于历史，但立即失效并清空团队负责人槽。
Migration: 离职在同一事务清空负责人槽、保留字段、触发任务审核/通知刷新；旧关系行及其 `disabled` 标记不再存在。

### Requirement: 团队删除或查看资格丧失时关系联动失效
Reason: 团队删除不再需要级联失效关系行；成员由 `app_user.team_id` 派生，团队删除时清空该字段并释放负责人槽。
Migration: 团队停用/删除命令在同一事务清空所有成员团队字段、释放团队负责人槽，保留部门字段、任务与历史；旧关系表及其联动失效逻辑删除。

### Requirement: 用户团队关系业务异常按统一错误族映射
Reason: 旧错误族围绕关系新增/删除定义；新命令以单值团队、授权、部门一致性、归档和并发重新定义错误。
Migration: 统一映射迁至“团队归属命令授权与错误”和用户模块错误族；旧 `user-team` 错误码和接口文案删除。

## ADDED Requirements

### Requirement: 单值团队归属为唯一权威
系统 SHALL 以 `app_user.team_id` 作为用户当前团队的唯一持久化权威；每名在职普通用户最多一个团队，团队非空时其 `department_id` MUST 等于团队所属部门。目标 schema SHALL NOT 存在 `user_team` 表、关系行、关系实体或第二套团队归属读写路径；团队成员、用户详情、组织树、权限锚点与任务团队锚点 MUST 全部从该字段派生。团队停用/删除时该字段清空；离职按用户生命周期保留字段但使其失效。

#### Scenario: 单值字段读取
- **WHEN** 读取任一用户详情或按团队读取当前成员
- **THEN** 团队归属只来自 `app_user.team_id`，最多一个团队，且团队所属部门等于用户部门；不返回关系行数组或第二套团队集合

#### Scenario: 旧关系表不存在
- **WHEN** 检查目标数据库 schema
- **THEN** 不存在 `user_team` 表、其唯一键、索引或关系行；任何查询该表的代码路径在启动检查或集成测试中失败

#### Scenario: 旧关系行不参与当前事实
- **WHEN** 迁移前存在多条 `user_team` 行
- **THEN** 这些行只进入迁移审计与裁决，不被运行时读取、合并或回退为当前归属；迁移完成后表被删除

### Requirement: 团队归属命令
系统 SHALL 只通过 `PUT/DELETE /api/users/{userId}/team` 写入或清空团队，请求体只接受 `teamId`。`PUT` 目标状态固定为团队普通栈：写 team、派生部门、释放全部负责人槽、角色员工；同团队但仍有负责人槽属真实降任。`DELETE` 只清 team、保留部门并按最终槽位派生角色。仅完整目标已成立时幂等。资料更新/创建不得直接写 team 字段。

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
- **WHEN** 用户 team 为空但仍是部门负责人，操作者提交 `DELETE /api/users/{userId}/team`
- **THEN** 返回成功且为 no-op：部门负责人槽、部门和部门老总角色保持不变，不触发降任或通知修正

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
- **THEN** 返回 404，不读取、写入或回退到用户字段/旧关系表；OpenAPI 与生成客户端不存在这些 operation

#### Scenario: 旧载荷拒绝
- **WHEN** 团队命令请求携带 `departmentId`、`position`、`role`、`leaderId` 或未知字段，或资料更新携带 `teamId`
- **THEN** 整单返回 400 `VALIDATION_FAILED` 并定位字段，不采用已知字段、不静默忽略

#### Scenario: 无双写
- **WHEN** 授权操作者成功执行团队命令
- **THEN** 只写 `app_user.team_id`、必要的派生部门与负责人清理，不写任何关系表、不保留旧字段别名或双写补偿

### Requirement: 团队归属命令授权与错误
团队归属命令 SHALL 同时校验操作者对源团队/部门与目标团队/部门的范围：管理员、创始人可维护任意合法团队；目标团队负责人可维护本团队；目标部门老总可维护本部门团队；源团队负责人/源部门老总在其范围内可移出成员。团队长与员工 MUST NOT 维护非本人负责团队。目标用户 MUST 存在且在职、非创始人/管理员；现任部门老总可经命令释放部门负责人槽后落团队普通栈，不要求预先卸任。目标团队 MUST 存在且未停用，所属部门 MUST 有效。字段校验先于目标读取，基准无权不泄露目标存在性；并发失败、不变量冲突或修正失败 SHALL 整体回滚。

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
- **THEN** 同一命令释放其部门负责人槽、写目标团队与派生部门、角色为员工，不拒绝、不保留双槽；无需先调用 DELETE leader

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
团队成员查询 SHALL 由用户单值字段派生，只提供 `GET /api/users?teamId={teamId}` 与用户详情/列表中的单个团队；不得再提供按团队或用户返回关系集合的旧接口。查询 SHALL 只返回未停用团队与未归档部门下的在职成员，团队停用、部门归档、用户离职或字段为空者不返回；查看 SHALL 只读，不授予写入或命令资格。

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
`user_team` 模型 SHALL 在一次性前向迁移中退役：迁移前 SHALL 由 Flyway 之前的预检工具导出全部旧行到既有 `business_audit_log` 审计通道（目标 `TEAM`、关联 `USER`、动作 `LEGACY_AFFILIATION_EXPORT`，快照含旧 disabled 与时间），并把多团队、团队部门不一致、团队负责人槽不匹配等异常写入临时裁决表；每条异常 MUST 有明确 `USE_TEAM`/`CLEAR`/`BLOCK` 裁决，未裁决或 `BLOCK` 时预检 MUST 非零退出且不进入 Flyway。裁决应用后才能收紧约束；成功后才可 `DROP TABLE user_team`。旧实体、仓储、服务、控制器、DTO、OpenAPI、生成客户端、测试、种子和文档引用 MUST 全部删除，禁止 alias、fallback、双读双写、开关回退或静默忽略。迁移失败或目标 schema 仍含旧表时应用 MUST NOT 开放。

#### Scenario: 导出旧行到审计
- **WHEN** 迁移预检发现 `user_team` 行
- **THEN** 每行以 `business_audit_log` 记录保留用户、团队、旧 disabled 与时间，审计写入成功后才允许后续 DDL

#### Scenario: 多团队异常未裁决中止
- **WHEN** 同一用户存在多条有效旧团队行且没有裁决
- **THEN** 迁移在任何团队列收紧或删表前失败，报告用户与旧行，不自动择一

#### Scenario: 裁决后迁移成功并删表
- **WHEN** 所有异常都有明确裁决且应用校验通过
- **THEN** 单值团队写入、旧表导出、旧表删除、旧代码引用移除在同一发布序列完成；目标 schema 无 `user_team`

#### Scenario: 迁移失败不开放
- **WHEN** 导出、裁决、约束收紧或删表任一步失败
- **THEN** 应用启动失败或健康检查拒绝开放，不进入“旧表仍可读/新字段半写”的半模型状态

#### Scenario: 旧代码路径不存在
- **WHEN** 搜索生产代码、OpenAPI、生成客户端与测试
- **THEN** 不存在 `UserTeam`、`user_team`、`/api/users/{userId}/teams` 或旧 operation 的运行时引用

#### Scenario: 启动检查旧表存在失败
- **WHEN** 应用启动时目标 schema 仍存在 `user_team` 或缺少 `app_user.team_id`
- **THEN** 启动检查失败并给出明确 schema 错误，不提供降级读取或兼容开关
