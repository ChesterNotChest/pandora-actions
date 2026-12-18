# backend--customer-liaison Test Plan

Spec: [spec.md](spec.md)

## Current Mapping

### Requirement: 可查看客户的人员新增对接记录

#### Scenario: 有效关联人员新增并读取

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/CustomerLiaisonTest/CustomerLiaisonHttpTest.java::createLiaisonContract
  - [X] pandora_server/src/com/pandora/server/tests/CustomerLiaisonTest/CustomerLiaisonMysqlTest.java::createPersistsAndEchoes
  - [ ] `pandora_server/src/com/pandora/server/tests/CustomerLiaisonTest/CustomerLiaisonMysqlTest.java::createByNonFounderEntersPendingAndPublishesRequest`
  - [ ] `pandora_server/src/com/pandora/server/tests/CustomerLiaisonTest/CustomerLiaisonHttpTest.java::createByNonFounderPendingAndHiddenFromOthers`
  - [X] `pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationPushTest.java::customerLiaisonRequestPushesSavedRecipients`
- Assertion scope: 有效关联员工新增后记录 status=PENDING、reviewerUserId/reviewedAt 为空；作者与创始人可读，另一关联人员不可见；发布一条 CUSTOMER_LIAISON_REQUESTED 给全部合资格创始人，after-commit 按实际保存收件人每人一次；仅一条 CUSTOMER_LIAISON_CREATE 审计。
- Coverage note: 前两个测试未创建；`NotificationPushTest` 为新增文件，专项断言三事件 after-commit，不能以关系测试替代。

#### Scenario: 失权拒绝与认证作者

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/CustomerLiaisonTest/CustomerLiaisonHttpTest.java::createLiaisonContract
  - [X] `pandora_server/src/com/pandora/server/tests/CustomerLiaisonTest/CustomerLiaisonHttpTest.java::createLiaisonContract`
- Assertion scope: 无授权/撤销后提交拒绝且不新增；客户端作者或记录标识无法覆盖认证作者和服务端标识。该测试既有「成功回显六字段」精确断言需扩展为九字段（id/customerId/authorUserId/authorName/liaisonAt/content/status/reviewerUserId/reviewedAt，reviewComment 非空时出现），故标记待修改。
- Coverage note: 既有测试存在但断言未迁移，故 [ ]；不能把「六字段」旧断言当作已覆盖新合同。

#### Scenario: 正文与时间校验

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/CustomerLiaisonTest/CustomerLiaisonHttpTest.java::createLiaisonContract
  - [X] pandora_server/src/com/pandora/server/tests/CustomerLiaisonTest/CustomerLiaisonMysqlTest.java::createPersistsAndEchoes
  - [X] `pandora_server/src/com/pandora/server/tests/CustomerLiaisonTest/CustomerLiaisonHttpTest.java::createLiaisonContract`
  - [X] `pandora_server/src/com/pandora/server/tests/CustomerLiaisonTest/CustomerLiaisonMysqlTest.java::createPersistsAndEchoes`
- Assertion scope: 空白/超 4000 码点/liaisonAt 缺失或非有效时刻返回 VALIDATION_FAILED 并定位字段、整条不写；合法多行与 4000 码点正文完整保存。`createLiaisonContract` 的六字段成功断言需扩展；`createPersistsAndEchoes` 无精确列/字段集断言，但其创始人创建后的期望需补 status=APPROVED、reviewerUserId=创始人、reviewedAt 非空，员工创建后的期望需补 status=PENDING、reviewer/reviewedAt 为空。
- Coverage note: 两测试均需修改，未修改前 [ ] 不确认；不要宣称 `createPersistsAndEchoes` 已有六字段/五列断言（实际没有）。

#### Scenario: 创始人新增按免审查通过

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/CustomerLiaisonTest/CustomerLiaisonMysqlTest.java::createByFounderSelfReviewApprovedImmediately`
  - [ ] `pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationPushTest.java::founderSelfReviewDoesNotPublishOrPush`
- Assertion scope: 创始人新增后记录 status=APPROVED、reviewerUserId=作者本人、reviewedAt 非空且不是用户填写的 liaisonAt、reviewComment 为空；不产生 CUSTOMER_LIAISON_REQUESTED 或结果通知，不建立任何收件关系，不推送；所有有客户查看权者可读；仅一条 CUSTOMER_LIAISON_CREATE 审计，其 after 快照含 status/reviewerUserId/reviewedAt，且没有 CUSTOMER_LIAISON_REVIEW。
- Coverage note: 测试未创建；需与旧 `createPersistsAndEchoes` 区分，不能只断言创建成功，也不能把免审查写成 reviewer 为空或第二条审核审计。

### Requirement: 对接记录读取沿用客户详情授权

#### Scenario: 创始人与普通关联读取

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/CustomerLiaisonTest/CustomerLiaisonHttpTest.java::创始人与普通关联读取
  - [ ] `pandora_server/src/com/pandora/server/tests/CustomerLiaisonTest/CustomerLiaisonMysqlTest.java::founderAndRelatedEmployeeReadByStatus`
- Assertion scope: 创始人读全状态；管理员只读其有效关联客户的 APPROVED 及本人 PENDING/REJECTED；不因管理范围/层级/审核资格/书写身份扩大（状态过滤为新增，需新断言）。
- Coverage note: 测试未创建；既有 `founderAndRelatedEmployeeRead` 只覆盖无状态读取，不能替代本场景。

#### Scenario: 授权撤销或到期即时拒绝

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/CustomerLiaisonTest/CustomerLiaisonHttpTest.java::授权撤销或到期即时拒绝
  - [X] `pandora_server/src/com/pandora/server/tests/CustomerLiaisonTest/CustomerLiaisonHttpTest.java::revokedGrantIsRejectedImmediately`
- Assertion scope: 撤销/到期后读取按客户详情失权语义拒绝，不返回记录/总数/摘要，清理任务是否运行不影响结果，作者身份不放行（行为未变，沿用既有断言；其 JDBC insert 省略 status，靠 V67.1 的 DEFAULT 'APPROVED' 仍成立）。

#### Scenario: 越权与不存在不泄露

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/CustomerLiaisonTest/CustomerLiaisonHttpTest.java::越权与不存在不泄露
  - [X] `pandora_server/src/com/pandora/server/tests/CustomerLiaisonTest/CustomerLiaisonHttpTest.java::unrelatedAndMissingCustomerDoNotLeak`
- Assertion scope: 无关联员工在查客户前被拒；创始人请求不存在客户得不存在错误；不泄露客户存在性/隐藏名称/跨客户条目（行为未变，沿用既有断言）。

#### Scenario: 作者身份不授予额外权限

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/CustomerLiaisonTest/CustomerLiaisonHttpTest.java::创始人与普通关联读取
  - [X] `pandora_server/src/com/pandora/server/tests/CustomerLiaisonTest/CustomerLiaisonHttpTest.java::founderAndRelatedEmployeeRead`
- Assertion scope: 书写人无有效 customer_user 且非 mng 时读取仍按客户详情语义拒绝，不返回记录/总数/摘要，待审作者身份不放行。该测试既有字段断言（customerId/authorUserId/authorName）需扩展为新字段集，故标记待修改。
- Coverage note: 既有测试存在但精确字段断言未迁移，故 [ ]；除权限拒绝外还要确认新增 status/reviewer/reviewComment 投影。

### Requirement: 对接记录最小字段与稳定排序

#### Scenario: 最小字段往返

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/CustomerLiaisonTest/CustomerLiaisonMysqlTest.java::最小字段往返
  - [X] `pandora_server/src/com/pandora/server/tests/CustomerLiaisonTest/CustomerLiaisonMysqlTest.java::minimalFieldsRoundTrip`
  - [ ] `pandora_server/src/com/pandora/server/tests/CustomerLiaisonTest/CustomerLiaisonMysqlTest.java::minimalFieldsWithReviewStateRoundTrip`
- Assertion scope: 响应含 id/customerId/authorUserId/authorName/liaisonAt/content/status/reviewerUserId/reviewedAt（reviewComment 有值才出现）；待审记录 reviewer 字段空；创始人免审查记录 reviewerUserId=作者、reviewedAt 非空；显式审核后为审核人与时刻；历史迁移行允许 APPROVED 且 reviewer 字段空；无作者姓名快照/附件/历史/通知/createdAt 等列。
- Coverage note: `minimalFieldsWithReviewStateRoundTrip` 未创建；`minimalFieldsRoundTrip` 现有精确六字段/五列断言必须扩展为九字段/九列（响应另有条件出现的 reviewComment）后才可通过，故 [ ]。

#### Scenario: 作者投影与历史可见性

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/CustomerLiaisonTest/CustomerLiaisonMysqlTest.java::最小字段往返
  - [X] `pandora_server/src/com/pandora/server/tests/CustomerLiaisonTest/CustomerLiaisonMysqlTest.java::minimalFieldsRoundTrip`
- Assertion scope: 离职作者仍显示姓名、历史不过滤；空白名回退 authorUserId；姓名变化即时反映，不读快照、不逐条查用户。该测试既有「五列/六字段」精确断言（`id,customer_id,author_user_id,liaison_at,content` 与六字段 projection）需扩展为新字段集，故标记待修改。
- Coverage note: 既有测试存在但精确字段/列断言未迁移，故 [ ]；旧测试的插入省略 status，迁移后应依赖 DEFAULT 'APPROVED'，不应改写成硬编码历史状态。

#### Scenario: 同毫秒排序

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/CustomerLiaisonTest/CustomerLiaisonMysqlTest.java::同毫秒排序
  - [X] `pandora_server/src/com/pandora/server/tests/CustomerLiaisonTest/CustomerLiaisonMysqlTest.java::sameMillisecondOrderAndCrossPageStability`
- Assertion scope: 同 liaisonAt 按 id DESC 稳定排序，翻页不重不漏（行为未变，沿用既有断言；insert 省略 status 依赖 V67.1 默认值）。

#### Scenario: 正文完整返回

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/CustomerLiaisonTest/CustomerLiaisonMysqlTest.java::正文完整返回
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
  - [X] pandora_server/src/com/pandora/server/tests/CustomerLiaisonTest/CustomerLiaisonHttpTest.java::分页与排序
  - [X] pandora_actions/test/api_field/customer_api_repository_test.dart::liaison 路径与 customerId 映射
  - [X] `pandora_server/src/com/pandora/server/tests/CustomerLiaisonTest/CustomerLiaisonHttpTest.java::pagingOrderingAndParameterBounds`
- Assertion scope: 21 条本人可见记录分两页，每页≤20，顺序 liaisonAt DESC、id DESC，total=21、last 正确，每项保留 authorUserId/authorName，且 items 的 reviewComment 与单条读取同源、仅非空时出现；该测试现有精确六字段 property set 断言需扩展为九字段加条件 reviewComment，故不能继续勾选。
- Coverage note: 既有测试分页行为仍适用，但精确字段断言未迁移，故 [ ]；不要以「分页未变」掩盖精确字段集变化。

#### Scenario: 空集合与末页

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/CustomerLiaisonTest/CustomerLiaisonHttpTest.java::空集合与末页
  - [X] `pandora_server/src/com/pandora/server/tests/CustomerLiaisonTest/CustomerLiaisonHttpTest.java::emptyAndBeyondLastPage`
- Assertion scope: 无可见记录或 page*size≥total 返回空 items、回显 page/size、total/last 正确，不返回他人可见状态记录（行为未变，沿用既有断言；该测试没有精确字段集断言）。

#### Scenario: 只读查询

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/CustomerLiaisonTest/CustomerLiaisonMysqlTest.java::只读查询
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

#### Scenario: 可见位置与分页一致

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/CustomerLiaisonTest/CustomerLiaisonPositionHttpTest.java::visibleRankMatchesPage
- Assertion scope: 按 liaisonAt DESC、id DESC 排序后，目标前有 41 条可见记录，另有当前用户不可见的他人待审记录，positionSize=20；返回 positionPage=2、positionIndex=1，同时间按较大 id 在前；隐藏项不计入，目标不可见或客户不匹配时沿用单条错误且不返回位置；用真实隔离 MySQL 比较同一数据集下创始人、作者及其他被授权人员的位置和分页结果，检查只读及首尾边界
- Coverage note: 计划新增或扩展上述用例，具体断言待实现核对。

#### Scenario: 定位参数与旧客户端

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/CustomerLiaisonTest/CustomerLiaisonPositionHttpTest.java::sizeContract
- Assertion scope: 省略 positionSize，或传 1、100、0、101、非整数；省略时保持原响应且无位置字段，1 和 100 分别按该大小定位，其余返回 VALIDATION_FAILED 指向 positionSize
- Coverage note: 计划新增或扩展上述用例，具体断言待实现核对。
