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
- `task_user` 只表达普通任务关联；负责人顺延只写任务负责人，不写 `task_user`。归档不新增管理员关系、来源字段或任务归档标记；本轮归档生命周期写例外是部门归档事务清空该部门任务 `display_order`，保留关系行、disabled、任务和历史；既有手工名单替换/显式解除关联的正常清 order 路径不变。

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
- “我的任务”= 当前我是 `responsible_user_id`，或我是当前有效 `task_user` 关联且按当前事实仍满足查看；历史失效关联和历史创建人身份不再入选；归档任务不进入普通总表。个人十大等既有 `task_user` 排序合同保持，不把负责人字段复制为关联行；部门归档是部门归档生命周期清理的唯一清序路径，释放 1..10 全局唯一槽位，关系行/disabled 保留；既有手工名单替换/显式解除关联仍可清 order。
- 所有用户/资料/任务/关联/置顶读取 MUST 是纯读：删除 `RelationReadGate.reconcileBeforeRead` 及其在 `ProfileController`、`UserController`、`TaskController`、`TaskUserController`、`TaskPinController`、`UserTeamController` 的调用；读取不写关系、任务、通知，不触发顺延/对账。普通员工仍可读有效组织目录与用户单值 `departmentId/teamId` 摘要，但不返回完整 `departments`/`teams` 数组。

### D4 负责人有效性与自动顺延

- 任务逻辑删除等于经既有验收流程进入已完成，不是独立删除能力；完成不置删除标记、不使关联失效。已完成禁止编辑且负责人固定，之后离职或调岗仍按现有权限过滤，不因此变更负责人。
- 独立删除层必须完整退出：B 在本轮新的任务迁移中直接删除 `task.disabled`，并删除 Task 实体字段/方法、任务表 `disabled` 查询过滤、`findByIdAndDisabledFalse*` 旧方法名、`TaskService.disable` 与任务 DELETE 控制器。OpenAPI、生成客户端、前端删除动作、测试建表/fixture/种子同步清理，不保留别名或转接验收的兼容入口。
- 清理任务独立删除专用的 `RelationLifecycleService.disableTaskRelationsForTask` 调用链及 `TASK_DISABLE` 发布路径；完成不失效关联、不清空个人顺序；仅部门归档写事务清空本部门任务个人顺序。只删任务自己的 `disabled`，不删除 `task_user` 或其他实体用于各自业务的失效字段。历史迁移和既有审计/版本快照保持不可变，不用来恢复该运行时能力。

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

### D7 旧归属模型退役与一次性迁移

5. **任务回填**：V50 为每个任务确定唯一 `department_id`（创建人当时唯一部门、既有业务归属或 `legacy_task_department_decision` 裁决）；无唯一部门或裁决缺失中止。`responsible_user_id=creator_id`；仅未完成且未归档任务按 D4 校验顺延，已完成或归档任务保留历史负责人；无创始人可兜底时中止。`creator_id` 不参与新权限，但保留用于按历史创建人筛选。

7. **约束收紧**：V50 完成回填后收紧任务 `department_id/responsible_user_id` NOT NULL；合法外键/检查/索引及 `app_user` 单值字段索引。任何异常未清零不得加约束。

10. **迁移分片与顺序**（单一文件写 owner）：A `V49__single_user_affiliation.sql`（校验裁决、加用户列、应用裁决）；B `V50__task_owner_department.sql`（任务归属列、直接删除 task.disabled、任务部门裁决、回填、约束）；A `V52__drop_legacy_affiliation.sql`（删旧表/临时表、最终校验）。C 提供通知关系显式修正能力，不新增资格列迁移；保留已规划版本号，不为补号引入空迁移。A 负责预检与最终删表，B/C 不得改 A 的迁移文件。

### D10 归档、团队停用与用户生命周期

- 任务已归档 ⇔ 所属部门已逻辑删除，这是唯一派生判据；不新增任务归档字段，不创建管理员 `task_user` 或归档来源。任务状态、负责人、关联行、disabled 及历史保留；部门归档事务仅清空本部门任务的全部非空 `task_user.display_order`，释放全局 1..10 槽位，保留 `uk_task_user_display_order` 索引，不新增字段或读修复。普通 repo getter 的列表、详情、批量、计数、个人名单及自动处理候选统一排除归档任务；独立归档只读 getter 坚决只返回派生归档任务，先验证真实管理员身份，返回只读数据，不供普通写入、通知读取和任何自动工作使用；两类 getter 结果范围互斥。归档与并发任务写按同一一致性边界串行/重校验，不能以旧缓存继续写入。

### D11 前端

- 任务标签写入与重判也走当前负责人/当前审核人：标签变化按实际操作者是否审核人决定即时通过或待审核，日志 24 小时窗口和个人置顶/排序合同不变。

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

2. 加列：`app_user.department_id/team_id`（可空）、`task.department_id/responsible_user_id`（过渡可空）；通知不新增资格字段。旧表仅作为迁移输入，导出/裁决完成后由 V52 删除，运行时不读取。

5. 回填：用户单值字段按裁决；任务部门按裁决/唯一候选；`responsible_user_id=creator_id`，仅未完成且未归档任务按 D4 顺延；已完成或归档任务保留历史负责人；无创始人兜底中止。
6. 收紧：任务列 NOT NULL、检查/索引；用户单值索引。异常未清零不加约束。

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

- 唯一负责人和归档只读使部分旧流程不可用；不用“审核即查看”或关联人编辑补洞。
- 通知历史行与任务版本会持续增长；按索引与有界受影响集合查询，归档不补投避免历史放大。
- 旧任务历史恢复只保留管理员专用并受当前负责人约束；非当前负责人的管理员只能读。恢复只写可编辑内容与可选关系，不从旧版本覆盖当前部门、创建人、负责人、状态或完成时间，审核/通知仍按现行状态机原子执行。
- 契约重新生成会触及两份 OpenAPI 与全部 Dart 生成文件；必须由契约责任人一次性生成并全量核对，禁止多人并行手改同一生成文件。
