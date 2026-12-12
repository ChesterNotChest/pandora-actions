# standard--conditional-read Test Plan

Spec: [spec.md](spec.md)

## Current Mapping

### Requirement: 服务端只在完整授权表示上判定条件读取

#### Scenario: 鉴权失败不返回 304

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/ConditionalGetFilterTest.java::认证失败不生成ETag不返回304
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/ConditionalReadEarlyFilterTest.java::changedTargetPermissionDoesNotUsePriorIndex
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationConditionalHttpMysqlTest.java::accountIsolationAndAuthorizationPrecedeConditionalMatch
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationApiMysqlTest.java::authenticationMembershipAndNotFoundAreDistinct
  - [X] pandora_actions/test/core/api/backend_api_test.dart::普通 403 仍是 forbidden，不触发会话清理
  - [ ] pandora_server/src/com/pandora/server/tests/shared/ConditionalGetFilterTest.java::认证失败不生成ETag不返回304
- Assertion scope: 现有服务端用例断言列表未认证为 401、无权详情/标读为 403、不存在为 404；现有客户端用例断言普通 403 映射 forbidden 且不触发会话清理。已存在过滤器用例断言携带 `If-None-Match` 时仍为 401/403、响应无 ETag、状态不是 304，错误正文与未带条件头一致；另列的 shared 路径用例仍未确认。
- Coverage note: 较早的认证用例只锁定既有认证/权限状态，不覆盖 ETag 和 304；提前过滤器和真实 HTTP 用例分别覆盖当前权限撤销及认证失败；过滤器替身覆盖错误正文一致性，真实 HTTP 两种请求的正文一致性仍待确认。

#### Scenario: 未变化返回 304 且无正文

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/ConditionalGetFilterTest.java::taskAndNotificationRevalidateOnlySuccessfulBodies
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationConditionalHttpMysqlTest.java::sameRepresentationReturns304WithoutBodyAndRevalidates
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskConditionalGetMysqlTest.java::fullAuthorizedRepresentationsRevalidateAndChange
  - [ ] pandora_server/src/com/pandora/server/tests/shared/ConditionalGetFilterTest.java::同表示条件请求返回304且无正文
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationConditionalGetMysqlTest.java::通知列表未变返回304
  - [ ] pandora_server/src/com/pandora/server/tests/TaskTest/TaskConditionalGetMysqlTest.java::任务页未变返回304
- Assertion scope: 首次 200 返回完整 JSON、`ETag`、`Cache-Control: private, no-cache`；同一账号/查询/分页携带该 ETag 再请求返回 304、相同 ETag、无正文、无正文 Content-Length；列表与 total 未改变。
- Coverage note: 过滤器用例覆盖 304 空正文及无 Content-Length；其他未确认的端到端断言仍保留。

#### Scenario: 无变化提前返回且跳过完整读取

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/ConditionalGetFilterTest.java::stableMatchSkipsWholeListProcessingChain
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/ConditionalReadEarlyFilterTest.java::stableHitSkipsEntireControllerChainAndAuthenticationStillRuns
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationConditionalHttpMysqlTest.java::sameRepresentationReturns304WithoutBodyAndRevalidates
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskConditionalGetMysqlTest.java::fullAuthorizedRepresentationsRevalidateAndChange
  - [ ] pandora_server/src/com/pandora/server/tests/shared/ConditionalGetFilterTest.java::提前304不执行完整读取
  - [ ] pandora_server/src/com/pandora/server/tests/TaskTest/TaskConditionalGetMysqlTest.java::任务页未变不重复查询
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationConditionalGetMysqlTest.java::通知页未变不重复查询
- Assertion scope: 稳定命中的过滤器测试断言认证执行且后续控制器链未调用；真实列表入口测试记录列表查询次数，验证再次请求未增加完整列表查询。
- Coverage note: 现有用例覆盖整个控制器链未调用及真实列表查询计数；轻量修订读取及关联组装、排序分页、序列化的各自调用次数仍需单独核对。

#### Scenario: 相关写入与权限变化使旧表示失效

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/ConditionalReadMultiInstanceMysqlTest.java::secondServiceProcessInvalidatesFirstProcessIndex
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/ConditionalReadMultiInstanceMysqlTest.java::twoIndependentIndexesObserveCommittedBusinessWrite
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationConditionalHttpMysqlTest.java::departmentLeaderAppointmentAdvancesAuthorizationOncePerChange
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationConditionalHttpMysqlTest.java::teamAssignmentAdvancesAuthorizationOncePerChange
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationConditionalHttpMysqlTest.java::permissionConfigurationAdvancesAuthorizationAndRemainsIdempotent
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskConditionalGetMysqlTest.java::taskTagChangeInvalidatesRepresentation
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskConditionalGetMysqlTest.java::taskTagReorderInvalidatesRepresentationAndThenRevalidates
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskConditionalGetMysqlTest.java::changedAssigneesInvalidateTaskRepresentation
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskConditionalGetMysqlTest.java::personnelChangeInvalidatesTaskIndexWithoutTaskWrite
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskConditionalGetMysqlTest.java::departmentArchiveChangesAuthorizedTaskRepresentation
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationConditionalHttpMysqlTest.java::businessWritesAdvanceRevisions
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationConditionalHttpMysqlTest.java::personnelChangesAdvanceAuthorizationRevision
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskConditionalGetMysqlTest.java::rollbackDoesNotPublishAndOtherInstanceInvalidatesCachedRepresentation
  - [X] pandora_server/src/com/pandora/server/tests/TaskHistoryTest/TaskHistoryMysqlTest.java::restoreAppendsVersionAndOneSafeAudit
  - [X] pandora_server/src/com/pandora/server/tests/TaskHistoryTest/TaskHistoryMysqlTest.java::staleTokenRejectsWithoutPartialWrite
  - [ ] pandora_server/src/com/pandora/server/tests/TaskTest/TaskConditionalGetMysqlTest.java::任务人员组织权限写入使表示失效
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationConditionalGetMysqlTest.java::收件读态删除变化使表示失效
  - [ ] pandora_server/src/com/pandora/server/tests/TaskTest/TaskConditionalGetMysqlTest.java::事务回滚不发布修订与跨实例写入可见
- Assertion scope: 真实业务写入测试验证任务、通知及人员等写入对应修订变化；部分任务、关联人、组织及通知写入另验证旧 ETag 的条件响应。回滚与跨实例测试验证修订回滚和共享数据库失效。
- Coverage note: 真实写入已覆盖任务、标签、关联人、人员状态/团队/负责人、权限配置、通知以及历史恢复；并非每类写入均有旧 ETag 完整响应断言，任务 updatedAt 不变、到期清理入口审查及未确认写入路径仍需定位确认。独立索引、另一数据库连接及第二个 Spring 服务进程业务写入已验证；跨进程测试用数据库计数模拟响应链。

#### Scenario: 无服务端表示或时间资格到期时重新计算

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/ConditionalRepresentationIndexTest.java::isolatesQueriesAndSessionsAndExpiresAtBoundary
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/ConditionalRepresentationIndexTest.java::rejectsConcurrentWritesAndEvictsLeastRecentlyUsed
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskConditionalGetMysqlTest.java::concurrentCommitDoesNotRegisterTheEarlierRepresentation
  - [ ] pandora_server/src/com/pandora/server/tests/shared/ConditionalGetFilterTest.java::无索引或时间边界到达重新计算
  - [ ] pandora_server/src/com/pandora/server/tests/TaskTest/TaskConditionalGetMysqlTest.java::并发写入不登记旧结果为新修订
- Assertion scope: 索引组件测试覆盖受控时间边界及 LRU 淘汰；并发修订测试验证完整读取期间提交变化时不登记旧结果。
- Coverage note: 索引边界、淘汰及读取中并发修订已有测试；无索引、淘汰或重启后的完整请求、业务路径时间资格审查及重算后相同/变化表示的响应仍需对应定位确认。

#### Scenario: 影响完整授权表示的变化返回 200

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskConditionalGetMysqlTest.java::changedTaskDeadlineUpdatesOrderAndEtag
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskConditionalGetMysqlTest.java::taskTagChangeInvalidatesRepresentation
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskConditionalGetMysqlTest.java::taskTagReorderInvalidatesRepresentationAndThenRevalidates
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskConditionalGetMysqlTest.java::changedAssigneesInvalidateTaskRepresentation
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationConditionalHttpMysqlTest.java::newAndDeletedNotificationsUpdateTotalAndOrder
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskConditionalGetMysqlTest.java::departmentArchiveChangesAuthorizedTaskRepresentation
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationConditionalHttpMysqlTest.java::readStateChangeReturns200WithUpdatedRepresentation
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationConditionalHttpMysqlTest.java::visibilityChangeReturns200WithNewRepresentation
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationConditionalHttpMysqlTest.java::personalDeleteChangesTotalAndInvalidatesOldEtag
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationConditionalGetMysqlTest.java::读态删除失权归档变化返回200新ETag
  - [ ] pandora_server/src/com/pandora/server/tests/TaskTest/TaskConditionalGetMysqlTest.java::权限与total排序变化返回200新ETag
  - [ ] pandora_server/src/com/pandora/server/tests/shared/ConditionalGetFilterTest.java::旧ETag在正文变化后不返回304
- Assertion scope: 同一账号下修改 `readAt`、个人删除、收件失权、部门归档、任务权限、`total` 或排序，且这些变化改变完整授权响应的字段、集合、计数或操作资格时，旧 ETag 请求返回 200 与完整新正文、新 ETag；不返回 304、不返回旧 total/顺序。
- Coverage note: 通知读态、可见性、删除与排序，以及部门归档、关联人筛选和任务截止时间变更导致的排序变化均已有断言；任务归档及其他权限变化仍待未确认测试覆盖。

#### Scenario: 无关变化但完整表示相同可 304

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationConditionalHttpMysqlTest.java::unrelatedTaskWriteRecomputesUnchangedNotificationRepresentation
  - [ ] pandora_server/src/com/pandora/server/tests/shared/ConditionalGetFilterTest.java::无关变化相同表示仍304
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationConditionalGetMysqlTest.java::无关字段变化仍304
- Assertion scope: 其他员工的任务写入后，通知查询重新执行，并对旧 ETag 返回 304 和相同 ETag。
- Coverage note: 尚未逐项比较响应字段、集合、计数、顺序及操作资格，也未由此用例证明不依赖任务 updatedAt。

#### Scenario: 不同查询或分页缓存键隔离

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/ConditionalGetFilterTest.java::differentQueriesOnlyRevalidateIdenticalRepresentations
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/ConditionalReadEarlyFilterTest.java::queryKeysDoNotReuseDifferentRepresentations
  - [ ] pandora_server/src/com/pandora/server/tests/shared/ConditionalGetFilterTest.java::相同正文允许相同ETag
  - [ ] pandora_server/src/com/pandora/server/tests/shared/ConditionalGetFilterTest.java::不同表示不误用跨查询ETag
  - [X] pandora_actions/test/core/api/conditional_read_cache_test.dart::查询分页键隔离
- Assertion scope: 不同查询/分页分别计算完整表示；若正文完全相同，允许相同 ETag，不制造“查询不同必须哈希不同”的伪断言；若表示不同，用旧查询的 ETag 请求不得返回 304；客户端缓存键仍按查询/分页隔离，不跨键复用数据。
- Coverage note: 客户端缓存键隔离及服务端不同查询的正文比较和索引隔离均有断言；未确认的原拟测试仍保留。

### Requirement: 客户端只在实际轮询且有缓存时发送条件请求

#### Scenario: 无缓存发送普通 GET

- Test/check:
  - [ ] pandora_actions/test/core/api/backend_api_conditional_test.dart::无缓存不发If-None-Match
  - [X] pandora_actions/test/core/api/backend_api_conditional_test.dart::首次轮询200播种缓存供下一次304复用
  - [ ] pandora_actions/test/field/calendar/calendar_conditional_polling_test.dart::首次轮询为普通GET
  - [ ] pandora_actions/test/api_field/backend_api_field_api_test.dart::invokeFull与invokeConditional同源透传
  - [ ] pandora_actions/test/api_field/calendar_api_test.dart::条件轮询经FieldApi桥接
  - [ ] flutter analyze
- Assertion scope: 无缓存时请求头不含 `If-None-Match`；首次 200 的 ETag 与完整数据被缓存，下一次相同查询发送该 ETag 并可复用 304。`BackendApiFieldApi` 把 `invokeFull`/`invokeConditional` 原样委托给同一 `BackendApi`，仓储只依赖 `FieldApi`、无下转型/第二 HTTP；`flutter analyze` 覆盖全部 `implements FieldApi` 测试替身的签名适配。

#### Scenario: 304 复用缓存且不更新界面

- Test/check:
  - [ ] pandora_actions/test/core/api/backend_api_conditional_test.dart::304复用缓存不解析空正文
  - [ ] pandora_actions/test/core/api/conditional_read_cache_test.dart::304命中缓存保留数据与ETag
  - [X] pandora_actions/test/field/calendar/calendar_conditional_polling_test.dart::真实条件请求304保留月视图任务与滚动
  - [ ] pandora_actions/test/api_field/notification_api_repository_test.dart::conditional分页经FieldApi桥接
- Assertion scope: 304 不抛错、不返回空集合；返回缓存中的相同数据；月视图任务、滚动位置、选择状态不变，不显示加载/刷新提示。

#### Scenario: 200 完整替换而非合并

- Test/check:
  - [X] pandora_actions/test/core/api/backend_api_conditional_test.dart::200完整替换不合并旧items
  - [ ] pandora_actions/test/field/calendar/calendar_conditional_polling_test.dart::200替换完整月份与分页
- Assertion scope: API 用例断言 200 返回的新单项结果替换旧结果，之后条件请求复用新缓存。
- Coverage note: API 已确认单项缓存结果替换；界面、多个新条目的顺序、total、last 及同 key 缓存条目数仍待本场景定位覆盖。

#### Scenario: 304 且当前 token 的缓存条目丢失

- Test/check:
  - [X] pandora_actions/test/api_field/backend_api_field_api_test.dart::在途304的缓存被淘汰时重试一次完整读取
  - [X] pandora_actions/test/core/api/backend_api_conditional_test.dart::304无缓存重试普通GET
  - [X] pandora_actions/test/core/api/backend_api_conditional_test.dart::重复304按响应损坏失败不登出
- Assertion scope: 当前代次下首次 304 无缓存时移除 key 并以不带 `If-None-Match` 的普通 GET 重试一次；重试 200 正常返回并建缓存；重试仍 304 时抛 malformedResponse，不登出、不返回空集合；token 已过期时不重试，由代次用例覆盖。

#### Scenario: 主动完整读取播种缓存且旧 304 不回放

- Test/check:
  - [X] pandora_actions/test/field/calendar/calendar_conditional_polling_test.dart::页面主动刷新不被在途304覆盖
  - [X] pandora_actions/test/field/calendar/calendar_conditional_polling_test.dart::轮询在途主动刷新仍发起完整GET，迟到304不回放
  - [X] pandora_actions/test/core/api/backend_api_conditional_test.dart::主动完整读取播种同一查询缓存
  - [ ] pandora_actions/test/core/api/conditional_read_cache_test.dart::旧token304不覆盖新完整读取
  - [ ] pandora_actions/test/field/calendar/calendar_active_refresh_test.dart::主动刷新后下一次304复用新数据
  - [ ] pandora_actions/test/field/calendar/calendar_conditional_polling_test.dart::迟到304不覆盖主动刷新
- Assertion scope: 主动完整 GET 不带 `If-None-Match`，但 200 后把同一查询的 ETag/数据写入缓存；下一次轮询携带新 ETag 并 304 复用新数据；旧轮询在主动完整读取之后返回的 304 被缓存代次拒绝，不把界面/缓存回退。
- Coverage note: 控制器和页面刷新回调经真实 BackendApi 与模拟 HTTP 确认播种、迟到 304 不回退及下一轮新 ETag；实际下拉手势的无条件请求由页面测试确认。

### Requirement: 条件缓存按账号会话隔离且失败不伪装

#### Scenario: 换账号或换会话不复用旧缓存

- Test/check:
  - [X] pandora_actions/test/core/api/backend_api_conditional_test.dart::退出后同令牌重新登录拒绝迟到200并清空缓存
  - [X] pandora_actions/test/core/api/backend_api_conditional_test.dart::退出后同令牌重新登录拒绝迟到304并清空缓存
  - [X] pandora_actions/test/core/api/conditional_read_cache_test.dart::账号会话键隔离
  - [ ] pandora_actions/test/core/api/conditional_read_cache_test.dart::退出清空后旧ETag不发送
- Assertion scope: 不同 authorization/会话的相同查询 key 不同；退出后缓存清空；新会话首次请求不带旧 ETag，旧数据不出现在新账号结果中。
- Coverage note: 缓存键隔离及真实会话控制器退出后同令牌重登时旧响应取消、下一请求不带旧 ETag 和返回新结果均有断言；换账号页面行为仍待确认。

#### Scenario: 401 停止并清空，403 只停止

- Test/check:
  - [X] pandora_actions/test/core/api/backend_api_test.dart::Chopper 把 JSON 放在 error/bodyString：仍解码稳定 code/message
  - [X] pandora_actions/test/core/api/backend_api_test.dart::普通 403 仍是 forbidden，不触发会话清理
  - [X] pandora_actions/test/core/api/backend_api_conditional_test.dart::401清空缓存并触发会话失效
  - [X] pandora_actions/test/core/api/backend_api_conditional_test.dart::403清空缓存但保留会话
- Assertion scope: 现有用例断言 401 映射 unauthorized、普通 403 映射 forbidden；条件用例断言两者清空缓存，401 触发会话失效，403 保持会话。轮询停止由日历用例另行确认。
- Coverage note: 条件缓存清理与会话回调已有断言；401/403 分别传递到页面并停止轮询的完整链路仍待确认。

#### Scenario: TLS 或网络失败不登出

- Test/check:
  - [X] pandora_actions/test/field/calendar/calendar_conditional_polling_test.dart::连接失败保留任务与滚动位置
  - [X] pandora_actions/test/field/calendar/calendar_conditional_polling_test.dart::超时失败保留任务与滚动位置
  - [X] pandora_actions/test/core/api/backend_api_conditional_test.dart::TLS失败不清会话不清缓存
  - [X] pandora_actions/test/core/api/backend_api_conditional_test.dart::超时不当作304不回放旧数据
  - [X] pandora_actions/test/field/calendar/calendar_conditional_polling_test.dart::TLS失败保留任务与滚动位置
  - [X] pandora_actions/test/field/calendar/calendar_conditional_polling_test.dart::网络失败退避并在成功后恢复
- Assertion scope: TLS/连接/超时映射既有失败类别，不清会话、不清有效缓存；不把失败当 304，不返回旧数据冒充新结果；月视图保留已有任务与滚动位置。虚拟时钟用模拟仓储验证连续失败后的退避间隔及无变化成功后的后续轮询。
- Coverage note: API TLS 测试验证未触发模拟会话回调并保留缓存，超时测试验证不回放；页面使用真实会话控制器与模拟传输验证 TLS、连接失败及超时后登录、文本和滚动保留。其他恢复与可见性行为仍待确认。

#### Scenario: 退出或换号拒绝迟到响应

- Test/check:
  - [X] pandora_actions/test/core/api/backend_api_conditional_test.dart::退出后同令牌重新登录拒绝迟到200并清空缓存
  - [X] pandora_actions/test/core/api/backend_api_conditional_test.dart::退出后同令牌重新登录拒绝迟到304并清空缓存
  - [ ] pandora_actions/test/core/api/conditional_read_cache_test.dart::迟到响应不写新会话
  - [ ] pandora_actions/test/field/calendar/calendar_conditional_polling_test.dart::换号后迟到304不更新新账号
- Assertion scope: 真实会话控制器退出后以相同令牌重登，迟到 200/304 被拒绝，下一次请求不携带旧 ETag 并得到新结果。
- Coverage note: 真实会话控制器已验证同令牌重新登录拒绝迟到 200/304；页面新账号界面和通知行为仍待确认。

#### Scenario: 缓存读写复核会话与查询代次

- Test/check:
  - [X] pandora_actions/test/field/calendar/calendar_conditional_polling_test.dart::轮询在途主动刷新仍发起完整GET，迟到304不回放
  - [X] pandora_actions/test/core/api/conditional_read_cache_test.dart::过期token读写均被拒绝
  - [ ] pandora_actions/test/core/api/conditional_read_cache_test.dart::过期token304直接丢弃不重试
  - [X] pandora_actions/test/core/api/conditional_read_cache_test.dart::主动完整读取后旧轮询304被拒
  - [X] pandora_actions/test/core/api/backend_api_conditional_test.dart::旧代次200不覆盖新缓存
- Assertion scope: `beginRequest` 捕获的会话/查询代次在缓存 `read`/`write` 时复核；主动完整读取或换会话后旧 token 的 200/304 均不能读回或写入；过期 token 的 304 直接丢弃且不重试，不能只在 UI 层忽略。
- Coverage note: 缓存令牌、旧 200 及控制器请求层迟到 304 不重试已确认；页面界面不回退仍待未确认用例覆盖。
