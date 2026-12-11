# Proposal

## Why

客户对接记录当前 `POST /api/customers/{id}/liaisons` 即写即显示、无任何审核：任何有客户查看权的人员新增的记录立即对所有同客户查看者可见。业务要求所有新增对接记录由创始人审核，通过后才正式可见，并向创始人/作者产生审核请求与结果通知。

## What Changes

- 新增对接记录不再立即对所有人可见：进入 `PENDING`，仅作者与创始人可见，等待创始人审核。
- 对接记录由两态（无状态）改为三态 `PENDING / APPROVED / REJECTED`，并持久化 `reviewerUserId`、`reviewedAt`；`reviewComment` 复用任务审核的「拒绝理由可选」约定，非必填、不引入必填特例。
- 新增创始人审核端点（接受/驳回），仅创始人（客户 `cust edit=mng`）可执行；同一事务更新状态、结案请求通知、发布结果通知并追加一条审计。
- `GET /api/customers/{id}/liaisons` 按状态可见性过滤：`APPROVED` 对所有有客户查看权者可见；`PENDING/REJECTED` 仅作者与创始人可见，一套 count/page 同源；并新增 `GET /api/customers/{id}/liaisons/{liaisonId}` 单条读取，供通知跳转到不在第一页的历史记录时定位（同状态可见与客户权校验）。
- 复用既有请求式通知：新增 `CUSTOMER_LIAISON` 目标类型与 `CUSTOMER_LIAISON_REQUESTED/APPROVED/REJECTED` 三类事件；请求投递创始人、结果投递作者（作者仍对客户有查看权时）。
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

- 数据：`liaison` 表新增 `status`、`reviewer_user_id`、`reviewed_at`（可选 `review_comment`），迁移 V67。
- 服务端：`CustomerController` / `CustomerLiaisonService` / `CustomerLiaisonRepository` / `Liaison` / `CustomerDtos`；`NotificationEventType` / `TargetType` / `Notification` / `NotificationOperations` / `NotificationDeliveryRules` / `TargetAccess` / `NotificationRepository`（INBOX HQL 与 InboxQuery）/ `NotificationDtos`；`AuditAction`。
- 客户端：`notification_repository.dart`（事件分类）、后台通知 poller 事件识别、swagger 生成枚举（openapi.json 派生）。
- 不改：主规格其他能力、通用平台、通知推送 infra、审批平台、附件、编辑/重提入口（重提=重新新增新记录）。
