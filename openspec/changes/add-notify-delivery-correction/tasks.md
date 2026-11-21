# Tasks

- [ ] 1. V51 迁移 `V51__notification_delivery_active.sql`：`notification_user` 增加 `delivery_active BOOLEAN NOT NULL DEFAULT TRUE`；扩展 `NotificationMigrationMysqlTest` 到 V51 验证既有行默认有效且读态不变。
- [ ] 2. `NotificationUser` 实体与仓储：新增 `deliveryActive` 字段与访问器；`NotificationUserRepository.findByUserId`；`NotificationRepository.findAllById`。
- [ ] 3. `NotificationDeliveryCorrectionService`：`refreshForUser`/`refreshForUsers`（MANDATORY、幂等、只翻 `delivery_active`），按 D4 的事件类型判定规则实现。
- [ ] 4. 触发接入：`RelationLifecycleService.reconcileUserViewRelations` 末位刷新；`disableTeamRelationsForTeam`/`disableTeamRelationsForDepartment` 失效前后收集受影响用户并刷新（新增团队/部门/成员只读查询）；`UserDepartureRelationsAdapter.cascadeDeparture` 末位刷新。
- [ ] 5. 读取与处理授权：`filteredInbox` pending 分支排除无效收件；`render` 的处理入口增加 `deliveryActive` 条件。
- [ ] 6. 契约测试 `NotificationCorrectionServiceTest`：交集判定（有权非候选、候选无权、请求资格、日志候选、历史候选保留）、幂等、历史状态保留。
- [ ] 7. 集成测试 `NotificationDeliveryMysqlTest`：发布→离职→收件无效→列表/未读/待处理/详情行为；权限恢复翻回有效；刷新不补发。
- [ ] 8. 更新既有测试构造点（`TaskFixture`、`TaskClosedLifecycleSqliteTest`、`RelationLifecycleSqliteTest`、`UserDepartureCascadeSqliteTest`）适配新依赖，全量后端测试通过。
- [ ] 9. QUESTIONS.md 记录 5 项决策两难（feat-notify-correction-1～5）。
- [ ] 10. OpenSpec 校验与归档：合并 delta 进主规格、归档变更、PR。
