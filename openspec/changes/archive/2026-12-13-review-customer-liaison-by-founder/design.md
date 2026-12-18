# Design

## Context

当前 `CustomerLiaisonService.create()` 直接落库并立即对所有客户查看权者可见，无状态、无审核、无通知。通知体系（`NotificationOperations`/`NotificationDeliveryRules`/`NotificationRepository` 的 INBOX HQL）目前只认 `TargetType.TASK`/`JOURNAL`，投递两步为「资源查看权 → 事件候选」，候选与去重都围绕任务语义（`task_revision`、`requestNotificationId`、`activeRequestNotificationId` 轮次指针）。客户对接是单次创建→审核，无重提/编辑/轮次/顺延，故不能照搬任务轮次模型。本变更的审核语义是：员工新增进入待审，由创始人显式审核；创始人自己新增的记录称为「免审查」——由创始人本人在创建事务内完成审核并 fast-forward 到 `APPROVED`，写入真实审核事实，不进入待审队列。免审查由创始人本人完成审核并直接快速通过，保留真实审核人与审核时刻。

权限事实：`cust` 矩阵下创始人 `view/edit=mng`，管理员 `view=slf、edit=stp`，故「创始人」= 客户 `edit=mng`（`CustomerOperations.requireManagement()` 已封装）；`CustomerOperations.requireVisibleCustomer()` 是客户详情唯一可见性入口（`viewAll`=mng 或本人有效 `customer_user`）。

## Goals / Non-Goals

**Goals:**
- 员工新增进入 `PENDING`，仅作者+创始人可见，创始人显式审核后 `APPROVED`（全客户查看权者可见）或 `REJECTED`（仍作者+创始人可见）；创始人自己新增的记录按「免审查」处理：由本人在创建事务内完成审核并 fast-forward 到 `APPROVED`，写入 `reviewerUserId=作者`、`reviewedAt=免审查完成时刻`，不进入待审队列、不产生审核请求或结果通知。免审查是创始人本人完成的实际审核，不改变 `APPROVED` 终态与真实审核字段。
- 既有 `liaison` 行在 V67.1（`V67_1__customer_liaison_review.sql`）迁移时回填 `status=APPROVED`；历史行没有审核事实，`reviewerUserId/reviewedAt` 保持 NULL，不伪造审核人。
- 复用既有请求式通知（CUSTOMER_LIAISON 目标 + 三事件），仅员工 `PENDING` 请求投创始人，结果投作者（作者仍看权时）；新建事件统一接入同 PR 的 EMAS after-commit 系统提示。
- 处理幂等/竞态回滚/单条审计，通知创建与业务同事务；创始人自建与免审查同一请求只写一条创建审计，显式审核才写审核审计。
- 前端紧凑状态 + 创始人审核按钮 + 通知落点。

**Non-Goals:**
- 不做编辑/重提（重提=重新新增一条新记录）。
- 不新增独立推送 infra、审批平台、附件、后台大架构、兼容备份；三事件复用 EMAS 通用 after-commit 调度。
- 不新增权限资源或「Scope」框架；不引入通用平台。
- 不引入 `createdAt/updatedAt/deletedAt` 通用列（主规格现无此约定，继续不加）。

## Decisions

### D1 最小字段、可选理由与 V67.1 迁移（`V67_1__customer_liaison_review.sql`）
`liaison` 新增：`status`（`VARCHAR(16)`，`NOT NULL DEFAULT 'APPROVED'`，`CHECK (status IN ('PENDING','APPROVED','REJECTED'))`，约束名 `ck_liaison_status`）、`reviewer_user_id`（可空 `BIGINT`）、`reviewed_at`（可空 `DATETIME(3)`）、`review_comment`（可空 `TEXT`）。`status` 默认 `APPROVED`：既有行经 `UPDATE liaison SET status='APPROVED'` 显式固化（历史记录迁移成已通过）；历史行没有审核事实，`reviewer_user_id/reviewed_at` 保持空，不伪造审核人。现有 JDBC 插入 fixture 省略新列时落默认值仍通过，但该路径只代表历史/迁移默认状态，API 创建不得依赖默认值绕过审核分流，也不得用来断言创始人免审查；新增测试需要 `PENDING/REJECTED` 或创始人免审查终态时使用显式传 status/reviewer 的 insert 重载（不修改既有默认路径）。`reviewer_user_id/reviewed_at` 的字段语义：`PENDING` 时为空；创始人免审查和创始人显式审核后的 `APPROVED/REJECTED` 均非空，分别写真实审核人与审核完成时刻。`reviewed_at` 是审核发生时刻，不是用户填写的 `liaisonAt`；创始人免审查在同一创建事务内完成，故 `reviewedAt` 取该次创建/免审查时刻。`review_comment` 免审查时为 NULL。既有 `authorName` 投影与排序 `liaisonAt DESC, id DESC` 不变。由于历史行允许 `APPROVED + reviewer NULL`，本变更不为 `status` 与 reviewer 的非空关系增加数据库 CHECK；新写入路径和测试保证除历史行与 `PENDING` 外 reviewer 字段非空。

`review_comment` 是本变更独立引入的可选字段，不是「复用任务审核理由」：任务审核请求 `TaskReviewRequest` 只有 `decision` 与 `requestNotificationId`，没有自由理由字段。审核请求体只接受 `decision`（`ACCEPT|REJECT`）与可选 `reviewComment`；`reviewComment` 经 trim 后为空则存 NULL，非空最长 2000 码点。响应 DTO 的 `reviewComment` 使用 `@JsonInclude(JsonInclude.Include.NON_NULL)`，null 时键不存在；通知的 `resolutionReason` 仍只表示「同意/驳回」，自由理由仅落在 `review_comment` 列。

V67.1 SHALL 同时 drop 并 recreate 三个既有 CHECK，来源分别是 V40 的 `ck_notification_type`、V40 的 `ck_notification_target_event`、V54 的 `ck_notification_event`（V54 只替换了事件集合，目标/事件组合约束仍在 V40）：

- `ck_notification_type`：`target_type IN ('TASK','JOURNAL','CUSTOMER_LIAISON')`（V40 现仅 TASK/JOURNAL）；
- `ck_notification_event`：在 V54 集合上追加 `CUSTOMER_LIAISON_REQUESTED/APPROVED/REJECTED`；
- `ck_notification_target_event`：TASK 分支 MUST 改为任务事件显式全集（`TASK_REVIEW_REQUESTED/TASK_CLOSE_REQUESTED/TASK_HANDOVER_REQUESTED/TASK_REVIEW_APPROVED/TASK_REVIEW_REJECTED/TASK_CLOSED/TASK_CLOSE_REJECTED/TASK_COMMENT_CREATED/TASK_ASSIGNED/TASK_CONTENT_UPDATED`），不得沿用 V40 的 `event_type <> 'JOURNAL_COMMENT_CREATED'` 兜底，否则新增 CUSTOMER_LIAISON 事件会被 TASK 目标放行；JOURNAL 分支保留 `(target_type='JOURNAL' AND event_type='JOURNAL_COMMENT_CREATED' AND comment_id IS NOT NULL)`；另追加 `(target_type='CUSTOMER_LIAISON' AND event_type IN ('CUSTOMER_LIAISON_REQUESTED','CUSTOMER_LIAISON_APPROVED','CUSTOMER_LIAISON_REJECTED'))`。

实现顺序为 `ALTER TABLE notification DROP CHECK …` 三个约束后 `ADD CONSTRAINT …` 重新创建；三者必须同时重建，否则 CUSTOMER_LIAISON 插入被旧 CHECK 拒绝。配真实 MySQL/Flyway 迁移 + 合法/非法组合插入测试：合法插入 CUSTOMER_LIAISON 三事件及原 TASK/JOURNAL 组合；非法插入 `(TASK, CUSTOMER_LIAISON_REQUESTED)`、`(TASK, CUSTOMER_LIAISON_APPROVED)` 与 CUSTOMER_LIAISON 配任务事件均被拒绝，证明 TASK 分支已改为显式全集。

### D2 创建分流与审核端点
创建 `POST /api/customers/{id}/liaisons` SHALL 按作者身份分流：创始人（`cust edit=mng`）新增按「免审查」处理，由本人在同一创建事务内完成审核并 fast-forward 到 `APPROVED`，直接写 `reviewerUserId=actor.id`、`reviewedAt=免审查完成时刻`、`reviewComment=null`，不是先写 `PENDING` 再改；免审查仍是实际审核，不产生 `CUSTOMER_LIAISON_REQUESTED` 请求或结果通知。非创始人新增写 `PENDING`（reviewer/reviewedAt 为空）并发布 `CUSTOMER_LIAISON_REQUESTED`。审核 `POST /api/customers/{id}/liaisons/{liaisonId}/review` 权限 `CustomerOperations.requireManagement()`（`cust edit=mng` ⟺ 创始人），只用于员工新增的待审记录；创始人免审查记录已终态，再次进入审核端点按 `STATE_CONFLICT` 处理。审核目标 SHALL 先与路径客户做等值绑定：仓储按 `(liaisonId, customerId)` 查询并加锁（或锁 `liaison` 行后立即断言 `liaison.customer_id == customerId`），不匹配一律按 `notFound` 处理；该判断在状态复核与审计之前，不读取/返回 B 客户记录内容，不写成功或失败审核审计，B 记录状态与通知保持不变。绑定通过后只处理非创始人新增的 `PENDING` 记录：锁 `liaison` 行（`SELECT … FOR UPDATE`）复核 `status=PENDING`，否则 `STATE_CONFLICT`；写入状态/reviewer/reviewed_at/review_comment → 结案请求通知 → 发布结果通知 → `CUSTOMER_LIAISON_REVIEW` 审计，同一事务，失败整单回滚。`reviewComment` 只做 trim/空转 NULL/最大 2000 码点，不要求必填。并发下至多一次成功。

显式审核审计 MUST 使用专用白名单 shape，不复用 `AuditSnapshots.liaison`（后者会写 `contentSummary` 与 `authorUserId`）。新增 `AuditSnapshots.liaisonReview(liaisonId, decision, reviewerUserId)` 或等价专用构造，成功审计的 after 只允许 `liaisonId`、`decision`、`reviewerUserId` 三个键，before 保持空对象；正文、`contentSummary`、作者姓名、`authorUserId`、`reviewComment` 及任何自由文本一律不进入 before/after JSON。

**创始人免审查的审计语义**：创始人的创建与免审查发生在同一个 `POST /api/customers/{id}/liaisons` 请求内，必须遵循权威 `backend--admin-audit-log` 的「一次请求一个终态 / 复合写入不拆重复事件」，只追加一条 `CUSTOMER_LIAISON_CREATE` 成功审计，不追加 `CUSTOMER_LIAISON_REVIEW`。为让该条创建审计可追溯免审查结果，`AuditSnapshots.liaison` 的 after 快照在既有 `liaisonId/customerId/authorUserId/liaisonAt/contentSummary` 基础上增加 `status`、`reviewerUserId`、`reviewedAt`；员工创建时对应值为 `PENDING` 与两个 null。`CUSTOMER_LIAISON_REVIEW` 只由员工待审记录的显式审核端点产生。

### D3 通知事件与专用/通用工厂（不套任务轮次）
`TargetType` 加 `CUSTOMER_LIAISON`；`NotificationEventType` 加 `CUSTOMER_LIAISON_REQUESTED/APPROVED/REJECTED`，并把 `request()` 扩展到含 `CUSTOMER_LIAISON_REQUESTED`。单次无轮次：去重键 `task_revision` 用常量 `0`（每条员工待审记录至多一请求一结果，创始人免审查不产生事件）。结果事件 SHALL 复用通知既有的 `requestNotificationId` 引用对应请求事件（通知共享的请求/结果配对事实，供详情从请求取处理人/时间/结果），MUST NOT 引入 `task.activeRequestNotificationId` 任务轮次指针；结果事件仍以 `recordProcessor()` 保存真实处理人/时间/结果。

**构造器边界**：既有非 TASK 构造器
`Notification(type, targetType, targetId, targetName, revision, actor, actorName, at, commentId, summary)`
保持用于评论/新增关联等查看型事件，固定 `resolutionState=NOT_REQUIRED`，不接受也不暴露 `requestNotificationId` 写入；不得把客户对接请求塞进这个构造器（否则请求会错误地 `NOT_REQUIRED` 且缺请求引用）。

**request/result specialized factory**：为 CUSTOMER_LIAISON 增加两个静态专用工厂，内部共用一个仅包内可见的构造器（按 `type.request()` 得 `OPEN/NOT_REQUIRED`，并允许显式传入 `requestNotificationId`；不新增 public setter，`requestNotificationId` 只能由工厂参数写入）：
- `customerLiaisonRequest(type, targetId, targetName, actor, actorName, at, summary)`：限定 `type=CUSTOMER_LIAISON_REQUESTED`，`taskRevision=0`，`resolutionState=OPEN`，`requestNotificationId=null`；
- `customerLiaisonResult(type, targetId, targetName, actor, actorName, at, requestNotificationId, summary)`：限定 `type=CUSTOMER_LIAISON_APPROVED|REJECTED`，要求 `requestNotificationId>0`，`taskRevision=0`，`resolutionState=NOT_REQUIRED`，`requestNotificationId=引用请求`。业务审核在保存结果事件后调用 `recordProcessor(reviewer, reviewerName, reviewedAt, decision)` 落真实处理事实，不得用 `resolve()` 把结果变成可处理请求。

**数据模型（双标识落点）**：`targetType="CUSTOMER_LIAISON"`、`targetId=对接记录 id`（唯一键 `target_type,target_id,task_revision,event_type` 的分量），不新增通知表列、不引入 `commentId`/`handoverRequestId` 之外的冗余列；customerId 由 `render()` 与 INBOX SQL 经 `liaison` 表反查（`liaison.customer_id`）。`NotificationDtos.Detail` 新增可空 `customerId` 字段，render 对 CUSTOMER_LIAISON 目标填充 `liaison.customer_id`、`targetId=liaison.id`，其他目标 `customerId=null`；前端据此 + `targetId`（即 liaisonId）构造 `GET /api/customers/{customerId}/liaisons/{liaisonId}`。该字段 MUST 体现在服务端 OpenAPI schema 与 `pandora_server/openapi.json`，并同步复制到 `pandora_actions/openapi/openapi.json`、重新生成 `openapi.swagger.dart`/`openapi.swagger.g.dart`/`openapi.swagger.chopper.dart`/`openapi.enums.swagger.dart`（以及 `openapi.metadata.swagger.dart` 若生成脚本产出变化）。

### D4 TargetType 共享边界（评论/标签不误接受对接）
`TargetType` 同时被 `TargetAccess`（`TagTargetModule`）、`CommentService.relatedType()`、`TagService.auditTarget()` 使用；后两者是穷尽 switch（`case TASK/JOURNAL`，无 default），扩枚举会编译失败。必须局部隔离：

- `TargetAccess.require()`（评论/标签写路径）显式只接受 `TASK|JOURNAL`，`CUSTOMER_LIAISON` 抛「目标类型不支持」，防止把 liaison id 当任务/日志处理。
- `TargetAccess.canEdit()` 与 `require()` 同构、也是 `if (TASK) … else Journal` 兜底，SHALL 同样显式拒绝 `CUSTOMER_LIAISON`（抛「目标类型不支持」），不落到 Journal 分支。
- `CommentService.relatedType()` 与 `TagService.auditTarget()` 的穷尽 switch SHALL 为 `CUSTOMER_LIAISON` 加显式 `throw`（或 default 抛「目标类型不支持」），不返回 TASK/JOURNAL 的 AuditRelatedType/AuditTargetType。两条入口都要有测试：评论写入/读取与标签标记入口均拒绝 `CUSTOMER_LIAISON`。
- `TargetAccess.canView()` 新增 `CUSTOMER_LIAISON` 分支，仅供通知投递使用。`canView` 只拿到 `liaisonId`，必须由 `TargetAccess` 注入 `CustomerLiaisonRepository` 解析 `customer_id`，再委托 `CustomerOperations.canView(actor, customerId)` 的 boolean 查询（`viewAll` 或本人当前有效 `customer_user`，客户或记录不存在返回 false）；MUST NOT 复用 `require()` 的抛异常路径，也不能仅凭 `liaisonId` 调用只接受 customerId 的 `CustomerOperations`。`TargetAccess` 构造器因此新增 `CustomerLiaisonRepository` 与 `CustomerOperations` 依赖；所有直接 `new TargetAccess(...)` 的测试与配置 bean（`TagServiceTest` 6 处、`TaskHistoryMysqlTest` 的 `targetAccess` bean、`OrganizationTaskNotificationSqliteTest`）同步补依赖，`NotificationDeliveryRules` 构造器同理补 `CustomerLiaisonRepository`/客户事实依赖。
- 评论/标签的读取与写入不新增对对接记录的任何接受路径；`canEdit`/`relatedType`/`auditTarget` 永不把对接记录当日志/任务处理。

### D5 两步投递（客户查看权 → 事件候选）与分支顺序
`NotificationDeliveryRules.deliverable()` 第一步仍先调用 `TargetAccess.canView`。第二步 SHALL 在通用 `eventType.request()` 任务分支之前判定 `targetType==CUSTOMER_LIAISON`：请求候选=当前在职且 `customer edit=mng` 的创始人，且该事件只由员工 `PENDING` 创建发布；结果候选=该记录作者（`NotificationDeliveryRules` 为此新增 `CustomerLiaisonRepository` 与客户资格事实依赖）。若沿用现有顺序，`CUSTOMER_LIAISON_REQUESTED` 的 `request()=true` 会落入 `Task task = type==TASK ? … : null` 分支并 `task==null → false`，所以必须先按目标类型分流。作者撤权后第一步不通过，不再建立结果收件关系；历史请求关系保留但不授予当前访问权。处理后请求对仍合资格的创始人候选仍可见但 `canProcess=false`。审核从客户详情入口执行，不要求先读通知，个人删除请求通知不影响详情审核（审核资格与通知关系分离）。

### D6 创始人解析
请求投递与显式审核资格 SHALL 复用 `UserFactsPort`/`UserRepository` 既有的创始人候选（`findByPosition(Position.FOUNDER)`）叠加当前在职与 `cust edit=mng` 准则，得到全部合资格创始人，MUST NOT 跨模块复用 `TaskOrganizationFacts.founderId()`（任务模块的单一兜底审核人）。全部合资格创始人各建一条员工 `PENDING` 请求收件关系；业务审核仍由 `liaison` 行锁保证至多一次成功。创始人免审查不建立请求收件关系。不另建创始人白名单或第二套权限规则。

### D7 收件箱 SQL 扩展（NotificationRepository.java）
`NotificationRepository.INBOX_WHERE`（HQL）与 `InboxQuery`、`NotificationOperations.page`、`inboxRowsForUser`、`requestTargetIdsForUser`、category 映射需同步扩展，count/page/unread 同源，且事件候选 MUST 在读取时动态重算、与 `NotificationDeliveryRules.deliverable()` 同源，不把投递时的角色固化当作候选凭据：

- `InboxQuery` 新增 `viewAllCustomers`（`cust view=mng`）、`custEditMng`（专用 `canManage`，即 `cust edit=mng` criterion，请求候选资格）与业务时刻 `now`（customer_user 有效性）。`NotificationOperations.page` SHALL 通过 `CustomerOperations.viewAll` 与新增的 `CustomerOperations.canManage(actor)` 填充；`custEditMng` MUST NOT 复用泛化的 `canEdit`（`canEdit` 对 edit=stp 也为真，会把非创始人纳入请求候选）。`CustomerOperations.canManage` 与 `requireManagement()` 共用同一 `criterion(actor, edit) == mng` 判定，不复制权限矩阵。
- `CUSTOMER_LIAISON` 分支先做客户查看权（目标客户存在且 `viewAllCustomers=true` OR 本人有效 `customer_user` 行），再按事件类型筛查候选：`CUSTOMER_LIAISON_REQUESTED` 须用户当前 `cust edit=mng`（即 `custEditMng=true`，创始人），`CUSTOMER_LIAISON_APPROVED/REJECTED` 须用户为该记录作者；处理后请求仍对原候选可见但 `canProcess=false`（`resolutionState≠OPEN` 即不可处理）。
- `PENDING` 筛选分支增加 `CUSTOMER_LIAISON_REQUESTED` 且 `resolutionState=OPEN` 且对应 liaison `status=PENDING` 的判据。
- REVIEW 分类（`NotificationOperations.page` 的 `case REVIEW`）纳入三个新事件：请求 `CUSTOMER_LIAISON_REQUESTED` 及结果 `CUSTOMER_LIAISON_APPROVED/REJECTED`；`requestTypes`/`resultTypes` 分类列表同步，确保 REVIEW 同时覆盖请求与通过/驳回结果。后端测试必须直接断言这三个事件进入 REVIEW，而非只由前端分类间接覆盖。
- `requestTargetIdsForUser` 现有查询 `targetType='TASK'` 保持不变，不把客户对接请求混入任务当前审核人解析。

### D8 单条读取定位端点
新增 `GET /api/customers/{id}/liaisons/{liaisonId}`，校验与列表同源（先客户详情授权，再状态可见性），供通知跳转到不在第一页的历史记录时定位。读取目标 SHALL 先与路径客户做等值绑定：仓储按 `(liaisonId, customerId)` 查询（或查得记录后立即断言 `liaison.customer_id == id`），不匹配一律按 `notFound` 处理，不返回该记录任何字段/正文，也不因路径客户可见而放行跨客户记录。APP 从通知携带 `customerId + liaisonId` 请求该端点展示/定位，不依赖无限扫描分页，也不可只打开客户而漏掉目标。该端点是只读、不写库，不可见、跨客户不匹配或不存在时与列表同源拒绝。

### D9 EMAS after-commit 推送

本变更不引入后台轮询、条件读取或本地通知快照；通知仍由请求式接口读取，系统提示统一走同 PR 的 EMAS after-commit 调度。

- 员工 `CustomerLiaisonService.create` 在同一业务事务内发布 `CUSTOMER_LIAISON_REQUESTED`；提交后由通用 after-commit 调度按实际保存的收件关系逐个推送一次。创始人免审查不发布该事件，因此无系统推送。
- 创始人显式审核员工待审记录时，同一事务发布 `CUSTOMER_LIAISON_APPROVED`/`CUSTOMER_LIAISON_REJECTED` 结果事件；提交后按实际保存的结果收件人（记录作者且仍看权）推送一次。结案请求本身不额外推送。
- 事务回滚、重放/已存在事件、关系刷新/人事修正不登记推送；不新建投递表、轮询或第二套通知语义。
- payload 继续只含 `ownerUserId:notificationId`；点击进入既有详情后重新读取详情，使用 `customerId + liaisonId` 定位客户对接记录，不把这两个字段塞进推送 payload，也不依赖已删除的快照。
- 本变更与 `replace-android-background-notifications-with-emas-push` 必须同 PR 实现：三事件统一调用后者的 `NotificationPushScheduler`/adapter，不新增独立推送 infra；同一 capability 的 delta 只增量保留 `CUSTOMER_LIAISON_*` 三枚举，归档时不得被 EMAS delta 覆盖。


### D10 render 与 canProcess 的 CUSTOMER_LIAISON 分支
`NotificationOperations.render()` 现对非 TASK 目标一律落到 `journals.find(n.getTargetId())` 判存在性、`process` 以 `task != null` 为前提硬编码任务语义，必须新增 `CUSTOMER_LIAISON` 分支：`NotificationOperations` 注入 `CustomerLiaisonRepository` 与 `CustomerOperations`；存在性 = `liaisons.findById(targetId)` 存在且当前用户可查看该客户；`canProcess` = 事件为请求 ∧ `resolutionState=OPEN` ∧ 对应记录 `status=PENDING` ∧ 本人 `cust edit=mng`；`canVisitTarget` = 记录存在且当前用户可查看该客户；`targetId` = 记录的 `id`（即 liaisonId），`customerId` = 记录的 `customer_id`，非 CUSTOMER_LIAISON 目标 `customerId=null`。否则 CUSTOMER_LIAISON 会被当作日志查找、`canProcess` 恒为 false，前端「前往处理」入口无法出现。`displayBody` 继续用结果事件正文，处理人/时间/结果从 `requestNotificationId` 指向的请求事件读取，兼容既有详情共享字段。

### D11 对接请求不入修正刷新范围（按权威 spec 收窄）
`NotificationDeliveryCorrectionService.REQUEST_TYPES` 现为 `TASK_REVIEW_REQUESTED/TASK_CLOSE_REQUESTED/TASK_HANDOVER_REQUESTED`。权威 `backend--notification` 的《历史通知收件关系按当前权限刷新》与《人事与任务变化刷新收件关系并保留读态》明确：组织/人事/任务变化仅刷新「受影响的开放审核/验收/交接请求」；《公共发布与业务变更原子且去重》也限定「仅开放审核/验收/交接请求」可补建。客户对接审核请求不是任务审核/验收/交接类型，故 `CUSTOMER_LIAISON_REQUESTED` MUST NOT 加入 `REQUEST_TYPES`，人员/任务变化不为其补建收件关系；本变更也不扩展 `requestCandidateIds` 作为客户对接候选入口。

**请求**收件关系只在请求发布时一次性建立：发布时对全部当前在职且 `cust edit=mng` 的创始人各建一条 `notification_user` 行。之后创始人离职/资格变化由读取时 `InboxQuery` 的 `custEditMng`/`now`/客户查看权动态过滤（不再合格者退出当前集合），新取得资格的创始人不会因读取被补建；历史关系、读态、个人删除与共享处理事实均保留。**结果**收件关系按审核发布时点的投递规则建立（作者且仍看权），不属于人事/任务修正刷新范围，也不因后续人事/任务变化补建；该句不改变结果关系的既有发布合同。发布时请求关系 MUST NOT 替代读取时的当前资格校验：列表、total、未读、详情与标读仍统一走 `deliverable`/`InboxQuery` 的当前权限与事件候选谓词。测试需同时覆盖修正服务不包含该请求事件、读取按当前资格过滤、无关系不被读取补建。

### D12 page/count 同一状态+权限谓词
`CustomerLiaisonService.page()` 的 `count` 与 `findPage` SHALL 复用同一个「客户授权 ∧ 状态可见性」谓词（`requireVisibleCustomer` 后，按 `viewAll`（创始人全量）或 `status=APPROVED OR authorUserId=actor` 过滤），COUNT 与分页查询同源，避免 total 与 items 错位；单条读取 `GET /{id}/liaisons/{liaisonId}` 复用同一谓词。实现上 `CustomerLiaisonRepository` 提供同参的 `countVisible`/`findPageVisible`（或共享同一 `@Query` 条件），COUNT 不得再走无状态过滤的 `countByCustomerId`。

### D13 前端触点、生成物与测试 fixture 迁移
本变更的前端触点必须一并纳入实现范围，不能只改后端：
- 客户模型/投影/API：`customer_models.dart` 的 `CustomerLiaison` record 增加 `status`、`reviewerUserId`、`reviewedAt`、`reviewComment`（可选）；`customer_projection_codec.dart#liaison` 解析这些字段并处理 null；`customer_api_repository.dart` 的列表/单条/创建解析与审核 API 使用同一模型。
- `CustomerRepository` 接口增加单条读取与审核方法（如 `loadCustomerLiaison(customerId, liaisonId)`、`reviewCustomerLiaison(customerId, liaisonId, decision, reviewComment?)`），由 `customer_api_repository.dart` 实现；所有测试 fake / 预览 fake（`customer_liaison_test.dart`、`customer_detail_page_test.dart`、`customer_navigation_test.dart`、`customer_visual_preview_test.dart`、`style_preview_support.dart` 等）同步实现新方法，否则编译失败。
- 客户详情 controller/UI：`field_customer_detail_page.dart` 的 `_LiaisonSection`/`_LiaisonTimelineRow`/`_LiaisonRow`/`_LiaisonCreateDialog` 增加紧凑状态（PENDING/APPROVED/REJECTED）、创始人审核入口（接受/驳回 + 可选理由）与单条定位展示；继续复用 `CustomerPagedController`，不新建分页机制；`customer_detail_controller.dart` 不复制审核状态机。
- 通知模型/解析/导航/目标定位：`notification_repository.dart#NotificationItem` 增加可空 `customerId`；`notification_api_repository.dart#notificationItemFromJson` 解析 `customerId`；`notification_repository.dart` 的 `request/informational/settled/stateLabel` 识别三事件；`notification_pages.dart` 的详情按钮按 `CUSTOMER_LIAISON` 分流「前往处理/查看客户」，并用 `customerId+liaisonId` 调用单条接口定位。EMAS 点击 payload 仍只携带账号与通知 id，点击后进入通知详情重新拉取 Detail（含 customerId），不依赖本地通知快照或后台轮询。
- 生成物：以 `pandora_server/openapi.json` 为唯一真相，复制到 `pandora_actions/openapi/openapi.json`，再重生成 `openapi.swagger.dart`、`openapi.swagger.g.dart`、`openapi.swagger.chopper.dart`、`openapi.enums.swagger.dart`（及生成脚本产出的 `openapi.metadata.swagger.dart`）；`NotificationDetail.customerId`、事件/目标枚举都必须出现在生成模型和两份 snapshot 中。
- 测试 fixture 迁移：`customer_liaison_test.dart` 的 `_liaison` 构造器和各测试内联 `CustomerLiaison` 字面量、`customer_api_repository_test.dart` 的 JSON fixture、`customer_detail_page_test.dart`/`customer_navigation_test.dart`/`customer_visual_preview_test.dart`/`style_preview_support.dart` 的 fake/repository 返回记录，均需补 `status/reviewerUserId/reviewedAt/reviewComment`（`PENDING` 或历史无审核时 reviewer/at 为 null、comment 省略；创始人免审查和已审核终态 fixture 必须提供真实 reviewer/at，不能把所有 `APPROVED` 都写成空审核人）；通知测试 `notification_*` 的 `NotificationItem` fixture 如构造详情导航，需补 `customerId`。旧 [X] 测试的断言行为不变，但 fixture 未迁移前不可编译/运行，test-plan 以 Coverage note 标明。契约测试需覆盖 `CustomerRepository` 单条/审核实际生成的 Chopper 路径、请求体与响应模型。

### D14 旧测试精确断言迁移
既有 `CustomerLiaisonMysqlTest.minimalFieldsRoundTrip` 断言六字段、五列和旧 JSON 键集；`CustomerLiaisonHttpTest.createLiaisonContract`、`founderAndRelatedEmployeeRead`、`pagingOrderingAndParameterBounds` 断言 `{id,customerId,authorUserId,authorName,liaisonAt,content}` 精确键集。新增字段后这些断言全部需要扩展为九字段（`id/customerId/authorUserId/authorName/liaisonAt/content/status/reviewerUserId/reviewedAt`）加非空才出现的 `reviewComment`，列清单加 `status/reviewer_user_id/reviewed_at/review_comment`。`CustomerLiaisonMysqlTest.createPersistsAndEchoes` 没有精确列/字段集断言，但创始人/员工创建后的旧状态期望需补：创始人 `APPROVED` 且 `reviewerUserId=创始人 id`、`reviewedAt` 非空，员工 `PENDING` 且 reviewer/reviewedAt 为空；不能把创始人免审查写成 reviewer 为空，也不能把它描述成已有六字段/五列断言。test-plan 对这些场景使用待修改 `[ ]` 或明确 Coverage note，不夸大既有覆盖。

## Risks / Trade-offs

- **TargetType 共享面**：`TargetType` 被评论/标签复用，扩枚举有把 liaison id 误当 journal/task 的风险；D4 用 `require()`/`canEdit()` 白名单显式隔离，并配测试覆盖「评论/标签拒绝对接目标」。
- **穷尽 switch 编译面**：`TargetType` 扩枚举使 `CommentService.relatedType()`、`TagService.auditTarget()` 穷尽 switch 编译失败；D4 显式加 `throw` 分支，配「评论/标签拒绝对接目标」测试。
- **构造器签名变更**：`TargetAccess` 新增 `CustomerLiaisonRepository`/`CustomerOperations`、`NotificationDeliveryRules` 新增客户事实依赖、`NotificationOperations` 新增客户布尔权限依赖，会使直接构造它们的测试与配置 bean 编译失败；test-plan 要求同步更新 `TagServiceTest`（6 处）、`TaskHistoryMysqlTest`（`targetAccess` bean，约 line 1227）、`OrganizationTaskNotificationSqliteTest`、`NotificationDeliveryRulesTest`、`InformationalNotificationTest`、`TaskAutomaticApprovalNotificationTest`、`TaskNotificationInboxContractTest`、`TaskNotificationServiceTest`，不能只改生产代码。`custEditMng` 必须走专用 `canManage`，不能复用 `canEdit`。
- **审计敏感内容**：审核审计若顺手复用 `AuditSnapshots.liaison` 会把 `contentSummary`/`authorUserId` 写入 `after_json`；D2 要求专用白名单 shape，并由审计测试断言排除。创始人免审查则相反：必须复用创建审计并在同一快照中写 `status/reviewerUserId/reviewedAt`，不能再追加一条 `CUSTOMER_LIAISON_REVIEW`，否则违反「一次请求一个终态」。
- **免审查语义误实现**：把创始人自建写成无审核、reviewer 为空、先 PENDING 后自批或追加第二条审核审计，都会偏离“创始人本人审核并 fast-forward 到 APPROVED”的免审查语义；D1/D2 的字段、单条创建审计与无通知断言必须同时覆盖。
- **跨客户标识**：所有按 `{id}/liaisons/{liaisonId}` 的读取与审核都必须做 `customer_id == path id` 等值绑定；只做客户授权不是同一件事，测试需直接覆盖 A 路径 + B 记录 id。
- **旧测试断言变更**：如 D14，`CustomerLiaisonHttpTest`/`CustomerLiaisonMysqlTest` 的精确字段/列断言与 Dart fixture 都必须迁移；test-plan 将相关旧 `[X]` 改为待修改或明确 Coverage note。
- **INBOX HQL 复杂度**：`INBOX_WHERE` 是启动期编译的大谓词，新增 CUSTOMER_LIAISON 分支与参数（viewAllCustomers/custEditMng/now）需与 `InboxQuery.bind()` 严格同步，遗漏会导致 count/total/未读错位；D7 以同源谓词保证，测试覆盖列表/total/未读一致。
- **客户查看权动态性**：读取时需重算客户查看权（撤权即时失权），D5/D7 两步与 SQL 谓词都取当前事实，不缓存资格。
- **单次无轮次去重**：`task_revision=0` 是约定常量，任何未来若引入重提需单独设计，不在此变更内。
- **修正刷新边界**：不把客户对接请求加入 `REQUEST_TYPES` 是权威 spec 的收窄决定；若未来权威 spec 扩大刷新范围，需单独变更，不在本变更中预先兼容。
