# backend--admin-audit-log Test Plan

Spec: [spec.md](spec.md)

## Current Mapping

### Requirement: 系统日志记录成功与失败的业务写入

#### Scenario: 不同职位和入口的成功写入

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/AdminAuditLogTest/AuditTrailMysqlTest.java::mixedRolesAndChannelsAppendOneEach`
  - [X] pandora_server/src/com/pandora/server/tests/AdminAuditLogTest/AuditTrailMysqlTest.java::actorSnapshotAndOccurredAtRemainHistorical
- Assertion scope: 各入口成功写入只产生一条记录，操作者为真实认证身份；旧审计保存旧姓名/职位快照；UTC 毫秒准确；记录 success=true 且前后快照可用。

#### Scenario: 已认证失败写入产生失败记录

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/AdminAuditLogTest/AuditFailureMysqlTest.java::permissionValidationConflictAndServerFailuresAppendAfterRollback`
- Assertion scope: 已认证用户触发 403/400/409/500 时，原业务不提交，失败审计在原事务回滚后以独立事务追加一条 success=false，带稳定错误族/原因与可用详情；原 HTTP 状态不变。

#### Scenario: 读取不产生系统日志

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/AdminAuditLogTest/AuditTrailMysqlTest.java::readsDoNotAppend`
  - [X] `pandora_server/src/com/pandora/server/tests/CustomerImportTest/CustomerImportMysqlTest.java::创建更新跳过摘要`
- Assertion scope: 读取任务、日志、标签、评论、人员、客户、审计、系统信息和导入 preview 后，审计表行数不变。

#### Scenario: 登录、未认证与自动 AI 不产生系统日志

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/AdminAuditLogTest/AuditTrailMysqlTest.java::loginFailureAndAiRetryDoNotAppend`
  - [X] `pandora_server/src/com/pandora/server/tests/AdminAuditLogTest/AuditFailureMysqlTest.java::unauthenticatedRequestsDoNotForgeActor`
- Assertion scope: 登录/登出、未认证请求、AI 生成/重试不新增审计，也不伪造系统用户；登录失败不产生业务写失败记录。

#### Scenario: 创建失败不伪造目标 id

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/CustomerImportTest/CustomerImportMysqlTest.java::创建更新跳过摘要`
  - [X] `pandora_server/src/com/pandora/server/tests/AdminAuditLogTest/AuditFailureMysqlTest.java::failedCreateUsesNullTargetIdWithoutFabrication`
- Assertion scope: 创建类写入在生成 id 前失败时 targetId 为空，单客户成功创建仍带真实新 id；CUSTOMER_IMPORT 成功时 targetType=CUSTOMER、targetId=null，不写 0/负数/UUID；无批次表。

### Requirement: 成功同事务、失败回滚后独立事务

#### Scenario: 审计写入失败

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AdminAuditLogTest/AuditAtomicityMysqlTest.java::auditFailureRollsBackBusinessChange
- Assertion scope: 强制成功审计追加抛错时业务写入回滚并返回内部失败，库中无业务变更和成功审计。

#### Scenario: 失败记录独立事务

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AdminAuditLogTest/AuditFailureMysqlTest.java::failureAuditUsesIndependentTransactionAfterRollback
- Assertion scope: 原业务事务回滚完成后才写失败审计，使用独立事务；失败审计失败时业务仍保持回滚，不出现同一事务内写失败记录。

#### Scenario: 失败审计不可用不覆盖原错误

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AdminAuditLogTest/AuditFailureMysqlTest.java::failureAuditFailurePreservesOriginalHttpError
- Assertion scope: 失败审计自身抛错时客户端仍收到原 400/403/409/500，不收到审计错误或成功；不新增成功记录。

#### Scenario: 一次请求一个终态

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AdminAuditLogTest/AuditFailureMysqlTest.java::oneRequestHasSingleTerminalAudit
- Assertion scope: 复合写入/嵌套服务只追加一条与最终结果一致的审计，不重复写成功和失败。

#### Scenario: 审计不可编辑

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AdminAuditLogTest/AuditLogApiTest.java::noMutationEndpointIsExposed
- Assertion scope: 只有查询入口；修改/删除/恢复/清空不可达或返回 404/405，审计行不变。

### Requirement: 动作覆盖现有业务写接口

#### Scenario: 人工交接动作准确留痕

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AdminAuditLogTest/TaskHandoverAuditMysqlTest.java::人工交接动作准确留痕
- Assertion scope: 每次真实请求恰好有一条对应 TASK_HANDOVER_REQUEST 或 TASK_HANDOVER_REVIEW 审计，目标 TASK 和真实操作者准确；成功时申请及决定可追溯，失败时记录错误原因及实际已知信息，不补造尚未生成的申请或决定；人工交接不记为系统顺延，不重复记录一次请求，不保存正文或完整人员名单
- Coverage note: 交接场景映射；本行核对范围见 Assertion scope。

#### Scenario: 个人与组织写入

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AdminAuditLogTest/AuditTrailMysqlTest.java::profileOrganizationGoalActionsUseFixedCodes
- Assertion scope: 分别记录个人/用户、部门成员、团队成员、部门、团队动作；成员动作带目标组织与关联用户 id，并按白名单带可用详情
- Coverage note: 复用既有业务场景；本行核对范围见 Assertion scope。

#### Scenario: 任务与个人偏好写入

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AdminAuditLogTest/AuditTrailMysqlTest.java::taskAndPersonalPreferenceActions
- Assertion scope: 分别记录固定任务动作或顺序动作，目标任务/用户准确，详情只保存有界标题/状态/计数/摘要，不保存完整名单或正文
- Coverage note: 复用既有业务场景；本行核对范围见 Assertion scope。

#### Scenario: 日志写入

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AdminAuditLogTest/AuditTrailMysqlTest.java::journalActionsUseCreateUpdateBackfill
- Assertion scope: 记录 JOURNAL_CREATE、JOURNAL_UPDATE 或 JOURNAL_BACKFILL，目标为该日志；详情带业务日与有界内容摘要；初始标签不额外拆成多条事件
- Coverage note: 复用既有业务场景；本行核对范围见 Assertion scope。

#### Scenario: 标签与评论写入

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AdminAuditLogTest/AuditTrailMysqlTest.java::tagAndCommentActionsUseRelatedTargets
- Assertion scope: 记录标签、标签关系或评论创建动作，目标为标签、任务/日志或评论，并按需带关联标签或资源 id；详情只保存有界名称/摘要
- Coverage note: 复用既有业务场景；本行核对范围见 Assertion scope。

#### Scenario: 权限拒绝、校验、冲突与服务错误均产生失败动作

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AdminAuditLogTest/AuditFailureMysqlTest.java::failureActionsUseStableCodesAcrossFamilies
- Assertion scope: 每次失败按其固定动作码追加一条失败记录，带对应稳定错误族与可用详情，不写成功记录
- Coverage note: 复用既有业务场景；本行核对范围见 Assertion scope。

### Requirement: 系统日志查询仅管理员可读并稳定分页

#### Scenario: 管理员按条件查询

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AdminAuditLogTest/AuditLogApiTest.java::filtersAndPaginationUseSameSet
  - [X] pandora_server/src/com/pandora/server/tests/AdminAuditLogTest/AuditLogPagingBoundaryTest.java::pageBeyondLastKeepsFilteredTotalAndEndsPagination
  - [X] pandora_server/src/com/pandora/server/tests/AdminAuditLogTest/AuditLogPagingBoundaryTest.java::pageAcceptsFivePointSizes
  - [X] pandora_server/src/com/pandora/server/tests/AdminAuditLogTest/AuditLogPagingBoundaryTest.java::dateRangeAcceptsFivePointDayCounts
  - [X] pandora_server/src/com/pandora/server/tests/AdminAuditLogTest/AuditLogApiTest.java::dateRangeUsesShanghaiBusinessDayBoundariesInSql
- Assertion scope: 日期、操作者关键词、动作、目标类型、结果 AND 生效；items/total/last 同源，稳定排序无重漏；每条带稳定 id、success 与详情；页码/页大小边界与超出末页复用同一筛选集合，超出末页返回空 items 且 last=true。新增服务层直接用例：`success=false,page=2,size=2,total=1` 时只调用一次同筛选 count，不调用 page，total 保持 1 且 last=true。 补充服务层size五点与1、2、16、30、31业务日，核对+08:00左右查询边界和同一success筛选；仓储为Mock，不代表真实SQL日期聚合。 真实MySQL/HTTP补充 2026-10-22 单日边界：21日23:59:59Z 与22日16:00Z 被排除，22日00:00Z/15:59:59Z 被计入，total=2，证明业务日左闭右开由SQL完成。


#### Scenario: 按结果筛选

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AdminAuditLogTest/AuditLogApiTest.java::successFilterSeparatesSucceededAndFailed
- Assertion scope: `success` 缺省返回全部，true 只返回成功，false 只返回失败；不出现重复 onlyFailed 语义。

#### Scenario: 响应包含稳定记录 id 与结果

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AdminAuditLogTest/AuditSnapshotResponseTest.java::pageContainsStableIdsResultsAndSeparateSnapshotFlags
  - [X] pandora_server/src/com/pandora/server/tests/AdminAuditLogTest/AuditLogApiTest.java::responseIncludesStableIdResultAndBeforeAfterJson
- Assertion scope: 混合结果响应包含稳定 id、成功状态、失败安全码与原因、前后快照及各自截断标志；成功无失败字段，失败无操作后快照。
- Coverage note: 控制器测试使用服务替身；MySQL 测试覆盖失败记录持久化与查询。

#### Scenario: 非管理员查询

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AdminAuditLogTest/AuditLogApiTest.java::nonAdminGetsForbiddenWithoutTotal
- Assertion scope: 创始及其他职位均 403，响应不含 items、total 或目标信息。

#### Scenario: 非法日期范围

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AdminAuditLogTest/AuditLogApiTest.java::invalidDateRangeAndUnknownFilterReturn400
  - [X] pandora_server/src/com/pandora/server/tests/AdminAuditLogTest/AuditLogPagingBoundaryTest.java::dateRangeRejectsReverseAndThirtyTwoDays
  - [X] pandora_server/src/com/pandora/server/tests/AdminAuditLogTest/AuditLogPagingBoundaryTest.java::pageRejectsInvalidPagingBeforeRepository
- Assertion scope: 只给一端、逆序、超过 31 个业务日、未知 action/targetType 返回 400；`page<0`、`size<1`/`size>100` 返回 400 并定位字段，`size=1`/`size=100` 是可用边界值；不执行无边界查询。 直接服务调用核对逆序/32日及page=-1、size=0/101，返回VALIDATION_FAILED及相应字段，仓储无交互。


#### Scenario: 默认范围

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AdminAuditLogTest/AuditLogApiTest.java::defaultRangeIsCurrentAndPreviousSixBusinessDays
- Assertion scope: 未传日期时覆盖当前业务日及此前六个业务日，边界按业务时区换算。

### Requirement: 系统日志内容包含结构化详情且保持安全

#### Scenario: 查询响应字段

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AdminAuditLogTest/AuditLogApiTest.java::responseFieldsAreMinimalAllowlistWithRelated
  - [X] pandora_server/src/com/pandora/server/tests/AdminAuditLogTest/AuditSnapshotResponseTest.java::pageContainsStableIdsResultsAndSeparateSnapshotFlags
- Assertion scope: 查询包含操作者、动作、目标及关联；响应含结果、错误码、前后快照及独立截断标志，不含敏感字段。

#### Scenario: 结构化详情包含有意义的改动内容

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AdminAuditLogTest/AuditSnapshotTest.java::snapshotsCaptureSafeTaskUserAndJournalChanges
- Assertion scope: 任务名称、人员姓名和日志摘要的前后投影各保留相应业务值；长日志正文不会完整放入摘要。
- Coverage note: 单元测试使用实体替身，未验证动作写入数据库及查询全链路。

#### Scenario: 详情截断

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AdminAuditLogTest/AuditSnapshotTest.java::capsValueLengthAndMarksTruncated
  - [X] pandora_server/src/com/pandora/server/tests/AdminAuditLogTest/AuditSnapshotTest.java::capsEntryCount
  - [X] pandora_server/src/com/pandora/server/tests/AdminAuditLogTest/AuditSnapshotTest.java::codecCapsWholeJsonAtByteLimit
  - [X] pandora_server/src/com/pandora/server/tests/AdminAuditLogTest/AuditSnapshotResponseTest.java::pageContainsStableIdsResultsAndSeparateSnapshotFlags
- Assertion scope: 单值、条目数与编码体积超限时标记截断；响应分别呈现前后截断标志。
- Coverage note: 单元测试未覆盖真实数据库写入路径。

#### Scenario: 不保存原始载荷与敏感字段

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AdminAuditLogTest/AuditSnapshotTest.java::dropsCredentialAndRawPayloadKeys
  - [X] pandora_server/src/com/pandora/server/tests/AdminAuditLogTest/AuditSnapshotTest.java::masksFormattedPiiInValues
  - [X] pandora_server/src/com/pandora/server/tests/AdminAuditLogTest/AuditSnapshotTest.java::journalAndCommentSummariesNeverContainCompleteBodies
  - [X] pandora_server/src/com/pandora/server/tests/AdminAuditLogTest/AuditRedactionTest.java::rawRequestAndSensitiveFieldsAreAbsent
  - [X] pandora_server/src/com/pandora/server/tests/AdminAuditLogTest/AuditRedactionTest.java::snapshotsOmitSecretsAndRawPayload
- Assertion scope: 凭据及原始载荷字段被丢弃，文本中的证件、电话和邮箱脱敏；长短日志及评论正文均不完整保存且标记截断；数据库测试检查响应及前后快照不包含敏感值。
- Coverage note: 短正文处理由单元测试验证；数据库写入与查询由 MySQL 用例覆盖。

#### Scenario: 失败原因安全

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AdminAuditLogTest/AuditFailureMysqlTest.java::failureReasonsAreStableAndSafe
- Assertion scope: 403/400/409/500 的 errorCode/errorReason 使用稳定安全码与文案，不含 SQL、堆栈、凭据或内部异常原文。

#### Scenario: 运维输出不替代审计

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AdminAuditLogTest/AuditTrailMysqlTest.java::auditReadDoesNotUseStdout
- Assertion scope: 查询只读审计表，stdout 内容变化不影响查询结果或行数。

### Requirement: 系统日志提供最近52周按业务日聚合统计

#### Scenario: 最近52周窗口含本周

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AdminAuditLogTest/AuditStatsMysqlTest.java::windowIs52WeeksMondayToSundayIncludingCurrentWeek
  - [X] pandora_server/src/com/pandora/server/tests/integration/AuthenticationPermissionAuditBoundaryTest.java::auditStatsFillsWindowAndSumsDays
- Assertion scope: 业务日 2026-10-28 时 windowStart=2025-11-03、windowEnd=2026-11-01、days=364；含本周，未来日期 future=true 且计数 0。 Mock额外输入未来一天成功99/失败99，断言future=true且该日success/failed/total均为0，当天2/1计入总数3；不代表真实数据库时区聚合。


#### Scenario: 按业务日聚合跨UTC日界

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AdminAuditLogTest/AuditStatsMysqlTest.java::bucketsByBusinessDateAcrossUtcMidnight
- Assertion scope: occurred_at 2026-08-16T16:30:00Z 在 +08:00 归入 8/17 桶；成功/失败分别计数，不按 UTC 日分桶。

#### Scenario: 空日归零且总量同源

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AdminAuditLogTest/AuditStatsMysqlTest.java::zeroFillsAllDaysAndTotalsEqualDailySums
- Assertion scope: days 364 条升序，空日 success/failed/total=0；total/succeeded/failed 等于 days 求和，不另做总数查询。

#### Scenario: 窗口边界半开

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AdminAuditLogTest/AuditStatsMysqlTest.java::windowBoundaryUsesBusinessTimeInclusiveExclusive
- Assertion scope: windowStart 00:00 计入、windowEnd+1 00:00 不计入；窗口外记录不进入 days/total。

#### Scenario: 列表筛选不改变统计范围

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AdminAuditLogTest/AuditStatsApiTest.java::statsIgnoresListFiltersAndPage
- Assertion scope: 列表日期/操作者/动作/目标/结果/页码/页大小不改变 stats 固定 52 周窗口；墙总量与列表筛选总数分别返回/标注。

#### Scenario: 非管理员查询统计

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AdminAuditLogTest/AuditLogApiTest.java::statsRequiresAdminAndHidesTotals
- Assertion scope: 创始/部门老总/团队长/员工 403，不返回 days、total 或任何统计。

#### Scenario: 统计查询失败不冒充空

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AdminAuditLogTest/AuditStatsApiTest.java::statsFailureIsNotZeroFilled
- Assertion scope: 聚合/查询失败返回稳定内部失败，不返回全零 200；不读 stdout，不把失败伪装成空墙。

### Requirement: 前后快照必须反映真实业务状态

#### Scenario: 标签改名冲突

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AdminAuditLogTest/AuditFailureMysqlTest.java::duplicateTagEditAuditsActualOldValueAndUnauthorizedEditHasNoSnapshot
- Assertion scope: 标签改名冲突失败后业务回滚，失败审计 `before.name` 为实际旧值 old 而非尝试值 other；无权编辑的 before 为空对象，审计不回显目标原文。

#### Scenario: 首次加入、重复加入与停用恢复

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AdminAuditLogTest/AuditTrailMysqlTest.java::concurrentMemberRetriesRecordOneJoinAndOneReplayThenDisabledRestore
- Assertion scope: 并发重复加入在既有锁下串行读取实际旧关系，成功审计 `before.selected` 依次为 false、true；停用关系后恢复再次记录 `before.selected=false`，不把请求尝试值当作旧状态。

#### Scenario: 历史截断详情升级

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AdminAuditLogTest/AuditSnapshotMigrationMysqlTest.java::preservesRecordAndEntryTruncationWhenUpgradingHistoricalDetails
- Assertion scope: V44 升级后，记录级 `details_truncated=true` 或任一条目 `truncated=true` 的历史详情映射为 `after_truncated=true`；完整记录保持 false 且原 key/value 保留。

### Requirement: 客户批量导入一次终态审计

#### Scenario: 成功导入一条审计

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/CustomerImportTest/CustomerImportMysqlTest.java::创建更新跳过摘要`
- Assertion scope: 每次管理员批量导入追加一条 CUSTOMER_IMPORT 成功审计，targetId 为空，摘要含 created、updated、skipped 计数，不含样例客户名和电话。
- Coverage note: 创始人负责建立和读取普通客户，管理员执行导入。此用例未断言行号范围。

#### Scenario: 其它成功空目标仍拒绝

- Test/check:
  - [x] `pandora_server/src/com/pandora/server/tests/CustomerImportTest/CustomerImportMysqlTest.java::审计CHECK仅放行导入空目标`
- Assertion scope: V66 CHECK 只放行 CUSTOMER_IMPORT+CUSTOMER+null+success；其它 CUSTOMER/非 GOAL_HOME 成功空 target 仍拒绝；AuditAction.CUSTOMER_IMPORT.targetRequired=false。
- Coverage note: 已实现；使用真实 MySQL。

#### Scenario: 失败导入独立留痕

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/CustomerImportTest/CustomerImportMysqlTest.java::任一行失败整单回滚`
  - [X] `pandora_server/src/com/pandora/server/tests/CustomerImportTest/CustomerImportMysqlTest.java::数据库写入失败回滚已落库的新建和更新`
- Assertion scope: 冲突、非法字段及数据库写入失败时没有部分写入。主键冲突后原异常仍可见，管理员只有一次失败审计，无成功审计。
- Coverage note: 未单独注入失败审计本身写入失败的情形。
### Requirement: 客户对接审核动作审计

#### Scenario: 成功一次一条终态审计

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/AdminAuditLogTest/AuditTrailMysqlTest.java::liaisonReviewSingleTerminalAudit`
- Assertion scope: 一次成功显式审核只增一条 CUSTOMER_LIAISON_REVIEW，targetType=CUSTOMER、targetId=客户 id；after JSON 键仅为 `liaisonId`、`decision`、`reviewerUserId`，before 为空对象；两者均不含 `content`、`contentSummary`、`authorUserId`、`authorName`、`reviewComment` 或自由文本；不按通知/记录拆分。
- Coverage note: 测试未创建；实现必须使用 `AuditSnapshots.liaisonReview` 专用白名单，不得复用 `AuditSnapshots.liaison`（后者固定写 contentSummary/authorUserId）；该动作只覆盖员工待审记录的显式审核。

#### Scenario: 创始人免审查随创建一次留痕

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/AdminAuditLogTest/AuditTrailMysqlTest.java::founderSelfReviewSingleCreateAudit`
- Assertion scope: 创始人新增并同请求完成免审查后只增一条 CUSTOMER_LIAISON_CREATE，after JSON 含 status=APPROVED、reviewerUserId=作者、reviewedAt 非空，before 为空对象；没有 CUSTOMER_LIAISON_REVIEW，不因创建+免审查拆成两条。
- Coverage note: 测试未创建；需核对创建审计 after 的 status/reviewerUserId/reviewedAt，并断言审核动作码计数为 0。

#### Scenario: 每个失败请求各留痕

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/AdminAuditLogTest/AuditFailureMysqlTest.java::liaisonReviewFailureEachRecorded`
- Assertion scope: 非创始人/已处理/并发冲突的每个失败请求各独立追加一条 success=false，安全错误码不被覆盖；不写成功记录，不因已有失败审计合并或省略后续。
- Coverage note: 测试未创建；需覆盖多个失败请求连续到达。
