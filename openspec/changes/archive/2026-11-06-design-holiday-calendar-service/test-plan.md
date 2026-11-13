# Test Plan

## backend--holiday-calendar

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
- Coverage note: 现有测试确认冲突会被适配器拒绝、坏快照会整体变 `UNKNOWN`，但没有确认“查询层只将冲突日期标为 `UNKNOWN` 并保留证据”的行为；计划行尚未创建。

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
- Coverage note: API 只暴露 `UNKNOWN` kind，未验证独立的“年度未公布/不受支持”原因码；404/空数组的拒绝目前由离线适配器命令断言，未形成服务端接口字段。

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
- Coverage note: `HolidayCnTest` 是无 JUnit 注解的单文件 main 测试入口；其映射有效性和断言已按源码核对，不代表执行结果。

#### Scenario: 内网服务端调用

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/LocalHolidaySnapshotSourceTest.java::bundledSnapshotConnectsHolidayAndMakeupDaysToPublicService
  - [X] pandora_server/src/com/pandora/server/tests/LocalHolidaySnapshotSourceTest.java::networkAddressesCannotBecomeRuntimeDataSources
  - [X] pandora_server/src/com/pandora/server/tests/LocalHolidaySnapshotSourceTest.java::missingOrInvalidSnapshotNeverInventsOrdinaryDays
  - [X] pandora_server/src/com/pandora/server/tests/HolidaySnapshotWiringTest.java::productionConfigurationLoadsBundledSnapshot
- Assertion scope: `classpath:holiday-calendar/snapshot.json` 在内网环境驱动服务返回国庆休息日、补班日和覆盖边界外的 `UNKNOWN`；`https://example.invalid/...` 不能成为运行时来源且查询为 `UNKNOWN`、`lastError` 存在；缺失/损坏的本地快照不会按星期伪造普通日；生产配置成功装载本地快照且正常查询无降级 diagnostics。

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

## frontend--field-holiday-calendar

### Requirement: 四处月历一致呈现放假与补班

#### Scenario: 周末补班

- Test/check:
  - [X] pandora_actions/test/field/calendar/calendar_holiday_marker_test.dart::周末颜色只由星期决定，补班不休覆盖；工作日休息保持工作日颜色
  - [X] pandora_actions/test/field/calendar/calendar_holiday_marker_test.dart::仅公告休息/补班显示休/班，普通周末与未知不显示
  - [X] pandora_actions/test/field/calendar/calendar_holiday_marker_test.dart::浅色主题徽标：休为纯红字，班为实心红圆白字
  - [X] pandora_actions/test/field/calendar/field_calendar_holiday_test.dart::员工端任务月视图显示休/班，任务条仍在
  - [X] pandora_actions/test/field/daily_plans/daily_plans_holiday_test.dart::补班周六仍使用较淡周末颜色，普通周五保持主文字色
  - [X] pandora_actions/test/field/journal/journal_calendar_holiday_test.dart::日志月历同时保留已写填充/今天边框并显示休/班
  - [X] pandora_actions/test/field/person_calendar/person_calendar_holiday_test.dart::人员详情紧凑月历显示休/班，并保留日志填充与今天边框
- Assertion scope: 共享月视图断言补班周六仍使用周末色、工作日休息保持工作日色；每日事项页断言补班周六使用较淡周末色、普通周五为主文字色；日志页断言补班周六日期为 `inkMuted`。徽标「班」为红色实心圆、白字、无边框；普通周末和未知日期没有休/班徽标。员工端、日志、首页每日事项、人员详情四处均在对应日期显示备选/公告补班徽标。
- Coverage note: 人员详情页测试只断言补班徽标，没有主题周末色断言；员工任务月视图测试也只断言徽标与任务条。共享 `CalendarContinuousMonthView` 用例使用自定义红/橙，只验证周末色由星期决定，不能证明真实主题“较淡”值；首页/日志另有 `inkMuted` 局部断言，四处真实主题色的一致性仍未验证。

#### Scenario: 公告休息日

- Test/check:
  - [X] pandora_actions/test/field/calendar/calendar_holiday_marker_test.dart::浅色主题徽标：休为纯红字，班为实心红圆白字
  - [X] pandora_actions/test/field/calendar/calendar_holiday_marker_test.dart::深色主题徽标：班仍为固定白字，休仍为红字
  - [X] pandora_actions/test/field/calendar/calendar_holiday_marker_test.dart::徽标提供稳定 Key 且不改变周行高度
  - [X] pandora_actions/test/field/calendar/field_calendar_holiday_test.dart::员工端任务月视图显示休/班，任务条仍在
  - [X] pandora_actions/test/field/daily_plans/daily_plans_holiday_test.dart::首页每日事项日期格显示休/班且不挤掉两条事项与+n
  - [X] pandora_actions/test/field/journal/journal_calendar_holiday_test.dart::日志月历同时保留已写填充/今天边框并显示休/班
  - [X] pandora_actions/test/field/person_calendar/person_calendar_holiday_test.dart::人员详情紧凑月历显示休/班，并保留日志填充与今天边框
- Assertion scope: 「休」是主题 danger 红字，徽标内无 `Container`/`DecoratedBox`（无框无底色）；「班」在深色主题仍固定白字。员工月视图断言任务条仍存在；日志/人员页断言 `JournalDayMarker.hasJournal` 与 `isToday` 标志为 true；首页每日事项断言两条事项与 `+n`；共享月视图行高保持 132，日志点击仍可导航。
- Coverage note: 日志/人员页的“今天边框/已写日志填充”只验证 `JournalDayMarker` 的 `isToday`/`hasJournal` 标志，未直接验证边框或填充绘制；四处页面测试共享 `HolidayCalendarStore` 抽象但注入 fake repository，真实 HTTP 客户端→store→四处页面的单条端到端链路未找到，API 映射与页面装配分别覆盖。

#### Scenario: 未知与读取失败

- Test/check:
  - [X] pandora_actions/test/field/holiday/holiday_store_test.dart::只把公告休息/补班映射为休/班，普通周末与未知不标记
  - [X] pandora_actions/test/field/holiday/holiday_store_test.dart::明确 UNKNOWN 会清掉同一日期的旧标记，不保留旧值
  - [X] pandora_actions/test/field/holiday/holiday_store_test.dart::读取失败保留已确认标记并记录失败，不显示新猜测
  - [X] pandora_actions/test/api_field/holiday_api_test.dart::接口失败原样抛给 store 层收敛，不伪造成空数组
  - [X] pandora_actions/test/field/calendar/field_calendar_holiday_test.dart::公共日历失败时员工端月视图仍显示任务且无标记
  - [X] pandora_actions/test/field/daily_plans/daily_plans_holiday_test.dart::公共日历失败时首页每日事项仍显示，无标记
  - [X] pandora_actions/test/field/journal/journal_calendar_holiday_test.dart::公共日历读取失败不阻塞日志月历且不显示臆测标记
  - [X] pandora_actions/test/field/person_calendar/person_calendar_holiday_test.dart::公共日历失败时人员月历、任务条与日志入口仍可用
- Assertion scope: store 只将公告休息/补班映射为休/班，普通周末与未知无标记；明确 `UNKNOWN` 会清除同日期旧标记；读取失败保留已确认标记并记录 failure，不产生新猜测；API 失败抛给 store，不返回空数组。四处页面失败测试均断言无休/班徽标；员工、首页、人员用例另断言 `takeException()` 为空，日志用例断言日期格、日志标记与“日志”文本存在但未断言 `takeException()`。各页可继续渲染任务条、日志入口或月历；首页每日事项失败用例只断言 `DailyPlansKeys.calendar` 存在。
- Coverage note: 首页每日事项失败用例没有断言 `DailyPlansKeys.bar` 或事项文本仍显示，因此“私人事项仍正常可用”仅有成功场景断言，未在公共日历失败场景验证；日志失败用例没有显式 `takeException()` 断言。

#### Scenario: 跨月连续滚动

- Test/check:
  - [X] pandora_actions/test/field/calendar/field_calendar_holiday_test.dart::跨月连续滚动后新月份日期按实际日期显示标记
  - [X] pandora_actions/test/field/holiday/holiday_store_test.dart::旧区间迟到响应不覆盖同日期的新请求结果
  - [ ] pandora_actions/test/field/calendar/field_calendar_holiday_test.dart::连续滚动期间旧区间响应迟到不回退
- Assertion scope: 触摸月网格连续滚动到 2026-10 后，10-01 的休息徽标按实际日期出现且无异常；较旧区间请求晚于新区间返回时，同日期仍保留新区间的补班标记，旧区间只补充自己的独立日期，不回退共享日期。
- Coverage note: 现有测试分别覆盖「连续滚动后新日期正确」和「store 层旧响应迟到」，没有组合的 Widget 级滚动+迟到响应回归；计划行尚未创建。
