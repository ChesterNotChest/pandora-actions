# Design — add-notify-delivery-correction

## Context

- `notification_user`（V39 建、V41 加 `deleted_at`）只有投递/读态/删除态列；dev 最新迁移为 V48。
- 读路径现状：`TaskNotificationService.page` 用 `NotificationRepository.filteredInbox`（JPQL 内做 pending 权限过滤），`render` 对失权收件人返回脱敏详情（availability=FORBIDDEN），未读统计 `countByUserIdAndReadAtIsNull` 不排除任何关系。
- 修正编排已有：`RelationLifecycleService`（`reconcileUserViewRelations`、组织停用）+ `UserDepartureRelationsAdapter`（离职级联）+ `RelationReadGate`（读前对账门）。通知不在链路上。

## Decisions

### D1 资格派生不落列
不新增 `delivery_active`、资格索引或加列迁移（规格任务明确要求不新增此类列与对应迁移）。资格 = 纯资源查看权限 ∩ 事件候选 ∩ 本人未删除关系，全部派生。

### D2 资格谓词单点：`NotificationDeliveryRules`
新组件集中实现两步派生（`deliverable(user, event)`），供读路径与刷新入口共用，杜绝两套判定：
- 公共前置：`facts.findFresh(user)` 在职；`targetAccess.canView(actor, type, targetId)`（覆盖任务/日志停用与归档，普通资源权限，无归档专用放行）。
- 请求类（TASK_REVIEW_REQUESTED / TASK_CLOSE_REQUESTED）：另须 `permissions.canReview(user, task.creatorId)` 且任务未停用。
- 结果四类：候选 = 任务创建者 ∪ 有效关联人。
- 任务评论：候选 = 创建者 ∪ 有效关联人 ∪ 有效评论作者（participantIds）。
- 日志评论：候选 = 日志创建者 ∪ 有效评论作者。
- TASK_ASSIGNED / 历史 TASK_CONTENT_UPDATED：事件时点候选不可重算，以本人未删除关系为历史候选凭据（只做前置判断）。
- 候选中排除操作者的发布期规则不带入派生（派生只判「是否该看见」，历史操作者自己的关系仍有效）。

### D3 读路径统一（TaskNotificationService）
- `page`：新增仓储查询 `inboxForUser`（本人未删除关系 ∧ category/unread 过滤，按 occurredAt desc、id desc 排序，无分页），取回本人关系全集（有界）后在内存派生资格、过滤、再分页；total/last 与列表同源。替换 `filteredInbox`（pending 的 JPQL 权限过滤随之删除）。
  - 两难记入 QUESTIONS（feat-notify-correction-2）：资格派生含逐事件权限调用，无法在 JPQL 表达；本人关系全集有界，内存派生满足「筛选、total、last 同源并在分页前执行」的语义意图。
- `unread`：同一派生过滤后计数。
- `detail`：成员资格（未删除关系）∧ 派生资格，否则拒绝（不再脱敏）。
- `read` / `markUnread`：同 detail 资格（标读资格统一）；标读幂等与 READ_COMMITTED 并发语义不变。
- `delete`：保持既有成员资格校验（资格失效不改写个人删除，删除仍允许，便于用户清理列表）——两难记入 QUESTIONS（feat-notify-correction-4）。
- `render`：删除 FORBIDDEN 脱敏分支（availability 仅 AVAILABLE/UNAVAILABLE）；canProcess 与读取授权分离。现有 `current` 判定的全组条件**原样保留**：`resolutionState==OPEN ∧ task.activeRequestNotificationId==n.id ∧ 事件类型与任务状态匹配`（替代/已失效/状态不符的请求一律不可处理），canProcess = current ∧ `permissions.canReview`；资格不符者在 page/detail 入口已被拒绝，render 不再处理失权回退。
- 待处理筛选（PENDING）在派生资格成立的事件上复用同一 `current` 全组判定再叠加「当前可处理」。

### D4 修正入口：`NotificationDeliveryCorrectionService`
`refreshForUser(userId)` / `refreshForUsers(userIds)`，`Propagation.MANDATORY`，幂等：
1. 不在职（facts 缺失）直接跳过，不为其建立关系。
2. 开放请求补齐：扫描当前 OPEN 的请求类事件（数量有界），对每个未停用任务判定 `canReview ∧ canView`，成立则 insert-if-absent。
3. 相关目标事件补齐：用户为创建者/有效关联人的未停用任务 ∪ 用户为有效评论作者的任务/日志（新增 `CommentRepository.targetIdsByAuthor`、`JournalRepository` 按创建者查询），取这些目标的全部事件，逐一派生资格，成立则 insert-if-absent。
4. insert-if-absent：已存在关系（含已个人删除）跳过，不复活；新行 deliveredAt=刷新时刻、readAt=null。
5. 不产生新事件、不改请求轮次、跳过停用目标（`findByIdAndDisabledFalse`）。
- 范围两难记入 QUESTIONS（feat-notify-correction-3）。

### D5 触发接入（修正编排末位）
- `RelationLifecycleService.reconcileUserViewRelations(userId)` 末位调用 `refreshForUser`（职位/授权变化与读前对账门都经此）；用户不在职分支同样调用（内部自然跳过）。
- `disableTeamRelationsForTeam` / `disableTeamRelationsForDepartment`：失效前收集受影响用户（成员+负责人），失效后刷新。
- `UserDepartureRelationsAdapter.cascadeDeparture` 末位调用（离职用户自身会被跳过，编排完整性保持）。
- 负责人顺延、审核资格重算不在本变更实现（越界声明见 D7）；编排的前两步由既有 reconcile 链路及后续变更承接。

### D6 归档边界
归档（停用）任务：`targetAccess.canView` 判 false → 资格不成立，历史通知从列表/未读剔除、详情拒绝（使用普通资源权限，无归档 getter）；刷新入口跳过；无新通知。不调用任何管理员归档 getter。

### D7 越界声明
不实现：任务负责人字段与顺延、创建人/负责人编辑规则、组织模型（user 归属字段）、组织删除归档区域、复职流程、归档任务的任务级处理规则。「负责人顺延 → 审核资格重算 → 收件关系刷新」编排中本变更只落第三步的收件刷新入口与派生读取。

## Risks / Trade-offs

- 内存派生分页：本人关系全集有界（个人通知量），逐事件权限查询为常数次目标加载；量级可接受，换取 total/last 与列表严格同源。
- 刷新范围扫描：开放请求数量有界；目标集按用户关联/创建/评论圈定，避免全表扫描。
- 未读口径变化：失权通知退出未读计数，属规格明确的语义修改（delta 已改写对应 requirement）。
