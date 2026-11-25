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

## 三审响应记录（2026-11-22，提交 4877bffb 审查）

按收窄后的 C SPEC 逐项处置（如实区分完成与未完成）：

- **[P1] Q3 刷新范围收窄**：`NotificationDeliveryCorrectionService` 删除 `backfillRelatedTargets` 非请求历史补齐；`refreshForUser(s)` 只对开放审核/验收请求补建当前合格者关系；`refreshForTask(taskId)` 只对本任务开放请求事件按当前合格候选补齐，结果、评论、日志评论与历史关联事件不重建（单测 `resultAndHistoryEventsAreNeverRebuiltForUsers`、`taskLevelRefreshRebuildsOnlyOpenRequestRelations`、`archivedTaskIsSkippedByTaskLevelRefresh`；MySQL `taskWritesRouteThroughCorrectionPortWithoutRebuildingResultRelations`：后来取得关联权者不收到历史结果/ASSIGNED 通知，本次新增关联人仍按发布合同收到 ASSIGNED）。
- **[P1] Q4 个人删除幂等**：`TaskNotificationService.delete` 关系不存在时成功无操作（不报错、不建关系、不改事件与他人关系），重复删除不改写 deletedAt；MySQL 三段真实接口回归（`refreshPreservesDeletionProcessingMetadataAndNonReviewerRead`：关系存在删除段 / 关系不存在删除段 / 重复删除段）。
- **[P1] Q5/Q6 权威事实**：保持未完成依赖记录——统一编排前两段（负责人顺延、唯一审核人解析）为空段接入位，**统一编排不标为完成**；请求/结果/发布候选暂以 canReview 与创建者代为输入，不声明语义等价；A/B 端口落地后切换权威事实，不修改规格。
- **[P1] Q1 未读统计**：核对 page/unread/detail/read/markUnread 全部经同一当前可见集合派生（`inboxRowsForUser` 关系集 → 派生过滤 → 集合内按本人 readAt 统计），无原始行直算未读；「已处理且仍有效继续计未读」「失权历史不计入列表与未读」由 `roleChangeBackfillsOpenRequestAndDerivedReadingFollowsEligibility`（标读后失权段）覆盖。
- **[P2] Q2 分页合同**：删除 Q2 自行解释；tasks.md 第 2 项如实标注为**技术阻塞未完成**（派生资格含逐行资源查看与事件细筛，无法下推为单条数据库谓词且禁令不复制权限矩阵），不作为实现决策豁免；跨页筛选/total/last/排序既有测试继续覆盖。
- **[P2] 跟踪文件对齐**：tasks.md/test-plan.md 按收窄口径重写（任务映射、历史关系刷新、测试映射范围），删除对已不存在测试的引用；50 处映射脚本核验方法真实存在。
- **统一清理**：QUESTIONS.md 删除 Q-feat-notify-correction-1～7 全部旧问题块；CI 归因仅在本文（下条）保留一次证据记录。
- **CI 归因证据（Q7 存档）**：PR #89 frontend/quality-gate 失败用例 `cheerful_route_inventory_test.dart` 依赖未合入 dev 的 `add-cheerful-field-style/page-inventory.md`（dev 基线 Regression 同样失败），与本分支无关，不在分工 C 范围内处理。

本地全量：见本轮提交记录；断言失败为 0，Error 为本地库残留基线。

## 合并 dev 后的 A/B 权威事实接入记录（2026-11-23）

本轮完成 `origin/dev`（含 PR #91 的 A/B 实现）合并，并按当前 C SPEC 收口旧代理口径：

- **候选改为权威事实**：`NotificationDeliveryRules` 的请求事件只认 B 的 `TaskReviewerResolver`（经 `TaskPermission.currentReviewer`）；结果/任务评论候选使用 A 的当前 `responsible_user_id` ∪ 有效关联人，不再以创建者代理。先执行 `TargetAccess` 纯查看判断，再做事件类型细筛，顺序与 SPEC 一致。
- **D8 顺序真正接通**：`OrganizationFactCorrection` 的方法带真实触发操作者；`OrganizationFactCorrectionService` 先按当前负责人定位受影响任务并调用 B 的 `TaskResponsibleSuccession.succeedIfInvalid`，再执行 C 的开放请求关系刷新。C 不复制顺延或审核解析规则；任务、组织人事、离职、标签写入口均传入 actor。
- **收窄范围保持**：`NotificationDeliveryCorrectionService` 仍只对开放审核/验收请求补建关系；结果、评论、日志评论与历史关联事件不因后续资格变化重建。归档任务经普通 getter 排除，修正跳过。
- **读取/删除/历史**：普通读取不写关系；个人删除在关系不存在时幂等成功；`render` 不恢复脱敏成功分支或历史处理人猜测，读态与真实处理快照保留。
- **测试映射**：`tasks.md`/`test-plan.md` 已移除“创建者代理/依赖 B 端口未落地”的旧覆盖说明；仍无单一方法落点的跨功能组合保持 Coverage note。本轮本地全量如实为 `1887 tests / 5 failures / 25 errors / 315 skipped`：5 failures 为 B 的 OpenAPI 生成物 4 项与 A 外部 data-access 模型 1 项；25 errors 为 24 项 MySQL 连接拒绝与 1 项 A 旧 target-schema 上下文失败；C 的单元/契约/SQLite 用例通过，MySQL 通知用例因环境跳过。不把跳过记为通过。
- **未完成项**：通知组合筛选仍为同源内存分页，数据库谓词化保持技术阻塞；前端 `quality-gate` 的 dev 基线失败仍不在 C 范围。

## 同步 PR #92（A 组织人事后端）后的 C 接线记录（2026-11-23）

本轮只把最新 origin/dev（PR #92，3a65e923）同步到已完成的 C 修复之上，不另起 changes：

- **A 的退役范围**：A 删除旧用户归属/团队成员关系模型与 UserDepartureRelationsAdapter、UserTeamRepository 等旧入口；C 跟随删除对应文件与旧 D8 挂接，避免保留第二套组织事实路径。
- **新接缝**：OrganizationFactCorrectionService 同时实现 A 的 OrganizationResourceRepairPort.repair(Change)。A 的组织人事命令在写事务末位传入受影响人员/部门/归档部门集合；C 按人员定位任务调用 B 的 TaskResponsibleSuccession，再执行开放请求收件关系刷新。归档部门只作为排除上下文，不写归档任务，不调用管理员归档 getter。
- **触发操作者**：A 的端口不携带 actor；实现从共享 CurrentOperatorProvider 取真实操作者，无认证直构路径才退回变更集合首项，B 的版本审计规则不变。
- **任务/标签写入口**：继续经 C 的 OrganizationFactCorrection.taskWritten，与 A 新端口不重复；TaskService/TagService 的调用和 C 通知逻辑未改。
- **删除旧测试**：RelationLifecycleSqliteTest、UserDepartureCascadeSqliteTest 随旧组织关系入口由 A 退役；C 的组织写侧验证改由 A 的 OrganizationPersonnelContractTest/OrganizationPersonnelSqliteTest 与 C 的修正/通知契约测试共同覆盖，不保留旧口径测试。
- **测试事实**：同步 PR #92 后本地全量 `1758 tests / 9 failures / 10 errors / 313 skipped`。9 failures 为 B 的 OpenAPI 生成物 4 项与 dev 的 `TaskWriteValidationHttpTest` 5 项（A 新错误体与旧断言不一致，非 C 改动）；10 errors 为 9 项 MySQL 连接拒绝与 `TaskCloseContractTest` 的 A target-schema 上下文失败。C 定向测试 `306 tests / 0 failures / 0 errors / 39 skipped`。未声称 CI 全绿。
- **未完成项**：MySQL 测试与 CI 仍受本机无数据库/外部 A 交付影响，未声称全绿；通知组合筛选数据库谓词化仍为技术阻塞。


## 2026-11-23 A/B/C 集成验收

本轮主代理核对、实际测试范围、结果和覆盖说明见 [归档核对](archive-review.md)；前文保留为各提交对应的历史记录。
