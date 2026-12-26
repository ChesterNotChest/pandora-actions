# Tasks

## 已完成调研（非待办，不参与勾选）

- 已核对现有通知读取链路：`NotificationOperations` 的 `unread`/`page`/`detail`/`read`/`markUnread`/`delete`/`render`、`NotificationDeliveryRules.deliverable`、`TargetAccess` 及各资源权限入口；确认未读数、列表与详情存在逐通知重复读取权限准则、资源事实与渲染事实，且列表在构建 `InboxQuery` 前已调用一次 `customerAccess.canManage`。
- 已核对历史性能证据：`origin/test/backend-performance-200:performance/office.md` 与 `performance/report.md` 的 50 人正式运行记录（未读数平均 196ms/P95 538ms、列表 52ms、详情 19ms、触发 22ms，单条 count SQL 约 3ms）。
- 已核对测试上下文与既有回归：`ModuleTestConfiguration` 的 `@Primary TestUsers` 为内存 `UserFactsPort` 替身，不执行生产 `UserFactsAdapter` 当前读 SQL；既有 `SqlCaptureStatementInspector` 只捕获 Hibernate SQL，不捕获 `TaskOrganizationJdbcAdapter.snapshot()` 经 `JdbcTemplate` 发出的组织快照三查询。
- 已核对的既有测试覆盖包括：角色降级后列表/未读排除、当前用户事实缺失/恢复的详情/未读/标读与关系保留、归档/日志停用/评论不可用拒绝与读态保留、个人删除幂等、任务人员/部门锚点、客户创始人全量/关联只读、通知单项拒绝、对接请求角色事实变化。
- 已确认本变更计划与实施状态：`proposal.md`、两个 delta specs、`design.md`、`test-plan.md` 已获独立 review `APPROVED`；本变更实施代码与新增 MySQL 场景测试已落地并通过回归，全部 22 项任务已完成。

## 1. 公共权限、用户事实与仓储批量基础

- [x] 1.1 在 `pandora_server/src/com/pandora/server/services/PermissionService.java` 新增接受已解析 `PermissionCriterion` 与锚点谓词的 `can(UserFact, PermissionCriterion, ResourceFacts, BiPredicate<Long, Long>)`，现有 `can(actor, operation, resource, facts)` 仍读取准则后委托该重载，`PermissionEvaluator.allows` 保持唯一求值实现；运行现有 `PermissionEvaluatorTest`、`PermissionMatrixSeedTest` 等权限相关单测验证行为不变，不在请求间缓存准则或结果。
- [x] 1.2 在 `UserFactsPort` 新增默认 `findFreshAll(Collection<Long>)`（内存假件逐条退化为 `find`），在 `UserFactsAdapter` 覆盖为批量当前读，并在 `UserRepository` 新增 `findFreshScalars(Collection<Long>, AccountStatus)` 标量投影查询，保持绕过一级缓存且只返回在职用户；运行现有用户事实与日志创建人相关测试验证 `findFresh` 遗留行为不受影响。
- [x] 1.3 将 `OrganizationHierarchy` 内私有快照事实视图提升为 `TaskOrganizationFacts.SnapshotView`，并让 `OrganizationHierarchy.fromSnapshot` 改用该视图，保持 `Snapshot` 语义与组织锚点算法不变；运行 `TaskPermissionTest::personAndDepartmentAnchorUnion`、组织从属与审核解析相关既有测试验证一致。
- [x] 1.4 在原仓储文件内新增批量集合查询与所属类私有 `IN_CHUNK_SIZE = 500` 分块：`TaskRepository.findActiveByIdIn`、`TaskUserRepository.findActiveByTaskIdIn`、`JournalRepository.findAllByIdIn`、`CustomerRepository.findByIdIn`、`CustomerLiaisonRepository.findByIdIn`；客户授权复用现有 `CustomerUserRepository.findActiveGrantSnapshots`。通过编译及现有仓储/资源权限测试验证查询语义（含任务有效部门、关联有效行、日志不过滤 disabled、id 排序）不变。
- [x] 1.5 在原仓储文件内新增并分块：`CommentRepository.findActiveByIdIn`、`CommentRepository.participantRows(TargetType, Collection<Long>)`、`TaskHandoverRepository.findByTaskIdInAndStatus(Collection<Long>, Status)`、`NotificationRepository.findAllByIdIn(Collection<Long>)`；通过编译与现有评论/交接/通知仓储测试验证结果集合与单项查询一致。

## 2. 资源模块批量权限与共享目标访问

- [x] 2.1 在 `TaskPermission` 新增带 `TaskRepository` 的 `@Autowired` 构造器与 6 参装配（保留旧构造器）、`TaskViewBatch`、`viewBatch(actorId, taskIds, organizationSnapshot)`、`currentReviewers(Collection<Task>, Snapshot)`、`currentReviewers(Collection<Long>)`，抽出与单项 `canView` 共用的判定逻辑；在 `TaskReviewerResolver` 抽出共用 `resolve` 并新增 `resolveAll(Collection<Task>, Snapshot)`，保持当前唯一审核人规则。运行 `TaskPermissionTest` 及任务审核/可见范围既有测试验证单项结果不变，并确认批量入口使用一次组织快照和按任务集合的批量仓储查询。
- [x] 2.2 在 `JournalAccess` 新增带 `JournalRepository`、`OrganizationHierarchy` 的 `@Autowired` 构造器（保留旧构造器）、`JournalViewBatch` 与 `viewBatch(actor, journalIds, snapshotOrNull)`，复用 `JournalRepository.findAllByIdIn`、`UserFactsAdapter.findFreshAll`、一次准则读取和同一组织快照，保持 disabled 与创建人在职/规则判定语义；运行现有日志访问与通知日志相关测试验证单项行为不变。
- [x] 2.3 在 `CustomerOperations` 新增 `canViewBatch(UserFact, Collection<Long>)`（客户存在 + `cust:view` 的 `view=mng` 或本人当前有效授权，一次准则读取）及接受已解析 `cust edit` 准则的管理判定入口，供 `ReadBatch` 预取一次准则并缓存 `mng` 判定；`canManage` 改为复用一次准则读取的 `PermissionService.can` 重载，`canView`/`viewAll` 语义不变。运行 `CustomerPermissionMysqlTest::founderSeesAllAndRelatedUserIsReadOnly` 及客户权限相关测试验证。
- [x] 2.4 在 `TargetAccess` 新增带 `TaskOrganizationFacts` 的 `@Autowired` 构造器（保留旧构造器）、`TargetViewBatch` 与按 `TargetType` 分组的 `viewBatch(UserFact, Map<TargetType, Collection<Long>>)`，按任务/日志/客户对接分发到各资源模块并合并批量事实，不实现事件细筛或权限矩阵；运行现有目标访问与通知交付相关测试验证单项语义不变。
- [x] 2.5 按 `openspec/changes/optimize-notification-batch-permissions/test-plan.md` 中 `backend--role-permission` / `Requirement: 同一请求批量权限判定复用单项规则且每资源一次` / `Scenario: 批量与单项权限对照一致` 新增 `NotificationApiMysqlTest::batchResourcePermissionsMatchSingleRuleResultsAcrossRolesAndFacts`，对同一组任务、日志、客户对接资源逐资源对照单项与批量结果，覆盖职位、组织锚点、有效关联、归档/停用、离职与客户授权撤销；在真实 MySQL（按仓库约定设置 `PANDORA_MYSQL_TEST=true`）运行该测试及映射的既有 `TaskPermissionTest::personAndDepartmentAnchorUnion`、`CustomerPermissionMysqlTest::founderSeesAllAndRelatedUserIsReadOnly`。

## 3. 通知请求级批次、读取路径与场景测试

- [x] 3.1 在 `NotificationDeliveryRules` 新增 `ResourceKey(TargetType, long)`、`beginRead(long)` 返回的请求内 `ReadBatch`（资源权限结果缓存、操作者级 `cust edit=mng` 判定缓存、事件/渲染事实批量装入）、内部 `EventFacts` 与共享事件细筛实现，保留单项 `deliverable` 行为；`ReadBatch` 先按 `ResourceKey` 判定资源权限，再执行同一事件细筛。运行 `NotificationDeliveryRulesTest`、`CustomerLiaisonReviewNotificationTest` 验证单项细筛行为不变（含 `departedOrBlindRecipientsAreDenied`）。
- [x] 3.2 在 `NotificationOperations.unread` 改用 `ReadBatch` 批量判定计数；在 `page` 中保留 `countInbox/pageInbox` 与列表 SQL 谓词不改，先建立本请求 `ReadBatch` 取得一次 `cust edit=mng` 判定并传入 `InboxQuery` 客户管理谓词字段，同一结果保留供细筛/渲染复用，不再第二次调用 `customerAccess.canManage`；页内审核人解析与渲染改为批量复用批次。运行既有 `NotificationApiMysqlTest::filtersIntersectBeforePagingAndPendingUsesCurrentRights`、`equalTimePagingUsesIdTieBreakerAndGetNeverReads`、`NotificationArchiveVisibilityMysqlTest::archivedUnreadRelationExcludedFromInbox` 验证列表/未读/分页口径不变。
- [x] 3.3 在 `NotificationOperations.detail`、`read`、`markUnread` 复用同一请求 `ReadBatch` 校验资格并消费批次事实/fine-filter；`render` 改为消费批次资源、事件、审核人与处理通知事实，对接 `canProcess` 复用批次管理判定；`delete` 不新增删除前资格检查，仅在删除后未读重算使用批次，保持写 `deletedAt` 与无关系幂等的现有语义。运行既有 `NotificationApiMysqlTest::personalUnreadAndDeletionPersistWithoutChangingOtherRecipients`、`NotificationJournalMaskingMysqlTest::journalAndCommentUnavailabilityDeniesReadingButKeepsPersonalRelation` 及并发读/已处理通知相关测试验证。
- [x] 3.4 适配既有 `NotificationOperations`/`NotificationDeliveryRules` 单元测试对批量入口的 mock/桩，保持原有断言不降级；运行 `NotificationTest` 相关既有单测验证无回归。
- [x] 3.5 按 `backend--notification` / `Requirement: 通知读取按请求去重资源权限并保持同源资格` / `Scenario: 不同事件指向同一资源只判权限一次` 与 `backend--role-permission` / `Requirement: 同一请求批量权限判定复用单项规则且每资源一次` / `Scenario: 同请求同资源只判定一次` 新增 `NotificationApiMysqlTest::sameResourceMultipleEventsReuseBatchPermissionButKeepEventFilters`、`NotificationApiMysqlTest::sameResourcePermissionEvaluatedOncePerRequestAndNextRequestReevaluates`；覆盖同资源请求/结果/评论事件在未读数、列表、详情中的可见集合与单项一致、评论作者排除/结果候选/唯一审核人规则分别生效、同一资源权限仅判定一次且增加同资源事件不增加权限/资源事实查询。运行这两个测试及现有 `NotificationDeliveryRulesTest::departedOrBlindRecipientsAreDenied` 验证。
- [x] 3.6 按 `backend--notification` / `Requirement: 通知读取按请求去重资源权限并保持同源资格` / `Scenario: 多资源多用户与组织离职撤销`、`Scenario: 归档与历史无权不因批量化回退` 新增 `NotificationApiMysqlTest::multiResourceBatchMatchesSingleRulesAcrossOrganizationDepartureAndRevocation`、`NotificationApiMysqlTest::batchReadPathsKeepArchiveHistoryCommentAndDeletedRelationExclusions`；覆盖混合任务/日志/客户对接资源逐资源对照、多用户组织锚点、离职/复职、客户授权撤销/恢复、请求间下一请求按新事实变化且不补建/删除关系，以及角色降级后详情/标读拒绝、用户事实缺失/恢复后的列表分页与读态保持、同请求混合可读/不可读事件边界。运行新测试及映射的既有归档/日志/个人删除/角色降级测试验证。
- [x] 3.7 按 `backend--notification` / `Requirement: 通知读取按请求去重资源权限并保持同源资格` / `Scenario: 列表计数分页与未读同源` 新增 `NotificationApiMysqlTest::batchUnreadPageAndDetailStayConsistentWithRepeatedResourceEvents`；覆盖重复资源多条通知跨页查询时按条计数、资源权限不重复计算、各 `filter`/`category` 下 total/last/分页项/未读数/详情资格一致。运行该测试及既有 filter/分页/未读测试验证。
- [x] 3.8 按 `backend--notification` / `Requirement: 通知读取按请求去重资源权限并保持同源资格` / `Scenario: 查询次数随不同资源与分块变化而不随重复通知膨胀` 与 `backend--role-permission` / `Requirement: 同一请求批量权限判定复用单项规则且每资源一次` / `Scenario: 同请求同资源只判定一次` 新增 `NotificationApiMysqlTest::unreadPermissionQueryCountScalesWithDistinctResourcesAndChunksNotDuplicates`：在现有 MySQL 上下文挂载既有 `SqlCaptureStatementInspector`，只统计 Hibernate 捕获的 SQL；断言保持 distinct 活动资源数、事件类型集合与固定开销相同增加同资源重复通知时上述查询次数不增加；断言同一请求多条不同对接记录的 `CUSTOMER_LIAISON_REQUESTED` 在列表 SQL 谓词、细筛与渲染间合计只读取一次 `cust edit` 管理准则（仅列表且页内无对接通知也复用构建谓词前取得的判定）；断言 distinct 资源跨 `IN_CHUNK_SIZE=500` 时对应集合查询按 `ceil(D / 500)` 增加；结果与逐条单项路径一致。明确不把 `JdbcTemplate` 组织快照三查询或 `@Primary TestUsers` 下未执行的生产 `UserFactsAdapter` 操作者当前读计入检查器断言；运行该测试准备真实数据库跨分块输入。
- [x] 3.9 按 `backend--role-permission` / `Requirement: 同一请求批量权限判定复用单项规则且每资源一次` / `Scenario: 权限配置变化后下一请求生效` 新增 `NotificationApiMysqlTest::nextRequestPicksUpPermissionConfigurationAndAuthorizationChanges`；在两次请求之间更新 `role_permission` 配置及组织/客户授权，断言下一请求批量结果按新配置和新事实变化且不读取上一请求缓存；运行该测试及既有 `NotificationApiMysqlTest::customerLiaisonRequestEligibilityReadFromCurrentFacts` 验证。

## 4. 回归、性能记录与交付前校验

- [x] 4.1 在真实 MySQL 环境按仓库约定设置 `PANDORA_MYSQL_TEST=true` 运行 `NotificationApiMysqlTest`、`NotificationJournalMaskingMysqlTest`、`NotificationArchiveVisibilityMysqlTest`、`NotificationDeliveryRulesTest`、`NotificationDeliveryMysqlTest`、`NotificationPushTest`、`CustomerLiaisonReviewNotificationTest` 及权限/任务/日志/客户相关回归测试，确认既有已确认映射与新增 `test-plan.md` 场景测试全部通过。
- [x] 4.2 按 design 要求在同一环境记录实现前后调用链、SQL 次数与响应耗时（含组织快照三查询与生产操作者当前读独立固定成本、列表请求 `cust edit` 准则总次数、重复通知与跨分块差异），结果保留在既有测试/性能日志或 CI 记录中，不写入 `test-plan.md`、不设耗时门禁。
- [x] 4.3 执行 `openspec validate optimize-notification-batch-permissions --strict` 与后端完整相关编译/测试回归；确认实现未改变已审 proposal/specs/design/test-plan/review 的语义，如实现中发现需调整场景映射、测试定位、Assertion scope 或 Coverage note，停止并更新计划后重新获取 review。

## Workflow follow-up

- Apply 完成后按官方 `openspec-verify-change` 流程验证实现与变更一致，不创建 Anvil verify 产物或第二份实现结论。
- 之后按官方 sync/archive 流程处理主 spec；主 spec sync 成功后分别调用 `anvil-test-plan` 维护 `backend--notification` 与 `backend--role-permission` 的 sidecar，不在 sync 成功前写未来映射。
- 仅在用户明确要求时提交、推送或建立分支，不自行改已审计划或补写无意义脚本。
