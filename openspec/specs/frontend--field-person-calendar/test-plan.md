# frontend--field-person-calendar Test Plan

Spec: [spec.md](spec.md)

## Current Mapping

### Requirement: 目标员工视图的入口与人员契约

#### Scenario: 从人员行进入目标视图

- Test/check:
  - [X] pandora_actions/test/field/person_calendar/person_calendar_flow_test.dart::personTapOpensTargetRouteAndBackRestoresLookup
- Assertion scope: 回调只打开该 id 的目标视图；返回保留目录层级、关键词和滚动位置。

#### Scenario: 未提供回调时保持浏览

- Test/check:
  - [X] pandora_actions/test/shared/people_lookup_page_test.dart::withoutCallbackPersonRowsHaveNoFakeTargetEntry
- Assertion scope: 人员行无 onTap/选中态/占位提示；部门和团队仍可浏览。

#### Scenario: 不是顶层入口

- Test/check:
  - [X] pandora_actions/test/field/person_calendar/field_routes_test.dart::targetViewIsRootOverlayNotSixthTab
- Assertion scope: 底部仍五入口；目标路由在根覆盖层，返回不切栏。

### Requirement: 目标资料、横向联系卡与数据授权

#### Scenario: 有权查看下属

- Test/check:
  - [X] pandora_actions/test/field/person_calendar/person_calendar_page_test.dart::authorizedTargetShowsCallbackSummaryMarkersAndTasks
  - [X] pandora_actions/test/field/person_calendar/person_calendar_overview_test.dart::authorizedTargetShowsOverviewNamePhoneEmailAndCompletion
  - [X] pandora_actions/test/field/person_calendar/person_calendar_overview_test.dart::identityUsesLookupPositionWithoutFullPersonOrAccount
  - [X] pandora_actions/test/field/person_calendar/big_brother_person_detail_screenshot_test.dart::person detail month week day 390 png
  - [X] pandora_actions/test/api_field/journal_api_test.dart::targetMonthUsesCreatorIdAndPropagates403
  - [X] pandora_actions/test/api_field/calendar_api_test.dart::targetTasksUseAssociatedUserIdAndPropagate403
- Assertion scope: 概览返回并显示姓名/电话/邮箱与锚点月完成率；身份职位只来自 LookupPerson.position；资料卡为单张横向卡、无姓名重复；当前日/周/月视图 marker/任务按目标数据呈现；数据层实际发送 target creatorId/associatedUserId/窗口/month，失败原样传递；不请求完整 person、不显示账号/身份证号/生日/MBTI。

#### Scenario: 只有人员目录可见

- Test/check:
  - [X] pandora_actions/test/field/person_calendar/person_calendar_permission_test.dart::directoryVisibilityAloneYieldsFullPageDenied
  - [X] pandora_actions/test/field/person_calendar/person_calendar_permission_test.dart::profileVisibilityAloneDoesNotAuthorizeOverviewOrTargetData
- Assertion scope: 资料/人员目录可见但目标日志/任务/完成率无权时整页无权限，不显示 marker、任务、资料卡、条数或部分数据。

#### Scenario: 日志成功而任务被拒

- Test/check:
  - [X] pandora_actions/test/field/person_calendar/person_calendar_permission_test.dart::log200Task403DiscardsLogMarkers
  - [X] pandora_actions/test/field/person_calendar/person_calendar_permission_test.dart::overview200Task403DiscardsOverviewProfile
  - [X] pandora_actions/test/field/person_calendar/person_calendar_permission_test.dart::task403ClearsLookupIdentityAndOverview
- Assertion scope: 日志 200、概览 200（含姓名/电话/邮箱夹具）、LookupPerson 含姓名/职位、任务 403 时整页无权限；日志标记、当前视图任务、概览资料与 LookupPerson 身份/职位全部丢弃，不残留部分已授权摘要。

#### Scenario: 任务成功而日志被拒

- Test/check:
  - [X] pandora_actions/test/field/person_calendar/person_calendar_permission_test.dart::task200Log403DiscardsTasksAndPlusN
- Assertion scope: 任务 200、日志 403 时整页无权限，任务、日志 marker、`+n` 与概览资料全部丢弃。

#### Scenario: 深链没有姓名摘要

- Test/check:
  - [X] pandora_actions/test/field/person_calendar/person_calendar_overview_test.dart::deeplinkLoadsOverviewNamePhoneEmailWithoutIdCardBirthday
- Assertion scope: 无 LookupPerson 时仍通过目标概览读取姓名/电话/邮箱；姓名放身份头，姓名缺失时身份头姓名位 `—`；电话/邮箱放单张横向卡，缺失时卡对应项 `—`，卡内无姓名项；无职位摘要不显示职位；不请求完整人员详情，不读取账号/身份证号/生日/MBTI，日/周/月数据与完成率仍按 id 与目标授权读取。

#### Scenario: 资料字段缺失

- Test/check:
  - [X] pandora_actions/test/field/person_calendar/person_calendar_overview_test.dart::nullProfileFieldsShowDashWithoutWideningAuth
- Assertion scope: 概览返回空姓名时身份头姓名位显示 `—`；空电话/邮箱时资料卡对应项显示 `—`，卡内仍无姓名项；不伪造；目标授权不放宽，其他允许字段与完成率照常。

#### Scenario: 横向联系与完成率卡

- Test/check:
  - [X] pandora_actions/test/field/person_calendar/person_calendar_layout_test.dart::horizontalContactCompletionCardMatchesApprovedGeometryAt390And360Text130
  - [X] pandora_actions/test/field/person_calendar/big_brother_person_detail_screenshot_test.dart::person detail month week day 390 png
- Assertion scope: 单张横向卡 390×844/1.0 内容宽 358、高 112；360×800/1.3 内容宽约 328、最小高 112 可自然增高不裁字；左列电话/邮箱（缺值 `—`、长邮箱可折行/省略且有可读全文语义），右列 `2026年10月 · 完成率` 标签、88%、21/24、80×4 进度线；无重复姓名/四格拼卡；无账号/身份证号/生日/MBTI；资料缺失真实，不造 0%；1.3 下邮箱完整语义可达。

#### Scenario: 会话切换

- Test/check:
  - [X] pandora_actions/test/field/person_calendar/person_calendar_flow_test.dart::sessionChangeClosesAndClearsTargetData
- Assertion scope: 退出/失效/换账号关闭页面，概览资料、日志月缓存、markers、任务、完成率、视图状态与错误清空，新账号不复用缓存。

### Requirement: 目标月完成率与 AI 分析同源

#### Scenario: 完成率按所选月

- Test/check:
  - [X] pandora_actions/test/field/person_calendar/person_calendar_completion_test.dart::completionRateUsesAnchorMonthOverviewCounts
- Assertion scope: 目标页用概览的 completed/executable 按共享整数规则显示，资料卡月份与日历锚点月一致；不混入其他月份，不使用 ratePercent。

#### Scenario: 缺值如实

- Test/check:
  - [X] pandora_actions/test/field/person_calendar/person_calendar_completion_test.dart::zeroDenominatorShowsNoStatableTasksNotZeroPercent
- Assertion scope: 概览 applicable=false、completed=0、executable=0；页面显示“暂无可统计任务”，不显示 0%，不使用 ratePercent。

#### Scenario: 切换月份

- Test/check:
  - [X] pandora_actions/test/field/person_calendar/person_calendar_page_test.dart::staleMonthResponseCannotOverwriteCurrentMonth
  - [X] pandora_actions/test/field/person_calendar/person_calendar_completion_test.dart::monthSwitchRequestsOverviewCountsAndDropsStale
- Assertion scope: 切月请求新概览计数；旧月份响应后到不覆盖当前月份完成率、marker 或任务。

#### Scenario: 不用公司全局或本地分页

- Test/check:
  - [X] pandora_actions/test/field/person_calendar/person_calendar_completion_test.dart::doesNotCallCompanyCompletionRateOrComputeFromPaginatedTasks
  - [X] pandora_actions/test/api_field/person_calendar_overview_api_test.dart::overviewUsesTargetMonthCountsNotCompanyRateOrRatePercent
- Assertion scope: 页面只调用目标概览/计数；不调用公司全局 `completion-rate`，不遍历分页任务计算，不使用服务端 ratePercent。

#### Scenario: 三分之一与三分之二显示一致

- Test/check:
  - [X] pandora_actions/test/field/person_calendar/person_calendar_completion_test.dart::aiAndTargetShow33And67ForSameFixture
  - [X] pandora_actions/test/field/ai/ai_objective_stats_test.dart::oneThirdRoundsTo33AndTwoThirdsTo67
  - [X] pandora_actions/test/field/ai/completion_percent_test.dart::sharedIntegerRuleRoundsToNearestInt
- Assertion scope: 同一夹具下 completed/executable 为 1/3 与 2/3，AI 与目标资料卡都显示 33% 与 67%，不显示 33.3%/66.7%；两页调用同一 completionPercent 整数函数。

#### Scenario: 与 AI 分析同源

- Test/check:
  - [X] pandora_actions/test/field/ai/ai_objective_stats_test.dart::分子只计已关闭，分母为进行中 + 已关闭，待审核与已驳回不计入
  - [X] pandora_actions/test/field/person_calendar/person_calendar_completion_test.dart::targetCountsMatchAiFormula
- Assertion scope: 同一任务夹具下，目标概览计数与 AI 本人任务统计使用相同截止月份、closed 分子、ongoing+closed 分母，pending/rejected 排除；测试比较计数与显示值。

#### Scenario: 完成率月份归属

- Test/check:
  - [X] pandora_actions/test/field/person_calendar/person_calendar_completion_test.dart::statsMonthFollowsCalendarAnchor
- Assertion scope: 月视图 2026-10、周视图周一起始 2026-09-28、日视图 2026-10-01 时，资料卡分别显示 2026-10、2026-09、2026-10 的完成率与月份标签；跨月周按周一月份，不混入另一月计数。

### Requirement: 共享日志 marker 与日周月任务布局

#### Scenario: 有日志的日期

- Test/check:
  - [X] pandora_actions/test/field/person_calendar/person_calendar_marker_test.dart::savedLogDayUsesSharedMintFillAndOpensExistingFullText
- Assertion scope: 日号用共享浅绿 marker；数字是独立按钮，点击打开该日志既有全文；非本人/历史按原规则只读；月/周/日视图分别覆盖。

#### Scenario: 本人目标的今天日志

- Test/check:
  - [X] pandora_actions/test/field/person_calendar/person_calendar_flow_test.dart::selfTodayJournalKeepsOriginalEditInFullTextOverviewHasNoEdit
- Assertion scope: self 目标点今天日志进入既有全文，本人今天仍按原规则有编辑入口；目标概览本身无编辑动作；历史/非本人仍只读。

#### Scenario: 今天无日志

- Test/check:
  - [X] pandora_actions/test/field/person_calendar/person_calendar_marker_test.dart::todayWithoutLogHasBorderNoJournalAction
- Assertion scope: 不填充、显示今天边框；不出现日志动作，页面保持当前视图。

#### Scenario: 今天有日志

- Test/check:
  - [X] pandora_actions/test/field/person_calendar/person_calendar_marker_test.dart::todayWithLogHasFillBorderAndTwoRealActions
- Assertion scope: 同时显示填充与边框；日志数字动作与视图导航各自有准确语义。

#### Scenario: 选中不叠加内环

- Test/check:
  - [X] pandora_actions/test/field/person_calendar/person_calendar_marker_test.dart::selectedMarkerHasNoInnerRingOrClipping
  - [X] pandora_actions/test/field/person_calendar/person_calendar_marker_test.dart::targetUsesSharedJournalDayMarkerWidget
  - [X] pandora_actions/test/field/journal/journal_day_marker_test.dart::markerOnlyDrawsFillAndTodayBorder
- Assertion scope: 目标页用 `find.byType(JournalDayMarker)` 证明共用同一 widget；选中且同时有日志/今天时日号只显示浅绿填充/今天描边，无内环/缩放/第二圈；数字完整不截断，选中由日期格/日期轴/读屏语义表达。

#### Scenario: 无日志回调

- Test/check:
  - [X] pandora_actions/test/field/person_calendar/person_calendar_marker_test.dart::missingJournalCallbackLeavesNoFakeButtonOrSemantics
- Assertion scope: 无真实全文回调时不渲染可点击日志数字，不保留“查看日志”读屏承诺；任务/视图真实路径保留。

#### Scenario: 草稿不冒充日志

- Test/check:
  - [X] pandora_actions/test/field/person_calendar/person_calendar_marker_test.dart::draftOrFailureDoesNotFillDay
- Assertion scope: 仅有草稿或日志读取失败不显示已写 marker，也不把失败当未写成功。

#### Scenario: 月历任务条

- Test/check:
  - [X] pandora_actions/test/field/person_calendar/person_calendar_task_parity_test.dart::crossDayBandsAndPlusNMatchOwnView
  - [X] pandora_actions/test/field/person_calendar/person_calendar_navigation_test.dart::monthTaskBarOpensExistingDetail
  - [X] pandora_actions/test/field/person_calendar/person_calendar_layout_test.dart::compactMonthCardKeeps3Lanes11TaskSize88RowAndThreeFullWeeks
  - [X] pandora_actions/test/field/person_calendar/person_calendar_layout_test.dart::sixWeekMonthUsesSameBoundedCardAndScroll
  - [X] pandora_actions/test/field/person_calendar/big_brother_person_detail_screenshot_test.dart::person detail month week day 390 png
  - [X] pandora_actions/test/field/person_calendar/big_brother_person_detail_screenshot_test.dart::person detail six week month png
- Assertion scope: 390×844/1.0 月卡宽 358、高 396，360×800/1.3 月卡用可用宽（约 328）×396；3 lane、任务字约 11px、周行约 88px；默认内滚至 selectedDay 附近且至少 3 个完整周日期+任务可见；6 周月（2026-08）只改滚动、不缩字/不减 lane；保留任务颜色/跨天/三行/`+n`，任务条进既有详情。

#### Scenario: 周任务泳道与日志日轴

- Test/check:
  - [X] pandora_actions/test/field/person_calendar/person_calendar_week_test.dart::weekReusesOwnSwimlanesAndJournalDayAxis
  - [X] pandora_actions/test/field/person_calendar/person_calendar_week_test.dart::weekDayNumberOpensJournalFullText
  - [X] pandora_actions/test/field/person_calendar/person_calendar_week_test.dart::weekOverlapUsesExistingAlgorithmPlusN
  - [X] pandora_actions/test/field/person_calendar/big_brother_person_detail_screenshot_test.dart::person detail month week day 390 png
  - [X] pandora_actions/test/field/person_calendar/big_brother_person_detail_screenshot_test.dart::person detail month 360 text130 png
- Assertion scope: 周卡 390×844/1.0 宽 358、高 396，360×800/1.3 用可用宽（约 328）×396；7 日日期轴+全天跨天条+真实时轴（图稿约 09:00–13:00）+3 lane；重叠沿既有算法用 `+N` 聚合，不引入新算法/不横向挤压；复用任务数据/权限/导航，不铺满整页/长周小时画布；日期轴共享 marker/今天边框；有日志日号优先全文、空日号进日；单张资料卡在区外。

#### Scenario: 日视图今日日志区

- Test/check:
  - [X] pandora_actions/test/field/person_calendar/person_calendar_day_log_test.dart::dayViewShowsSavedLogSummaryOrNotRecorded
- Assertion scope: 日视图顶部（默认今天）有已保存日志显示摘要/全文入口；没有已保存日志显示真实“未记录”，草稿/失败不冒充已记录，不渲染伪入口。

#### Scenario: 日视图任务列表

- Test/check:
  - [X] pandora_actions/test/field/person_calendar/person_calendar_day_log_test.dart::dayViewReusesOriginalDayTaskList
  - [X] pandora_actions/test/field/person_calendar/big_brother_person_detail_screenshot_test.dart::person detail month week day 390 png
  - [X] pandora_actions/test/field/person_calendar/big_brother_person_detail_screenshot_test.dart::person detail month 360 text130 png
- Assertion scope: 日卡 358×396，顶部日志摘要约 96 高（已记录/查看全文或真实未记录），下方紧凑任务行；常规 fixture 至少 3 项可读，更大字号卡内滚动；复用任务数据/权限/导航/点击/分页；单张资料卡在区外。

#### Scenario: 目标员工的任务集合

- Test/check:
  - [X] pandora_actions/test/field/person_calendar/person_calendar_task_parity_test.dart::targetOnlyActiveClosedAssignedAcrossLevels
- Assertion scope: 待审核/已驳回/仅创建未关联不进入日/周/月视图；有效关联 IN_PROGRESS/CLOSED 进入。

#### Scenario: 业务时区边界

- Test/check:
  - [X] pandora_actions/test/field/person_calendar/person_calendar_task_parity_test.dart::businessWallClockDrivesDayWeekMonthAndToday
- Assertion scope: UTC 时刻按配置时区换算，日/周/月范围、日归属、跨天切分和今天描边不随设备本地时区改变。

#### Scenario: 任务详情权限不扩大

- Test/check:
  - [X] pandora_actions/test/field/person_calendar/person_calendar_navigation_test.dart::taskDetailUsesOriginalPermissionsOnly
- Assertion scope: 从月任务条/周泳道/日任务列表/`+n` 打开详情走原任务权限，允许/拒绝一致，未新增全局职位禁令。

#### Scenario: +n 简单任务列表

- Test/check:
  - [X] pandora_actions/test/field/person_calendar/person_calendar_navigation_test.dart::plusNOpensSimpleTaskListNotDayOrWeekView
- Assertion scope: 月/周视图 `+n` 打开该日简单任务列表，不显示日历日/周网格或新导航；列表项进入既有任务详情；日视图用紧凑日任务行。

#### Scenario: 本月日志列表

- Test/check:
  - [X] pandora_actions/test/field/person_calendar/person_calendar_month_journal_test.dart::selectedDayMonthListAndMondayStatsKeepSeparateLabels
  - [X] pandora_actions/test/field/person_calendar/person_calendar_month_journal_test.dart::monthJournalListOpensReadOnlyFullTextAndUsesCachedSummaries
  - [X] pandora_actions/test/field/person_calendar/person_calendar_month_journal_test.dart::monthJournalListCountsUniqueSavedBusinessDatesAndDoesNotRequestNewApi
  - [X] pandora_actions/test/field/person_calendar/person_calendar_page_test.dart::logOrTaskFailureOrTargetValidationFailureShowsWholePageRetry
- Assertion scope: selectedDay 2026-10-01、周周一 2026-09-28 时，资料卡标签 `2026年9月 · 完成率` 与列表标题 `2026年10月 · 日志` 同时存在且不混月；列表按 selectedDay 所属月从已装两月缓存取摘要；`N 天` 为已保存日志业务日期去重数（非自然日数）；有/空列表真实，点击进既有只读全文；不新增 API/请求、不编辑/补写；三源初始失败复用整页清空测试。

### Requirement: 本人视图不变而目标交互与状态如实呈现

#### Scenario: 本人视图保持原样

- Test/check:
  - [X] pandora_actions/test/field/calendar/field_calendar_page_test.dart::selfMonthViewKeepsButterTodayAndNoJournalDecorator
  - [X] pandora_actions/test/field/calendar/field_calendar_page_test.dart::selfWeekViewRemainsReachable
  - [X] pandora_actions/test/field/calendar/field_calendar_page_test.dart::selfDayViewRemainsReachable
  - [X] pandora_actions/test/field/person_calendar/person_calendar_page_test.dart::selfPersonDetailShowsOverviewAndMarkers
- Assertion scope: 既有 `/calendar` 正常本人任务页的月视图仍 butter、无日志 marker/目标资料卡，周/日仍可进入且保持原大字号 metrics；`/people/:selfId/calendar` 自己的人员详情仍按目标详情显示身份/横向资料卡/358×396 日历/本月日志列表，不因 personId 是本人而隐藏。

#### Scenario: 目标视图的浏览上下文

- Test/check:
  - [X] pandora_actions/test/field/person_calendar/person_calendar_page_test.dart::targetContextPersistsAcrossMonthWeekDayAndBack
- Assertion scope: 日/周/月切换与翻月/翻周/翻日时目标人不变；切换模式不改 selectedDay，翻月同日夹月底、翻周±7、翻日±1；任务/日志按 selectedDay 对应窗口读取，资料卡按锚点月显示；从任务详情返回保留当前视图/selectedDay。

#### Scenario: 日周月切换

- Test/check:
  - [X] pandora_actions/test/field/person_calendar/person_calendar_view_switch_test.dart::switchesDayWeekMonthAndKeepsTargetAnchorAndGrid
  - [X] pandora_actions/test/field/person_calendar/person_calendar_selected_day_test.dart::selectedDayAnchorDefaultsToBusinessTodayAndClampsMonth
  - [X] pandora_actions/test/field/person_calendar/person_calendar_selected_day_test.dart::switchesModeWithoutChangingSelectedDayAndWeekStatsUseMondayMonth
  - [X] pandora_actions/test/field/person_calendar/person_calendar_layout_test.dart::personDetailFirstWith358x396BoundedCalendarAndInternalScroll
  - [X] pandora_actions/test/field/person_calendar/person_calendar_layout_test.dart::responsiveLayoutAt360x800Text130And390x844KeepsReadable
  - [X] pandora_actions/test/field/person_calendar/person_calendar_layout_test.dart::modeSwitchKeepsInfoAndJournalListOutsideCardStable
  - [X] pandora_actions/test/field/person_calendar/big_brother_person_detail_screenshot_test.dart::person detail month week day 390 png
  - [X] pandora_actions/test/field/person_calendar/big_brother_person_detail_screenshot_test.dart::person detail month 360 text130 png
  - [X] pandora_actions/test/field/person_calendar/big_brother_person_detail_screenshot_test.dart::person detail six week month png
- Assertion scope: selectedDay 2026-09-30 时月=2026-09、周=2026-09-28–10-04（资料卡统计 2026-09）、日=2026-09-30（统计 2026-09）；切换模式不改 selectedDay；月日期格点击只更新 selectedDay、不自动切视图；翻月同日夹月底、翻周±7、翻日±1；周日期轴空日号点 10-01 后 selectedDay/日统计月为 2026-10，有日志日号优先全文；单张资料卡 390×844/1.0 基线宽 358/高 112、360×800/1.3 可用宽约 328/最小高 112 可自然增高不裁字，在日历区外，日历卡 390 下 358×396/360 下可用宽×396；同一 fixture 切换日/周/月前后卡外资料卡/日志列表屏幕位置不变；390×844/1.0 至少 3 个完整周、月 3 lane/任务字约 11px/周行约 88px；周 7 日轴+全天+09:00–13:00 时轴，重叠沿既有算法 `+N`；日常规 fixture 至少 3 项；360×800/1.3 与 390×844/1.0 日期/小时行沿共享 metrics 可读、无 overflow、不缩字/不减 lane/不 FittedBox/不强制 textScale1，内部可滚动且外层可达资料卡/日志列表；fixture 固定林知远/13800002026/zhiyuan.lin@pandora.example/21-24=88%。

#### Scenario: 查询窗口按视图

- Test/check:
  - [X] pandora_actions/test/field/person_calendar/person_calendar_query_window_test.dart::dayWeekMonthUseCorrectTaskAndLogRanges
- Assertion scope: 月按 selectedDay 所在月、周按包含 selectedDay 的周窗口、日按 selectedDay 读取任务/日志；不把另一窗口任务或 marker 混入当前视图，实际发送对应窗口/month。

#### Scenario: 日志跨月装载

- Test/check:
  - [X] pandora_actions/test/field/person_calendar/person_calendar_log_month_cache_test.dart::weekSpanningMonthsLoadsBothAndCaches
- Assertion scope: 包含 selectedDay 的跨月周装载覆盖的两个月 marker 并缓存；日/月按 selectedDay 所属月装载，不逐日请求，不遗漏跨月日期，已缓存月份不重复请求；下方日志列表从已装两月选 selectedDay 所属月并显示列表月份标签（与周完成率周一统计月可不同）。

#### Scenario: 空月份

- Test/check:
  - [X] pandora_actions/test/field/person_calendar/person_calendar_page_test.dart::emptyMonthKeepsFullGridWithoutFakeData
- Assertion scope: 月视图完整，无假 marker/任务；资料卡仍可用，完成率“暂无可统计任务”。

#### Scenario: 空日与空周

- Test/check:
  - [X] pandora_actions/test/field/person_calendar/person_calendar_page_test.dart::emptyDayAndWeekKeepTrueEmptyState
- Assertion scope: 空日/空周如实空态，不伪造 marker、任务条或日志摘要；资料卡按锚点月显示。

#### Scenario: 读取失败

- Test/check:
  - [X] pandora_actions/test/field/person_calendar/person_calendar_page_test.dart::logOrTaskFailureOrTargetValidationFailureShowsWholePageRetry
  - [X] pandora_actions/test/field/person_calendar/person_calendar_overview_test.dart::overviewFailureShowsWholePageRetryNotDashOnly
- Assertion scope: 首次进入或切换目标/窗口时，日志/任务/概览任一源 401/403、非授权失败或目标校验失败都整页无权限/失败并清空全部旧视图与资料；当前窗口三源全部成功前不渲染部分日/周视图，不把一源失败显示成另一源空态。

#### Scenario: 同窗口分页与刷新失败

- Test/check:
  - [X] pandora_actions/test/field/person_calendar/person_calendar_pagination_error_test.dart::sameWindowTaskPage500KeepsAuthorizedTasksAndRetry
  - [X] pandora_actions/test/field/person_calendar/person_calendar_refresh_error_test.dart::sameWindowRefresh500KeepsVerifiedDataNotFakeEmptyOrSuccess
  - [X] pandora_actions/test/field/person_calendar/person_calendar_pagination_error_test.dart::sameWindowPage403ClearsAllData
- Assertion scope: 同窗口任务下一页 500 按既有 CalendarController 保留已加载已授权任务并显示重试，不清空日志/概览或其他已授权数据；同窗口刷新 500 可保留已验数据但不得冒充空/成功；同窗口分页 401/403 仍整页清空。

#### Scenario: 快速切换月份

- Test/check:
  - [X] pandora_actions/test/field/person_calendar/person_calendar_page_test.dart::staleMonthResponseCannotOverwriteCurrentMonth
- Assertion scope: 旧月份请求后到不覆盖当前月份的 marker/任务/完成率/选中状态。

#### Scenario: 快速切换日与周

- Test/check:
  - [X] pandora_actions/test/field/person_calendar/person_calendar_page_test.dart::staleDayWeekResponsesCannotOverwriteCurrentView
- Assertion scope: 连续切换日/周或跨月周且旧请求后到，不覆盖当前视图 marker/任务/日志摘要/完成率；锚点与统计月份保持当前选择。
