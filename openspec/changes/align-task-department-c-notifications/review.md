# Plan Review

## Review Record

- Change: `align-task-department-c-notifications`（A—E 分工拆分后本变更承载通知与权限关联修正的规格 delta）
- 拆分说明：原 `align-task-department-organization-permissions`（PR #87）已按 A—E 无损拆分为五个独立 change；与拆分前重复的本变更旧版实现工件（曾归档为 `2026-11-22-add-notify-delivery-correction`）已删除，实现层在拆分后的规格上重新走 Anvil 范式。

## 实现验证记录（2026-11-22，PR #89）

对照本变更 specs（backend--notification、standard--backend-data-model-common 通知部分）与实现静态走审 + CI 核实：

- **两步资格派生**：`NotificationDeliveryRules` 集中实现「资源查看 ∩ 事件候选 ∩ 在职 ∩ 本人未删除关系」，列表/total/未读/详情/标读/待处理共用同一谓词（D9），无通知层复制的角色名单。
- **脱敏回退完整退役**：`render` 无 FORBIDDEN 分支，存量失权脱敏断言全部改为资格拒绝断言（D9「完整删除」要求）；旧 `filteredInbox`、pending 的 JPQL 权限过滤、脱敏放行路径均已移除。
- **修正入口**：`NotificationDeliveryCorrectionService.refreshForUser(s)` 幂等补齐（MANDATORY、insert-if-absent、deliveredAt=刷新时刻、不复活个人删除、跳过归档目标），接入 `RelationLifecycleService` 末位、组织停用与离职级联（D8 末位、D13 有界重算）；负责人顺延与审核资格重算不在通知模块实现（D8，B 提供端口）。
- **归档边界**：派生谓词走普通资源权限，无归档 getter 调用；刷新跳过停用目标（D9 归档段）。
- **无加列**：`NotificationMigrationMysqlTest` 断言无 V5x 迁移与资格列（D13）。
- **测试映射**：test-plan.md 已按本变更 Requirement/Scenario 逐项映射到真实测试方法并随 CI（run 44980648042：backend/contract/contract-skeleton/specs/pr-format 全绿）核实勾选；依赖 A/B（responsible_user_id、负责人顺延、部门锚点）的场景仅保留 Coverage note（QUESTIONS Q5/Q6），实现以创建者代理保持谓词与规格语义等价。
- **范围复核**：无越界——统一修正端口（D8 端口面）、组织模型、归档树等均不在本变更实现；QUESTIONS Q7 记录 dev 基线前端失败为跨分工事项。

## VERDICT: APPROVE

## 分工审查响应记录（2026-11-22，第二轮）

针对 C change 审查（Request changes）逐项处置：

- **P1 统一修正编排端口**：新增 `ports.OrganizationFactCorrection`（C 维护，D8）：`userFactChanged/userDeparted/taskWritten`；`OrganizationFactCorrectionService` 按固定顺序编排「负责人顺延 → 审核资格重算（B 端口落地前为显式空段）→ 通知收件关系刷新」。组织停用、离职级联、任务写命令（create/edit/resubmit/review/terminate、replaceAssignees）全部经端口接入；`MANDATORY` 传播保证端口只在写事务内生效。
- **P2 普通读取不写**：`reconcileUserViewRelations` 不再触发任何通知写入；`NotificationDeliveryMysqlTest::ordinaryReadNeverWritesNotificationRelations` 回归（读取门后计数不变，端口调用后补齐）。
- **P1 结果候选拆分**：`belongsToCurrentCandidates` 拆为 `belongsToResultCandidates`（创建者 ∪ 有效关联人）与 `belongsToCommentCandidates`（各自候选 + 历史评论作者）；`NotificationDeliveryRulesTest::resultCandidatesExcludeCommentOnlyParticipants` 回归。
- **P2 刷新保留作者排除**：`deliverable` 对评论事件排除本次作者；`NotificationDeliveryMysqlTest::refreshKeepsAuthorExclusionAndResultCandidatesExcludeCommentOnlyUsers`、`InformationalNotificationTest::replayKeepsAuthorExclusionAndBackfillsNewlyEligibleCommentRecipients` 回归。
- **P2 时点事件旁路删除**：`refreshForUser`/`refreshForTask` 跳过 ASSIGNED/CONTENT_UPDATED 不补投；`NotificationCorrectionServiceTest::timePointEventsAreNeverBackfilled`、`NotificationDeliveryMysqlTest::taskWritesRouteThroughCorrectionPortAndNeverBackfillTimePointEvents` 回归（真实关联写命令触发端口，断言第一轮 ASSIGNED 不被补投给后来者）。
- **P2 重放合同修正**：发布重放改为按当前规则为当前新合格者 insert-if-absent 补齐（查看型沿用作者排除与查看权过滤；时点型只补本次合法新增）；重写 `TaskNotificationServiceTest::replayBackfillsNewlyEligibleRecipientsWithoutRewritingExistingRows`、`replayOfAssignedEventKeepsPublicationTimePointContract`，test-plan 映射同步更新。
- **P2 legacyManual 删除**：处理人/时间只取共享请求记录上的真实快照，历史缺失保持缺失；`render` 不再用通知作者与发生时间猜测补造。
- **P2 分页合同如实标注**：实现为本人有界关系集上的同源内存分页（筛选、total、last 同源，非数据库分页）；已在 tasks.md 第 2 项与本文如实标注，边界理由见 QUESTIONS Q2（逐条派生资格无法下推为单条 SQL 谓词）。
- **测试走真实写入口**：`NotificationDeliveryMysqlTest` 全部经真实业务写命令（users 事实变更 + 端口、`TaskUserService.replaceAssignees`、`tasks.create/review`）触发补齐，不再以手工调用修正服务内部方法掩盖接入。

## VERDICT: APPROVE（响应后）

## 二审响应记录（2026-11-22，提交 732a1f12 审查）

逐项处置（如实区分完成与未完成）：

- **[P1] 受影响集合定位**：`OrganizationFactCorrectionService` 不再只刷新传入人员——人员事实变化（含离职）除刷新本人外，对全部开放请求事件按当前事实重判（`refreshOpenRequestsForCurrentEligible`，与发布同一候选枚举：在职 ∧ canReview ∧ canView），为调岗/任命后新获得审核资格的上级补齐关系；规模受开放请求数约束，不做全库重算。**未完成（依赖 B）**：负责人顺延与唯一审核人解析端口未落地，编排头部接入位固定于实现类，相关场景（顺延后新负责人补行）如实记录未完成，不以空段或旧规则冒充完成。
- **[P1] 负责人/唯一审核人权威事实**：`responsible_user_id`（A）与唯一审核人解析（B）尚无权威来源，创建者代理与 `canReview` 旧资格保留运行，已在 tasks.md 任务 1 与 QUESTIONS Q6 明确标注为**未完成依赖**，不作为候选表完成声明；Q6 不构成修改 SPEC 的授权。
- **[P2] 职位变更与标签写入口接入**：`UserService.update` positionChanged 分支在用户行锁事务内经端口 `userFactChanged`；`TagService.mark` 实际变更分支经端口 `taskWritten`；真实入口单测 `UserServiceTest::positionChangeRoutesThroughFactCorrectionPort`（职位变更触发、非职位变更不触发）与 `TagServiceTest::taskTagChangeRoutesThroughFactCorrectionPort`（实际变更触发、原样重放不触发）。
- **[P2] 未读断言范围**：`taskWritesRouteThroughCorrectionPortAndNeverBackfillTimePointEvents` 改为按 user_id 精确断言 member 补齐行读态为空，并断言 owner 既有关系 deliveredAt 不被刷新改写。
- **[P2] test-plan 映射**：删除对不存在方法 `correctionBackfillsTaskHistoryForNewAssociateAndNeverRevivesDeletion` 的三处引用，改指新增测试 `refreshPreservesDeletionProcessingMetadataAndNonReviewerRead`（处理人快照段/删除段/canProcess=false 可读段）并保留 `automaticManualAndLegacyResultsPreserveRealProcessorMetadata`（历史缺失保持缺失段）；`timePointEventsAreNeverBackfilled` 修正桩覆盖问题（保留任务关联定位、其余目标侧显式置空），并新增 `verify(events, atLeastOnce()).findByTarget` 证明事件确被扫描后按时点合同跳过。全部 50 处映射已脚本核验方法真实存在。
- **[P2] 内存分页**：维持如实标注（tasks.md 任务 2），本轮不再列为阻塞项。

本地全量：1800 tests，0 Failures，24 Errors（与改动前基线完全一致的本地库残留）。
