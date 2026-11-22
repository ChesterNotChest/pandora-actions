# Tasks

规格依据：本变更 `openspec/changes/align-task-department-c-notifications/`（specs/backend--notification 与 specs/standard--backend-data-model-common 通知部分 delta，已按三审确认收窄）。场景到测试的映射见 test-plan.md。

- [x] 1. 新增 `NotificationDeliveryRules` 组件：两步派生资格谓词（在职 ∧ 目标可查看 ∧ 事件候选 ∩），第二步细筛按事件类型拆分——请求按当前审核资格，结果候选按创建者 ∪ 有效关联人（不含评论参与者、不排除自审作者），任务评论/日志评论各自候选并保留作者排除；归档目标走普通 canView。
  - **未完成（如实记录，依赖 A/B）**：规格候选表中的「当前负责人 `responsible_user_id`」「当前唯一审核人」尚无权威事实来源（A 的负责人字段与 B 的审核解析未落地）；当前实现以创建者代为结果候选输入、以 `canReview`（严格上级）代为请求候选输入，属旧模型语义的未完成状态，不声明语义等价，不构成对规格候选表的完成声明。待 A/B 落地后切到权威事实，不修改本规格。
  - 规格：本变更 backend--notification「接收规则复用权威权限与关系事实」「通知采用请求式权限与收件关系模型」。
- [x] 2. 读路径统一：`TaskNotificationService.page/unread/detail/read/markUnread` 全部经同一当前可见集合（本人有效关系 → 目标查看 → 事件细筛 → 在职 ∧ 未个人删除）派生；列表、total、未读、详情、标读同源；未读只在该集合内按本人 `readAt` 统计，已处理但仍有效的通知继续计入，失权/个人删除/目标不可见的历史关系不计入；禁止用原始 notification_user 行直接统计未读。`render` 删除 FORBIDDEN 脱敏分支与「猜测历史处理人」回退（缺失即缺失），canProcess 与读取授权分离。
  - **技术阻塞（未完成）**：「通知组合筛选在分页前执行」要求筛选、total、分页在数据库谓词层同源执行；当前派生资格含逐行资源查看与事件细筛调用（`TargetAccess`、权限矩阵与组织事实），无法在单条 JPQL 谓词内表达且不复制权限矩阵（D9 明令禁止通知模块复制组织树/角色/查看或审核矩阵）。当前实现为本人有效关系集上派生过滤后同源内存分页（筛选、total、last、排序同源）；数据库谓词化待权限事实提供 SQL 可下推的集合查询后补齐，本项保持未完成，不作为实现决策豁免。
  - 规格：本变更 backend--notification「通知访问统一校验资源权限与本人有效收件关系」「每人已读独立且未读统计不排除已处理」「通知组合筛选在分页前执行」「当前有效收件集合与单项访问一致」「通知事件与个人收件关系独立保存」（处理人信息留存）。
- [x] 3. 统一修正编排端口 `ports.OrganizationFactCorrection`（C 维护，D8）：`userFactChanged(userIds)`、`userDeparted(userId)`、`taskWritten(taskId)`；实现 `OrganizationFactCorrectionService` 按固定顺序编排（负责人顺延 → 当前唯一审核人 → 开放请求收件关系刷新）。
  - **未完成（如实记录，依赖 B）**：负责人顺延与唯一审核人解析须消费 A/B 权威接口，端口尚未落地，编排前两步为空段接入位——统一编排不能标为完成；第三段为 C 的开放请求关系刷新。
  - 刷新范围（三审收窄后）：人事或任务变化**只对开放审核/验收请求**补建当前合格审核人关系（`backfillOpenRequests` / `refreshOpenRequestsForCurrentEligible`，与发布同一候选枚举）；既有结果、任务评论、日志评论与历史关联事件不因后续资格变化重建收件关系；归档（停用）目标与不在职人员跳过；insert-if-absent，deliveredAt=刷新时刻，不复活个人删除，不改写读态与共享处理状态。
  - 规格：本变更 backend--notification「人事与任务变化刷新收件关系并保留读态」（收窄版）「公共发布与业务变更原子且去重」；standard--backend-data-model-common「通知收件关系保留历史且资格按当前事实派生」；design.md D8/D13。
- [x] 4. 触发接入（全部经统一端口，真实业务写入口）：组织停用路径（`RelationLifecycleService.disableTeam/DepartmentRelations`）末位、离职级联（`UserDepartureRelationsAdapter.cascadeDeparture`）末位、职位变更（`UserService.update` positionChanged 分支，单测 `UserServiceTest::positionChangeRoutesThroughFactCorrectionPort`）、任务写命令（`TaskService.create/edit/resubmit/review/terminate`、`TaskService.replaceAssignees` 包装层）末位、任务标签实际变更（`TagService.mark` changed∧TASK 分支，单测 `TagServiceTest::taskTagChangeRoutesThroughFactCorrectionPort`）；普通读取（`RelationReadGate.reconcileBeforeRead` → `reconcileUserViewRelations`）不触发任何通知写入；新事件发布仍按当时事件候选建立关系（TASK_ASSIGNED 只投本次合法新增关联人；发布重放按当前规则为当前新合格者补齐缺失关系，查看型沿用作者排除）。
  - 规格：本变更 backend--notification「人事与任务变化刷新收件关系并保留读态」「公共发布与业务变更原子且去重」（重放已存在事件）「请求按处理权限投递而结果按任务相关性投递」；design.md D8（末位承接）、D13（有界重算、归档跳过）。
- [x] 5. 契约测试 `NotificationCorrectionServiceTest`：开放请求补齐、幂等、不复活删除、离职跳过、有权非候选、候选无权、结果/历史事件不重建、任务级只重建开放请求、归档任务跳过（方法：`backfillsOpenRequestForNewlyEligibleRecipient`、`secondRefreshWritesNothingForExistingRelation`、`personallyDeletedRelationIsNotRevived`、`departedUserIsSkippedEntirely`、`resultAndHistoryEventsAreNeverRebuiltForUsers`、`taskLevelRefreshRebuildsOnlyOpenRequestRelations`、`archivedTaskIsSkippedByTaskLevelRefresh`、`ineligibleRecipientsGetNoRelation`）。
- [x] 6. 集成测试 `NotificationDeliveryMysqlTest`：职位任命经统一端口补齐开放请求并统一读取（含普通读取门不写、失权全链路剔除、资格恢复重新计入）；任务写命令经端口不重建历史结果/关联关系（`taskWritesRouteThroughCorrectionPortWithoutRebuildingResultRelations`）；作者排除与结果候选拆分（`refreshKeepsAuthorExclusionAndResultCandidatesExcludeCommentOnlyUsers`）；个人删除三类幂等 + 刷新不复活 + 共享处理元数据保留 + 非审核人无处理入口（`refreshPreservesDeletionProcessingMetadataAndNonReviewerRead`）；归档跳过（`archivedTaskIsSkippedByCorrectionAndPlainViewRightApplies`）。
- [x] 7. 适配存量：失权脱敏断言用例改为资格拒绝语义（`NotificationApiMysqlTest`、`NotificationMysqlTest`、`NotificationJournalMaskingMysqlTest`、`OrganizationAccessEndToEndMysqlTest`、`TaskNotificationInboxContractTest` 等）；构造点接入新依赖；迁移测试补「无 V5x/无新列」断言。
  - 规格：本变更 backend--notification「历史通知收件关系按当前权限刷新」「通知采用请求式权限与收件关系模型」（完整退役脱敏回退分支及旧断言）；design.md D9（完整删除脱敏/中性详情）。
- [x] 8. QUESTIONS.md 决策记录清理：Q-feat-notify-correction-1～7 旧问题块已按三审统一删除（Q1 未读口径、Q2 分页、Q3 刷新范围回归规格正文；Q4 个人删除幂等已实现；Q5/Q6 未完成依赖在 tasks/test-plan 以 Coverage note 承载；Q7 CI 归因只在 review.md 保留一次证据记录）。
- [x] 9. test-plan.md 按本变更 delta Requirement/Scenario 重新映射到真实测试位置（拆分时的计划定位改为实现核实后的真实定位；依赖 A/B 的场景保留 Coverage note）。
- [ ] 10. 合并 dev（A—E 拆分与 #90）后 CI 全绿核实；quality-gate 受 dev 基线前端失败影响的部分见 review.md 归因记录。
