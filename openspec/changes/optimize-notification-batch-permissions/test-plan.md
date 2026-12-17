# Test Plan

## backend--notification

### Requirement: 通知读取按请求去重资源权限并保持同源资格

#### Scenario: 不同事件指向同一资源只判权限一次

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationApiMysqlTest.java::sameResourceMultipleEventsReuseBatchPermissionButKeepEventFilters
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationApiMysqlTest.java::sameResourcePermissionEvaluatedOncePerRequestAndNextRequestReevaluates
- Assertion scope: 对同一任务构造请求、结果、评论等不同事件及另一任务对照，分别读取未读数、列表与详情；断言可见集合与逐条单项权限判断加事件细筛一致，评论作者排除、结果候选范围、请求唯一审核人规则仍分别生效，同一资源在该请求内只触发一次批量权限判定，增加指向同资源的通知不增加权限/资源事实查询。
- Coverage note: 两个测试均为待创建方法，尚未在现有测试文件中确认；需复用真实 MySQL 与 `SqlCaptureStatementInspector`。SQL 计数只针对检查器捕获的 Hibernate SQL，不包含 `JdbcTemplate` 组织快照或 `@Primary TestUsers` 替身未执行的生产用户当前读 SQL。

#### Scenario: 多资源多用户与组织离职撤销

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationApiMysqlTest.java::multiResourceBatchMatchesSingleRulesAcrossOrganizationDepartureAndRevocation
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationApiMysqlTest.java::filtersIntersectBeforePagingAndPendingUsesCurrentRights
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationJournalMaskingMysqlTest.java::journalAndCommentUnavailabilityDeniesReadingButKeepsPersonalRelation
- Assertion scope: 既有测试验证角色降级后的 pending/all 列表与未读排除（均为 0）；当前用户事实缺失（`TestUsers.remove` 仅移除内存事实）时详情与标读拒绝、未读为 0、关系行保留，事实恢复后详情可读、未读重新计入且标读清零；日志停用后详情拒绝且既有读态保留，评论不可用时详情拒绝且关系行保留。待创建测试在同一批混合任务、日志、客户对接资源上逐资源对照单项结果，覆盖多用户组织锚点、离职/复职、客户授权撤销/恢复，并验证请求之间下一请求按新事实变化且不补建或删除关系。
- Coverage note: 既有测试覆盖单资源角色降级列表/未读排除、当前用户事实缺失的详情/标读拒绝与未读排除及关系行保留、事实恢复后的详情/未读/标读结果、日志停用后的既有读态保留，以及评论不可用的详情拒绝；角色降级后的详情/标读拒绝、用户事实缺失/恢复后的列表分页与用户事实缺失期间读态保持、多资源批量对照及请求间撤销/恢复由待创建测试补齐。

#### Scenario: 归档与历史无权不因批量化回退

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationArchiveVisibilityMysqlTest.java::archivedUnreadRelationExcludedFromInbox
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationJournalMaskingMysqlTest.java::journalAndCommentUnavailabilityDeniesReadingButKeepsPersonalRelation
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationApiMysqlTest.java::personalUnreadAndDeletionPersistWithoutChangingOtherRecipients
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationApiMysqlTest.java::batchReadPathsKeepArchiveHistoryCommentAndDeletedRelationExclusions
- Assertion scope: 既有测试验证任务归档（部门停用派生）后列表与未读排除、详情/标读拒绝且关系行保留、读态未写入；日志停用后详情拒绝且既有读态保留；评论不可用时详情拒绝且关系行保留；个人删除幂等（重复删除不改 `deleted_at`、无关系者删除成功且未产生未读、其他收件人关系/未读/读态不受影响，已删除通知对本人列表/详情/标读拒绝）。待创建测试在同一请求把不可读的历史/归档/个人删除通知与同资源可读事件混合，断言前者不因批量化恢复可见、不脱敏、不计入 total/未读，后者不受影响。
- Coverage note: 既有测试覆盖单资源归档、日志停用与评论不可用的拒绝/排除及关系或读态保留，以及个人删除幂等回归；待创建测试补充“同请求混合可读与不可读事件”的批量化边界。

#### Scenario: 列表计数分页与未读同源

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationApiMysqlTest.java::filtersIntersectBeforePagingAndPendingUsesCurrentRights
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationApiMysqlTest.java::equalTimePagingUsesIdTieBreakerAndGetNeverReads
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationApiMysqlTest.java::batchUnreadPageAndDetailStayConsistentWithRepeatedResourceEvents
- Assertion scope: 既有测试验证 filter/category 交集、pending 过滤与角色降级后的列表/未读排除、同时间 id 倒序、total/last、GET 不改读态、标读更新未读数；待创建测试让同一资源对应多条通知并跨页查询，断言重复通知按条计数、不重复计算资源权限，各筛选下 total、last、分页项、未读数与详情资格一致。
- Coverage note: 待创建测试补充重复资源事件与列表/未读/详情同源对照。

#### Scenario: 查询次数随不同资源与分块变化而不随重复通知膨胀

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationApiMysqlTest.java::unreadPermissionQueryCountScalesWithDistinctResourcesAndChunksNotDuplicates
- Assertion scope: 在 `NotificationApiMysqlTest` 的现有 MySQL 上下文挂载既有 `SqlCaptureStatementInspector`，只统计该检查器捕获的 Hibernate SQL：收件箱行、权限准则、任务/日志/客户对接等批量资源与事件查询。断言在保持 distinct 活动资源数、事件类型集合与固定开销相同的前提下增加指向同一资源的未读通知，上述查询次数不增加；同一请求内多条指向不同对接记录的 `CUSTOMER_LIAISON_REQUESTED` 通知在列表 SQL 谓词、细筛与渲染间合计只读取一次 `cust edit` 管理准则，仅列表请求且页内无对接通知时也复用构建谓词前取得的同一判定；在保持事件结构与固定开销相同的情况下让某资源类型不同活动资源数跨过 `IN_CHUNK_SIZE=500` 的分块边界，断言对应集合查询按 `ceil(D / 500)` 增加；同时断言结果与逐条单项路径一致。期望次数按实际批量方法分类与 `ceil(D / 500)` 推导，不写与批量接口无关的固定常数。
- Coverage note: 待创建测试；当前 `NotificationApiMysqlTest` 使用 `@Primary TestUsers` 内存 `UserFactsPort` 替身，不执行生产 `UserFactsAdapter` 的操作者当前读 SQL；组织快照三查询经 `JdbcTemplate` 发出，不经过 Hibernate `StatementInspector`。因此这两类固定成本不作为检查器计数断言，只在设计与实测中单独记录；测试需准备跨分块真实数据库输入。

## backend--role-permission

### Requirement: 同一请求批量权限判定复用单项规则且每资源一次

#### Scenario: 批量与单项权限对照一致

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationApiMysqlTest.java::batchResourcePermissionsMatchSingleRuleResultsAcrossRolesAndFacts
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskPermissionTest.java::personAndDepartmentAnchorUnion
  - [X] pandora_server/src/com/pandora/server/tests/CustomerTest/CustomerPermissionMysqlTest.java::founderSeesAllAndRelatedUserIsReadOnly
- Assertion scope: 既有测试验证任务人员/部门锚点并集与客户创始人全量/关联只读的单项规则；待创建测试对同一组任务、日志、客户对接资源分别走单项与批量查看，覆盖不同职位、组织锚点、有效关联、归档/停用、离职与客户授权撤销，逐资源断言结果相同且来自同一权限规则。
- Coverage note: 待创建测试补齐批量与单项逐资源对照；既有测试作为单项规则回归。

#### Scenario: 同请求同资源只判定一次

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationApiMysqlTest.java::sameResourcePermissionEvaluatedOncePerRequestAndNextRequestReevaluates
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationApiMysqlTest.java::unreadPermissionQueryCountScalesWithDistinctResourcesAndChunksNotDuplicates
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationDeliveryRulesTest.java::departedOrBlindRecipientsAreDenied
- Assertion scope: 既有测试验证单项路径中不在职或无目标查看权即拒绝；待创建测试用实际 SQL 次数与重复通知/重复渲染调用，断言同一请求内同一任务资源的权限准则和权限事实只读取一次，增加同一资源的事件引用不增加判定次数；同一请求内多条指向不同对接记录的客户对接请求在列表 SQL 谓词、细筛与渲染间合计只读取一次 `cust edit` 管理准则。
- Coverage note: 待创建测试补充请求级去重调用计数；单项拒绝回归由既有测试覆盖。

#### Scenario: 权限配置变化后下一请求生效

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationApiMysqlTest.java::nextRequestPicksUpPermissionConfigurationAndAuthorizationChanges
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationApiMysqlTest.java::customerLiaisonRequestEligibilityReadFromCurrentFacts
- Assertion scope: 既有测试验证对接请求资格随当前角色事实变化（创始人可见，角色降级为员工后从列表排除）；待创建测试在两次请求之间更新 `role_permission` 配置以及组织/客户授权，断言下一次请求的批量结果按新配置和新事实变化，且不会读取上一请求缓存结果。
- Coverage note: 待创建测试补充 `role_permission` 配置变更路径；现有测试覆盖角色事实变化。事件细筛规则无需改动属于设计结构约束，不是该测试可断言的运行结果。
