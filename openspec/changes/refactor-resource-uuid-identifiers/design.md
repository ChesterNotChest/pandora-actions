# Design

## Context

当前目标 schema 恰好 31 张业务/关系表（以 `TaskSchemaContractTest` 的 31 表清单为准）：`department/team/app_user/task/task_user/notification/notification_user/task_pin/task_version/task_handover_request/tag_target/comment/business_audit_log/auth_session/ai_report/ai_report_attempt/customer/membership/customer_membership/customer_user/customer_task/employee_contract/goal/goal_home/goal_home_slot/journal/daily_item/task_home/task_home_slot/role_permission/tag`。其中 25 张直接含客户/任务/用户引用或本身就是这三类资源，6 张不含：`membership`（会员定义自身 id 保持数值）、`goal_home`、`goal_home_slot`（goal 自身 id 不变）、`task_home`、`role_permission`、`tag`（tag 自身 id 不变）。

现有实现全程 Long：控制器 `@PathVariable long`、DTO `long/Long`、实体 `Long`、仓储 JPQL `long` 参数、`Map<Long,...>`/`Set<Long>`、JWT 不存在（会话是不透明随机令牌，`auth_session.user_id` 是会话主体）、APP 大量 `int.tryParse` 与 `int` 模型、生成客户端字段为 int。B 的最终 `customer_membership` 是四列多对多当前关系（`id`、`customer_id`、`membership_id`、`updated_at`，`membership_id` 与关系 `id` 保持数值）。A/B/C SHALL 先合入；A 的可选 `customerIds` 先按 A 自身合同落地，C 只依赖 A 的共享明暗 API；UUID 最后合入并消费 A/B/C 的最新契约，V62 的迁移前置条件与 proposal 一致。

## Goals / Non-Goals

**Goals:**

- 三类资源在真实 PK/FK、Java、API、路由、JSON、缓存/MapKey、会话主体、批量筛选与权限集合中统一为完整 UUID。
- 31 表逐表明确哪些列改、哪些列保持数值；多态 target 有精确的字符串编解码与校验规则。
- CHAR(36) + `java.util.UUID` 的单一实现，不用 displayUid 旁路，不保留 Long 兼容解析。
- 前向迁移直接丢弃受影响的假数据；固定行、权限种子和无关实体自身 ID 保留。
- APP/Web 统一短前缀+完整复制，日志/通知按资源类型显示，短前缀绝不用于定位。
- 测试可定位到 schema、API、权限、会话、路由、显示与迁移。

**Non-Goals:**

- 不改 department/team/membership/goal/journal/comment/notification/合同等实体自身 ID 类型。
- 不实现、不部署、不提交、不改 CI；不写 review/tasks；不创建 checks/scripts/PNG。
- 不做 JWT 改造（仓库没有 JWT）；不引入短期双读、旧 ID 映射、备份表或兼容路由。
- 不迁移公共 OSS 对象本身；不复用旧数字头像/合同 Key。

## Decisions

### D1 类型与生成：CHAR(36) + java.util.UUID

- UUID 列统一 `CHAR(36) CHARACTER SET ascii COLLATE ascii_bin`，主键非空，引用列保留各自原可空性；系统审计操作者按 D6 明确允许 NULL。保存规范小写 `8-4-4-4-12`。Java 统一 `java.util.UUID`。项目实际使用 Hibernate ORM 7.4.5.Final（本地 `hibernate-core-7.4.5.Final.jar` 已核对存在 `org.hibernate.annotations.JdbcTypeCode`、`org.hibernate.type.SqlTypes.CHAR/UUID`、`org.hibernate.annotations.UuidGenerator`），因此**不使用** `AttributeConverter`：所有 UUID 字段（含 `@Id`）标注 Hibernate `@JdbcTypeCode(SqlTypes.CHAR)` 与 `CHAR(36) CHARACTER SET ascii COLLATE ascii_bin` 列定义；三张主表 `app_user.user_id/customer.id/task.id` 使用 `@GeneratedValue(strategy = GenerationType.UUID)`。启动/映射测试逐字段断言 UUID 与 CHAR 双向往返（见 D10），不能只断言列名。不建数据库默认值、不硬编码 1/2。
- 选 CHAR(36) 而不是 BINARY(16)：路由/JSON/日志/审计天然是字符串，CHAR 与 Java/生成客户端/多态字符串一致；以 `ascii_bin` 固定 36 字节，不是 utf8mb4 的 144 字节。复合索引包括 `customer_user(customer_id,user_id)` 72 字节、`task_user(task_id,user_id,display_order)` 约 80 字节、`employee_contract(user_id,disabled_at,starts_on,ends_on,contract_id)` 约 70 字节、多态 `target_id` 64 字节加类型列；交接重试索引还含原有 128 字符幂等键。这些长度均在 InnoDB 3072 字节上限内，无需前缀索引。BINARY(16) 的节省不值得引入另一套编解码和不可读 SQL。
- UUID 只用于三类资源；`membership.id`、`customer_membership.id/membership_id`、`goal.id`、`journal.id`、`comment.comment_id`、`notification.id`、`employee_contract.contract_id` 等保持既有数值类型与生成方式。

### D2 31 表逐列清单

| # | 表 | 改为 UUID 的列 | 保持数值/不动的列 |
|---|---|---|---|
| 1 | department | `leader_id` → CHAR(36) | `dept_id` INT、名称/状态/时间 |
| 2 | team | `leader_id` → CHAR(36) | `team_id`、`dept_id` INT、其余 |
| 3 | app_user | `user_id`（PK）→ UUID，移除 AUTO_INCREMENT | `department_id/team_id` INT；username/密码/资料/状态 |
| 4 | task | `id`（PK）、`creator_id`、`responsible_user_id` → UUID | `department_id` INT、`active_request_notification_id` BIGINT、其余 |
| 5 | task_user | `task_id`、`user_id` → UUID | `id`、`display_order`、`disabled` |
| 6 | notification | `target_id` → VARCHAR(64) 多态；`actor_id`、`processed_by` → UUID | `id`、`request_notification_id`、`handover_request_id`、`comment_id` BIGINT；target_type/快照 |
| 7 | notification_user | `user_id` → UUID | `id`、`notification_id` BIGINT、`read_at`/`deleted_at`/delivered_at |
| 8 | task_pin | `user_id`、`task_id` → UUID | `id` |
| 9 | task_version | `task_id`、`actor_user_id` → UUID | `id`、`version_no`、`source_version_id` BIGINT、快照 JSON（新写 UUID 字符串） |
| 10 | task_handover_request | `task_id`、`applicant_id`、`target_responsible_user_id`、`reviewer_id` → UUID；`pending_task_id` 生成列 → CHAR(36) | `id`、`notification_id` BIGINT、idempotency/status/时间 |
| 11 | tag_target | `target_id` → VARCHAR(64) 多态 | `id`、`tag_id` BIGINT、target_type/selection_order/disabled |
| 12 | comment | `creator_id` → UUID；`target_id` → VARCHAR(64) 多态 | `comment_id` BIGINT、target_type/正文/时间/disabled |
| 13 | business_audit_log | `actor_user_id` → nullable UUID（SYSTEM 主体为 NULL）；`target_id`、`related_id` → VARCHAR(64) 多态 | `id` BIGINT、action/target_type/related_type/快照/时间 |
| 14 | auth_session | `user_id` → UUID | token_digest PK、refresh/revoked/时间 |
| 15 | ai_report | `holder_id` → UUID | `report_id` BIGINT、日期/JSON/source_digest |
| 16 | ai_report_attempt | `holder_id` → UUID | `attempt_id` BIGINT、日期/token/状态 |
| 17 | customer | `id`（PK）→ UUID，移除 AUTO_INCREMENT | 其余字段、时间 |
| 18 | membership | 无 | `id` BIGINT、名称/权益/时间 |
| 19 | customer_membership（B 最终）| `customer_id` → UUID | `id`、`membership_id` BIGINT、`updated_at`；无合同/日期/创建/停用 |
| 20 | customer_user | `customer_id`、`user_id`、`granted_by` → UUID | `id` BIGINT、四项 bool、created/updated/`disabled_at` |
| 21 | customer_task | `customer_id`、`task_id`、`bound_by` → UUID | `id` BIGINT、bound_at/`disabled_at` |
| 22 | employee_contract | `user_id` → UUID | `contract_id` BIGINT、编号/日期/Key/`disabled_at` |
| 23 | goal | `creator_id` → UUID | `id` BIGINT、内容/状态/时间 |
| 24 | goal_home | 无 | `id/revision/disabled` |
| 25 | goal_home_slot | 无 | `position`、`goal_id`（goal 自身 id 不改） |
| 26 | journal | `creator_id` → UUID | `id` BIGINT、业务日/内容/时间 |
| 27 | daily_item | `owner_id` → UUID | `id` BIGINT、内容/时间/disabled |
| 28 | task_home | 无 | `id/revision/disabled` |
| 29 | task_home_slot | `task_id` → UUID | `position/displayed/disabled` |
| 30 | role_permission | 无 | 全部；资源标签/矩阵不变 |
| 31 | tag | 无 | `tag_id` BIGINT、内容/颜色/disabled |

**改列可空性矩阵：** D2 中所有改列必须显式写出 NULL/NOT NULL。允许 NULL 的完整清单是 `department.leader_id`、`team.leader_id`、`notification.processed_by`、`task_handover_request.reviewer_id`、`task_handover_request.pending_task_id`（生成表达式可为 NULL）、`business_audit_log.actor_user_id/target_id/related_id`、`task_home_slot.task_id`。除该清单外，D2 中所有改列均为 NOT NULL（含三张主键、task.creator_id/responsible_user_id、task_user、customer_user、customer_task、task_version、employee_contract 的列）。SYSTEM actor 是本次新增允许 NULL，其余保持原可空性；不是按 MySQL MODIFY 默认值推断。

退役的 `user_department`/`user_team` 不在 31 表目标内，不恢复、不迁移。`task_version` 的 JSON 快照由 codec 统一写 UUID 字符串；旧快照随受影响表清空。

### D3 多态 target 编解码

- 规则：`USER/TASK/CUSTOMER` → 规范 UUID；`DEPARTMENT/TEAM/GOAL/GOAL_HOME/JOURNAL/TAG/COMMENT/MEMBERSHIP/CUSTOMER_USER/EMPLOYEE_CONTRACT` → 无前导零正整数（十进制字符串）；`GOAL_HOME` 可空；`related_type` 仅允许既有的 `USER/TAG/TASK/JOURNAL`，其中 USER/TASK 为 UUID，TAG/JOURNAL 为数值。`CUSTOMER_USER` 的目标是关系行数值 id，沿用现行审计合同，不误转 UUID。
- 新增共享 `ResourceRefCodec`：`encodeUuid` 用 `uuid.toString()`；`encodeNumeric` 拒绝 `<=0`；`decode(kind, raw)` 对 UUID 类型要求 `UUID.fromString(raw).toString().equals(raw)`（拒绝大写/非规范/32 位无连字符），对数值类型要求 `^[1-9][0-9]*$` 且 `Long.parseLong` 成功。未知类型、空值、越界、类型与格式错配都抛 HTTP 400 `VALIDATION_FAILED`；绝不把数值资源 `UUID.fromString`，也不把 UUID 资源 `Long.parseLong`。
- 表列：`comment.target_id`、`tag_target.target_id`、`notification.target_id`、`business_audit_log.target_id/related_id` 统一 `VARCHAR(64) CHARACTER SET ascii COLLATE ascii_bin`。`notification` 当前 target_type 为 TASK/JOURNAL；`comment`/`tag_target` 为 TASK/JOURNAL；审计 target 覆盖 B 后的既有类型（CUSTOMER_MEMBERSHIP 已由 B 删除）。
- DTO：`CommentWrite.targetId`、`CommentView.targetId`、`NotificationDtos.targetId`、`AuditLogItem.targetId/relatedId` 改为 String；`TagTarget.targetId`、`Comment.targetId`、`Notification.targetId`、`BusinessAuditLog.targetId/relatedId` 改 String。写入先由 `TargetType`/`AuditTargetType` 解析出 kind，再调用 codec；读取按类型解码，响应保持字符串。列表/详情只展示，不把字符串再转 Long 后回写。
- 数据库可选 CHECK 只作第二道防线；应用层统一错误映射优先。索引 `(target_type,target_id,...)` 使用 64 字符列，长度安全。

### D4 API、路由与生成契约

- 控制器：所有三类 ID 的 `@PathVariable long/Long` → `UUID`；查询参数 `creatorId/responsibleUserId/holderId/creatorId` 等 → `UUID`；批量 `List<Long>`/`Set<Long>` → `List<UUID>`/`Set<UUID>`。**不能只依赖 Spring 默认 `UUID.fromString`**：新增共享严格解析 `CanonicalUuid`（只接受 `8-4-4-4-12` 小写；拒绝大写、32 位无连字符、`1-1-1-1-1` 等短分段、花括号、空白），并以 `Converter<String,UUID>` 覆盖路径/查询参数、以 Jackson `ValueDeserializer<UUID>` 覆盖 JSON 请求体（含 List/Set 元素）；批量查询数组同样经该 Converter。非法 UUID 统一 400 `VALIDATION_FAILED`，格式合法但资源不存在统一 404 `NOT_FOUND`，无权 403，三者在集合/详情/批量筛选一致。`ResourceUuidApiContractTest` 必须分别覆盖 path/query/JSON/batch 四种入口的 canonical 拒绝（见 D10）。
- DTO：`CustomerDtos.Summary/Detail id`、`CustomerUserView.id/userId/grantedBy`、`Task*` 的 id/creator/responsible/assignee/target、`UserDtos` 的 userId、`AuthDtos.AuthUser.userId`、`EmployeeContractDtos.userId`、`NotificationDtos.processedBy`、`TaskHistoryDtos` 的 person/task/actor、`ReportView.holderId` 等改 `UUID`；`CustomerUserView.id`、`CustomerMembershipService` 的 relationId 等非三类资源 ID 保持 Long。
- OpenAPI：UUID 字段自动为 `string + format: uuid`；`@Schema(format="uuid")` 只用于显式 String 字段（如多态 target 的 UUID 分支不标 format，因为同字段也承载数值）。生成客户端字段为 String；`openapi.json`、`openapi.swagger.dart/.g.dart/.chopper.dart` 由现有导出/生成链路整体重生成，不手改。
- `CustomerUpdatePatch` 无 ID；`customer_update_patch` 不需改。A 的 `customerIds` 批量筛选在本变更后为 `UUID[]`，服务端 `Set<UUID>`/`List<UUID>`。
- 不保留旧数字路由别名、Long 解析 fallback、`/{id:\\d+}` 双路由或旧客户端兼容。数值/短前缀/非 UUID 字符串统一 400；合法 UUID 未找到统一 404；无权 403。

### D5 实体、仓储、服务与查询

- **实体**：`User/Customer/Task` 主键 `UUID` + UUID 生成；`CustomerUser/CustomerTask/CustomerMembership 的 customerId、userId、grantedBy、taskId` 改 UUID；`Department/Team.leaderId` UUID；`TaskUser/TaskVersion/TaskHandoverRequest/TaskPin/TaskHomeSlot` 的 task/user 引用 UUID；`Comment` creator UUID、targetId String；`TagTarget.targetId` String；`Notification` targetId String、actor/processed UUID；`NotificationUser.userId` UUID；`BusinessAuditLog` actor UUID、target/related String；`Goal.creatorId`、`Journal.creatorId`、`DailyItem.ownerId`、`AIReport.holderId`、`AIReportAttempt.holderId`、`AuthSession.userId`、`EmployeeContract.userId` UUID。`Membership/GoalHome/GoalHomeSlot/TaskHome/RolePermission/Tag` 不动。
- **仓储**：所有 `Repository<Entity, Long>` 的三类资源仓储改 `Repository<Entity, UUID>`；所有 `findById/lockById/findBy...` 参数和返回 Optional 改 UUID；JPQL 构造投影的参数改 UUID；原生 SQL 绑定改 UUID。`CustomerRepository.searchPage`、`findAuthorizedCandidates`、`findTaskCustomers`；`TaskRepository` 的搜索/排序/看板/归档；`TaskUserRepository` 的 `task_id/user_id`；`TaskVersionRepository`；`TaskHandoverRepository`；`CommentRepository`；`TagTargetRepository`；`NotificationRepository`；`BusinessAuditLogRepository`；`UserRepository` 的 `findByIdInAndStatus`、用户表查询；`OrganizationHierarchy`/`UserFactsAdapter` 全部改 UUID。任何 `Long.parseLong(userId/taskId/customerId)` 删除。
- **权限集合**：`PermissionEvaluator.UserFact.id`、`UserFactsPort.idsWithRoles/subordinateIds`、`UserTaskActorFacts`、`TaskPermission.activeAssigneeIds/viewScope`、`TaskViewScope` 的 actor/self 集合、`JournalAccess`、`OrganizationHierarchy` 的 `Set<Long>` 全部改 `UUID`/`Set<UUID>`。`self` 锚点、hie 祖先路径、`isAncestorOrSelf`、任务当前负责人/审核人集合都不做数字比较。
- **缓存/MapKey**：后端所有 `Map<Long,...>`/`Set<Long>`/`List<Long>`/`Optional<Long>` 中承载三类 ID 的改 UUID（例如姓名 Map、授权快照、任务关联、通知候选、报告持有者）；`Map<Long,Membership>` 等 membership/goal/journal 自身 ID 继续 Long。前端同类缓存改 `Map<String,...>`/`Set<String>`。
- **排序**：`ORDER BY ... id` 的 UUID 字典序是稳定但非时间序；保留既有业务时间列/版本号作第一排序，UUID 仅并列兜底。明确更新：客户列表 `name,id`；客户当前关系 `updated_at DESC,id DESC`（id 仍数值）；客户授权 `userId,id`（UUID 字典序，测试不再假设 numeric）；任务列表保持既有时间/状态排序 + UUID 兜底；任务历史按 version_no；通知/审计自身 id 仍 BIGINT。不得新增“按自增顺序”假设。
- **锁序**：`TaskWriteDepartmentLock`、客户/成员/任务行锁的 UUID 参数只改类型，不加/减锁；UUID 生成在插入前，不依赖数据库自增锁。
- **头像/合同 Key**：`AvatarObjectKeys` 的 `newKey/url/isOwnedBy/userId` 从 long 改 UUID，Key 中出现 UUID；`EmployeeContractCleanupService` 与附件 receipt 中的 userId 改 UUID。旧数字 Key 随受影响用户/合同行清空，不做 OSS 迁移或兼容。

### D6 会话主体与当前操作者

仓库没有 JWT；`AuthSession` 的 token 是随机不透明令牌，`auth_session.user_id` 是唯一会话主体。`AuthSessionService.issue/revokeAllOf`、`AuthSessionOperations.issue/refresh`、`AuthOperations.currentActorId`、`CurrentActorPort`、`SessionCurrentActor`、`PermissionService`、`TaskActorFacts`、`AvatarController` 的 userId 全部改 UUID。`AuthDtos.AuthUser.userId` 为 UUID 字符串；登录、刷新、撤销、当前会话、权限判定都从同一 UUID 主体读取。**只改既有 `BootstrapAdminRunner`/`UserOperations.bootstrapAdmin` 的标识生成**：该路径仍只引导 `ADMIN`，不新增创始人部署配置/引导能力；创始人测试或运维数据使用 UUID fixture，清空假数据后不另造引导系统。没有 JWT claim、数字 subject 或 token 文本解析需要改。

系统迁移审计是唯一非账户主体：`business_audit_log.actor_user_id` 为 **nullable UUID**；系统记录写 `NULL + actor_name='数据迁移' + actor_position='SYSTEM'`，`AuditLogItem.actorUserId` 返回 null，不创建账户、不写数字 0、不参与登录/权限/组织查询，也不能匹配任何真实用户。`AuditActorFactsPort`/`AdminAuditRecorder` 增加仅系统迁移路径可用的显式快照入口；普通业务审计仍要求非空 UUID 操作者。查询按快照姓名/职位展示，系统记录对真实 actor 过滤不命中。

### D7 前向迁移与数据处置

新增 `V62__resource_uuid_identifiers.sql`，必须在 B 的 `V61__customer_current_membership.sql` 之后、A/B/C 全部合入之后执行；版本号冲突时由父统一重编号，只改新迁移。迁移只前向，不建映射表/备份表/双读：

1. 迁移会话内 `SET FOREIGN_KEY_CHECKS=0`，结束前恢复 1；仅迁移使用，不改运行时。
2. 清空受影响假数据：`task_handover_request`、`task_version`、`task_user`、`task_pin`、`task`、`notification_user`、`notification`、`business_audit_log`、`comment`、`tag_target`、`daily_item`、`journal`、`goal`、`ai_report`、`ai_report_attempt`、`customer_task`、`customer_user`、`customer_membership`、`customer`、`employee_contract`、`auth_session`、`app_user`；`goal_home_slot` 清 `goal_id`/置 disabled，`task_home_slot` 清 `task_id`/置 disabled；`department/team` 保留行但 `leader_id=NULL`。固定 `task_home`、`goal_home`、`tag`、`membership`、`role_permission` 行保留。
3. 删除所有指向被改列的 FK、CHECK、唯一键/索引；对 `task_handover_request` 先删 `pending_task_id` 生成列与唯一索引。
4. 改列：`app_user.user_id/customer.id/task.id` 去掉 AUTO_INCREMENT 后 `MODIFY CHAR(36) NOT NULL`；其余清单列按 D2 可空性矩阵显式写 `CHAR(36) NULL/NOT NULL` 或 `VARCHAR(64) NULL/NOT NULL`，不得省略属性依赖 MODIFY 默认值；`business_audit_log.actor_user_id` 改为 **NULL 允许的 CHAR(36)**；`department/team.leader_id` 先置空再改；多态 target/related 改 `VARCHAR(64) CHARACTER SET ascii COLLATE ascii_bin`。
5. 重建唯一键/索引/FK/CHECK：客户关系 `(customer_id,membership_id)`、客户授权/任务关系、任务版本、交接 `pending_task_id`、通知/评论/标签/审计 target 索引、员工合同 user 索引。外键动作 SHALL 逐条保留原约束：`task_version -> task` 仍 `ON DELETE CASCADE`，其余既有 FK 仍按其原 `RESTRICT/CASCADE` 动作重建；不得把全部 FK 统一改成 RESTRICT。需要类型格式 CHECK 时只作第二道防线。
6. 不重写 `role_permission` 行；不重写 `membership`、`task_home`、`goal_home`、`tag` 自身 id。
7. 更新启动 schema 契约检查：31 表中 25 张的对应列必须 CHAR(36)/VARCHAR(64)，6 张保持原类型；拒绝旧 BIGINT 主键列、旧映射/备份表。启动检查只读数据库 schema，不扫描路由或生成客户端源码；旧数值路由由 API 404/400 测试验证，生成客户端/字段由 OpenAPI 导出与生成契约测试验证。`TargetSchemaContractTest`/`TaskSchemaContractTest` 的 31 表断言与迁移测试同步。
8. `task_version`/审计/通知旧 JSON 快照随行清空；新写入 codec 使用 UUID 字符串。头像/合同 OSS 对象不迁移，旧引用随行清空。

### D8 服务端逐文件清单（生产代码）

- `controller/AdminTaskArchiveController`、`AIReportController`、`AvatarController`、`CustomerController`、`CustomerTaskController`、`DailyItemController`、`EmployeeContractController`、`JournalController`、`NotificationController`、`OrganizationPersonnelController`、`PeopleController`、`TagController`、`TaskController`、`TaskHistoryController`、`TaskPinController`、`TaskUserController`、`UserController`：路径/查询参数改 UUID；`NotificationController`/`DailyItemController` 的 `actorId` 辅助方法改 UUID；合同/通知/版本等自身 id 保持 Long；`CustomerController` 的 B 关系路由保持 membershipId Long。
- `requests/`：`AIReportDtos`、`AuditLogItem`（`actorUserId` 改 nullable UUID，SYSTEM 为 null）、`AuthDtos`、`CommentView/CommentWrite`、`CustomerDtos`、`CustomerUserGrantSnapshot`、`DepartmentSummary`/`DepartmentDetail`、`TeamSummary`/`TeamDetail`（`leaderId` 改 UUID）、`EmployeeContractDtos`、`GoalView`、`JournalScopeView/JournalView/JournalWrite`、`NotificationDtos`、`PersonalTopTasksRequest`、`PersonCalendarOverview`、`ReportView`、`TaskAccessSnapshot`、`TaskArchiveSnapshot`、`TaskAssigneesRequest`、`TaskCreateRequest`、`TaskDetailResponse`、`TaskHistoryDtos`、`TaskListRow`、`TaskSearchPerson`、`TaskSummaryResponse`、`UserDtos`、`UserListRow`：字段/List 改 UUID 或 String（多态）；多态 String 不加 UUID 专用注解。
- `schema/`：`User`、`Customer`、`Task`、`Department`、`Team`、`TaskUser`、`TaskVersion`、`TaskHandoverRequest`、`TaskPin`、`TaskHomeSlot`、`Comment`、`TagTarget`、`Notification`、`NotificationUser`、`BusinessAuditLog`（`actorUserId` nullable UUID）、`Goal`、`Journal`、`DailyItem`、`AIReport`、`AIReportAttempt`、`AuthSession`、`CustomerUser`、`CustomerTask`、`CustomerMembership`、`EmployeeContract` 改 UUID/String。**仅 `java.util.UUID` 属性**使用 `@JdbcTypeCode(SqlTypes.CHAR)` 和 `CHAR(36)`；`comment.targetId`、`tagTarget.targetId`、`notification.targetId`、`businessAuditLog.targetId/relatedId` 等多态 String 属性保持 `VARCHAR(64)`，不添加 `CHAR` 覆盖。`Membership/GoalHome/GoalHomeSlot/TaskHome/RolePermission/Tag` 不动。
- `repositories/`：`CustomerRepository`、`CustomerUserRepository`、`CustomerMembershipRepository`、`CustomerTaskRepository`、`TaskRepository`、`TaskUserRepository`、`TaskHomeRepository/TaskHomeSlotRepository`、`TaskHistoryRepository/TaskVersionRepository`、`TaskHandoverRepository`、`TaskPinRepository`、`CommentRepository`、`TagTargetRepository`、`NotificationRepository/NotificationUserRepository`、`BusinessAuditLogRepository`、`GoalRepository`、`JournalRepository`、`DailyItemRepository`、`AIReportRepository/AIReportAttemptRepository`、`AuthSessionRepository`、`UserRepository`、`DepartmentRepository`、`TeamRepository`、`EmployeeContractRepository`：泛型/方法参数/JPQL/原生 SQL 全部 UUID；`ResourceRefCodec` 用于多态。
- `services/`：`CustomerService`、`CustomerModule/CustomerOperations`、`CustomerMembershipService`、`CustomerUserService`、`CustomerTaskService/Operations`、`TaskService/TaskOperations`、`TaskUserService/Operations`、`TaskPermission`、`TaskActorFacts`、`TaskOrganizationFacts`、`TaskWriteDepartmentLock`、`TaskReviewerResolver`、`TaskResponsibleSuccession`、`TaskHistoryService/Operations/TaskVersionRecorder/TaskVersionCodec`、`CommentService`、`TagService/TagTargetModule/TargetAccess`、`Notification*`、`AdminAuditLogModule/*`、`GoalService`、`JournalService/JournalModule/*`、`DailyItemService`、`AIReportModule/*`、`AsyncReportGenerationService`、`InsightRetryService`、`ReportAttemptService`、`AuthService/AuthSessionService`、`UserModule/*`、`RolePermissionModule/*`、`UserDepartmentModule/*`、`UserTeamModule/*`、`AvatarService/AvatarCleanupService`、`EmployeeContractService/CleanupService`：UUID 主体、UUID 集合、UUID 查询/锁；membership/goal/journal/contract/notification 等自身 id 保持 Long。
- `resources/db/migration/V62__resource_uuid_identifiers.sql`；不改 V1–V61。
- `openapi.json` 与生成客户端由现有导出/生成命令重建；不手改。

### D9 前端逐文件清单

- **生成客户端**：`lib/core/api/generated/openapi.swagger.dart`、`.swagger.g.dart`、`.swagger.chopper.dart`、`openapi.enums.swagger.dart` 重新生成；客户/任务/用户 ID 字段 String，数值 ID 保持 int；不手改。
- **核心**：`core/auth/session_user.dart`、`auth_session_controller.dart`、`auth_repository.dart`、`api/adapters/auth_repository_adapter.dart`：userId 已是 String，补 UUID 校验；`core/api/backend_api.dart` 不把 ID 转 int；`core/identity` 新增 UUID 校验/短前缀 helper；`core/ui/resource_id.dart` 新增共享 `ResourceIdText`（默认只显示短前缀，`showCopy` 仅详情传 true 时附加复制 icon）；`core/people_lookup`、`shared/people_lookup` 的 person id String；`shared/avatar` 不改 Key 形状。
- **员工端**：`field/features/customer/*`（模型、repository、api、codec、controller、widgets、页面）客户 id/user id String，membership/relations id Long；`field/features/task_detail/*`、`task_overview/*`、`calendar/*`、`personal_top_tasks/*` 的 task/user String，tag/notification id int；`field/features/annotations/*` targetId String（TASK UUID/JOURNAL 数字字符串）；`field/features/notifications/*` targetId String、自身 id int；`field/features/journal/*` creatorId String、journal id int；`field/features/profile/*`、`ai/*`、`person_calendar/*` 用户 String；`field/navigation/field_routes.dart`、`field_page_router.dart` 客户/任务/人员路径 String 并做 UUID 校验；`field/pages/field_customer_*`、`field/pages/field_journal_*`、`field/splash/field_home_preload.dart` 缓存 Map 改 String key。
- **管理端**：`admin/features/api/admin_api_context.dart`（AdminUserRecord.id String，requireUuid）、`admin/features/personnel/*`（userId String，contractId int）、`admin/features/organization/*`（userId String，dept/team int）、`admin/features/task_history/*`（taskId String，versionId int）、`admin/features/audit/*`（target/related String，列表/日志仅按类型短前缀或完整显示；不要求新增 ID 复制，既有审计复制保留）、`admin/features/goal/*`、`admin/features/home/*` 如显示 user/task ID 同样走共享展示；`admin/shell/admin_session.dart` 已 String，补 UUID 校验。
- **显示点**：客户列表/详情、任务列表/详情、人员列表/详情、任务客户区、通知、审计日志、组织负责人/人员引用、可能出现的合同员工编号；所有 customer/task/user ID 在列表只显示短前缀，在详情使用共享组件短前缀+复制完整值；department/team/membership/goal/journal/comment/notification/contract 等自身 ID 完整显示。姓名/任务名保持主文本；日志/通知/审计列表不要求新增 ID 复制，既有无关复制不删除。
- **路由/查找**：`field_routes.dart` 的 `customerDetailPath(String)`/`taskDetailPath(String)`/`personCalendarPath(String)` 使用完整 UUID；`field_page_router` 不以 6 位前缀查；`people_lookup` 的 person id 不 `int.tryParse`；`task_detail`/`task_overview`/`calendar` 所有 `int.tryParse(taskId/userId)`、`int.parse` 删除；`Map<String,...>` 缓存键不截断。通知自身 id、标签 id、会员 id 等继续 int。
- **头像与劳动合同附件归属**：`services/UserModule/AvatarObjectKeys.java` 的用户路径段及解析改完整 UUID；`AvatarService/AvatarCleanupService` 读写同一归属。`services/EmployeeContractModule/EmployeeContractOperations.java`、`EmployeeContractAttachments.java` 的 actor/user、批量提醒 userIds 与附件 Key 用户段同步 UUID；上传凭据原 payload 中 actor/user 两段改规范 UUID 并用值相等比较，size/issued/expires 仍为数值。保留既有 HMAC、期限、内容校验和上传失败清理，不新增凭据体系，不兼容旧数字主体。合同自身 id 仍为数值。
- **复制组件**：`ResourceIdText` 只显示 `uuid.substring(0,6)`；`showCopy=false` 时该组件不为列表新增复制按钮，但不移除既有审计文本复制等无关能力；仅详情传 `showCopy=true`，附加的共享 `PaperIconButton` 使用 `PaperGlyph.copy`，`label: null`，`tooltip`/`Semantics` 含完整 ID 和“复制完整ID”；仅在既有 `paper_icon.dart` 为该 glyph 补复制图形，不引入另一套按钮或图标字体；`Clipboard.setData` 完整值；成功 `SnackBar('已复制')`，失败可重试。短前缀不得用于请求/路由/唯一键；两个同前缀资源仍以完整 UUID 区分。

### D10 测试与验证定位

- **迁移/schema**：新增 `pandora_server/src/com/pandora/server/tests/shared/ResourceUuidMigrationMysqlTest.java`：25 张改列表的列类型/索引/外键动作（逐条保留，含 task_version CASCADE）/6 张保持表、固定行保留、`business_audit_log.actor_user_id` nullable、无映射/备份表、无 BIGINT 残留；新增 `ResourceUuidJpaMappingTest` 在真实 MySQL 断言三张 `@Id` 的 `@JdbcTypeCode(CHAR)` 与 `@GeneratedValue(UUID)` 往返、UUID 字段 CHAR 绑定、多态 String target 字段 VARCHAR 绑定、同类查询参数按 CHAR 绑定；更新 `TaskSchemaContractTest.activeTablesHaveEntityAndRepository` 的 31 表实体/仓储断言、`TargetSchemaContractTest`、`TestDatabaseFixtures`/`ModuleTestConfiguration` 的 UUID fixture。旧路由/客户端不在此测试中断言。
- **API/契约**：`ResourceUuidApiContractTest` 覆盖 OpenAPI UUID format、path/query/JSON/batch 的 canonical 拒绝、合法 UUID 404/无权 403；OpenAPI 导出与生成客户端测试（`customer_api_contract_test.dart`/`task_detail_api_test.dart`/现有生成链路）断言三类 ID 为 String，数值 ID 保持 int；A 的 `customerIds`/`taskIds` 批量入参在 `TaskCreateCustomerTransactionMysqlTest` 与生成契约中验证 UUID 数组与 400 字段定位。
- **系统迁移审计**：`OrganizationAuditActorTest`/`AuditLogApiTest` 断言 `business_audit_log.actor_user_id` 为 NULL、`AuditLogItem.actorUserId=null`、`actorName='数据迁移'`、`actorPosition='SYSTEM'`；系统记录不被真实 actor 过滤命中，不参与登录/权限/组织；普通业务审计仍为非空 UUID。`ResourceUuidMigrationMysqlTest` 断言该列 nullable CHAR(36)。
- **API/实体**：新增 `ResourceUuidApiContractTest`（OpenAPI format uuid、路由/JSON、非法数字/短前缀/大写/32位/短分段/花括号/空白 400、batch UUID）；更新 `CustomerHttpTest`/`CustomerPermissionMysqlTest`/`CustomerMembership*`/`CustomerUser*`、`TaskApiTest`/`TaskSchemaContractTest`/`TaskRepositoryQueryContractTest`/`TaskPermission*`、`UserControllerTest`/`UserServiceTest`/`UserSearchSqliteTest`/`AuthServiceTest`/`AuthSession*`/`BootstrapAdminRunnerTest`、`Notification*`、`AdminAuditLogTest*`、`Journal*`、`Goal*`、`DailyItem*`、`AIReport*`、`EmployeeContract*`、`Comment*`、`Tag*`、`Organization*`：所有 fixture/断言从 long 改 UUID，SQL 参数改 UUID 字符串。
- **多态**：新增 `ResourceRefCodecTest`（UUID/数值编码、无前导零、大小写/连字符、类型错配）；更新 Comment/Tag/Notification/Audit 测试覆盖 TASK UUID + JOURNAL 数值。
- **前端**：新增 `test/core/ui/resource_id_test.dart`（短前缀/复制完整/icon/tooltip/语义/失败）、`test/field/navigation/resource_id_routing_test.dart`（同前缀不混认、短前缀不路由）、`test/admin/audit/resource_id_display_test.dart`、`test/field/notifications/notification_resource_id_test.dart`；更新 `customer_*`、`task_detail`、`task_overview`、`calendar`、`annotations`、`people_lookup`、`admin/personnel`、`admin/organization`、`admin/task_history`、生成契约测试与所有 `int.tryParse` fixture。
- **启动**：`OrganizationSchemaReadiness`/`TargetSchemaContractValidator` 对 UUID 列/旧列做只读启动校验；失败不自动修复。

## Risks / Trade-offs

- **数据丢失**：迁移清空 22 组受影响表及审计/通知/历史。用户已明确假数据可弃；不建备份/映射。风险是误删无关固定行，迁移测试逐表断言保留集。
- **JPA UUID/CHAR 映射**：若 `@JdbcTypeCode(CHAR)` 未覆盖生成 ID 或查询绑定，Hibernate 可能写 BINARY/VARCHAR。所有 UUID 字段显式标注 `@JdbcTypeCode(SqlTypes.CHAR)`，迁移/实体/映射测试同时断言 CHAR(36)；不通过手写 `toString` 或 AttributeConverter 散落绕过。
- **索引长度**：CHAR(36) ASCII 安全，但多态 `VARCHAR(64)` 与复合唯一键仍需逐条核对；不使用 utf8mb4 的 144 字节 CHAR，也不对 UUID 列加前缀索引。
- **排序语义**：UUID 字典序代替数字 id 兜底，稳定但不再隐含时间顺序。明确以业务时间/版本号为主排序；测试不得断言数值递增。
- **生成客户端/旧 APP**：旧客户端、旧路由、数字 ID 全部拒绝；必须整体重新生成并同步测试，不保留兼容层。
- **OSS**：头像/合同 Key 中旧数字 userId 不迁移；旧对象可能成为无引用对象，按现有清理策略处理，不做公共 OSS 改造。
- **测试量**：几乎每个后端/前端 fixture 都需改，容易漏 SQL 字符串或 `int.tryParse`。以 `rg`/编译/生成契约/全量测试作为门禁（实现阶段执行，不在本计划内新增脚本）。
- **顺序**：UUID 必须最后；B 的四列关系表、A 的 `customerIds`、C 的显示能力先落地。若在 B 之前合入，`customer_membership` 仍含合同字段，迁移清单需重做。
