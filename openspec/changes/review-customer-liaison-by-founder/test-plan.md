# Test Plan

<!-- 映射说明：本变更为规划态。待建测试一律未勾选 [ ]；行为未变且断言已核对的既有测试引用具体 locator 并勾选 [X]。
     Java 测试定位用英文方法名（仓库英文方法名 + 中文 @DisplayName 约定），Dart 测试定位用中文 test 名（test() 首参即描述）。
     Coverage note：凡 [ ] 行均为尚未创建或尚未迁移完成的测试/断言，只登记计划 locator 和覆盖范围，不代表已运行或通过。 -->

## backend--customer-liaison

### Requirement: 可查看客户的人员新增对接记录

#### Scenario: 有效关联人员新增并读取

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/CustomerLiaisonTest/CustomerLiaisonMysqlTest.java::createByNonFounderEntersPendingAndPublishesRequest`
  - [ ] `pandora_server/src/com/pandora/server/tests/CustomerLiaisonTest/CustomerLiaisonHttpTest.java::createByNonFounderPendingAndHiddenFromOthers`
  - [X] `pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationPushTest.java::customerLiaisonRequestPushesSavedRecipients`
- Assertion scope: 有效关联员工新增后记录 status=PENDING、reviewerUserId/reviewedAt 为空；作者与创始人可读，另一关联人员不可见；发布一条 CUSTOMER_LIAISON_REQUESTED 给全部合资格创始人，after-commit 按实际保存收件人每人一次；仅一条 CUSTOMER_LIAISON_CREATE 审计。
- Coverage note: 前两个测试未创建；`NotificationPushTest` 为待新增文件，专项断言三事件 after-commit，不能以关系测试替代。

#### Scenario: 创始人新增按免审查通过

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/CustomerLiaisonTest/CustomerLiaisonMysqlTest.java::createByFounderSelfReviewApprovedImmediately`
  - [ ] `pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationPushTest.java::founderSelfReviewDoesNotPublishOrPush`
- Assertion scope: 创始人新增后记录 status=APPROVED、reviewerUserId=作者本人、reviewedAt 非空且不是用户填写的 liaisonAt、reviewComment 为空；不产生 CUSTOMER_LIAISON_REQUESTED 或结果通知，不建立任何收件关系，不推送；所有有客户查看权者可读；仅一条 CUSTOMER_LIAISON_CREATE 审计，其 after 快照含 status/reviewerUserId/reviewedAt，且没有 CUSTOMER_LIAISON_REVIEW。
- Coverage note: 测试未创建；需与旧 `createPersistsAndEchoes` 区分，不能只断言创建成功，也不能把免审查写成 reviewer 为空或第二条审核审计。

#### Scenario: 失权拒绝与认证作者

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/CustomerLiaisonTest/CustomerLiaisonHttpTest.java::createLiaisonContract`
- Assertion scope: 无授权/撤销后提交拒绝且不新增；客户端作者或记录标识无法覆盖认证作者和服务端标识。该测试既有「成功回显六字段」精确断言需扩展为九字段（id/customerId/authorUserId/authorName/liaisonAt/content/status/reviewerUserId/reviewedAt，reviewComment 非空时出现），故标记待修改。
- Coverage note: 既有测试存在但断言未迁移，故 [ ]；不能把「六字段」旧断言当作已覆盖新合同。

#### Scenario: 正文与时间校验

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/CustomerLiaisonTest/CustomerLiaisonHttpTest.java::createLiaisonContract`
  - [X] `pandora_server/src/com/pandora/server/tests/CustomerLiaisonTest/CustomerLiaisonMysqlTest.java::createPersistsAndEchoes`
- Assertion scope: 空白/超 4000 码点/liaisonAt 缺失或非有效时刻返回 VALIDATION_FAILED 并定位字段、整条不写；合法多行与 4000 码点正文完整保存。`createLiaisonContract` 的六字段成功断言需扩展；`createPersistsAndEchoes` 无精确列/字段集断言，但其创始人创建后的期望需补 status=APPROVED、reviewerUserId=创始人、reviewedAt 非空，员工创建后的期望需补 status=PENDING、reviewer/reviewedAt 为空。
- Coverage note: 两测试均需修改，未修改前 [ ] 不确认；不要宣称 `createPersistsAndEchoes` 已有六字段/五列断言（实际没有）。

### Requirement: 对接记录读取沿用客户详情授权

#### Scenario: 创始人与普通关联读取

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/CustomerLiaisonTest/CustomerLiaisonMysqlTest.java::founderAndRelatedEmployeeReadByStatus`
- Assertion scope: 创始人读全状态；管理员只读其有效关联客户的 APPROVED 及本人 PENDING/REJECTED；不因管理范围/层级/审核资格/书写身份扩大（状态过滤为新增，需新断言）。
- Coverage note: 测试未创建；既有 `founderAndRelatedEmployeeRead` 只覆盖无状态读取，不能替代本场景。

#### Scenario: 授权撤销或到期即时拒绝

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/CustomerLiaisonTest/CustomerLiaisonHttpTest.java::revokedGrantIsRejectedImmediately`
- Assertion scope: 撤销/到期后读取按客户详情失权语义拒绝，不返回记录/总数/摘要，清理任务是否运行不影响结果，作者身份不放行（行为未变，沿用既有断言；其 JDBC insert 省略 status，靠 V67.1 的 DEFAULT 'APPROVED' 仍成立）。

#### Scenario: 越权与不存在不泄露

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/CustomerLiaisonTest/CustomerLiaisonHttpTest.java::unrelatedAndMissingCustomerDoNotLeak`
- Assertion scope: 无关联员工在查客户前被拒；创始人请求不存在客户得不存在错误；不泄露客户存在性/隐藏名称/跨客户条目（行为未变，沿用既有断言）。

#### Scenario: 作者身份不授予额外权限

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/CustomerLiaisonTest/CustomerLiaisonHttpTest.java::founderAndRelatedEmployeeRead`
- Assertion scope: 书写人无有效 customer_user 且非 mng 时读取仍按客户详情语义拒绝，不返回记录/总数/摘要，待审作者身份不放行。该测试既有字段断言（customerId/authorUserId/authorName）需扩展为新字段集，故标记待修改。
- Coverage note: 既有测试存在但精确字段断言未迁移，故 [ ]；除权限拒绝外还要确认新增 status/reviewer/reviewComment 投影。

### Requirement: 对接记录最小字段与稳定排序

#### Scenario: 最小字段往返

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/CustomerLiaisonTest/CustomerLiaisonMysqlTest.java::minimalFieldsRoundTrip`
  - [ ] `pandora_server/src/com/pandora/server/tests/CustomerLiaisonTest/CustomerLiaisonMysqlTest.java::minimalFieldsWithReviewStateRoundTrip`
- Assertion scope: 响应含 id/customerId/authorUserId/authorName/liaisonAt/content/status/reviewerUserId/reviewedAt（reviewComment 有值才出现）；待审记录 reviewer 字段空；创始人免审查记录 reviewerUserId=作者、reviewedAt 非空；显式审核后为审核人与时刻；历史迁移行允许 APPROVED 且 reviewer 字段空；无作者姓名快照/附件/历史/通知/createdAt 等列。
- Coverage note: `minimalFieldsWithReviewStateRoundTrip` 未创建；`minimalFieldsRoundTrip` 现有精确六字段/五列断言必须扩展为九字段/九列（响应另有条件出现的 reviewComment）后才可通过，故 [ ]。

#### Scenario: 作者投影与历史可见性

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/CustomerLiaisonTest/CustomerLiaisonMysqlTest.java::minimalFieldsRoundTrip`
- Assertion scope: 离职作者仍显示姓名、历史不过滤；空白名回退 authorUserId；姓名变化即时反映，不读快照、不逐条查用户。该测试既有「五列/六字段」精确断言（`id,customer_id,author_user_id,liaison_at,content` 与六字段 projection）需扩展为新字段集，故标记待修改。
- Coverage note: 既有测试存在但精确字段/列断言未迁移，故 [ ]；旧测试的插入省略 status，迁移后应依赖 DEFAULT 'APPROVED'，不应改写成硬编码历史状态。

#### Scenario: 同毫秒排序

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/CustomerLiaisonTest/CustomerLiaisonMysqlTest.java::sameMillisecondOrderAndCrossPageStability`
- Assertion scope: 同 liaisonAt 按 id DESC 稳定排序，翻页不重不漏（行为未变，沿用既有断言；insert 省略 status 依赖 V67.1 默认值）。

#### Scenario: 正文完整返回

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/CustomerLiaisonTest/CustomerLiaisonMysqlTest.java::fullContentAndDatabaseBoundaries`
- Assertion scope: 近 4000 码点含换行正文完整返回，不截断、不转义 HTML（行为未变，沿用既有断言；`ck_liaison_content` 仍保留）。

#### Scenario: 迁移回填与状态约束

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/CustomerTest/CustomerFoundationMigrationMysqlTest.java::V67_1BackfillsLiaisonStatusApprovedAndEnforcesCheck`
- Assertion scope: 真实 MySQL/Flyway 迁移后既有 `liaison` 行 status 回填 APPROVED、reviewer_user_id/reviewed_at 为空；迁移/测试兼容路径直接 JDBC 插入省略 status 落默认 APPROVED（不代表 API 创建可跳过审核）；非法 status 被 `ck_liaison_status` CHECK 拒绝；列 `status` 为 NOT NULL DEFAULT 'APPROVED'，且 V40/V54 的现有插入 fixture 不因新列失败。
- Coverage note: 测试未创建；需同时断言列默认值、历史回填、CHECK 名称与非法值拒绝，不能只断言迁移成功。

### Requirement: 客户对接记录只读分页

#### Scenario: 分页与排序

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/CustomerLiaisonTest/CustomerLiaisonHttpTest.java::pagingOrderingAndParameterBounds`
- Assertion scope: 21 条本人可见记录分两页，每页≤20，顺序 liaisonAt DESC、id DESC，total=21、last 正确，每项保留 authorUserId/authorName，且 items 的 reviewComment 与单条读取同源、仅非空时出现；该测试现有精确六字段 property set 断言需扩展为九字段加条件 reviewComment，故不能继续勾选。
- Coverage note: 既有测试分页行为仍适用，但精确字段断言未迁移，故 [ ]；不要以「分页未变」掩盖精确字段集变化。

#### Scenario: 空集合与末页

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/CustomerLiaisonTest/CustomerLiaisonHttpTest.java::emptyAndBeyondLastPage`
- Assertion scope: 无可见记录或 page*size≥total 返回空 items、回显 page/size、total/last 正确，不返回他人可见状态记录（行为未变，沿用既有断言；该测试没有精确字段集断言）。

#### Scenario: 只读查询

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/CustomerLiaisonTest/CustomerLiaisonMysqlTest.java::successfulEmptyFailedAndRetriedReadsDoNotWrite`
- Assertion scope: 读取成功/失败/重复不新增修改删除任何行，不补建授权/客户关系，失败可重试无部分数据（行为未变，沿用既有断言）。

#### Scenario: 状态可见过滤同源

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/CustomerLiaisonTest/CustomerLiaisonMysqlTest.java::statusVisibilityFilterSameSource`
- Assertion scope: 创始人读全三类；作者读 APPROVED 及本人 PENDING/REJECTED；他人只读 APPROVED；total 与 items 同源，不泄漏他人待审/驳回记录或总数；COUNT 与分页使用同一「客户授权 ∧ 状态可见」谓词。
- Coverage note: 测试未创建；需直接断言 count 与 items，不能仅靠 HTTP total 推断。

### Requirement: 创始人审核对接记录

#### Scenario: 创始人接受与驳回

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/CustomerLiaisonTest/CustomerLiaisonMysqlTest.java::founderAcceptAndReject`
  - [ ] `pandora_server/src/com/pandora/server/tests/CustomerLiaisonTest/CustomerLiaisonHttpTest.java::reviewContract`
  - [X] `pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationPushTest.java::customerLiaisonResultPushesAuthorOnly`
  - [X] `pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationPushTest.java::customerLiaisonRollbackReplayRefreshDoesNotPush`
- Assertion scope: 创始人显式审核员工新增的 PENDING 记录，ACCEPT/REJECT 转 APPROVED/REJECTED 并写 reviewerUserId/reviewedAt（可选 reviewComment 经 trim、空存 NULL、最长 2000 码点）；请求通知结案、作者收到结果通知，after-commit 只按实际作者收件人推送一次；回滚/重放/关系刷新不推送；仅一条 CUSTOMER_LIAISON_REVIEW 成功审计；免审查记录不进入该端点。
- Coverage note: 两测试均未创建；`NotificationPushTest` 专项覆盖结果推送/不推，不得以关系测试替代。HttpTest 需额外断言 reviewComment 为 null 时响应键不存在（`@JsonInclude(NON_NULL)`），并在传空串时落 NULL。

#### Scenario: 非创始人被拒

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/CustomerLiaisonTest/CustomerLiaisonHttpTest.java::reviewByNonFounderForbidden`
- Assertion scope: 管理员/员工/仅查看者返回 FORBIDDEN，状态/通知不变，沿既有失败审计追加一条 success=false 的 CUSTOMER_LIAISON_REVIEW，不泄露记录存在性。
- Coverage note: 测试未创建；失败审计逐请求追加，不能合并为一条。

#### Scenario: 重复与并发审核至多一次

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/CustomerLiaisonTest/CustomerLiaisonMysqlTest.java::duplicateAndConcurrentReviewAtMostOnce`
- Assertion scope: 至多一次成功、成功审计至多一条，不重复结案/结果通知；每个失败请求仍追加 success=false 失败审计，状态唯一；创始人免审查产生的 APPROVED 记录再次提交审核按 STATE_CONFLICT 处理，不新增 CUSTOMER_LIAISON_REVIEW。
- Coverage note: 测试未创建；需真实并发/行锁验证，不能只测顺序重复；免审查记录不可再次审核需额外断言。

#### Scenario: 跨客户记录标识不审核

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/CustomerLiaisonTest/CustomerLiaisonHttpTest.java::reviewCrossCustomerLiaisonIdIsNotFound`
- Assertion scope: 创始人以客户 A 路径提交客户 B 存在且待审的记录 id，review 返回不存在/不泄露错误且响应不含 B 记录内容；B 记录 status 仍为 PENDING，notification/notification_user 无新增/删除/读态变化，business_audit_log 无 CUSTOMER_LIAISON_REVIEW 成功或失败记录。
- Coverage note: 测试未创建；必须直接断言路径 id 与 `liaison.customer_id` 的等值绑定，不能只断言客户 A 的查看/管理权限。

#### Scenario: 作者撤权不再收结果

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/CustomerLiaisonTest/CustomerLiaisonMysqlTest.java::authorRevokedReceivesNoResult`
- Assertion scope: 作者待审期间失权后创始人审核，状态与审计正常写，作者不建结果收件关系、不收结果通知，历史请求关系保留不授当前权。
- Coverage note: 测试未创建；需同时断言 notification_user 无新行与读取被排除。

### Requirement: 对接记录单条读取定位

#### Scenario: 单条定位与状态可见

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/CustomerLiaisonTest/CustomerLiaisonHttpTest.java::singleReadLocateAndStatusVisibility`
- Assertion scope: 创始人得任意记录、作者得本人待审/拒绝记录、他人按状态可见性拒绝；返回字段与列表元素一致（九字段加条件 reviewComment）。
- Coverage note: 测试未创建；字段集必须与列表同源，不能只断言 id。

#### Scenario: 越权或不存在不泄露

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/CustomerLiaisonTest/CustomerLiaisonHttpTest.java::singleReadUnauthorizedOrMissingNoLeak`
- Assertion scope: 无关联人员按客户详情语义拒绝、不存在记录得不存在错误，不泄露记录存在性或隐藏内容；只读不写库。
- Coverage note: 测试未创建；需覆盖无关联与不存在两种拒绝路径；跨客户路径绑定由下一场景单独断言。

#### Scenario: 跨客户记录标识按不存在处理

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/CustomerLiaisonTest/CustomerLiaisonHttpTest.java::singleReadCrossCustomerLiaisonIdIsNotFound`
- Assertion scope: 有权读取客户 A 的人员请求 `GET /api/customers/A/liaisons/{B记录id}` 返回不存在错误；响应不含 B 记录 id/customerId/authorUserId/authorName/liaisonAt/content/status/reviewer 字段，也不泄露 B 客户存在性；请求不写 liaison/customer_user/customer。
- Coverage note: 测试未创建；必须断言 `liaison.customer_id` 与路径 A 的等值绑定，而非仅校验客户 A 的查看权。

## backend--notification

### Requirement: 任务审核与查看型事件具有明确分类

#### Scenario: 请求与结果配对

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/NotificationTest/CustomerLiaisonReviewNotificationTest.java::liaisonRequestResultPairing`
  - [ ] `pandora_server/src/com/pandora/server/tests/NotificationTest/CustomerLiaisonReviewNotificationTest.java::liaisonRequestFactoryStateAndResultProcessor`
- Assertion scope: 对接新增产生一条 CUSTOMER_LIAISON_REQUESTED（resolutionState=OPEN、requestNotificationId=null）；审核后结案并产生一条 APPROVED/REJECTED（NOT_REQUIRED、requestNotificationId 指向请求、recordProcessor 写真实处理人/时间/结果）；不套任务审核/验收/交接轮次。
- Coverage note: 两测试均未创建；request/result specialized factory 测试需直接断言不存在可写的 `requestNotificationId` setter，请求事件由工厂置 OPEN、结果事件置 NOT_REQUIRED 并引用请求，且结果事件不会被 `resolve()` 当作开放请求。

#### Scenario: 结果无需再次处理

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/NotificationTest/CustomerLiaisonReviewNotificationTest.java::liaisonResultNeedsNoProcessing`
- Assertion scope: 打开通过/驳回结果可读并访问可见客户，无同意/驳回动作；canProcess=false。
- Coverage note: 测试未创建。

#### Scenario: 通知 CHECK 容纳 CUSTOMER_LIAISON 目标与事件

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationMigrationMysqlTest.java::V67_1AllowsCustomerLiaisonNotificationTargetAndEvents`
- Assertion scope: 真实 MySQL 迁移后 V67.1 重建 V40/V54 的 `ck_notification_type`/`ck_notification_event`/`ck_notification_target_event`；合法插入 CUSTOMER_LIAISON 目标配 REQUESTED/APPROVED/REJECTED 与 TASK/JOURNAL 历史组合；非法插入 `(TASK, CUSTOMER_LIAISON_REQUESTED)`、`(TASK, CUSTOMER_LIAISON_APPROVED)` 及 CUSTOMER_LIAISON 配任务事件必须被 CHECK 拒绝，证明 TASK 分支是任务事件显式全集而非 `event_type <> JOURNAL_COMMENT_CREATED`。
- Coverage note: 测试未创建；必须插入合法三事件与非法跨目标组合，不能只检查约束名称存在。

### Requirement: 接收规则复用权威权限与关系事实

#### Scenario: 权限规则变化与候选完整性

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationDeliveryRulesTest.java::customerEditEligibilityChangeAndCandidateIntegrity`
- Assertion scope: 客户编辑资格或查看资格变化后，新事件与读取按当前判断投递；历史事件保留读态，不被通知层复制的角色名单覆盖；修正刷新不补建客户对接请求。
- Coverage note: 测试未创建；需覆盖 `cust edit=mng` 变化，不应把创始人职位快照当作候选凭据。

#### Scenario: 四类事件分别细筛且不扩大查看权

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationDeliveryRulesTest.java::liaisonFineFilterWithoutViewExpansion`
- Assertion scope: 先逐人客户查看权判断（`TargetAccess.canView` 的 boolean 客户权限查询），通过者再按事件候选（请求→在职且 cust edit=mng 创始人，结果→作者且仍看权）；CUSTOMER_LIAISON 分支先于通用任务 request 分支；仅有查看权者不因可见收到请求，失权/离职候选不进入集合。
- Coverage note: 测试未创建；`TargetAccess` 新增 `CustomerLiaisonRepository`（用 `liaisonId` 反查 customerId）与 `CustomerOperations`、`NotificationDeliveryRules` 新增 `CustomerLiaisonRepository`/客户事实依赖、`NotificationOperations` 新增 `CustomerLiaisonRepository`/`CustomerOperations` 会改变直接构造签名。需同步更新 `NotificationDeliveryRulesTest`（`new NotificationDeliveryRules(...)`）、`TagServiceTest`（6 处 `new TargetAccess(...)`）、`TaskHistoryMysqlTest` 的 `targetAccess` bean（约 line 1227）、`OrganizationTaskNotificationSqliteTest`、`InformationalNotificationTest`/`TaskAutomaticApprovalNotificationTest`/`TaskNotificationInboxContractTest`/`TaskNotificationServiceTest`（`new NotificationOperations(...)`）；`custEditMng` 使用专用 `CustomerOperations.canManage`（mng criterion），不能复用它处 `canEdit`。这些现有测试/bean 未补构造参数前无法编译，本场景 [ ] 断言也不能运行。

### Requirement: 通知组合筛选在分页前执行

#### Scenario: 未读与评论跨页组合

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationApiMysqlTest.java::filtersIntersectBeforePagingAndPendingUsesCurrentRights`
  - [ ] `pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationApiMysqlTest.java::customerLiaisonEventsClassifiedAsReview`
- Assertion scope: 既有评论跨页组合行为未变，沿用既有断言；新增测试断言 REVIEW 同时包含 `CUSTOMER_LIAISON_REQUESTED` 与 `CUSTOMER_LIAISON_APPROVED/REJECTED`，COMMENT/UPDATE 不包含，PENDING 只保留 OPEN 且 liaison status=PENDING 的请求。
- Coverage note: `customerLiaisonEventsClassifiedAsReview` 未创建；后端分类必须直接断言，不能只靠前端 `notification_repository` 测试。

#### Scenario: 当前处理权被撤销

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationApiMysqlTest.java::filtersIntersectBeforePagingAndPendingUsesCurrentRights`
- Assertion scope: 行为未变（处理权撤销降级段），沿用既有断言。

### Requirement: 客户对接审核通知投递与处理

#### Scenario: 创始人免审查通过不产生待审或结果通知

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/NotificationTest/CustomerLiaisonReviewNotificationTest.java::founderSelfReviewNoRequestOrResultNotification`
- Assertion scope: 创始人作为作者新增后记录直接 APPROVED、reviewerUserId=作者、reviewedAt 非空，不产生 CUSTOMER_LIAISON_REQUESTED 或 APPROVED/REJECTED 结果通知，不建立任何收件关系。
- Coverage note: 测试未创建；需断言 notification 与 notification_user 均无新行，不能把免审查描述成没有审核事实。

#### Scenario: 请求仅全部合资格创始人

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationDeliveryRulesTest.java::liaisonRequestOnlyAllEligibleFounders`
- Assertion scope: 员工新增后全部当前在职且 cust edit=mng 的创始人各建请求收件关系，作者/其他关联人员不因可见或书写身份收到，不广播。
- Coverage note: 测试未创建；需覆盖多名创始人、离职/失格创始人。

#### Scenario: 结果仅作者且按当前查看权

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationDeliveryRulesTest.java::liaisonResultOnlyAuthor`
- Assertion scope: 审核后仅作者（仍看权）建结果收件关系，其他关联人员不收；作者读取结果及共享处理信息。
- Coverage note: 测试未创建。

#### Scenario: 作者撤权不收结果

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/NotificationTest/CustomerLiaisonReviewNotificationTest.java::authorRevokedReceivesNoResult`
- Assertion scope: 作者失权后不建结果收件关系，历史请求关系保留但不进列表/未读/处理入口，不返回目标内容或处理详情。
- Coverage note: 测试未创建；与 backend--customer-liaison 同名测试分别覆盖通知侧与业务侧，不能互相替代。

#### Scenario: 普通详情可审不依赖通知关系

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/CustomerLiaisonTest/CustomerLiaisonMysqlTest.java::detailReviewSurvivesPersonalDelete`
- Assertion scope: 创始人个人删请求通知后仍从客户详情审核成功，状态与结果通知正确；个人删除不使详情审核入口失效。
- Coverage note: 测试未创建。

#### Scenario: 处理后请求仍可见但不可处理

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/NotificationTest/CustomerLiaisonReviewNotificationTest.java::processedRequestStillVisibleButNotProcessable`
- Assertion scope: 一名创始人处理后，另一名仍合资格创始人请求仍进列表/未读（按本人 readAt）、显示已处理结果，但 canProcess=false 不可再次处理。
- Coverage note: 测试未创建；需同时断言 `requestNotificationId` 共享处理事实与本人读态独立。

#### Scenario: 评论与标签不接受对接目标

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/TagTest/TagServiceTest.java::commentAndTagRejectLiaisonTarget`
  - [ ] `pandora_server/src/com/pandora/server/tests/CommentTest/CommentAppendOnlyContractTest.java::commentRejectsLiaisonTarget`
- Assertion scope: 以 CUSTOMER_LIAISON 作评论/标签目标被按 TASK/JOURNAL 合同拒绝，不写评论/标签关系、不把 liaison id 当任务/日志；`CommentService.relatedType()`/`TagService.auditTarget()` 的穷尽 switch 对 CUSTOMER_LIAISON 显式抛「目标类型不支持」，编译期不再接受；`TargetAccess.require/canEdit` 也不落到 Journal 分支。
- Coverage note: 两测试均未创建；`TagServiceTest` 直接 `new TargetAccess(...)` 的 6 处调用需在构造签名新增 `CustomerOperations` 后同步更新，否则测试先编译失败。

### Requirement: 客户对接审核请求不参与任务刷新

#### Scenario: 对接请求不随人事任务刷新补建

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationCorrectionServiceTest.java::customerLiaisonNotInTaskRequestRefreshScope`
- Assertion scope: `NotificationDeliveryCorrectionService.REQUEST_TYPES` 保持仅任务审核/验收/交接；开放 CUSTOMER_LIAISON_REQUESTED 不进入 refreshForUser/refreshForUsers/refreshOpenRequestsForCurrentEligible/refreshForTask 的补建范围；不产生新通知、不改历史关系/读态/个人删除/处理事实。
- Coverage note: 测试未创建；依据权威 `backend--notification` 的刷新范围仅为开放审核/验收/交接请求，客户对接请求不加入 TASK request refresh。

### Requirement: 客户对接审核通知沿用统一读取与筛选

#### Scenario: 读取按当前创始人资格过滤

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationApiMysqlTest.java::customerLiaisonRequestEligibilityReadFromCurrentFacts`
- Assertion scope: `InboxQuery` 使用 `viewAllCustomers`/`custEditMng`/`now` 在读取时重算：失去 cust edit=mng 或离职的创始人即使有历史关系也退出列表/total/未读/PENDING；发布时未建关系的当前合格创始人不因读取被补建；历史关系与 readAt 保留；`custEditMng` 由专用 `canManage`（edit=mng）填充，edit=stp 的用户不得成为请求候选。
- Coverage note: 测试未创建；需同时覆盖 count/page/unread 与 detail 的同一资格，且验证没有写入 notification_user。

#### Scenario: 列表与详情一致

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/NotificationTest/TaskNotificationInboxContractTest.java::liaisonNotificationListDetailConsistent`
  - [ ] `pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationApiMysqlTest.java::customerLiaisonEventsClassifiedAsReview`
  - [ ] `pandora_server/src/com/pandora/server/tests/NotificationTest/CustomerLiaisonReviewNotificationTest.java::liaisonDetailExposesCustomerIdAndTargetId`
  - [X] `pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationOpenApiContractTest.java::notificationDetailSnapshotDeclaresCustomerId`
- Assertion scope: REVIEW 分类同时覆盖 `CUSTOMER_LIAISON_REQUESTED` 及 `CUSTOMER_LIAISON_APPROVED/REJECTED` 结果事件；列表/total/详情一致，未读按本人 readAt 计算，详情成功仅本人首次已读时间写入；CUSTOMER_LIAISON 详情 `customerId == liaison.customer_id`、`targetId == liaison.id`，非 CUSTOMER_LIAISON 详情 `customerId == null`；两份 OpenAPI snapshot 的 NotificationDetail schema 均声明可空 customerId，生成 Flutter `NotificationDetail` 含同名字段。
- Coverage note: 测试均未创建；后端分类断言落在 `customerLiaisonEventsClassifiedAsReview`，详情标识落在 `liaisonDetailExposesCustomerIdAndTargetId`，OpenAPI 双快照落在 `notificationDetailSnapshotDeclaresCustomerId`；不能只保留前端分类测试。

#### Scenario: 目标客户无权时排除

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/NotificationTest/CustomerLiaisonReviewNotificationTest.java::targetCustomerUnauthorizedExcluded`
- Assertion scope: 失权后列表/total/未读排除该条，详情/标读按同一权限拒绝，不返回目标内容/处理详情/本人读态。
- Coverage note: 测试未创建；需覆盖历史收件关系仍在但当前客户查看权失效的情况。

## backend--admin-audit-log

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

## frontend--field-customer-detail

### Requirement: 客户详情新增对接记录

#### Scenario: 新增成功刷新列表

- Test/check:
  - [ ] `pandora_actions/test/field/customers/customer_liaison_status_test.dart::非创始人新增进入待审仅作者与创始人可见`
  - [ ] `pandora_actions/test/api_field/customer_api_repository_test.dart::客户对接响应解析状态与审核字段`
- Assertion scope: 员工提交合法正文不发送作者字段，成功后关表单读第一页，新记录以 PENDING 状态与真实作者展示在作者与创始人视图，另一关联人员视图不出现；投影解析 status/reviewerUserId/reviewedAt/reviewComment。
- Coverage note: 两测试均未创建；Dart `CustomerLiaison` record 扩展后，`customer_liaison_test.dart::_liaison`、`customer_api_repository_test.dart` JSON fixture、`customer_detail_page_test.dart`/`customer_navigation_test.dart`/`customer_visual_preview_test.dart`/`style_preview_support.dart` 的 fake 返回必须补四字段；`CustomerRepository` 新增单条读取/审核方法后，上述 fake 均需实现新方法，未迁移前旧测试不可编译。

#### Scenario: 创始人新增按免审查通过

- Test/check:
  - [ ] `pandora_actions/test/field/customers/customer_liaison_status_test.dart::创始人新增按免审查通过`
- Assertion scope: 创始人提交合法正文不发送作者字段，成功后关表单读第一页，新记录以 APPROVED 状态、reviewerUserId=作者、reviewedAt 非空与真实作者展示在全部有客户查看权者视图，不出现待审操作。
- Coverage note: 测试未创建；fixture 迁移同上，免审查记录不能复用 reviewer 为空的旧 APPROVED fixture。

#### Scenario: 校验与失败保留

- Test/check:
  - [X] `pandora_actions/test/field/customers/customer_liaison_test.dart::新增对接：能查看客户者均可见入口、静态校验并成功刷新`
  - [X] `pandora_actions/test/field/customers/customer_liaison_test.dart::新增对接失败保留草稿并提示`
- Assertion scope: 行为未变（空白/超长正文前端拒绝、失败保留草稿），沿用既有断言。
- Coverage note: 断言不变，但 `CustomerLiaison` record 扩展后 `_liaison` fixture 必须补 status/reviewerUserId/reviewedAt/reviewComment，否则测试不能编译；fixture 迁移不算行为变化。

#### Scenario: 失权或切换隔离

- Test/check:
  - [X] `pandora_actions/test/field/customers/customer_liaison_test.dart::新增对接失权后关闭弹窗并标记权限失效`
  - [X] `pandora_actions/test/field/customers/customer_liaison_test.dart::新增对接同客户换账号后弹窗失效且迟到结果不污染`
- Assertion scope: 行为未变（失权关闭弹窗、切换账号隔离迟到结果），沿用既有断言。
- Coverage note: 断言不变，但引用同一 `_liaison` fixture，需同步补新字段；不新增第二套权限机制。

### Requirement: 对接记录状态展示与待审可见

#### Scenario: 状态与可见集合

- Test/check:
  - [ ] `pandora_actions/test/field/customers/customer_liaison_status_test.dart::状态与可见集合`
- Assertion scope: 创始人见全部记录及状态，普通关联人员只看到 APPROVED 与本人 PENDING/REJECTED，不出现他人待审/驳回或隐藏数量。
- Coverage note: 测试未创建；空状态/未知状态不能静默当 APPROVED。

#### Scenario: 新增进入待审后仅作者可见

- Test/check:
  - [ ] `pandora_actions/test/field/customers/customer_liaison_status_test.dart::新增进入待审后仅作者可见`
- Assertion scope: 员工提交后记录以 PENDING 出现在作者与创始人列表，另一关联人员列表不出现该记录。
- Coverage note: 测试未创建；需使用带状态字段的真实投影 fixture。

### Requirement: 创始人审核入口

#### Scenario: 创始人接受与驳回

- Test/check:
  - [ ] `pandora_actions/test/field/customers/customer_liaison_review_test.dart::创始人接受与驳回`
  - [ ] `pandora_actions/test/customer_api_contract_test.dart::客户对接单条读取与审核使用生成模型和路径`
- Assertion scope: 创始人对待审记录接受/驳回（可带可选理由），不发送作者/状态/reviewer 字段，成功后刷新列表；非创始人不见审核操作；契约测试走真实 Chopper/HTTP 传输边界，断言 `POST /api/customers/{customerId}/liaisons/{liaisonId}/review` 路径、`decision`/可选 `reviewComment` 请求体与生成模型响应解析。
- Coverage note: 两测试均未创建；理由为空时不发送键或发送 null 需与服务端 `reviewComment` 可选语义一致；契约测试同时覆盖生成客户端方法，不手写 URL 绕过 `CustomerRepository`。

#### Scenario: 失败保留与重复提交隔离

- Test/check:
  - [ ] `pandora_actions/test/field/customers/customer_liaison_review_test.dart::失败保留与重复提交隔离`
- Assertion scope: 失败/已处理/切客户时显示可重试或冲突提示并保留输入，忙时不重复提交，迟到结果不刷新到另一客户或新会话。
- Coverage note: 测试未创建。

## frontend--field-notification

### Requirement: 详情下方快捷进入当前合法目标

#### Scenario: 从审核请求进入处理

- Test/check:
  - [X] `pandora_actions/test/field/notifications/notification_processing_test.dart::开放审核请求前往处理先进入任务详情再显示既有审核动作`
  - [X] `pandora_actions/test/field/notifications/notification_task_request_test.dart::从当前审核请求同意时绑定原请求轮次并展示真实处理结果`
- Assertion scope: 行为未变（任务审核请求前往处理），沿用既有断言。

#### Scenario: 仅失去处理权

- Test/check:
  - [X] `pandora_actions/test/field/notifications/notification_processing_test.dart::仅失去处理权时按钮改为查看任务且目标页不显示审核动作`
  - [X] `pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationDeliveryMysqlTest.java::roleChangeBackfillsOpenRequestAndDerivedReadingFollowsEligibility`
- Assertion scope: 行为未变（失去处理权改查看任务、旧审核人移出集合），沿用既有断言。

#### Scenario: 客户对接请求进入处理

- Test/check:
  - [ ] `pandora_actions/test/field/notifications/notification_detail_test.dart::客户对接请求进入处理`
- Assertion scope: 创始人打开仍有效请求点前往处理进入客户详情审核区，通知详情无一键审核或绕过确认的隐藏动作。
- Coverage note: 测试未创建；该文件为新增测试文件（目录 `test/field/notifications` 已存在），需先用 customerId+liaisonId 单条定位再展示审核区。

#### Scenario: 客户对接结果进入查看客户

- Test/check:
  - [ ] `pandora_actions/test/field/notifications/notification_detail_test.dart::客户对接结果进入查看客户`
- Assertion scope: 作者打开通过/驳回结果进入客户详情查看对应记录，结果通知无审核动作。
- Coverage note: 测试未创建；与请求场景共用 Detail 解析，但按钮文案与落点不同。

### Requirement: 客户对接审核通知展示与分类

#### Scenario: 请求与结果分类展示

- Test/check:
  - [ ] `pandora_actions/test/field/notifications/notification_repository_test.dart::客户对接请求与结果分类`
- Assertion scope: 请求归 REVIEW 且显示待处理，通过/驳回显示结果通知，不出现同意/驳回按钮或虚假待处理；已处理未读灰色+红点。
- Coverage note: 测试未创建；`notification_repository.dart` 的 `request/informational/settled/stateLabel` 必须显式识别三事件，不能只靠事件字符串前缀猜测。

#### Scenario: 已处理未读仍计未读

- Test/check:
  - [ ] `pandora_actions/test/field/notifications/notification_repository_test.dart::已处理未读仍计未读`
- Assertion scope: 另一创始人处理后当前创始人未读仍显示灰色+红点，标读后仅去红点不恢复原色。
- Coverage note: 测试未创建；读态由本人 readAt 独立决定。

### Requirement: 客户对接通知定位历史记录

#### Scenario: 跳入不在第一页的旧记录

- Test/check:
  - [ ] `pandora_actions/test/field/notifications/notification_detail_test.dart::跳入不在第一页的旧记录`
  - [X] `pandora_actions/test/field/notifications/push/notification_push_tap_test.dart::客户对接通知owner不符丢弃不导航`
  - [ ] `pandora_actions/test/customer_api_contract_test.dart::客户对接单条读取与审核使用生成模型和路径`
  - [X] `pandora_actions/test/api_field/notification_api_repository_test.dart::通知详情解析customerId与targetId`
- Assertion scope: 通知对应记录不在第一页时，用 customerId+targetId(liaisonId) 请求 `GET /api/customers/{customerId}/liaisons/{liaisonId}` 定位展示，不依赖逐页扫描，也不只打开客户而漏掉目标；冷/热点击先校验 `ownerUserId` 与当前账号，不一致丢弃且不导航；契约测试断言生成方法路径、响应 CustomerLiaison 解析与 `customerId/targetId` 来源；解析测试断言 `NotificationItem.customerId` 来自 Detail，`targetId` 仍为 liaisonId。
- Coverage note: 三测试均未创建；`notificationItemFromJson` 必须解析 `customerId`，Detail 的 `targetId` 仍为 liaisonId；`CustomerRepository.loadCustomerLiaison` 及其 fake 需同步新增；EMAS payload 固定 `ownerUserId:notificationId`，冷/热启动先校验账号一致，Detail 重新拉取 customerId+targetId；账号不符丢弃不导航；不要求 snapshot 增加 customerId。

#### Scenario: 目标客户无权时收束

- Test/check:
  - [ ] `pandora_actions/test/field/notifications/notification_detail_test.dart::目标客户无权时收束`
- Assertion scope: 失权后打开/刷新或定位接口返回不可见，按服务端权限移除或拒绝，不展示目标内容/处理详情/本人读态，不恢复旧缓存。
- Coverage note: 测试未创建；不得用本地缓存或旧通知关系回退。
