# Tasks

规格依据：`openspec/changes/align-task-department-organization-permissions/specs/backend--notification/spec.md` 与 `…/specs/standard--backend-data-model-common/spec.md`（PR #87 delta，归档前以其文件为准）。场景到测试的映射见 test-plan.md。

- [x] 1. 新增 `NotificationDeliveryRules` 组件：两步派生资格谓词（在职 ∧ 目标可查看 ∧ 事件候选 ∩），覆盖请求/结果/任务评论/日志评论/历史关联事件；归档目标走普通 canView。
  - 规格：backend--notification「接收规则复用权威权限与关系事实」「通知采用请求式权限与收件关系模型」。
- [x] 2. 读路径统一：`TaskNotificationService.page/unread/detail/read/markUnread` 全部经派生资格；`page` 改为本人关系全集 → 派生过滤 → 内存分页（新增 `NotificationRepository.inboxRowsForUser`，移除 `filteredInbox`，total/last 同源）；`render` 删除 FORBIDDEN 脱敏分支，canProcess 与读取授权分离。
  - 规格：backend--notification「通知访问统一校验资源权限与本人有效收件关系」「每人已读独立且未读统计不排除已处理」「通知组合筛选在分页前执行」「当前有效收件集合与单项访问一致」。
- [x] 3. 修正入口 `NotificationDeliveryCorrectionService`：`refreshForUser(s)`（MANDATORY、幂等），开放请求补齐 + 相关目标事件补齐（insert-if-absent，deliveredAt=刷新时刻，不复活个人删除，跳过停用目标）。
  - 规格：backend--notification「人事与任务变化刷新收件关系并保留读态」「公共发布与业务变更原子且去重」；standard--backend-data-model-common「通知收件关系保留历史且资格按当前事实派生」。
- [x] 4. 触发接入：`RelationLifecycleService.reconcileUserViewRelations` 末位与组织停用路径、`UserDepartureRelationsAdapter.cascadeDeparture` 末位；新增 `CommentRepository.targetIdsByAuthor`、`TaskRepository`/`JournalRepository` 只读查询。
  - 规格：backend--notification「人事与任务变化刷新收件关系并保留读态」（触发源=组织任命、调岗、离职、团队停用/删除及任务变化）。
- [x] 5. 契约测试 `NotificationCorrectionServiceTest`：补齐开放请求、幂等、不复活删除、离职跳过、有权非候选、候选无权、历史候选凭关系（方法：`backfillsOpenRequestForNewlyEligibleRecipient`、`secondRefreshWritesNothingForExistingRelation`、`personallyDeletedRelationIsNotRevived`、`departedUserIsSkippedEntirely`、`relatedTargetHistoryIsBackfilledForNewAssociate`、`ineligibleRecipientsGetNoRelation`）。
  - 规格：同任务 3；映射见 test-plan.md「人事与任务变化刷新收件关系并保留读态」。
- [x] 6. 集成测试 `NotificationDeliveryMysqlTest`：职位任命经刷新入口补齐并统一读取；失权后列表/未读/待处理/详情/标读全链路剔除与拒绝；资格恢复重新计入；归档跳过与普通资源权限。
  - 规格：backend--notification「人事与任务变化刷新收件关系并保留读态」「通知采用请求式权限与收件关系模型」「归档不触发通知且访问沿用现有权限」。
- [x] 7. 适配存量：失权脱敏断言用例改为资格拒绝语义（`NotificationApiMysqlTest`、`NotificationMysqlTest`、`NotificationJournalMaskingMysqlTest`、`OrganizationAccessEndToEndMysqlTest`、`TaskNotificationInboxContractTest` 等）；构造点接入新依赖；迁移测试补「无 V5x/无新列」断言。
  - 规格：backend--notification「历史通知收件关系按当前权限刷新」「通知采用请求式权限与收件关系模型」（实现 SHALL 完整删除旧脱敏分支及旧断言）；standard--backend-data-model-common「通知收件关系保留历史且资格按当前事实派生」。
- [x] 8. QUESTIONS.md 记录决策两难（feat-notify-correction-1～7）。
  - 说明：Q1/Q2 未读口径与分页同源、Q3 补齐圈定范围、Q4 个人删除、Q5 越界声明、Q6 规格收敛与创建者代理、Q7 dev 基线前端失败排查；均引用既有规格条目，不构成新需求授权。
- [x] 9. test-plan.md 按 #87 delta Requirement/Scenario 逐一映射到真实测试位置，断言与规格一致（负责人顺延段标注分工 B 依赖，见 Coverage note）。
- [x] 10. 全量后端测试（CI MySQL）通过（run 44978313841：backend/contract/contract-skeleton/specs/pr-format 全绿）；提交推送、PR #89 完成；quality-gate 因 dev 基线 `cheerful_route_inventory_test.dart` 依赖未合入文件而等待（见 QUESTIONS Q7，非本分支引入）。
- [x] 11. OpenSpec 收敛：规格 delta 已由 PR #87（align-task-department-organization-permissions）承载，本变更移除重复 delta 目录（skip_specs）、proposal 标注范围收敛；归档时仅移入 archive，不重复合并 delta（主规格同步由 #87 归档时统一进行）。
