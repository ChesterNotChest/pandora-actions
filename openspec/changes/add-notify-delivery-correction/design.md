# Design — add-notify-delivery-correction

## Context

- `notification_user`（V39 建、V41 加 `deleted_at`）只有投递/读态/删除态三个时间列，无收件有效性表达；读取端 `filteredInbox` 用 pending 子查询做权限兜底，列表/未读对失权只做读时脱敏。
- 修正编排已有半成品：`RelationLifecycleService`（关系失效、`reconcileUserViewRelations` 查看资格重算）+ `UserDepartureRelationsAdapter`（离职级联、职位变化对账）+ `RelationReadGate`（读前对账门）。通知收件不在链路上。
- 收件人现算逻辑已存在于 `TaskNotificationService`（发布时刻 `canReview`/`canView`/候选集合），但只作用于新建关系。

## Decisions

### D1 数据模型：`delivery_active` 布尔列 + V51 迁移
`notification_user` 增加 `delivery_active BOOLEAN NOT NULL DEFAULT TRUE`。既有行迁移后全部有效，读态/删除态/投递时间不动。版本号按任务指定取 V51（当前库最新为 V48，V49/V50 留给并行变更；跳号风险见 Q-feat-notify-correction-1）。

### D2 统一修正入口：`NotificationDeliveryCorrectionService`
新服务提供 `refreshForUser(userId)` 与 `refreshForUsers(userIds)`，`Propagation.MANDATORY`，语义：对该用户全部未删除收件关系逐条按「事件候选 ∩ 当前权限」重判并翻转 `delivery_active`；幂等（值不变不写）；不新建/删除关系行；不改写读态、删除态、投递时间与共享处理状态。这是通知收件唯一的修正写入口。

### D3 发布时刻的收件人判定固化为两步交集
发布路径沿用既有现算（请求类：`canReview` ∩ `canView`；结果/评论类：候选集合 ∩ `canView`），在规格中固化为「第一步资源权限判断、第二步事件候选细筛、最终取交集」；实现上不重写既有 `publishTaskEvent`/`informational` 的判定次序，只补契约测试锁定交集语义。

### D4 刷新判定规则（按事件类型）
- 请求类（TASK_REVIEW_REQUESTED / TASK_CLOSE_REQUESTED）：候选恒为全体在职人员，重判 = 在职 ∧ `canReview` ∧ `canView`。刷新路径的目标可用性与查看权统一走 `TargetAccess.canView`（覆盖任务/日志停用），不使用发布路径的 `TaskPermission.canView` 变体，避免两套 canView 语义漂移。
- 结果类（四类审核/验收结果）：候选 = 任务创建者 ∪ 当前有效关联人；重判 = 在职 ∧ `canView` ∧ 属于候选。
- 任务评论：候选 = 任务创建者 ∪ 有效关联人 ∪ 历史有效评论作者；重判同上。
- 日志评论：候选 = 日志创建者 ∪ 历史有效评论作者；重判同上。
- `TASK_ASSIGNED` / 历史 `TASK_CONTENT_UPDATED`：候选为「事件发生时的特定人员」，事后不可重建，重判只保留历史候选身份（在职 ∧ `canView`），不因关联变化撤销。
- 目标不可用（任务/日志停用）由 `TargetAccess.canView` 统一判 false，不单独分支。
- 权限恢复翻回有效不构成补发：不新建关系、不改读态、不发事件（与主规格「后来获得权限者不补发」一致）。

### D5 触发接入（修正编排末位）
- `RelationLifecycleService.reconcileUserViewRelations(userId)` 末尾调用 `refreshForUser(userId)`——职位/授权变化与读前对账门（`RelationReadGate`）都经过它，无需改动 `RelationReadGate` 与 `UserService`。
- `RelationLifecycleService.disableTeamRelationsForTeam(teamId)` / `disableTeamRelationsForDepartment(deptId)`：失效前收集受影响用户（成员 + 涉及团队负责人 + 部门负责人），失效后 `refreshForUsers`。
- `UserDepartureRelationsAdapter.cascadeDeparture(userId)` 末尾调用 `refreshForUser(userId)`（离职路径绕过 reconcile，直接做仓储失效，需要显式接入）。
- 任务删除路径（`disableTaskRelationsForTask`）不接入：用户权限未变，读时脱敏与待处理过滤已覆盖；避免按任务全量刷收件的额外扫描（见 Risks）。
- 运维全量重算 `reconcileAllViewRelations()` 不接入：它是批量运维入口，不表达单人权限事实变化；受影响用户经读前对账门（`RelationReadGate` → `reconcileUserViewRelations`）在各自下一次访问时自愈，避免全表扫描。
- 负责人任命钩子不接入：属另一变更范围（Q-feat-notify-correction-5）。

### D6 读取与处理授权
- `NotificationRepository.filteredInbox` 的 pending 分支增加 `u.deliveryActive=true`（只进 pending 子查询，不进列表成员资格与未读分支——未读统计口径不变，见 Q-feat-notify-correction-4）。
- `TaskNotificationService.render`：`canProcess` 增加 `relation.isDeliveryActive()` 条件；列表成员资格、脱敏、已读/未读/删除语义不变。

### D7 越界声明
不实现：任务负责人字段与顺延、创建人/负责人编辑规则、「任务负责人」候选集合（候选表按现状写，Q-feat-notify-correction-3）、组织删除归档、离职复职流程。修正编排中的「任务负责人顺延→审核资格重算→通知刷新」三步里，本变更只落第三步；前两步由既有 `reconcileUserViewRelations` 及后续变更承接。

## Risks / Trade-offs

- **迁移跳号**：V51 之上无 V49/V50，若并行分支后合入同名区间迁移，Flyway 乱序会启动失败；CI 与启动验证兜底（Q-feat-notify-correction-1）。
- **读门成本**：`reconcileBeforeRead` 每次用户访问多一组「本人收件关系 → 事件」查询；按用户收件行数线性，当前量级可接受；值不变时无写。
- **刷新与发布同事务锁竞争**：刷新只写 `notification_user` 本人行，与发布的插入不冲突；MySQL 行锁粒度足够。
- **双向翻标的语义风险**：权限恢复使旧通知重新出现在待处理之外的可读列表（本来就在），不产生新红点之外的行为变化；单向方案会违反「按当前组织事实重算」的幂等修正目标（Q-feat-notify-correction-2）。
