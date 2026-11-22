# Tasks

规格依据：本变更 `openspec/changes/align-task-department-c-notifications/`（specs/backend--notification 与 specs/standard--backend-data-model-common 通知部分 delta）。A—E 拆分前与 PR #87 重复的旧 delta 及已归档的实现变更均已移除；本变更按拆分后规格重新走 Anvil 范式。场景到测试的映射见 test-plan.md。

- [x] 1. 新增 `NotificationDeliveryRules` 组件：两步派生资格谓词（在职 ∧ 目标可查看 ∧ 事件候选 ∩），覆盖请求/结果/任务评论/日志评论/历史关联事件；归档目标走普通 canView。
  - 规格：本变更 backend--notification「接收规则复用权威权限与关系事实」「通知采用请求式权限与收件关系模型」。
- [x] 2. 读路径统一：`TaskNotificationService.page/unread/detail/read/markUnread` 全部经派生资格；`page` 改为本人关系全集 → 派生过滤 → 内存分页（新增 `NotificationRepository.inboxRowsForUser`，移除 `filteredInbox`，total/last 同源）；`render` 删除 FORBIDDEN 脱敏分支，canProcess 与读取授权分离。
  - 规格：本变更 backend--notification「通知访问统一校验资源权限与本人有效收件关系」「每人已读独立且未读统计不排除已处理」「通知组合筛选在分页前执行」「当前有效收件集合与单项访问一致」。
- [x] 3. 修正入口 `NotificationDeliveryCorrectionService`：`refreshForUser(s)`（MANDATORY、幂等），开放请求补齐 + 相关目标事件补齐（insert-if-absent，deliveredAt=刷新时刻，不复活个人删除，跳过停用目标）。
  - 规格：本变更 backend--notification「人事与任务变化刷新收件关系并保留读态」「公共发布与业务变更原子且去重」；standard--backend-data-model-common「通知收件关系保留历史且资格按当前事实派生」。
  - 范围说明：D8 统一修正端口与「负责人顺延 → 审核资格重算」由 A/B 承接；本变更只落编排末位的收件关系刷新入口与派生读取，触发点接入既有修正链路（reconcile、组织停用、离职级联）末位。
- [x] 4. 触发接入：`RelationLifecycleService.reconcileUserViewRelations` 末位与组织停用路径、`UserDepartureRelationsAdapter.cascadeDeparture` 末位；新增 `CommentRepository.targetIdsByAuthor`、`TaskRepository`/`JournalRepository` 只读查询。
  - 规格：本变更 backend--notification「人事与任务变化刷新收件关系并保留读态」；design.md D8（末位承接）、D13（有界重算、归档跳过）。
- [x] 5. 契约测试 `NotificationCorrectionServiceTest`：补齐开放请求、幂等、不复活删除、离职跳过、有权非候选、候选无权（方法：`backfillsOpenRequestForNewlyEligibleRecipient`、`secondRefreshWritesNothingForExistingRelation`、`personallyDeletedRelationIsNotRevived`、`departedUserIsSkippedEntirely`、`relatedTargetHistoryIsBackfilledForNewAssociate`、`ineligibleRecipientsGetNoRelation`）。
- [x] 6. 集成测试 `NotificationDeliveryMysqlTest`：职位任命经刷新入口补齐并统一读取；失权后列表/未读/待处理/详情/标读全链路剔除与拒绝；资格恢复重新计入；归档跳过与普通资源权限。
- [x] 7. 适配存量：失权脱敏断言用例改为资格拒绝语义（`NotificationApiMysqlTest`、`NotificationMysqlTest`、`NotificationJournalMaskingMysqlTest`、`OrganizationAccessEndToEndMysqlTest`、`TaskNotificationInboxContractTest` 等）；构造点接入新依赖；迁移测试补「无 V5x/无新列」断言。
  - 规格：本变更 backend--notification「历史通知收件关系按当前权限刷新」「通知采用请求式权限与收件关系模型」（完整退役脱敏回退分支及旧断言）；design.md D9（完整删除脱敏/中性详情）。
- [x] 8. QUESTIONS.md 记录决策两难（feat-notify-correction-1～7），引用既有规格条目，不构成新需求授权。
- [x] 9. test-plan.md 按本变更 delta Requirement/Scenario 重新映射到真实测试位置（拆分时的计划定位改为实现核实后的真实定位；依赖 A/B 的场景保留 Coverage note）。
- [ ] 10. 合并 dev（A—E 拆分与 #90）后 CI 全绿核实；quality-gate 受 dev 基线前端失败影响的部分见 QUESTIONS Q7。
