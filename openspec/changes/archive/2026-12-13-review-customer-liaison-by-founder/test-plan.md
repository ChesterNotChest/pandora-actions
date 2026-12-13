# Test Plan

<!-- 映射说明：已核对的用例引用具体定位并勾选 [X]，覆盖缺口在各场景下单独记录。
     Java 测试定位用英文方法名（仓库英文方法名 + 中文 @DisplayName 约定），Dart 测试定位用中文 test 名（test() 首参即描述）。
     Coverage note：凡 [ ] 行均为尚未创建或尚未迁移完成的测试/断言，只登记计划 locator 和覆盖范围，不代表已运行或通过。 -->

## backend--customer-liaison

### Requirement: 可查看客户的人员新增对接记录

#### Scenario: 有效关联人员新增并读取

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/CustomerLiaisonTest/CustomerLiaisonReviewServiceTest.java::createByNonFounderEntersPendingAndPublishesRequest`
  - [X] `pandora_server/src/com/pandora/server/tests/CustomerLiaisonTest/CustomerLiaisonHttpTest.java::createLiaisonContract`
  - [X] `pandora_server/src/com/pandora/server/tests/CustomerLiaisonTest/CustomerLiaisonHttpTest.java::createByNonFounderPendingAndHiddenFromOthers`
  - [X] `pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationPushTest.java::customerLiaisonRequestPushesSavedRecipients`
- Assertion scope: 有效关联员工新增后记录 status=PENDING、reviewerUserId/reviewedAt 为空；作者与创始人可读，另一关联人员不可见；发布一条 CUSTOMER_LIAISON_REQUESTED 给全部合资格创始人，after-commit 按实际保存收件人每人一次；仅一条 CUSTOMER_LIAISON_CREATE 审计。
- Coverage note: HTTP 已验证员工创建的待审状态、空审核字段、作者与创始人可读、另一有权查看客户的员工列表 total 和 items 均为空，以及一条成功创建审计。真实提交后推送的完整资格与收件人集合仍待验证。

#### Scenario: 创始人新增按免审查通过

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/CustomerLiaisonTest/CustomerLiaisonReviewServiceTest.java::createByFounderSelfReviewApprovedImmediately`
  - [X] `pandora_server/src/com/pandora/server/tests/CustomerLiaisonTest/CustomerLiaisonMysqlTest.java::createPersistsAndEchoes`
  - [X] `pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationPushTest.java::founderSelfReviewDoesNotPublishOrPush`
- Assertion scope: 创始人新增后记录 status=APPROVED、reviewerUserId=作者本人、reviewedAt 非空且不是用户填写的 liaisonAt、reviewComment 为空；不产生 CUSTOMER_LIAISON_REQUESTED 或结果通知，不建立任何收件关系，不推送；所有有客户查看权者可读；仅一条 CUSTOMER_LIAISON_CREATE 审计，其 after 快照含 status/reviewerUserId/reviewedAt，且没有 CUSTOMER_LIAISON_REVIEW。
- Coverage note: 服务和 MySQL 用例验证自审状态、审核人及时刻、通知表无对应行及仅有一条创建审计；推送测试验证未调用通知或收件关系保存及推送。由其他有客户查看权的账号读取创始人新记录仍未由本组用例覆盖。

#### Scenario: 失权拒绝与认证作者

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/CustomerLiaisonTest/CustomerLiaisonHttpTest.java::createLiaisonContract`

- Assertion scope: 无授权或撤销后提交被拒绝，认证作者和服务端记录标识不受请求体伪造影响。创始人创建返回九字段，空审核理由键省略。
- Coverage note: 已核对当前 HTTP 合同断言。撤销后拒绝的数据库行数仍待独立检查。

#### Scenario: 正文与时间校验

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/CustomerLiaisonTest/CustomerLiaisonHttpTest.java::createLiaisonContract`
  - [X] `pandora_server/src/com/pandora/server/tests/CustomerLiaisonTest/CustomerLiaisonMysqlTest.java::createPersistsAndEchoes`

- Assertion scope: 空白或超长正文及无效或缺失时刻被拒绝，合法正文完整持久化。创始人和员工的状态及审核字段按当前创建规则回显。
- Coverage note: HTTP 与 MySQL 测试分别验证输入合同及持久化。仍待补齐错误码、任意非法时间输入、合法 4000 码点多行正文和逐项无写入断言。

### Requirement: 对接记录读取沿用客户详情授权

#### Scenario: 创始人与普通关联读取

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/CustomerLiaisonTest/CustomerLiaisonHttpTest.java::singleReadLocateAndStatusVisibility`
- Assertion scope: 创始人读全状态；管理员只读其有效关联客户的 APPROVED 及本人 PENDING/REJECTED；不因管理范围/层级/审核资格/书写身份扩大（状态过滤为新增，需新断言）。
- Coverage note: HTTP 测试覆盖创始人、作者、普通关联员工在待审、已驳回与已通过状态下的读取区别。分页过滤另由列表行为用例覆盖。管理员与层级权限的独立组合及创始人读取已通过记录未在此用例逐一验证。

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

- Assertion scope: 没有当前客户查看授权时，作者身份不提供额外读取权限。
- Coverage note: 现有 HTTP 用例覆盖无授权作者读取被拒绝。待审记录单条读取的失权分支仍需专项覆盖。

### Requirement: 对接记录最小字段与稳定排序

#### Scenario: 最小字段往返

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/CustomerLiaisonTest/CustomerLiaisonMysqlTest.java::minimalFieldsRoundTrip`
- Assertion scope: 响应含 id/customerId/authorUserId/authorName/liaisonAt/content/status/reviewerUserId/reviewedAt（reviewComment 有值才出现）；待审记录 reviewer 字段空；创始人免审查记录 reviewerUserId=作者、reviewedAt 非空；显式审核后为审核人与时刻；历史迁移行允许 APPROVED 且 reviewer 字段空；无作者姓名快照/附件/历史/通知/createdAt 等列。
- Coverage note: MySQL 已检查历史记录的九字段投影、九列和空审核字段。待审、自审及非空理由投影仍需集成覆盖。

#### Scenario: 作者投影与历史可见性

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/CustomerLiaisonTest/CustomerLiaisonMysqlTest.java::minimalFieldsRoundTrip`

- Assertion scope: 按当前作者信息投影姓名，历史已通过记录仍可读取。
- Coverage note: MySQL 的字段断言已更新为九列和当前投影。离职与姓名变化等行为另有现有用例，仍需确认是否纳入本场景映射。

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
  - [X] `pandora_server/src/com/pandora/server/tests/CustomerTest/CustomerFoundationMigrationMysqlTest.java::V67_1BackfillsLiaisonStatusApprovedAndEnforcesCheck`
- Assertion scope: 真实 MySQL/Flyway 迁移后既有 `liaison` 行 status 回填 APPROVED、reviewer_user_id/reviewed_at 为空；迁移/测试兼容路径直接 JDBC 插入省略 status 落默认 APPROVED（不代表 API 创建可跳过审核）；非法 status 被 `ck_liaison_status` CHECK 拒绝；列 `status` 为 NOT NULL DEFAULT 'APPROVED'，且 V40/V54 的现有插入 fixture 不因新列失败。
- Coverage note: 真实 MySQL 逐条验证历史回填、审核字段留空、保留原正文和作者、状态列非空及默认值、迁移后省略状态的写入，以及非法状态被指定 CHECK 拒绝。

### Requirement: 客户对接记录只读分页

#### Scenario: 分页与排序

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/CustomerLiaisonTest/CustomerLiaisonHttpTest.java::pagingOrderingAndParameterBounds`
- Assertion scope: 21 条本人可见记录分两页，每页≤20，顺序 liaisonAt DESC、id DESC，total=21、last 正确，每项保留 authorUserId/authorName，且 items 的 reviewComment 与单条读取同源、仅非空时出现；该测试现有精确六字段 property set 断言需扩展为九字段加条件 reviewComment，故不能继续勾选。
- Coverage note: 分页测试核对九个基础字段。带非空审核理由的分页投影仍需独立断言。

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
  - [X] `pandora_server/src/com/pandora/server/tests/CustomerLiaisonTest/CustomerLiaisonReviewServiceTest.java::statusVisibilityCountAndPageUseSamePredicate`
- Assertion scope: 创始人读全三类；作者读 APPROVED 及本人 PENDING/REJECTED；他人只读 APPROVED；total 与 items 同源，不泄漏他人待审/驳回记录或总数；COUNT 与分页使用同一「客户授权 ∧ 状态可见」谓词。
- Coverage note: 服务单测验证 count/page 使用同一过滤参数。真实数据库的跨页状态可见性仍需专项验证。

### Requirement: 创始人审核对接记录

#### Scenario: 创始人接受与驳回

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/CustomerLiaisonTest/CustomerLiaisonReviewServiceTest.java::founderAcceptAndReject`
  - [X] `pandora_server/src/com/pandora/server/tests/CustomerLiaisonTest/CustomerLiaisonReviewServiceTest.java::reviewCommentBlankBecomesNullAndTooLongRejected`
  - [X] `pandora_server/src/com/pandora/server/tests/CustomerLiaisonTest/CustomerLiaisonHttpTest.java::reviewContract`
  - [X] `pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationPushTest.java::customerLiaisonResultPushesAuthorOnly`
  - [X] `pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationPushTest.java::customerLiaisonRollbackReplayRefreshDoesNotPush`
- Assertion scope: 创始人显式审核员工新增的 PENDING 记录，ACCEPT/REJECT 转 APPROVED/REJECTED 并写 reviewerUserId/reviewedAt（可选 reviewComment 经 trim、空存 NULL、最长 2000 码点）；请求通知结案、作者收到结果通知，after-commit 只按实际作者收件人推送一次；回滚/重放/关系刷新不推送；仅一条 CUSTOMER_LIAISON_REVIEW 成功审计；免审查记录不进入该端点。
- Coverage note: HTTP 契约覆盖员工审核拒绝、创始人接受、空理由省略且落 NULL、审核后重复提交冲突。单条可见性 HTTP 用例覆盖驳回及理由回显。本审核契约未覆盖创始人自审入口重复处理或审计条数。驳回结果推送、重放与刷新仍有独立缺口。

#### Scenario: 非创始人被拒

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/CustomerLiaisonTest/CustomerLiaisonReviewServiceTest.java::nonFounderReviewIsRejectedAndAudited`
- Assertion scope: 管理员/员工/仅查看者返回 FORBIDDEN，状态/通知不变，沿既有失败审计追加一条 success=false 的 CUSTOMER_LIAISON_REVIEW，不泄露记录存在性。
- Coverage note: 服务单测验证拒绝和失败审计调用。HTTP 拒绝与失败审计实际落库仍需验证。目前以权限 mock 触发 BusinessException 并验证审计调用。各真实身份的错误码、记录通知不变与不泄露尚待验证。

#### Scenario: 重复与并发审核至多一次

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/CustomerLiaisonTest/CustomerLiaisonMysqlTest.java::duplicateAndConcurrentReviewAtMostOnce`
- Assertion scope: 至多一次成功、成功审计至多一条，不重复结案/结果通知；每个失败请求仍追加 success=false 失败审计，状态唯一；创始人免审查产生的 APPROVED 记录再次提交审核按 STATE_CONFLICT 处理，不新增 CUSTOMER_LIAISON_REVIEW。
- Coverage note: 真实并发用例验证一次成功、一次冲突及审计和结果通知数量。创始人免审记录拒绝重复处理的完整集成断言仍待确认。并发场景未统计请求结案次数。

#### Scenario: 跨客户记录标识不审核

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/CustomerLiaisonTest/CustomerLiaisonReviewServiceTest.java::reviewCrossCustomerLiaisonIdIsNotFound`
- Assertion scope: 创始人以客户 A 路径提交客户 B 存在且待审的记录 id，review 返回不存在/不泄露错误且响应不含 B 记录内容；B 记录 status 仍为 PENDING，notification/notification_user 无新增/删除/读态变化，business_audit_log 无 CUSTOMER_LIAISON_REVIEW 成功或失败记录。
- Coverage note: 服务单测确认记录按客户与记录 ID 查询并返回不存在。HTTP 响应及数据库状态、通知关系和审计无副作用仍需验证。服务单测只断言 BusinessException，尚未断言 NOT_FOUND 错误码。

#### Scenario: 作者撤权不再收结果

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/CustomerLiaisonTest/CustomerLiaisonMysqlTest.java::authorRevokedReceivesNoResult`
- Assertion scope: 作者待审期间失权后创始人审核，状态与审计正常写，作者不建结果收件关系、不收结果通知，历史请求关系保留不授当前权。
- Coverage note: MySQL 覆盖作者失权后读取被拒，创始人可审核，原请求结案且创始人收件关系保留，作者未获结果收件关系，成功审核审计一条。设备推送仍由通知测试独立验证。

### Requirement: 对接记录单条读取定位

#### Scenario: 单条定位与状态可见

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/CustomerLiaisonTest/CustomerLiaisonHttpTest.java::singleReadLocateAndStatusVisibility`
- Assertion scope: 创始人得任意记录、作者得本人待审/拒绝记录、他人按状态可见性拒绝；返回字段与列表元素一致（九字段加条件 reviewComment）。
- Coverage note: HTTP 覆盖作者、创始人与其他关联员工的待审和驳回可见性，并对照列表与单条投影。也验证普通关联员工可读通过记录并与列表一致。未独立枚举完整字段集或逐一复测其他角色对通过记录的读取。

#### Scenario: 越权或不存在不泄露

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/CustomerLiaisonTest/CustomerLiaisonHttpTest.java::singleReadUnauthorizedOrMissingNoLeak`
- Assertion scope: 无关联人员按客户详情语义拒绝、不存在记录得不存在错误，不泄露记录存在性或隐藏内容；只读不写库。
- Coverage note: HTTP 验证无关联人员对存在和不存在记录收到等价的拒绝，创始人对不存在记录收到 NOT_FOUND。未比较请求前后数据库写入。

#### Scenario: 跨客户记录标识按不存在处理

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/CustomerLiaisonTest/CustomerLiaisonHttpTest.java::singleReadCrossCustomerLiaisonIdIsNotFound`
- Assertion scope: 有权读取客户 A 的人员请求 `GET /api/customers/A/liaisons/{B记录id}` 返回不存在错误；响应不含 B 记录 id/customerId/authorUserId/authorName/liaisonAt/content/status/reviewer 字段，也不泄露 B 客户存在性；请求不写 liaison/customer_user/customer。
- Coverage note: HTTP 验证可见客户路径不能访问另一客户的记录，响应与不存在记录的错误一致。未比较请求前后数据库写入。

## backend--notification

### Requirement: 任务审核与查看型事件具有明确分类

#### Scenario: 请求与结果配对

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/NotificationTest/CustomerLiaisonReviewNotificationTest.java::liaisonRequestResultPairing`
  - [X] `pandora_server/src/com/pandora/server/tests/NotificationTest/CustomerLiaisonReviewNotificationTest.java::liaisonRequestFactoryStateAndResultProcessor`
- Assertion scope: 对接新增产生一条 CUSTOMER_LIAISON_REQUESTED（resolutionState=OPEN、requestNotificationId=null）；审核后结案并产生一条 APPROVED/REJECTED（NOT_REQUIRED、requestNotificationId 指向请求、recordProcessor 写真实处理人/时间/结果）；不套任务审核/验收/交接轮次。
- Coverage note: 工厂测试覆盖状态、请求关联、处理元数据和无可写 setter。结果不得作为开放请求 resolve 的直接断言待补。生产发布路径的事件条数及不使用任务轮次待确认。

#### Scenario: 结果无需再次处理

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/NotificationTest/CustomerLiaisonReviewNotificationTest.java::liaisonResultNeedsNoProcessing`
- Assertion scope: 打开通过/驳回结果可读并访问可见客户，无同意/驳回动作；canProcess=false。
- Coverage note: 详情已覆盖通过结果可访问且不可处理，驳回结果同样行为待独立断言。

#### Scenario: 通知 CHECK 容纳 CUSTOMER_LIAISON 目标与事件

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationMigrationMysqlTest.java::V67_1AllowsCustomerLiaisonNotificationTargetAndEvents`
- Assertion scope: 真实 MySQL 迁移后 V67.1 重建 V40/V54 的 `ck_notification_type`/`ck_notification_event`/`ck_notification_target_event`；合法插入 CUSTOMER_LIAISON 目标配 REQUESTED/APPROVED/REJECTED 与 TASK/JOURNAL 历史组合；非法插入 `(TASK, CUSTOMER_LIAISON_REQUESTED)`、`(TASK, CUSTOMER_LIAISON_APPROVED)` 及 CUSTOMER_LIAISON 配任务事件必须被 CHECK 拒绝，证明 TASK 分支是任务事件显式全集而非 `event_type <> JOURNAL_COMMENT_CREATED`。
- Coverage note: 真实 MySQL 验证合法任务、日志及三类对接事件可以写入，TASK 配对接请求或通过结果被拒绝。通过结果错绑 TASK 时另核对 CHECK 错误码和约束名。未逐项对照三条 CHECK 的定义或全部历史事件。

### Requirement: 接收规则复用权威权限与关系事实

#### Scenario: 权限规则变化与候选完整性

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationDeliveryRulesTest.java::customerEditEligibilityChangeAndCandidateIntegrity`
- Assertion scope: 客户编辑资格或查看资格变化后，新事件与读取按当前判断投递；历史事件保留读态，不被通知层复制的角色名单覆盖；修正刷新不补建客户对接请求。
- Coverage note: 规则单测验证同一候选人管理资格从有效变为无效时停止投递。真实列表的资格失效另有 MySQL 测试。历史 readAt 保留及实际刷新写入还需独立验证。

#### Scenario: 四类事件分别细筛且不扩大查看权

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationDeliveryRulesTest.java::liaisonFineFilterWithoutViewExpansion`
- Assertion scope: 先逐人客户查看权判断（`TargetAccess.canView` 的 boolean 客户权限查询），通过者再按事件候选（请求→在职且 cust edit=mng 创始人，结果→作者且仍看权）；CUSTOMER_LIAISON 分支先于通用任务 request 分支；仅有查看权者不因可见收到请求，失权/离职候选不进入集合。
- Coverage note: 规则测试覆盖仅有查看权的普通用户不收请求、具有管理资格但无查看权的创始人不收、同时满足后可投递、人员事实失效后不收。结果通知仅作者由同一测试类的独立检查覆盖。此请求用例未断言权限调用顺序或全部候选集合。

### Requirement: 通知组合筛选在分页前执行

#### Scenario: 未读与评论跨页组合

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationApiMysqlTest.java::filtersIntersectBeforePagingAndPendingUsesCurrentRights`
  - [X] `pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationApiMysqlTest.java::customerLiaisonEventsClassifiedAsReviewAndReadFromCurrentFacts`
- Assertion scope: 既有评论跨页组合行为未变，沿用既有断言；新增测试断言 REVIEW 同时包含 `CUSTOMER_LIAISON_REQUESTED` 与 `CUSTOMER_LIAISON_APPROVED/REJECTED`，COMMENT/UPDATE 不包含，PENDING 只保留 OPEN 且 liaison status=PENDING 的请求。
- Coverage note: MySQL 检查覆盖请求和通过结果分类及处理后退出待处理。驳回结果的数据库分类与全部筛选组合仍需核对。

#### Scenario: 当前处理权被撤销

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationApiMysqlTest.java::filtersIntersectBeforePagingAndPendingUsesCurrentRights`
- Assertion scope: 行为未变（处理权撤销降级段），沿用既有断言。

### Requirement: 客户对接审核通知投递与处理

#### Scenario: 创始人免审查通过不产生待审或结果通知

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/NotificationTest/CustomerLiaisonReviewNotificationTest.java::founderSelfReviewNoRequestOrResultNotification`
  - [X] `pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationPushTest.java::founderSelfReviewDoesNotPublishOrPush`
- Assertion scope: 创始人作为作者新增后记录直接 APPROVED、reviewerUserId=作者、reviewedAt 非空，不产生 CUSTOMER_LIAISON_REQUESTED 或 APPROVED/REJECTED 结果通知，不建立任何收件关系。
- Coverage note: 服务单测验证审核事实。推送测试模拟提交回调并断言无通知保存、无收件关系保存和无推送。真实库的 notification 与 notification_user 行数仍待核对。

#### Scenario: 请求仅全部合资格创始人

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationDeliveryRulesTest.java::liaisonRequestOnlyAllEligibleFounders`
- Assertion scope: 员工新增后全部当前在职且 cust edit=mng 的创始人各建请求收件关系，作者/其他关联人员不因可见或书写身份收到，不广播。
- Coverage note: 规则单测覆盖两名合格创始人与作者。真实收件关系和离职候选组合仍需验证。作者未配置有效可见事实，尚需证明可见作者及其他关联者仍不收请求。

#### Scenario: 结果仅作者且按当前查看权

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationDeliveryRulesTest.java::liaisonResultOnlyAuthor`
- Assertion scope: 审核后仅作者（仍看权）建结果收件关系，其他关联人员不收；作者读取结果及共享处理信息。
- Coverage note: 规则单测覆盖合格作者可投递和非作者拒绝，实际收件关系及共享处理信息另由集成检查验证。

#### Scenario: 作者撤权不收结果

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/NotificationTest/CustomerLiaisonReviewNotificationTest.java::authorRevokedReceivesNoResult`
- Assertion scope: 作者失权后不建结果收件关系，历史请求关系保留但不进列表/未读/处理入口，不返回目标内容或处理详情。
- Coverage note: 通知单测验证不产生结果收件人或推送。历史请求关系及各读取入口的撤权断言待补。

#### Scenario: 普通详情可审不依赖通知关系

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/CustomerLiaisonTest/CustomerLiaisonMysqlTest.java::detailReviewSurvivesPersonalDelete`
- Assertion scope: 创始人个人删请求通知后仍从客户详情审核成功，状态与结果通知正确；个人删除不使详情审核入口失效。
- Coverage note: 真实 MySQL 用例直接删除收件关系后调用审核服务，验证审核及结果通知。实际通知删除接口和页面审核入口的端到端联动仍待验证。

#### Scenario: 处理后请求仍可见但不可处理

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/NotificationTest/CustomerLiaisonReviewNotificationTest.java::processedRequestStillVisibleButNotProcessable`
- Assertion scope: 一名创始人处理后，另一名仍合资格创始人请求仍进列表/未读（按本人 readAt）、显示已处理结果，但 canProcess=false 不可再次处理。
- Coverage note: 单测覆盖请求详情在处理后仍可访问且不可处理。第二位创始人的列表、未读及独立读态待补。另一名创始人能看到相同处理结果也需验证。

#### Scenario: 评论与标签不接受对接目标

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/TagTest/TagServiceTest.java::commentAndTagRejectLiaisonTarget`
  - [X] `pandora_server/src/com/pandora/server/tests/CommentTest/CommentAppendOnlyContractTest.java::commentRejectsLiaisonTarget`
- Assertion scope: 以 CUSTOMER_LIAISON 作评论/标签目标被按 TASK/JOURNAL 合同拒绝，不写评论/标签关系、不把 liaison id 当任务/日志；`CommentService.relatedType()`/`TagService.auditTarget()` 的穷尽 switch 对 CUSTOMER_LIAISON 显式抛「目标类型不支持」，编译期不再接受；`TargetAccess.require/canEdit` 也不落到 Journal 分支。
- Coverage note: 两个合同测试覆盖各自拒绝，标签断言无写入。其他入口和跨类型副作用未在本映射宣称验证。

### Requirement: 客户对接审核请求不参与任务刷新

#### Scenario: 对接请求不随人事任务刷新补建

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationCorrectionServiceTest.java::customerLiaisonNotInTaskRequestRefreshScope`
- Assertion scope: `NotificationDeliveryCorrectionService.REQUEST_TYPES` 保持仅任务审核/验收/交接；开放 CUSTOMER_LIAISON_REQUESTED 不进入 refreshForUser/refreshForUsers/refreshOpenRequestsForCurrentEligible/refreshForTask 的补建范围；不产生新通知、不改历史关系/读态/个人删除/处理事实。
- Coverage note: 检查确认任务刷新类型集合排除三类对接事件。刷新后的历史读态与删除态未由这个反射检查验证。实际刷新不增加事件及收件关系仍需验证。

### Requirement: 客户对接审核通知沿用统一读取与筛选

#### Scenario: 读取按当前创始人资格过滤

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationApiMysqlTest.java::customerLiaisonRequestEligibilityReadFromCurrentFacts`
- Assertion scope: `InboxQuery` 使用 `viewAllCustomers`/`custEditMng`/`now` 在读取时重算：失去 cust edit=mng 或离职的创始人即使有历史关系也退出列表/total/未读/PENDING；发布时未建关系的当前合格创始人不因读取被补建；历史关系与 readAt 保留；`custEditMng` 由专用 `canManage`（edit=mng）填充，edit=stp 的用户不得成为请求候选。
- Coverage note: 真实 MySQL 检查覆盖角色变化后列表排除，合资格但无原收件关系的补建及未读、详情联动仍需专项核对。离职、edit=mng 与 edit=stp 差异、total、待处理及历史 readAt 保留未覆盖。

#### Scenario: 列表与详情一致

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/NotificationTest/TaskNotificationInboxContractTest.java::liaisonNotificationListDetailConsistent`
  - [X] `pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationApiMysqlTest.java::customerLiaisonEventsClassifiedAsReviewAndReadFromCurrentFacts`
  - [X] `pandora_server/src/com/pandora/server/tests/NotificationTest/CustomerLiaisonReviewNotificationTest.java::liaisonDetailExposesCustomerIdAndTargetId`
  - [X] `pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationOpenApiContractTest.java::notificationDetailSnapshotDeclaresCustomerId`
- Assertion scope: REVIEW 分类同时覆盖 `CUSTOMER_LIAISON_REQUESTED` 及 `CUSTOMER_LIAISON_APPROVED/REJECTED` 结果事件；列表/total/详情一致，未读按本人 readAt 计算，详情成功仅本人首次已读时间写入；CUSTOMER_LIAISON 详情 `customerId == liaison.customer_id`、`targetId == liaison.id`，非 CUSTOMER_LIAISON 详情 `customerId == null`；两份 OpenAPI snapshot 的 NotificationDetail schema 均声明可空 customerId，生成 Flutter `NotificationDetail` 含同名字段。
- Coverage note: 已有请求和通过结果分类、模拟列表与详情一致、详情 ID 和 OpenAPI 字段存在断言。驳回分类、按人未读与首次已读、非对接详情空值和生成 Flutter 字段契约仍待验证。 OpenAPI customerId 的可空性仍待断言。

#### Scenario: 目标客户无权时排除

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/NotificationTest/CustomerLiaisonReviewNotificationTest.java::targetCustomerUnauthorizedExcluded`
- Assertion scope: 失权后列表/total/未读排除该条，详情/标读按同一权限拒绝，不返回目标内容/处理详情/本人读态。
- Coverage note: 单测验证详情因当前查看权被拒绝。列表、未读与标读入口待补。

## backend--admin-audit-log

### Requirement: 客户对接审核动作审计

#### Scenario: 成功一次一条终态审计

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/CustomerLiaisonTest/CustomerLiaisonAuditSnapshotTest.java::liaisonReviewSingleTerminalAudit`
  - [X] `pandora_server/src/com/pandora/server/tests/CustomerLiaisonTest/CustomerLiaisonMysqlTest.java::duplicateAndConcurrentReviewAtMostOnce`
- Assertion scope: 一次成功显式审核只增一条 CUSTOMER_LIAISON_REVIEW，targetType=CUSTOMER、targetId=客户 id；after JSON 键仅为 `liaisonId`、`decision`、`reviewerUserId`，before 为空对象；两者均不含 `content`、`contentSummary`、`authorUserId`、`authorName`、`reviewComment` 或自由文本；不按通知/记录拆分。
- Coverage note: 快照单测确认白名单。同场景映射的并发 MySQL 测试已验证成功审计条数，完整 HTTP 持久化快照仍需核对。快照用例不检查 before、targetType、targetId 或真实持久化。

#### Scenario: 创始人免审查随创建一次留痕

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/CustomerLiaisonTest/CustomerLiaisonAuditSnapshotTest.java::founderSelfReviewSingleCreateAudit`
- Assertion scope: 创始人新增并同请求完成免审查后只增一条 CUSTOMER_LIAISON_CREATE，after JSON 含 status=APPROVED、reviewerUserId=作者、reviewedAt 非空，before 为空对象；没有 CUSTOMER_LIAISON_REVIEW，不因创建+免审查拆成两条。
- Coverage note: 快照单测覆盖创建快照审核字段。真实库仅一条创建审计且没有审核审计仍需验证。快照测试仅确认 reviewedAt 键存在，非空与实际保存需要核对。

#### Scenario: 每个失败请求各留痕

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/CustomerLiaisonTest/CustomerLiaisonMysqlTest.java::duplicateAndConcurrentReviewAtMostOnce`
- Assertion scope: 非创始人/已处理/并发冲突的每个失败请求各独立追加一条 success=false，安全错误码不被覆盖；不写成功记录，不因已有失败审计合并或省略后续。
- Coverage note: 真实 MySQL 对同一条记录执行并发、顺序重复及非创始人请求，验证三次失败均各自落库，另有一次合法审核和一条结果通知。失败审计逐行错误码未在这里比对。

## frontend--field-customer-detail

### Requirement: 客户详情新增对接记录

#### Scenario: 新增成功刷新列表

- Test/check:
  - [X] `pandora_actions/test/field/customers/customer_liaison_test.dart::非创始人新增后显示待审`
  - [X] `pandora_actions/test/api_field/customer_api_repository_test.dart::客户对接单条读取与审核走新增契约`

- Assertion scope: 员工提交后关闭表单并刷新。状态、作者和审核字段按服务端投影展示。
- Coverage note: 组件测试覆盖提交后关闭表单并刷新为待审状态，API 适配器覆盖状态及审核字段解析。作者和创始人可读、其他关联人员不可见由后端 HTTP 合同独立核对。

#### Scenario: 创始人新增按免审查通过

- Test/check:
  - [X] `pandora_actions/test/field/customers/customer_liaison_test.dart::创始人新增按免审查通过`
- Assertion scope: 创始人提交合法正文不发送作者字段，成功后关表单读第一页，新记录以 APPROVED 状态、reviewerUserId=作者、reviewedAt 非空与真实作者展示在全部有客户查看权者视图，不出现待审操作。
- Coverage note: 组件验证创始人提交后关闭表单及显示已通过。测试通过 fake 提供结果，未直接检查审核者与时刻展示或真实 API 生成路径。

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
  - [X] `pandora_actions/test/field/customers/customer_liaison_test.dart::状态与可见集合`
  - [X] `pandora_server/src/com/pandora/server/tests/CustomerLiaisonTest/CustomerLiaisonHttpTest.java::singleReadLocateAndStatusVisibility`
- Assertion scope: 创始人见全部记录及状态，普通关联人员只看到 APPROVED 与本人 PENDING/REJECTED，不出现他人待审/驳回或隐藏数量。
- Coverage note: 组件测试覆盖三个服务端状态的标签。各角色收到的投影范围由后端 HTTP 测试验证。驳回后的隐藏总数和普通角色组件渲染未逐一覆盖。未知状态解析未由此组件测试覆盖。

#### Scenario: 新增进入待审后仅作者可见

- Test/check:
  - [X] `pandora_actions/test/field/customers/customer_liaison_test.dart::非创始人新增后显示待审`
  - [X] `pandora_server/src/com/pandora/server/tests/CustomerLiaisonTest/CustomerLiaisonHttpTest.java::createByNonFounderPendingAndHiddenFromOthers`
- Assertion scope: 员工提交后记录以 PENDING 出现在作者与创始人列表，另一关联人员列表不出现该记录。
- Coverage note: 组件测试验证非创始人新增成功后刷新并显示待审核。作者和创始人可见、其他关联人员不出现该记录由真实 HTTP 测试覆盖。

### Requirement: 创始人审核入口

#### Scenario: 创始人接受与驳回

- Test/check:
  - [X] `pandora_actions/test/field/customers/customer_liaison_review_test.dart::创始人接受待审记录并刷新状态`
  - [X] `pandora_actions/test/field/customers/customer_liaison_review_test.dart::普通关联人员不见审核操作`
  - [X] `pandora_actions/test/api_field/customer_api_repository_test.dart::客户对接单条读取与审核走新增契约`
- Assertion scope: 创始人对待审记录接受/驳回（可带可选理由），不发送作者/状态/reviewer 字段，成功后刷新列表；非创始人不见审核操作；契约测试走真实 Chopper/HTTP 传输边界，断言 `POST /api/customers/{customerId}/liaisons/{liaisonId}/review` 路径、`decision`/可选 `reviewComment` 请求体与生成模型响应解析。
- Coverage note: 组件覆盖接受后刷新。普通人员隐藏审核入口由独立组件用例覆盖。API 适配器验证了单条读取和通过审核的请求路径、决定、理由及响应字段。驳回、空理由、精确字段集、GET 返回 ID 及 reviewedAt 的精确解析仍待验证。

#### Scenario: 失败保留与重复提交隔离

- Test/check:
  - [X] `pandora_actions/test/field/customers/customer_liaison_review_test.dart::审核冲突保留待审状态并提示重试`
- Assertion scope: 失败/已处理/切客户时显示可重试或冲突提示并保留输入，忙时不重复提交，迟到结果不刷新到另一客户或新会话。
- Coverage note: 组件用例验证冲突保留待审状态及重试提示。重复提交及切换后的迟到响应待补。审核理由在失败后保留及迟到响应仍待验证。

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
  - [X] `pandora_actions/test/field/notifications/customer_liaison_notification_test.dart::客户对接请求前往处理定位客户与对接记录`
- Assertion scope: 创始人打开仍有效请求点前往处理进入客户详情审核区，通知详情无一键审核或绕过确认的隐藏动作。
- Coverage note: 通知组件验证入口及客户和记录 ID 传递。历史记录实际定位由客户详情组件测试验证。

#### Scenario: 客户对接结果进入查看客户

- Test/check:
  - [X] `pandora_actions/test/field/notifications/customer_liaison_notification_test.dart::客户对接结果只提供查看客户`
- Assertion scope: 作者打开通过/驳回结果进入客户详情查看对应记录，结果通知无审核动作。
- Coverage note: 通知组件验证查看客户与无处理按钮。全部结果类型的契约覆盖待核对。当前仅覆盖通过结果与假路由跳转，驳回与实际定位记录仍待验证。

### Requirement: 客户对接审核通知展示与分类

#### Scenario: 请求与结果分类展示

- Test/check:
  - [X] `pandora_actions/test/field/notifications/customer_liaison_notification_test.dart::客户对接请求与结果分类`
- Assertion scope: 请求归 REVIEW 且显示待处理，通过/驳回显示结果通知，不出现同意/驳回按钮或虚假待处理；已处理未读灰色+红点。
- Coverage note: 模型测试覆盖请求进入待处理，以及通过、驳回结果均为结果通知且不具备处理动作。

#### Scenario: 已处理未读仍计未读

- Test/check:
  - [X] `pandora_actions/test/field/notifications/customer_liaison_notification_test.dart::已处理未读仍计未读`
  - [X] `pandora_actions/test/field/notifications/customer_liaison_notification_test.dart::已处理请求的灰色与本人红点独立展示`
  - [X] `pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationApiMysqlTest.java::processedLiaisonRequestKeepsEachFounderReadState`
- Assertion scope: 另一创始人处理后当前创始人未读仍显示灰色+红点，标读后仅去红点不恢复原色。
- Coverage note: 模型和组件验证展示；MySQL 用例验证两个创始人的 readAt 独立，处理人标读不改变另一创始人的读态，另一创始人标读后只减少其未读数。

### Requirement: 客户对接通知定位历史记录

#### Scenario: 跳入不在第一页的旧记录

- Test/check:
  - [X] `pandora_actions/test/field/customers/customer_liaison_review_test.dart::通知定位不在第一页的记录仍展示并保留审核入口`
  - [X] `pandora_actions/test/field/notifications/push/notification_push_tap_test.dart::客户对接通知owner不符丢弃不导航`
  - [X] `pandora_actions/test/api_field/customer_api_repository_test.dart::客户对接单条读取与审核走新增契约`
  - [X] `pandora_actions/test/api_field/notification_api_repository_test.dart::通知详情解析customerId与targetId`
- Assertion scope: 通知对应记录不在第一页时，用 customerId+targetId(liaisonId) 请求 `GET /api/customers/{customerId}/liaisons/{liaisonId}` 定位展示，不依赖逐页扫描，也不只打开客户而漏掉目标；冷/热点击先校验 `ownerUserId` 与当前账号，不一致丢弃且不导航；契约测试断言生成方法路径、响应 CustomerLiaison 解析与 `customerId/targetId` 来源；解析测试断言 `NotificationItem.customerId` 来自 Detail，`targetId` 仍为 liaisonId。
- Coverage note: 客户详情组件验证按 ID 单条读取与保留审核入口。API 适配器已断言单条读取与审核路径及状态、审核人和理由解析。对应组件和 push 测试分别验证，冷启动与热启动的完整串联仍待验证。

#### Scenario: 目标客户无权时收束

- Test/check:
  - [X] `pandora_actions/test/field/notifications/customer_liaison_notification_test.dart::目标客户无权时收束`
  - [X] `pandora_actions/test/field/notifications/customer_liaison_notification_test.dart::对接通知刷新失权后清除旧内容且不标读`
- Assertion scope: 失权后打开/刷新或定位接口返回不可见，按服务端权限移除或拒绝，不展示目标内容/处理详情/本人读态，不恢复旧缓存。
- Coverage note: 组件验证目标不可访问时入口禁用且点按不跳转；详情返回拒绝时不展示内容且不标读。刷新、目标解析接口拒绝及处理元数据和读态不泄露的专项回归不在本用例内。
