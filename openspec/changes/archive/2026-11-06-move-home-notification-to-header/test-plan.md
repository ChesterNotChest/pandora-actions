# Test Plan

## frontend--field-home

### Requirement: 首页固定通知入口与未读徽标

#### Scenario: 右上固定并打开通知列表

- Test/check:
  - [X] pandora_actions/test/field/home/home_layout_smoke_test.dart::light主题滚动每日事项后铃铛固定不遮挡
  - [X] pandora_actions/test/field/home/home_layout_smoke_test.dart::dark主题滚动每日事项后铃铛固定不遮挡
  - [X] pandora_actions/test/field/home/home_review_entry_test.dart::首页读取本人未读数，铃铛打开通知列表而非任务总表
  - [X] pandora_actions/test/field/home/home_reference_geometry_test.dart::390x844 摘要卡内部几何与右标题双行
  - [ ] pandora_actions/test/core/ui/header_visual_audit_test.dart::360x800 / 1.3 / light / 首页（无完整页眉，外壳带新建回调也不出加号）
  - [ ] pandora_actions/test/core/ui/header_visual_audit_test.dart::360x800 / 1.3 / light / 首页（无完整页眉 + 空动作留白）
  - [ ] pandora_actions/test/core/ui/header_visual_audit_test.dart::360x800 / 1.3 / dark / 首页（无完整页眉，外壳带新建回调也不出加号）
  - [ ] pandora_actions/test/core/ui/header_visual_audit_test.dart::360x800 / 1.3 / dark / 首页（无完整页眉 + 空动作留白）
  - [ ] pandora_actions/test/core/ui/header_visual_audit_test.dart::390x844 / 1.3 / light / 首页（无完整页眉，外壳带新建回调也不出加号）
  - [ ] pandora_actions/test/core/ui/header_visual_audit_test.dart::390x844 / 1.3 / light / 首页（无完整页眉 + 空动作留白）
  - [ ] pandora_actions/test/core/ui/header_visual_audit_test.dart::390x844 / 1.3 / dark / 首页（无完整页眉，外壳带新建回调也不出加号）
  - [ ] pandora_actions/test/core/ui/header_visual_audit_test.dart::390x844 / 1.3 / dark / 首页（无完整页眉 + 空动作留白）
- Assertion scope: 浅/深色 layout smoke 断言滚动每日事项后铃铛 rect 不变、仍与 `HomeGreetingHeader` 相交、底边不高于摘要卡顶部、触控至少 48×48；review entry 断言先读取 `/api/notifications/unread-count`，点击进入通知列表/空态而非任务总表，且未请求 `/api/tasks?size=1`。e109 geometry 用例通过，断言铃铛 48×48、中心 (350,39)、在页眉内且底边不高于摘要卡顶部。8 个 header audit 首页用例在 e109 原始第 263 行仍断言 `HomeSummaryStrip` 包含铃铛左上角，**实际 8/8 失败**；它们没有验证问候页眉右侧、命中区右侧边界或与日期内容不重叠。
- Coverage note: e109 `header_visual_audit_test.dart` 的 8 个首页用例失败（另 8 个 profile 用例通过），失败点为旧摘要卡位置断言 `topRect.contains(bellRect.topLeft)`；修复后的 header 测试未入库，不能作为覆盖。没有单条用例同时执行「滚动后点击铃铛」：滚动位置由 layout smoke 覆盖，导航由 review entry 覆盖。深色/尺寸的完整右侧与日期不重叠仍无通过用例。

#### Scenario: 未读数量边界

- Test/check:
  - [X] pandora_actions/test/field/home/home_notification_badge_test.dart::首页light未读数0在铃铛内完整显示
  - [X] pandora_actions/test/field/home/home_notification_badge_test.dart::首页light未读数1在铃铛内完整显示
  - [X] pandora_actions/test/field/home/home_notification_badge_test.dart::首页light未读数99在铃铛内完整显示
  - [X] pandora_actions/test/field/home/home_notification_badge_test.dart::首页light未读数100在铃铛内完整显示
  - [X] pandora_actions/test/field/home/home_notification_badge_test.dart::首页light未读数128在铃铛内完整显示
  - [X] pandora_actions/test/field/home/home_notification_badge_test.dart::首页dark未读数0在铃铛内完整显示
  - [X] pandora_actions/test/field/home/home_notification_badge_test.dart::首页dark未读数1在铃铛内完整显示
  - [X] pandora_actions/test/field/home/home_notification_badge_test.dart::首页dark未读数99在铃铛内完整显示
  - [X] pandora_actions/test/field/home/home_notification_badge_test.dart::首页dark未读数100在铃铛内完整显示
  - [X] pandora_actions/test/field/home/home_notification_badge_test.dart::首页dark未读数128在铃铛内完整显示
  - [X] pandora_actions/test/field/notifications/notification_bell_test.dart::bell count 0 preserves clickability and accessible actual count
- Assertion scope: 0 隐藏数字；1/99 显示原数；100/128 显示 `99+`；非零计数的语义包含真实值「通知，N 条未读」；0 的语义和可点击性由 `notification_bell_test` 覆盖。浅/深色的铃铛均为 48×48、在问候页眉内、底边不高于摘要卡顶部；数字徽标完整落在铃铛范围内。
- Coverage note: 首页 0 计数用例只断言数字隐藏、48×48 和页眉位置，不检查 0 的读屏语义；该分支由 `notification_bell_test.dart::bell count 0` 补齐。

#### Scenario: 全部已读仍可查看历史

- Test/check:
  - [X] pandora_actions/test/field/home/home_review_entry_test.dart::无未读时铃铛仍可进入通知历史或真实空态
  - [X] pandora_actions/test/field/home/home_review_entry_test.dart::首页读取本人未读数，铃铛打开通知列表而非任务总表
  - [X] pandora_actions/test/field/notifications/notification_bell_test.dart::bell count 0 preserves clickability and accessible actual count
- Assertion scope: 0 未读时铃铛仍启用，tooltip 包含「0 条未读」（实际文案为「通知，0 条未读」）；点击进入 `NotificationListPage` 并显示「暂无通知」真实空态，不出现 `TaskOverviewPage`。3 未读用例先读取本人通知未读端点，未请求 `/api/tasks?size=1` 旧任务总数，也未请求 `/api/tasks` 任务总表列表；0 计数组件仍可点击且语义可读。

### Requirement: 顶部摘要密度与每日事项文本

#### Scenario: 参考摘要内几何与单行标题

- Test/check:
  - [ ] pandora_actions/test/field/home/home_reference_geometry_test.dart::390x844 摘要卡内部几何与右标题双行
- Assertion scope: e109 的 `home_reference_geometry_test.dart` 用例通过，但测试名仍为「右标题双行」：它断言摘要分栏线 x≈190、top≈100、高≈94；左标题「事件纪」x≈32、17/600、基线≈112；右标题「任务看板」x≈205、基线≈112、行高 24/17、`maxLines=2`；目标框 Rect(32,148,142,33)，任务框 Rect(205,148,112,33)，正文基线≈170；铃铛 48×48、中心 (350,39)、在页眉内且底边不高于摘要卡顶部。它没有断言实际单行高度、右标题字号/字重、标题彼此/预览框不重叠。
- Coverage note: e109 geometry 测试 12/12 通过，但它只断言 `maxLines=2`，不能证明规格要求的单行标题；修复后增加高度 17/24、右标题 17/600 与不重叠断言的测试未入库。该测试不能计入单行标题覆盖。

#### Scenario: 长内容不撑高顶部

- Test/check:
  - [X] pandora_actions/test/field/home/home_density_test.dart::长内容/加载/空/失败都不改变顶部摘要高度
  - [X] pandora_actions/test/field/home/home_reference_geometry_test.dart::长内容与加载态仍保持126高
  - [X] pandora_actions/test/field/home/home_density_test.dart::长公司任务标题最多两行并明确省略
  - [X] pandora_actions/test/field/home/home_density_test.dart::长目标与长任务自然换行，不破坏两区版式
- Assertion scope: 390×844、1.3 字号下，基准/长文本/空/失败/加载五种状态的摘要高度与基准相差不超过 0.5；390×844、1.0 下长内容和加载态摘要高度仍为 126；长公司任务标题的 `maxLines` 为 1 或 2 且 `TextOverflow.ellipsis`；长目标/长任务存在，当前可见标题存在且无异常。
- Coverage note: 未在长内容、空态或失败态下直接断言两区坐标和每日事项卡 top 不变；空态/失败态只有 1.3 字号下的相对等高，没有 1.0 字号的 126 绝对值；长文本用例只断言标题/内容存在和无异常，未断言 `+n` 或每日事项卡仍留在首屏。

#### Scenario: 溢出提示可展开

- Test/check:
  - [X] pandora_actions/test/field/home/home_density_test.dart::公司目标摘要显示准确+n并可进入对应展开页
  - [X] pandora_actions/test/field/home/home_expansion_test.dart::公司重要事项超过首屏容量时摘要显示溢出提示，展开可滚动
  - [X] pandora_actions/test/api_field/home_api_test.dart::公司目标与公司重要事项使用真实路径和 Bearer 头读取
- Assertion scope: 10 个目标时实际可见 tile 少于 10，`home-overflow-label` 的文本为 `+${10-visible}`，点击左标题进入 `HomeExpandedPage`；12 个任务时出现溢出提示，点击右标题进入展开页，展开列表包含「任务 t10」且不包含「任务 t12」；首页 API 只请求 `/api/goals/home` 和 `/api/tasks/assigned/upcoming-home`，带 Bearer，不附 page/size/limit/offset 等分页参数。
- Coverage note: 任务溢出用例只断言提示存在和 t10/t12 边界，未断言任务 `+n` 的精确数值；API 用例只证明客户端不附分页参数，未直接断言服务端目标/任务查询上限为 10。目标 `+n` 的精确条数已覆盖。

## frontend--field-daily-plans

### Requirement: 加载、失败与刷新

#### Scenario: 首次加载不闪整页

- Test/check:
  - [X] pandora_actions/test/field/daily_plans/daily_plans_calendar_test.dart::加载状态文案使用每日事项且不出现任务
  - [X] pandora_actions/test/field/home/home_layout_smoke_test.dart::smoke home renders top summary and daily calendar
- Assertion scope: 读取挂起时每日事项区域显示轻量状态，状态文本包含「每日事项」且不出现「任务」；就绪首页同时存在公司摘要、`每日事项` 标题和 `DailyPlansKeys.calendar` 月历，不出现旧板块。
- Coverage note: 没有在同一个慢读取挂起帧中断言首页顶部摘要、通知入口和月历网格仍可见；加载用例是独立的每日事项区域，首页 smoke 使用即时返回数据，未直接证明没有整页 loading 替换。

#### Scenario: 刷新失败保留旧内容

- Test/check:
  - [X] pandora_actions/test/field/daily_plans/daily_plans_controller_test.dart::网络中断或坏解析不发布部分快照并保留最近完整快照
  - [X] pandora_actions/test/field/daily_plans/daily_plans_calendar_test.dart::刷新失败保留旧条目并显示每日事项失败说明
  - [ ] pandora_actions/test/field/daily_plans/daily_plans_calendar_test.dart::刷新失败后旧条目仍可编辑
  - [ ] pandora_actions/test/field/daily_plans/daily_plans_calendar_test.dart::刷新失败后显示重试入口
- Assertion scope: controller 在 malformed 失败后仍保留原 `currentPlans` 且 `failure` 非空；页面刷新失败后原条目 bar 仍存在，显示「本次刷新失败」，不出现「任务」文案。
- Coverage note: 页面用例只断言旧 bar 存在、显示「本次刷新失败」和没有「任务」文案；**未断言旧条目仍可编辑，也未断言刷新失败后出现重试入口**。controller 的旧快照保留和页面旧 bar 存在不能覆盖这两项，目前没有真实测试验证；上述两个 `[ ]` 是计划测试，尚未创建。

#### Scenario: 刷新中保留旧快照

- Test/check:
  - [X] pandora_actions/test/field/daily_plans/daily_plans_controller_test.dart::刷新中保留完整快照并只标记refreshing
  - [X] pandora_actions/test/field/daily_plans/daily_plans_calendar_test.dart::刷新状态文案使用每日事项且不出现任务
- Assertion scope: 刷新挂起时 controller 的 `phase` 为 `refreshing`，`currentPlans` 仍是旧条目；页面显示「正在刷新本月每日事项…」且不出现「任务」文案。
- Coverage note: 页面用例没有在刷新挂起帧断言旧 bar 和 `+n` 仍渲染，也没有在同一帧断言顶部摘要和月历存在；旧快照保留由 controller 用例覆盖。

#### Scenario: 同账号刷新不取消在途PATCH

- Test/check:
  - [X] pandora_actions/test/field/daily_plans/daily_plans_controller_test.dart::同账号刷新不取消在途PATCH且旧GET不覆盖已提交日期
- Assertion scope: PATCH 挂起时发起同账号刷新，PATCH 仍完成；旧 GET 返回源日期后，最终目标日有条目、源日为空。

#### Scenario: 同账号刷新不取消在途POST

- Test/check:
  - [X] pandora_actions/test/field/daily_plans/daily_plans_controller_test.dart::同账号刷新不取消在途POST且旧GET不覆盖新建事项
- Assertion scope: POST 挂起时发起同账号刷新，POST 仍完成；不包含新条目的旧 GET 不覆盖创建结果，最终目标日包含 id 9 的新建事项。

#### Scenario: 同账号刷新不取消在途DELETE

- Test/check:
  - [X] pandora_actions/test/field/daily_plans/daily_plans_controller_test.dart::同账号刷新不取消在途DELETE且旧GET不恢复已删除事项
- Assertion scope: DELETE 挂起时发起同账号刷新，DELETE 仍完成；仍包含旧条目的 GET 不恢复删除结果，最终源日为空且 `currentPlans` 为空。

#### Scenario: 状态文案使用每日事项

- Test/check:
  - [X] pandora_actions/test/field/daily_plans/daily_plans_calendar_test.dart::加载状态文案使用每日事项且不出现任务
  - [X] pandora_actions/test/field/daily_plans/daily_plans_calendar_test.dart::刷新状态文案使用每日事项且不出现任务
  - [X] pandora_actions/test/field/daily_plans/daily_plans_calendar_test.dart::失败态显示每日事项文案和重试且不出现任务
  - [X] pandora_actions/test/field/daily_plans/daily_plans_calendar_test.dart::无权限状态文案使用每日事项且不出现任务
  - [ ] pandora_actions/test/field/daily_plans/daily_plans_calendar_test.dart::网络失败状态显示「每日事项」文案
- Assertion scope: 加载状态包含「每日事项」；刷新状态显示「正在刷新本月每日事项…」；403 denied 显示「没有权限查看或修改每日事项。」；这三种状态、网络失败状态都断言不出现「任务」，网络失败和 denied 还显示「重新读取」。**网络失败测试只断言「网络不可用，请检查连接后重试。」、重试入口和无「任务」文案，没有断言「每日事项」**；该状态文案目前未验证。
- Coverage note: 现有 `失败态显示每日事项文案和重试且不出现任务` 的名称包含「每日事项」，但实际断言只有通用网络文案、`重新读取` 和无「任务」；它没有断言「每日事项」文案。新增的 `[ ]` 计划测试用于补齐这一缺口，尚未创建。用例还都在独立的每日事项区域运行，不是整页首页。

#### Scenario: 空态、断网与无权限可区分

- Test/check:
  - [X] pandora_actions/test/field/daily_plans/daily_plans_calendar_test.dart::空结果是真实空态且不显示重试
  - [X] pandora_actions/test/field/daily_plans/daily_plans_calendar_test.dart::失败态显示每日事项文案和重试且不出现任务
  - [X] pandora_actions/test/field/daily_plans/daily_plans_calendar_test.dart::无权限状态文案使用每日事项且不出现任务
- Assertion scope: 成功空结果不显示旧「本月还没有每日事项」提示，保留 `DailyPlansKeys.calendar` 空月历和 `DailyPlansKeys.addButton` 新建入口，且没有「重新读取」；网络失败显示「网络不可用，请检查连接后重试。」和重试，403 显示「没有权限查看或修改每日事项。」和重试，两者都不出现「任务」文案。
- Coverage note: 空态用例只断言旧空态文案不存在，未断言页面上不存在其他任意提示文案；断网与无权限由两个独立用例分别断言，未在同一帧对照两者的差异。

#### Scenario: 坏数据不覆盖完整快照

- Test/check:
  - [X] pandora_actions/test/field/daily_plans/daily_plans_controller_test.dart::网络中断或坏解析不发布部分快照并保留最近完整快照
  - [X] pandora_actions/test/field/daily_plans/daily_plans_calendar_test.dart::刷新失败保留旧条目并显示每日事项失败说明
  - [X] pandora_actions/test/field/daily_plans/daily_plans_calendar_test.dart::失败态显示每日事项文案和重试且不出现任务
- Assertion scope: controller 收到 malformed 失败后保留旧 `currentPlans` 并设置 `failure`；页面网络失败保留旧 bar 并显示「本次刷新失败」，不清空月历；无旧快照的初始网络失败显示失败说明和重试。
- Coverage note: 页面用例使用的是网络失败而不是无法解析的响应；没有直接断言坏解析后 `+n` 不变。坏解析下的快照保留由 controller 用例覆盖，页面级只覆盖网络失败保留旧 bar 和无旧快照失败层。
