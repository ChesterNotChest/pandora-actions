# backend--holiday-calendar Test Plan

Spec: [spec.md](spec.md)

## Current Mapping

### Requirement: 节假日日历提供来源无关的公共查询

#### Scenario: 国庆放假与补班

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/HolidayCalendarTest/HolidayCalendarApiTest.java::rangeIsLeftClosedRightOpenAndCarriesKnownKinds
  - [X] pandora_server/src/com/pandora/server/tests/HolidayCalendarTest/HolidayCalendarApiTest.java::makeupWeekendAndUnknownAreReportedTruthfully
  - [X] pandora_server/src/com/pandora/server/tests/HolidayCalendarTest/HolidayCalendarServiceTest.java::holidayRestAndMakeupWorkAreExplicit
  - [X] pandora_server/src/com/pandora/server/tests/HolidayCalendarTest/HolidayCalendarFallbackSnapshotTest.java::fallbackConnectsToServiceWithoutFabricatingOrdinaryDays
- Assertion scope: 接口对 2026-10-01/02 返回 `HOLIDAY_REST` 且名称为「国庆节」，09-30 为 `REGULAR_WORK` 且无名称；2026-10-10 返回 `MAKEUP_WORK`（名称随夹具为「国庆节后补班」或「国庆节补班」），10-11 为 `WEEKEND_REST`，10-12 为 `UNKNOWN`。服务测试同时断言公告休息/补班日的类型、名称及 `isRestDay()`/`isWorkday()`，不依赖星期推断。

#### Scenario: 普通日期和未知日期

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/HolidayCalendarTest/HolidayCalendarServiceTest.java::normalWorkdaysAndWeekendsAreDerivedOnlyInsideExplicitCoverage
  - [X] pandora_server/src/com/pandora/server/tests/HolidayCalendarTest/HolidayCalendarServiceTest.java::outsideCoverageIsUnknownNotWeekend
  - [X] pandora_server/src/com/pandora/server/tests/HolidayCalendarTest/HolidayCalendarApiTest.java::makeupWeekendAndUnknownAreReportedTruthfully
  - [X] pandora_server/src/com/pandora/server/tests/HolidayCalendarTest/HolidayCalendarApiTest.java::uncoveredWeekendIsUnknown
  - [X] pandora_server/src/com/pandora/server/tests/HolidayCalendarTest/HolidayCalendarApiTest.java::exactlyMaximumRangeIsAccepted
- Assertion scope: 明确覆盖内周一至周五为 `REGULAR_WORK`，周六/周日为 `WEEKEND_REST`；覆盖前后分别为 `BEFORE_COVERAGE`/`AFTER_COVERAGE` 的 `UNKNOWN` 且带当前快照元数据。接口对覆盖外的周六 2026-10-17 返回 `UNKNOWN`、无名称；对完全无快照覆盖的 2024 区间返回 366 个条目且首尾均为 `UNKNOWN`。普通周末和未知都不被推断成公告日。

#### Scenario: 跨年和公告年度

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/HolidayCalendarTest/HolidayCalendarServiceTest.java::rangeIsLeftClosedRightOpenAndCrossesYear
  - [X] pandora_server/src/com/pandora/server/tests/HolidayCalendarTest/HolidayCalendarServiceTest.java::outsideCoverageIsUnknownNotWeekend
  - [X] pandora_server/src/com/pandora/server/tests/HolidayCalendarTest/HolidayCalendarDataValidationTest.java::duplicateEntryIsInvalid
  - [X] pandora_server/src/com/pandora/server/tests/HolidayCalendarTest/HolidayCnRemoteSourceTest.java::normalLoadUsesNewerYearForTypeConflictAndBoundedRequests
  - [X] pandora_server/src/com/pandora/server/tests/HolidayCalendarTest/HolidayCnRemoteSourceTest.java::newerYearWinsNameConflictForSameType
  - [X] pandora_server/src/com/pandora/server/tests/HolidayCalendarTest/HolidayCalendarRemoteSourceTest.java::previousDecemberDatesAreAcceptedAndNewerYearWins
  - [X] pandora_server/src/com/pandora/server/tests/HolidayCalendarTest/HolidayCalendarFixtureTest.java::realCrossYearFixturesUseNewerYearAndExtendCoverageStart
  - [X] pandora_server/src/com/pandora/server/tests/HolidayCalendarTest/HolidayCalendarFixtureTest.java::real2019And2023FixturesKeepPreviousDecemberDates
- Assertion scope: 跨年范围按日期排序；覆盖外为 `UNKNOWN`。holiday-cn 年度文件的同日类型或名称不一致时采用较新年度文件，同一日期只发布一条；holiday-calendar 也接受文件内上一年 12 月日期（1999-12-31、2000-12-30/31、2018-12-29/30/31、2022-12-31），同日记录由较新年度文件覆盖旧值，覆盖起点延伸到首个文件的最早跨年日期。适配后快照的重复条目仍由服务拒绝为 `INVALID_DATA`。每年只请求一次并额外探测次年文件，不按日期请求。

### Requirement: 来源可替换并披露数据可靠性

#### Scenario: 来源异常与快照保全

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/HolidayCalendarTest/HolidayCalendarServiceTest.java::refreshFailureKeepsLastGoodSnapshot
  - [X] pandora_server/src/com/pandora/server/tests/HolidayCalendarTest/HolidayCalendarFallbackServiceTest.java::refreshFailureRetainsPreviousCompleteSnapshot
  - [X] pandora_server/src/com/pandora/server/tests/HolidayCalendarTest/HolidayRemoteRefreshTest.java::refreshFailureRetainsLastSuccessfulSnapshotsAndExposesError
  - [X] pandora_server/src/com/pandora/server/tests/HolidayCalendarTest/HolidayCalendarServiceTest.java::restartingWithOldFileDoesNotRefreshFreshness
  - [X] pandora_server/src/com/pandora/server/tests/HolidayCalendarTest/HolidayCalendarServiceTest.java::staleSnapshotRequiresExplicitOptIn
  - [X] pandora_server/src/com/pandora/server/tests/HolidayCalendarTest/HolidayCalendarServiceTest.java::metadataRetainsSourceVersionCoverageAndFreshness
  - [X] pandora_server/src/com/pandora/server/tests/HolidayCalendarTest/HolidayCalendarDataValidationTest.java::duplicateEntryIsInvalid
  - [X] pandora_server/src/com/pandora/server/tests/HolidayCalendarTest/HolidayCalendarDataValidationTest.java::coverageLongerThanFiftyYearsIsAccepted
  - [X] pandora_server/src/com/pandora/server/tests/HolidayCalendarTest/HolidayCalendarConcurrencyTest.java::replacementNeverExposesPartialSnapshot
  - [X] pandora_server/src/com/pandora/server/tests/HolidayCalendarTest/HolidayCalendarServiceTest.java::refreshInvalidSourceDirectlyPublishesErrorWithoutSnapshot
  - [X] pandora_server/src/com/pandora/server/tests/HolidayCalendarTest/HolidayCalendarBoundaryContractTest.java::policyOverloadAppliesExactFreshnessBoundaryDirectly
- Assertion scope: 坏数据或网络失败刷新后旧快照仍为原类型、原版本，`lastError` 暴露 `INVALID_DATA`/`SOURCE_UNAVAILABLE`；主源不可用时仍保留此前可用的主/备快照结果；后台刷新任务捕获异常并继续使用完整快照。服务重启/重读旧文件时 `observedAt` 不变，age 与 stale 按显式策略计算；直接 `refresh(source)` 无旧快照坏来源时返回 `UNKNOWN/INVALID_DATA`、`metadata` 为空；并发刷新期间读者只看到同一快照。61 年 coverage 可正常发布，只有纯内存保护的约 1000 年上限才拒绝。

#### Scenario: 发布前的未来年度

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/HolidayCalendarTest/HolidayCalendarDegradationApiTest.java::fullyUnknownRangeHasNoDiagnostics
  - [X] pandora_server/src/com/pandora/server/tests/HolidayCalendarTest/HolidayCalendarConfigTest.java::absentSourceStillProvidesServiceWithUnknownResults
  - [X] pandora_server/src/com/pandora/server/tests/HolidayCalendarTest/HolidayCnRemoteSourceTest.java::unpublishedNextYearCapsCoverageAtDecemberFirst
  - [X] pandora_server/src/com/pandora/server/tests/HolidayCalendarTest/HolidayCnRemoteSourceTest.java::requiredYearFailuresAreSourceErrorsAndDoNotPublishPartialData
  - [X] pandora_server/src/com/pandora/server/tests/HolidayCalendarTest/HolidayCnRemoteSourceTest.java::malformedOrIncompleteAnnualDataIsRejected
  - [X] pandora_server/src/com/pandora/server/tests/HolidayCalendarTest/HolidayCalendarRemoteSourceTest.java::missingOrFailedYearIsASourceError
  - [X] pandora_server/src/com/pandora/server/tests/HolidayCalendarTest/HolidayCalendarRemoteSourceTest.java::invalidRegionTypeOrFutureYearDateIsRejected
  - [X] pandora_server/src/com/pandora/server/tests/HolidayCalendarTest/HolidayCalendarRemoteSourceTest.java::duplicateOrEmptyDatesAreRejected
  - [X] pandora_server/src/com/pandora/server/tests/HolidayCalendarTest/HolidayCalendarRemoteSourceTest.java::unpublishedNextYearCapsCoverageAtDecemberFirst
- Assertion scope: 无快照覆盖日期为 `UNKNOWN` 且无 diagnostics；无来源装配仍返回 `NO_SOURCE`。holiday-cn 已配置年度返回 404/500/空 `days`/年度不符时整份失败，不发布部分数据；次年文件 404 时安全截止到当前年 12-01，不伪造 12 月。holiday-calendar 年度 404/失败、空 `dates`、未知 region/type、下一自然年日期或同文件重复日期均拒绝；次年文件 404 时同样截止到当前年 12-01。

#### Scenario: 来源独立与响应适配

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/HolidayCalendarTest/HolidayCalendarServiceTest.java::sourceIdDefaultsToUnknown
  - [X] pandora_server/src/com/pandora/server/tests/HolidayCalendarTest/LocalHolidaySnapshotSourceTest.java::sourceIdRemainsConfiguredAfterSuccessfulLoad
  - [X] pandora_server/src/com/pandora/server/tests/HolidayCalendarTest/HolidayCalendarApiTest.java::rangeIsLeftClosedRightOpenAndCarriesKnownKinds
  - [X] pandora_server/src/com/pandora/server/tests/HolidayCalendarTest/HolidayCalendarRemoteSourceTest.java::normalLoadMapsCalendarYearFilesAndCoversWholeYears
  - [X] pandora_server/src/com/pandora/server/tests/HolidayCalendarTest/HolidayCalendarRemoteSourceTest.java::earliestTwoYearsAreAccepted
  - [X] pandora_server/src/com/pandora/server/tests/HolidayCalendarTest/HolidayCalendarFixtureTest.java::preservedUpstreamFixturesDriveTheRemoteAdapter
  - [X] pandora_server/src/com/pandora/server/tests/HolidayCalendarTest/HolidayCalendarFixtureTest.java::realCrossYearFixturesUseNewerYearAndExtendCoverageStart
  - [X] pandora_server/src/com/pandora/server/tests/HolidayCalendarTest/HolidayCalendarFixtureTest.java::real2019And2023FixturesKeepPreviousDecemberDates
  - [X] pandora_server/src/com/pandora/server/tests/HolidayCalendarTest/HolidayCalendarFallbackSnapshotTest.java::fallbackConnectsToServiceWithoutFabricatingOrdinaryDays
  - [X] pandora_actions/test/api_field/holiday_api_test.dart::公共日历请求使用 from/to 左闭右开并映射完整区间
- Assertion scope: 匿名来源默认 sourceId 为 `unknown`；来源显式配置的 `sourceId` 在成功加载前后保持稳定；holiday-cn 与 holiday-calendar 两个独立适配器都通过同一个 `HolidayCalendarService` 返回领域结果；holiday-calendar 最早年份为 2000，2000/2001 年度文件可正常解析，带上一年的真实跨年日期 fixture（2000/2001、2019、2023）驱动解析和覆盖起点；运行时版本跟随 `@latest`（测试样本仅作 fixture），实际 2026/2027 fixtures 从后端测试资源读取并生成 73 条统一快照；API 将领域结果映射为 date/kind/name DTO。

#### Scenario: 自动获取、后台刷新和查询隔离

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/HolidayCalendarTest/HolidayRemoteWiringTest.java::remoteConfigStartsFromBootstrapThenRefreshesOrRetainsSafely
  - [X] pandora_server/src/com/pandora/server/tests/HolidayCalendarTest/HolidayRemoteWiringTest.java::refreshRecalculatesYearWindowAfterBusinessYearRollover
  - [X] pandora_server/src/com/pandora/server/tests/HolidayCalendarTest/HolidayRemoteRefreshTest.java::normalQueriesUseLoadedDataAndRefreshUpdatesWithoutPerDateRequests
  - [X] pandora_server/src/com/pandora/server/tests/HolidayCalendarTest/HolidaySourceYearsTest.java::resolvesEveryYearFromSourceEarliestThroughCurrentYear
  - [X] pandora_server/src/com/pandora/server/tests/HolidayCalendarTest/HolidaySourceYearsTest.java::recalculatesAcrossBusinessYearBoundary
  - [X] pandora_server/src/com/pandora/server/tests/HolidayCalendarTest/HolidaySourceYearsTest.java::doesNotApplyAnArtificialFiftyYearCap
  - [X] pandora_server/src/com/pandora/server/tests/HolidayCalendarTest/HolidayRemoteRefreshTest.java::refreshFailureRetainsLastSuccessfulSnapshotsAndExposesError
- Assertion scope: 生产装配启动时先使用本地基线，HTTP 替身请求数为 0；刷新失败保留本地基线并暴露错误，恢复后成功更新。后台刷新从来源最早年份到业务日期当前年份按年请求，两个来源各有一次次年探测；跨入 2027 后同一任务自动把 2027 纳入并探测 2028。查询前后请求数不变；连续刷新只增加一轮年度请求。年度窗口测试断言 2007..2026 共 20 年、2000..2026 共 27 年、跨年为 21 年、1900..2026 共 127 年不受人为 50 年上限限制，拒绝未来最早年份和非正年份。

#### Scenario: 公共接口返回未知日期

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/HolidayCalendarTest/HolidayCalendarApiTest.java::makeupWeekendAndUnknownAreReportedTruthfully
  - [X] pandora_server/src/com/pandora/server/tests/HolidayCalendarTest/HolidayCalendarApiTest.java::uncoveredWeekendIsUnknown
  - [X] pandora_server/src/com/pandora/server/tests/HolidayCalendarTest/HolidayCalendarApiTest.java::exactlyMaximumRangeIsAccepted
  - [X] pandora_server/src/com/pandora/server/tests/HolidayCalendarTest/HolidayCalendarDegradationApiTest.java::fallbackAndUnknownInSameRangeOnlyClaimFallbackDates
- Assertion scope: 抽样日期 2026-10-12 与覆盖外周六 2026-10-17 在 `data[]` 中分别返回 `UNKNOWN` 且无名称；2024-01-01 至 2025-01-01 的 366 天响应长度为 366，且 `data[0]`/`data[365]` 均为 `UNKNOWN`；同一范围混合备选覆盖与未知时，2027-11-30 有备选结果、2027-12-01 为 `UNKNOWN`，diagnostics 只声明 2027-11-30 至 2027-12-01 的备选段。

#### Scenario: 本地基线与离线回放

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/HolidayCalendarTest/LocalHolidaySnapshotSourceTest.java::bundledSnapshotConnectsHolidayAndMakeupDaysToPublicService
  - [X] pandora_server/src/com/pandora/server/tests/HolidayCalendarTest/LocalHolidaySnapshotSourceTest.java::networkAddressesCannotBecomeRuntimeDataSources
  - [X] pandora_server/src/com/pandora/server/tests/HolidayCalendarTest/LocalHolidaySnapshotSourceTest.java::missingOrInvalidSnapshotNeverInventsOrdinaryDays
  - [X] pandora_server/src/com/pandora/server/tests/HolidayCalendarTest/LocalHolidaySnapshotSourceTest.java::loadReportsUnreadableFileAsSourceException
  - [X] pandora_server/src/com/pandora/server/tests/HolidayCalendarTest/HolidaySnapshotWiringTest.java::productionConfigurationLoadsBundledSnapshot
- Assertion scope: `classpath:holiday-calendar/snapshot.json` 驱动服务返回国庆休息日、补班日和覆盖边界外的 `UNKNOWN`；直接以 HTTP URL 构造本地来源被拒绝；损坏或缺失的本地快照不会按星期伪造普通日并保留错误；生产装配启动时成功装载本地基线，正常查询无降级 diagnostics。后端运行时不再依赖人工工具。

### Requirement: 备选来源的降级可审计

#### Scenario: 主来源故障且备选可用

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/HolidayCalendarTest/HolidayCalendarFallbackServiceTest.java::mixedRangeUsesCorrectSourcePerDate
  - [X] pandora_server/src/com/pandora/server/tests/HolidayCalendarTest/HolidayCalendarFallbackServiceTest.java::unavailablePrimaryFallsBackOnlyForCoveredDates
  - [X] pandora_server/src/com/pandora/server/tests/HolidayCalendarTest/HolidayCalendarFallbackServiceTest.java::missingPrimaryUsesFallbackWithNoPrimaryReason
  - [X] pandora_server/src/com/pandora/server/tests/HolidayCalendarTest/HolidayCalendarFallbackServiceTest.java::fullyPrimaryRangeHasNoDiagnosticsOrFallbackLog
  - [X] pandora_server/src/com/pandora/server/tests/HolidayCalendarTest/HolidayCalendarFallbackServiceTest.java::fallbackPreservesMakeupWorkType
  - [X] pandora_server/src/com/pandora/server/tests/HolidayCalendarTest/HolidayRemoteRefreshTest.java::primaryFailureDegradesToFallbackWithDiagnostics
  - [X] pandora_server/src/com/pandora/server/tests/HolidayCalendarTest/HolidayCalendarFallbackWiringTest.java::failingPrimaryWiresBundledFallbackThroughProductionConfig
  - [X] pandora_server/src/com/pandora/server/tests/HolidayCalendarTest/HolidayCalendarDegradationApiTest.java::mixedRangeAddsOnlyFallbackSegmentsToDiagnostics
  - [X] pandora_server/src/com/pandora/server/tests/HolidayCalendarTest/HolidayCalendarDegradationApiTest.java::fullyPrimaryRangeHasNoDiagnostics
  - [X] pandora_server/src/com/pandora/server/tests/HolidayCalendarTest/HolidayCalendarFallbackSnapshotTest.java::fallbackSnapshotHasVerifiableProvenance
  - [X] pandora_server/src/com/pandora/server/tests/HolidayCalendarTest/HolidayCalendarFallbackSnapshotTest.java::fallbackAgreesWithVerifiedPrimaryOnEveryDateAndType
- Assertion scope: 同次范围逐日来源正确（主源、备选补班、普通工作日），备选补班保持 `MAKEUP_WORK`；远程主源启动失败时按日期降级到远程备选并产生 diagnostics；diagnostics 含 primary/fallback sourceId、fallback observedAt、coverage 和仅实际影响区间；WARN 日志含范围、原因、`affectedRanges` 与时间；整段主源覆盖时 diagnostics 为空；生产装配在 primary 失败时连到备选；备选快照断言独立 sourceId、version、observedAt、coverage、73 条与 MIT 许可。

#### Scenario: 双来源均不可用

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/HolidayCalendarTest/HolidayCalendarFallbackServiceTest.java::bothSourcesUnavailableWithoutFakeDegradation
  - [X] pandora_server/src/com/pandora/server/tests/HolidayCalendarTest/HolidayCalendarFallbackServiceTest.java::refreshPlanBothUnavailableDirectlyPublishesErrorState
  - [X] pandora_server/src/com/pandora/server/tests/HolidayCalendarTest/HolidayCalendarFallbackServiceTest.java::staleFallbackIsNotPublishedOrDiagnosed
  - [X] pandora_server/src/com/pandora/server/tests/HolidayCalendarTest/HolidayCalendarFallbackServiceTest.java::uncoveredDatesAreUnknownWithoutFakeDegradation
  - [X] pandora_server/src/com/pandora/server/tests/HolidayCalendarTest/HolidayCalendarDegradationApiTest.java::fullyUnknownRangeHasNoDiagnostics
- Assertion scope: 主源不可用且备选非法时所有日期为 `UNKNOWN`、metadata 为空、degradation 为空，并记录“主备来源均无可用快照”ERROR；直接 `refresh(plan)` 主备均不可用时范围全为 `UNKNOWN/SOURCE_UNAVAILABLE`，degradation 为空且 `lastError` 为主源错误；过期备选不发布、不诊断；两源均无覆盖的边界日期为 `UNKNOWN` 且不产生 diagnostics。

#### Scenario: 主来源恢复

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/HolidayCalendarTest/HolidayCalendarFallbackServiceTest.java::primaryRecoveryClearsRangeDiagnosticsAndLogsStateChange
  - [X] pandora_server/src/com/pandora/server/tests/HolidayCalendarTest/HolidaySnapshotWiringTest.java::productionConfigurationLoadsBundledSnapshot
- Assertion scope: 先由故障主源降级到备选时产生 `SOURCE_UNAVAILABLE` diagnostics 和一次范围 WARN；refresh 恢复主源后记录“主源恢复可用”INFO，后续同一范围 diagnostics 为空，抽样的前两日回到主源结果，范围 WARN 计数不再增加。正常生产装配范围无降级 diagnostics。
