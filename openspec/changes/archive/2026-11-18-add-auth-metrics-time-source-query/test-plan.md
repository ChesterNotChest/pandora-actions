# Test Plan

skip_specs: true。现有 `backend--user` 已定义认证/防护计数可按时间与来源过滤；本变更只补实现，不新增或修改业务场景，不伪造 delta spec 映射。

## Mechanical checks

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AuthMetricsQueryTest.java::queryFiltersByHalfOpenTimeRangeAndSource
  - [X] pandora_server/src/com/pandora/server/tests/AuthMetricsQueryTest.java::queryReturnsAllRequiredEventCategoriesAndZeroForMissing
  - [X] pandora_server/src/com/pandora/server/tests/AuthMetricsQueryTest.java::queryTreatsFromInclusiveAndToExclusive
  - [X] pandora_server/src/com/pandora/server/tests/AuthMetricsQueryTest.java::queryRejectsMissingOrInvertedRange
  - [X] pandora_server/src/com/pandora/server/tests/AuthMetricsQueryTest.java::ringBufferDropsOldestAndReportsExactTruncation
  - [X] pandora_server/src/com/pandora/server/tests/AuthMetricsQueryTest.java::overwriteAtSameTimestampStillReportsTruncation
  - [X] pandora_server/src/com/pandora/server/tests/AuthMetricsQueryTest.java::truncationRespectsSourceFilter
  - [X] pandora_server/src/com/pandora/server/tests/AuthMetricsQueryTest.java::concurrentOverflowAtSameTimestampReportsTruncation
  - [X] pandora_server/src/com/pandora/server/tests/AuthMetricsQueryTest.java::overwrittenSampleNewerThanOldestRetainedIsReported
  - [X] pandora_server/src/com/pandora/server/tests/AuthMetricsQueryTest.java::droppedSourceTrackingOverflowNeverHidesTruncation
  - [X] pandora_server/src/com/pandora/server/tests/AuthMetricsQueryTest.java::longSourceIsBoundedAndFilteredByExactValue
  - [X] pandora_server/src/com/pandora/server/tests/AuthMetricsQueryTest.java::controlCharactersInSourceAreEscapedInLogsAndFilterable
  - [X] pandora_server/src/com/pandora/server/tests/AuthMetricsQueryTest.java::concurrentRecordsAndQueriesRemainConsistent
  - [X] pandora_server/src/com/pandora/server/tests/AuthMetricsQueryTest.java::concurrentWritesAndQueriesRemainConsistent
  - [X] pandora_server/src/com/pandora/server/tests/AuthMetricsApiTest.java::adminQueriesAuthMetricsByTimeAndSource
  - [X] pandora_server/src/com/pandora/server/tests/AuthMetricsApiTest.java::adminFiltersByStableSourceKey
  - [X] pandora_server/src/com/pandora/server/tests/AuthMetricsApiTest.java::sourceAndSourceKeyAreMutuallyExclusive
  - [X] pandora_server/src/com/pandora/server/tests/AuthMetricsApiTest.java::malformedSourceKeyReturnsFieldValidation
  - [X] pandora_server/src/com/pandora/server/tests/AuthMetricsApiTest.java::emptyBufferReturnsNullOldestAndZeroCounts
  - [X] pandora_server/src/com/pandora/server/tests/AuthMetricsApiTest.java::nonAdminCannotReadAuthMetrics
  - [X] pandora_server/src/com/pandora/server/tests/AuthMetricsApiTest.java::nonAdminMissingTimeParamsStillForbidden
  - [X] pandora_server/src/com/pandora/server/tests/AuthMetricsApiTest.java::adminMissingFromReturnsFieldValidation
  - [X] pandora_server/src/com/pandora/server/tests/AuthMetricsApiTest.java::adminMalformedTimeReturnsFieldValidation
  - [X] pandora_server/src/com/pandora/server/tests/AuthMetricsApiTest.java::invalidRangeReturnsValidationFailure
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::oneTimePasswordIsNotLoggedOnCreateOrReset
  - [X] pandora_server/src/com/pandora/server/tests/AuditSnapshotResponseTest.java::pageContainsStableIdsResultsAndSeparateSnapshotFlags
- Assertion scope: 真实 `AuthMetrics` 使用固定时钟。正常用例必须记录并断言 `ATTEMPT`、`FAILURE`、`GUARD_TRIGGERED`、`REJECTED` 四类计数，并断言未发生的事件类型为 0；来源与 `[from,to)` 同时过滤；from 命中、to 不命中；空白 source 不筛选，非空 source 精确匹配；超长来源按同一稳定键筛选，仅前缀相同的不同长来源不得命中；日志中的 `sourceKey` 固定为 `h:` + 64 位十六进制 SHA-256，可直接用于筛选且不含原文；`sourceDisplay` 可能截断/转义，不能作为筛选值；来源/账号日志限长并转义换行/回车/制表/ESC，不产生多行日志；`source` 与 `sourceKey` 互斥，非法键返回字段级 400。null/from>=to 返回 `VALIDATION_FAILED`；空缓冲真实 API 返回 `oldestRetainedAt=null`、counts 全 0；建立/重置一次性口令在日志捕获中不得出现。HTTP 访问日志/请求 URL 未做断言：当前未启用 Tomcat access log，也没有请求 URL 日志代码，直接测试需要新增生产配置，属于明确限制。容量 2 时写入 3 条：查询只统计保留的 2 条，`droppedSinceStartup=1`，`oldestRetainedAt` 为第二条时间；`from` 早于该时间时 `truncated=true`，`from` 等于该时间且被覆盖样本更早时 `truncated=false`；全量 `snapshot()` 仍统计 3 条。容量 1 在同一毫秒写入 2 条必须报告 `truncated=true`，不能因 `from == oldestRetainedAt` 漏报。来源过滤下，只被覆盖来源的报告截断，未被覆盖来源不报告；被覆盖来源时间晚于仍保留最旧样本（时钟回拨/并发乱序）仍报告；被覆盖来源超过 256 个、其范围已被淘汰时仍保守报告。并发覆盖且时间戳相同时必须报告截断，计数只含保留样本而全量快照含全部事件。容量足够且不发生覆盖的多线程写入用例，查询总数与全量快照相等；另有写入与查询同时运行且容量不足的用例：每个响应计数总和等于命中样本数，`droppedSinceStartup>0` 时 `truncated=true`、否则 `false`，`sampledEvents` 不超过容量；最终命中样本数等于容量，全量快照等于总写入数，`droppedSinceStartup` 等于总写入数减容量。HTTP 层使用真实控制器、真实 `PermissionService` 与 `audt` 矩阵替身：ADMIN 放行，EMPLOYEE 拒绝；EMPLOYEE 缺少时间参数仍先 403 且无字段错误，ADMIN 缺参返回字段级 400，非法日期/区间 400；响应 data 仅 7 个字段（from/to/counts/sampledEvents/droppedSinceStartup/oldestRetainedAt/truncated），counts 仅 9 个事件键，不含来源原值、来源键、账号、密码、散列、令牌或访问凭据。`AuditSnapshotResponseTest` 映射控制器构造器新增依赖后的回归范围。
- Coverage note: 定位已创建且断言已核对；勾选只表示测试映射确认，不代表执行结果被记入本计划。四类事件类别是 SPEC 的最低要求，不以单一事件类型代替。

## Contract and regression checks

- Test/check:
  - [ ] python scripts/ci/check_contract.py --refresh
  - [X] python scripts/ci/check_contract.py
  - [X] mvn -B -ntp -f pandora_server/pom.xml -Dtest=AuthMetricsQueryTest,AuthMetricsApiTest,AuditSnapshotResponseTest,AuthControllerTest,AuthServiceTest test
  - [X] mvn -B -ntp -f pandora_server/pom.xml -Dtest=UserServiceTest#oneTimePasswordIsNotLoggedOnCreateOrReset test
  - [X] mvn -B -ntp -f pandora_server/pom.xml -Dtest=RolePermissionMysqlTest test
- Assertion scope: 契约脚本从真实服务导出 `/v3/api-docs`，先刷新并提交两份 OpenAPI 快照，再重新生成 Dart 客户端、运行 `flutter analyze` 和漂移检查；`AuthMetricsResponse.oldestRetainedAt` 在 OAS 3.1 契约中显式包含 null 类型，查询端点包含可选 `sourceKey`；无漂移时第二条命令返回 0。Maven 定向套件运行新增服务/API、认证控制器和更新后的审计响应测试。`RolePermissionMysqlTest` 在隔离 MySQL 环境验证 `audt` 矩阵仍只允许 ADMIN 的 `mng:view:audt`，其余职位为 `stp:view:audt`；需要 `PANDORA_MYSQL_TEST=true`、独立 `pandora_ci_*` 库和契约脚本所需 CI 数据库变量。
- Coverage note: 契约刷新会写两份快照和生成客户端；必须由生成器产生，不手工编辑。`--refresh` 只用于需要重写快照时；本映射把不带 refresh 的导出/比较/生成/analyze/漂移检查作为常规契约检查。运行结果不写入本计划，见 tasks.md 或运行日志。
