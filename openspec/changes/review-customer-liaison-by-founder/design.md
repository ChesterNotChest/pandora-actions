# Design

## Context

当前 `CustomerLiaisonService.create()` 直接落库并立即对所有客户查看权者可见，无状态、无审核、无通知。通知体系（`NotificationOperations`/`NotificationDeliveryRules`/`NotificationRepository` 的 INBOX HQL）目前只认 `TargetType.TASK`/`JOURNAL`，投递两步为「资源查看权 → 事件候选」，候选与去重都围绕任务语义（`task_revision`、`requestNotificationId`、`activeRequestNotificationId` 轮次指针）。客户对接是单次创建→审核，无重提/编辑/轮次/顺延，故不能照搬任务轮次模型。

权限事实：`cust` 矩阵下创始人 `view/edit=mng`，管理员 `view=slf、edit=stp`，故「创始人」= 客户 `edit=mng`（`CustomerOperations.requireManagement()` 已封装）；`CustomerOperations.requireVisibleCustomer()` 是客户详情唯一可见性入口（`viewAll`=mng 或本人有效 `customer_user`）。

## Goals / Non-Goals

**Goals:**
- 新增对接记录进入 `PENDING`，仅作者+创始人可见；创始人审核后 `APPROVED`（全客户查看权者可见）或 `REJECTED`（仍作者+创始人可见）。
- 复用既有请求式通知（CUSTOMER_LIAISON 目标 + 三事件），请求投创始人、结果投作者（作者仍看权时）。
- 处理幂等/竞态回滚/单条审计，通知创建与业务同事务。
- 前端紧凑状态 + 创始人审核按钮 + 通知落点。

**Non-Goals:**
- 不做编辑/重提（重提=重新新增一条新记录）。
- 不新增推送 infra、审批平台、附件、后台大架构、兼容备份。
- 不新增权限资源或「Scope」框架；不引入通用平台。
- 不引入 `createdAt/updatedAt/deletedAt` 通用列（主规格现无此例外，继续不加）。

## Decisions

### D1 最小字段与迁移 V67
`liaison` 新增：`status`（`VARCHAR`，`PENDING|APPROVED|REJECTED`）、`reviewer_user_id`（可空 `BIGINT`）、`reviewed_at`（可空 `DATETIME(3)`）、`review_comment`（可空 `TEXT`，有值才在响应出现）。`reviewer_user_id/reviewed_at` 仅在审核后非空。新迁移 `V67__customer_liaison_review.sql`。既有 `authorName` 投影与排序 `liaisonAt DESC, id DESC` 不变。

`review_comment` 复用任务审核的「无必填理由」约定：审核请求体只接受 `decision`（`ACCEPT|REJECT`）与可选 `reviewComment`，不引入必填特例；通知 `resolutionReason` 仍为「同意/驳回」与任务一致，自由理由仅落在 `review_comment` 列。

### D2 审核端点与权限
新增 `POST /api/customers/{id}/liaisons/{liaisonId}/review`，权限 `CustomerOperations.requireManagement()`（`cust edit=mng` ⟺ 创始人）。实现：锁 `liaison` 行（`SELECT … FOR UPDATE`）复核 `status=PENDING`，否则 `STATE_CONFLICT`；写入状态/reviewer/reviewed_at/review_comment → 结案请求通知 → 发布结果通知 → `CUSTOMER_LIAISON_REVIEW` 审计，同一事务，失败整单回滚。并发下至多一次成功。

### D3 通知事件与目标类型（不套任务轮次）
`TargetType` 加 `CUSTOMER_LIAISON`；`NotificationEventType` 加 `CUSTOMER_LIAISON_REQUESTED/APPROVED/REJECTED`，并把 `request()` 扩展到含 `CUSTOMER_LIAISON_REQUESTED`（使构造时 `resolutionState=OPEN`）。单次无轮次：去重键 `task_revision` 用常量 `0`（每条记录至多一请求一结果）。结果事件 SHALL 复用通知既有的 `requestNotificationId` 引用对应请求事件（这是通知共享的请求/结果配对事实，供详情从请求取处理人/时间/结果），MUST NOT 引入 `task.activeRequestNotificationId` 任务轮次指针；结果事件仍以 `recordProcessor()` 保存真实处理人/时间/结果。

### D4 TargetType 共享边界（评论/标签不误接受对接）
`TargetType` 同时被 `TargetAccess`（`TagTargetModule`，评论与标签共享）使用。必须局部隔离：
- `TargetAccess.require()`（评论/标签写路径）显式只接受 `TASK|JOURNAL`，`CUSTOMER_LIAISON` 抛「目标类型不支持」，防止把 liaison id 当任务/日志处理。
- `TargetAccess.canView()` 新增 `CUSTOMER_LIAISON` 分支，仅供通知投递使用，委托 `CustomerOperations` 的客户查看权判断（`viewAll` 或本人有效 `customer_user`）。
- 评论/标签的读取与写入不新增对对接记录的任何接受路径。

### D5 两步投递（客户查看权 → 事件候选）
`NotificationDeliveryRules.deliverable()` 新增 `CUSTOMER_LIAISON` 分支：第一步沿用客户查看权；第二步请求候选=当前在职且 `cust edit=mng` 的创始人，结果候选=该记录作者。作者撤权后第一步不通过，不再建立结果收件关系；历史请求关系保留但不授予当前访问权。处理后请求对仍合资格的创始人候选仍可见但 `canProcess=false`。审核从客户详情入口执行，不要求先读通知，个人删除请求通知不影响详情审核（审核资格与通知关系分离）。

### D6 创始人解析
请求投递与审核资格 SHALL 复用 `UserFactsPort`/`UserRepository` 既有的创始人候选（`findByPosition(Position.FOUNDER)`）叠加当前在职与 `cust edit=mng` 准则，得到全部合资格创始人，MUST NOT 跨模块复用 `TaskOrganizationFacts.founderId()`（任务模块的单一兜底审核人）。全部合资格创始人各建一条请求收件关系；业务审核仍由 `liaison` 行锁保证至多一次成功。不另建创始人白名单或第二套权限规则。

### D7 收件箱 SQL 扩展（NotificationRepository.java）
`NotificationRepository.INBOX_WHERE`（HQL）与 `InboxQuery`、`inboxRowsForUser`、`requestTargetIdsForUser`、category 映射需同步扩展，count/page/unread 同源，且事件候选 MUST 在读取时动态重算、与 `NotificationDeliveryRules.deliverable()` 同源，不把投递时的角色固化当作候选凭据：
- `InboxQuery` 新增 `viewAllCustomers`（`cust view=mng`）与业务时刻 `now`（customer_user 有效性）。
- `CUSTOMER_LIAISON` 分支先做客户查看权（目标客户存在且 `viewAllCustomers=true` OR 本人有效 `customer_user` 行），再按事件类型筛查候选：`CUSTOMER_LIAISON_REQUESTED` 须用户当前 `cust edit=mng`（创始人），`CUSTOMER_LIAISON_APPROVED/REJECTED` 须用户为该记录作者；处理后请求仍对原候选可见但 `canProcess=false`（`resolutionState≠OPEN` 即不可处理）。
- `PENDING` 筛选分支增加 `CUSTOMER_LIAISON_REQUESTED` 且 `resolutionState=OPEN` 且对应 liaison `status=PENDING` 的判据。
- REVIEW 分类（`NotificationOperations.page` 的 `case REVIEW`）纳入三个新事件；`request()`/`resultTypes` 分类列表同步。

### D8 单条读取定位端点
新增 `GET /api/customers/{id}/liaisons/{liaisonId}`，校验与列表同源（先客户详情授权，再状态可见性），供通知跳转到不在第一页的历史记录时定位。APP 从通知携带 `customerId + liaisonId` 请求该端点展示/定位，不依赖无限扫描分页，也不可只打开客户而漏掉目标。该端点是只读、不写库，不可见或不存在时与列表同源拒绝。

### D9 条件 GET 与后台 poller
`NotificationConditionalGetFilter` 基于响应正文 SHA-256 生成强 ETag，新请求/结果事件、读态变化、liaison 写都会改变正文即改变 ETag，无需新增失效键；确认新事件进入 REVIEW 分类后列表正文随之变化即可。后台通知 poller 通过 `NotificationRepository.page(conditional:true)` 读取并发布未读项，不按事件类型过滤，故新事件自动发布；但需更新 `NotificationItem` 分类（`request/informational/settled/stateLabel`）识别 `CUSTOMER_LIAISON_REQUESTED` 为请求、`APPROVED/REJECTED` 为结果，并重生成 swagger 枚举（`openapi.enums.swagger.dart` 派生自 openapi.json）。

## Risks / Trade-offs

- **TargetType 共享面**：`TargetType` 被评论/标签复用，扩枚举有把 liaison id 误当 journal/task 的风险；D4 用 `require()` 白名单显式隔离，并配测试覆盖「评论/标签拒绝对接目标」。
- **INBOX HQL 复杂度**：`INBOX_WHERE` 是启动期编译的大谓词，新增 CUSTOMER_LIAISON 分支与参数需与 `InboxQuery.bind()` 严格同步，遗漏会导致 count/total/未读错位；D7 以同源谓词保证，测试覆盖列表/total/未读一致。
- **客户查看权动态性**：读取时需重算客户查看权（撤权即时失权），D5/D7 两步与 SQL 谓词都取当前事实，不缓存资格。
- **单次无轮次去重**：`task_revision=0` 是约定常量，任何未来若引入重提需单独设计，不在此变更内。

## 待答（未决，不造结果分支）

1. **创始人本人新增是否免审**：创始人作为作者新增对接记录时，是否仍需显式审核，还是沿任务「自审即免审」即时通过。当前规格按「所有新记录进入 PENDING 由创始人审核」统一表述，未写自审分支；若答案改为免审，需回头在 `backend--customer-liaison` 的「新增进入待审」与通知「请求仅创始人」上补自审即通过的例外。
2. **已有历史记录是否回填审核状态**：V67 之前已存在的 `liaison` 行无 `status`。当前规格按「所有记录都有合法 status」的稳态表述，未写回填行为；若需回填（建议 `APPROVED`）或保留无状态并另行可见性处理，需在迁移与 GET 可见谓词上补对应规则。
