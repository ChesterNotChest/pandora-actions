# Proposal

## Why

客户对接记录当前 `POST /api/customers/{id}/liaisons` 即写即显示、无任何审核：任何有客户查看权的人员新增的记录立即对所有同客户查看者可见。业务规则是：员工新增先进入待审，由创始人显式接受/驳回，并向创始人/作者产生审核请求与结果通知；创始人自己新增的记录称为「免审查」——由创始人本人在创建事务内完成审核并 fast-forward 到 `APPROVED`，写入真实审核事实，不进入待审队列、不产生通知。所有新记录在通过/驳回终态都带真实审核人/审核时刻。

## What Changes

- 新增对接记录按作者身份分流：创始人自己新增按「免审查」处理，由本人在创建事务内完成审核并 fast-forward 到 `APPROVED`，写入 `reviewerUserId=作者`、`reviewedAt=免审查完成时刻`（不是用户填写的 `liaisonAt`）；非创始人新增进入 `PENDING`，`reviewerUserId/reviewedAt` 为空，仅作者与创始人可见，等待创始人显式审核。免审查由创始人本人审核并快速推进到 APPROVED，记录真实审核人与审核时刻，且不产生待审请求/结果通知。既有 `liaison` 行在迁移时回填 `APPROVED`；历史行没有审核事实，`reviewerUserId/reviewedAt` 保持 NULL，不伪造审核人。
- 对接记录由两态（无状态）改为三态 `PENDING / APPROVED / REJECTED`，并持久化 `reviewerUserId`、`reviewedAt`：`PENDING` 时为空，创始人免审查或创始人显式审核后为真实审核人与时刻；`reviewComment` 是本变更独立引入的可选字段，非必填：trim 后为空存 NULL、非空最长 2000 码点，响应按 `@JsonInclude(NON_NULL)` 在空值时省略键；任务审核请求只接受 `decision`/`requestNotificationId`、本就没有自由理由字段，因此不把它描述为「任务审核已有的理由约定」。
- 新增创始人审核端点（接受/驳回），仅创始人（客户 `cust edit=mng`）可执行；端点只处理员工新增的 `PENDING` 记录，创始人免审查记录已终态、不进入该端点。审核目标必须与路径客户等值绑定，跨客户记录按不存在处理；同一事务更新状态、结案请求通知、发布结果通知并追加一条专用白名单审计（仅 `liaisonId`/`decision`/`reviewerUserId`，不落正文、`contentSummary`、作者、`reviewComment` 或自由文本）。
- 审计语义：创始人自建与免审查属于同一个创建请求，按「一次请求一个终态」只追加一条 `CUSTOMER_LIAISON_CREATE` 成功审计，其 after 快照包含 `status`、`reviewerUserId`、`reviewedAt` 以体现免审查结果；不追加 `CUSTOMER_LIAISON_REVIEW`。只有员工待审记录的显式审核端点追加 `CUSTOMER_LIAISON_REVIEW`。
- `GET /api/customers/{id}/liaisons` 按状态可见性过滤：`APPROVED` 对所有有客户查看权者可见；`PENDING/REJECTED` 仅作者与创始人可见，一套 count/page 同源；并新增 `GET /api/customers/{id}/liaisons/{liaisonId}` 单条读取，供通知跳转到不在第一页的历史记录时定位（同状态可见与客户权校验）。
- 复用既有请求式通知：新增 `CUSTOMER_LIAISON` 目标类型与 `CUSTOMER_LIAISON_REQUESTED/APPROVED/REJECTED` 三类事件；仅员工新增 `PENDING` 时请求投递创始人，结果投递作者（作者仍对客户有查看权时）；新建事件接入同 PR 的 EMAS after-commit 系统推送，创始人免审查不产生请求或结果通知、不推送。
- 前端：客户详情对接列表加紧凑状态与创始人审核按钮；通知中心加新事件展示与「前往处理/查看客户」落点。

## Capabilities

### New Capabilities

（无。本变更全部落在既有能力上，不新增能力路径。）

### Modified Capabilities

- `backend--customer-liaison`: 新增由「即写即见」改为待审 + 三状态 + 创始人审核 + 状态可见过滤。
- `backend--notification`: 新增 CUSTOMER_LIAISON 目标类型与审核请求/通过/拒绝三类事件及投递/处理规则。
- `backend--admin-audit-log`: 新增客户对接审核动作码的审计。
- `frontend--field-customer-detail`: 对接记录状态展示与创始人审核入口、待审可见。
- `frontend--field-notification`: 客户对接审核通知的展示与目标落点。

## Impact

- 数据：`liaison` 表新增 `status`（`NOT NULL DEFAULT 'APPROVED'` + `CHECK (status IN ('PENDING','APPROVED','REJECTED'))`）、`reviewer_user_id`、`reviewed_at`（可选 `review_comment`），迁移 V67.1（`V67_1__customer_liaison_review.sql`）；历史行显式回填 `APPROVED`，因无审核事实而保持 `reviewer_user_id/reviewed_at` 为空。V67.1 同时 drop/recreate V40 的 `ck_notification_type`/`ck_notification_target_event` 与 V54 的 `ck_notification_event`，容纳 CUSTOMER_LIAISON 目标及三事件；`ck_notification_target_event` 的 TASK 分支改为任务事件显式全集，防止 TASK 目标放行 CUSTOMER_LIAISON 事件；只重建这三个 CHECK，不改事件表结构。
- 服务端：`CustomerController` / `CustomerLiaisonService`（page/count 同源谓词、GET/review 的 `liaison.customer_id == path id` 等值绑定、创建时创始人免审查写入 reviewer/reviewedAt）/ `CustomerLiaisonRepository` / `Liaison` / `CustomerDtos` / `CustomerOperations`（boolean `canView`、专用 `canManage`，供投递与 InboxQuery 使用）；`NotificationEventType` / `TargetType` / `Notification`（request/result specialized factory）/ `NotificationOperations`（REVIEW 分类、render/canProcess、Detail.customerId）/ `NotificationDeliveryRules`（先 CUSTOMER_LIAISON 再任务 request）/ `TargetAccess`（注入 `CustomerLiaisonRepository` 解析 customerId 后做 boolean `canView`）/ `NotificationRepository`（HQL 与 InboxQuery 增加 `custEditMng`）/ `NotificationDtos`；`CommentService`（relatedType 穷尽 switch）/ `TagService`（auditTarget 穷尽 switch）显式拒绝 CUSTOMER_LIAISON；`NotificationDeliveryCorrectionService` 的 `REQUEST_TYPES` 保持仅 TASK 审核/验收/交接（依据权威 notification spec，见 design D11）；`AuditAction` / `AuditSnapshots`（新增审核审计专用白名单，并扩展 `liaison` 创建快照含 `status`/`reviewerUserId`/`reviewedAt`；创建审计与审核审计两类快照彼此独立）。
- 客户端（前端）：`lib/field/features/customer/customer_models.dart` 的 `CustomerLiaison` record、`customer_projection_codec.dart` 的 `liaison` 解析、`customer_repository.dart` 的单条读取/审核接口、`customer_api_repository.dart` 的 LiaisonItem 解析与审核/单条读取 API、`field_customer_detail_page.dart` 的状态/审核入口/单条定位（controller 只复用既有分页控制器）；`lib/field/features/notifications/notification_repository.dart` 的 `NotificationItem.customerId` 与事件分类/stateLabel、`notification_api_repository.dart` 的 Detail 解析（新增 customerId）、`notification_pages.dart` 的「前往处理/查看客户」导航；EMAS 点击 payload 固定 `ownerUserId:notificationId`，冷/热启动先校验账号一致再打开 `/notifications/:id`，Detail 重新请求得到 `customerId` 与 `targetId(liaisonId)` 后用单条接口定位；账号不匹配丢弃且不导航，不依赖本地通知快照或后台轮询；`pandora_server/openapi.json` 与 `pandora_actions/openapi/openapi.json` 两份 OpenAPI snapshot，以及 `openapi.swagger.dart`/`openapi.swagger.g.dart`/`openapi.swagger.chopper.dart`/`openapi.enums.swagger.dart` 全部重生成；同步迁移 Dart 测试 fixture/fake（`customer_liaison_test.dart::_liaison`、`customer_api_repository_test.dart`、`customer_detail_page_test.dart`、`customer_navigation_test.dart`、`customer_visual_preview_test.dart`、`style_preview_support.dart` 及通知测试的 `NotificationItem` fixture）。
- 不改：主规格、实现代码、审批平台、附件、编辑/重提入口（重提=重新新增新记录）；不新建独立通知推送 infra，三事件接入同 PR 的 EMAS 通用 after-commit 调度。
