# Tasks

- [x] 1. 新增 `NotificationDeliveryRules` 组件：两步派生资格谓词（在职 ∧ 目标可查看 ∧ 事件候选 ∩），覆盖请求/结果/任务评论/日志评论/历史关联事件；归档目标走普通 canView。
- [x] 2. 读路径统一：`TaskNotificationService.page/unread/detail/read/markUnread` 全部经派生资格；`page` 改为本人关系全集 → 派生过滤 → 内存分页（新增 `NotificationRepository.inboxRowsForUser`，移除 `filteredInbox`）；`render` 删除 FORBIDDEN 脱敏分支，canProcess 与读取授权分离。
- [x] 3. 修正入口 `NotificationDeliveryCorrectionService`：`refreshForUser(s)`（MANDATORY、幂等），开放请求补齐 + 相关目标事件补齐（insert-if-absent，deliveredAt=刷新时刻，不复活个人删除，跳过停用目标）。
- [x] 4. 触发接入：`RelationLifecycleService.reconcileUserViewRelations` 末位与组织停用路径、`UserDepartureRelationsAdapter.cascadeDeparture` 末位；新增 `CommentRepository.targetIdsByAuthor`、`TaskRepository`/`JournalRepository` 只读查询。
- [x] 5. 契约测试 `NotificationCorrectionServiceTest`：补齐开放请求、幂等、不复活删除、归档跳过、有权非候选、候选无权、历史候选凭关系、读取与处理分离。
- [x] 6. 集成测试 `NotificationDeliveryMysqlTest`：职位变化经修正入口补齐并统一读取；失权后列表/未读/待处理/详情/标读全链路剔除与拒绝；资格恢复重新计入；归档跳过与普通资源权限。
- [x] 7. 适配存量：失权脱敏断言用例改为资格拒绝语义；`TaskFixture` 等构造点接入新依赖；迁移测试补「无 V51/无新列」断言。
- [x] 8. QUESTIONS.md 记录决策两难（feat-notify-correction-1～6）。
- [ ] 9. 全量后端测试（CI MySQL）通过；提交推送、PR、等 CI 全绿。
- [x] 10. OpenSpec 收敛：规格 delta 已由 PR #87（align-task-department-organization-permissions）承载，本变更移除重复 delta 目录、proposal 标注范围收敛；归档时仅移入 archive，不重复合并 delta（主规格同步由 #87 归档时统一进行）。
