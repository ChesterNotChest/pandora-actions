# Test Plan

> 本文件只做 Scenario 到实际测试/检查的映射核对，不记录执行结果。复选框仅表示测试文件、测试名和声明断言已在现有测试代码中核对；本次核对发生在实现与测试代码已写入之后，不声称完成实现前审查。

## frontend--field-person-calendar

### Requirement: 人员详情窗口切换保持已授权页面外壳稳定

#### Scenario: 切换月份期间页面和资料卡不移动

- Test/check:
  - [X] `pandora_actions/test/field/person_calendar/person_calendar_window_loading_test.dart::switchMonthWhileLoading_keepsAuthorizedCardAndPageRect`
  - [X] `pandora_actions/test/field/person_calendar/person_calendar_window_loading_screenshot_test.dart::person detail window loading 390 png`
- Assertion scope: 在概览和 9 月日志均被 `Completer` 挂起时点击上一月，断言周期标签为 `2026.09`；身份头仍在，联系方式卡与日历卡的 `Rect` 与切换前完全相等，外层页面滚动 `pixels` 与切换前相等；完成率和日志加载 key 出现，且没有整页失败/无权限文案。截图测试另断言资料卡、日历卡、完成率加载 key、日志加载 key 仍在，且无失败/拒绝文案，并写出加载态 PNG。
- Coverage note: 第一条测试只走“点击上一月”的加载中路径，未在挂起响应期间直接断言左右滑动；第二条截图测试不比较 `Rect` 或滚动偏移，也不做像素比对或人工检查断言，不能替代位置断言。

#### Scenario: 切换期间不混入旧月份数据

- Test/check:
  - [X] `pandora_actions/test/field/person_calendar/person_calendar_window_loading_test.dart::switchMonthWhileLoading_hidesOldMonthData`
  - [X] `pandora_actions/test/field/person_calendar/person_calendar_window_loading_test.dart::switchMonthWhileLoading_keepsAuthorizedCardAndPageRect`
- Assertion scope: 切换 10 月→9 月且 9 月响应挂起时，断言旧 10 月完成率 `33%`、10 月任务条、10 月日志行和“十月日志”文本均不存在，所有 `JournalDayMarker.hasJournal` 均为 false，并显示“2026年9月 · 日志”和完成率/日志加载 key；另一条测试断言当前周期标签为 `2026.09`，切换完成后才显示 9 月姓名、`50%` 和“九月日志”。
- Coverage note: 未单独断言日历任务区状态条的加载文案；旧任务条的隐藏和切换完成后的 9 月数据由两条测试组合覆盖。

#### Scenario: 三源完成后一次性显示当前窗口

- Test/check:
  - [X] `pandora_actions/test/field/person_calendar/person_calendar_window_loading_test.dart::switchMonthWhileLoading_waitsForAllSourcesThenShowsCurrentWindow`
- Assertion scope: 任务可先返回，但在 9 月概览和日志挂起时断言 9 月任务条不出现、完成率显示加载 key；完成日志后仅等待一帧，仍断言 9 月任务条不存在；完成概览并读取完成后，才同时出现 9 月任务条、`50%` 和“九月日志”。
- Coverage note: 任务源未被 `Completer` 挂起，只覆盖“任务先返回、日志先完成、概览后完成”的顺序；“概览先返回”“任务后返回”等其它“任一源先返回”顺序未覆盖。“日志完成、概览未完成”的中间帧只直接断言任务条和完成率加载态，没有单独断言 9 月日志行/完成率值仍不出现。

#### Scenario: 同月切换视图时保持完成率位置

- Test/check:
  - [X] `pandora_actions/test/field/person_calendar/person_calendar_window_loading_test.dart::sameMonthModeSwitch_keepsCardRectAndCompletionMonth`
  - [X] `pandora_actions/test/field/person_calendar/person_calendar_query_window_test.dart::dayWeekMonthUseCorrectTaskAndLogRanges`
  - [X] `pandora_actions/test/field/person_calendar/person_calendar_layout_test.dart::modeSwitchKeepsInfoAndJournalListOutsideCardStable`
- Assertion scope: 10 月内月→周切换且概览响应挂起时，断言周视图已出现、日历卡 `Rect` 与切换前相等、资料卡仍显示“2026年10月 · 完成率”和值 `33%`；概览完成后仍是周视图。查询窗口测试断言初始概览/日志月份为 2026 年 10 月，周模式任务查询 `2026-10-12..2026-10-18`、概览仍为 10 月，日模式任务查询 `2026-10-15..2026-10-15`，切到九月跨月周后概览月份为 9 月、日志缓存包含 9/10 月；未断言月视图任务查询范围或逐模式日志请求。布局测试在加载完成后依次切换周/日/月并断言联系方式卡与日志列表 `Rect` 与切换前相等、日历卡高 396。
- Coverage note: 同月切换的加载期只断言日历卡 `Rect` 和完成率内容，没有断言 `person-contact-completion-card` 的加载期位置；布局测试只覆盖加载完成后的资料卡/日志列表位置。同月切换只直接测试月→周，未测试月→日或周→日。查询窗口测试覆盖部分任务/概览/日志读取，但不覆盖加载期 `Rect`。

### Requirement: 人员详情窗口读取的加载、失败与权限边界

#### Scenario: 暂时加载不清空已授权资料

- Test/check:
  - [X] `pandora_actions/test/field/person_calendar/person_calendar_window_loading_test.dart::windowLoading_keepsAuthorizedContactWithoutFullPageState`
  - [X] `pandora_actions/test/field/person_calendar/person_calendar_window_loading_test.dart::switchMonthWhileLoading_keepsAuthorizedCardAndPageRect`
- Assertion scope: 新窗口日志/概览挂起时，断言旧联系方式手机号和邮箱、身份头、资料卡、日历卡和页面框架仍在；没有“员工视图读取失败”或“没有访问权限”；日志与完成率显示加载 key；响应完成后才替换为新月份手机号。
- Coverage note: 未直接断言“本月暂无已保存日志”“这一天没有任务”等真实空态文案不出现；加载 key 与旧数据隐藏由组合断言覆盖。

#### Scenario: 窗口切换失败清空整页

- Test/check:
  - [X] `pandora_actions/test/field/person_calendar/person_calendar_window_loading_test.dart::windowSwitchFailure_clearsOldAuthorizedPage`
  - [X] `pandora_actions/test/field/person_calendar/person_calendar_page_test.dart::logOrTaskFailureOrTargetValidationFailureShowsWholePageRetry`
- Assertion scope: 窗口切换时让概览返回非权限失败，断言出现“员工视图读取失败”，身份头、联系方式卡、日历卡、日志列表、旧姓名和旧手机号全部不存在。首屏日志失败测试断言整页失败、任务条/日志 marker 不出现，并点击“重新读取”后恢复任务条。
- Coverage note: 窗口切换失败只直接覆盖概览源；任务源/日志源在切换窗口失败时的清空分支未单独测试。“重新读取”恢复路径来自首屏失败测试，不是窗口切换失败测试。

#### Scenario: 401或403清空整页数据

- Test/check:
  - [X] `pandora_actions/test/field/person_calendar/person_calendar_window_loading_test.dart::windowSwitch403_clearsPreviousAuthorizedData`
  - [X] `pandora_actions/test/field/person_calendar/person_calendar_permission_test.dart::directoryVisibilityAloneYieldsFullPageDenied`
  - [X] `pandora_actions/test/field/person_calendar/person_calendar_flow_test.dart::permissionDeniedKeepsLookupStackAndHidesProtectedData`
  - [X] `pandora_actions/test/field/person_calendar/person_calendar_pagination_error_test.dart::sameWindowPage403ClearsAllData`
  - [X] `pandora_actions/test/field/person_calendar/person_calendar_refresh_selection_test.dart::sameMonthSelectionDuringRefreshAppliesoverviewDenied`
  - [X] `pandora_actions/test/field/person_calendar/person_calendar_refresh_selection_test.dart::sameMonthSelectionDuringRefreshAppliesjournalDenied`
  - [X] `pandora_actions/test/api_field/calendar_api_test.dart::calendar 403 映射为 denied`
  - [X] `pandora_actions/test/api_field/calendar_api_test.dart::targetTasksUseAssociatedUserIdAndPropagate403`
  - [X] `pandora_actions/test/api_field/journal_api_test.dart::targetMonthUsesCreatorIdAndPropagates403`
  - [X] `pandora_actions/test/api_field/person_calendar_overview_api_test.dart::overviewUsesTargetMonthCountsNotCompanyRateOrRatePercent`
- Assertion scope: 切换月份时概览 403，断言“没有访问权限”，身份头、资料卡、日历卡、日志 marker、旧姓名/手机号/邮箱和旧任务条全部消失。首屏三源拒绝断言整页拒绝且无 marker/任务/资料卡；查找栈测试断言拒绝时下层 `PeopleLookupPage` 仍在、返回可见；分页 403 断言拒绝文案、资料卡消失、日列表消失；刷新期概览/日志拒绝断言资料卡、日历卡、日志列表、marker、姓名和邮箱清空。API 测试断言任务 403（本人和目标人员）分别映射为 `CalendarFailureKind.denied`，目标日志 403 映射为 `JournalFailureKind.permissionDenied`，目标概览 403 映射为 `CalendarFailureKind.denied`。
- Coverage note: 没有直接注入 401 的页面或 API 映射测试；页面测试使用 `CalendarFailureKind.denied`/`JournalFailureKind.permissionDenied` 而非真实 HTTP 状态。没有单独测试周/日切换时 403 的页面清空路径；现有覆盖为月切换、首屏、刷新和日分页。

#### Scenario: 认证失效或目标变化清空旧资料

- Test/check:
  - [X] `pandora_actions/test/field/person_calendar/person_calendar_flow_test.dart::sessionChangeClosesAndClearsTargetData`
  - [X] `pandora_actions/test/field/person_calendar/person_calendar_page_test.dart::personIdChangeRebuildsTargetOwnedState`
- Assertion scope: 退出登录后断言会话为空、资料卡/姓名/旧任务条消失且宿主按钮重新出现。切换 `personId` 后断言姓名变为新目标、新任务条/新日志行出现，旧任务条和旧日志行消失，无异常。
- Coverage note: 会话失效测试没有逐项断言日志 marker、日志列表和完成率；目标变化测试也没有直接断言完成率月份/值。两条测试共同覆盖姓名、任务和日志行，但不是完整数据面的逐项清空断言。两者都在 `ready` 后执行退出或切换，未覆盖请求挂起中的加载期转换；认证场景还缺少“账号失效或切换”分支，现有会话测试只覆盖主动退出登录。

#### Scenario: 旧响应不能覆盖新窗口

- Test/check:
  - [X] `pandora_actions/test/field/person_calendar/person_calendar_window_loading_test.dart::staleWindowResponseAfterSwitchBack_cannotOverwriteCurrentWindow`
  - [X] `pandora_actions/test/field/person_calendar/person_calendar_page_test.dart::staleMonthResponseCannotOverwriteCurrentMonth`
  - [X] `pandora_actions/test/field/person_calendar/person_calendar_page_test.dart::staleDayWeekResponsesCannotOverwriteCurrentView`
- Assertion scope: 9 月响应挂起后切回 10 月，完成旧 9 月日志/概览后仍断言周期为 `2026.10`、姓名为“十月员工”、完成率 `33%`；9 月姓名/日志/日志行不存在，10 月任务条、日志行与日志内容仍存在。`staleMonthResponseCannotOverwriteCurrentMonth` 在完成迟到的 9 月日志/概览后断言当前周期与姓名、9 月日志 marker 不出现、10 月 marker `hasJournal` 为真。`staleDayWeekResponsesCannotOverwriteCurrentView` 在完成旧日响应前断言周视图、周任务、完成率 `50%`、概览月份、日志标题和 `weekDayJournal`；完成旧日响应后只重新断言周视图、周任务、旧日任务条不存在、概览月份和日志标题，没有重新断言完成率值与 week 日志 marker。
- Coverage note: 新测试未单独断言 9 月日志 marker；该项由 `staleMonthResponseCannotOverwriteCurrentMonth` 补充。旧响应完成后未单独断言权限状态。`staleDayWeekResponsesCannotOverwriteCurrentView` 在完成旧响应后没有再次断言完成率 `50%` 和 week 日志 marker，这两项只在旧响应完成前断言。

#### Scenario: 同窗口刷新失败不清空

- Test/check:
  - [X] `pandora_actions/test/field/person_calendar/person_calendar_refresh_error_test.dart::sameWindowRefresh500KeepsVerifiedDataNotFakeEmptyOrSuccess`
- Assertion scope: 同窗口任务刷新返回未知失败后，断言局部刷新错误条存在、原任务条仍存在、资料卡仍存在，且没有整页“员工视图读取失败”。
- Coverage note: 只让任务源返回非权限失败；概览源、日志源的同窗口非权限刷新失败未直接测试。未直接断言完成率数值、日志列表和 marker 在同窗口刷新失败后仍保留；也未显式断言错误条上的“重试”按钮，只断言错误条 key。错误条组件本身包含重试入口，但该测试没有点击重试。

### Requirement: 人员详情日历按当前模式左右滑动翻阅

#### Scenario: 月视图滑动翻月

- Test/check:
  - [X] `pandora_actions/test/field/person_calendar/person_calendar_horizontal_swipe_test.dart::monthSwipeLeftAdvancesMonthAndSwipeRightReturns`
  - [X] `pandora_actions/test/field/person_calendar/person_calendar_selected_day_test.dart::selectedDayAnchorDefaultsToBusinessTodayAndClampsMonth`
- Assertion scope: 月视图从 `2026.10` 左滑 `-120` 后断言仍为月视图且标签为 `2026.11`，右滑 `+120` 后回到 `2026.10`。夹取规则由按钮测试断言：选中 10 月 31 日后点下一月显示 `2026.11`，切到日视图为 `11.30 周一`。
- Coverage note: 横滑测试没有使用月末日期，因此“横滑路径的同日夹到月末”没有直接断言；夹取规则仅由按钮路径覆盖。

#### Scenario: 周视图滑动翻周

- Test/check:
  - [X] `pandora_actions/test/field/person_calendar/person_calendar_horizontal_swipe_test.dart::weekSwipeMovesBySevenDays`
- Assertion scope: 周视图初始标签 `10.12–10.18`，左滑 `-120` 后断言仍为周视图并显示 `10.19–10.25`，右滑 `+120` 后回到 `10.12–10.18`。
- Coverage note: 测试通过周范围标签验证 ±7 天；未使用查询调用或日日志/任务区内容断言横滑后的 selectedDay 读取结果。

#### Scenario: 日视图滑动翻日

- Test/check:
  - [X] `pandora_actions/test/field/person_calendar/person_calendar_horizontal_swipe_test.dart::daySwipeMovesByOneDay`
- Assertion scope: 日视图初始标签 `10.15 周四`，左滑 `-120` 后断言仍为日视图并显示 `10.16 周五`，右滑 `+120` 后回到 `10.15 周四`。
- Coverage note: 未断言新日期的日日志区/任务区读取内容或查询参数；仅通过日视图周期标签验证推进一天。

#### Scenario: 滑动与按钮使用同一推进逻辑

- Test/check:
  - [X] `pandora_actions/test/field/person_calendar/person_calendar_horizontal_swipe_test.dart::swipeAndButtonsShareSamePeriodLogic`
- Assertion scope: 月视图先横滑到 `2026.11`，点击上一月按钮回到 `2026.10`，再点击下一月按钮回到 `2026.11`，验证同一测试内滑动与按钮产生一致的月推进结果。
- Coverage note: 只直接验证月模式的滑动/按钮等价；周和日模式没有在同一测试中交叉比较滑动与按钮结果。也没有比较两条入口产生的读取查询或 selectedDay 夹取结果；夹取规则由月视图按钮测试另行覆盖，不是滑动/按钮等价断言。

#### Scenario: 纵向滚动和任务点击不误触

- Test/check:
  - [X] `pandora_actions/test/field/person_calendar/person_calendar_horizontal_swipe_test.dart::verticalScrollAndTaskTapDoNotAdvancePeriod`
  - [X] `pandora_actions/test/field/person_calendar/person_calendar_horizontal_swipe_test.dart::dragFollowsFingerThenReboundsWithoutAdvancing`
  - [X] `pandora_actions/test/field/person_calendar/person_calendar_horizontal_swipe_test.dart::verticalDragScrollsInnerContentWithoutAdvancingPeriod`
- Assertion scope: 月、周、日三种模式分别纵向拖动后，断言内部滚动偏移发生变化且周期不变；返回月视图点击任务条，断言任务回调收到 `t-1` 且周期仍为 `2026.10`。跟手测试断言未达到翻页阈值时内容产生水平位移、周期不变，松手回弹到原位移且不翻页。
- Coverage note: 没有覆盖日期格点击、日志入口和 `+n` 入口在拖动后不误触。任务点击只覆盖月任务条。

#### Scenario: 本人主日历不受影响

- Test/check:
  - [X] `pandora_actions/test/field/calendar/field_calendar_page_test.dart::selfMonthViewKeepsButterTodayAndNoJournalDecorator`
  - [X] `pandora_actions/test/field/calendar/field_calendar_page_test.dart::selfWeekViewRemainsReachable`
  - [X] `pandora_actions/test/field/calendar/field_calendar_page_test.dart::selfDayViewRemainsReachable`
  - [X] `pandora_actions/test/field/calendar/calendar_period_swipe_test.dart::上下滑动翻月、左右滑动翻周与翻日，保持层级并更新日期查询`
  - [X] `pandora_actions/test/field/calendar/calendar_week_grid_test.dart::weekGrid_verticalScrollDoesNotChangeWeek`
- Assertion scope: 本人月视图无 `JournalDayMarker`/目标日志动作且今天日期格存在；日→周→日路径可到达 `CalendarWeekView`/`CalendarDayView`。本人日历纵滑翻月、横滑翻周/翻日测试断言视图层级和查询范围；周视图纵向滚动测试断言滚动偏移增加、查询调用数不变、七个日期轴仍在。
- Coverage note: 没有直接以待测 key 断言本人主日历“不存在目标人员资料卡”；该行为由本人页面既有结构和 `selfMonthView...` 的无目标日志装饰断言间接覆盖。新增的人员详情横滑测试不运行本人主日历路径，主日历回归由上述既有测试守护。
