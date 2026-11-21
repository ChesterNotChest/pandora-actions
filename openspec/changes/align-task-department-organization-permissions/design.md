# Design

## Context

当前实现以 `user_department`/`user_team` 多对多关系表表达用户归属，用户与团队、任务与审核、通知与收件人分别保存静态关系；`app_user` 没有部门/团队单值字段，`task` 没有所属部门与当前负责人。任务权限以创建人和 `task_user` 关联人为中心，审核按创建者职位解析，通知在发布时静态写入收件关系。旧归属模型还渗透到用户详情、组织树、人员查找、任务锚点、权限事实、审计、测试、OpenAPI 与 Dart 生成客户端。本轮不是给旧模型加兼容层，而是把目标模型收敛为单值用户字段 + 任务固定部门/当前负责人，并让旧归属表只以迁移审计形式存在。

## Goals / Non-Goals

**Goals:**

- 任务创建、查看、编辑、审核、归档、通知和我的任务只使用当前组织事实，不再复制创建人或职位判定。
- 负责人失效时自动、幂等、同事务顺延，每次实际顺延只追加一条不可变任务版本，不改写已有版本或生命周期字段；已完成及归档任务跳过顺延。
- 唯一当前审核人、实际操作者自审、唯一维护主体三者不互相越权。
- 人事、组织、任务变化可定位受影响集合，统一修正且失败整体回滚。
- 单值归属、负责人槽位、部门/团队一致性有可迁移、可测试的强不变量。
- 旧 `user_department`/`user_team` 全链退役：先导出审计与裁决，再一次性 DROP；运行时不保留旧表、旧 API、旧字段、旧客户端、旧测试或双写。
- 历史任务、任务版本、任务关联、评论、通知读态/个人删除/处理结果保留，不把模型退役解释为业务历史删除。

**Non-Goals:**

- 全面禁止人工转交任务负责人，不提供 API、按钮、拖拽或管理员代转交入口。
- 不新增审核人选择、多审核人、人工免审、管理员任务全局编辑或归档任务写入口。
- 不引入第二组织树、rank 数值、权限组数值或缓存授权图。
- 不物理删除任务、用户、部门、团队、任务关联、通知或任务版本；schema 退役包括旧归属模型表与任务独立删除列 `task.disabled`，不物理删除业务记录。
- 不新建批量测试类；复用既有测试文件扩展，计划方法未实现时明确标注。

## Decisions

### D1 任务规范字段与事实来源

- `task` 持久化 `department_id` 与 `responsible_user_id`，最终 NOT NULL；`creator_id` 保留为历史，不参与查看、编辑、审核、删除、重提、验收或通知候选判定。
- 创建时 `responsible_user_id = creator_id`；客户端不得提交负责人。部门创建后不可变，不随创建人、负责人或关联人调岗移动。
- 普通创建人取本人当前 `app_user.department_id`；创始人/管理员没有人员部门时，创建与派发请求都必须显式提供非空有效 `departmentId`，省略或 null 均返回 `VALIDATION_FAILED(departmentId)`，不从下级/历史/默认部门推导；候选池普通人员的创建、派发请求全部拒绝，即使自行提供有效部门也不放行。普通创建人提交与本人部门不同的 `departmentId` 返回 400。
- `task_user` 只表达普通任务关联；负责人顺延只写任务负责人，不写 `task_user`。归档不新增管理员关系、来源字段或任务归档标记。

### D2 组织树与 hier 锚点

- 唯一只读原语 `orgAncestorHit(anchor, viewer)`：输入人员锚点或组织锚点，命中锚点自身及实际有效祖先路径；只看当前结构树，不比较 rank、不读权限组、不建第二棵树。
- 人员锚点：在职用户按 `department_id`/`team_id` 定位；候选池普通人员是顶层直属成员，上级集合只有创始人、管理员；部门直属成员在部门节点；团队成员在团队节点且部门与团队一致。本人按自身命中，不把本人列为自己的“上级”。
- 组织锚点：有效负责人代表其负责的组织节点。部门锚点命中本部门有效负责人、创始人、管理员；团队锚点命中团队负责人及其上方的部门负责人、创始人、管理员。普通成员不因属于组织而代表组织，其他分支不命中。
- 创始人、管理员同级，不互为人员上级；以部门为组织锚点时二者都命中。负责人槽位事实决定代表关系，UI 位置不影响路径。
- `hie` 的“自己或下级”、任务查看锚点、日志/评论继承的查看规则复用该原语；资源只提供锚点，不复制树算法。目录可见性、同部门关系、审核人身份本身不授予 hier。

### D3 任务查看、编辑与我的任务

- 有效人员 = 账号在职，且 `user.department_id == task.department_id` 或该用户是位于部门之上的创始人/管理员。离职、候选池普通人和无关部门人员不是有效负责人/关联人。
- 有效当前负责人与有效关联人各自提供人员锚点；所有有效人员锚点并集，再并上任务所属部门组织锚点，构成查看锚点。分页 `total`、日历、详情和单资源判断共用同一谓词。
- 编辑、关联/标签变更、重提、申请验收、删除及历史恢复等既有维护动作只可由当前 `responsible_user_id` 执行。审核人、部门负责人、创始人、管理员或关联人不会仅凭身份获得编辑。
- 关联人只查看；其他有效人员锚点的祖先可按 hier 查看，但无编辑。客户端携带 `responsible_user_id`、`department_id` 等只读字段时整单拒绝。
- “我的任务”= 当前我是 `responsible_user_id`，或我是当前有效 `task_user` 关联且按当前事实仍满足查看；历史失效关联和历史创建人身份不再入选；归档任务不进入普通总表。个人十大等既有 `task_user` 排序合同保持，不把负责人字段复制为关联行。
- 所有用户/资料/任务/关联/置顶读取 MUST 是纯读：删除 `RelationReadGate.reconcileBeforeRead` 及其在 `ProfileController`、`UserController`、`TaskController`、`TaskUserController`、`TaskPinController`、`UserTeamController` 的调用；读取不写关系、任务、通知，不触发顺延/对账。普通员工仍可读有效组织目录与用户单值 `departmentId/teamId` 摘要，但不返回完整 `departments`/`teams` 数组。

### D4 负责人有效性与自动顺延

- 任务逻辑删除等于经既有验收流程进入已完成，不是独立删除能力；完成不置删除标记、不使关联失效。已完成禁止编辑且负责人固定，之后离职或调岗仍按现有权限过滤，不因此变更负责人。
- 独立删除层必须完整退出：B 在本轮新的任务迁移中直接删除 `task.disabled`，并删除 Task 实体字段/方法、任务表 `disabled` 查询过滤、`findByIdAndDisabledFalse*` 旧方法名、`TaskService.disable` 与任务 DELETE 控制器。OpenAPI、生成客户端、前端删除动作、测试建表/fixture/种子同步清理，不保留别名或转接验收的兼容入口。
- 清理任务独立删除专用的 `RelationLifecycleService.disableTaskRelationsForTask` 调用链及 `TASK_DISABLE` 发布路径；完成不失效关联、不清空个人顺序。只删任务自己的 `disabled`，不删除 `task_user` 或其他实体用于各自业务的失效字段。历史迁移和既有审计/版本快照保持不可变，不用来恢复该运行时能力。

- 未完成且未归档任务在组织事实提交时检查负责人：用户不存在/非在职，或既不属于任务原部门又不高于该部门，即为失效。
- 失效时在同一事务把 `responsible_user_id` 替换为任务原部门的当前有效负责人；没有则创始人。候选人不选普通成员、关联人、旧创建人或无关分支负责人。
- 顺延只替换任务负责人字段，不新增 `task_user`、不删除已有关系、不改变展示顺序、不新增通知事件或审核轮次。负责人顺延不是组织任命，不改变用户部门/团队/角色或组织负责人槽，不生成组织任命/人事事件，也不递归触发第二轮顺延。
- 同部门换团队、从部门直属换团队、团队负责人/部门负责人任免但负责人仍属于原部门且未离开时，不顺延，只重算审核人与收件资格。
- 顺延仅可发生在待审核、已驳回、进行中、待验收等未完成且未归档状态；每次实际顺延在同一事务只追加一条不可变版本记录，不改写已有版本，不改状态、完成时间、内容、标签、关联或审核轮次。重复/并发修正未再次改变负责人时不追加版本，任一步失败连同新增版本整体回滚。待验收不因此开放人工编辑；已完成负责人固定，禁止顺延和编辑；归档跳过顺延，二者不因修正追加版本。
- 复职不恢复旧负责人；顺延到创始人后，之后任命的新部门负责人不会自动抢回。部门逻辑删除派生归档，普通 getter 不再返回该任务，因而不进入顺延或其他自动处理；历史 `responsible_user_id` 和原部门保留，即使其已失效。
- 负责人为空或引用不存在属于非法数据；只有未完成且未归档任务的离职/跨部门未顺延属于非法状态，已完成或归档保留失效负责人合法：数据库约束、写入校验和迁移检查阻断；普通读取不偷偷写库修复。

### D5 唯一审核人、自审与状态机

- 审核人每次操作时重新解析，输入是顺延后的当前负责人、任务部门和当前组织树。从负责人实际节点向上找最近的有效负责人组织节点：团队成员 → 团队负责人（空缺/离职跳过）→ 部门负责人（跳过）→ 创始人；部门直属成员 → 部门负责人 → 创始人；团队负责人 → 部门负责人 → 创始人；部门负责人 → 创始人。
- 候选人须在职且占据对应负责人槽位，排除负责人本人，不把普通成员、助理、关联人或审核缓存当审核人。管理员作为负责人时因与创始人同级不互为人员上级，没有更近负责人则创始人兜底；创始人负责人没有其他上级时由创始人兜底（允许本人）。
- 审核人解析、`canReview`、`reviewEligible` 和通知候选查询都是只读：只消费组织/人事写命令已经完成的负责人事实，不调用顺延写，也不修复脏数据；负责人仍非法时安全拒绝或明确报错。解析结果唯一。
- 状态转换只由状态机合法动作触发：创建、已驳回重提、进行中实际编辑、待审核实际编辑、进行中申请验收、待审核/待验收接受或驳回、冻结与归档，按 `backend--task` 矩阵。具体规则保持现有 delta：审核人==实际执行操作者才自审通过，否则进入/保持待审核；人事变化与顺延本身不自动通过、不新建轮次、不生成审核/验收事件。
- 审核/验收结果事务与任务状态、通知事件、收件关系同提交；失败整体回滚。

### D6 单值归属、负责人槽与命令接口

- `app_user.department_id`、`team_id` 是当前归属唯一权威；目标 schema 不建 `user_department`/`user_team`。团队非空时部门必须等于团队部门；部门清空时团队必须清空。
- 一个用户至多一个部门、一个团队、一个负责人槽（部门或团队合计）。部门负责人合法状态：在职、`department_id=dept`、`team_id` 为空；团队负责人合法状态：在职、`team_id=team`、`department_id=team.department_id`。
- 归属命令（唯一写入口）：
  - `PUT /api/users/{userId}/department`，body `{departmentId}`：目标状态固定为“部门直属普通栈”：`department_id=目标部门`、`team_id=NULL`、释放该用户全部部门/团队负责人槽、角色员工。即使目标部门与当前部门相同，只要仍有团队或负责人槽，本次就是真实降任/移动并触发修正；只有完整目标已成立才幂等 no-op。
  - `DELETE /api/users/{userId}/department`：清空部门与团队、释放全部负责人槽、回池、角色员工；完整目标已成立才幂等 no-op。
  - `PUT /api/users/{userId}/team`，body `{teamId}`：目标状态固定为“团队普通栈”：`team_id=目标团队`、`department_id=team.dept_id`、释放全部部门/团队负责人槽、角色员工。即使目标团队与当前团队相同，只要仍有负责人槽，本次就是真实降任并触发修正；完整目标已成立才幂等 no-op。
  - `DELETE /api/users/{userId}/team`：只清 `team_id`、保留部门、释放团队负责人槽，并按最终槽位派生角色；若原 team 为空且用户仍是部门负责人，no-op 保留部门槽与部门老总角色，不得误降任。
- 负责人命令（唯一写入口）：
  - `PUT /api/departments/{deptId}/leader`，body `{userId}`；`DELETE /api/departments/{deptId}/leader`。
  - `PUT /api/teams/{teamId}/leader`，body `{userId}`；`DELETE /api/teams/{teamId}/leader`。
  - 负责人命令释放目标组织旧负责人槽、被任命者原部门/团队负责人槽与不匹配归属，写新槽与派生角色；清空命令保留成员归属并派生员工。
- 普通栈移动与降任 MUST 是单条归属命令：UI 不得先 `DELETE .../leader` 再 `PUT department/team`，否则会产生半移动。归属命令只在完整目标状态已成立时 no-op；首次把同组织负责人拖入普通栈是真实降任，必须触发“组织事实 → 任务负责人顺延 → 审核重算 → 通知刷新”。
- 部门/团队创建与名称修改请求不再有 `leaderId`；携带返回 400。用户创建/更新请求不再接受部门/团队字段；携带返回 400。部门/团队命令请求只接受一个标识字段，其他字段整单拒绝。
- 任命同时校验源槽位与目标组织维护授权。合法调任必须释放原槽位、清理旧团队/旧归属后再写新槽位，角色按新槽派生；不能因“已有其他负责人槽位”或“当前部门不同”拒绝。部门老总调任团队长、团队负责人调任部门负责人均先释放旧槽。
- 普通成员栈、部门普通栈、用户池拖拽、移除成员、跨部门移动、离职、复职、团队停用和部门归档都必须在同一事务释放不再匹配的领导槽并把普通成员角色派生为员工。只清字段不释放槽位属于非法半写。
- 创始人、管理员不可进入部门/团队、不可任职负责人、不可离职；角色字段只读。合法在职普通人和现任负责人可被任命，不要求预先拥有目标角色。
- 锁序统一为：用户行（按 id 升序）→ 部门行（按 id 升序）→ 团队行（按 id 升序）→ 任务行（按 id 升序）。锁后重读数据库当前事实，不复用锁前一级缓存。组织归档使用同一锁序和同一修正器；并发冲突以回滚/重试收敛。
- 历史多部门、多团队、多槽、团队部门不一致属于迁移异常；迁移阻断并输出清单。普通读取不得自动择一或修复。

### D7 旧归属模型退役与一次性迁移

**原则**：旧表是模型退役，不是业务实体物理删除。导出到既有审计通道，异常逐项裁决，成功后才删表；运行时没有旧表、旧 API、旧字段、旧客户端或双写。前向一次性迁移不是运行时兼容。

1. **迁移前预检工具（Flyway 之前，失败即停）**：`pandora_server/scripts/legacy-affiliation-preflight.py` 连接目标库，只读统计 `user_department`/`user_team` 行、有效/失效行、每人部门/团队数、团队部门一致性、负责人槽匹配、任务创建人部门候选、任务唯一部门候选、通知行、任务版本；创建临时 `legacy_affiliation_decision`/`legacy_task_department_decision` 并写入异常候选，导出旧行到 `business_audit_log`。存在未裁决/`BLOCK` 时退出非零，禁止进入 Flyway。A 在 `Jenkinsfile` 增加 Flyway/应用启动前置 stage，执行同一预检命令；非零即终止发布。运维补齐裁决并重跑预检，预检退出 0 后才允许部署。
2. **审计导出与幂等**：预检工具每行旧归属写入 `business_audit_log`，目标/关联/动作/快照如下表；重跑按动作、目标、关联与旧行键检查已存在，避免重复审计；V49 只校验导出完整，不重复写。导出失败即中止。
3. **异常裁决**：临时裁决表结构为 `legacy_affiliation_decision`（user_id、source_department_id、source_team_id、decision、decided_by、decided_at、note）和 `legacy_task_department_decision`（task_id、candidate_department_id、decision、decided_by、decided_at、note）。每条异常必须有一条 `USE_*`/`CLEAR`/`BLOCK` 裁决；未裁决或 `BLOCK` 中止。裁决表只在迁移期存在，成功后删除。
4. **单值回填**：V49 在加列前重新校验预检裁决并读取裁决表，按裁决写 `app_user.department_id/team_id`；团队必须属于所选部门；释放/重建负责人槽与角色（部门负责人→部门老总，团队负责人→团队长，其他普通成员→员工；管理员/创始人保留）。多部门/多团队/无部门/团队不一致全部是异常，不自动择一；V49 发现裁决缺失/冲突即中止。
5. **任务回填**：V50 为每个任务确定唯一 `department_id`（创建人当时唯一部门、既有业务归属或 `legacy_task_department_decision` 裁决）；无唯一部门或裁决缺失中止。`responsible_user_id=creator_id`；仅未完成且未归档任务按 D4 校验顺延，已完成或归档任务保留历史负责人；无创始人可兜底时中止。`creator_id` 不参与新权限，但保留用于按历史创建人筛选。
6. **通知关系修正**：切换时按 D9 显式修正受影响的非归档任务与日志收件关系，只补齐新合格者缺失关系，当前资格由请求时的权限与细筛派生；保留 `readAt`、`deletedAt`、处理结果，归档任务跳过。通知不加资格列，不安排独立通知加列迁移。
7. **约束收紧**：V50 完成回填后收紧任务 `department_id/responsible_user_id` NOT NULL；合法外键/检查/索引及 `app_user` 单值字段索引。任何异常未清零不得加约束。
8. **旧表退役**：V52 在导出与裁决全部成功、约束通过后 `DROP TABLE user_department`、`DROP TABLE user_team`；删除临时裁决表。旧表历史只保留在 `business_audit_log`。
9. **DDL 失败与半模型**：MySQL DDL 非完全事务化；Flyway 失败即停止启动，启动时 `SchemaContractVerifier` 再校验新列存在、旧表不存在、旧契约未注册。任一项不满足拒绝开放；不提供降级读取、兼容开关或双写补偿。
10. **迁移分片与顺序**（单一文件写 owner）：A `V49__single_user_affiliation.sql`（校验裁决、加用户列、应用裁决）；B `V50__task_owner_department.sql`（任务归属列、直接删除 task.disabled、任务部门裁决、回填、约束）；A `V52__drop_legacy_affiliation.sql`（删旧表/临时表、最终校验）。C 提供通知关系显式修正能力，不新增资格列迁移；保留已规划版本号，不为补号引入空迁移。A 负责预检与最终删表，B/C 不得改 A 的迁移文件。
11. **审计动作**：新增 `AuditAction.LEGACY_AFFILIATION_EXPORT`，目标 `DEPARTMENT`/`TEAM`，关联 `USER`，`before_json/after_json` 只含 user/dept/team、旧状态、disabled、时间，不含敏感资料；系统迁移使用固定 actor `user_id=0`、`actor_name='数据迁移'`、`actor_position='SYSTEM'`，不伪造真实用户。`AuditLogItem` 原有 `actorUserId/actorName/actorPosition` 快照直接返回 0/数据迁移/SYSTEM，审计 UI 显示名称与职位、不按用户表反查，0 不参与登录、权限、组织、任务或离职；部门管理/职级权限不因系统 actor 扩展。测试见 `AuditTrailMysqlTest::systemMigrationActorRendered`。

迁移入口先识别阶段：空库在关闭应用期间先重放不可变 V1 至 V48，再预检并执行新迁移；目标 schema 已完成时只校验并退出成功。中断迁移按持久化导出审计、裁决与 Flyway 阶段幂等前向恢复；已删除旧表不重建，剩余步骤不重复导出，始终禁止半模型开放。

### D8 统一组织事实修正

- 所有实际组织写入口共用一个 `OrganizationFactCorrection` 端口（C 维护）：人员归属命令、部门/团队负责人命令、离职、复职、团队停用/删除、部门归档，以及任务创建/实际变更/关联/标签/状态变化。入口先写组织/任务事实，再调用同一修正器定位受影响资源；日志作者或历史有效评论者的人事变化也须刷新相关日志评论通知。
- 受影响集合按变化前后的用户、部门、团队、负责人槽位、任务原部门、当前负责人、当前审核人、既有通知关系定位，不做全库重算。普通任务 getter 先排除所属部门已删除的任务，归档 getter 不得供修正器调用；部门删除引起的人员变化仍可修正其他未归档资源。资源按 `targetType + targetId` 隔离、稳定排序并幂等处理；日志按作者、历史有效评论者及既有通知关系定位，沿用日志查看权限与事件候选，不套用任务负责人顺延或任务部门锚点。
- 修正顺序固定为：组织事实 → 任务负责人顺延（B 提供端口）→ 当前审核资格重算（B 提供端口）→ 通知收件关系刷新（C）。顺延或通知失败不得留下组织事实或任务字段半写；组织写入、顺延、任务关系和通知刷新在同一事务中提交。外部 SQL/不可控旁路不承诺同事务，只保证之后显式修正收敛。
- 修正不改变任务状态、完成时间、内容、关联、标签、审核轮次和已有版本；只有实际负责人顺延才按 D4 在同一事务追加一条不可变版本。D10 的归档任务在 repo 候选阶段即被排除，不进入上述修正。重复/并发触发按唯一键和行锁收敛，负责人未再次变化不追加版本。

### D9 请求式通知与收件关系

- 通知通过既有接口按请求读取，不是推送/推流，不为本轮新增平行查询接口、权限旁路或终端消息副本。“投递/收到/补投”只描述持久化收件关系建立或刷新后可被请求读取。
- 建立/刷新收件关系固定两步：第一步，以 `targetType + targetId` 调用资源共享权限做纯查看判断；第二步，只对查看通过者按事件类型做纯相关性细筛。通知模块不复制组织树、角色、查看或审核矩阵，细筛不授予资源权限。
- 事件候选：审核/验收请求仅当前唯一审核人；审核/验收结果当前 `responsible_user_id` + 有效关联人；任务评论当前负责人 + 有效关联人 + 该任务历史评论者；日志评论日志创建人 + 该日志历史评论者。既有新增关联事件只取本次合法新增关联人，同样先经过资源查看，不广播给全部可见者。
- `notification_user` 沿用既有多对多关系、`readAt` 和个人 `deletedAt`，不新增持久化资格字段。当前可见集合精确等于“目标当前查看 ∩ 事件候选 ∩ 在职 ∩ 本人存在且未个人删除的关系”。`readAt` 仅表示本人阅读状态，在当前可见集合中为空才统计未读。
- 结果不排除实际操作者，负责人本人执行自审时仍可请求读取一次结果；评论沿用排除本次作者规则，所有候选去重、在职且未个人删除。
- 刷新为新合格者补齐缺失关系；不合格者通过请求时的两步判断退出当前列表/未读/处理入口，不另存派生资格状态。不物理删除历史关系，不重置读态、个人删除、共享处理记录、结果、时间或轮次，不将权限失效混作个人删除。资格恢复不复活个人删除；不新建事件、不制造处理结果。
- 组织/人事变化刷新全部受影响既有事件，不要求新事件才刷新。部门归档任务由普通 getter 排除，不执行通知刷新、不创建事件、不补投历史通知，既有通知行和关系均不因归档改写；既有通知是否可读只由当前资源权限与事件候选决定，不提供归档通知脱敏例外或管理员自动访问。团队停用/删除按普通组织变化刷新，不归档部门任务。
- 列表、total、未读统计、详情、标读共用上述当前可见集合；分页和计数同源，未读另按本人 `readAt` 判断。请求不建立/恢复收件关系、不修改资格或读态、不顺延任务；标读使用既有显式写请求。处理动作额外要求开放轮次和当前唯一审核资格。结果与日志评论收件人无审核资格也可读取和标读。
- 完整删除旧失权后仍成功返回脱敏/中性详情、保留可读占位条目、凭历史收件行放行、从旧通知快照重建无权内容的分支及其旧测试断言。不保留兼容开关、旧端点回退或备用读取模式；无当前资格就排除或拒绝，历史只留库内事实。

### D10 归档、团队停用与用户生命周期

- 部门 `DELETE` 即逻辑删除/归档，不新增并行状态或物理删除。归档递归标记部门和下属团队失效，清空全部成员（含离职人员）的部门/团队字段与负责人槽，保留原任务 `department_id`、`status`、完成时间、内容、关联、评论、通知与版本。
- 任务已归档 ⇔ 所属部门已逻辑删除，这是唯一派生判据；不新增任务归档字段，不创建管理员 `task_user` 或归档来源。任务状态、负责人、关联及历史完全保留。普通 repo getter 的列表、详情、批量、计数、个人名单及自动处理候选统一排除归档任务；独立归档只读 getter 坚决只返回派生归档任务，先验证真实管理员身份，返回只读数据，不供普通写入、通知读取和任何自动工作使用；两类 getter 结果范围互斥。归档与并发任务写按同一一致性边界串行/重校验，不能以旧缓存继续写入。
- 团队停用/删除只清团队层：释放团队负责人槽、清全部成员（含离职人员）的团队字段，保留部门字段和部门任务；不归档部门、不改任务状态。团队停用/删除是普通组织变化，按新审核资格刷新既有通知的增补/失效，不新建事件或轮次；只有部门归档才跳历史补投。团队领导若仍属于部门，任务负责人不顺延，仅审核人重算。
- 离职：置 `DISABLED`，保留部门/团队字段，释放全部负责人槽，取消会话，触发任务顺延与通知刷新；任务关系和通知历史不删除。重复离职幂等清残留槽。
- 复职：恢复 `ENABLED`，清空部门/团队字段和残留负责人槽，角色回员工、回到用户池，不恢复旧任务负责人、旧组织或旧会话，不重置密码；使用原密码重新登录，忘记密码走现有重置流程，不新增复职凭据流程。只修正未归档资源，旧任务不顺延回去。保留而未显式移除的普通关联在重新满足当前权限后可直接生效；显式移除的关联不自动恢复；原负责人此前无普通关联时须当前负责人手动添加，添加不恢复负责人或编辑权。
- 新增人员默认员工；身份证重复创建按在岗/离职分别提示已有此人/请办理复职；更新查重排除本人；创始人、管理员不可离职、不可纳入组织。

### D11 前端

- 管理端组织页：左侧部门→团队可展开树，节点显示负责人槽、普通成员栈、下属团队；右侧用户池；拖入/拖出/回池调用归属命令。部门老总/团队长可合法调任，UI 明确“将释放原槽位”。负责人拖入同组织普通栈 MUST 只发一条 `PUT department/team`，不得先 DELETE leader；服务端原子释放原槽并落普通栈。创始人/管理员独立只读区；归档区仅管理员可见，按原树展示已删除部门及组织，任务置于部门级；只调用独立归档只读 getter，无写入口，不触发自动工作。
- 组织页读取：部门/团队列表 + 用户列表单值 `departmentId/teamId` + 负责人槽；不调用旧关系接口。成员分组、人数、人员查找全部由单值字段派生。
- 人员页：角色只读，不提供角色/权限组/部门/团队直接写表单；单值部门+可空团队+独立负责人槽展示；离职保留字段展示但不作为有效成员；复职清池；重复身份证提示与复职入口。
- 任务详情：显示只读所属部门和只读当前负责人；关联人只读展示，编辑/关联/标签/重提/申请验收/删除只给当前负责人；唯一审核人投影控制审核/验收；归档任务只读；无“转交负责人”控件。历史创建人可展示为创建记录，不因其显示而出现任何操作。
- 任务列表支持 `creatorId`（历史创建人）与 `responsibleUserId`（当前负责人）独立或组合筛选，筛选与状态、权限、分页和 total 同源，只收窄可见集合；不将查询参数视为禁止的写字段。任务总表“我的任务”按负责人或有效关联；归档任务不进普通列表、日历、首页、目标人员视图。团队停用不影响部门任务。
- 任务标签写入与重判也走当前负责人/当前审核人：标签变化按实际操作者是否审核人决定即时通过或待审核，日志 24 小时窗口和个人置顶/排序合同不变。
- 通知页只展示服务端当前有效收件集合；旧审核人移出，刷新不重置读态/删除/结果；归档不触发通知；已有通知沿用当前资源权限与事件候选，不另增脱敏访问或管理员特权。
- 管理端 shell 不恢复普通任务管理菜单、普通 `/tasks` 路由或任务管理页；唯一例外是管理员在组织归档树中只读查阅保留任务。该例外不新增任务导航、不授予非管理员、不改任务历史专属导航。
- 共享人员查找使用单值部门/团队与候选池真实位置，不调用旧关系接口；同页去重；组织维护页才提供拖拽。

### D12 契约、客户端与生成链退出计划

- 服务端 OpenAPI：`pandora_server/openapi.json` 删除 `userDepartmentRead/add/remove`、`members/addMember/removeMember/teams` 及旧 `UserDepartmentEntry`、`UserTeamRelationResponse`、`UserTeamMemberRequest`、`CreateUserDepartmentRequest` schema；新增 `PUT/DELETE /api/users/{userId}/department`、`PUT/DELETE /api/users/{userId}/team`、`PUT/DELETE /api/departments/{deptId}/leader`、`PUT/DELETE /api/teams/{teamId}/leader` 的 operation 与请求体；部门/团队创建/修改 schema 删除 `leaderId`；用户详情 schema 从 `departments/teams` 数组改为 `department/team` 单对象；用户摘要增加单值 `departmentId/teamId`；任务 schema 增加 `departmentId/creatorId/responsibleUserId`；列表支持 creatorId/responsibleUserId 查询条件；管理员归档只读查询与普通任务查询分离。
- 生成链：先由契约责任人 B 跑 `pandora_server/scripts/export-openapi.sh`，再跑 `scripts/generate-clients.sh` 同步 `pandora_actions/openapi/openapi.json`、`openapi.swagger.dart`、`openapi.swagger.g.dart`、`openapi.swagger.chopper.dart`、`openapi.enums.swagger.dart`、`openapi.metadata.swagger.dart`；A/C 只提供 DTO/operation，不直接手改生成文件。生成后必须不存在旧 operation、旧 DTO、旧路径。
- Web：`backend_organization_repository.dart` 删除 `apiUserDepartments*`、`apiTeamsTeamIdMembers*` 调用，改为部门/团队列表 + 用户列表单值字段 + 命令；`organization_models.dart` 从 `departmentIds` 集合改为单值 `departmentId/teamId`，删除多组织 API；`organization_controller.dart`/`organization_drafts.dart`/组织 widgets 删除 `leaderId` 负责人字段与旧关系调用，改为命令。
- APP/共享：`people_lookup_api_repository.dart` 删除 `apiUserDepartmentsGet`、`apiTeamsTeamIdMembersGet`、`apiUsersUserIdTeamsGet`，改为 `apiUsersGet` 单值字段分组与部门/团队列表；任务详情创建发送 `departmentId`，不发送负责人；通知/任务/日志调用只使用新 operation。`pandora_actions/test/shared/people_lookup_api_repository_test.dart`、`test/api_admin/organization/backend_organization_repository_test.dart`、`test/organization_contract_test.dart`、`test/api_field/task_detail_api_test.dart` 同步改断言。
- 任务/日志调用路径退出：任务侧 `TaskService`、`TaskPermission`、`TaskReviewPolicy`、`TaskReviewReopener`、`TaskUserService`、`TagService`、`TaskHistoryService`、`TaskVersionRecorder`、`TaskNotificationService` 全部改读单值组织事实与 `department_id/responsible_user_id`；日志侧 `JournalController.subordinates`、`JournalReader`、`JournalService`、`JournalAccess` 经 `UserFactsPort.subordinateIds`/组织事实读，A 重写 `UserFactsAdapter` 的 JPQL 为 `u.departmentId/u.teamId`，不得再出现 `UserTeam`/`UserDepartment`；C 的日志评论通知刷新也改用单值事实。`OrganizationJournalTagBoundaryTest`、`OrganizationSubordinateSqliteTest` 等测试同步改写，不保留旧表查询。
- 迁移工具：新增 `pandora_server/scripts/legacy-affiliation-preflight.py`（A，计划）在 Flyway 前导出旧行到 `business_audit_log`、创建临时裁决表并校验裁决；A 的 `V49`/`V52` 读取/清理裁决表。预检未通过时部署脚本退出非零，不得进入 Flyway。
- 旧模型消费者清理：按 `UserDepartment|UserTeam|user_department|user_team|apiUserDepartments|apiUsersUserIdTeams|apiTeamsTeamIdMembers|/api/user-departments|/api/users/{userId}/teams` 检查生产代码、OpenAPI、生成客户端、测试、种子和文档；按[分工建议](分工建议.md)删除、重写或重新生成对应消费者，仅保留不可变迁移与归档历史。
- 旧模型文件退役边界：
  - 删除：`schema/UserDepartment.java`、`schema/UserTeam.java`、`UserDepartment*Repository*`、`UserTeam*Repository*`、`UserDepartmentController`、`UserTeamController`、`CreateUserDepartmentRequest`、`UserDepartmentEntry`、`UserTeamMemberRequest`、`UserTeamRelationResponse`、`UserDepartmentService`、`UserTeamService`、`UserTeamPermission`、`UserDepartureRelationsAdapter`、`UserTeamMembershipAdapter`、旧测试中只测关系表的类。
  - 重写：`User.java`、`UserService`、`UserController`、`UserDtos`、`DepartmentService/Controller`、`TeamService/Controller`、`OrganizationAffiliationFacts`、`OrganizationModuleFacts`、`UserFactsAdapter`、`RelationLifecycleService`（拆为 B 任务关系与 C 通知刷新）、`Task*`、`Notification*`。
  - 生成：两份 OpenAPI 与 Dart 生成文件由 B 统一重新生成，禁止手改。
- 旧种子/schema：`V14__user_department.sql`、`V18__user_team.sql`、`V15__organization_user_ids_bigint.sql`、`V25__utc_instant_millis.sql`、`V7__business_schema.sql` 是已执行迁移，保持不改写；旧表由新迁移 `V52__drop_legacy_affiliation.sql` 删除。五份种子/schema `V2__role_permissions.sql`、`V5__goal_home.sql`、`V24__task_home.sql`、`V26__task_user_foreign_keys.sql`、`V33__audit_permission.sql` 同样保持不可变；任务矩阵、审计动作或 task_user 约束变化写入新的前向迁移。当前种子工具中若有旧表插入，删除或改写为新单值字段；当前测试 fixture 不得再创建旧表。
- 数据访问标准：`standard--backend-data-access` 的「一个表一个文件」MUST 删除 `user_department`/`user_team`/`journal_task` 失效示例，保留 `task_user` 作为当前关联表；既有迁移保持不可变，新迁移 V52 前向删表。由 B 扩展 `TaskSchemaContractTest` 检查。
- 主规格同步：各能力负责人同时清理目标主规格的 Purpose、边界与依赖中的旧多组织、关系表和权限表述；共享规格由 B 合并 A/C 提供的段落，具体职责见[分工建议](分工建议.md)。

### D13 数据迁移与异常细则

1. 预检：`legacy-affiliation-preflight.py` 在 Flyway 前统计用户有效部门/团队/负责人槽数、部门/团队一致性、任务创建人归属、任务部门候选、既有关系、通知行、任务版本；导出审计并创建裁决表，未裁决/`BLOCK` 退出非零。
2. 加列：`app_user.department_id/team_id`（可空）、`task.department_id/responsible_user_id`（过渡可空）；通知不新增资格字段。旧表仅作为迁移输入，导出/裁决完成后由 V52 删除，运行时不读取。
3. 导出：`user_department`/`user_team` 全量行（含 DISABLED/disabled）写 `business_audit_log`；不导出敏感资料。
4. 裁决：多部门/多团队/无部门/团队部门不一致/负责人槽不匹配/任务无唯一部门逐项进入临时裁决表；`USE_DEPARTMENT`/`USE_TEAM`/`CLEAR`/`BLOCK` 必须明确；未裁决或 BLOCK 中止。
5. 回填：用户单值字段按裁决；任务部门按裁决/唯一候选；`responsible_user_id=creator_id`，仅未完成且未归档任务按 D4 顺延；已完成或归档任务保留历史负责人；无创始人兜底中止。
6. 收紧：任务列 NOT NULL、检查/索引；用户单值索引。异常未清零不加约束。
7. 通知：非归档任务与日志通知按 D9 有界重算；归档跳过；保留读态、个人删除、处理结果。
8. 删表：先删临时裁决表，再 `DROP TABLE user_department`/`user_team`；失败则应用不开放。迁移可重复执行，重复执行不重复审计/不重复回填。
9. 版本：任务版本记录 `department_id/creator_id/responsible_user_id/status`；实际负责人顺延在同一事务只追加一条不可变版本，已有版本不改写，幂等修正不重复追加。旧版本缺字段保持未知，恢复只使用可编辑内容，不反向覆盖当前归属/状态/创建人/负责人。
10. 切流：读取不自动修复历史脏数据；修正只走明确事务。启动检查旧表不存在、新列存在、旧路由未注册。

### D14 测试策略与非法状态

- 复用现有测试类扩展，不新建 Batch。后端任务/负责人顺延：`TaskPermissionTest`、`TaskReviewTest`、`TaskServiceTest`、`TaskEditReviewMysqlTest`、`TaskCloseContractTest`、`TaskAutomaticApprovalNotificationTest`、`TaskSchemaContractTest`、`FeatTaskMigrationMysqlTest`、`TaskHistoryMysqlTest`、`TagServiceTest`；组织：`OrganizationInvariantConcurrencySqliteTest`、`OrganizationConcurrencyMysqlTest`、`OrganizationBusinessIntegrationTest`、`UserAffiliationSqliteTest`、`UserDepartureCascadeSqliteTest`、`DepartmentServiceTest`、`TeamServiceTest`；通知：`NotificationMysqlTest`、`TaskNotificationServiceTest`、`NoEligibleProcessorNotificationMysqlTest`；历史：`TaskHistoryMysqlTest`；前端既有组织/人员/任务/通知/管理端 shell 测试文件。
- 短精准非法状态/退役负测（计划方法，不声称已实现）：
  - 旧表不存在/旧模型查询失败：`FeatTaskMigrationMysqlTest::legacyAffiliationTablesAbsent`、`OrganizationBusinessIntegrationTest::legacyRelationQueriesFailClosed`。
  - 旧端点不可用：`OrganizationBusinessIntegrationTest::oldAffiliationEndpointsReturn404`、`organization_contract_test.dart::noLegacyAffiliationOperations`。
  - 旧载荷拒绝：`UserControllerTest::affiliationFieldsRejected`、`TaskWriteValidationHttpTest::legacyOwnerAndDepartmentFieldsRejected`、`backend_organization_repository_test.dart::noLegacyLeaderOrRelationPayload`。
  - 无双写/查 fallback：`UserAffiliationSqliteTest::commandsWriteOnlyUserColumns`、`people_lookup_api_repository_test.dart::loadsSingleAffiliationWithoutLegacyApis`。
  - 迁移冲突中止：`FeatTaskMigrationMysqlTest::multipleLegacyDepartmentsAbortWithoutDecision`、`TaskSchemaContractTest::halfModelStartupRejected`。
  - 所有 client 新端点：`organization_contract_test.dart::generatedClientOnlyNewAffiliationOperations`、`task_detail_api_test.dart::createUsesDepartmentIdOnly`。
  - 后端根选择部门：`TaskWriteValidationHttpTest::rootMustChooseValidDepartment`、`TaskApiTest::rootCreateRequiresDepartment`。
  - 预检/Jenkins 门禁：`FeatTaskMigrationMysqlTest::preflightAbortsBeforeFlyway`、`FeatTaskMigrationMysqlTest::preflightRerunDoesNotDuplicateAudit`；`Jenkinsfile` 前置 stage 失败不启动应用。
  - 并发/降任/读副作用：`UserAffiliationSqliteTest::departmentLeaderSameOrgDemotion`、`TeamServiceTest::teamLeaderSameOrgDemotion`、`UserAffiliationSqliteTest::deleteTeamLeavesDepartmentLeader`、`UserControllerTest::readsHaveNoSideEffects`。
  - 数据访问：`TaskSchemaContractTest::activeTablesHaveEntityAndRepository` 检查当前表一表一文件及旧实体、仓储已删除。
  - 审计系统 actor：`AuditTrailMysqlTest::systemMigrationActorRendered`（0/数据迁移/SYSTEM，不反查用户）。
- 每个非空部门/团队负责人、每个任务负责人非空、部门固定、通知集合交集都应有可断言的数据库/响应结果。区分非法输入拒绝、合法移动自动修正、历史脏数据阻断迁移；读取只验证不落库。测试计划给出具体文件、方法或明确未实现标记，不声称已运行或通过。

## Risks / Trade-offs

- **BREAKING**：历史创建人不再拥有任务维护、查看或结果通知权；唯一维护主体使旧 Web/管理员代办流程不可用，这是明确取舍。
- 自动顺延与通知刷新在同一事务内，组织写事务变大；通过受影响集合、稳定锁序、唯一键和幂等降低锁竞争，极端并发以重试/回滚保证不半写。
- 旧表 DROP 不可逆；因此先导出审计、逐项裁决、启动校验、迁移失败停止。运维必须接受“异常未清零则不上线”，不能用空值、任选一条或旧表兼容绕过。
- 唯一负责人和归档只读使部分旧流程不可用；不用“审核即查看”或关联人编辑补洞。
- 通知历史行与任务版本会持续增长；按索引与有界受影响集合查询，归档不补投避免历史放大。
- 旧任务历史恢复只保留管理员专用并受当前负责人约束；非当前负责人的管理员只能读。恢复只写可编辑内容与可选关系，不从旧版本覆盖当前部门、创建人、负责人、状态或完成时间，审核/通知仍按现行状态机原子执行。
- 契约重新生成会触及两份 OpenAPI 与全部 Dart 生成文件；必须由契约责任人一次性生成并全量核对，禁止多人并行手改同一生成文件。
