# Test Plan

> 规划状态：以下全部是待实现、待创建或待确认的测试映射，全部未执行。`[ ]` 只表示映射尚未确认，不代表失败或通过。当前分支没有 `feat-find-my-man` 的人员查找组件和日志月历，相关行按未来合流后的基线计划；本阶段不运行实现测试。

## backend--admin-audit-log

### Requirement: 系统日志只记录已提交的系统业务写入

#### Scenario: 不同职位和入口的成功写入
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/AuditTrailMysqlTest.java::mixedRolesAndChannelsAppendOneEach
  - [ ] pandora_server/src/com/pandora/server/tests/AuditTrailMysqlTest.java::actorSnapshotAndOccurredAtRemainHistorical
- Assertion scope: 各入口写入只产生一条记录，操作者为真实认证身份；写入后修改操作者姓名/职位，旧审计仍保存旧快照；注入已知 UTC 毫秒时钟后，表中 occurred_at 与已知时刻一致。

#### Scenario: 读取不产生系统日志
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/AuditTrailMysqlTest.java::readsDoNotAppend
- Assertion scope: 读取任务、日志、标签、评论、人员、审计、系统信息后表行数不变。

#### Scenario: 登录、失败与自动 AI 不产生系统日志
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/AuditTrailMysqlTest.java::loginFailureAndAiRetryDoNotAppend
  - [ ] pandora_server/src/com/pandora/server/tests/AuditTrailMysqlTest.java::validationAndBusiness500FailuresDoNotAppend
- Assertion scope: 登录/登出、403/409、400 校验失败、业务写入 500 失败、AI 生成/重试均不新增审计；400/500 业务失败不产生记录，区别于“审计追加失败导致业务回滚”。

### Requirement: 系统日志与业务变更同一事务且只追加

#### Scenario: 审计写入失败
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/AuditAtomicityMysqlTest.java::auditFailureRollsBackBusinessChange
- Assertion scope: 强制审计追加抛错时业务写入回滚并返回失败，库中无业务变更和审计记录。

#### Scenario: 审计不可编辑
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/AuditLogApiTest.java::noMutationEndpointIsExposed
- Assertion scope: 只有查询入口；修改/删除/恢复/清空不可达或返回 404/405，审计行不变。

### Requirement: 动作覆盖现有业务写接口

#### Scenario: 个人与组织写入
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/AuditTrailMysqlTest.java::profileOrganizationGoalActionsUseFixedCodes
- Assertion scope: 个人资料/本人密码、人员生命周期、部门/团队、部门成员/团队成员、目标与目标首页写入各一条固定动作；成员动作目标组织 + 关联用户。

#### Scenario: 任务与个人偏好写入
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/AuditTrailMysqlTest.java::taskAndPersonalPreferenceActions
- Assertion scope: 任务创建/编辑/逻辑删除/审核/重提/终止/关联人替换及个人十大顺序各记录固定动作，目标为任务或用户，不保存任务正文/名单。

#### Scenario: 日志写入
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/AuditTrailMysqlTest.java::journalActionsUseCreateUpdateBackfill
- Assertion scope: 今天新建→JOURNAL_CREATE，今天更新→JOURNAL_UPDATE，D-1/D-2 补写→JOURNAL_BACKFILL，目标为日志 id；初始标签不额外拆事件。

#### Scenario: 标签与评论写入
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/AuditTrailMysqlTest.java::tagAndCommentActionsUseRelatedTargets
- Assertion scope: 标签 CRUD、标签关系增删、评论发表/删除各有固定动作；关系事件带关联标签，评论事件带所属任务/日志，不保存名称或正文。

### Requirement: 系统日志查询仅管理员可读并稳定分页

#### Scenario: 管理员按条件查询
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/AuditLogApiTest.java::filtersAndPaginationUseSameSet
- Assertion scope: 日期、操作者关键词、动作、目标类型 AND 生效；items/total/last 同源，稳定排序无重漏。

#### Scenario: 非管理员查询
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/AuditLogApiTest.java::nonAdminGetsForbiddenWithoutTotal
- Assertion scope: 创始及其他职位均 403，响应不含 items、total 或目标信息。

#### Scenario: 非法日期范围
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/AuditLogApiTest.java::invalidDateRangeAndUnknownFilterReturn400
- Assertion scope: 只给一端、逆序、超过 31 个业务日、未知 action/targetType 返回 400，不执行无边界查询。

#### Scenario: 默认范围
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/AuditLogApiTest.java::defaultRangeIsCurrentAndPreviousSixBusinessDays
- Assertion scope: 未传日期时覆盖当前业务日及此前六个业务日，边界按业务时区换算。

### Requirement: 系统日志内容保持最小化

#### Scenario: 查询响应字段
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/AuditLogApiTest.java::responseFieldsAreMinimalAllowlistWithRelated
- Assertion scope: 只返回时刻、actor id/姓名/职位、动作、目标类型/id、按需关联类型/id；无正文、名称或元数据。

#### Scenario: 不保存原始载荷
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/AuditRedactionTest.java::rawRequestAndSensitiveFieldsAreAbsent
- Assertion scope: 密码/初始密码/token/身份证号/电话/日志任务评论标签正文/请求体/前后值/堆栈均不进入表和查询响应。

#### Scenario: 运维输出不替代审计
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/AuditTrailMysqlTest.java::auditReadDoesNotUseStdout
- Assertion scope: 查询只读审计表，stdout 内容变化不影响查询结果或行数。

## backend--journal

### Requirement: 日志补写窗口与仅当天编辑

#### Scenario: 今天新建或更新
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/JournalWritePolicyMysqlTest.java::todayCreateAndUpdateReuseSameRow
- Assertion scope: 今天缺失新建，已有时更新同 id/创建人/日期；不产生第二行。

#### Scenario: 补写昨天或前天
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/JournalWritePolicyMysqlTest.java::backfillYesterdayAndDayBeforeCreatesOnceThenReadOnly
- Assertion scope: D-1/D-2 缺失各创建一条；创建后立即用同一请求再提交返回 409，原文、id、日期不变。

#### Scenario: 补写成功后再次提交
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/JournalWritePolicyMysqlTest.java::backfilledHistoryIsImmediatelyImmutable
- Assertion scope: 补写后再次提交（含管理员）返回 409，正文/引用/标签不变，不触发新报告。

#### Scenario: 已有历史日志只读
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/JournalWritePolicyMysqlTest.java::existingHistoricalJournalCannotBeRewrittenOrTagged
- Assertion scope: daily 与按 id 重写均 409；普通标签接口资格 false/写入 409，原文和标签保持。

#### Scenario: 窗口外与未来日期
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/JournalWritePolicyMysqlTest.java::rejectsOutsideWindowAndFuture
- Assertion scope: D-3、更早、D+1 均 409，不写入、不覆盖、不投递报告。

### Requirement: 补写创建的并发唯一与跨日复核

#### Scenario: 两个并发首次补写
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/JournalWriteConcurrencyMysqlTest.java::concurrentMissingBackfillHasOneWinner
- Assertion scope: 两并发不同正文最多一个成功；库中一条，失败 409，首份正文/标签不被覆盖。

#### Scenario: 新建期间跨日但仍在补写窗口
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/JournalCrossDayPolicyTest.java::createAcrossMidnightInsideBackfillWindowCommits
- Assertion scope: D-1 补写跨日成为 D-2，仍在窗口时成功一次，保存后只读。

#### Scenario: 新建期间跨出补写窗口
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/JournalCrossDayPolicyTest.java::createAcrossMidnightOutsideWindowRollsBack
- Assertion scope: 目标早于新 D-2 时事务回滚，无记录，返回 409。

#### Scenario: 更新期间跨日
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/JournalCrossDayPolicyTest.java::updateAcrossMidnightRollsBackAndKeepsOriginal
- Assertion scope: 今天更新跨日后回滚，原正文保留，返回 409，不降级为补写。

### Requirement: 日志附属写入与评论边界

#### Scenario: 补写后的标签入口
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/AnnotationMysqlTest.java::backfilledJournalNormalTagEditsRejected
- Assertion scope: 刚补写历史日志 tag-editable=false，普通增删 409，标签关系不变。

#### Scenario: 历史日志评论
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/AnnotationMysqlTest.java::historicalJournalCommentsRemainAvailable
- Assertion scope: 有查看权者可读/发表/删本人评论；正文、引用、标签不变。

### Requirement: 日志创建可原子设置初始标签

#### Scenario: 创建时带初始标签
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/JournalInitialTagMysqlTest.java::createWithInitialTagsIsAtomicAndOrdered
  - [ ] pandora_server/src/com/pandora/server/tests/JournalInitialTagMysqlTest.java::founderAndEmployeeCanSelectExistingTagsOnOwnCreate
- Assertion scope: 今天/历史创建成功时日志、正文、引用、按序标签关系同事务出现；重复 id 首次去重；创始与非创始都可为自己创建的日志选择现有有效标签；历史随后普通标签写入 409。
- Coverage note: 当前标签目录对所有已登录用户开放，没有私有标签 ACL；因此不设“标签存在但仅部分用户可选”的额外分支，只验证有效标签存在性和日志创建权限。

#### Scenario: 初始标签不绕过日志创建权限
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/JournalInitialTagMysqlTest.java::initialTagsCannotBypassJournalCreatePermission
- Assertion scope: 无目标日志创建/写入资格的用户携带合法 initialTagIds 仍返回 403，不写日志、不写标签关系、不投递报告。

#### Scenario: 无效初始标签整体回滚
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/JournalInitialTagMysqlTest.java::invalidOrDisabledInitialTagRollsBack
- Assertion scope: 不存在/停用标签返回 400(initialTagIds)，日志、标签关系、报告均不写入。

#### Scenario: 更新传入初始标签
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/JournalInitialTagMysqlTest.java::updateWithNonEmptyInitialTagsConflicts
- Assertion scope: 已存在日志收到非空 initialTagIds 返回 409，正文/引用/既有标签不变。

#### Scenario: 旧客户端不误清标签
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/JournalInitialTagMysqlTest.java::omittedInitialTagsPreserveExistingTags
- Assertion scope: 更新省略或空数组时今天正文/引用成功，既有标签顺序不变，不清空。

#### Scenario: 并发补写不写标签覆盖
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/JournalWriteConcurrencyMysqlTest.java::concurrentBackfillDoesNotOverwriteTags
- Assertion scope: 两并发补写携带不同初始标签，只有胜者标签写入；败者 409，不追加/替换关系。

### Requirement: 日志业务异常按统一错误族映射

#### Scenario: 日志失败按操作条件映射
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/JournalErrorMappingApiTest.java::mapsValidationAuthNotFoundConflictAndInternalFamilies
- Assertion scope: 各失败返回对应 code/HTTP，字段错误可定位，FORBIDDEN 不枚举日志，冲突不改原文。

#### Scenario: 窗口外改写被拒且与不存在区分
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/JournalErrorMappingApiTest.java::outsideWindowConflictVersusMissingNotFound
- Assertion scope: D-3 改写 409，不存在 404，code 不同且不泄露无权内容。

#### Scenario: 历史日志改写被拒且与不存在区分
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/JournalErrorMappingApiTest.java::existingHistoricalLogConflictVersusMissingNotFound
- Assertion scope: D-1/D-2 已存在 409 保留原文；不存在 id 404。

#### Scenario: 当天重写是成功而非冲突
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/JournalWritePolicyMysqlTest.java::todayRewriteSucceedsAndKeepsSingleRow
- Assertion scope: 今天再次保存成功，id 不变，库中一条。

#### Scenario: 报告失败不改变原文保存结果
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/JournalReportBoundaryTest.java::reportFailureKeepsSavedBodyAndStatus
- Assertion scope: saved=true，报告 FAILED，原文可读，保存结果不回滚。

#### Scenario: 原文保存失败不触发报告
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/JournalReportBoundaryTest.java::failedJournalWriteDoesNotSubmitReport
- Assertion scope: 权限/日期/标签/存储失败无成功响应，报告投递计数 0。

## backend--role-permission

### Requirement: 操作审计资源只读且仅管理员可查看

#### Scenario: 管理员读取审计
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/AuditLogApiTest.java::adminUsesMngViewAudt
- Assertion scope: 管理员通过 mng:view:audt 读取；接口日期/分页约束仍执行。

#### Scenario: 非管理员被拒
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/AuditLogApiTest.java::founderAndOtherRolesDeniedByAudt
- Assertion scope: 创始、老总、队长、员工均 403，无行/总数。

#### Scenario: 无审计写入口
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/AuditLogApiTest.java::audtHasNoWriteResource
- Assertion scope: 只存在 view；无写端点，edit 缺省拦截。

### Requirement: 资源后缀覆盖八类资源

#### Scenario: 后缀取值
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/PermissionMatrixSeedTest.java::parsesEightResourceSuffixes
- Assertion scope: 八个后缀均可解析，audt 仅用于审计读取。

#### Scenario: 既有后缀含义不变
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/PermissionMatrixSeedTest.java::existingResourceMeaningsUnchanged
- Assertion scope: 原七类资源解析/种子不变。

#### Scenario: 审计后缀可解析
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/PermissionMatrixSeedTest.java::auditSuffixParsesAndSeedsAdminOnly
- Assertion scope: mng:view:audt 为管理员放行，其他四职位 stp。

## backend--tag-target

### Requirement: 标记写入遵循目标的完整编辑资格

#### Scenario: 查看不等于标记资格
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/AnnotationMysqlTest.java::journalTagWriteRequiresTodayAndViewOnlyCanRead
  - [ ] pandora_server/src/com/pandora/server/tests/AnnotationMysqlTest.java::historicalAndClosedTargetsAllowCommentsButNotTags
- Assertion scope: 历史日志与已关闭任务可评论但不能标记；有查看无编辑/历史日期时资格 false、写 409/403，只读查看仍可得到原标签。

#### Scenario: 日志正文与标签使用相同修改窗口
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/AnnotationMysqlTest.java::journalTagEligibilityUsesTodayOnly
- Assertion scope: 仅今天日志可增删，顺序稳定；D-1/D-2 只读展示，普通写拒绝；正文/报告不变。

#### Scenario: 当天日志正文与标签使用同一编辑状态
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/AnnotationMysqlTest.java::viewOnlyUserHasFalseTagEditableAndForbiddenWrite
- Assertion scope: 对今天日志仅有查看资格的用户 tag-editable=false，写接口 403，但仍可读取已有标签。

#### Scenario: 刚补写的历史日志不可再加标签
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/AnnotationMysqlTest.java::backfilledJournalTagEditsRejected
- Assertion scope: 补写成功即 tag-editable=false，写 409，初始标签仍可见。

#### Scenario: 跨业务日后标签资格立即失效
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/AnnotationMysqlTest.java::tagEligibilityRollsBackAcrossMidnight
- Assertion scope: 跨日后写入回滚，正文与标签保持。

## backend--task

### Requirement: 任务集合按目标人员有效关联过滤

#### Scenario: 上级查看目标人员的月任务
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskTargetPersonMysqlTest.java::supervisorReadsTargetMonthlyTasks
- Assertion scope: 只返回目标有效关联且查看者可见任务；状态/日期/排序/total/分页同源。

#### Scenario: 未关联的任务不混入
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskTargetPersonMysqlTest.java::creatorWithoutAssignmentIsExcluded
- Assertion scope: 目标创建但未关联不出现；另一有效关联任务出现。

#### Scenario: 目标人员无任务
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskTargetPersonApiTest.java::targetWithNoTasksReturnsEmptyPage
- Assertion scope: 成功空 items、total=0、last=true，不补他人任务。

#### Scenario: 参数冲突
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskTargetPersonApiTest.java::associatedUserAndAssociatedOnlyConflict
- Assertion scope: 同时传 400，任务查询不执行。

#### Scenario: 旧调用不变
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::existingListQueriesWithoutTargetRemainUnchanged
- Assertion scope: 无目标参数时既有状态/日期/权限/分页/排序不变。

### Requirement: 目标人员任务的人员级授权

#### Scenario: 本人目标允许
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskTargetPersonApiTest.java::selfTargetIsAllowed
- Assertion scope: 任意已认证用户 target=自己返回 200，只含本人有效关联任务；不被同级规则误拒。

#### Scenario: 管理员读取他人目标
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskTargetPersonMysqlTest.java::adminTargetIsAllowedAndCountMatchesPage
- Assertion scope: 管理员 mng 读取下属目标返回 200；只含目标有效关联任务，count/total 与 TaskViewScope 取页同源、分页稳定。

#### Scenario: 除本人外的同级或更高职位人员
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskTargetPersonApiTest.java::peerOrHigherOtherTargetIsForbidden
- Assertion scope: 非管理员指定除本人外同级/更高 403；人员目录可见不放过。

#### Scenario: 目标不存在或停用
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskTargetPersonApiTest.java::missingOrDisabledTargetIsNotFound
- Assertion scope: 不存在或非在职 404，不返回空集合冒充成功。

## frontend--admin-operation-audit

### Requirement: 管理端提供只读系统日志入口

#### Scenario: 管理员打开系统日志
- Test/check:
  - [ ] pandora_actions/test/admin/audit/admin_audit_page_test.dart::adminRouteShowsSystemLogListNotRuntimeFacts
  - [ ] pandora_actions/test/admin/shell/admin_nav_test.dart::systemGroupContainsSystemLogAndSystemInfo
- Assertion scope: `/audit` 显示“系统日志”和筛选/列表，不含平台/构建/渲染器；系统分组同时有系统信息与系统日志。

#### Scenario: 非管理员被拒绝
- Test/check:
  - [ ] pandora_actions/test/admin/audit/admin_audit_page_test.dart::forbiddenClearsRowsTotalAndLoading
- Assertion scope: 403 时只显示无权限与返回入口，旧账号/旧查询行、总数、加载态消失。

#### Scenario: 页面只读
- Test/check:
  - [ ] pandora_actions/test/admin/audit/admin_audit_page_test.dart::systemLogPageHasNoEditDeleteClearOrExportActions
- Assertion scope: 页面无编辑、删除、清空、导出动作，数据不能客户端改写。

### Requirement: 系统日志筛选与分页使用服务端结果

#### Scenario: 应用筛选与翻页
- Test/check:
  - [ ] pandora_actions/test/admin/audit/admin_audit_controller_test.dart::applyFiltersThenPageKeepsConditions
- Assertion scope: 应用后第一页读取，翻页携带同条件，按服务端顺序展示，不重复页。

#### Scenario: 非法日期区间
- Test/check:
  - [ ] pandora_actions/test/admin/audit/admin_audit_controller_test.dart::rejectsPartialReversedOrOver31DayRange
- Assertion scope: 只填一端、逆序、超过 31 日即就地提示，不发请求。

#### Scenario: 重置筛选
- Test/check:
  - [ ] pandora_actions/test/admin/audit/admin_audit_controller_test.dart::resetRestoresSevenDaysAndAllFilters
- Assertion scope: 恢复最近七个业务日、空关键词、全部动作/目标，从第一页读取。

### Requirement: 系统日志页面呈现真实加载空态与失败态

#### Scenario: 空结果
- Test/check:
  - [ ] pandora_actions/test/admin/audit/admin_audit_page_test.dart::emptyResultIsNotPermissionOrFailure
- Assertion scope: 空态显示，筛选仍可用，不出现占位记录或错误。

#### Scenario: 查询失败
- Test/check:
  - [ ] pandora_actions/test/admin/audit/admin_audit_page_test.dart::failureKeepsFiltersAndShowsRetry
- Assertion scope: 可重试失败态，保留条件，不用旧结果冒充当前结果。

#### Scenario: 快速切换筛选
- Test/check:
  - [ ] pandora_actions/test/admin/audit/admin_audit_controller_test.dart::staleResponseCannotOverwriteCurrentFilter
- Assertion scope: 旧响应不覆盖当前筛选、分页位置和结果。

### Requirement: 系统日志列表仅显示最小安全字段

#### Scenario: 展示一条密码重置日志
- Test/check:
  - [ ] pandora_actions/test/admin/audit/admin_audit_redaction_test.dart::passwordResetRowShowsNoSecret
- Assertion scope: 只显示操作者、USER_PASSWORD_RESET、目标人员 id、时刻；无新密码/提示/凭据。

#### Scenario: 展示关联目标
- Test/check:
  - [ ] pandora_actions/test/admin/audit/admin_audit_page_test.dart::relatedTypeAndIdAreRenderedForMembershipTagAndComment
- Assertion scope: 部门/团队成员、标签关系、评论记录分别显示 related_type/related_id；不显示成员姓名、标签名或评论正文。

#### Scenario: 列表无敏感载荷
- Test/check:
  - [ ] pandora_actions/test/admin/audit/admin_audit_redaction_test.dart::listAndExpandSurfacesHaveNoSensitiveFields
- Assertion scope: 列表/展开无正文、身份证、电话、请求体、差异、自由文本元数据。

## frontend--field-home

### Requirement: 今天的日志摘要

#### Scenario: 今天有日志
- Test/check:
  - [ ] pandora_actions/test/field/home/home_page_test.dart::todaySummaryOpensFullTextWithTodayOnlyEdit
- Assertion scope: 右下只显示今天一条；点击进全文，只有目标日是今天时可修改；D-1/D-2 不显示为可编辑。

#### Scenario: 今天没有日志
- Test/check:
  - [ ] pandora_actions/test/field/home/home_page_test.dart::missingTodayJournalShowsFriendlyEmptyWithoutRetry
- Assertion scope: 显示“今天还没有写日志”和写日志提示；无读取失败式重试；真实导航入口仅在注入时出现。

#### Scenario: 跨天与刷新
- Test/check:
  - [ ] pandora_actions/test/field/home/home_controller_test.dart::crossDayAndRefreshReloadNewToday
- Assertion scope: 跨业务日/下拉刷新读取新的今天，不沿用昨天；旧日志按历史只读。

### Requirement: 主页摘要允许详情阅读

#### Scenario: 日志摘要阅读
- Test/check:
  - [ ] pandora_actions/test/field/home/home_page_test.dart::summaryReadKeepsDraftAndLimitsEditToToday
- Assertion scope: 进入全屏今天全文；只有今天可修改，历史无修改入口；返回四宫格不覆盖日志页草稿。

#### Scenario: 新四格保持
- Test/check:
  - [ ] pandora_actions/test/field/home/home_page_test.dart::fourQuadrantTitlesAndPositionsRemain
- Assertion scope: 四标题、位置、取数口径不变，不恢复旧分类。

### Requirement: 首页内容密度与自然换行

#### Scenario: 长标题与长正文
- Test/check:
  - [ ] pandora_actions/test/field/home/home_density_test.dart::longTextShowsPreviewAndExactOverflow
- Assertion scope: 四格只显示适量预览和准确溢出提示，全文在展开层可达，不格内滚动。

#### Scenario: 日期
- Test/check:
  - [ ] pandora_actions/test/field/home/home_density_test.dart::taskDateFullyVisibleWithoutOverlap
- Assertion scope: 日期完整显示，计数/标题不覆盖日期。

#### Scenario: 四区同时可见
- Test/check:
  - [ ] pandora_actions/test/field/home/home_narrow_layout_test.dart::fourAreasRemainTwoByTwoAcrossStates
- Assertion scope: 两行两列保持，预览/溢出重算，不改变其他格位置。

## frontend--field-home-expanded

### Requirement: 四类板块提供全屏展开页

#### Scenario: 十条仍是十条
- Test/check:
  - [ ] pandora_actions/test/field/home/home_expansion_test.dart::personalTopTasksRemainTenNotAll
- Assertion scope: 只显示原查询前十条，可纵向查看，不扩展为全部任务。

#### Scenario: 目标与日志阅读
- Test/check:
  - [ ] pandora_actions/test/field/home/home_expansion_test.dart::todayLogEditableHistoryReadOnlyInExpanded
- Assertion scope: 目标全文可读；今天日志按当天规则可修改，历史/他人只读；不新增编辑入口或历史列表。

### Requirement: 展开层只复用已实现的附属操作

#### Scenario: 附属能力独立
- Test/check:
  - [ ] pandora_actions/test/field/home/home_expansion_test.dart::commentsIndependentAndOnlyTodayTagsEditable
- Assertion scope: 评论按查看权开放；仅今天日志可增删标签，历史只读；正文只读不封评论；无虚假入口。

## frontend--field-journal

### Requirement: 补写确认与成功后只读

#### Scenario: 确认补写
- Test/check:
  - [ ] pandora_actions/test/field/journal/journal_backfill_policy_test.dart::confirmBackfillSubmitsOnceWithTagsAndBecomesReadOnly
- Assertion scope: 确认框出现；确认后一次提交正文/引用/initialTagIds；成功后保存、取消、普通标签入口消失。

#### Scenario: 取消确认
- Test/check:
  - [ ] pandora_actions/test/field/journal/journal_backfill_policy_test.dart::cancelBackfillConfirmationKeepsDraftAndSendsNothing
- Assertion scope: 取消无写入，草稿和入口保持，不显示已保存。

#### Scenario: 补写成功后重开
- Test/check:
  - [ ] pandora_actions/test/field/journal/journal_backfill_policy_test.dart::reopenBackfilledDateShowsReadOnlyFullTextWithTags
- Assertion scope: 再次打开只有只读全文和已有标签，无修改/保存/取消/标签编辑。

#### Scenario: 已有历史日志
- Test/check:
  - [ ] pandora_actions/test/field/journal/journal_backfill_policy_test.dart::existingHistoricalEntryHasNoEditOrTagAffordance
- Assertion scope: 正文、引用、标签均只读，无伪可编辑控件。

#### Scenario: 历史并发冲突
- Test/check:
  - [ ] pandora_actions/test/field/journal/journal_backfill_policy_test.dart::conflictReloadsWinnerAndDiscardsBodyReferencesAndTags
- Assertion scope: 409 后提示已有日志、读取先成功原文/标签、丢弃本页成功态，不覆盖服务端。

### Requirement: 补写与当天编辑的跨日规则

#### Scenario: 历史补写跨日仍在窗口
- Test/check:
  - [ ] pandora_actions/test/field/journal/journal_cross_day_policy_test.dart::backfillAcrossMidnightInsideWindowCanSubmitOnce
- Assertion scope: 跨日后目标仍是新 D-2 时允许一次提交，成功后只读。

#### Scenario: 历史补写跨出窗口
- Test/check:
  - [ ] pandora_actions/test/field/journal/journal_cross_day_policy_test.dart::backfillAcrossMidnightOutsideWindowKeepsDraft
- Assertion scope: 目标早于新 D-2 时不发写入，草稿保留并提示超窗。

#### Scenario: 今天编辑跨日
- Test/check:
  - [ ] pandora_actions/test/field/journal/journal_cross_day_policy_test.dart::todayEditorAcrossMidnightDoesNotSilentlyBackfill
- Assertion scope: 跨日后不提交上一日，不自动转补写；提示载入今天并保留草稿。

### Requirement: 日志创建选择初始标签

#### Scenario: 创建时选择标签
- Test/check:
  - [ ] pandora_actions/test/field/journal/journal_initial_tags_test.dart::createFormSendsSelectedExistingTagsWithJournal
- Assertion scope: 今天新建/历史确认补写均可选既有标签；请求带 initialTagIds；成功后历史只读，今天正常。

#### Scenario: 标签无效时整体保存失败
- Test/check:
  - [ ] pandora_actions/test/field/journal/journal_initial_tags_test.dart::invalidInitialTagsShowFieldErrorAndNoFalseSuccess
- Assertion scope: 无效标签显示字段错误、保留草稿，不显示日志/标签保存成功。

#### Scenario: 更新不设置或清空初始标签
- Test/check:
  - [ ] pandora_actions/test/field/journal/journal_initial_tags_test.dart::editingExistingTodayWithoutInitialTagsPreservesTags
- Assertion scope: 已有今天日志更新省略 initialTagIds，正文/引用保存，既有标签和顺序不变。

#### Scenario: 非创建携带初始标签被拒
- Test/check:
  - [ ] pandora_actions/test/field/journal/journal_initial_tags_test.dart::existingJournalWithInitialTagsShowsConflict
- Assertion scope: 409 后显示冲突无成功，正文和既有标签不变。

### Requirement: 月历首页与按日编辑分区

#### Scenario: 首页月历替换编辑器
- Test/check:
  - [ ] pandora_actions/test/field/journal/journal_calendar_policy_test.dart::homeShowsMonthMarkersTodayBorderAndSelectedState
- Assertion scope: 七列月历、已写浅绿填充、今天边框、选中状态；草稿不标已写。

#### Scenario: 按日期阅读与补写
- Test/check:
  - [ ] pandora_actions/test/field/journal/journal_calendar_policy_test.dart::dateTapFollowsTodayBackfillReadOnlyBranches
- Assertion scope: 今天已有/缺失、D-1/D-2 已有/缺失、更早/未来分别进入正确入口。

#### Scenario: 按日编辑与唯一记录
- Test/check:
  - [ ] pandora_actions/test/field/journal/journal_calendar_policy_test.dart::todayEditUpdatesSameJournal
- Assertion scope: 保存今天已有日志更新同 id，不新建第二条；引用/报告/草稿规则不变。

#### Scenario: 返回保留月份与选中日期
- Test/check:
  - [ ] pandora_actions/test/field/journal/journal_calendar_policy_test.dart::returnKeepsMonthSelectedDateAndDraft
- Assertion scope: 从阅读/补写/编辑返回保留月份、选中日、未保存草稿，并重读该月摘要。

#### Scenario: 首页近三天摘要按日期状态打开
- Test/check:
  - [ ] pandora_actions/test/field/journal/journal_calendar_policy_test.dart::recentThreeDaySummaryUsesTodayBackfillReadOnlyBranches
- Assertion scope: 点击今天摘要进今天可编辑全文；D-1/D-2 缺失进确认补写；D-1/D-2 已有进只读全文；返回刷新摘要且保留浏览月份，未把所有摘要写成只读。

#### Scenario: 键盘或小屏或字号放大时的适配
- Test/check:
  - [ ] pandora_actions/test/field/journal/journal_calendar_policy_test.dart::smallScreenKeyboardAndTextScaleRemainReachable
- Assertion scope: 月历与编辑页可滚动，日期、正文和当前可用操作不被遮挡。

#### Scenario: 不新增底部顶层入口
- Test/check:
  - [ ] pandora_actions/test/field/navigation/field_shell_integration_test.dart::journalSubroutesDoNotAddSixthTab
- Assertion scope: 历史/编辑/阅读子页面下底部仍五入口，无第六栏。

### Requirement: 已保存日志提供独立评论区

#### Scenario: 窗口外历史正文只读但可以评论
- Test/check:
  - [ ] pandora_actions/test/field/journal/journal_read_policy_test.dart::historicalReadOnlyStillAllowsComments
- Assertion scope: 历史日志可读/发表/删本人评论；正文、引用、标签无编辑入口；不重触发报告。

#### Scenario: 当天日志尚未保存
- Test/check:
  - [ ] pandora_actions/test/field/journal/journal_read_policy_test.dart::unsavedTodayDoesNotSubmitComment
- Assertion scope: 无已保存 id 不发评论请求，不以日期/临时 id 冒充目标。

### Requirement: 日志支持共享多标签且不写入原文

#### Scenario: 日志标记与引用不同
- Test/check:
  - [ ] pandora_actions/test/field/journal/journal_read_policy_test.dart::todayTagEditDoesNotChangeBodyReferenceOrReport
- Assertion scope: 今天标签增删只调用标记接口，正文/引用/报告不变。

#### Scenario: 历史日志只读标签
- Test/check:
  - [ ] pandora_actions/test/field/journal/journal_read_policy_test.dart::historicalJournalShowsTagsWithoutOrdinaryEditing
- Assertion scope: D-1/D-2 只展示原有标签，无普通增删入口，初始标签仍可见。

### Requirement: 日志按月查看历史

#### Scenario: 新增
- Test/check:
  - [X] pandora_actions/test/field/journal/field_journal_page_test.dart::输入新正文并保存：同一条生效，成功后保存勾禁用
  - [ ] pandora_actions/test/field/journal/journal_history_page_test.dart::newTodayJournalAppearsOnlyTodayEditable
- Assertion scope: 保存新正文后同一记录生效、保存勾禁用；计划断言新日志出现在对应月份月历/历史且仅当天可再编辑。
- Coverage note: 现有测试未断言新记录出现在对应月份月历；`[ ]` 计划用例尚未创建。

#### Scenario: 按月查看历史
- Test/check:
  - [X] pandora_actions/test/field/journal/journal_calendar_page_test.dart::cross-month recent summaries are deduplicated and independent of browsing month
  - [X] pandora_actions/test/field/journal/journal_calendar_page_test.dart::older month response cannot replace current month
- Assertion scope: 切换月份读取当前月并去重，旧响应不覆盖；摘要可进入阅读。
- Coverage note: 未单独点击“已写日期格”验证返回保留月份；该路径由阅读返回用例部分覆盖。

#### Scenario: 月历首页无查看全部
- Test/check:
  - [X] pandora_actions/test/field/journal/journal_calendar_page_test.dart::journal calendar has no history view all and still browses months
- Assertion scope: 月历首页无 `journal-history-button`/“历史日志 · 查看全部”；切换月份和回到本月仍可用；历史列表读取次数为 0。

#### Scenario: 历史列表直接访问
- Test/check:
  - [X] pandora_actions/test/field/journal/journal_navigation_integration_test.dart::历史列表进只读全文再返回：来源仍是历史列表，分页与滚动位置保留
  - [X] pandora_actions/test/field/journal/journal_history_page_test.dart::空结果呈现真实空态，不填占位条目
  - [X] pandora_actions/test/field/journal/journal_history_page_test.dart::首取失败：如实失败并可重试成功
  - [ ] pandora_actions/test/field/journal/journal_history_page_test.dart::historyPagesToEndWithoutDuplicates
  - [ ] pandora_actions/test/field/journal/journal_history_page_test.dart::historyEmptyFailureAndEndAreDistinct
  - [ ] pandora_actions/test/field/journal/journal_history_page_test.dart::historyOpensReadOnlyFullText
- Assertion scope: 通过 `/journal/history` 直接路由进入列表；分页、滚动、空态、失败和全文返回路径保持；历史条目只读，今天全文路由保留原编辑资格。
- Coverage note: 分页到末尾、空/失败/结束三态和只读全文的既有计划用例尚未创建；今天全文路由保留编辑资格未在历史列表用例中断言；未单独验证“深链 + 失败/结束”的所有组合。

#### Scenario: 未进入不预取历史
- Test/check:
  - [X] pandora_actions/test/field/journal/journal_calendar_page_test.dart::journal calendar has no history view all and still browses months
  - [ ] pandora_actions/test/field/journal/journal_history_page_test.dart::homeDoesNotPrefetchHistory
- Assertion scope: 月历首页 `historyCallCount==0`，切换月份后仍为 0，不呈现历史列表加载态。
- Coverage note: 现有实际用例已覆盖不预取；`[ ]` 计划用例尚未创建。

### Requirement: 日志首页使用本人月历

#### Scenario: 按日期操作
- Test/check:
  - [ ] pandora_actions/test/field/journal/journal_calendar_policy_test.dart::dateTapFollowsTodayBackfillReadOnlyAndRefresh
- Assertion scope: 今天已有/缺失、D-1/D-2 已有/缺失分别进入正确入口，返回刷新月历且保留月份/选中日。

#### Scenario: 窗口外空日期
- Test/check:
  - [ ] pandora_actions/test/field/journal/journal_calendar_policy_test.dart::emptyOutsideWindowHasNoCreate
- Assertion scope: 窗口外/未来空日期无创建，无写请求。

#### Scenario: 六周小屏日期行可读且可滚动
- Test/check:
  - [X] pandora_actions/test/field/journal/journal_calendar_page_test.dart::日格最低高度随字号增大，六周小屏滚动且普通屏一屏
- Assertion scope: 360×800/1.3 六周月份日期行高度 >=48dp 且高于 1.0 普通屏，七列宽度均分（不要求 48dp 宽）；正文可滚动，PageHeader/底部导航固定，3 条摘要保留。
- Coverage note: 未单独断言日期文本为单行；该 THEN 片段仍缺直接断言。

#### Scenario: 普通屏保持一屏
- Test/check:
  - [X] pandora_actions/test/field/journal/journal_calendar_page_test.dart::日格最低高度随字号增大，六周小屏滚动且普通屏一屏
- Assertion scope: 430×932/1.0 五周 `maxScrollExtent<=0.1`，3 条摘要 hit-testable，底部导航贴底且页面无异常。
- Coverage note: 未单独断言 PageHeader 的固定位置；由该用例的普通屏一屏断言间接覆盖。

#### Scenario: 月历标记
- Test/check:
  - [ ] pandora_actions/test/field/journal/journal_calendar_policy_test.dart::savedDateFillTodayBorderSelectedState
- Assertion scope: 只对已保存日期填充；今天有无日志都有边框；选中与今天可区分。

#### Scenario: 月份读取失败
- Test/check:
  - [ ] pandora_actions/test/field/journal/journal_calendar_policy_test.dart::monthFailureKeepsSkeletonAndRetry
- Assertion scope: 月历骨架保留，可重试错误，不把失败日期当未写。

### Requirement: 正文右下角圆形保存仅在变动时启用

#### Scenario: 保存圆形入口与变动状态
- Test/check:
  - [ ] pandora_actions/test/field/journal/journal_editor_controller_test.dart::saveButtonOnlyForLegalDirtyTodayOrConfirmedBackfill
- Assertion scope: 合法且 dirty 才启用；改回原样/成功后灰显或关闭；历史已有无保存；提交中不重复；布局不遮挡。

## frontend--field-person-calendar

### Requirement: 目标员工视图的入口与最小人员契约

#### Scenario: 从人员行进入目标视图
- Test/check:
  - [ ] pandora_actions/test/field/person_calendar/person_calendar_flow_test.dart::personTapOpensTargetRouteAndBackRestoresLookup
- Assertion scope: 回调只打开该 id 的目标视图；返回保留目录层级、关键词和滚动位置。

#### Scenario: 未提供回调时保持浏览
- Test/check:
  - [ ] pandora_actions/test/shared/people_lookup_page_test.dart::withoutCallbackPersonRowsHaveNoFakeTargetEntry
- Assertion scope: 人员行无 onTap/选中态/占位提示；部门和团队仍可浏览。

#### Scenario: 不是顶层入口
- Test/check:
  - [ ] pandora_actions/test/field/person_calendar/field_routes_test.dart::targetViewIsRootOverlayNotSixthTab
- Assertion scope: 底部仍五入口；目标路由在根覆盖层，返回不切栏。

### Requirement: 目标身份摘要与月份由服务端授权

#### Scenario: 有权查看下属
- Test/check:
  - [ ] pandora_actions/test/field/person_calendar/person_calendar_page_test.dart::authorizedTargetShowsCallbackSummaryMarkersAndTasks
  - [ ] pandora_actions/test/api_field/journal_api_test.dart::targetMonthUsesCreatorIdAndPropagates403
  - [ ] pandora_actions/test/api_field/calendar_api_test.dart::targetTasksUseAssociatedUserIdAndPropagate403
- Assertion scope: 页面用回调姓名/职位，不请求完整人员详情；数据层实际发送 target creatorId/associatedUserId，失败原样传递。

#### Scenario: 只有人员目录可见
- Test/check:
  - [ ] pandora_actions/test/field/person_calendar/person_calendar_permission_test.dart::directoryVisibilityAloneYieldsFullPageDenied
- Assertion scope: 日志/任务均无权时整页无权限，不显示 marker、任务名、条数或部分数据。

#### Scenario: 日志成功而任务被拒
- Test/check:
  - [ ] pandora_actions/test/field/person_calendar/person_calendar_permission_test.dart::log200Task403DiscardsLogMarkers
- Assertion scope: 日志 200、任务 403 时整页无权限，已取得的日志日期标记全部丢弃，不保留任务区/计数。

#### Scenario: 任务成功而日志被拒
- Test/check:
  - [ ] pandora_actions/test/field/person_calendar/person_calendar_permission_test.dart::task200Log403DiscardsTasksAndPlusN
- Assertion scope: 任务 200、日志 403 时整页无权限，任务条、日期和 `+n` 全部丢弃。

#### Scenario: 深链没有姓名摘要
- Test/check:
  - [ ] pandora_actions/test/field/person_calendar/person_calendar_page_test.dart::deeplinkNeutralHeaderWithoutUserDetailRequest
- Assertion scope: 无 LookupPerson 时页眉中性“员工视图”，不调用完整人员详情，仍按 id 读月数据。

#### Scenario: 会话切换
- Test/check:
  - [ ] pandora_actions/test/field/person_calendar/person_calendar_flow_test.dart::sessionChangeClosesAndClearsTargetData
- Assertion scope: 退出/失效/换账号关闭页面，目标摘要、markers、任务、错误清空，新账号不复用缓存。

### Requirement: 日号日志标记可打开既有全文并按原资格

#### Scenario: 有日志的日期
- Test/check:
  - [ ] pandora_actions/test/field/person_calendar/person_calendar_marker_test.dart::savedLogDayUsesSharedMintFillAndOpensExistingFullText
- Assertion scope: 日期数字用共享浅绿 marker；数字是独立按钮，点击打开该日志既有全文；非本人/历史按原规则只读。

#### Scenario: 本人目标的今天日志
- Test/check:
  - [ ] pandora_actions/test/field/person_calendar/person_calendar_flow_test.dart::selfTodayJournalKeepsOriginalEditInFullTextOverviewHasNoEdit
- Assertion scope: self 目标点今天日志进入既有全文，本人今天仍按原规则有编辑入口；目标概览本身无编辑动作；历史已有/非本人仍只读。

#### Scenario: 今天无日志
- Test/check:
  - [ ] pandora_actions/test/field/person_calendar/person_calendar_marker_test.dart::todayWithoutLogHasBorderNoJournalAction
- Assertion scope: 不填充、显示今天边框；日期格仍走原有周路径，无日志动作/语义。

#### Scenario: 今天有日志
- Test/check:
  - [ ] pandora_actions/test/field/person_calendar/person_calendar_marker_test.dart::todayWithLogHasFillBorderAndTwoRealActions
- Assertion scope: 同时显示填充与边框；日志数字动作与日期格周动作各自可访问，不互相顶替。

#### Scenario: 无日志回调
- Test/check:
  - [ ] pandora_actions/test/field/person_calendar/person_calendar_marker_test.dart::missingJournalCallbackLeavesNoFakeButtonOrSemantics
- Assertion scope: 无真实全文回调时不渲染可点击日志数字，不保留“查看日志”读屏承诺；任务/日期真实路径保留。

#### Scenario: 草稿不冒充日志
- Test/check:
  - [ ] pandora_actions/test/field/person_calendar/person_calendar_marker_test.dart::draftOrFailureDoesNotFillDay
- Assertion scope: 仅有草稿或日志读取失败不显示已写 marker，也不把失败当未写成功。

### Requirement: 目标视图复用现有月周日与任务布局

#### Scenario: 月视图查看路径
- Test/check:
  - [ ] pandora_actions/test/field/person_calendar/person_calendar_navigation_test.dart::monthDateTaskAndPlusNStillOpenWeek
- Assertion scope: 日期格、任务条、`+n` 均进入所在周；日志数字独立动作按 marker 条处理。

#### Scenario: 周与日查看路径
- Test/check:
  - [ ] pandora_actions/test/field/person_calendar/person_calendar_navigation_test.dart::weekDateOpensDayAndTaskOpensExistingDetail
- Assertion scope: 周点日进入日；周/日点任务进入既有详情；目标 scope 任务集一致。

#### Scenario: 目标员工的任务集合
- Test/check:
  - [ ] pandora_actions/test/field/person_calendar/person_calendar_task_parity_test.dart::targetOnlyActiveClosedAssignedAcrossLevels
- Assertion scope: 待审核/已驳回/仅创建未关联不进入历/周/日；有效关联 IN_PROGRESS/CLOSED 进入。

#### Scenario: 跨天与三行上限
- Test/check:
  - [ ] pandora_actions/test/field/person_calendar/person_calendar_task_parity_test.dart::crossDayBandsAndPlusNMatchOwnView
- Assertion scope: 连续跨天条、三行上限、`+n` 计数与本人视图同一布局/口径，不新增规则。

#### Scenario: 业务时区边界
- Test/check:
  - [ ] pandora_actions/test/field/person_calendar/person_calendar_task_parity_test.dart::businessWallClockDrivesDayWeekAndToday
- Assertion scope: UTC 时刻按配置时区换算，日/周归属、跨日切分和今天标记不随设备本地时区改变。

#### Scenario: 任务详情权限不扩大
- Test/check:
  - [ ] pandora_actions/test/field/person_calendar/person_calendar_navigation_test.dart::taskDetailUsesOriginalPermissionsOnly
- Assertion scope: 打开详情走原任务权限，允许/拒绝与既有详情一致，未新增全局职位禁令；拒绝时显示既有权限态。

### Requirement: 本人视图不变而目标交互与状态如实呈现

#### Scenario: 本人视图保持原样
- Test/check:
  - [ ] pandora_actions/test/field/calendar/field_calendar_page_test.dart::selfViewKeepsButterTodayAndNoJournalDecorator
- Assertion scope: 本人月视图 today 仍 butter，无日志 marker、无目标动作；月/周/日布局与原查看路径不变。

#### Scenario: 目标视图的浏览上下文
- Test/check:
  - [ ] pandora_actions/test/field/person_calendar/person_calendar_page_test.dart::targetContextPersistsAcrossMonthWeekDayAndBack
- Assertion scope: 切月/周/日目标人不变，任务查询带当前目标/范围；返回月保留所选日期并显示可辨认选中视觉；“回到本月”仅在非当前月出现，当前月不占位。

#### Scenario: 空月份
- Test/check:
  - [ ] pandora_actions/test/field/person_calendar/person_calendar_page_test.dart::emptyMonthKeepsFullGridWithoutFakeData
- Assertion scope: 月历完整，无假 marker/任务条，无空态破坏网格。

#### Scenario: 读取失败
- Test/check:
  - [ ] pandora_actions/test/field/person_calendar/person_calendar_page_test.dart::logOrTaskFailureOrTargetValidationFailureShowsWholePageRetry
- Assertion scope: 日志/任务失败或目标校验失败显示整页可重试失败，不保留旧月份部分数据；重试使用当前人员/月份。

#### Scenario: 快速切换月份
- Test/check:
  - [ ] pandora_actions/test/field/person_calendar/person_calendar_page_test.dart::staleMonthResponseCannotOverwriteCurrentMonth
- Assertion scope: 旧请求后到不覆盖当前月份的 marker/任务条/选中状态。

## frontend--people-lookup

### Requirement: 共享人员层级查找

#### Scenario: 部门直属成员
- Test/check:
  - [ ] pandora_actions/test/shared/people_lookup_page_test.dart::departmentDirectMembersRemainVisible
- Assertion scope: 部门“全部人员”仍含未加入团队直属成员，层级和去重不变。

#### Scenario: 其他人员
- Test/check:
  - [ ] pandora_actions/test/shared/people_lookup_api_repository_test.dart::其他人员只包含管理员创始人及无有效部门人员，部门关系失败不冒充无部门
- Assertion scope: 计划断言根层其他人员只出现管理员、创始人及无有效部门关系人员；部门关系读取失败显示可重试错误，不返回错误的无部门集合。
- Coverage note: 当前测试源码没有该具名用例；现有 API 测试只确认根层存在“其他人员”入口，未进入该层。保持 pending。

#### Scenario: 多组织与同页去重
- Test/check:
  - [X] pandora_actions/test/shared/people_lookup_page_test.dart::逐级进入返回、限定候选去重、最底层点击人员不执行操作
  - [X] pandora_actions/test/shared/people_lookup_api_repository_test.dart::真实请求逐级加载部门团队成员，按业务候选范围过滤并按id去重
- Assertion scope: 页面测试确认同一列表重复 id 只显示一行、候选范围过滤、人员行点击不新增请求；API 测试确认成员摘要重复 `userId` 合并、`allowedPersonIds` 收窄候选。
- Coverage note: 同一人跨组织/团队的真实归属展示仍缺用例；同页去重已覆盖。

#### Scenario: 未提供人员点击回调
- Test/check:
  - [ ] pandora_actions/test/shared/people_lookup_page_test.dart::withoutOnPersonTapPersonRowsRemainReadOnlyNoFakeSemantics
- Assertion scope: 人员行无 onTap/选中态/占位提示/虚假可点击语义；部门/团队导航正常。

#### Scenario: 提供人员点击回调
- Test/check:
  - [ ] pandora_actions/test/shared/people_lookup_page_test.dart::onPersonTapFiresOnceWithLookupPerson
- Assertion scope: 点击人员行只回调一次，参数 id/姓名/账号/职位正确；不弹选择结果、不改组织、页面位置保留。

#### Scenario: 回调不是授权范围
- Test/check:
  - [ ] pandora_actions/test/shared/people_lookup_page_test.dart::allowedPersonIdsOnlyNarrowsCandidatesNotAuthorizes
  - [ ] pandora_actions/test/field/person_calendar/person_calendar_permission_test.dart::callbackPayloadAloneCannotAuthorizeTargetData
- Assertion scope: 组件只把 allowedPersonIds 当候选过滤且回调不带授权；目标页在服务端 403 时整页拒绝，两个断言合起来覆盖“候选收窄不授予数据权限”。
