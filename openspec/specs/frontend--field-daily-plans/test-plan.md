# frontend--field-daily-plans Test Plan

Spec: [spec.md](spec.md)

## Current Mapping

### Requirement: 私有每日事项与共享任务隔离

#### Scenario: 只显示当前账号的数据

- Test/check:
  - [X] pandora_actions/test/api_field/daily_plans_api_test.dart::每日事项请求只带Bearer和时间范围且不带owner-page-size
  - [X] pandora_actions/test/api_field/daily_plans_api_test.dart::每日事项GET返回完整数组且条目只解析id-content-start_time
  - [X] pandora_actions/test/field/daily_plans/daily_plans_calendar_test.dart::两条件直接显示且不出现+n
  - [X] pandora_actions/test/field/daily_plans/daily_plans_calendar_test.dart::五条同刻显示+3且不出现任务状态或负责人
- Assertion scope: GET 使用 `/api/daily-items`、Bearer 和 `start_time_from`/`start_time_to`，无 owner/page/size；完整 48 条按响应顺序解析，条目只读 `id`/`content`/`start_time`，不完整条目整份拒绝；页面显示两条正文且不显示时刻；五条时显示 `+3`、不出现任务状态/负责人/共享任务新建入口。

#### Scenario: 越权写入不伪装成功

- Test/check:
  - [X] pandora_actions/test/api_field/daily_plans_api_test.dart::每日事项403和404映射为领域失败
  - [X] pandora_actions/test/api_field/daily_plans_api_test.dart::删除走DELETE并解析ApiResponseVoid且错误映射为领域失败
  - [X] pandora_actions/test/field/daily_plans/daily_plans_editor_test.dart::删除失败保留条目并显示可读错误
- Assertion scope: 读取/更新和删除的 403/404 分别映射为 denied/notFound；DELETE 成功路径解析空 data；删除网络失败时编辑表单和条目保留并显示可读错误，不关闭表单伪装成功。
- Coverage note: 没有 UI 测试覆盖 403 特定的更新或删除失败状态；现有 UI 失败用例使用网络错误，403/404 仅由 API 映射测试覆盖。

### Requirement: 首页月历与连续滚动

#### Scenario: 初始月份与跨月滚动

- Test/check:
  - [X] pandora_actions/test/field/daily_plans/daily_plans_calendar_test.dart::初始为业务当前月并真实手势上下滚动跨月
  - [X] pandora_actions/test/field/home/home_layout_smoke_test.dart::smoke home renders top summary and daily calendar
  - [X] pandora_actions/test/field/calendar/calendar_continuous_month_test.dart::跨年任务在 12 月与次年 1 月的真实周上连续显示
  - [X] pandora_actions/test/field/calendar/calendar_continuous_month_test.dart::控制器按可见范围预取相邻月份，并合并跨月任务
- Assertion scope: 每日事项初始月份为业务当前月 2026.11，真实手势拖动后跨月；首页 smoke 确认每日事项月历存在；共享连续月视图测试覆盖跨年周连续和按可见范围预取相邻月份。

#### Scenario: 现有月历不受影响

- Test/check:
  - [X] pandora_actions/test/field/calendar/calendar_continuous_month_test.dart::跨月任务在月份边界与月中使用同一任务条，不断裂
  - [X] pandora_actions/test/field/person_calendar/person_calendar_continuous_mode_test.dart::员工日历双向连续跨月，页面外壳稳定且按目标人员取日志
  - [X] pandora_actions/test/field/calendar/calendar_continuous_default_regression_test.dart::默认overlay为空且laneCount为3时任务月历保留+n状态层和点击
  - [X] pandora_actions/test/field/person_calendar/person_calendar_continuous_default_regression_test.dart::默认参数人员月历保留+n状态层和点击
- Assertion scope: 任务月历跨月条不间断；人员月历双月滚动、外壳稳定和按目标人员取日志；默认 overlay/laneCount 下任务与人员月历的 `+n`、状态层和点击仍工作。

### Requirement: 每日事项页头月份控制

#### Scenario: 非当前月出现回到本月

- Test/check:
  - [X] pandora_actions/test/field/daily_plans/daily_plans_calendar_test.dart::非当前月显示回到本月图标与底部小字且具有无障碍名称
- Assertion scope: 用真实纵向拖动进入相邻月份后，断言「回到本月」动作存在；小字为单行且 `didExceedMaxLines=false`，文字颜色等于页头 `HomePalette.ink`；动作有 tooltip 与语义名称「回到本月」，不以额外文字按钮呈现，命中高度 48、宽度不少于 48。
- Coverage note: 该用例在 390×844/1.0 下断言；窄屏 1.3 倍字号由「窄屏与放大字号」用例补证。

#### Scenario: 当前月不占位

- Test/check:
  - [X] pandora_actions/test/field/daily_plans/daily_plans_calendar_test.dart::当前月不呈现回到本月也不保留占位或置灰控件
- Assertion scope: 业务当前月 2026.11 时，月标签为 `2026.11`；`DailyPlansKeys.backToCurrentMonth`、文字「回到本月」和对应语义均不存在；页头高度仍为 112，新建入口仍在。
- Coverage note: 没有逐一枚举所有可能占位 Widget；以动作 key/文字/语义均不存在且页头尺寸不变证明没有动作占位。

#### Scenario: 点击回到本月

- Test/check:
  - [X] pandora_actions/test/field/daily_plans/daily_plans_calendar_test.dart::点击回到本月回到业务当前月并定位今天且保留已有事项
- Assertion scope: 先从当前月真实滚动到相邻月，再点击「回到本月」；断言月标签恢复 `2026.11`、动作消失、11 月 5 日的事项条仍在；今日日期格 `dayTarget(2026-11-05)` 的中心仍落在日历卡内；点击新建入口仍打开编辑器。
- Coverage note: “定位今天”以今日日期格中心仍在日历可视范围内证明，没有读取精确滚动 offset。

#### Scenario: 窄屏与放大字号

- Test/check:
  - [X] pandora_actions/test/field/daily_plans/daily_plans_visual_geometry_test.dart::360×800 1.3 倍字号非当前月回到本月完整可达且不溢出
- Assertion scope: 360×800、1.3 倍字号下真实滚动到相邻月；「回到本月」高度约 48、宽度不少于 48，底部小字 `didExceedMaxLines=false`；动作矩形不与月份标签或新建入口相交；tooltip 存在且无布局异常。
- Coverage note: 只断言几何、单行与无重叠，没有做像素截图比对。

### Requirement: 每日事项卡页级图标动作底部小字

#### Scenario: 新建动作显示底部小字

- Test/check:
  - [X] pandora_actions/test/field/daily_plans/daily_plans_calendar_test.dart::新建动作显示底部新建小字且不增高卡头
- Assertion scope: 加号按钮内存在单行「新建」小字，颜色等于 `HomePalette.ink`；按钮 tooltip 与语义名称均为「新建每日事项」；页头高度仍为 112，加号命中范围恰为 48×48，小字中心位于按钮矩形内；点击按钮打开编辑器。
- Coverage note: “卡片标题、月份与星期表头位置不被增高或挤动”由页头固定 112 高与按钮/小字结构断言证明，没有逐项读取每个标题的基线。

#### Scenario: 底部小字不溢出

- Test/check:
  - [X] pandora_actions/test/field/daily_plans/daily_plans_visual_geometry_test.dart::360×800 1.3 倍字号新建小字单行且与加号共用命中范围
- Assertion scope: 360×800、1.3 倍字号下「新建」为单行（`maxLines=1`、`softWrap=false`）且 `didExceedMaxLines=false`；加号命中范围不少于 48×48，小字中心在按钮矩形内，按钮矩形不与月份标签相交；无布局异常。
- Coverage note: 未做像素截图比对；“与加号共用同一命中范围”以同一按钮内的子树与中心点归属证明。

### Requirement: 每日前两条与隐藏计数

#### Scenario: 恰好两条

- Test/check:
  - [X] pandora_actions/test/field/daily_plans/daily_plans_controller_test.dart::两条件不生成隐藏计数
  - [X] pandora_actions/test/field/daily_plans/daily_plans_calendar_test.dart::两条件直接显示且不出现+n
- Assertion scope: controller 的 visible 为两条、hidden 为空；页面渲染两条 bar，不出现 `+n`，也不显示 `09:00`/`10:00` 时刻文本。

#### Scenario: 第三条起显示 +n

- Test/check:
  - [X] pandora_actions/test/field/daily_plans/daily_plans_controller_test.dart::五条同刻按开始时刻和id稳定排序且只取前两条
  - [X] pandora_actions/test/field/daily_plans/daily_plans_calendar_test.dart::三条显示前两条与+1且浮窗只列隐藏条目
  - [X] pandora_actions/test/field/daily_plans/daily_plans_calendar_test.dart::五条同刻显示+3且不出现任务状态或负责人
- Assertion scope: 同刻五条按 id 升序稳定取前两条，hidden 为 id 3/4/5；页面第三条场景显示 `+1` 并只列隐藏项，五条场景直接显示 `+3` 且隐藏三条不渲染为 bar。

### Requirement: 隐藏事项浮窗

#### Scenario: 浮窗只列隐藏条目

- Test/check:
  - [X] pandora_actions/test/field/daily_plans/daily_plans_calendar_test.dart::三条显示前两条与+1且浮窗只列隐藏条目
  - [X] pandora_actions/test/field/daily_plans/daily_plans_calendar_test.dart::点击浮窗隐藏条目打开编辑并保留正文
- Assertion scope: 点击 `+1` 后浮窗存在，只包含 hiddenItem(3) 与正文「第三条」，不包含 hiddenItem(1)；点击隐藏条目打开编辑并保留「第三条」正文。

#### Scenario: 关闭浮窗不写入

- Test/check:
  - [X] pandora_actions/test/field/daily_plans/daily_plans_calendar_test.dart::关闭浮窗不写入并保持月历位置
  - [X] pandora_actions/test/field/daily_plans/daily_plans_calendar_test.dart::系统返回只关闭浮窗不离开首页
  - [X] pandora_actions/test/field/daily_plans/daily_plans_calendar_test.dart::滚动月历关闭浮窗
- Assertion scope: 点击浮窗外关闭浮窗，`repo.creates` 为空，月历顶部位置不变；系统返回只移除浮窗，每日事项和首页仍在；滚动月历关闭浮窗。
- Coverage note: 只有外部点击关闭用例断言 create 为空；返回/滚动关闭未单独断言 update/delete 请求为零。

### Requirement: 新建、编辑与删除

#### Scenario: 编辑时保留时分

- Test/check:
  - [X] pandora_actions/test/field/daily_plans/daily_plans_editor_test.dart::仅改内容保留原时分
  - [X] pandora_actions/test/api_field/daily_plans_api_test.dart::仅改内容保留原日期时分并发送对应 UTC 时间
- Assertion scope: 原事项业务时间 2026-11-05 14:30:45.123，只改内容保存后 PATCH body 的 `start_time` 为 `2026-11-05T06:30:00.000Z`，没有被重置为业务零点；API 用例同时断言 `end_time` 与 `start_time` 相同。
- Coverage note: 页面用例只断言开始时刻保留 14:30，没有单独断言原结束时刻；API 用例的结束时刻由同一业务日期写入，未构造“开始与结束时分不同”的只改内容场景。

#### Scenario: 新建提交业务日零点

- Test/check:
  - [X] pandora_actions/test/field/daily_plans/daily_plans_editor_test.dart::新建每日事项可选择起始日期并保存
  - [X] pandora_actions/test/api_field/daily_plans_api_test.dart::POST start_time 精确为2026-11-05T16:00:00.000Z且响应只含id-content-start_time
- Assertion scope: 表单显示起止日期时间，选择 2026-11-06 并保存后发送业务零点，关闭编辑器；接口测试检查 POST 的 `start_time` 与 `end_time` 为同一业务零点。

#### Scenario: 表单编辑提交业务日零点

- Test/check:
  - [X] pandora_actions/test/field/daily_plans/daily_plans_editor_test.dart::表单编辑保留原时分
  - [X] pandora_actions/test/api_field/daily_plans_api_test.dart::编辑目标日期保留原时分并发送对应 UTC 时间
- Assertion scope: 原事项改至 2026-11-06 后保留 14:30，提交 `2026-11-06T06:30:00.000Z`；接口用例同时断言 `start_time` 与 `end_time`。

#### Scenario: 仅改内容也提交业务日零点

- Test/check:
  - [X] pandora_actions/test/field/daily_plans/daily_plans_editor_test.dart::仅改内容保留原时分
  - [X] pandora_actions/test/api_field/daily_plans_api_test.dart::仅改内容保留原日期时分并发送对应 UTC 时间
- Assertion scope: 只改内容时保留 2026-11-05 14:30，提交 `2026-11-05T06:30:00.000Z`；接口用例同时断言 `start_time` 与 `end_time`。

#### Scenario: 空内容被拒绝

- Test/check:
  - [X] pandora_actions/test/field/daily_plans/daily_plans_editor_test.dart::空内容不发送请求且显示必填错误
  - [X] pandora_actions/test/field/daily_plans/daily_plans_controller_test.dart::空内容不发写入请求
- Assertion scope: UI 显示「请填写事项内容。」、表单保持打开且无 POST；controller 对空白内容抛失败且 creates 为空。

#### Scenario: 删除成功与失败

- Test/check:
  - [X] pandora_actions/test/field/daily_plans/daily_plans_editor_test.dart::删除成功后移除条目且失败时保留并显示错误
  - [X] pandora_actions/test/field/daily_plans/daily_plans_editor_test.dart::删除失败保留条目并显示可读错误
  - [X] pandora_actions/test/api_field/daily_plans_api_test.dart::删除走DELETE并解析ApiResponseVoid且错误映射为领域失败
- Assertion scope: 确认删除成功时 DELETE 一次、条目和表单移除；网络失败时条目和表单保留并显示错误；API 删除使用 DELETE `/api/daily-items/{id}`、空 body，成功解析 null，403/404 映射 denied/notFound。

### Requirement: 长按拖放改期

#### Scenario: 跨日事项改期

- Test/check:
  - [X] pandora_actions/test/field/daily_plans/daily_plans_controller_test.dart::跨月事项在覆盖日显示，移动后保留时间和跨度
- Assertion scope: 一条 2026-11-30 14:30 至 2026-12-02 16:45 的跨日事项在覆盖日 12-01 可见；移动到 12-01 后开始为 12-01 14:30、结束为 12-03 16:45，起止差值与移动前完全相同，原 11-30 不再显示、12-03 显示移动后事项。
- Coverage note: 该用例在控制器层验证跨日跨度同步平移，没有通过真实长按拖动手势或页面渲染验证同一跨日事项；单日拖动由“可见条目换日”用例覆盖。

#### Scenario: 可见条目换日

- Test/check:
  - [X] pandora_actions/test/field/daily_plans/daily_plans_drag_test.dart::长按可见条目拖到目标日期只改年月日并保留14:30:45.123
  - [X] pandora_actions/test/field/daily_plans/daily_plans_controller_test.dart::拖动只改日期并保留14:30:45.123
  - [X] pandora_actions/test/api_field/daily_plans_api_test.dart::拖动PATCH保留14:30:45.123且仅为目标日06:30:45.123Z
- Assertion scope: 真实长按拖动只发一次更新；原 14:30:45.123 在改到 2026-11-06 后编码为 `2026-11-06T06:30:45.123Z`；内容/id 不变，bar 仍存在。

#### Scenario: 隐藏条目跨月拖动

- Test/check:
  - [X] pandora_actions/test/field/daily_plans/daily_plans_drag_test.dart::浮窗拖出仅视觉隐藏源Draggable保持挂载且边缘连续更新
- Assertion scope: 浮窗拖出后浮窗仍存在但视觉隐藏，源 Draggable 保持挂载；持续边缘滚动跨月，静止手指释放后 PATCH 使用当前布局下指尖日期，保留 14:30:45.123，浮窗关闭。

#### Scenario: 取消或更新失败恢复原位

- Test/check:
  - [X] pandora_actions/test/field/daily_plans/daily_plans_drag_test.dart::取消拖动不发请求且停止边缘滚动
  - [X] pandora_actions/test/field/daily_plans/daily_plans_drag_test.dart::取消拖动清理边缘timer并卸载浮窗
  - [X] pandora_actions/test/field/daily_plans/daily_plans_drag_test.dart::释放在日历外不发PATCH并保留原位
  - [X] pandora_actions/test/field/daily_plans/daily_plans_drag_test.dart::更新失败回滚日期并显示可读错误
- Assertion scope: 取消后无更新、bar 保留、月份标签不变；浮窗取消后卸载；释放在日历外不发 PATCH 且 bar 保留；PATCH 网络失败恢复 bar 并显示「网络不可用…」。

### Requirement: 加载、失败与刷新

#### Scenario: 首次加载不闪整页

- Test/check:
  - [X] pandora_actions/test/field/daily_plans/daily_plans_calendar_test.dart::加载状态文案使用每日事项且不出现任务
  - [X] pandora_actions/test/field/home/home_layout_smoke_test.dart::smoke home renders top summary and daily calendar
  - [X] pandora_actions/test/field/home/home_loading_snapshot_test.dart::首次读取较慢时首页摘要与月历网格仍可见且不整页加载
- Assertion scope: 读取挂起时每日事项区域显示轻量状态，状态文本包含「每日事项」且不出现「任务」；就绪首页同时存在公司摘要、`每日事项` 标题和 `DailyPlansKeys.calendar` 月历，不出现旧板块。慢读取用例在同一挂起帧断言 `HomeSummaryStrip`、问候头、通知入口、`事件纪`/`任务看板`、每日事项卡、`CalendarKeys.monthGrid` 与「正在读取本月每日事项…」同时存在；唯一的 `CircularProgressIndicator` 位于每日事项状态层内，证明没有整页 loading 替换。
- Coverage note: 未做像素截图或整页路由级 loading 动画比对；以同帧 widget 可见性和进度指示器归属证明首页不闪整页。

#### Scenario: 刷新失败保留旧内容

- Test/check:
  - [X] pandora_actions/test/field/daily_plans/daily_plans_controller_test.dart::网络中断或坏解析不发布部分快照并保留最近完整快照
  - [X] pandora_actions/test/field/daily_plans/daily_plans_calendar_test.dart::刷新失败保留旧条目并显示每日事项失败说明
- Assertion scope: 刷新失败保留旧条目与完整快照，显示每日事项失败说明；旧条目可打开编辑器，重试重新读取并恢复。

#### Scenario: 刷新中保留旧快照

- Test/check:
  - [X] pandora_actions/test/field/daily_plans/daily_plans_controller_test.dart::刷新中保留完整快照并只标记refreshing
  - [X] pandora_actions/test/field/daily_plans/daily_plans_calendar_test.dart::刷新状态文案使用每日事项且不出现任务
  - [X] pandora_actions/test/field/home/home_loading_snapshot_test.dart::刷新进行中保留旧条目与+n且首页摘要月历仍可见
- Assertion scope: 刷新挂起时 controller 的 `phase` 为 `refreshing`，`currentPlans` 仍是旧条目；页面显示「正在刷新本月每日事项…」且不出现「任务」文案。首页刷新挂起帧同时断言旧 bar 1/2、`+1` 和隐藏的 bar 3 不出现，`HomeSummaryStrip`、问候头、通知入口、每日事项卡和 `CalendarKeys.monthGrid` 仍在；唯一进度指示器位于每日事项状态层。刷新完成后状态层消失且旧 bar/`+1` 仍可读。
- Coverage note: 未做像素截图；以刷新挂起帧的旧内容与首页骨架同帧存在证明没有整页 loading 或旧快照清空。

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
- Assertion scope: 加载、刷新、网络失败和无权限状态文案均标明每日事项且不出现任务；失败状态提供重试。
- Coverage note: 测试范围为每日事项区域。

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

### Requirement: 账号隔离与迟到响应

#### Scenario: 切换账号

- Test/check:
  - [X] pandora_actions/test/field/daily_plans/daily_plans_controller_test.dart::A读取在途时切换账号只显示B的数据
  - [X] pandora_actions/test/field/home/home_layout_smoke_test.dart::显式每日事项仓库和会话参数变化会同步替换控制器
- Assertion scope: A 的读取保持挂起时切换 B；B 先显示自身数据；A 完成后 currentPlans 仍只有 B；首页显式换 daily 仓库/session 后旧的 A 事项消失、B 事项显示，旧缓存不残留。

#### Scenario: 迟到写入与拖动结果

- Test/check:
  - [X] pandora_actions/test/field/daily_plans/daily_plans_controller_test.dart::旧账号迟到的create成功不写入新账号缓存
  - [X] pandora_actions/test/field/daily_plans/daily_plans_controller_test.dart::旧账号迟到的update成功不写入新账号缓存
  - [X] pandora_actions/test/field/daily_plans/daily_plans_controller_test.dart::旧账号迟到的delete成功不删除新账号同id事项
  - [X] pandora_actions/test/field/daily_plans/daily_plans_controller_test.dart::旧账号迟到的move失败不回滚新账号数据
  - [X] pandora_actions/test/field/daily_plans/daily_plans_controller_test.dart::旧账号迟到的move成功不写入新账号日期和内容
- Assertion scope: 账号切换后 create/update/delete/move 的迟到结果都不进入 B 缓存；delete 不删 B 同 id；move 失败不回滚且成功不写入 A 的日期/内容，B 的 id/content/date 保持。

#### Scenario: 离开可见只清理读取与拖动

- Test/check:
  - [X] pandora_actions/test/field/daily_plans/daily_plans_controller_test.dart::不可见后丢弃迟到读取并停止加载态
  - [X] pandora_actions/test/field/daily_plans/daily_plans_controller_test.dart::可见性切换不取消正常会话内已发出的create
  - [X] pandora_actions/test/field/daily_plans/daily_plans_controller_test.dart::可见性切换不取消正常会话内已发出的update
  - [X] pandora_actions/test/field/daily_plans/daily_plans_controller_test.dart::可见性切换不取消正常会话内已发出的delete
  - [X] pandora_actions/test/field/daily_plans/daily_plans_controller_test.dart::可见性切换不取消正常会话内已发出的move
  - [X] pandora_actions/test/field/daily_plans/daily_plans_drag_test.dart::拖动中不可见停止边缘timer且不提交
- Assertion scope: 不可见后迟到读取被丢弃且 phase 回 idle；create/update/delete/move 在会话不变时仍完成并正确更新缓存；拖动中隐藏停止边缘 timer、月份标签不再变化且不提交 PATCH。

#### Scenario: 会话失效或页面销毁使迟到写入失效

- Test/check:
  - [X] pandora_actions/test/field/daily_plans/daily_plans_controller_test.dart::updateSession(null)后迟到的create结果不写入新会话缓存
  - [X] pandora_actions/test/field/daily_plans/daily_plans_controller_test.dart::updateSession(null)后迟到的update结果不写入新会话缓存
  - [X] pandora_actions/test/field/daily_plans/daily_plans_controller_test.dart::updateSession(null)后迟到的delete结果不写入新会话缓存
  - [X] pandora_actions/test/field/daily_plans/daily_plans_controller_test.dart::updateSession(null)后迟到的move结果不写入新会话缓存
  - [X] pandora_actions/test/field/daily_plans/daily_plans_controller_test.dart::dispose后迟到的create结果不写入缓存
  - [X] pandora_actions/test/field/daily_plans/daily_plans_controller_test.dart::dispose后迟到的update结果不写入缓存
  - [X] pandora_actions/test/field/daily_plans/daily_plans_controller_test.dart::dispose后迟到的delete结果不写入缓存
  - [X] pandora_actions/test/field/daily_plans/daily_plans_controller_test.dart::dispose后迟到的move结果不写入缓存
- Assertion scope: updateSession(null) 后四类迟到写入不进入新会话缓存且 pending 归零；dispose 后四类迟到写入不写入缓存。

#### Scenario: 会话失效或页面销毁停止拖动

- Test/check:
  - [X] pandora_actions/test/field/daily_plans/daily_plans_drag_test.dart::拖动中会话变化销毁源并清理timer
- Assertion scope: 拖动中切换会话并重建源后，边缘 timer 不再改变月份标签且不提交 PATCH。

### Requirement: 每日事项月历视觉几何

#### Scenario: 参考周几何与日期基线

- Test/check:
  - [X] pandora_actions/test/field/daily_plans/daily_plans_visual_geometry_test.dart::390x844 周高 132 与日期基线 404-536-668-800
  - [X] pandora_actions/test/field/daily_plans/daily_plans_visual_geometry_test.dart::选中日期圆心 195-530 半径 16
- Assertion scope: 断言每日事项卡内标题 x32/基线264/22/700、副文案 x32/288/12/400、新增中心 (346,262)/48、月份 x32/332/23/600、星期 x32..358 七等分/基线364/13/600、首条分隔线与 379..827 裁剪坐标（1px 边框内缘，允许边框抗锯齿差）；周行高 132；四周日期基线 404/536/668/800；11 月 5 日选中圆圆心 (195,530)、半径 16、填色 #FFDDA2；相邻月日期 #89908F/400，本月 #303A3A/600。
- Coverage note: 每日事项通过 `CalendarWeekGeometry` 覆盖 132/32；现有测试默认 96/28，因此新增几何测试并保留共享默认回归。

#### Scenario: 两条事项与 +n 几何

- Test/check:
  - [X] pandora_actions/test/field/daily_plans/daily_plans_calendar_test.dart::三条显示前两条与+1且浮窗只列隐藏条目
  - [X] pandora_actions/test/field/daily_plans/daily_plans_calendar_test.dart::五条同刻显示+3且不出现任务状态或负责人
  - [X] pandora_actions/test/field/daily_plans/daily_plans_visual_geometry_test.dart::390x844 五条显示前两条与+3胶囊28.57×18
- Assertion scope: 现有用例断言三条时只渲染前两条、第三条不渲染、`+1`，五条时 `+3` 且不出现任务状态/负责人；五条 fixture 断言两条 Rect 44.57×34、顶边 y548/y586、间隔 4、圆角 9、正文 11.5 两行完整、`+3` 胶囊 28.57×18、水平中心 x195、顶边 y620、圆角 9/#F5E7CC/#303A3A（SVG rect 顶边 620，中心 y629）。
- Coverage note: 使用五条 fixture 对照 SVG 的 `+3`；现有三条 `+1` 用例保留作为计数边界，不替代五条参考几何。

#### Scenario: 共享日历默认不变

- Test/check:
  - [X] pandora_actions/test/field/calendar/calendar_continuous_default_regression_test.dart::默认overlay为空且laneCount为3时任务月历保留+n状态层和点击
  - [X] pandora_actions/test/field/person_calendar/person_calendar_continuous_default_regression_test.dart::默认参数人员月历保留+n状态层和点击
  - [X] pandora_actions/test/field/calendar/calendar_continuous_geometry_override_test.dart::未传几何覆盖时任务与人员月历周高和日期圆保持原值
- Assertion scope: 任务默认回归断言 `+n`、状态层和点击；人员默认回归只断言 `+1` 与点击，不声称覆盖状态层。新增用例断言未传几何覆盖时任务月历仍为 3 lane、最小周高 `CalendarMetrics.monthWeekHeight=120`（视口更大时沿原 max 规则）、日期圆 28；人员紧凑月历仍为周高 88/日期圆 22（1.0 字号），`weekdayHeader`/`weekGeometry` 为 null 时没有每日事项样式泄漏。
- Coverage note: 现有回归覆盖行为，新增用例补齐任务 120/28、人员紧凑 88/22 的精确默认几何，防止“为了每日事项改坏共享日历”。

#### Scenario: 窄屏大字与深色仍可滚动

- Test/check:
  - [X] pandora_actions/test/field/home/home_density_test.dart::深色 1.3 字号仍保留两区标题和日历
  - [X] pandora_actions/test/field/daily_plans/daily_plans_calendar_test.dart::初始为业务当前月并真实手势上下滚动跨月
  - [X] pandora_actions/test/field/daily_plans/daily_plans_visual_geometry_test.dart::360x800 1.3 深色日期事项不重叠且可滚动
- Assertion scope: 现有用例断言深色/1.3 下两区标题和日历存在、真实手势可跨月；新增用例断言 360×800/1.3 深色下 132 周行按字号放大、两条事项间隔/不重叠、月历仍可滚动且不按月吸附。
- Coverage note: 现有跨月用例在 132 周高下已重跑；新增用例覆盖大字/深色的新组合。

#### Scenario: 视觉改造后业务交互保留

- Test/check:
  - [X] pandora_actions/test/field/daily_plans/daily_plans_calendar_test.dart::初始为业务当前月并真实手势上下滚动跨月
  - [X] pandora_actions/test/field/daily_plans/daily_plans_calendar_test.dart::跨业务日午夜定时同步today且滚到他月新建使用业务当天
  - [X] pandora_actions/test/field/daily_plans/daily_plans_calendar_test.dart::恢复前台同步业务当天标识
  - [X] pandora_actions/test/field/daily_plans/daily_plans_drag_test.dart::长按可见条目拖到目标日期只改年月日并保留14:30:45.123
  - [X] pandora_actions/test/field/daily_plans/daily_plans_drag_test.dart::浮窗拖出仅视觉隐藏源Draggable保持挂载且边缘连续更新
  - [X] pandora_actions/test/field/daily_plans/daily_plans_drag_test.dart::取消拖动不发请求且停止边缘滚动
  - [X] pandora_actions/test/field/daily_plans/daily_plans_drag_test.dart::更新失败回滚日期并显示可读错误
  - [X] pandora_actions/test/field/daily_plans/daily_plans_editor_test.dart::新建每日事项可选择起始日期并保存
  - [X] pandora_actions/test/field/daily_plans/daily_plans_editor_test.dart::表单编辑保留原时分
  - [X] pandora_actions/test/field/daily_plans/daily_plans_editor_test.dart::删除成功后移除条目且失败时保留并显示错误
  - [X] pandora_actions/test/field/daily_plans/daily_plans_controller_test.dart::A读取在途时切换账号只显示B的数据
  - [X] pandora_actions/test/field/daily_plans/daily_plans_controller_test.dart::网络中断或坏解析不发布部分快照并保留最近完整快照
  - [X] pandora_actions/test/field/daily_plans/daily_plans_controller_test.dart::同账号刷新不取消在途PATCH且旧GET不覆盖已提交日期
- Assertion scope: 跨月真实手势不吸附；跨业务日/前台恢复同步 today；拖动只改年月日并保留 14:30:45.123，浮窗拖出源 Draggable 保持挂载、边缘滚动持续，取消/失败回滚；表单删除走每日事项仓储；A 在途切换 B 不继承 A，坏解析保留旧快照，同账号刷新不覆盖在途 PATCH。
- Coverage note: 新建和编辑使用当前起止时间表单；这些 locator 覆盖视觉改造必须保留的主路径，但不覆盖每一个失败分支；未列出的账号隔离/可见性/写入失败分支继续由现有每日事项测试套件运行，不在本行重复堆叠。

### Requirement: 同一事项的写入互斥

#### Scenario: 在途移动期间再次写入

- Test/check:
  - [X] pandora_actions/test/field/daily_plans/daily_plans_write_exclusion_test.dart::同一事项改期在途时拒绝后续移动编辑删除，完成后允许重试 false
  - [X] pandora_actions/test/field/daily_plans/daily_plans_write_exclusion_test.dart::同一事项改期在途时拒绝后续移动编辑删除，完成后允许重试 true
  - [X] pandora_actions/test/field/daily_plans/daily_plans_editor_test.dart::同一事项正在改期时编辑显示冲突提示且不重复提交
  - [X] pandora_actions/test/field/daily_plans/daily_plans_drag_test.dart::改期在途时再次拖动提示等待且不重复请求
- Assertion scope: 首次写入在途期间重复移动、编辑、删除均失败且不发请求，缓存保持首次乐观结果；编辑表单和拖动显示冲突提示；首次成功或失败后可重新移动，失败恢复原位置。
- Coverage note: Widget 手势在 Flutter 测试环境模拟，未测试真实设备或服务端收到请求后网络断开的最终顺序。

#### Scenario: 不同事项可独立写入

- Test/check:
  - [X] pandora_actions/test/field/daily_plans/daily_plans_write_exclusion_test.dart::不同事项写入互不阻塞
- Assertion scope: 第一项请求尚在途中时，第二项成功发出独立更新请求。

#### Scenario: 编辑或删除期间再次移动

- Test/check:
  - [X] pandora_actions/test/field/daily_plans/daily_plans_write_exclusion_test.dart::编辑和删除在途时阻止同一事项被拖动
- Assertion scope: 编辑或删除在途时移动被拒绝，不产生额外更新；已有写入完成。
- Coverage note: 冲突文案由移动在途时的 Widget 手势用例覆盖，未分别对编辑和删除在途重做手势测试。

#### Scenario: 会话切换后的同标识写入

- Test/check:
  - [X] pandora_actions/test/field/daily_plans/daily_plans_write_exclusion_test.dart::旧会话写入完成不释放新会话同标识写入的锁
- Assertion scope: 新会话同 id 写入可以发出；旧请求完成不恢复旧日期，且新请求的锁仍阻止删除；最终显示新响应日期与内容。

#### Scenario: 旧读取失败晚于写入成功

- Test/check:
  - [X] pandora_actions/test/field/daily_plans/daily_plans_controller_test.dart::刷新、坏数据与在途写入 旧读取失败迟于写入成功时重读且不保留过期错误
- Assertion scope: 旧读取晚于成功移动失败后，重新读取目标月份，不保留旧错误，缓存保留成功移动。

### Requirement: 表单长度与隐藏事项实时一致

#### Scenario: 表单内容超限

- Test/check:
  - [X] pandora_actions/test/field/daily_plans/daily_plans_editor_test.dart::超出内容长度时本地提示且不发送请求
  - [X] pandora_actions/test/field/daily_plans/daily_plans_editor_test.dart::表情按UTF-16长度校验200边界
- Assertion scope: 输入 201 个英文字符或 101 个表情不发创建请求；输入修正后可继续编辑，100 个表情可提交。
- Coverage note: 未单独测试已有事项编辑超限；创建和编辑复用相同表单校验。

#### Scenario: 浮窗中事项被刷新删除

- Test/check:
  - [X] pandora_actions/test/field/daily_plans/daily_plans_calendar_test.dart::浮窗打开时刷新删除隐藏事项后不再显示旧条目
  - [X] pandora_actions/test/field/daily_plans/daily_plans_calendar_test.dart::刷新使隐藏项直接可见时关闭旧浮窗
- Assertion scope: 打开浮窗后，刷新删除隐藏事项或使其变为直接可见，旧浮窗关闭，不再显示过期条目。

#### Scenario: 浮窗拖动保持源组件

- Test/check:
  - [X] pandora_actions/test/field/daily_plans/daily_plans_drag_test.dart::浮窗拖出仅视觉隐藏源Draggable保持挂载且边缘连续更新
  - [X] pandora_actions/test/field/daily_plans/daily_plans_drag_test.dart::浮窗拖动期间刷新移除事项仍保留源至手势结束
- Assertion scope: 浮窗长按拖动后源浮窗保持挂载，边缘滚动跨月，释放按最终日期发送更新并关闭浮窗；拖动期间刷新移除原事项，源仍挂载，取消后关闭且无写请求。

### Requirement: 每日事项可编辑跨天时分

#### Scenario: 跨月事项

- Test/check:
  - [X] pandora_actions/test/field/daily_plans/daily_plans_controller_test.dart::跨月事项在覆盖日显示，移动后保留时间和跨度
  - [X] pandora_actions/test/field/daily_plans/daily_plans_editor_test.dart::表单编辑保留原时分
- Assertion scope: 控制器构造 2026-11-30 14:30 至 2026-12-02 16:45 的跨月事项，断言 12-01 覆盖日显示该事项；移动到 12-01 后开始为 12-01 14:30、结束为 12-03 16:45，跨度不变。编辑表单用例断言修改日期后仍保留 14:30 时分，不重置为零点。
- Coverage note: 没有单条用例从跨月事项打开编辑表单并同时断言起止时分与跨度；覆盖日显示/跨度由控制器用例、编辑保留时分由单日表单用例分别覆盖。
