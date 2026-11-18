# backend--holiday-calendar Test Plan

Spec: [spec.md](spec.md)

## Current Mapping

### Requirement: 节假日日历提供来源无关的公共查询

#### Scenario: 国庆放假与补班

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/HolidayCalendarApiTest.java::rangeIsLeftClosedRightOpenAndCarriesKnownKinds
  - [X] pandora_server/src/com/pandora/server/tests/HolidayCalendarApiTest.java::makeupWeekendAndUnknownAreReportedTruthfully
  - [X] pandora_server/src/com/pandora/server/tests/HolidayCalendarServiceTest.java::holidayRestAndMakeupWorkAreExplicit
  - [X] pandora_server/src/com/pandora/server/tests/HolidayCalendarFallbackSnapshotTest.java::fallbackConnectsToServiceWithoutFabricatingOrdinaryDays
- Assertion scope: 接口对 2026-10-01/02 返回 `HOLIDAY_REST` 且名称为「国庆节」，09-30 为 `REGULAR_WORK` 且无名称；2026-10-10 返回 `MAKEUP_WORK`（名称随夹具为「国庆节后补班」或「国庆节补班」），10-11 为 `WEEKEND_REST`，10-12 为 `UNKNOWN`。服务测试同时断言公告休息/补班日的类型、名称及 `isRestDay()`/`isWorkday()`，不依赖星期推断。

#### Scenario: 普通日期和未知日期

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/HolidayCalendarServiceTest.java::normalWorkdaysAndWeekendsAreDerivedOnlyInsideExplicitCoverage
  - [X] pandora_server/src/com/pandora/server/tests/HolidayCalendarServiceTest.java::outsideCoverageIsUnknownNotWeekend
  - [X] pandora_server/src/com/pandora/server/tests/HolidayCalendarApiTest.java::makeupWeekendAndUnknownAreReportedTruthfully
  - [X] pandora_server/src/com/pandora/server/tests/HolidayCalendarApiTest.java::uncoveredWeekendIsUnknown
  - [X] pandora_server/src/com/pandora/server/tests/HolidayCalendarApiTest.java::exactlyMaximumRangeIsAccepted
- Assertion scope: 明确覆盖内周一至周五为 `REGULAR_WORK`，周六/周日为 `WEEKEND_REST`；覆盖前后分别为 `BEFORE_COVERAGE`/`AFTER_COVERAGE` 的 `UNKNOWN` 且带当前快照元数据。接口对覆盖外的周六 2026-10-17 返回 `UNKNOWN`、无名称；对完全无快照覆盖的 2024 区间返回 366 个条目且首尾均为 `UNKNOWN`。普通周末和未知都不被推断成公告日。

#### Scenario: 跨年和公告年度

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/HolidayCalendarServiceTest.java::rangeIsLeftClosedRightOpenAndCrossesYear
  - [X] pandora_server/src/com/pandora/server/tests/HolidayCalendarServiceTest.java::outsideCoverageIsUnknownNotWeekend
  - [X] pandora_server/src/com/pandora/server/tests/HolidayCalendarDataValidationTest.java::duplicateEntryIsInvalid
  - [X] pandora_server/tools/holiday-import/HolidayCnTest.java::testCrossYear2023
  - [X] pandora_server/tools/holiday-import/HolidayCnTest.java::testConflictAcrossAnnouncementYearsIsFatal
  - [ ] pandora_server/src/com/pandora/server/tests/HolidayCalendarServiceTest.java::crossYearConflictIsUnknownWithEvidence
- Assertion scope: 跨年范围 `[2025-12-31, 2026-01-02)` 只返回 2025-12-31 与 2026-01-01 两天且按日期排序，前者为 `REGULAR_WORK`、后者为 `HOLIDAY_REST`；空区间为空、倒置区间抛错；覆盖外日期为 `UNKNOWN`。适配器测试断言 2023 公告年的 2022-12-31 被纳入且 coverage 起点提前到该日、2024-01-01 不泄漏，跨公告年同日期冲突使整份转换失败；服务层重复条目被拒绝为 `INVALID_DATA` 并查询为 `UNKNOWN`。
- Coverage note: 现有测试确认冲突会被适配器拒绝、坏快照会整体变 `UNKNOWN`，但没有确认“查询层只将冲突日期标为 `UNKNOWN` 并保留证据”的行为；`crossYearConflictIsUnknownWithEvidence` 计划行尚未创建对应测试，保持未勾选。

### Requirement: 来源可替换并披露数据可靠性

#### Scenario: 来源异常与快照保全

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/HolidayCalendarServiceTest.java::refreshFailureKeepsLastGoodSnapshot
  - [X] pandora_server/src/com/pandora/server/tests/HolidayCalendarFallbackServiceTest.java::refreshFailureRetainsPreviousCompleteSnapshot
  - [X] pandora_server/src/com/pandora/server/tests/HolidayCalendarServiceTest.java::restartingWithOldFileDoesNotRefreshFreshness
  - [X] pandora_server/src/com/pandora/server/tests/HolidayCalendarServiceTest.java::staleSnapshotRequiresExplicitOptIn
  - [X] pandora_server/src/com/pandora/server/tests/HolidayCalendarServiceTest.java::metadataRetainsSourceVersionCoverageAndFreshness
  - [X] pandora_server/src/com/pandora/server/tests/HolidayCalendarDataValidationTest.java::duplicateEntryIsInvalid
  - [X] pandora_server/src/com/pandora/server/tests/HolidayCalendarConcurrencyTest.java::replacementNeverExposesPartialSnapshot
- Assertion scope: 坏数据刷新后旧快照仍为原类型、原版本，`lastError` 为 `INVALID_DATA`；主源不可用刷新后仍保留此前可用的主/备快照结果与同一 degradation 段，`lastError` 存在并记录“继续使用可用完整快照/retainedSnapshot”WARN；服务重启/重读旧文件时 `observedAt` 不变，age 与 stale 按显式策略计算，默认过期查询为 `UNKNOWN`，只有 `ALLOW_STALE` 才返回旧值；非法重复条目不会发布。200 次并发刷新期间读者看到的整段范围始终来自同一快照，不会混入部分新旧数据。元数据断言 sourceId/version/coverage/observedAt/loadedAt/stale。
- Coverage note: 来源“超时”没有单独的定时/阻塞用例；现有失败路径用 `SOURCE_UNAVAILABLE` 与 `INVALID_DATA` 覆盖不可用/坏数据语义。

#### Scenario: 发布前的未来年度

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/HolidayCalendarDegradationApiTest.java::fullyUnknownRangeHasNoDiagnostics
  - [X] pandora_server/src/com/pandora/server/tests/HolidayCalendarConfigTest.java::absentSourceStillProvidesServiceWithUnknownResults
  - [X] pandora_server/tools/holiday-import/HolidayCnTest.java::testMissingNextYearIsFatal
  - [X] pandora_server/tools/holiday-import/HolidayCnTest.java::test404IsFatal
  - [X] pandora_server/tools/holiday-import/HolidayCnTest.java::testEmptyDaysIsFatal
  - [X] pandora_server/tools/holiday-import/HolidayCalendarTest.java::testFull2027Requires2028
  - [X] pandora_server/tools/holiday-import/HolidayCalendarTest.java::testPartial2027Without2028
  - [X] pandora_server/tools/holiday-import/HolidayCalendarTest.java::testEmptyDatesIsFatal
  - [X] pandora_server/tools/holiday-import/HolidayCalendarTest.java::test404IsFatal
- Assertion scope: 对无快照覆盖的 2027-12-01 查询返回 `UNKNOWN`、无名称且无 diagnostics；无来源装配返回 `NO_SOURCE`。holiday-cn 缺 Y+1、404、空 `days` 会失败，不会生成快照；holiday-calendar 完整 2027 因缺 2028 失败，显式部分覆盖只到 2027-12-01 且有 34 条条目，空 `dates`/404 失败。
- Coverage note: API 只暴露 `UNKNOWN` kind，未验证独立的“年度未公布/不受支持”原因码；404/空数组的拒绝目前由离线适配器命令断言，未形成服务端接口字段。`HolidayCnTest`/`HolidayCalendarTest` 的 `test*` 是各自 `main` 内调用的检查函数，不能单独运行；执行入口是文件级 `main`。

#### Scenario: 来源独立与响应适配

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/HolidayCalendarServiceTest.java::sourceIdDefaultsToUnknown
  - [X] pandora_server/src/com/pandora/server/tests/HolidayCalendarApiTest.java::rangeIsLeftClosedRightOpenAndCarriesKnownKinds
  - [X] pandora_server/src/com/pandora/server/tests/HolidayCalendarFallbackSnapshotTest.java::fallbackConnectsToServiceWithoutFabricatingOrdinaryDays
  - [X] pandora_server/tools/holiday-import/HolidayCalendarTest.java::testFallbackRegression
  - [X] pandora_actions/test/api_field/holiday_api_test.dart::公共日历请求使用 from/to 左闭右开并映射完整区间
- Assertion scope: 匿名来源默认 sourceId 为 `unknown`；不同来源实现都通过同一个 `HolidayCalendarService` 返回领域结果；API 将领域结果映射为 date/kind/name DTO；第二个适配器用实际 2026/2027 fixtures 生成的 73 条目快照与既有 fallback 逐字节一致；Flutter API 客户端再映射为自身 `HolidayCalendarKind`/`CalendarHolidayMark`。
- Coverage note: 没有单独的接口/ABI 快照来证明“换来源不修改领域合同”；该结论由多来源共用服务、API 与客户端映射测试间接覆盖。

#### Scenario: 公共接口返回未知日期

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/HolidayCalendarApiTest.java::makeupWeekendAndUnknownAreReportedTruthfully
  - [X] pandora_server/src/com/pandora/server/tests/HolidayCalendarApiTest.java::uncoveredWeekendIsUnknown
  - [X] pandora_server/src/com/pandora/server/tests/HolidayCalendarApiTest.java::exactlyMaximumRangeIsAccepted
  - [X] pandora_server/src/com/pandora/server/tests/HolidayCalendarDegradationApiTest.java::fallbackAndUnknownInSameRangeOnlyClaimFallbackDates
- Assertion scope: 抽样日期 2026-10-12 与覆盖外周六 2026-10-17 在 `data[]` 中分别返回 `UNKNOWN` 且无名称；2024-01-01 至 2025-01-01 的 366 天响应长度为 366，且 `data[0]`/`data[365]` 均为 `UNKNOWN`；同一范围混合备选覆盖与未知时，2027-11-30 有备选结果、2027-12-01 为 `UNKNOWN`，diagnostics 只声明 2027-11-30 至 2027-12-01 的备选段。
- Coverage note: 未逐日断言 366 个条目全部为 `UNKNOWN`；只验证响应长度、首尾和上述抽样日期。客户端在失败时继续使用其他业务数据的具体页面证据位于 `frontend--field-holiday-calendar` 的「未知与读取失败」场景。

#### Scenario: holiday-cn 离线接入

- Test/check:
  - [X] pandora_server/tools/holiday-import/HolidayCnTest.java::testReal2026Conversion
  - [X] pandora_server/tools/holiday-import/HolidayCnTest.java::testCrossYear2023
  - [X] pandora_server/tools/holiday-import/HolidayCnTest.java::testConflictAcrossAnnouncementYearsIsFatal
  - [X] pandora_server/tools/holiday-import/HolidayCnTest.java::testPartial2027StopsAtDecember1
  - [X] pandora_server/tools/holiday-import/HolidayCnTest.java::testVerifiedAtIsPreserved
  - [X] pandora_server/src/com/pandora/server/tests/LocalHolidaySnapshotSourceTest.java::bundledSnapshotConnectsHolidayAndMakeupDaysToPublicService
  - [X] pandora_server/src/com/pandora/server/tests/LocalHolidaySnapshotSourceTest.java::networkAddressesCannotBecomeRuntimeDataSources
  - [X] pandora_server/src/com/pandora/server/tests/HolidaySnapshotWiringTest.java::productionConfigurationLoadsBundledSnapshot
- Assertion scope: 实际 2026 数据转换出 `HOLIDAY_REST`/`MAKEUP_WORK`、coverage 与显式 `verifiedAt`；2023 跨年覆盖到 2022-12-31；跨公告年冲突失败；2027 部分覆盖止于 2027-12-01。classpath 快照可驱动真实服务返回 2026/2027 已知日期，HTTP URL 被拒绝并产生错误；生产配置加载本地快照且正常范围无降级诊断。
- Coverage note: `HolidayCnTest` 是无 JUnit 注解的单文件 main 测试入口；其映射有效性和断言已按源码核对，不代表执行结果。行内的 `test*` 名称是 `main` 内调用的检查函数，不是可独立运行的 JUnit 方法。

#### Scenario: 内网服务端调用

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/LocalHolidaySnapshotSourceTest.java::bundledSnapshotConnectsHolidayAndMakeupDaysToPublicService
  - [X] pandora_server/src/com/pandora/server/tests/LocalHolidaySnapshotSourceTest.java::networkAddressesCannotBecomeRuntimeDataSources
  - [X] pandora_server/src/com/pandora/server/tests/LocalHolidaySnapshotSourceTest.java::missingOrInvalidSnapshotNeverInventsOrdinaryDays
  - [X] pandora_server/src/com/pandora/server/tests/HolidaySnapshotWiringTest.java::productionConfigurationLoadsBundledSnapshot
- Assertion scope: `classpath:holiday-calendar/snapshot.json` 在内网环境驱动服务返回国庆休息日、补班日和覆盖边界外的 `UNKNOWN`；`https://example.invalid/...` 不能成为运行时来源且查询为 `UNKNOWN`、`lastError` 存在；损坏的本地快照不会按星期伪造普通日并保留错误；生产配置成功装载本地快照且正常查询无降级 diagnostics。
- Coverage note: `missingOrInvalidSnapshotNeverInventsOrdinaryDays` 实际只写入损坏 JSON，未单独覆盖文件不存在；I/O 缺失路径无断言。

### Requirement: 备选来源的降级可审计

#### Scenario: 主来源故障且备选可用

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/HolidayCalendarFallbackServiceTest.java::mixedRangeUsesCorrectSourcePerDate
  - [X] pandora_server/src/com/pandora/server/tests/HolidayCalendarFallbackServiceTest.java::unavailablePrimaryFallsBackOnlyForCoveredDates
  - [X] pandora_server/src/com/pandora/server/tests/HolidayCalendarFallbackServiceTest.java::missingPrimaryUsesFallbackWithNoPrimaryReason
  - [X] pandora_server/src/com/pandora/server/tests/HolidayCalendarFallbackServiceTest.java::fullyPrimaryRangeHasNoDiagnosticsOrFallbackLog
  - [X] pandora_server/src/com/pandora/server/tests/HolidayCalendarFallbackServiceTest.java::fallbackPreservesMakeupWorkType
  - [X] pandora_server/src/com/pandora/server/tests/HolidayCalendarFallbackWiringTest.java::failingPrimaryWiresBundledFallbackThroughProductionConfig
  - [X] pandora_server/src/com/pandora/server/tests/HolidayCalendarDegradationApiTest.java::mixedRangeAddsOnlyFallbackSegmentsToDiagnostics
  - [X] pandora_server/src/com/pandora/server/tests/HolidayCalendarDegradationApiTest.java::fullyPrimaryRangeHasNoDiagnostics
  - [X] pandora_server/src/com/pandora/server/tests/HolidayCalendarFallbackSnapshotTest.java::fallbackSnapshotHasVerifiableProvenance
  - [X] pandora_server/src/com/pandora/server/tests/HolidayCalendarFallbackSnapshotTest.java::fallbackAgreesWithVerifiedPrimaryOnEveryDateAndType
- Assertion scope: 同次范围逐日来源正确（主源、备选补班、普通工作日），备选补班保持 `MAKEUP_WORK`；diagnostics 含 primary/fallback sourceId、fallback observedAt、coverage 和仅实际影响区间；WARN 日志含范围、原因、`affectedRanges` 与时间；整段主源覆盖时 diagnostics 为空且无范围降级日志；未配置主源时原因为 `NO_PRIMARY_SOURCE`；生产装配在 primary 失败时连到备选；备选快照断言独立 sourceId、version、observedAt、coverage、73 条与 MIT 许可，且与主快照的 73 个日期/类型及 coverage 完全一致。

#### Scenario: 双来源均不可用

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/HolidayCalendarFallbackServiceTest.java::bothSourcesUnavailableWithoutFakeDegradation
  - [X] pandora_server/src/com/pandora/server/tests/HolidayCalendarFallbackServiceTest.java::staleFallbackIsNotPublishedOrDiagnosed
  - [X] pandora_server/src/com/pandora/server/tests/HolidayCalendarFallbackServiceTest.java::uncoveredDatesAreUnknownWithoutFakeDegradation
  - [X] pandora_server/src/com/pandora/server/tests/HolidayCalendarDegradationApiTest.java::fullyUnknownRangeHasNoDiagnostics
- Assertion scope: 主源不可用且备选非法时所有日期为 `UNKNOWN`、metadata 为空、degradation 为空、无“范围使用备选源”WARN，并记录“主备来源均无可用快照”ERROR；过期备选不发布、不诊断；两源均无覆盖的边界日期为 `UNKNOWN` 且不产生 diagnostics；HTTP 层同样无 diagnostics。

#### Scenario: 主来源恢复

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/HolidayCalendarFallbackServiceTest.java::primaryRecoveryClearsRangeDiagnosticsAndLogsStateChange
  - [X] pandora_server/src/com/pandora/server/tests/HolidaySnapshotWiringTest.java::productionConfigurationLoadsBundledSnapshot
- Assertion scope: 先由故障主源降级到备选时产生 `SOURCE_UNAVAILABLE` diagnostics 和一次范围 WARN；refresh 恢复主源后记录“主源恢复可用”INFO，后续同一范围 diagnostics 为空，抽样的前两日回到主源结果，范围 WARN 计数不再增加。正常生产装配范围无降级 diagnostics。
