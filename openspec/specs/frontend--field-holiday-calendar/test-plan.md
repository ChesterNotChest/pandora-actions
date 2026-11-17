# frontend--field-holiday-calendar Test Plan

Spec: [spec.md](spec.md)

## Current Mapping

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

#### Scenario: 缓存到期后重新查看

- Test/check:
  - [X] pandora_actions/test/field/holiday/holiday_store_test.dart::缓存到期后再次查看会重读未知日期并显示新公告
  - [X] pandora_actions/test/field/holiday/holiday_store_test.dart::缓存到期重读失败保留旧标记，随后允许重试
  - [X] pandora_actions/test/field/holiday/holiday_store_test.dart::到期后同范围并发查看共用重读并可刷新已知日期
  - [X] pandora_actions/test/field/calendar/calendar_holiday_return_test.dart::恢复月视图时重读过期节假日标记
  - [X] pandora_actions/test/field/calendar/calendar_holiday_return_test.dart::详情遮挡时恢复前台不刷新，返回月历后才重读
  - [X] pandora_actions/test/field/daily_plans/daily_plans_holiday_test.dart::返回每日事项时重读已过期节假日标记
  - [X] pandora_actions/test/field/home/home_holiday_return_test.dart::返回首页时重读已过期节假日标记
- Assertion scope: 一小时内复用未知结果；到期重读后显示新公告；重读失败保留原标记，后续重试可更新；到期并发查看复用同一请求，并刷新已知日期；任务月历恢复前台及每日事项重新可见时重读并显示新标记，详情遮挡时不提前读取。
- Coverage note: 日志与人员详情未直接模拟跨一小时后重新进入。

#### Scenario: 跨月连续滚动

- Test/check:
  - [X] pandora_actions/test/field/calendar/field_calendar_holiday_test.dart::跨月连续滚动后新月份日期按实际日期显示标记
  - [X] pandora_actions/test/field/holiday/holiday_store_test.dart::旧区间迟到响应不覆盖同日期的新请求结果
  - [X] pandora_actions/test/field/calendar/field_calendar_holiday_test.dart::连续滚动期间旧区间响应迟到不回退共享日期标记
- Assertion scope: 触摸月网格连续滚动到 2026-10 后，10-01 的休息徽标按实际日期出现且无异常；较旧区间请求晚于新区间返回时，同日期仍保留新区间的补班标记，旧区间只补充自己的独立日期，不回退共享日期。Widget 用例先让新区间返回「班」、旧区间再迟到返回「休」，断言共享日期仍显示「班」且无异常。
- Coverage note: store 层用例覆盖旧区间补充独立日期；Widget 用例覆盖共享日期不被迟到旧响应回退。两段合起来覆盖连续滚动与迟到响应的组合。
