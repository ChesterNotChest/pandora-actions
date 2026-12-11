# Test Plan

<!-- Mapping only. New tests are planned and remain unchecked until created and their assertions are reviewed. -->

## standard--conditional-read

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
- Assertion scope: 首次完整读取建立表示后，同一账号/查询/分页在依赖未变化时携带匹配 ETag，认证、必要的当前权限检查及轻量修订读取仍执行；返回 304 且列表仓储查询、关联数据组装、排序分页和 JSON 序列化调用次数不增加。通过真实入口的查询调用记录及组件调用断言验证提前结束，不仅检查响应状态。
- Coverage note: 现有用例覆盖整个控制器链未调用及真实列表查询计数；仍需核对其余列出的具体组件调用。

#### Scenario: 相关写入与权限变化使旧表示失效

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/ConditionalReadMultiInstanceMysqlTest.java::secondServiceProcessInvalidatesFirstProcessIndex
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/ConditionalReadMultiInstanceMysqlTest.java::twoIndependentIndexesObserveCommittedBusinessWrite
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationConditionalHttpMysqlTest.java::departmentLeaderAppointmentAdvancesAuthorizationOncePerChange
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationConditionalHttpMysqlTest.java::teamAssignmentAdvancesAuthorizationOncePerChange
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationConditionalHttpMysqlTest.java::permissionConfigurationAdvancesAuthorizationAndRemainsIdempotent
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskConditionalGetMysqlTest.java::taskTagChangeInvalidatesRepresentation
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
- Assertion scope: 分别经真实业务写入改变任务字段/删除、关联人/标签、负责人、人员部门/团队、离职/复职、任命、组织及角色权限，或通知事件/收件关系/读态/个人删除，验证对应 scope 的已提交修订变化；影响当前表示后旧 ETag 不能提前 304，重新读取并返回 200、新正文及新 ETag。权限与通知变化不依赖更新任务 updatedAt。业务回滚时修订号也回滚；两个独立表示索引共享数据库修订，另一实例写入同样使旧表示失效。核查当前仓库没有通知到期清理入口；以后引入时必须在同一写事务更新修订。
- Coverage note: 真实写入已覆盖任务、标签、关联人、人员状态/团队/负责人、权限配置、通知以及历史恢复；独立索引、另一数据库连接及第二个 Spring 服务进程的业务写入均已验证；跨进程测试用数据库计数模拟响应链，真实列表 HTTP 行为由其他用例覆盖，其余未确认路径仍保留。

#### Scenario: 无服务端表示或时间资格到期时重新计算

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/ConditionalRepresentationIndexTest.java::isolatesQueriesAndSessionsAndExpiresAtBoundary
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/ConditionalRepresentationIndexTest.java::rejectsConcurrentWritesAndEvictsLeastRecentlyUsed
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskConditionalGetMysqlTest.java::concurrentCommitDoesNotRegisterTheEarlierRepresentation
  - [ ] pandora_server/src/com/pandora/server/tests/shared/ConditionalGetFilterTest.java::无索引或时间边界到达重新计算
  - [ ] pandora_server/src/com/pandora/server/tests/TaskTest/TaskConditionalGetMysqlTest.java::并发写入不登记旧结果为新修订
- Assertion scope: 服务端索引首次为空、LRU 淘汰或进程重建后，即使请求携带旧 ETag 也先完整读取；审查两个列表及其权限路径是否存在时间驱动资格，存在时用受控时钟推进真实边界并验证修订号未变也重新计算；当前无此资格时以索引组件的受控边界测试验证到期机制，不虚构业务到期时间。表示不变可 304、变化则 200。控制完整读取期间的另一事务提交，前后修订不同则不登记索引，下次请求重新计算，旧结果不被标记为新修订有效表示。
- Coverage note: 索引边界、淘汰及读取中并发修订已有测试；业务路径无时间资格的审查和其余完整读取场景仍需核对。

#### Scenario: 影响完整授权表示的变化返回 200

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskConditionalGetMysqlTest.java::changedTaskDeadlineUpdatesOrderAndEtag
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskConditionalGetMysqlTest.java::taskTagChangeInvalidatesRepresentation
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskConditionalGetMysqlTest.java::changedAssigneesInvalidateTaskRepresentation
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationConditionalHttpMysqlTest.java::newAndDeletedNotificationsUpdateTotalAndOrder
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskConditionalGetMysqlTest.java::departmentArchiveChangesAuthorizedTaskRepresentation
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationConditionalHttpMysqlTest.java::readStateChangeReturns200WithUpdatedRepresentation
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationConditionalHttpMysqlTest.java::visibilityChangeReturns200WithNewRepresentation
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationConditionalHttpMysqlTest.java::personalDeleteChangesTotalAndInvalidatesOldEtag
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationConditionalGetMysqlTest.java::读态删除失权归档变化返回200新ETag
  - [ ] pandora_server/src/com/pandora/server/tests/TaskTest/TaskConditionalGetMysqlTest.java::权限与total排序变化返回200新ETag
  - [ ] pandora_server/src/com/pandora/server/tests/shared/ConditionalGetFilterTest.java::旧ETag在正文变化后不返回304
- Assertion scope: 同一账号下修改 `readAt`、个人删除、收件失权、任务归档/权限、`total` 或排序，且这些变化改变完整授权响应的字段、集合、计数或操作资格时，旧 ETag 请求返回 200 与完整新正文、新 ETag；不返回 304、不返回旧 total/顺序。
- Coverage note: 通知读态、可见性、删除与排序，以及部门归档、关联人筛选和任务截止时间变更导致的排序变化均已有断言；其他权限变化仍待未确认测试覆盖。

#### Scenario: 无关变化但完整表示相同可 304

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationConditionalHttpMysqlTest.java::unrelatedTaskWriteRecomputesUnchangedNotificationRepresentation
  - [ ] pandora_server/src/com/pandora/server/tests/shared/ConditionalGetFilterTest.java::无关变化相同表示仍304
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationConditionalGetMysqlTest.java::无关字段变化仍304
- Assertion scope: 数据库或其他事实变化但完整授权响应的字段、集合、计数、顺序与操作资格完全不变时，携带同一 ETag 返回 304 与相同 ETag；不因无关变化强制 200。粗粒度修订变化可使索引失效并重新计算正文，计算后正文相同仍为 304；不将任务 updatedAt 当作全部依赖的变更依据。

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
  - [ ] pandora_actions/test/field/calendar/calendar_conditional_polling_test.dart::304保留任务滚动与选择
  - [ ] pandora_actions/test/api_field/notification_api_repository_test.dart::conditional分页经FieldApi桥接
- Assertion scope: 304 不抛错、不返回空集合；返回缓存中的相同数据；月视图任务、滚动位置、选择状态不变，不显示加载/刷新提示。

#### Scenario: 200 完整替换而非合并

- Test/check:
  - [X] pandora_actions/test/core/api/backend_api_conditional_test.dart::200完整替换不合并旧items
  - [ ] pandora_actions/test/field/calendar/calendar_conditional_polling_test.dart::200替换完整月份与分页
- Assertion scope: 200 后缓存与界面只保留新响应的 items、total、last 和顺序；旧条目、旧 total、旧 ETag 不残留；同 key 只保留最新 entry。
- Coverage note: 已确认缓存页替换；日历界面替换和多个新条目的排序仍待页面测试覆盖。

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
- Coverage note: 控制器和页面刷新回调经真实 BackendApi 与模拟 HTTP 确认播种、迟到 304 不回退及下一轮新 ETag；实际下拉手势仍待确认。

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
- Assertion scope: TLS/连接/超时映射既有失败类别，不清会话、不清有效缓存；不把失败当 304，不返回旧数据冒充新结果；月视图保留已有任务与滚动位置。虚拟时钟验证连续失败后间隔依次 30、60、120 秒并封顶，无并行计时或重叠请求；200/304 或主动刷新成功后恢复 15 秒，不可见时取消并在恢复时重新计时。
- Coverage note: API TLS 测试验证未触发模拟会话回调并保留缓存，超时测试验证不回放；页面使用真实会话控制器与模拟传输验证 TLS、连接失败及超时后登录、文本和滚动保留。其他恢复与可见性行为仍待确认。

#### Scenario: 退出或换号拒绝迟到响应

- Test/check:
  - [X] pandora_actions/test/core/api/backend_api_conditional_test.dart::退出后同令牌重新登录拒绝迟到200并清空缓存
  - [X] pandora_actions/test/core/api/backend_api_conditional_test.dart::退出后同令牌重新登录拒绝迟到304并清空缓存
  - [ ] pandora_actions/test/core/api/conditional_read_cache_test.dart::迟到响应不写新会话
  - [ ] pandora_actions/test/field/calendar/calendar_conditional_polling_test.dart::换号后迟到304不更新新账号
- Assertion scope: 退出/换号后清除缓存并递增会话代次；在途 200/304 不写入新缓存、不更新新账号界面、不发布通知。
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

## frontend--field-calendar

### Requirement: 月视图 15 秒轮询使用条件读取

#### Scenario: 定时轮询 304 保持现有内容

- Test/check:
  - [X] pandora_actions/test/field/calendar/calendar_conditional_polling_test.dart::真实条件请求304保留月视图任务与滚动
  - [X] pandora_actions/test/field/calendar/calendar_conditional_polling_test.dart::定时轮询使用条件读取且无变化保留任务
  - [ ] pandora_actions/test/field/calendar/calendar_conditional_polling_test.dart::15秒条件请求304保持任务滚动与选择
  - [X] pandora_actions/test/field/calendar/calendar_conditional_polling_test.dart::304不显示加载或刷新提示
- Assertion scope: 15 秒后发出带 `If-None-Match` 的请求并返回 304；任务、滚动位置、选择状态不变；无加载/刷新浮层、无空态、无错误提示。
- Coverage note: 当前页面测试经模拟仓储确认条件意图、任务和滚动位置；模拟仓储的在途和完成状态不显示加载/刷新指示器；真实条件头、模拟 HTTP 304 及滚动位置已在页面测试确认；页面选择状态及其他错误提示仍待确认。

#### Scenario: 定时轮询 200 替换完整范围

- Test/check:
  - [X] pandora_actions/test/field/calendar/calendar_conditional_polling_test.dart::条件轮询200替换月视图任务
  - [ ] pandora_actions/test/field/calendar/calendar_conditional_polling_test.dart::200替换完整月份与分页
- Assertion scope: 200 后用新 items/total/last 替换对应月份/分页；旧任务不残留、不拼接旧 total；滚动位置不变。
- Coverage note: 当前页面测试仅确认模拟仓储返回的两个新任务替换旧任务；真实 200 分页、total、缓存和滚动位置仍待确认。

#### Scenario: 进入返回与主动刷新仍为普通 GET

- Test/check:
  - [X] pandora_actions/test/field/calendar/calendar_active_refresh_test.dart::数据区重试发普通GET
  - [X] pandora_actions/test/field/calendar/calendar_conditional_polling_test.dart::页面主动刷新不被在途304覆盖
  - [X] pandora_actions/test/field/calendar/calendar_active_refresh_test.dart::进入返回不发If-None-Match
  - [ ] pandora_actions/test/field/calendar/calendar_active_refresh_test.dart::下拉刷新与重试发普通GET
- Assertion scope: 页面测试断言进入、切换返回、数据区重试及刷新回调的请求不带 `If-None-Match`；重试成功后重试控件消失，刷新竞态测试确认新任务显示。
- Coverage note: 进入、返回和重试后的界面数据及缓存更新尚未逐项断言；进入或返回时同查询轮询在途是否吞掉完整读取，以及实际下拉手势仍待确认。这些仍是场景要求。

#### Scenario: 主动完整读取播种缓存且旧 304 不回放

- Test/check:
  - [X] pandora_actions/test/field/calendar/calendar_conditional_polling_test.dart::页面主动刷新不被在途304覆盖
  - [X] pandora_actions/test/field/calendar/calendar_conditional_polling_test.dart::轮询在途主动刷新仍发起完整GET，迟到304不回放
  - [ ] pandora_actions/test/field/calendar/calendar_active_refresh_test.dart::主动刷新播种缓存
  - [ ] pandora_actions/test/field/calendar/calendar_conditional_polling_test.dart::旧轮询304不回放覆盖主动刷新
- Assertion scope: 主动完整读取不带条件头，200 后播种同一查询缓存；旧轮询 304 迟到时按代次丢弃；下一次定时轮询 304 复用主动刷新后的数据与 ETag。
- Coverage note: 页面刷新回调与模拟 HTTP 链路已验证新任务不被迟到 304 覆盖；实际下拉手势仍待确认。

#### Scenario: 同一查询主动刷新不被轮询合并吞掉

- Test/check:
  - [X] pandora_actions/test/field/calendar/calendar_conditional_polling_test.dart::页面主动刷新不被在途304覆盖
  - [X] pandora_actions/test/field/calendar/calendar_conditional_polling_test.dart::轮询在途主动刷新仍发起完整GET，迟到304不回放
  - [X] pandora_actions/test/core/ui/load_coordinator_test.dart::主动完整刷新不被在途条件轮询合并
  - [ ] pandora_actions/test/field/calendar/calendar_conditional_polling_test.dart::轮询在途主动刷新仍发起完整GET
  - [ ] pandora_actions/test/field/calendar/calendar_conditional_polling_test.dart::主动刷新不被轮询合并吞掉
- Assertion scope: 同一 key 的 conditionalPoll 在途时，`LoadCoordinator` 不得直接返回旧 inFlight 吞掉 fullRefresh；旧轮询 epoch 作废，新的完整 GET 发出且不带 `If-None-Match`。
- Coverage note: 控制器及页面刷新回调经真实 BackendApi 与模拟 HTTP 验证完整 GET、旧轮询作废及新 ETag；实际下拉手势、进入或返回时遇到同查询在途轮询的页面行为仍待确认。

#### Scenario: 全部 304 与混合 200/304 分页

- Test/check:
  - [X] pandora_actions/test/core/ui/load_coordinator_test.dart::条件轮询无变化保留对象且不通知
  - [X] pandora_actions/test/api_field/calendar_api_test.dart::混合 304 与 200 分页组成完整范围
  - [ ] pandora_actions/test/core/ui/load_coordinator_test.dart::LoadNoChange保留原data与ready相位
  - [ ] pandora_actions/test/field/calendar/calendar_conditional_polling_test.dart::全部304保留原范围且无loading刷新
  - [X] pandora_actions/test/field/calendar/calendar_conditional_polling_test.dart::混合200304组成完整范围
- Assertion scope: 缓存与已发布范围一致且原状态为 ready 时，全部页 304 的 `LoadNoChange` 不写 `entry.data`、保留原对象与 ready 相位、清 inFlight 且不通知重建；页面不出现 loading/refreshing，任务/滚动/选择不变；混合时 304 页用缓存、200 页新数据组成完整范围，304 页不重新请求、不丢失，200 页替换其数据，不把单页 ETag 当整月。
- Coverage note: 已确认用例覆盖协调器无变化和仓储混合分页的部分行为；仓储和控制器层已断言混合结果中的缓存页完整保留；全 304 页面选择、加载状态及页面层混合分页仍待确认。

#### Scenario: 部分分页更新后读取失败并恢复

- Test/check:
  - [X] pandora_actions/test/field/calendar/calendar_conditional_polling_test.dart::真实条件缓存部分分页失败后全304恢复完整范围
  - [X] pandora_actions/test/field/calendar/calendar_conditional_polling_test.dart::部分分页已更新但后页失败，随后全304仍发布完整范围
  - [X] pandora_actions/test/core/ui/load_coordinator_test.dart::达到超时即失败，随后响应不改写页面
  - [X] pandora_actions/test/field/calendar/calendar_conditional_polling_test.dart::范围超时后旧轮次停止分页且重试发布缓存
- Assertion scope: 后页失败时不发布部分范围；后续全部 304 仍从缓存组合并发布之前未发布的变化。超时回调标记范围需发布、作废旧轮次，迟到请求不能继续分页或覆盖新范围。
- Coverage note: 页面测试使用模拟仓储；控制器集成测试经真实条件缓存和 HTTP 304 验证多页重组与保留。

#### Scenario: 非静默失败后条件读取恢复

- Test/check:
  - [X] pandora_actions/test/core/ui/load_coordinator_test.dart::非静默失败后的304通知恢复，但不替换原数据
  - [X] pandora_actions/test/core/ui/load_coordinator_test.dart::条件轮询无变化保留对象且不通知
- Assertion scope: 原范围对象保持不变，失败相位恢复 ready 时通知一次；已经 ready 的全 304 不通知重建。

#### Scenario: 401 或 403 停止定时器

- Test/check:
  - [X] pandora_actions/test/field/calendar/calendar_conditional_polling_test.dart::401清缓存并停止日历轮询，同时保持会话语义
  - [X] pandora_actions/test/field/calendar/calendar_conditional_polling_test.dart::403清缓存并停止日历轮询，同时保持会话语义
  - [X] pandora_actions/test/field/calendar/calendar_conditional_polling_test.dart::401条件请求失败后页面停止轮询
  - [X] pandora_actions/test/field/calendar/calendar_conditional_polling_test.dart::403条件请求失败后页面停止轮询
  - [X] pandora_actions/test/field/calendar/calendar_conditional_polling_test.dart::拒绝访问后停止轮询
  - [ ] pandora_actions/test/field/calendar/calendar_conditional_polling_test.dart::401403经CalendarFailure停止计时
  - [ ] pandora_actions/test/field/calendar/calendar_conditional_polling_test.dart::401停止计时并清缓存
  - [ ] pandora_actions/test/field/calendar/calendar_conditional_polling_test.dart::403停止计时保持登录
- Assertion scope: 401/403 经 `CalendarFailure(kind: denied)` 传到控制器，`pollingStopped` 置位并通知页面取消 15 秒计时；401 触发既有会话失效，403 保持登录；缓存清空，重新读取不使用旧 ETag。
- Coverage note: 页面测试经真实 BackendApi 与模拟 HTTP 验证停轮询；控制器链路另外验证缓存清理、会话回调和重新读取不带旧 ETag，页面层单一完整链路仍待确认。

#### Scenario: TLS 或网络失败保留内容

- Test/check:
  - [X] pandora_actions/test/field/calendar/calendar_conditional_polling_test.dart::连接失败保留任务与滚动位置
  - [X] pandora_actions/test/field/calendar/calendar_conditional_polling_test.dart::超时失败保留任务与滚动位置
  - [X] pandora_actions/test/field/calendar/calendar_conditional_polling_test.dart::TLS失败保留任务与滚动位置
  - [X] pandora_actions/test/field/calendar/calendar_conditional_polling_test.dart::退避期间主动完整刷新不受阻且成功后重置计时
  - [ ] pandora_actions/test/field/calendar/calendar_conditional_polling_test.dart::TLS超时保留内容与会话
  - [X] pandora_actions/test/field/calendar/calendar_conditional_polling_test.dart::网络失败退避并在成功后恢复
- Assertion scope: 页面用例用真实会话控制器及模拟传输验证 TLS、连接失败及超时时任务、滚动位置和登录状态保留，无错误对话框或指定错误提示，恢复后继续带 ETag；模拟超时用例验证退避间隔 30、60、120 秒并封顶，主动刷新不受阻且成功后恢复 15 秒。
- Coverage note: 以上页面链路使用模拟鉴权仓储及传输，并未验证真实网络或服务端会话；其他未确认用例仍保留。

#### Scenario: 计时与停启规则不变

- Test/check:
  - [X] pandora_actions/test/field/calendar/calendar_month_polling_test.dart::切到日视图后停止轮询
  - [X] pandora_actions/test/field/calendar/calendar_month_polling_test.dart::月视图可见时每 15 秒静默刷新一次
  - [X] pandora_actions/test/field/calendar/calendar_month_polling_test.dart::切到周视图后停止轮询
  - [X] pandora_actions/test/field/calendar/calendar_month_polling_test.dart::页面不可见时不启动轮询
  - [X] pandora_actions/test/field/calendar/calendar_month_polling_test.dart::被详情遮挡时切后台再恢复，不重启月视图轮询
  - [X] pandora_actions/test/field/calendar/calendar_month_polling_test.dart::应用在后台时首次构建不发起读取
  - [X] pandora_actions/test/field/calendar/calendar_conditional_polling_test.dart::耗时成功后从完成时刻重新计时
- Assertion scope: 既有用例断言月视图可见时 15 秒触发一次仓库读取、切周视图/不可见/后台/被详情遮挡时停止计时、恢复月视图后重新计时；不涉及 HTTP 头或缓存。新增测试以受控耗时请求及虚拟时钟断言成功完成前不重叠，完成后未满 15 秒不读取、满 15 秒读取；网络失败退避测试覆盖失败例外和恢复。
- Coverage note: 日、周视图切换停止计时均已有断言；这些是计时与可见性回归；条件请求头、304/200、缓存代次和主动刷新竞态由本变更拟建日历/客户端用例覆盖。
