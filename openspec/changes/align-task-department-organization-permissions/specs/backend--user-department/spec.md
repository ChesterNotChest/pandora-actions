# Spec Delta

## REMOVED Requirements

### Requirement: 用户部门关系独立持久化
Reason: 多对多 `user_department` 关系表退役，目标 schema 不再有该表；单值 `app_user.department_id` 是唯一归属权威，禁止关系行与用户字段双读双写。
Migration: 由 `app_user.department_id` 与 `PUT/DELETE /api/users/{userId}/department` 命令替代；旧表数据在迁移前导出到既有 `business_audit_log` 审计通道后删除，旧模型、仓储、服务、控制器、DTO、OpenAPI、生成客户端和测试一并退役。

### Requirement: 用户与部门的归属为多对多
Reason: 目标模型规定一名用户最多一个当前部门；多部门历史事实只作为迁移输入，不得在目标运行时保留为第二套归属。
Migration: 迁移前导出旧多值事实并逐人裁决为单一 `department_id` 或清空；异常未裁决时迁移中止。新合同见“单值部门归属为唯一权威”。

### Requirement: 用户部门关系键与查询
Reason: `(user_id, dept_id)` 关系键、双向关系查询和关系行幂等 upsert 属于被退役的模型；目标 schema 不保留该逻辑键或查询入口。
Migration: 部门成员查询改由 `GET /api/users?departmentId={deptId}` 与用户详情单值字段派生；旧路径 `GET /api/user-departments` 返回 404，不提供别名或 fallback。

### Requirement: 部门成员受职位上限约束
Reason: 该要求以“新增/移除关系”为动作；新模型没有关系写入动作，职位上限改由部门归属命令与负责人命令统一校验。
Migration: 管理员、创始人不得被纳入部门或担任负责人；普通部门成员只允许部门老总、团队长、员工。校验点迁至 `PUT /api/users/{userId}/department`、`PUT /api/departments/{deptId}/leader` 与迁移裁决。

### Requirement: 用户部门关系按部门增改权限与本人负责部门范围维护
Reason: 以 `dept` 增改矩阵直接维护多值关系会保留旧写入口；新模型只允许显式归属命令，授权按源/目标组织和操作者范围判定。
Migration: `PUT/DELETE /api/users/{userId}/department` 授权规则见“部门归属命令授权与错误”；旧 POST/DELETE `/api/user-departments` 删除且返回 404。

### Requirement: 移除用户部门关系按逻辑键与目标部门存在性
Reason: 新模型按用户当前部门清空归属，不存在“按 user_id + dept_id 移除一条关系”的逻辑键，也没有幂等“关系不存在”语义。
Migration: `DELETE /api/users/{userId}/department` 清空该用户当前部门与团队、释放负责人槽；重复清空幂等成功；目标用户不存在返回 `NOT_FOUND`。

### Requirement: 部门关系维护不得破坏团队归属一致性
Reason: 关系表维护与团队一致性约束随关系模型退役；新命令在同一事务内保证团队所属部门与用户部门一致，不再以“拒绝移除关系”表达。
Migration: 部门/团队命令在写入时自动清空不匹配团队或按团队派生部门；不会出现无部门团队成员。旧团队关系表不参与校验。

### Requirement: 新增部门成员先锁用户再锁部门
Reason: 锁序要求属于旧关系写入路径；新模型由归属命令统一锁定用户、部门、团队与任务/通知修正。
Migration: 命令锁序为用户 → 部门 → 团队 → 任务；旧 `UserDepartmentService` 及其锁入口删除，测试改由归属命令并发测试覆盖。

### Requirement: 新增部门成员锁后校验职位与存在性
Reason: 旧要求以关系新增为语义；新命令锁后校验用户状态、职位、部门状态和单值不变量，不再写关系行。
Migration: 校验迁至 `PUT /api/users/{userId}/department`；失败返回稳定错误码，事务回滚，不留下半写归属。

### Requirement: 离职停用部门成员关系并保留关系行
Reason: 目标模型没有 `user_department` 关系行可停用；离职保留用户单值部门/团队字段用于历史，但立即失效并清空负责人槽。
Migration: 离职在同一事务清空负责人槽、保留字段、触发任务顺延/通知刷新；旧关系表及其 `DISABLED` 行不再存在。

### Requirement: 用户部门关系业务异常按统一错误族映射
Reason: 旧错误族围绕关系新增/移除定义；新命令以单值归属、授权、归档、并发和根用户保护重新定义错误。
Migration: 统一映射迁至“部门归属命令授权与错误”和用户模块错误族；旧 `user-department` 错误码和接口文案删除。

### Requirement: 用户—部门关系接口面
Reason: `/api/user-departments` 的 GET/POST/DELETE 是旧多值关系契约；严格替换不保留路由、alias 或兼容层。
Migration: 新契约为 `PUT/DELETE /api/users/{userId}/department`，读取走用户列表/详情单值字段；旧路由返回 404，OpenAPI 与生成客户端删除对应 operation。

### Requirement: 关系维护在接口层的幂等语义
Reason: 旧幂等语义以同一关系对重复新增/移除为前提；新命令以“目标状态已成立”为幂等条件，不再维护关系行。
Migration: 部门命令重复提交同一部门为成功且不重复写入；清空不存在的部门归属为成功；旧关系接口不保留。

### Requirement: 关系写入失败与一致性冲突在接口层的表达
Reason: 旧接口字段顺序、双端存在性和关系冲突表达随接口退役；新命令使用统一错误族和字段定位。
Migration: 字段 → 基准授权 → 目标读取/引用的顺序保留在归属命令中；旧接口字段与状态码不再对外暴露。

### Requirement: 关系校验通过所属模块取得外部事实
Reason: 旧要求让关系模块从用户/团队模块取关系事实；目标模型由用户单值字段和部门/团队实体直接提供事实，不再存在关系模块。
Migration: 组织事实端口改读 `app_user.department_id/team_id`；删除关系模块及 `OrganizationAffiliationFacts` 的关系表读取，跨模块只依赖用户/部门/团队事实。

## ADDED Requirements

### Requirement: 单值部门归属为唯一权威
系统 SHALL 以 `app_user.department_id` 作为用户当前部门的唯一持久化权威；每名在职普通用户最多一个部门，候选池用户为空。目标 schema SHALL NOT 存在 `user_department` 表、关系行、关系实体或第二套部门归属读写路径；部门成员、用户详情、组织树、权限锚点与任务部门锚点 MUST 全部从该字段派生。部门归档时该字段随成员清理而清空；离职按用户生命周期保留字段但使其失效。

#### Scenario: 单值字段读取
- **WHEN** 读取任一用户详情或按部门读取当前成员
- **THEN** 部门归属只来自 `app_user.department_id`，最多一个部门，不返回关系行数组或第二套部门集合

#### Scenario: 旧关系表不存在
- **WHEN** 检查目标数据库 schema
- **THEN** 不存在 `user_department` 表、其索引、外键或关系行；任何查询该表的代码路径在启动检查或集成测试中失败

#### Scenario: 旧关系行不参与当前事实
- **WHEN** 迁移前存在多条 `user_department` 行
- **THEN** 这些行只进入迁移审计与裁决，不被运行时读取、合并或回退为当前归属；迁移完成后表被删除

### Requirement: 部门归属命令
系统 SHALL 只通过 `PUT /api/users/{userId}/department` 与 `DELETE /api/users/{userId}/department` 写入或清空用户部门；请求体只接受 `departmentId`，不得携带 `teamId`、职位、角色或负责人字段。`PUT` 的目标状态固定为“部门直属普通栈”：`department_id=目标部门`、`team_id=NULL`、释放该用户全部部门/团队负责人槽、角色派生为员工；即使目标部门与当前部门相同，只要仍有团队或负责人槽，本次就是真实降任/移动并触发修正。`DELETE` 清空部门与团队、释放全部负责人槽、回候选池、角色为员工。幂等条件 SHALL 是完整目标状态已经成立（PUT：同部门+team 为空+无负责人槽+员工；DELETE：部门/团队为空+无负责人槽+员工），此时返回成功且不写库、不重复触发修正。普通人员资料更新、创建、部门/团队编辑入口 MUST NOT 直接写这些字段。

#### Scenario: 分配部门到直属普通栈
- **WHEN** 有权操作者对一名合法在职普通用户提交 `PUT /api/users/{userId}/department` 与有效 `departmentId`
- **THEN** 用户 `department_id` 写入该部门、`team_id` 为空、全部负责人槽释放、角色为员工，返回更新后的单值归属

#### Scenario: 同部门普通成员幂等
- **WHEN** 用户已属于目标部门、团队为空、无任何负责人槽且角色为员工，操作者重复提交同一 `departmentId`
- **THEN** 返回成功，不产生写库或修正副作用，不新增关系行

#### Scenario: 部门负责人同组织降任
- **WHEN** 用户是部门 D 负责人，操作者对其提交同一部门 D 的 `PUT /api/users/{userId}/department`
- **THEN** 这是真实降任：D 负责人槽释放、用户落 D 部门直属普通栈、team 为空、角色为员工，触发组织事实修正与通知刷新

#### Scenario: 团队成员拖到部门直属
- **WHEN** 用户属于部门 D 下团队 T、不是负责人，操作者提交部门 D 的 `PUT /api/users/{userId}/department`
- **THEN** 用户 `team_id` 清空、部门仍为 D、角色为员工；若其仍是团队负责人则同时释放团队负责人槽，只经这一条命令完成

#### Scenario: 换部门清空不匹配团队
- **WHEN** 用户原部门为 D1、团队为 T1，操作者将其部门改为 D2
- **THEN** `department_id=D2`、`team_id` 清空，原部门/团队负责人槽如指向该用户则释放，事务内完成

#### Scenario: 移除部门回池
- **WHEN** 有权操作者对有部门与团队的用户提交 `DELETE /api/users/{userId}/department`
- **THEN** 用户部门与团队均为空、全部负责人槽释放、角色为员工，重复清空完整目标状态仍成功且不重复修正

#### Scenario: 释放部门负责人槽
- **WHEN** 用户是部门 D1 负责人，被部门命令移动到 D2
- **THEN** D1 负责人槽清空，用户只保留 D2 单值归属、team 为空，角色为员工；不允许保留两个部门或负责人槽

#### Scenario: 释放团队负责人槽
- **WHEN** 用户是团队 T1 负责人，被部门命令移动到任何部门
- **THEN** T1 负责人槽清空、旧团队归属清空，用户按目标部门直属普通成员保存，角色为员工

#### Scenario: 部门命令失败回滚
- **WHEN** 部门命令在释放负责人槽、写用户字段、任务顺延或通知刷新任一步失败
- **THEN** 部门、团队、负责人槽、角色、任务与通知全部回滚，用户保持命令前完整状态

#### Scenario: 根用户拒绝
- **WHEN** 操作者尝试对创始人或管理员提交部门归属命令
- **THEN** 返回 `VALIDATION_FAILED(userId)`，不写入部门、团队或角色；顶层用户只能只读展示

#### Scenario: 归档部门拒绝
- **WHEN** 目标 `departmentId` 已归档或不存在
- **THEN** 无条件授权者返回 `NOT_FOUND`，目标依赖授权者返回 `FORBIDDEN`，不写入归属

#### Scenario: 旧端点不可用
- **WHEN** 调用 `GET/POST/DELETE /api/user-departments`
- **THEN** 返回 404，不读取、写入或回退到用户字段/旧关系表；OpenAPI 与生成客户端不存在这些 operation

#### Scenario: 旧载荷拒绝
- **WHEN** 部门命令请求携带 `teamId`、`position`、`role`、`leaderId` 或未知字段，或资料更新携带 `departmentId/teamId`
- **THEN** 整单返回 400 `VALIDATION_FAILED` 并定位字段，不采用已知字段、不静默忽略

#### Scenario: 无双写
- **WHEN** 授权操作者成功执行部门命令
- **THEN** 只写 `app_user.department_id`、`team_id=NULL` 与必要的负责人清理，不写任何关系表、不保留旧字段别名或双写补偿

### Requirement: 部门归属命令授权与错误
部门归属命令 SHALL 同时校验操作者源组织与目标组织范围：管理员、创始人可维护任意合法部门；部门老总只能维护本人负责部门及其当前成员；团队长、员工 MUST NOT 调用。目标用户 MUST 存在且在职、非创始人/管理员；目标部门 MUST 存在且未归档。字段校验先于目标读取，基准无权不泄露目标存在性；并发失败、不变量冲突或修正失败 SHALL 整体回滚。旧 `dept` 查看/增改矩阵不得单独作为命令授权，也不得用旧关系表或团队成员事实兜底。

#### Scenario: 管理员全局维护
- **WHEN** 管理员对任意合法部门与合法在职普通用户提交归属命令
- **THEN** 按命令不变量执行；不因旧关系表缺失或旧矩阵判断放行，仍拒绝根用户、归档部门和非法字段

#### Scenario: 部门老总维护本部门
- **WHEN** 部门老总对本部门成员或候选池普通用户提交部门归属命令
- **THEN** 在本部门范围内执行成功；写入后本部门成员事实与负责人槽一致

#### Scenario: 部门老总越界
- **WHEN** 部门老总对非本人负责部门的成员或目标提交归属命令
- **THEN** 返回 `FORBIDDEN`，不读取或改写目标归属，不泄露目标是否存在

#### Scenario: 团队长和员工拒绝
- **WHEN** 团队长或员工提交部门归属命令
- **THEN** 返回 `FORBIDDEN`，不因同团队、同部门或关联关系放行

#### Scenario: 目标用户不存在
- **WHEN** 授权建立后目标用户不存在或已离职
- **THEN** 返回 `NOT_FOUND`，不写入部门、团队或负责人槽

#### Scenario: 并发冲突回滚
- **WHEN** 两个部门/团队命令并发修改同一用户或同一负责人槽
- **THEN** 按用户 → 部门 → 团队锁序串行；后进入者按已提交事实重判，失败者整体回滚，不留下多个负责人槽或部门/团队不一致

#### Scenario: 修正失败整体回滚
- **WHEN** 归属写入成功但任务顺延、审核资格重算或通知刷新失败
- **THEN** 部门、团队、负责人槽、任务与通知全部回滚，不留下半写归属

### Requirement: 部门成员当前事实查询
部门成员查询 SHALL 由用户单值字段派生，只提供 `GET /api/users?departmentId={deptId}` 与用户详情/列表中的单个部门；不得再提供按用户或部门返回关系集合的旧接口。查询 SHALL 只返回未归档部门下的在职成员，部门归档、用户离职或字段为空者不返回；查看 SHALL 只读，不授予写入或命令资格。

#### Scenario: 按部门查询当前成员
- **WHEN** 已登录在职用户请求 `GET /api/users?departmentId={deptId}`
- **THEN** 返回 `department_id` 等于该部门且在职的用户分页，条目含单个部门字段，不含关系行或第二部门

#### Scenario: 用户详情单值展示
- **WHEN** 读取用户详情
- **THEN** `department` 为单个对象或 null，`team` 为单个对象或 null，不返回 `departments`/`teams` 数组

#### Scenario: 旧查询不可用
- **WHEN** 请求 `GET /api/user-departments?userId=...` 或 `?deptId=...`
- **THEN** 返回 404，不回退到用户字段、旧关系表或客户端缓存

#### Scenario: 归档部门成员不返回
- **WHEN** 部门已归档，或用户已离职
- **THEN** 该用户不出现在部门成员查询与用户详情有效归属中；历史任务/审计仍保留

#### Scenario: 读取不授权写
- **WHEN** 只有查看权限的用户读取部门成员后直接调用归属命令
- **THEN** 服务端仍按命令授权拒绝，读取事实不构成写入授权

### Requirement: 旧部门关系模型退役与审计迁移
`user_department` 模型 SHALL 在一次性前向迁移中退役：迁移前 SHALL 由 Flyway 之前的预检工具导出全部旧行到既有 `business_audit_log` 审计通道（目标 `DEPARTMENT`、关联 `USER`、动作 `LEGACY_AFFILIATION_EXPORT`，快照含旧状态与时间），并把多部门、无部门、团队部门不一致、负责人槽不匹配等异常写入临时裁决表；每条异常 MUST 有明确 `USE_DEPARTMENT`/`CLEAR`/`BLOCK` 裁决，未裁决或 `BLOCK` 时预检 MUST 非零退出且不进入 Flyway。裁决应用后才能收紧非空约束；成功后才可 `DROP TABLE user_department`。旧实体、仓储、服务、控制器、DTO、OpenAPI、生成客户端、测试、种子和文档引用 MUST 全部删除，禁止 alias、fallback、双读双写、开关回退或静默忽略。迁移失败或目标 schema 仍含旧表时应用 MUST NOT 开放。

#### Scenario: 导出旧行到审计
- **WHEN** 迁移预检发现 `user_department` 行
- **THEN** 每行以 `business_audit_log` 记录保留用户、部门、旧状态与时间，审计写入成功后才允许后续 DDL

#### Scenario: 多部门异常未裁决中止
- **WHEN** 同一用户存在多条有效旧部门行且没有裁决
- **THEN** 迁移在任何归属列收紧或删表前失败，报告用户与旧行，不自动择一

#### Scenario: 裁决后迁移成功并删表
- **WHEN** 所有异常都有明确裁决且应用校验通过
- **THEN** 单值部门写入、旧表导出、旧表删除、旧代码引用移除在同一发布序列完成；目标 schema 无 `user_department`

#### Scenario: 迁移失败不开放
- **WHEN** 导出、裁决、约束收紧或删表任一步失败
- **THEN** 应用启动失败或健康检查拒绝开放，不进入“旧表仍可读/新字段半写”的半模型状态

#### Scenario: 旧代码路径不存在
- **WHEN** 搜索生产代码、OpenAPI、生成客户端与测试
- **THEN** 不存在 `UserDepartment`、`user_department`、`/api/user-departments` 或旧 operation 的运行时引用

#### Scenario: 启动检查旧表存在失败
- **WHEN** 应用启动时目标 schema 仍存在 `user_department` 或缺少 `app_user.department_id`
- **THEN** 启动检查失败并给出明确 schema 错误，不提供降级读取或兼容开关
