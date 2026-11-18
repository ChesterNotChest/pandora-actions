# Test Plan

skip_specs=true，无新增/修改业务场景，不编造 delta spec 映射。本计划只写 Requirement/Scenario/Test/check/Assertion scope；勾选仅表示定位与断言映射已确认，不代表执行或通过，运行记录不写入本文件。Scenario 名称逐字取自对应主规格；未勾选表示定位或断言尚未确认。 This mapping is limited to the 227-method core scope; omitted main-spec scenarios are not claimed as covered.

## backend--user

### Requirement: 会话凭据退出后在服务端撤销且员工端长期保持

#### Scenario: 撤销后复用被拒

  - Test/check:
    - [x] `pandora_server/src/com/pandora/server/tests/SessionBoundaryContractTest.java::revokeNormal`
    - [x] `pandora_server/src/com/pandora/server/tests/SessionBoundaryContractTest.java::revokeAllNormal`
    - [x] `pandora_server/src/com/pandora/server/tests/SessionBoundaryContractTest.java::revokeAllUnrelatedUser`
  - Assertion scope: 撤销后访问凭据解析为空；全撤销只影响目标用户；不误撤他人。

#### Scenario: 重复退出不恢复

  - Test/check:
    - [x] `SessionBoundaryContractTest.java::revokeRepeated`
  - Assertion scope: 重复撤销返回 false，会话仍为撤销态，不复活。

#### Scenario: 过期访问凭据被拒

  - Test/check:
    - [x] `SessionBoundaryContractTest.java::resolveExactlyAtExpiry`
    - [x] `SessionBoundaryContractTest.java::resolveMalformedHeader`
  - Assertion scope: 恰好到期/畸形 Bearer 均拒绝，不修改存储态。

### Requirement: 员工端长期刷新凭据保持登录且不削弱撤销

#### Scenario: 撤销后刷新被拒

  - Test/check:
    - [x] `SessionBoundaryContractTest.java::refreshRevokedFamily`
    - [x] `RefreshTransactionMysqlTest.java::disabledRefreshRevokesFamilyPersistently`
  - Assertion scope: 同族撤销后刷新空；停用账号刷新 401 且撤销在事务提交后持久化（D-001 修复）。

#### Scenario: 刷新不复活旧访问凭据

  - Test/check:
    - [x] `SessionBoundaryContractTest.java::refreshAfterAccessExpiry`
    - [x] `RefreshTransactionMysqlTest.java::expiredAccessStillRefreshesAtBoundary`
  - Assertion scope: 新访问行产生，旧访问仍拒绝，旧行不续期。

### Requirement: 新口令准入采用最小规则

#### Scenario: 长度下限与上限

  - Test/check:
    - [x] `UserServiceTest.java::changeOwnPasswordAcceptsMinimumLengthBoundary`
    - [x] `UserServiceTest.java::changeOwnPasswordAcceptsMaximumUtf8ByteBoundary`
  - Assertion scope: 8 个 UTF-16 单元与 72 个 UTF-8 字节接受，换新散列并撤销会话。

#### Scenario: 上限按 UTF-8 字节而非字符

  - Test/check:
    - [x] `UserServiceTest.java::changeOwnPasswordRejectsAboveMaximumWithoutRevocation`
    - [x] `CoreInputPartitionTest.java::passwordMultibyteOverflowRejected`
  - Assertion scope: 超出 72 字节拒绝，旧口令与会话保持。

#### Scenario: 纯空白不是有效口令

  - Test/check:
    - [x] `CoreInputPartitionTest.java::passwordBlankRejected`
  - Assertion scope: 纯空白返回 VALIDATION_FAILED(newPassword)。

### Requirement: 登录名按原字符区分大小写

#### Scenario: 账号维度频控区分大小写

  - Test/check:
    - [x] `LoginAttemptGuardTest.java::accountBucketsAreCaseSensitive`
    - [x] `LoginAttemptGuardTest.java::successClearsOnlyExactCaseAccountBucket`
    - [x] `LoginAttemptGuardTest.java::nullSuccessDoesNotClearAnyAccountBucket`
    - [x] `LoginAttemptGuardTest.java::sourceLockAcrossAccountsAndSuccessDoesNotClearIt`
  - Assertion scope: 账号桶按原字符区分；空/空白成功不清任何桶；来源桶跨账号独立且成功不清除。

## backend--role-permission

### Requirement: 权限矩阵决定放行结果

#### Scenario: 员工修改他人创建的任务

  - Test/check:
    - [x] `TaskPermissionTest.java::crtAllowsCreatorOnly`
    - [x] `TaskPermissionTest.java::stpDeniesEvenOwn`
  - Assertion scope: crt 只认创建者；stp 连本人也拒绝；关联人/团队长不能绕过。

#### Scenario: 员工不能增改团队

  - Test/check:
    - [x] `TeamServiceTest.java::staffCannotCreateTeam`
    - [x] `TeamServiceTest.java::employeeCannotUpdateTeam`
  - Assertion scope: 员工创建/修改团队均返回 FORBIDDEN，团队仓储零写入。

### Requirement: 任务审核资格独立核验上级关系

#### Scenario: 队长审核员工任务

  - Test/check:
    - [x] `TaskPermissionTest.java::reviewIsIndependentOfEdit`
    - [x] `TaskPermissionTest.java::reviewRequiresStrictlyHigher`
    - [x] `OrganizationSubordinateSqliteTest.java::teamLeadExcludesOtherTeamEvenInSameDepartment`
    - [x] `OrganizationSubordinateSqliteTest.java::departmentIncludesDirectAndBothTeamMembersButNotOtherDepartment`
  - Assertion scope: 严格更高且组织范围内可审；一般编辑权限不授予审核。
  - Coverage note: Role comparison and organization scope are asserted in separate tests; the combined review flow is not directly asserted here.

#### Scenario: 关联上级但操作者同级

  - Test/check:
    - [x] `TaskPermissionTest.java::associationDoesNotGrantReview`
  - Assertion scope: 成为关联人不授予审核资格。

#### Scenario: 管理员审核创始人任务

  - Test/check:
    - [x] `TaskPermissionTest.java::adminCannotReviewFounder`
  - Assertion scope: 同级不互审，完全放行不由审核资格绕过。

### Requirement: 下级依职位层级判定

#### Scenario: 同级不算下级

  - Test/check:
    - [x] `TaskPermissionTest.java::reviewRequiresStrictlyHigher`
    - [x] `PermissionEvaluatorTest.java::hierarchyRequiresScopedFactsAndDoesNotIncludePeers`
  - Assertion scope: 管理员与创始人同级不互审；同级/更高不按下级放行。

### Requirement: 权限判定使用调用模块提供的资源事实

#### Scenario: 任务关联参与本人判定

  - Test/check:
    - [x] `TaskPermissionTest.java::hieIncludesAssociatedSelfAndSubordinates`
    - [x] `TaskPermissionTest.java::hieEditUsesTheSameAssociationFacts`
    - [x] `TaskPermissionTest.java::disabledAssociationDoesNotGrant`
  - Assertion scope: 有效关联事实参与 hie 判定；失效关联不放行。

### Requirement: 权限不足的拒绝不通过错误细节枚举无权对象

#### Scenario: 认证与授权可区分

  - Test/check:
    - [x] `PermissionBoundaryContractTest.java::currentActorMissing`
    - [x] `PermissionBoundaryContractTest.java::requireDenied`
    - [x] `PermissionBoundaryContractTest.java::canUnscopedDenied`
    - [x] `TaskServiceTest.java::forbiddenIsDistinctFromMissingAndLeaksNothing`
  - Assertion scope: 无效凭据 UNAUTHENTICATED(401)；已认证无权 FORBIDDEN(403) 且字段为空；无权与不存在可区分且文案不泄露任务内容。

## backend--goal

### Requirement: 目标记录原文创建者编辑时间和状态

#### Scenario: 创建者不存在

  - Test/check:
    - [x] `GoalServiceBoundaryTest.java::createRejectsMissingCreatorBeforeWritingAndAcceptsExistingCreator`
  - Assertion scope: 创建者事实缺失时拒绝创建；存在时可创建并记录创建者。

### Requirement: 目标编辑保留身份并记录时间

#### Scenario: 修改原文

  - Test/check:
    - [x] `GoalServiceUnitTest.java::editChangesContentAndTimeButPreservesIdentity`
  - Assertion scope: id/creator 不变，editedAt 更新，状态不变。

#### Scenario: 归档目标

  - Test/check:
    - [x] `GoalServiceUnitTest.java::archivePreservesGoalIdentityAndCompactsConfiguredSlots`
    - [x] `GoalServiceUnitTest.java::archiveRejectsStaleRevisionAndArchivedGoal`
  - Assertion scope: ARCHIVED、槽位压实、stale revision 拒绝。

### Requirement: 目标集合读取与目标数计数

#### Scenario: 集合分页稳定

  - Test/check:
    - [x] `GoalServiceUnitTest.java::pageUsesStateFilterAndMarksExactLastBoundary`
    - [x] `GoalServiceUnitTest.java::pageAcceptsBoundarySizesAndEmptyTotal`
  - Assertion scope: 分页与 count 使用同一状态过滤；末页判据明确。

#### Scenario: 归档仍计入目标数

  - Test/check:
    - [x] `GoalMysqlTest.java::permissionsIdentityStateAndLogicalDeletion`
  - Assertion scope: 归档仍计数；逻辑删除后 count 减 1。

#### Scenario: 逻辑删除与空集合

  - Test/check:
    - [x] `GoalServiceUnitTest.java::emptyGoalCollectionReturnsZeroAndAnEmptyLastPage`
  - Assertion scope: 空集合 count=0、page 空。

## backend--task

### Requirement: 任务状态

#### Scenario: 已关闭任务是生命周期终点

  - Test/check:
    - [x] `TaskClosedLifecycleTest.java::closedTaskRejectsAllLifecycleMutations`
  - Assertion scope: CLOSED 任务编辑/重新提交/审核/终止/替换关联人均 STATE_CONFLICT，失败后任务详情快照不变。
  - Coverage note: 用例未单独尝试标签变更；详情快照不变覆盖了已加载字段，但未构造标签写入分支。

#### Scenario: 已通过任务编辑后重新判定

  - Test/check:
    - [x] `TaskReviewTest.java::contentChangeOnApprovedTaskReopensReview`
  - Assertion scope: 关键内容变化后按当前职位回到 PENDING_REVIEW。

#### Scenario: 原样重放不触发重新判定

  - Test/check:
    - [x] `TaskReviewTest.java::unchangedContentDoesNotReopenReview`
  - Assertion scope: 内容未实际变化不重开审核。

#### Scenario: 驳回后修改并重新提交

  - Test/check:
    - [x] `TaskReviewTest.java::resubmitKeepsIdentityAndReevaluates`
  - Assertion scope: 保留同一任务标识，按提交时职位重新判定。

#### Scenario: 职位变化不追溯既有状态

  - Test/check:
    - [x] `TaskServiceTest.java::currentRoleAppliesOnlyToLaterSubmissions`
  - Assertion scope: 既有状态不因事后职位变化改写。

#### Scenario: 最高层实际编辑待审核任务

  - Test/check:
    - [x] `TaskReviewReopenerContractTest.java::exemptActorApprovesPendingTaskAndNotifies`
  - Assertion scope: 最高层实际编辑待审核任务直接通过并通知。

### Requirement: 公司成员均可创建任务

#### Scenario: 普通员工创建任务

  - Test/check:
    - [x] `TaskServiceTest.java::employeeCreationEntersPendingReview`
    - [x] `TaskPermissionTest.java::createQualificationIgnoresAssociations`
    - [x] `TaskServiceTest.java::creationQualificationCannotBeRaisedByAssignees`
  - Assertion scope: 员工进入 PENDING_REVIEW；创建资格只比较本人，不因已有或请求体关联人提升。

#### Scenario: 最高层创建任务

  - Test/check:
    - [x] `TaskServiceTest.java::topLevelCreatesInProgress`
  - Assertion scope: 管理员/创始人无更高职位，直接进行中/免审。

### Requirement: 审核范围按创建者当前职位判定

#### Scenario: 部门老总与团队长创建任务需要审核

  - Test/check:
    - [x] `TaskReviewPolicyLevelBoundaryTest.java::requiresReviewAtEachKnownLevel`
    - [x] `TaskServiceTest.java::departmentHeadCreationEntersPendingReview`
    - [x] `TaskServiceTest.java::teamLeadAndEmployeeCreationEntersPendingReview`
  - Assertion scope: 员工/团队长/部门老总（低于 ADMIN）政策判定需审核；实际创建进入 PENDING_REVIEW。

#### Scenario: 顶级职位创建任务免审

  - Test/check:
    - [x] `TaskServiceTest.java::topLevelCreatesInProgress`
  - Assertion scope: 管理员/创始人直接进行中。

#### Scenario: 无实际上级账号不影响判定

  - Test/check:
    - [x] `TaskServiceTest.java::topLevelWithoutActualSuperiorStaysInProgress`
    - [x] `TaskServiceTest.java::employeeWithoutActualSuperiorStillEntersPendingReview`
    - [x] `TaskServiceTest.java::departmentHeadWithoutActualSuperiorStillEntersPendingReview`
  - Assertion scope: 只按职位判定，不查询实际上级账号。

### Requirement: 创建者申请关闭进行中的任务

#### Scenario: 申请后审核通过

  - Test/check:
    - [x] `TaskReviewTest.java::creatorTerminatesInProgressTask`
    - [x] `TaskCloseReviewTest.java::approvalClosesOnlyAfterReviewAndPreservesRelations`
  - Assertion scope: IN_PROGRESS→TO_BE_CLOSED 且不写完成时间；审核通过后 CLOSED 并写完成时间。

#### Scenario: 申请后审核驳回

  - Test/check:
    - [x] `TaskCloseReviewTest.java::rejectionRestoresExecutionAndAllowsAnotherRequest`
  - Assertion scope: 驳回恢复 IN_PROGRESS，仍可再次申请。

#### Scenario: 禁止越权或重复申请

  - Test/check:
    - [x] `TaskReviewTest.java::onlyCreatorCanTerminate`
    - [x] `TaskCloseReviewTest.java::closureRequiresCreatorAndIndependentStrictSuperior`
    - [x] `TaskCloseReviewTest.java::pendingClosureRejectsMutationDeletionAndDuplicateRequest`
  - Assertion scope: 非创建者、重复申请、待关闭重复动作均拒绝，状态不变。

#### Scenario: 最高层创建者免审完成

  - Test/check:
    - [x] `TaskCloseReviewTest.java::highestRoleCompletesWithoutReview`
  - Assertion scope: 最高层申请验收直接 CLOSED 并写完成时间。

### Requirement: 完成率分子仅统计已关闭任务

#### Scenario: 审核驳回不增加完成任务数

  - Test/check:
    - [x] `TaskCompletionRateTest.java::rejectionDoesNotCountAsCompleted`
  - Assertion scope: 驳回不增加分子。

#### Scenario: 完成率排除未进入执行的任务

  - Test/check:
    - [x] `TaskCompletionRateTest.java::numeratorCountsOnlyClosedWhileDenominatorCountsExecuting`
    - [x] `TaskCompletionRateTest.java::onlyPendingOrRejectedMeansNotApplicable`
  - Assertion scope: 分子只含 CLOSED，分母只含执行态；待审核/已驳回不适用。

#### Scenario: 完成率按截止月份归属

  - Test/check:
    - [x] `TaskCompletionRateTest.java::tasksAreGroupedByEndTimeNotByCreatedTime`
    - [x] `TaskCompletionRateTest.java::lastInstantOfTheMonthStillBelongsToIt`
  - Assertion scope: 按结束时间归月，月末最后瞬时仍计入当月。

#### Scenario: 不传月份取配置业务时区当前年月

  - Test/check:
    - [x] `TaskCompletionRateTest.java::defaultMonthIsTheCurrentCalendarMonth`
  - Assertion scope: 省略月份取当前自然月。

#### Scenario: 公司完成率跨创建者且不按可见范围收窄

  - Test/check:
    - [x] `TaskCompletionRateTest.java::companyRateAggregatesAcrossCreatorsForHistoricalMonth`
  - Assertion scope: 全公司聚合，不按查看者可见范围收窄。

#### Scenario: 历史月份仍是公司范围

  - Test/check:
    - [x] `TaskCompletionRateTest.java::companyRateAggregatesAcrossCreatorsForHistoricalMonth`
  - Assertion scope: 历史月仍统计全公司。

#### Scenario: 非法月份被拒

  - Test/check:
    - [x] `TaskWriteValidationHttpTest.java::completionRateInvalidMonthDoesNotCallService`
  - Assertion scope: 非法月份 400 并定位 month，不读取统计。

### Requirement: 删除受任务状态约束

#### Scenario: 待审核任务不能被删除

  - Test/check:
    - [x] `TaskDeletionTest.java::pendingReviewTaskCannotBeDeleted`
  - Assertion scope: STATE_CONFLICT，任务仍可读。
  - Coverage note: 用例未创建关联关系，未断言“内容与关联关系不变”。

#### Scenario: 已驳回任务不能被删除

  - Test/check:
    - [x] `TaskDeletionTest.java::rejectedTaskCannotBeDeleted`
  - Assertion scope: STATE_CONFLICT，任务仍可读。
  - Coverage note: 用例未创建关联关系，未断言“内容与关联关系不变”。

#### Scenario: 进行中任务仍可删除

  - Test/check:
    - [x] `TaskDeletionTest.java::authorizedDeletionRemovesTaskFromDetailAndCollectionWithoutCompletingIt`
    - [x] `RelationLifecycleSqliteTest.java::taskDeletionInvalidatesAndClearsOrder`
  - Assertion scope: 逻辑删除，状态/完成时间不变；有效关联关系失效并清空展示顺序。

#### Scenario: 已关闭任务仍可删除

  - Test/check:
    - [x] `TaskDeletionTest.java::closedTaskCanStillBeLogicallyDeleted`
  - Assertion scope: CLOSED 任务允许逻辑删除。

#### Scenario: 无权者先被权限拒绝

  - Test/check:
    - [x] `TaskDeletionTest.java::employeeCannotDeleteAnotherCreatorsTask`
  - Assertion scope: FORBIDDEN，不进入删除。

### Requirement: 任务详情提供审核资格投影

#### Scenario: 待审核任务对合格上级可审核

  - Test/check:
    - [x] `TaskServiceTest.java::reviewEligibilityTrueForEligiblePendingReviewer`
  - Assertion scope: reviewEligible=true。

#### Scenario: 本人不能审核自己的任务

  - Test/check:
    - [x] `TaskServiceTest.java::reviewEligibilityFalseForCreator`
  - Assertion scope: 本人投影 false，直接审核也 FORBIDDEN。

#### Scenario: 不可审核状态一律为 false

  - Test/check:
    - [x] `TaskServiceTest.java::reviewEligibilityFalseForNonReviewableStates`
  - Assertion scope: 进行中/已驳回/已关闭投影 false。

#### Scenario: 待关闭任务对合格上级可审核

  - Test/check:
    - [x] `TaskServiceTest.java::reviewEligibilityTrueForEligibleClosureReviewer`
  - Assertion scope: TO_BE_CLOSED 对合格上级 true。

#### Scenario: 组织范围外或创建者同级更高不授予审核

  - Test/check:
    - [x] `TaskServiceTest.java::reviewEligibilityFalseForAssociatedButDeniedReviewer`
    - [x] `TaskServiceTest.java::reviewEligibilityFalseForPeerOrHigherCreator`
  - Assertion scope: 关联事实/同级/更高均不授予审核资格。

#### Scenario: 权限变化后实时重算

  - Test/check:
    - [x] `TaskServiceTest.java::reviewEligibilityRecomputesAfterRoleChange`
  - Assertion scope: 职位变化后投影重新计算。

#### Scenario: 投影不是审核授权

  - Test/check:
    - [x] `TaskServiceTest.java::reviewEligibilityDoesNotBypassReviewAuthorization`
  - Assertion scope: 投影 false 时直接审核仍被服务端拒绝。

### Requirement: 创建任务可原子写入初始标签

#### Scenario: 选中已有标签随创建保存并保序

  - Test/check:
    - [x] `TaskInitialTagTest.java::createWithInitialTagsKeepsOrderAndExposesTags`
  - Assertion scope: 标签关系随任务保存并按请求顺序暴露。

#### Scenario: 未知或停用标签整体失败

  - Test/check:
    - [x] `TaskInitialTagTest.java::unknownOrDisabledInitialTagFailsBeforeTaskWrite`
  - Assertion scope: VALIDATION_FAILED，任务不写入。

#### Scenario: 创建权限不因初始标签放宽

  - Test/check:
    - [x] `TaskInitialTagTest.java::initialTagsCannotBypassTaskCreatePermission`
  - Assertion scope: 无创建权限 FORBIDDEN，任务与标签关系均不新增。

#### Scenario: 标签写入失败不留半写任务

  - Test/check:
    - [x] `TaskInitialTagTest.java::relationWriteFailureIsNotReportedAsSuccess`
  - Assertion scope: 关系写入失败原样抛出，不返回成功；标签关系为空。
  - Coverage note: 未断言任务行回滚/不存在；“不留半写任务”仍缺直接断言。

### Requirement: 任务集合读取支持关键词过滤

#### Scenario: 关键词跨名称与详情 OR

  - Test/check:
    - [x] `TaskServiceTest.java::listKeywordMatchesNameOrDetailCaseInsensitively`
    - [x] `TaskSearchSqliteTest.java::keywordMatchesActiveAssignees`
  - Assertion scope: 名称或详情命中均可，大小写归一。
  - Coverage note: Name/detail matching and active-assignee matching are covered by separate tests; this row does not independently assert deduplication.

#### Scenario: 空关键词不搜索

  - Test/check:
    - [x] `TaskServiceTest.java::listBlankKeywordDoesNotFilter`
  - Assertion scope: 空白关键词等价于不搜索。

#### Scenario: 百分号与下划线按字面量

  - Test/check:
    - [x] `TaskServiceTest.java::listKeywordTreatsPercentAndUnderscoreLiterally`
  - Assertion scope: `%`/`_` 不作通配符。

#### Scenario: 不搜索创建人姓名

  - Test/check:
    - [x] `TaskServiceTest.java::listKeywordDoesNotSearchCreatorName`
  - Assertion scope: 关键词不匹配创建人姓名。

#### Scenario: 关联人命中仍须符合权限与状态

  - Test/check:
    - [x] `TaskServiceTest.java::listKeywordStillHonorsViewScope`
    - [x] `TaskSearchSqliteTest.java::keywordMatchesActiveAssignees`
    - [x] `TaskSearchSqliteTest.java::expandedPeopleSearchUsesTheSamePermissionStatusDateAndPageSet`
  - Assertion scope: 关联命中不扩大查看范围。
  - Coverage note: The repository tests assert active assignee matching, authorization/status/date filtering, pagination and separate disabled user/relation cases; they do not assert every possible combined state.

### Requirement: 任务筛选、total 与分页使用同一集合

#### Scenario: 状态、关键词与日期同时 AND

  - Test/check:
    - [x] `TaskServiceTest.java::listCombinesStatusKeywordAndRangeWithAnd`
  - Assertion scope: 三个条件同时 AND，仅返回同时命中项。

#### Scenario: total 与分页同一集合

  - Test/check:
    - [x] `TaskServiceTest.java::lastPageIsExplicit`
    - [x] `TaskServiceTest.java::emptyResultIsSuccess`
  - Assertion scope: total 与分页同源，空集合与末页判据明确。

### Requirement: 任务集合读取支持仅本人关联的过滤

#### Scenario: 返回我有效关联的任务，包括本人创建

  - Test/check:
    - [x] `TaskServiceTest.java::associatedOnlyKeepsMyApprovedAssociations`
  - Assertion scope: 只保留本人有效关联，含本人创建。

#### Scenario: 不传参数时行为不变

  - Test/check:
    - [x] `TaskServiceTest.java::associatedOnlyKeepsMyApprovedAssociations`
  - Assertion scope: 不传 associatedOnly 时回到既有并集行为。

### Requirement: 任务集合读取支持我的任务过滤

#### Scenario: 我的任务只含我创建或我关联

  - Test/check:
    - [x] `TaskServiceTest.java::mineOnlyNarrowsTheCollection`
  - Assertion scope: mineOnly=true 只保留我创建或我有效关联。

#### Scenario: 组合条件与总数同源

  - Test/check:
    - [x] `TaskServiceTest.java::mineOnlyComposesWithOtherFiltersWithoutWideningScope`
  - Assertion scope: 组合过滤不扩大范围，total 与过滤同源。

### Requirement: 任务集合读取支持时刻交集

#### Scenario: 时刻闭区间交集

  - Test/check:
    - [x] `TaskServiceTest.java::listRangeUsesClosedIntersection`
  - Assertion scope: 端点相等仍相交，区间外排除。

#### Scenario: 日期参数成对且顺序合法

  - Test/check:
    - [x] `TaskServiceTest.java::listRejectsInvalidRangeParameters`
  - Assertion scope: 只给一端/逆序返回 VALIDATION_FAILED，定位 rangeStart/rangeEnd。

## backend--task-user

### Requirement: 任务用户关系记录两端标识

#### Scenario: 两端可识别

  - Test/check:
    - [x] `TaskUserServiceTest.java::queriesFromBothEndsAgree`
  - Assertion scope: 同一关系从 task_id 与 user_id 两端都能识别。

### Requirement: 任务与用户的关联为多对多

#### Scenario: 关联独立存储

  - Test/check:
    - [x] `TaskUserServiceTest.java::relationWriteDoesNotChangeTaskStatus`
    - [x] `TaskUserServiceTest.java::replacesAssigneeSetAsAWhole`
    - [x] `TaskUserServiceTest.java::queriesFromBothEndsAgree`
  - Assertion scope: 关联行单独持久化且两端可读，整组替换后旧关系失效并清空展示顺序；写入关联不改变任务状态。
  - Coverage note: 未逐条断言每名请求关联人均落库；“不写任务内容”也缺任务字段直接断言。

#### Scenario: 一个任务多名关联人

  - Test/check:
    - [x] `TaskUserServiceTest.java::replacesAssigneeSetAsAWhole`
  - Assertion scope: 系统接受同一任务的多名关联人，返回 changed 与替换后标识。
  - Coverage note: 未断言每名关联人都能在其任务列表中看到该任务。

### Requirement: 任务用户关系键与查询

#### Scenario: 重复关联

  - Test/check:
    - [x] `TaskUserServiceTest.java::deduplicatesRepeatedAssignees`
    - [x] `TaskUserRelationBoundaryTest.java::assignForNewTaskWritesDistinctRelationsAndReplaysIdempotently`
    - [x] `TaskUserServiceTest.java::replacesAssigneeSetAsAWhole`
  - Assertion scope: 重复标识按一条处理；同一集合重放 changed=false。
  - Coverage note: 未断言重放后存储行数不增；changed=false 只证明未触发变更。

#### Scenario: 关联端不存在

  - Test/check:
    - [x] `TaskUserServiceTest.java::rejectsUnknownAssignee`
    - [x] `TaskUserRelationBoundaryTest.java::requireUsersExistRejectsNullElementAndUnknownUserWithoutWriting`
  - Assertion scope: 未知/空标识拒绝，关系不半写。

#### Scenario: 双向查询一致

  - Test/check:
    - [x] `TaskUserServiceTest.java::queriesFromBothEndsAgree`
    - [x] `TaskUserRelationBoundaryTest.java::assigneeReadsCoverPermissionMissingTaskAndEmptyBoundary`
    - [x] `TaskUserRelationBoundaryTest.java::relatedTaskIdsExcludeDisabledRelationsAndEmptyUser`
  - Assertion scope: 按任务/按用户读取同一有效关系；失效关系不返回。

### Requirement: 关联人替换独立于任务内容写入

#### Scenario: 仅替换关联人不提交内容

  - Test/check:
    - [x] `TaskUserServiceTest.java::replacesAssigneeSetAsAWhole`
  - Assertion scope: 整组替换关联并返回 changed 与替换后标识；旧关系失效且不再占用展示顺序。
  - Coverage note: 当前用例只验证关系替换，未读取任务名称/详情/起止时间断言其未被写入。

#### Scenario: 关联人写入不授予审核资格

  - Test/check:
    - [x] `TaskServiceTest.java::associationDoesNotGrantCreatorCriterionActions`
  - Assertion scope: 关联不等于创建者，编辑/审核资格不变。

#### Scenario: 关联人变化后响应返回重判状态

  - Test/check:
    - [x] `TaskServiceTest.java::assigneeChangeReopensReview`
  - Assertion scope: 实际变化后重判，响应为真实状态。

### Requirement: 本人关联任务查询最多返回十条

#### Scenario: 有效关联少于十条

  - Test/check:
    - [x] `TaskUserServiceTest.java::homeReturnsFewerThanTenWhenFewerAreAssigned`
  - Assertion scope: 返回实际条数，不补足。

#### Scenario: 待审核任务不被伪装进行中

  - Test/check:
    - [x] `TaskUserServiceTest.java::homeKeepsPendingAndRejectedStatusesTruthful`
  - Assertion scope: 状态如实返回。

#### Scenario: 已驳回任务不被伪装已关闭

  - Test/check:
    - [x] `TaskUserServiceTest.java::homeKeepsPendingAndRejectedStatusesTruthful`
  - Assertion scope: 状态如实返回。

#### Scenario: 候选不受十条限制

  - Test/check:
    - [x] `TaskUserServiceTest.java::candidatesPageThroughEverything`
  - Assertion scope: 候选分页读取全量，不套十条上限。

### Requirement: 首页公司十大任务按业务时区与截止时间读取

#### Scenario: 进行中按截止时间排序

  - Test/check:
    - [x] `TaskUserServiceTest.java::upcomingHomeOnlyKeepsInProgressAndOrdersByDeadline`
  - Assertion scope: 仅 IN_PROGRESS，按截止时间升序。
  - Coverage note: 未断言 id 兜底与日/月过滤；本行只覆盖状态收窄与截止时间顺序。

#### Scenario: 超过十条先过滤排序再截断

  - Test/check:
    - [x] `TaskUserServiceTest.java::upcomingHomeFiltersAndSortsBeforeLimit`
    - [x] `TaskUserServiceTest.java::upcomingHomeFiltersStatusBeforeLimit`
  - Assertion scope: 先按状态过滤，再按截止时间排序并截断十条；非进行中任务不会挤掉进行中任务。
  - Coverage note: 未断言查看范围过滤与 createdTime/id 兜底；本行只覆盖状态过滤、截止时间排序和截断。

#### Scenario: 不足十条返回实际条数

  - Test/check:
    - [x] `TaskUserServiceTest.java::upcomingHomeReturnsActualCountBelowLimit`
  - Assertion scope: 不足十条返回实际数据，不补足。

#### Scenario: 业务时区跨日边界

  - Test/check:
    - [x] `TaskUserServiceTest.java::upcomingHomeHonorsEastEightMidnightBoundary`
  - Assertion scope: +08:00 午夜边界决定日期归属。

#### Scenario: 今天已过的时刻仍属于今天

  - Test/check:
    - [x] `TaskUserServiceTest.java::upcomingHomeUsesBusinessDayStartNotCurrentInstant`
  - Assertion scope: 日期边界取业务日 00:00，不是当前时刻。

#### Scenario: 无效关联、删除任务与无权限均排除

  - Test/check:
    - [x] `TaskUserServiceTest.java::upcomingHomeOnlyKeepsActiveAssignedAndViewableTasks`
    - [x] `TaskUserServiceTest.java::upcomingHomeNeverIncludesUnassociatedTasks`
  - Assertion scope: 失效关联、删除、无权限、未关联均排除。

#### Scenario: 原左下接口语义不变

  - Test/check:
    - [x] `TaskUserServiceTest.java::homeOrdersInProgressBeforeOtherStatuses`
    - [x] `TaskUserServiceTest.java::upcomingHomeOnlyKeepsInProgressAndOrdersByDeadline`
    - [x] `TaskUserServiceTest.java::homeReturnsAtMostTenInTaskOrder`
  - Assertion scope: 左下接口仍返回全部状态并保持进行中优先；公司十大仅取进行中、按截止时间排序，两者互不改写。
  - Coverage note: 未断言 createdTime/id 兜底；本行只覆盖状态优先级、全状态可见与截止时间顺序。

### Requirement: 个人十大任务候选读取分页返回全量

#### Scenario: 候选超过十条

  - Test/check:
    - [x] `TaskUserServiceTest.java::candidatesPageThroughEverything`
  - Assertion scope: 候选分页可读取超过十条的全部有效关联任务。

#### Scenario: 候选分页不重不漏

  - Test/check:
    - [x] `TaskUserServiceTest.java::candidatesPageThroughEverything`
  - Assertion scope: 逐页合并后不重不漏。

#### Scenario: 无权不入候选

  - Test/check:
    - [x] `TaskUserRelationBoundaryTest.java::deniedViewScopeReturnsEmptyPersonalPortalsWithoutLeakage`
    - [x] `TaskUserServiceTest.java::unviewableAssignedTasksAreExcluded`
  - Assertion scope: 查看范围为空时返回空页，不泄露任务；关联但无查看权限的任务不进入候选。

### Requirement: 待关闭任务关联保持且不可替换

#### Scenario: 待关闭替换关联人

  - Test/check:
    - [x] `TaskUserServiceTest.java::toBeClosedTaskCannotReplaceAssignees`
  - Assertion scope: TO_BE_CLOSED 拒绝替换关联人，既有关系保持。

## backend--task-history

### Requirement: 任务历史仅管理员可访问

#### Scenario: 非管理员访问

  - Test/check:
    - [x] `TaskHistoryMysqlTest.java::administratorTaskDirectoryFiltersKeywordAndValidatesBoundaries`
    - [x] `TaskHistoryMysqlTest.java::rejectsFounderAndCrossTaskVersion`
  - Assertion scope: 创始人读目录/版本/详情/恢复 FORBIDDEN；管理员可读且分页/关键词同源。
  - Coverage note: 员工非管理员分支缺少直接用例，当前负面证据仅覆盖创始人。

### Requirement: 恢复生成新版本并原子审计

#### Scenario: 恢复不带关系

  - Test/check:
    - [x] `TaskHistoryMysqlTest.java::restoreAppendsVersionAndOneSafeAudit`
  - Assertion scope: 新版本递增且来源版本正确，canRestore=false；仅一条 TASK_RESTORE 成功审计，审计不含 detail。
  - Coverage note: 该用例在空关联/空标签上执行 false,false 恢复；未构造当前非空关联与标签在两个选项为 false 时保持的用例。

#### Scenario: 无效关系与并发

  - Test/check:
    - [x] `TaskHistoryMysqlTest.java::invalidPeopleBlockSelectedRestoreButUncheckedKeepsCurrent`
    - [x] `TaskHistoryMysqlTest.java::concurrentRestoresUsingSameTokenHaveExactlyOneWinner`
    - [x] `TaskHistoryMysqlTest.java::staleTokenRejectsWithoutPartialWrite`
  - Assertion scope: 失效人员整次拒绝；并发同令牌一成一冲突；过期令牌 STATE_CONFLICT 且无半写。

#### Scenario: 恢复标签顺序与任务主色

  - Test/check:
    - [x] `TaskHistoryMysqlTest.java::tagHistoryPreservesSelectionOrderAcrossReaddAndRestore`
    - [x] `TaskHistoryMysqlTest.java::lateRestoreFailureRollsBackTagReordering`
  - Assertion scope: 当前 A/B、来源 B/A，勾选恢复后回到 B/A 且主色取 B，旧版本保留；后续写入失败时当前顺序与版本/审计原子回滚。

### Requirement: 成功任务操作记录完整版本

#### Scenario: 首次成功写入与后续修改

  - Test/check:
    - [x] `TaskHistoryMysqlTest.java::recordsImmutableVersionsAndDeduplicates`
  - Assertion scope: 版本不可变，相同快照去重。
  - Coverage note: 未断言版本号递增/启用前缺失版本不补造；仅断言版本数量与旧快照不变。

#### Scenario: 添加及移除后重加记录顺序

  - Test/check:
    - [x] `TaskHistoryMysqlTest.java::tagHistoryPreservesSelectionOrderAcrossReaddAndRestore`
  - Assertion scope: 恢复来源版本按选择记录 B/A；移除并重加后当前选择为 A/B；恢复来源版本后回到 B/A，首标签主色为 B 且旧版本保持，不按标签 id 排序。
  - Coverage note: 用例未在移除并重加后再读取一个 A/B 版本，因此“重加后的版本顺序”未直接断言；仅断言当前选择顺序与恢复后的来源版本顺序。

## backend--notification

### Requirement: 通知事件与个人收件关系独立保存

#### Scenario: 同一事件投递多人

  - Test/check:
    - [x] `NotificationMysqlTest.java::readingOneRecipientDoesNotReadOthersAndOrdinaryReviewClosesSharedRequest`
    - [x] `InformationalNotificationTest.java::taskCommentDeduplicatesParticipantsAndFiltersActorInactiveAndInvisible`
  - Assertion scope: 同一事件只保存一个通知事件；三名有效收件人去重（评论事件）与两名收件人的共享结果/独立已读（审核请求）分别断言。
  - Coverage note: 未构造同一审核请求下三名收件人的单一用例；三名去重与两人共享结果/独立已读分属不同事件类型。

#### Scenario: 处理人信息留存

  - Test/check:
    - [x] `NotificationMysqlTest.java::manualReviewWithoutRequestKeepsProcessorMetadata`
  - Assertion scope: 人工审核记录真实处理人/时间/原因。

### Requirement: 任务审核与查看型事件具有明确分类

#### Scenario: 请求与结果配对

  - Test/check:
    - [x] `NotificationMysqlTest.java::rejectResubmitAndCloseCyclesKeepDistinctSharedRequests`
  - Assertion scope: 审核驳回/通过、关闭驳回/完成的结果事件分别引用当轮请求；审核通过不当作成功关闭，关闭驳回不当作审核驳回。

#### Scenario: 结果无需再次处理

  - Test/check:
    - [x] `TaskAutomaticApprovalNotificationTest.java::automaticApprovalUsesResultRecipientsAndNeverNeedsProcessing`
  - Assertion scope: NOT_REQUIRED，无请求号/处理人。

### Requirement: 同一请求的处理结果对全部收件人共享

#### Scenario: 两名审核人并发提交

  - Test/check:
    - [x] `NotificationMysqlTest.java::opposingConcurrentDecisionsHaveOneWinnerAndOneResult`
  - Assertion scope: 并发审核一成一 STATE_CONFLICT，仅产生一个结果事件。

#### Scenario: 从普通任务入口处理

  - Test/check:
    - [x] `NotificationMysqlTest.java::manualReviewWithoutRequestKeepsProcessorMetadata`
  - Assertion scope: 普通入口人工审核记录处理人/时间/原因并发布共享结果。

### Requirement: 通知列表与详情只按本人收件关系授权

#### Scenario: 无关系即不显示

  - Test/check:
    - [x] `TaskNotificationInboxContractTest.java::detailRendersVisibleTargetAndRejectsMissingOrUnrelatedRecipient`
    - [x] `NotificationApiMysqlTest.java::authenticationMembershipAndNotFoundAreDistinct`
  - Assertion scope: 无收件关系详情 FORBIDDEN、列表 total=0；事件不存在 NOT_FOUND。

#### Scenario: 稳定分页和默认顺序

  - Test/check:
    - [x] `TaskNotificationInboxContractTest.java::pageWithoutFilterDelegatesToRepositoryAndRendersSummary`
    - [x] `NotificationApiMysqlTest.java::equalTimePagingUsesIdTieBreakerAndGetNeverReads`
  - Assertion scope: 委托 filteredInbox，total 与过滤同源；相同 occurredAt 按通知 id 倒序稳定分页。

### Requirement: 每人已读独立且未读统计不排除已处理

#### Scenario: 甲处理但乙未读

  - Test/check:
    - [x] `NotificationMysqlTest.java::readingOneRecipientDoesNotReadOthersAndOrdinaryReviewClosesSharedRequest`
  - Assertion scope: 只标记本人收件关系，不读他人。

#### Scenario: 详情成功后标已读

  - Test/check:
    - [x] `TaskNotificationInboxContractTest.java::readReturnsExistingReadAtAndCurrentUnreadCount`
  - Assertion scope: 已有 readAt 原样返回，并返回当前未读数。
  - Coverage note: 未断言首次标记/重复读取的 readAt 更新与未读递减分支。

### Requirement: 个人通知软删除与设为未读

#### Scenario: 本人删除不影响其他收件人

  - Test/check:
    - [x] `TaskNotificationInboxContractTest.java::markUnreadAndDeleteApplyOnlyToCurrentRecipient`
  - Assertion scope: 本人重复标记未读/删除均作用于同一收件关系；删除返回当前未读数。
  - Coverage note: 未构造第二名收件人并断言其通知、已读状态或任务处理状态不变。

#### Scenario: 标为未读与访问隔离

  - Test/check:
    - [x] `TaskNotificationInboxContractTest.java::markUnreadAndDeleteApplyOnlyToCurrentRecipient`
    - [x] `TaskNotificationInboxContractTest.java::deleteRejectsMissingNotificationAndNonRecipientWithoutHide`
  - Assertion scope: 本人重复标未读/删除作用于当前收件关系；delete 对不存在事件 404、非收件人 403 且不 hide。
  - Coverage note: 非收件人 markUnread 的拒绝未单独断言；当前只覆盖 delete 的非收件人分支。

### Requirement: 免审转换产生即时审核通过结果

#### Scenario: 免审创建即时通过

  - Test/check:
    - [x] `TaskAutomaticApprovalNotificationTest.java::automaticApprovalUsesResultRecipientsAndNeverNeedsProcessing`
  - Assertion scope: 自动通过结果事件，收件人去重，结果无需再处理。
  - Coverage note: 收件人集合用 Set 断言，未直接断言 notification_user 行数；重复收件人写入不会被该断言发现。

#### Scenario: 最高层本人验收即时完成

  - Test/check:
    - [x] `TaskNotificationInboxContractTest.java::completeImmediatelyPublishesClosedResultWithoutRequest`
  - Assertion scope: 无请求号，TASK_CLOSED 自动结果。

## backend--journal

### Requirement: 日志原文保存独立于报告生成

#### Scenario: 报告失败不丢失输入

  - Test/check:
    - [x] `JournalFacadePartitionTest.java::saveSubmitFailureContained`
  - Assertion scope: 原文保存成功，generation FAILED，不回滚。

#### Scenario: 原文保存失败

  - Test/check:
    - [x] `JournalFacadePartitionTest.java::saveWriteFailureRejected`
  - Assertion scope: 原样抛出，不投递报告。

#### Scenario: 保存不等待模型

  - Test/check:
    - [x] `JournalFacadePartitionTest.java::saveNormal`
  - Assertion scope: 先写后投递，返回 ACCEPTED。

#### Scenario: 队列拒绝保留原文

  - Test/check:
    - [x] `JournalFacadePartitionTest.java::saveSubmitFailureContained`
  - Assertion scope: 队列提交抛异常时原文保留，generation FAILED；异常不向上抛出。

### Requirement: 日志创建可原子设置初始标签

#### Scenario: 创建时带初始标签

  - Test/check:
    - [x] `JournalInitialTagMysqlTest.java::createWithInitialTagsIsAtomicAndOrdered`
  - Assertion scope: 日志与有序标签关系写入，顺序按请求去重。
  - Coverage note: 未断言原文正文/任务引用与标签同事务写入及失败回滚；仅断言日志计数与标签关系。

#### Scenario: 无效初始标签整体回滚

  - Test/check:
    - [x] `JournalInitialTagMysqlTest.java::invalidOrDisabledInitialTagRollsBack`
  - Assertion scope: 无效/停用标签 VALIDATION_FAILED，日志不写入。

#### Scenario: 更新传入初始标签

  - Test/check:
    - [x] `JournalInitialTagMysqlTest.java::updateWithNonEmptyInitialTagsConflicts`
  - Assertion scope: 已存在目标传非空 STATE_CONFLICT，既有标签不变。

#### Scenario: 旧客户端不误清标签

  - Test/check:
    - [x] `JournalInitialTagMysqlTest.java::omittedInitialTagsPreserveExistingTags`
  - Assertion scope: 省略 initialTagIds 不清既有标签。

### Requirement: 日志创建窗口与建后 24 小时编辑窗口

#### Scenario: 今天新建或更新

  - Test/check:
    - [x] `JournalMysqlTest.java::rewritePreservesIdentityAndRejectsHistoricalAndUnauthorizedWrites`
  - Assertion scope: 今天缺失新建，已有时更新同一行，id/creator/date 不变。

#### Scenario: 补写昨天或前天

  - Test/check:
    - [x] `JournalCrossDayPolicyTest.java::backfillStampsServerInstantAndStaysEditableWithinWindow`
    - [x] `JournalMysqlTest.java::rewritePreservesIdentityAndRejectsHistoricalAndUnauthorizedWrites`
  - Assertion scope: D-1/D-2 补写成功，业务日期为目标日；创建时间取服务器当前瞬时而非业务日零点，24 小时内可继续改写。

#### Scenario: 超过建后 24 小时

  - Test/check:
    - [x] `JournalMysqlTest.java::rewritePreservesIdentityAndRejectsHistoricalAndUnauthorizedWrites`
  - Assertion scope: 超窗口 STATE_CONFLICT，原文不变。

#### Scenario: 窗口外与未来日期

  - Test/check:
    - [x] `JournalWritePolicyMysqlTest.java::rejectsOutsideWindowAndFuture`
    - [x] `JournalMysqlTest.java::rewritePreservesIdentityAndRejectsHistoricalAndUnauthorizedWrites`
  - Assertion scope: D-3 及更早/未来写入返回 STATE_CONFLICT；写入计数为 0，不覆盖既有日志。

### Requirement: 日志按创建人及日期区间查询

#### Scenario: 最近十天中有缺席日期

  - Test/check:
    - [x] `JournalMysqlTest.java::queriesUseTenCalendarDaysStablePagesAndHierarchy`
  - Assertion scope: 最近十天稳定分页，缺席日期不补造。

### Requirement: 日志按下级范围提供只读列表

#### Scenario: 日期区间非法

  - Test/check:
    - [x] `JournalReaderBoundaryTest.java::reversedRangesAreRejectedBeforeScopeOrRead`
  - Assertion scope: 逆序日期先 400，不读仓储/范围。

#### Scenario: 无查看权

  - Test/check:
    - [x] `JournalReaderBoundaryTest.java::subordinateListRejectsNoJournalViewCriterion`
    - [x] `TagServiceTest.java::selectedRejectsActorWithoutTargetViewPermission`
  - Assertion scope: 无日志查看权 403，不读取日志/标签。

## backend--tag

### Requirement: 标签定义与 HEX 颜色持久化

#### Scenario: 非法颜色

  - Test/check:
    - [x] `TagServiceTest.java::onlyFounderManagesDefinitions`
    - [x] `AnnotationMysqlTest.java::definitionsAreFounderOnlyAndValidated`
  - Assertion scope: 非法颜色 400；非创始人 403。

#### Scenario: 创建和改名不得同名

  - Test/check:
    - [x] `AnnotationMysqlTest.java::namesAreUniqueOnCreateAndRenameAndReusableAfterDeletion`
  - Assertion scope: 重复名 409；原名与关系不变。

#### Scenario: 自身改色和已删除名称复用

  - Test/check:
    - [x] `AnnotationMysqlTest.java::namesAreUniqueOnCreateAndRenameAndReusableAfterDeletion`
  - Assertion scope: 自身同名改色成功；删除后同名可重建。

### Requirement: 只有创始人管理标签定义

#### Scenario: 管理员不能创建

  - Test/check:
    - [x] `TagServiceTest.java::onlyFounderManagesDefinitions`
  - Assertion scope: 管理员/其他职位 403，零写。

## backend--tag-target

### Requirement: 标记关系以类型区分目标并保持唯一

#### Scenario: 重复添加

  - Test/check:
    - [x] `TagServiceTest.java::nonFounderCanStillMarkTargets`
    - [x] `AnnotationMysqlTest.java::selectionOrderSurvivesRetriesRemovalReadditionAndDefinitionChanges`
  - Assertion scope: 重复标记幂等，顺序稳定。

### Requirement: 标记写入遵循目标的完整编辑资格

#### Scenario: 查看不等于标记资格

  - Test/check:
    - [x] `AnnotationMysqlTest.java::viewOnlyUserHasFalseTagEditableAndForbiddenWrite`
  - Assertion scope: 只读目标 editable=false，mark 403。

#### Scenario: 日志正文与标签使用相同修改窗口

  - Test/check:
    - [x] `AnnotationMysqlTest.java::journalTagEligibilityUsesCreationWindow`
  - Assertion scope: 24 小时窗口一致；超窗口标签不变。

### Requirement: 第一个所选标签决定任务颜色

#### Scenario: 移除与重新添加

  - Test/check:
    - [x] `AnnotationMysqlTest.java::selectionOrderSurvivesRetriesRemovalReadditionAndDefinitionChanges`
  - Assertion scope: 移除后再加恢复顺序，不重排其他标签。
  - Coverage note: 该用例为日志标签顺序；任务 A/B 移除 A 再添加 A 后的 B/A 顺序与任务主色未在该行断言。

## backend--department

### Requirement: 部门记录标识名称与负责人

#### Scenario: 部门有负责人

  - Test/check:
    - [x] `DepartmentServiceTest.java::readDepartmentReturnsLeaderName`
    - [x] `DepartmentServiceTest.java::adminClearsDepartmentLeaderWithNull`
  - Assertion scope: 负责人姓名回填；清空后不编造。

#### Scenario: 负责人职位不是部门老总

  - Test/check:
    - [x] `DepartmentServiceTest.java::createDepartmentRejectsNonDepartmentHeadLeaders`
  - Assertion scope: 部门负责人非部门老总 400，零写。

### Requirement: 部门删除时一并删除下属团队

#### Scenario: 删除含团队的部门

  - Test/check:
    - [x] `DepartmentServiceTest.java::deleteDepartmentCascadesToSubordinateTeams`
  - Assertion scope: 停用部门并级联停用团队/关系。

## backend--team

### Requirement: 团队记录标识名称与负责人

#### Scenario: 负责人职位不是团队长

  - Test/check:
    - [x] `TeamServiceTest.java::createTeamRejectsNonTeamLeadLeaders`
  - Assertion scope: 团队负责人非团队长 400，零写。

#### Scenario: 团队记录含可空负责人

  - Test/check:
    - [x] `TeamServiceTest.java::createTeamWithoutLeaderIsAllowed`
  - Assertion scope: 负责人 null 允许创建。

### Requirement: 部门负责人创建团队并任命负责人

#### Scenario: 团队长修改本人负责团队名称

  - Test/check:
    - [x] `TeamServiceTest.java::teamLeaderRenamesOwnTeam`
  - Assertion scope: 只改名称，部门/负责人不变。

### Requirement: 团队组织操作按团队权限判定

#### Scenario: 员工不能修改团队

  - Test/check:
    - [x] `TeamServiceTest.java::employeeCannotUpdateTeam`
  - Assertion scope: 403，不写。

### Requirement: 团队集合读取与计数的分页判据

#### Scenario: 客户端可判断末页

  - Test/check:
    - [x] `TeamServiceTest.java::readTeamsAcceptsMaximumPageSizeAndEmptyResult`
  - Assertion scope: 响应同时给出 total 与 last；页大小 100 且无结果时 page=0、size=100、total=0、last=true。

## backend--user-department

### Requirement: 用户部门关系独立持久化

#### Scenario: 归属的两端

  - Test/check:
    - [x] `UserDepartmentServiceTest.java::readByUser`
    - [x] `UserDepartmentServiceTest.java::readByDepartment`
  - Assertion scope: 任一端可查，两端语义一致。

### Requirement: 用户部门关系键与查询

#### Scenario: 重复关联

  - Test/check:
    - [x] `UserDepartmentServiceTest.java::addIsIdempotent`
    - [x] `UserDepartmentUpsertSqliteTest.java::upsertRestoresDisabledRowWithoutDuplicating`
  - Assertion scope: 重复 upsert 复用原行、原地恢复 ENABLED，且只保留一条关系；服务层幂等。

### Requirement: 用户部门关系按部门增改权限与本人负责部门范围维护

#### Scenario: 部门老总维护本人负责部门

  - Test/check:
    - [x] `UserDepartmentServiceTest.java::departmentHeadMaintainsOrdinaryMemberInOwnDepartment`
    - [x] `UserDepartmentServiceTest.java::departmentHeadCannotMaintainOtherDepartment`
  - Assertion scope: 本部门普通成员可维护；跨部门维护返回 403，不写入。

### Requirement: 离职停用部门成员关系并保留关系行

#### Scenario: 既有移除语义不变

  - Test/check:
    - [x] `UserDepartmentServiceTest.java::removeDisablesRelation`
  - Assertion scope: 移除目标部门关系为逻辑停用，不物理删除。
  - Coverage note: 用例只构造一条关系，未断言其他归属关系保留。

## backend--user-team

### Requirement: 用户团队关系键与查询

#### Scenario: 重复关联

  - Test/check:
    - [x] `UserTeamServiceTest.java::duplicateAddIsIdempotent`
  - Assertion scope: 重复关联幂等，不新增重复行。

#### Scenario: 双向查询一致

  - Test/check:
    - [x] `UserTeamServiceTest.java::allFiveRolesCanReadBothDirections`
  - Assertion scope: 按团队/按用户读取同一关系。

### Requirement: 团队成员关系按组织范围与团队增改权限维护

#### Scenario: 团队长维护本团队成员

  - Test/check:
    - [x] `UserTeamServiceTest.java::teamLeadMaintainsOwnTeam`
    - [x] `UserTeamServiceTest.java::teamLeadCannotMaintainAnotherTeam`
  - Assertion scope: 本团队可维护；其他团队维护返回 403，不写入。

### Requirement: 移除成员关系按两端标识物理删除

#### Scenario: 移除有效关系

  - Test/check:
    - [x] `UserTeamServiceTest.java::removalPhysicallyDeletesOnlyTargetRelation`
  - Assertion scope: 只移除目标关系，其他归属保留。

## backend--comment

### Requirement: 评论以目标和作者持久化

#### Scenario: 保存真实作者

  - Test/check:
    - [x] `AnnotationMysqlTest.java::commentsRemainReadableAndHaveNoDeletionEndpointForAnyRole`
  - Assertion scope: creatorId 为真实作者，原文保留。

#### Scenario: 非法输入

  - Test/check:
    - [x] `AnnotationMysqlTest.java::commentInputAndPermissionAndStablePagination`
  - Assertion scope: 空白/超长 400，权限 403。

### Requirement: 评论权限继承目标查看且评论不可删除

#### Scenario: 只读目标仍可讨论

  - Test/check:
    - [x] `AnnotationMysqlTest.java::historicalAndClosedTargetsAllowCommentsButNotTags`
  - Assertion scope: 历史/关闭目标可评论，不可打标签。

### Requirement: 评论接口分页且不扩大目标可见范围

#### Scenario: 同号不同目标

  - Test/check:
    - [x] `AnnotationMysqlTest.java::identicalNumericTaskAndJournalIdsHaveSeparateCommentThreads`
  - Assertion scope: 任务/日志同号评论隔离。

## backend--daily-item

### Requirement: 时间范围读取

#### Scenario: 左闭右开边界

  - Test/check:
    - [x] `DailyItemRangeSqliteTest.java::rangeReadsClosedStartAndOpenEnd`
  - Assertion scope: 起点计入，终点归下一区间。

#### Scenario: 缺少或倒置的边界被拒绝

  - Test/check:
    - [x] `DailyItemServiceTest.java::listRejectsEqualBounds`
    - [x] `DailyItemServiceTest.java::listRejectsInvalidRangeAndScopesToActor`
  - Assertion scope: from==to/缺失/逆序 400。

### Requirement: 创建与时间输入

#### Scenario: 创建跨天事项

  - Test/check:
    - [x] `DailyItemServiceTest.java::createStoresEndAndRejectsReversedRange`
  - Assertion scope: 跨天结束保存，逆序拒绝。

#### Scenario: 内容为空或超长被拒绝

  - Test/check:
    - [x] `DailyItemServiceTest.java::createContentLengthBoundary`
  - Assertion scope: 空白/201 拒绝，200 接受。

#### Scenario: 时间缺少偏移或超过毫秒被拒绝

  - Test/check:
    - [x] `DailyItemServiceTest.java::createRejectsNullRequestAndSubMillisecondPrecision`
    - [x] `DailyItemApiTest.java::createRejectsTimeWithoutOffsetOrExcessPrecision`
  - Assertion scope: null/亚毫秒 400。
  - Coverage note: The API test checks both invalid formats return 400 VALIDATION_FAILED and the service has no interaction.

### Requirement: 逻辑删除

#### Scenario: 删除后不再出现在范围读取

  - Test/check:
    - [x] `DailyItemMysqlTest.java::deleteKeepsPhysicalRowAndHidesFromRange`
    - [x] `DailyItemServiceTest.java::deleteMarksDisabledAndRefreshesUpdatedAt`
  - Assertion scope: 逻辑删除保留物理行并刷新 updatedAt；范围读取不再返回；重复删除返回 404。

#### Scenario: 重复删除返回不存在

  - Test/check:
    - [x] `DailyItemMysqlTest.java::deleteKeepsPhysicalRowAndHidesFromRange`
    - [x] `DailyItemServiceTest.java::deletingMissingOrAlreadyDeletedItemReturnsNotFound`
    - [x] `DailyItemServiceTest.java::deleteRejectsBoundaryIdsAsNotFound`
  - Assertion scope: 不存在/已删除/已停用物理行重复删除均返回 404。

## backend--holiday-calendar

### Requirement: 节假日日历提供来源无关的公共查询

#### Scenario: 国庆放假与补班

  - Test/check:
    - [x] `HolidayCalendarFallbackSnapshotTest.java::fallbackConnectsToServiceWithoutFabricatingOrdinaryDays`
  - Assertion scope: 2026-10-01 为 HOLIDAY_REST/国庆节、2026-10-10 为 MAKEUP_WORK/国庆节补班；不按星期推断。

#### Scenario: 普通日期和未知日期

  - Test/check:
    - [x] `HolidayCalendarServiceTest.java::normalWorkdaysAndWeekendsAreDerivedOnlyInsideExplicitCoverage`
    - [x] `HolidayCalendarServiceTest.java::outsideCoverageIsUnknownNotWeekend`
  - Assertion scope: 覆盖内普通工作日/周末按星期分类；覆盖外返回 BEFORE/AFTER_COVERAGE 的 UNKNOWN，不伪装普通日。

#### Scenario: 跨年和公告年度

  - Test/check:
    - [x] `HolidayCalendarServiceTest.java::rangeIsLeftClosedRightOpenAndCrossesYear`
    - [x] `HolidayCnRemoteSourceTest.java::normalLoadUsesNewerYearForTypeConflictAndBoundedRequests`
    - [x] `HolidayCnRemoteSourceTest.java::newerYearWinsNameConflictForSameType`
  - Assertion scope: 跨年范围按日期排序；holiday-cn 跨年度同日类型或名称冲突采用较新年度文件；每次加载按年度固定请求。

### Requirement: 来源可替换并披露数据可靠性

#### Scenario: 来源异常与快照保全

  - Test/check:
    - [x] `HolidayCalendarServiceTest.java::refreshFailureKeepsLastGoodSnapshot`
    - [x] `HolidayCalendarServiceTest.java::refreshInvalidSourceDirectlyPublishesErrorWithoutSnapshot`
    - [x] `HolidayCalendarServiceTest.java::staleSnapshotRequiresExplicitOptIn`
    - [x] `HolidayRemoteRefreshTest.java::refreshFailureRetainsLastSuccessfulSnapshotsAndExposesError`
    - [x] `HolidayCnRemoteSourceTest.java::requiredYearFailuresAreSourceErrorsAndDoNotPublishPartialData`
    - [x] `HolidayCalendarRemoteSourceTest.java::missingOrFailedYearIsASourceError`
  - Assertion scope: 坏数据/网络失败保留最后良好快照并记录错误；远程适配器整份失败不发布部分数据；过期快照日期 UNKNOWN(STALE_SNAPSHOT)，需显式 ALLOW_STALE，刷新后恢复。
  - Coverage note: 网络超时由注入替身抛 `SOURCE_UNAVAILABLE` 覆盖，不使用真实外网。

#### Scenario: 发布前的未来年度

  - Test/check:
    - [x] `HolidayCalendarFallbackSnapshotTest.java::fallbackConnectsToServiceWithoutFabricatingOrdinaryDays`
    - [x] `HolidayCalendarServiceTest.java::outsideCoverageIsUnknownNotWeekend`
    - [x] `HolidayCnRemoteSourceTest.java::unpublishedNextYearCapsCoverageAtDecemberFirst`
  - Assertion scope: 2027-12-01 与 2028-01-01 无可信覆盖时返回 Unknown；覆盖外返回 BEFORE/AFTER_COVERAGE 原因，不伪造普通日；holiday-cn 次年文件 404 时只截止到当前年 12-01。
  - Coverage note: 未单独断言年度未支持原因码。

#### Scenario: 自动获取、后台刷新和查询隔离

  - Test/check:
    - [x] `HolidayRemoteWiringTest.java::remoteConfigStartsFromBootstrapThenRefreshesOrRetainsSafely`
    - [x] `HolidayRemoteWiringTest.java::refreshRecalculatesYearWindowAfterBusinessYearRollover`
    - [x] `HolidayRemoteRefreshTest.java::normalQueriesUseLoadedDataAndRefreshUpdatesWithoutPerDateRequests`
    - [x] `HolidaySourceYearsTest.java::resolvesEveryYearFromSourceEarliestThroughCurrentYear`
    - [x] `HolidaySourceYearsTest.java::recalculatesAcrossBusinessYearBoundary`
    - [x] `HolidaySourceYearsTest.java::doesNotApplyAnArtificialFiftyYearCap`
  - Assertion scope: 启动使用本地基线，HTTP 替身零请求；后台刷新从来源最早年份到当前业务年份按年请求并更新，跨年后自动纳入新年份和次年探测；查询不增加请求；连续刷新只增加一轮年度请求；不设人为 50 年上限。

#### Scenario: 公共接口返回未知日期

  - Test/check:
    - [x] `HolidayCalendarApiTest.java::makeupWeekendAndUnknownAreReportedTruthfully`
    - [x] `HolidayCalendarApiTest.java::uncoveredWeekendIsUnknown`
  - Assertion scope: 公共 HTTP 区间响应中 2026-10-12 与 2026-10-17 为 UNKNOWN；同区间补班/周末日期仍返回真实类型，不把缺失解释为工作日或节假日。

### Requirement: 备选来源的降级可审计

#### Scenario: 双来源均不可用

  - Test/check:
    - [x] `HolidayCalendarFallbackServiceTest.java::refreshPlanBothUnavailableDirectlyPublishesErrorState`
  - Assertion scope: 所有日期 UNKNOWN，degradation 空。

#### Scenario: 主来源恢复

  - Test/check:
    - [x] `HolidayCalendarFallbackServiceTest.java::primaryRecoveryClearsRangeDiagnosticsAndLogsStateChange`
  - Assertion scope: 回主源，diagnostics 清空。

## backend--ai-report

### Requirement: AI 分析报告以用户加日期为粒度

#### Scenario: 当天首次分析

  - Test/check:
    - [x] `InsightServiceTest.java::validOutputIsWritten`
  - Assertion scope: 一报告一模型调用，AVAILABLE。

### Requirement: 报告内容经校验后整体写入

#### Scenario: 不合格输出不写入

  - Test/check:
    - [x] `InsightServiceTest.java::invalidOutputIsNotPersisted`
  - Assertion scope: 非法输出 502/FAILED，报告 0 份。

### Requirement: 最近生成尝试独立持久化

#### Scenario: 较早尝试晚到不覆盖较新状态

  - Test/check:
    - [x] `InsightServiceTest.java::ticketPathOlderTicketCannotOverwriteNewerAttempt`
  - Assertion scope: 旧 ticket 不把新尝试改成 SUCCEEDED。

### Requirement: 仅本人当日最近失败可重试

#### Scenario: 本人当日失败可重试

  - Test/check:
    - [x] `InsightServiceTest.java::retryFromCurrentJournalSucceeds`
  - Assertion scope: 只入队，后台成功后可读。

#### Scenario: 重试遇到过期原文

  - Test/check:
    - [x] `InsightServiceTest.java::retryWithoutCurrentJournalIsRejected`
  - Assertion scope: STATE_CONFLICT/NO_CONTENT。

## backend--admin-audit-log

### Requirement: 系统日志记录成功与失败的业务写入

#### Scenario: 创建失败不伪造目标 id

  - Test/check:
    - [x] `AuditFailureMysqlTest.java::failedCreateUsesNullTargetIdWithoutFabrication`
  - Assertion scope: 创建失败 target_id 为空。

### Requirement: 成功同事务、失败回滚后独立事务

#### Scenario: 失败记录独立事务

  - Test/check:
    - [x] `AuditFailureMysqlTest.java::failureAuditUsesIndependentTransactionAfterRollback`
  - Assertion scope: 业务回滚后失败审计仍落库。

#### Scenario: 失败审计不可用不覆盖原错误

  - Test/check:
    - [x] `AuditFailureMysqlTest.java::failureAuditFailurePreservesOriginalHttpError`
  - Assertion scope: 原 HTTP 错误保留。

#### Scenario: 一次请求一个终态

  - Test/check:
    - [x] `AuditFailureMysqlTest.java::oneRequestHasSingleTerminalAudit`
  - Assertion scope: 单请求单终态。

### Requirement: 系统日志查询仅管理员可读并稳定分页

#### Scenario: 非管理员查询

  - Test/check:
    - [x] `AuthenticationPermissionAuditBoundaryTest.java::auditPageRejectsNonAdminBeforeReadingRows`
  - Assertion scope: FORBIDDEN，不读仓储。

### Requirement: 系统日志提供最近52周按业务日聚合统计

#### Scenario: 统计查询失败不冒充空

  - Test/check:
    - [x] `AuthenticationPermissionAuditBoundaryTest.java::auditStatsPropagatesQueryFailure`
  - Assertion scope: 异常传播，不返回全零。

## standard--backend-api-contract

### Requirement: 分页读取使用统一参数与结果

#### Scenario: 合法页大小边界

  - Test/check:
    - [x] `CoreInputPartitionTest.java::pagingLowerBoundary`
    - [x] `CoreInputPartitionTest.java::pagingUpperBoundary`
  - Assertion scope: page=0/size=1 与 size=100 接受。

### Requirement: 时刻使用显式偏移输入与 UTC Z 毫秒输出

#### Scenario: 超过毫秒精度被拒绝

  - Test/check:
    - [x] `BusinessTimePartitionTest.java::precisionSubMillisecondRejected`
  - Assertion scope: 1ns 超精度 VALIDATION_FAILED(start)。

#### Scenario: 带偏移输入归一为 UTC

  - Test/check:
    - [x] `BusinessTimePartitionTest.java::parseInstantNormal`
    - [x] `BusinessTimePartitionTest.java::parseOffsetNormal`
    - [x] `TimeZoneProtocolTest.java::outputHasFixedMillis`
    - [x] `TaskApiTest.java::successUsesUnifiedEnvelope`
  - Assertion scope: 带空白/偏移解析为同一瞬时。
  - Coverage note: The protocol test checks fixed UTC Z/millisecond formatting. The task API test posts an offset input and checks serialization of a mocked service response; it does not prove the input reaches that response unchanged.

#### Scenario: 缺少偏移被拒绝

  - Test/check:
    - [x] `BusinessTimePartitionTest.java::parseOffsetMissingRejected`
  - Assertion scope: 缺偏移 IllegalArgumentException。
