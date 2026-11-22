# Tasks

规格依据：本变更 `openspec/changes/align-task-department-c-notifications/`（specs/backend--notification 与 specs/standard--backend-data-model-common 通知部分 delta）。A—E 拆分前与 PR #87 重复的旧 delta 及已归档的实现变更均已移除；本变更按拆分后规格重新走 Anvil 范式。场景到测试的映射见 test-plan.md。

- [x] 1. 新增 `NotificationDeliveryRules` 组件：两步派生资格谓词（在职 ∧ 目标可查看 ∧ 事件候选 ∩），第二步细筛按事件类型拆分——请求按当前审核资格，结果候选只有创建者 ∪ 有效关联人（不含评论参与者、不排除自审作者），任务评论/日志评论各自候选并保留作者排除，时点型事件（ASSIGNED/CONTENT_UPDATED）凭既有关系为历史候选凭据；归档目标走普通 canView。
  - **未完成（如实记录，依赖 A/B）**：规格候选表中的「当前负责人 `responsible_user_id`」「当前唯一审核人」尚无权威事实来源（A 的负责人字段与 B 的审核解析未落地）；当前实现以创建者代理结果/评论候选中的负责人、以 `canReview`（严格上级）代理请求候选，属旧模型语义，不构成对规格候选表的完成声明。待 A/B 落地后切到权威事实，不修改本规格。
  - 规格：本变更 backend--notification「接收规则复用权威权限与关系事实」「通知采用请求式权限与收件关系模型」。
- [x] 2. 读路径统一：`TaskNotificationService.page/unread/detail/read/markUnread` 全部经派生资格；`page` 改为本人关系全集 → 派生过滤 → 同源内存分页（新增 `NotificationRepository.inboxRowsForUser`，移除 `filteredInbox`；筛选、total、last 同源，**为本人有界关系集上的内存分页实现选择，非数据库分页**，边界记录见 QUESTIONS Q2 与 review.md）；`render` 删除 FORBIDDEN 脱敏分支与「猜测历史处理人」回退（legacyManual：缺失即缺失，不用通知作者/发生时间补造），canProcess 与读取授权分离。
  - 规格：本变更 backend--notification「通知访问统一校验资源权限与本人有效收件关系」「每人已读独立且未读统计不排除已处理」「通知组合筛选在分页前执行」「当前有效收件集合与单项访问一致」「通知事件与个人收件关系独立保存」（处理人信息留存）。
- [x] 3. 统一修正编排端口 `ports.OrganizationFactCorrection`（C 维护，D8）：`userFactChanged(userIds)`、`userDeparted(userId)`、`taskWritten(taskId)`；实现 `OrganizationFactCorrectionService` 按固定顺序编排（负责人顺延 → 审核资格重算 → 通知收件关系刷新）；`MANDATORY` 传播拒绝只读事务，保证普通读取无法触发修正。
  - 受影响集合定位（本轮二审落实）：人员事实变化 = 变化用户 ∪ 全部开放请求事件的当前合格者（与发布同一候选枚举：在职 ∧ canReview ∧ canView），覆盖调岗/任命后新获得审核资格的上级；任务写命令 = 创建者 ∪ 当前有效关联人（端口内部定位）。
  - **未完成（如实记录，依赖 B）**：负责人顺延与唯一审核人解析（B 提供端口）尚未落地，编排头部接入位固定于 `OrganizationFactCorrectionService`；当前开放请求候选沿用发布合同（严格上级可审），「仅当前唯一审核人」语义待 B 接入后收敛。
  - 修正服务 `NotificationDeliveryCorrectionService.refreshForUser(s)`（MANDATORY、幂等）、`refreshForTask(taskId, userIds)`（任务级，不做全库重算）与新增 `refreshOpenRequestsForCurrentEligible()`（开放请求事件 × 当前合格者，规模受开放请求数约束）：insert-if-absent，deliveredAt=刷新时刻，不复活个人删除，跳过停用目标，时点型事件不补投。
  - 规格：本变更 backend--notification「人事与任务变化刷新收件关系并保留读态」「公共发布与业务变更原子且去重」；standard--backend-data-model-common「通知收件关系保留历史且资格按当前事实派生」；design.md D8/D13。
- [x] 4. 触发接入（全部经统一端口，真实业务写入口）：组织停用路径（`RelationLifecycleService.disableTeam/DepartmentRelations`）末位、离职级联（`UserDepartureRelationsAdapter.cascadeDeparture`）末位、**职位变更（`UserService.update` positionChanged 分支，单测 `UserServiceTest::positionChangeRoutesThroughFactCorrectionPort`）**、任务写命令（`TaskService.create/edit/resubmit/review/terminate`、`TaskService.replaceAssignees` 包装层）末位、**任务标签实际变更（`TagService.mark` changed∧TASK 分支，单测 `TagServiceTest::taskTagChangeRoutesThroughFactCorrectionPort`）**；普通读取（`RelationReadGate.reconcileBeforeRead` → `reconcileUserViewRelations`）不再触发任何通知写入；新增 `CommentRepository.targetIdsByAuthor`、`TaskRepository`/`JournalRepository` 只读查询；发布重放改为按当前规则为当前新合格者补齐缺失关系（查看型沿用作者排除，时点型只补本次合法新增）。
  - 规格：本变更 backend--notification「人事与任务变化刷新收件关系并保留读态」「公共发布与业务变更原子且去重」（重放已存在事件）「请求按处理权限投递而结果按任务相关性投递」；design.md D8（末位承接）、D13（有界重算、归档跳过）。
- [x] 5. 契约测试 `NotificationCorrectionServiceTest`：补齐开放请求、幂等、不复活删除、离职跳过、有权非候选、候选无权（方法：`backfillsOpenRequestForNewlyEligibleRecipient`、`secondRefreshWritesNothingForExistingRelation`、`personallyDeletedRelationIsNotRevived`、`departedUserIsSkippedEntirely`、`relatedTargetHistoryIsBackfilledForNewAssociate`、`ineligibleRecipientsGetNoRelation`）。
- [x] 6. 集成测试 `NotificationDeliveryMysqlTest`：职位任命经统一端口补齐并统一读取（含普通读取门不写、时点事件不补投、任务写命令经端口补齐、作者排除与结果候选拆分、个人删除不复活/共享处理元数据保留/非审核人无处理入口——方法：`roleChangeBackfillsOpenRequestAndDerivedReadingFollowsEligibility`、`ordinaryReadNeverWritesNotificationRelations`、`taskWritesRouteThroughCorrectionPortAndNeverBackfillTimePointEvents`、`refreshKeepsAuthorExclusionAndResultCandidatesExcludeCommentOnlyUsers`、`refreshPreservesDeletionProcessingMetadataAndNonReviewerRead`、`archivedTaskIsSkippedByCorrectionAndPlainViewRightApplies`）；失权后列表/未读/待处理/详情/标读全链路剔除与拒绝；资格恢复重新计入；归档跳过与普通资源权限。
- [x] 7. 适配存量：失权脱敏断言用例改为资格拒绝语义（`NotificationApiMysqlTest`、`NotificationMysqlTest`、`NotificationJournalMaskingMysqlTest`、`OrganizationAccessEndToEndMysqlTest`、`TaskNotificationInboxContractTest` 等）；构造点接入新依赖；迁移测试补「无 V5x/无新列」断言。
  - 规格：本变更 backend--notification「历史通知收件关系按当前权限刷新」「通知采用请求式权限与收件关系模型」（完整退役脱敏回退分支及旧断言）；design.md D9（完整删除脱敏/中性详情）。
- [x] 8. QUESTIONS.md 记录决策两难（feat-notify-correction-1～7），引用既有规格条目，不构成新需求授权。
- [x] 9. test-plan.md 按本变更 delta Requirement/Scenario 重新映射到真实测试位置（拆分时的计划定位改为实现核实后的真实定位；依赖 A/B 的场景保留 Coverage note）。
- [ ] 10. 合并 dev（A—E 拆分与 #90）后 CI 全绿核实；quality-gate 受 dev 基线前端失败影响的部分见 QUESTIONS Q7。
