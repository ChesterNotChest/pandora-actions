# Test Plan

> 规划状态：以下全部是待实现、待创建或待确认的测试映射，全部未执行。`[ ]` 只表示映射尚未确认，不代表失败或通过。`feat-find-my-man` 的人员查找与日志月历已通过正常 merge 进入基线；相关定位按当前工作树与已 sync 主 sidecar 记录，本阶段不运行实现测试。员工视图已按最新决定改为“日/周/月切换 + 单张横向联系/完成率卡 + 358×396 日历 + 本月日志列表”，旧月-only/无周日断言需改写，见对应段。
>
> 审计合同已按用户决策扩充为成功+失败、结构化详情、结果筛选、独立失败事务与最近 52 周操作结果热力图。现有 backend/admin 审计代码和测试仍是旧合同（只记成功、最小字段、失败不落库、页面不展开详情、无墙）；审计段中保留的真实旧测试名只表示“待改写/待扩展”，新增测试名标 `[ ]` 并注明待新增。`[X]` 不是执行，`[ ]` 也不是失败。

## backend--admin-audit-log

> 审计合同已扩充为成功+失败、结构化详情、结果筛选与独立失败事务。现有 `AuditTrailMysqlTest`/`AuditLogApiTest`/`AuditRedactionTest` 仍是旧合同（只记成功、最小字段、失败不落库、详情不展开）；下文中保留真实旧测试名只表示“待改写/待扩展”，不是已满足新合同。新增测试名标 `[ ]` 并注明待新增。

### Requirement: 系统日志记录成功与失败的业务写入

#### Scenario: 不同职位和入口的成功写入
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/AuditTrailMysqlTest.java::mixedRolesAndChannelsAppendOneEach
  - [ ] pandora_server/src/com/pandora/server/tests/AuditTrailMysqlTest.java::actorSnapshotAndOccurredAtRemainHistorical
- Assertion scope: 各入口成功写入只产生一条记录，操作者为真实认证身份；旧审计保存旧姓名/职位快照；UTC 毫秒准确；新增断言 success=true 且 details 为可用详情。
- Coverage note: 现有测试只覆盖旧成功最小字段，需扩展 success/details 断言，不能直接当作新合同通过。

#### Scenario: 已认证失败写入产生失败记录
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/AuditFailureMysqlTest.java::permissionValidationConflictAndServerFailuresAppendAfterRollback
- Assertion scope: 已认证用户触发 403/400/409/500 时，原业务不提交，失败审计在原事务回滚后以独立事务追加一条 success=false，带稳定错误族/原因与可用详情；原 HTTP 状态不变。
- Coverage note: 待新增。现有 `AuditTrailMysqlTest::validationAndBusiness500FailuresDoNotAppend` 是旧合同，断言失败不落库，必须改写为失败落库断言，不能继续作为新合同覆盖。

#### Scenario: 读取不产生系统日志
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/AuditTrailMysqlTest.java::readsDoNotAppend
- Assertion scope: 读取任务、日志、标签、评论、人员、审计、系统信息后表行数不变。

#### Scenario: 登录、未认证与自动 AI 不产生系统日志
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/AuditTrailMysqlTest.java::loginFailureAndAiRetryDoNotAppend
  - [ ] pandora_server/src/com/pandora/server/tests/AuditFailureMysqlTest.java::unauthenticatedRequestsDoNotForgeActor
- Assertion scope: 登录/登出、未认证请求、AI 生成/重试不新增审计，也不伪造系统用户；登录失败不产生业务写失败记录。
- Coverage note: 旧测试的登录/AI 部分仍可复用；`validationAndBusiness500FailuresDoNotAppend` 已被新失败合同取代。

#### Scenario: 创建失败不伪造目标 id
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/AuditFailureMysqlTest.java::failedCreateUsesNullTargetIdWithoutFabrication
- Assertion scope: 创建类写入在生成 id 前失败时 target_id 为 NULL，不写 0/负数；成功创建带真实新 id。
- Coverage note: 待新增；旧 `AuditAction.targetRequired` 只覆盖成功路径，需要为失败创建允许空目标 id。

### Requirement: 成功同事务、失败回滚后独立事务

#### Scenario: 审计写入失败
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/AuditAtomicityMysqlTest.java::auditFailureRollsBackBusinessChange
- Assertion scope: 强制成功审计追加抛错时业务写入回滚并返回内部失败，库中无业务变更和成功审计。

#### Scenario: 失败记录独立事务
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/AuditFailureMysqlTest.java::failureAuditUsesIndependentTransactionAfterRollback
- Assertion scope: 原业务事务回滚完成后才写失败审计，使用独立事务；失败审计失败时业务仍保持回滚，不出现同一事务内写失败记录。
- Coverage note: 待新增；现有 `AuditAtomicityMysqlTest` 只覆盖成功审计失败回滚，不覆盖失败路径的事务顺序。

#### Scenario: 失败审计不可用不覆盖原错误
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/AuditFailureMysqlTest.java::failureAuditFailurePreservesOriginalHttpError
- Assertion scope: 失败审计自身抛错时客户端仍收到原 400/403/409/500，不收到审计错误或成功；不新增成功记录。

#### Scenario: 一次请求一个终态
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/AuditFailureMysqlTest.java::oneRequestHasSingleTerminalAudit
- Assertion scope: 复合写入/嵌套服务只追加一条与最终结果一致的审计，不重复写成功和失败。

#### Scenario: 审计不可编辑
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/AuditLogApiTest.java::noMutationEndpointIsExposed
- Assertion scope: 只有查询入口；修改/删除/恢复/清空不可达或返回 404/405，审计行不变。

### Requirement: 动作覆盖现有业务写接口

#### Scenario: 个人与组织写入
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/AuditTrailMysqlTest.java::profileOrganizationGoalActionsUseFixedCodes
- Assertion scope: 个人资料/本人密码、人员生命周期、部门/团队、部门成员/团队成员、目标与目标首页写入各一条固定动作；成员动作目标组织 + 关联用户；新增断言白名单详情与失败动作。
- Coverage note: 现有测试只覆盖动作/目标，需补详情与失败覆盖。

#### Scenario: 任务与个人偏好写入
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/AuditTrailMysqlTest.java::taskAndPersonalPreferenceActions
- Assertion scope: 任务创建/编辑/逻辑删除/审核/重提/终止/关联人替换及个人十大顺序各记录固定动作，目标为任务或用户；详情只含有界标题/状态/计数/摘要，不保存完整名单或正文。
- Coverage note: 现有测试未检查详情白名单与失败路径。

#### Scenario: 日志写入
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/AuditTrailMysqlTest.java::journalActionsUseCreateUpdateBackfill
- Assertion scope: 今天新建→JOURNAL_CREATE，今天更新→JOURNAL_UPDATE，D-1/D-2 补写→JOURNAL_BACKFILL，目标为日志 id；详情带业务日与有界内容摘要；初始标签不额外拆事件。

#### Scenario: 标签与评论写入
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/AuditTrailMysqlTest.java::tagAndCommentActionsUseRelatedTargets
- Assertion scope: 标签 CRUD、标签关系增删、评论发表/删除各有固定动作；关系事件带关联标签，评论事件带所属任务/日志；详情只保存有界名称/摘要，不保存完整正文。

#### Scenario: 权限拒绝、校验、冲突与服务错误均产生失败动作
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/AuditFailureMysqlTest.java::failureActionsUseStableCodesAcrossFamilies
- Assertion scope: 人员/组织/目标/任务/日志/标签/评论各动作族分别触发 403/400/409/500，均按固定动作码追加失败记录，错误族稳定，不写成功记录。
- Coverage note: 待新增；现有 `AuditTrailMysqlTest::validationAndBusiness500FailuresDoNotAppend` 是旧合同，必须替换。

### Requirement: 系统日志查询仅管理员可读并稳定分页

#### Scenario: 管理员按条件查询
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/AuditLogApiTest.java::filtersAndPaginationUseSameSet
- Assertion scope: 日期、操作者关键词、动作、目标类型、结果 AND 生效；items/total/last 同源，稳定排序无重漏；每条带稳定 id、success 与详情。
- Coverage note: 现有测试需扩展 `success` 过滤与 id/success/details 响应断言。

#### Scenario: 按结果筛选
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/AuditLogApiTest.java::successFilterSeparatesSucceededAndFailed
- Assertion scope: `success` 缺省返回全部，true 只返回成功，false 只返回失败；不出现重复 onlyFailed 语义。
- Coverage note: 待新增。

#### Scenario: 响应包含稳定记录 id 与结果
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/AuditLogApiTest.java::responseIncludesStableIdResultAndDetails
- Assertion scope: 每条带稳定非空 id；成功记录 success=true、失败字段为空；失败记录 success=false、errorCode/errorReason 非空；details 为结构化列表，detailsTruncated 明确。
- Coverage note: 待新增；旧 `responseFieldsAreMinimalAllowlistWithRelated` 只断言旧最小字段。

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

### Requirement: 系统日志内容包含结构化详情且保持安全

#### Scenario: 查询响应字段
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/AuditLogApiTest.java::responseFieldsAreMinimalAllowlistWithRelated
- Assertion scope: 返回 id、时刻、actor id/姓名/职位、动作、目标类型/id、按需关联、success、失败时 errorCode/errorReason、details/detailsTruncated；不含被禁止字段。
- Coverage note: 现有测试只断言旧最小字段，需扩展新字段与详情断言。

#### Scenario: 结构化详情包含有意义的改动内容
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/AuditDetailsMysqlTest.java::perActionDetailsIncludeChangedFieldsWithoutBeforeAfter
- Assertion scope: 任务更新/人员资料更新/日志补写等代表动作的 details 含目标、修改字段或新值/内容摘要，不是仅动作+目标 id；不出现 before/after 或字段前后差异。
- Coverage note: 待新增；现有 `AuditTrailMysqlTest` 只检查动作/目标，不检查详情内容。

#### Scenario: 详情截断
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/AuditDetailsTest.java::capsAndTruncationMarkers
- Assertion scope: 超过条目数/单值/体积上限时按上限截断并标记 truncated，保留明确提示；不静默丢弃，不保存完整长正文。
- Coverage note: 待新增；需要集中详情构造器与 guard 的单元测试。

#### Scenario: 不保存原始载荷与敏感字段
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/AuditRedactionTest.java::rawRequestAndSensitiveFieldsAreAbsent
  - [ ] pandora_server/src/com/pandora/server/tests/AuditRedactionTest.java::detailsOmitSecretsAndRawPayload
- Assertion scope: 密码/初始密码/token/会话凭据/身份证号/电话/日志评论全文/原始请求响应/前后差异/堆栈均不进入表、详情或查询响应；白名单短字段可保留。
- Coverage note: 旧测试可能把“无 detail/无展开”当作安全断言，需改写为“有白名单详情但无敏感字段/原始载荷”。

#### Scenario: 失败原因安全
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/AuditFailureMysqlTest.java::failureReasonsAreStableAndSafe
- Assertion scope: 403/400/409/500 的 errorCode/errorReason 使用稳定安全码与文案，不含 SQL、堆栈、凭据或内部异常原文。
- Coverage note: 待新增；旧测试只检查“失败不落库”。

#### Scenario: 运维输出不替代审计
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/AuditTrailMysqlTest.java::auditReadDoesNotUseStdout
- Assertion scope: 查询只读审计表，stdout 内容变化不影响查询结果或行数。

### Requirement: 系统日志提供最近52周按业务日聚合统计

#### Scenario: 最近52周窗口含本周
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/AuditStatsMysqlTest.java::windowIs52WeeksMondayToSundayIncludingCurrentWeek
- Assertion scope: 业务日 2026-10-28 时 windowStart=2025-11-03、windowEnd=2026-11-01、days=364；含本周，未来日期 future=true 且计数 0。

#### Scenario: 按业务日聚合跨UTC日界
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/AuditStatsMysqlTest.java::bucketsByBusinessDateAcrossUtcMidnight
- Assertion scope: occurred_at 2026-08-16T16:30:00Z 在 +08:00 归入 8/17 桶；成功/失败分别计数，不按 UTC 日分桶。

#### Scenario: 空日归零且总量同源
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/AuditStatsMysqlTest.java::zeroFillsAllDaysAndTotalsEqualDailySums
- Assertion scope: days 364 条升序，空日 success/failed/total=0；total/succeeded/failed 等于 days 求和，不另做总数查询。

#### Scenario: 窗口边界半开
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/AuditStatsMysqlTest.java::windowBoundaryUsesBusinessTimeInclusiveExclusive
- Assertion scope: windowStart 00:00 计入、windowEnd+1 00:00 不计入；窗口外记录不进入 days/total。

#### Scenario: 列表筛选不改变统计范围
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/AuditStatsApiTest.java::statsIgnoresListFiltersAndPage
- Assertion scope: 列表日期/操作者/动作/目标/结果/页码/页大小不改变 stats 固定 52 周窗口；墙总量与列表筛选总数分别返回/标注。

#### Scenario: 非管理员查询统计
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/AuditLogApiTest.java::statsRequiresAdminAndHidesTotals
- Assertion scope: 创始/部门老总/团队长/员工 403，不返回 days、total 或任何统计。

#### Scenario: 统计查询失败不冒充空
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/AuditStatsApiTest.java::statsFailureIsNotZeroFilled
- Assertion scope: 聚合/查询失败返回稳定内部失败，不返回全零 200；不读 stdout，不把失败伪装成空墙。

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

### Requirement: 目标员工月概览与任务计数

#### Scenario: 上级读取目标概览
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskTargetOverviewApiTest.java::supervisorReadsOverviewCountsAndAllowedProfileFields
  - [ ] pandora_server/src/com/pandora/server/tests/TaskTargetOverviewApiTest.java::omittedMonthUsesCurrentBusinessMonth
  - [ ] pandora_server/src/com/pandora/server/tests/TaskTargetOverviewMysqlTest.java::countsTargetEffectiveAssociationsWithinViewerScopeAndMonth
- Assertion scope: 200 返回姓名/电话/邮箱、month、completed/executable/applicable；计数只来自目标有效关联且查看者可见、截止日在该月的任务；不传 month 时固定业务时钟下按当前业务月查询；不返回 ratePercent。
- Coverage note: 待新增；现有 TaskTargetPerson 测试只覆盖任务列表，不覆盖概览计数及 month 缺省。

#### Scenario: 目标不存在或停用
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskTargetOverviewApiTest.java::missingOrDisabledTargetIsNotFound
- Assertion scope: 404，不返回资料或计数。

#### Scenario: 无权查看目标
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskTargetOverviewApiTest.java::unauthorizedTargetIsForbidden
- Assertion scope: `canViewPersonCalendar` 不通过时 403；人员目录/资料可见不替代授权。

#### Scenario: 非法月份
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskTargetOverviewApiTest.java::invalidMonthIsValidationFailed
- Assertion scope: 非 `YYYY-MM` 返回 `VALIDATION_FAILED`，不读取统计。

#### Scenario: 计数口径与目标关联
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskTargetOverviewMysqlTest.java::countsOnlyTargetEffectiveAssociationsWithinViewerScope
- Assertion scope: 同月已关闭/进行中/待审核/已驳回/仅他人关联夹具；completed 只计已关闭，executable 只计进行中+已关闭，待审核/已驳回/未关联目标不进入。

#### Scenario: 零分母与最小响应
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskTargetOverviewApiTest.java::zeroDenominatorAndNoRatePercent
- Assertion scope: completed=0、executable=0、applicable=false；不返回 0% 或 ratePercent。

#### Scenario: 响应字段最小化
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskTargetOverviewApiTest.java::responseOnlyAllowedFieldsNoIdCardBirthdayMbti
- Assertion scope: 响应只有姓名/电话/邮箱、month、completed/executable/applicable；不含身份证号/生日/MBTI/其他资料/ratePercent。

## frontend--admin-operation-audit

> 现有 `admin_audit_*` 测试是旧合同（无结果/详情/页大小；redaction 测试还禁止展开）。下文中保留真实旧测试名只表示“待改写/待扩展”，不是已满足新合同；新增测试名标 `[ ]` 并注明待新增。

### Requirement: 管理端提供只读系统日志入口

#### Scenario: 管理员打开系统日志
- Test/check:
  - [ ] pandora_actions/test/admin/audit/admin_audit_page_test.dart::adminRouteShowsSystemLogListNotRuntimeFacts
  - [ ] pandora_actions/test/admin/shell/admin_nav_test.dart::systemGroupContainsSystemLogAndSystemInfo
- Assertion scope: `/audit` 显示“系统日志”和筛选/列表，不含平台/构建/渲染器；系统分组同时有系统信息与系统日志。
- Coverage note: 入口/导航断言可复用；页面新增结果/详情/页大小后需扩展，不改变只读/拒绝语义。

#### Scenario: 非管理员被拒绝
- Test/check:
  - [ ] pandora_actions/test/admin/audit/admin_audit_page_test.dart::forbiddenClearsRowsTotalAndLoading
- Assertion scope: 403 时只显示无权限与返回入口，旧账号/旧查询行、总数、加载态消失。

#### Scenario: 页面只读
- Test/check:
  - [ ] pandora_actions/test/admin/audit/admin_audit_page_test.dart::systemLogPageHasNoEditDeleteClearOrExportActions
- Assertion scope: 页面无编辑、删除、清空、导出动作，数据不能客户端改写；展开/复制是只读，不是写入动作。

#### Scenario: 仅 Web 管理端提供入口
- Test/check:
  - [ ] pandora_actions/test/admin/shell/admin_nav_test.dart::systemGroupContainsSystemLogAndSystemInfo
- Assertion scope: Web 管理端仅在管理员导航出现“系统日志”；APP 不新增审计页面/入口，员工端原日历与日志补写入口不变。
- Coverage note: 现有 admin 导航测试只覆盖 Web 管理端入口；APP 入口缺失是客户端范围约束，不新增 APP 测试，也不改员工端业务。

### Requirement: 系统日志筛选与分页使用服务端结果

#### Scenario: 应用筛选与翻页
- Test/check:
  - [ ] pandora_actions/test/admin/audit/admin_audit_controller_test.dart::applyFiltersThenPageKeepsConditions
- Assertion scope: 应用后第一页读取，翻页携带同条件，按服务端顺序展示，不重复页。
- Coverage note: 现有测试未含结果筛选；需扩展 `success` 条件与页大小保持断言。

#### Scenario: 非法日期区间
- Test/check:
  - [ ] pandora_actions/test/admin/audit/admin_audit_controller_test.dart::rejectsPartialReversedOrOver31DayRange
- Assertion scope: 只填一端、逆序、超过 31 日即就地提示，不发请求。

#### Scenario: 重置筛选
- Test/check:
  - [ ] pandora_actions/test/admin/audit/admin_audit_controller_test.dart::resetRestoresSevenDaysAndAllFilters
- Assertion scope: 恢复最近七个业务日、空关键词、全部动作/目标/结果，从第一页读取。
- Coverage note: 需增加“重置不改变当前页大小”断言。

#### Scenario: 按结果筛选
- Test/check:
  - [ ] pandora_actions/test/admin/audit/admin_audit_controller_test.dart::resultFilterMapsToOptionalSuccessAndResetsPage
- Assertion scope: 全部省略 `success`，成功发送 `success=true`，失败发送 `success=false`；应用结果筛选回第一页并保留其他条件。
- Coverage note: 待新增；不得增加重复 onlyFailed 参数/控件。

#### Scenario: 切换每页条数
- Test/check:
  - [ ] pandora_actions/test/admin/audit/admin_audit_controller_test.dart::pageSizeChangeKeepsFiltersAndRequestsFirstPage
  - [ ] pandora_actions/test/admin/audit/admin_audit_page_test.dart::pageSizeSelectorOffers20_50_100
- Assertion scope: 切换 20/50/100 时保留筛选、请求 `page=0`、新 size 生效，后续翻页沿用，末页仍由服务端 `last` 判定。
- Coverage note: 待新增；现有 `pageSize` 是构造期固定值，需要提升为可变查询状态。

#### Scenario: 紧凑筛选保留应用语义
- Test/check:
  - [ ] pandora_actions/test/admin/audit/admin_audit_page_test.dart::compactFiltersKeepExplicitApply
- Assertion scope: 宽屏筛选压缩为单行/自然换行，仍保留“应用筛选/重置”，不变成选择即查；窄屏不裁掉筛选字段。
- Coverage note: 待新增布局断言；不需要新查询语义。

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
- Assertion scope: 旧响应不覆盖当前筛选、分页位置和结果；结果/页大小切换沿用同一 generation 保护。

### Requirement: 系统日志列表显示结果并提供安全详情

#### Scenario: 展示一条密码重置日志
- Test/check:
  - [ ] pandora_actions/test/admin/audit/admin_audit_redaction_test.dart::passwordResetRowShowsNoSecret
- Assertion scope: 只显示操作者、USER_PASSWORD_RESET、目标人员 id、结果与时刻；详情只显示 credentialReset 等安全布尔，无新密码/提示/凭据。
- Coverage note: 现有测试需扩展详情安全断言。

#### Scenario: 展示关联目标
- Test/check:
  - [ ] pandora_actions/test/admin/audit/admin_audit_page_test.dart::relatedTypeAndIdAreRenderedForMembershipTagAndComment
- Assertion scope: 部门/团队成员、标签关系、评论记录分别显示 related_type/related_id；详情可有界显示白名单标签名/摘要，但不内联成员 PII 或评论全文。

#### Scenario: 失败记录显示结果与原因
- Test/check:
  - [ ] pandora_actions/test/admin/audit/admin_audit_detail_test.dart::failureRowShowsSafeCodeAndReason
- Assertion scope: 列表显示失败结果；展开详情显示稳定 errorCode/安全 errorReason 与可用详情，不显示 SQL/堆栈/内部异常原文。
- Coverage note: 待新增；旧页面测试只覆盖成功记录。

#### Scenario: 动作图标与结果列保留文字语义
- Test/check:
  - [ ] pandora_actions/test/admin/audit/admin_audit_page_test.dart::resultColumnAndActionIconKeepTextSemantics
- Assertion scope: 成功/失败结果列可见；动作有图标/语义色但文字名称仍存在，颜色不是唯一语义。
- Coverage note: 待新增；动作图标/结果列是呈现层，不新增权限或查询参数。

#### Scenario: 展开安全详情
- Test/check:
  - [ ] pandora_actions/test/admin/audit/admin_audit_detail_test.dart::expandedDetailShowsStructuredFieldsWithoutDiffOrRaw
- Assertion scope: 展开显示操作者快照、动作、目标/关联、业务时间与 UTC 毫秒、结果、白名单详情（修改字段/新值/内容摘要）；不出现 before/after、原始请求/响应或完整长正文。
- Coverage note: 待新增；旧 `listAndExpandSurfacesHaveNoSensitiveFields` 断言“无展开入口”，是旧合同，必须改写。

#### Scenario: 复制脱敏记录
- Test/check:
  - [ ] pandora_actions/test/admin/audit/admin_audit_detail_test.dart::copyProducesRedactedStructuredText
- Assertion scope: 复制得到脱敏后的结构化文本，含字段名与安全值；不含原始 JSON/请求/响应、密码/token/证件/电话或完整长正文。
- Coverage note: 待新增；不得复制 raw body 或前后差异。

#### Scenario: 列表无敏感载荷
- Test/check:
  - [ ] pandora_actions/test/admin/audit/admin_audit_redaction_test.dart::listAndExpandSurfacesHaveNoSensitiveFields
- Assertion scope: 列表与展开详情无密码、token、证件、电话、原始请求/响应、前后差异、完整长正文或自由文本载荷；结构化详情只显示白名单字段与截断提示。
- Coverage note: 旧测试把“无展开”当安全断言，需改为“允许展开但展开后仍无敏感字段/原始载荷”。

#### Scenario: 详情截断提示
- Test/check:
  - [ ] pandora_actions/test/admin/audit/admin_audit_detail_test.dart::truncationMarkerIsVisible
- Assertion scope: 服务端 `detailsTruncated`/entry `truncated` 为真时页面显示明确截断提示，不把截断内容伪装成完整记录。
- Coverage note: 待新增。

### Requirement: 系统日志页面提供最近52周操作结果热力图

#### Scenario: 52周网格与标签
- Test/check:
  - [ ] pandora_actions/test/admin/audit/admin_audit_stats_test.dart::renders52WeeksWithMonthAndWeekdayLabels
- Assertion scope: 52 列×7 行、周一开始含本周；月份标签与周一/三/五标签存在；未来日期不渲染格子。

#### Scenario: 颜色分级与空/失败/混合
- Test/check:
  - [ ] pandora_actions/test/admin/audit/admin_audit_stats_test.dart::mapsSuccessFailureEmptyAndMixedCellStyles
- Assertion scope: 空日 #f0f0f0；成功绿四级、失败红四级；同日成功+失败为红/绿斜线；级别按当日计数/最大值分四档；失败/空日不显示绿色。

#### Scenario: tooltip 与读屏语义
- Test/check:
  - [ ] pandora_actions/test/admin/audit/admin_audit_stats_test.dart::tooltipAndSemanticsExposeCounts
- Assertion scope: tooltip/读屏包含业务日期、成功数、失败数、总数、状态；图例为无操作/成功/失败/好坏参半；不出现“服务器存活/运行状态”措辞。

#### Scenario: 宽屏布局与窄 Web 滚动
- Test/check:
  - [ ] pandora_actions/test/admin/audit/admin_audit_stats_test.dart::wideLayoutKeepsWallAndSummarySideBySide
  - [ ] pandora_actions/test/admin/audit/admin_audit_stats_test.dart::narrowWebScrollsWallWithoutShrinkingCells
- Assertion scope: 宽屏墙与汇总并排；窄 Web 墙横向滚动，格子尺寸不压缩/不换行，图例仍可读。

#### Scenario: 汇总与列表总数分开
- Test/check:
  - [ ] pandora_actions/test/admin/audit/admin_audit_stats_test.dart::wallTotalsAre52WeekAndSeparateFromListTotal
- Assertion scope: 墙汇总标注最近52周总操作/成功/失败；列表总数标注当前筛选范围；墙不随列表筛选/分页改变。

#### Scenario: 日格不联动列表
- Test/check:
  - [ ] pandora_actions/test/admin/audit/admin_audit_stats_test.dart::dayCellDoesNotChangeListFilters
- Assertion scope: 点击日格不改变列表筛选/页码、不导航；日格仅展示与 tooltip/读屏。

### Requirement: 热力图加载、失败与权限状态

#### Scenario: 加载中不显示绿墙
- Test/check:
  - [ ] pandora_actions/test/admin/audit/admin_audit_stats_test.dart::loadingUsesNeutralSkeletonNotGreenWall
- Assertion scope: 统计加载显示中性骨架/占位，不显示绿/红日格或旧墙。

#### Scenario: 全零空统计
- Test/check:
  - [ ] pandora_actions/test/admin/audit/admin_audit_stats_test.dart::zeroWindowShowsGrayWallAndZeroTotals
- Assertion scope: 52 周全零显示全灰墙与 0 汇总，不显示错误/无权限，不伪造绿色格。

#### Scenario: 统计失败可重试不静默绿墙
- Test/check:
  - [ ] pandora_actions/test/admin/audit/admin_audit_stats_test.dart::statsFailureShowsRetryAndNoWall
- Assertion scope: 统计超时/500 显示可重试错误，不显示绿墙/旧墙；列表已加载结果不被清空或伪造。

#### Scenario: 统计403无权限
- Test/check:
  - [ ] pandora_actions/test/admin/audit/admin_audit_stats_test.dart::statsForbiddenDeniesPageAndClearsWall
- Assertion scope: stats 403 进入无权限态并清空旧墙/旧总数；不显示空墙或绿墙。

#### Scenario: 统计与列表独立状态
- Test/check:
  - [ ] pandora_actions/test/admin/audit/admin_audit_stats_test.dart::statsFailureKeepsListStateAndViceVersa
- Assertion scope: 列表成功/统计失败、统计成功/列表失败分别如实呈现；统计失败不改列表，列表失败不伪造统计；APP 不新增审计入口。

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

> 本段按已批准 SVG 图稿改写：身份头（姓名+可选职位）+ 单张横向电话/邮箱/完成率卡（390×844/1.0 基线 358×112；360×800/1.3 最小高 112 可自然增高不裁字）+ 358×396 日历卡 + 下方 selectedDay 所属月日志列表。月 3 lane/约 11px/88px、默认内滚至 selectedDay 且 390×844/1.0 至少 3 个完整周；周 7 日轴+全天+09:00–13:00 真实时轴；日摘要+至少 3 个紧凑任务行；禁止 FittedBox/强制 textScale1/缩字/减 lane。视觉对照 fixture 固定林知远、员工、13800002026、zhiyuan.lin@pandora.example、21/24=88%、彩色 tag、任务时间，390×844/1.0 与 360×800/1.3 各截图；mapping 只写断言，不写运行结果。旧 `不进入周日视图` 与新需求直接矛盾，已由日周月场景替代。

### Requirement: 目标员工视图的入口与人员契约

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

### Requirement: 目标资料、横向联系卡与数据授权

#### Scenario: 有权查看下属
- Test/check:
  - [ ] pandora_actions/test/field/person_calendar/person_calendar_page_test.dart::authorizedTargetShowsCallbackSummaryMarkersAndTasks
  - [ ] pandora_actions/test/field/person_calendar/person_calendar_overview_test.dart::authorizedTargetShowsOverviewNamePhoneEmailAndCompletion
  - [ ] pandora_actions/test/field/person_calendar/person_calendar_overview_test.dart::identityUsesLookupPositionWithoutFullPersonOrAccount
  - [ ] pandora_actions/test/field/person_calendar/big_brother_person_detail_screenshot_test.dart::person detail month week day 390 png
  - [ ] pandora_actions/test/api_field/journal_api_test.dart::targetMonthUsesCreatorIdAndPropagates403
  - [ ] pandora_actions/test/api_field/calendar_api_test.dart::targetTasksUseAssociatedUserIdAndPropagates403
- Assertion scope: 概览返回并显示姓名/电话/邮箱与锚点月完成率；身份职位只来自 LookupPerson.position；资料卡为单张横向卡、无姓名重复；当前日/周/月视图 marker/任务按目标数据呈现；数据层实际发送 target creatorId/associatedUserId/窗口/month，失败原样传递；不请求完整 person、不显示账号/身份证号/生日/MBTI。
- Coverage note: 旧 `authorizedTargetShowsCallbackSummaryMarkersAndTasks` 只断言回调摘要/月历，需改写为单卡/概览与当前视图；旧“不请求完整人员详情”对新目标页仍成立，但需补“职位可用摘要”。

#### Scenario: 只有人员目录可见
- Test/check:
  - [ ] pandora_actions/test/field/person_calendar/person_calendar_permission_test.dart::directoryVisibilityAloneYieldsFullPageDenied
  - [ ] pandora_actions/test/field/person_calendar/person_calendar_permission_test.dart::profileVisibilityAloneDoesNotAuthorizeOverviewOrTargetData
- Assertion scope: 资料/人员目录可见但目标日志/任务/完成率无权时整页无权限，不显示 marker、任务、资料卡、条数或部分数据。

#### Scenario: 日志成功而任务被拒
- Test/check:
  - [ ] pandora_actions/test/field/person_calendar/person_calendar_permission_test.dart::log200Task403DiscardsLogMarkers
  - [ ] pandora_actions/test/field/person_calendar/person_calendar_permission_test.dart::overview200Task403DiscardsOverviewProfile
  - [ ] pandora_actions/test/field/person_calendar/person_calendar_permission_test.dart::task403ClearsLookupIdentityAndOverview
- Assertion scope: 日志 200、概览 200（含姓名/电话/邮箱夹具）、LookupPerson 含姓名/职位、任务 403 时整页无权限；日志标记、当前视图任务、概览资料与 LookupPerson 身份/职位全部丢弃，不残留部分已授权摘要。
- Coverage note: 旧测试只丢弃 markers，需补“概览资料也丢弃”的显式夹具。

#### Scenario: 任务成功而日志被拒
- Test/check:
  - [ ] pandora_actions/test/field/person_calendar/person_calendar_permission_test.dart::task200Log403DiscardsTasksAndPlusN
- Assertion scope: 任务 200、日志 403 时整页无权限，任务、日志 marker、`+n` 与概览资料全部丢弃。

#### Scenario: 深链没有姓名摘要
- Test/check:
  - [ ] pandora_actions/test/field/person_calendar/person_calendar_overview_test.dart::deeplinkLoadsOverviewNamePhoneEmailWithoutIdCardBirthday
- Assertion scope: 无 LookupPerson 时仍通过目标概览读取姓名/电话/邮箱；姓名放身份头，姓名缺失时身份头姓名位 `—`；电话/邮箱放单张横向卡，缺失时卡对应项 `—`，卡内无姓名项；无职位摘要不显示职位；不请求完整人员详情，不读取账号/身份证号/生日/MBTI，日/周/月数据与完成率仍按 id 与目标授权读取。
- Coverage note: 旧 `deeplinkNeutralHeaderWithoutUserDetailRequest` 断言“不请求人员详情”，与最新允许姓名/电话/邮箱/职位摘要冲突，必须改写；仍保留“不请求完整 person/不显示账号”。

#### Scenario: 资料字段缺失
- Test/check:
  - [ ] pandora_actions/test/field/person_calendar/person_calendar_overview_test.dart::nullProfileFieldsShowDashWithoutWideningAuth
- Assertion scope: 概览返回空姓名时身份头姓名位显示 `—`；空电话/邮箱时资料卡对应项显示 `—`，卡内仍无姓名项；不伪造；目标授权不放宽，其他允许字段与完成率照常。

#### Scenario: 横向联系与完成率卡
- Test/check:
  - [ ] pandora_actions/test/field/person_calendar/person_calendar_layout_test.dart::horizontalContactCompletionCardMatchesApprovedGeometryAt390And360Text130
  - [ ] pandora_actions/test/field/person_calendar/big_brother_person_detail_screenshot_test.dart::person detail month week day 390 png
- Assertion scope: 单张横向卡 390×844/1.0 内容宽 358、高 112；360×800/1.3 内容宽约 328、最小高 112 可自然增高不裁字；左列电话/邮箱（缺值 `—`、长邮箱可折行/省略且有可读全文语义），右列 `2026年10月 · 完成率` 标签、88%、21/24、80×4 进度线；无重复姓名/四格拼卡；无账号/身份证号/生日/MBTI；资料缺失真实，不造 0%；1.3 下邮箱完整语义可达。
- Coverage note: `horizontalContactCompletionCardMatchesApprovedGeometryAt390And360Text130` 为 planned，测试/断言尚未创建；`overviewGridShowsFourLabeledValues` 是旧四格定位，不能作为本 Scenario 的现有覆盖，后续实现时删除/改写。新截图测试仍须改 fixture（见 N1），当前 mapping 不是已执行/已通过。

#### Scenario: 会话切换
- Test/check:
  - [ ] pandora_actions/test/field/person_calendar/person_calendar_flow_test.dart::sessionChangeClosesAndClearsTargetData
- Assertion scope: 退出/失效/换账号关闭页面，概览资料、日志月缓存、markers、任务、完成率、视图状态与错误清空，新账号不复用缓存。

### Requirement: 目标月完成率与 AI 分析同源

#### Scenario: 完成率按所选月
- Test/check:
  - [ ] pandora_actions/test/field/person_calendar/person_calendar_completion_test.dart::completionRateUsesAnchorMonthOverviewCounts
- Assertion scope: 目标页用概览的 completed/executable 按共享整数规则显示，资料卡月份与日历锚点月一致；不混入其他月份，不使用 ratePercent。

#### Scenario: 缺值如实
- Test/check:
  - [ ] pandora_actions/test/field/person_calendar/person_calendar_completion_test.dart::zeroDenominatorShowsNoStatableTasksNotZeroPercent
- Assertion scope: 概览 applicable=false、completed=0、executable=0；页面显示“暂无可统计任务”，不显示 0%，不使用 ratePercent。

#### Scenario: 切换月份
- Test/check:
  - [ ] pandora_actions/test/field/person_calendar/person_calendar_page_test.dart::staleMonthResponseCannotOverwriteCurrentMonth
  - [ ] pandora_actions/test/field/person_calendar/person_calendar_completion_test.dart::monthSwitchRequestsOverviewCountsAndDropsStale
- Assertion scope: 切月请求新概览计数；旧月份响应后到不覆盖当前月份完成率、marker 或任务。

#### Scenario: 不用公司全局或本地分页
- Test/check:
  - [ ] pandora_actions/test/field/person_calendar/person_calendar_completion_test.dart::doesNotCallCompanyCompletionRateOrComputeFromPaginatedTasks
  - [ ] pandora_actions/test/api_field/person_calendar_overview_api_test.dart::overviewUsesTargetMonthCountsNotCompanyRateOrRatePercent
- Assertion scope: 页面只调用目标概览/计数；不调用公司全局 `completion-rate`，不遍历分页任务计算，不使用服务端 ratePercent。

#### Scenario: 三分之一与三分之二显示一致
- Test/check:
  - [ ] pandora_actions/test/field/person_calendar/person_calendar_completion_test.dart::aiAndTargetShow33And67ForSameFixture
  - [ ] pandora_actions/test/field/ai/ai_objective_stats_test.dart::oneThirdRoundsTo33AndTwoThirdsTo67
  - [ ] pandora_actions/test/field/ai/completion_percent_test.dart::sharedIntegerRuleRoundsToNearestInt
- Assertion scope: 同一夹具下 completed/executable 为 1/3 与 2/3，AI 与目标资料卡都显示 33% 与 67%，不显示 33.3%/66.7%；两页调用同一 completionPercent 整数函数。

#### Scenario: 与 AI 分析同源
- Test/check:
  - [ ] pandora_actions/test/field/ai/ai_objective_stats_test.dart::分子只计已关闭，分母为进行中 + 已关闭，待审核与已驳回不计入
  - [ ] pandora_actions/test/field/person_calendar/person_calendar_completion_test.dart::targetCountsMatchAiFormula
- Assertion scope: 同一任务夹具下，目标概览计数与 AI 本人任务统计使用相同截止月份、closed 分子、ongoing+closed 分母，pending/rejected 排除；测试比较计数与显示值。

#### Scenario: 完成率月份归属
- Test/check:
  - [ ] pandora_actions/test/field/person_calendar/person_calendar_completion_test.dart::statsMonthFollowsCalendarAnchor
- Assertion scope: 月视图 2026-10、周视图周一起始 2026-09-28、日视图 2026-10-01 时，资料卡分别显示 2026-10、2026-09、2026-10 的完成率与月份标签；跨月周按周一月份，不混入另一月计数。

### Requirement: 共享日志 marker 与日周月任务布局

#### Scenario: 有日志的日期
- Test/check:
  - [ ] pandora_actions/test/field/person_calendar/person_calendar_marker_test.dart::savedLogDayUsesSharedMintFillAndOpensExistingFullText
- Assertion scope: 日号用共享浅绿 marker；数字是独立按钮，点击打开该日志既有全文；非本人/历史按原规则只读；月/周/日视图分别覆盖。

#### Scenario: 本人目标的今天日志
- Test/check:
  - [ ] pandora_actions/test/field/person_calendar/person_calendar_flow_test.dart::selfTodayJournalKeepsOriginalEditInFullTextOverviewHasNoEdit
- Assertion scope: self 目标点今天日志进入既有全文，本人今天仍按原规则有编辑入口；目标概览本身无编辑动作；历史/非本人仍只读。

#### Scenario: 今天无日志
- Test/check:
  - [ ] pandora_actions/test/field/person_calendar/person_calendar_marker_test.dart::todayWithoutLogHasBorderNoJournalAction
- Assertion scope: 不填充、显示今天边框；不出现日志动作，页面保持当前视图。

#### Scenario: 今天有日志
- Test/check:
  - [ ] pandora_actions/test/field/person_calendar/person_calendar_marker_test.dart::todayWithLogHasFillBorderAndTwoRealActions
- Assertion scope: 同时显示填充与边框；日志数字动作与视图导航各自有准确语义。

#### Scenario: 选中不叠加内环
- Test/check:
  - [ ] pandora_actions/test/field/person_calendar/person_calendar_marker_test.dart::selectedMarkerHasNoInnerRingOrClipping
  - [ ] pandora_actions/test/field/person_calendar/person_calendar_marker_test.dart::targetUsesSharedJournalDayMarkerWidget
  - [ ] pandora_actions/test/field/journal/journal_day_marker_test.dart::markerOnlyDrawsFillAndTodayBorder
- Assertion scope: 目标页用 `find.byType(JournalDayMarker)` 证明共用同一 widget；选中且同时有日志/今天时日号只显示浅绿填充/今天描边，无内环/缩放/第二圈；数字完整不截断，选中由日期格/日期轴/读屏语义表达。
- Coverage note: 旧 marker 当前确有 `innerInset`/focus 内环，必须删除；目标与日志首页测试都要断言 `JournalDayMarker` 类型。

#### Scenario: 无日志回调
- Test/check:
  - [ ] pandora_actions/test/field/person_calendar/person_calendar_marker_test.dart::missingJournalCallbackLeavesNoFakeButtonOrSemantics
- Assertion scope: 无真实全文回调时不渲染可点击日志数字，不保留“查看日志”读屏承诺；任务/视图真实路径保留。

#### Scenario: 草稿不冒充日志
- Test/check:
  - [ ] pandora_actions/test/field/person_calendar/person_calendar_marker_test.dart::draftOrFailureDoesNotFillDay
- Assertion scope: 仅有草稿或日志读取失败不显示已写 marker，也不把失败当未写成功。

#### Scenario: 月历任务条
- Test/check:
  - [ ] pandora_actions/test/field/person_calendar/person_calendar_task_parity_test.dart::crossDayBandsAndPlusNMatchOwnView
  - [ ] pandora_actions/test/field/person_calendar/person_calendar_navigation_test.dart::monthTaskBarOpensExistingDetail
  - [ ] pandora_actions/test/field/person_calendar/person_calendar_layout_test.dart::compactMonthCardKeeps3Lanes11TaskSize88RowAndThreeFullWeeks
  - [ ] pandora_actions/test/field/person_calendar/person_calendar_layout_test.dart::sixWeekMonthUsesSameBoundedCardAndScroll
  - [ ] pandora_actions/test/field/person_calendar/big_brother_person_detail_screenshot_test.dart::person detail month week day 390 png
  - [ ] pandora_actions/test/field/person_calendar/big_brother_person_detail_screenshot_test.dart::person detail six week month png
- Assertion scope: 390×844/1.0 月卡宽 358、高 396，360×800/1.3 月卡用可用宽（约 328）×396；3 lane、任务字约 11px、周行约 88px；默认内滚至 selectedDay 附近且至少 3 个完整周日期+任务可见；6 周月（2026-08）只改滚动、不缩字/不减 lane；保留任务颜色/跨天/三行/`+n`，任务条进既有详情。
- Coverage note: `compactMonthCardKeeps3Lanes11TaskSize88RowAndThreeFullWeeks` 为 planned，尚未创建；`sixWeekMonthUsesSameBoundedCardAndScroll` 现有定位需扩展 3 lane/11px/88px/不缩字断言，当前 mapping 不代表已覆盖；截图测试仍须改 fixture（见 N1），不写运行结果。

#### Scenario: 周任务泳道与日志日轴
- Test/check:
  - [ ] pandora_actions/test/field/person_calendar/person_calendar_week_test.dart::weekReusesOwnSwimlanesAndJournalDayAxis
  - [ ] pandora_actions/test/field/person_calendar/person_calendar_week_test.dart::weekDayNumberOpensJournalFullText
  - [ ] pandora_actions/test/field/person_calendar/person_calendar_week_test.dart::weekOverlapUsesExistingAlgorithmPlusN
  - [ ] pandora_actions/test/field/person_calendar/big_brother_person_detail_screenshot_test.dart::person detail month week day 390 png
  - [ ] pandora_actions/test/field/person_calendar/big_brother_person_detail_screenshot_test.dart::person detail month 360 text130 png
- Assertion scope: 周卡 390×844/1.0 宽 358、高 396，360×800/1.3 用可用宽（约 328）×396；7 日日期轴+全天跨天条+真实时轴（图稿约 09:00–13:00）+3 lane；重叠沿既有算法用 `+N` 聚合，不引入新算法/不横向挤压；复用任务数据/权限/导航，不铺满整页/长周小时画布；日期轴共享 marker/今天边框；有日志日号优先全文、空日号进日；单张资料卡在区外。
- Coverage note: `weekOverlapUsesExistingAlgorithmPlusN` 为 planned，尚未创建；现有周测试只覆盖泳道/日志日号，未覆盖重叠聚合；截图测试仍须改 fixture（见 N1）。

#### Scenario: 日视图今日日志区
- Test/check:
  - [ ] pandora_actions/test/field/person_calendar/person_calendar_day_log_test.dart::dayViewShowsSavedLogSummaryOrNotRecorded
- Assertion scope: 日视图顶部（默认今天）有已保存日志显示摘要/全文入口；没有已保存日志显示真实“未记录”，草稿/失败不冒充已记录，不渲染伪入口。

#### Scenario: 日视图任务列表
- Test/check:
  - [ ] pandora_actions/test/field/person_calendar/person_calendar_day_log_test.dart::dayViewReusesOriginalDayTaskList
  - [ ] pandora_actions/test/field/person_calendar/big_brother_person_detail_screenshot_test.dart::person detail month week day 390 png
  - [ ] pandora_actions/test/field/person_calendar/big_brother_person_detail_screenshot_test.dart::person detail month 360 text130 png
- Assertion scope: 日卡 358×396，顶部日志摘要约 96 高（已记录/查看全文或真实未记录），下方紧凑任务行；常规 fixture 至少 3 项可读，更大字号卡内滚动；复用任务数据/权限/导航/点击/分页；单张资料卡在区外。

#### Scenario: 目标员工的任务集合
- Test/check:
  - [ ] pandora_actions/test/field/person_calendar/person_calendar_task_parity_test.dart::targetOnlyActiveClosedAssignedAcrossLevels
- Assertion scope: 待审核/已驳回/仅创建未关联不进入日/周/月视图；有效关联 IN_PROGRESS/CLOSED 进入。
- Coverage note: 旧测试名含 `AcrossLevels`，现在正好覆盖日/周/月；保留名称，断言扩展到三视图。

#### Scenario: 业务时区边界
- Test/check:
  - [ ] pandora_actions/test/field/person_calendar/person_calendar_task_parity_test.dart::businessWallClockDrivesDayWeekMonthAndToday
- Assertion scope: UTC 时刻按配置时区换算，日/周/月范围、日归属、跨天切分和今天描边不随设备本地时区改变。
- Coverage note: 旧 `businessWallClockDrivesMonthAndToday` 仅月/今天，需扩展为日/周/月/今天。

#### Scenario: 任务详情权限不扩大
- Test/check:
  - [ ] pandora_actions/test/field/person_calendar/person_calendar_navigation_test.dart::taskDetailUsesOriginalPermissionsOnly
- Assertion scope: 从月任务条/周泳道/日任务列表/`+n` 打开详情走原任务权限，允许/拒绝一致，未新增全局职位禁令。

#### Scenario: +n 简单任务列表
- Test/check:
  - [ ] pandora_actions/test/field/person_calendar/person_calendar_navigation_test.dart::plusNOpensSimpleTaskListNotDayOrWeekView
- Assertion scope: 月/周视图 `+n` 打开该日简单任务列表，不显示日历日/周网格或新导航；列表项进入既有任务详情；日视图用紧凑日任务行。

#### Scenario: 本月日志列表
- Test/check:
  - [ ] pandora_actions/test/field/person_calendar/person_calendar_month_journal_test.dart::selectedDayMonthListAndMondayStatsKeepSeparateLabels
  - [ ] pandora_actions/test/field/person_calendar/person_calendar_month_journal_test.dart::monthJournalListOpensReadOnlyFullTextAndUsesCachedSummaries
  - [ ] pandora_actions/test/field/person_calendar/person_calendar_month_journal_test.dart::monthJournalListCountsUniqueSavedBusinessDatesAndDoesNotRequestNewApi
  - [ ] pandora_actions/test/field/person_calendar/person_calendar_page_test.dart::logOrTaskFailureOrTargetValidationFailureShowsWholePageRetry
- Assertion scope: selectedDay 2026-10-01、周周一 2026-09-28 时，资料卡标签 `2026年9月 · 完成率` 与列表标题 `2026年10月 · 日志` 同时存在且不混月；列表按 selectedDay 所属月从已装两月缓存取摘要；`N 天` 为已保存日志业务日期去重数（非自然日数）；有/空列表真实，点击进既有只读全文；不新增 API/请求、不编辑/补写；三源初始失败复用整页清空测试。
- Coverage note: `person_calendar_month_journal_test.dart` 及其三个列表测试为 planned，尚未创建；现有三源失败测试只覆盖初始整页清空，不覆盖列表；当前 mapping 不是已执行/已通过，未来实现时补测试。

### Requirement: 本人视图不变而目标交互与状态如实呈现

#### Scenario: 本人视图保持原样
- Test/check:
  - [ ] pandora_actions/test/field/calendar/field_calendar_page_test.dart::selfMonthViewKeepsButterTodayAndNoJournalDecorator
  - [ ] pandora_actions/test/field/calendar/field_calendar_page_test.dart::selfWeekViewRemainsReachable
  - [ ] pandora_actions/test/field/calendar/field_calendar_page_test.dart::selfDayViewRemainsReachable
  - [ ] pandora_actions/test/field/person_calendar/person_calendar_page_test.dart::selfPersonDetailShowsOverviewAndMarkers
- Assertion scope: 既有 `/calendar` 正常本人任务页的月视图仍 butter、无日志 marker/目标资料卡，周/日仍可进入且保持原大字号 metrics；`/people/:selfId/calendar` 自己的人员详情仍按目标详情显示身份/横向资料卡/358×396 日历/本月日志列表，不因 personId 是本人而隐藏。
- Coverage note: 旧 `selfViewKeepsButterTodayAndNoJournalDecorator` 单测未证明三层，需拆分/扩展后再复用；新增 self 人员详情断言区分两条路径。

#### Scenario: 目标视图的浏览上下文
- Test/check:
  - [ ] pandora_actions/test/field/person_calendar/person_calendar_page_test.dart::targetContextPersistsAcrossMonthWeekDayAndBack
- Assertion scope: 日/周/月切换与翻月/翻周/翻日时目标人不变；切换模式不改 selectedDay，翻月同日夹月底、翻周±7、翻日±1；任务/日志按 selectedDay 对应窗口读取，资料卡按锚点月显示；从任务详情返回保留当前视图/selectedDay。

#### Scenario: 日周月切换
- Test/check:
  - [ ] pandora_actions/test/field/person_calendar/person_calendar_view_switch_test.dart::switchesDayWeekMonthAndKeepsTargetAnchorAndGrid
  - [ ] pandora_actions/test/field/person_calendar/person_calendar_selected_day_test.dart::selectedDayAnchorDefaultsToBusinessTodayAndClampsMonth
  - [ ] pandora_actions/test/field/person_calendar/person_calendar_selected_day_test.dart::switchesModeWithoutChangingSelectedDayAndWeekStatsUseMondayMonth
  - [ ] pandora_actions/test/field/person_calendar/person_calendar_layout_test.dart::personDetailFirstWith358x396BoundedCalendarAndInternalScroll
  - [ ] pandora_actions/test/field/person_calendar/person_calendar_layout_test.dart::responsiveLayoutAt360x800Text130And390x844KeepsReadable
  - [ ] pandora_actions/test/field/person_calendar/person_calendar_layout_test.dart::modeSwitchKeepsInfoAndJournalListOutsideCardStable
  - [ ] pandora_actions/test/field/person_calendar/big_brother_person_detail_screenshot_test.dart::person detail month week day 390 png
  - [ ] pandora_actions/test/field/person_calendar/big_brother_person_detail_screenshot_test.dart::person detail month 360 text130 png
  - [ ] pandora_actions/test/field/person_calendar/big_brother_person_detail_screenshot_test.dart::person detail six week month png
- Assertion scope: selectedDay 2026-09-30 时月=2026-09、周=2026-09-28–10-04（资料卡统计 2026-09）、日=2026-09-30（统计 2026-09）；切换模式不改 selectedDay；月日期格点击只更新 selectedDay、不自动切视图；翻月同日夹月底、翻周±7、翻日±1；周日期轴空日号点 10-01 后 selectedDay/日统计月为 2026-10，有日志日号优先全文；单张资料卡 390×844/1.0 基线宽 358/高 112、360×800/1.3 可用宽约 328/最小高 112 可自然增高不裁字，在日历区外，日历卡 390 下 358×396/360 下可用宽×396；同一 fixture 切换日/周/月前后卡外资料卡/日志列表屏幕位置不变；390×844/1.0 至少 3 个完整周、月 3 lane/任务字约 11px/周行约 88px；周 7 日轴+全天+09:00–13:00 时轴，重叠沿既有算法 `+N`；日常规 fixture 至少 3 项；360×800/1.3 与 390×844/1.0 日期/小时行沿共享 metrics 可读、无 overflow、不缩字/不减 lane/不 FittedBox/不强制 textScale1，内部可滚动且外层可达资料卡/日志列表；fixture 固定林知远/13800002026/zhiyuan.lin@pandora.example/21-24=88%。
- Coverage note: `modeSwitchKeepsInfoAndJournalListOutsideCardStable` 为 planned，尚未创建；`不进入周日视图` 及其 `dateCellDoesNotOpenWeekOrDay`、`targetMonthHasNoWeekOrDayControls` 作废；`monthDateTaskAndPlusNStillOpenWeek`、`weekDateOpensDayAndTaskOpensExistingDetail` 可改写；旧四格/重复姓名断言必须替换为单卡/无重复姓名；截图测试仍须改 fixture（见 N1）。

#### Scenario: 查询窗口按视图
- Test/check:
  - [ ] pandora_actions/test/field/person_calendar/person_calendar_query_window_test.dart::dayWeekMonthUseCorrectTaskAndLogRanges
- Assertion scope: 月按 selectedDay 所在月、周按包含 selectedDay 的周窗口、日按 selectedDay 读取任务/日志；不把另一窗口任务或 marker 混入当前视图，实际发送对应窗口/month。

#### Scenario: 日志跨月装载
- Test/check:
  - [ ] pandora_actions/test/field/person_calendar/person_calendar_log_month_cache_test.dart::weekSpanningMonthsLoadsBothAndCaches
- Assertion scope: 包含 selectedDay 的跨月周装载覆盖的两个月 marker 并缓存；日/月按 selectedDay 所属月装载，不逐日请求，不遗漏跨月日期，已缓存月份不重复请求；下方日志列表从已装两月选 selectedDay 所属月并显示列表月份标签（与周完成率周一统计月可不同）。

#### Scenario: 空月份
- Test/check:
  - [ ] pandora_actions/test/field/person_calendar/person_calendar_page_test.dart::emptyMonthKeepsFullGridWithoutFakeData
- Assertion scope: 月视图完整，无假 marker/任务；资料卡仍可用，完成率“暂无可统计任务”。

#### Scenario: 空日与空周
- Test/check:
  - [ ] pandora_actions/test/field/person_calendar/person_calendar_page_test.dart::emptyDayAndWeekKeepTrueEmptyState
- Assertion scope: 空日/空周如实空态，不伪造 marker、任务条或日志摘要；资料卡按锚点月显示。

#### Scenario: 读取失败
- Test/check:
  - [ ] pandora_actions/test/field/person_calendar/person_calendar_page_test.dart::logOrTaskFailureOrTargetValidationFailureShowsWholePageRetry
  - [ ] pandora_actions/test/field/person_calendar/person_calendar_overview_test.dart::overviewFailureShowsWholePageRetryNotDashOnly
- Assertion scope: 首次进入或切换目标/窗口时，日志/任务/概览任一源 401/403、非授权失败或目标校验失败都整页无权限/失败并清空全部旧视图与资料；当前窗口三源全部成功前不渲染部分日/周视图，不把一源失败显示成另一源空态。

#### Scenario: 同窗口分页与刷新失败
- Test/check:
  - [ ] pandora_actions/test/field/person_calendar/person_calendar_pagination_error_test.dart::sameWindowTaskPage500KeepsAuthorizedTasksAndRetry
  - [ ] pandora_actions/test/field/person_calendar/person_calendar_refresh_error_test.dart::sameWindowRefresh500KeepsVerifiedDataNotFakeEmptyOrSuccess
  - [ ] pandora_actions/test/field/person_calendar/person_calendar_pagination_error_test.dart::sameWindowPage403ClearsAllData
- Assertion scope: 同窗口任务下一页 500 按既有 CalendarController 保留已加载已授权任务并显示重试，不清空日志/概览或其他已授权数据；同窗口刷新 500 可保留已验数据但不得冒充空/成功；同窗口分页 401/403 仍整页清空。

#### Scenario: 快速切换月份
- Test/check:
  - [ ] pandora_actions/test/field/person_calendar/person_calendar_page_test.dart::staleMonthResponseCannotOverwriteCurrentMonth
- Assertion scope: 旧月份请求后到不覆盖当前月份的 marker/任务/完成率/选中状态。

#### Scenario: 快速切换日与周
- Test/check:
  - [ ] pandora_actions/test/field/person_calendar/person_calendar_page_test.dart::staleDayWeekResponsesCannotOverwriteCurrentView
- Assertion scope: 连续切换日/周或跨月周且旧请求后到，不覆盖当前视图 marker/任务/日志摘要/完成率；锚点与统计月份保持当前选择。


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
