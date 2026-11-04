# Test Plan

本文件只做场景到当前测试/检查的映射。`[X]` 表示已核对定位存在且声明的断言覆盖该行范围，不代表测试执行结果；`[ ]` 表示仍有未确认或未创建的计划项。执行日志和通过数量不写入本文件。

## frontend--field-daily-plans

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

#### Scenario: 新建提交业务日零点

- Test/check:
  - [X] pandora_actions/test/field/daily_plans/daily_plans_editor_test.dart::新建每日事项表单只有内容与日期并POST目标日零点
  - [X] pandora_actions/test/field/daily_plans/daily_plans_controller_test.dart::新建提交业务日零点并更新月历
  - [X] pandora_actions/test/api_field/daily_plans_api_test.dart::POST start_time 精确为2026-11-05T16:00:00.000Z且响应只含id-content-start_time
  - [X] pandora_actions/test/field/daily_plans/daily_plans_calendar_test.dart::跨业务日午夜定时同步today且滚到他月新建使用业务当天
  - [X] pandora_actions/test/field/daily_plans/daily_plans_calendar_test.dart::恢复前台同步业务当天标识
- Assertion scope: 表单无「时间/时刻」字段，内容去空白；业务日 2026-11-06（+08）提交 `2026-11-05T16:00:00.000Z`；POST body 只有 content/start_time，响应解析 id/content/start_time，新条目进入对应日期，成功后表单关闭；跨业务日午夜 timer、前台恢复会同步 today，滚到他月后点击新建仍默认业务当天 2026-11-06。

#### Scenario: 表单编辑提交业务日零点

- Test/check:
  - [X] pandora_actions/test/field/daily_plans/daily_plans_editor_test.dart::表单编辑提交目标日零点且不保留旧14:30:45.123
  - [X] pandora_actions/test/field/daily_plans/daily_plans_controller_test.dart::表单编辑提交目标日零点且不保留旧14:30:45.123
- Assertion scope: 编辑表单有内容/日期；原记录 2026-11-05 14:30:45.123（+08）改到 2026-11-06 时 PATCH 为 `2026-11-05T16:00:00.000Z`，内容更新，旧时分秒不保留，成功后表单关闭。

#### Scenario: 仅改内容也提交业务日零点

- Test/check:
  - [X] pandora_actions/test/field/daily_plans/daily_plans_editor_test.dart::仅改内容仍按原业务日零点提交
  - [X] pandora_actions/test/field/daily_plans/daily_plans_controller_test.dart::仅改内容仍按原业务日零点提交
  - [X] pandora_actions/test/api_field/daily_plans_api_test.dart::仅改内容PATCH start_time精确为2026-11-04T16:00:00.000Z
- Assertion scope: 原记录 2026-11-05 14:30:45.123（+08）只改正文时 PATCH 为 `2026-11-04T16:00:00.000Z`，旧时刻归零，成功后表单关闭。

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
- Assertion scope: 读取挂起时每日事项区域显示轻量状态且文案只含「每日事项」；首页 smoke 同时保持顶部摘要和每日事项月历存在。
- Coverage note: 没有单条「首取较慢」测试在同一个挂起帧中断言顶部摘要、通知和月历仍可见；当前由加载状态和首页 smoke 组合覆盖。

#### Scenario: 刷新失败保留旧内容

- Test/check:
  - [X] pandora_actions/test/field/daily_plans/daily_plans_controller_test.dart::网络中断或坏解析不发布部分快照并保留最近完整快照
  - [X] pandora_actions/test/field/daily_plans/daily_plans_calendar_test.dart::刷新失败保留旧条目并显示每日事项失败说明
- Assertion scope: 旧完整快照在失败后仍在，failure 非空；页面旧 bar 仍可读，显示「本次刷新失败」且不出现任务文案。

#### Scenario: 刷新中保留旧快照

- Test/check:
  - [X] pandora_actions/test/field/daily_plans/daily_plans_controller_test.dart::刷新中保留完整快照并只标记refreshing
  - [X] pandora_actions/test/field/daily_plans/daily_plans_calendar_test.dart::刷新状态文案使用每日事项且不出现任务
- Assertion scope: controller 在刷新挂起时 phase 为 refreshing 且 currentPlans 仍是旧快照；UI 显示「正在刷新本月每日事项…」且不出现任务文案。
- Coverage note: UI 刷新用例未在挂起帧断言旧 bar/+n 仍渲染；旧快照保留由 controller 用例覆盖。

#### Scenario: 同账号刷新不取消在途PATCH

- Test/check:
  - [X] pandora_actions/test/field/daily_plans/daily_plans_controller_test.dart::同账号刷新不取消在途PATCH且旧GET不覆盖已提交日期
- Assertion scope: PATCH 挂起时 refresh 发起，PATCH 仍完成；旧 GET 返回源日期后不覆盖已提交目标日期，最终目标日有条目、源日为空。

#### Scenario: 同账号刷新不取消在途POST

- Test/check:
  - [X] pandora_actions/test/field/daily_plans/daily_plans_controller_test.dart::同账号刷新不取消在途POST且旧GET不覆盖新建事项
- Assertion scope: POST 挂起时 refresh 发起，POST 仍完成；不包含新条目的旧 GET 不覆盖创建结果，最终目标日有 id 9 条目。

#### Scenario: 同账号刷新不取消在途DELETE

- Test/check:
  - [X] pandora_actions/test/field/daily_plans/daily_plans_controller_test.dart::同账号刷新不取消在途DELETE且旧GET不恢复已删除事项
- Assertion scope: DELETE 挂起时 refresh 发起，DELETE 仍完成；仍含旧条目的 GET 不恢复删除结果，最终源日为空。

#### Scenario: 状态文案使用每日事项

- Test/check:
  - [X] pandora_actions/test/field/daily_plans/daily_plans_calendar_test.dart::加载状态文案使用每日事项且不出现任务
  - [X] pandora_actions/test/field/daily_plans/daily_plans_calendar_test.dart::刷新状态文案使用每日事项且不出现任务
  - [X] pandora_actions/test/field/daily_plans/daily_plans_calendar_test.dart::失败态显示每日事项文案和重试且不出现任务
  - [X] pandora_actions/test/field/daily_plans/daily_plans_calendar_test.dart::无权限状态文案使用每日事项且不出现任务
- Assertion scope: 加载、刷新、网络失败、403 denied 四种状态都显示「每日事项」相关文案，不出现「任务」；失败/denied 显示「重新读取」。

#### Scenario: 空态、断网与无权限可区分

- Test/check:
  - [X] pandora_actions/test/field/daily_plans/daily_plans_calendar_test.dart::空结果是真实空态且不显示重试
  - [X] pandora_actions/test/field/daily_plans/daily_plans_calendar_test.dart::失败态显示每日事项文案和重试且不出现任务
  - [X] pandora_actions/test/field/daily_plans/daily_plans_calendar_test.dart::无权限状态文案使用每日事项且不出现任务
- Assertion scope: 空态显示「本月还没有每日事项」且无重试；网络失败和 denied 分别显示各自消息和「重新读取」，不混为空态。

#### Scenario: 坏数据不覆盖完整快照

- Test/check:
  - [X] pandora_actions/test/field/daily_plans/daily_plans_controller_test.dart::网络中断或坏解析不发布部分快照并保留最近完整快照
  - [X] pandora_actions/test/field/daily_plans/daily_plans_calendar_test.dart::刷新失败保留旧条目并显示每日事项失败说明
- Assertion scope: controller 对 malformed 失败保留旧完整快照并设置 failure；页面网络失败保留旧 bar 并显示本次刷新失败。
- Coverage note: 页面级用例使用网络失败而非 malformed；没有直接断言坏解析时 `+n` 不变，坏解析保留快照由 controller 覆盖。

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

## frontend--field-home

### Requirement: 首页公司摘要与每日事项分区

#### Scenario: 顶部与下方比例

- Test/check:
  - [X] pandora_actions/test/field/home/home_density_test.dart::顶部两区共享一个摘要条、等宽等高，日历占其余高度
  - [X] pandora_actions/test/field/home/home_layout_smoke_test.dart::顶部两区约占六分之一且下方每日事项占其余高度
- Assertion scope: 两区同顶、等宽等高；每日事项区域高度在顶部摘要 4~6 倍；smoke 直接断言顶部占比 closeTo(1/6)。

#### Scenario: 旧板块不再出现

- Test/check:
  - [X] pandora_actions/test/field/home/home_page_test.dart::两区使用固定标题与左右位置，不出现旧四宫格标题
  - [X] pandora_actions/test/field/home/home_svg2_test.dart::新首页不再渲染旧四区，保留两区摘要和每日事项
- Assertion scope: 首页只有公司目标/公司重要事项两区，固定标题和左右顺序；不出现个人十大任务、今天的日志、公司十大任务或旧四宫格；每日事项仍在。

### Requirement: 公司十大目标展示

#### Scenario: 按配置展示公司目标

- Test/check:
  - [X] pandora_actions/test/field/home/home_controller_test.dart::目标只展示进行中配置，归档项移除且不补位
  - [X] pandora_actions/test/field/home/home_page_test.dart::空摘要使用各自的空态说明
- Assertion scope: 进行中目标保留，归档目标移除，后续前移，最多十条；空配置显示真实目标空态和任务空态，不用其他板块补位。

#### Scenario: 归档目标不补位

- Test/check:
  - [X] pandora_actions/test/field/home/home_controller_test.dart::目标只展示进行中配置，归档项移除且不补位
- Assertion scope: 归档的 g2 被移除，g1/g3…前移，最终包含 10 条进行中目标，不补入其他目标。

### Requirement: 公司摘要先展开再进详情

#### Scenario: 公司摘要保留三级阅读

- Test/check:
  - [X] pandora_actions/test/field/home/home_expansion_test.dart::公司目标摘要展开到板块页并返回
  - [X] pandora_actions/test/field/home/home_expansion_test.dart::首页compact任务预览条点击先进入展开页而非详情
  - [X] pandora_actions/test/field/home/home_layout_smoke_test.dart::顶部公司摘要先进入展开列表而不是直接详情
  - [X] pandora_actions/test/field/home/home_expanded_navigation_test.dart::HomeSectionId.companyTasks 展开列表打开任务详情时，详情是最上层路由且返回保留列表
- Assertion scope: 目标摘要进入展开页并返回；直接点击 compact 任务预览条先进入展开列表而不是详情；列表进入详情后返回保留列表/滚动位置，再返回首页。

#### Scenario: 每日事项直接编辑

- Test/check:
  - [X] pandora_actions/test/field/home/home_layout_smoke_test.dart::首页点击每日事项打开编辑而不是公司任务详情
- Assertion scope: 点击首页每日事项 bar 打开 `DailyPlansKeys.editor`，不出现 `HomeExpandedPage`，不进入公司任务展开或详情；编辑器保留正文。

### Requirement: 公司摘要名称与状态呈现

#### Scenario: 不合成条目名称

- Test/check:
  - [X] pandora_actions/test/field/home/home_density_test.dart::任务摘要只显示视觉状态，不显示可见状态标签
  - [X] pandora_actions/test/field/home/home_density_test.dart::长目标与长任务自然换行，不破坏两区版式
  - [X] pandora_actions/test/field/home/home_expansion_test.dart::公司目标展开只描边完整换行且无编辑入口
  - [X] pandora_actions/test/field/home/home_layout_smoke_test.dart::长公司任务展开列表保留完整原文
  - [X] pandora_actions/test/field/daily_plans/daily_plans_editor_test.dart::长每日事项内容编辑可读完整原文
  - [X] pandora_actions/test/field/home/home_expanded_navigation_test.dart::公司任务长标题进入详情后保留完整原文
- Assertion scope: 顶部任务显示原文且无可见状态标签；长目标/长任务原文在顶部存在；长目标展开页完整换行；长公司任务在展开列表和详情保留同一完整原文；长每日事项编辑器读取完整原文。

#### Scenario: 公司任务状态不占文字

- Test/check:
  - [X] pandora_actions/test/field/home/home_density_test.dart::任务摘要只显示视觉状态，不显示可见状态标签
  - [X] pandora_actions/test/field/home/home_density_test.dart::只有进行中任务进入公司重要事项，且没有可见状态标签
  - [X] pandora_actions/test/field/home/home_expansion_test.dart::公司任务展开列表留白与任务信息分层
  - [X] pandora_actions/test/field/home/home_expanded_navigation_test.dart::公司任务长标题进入详情后保留完整原文
- Assertion scope: 顶部任务不显示状态文字；展开 tile 显示真实状态「进行中」且语义包含标题与状态；详情显示真实状态文字；非进行中任务不出现。

### Requirement: 顶部摘要密度与每日事项文本

#### Scenario: 长内容不撑高顶部

- Test/check:
  - [X] pandora_actions/test/field/home/home_density_test.dart::长内容/加载/空/失败都不改变顶部摘要高度
  - [X] pandora_actions/test/field/home/home_density_test.dart::长公司任务标题最多两行并明确省略
- Assertion scope: 基准/长文本/空/失败/加载五种状态的顶部摘要高度一致；长公司任务标题实际 1~2 行以内且使用 ellipsis。

#### Scenario: 溢出提示可展开

- Test/check:
  - [X] pandora_actions/test/field/home/home_density_test.dart::公司目标摘要显示准确+n并可进入对应展开页
  - [X] pandora_actions/test/field/home/home_expansion_test.dart::公司重要事项超过首屏容量时摘要显示溢出提示，展开可滚动
  - [X] pandora_actions/test/api_field/home_api_test.dart::公司目标与公司重要事项使用真实路径和 Bearer 头读取
- Assertion scope: 10 条目标时 `+n` 精确等于 10-实际可见目标数，点击进入展开页；12 条任务时展开只显示前 10 条（t10 在、t12 不在）且无异常；真实 API 仅请求 `/api/goals/home` 与 `/api/tasks/assigned/upcoming-home`，完整 query 为空，无 page/size/limit/offset，不扫描任务全量。

### Requirement: 首页三区独立读取状态

#### Scenario: 单区失败不顶掉其他区

- Test/check:
  - [X] pandora_actions/test/field/home/home_page_test.dart::一格失败不阻塞另一格，重试只重读失败格
  - [X] pandora_actions/test/field/home/home_page_test.dart::两区同时失败时原位显示失败与重试
  - [X] pandora_actions/test/field/home/home_layout_smoke_test.dart::smoke home renders top summary and daily calendar
- Assertion scope: 目标失败时任务仍显示，重试只重读失败目标；两区同时失败时原位显示失败/重试；首页 smoke 同时显示两个公司标题和每日事项月历。
- Coverage note: 没有单条测试断言「目标失败时每日事项仍可读/可编辑」；当前由失败隔离与每日事项共存两条分开覆盖。

#### Scenario: 空结果与失败可区分

- Test/check:
  - [X] pandora_actions/test/field/home/home_page_test.dart::空摘要使用各自的空态说明
  - [X] pandora_actions/test/field/home/home_controller_test.dart::刷新失败时保留已有有效内容，并明确标识本次失败
  - [X] pandora_actions/test/field/home/home_page_test.dart::两区同时失败时原位显示失败与重试
  - [X] pandora_actions/test/field/daily_plans/daily_plans_calendar_test.dart::空结果是真实空态且不显示重试
  - [X] pandora_actions/test/field/daily_plans/daily_plans_calendar_test.dart::失败态显示每日事项文案和重试且不出现任务
- Assertion scope: 两区空态显示各自说明；刷新失败保留旧 items 并标 refreshFailed；失败态原位显示说明/重试；每日事项空态无重试，网络失败有可读说明和重试。
- Coverage note: 没有单条 page-level 断言首页刷新失败仍保留旧内容并显示说明；controller 与每日事项失败测试分别覆盖。

### Requirement: 首页无完整页眉且不提供共享任务新建

#### Scenario: 共享任务加号不出现

- Test/check:
  - [X] pandora_actions/test/field/home/home_page_test.dart::首页无页眉，通知从安全区下开始且不遮挡两区
  - [X] pandora_actions/test/field/home/home_page_test.dart::首页不再提供新建任务入口
  - [X] pandora_actions/test/field/home/home_top_action_test.dart::顶部留白点击不触发新建任务
- Assertion scope: 首页无 PageHeader；通知铃铛从安全区下开始且不遮挡两区、触控 ≥48；首页无「新建任务」tooltip 或 add icon；注入 `openTaskCreate` 后点击顶部留白仍不触发新建。

#### Scenario: 每日事项入口可实际使用

- Test/check:
  - [X] pandora_actions/test/field/home/home_layout_smoke_test.dart::首页点击每日事项加号打开新建
  - [X] pandora_actions/test/field/daily_plans/daily_plans_editor_test.dart::新建每日事项表单只有内容与日期并POST目标日零点
- Assertion scope: 首页每日事项加号打开每日事项新建表单；表单只有内容/日期，保存通过 DailyPlansRepository POST 每日事项并成功后关闭。
- Coverage note: 没有断言共享任务创建回调未被调用的 spy；当前只证明入口打开每日事项表单且保存走每日事项仓储，不声称直接验证了共享任务回调为零。

### Requirement: 公司十大任务展示本人即将到期任务

#### Scenario: 自动取今天与未来

- Test/check:
  - [X] pandora_actions/test/field/home/home_controller_test.dart::公司重要事项先过滤进行中与非空今天/未来截止，再截取前十条
  - [X] pandora_actions/test/field/home/home_controller_test.dart::公司任务保留服务端顺序和截止日期字段
  - [X] pandora_actions/test/field/home/home_layout_smoke_test.dart::公司重要事项只保留进行中且截止今天/未来
- Assertion scope: 过滤 closed/no-due/past 后从合法项取前十条，保持输入服务端顺序，不按客户端 due 重排；dueAt 字段正确保留；smoke 验证状态/截止过滤。
- Coverage note: 截止时间升序、同时间 id 升序属于服务端口径；前端测试只证明不重排服务端结果，没有客户端排序断言。

#### Scenario: 仅进行中

- Test/check:
  - [X] pandora_actions/test/field/home/home_controller_test.dart::公司重要事项先过滤进行中与非空今天/未来截止，再截取前十条
  - [X] pandora_actions/test/field/home/home_layout_smoke_test.dart::公司重要事项只保留进行中且截止今天/未来
- Assertion scope: 非进行中/无截止/过期项被过滤，过滤发生在十条截断前，最终仅进行中；closed-first 不占配额。

#### Scenario: 服务端排除无效项

- Test/check:
  - [X] pandora_actions/test/api_field/home_api_test.dart::公司目标与公司重要事项使用真实路径和 Bearer 头读取
  - [X] pandora_actions/test/api_field/home_api_test.dart::权限失败映射为权限错误，不返回空结果
  - [X] pandora_actions/test/field/home/home_controller_test.dart::公司任务超过十条时只取前十条，不补位
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserServiceTest.java::upcomingHomeOnlyKeepsActiveAssignedAndViewableTasks
- Assertion scope: 前端使用真实 `/api/tasks/assigned/upcoming-home` 和 Bearer，403 映射 denied 而非空；controller 最多十项不补位；后端测试排除未关联、失效关联、逻辑删除、无查看权限和昨日任务。
- Coverage note: 前端只对服务端返回集合做展示/截断，不复制后端 SQL 权限条件；服务端排除由 TaskUserServiceTest 证明，前后端分工明确。

#### Scenario: 标题与数据同源

- Test/check:
  - [X] pandora_actions/test/field/home/home_page_test.dart::两区使用固定标题与左右位置，不出现旧四宫格标题
  - [X] pandora_actions/test/api_field/home_api_test.dart::公司目标与公司重要事项使用真实路径和 Bearer 头读取
- Assertion scope: 可见标题为「公司十大重要事项」；API 从公司任务路径读取并映射任务字段，未请求个人任务或日志。
- Coverage note: 没有单条测试同时断言「标题绑定 companyTasks 数据源」；标题和真实数据路径分别覆盖，标题与数据同源是组合结论。

### Requirement: 公司目标条目使用仅描边圆角框

#### Scenario: 长目标与放大字号

- Test/check:
  - [X] pandora_actions/test/field/home/home_density_test.dart::长内容/加载/空/失败都不改变顶部摘要高度
  - [X] pandora_actions/test/field/home/home_density_test.dart::公司目标摘要显示准确+n并可进入对应展开页
  - [X] pandora_actions/test/field/home/home_expansion_test.dart::公司目标展开只描边完整换行且无编辑入口
- Assertion scope: 长文本/放大字号场景顶部高度稳定；目标 `+n` 按可见 tile 数精确；展开页长目标完整换行、只描边。

#### Scenario: 仅描边且无新入口

- Test/check:
  - [X] pandora_actions/test/field/home/home_expansion_test.dart::公司目标展开只描边完整换行且无编辑入口
- Assertion scope: 展开目标只描边无填充；无 InkWell/TextButton/IconButton/TextField，因此没有编辑、保存或单目标详情入口。

### Requirement: 首页固定通知入口与未读徽标

#### Scenario: 右上固定并打开通知列表

- Test/check:
  - [X] pandora_actions/test/field/home/home_review_entry_test.dart::首页读取本人未读数，铃铛打开通知列表而非任务总表
  - [X] pandora_actions/test/field/home/home_layout_smoke_test.dart::light主题滚动每日事项后铃铛固定不遮挡
  - [X] pandora_actions/test/field/home/home_layout_smoke_test.dart::dark主题滚动每日事项后铃铛固定不遮挡
- Assertion scope: 铃铛读取 `/api/notifications/unread-count`，点击进入通知列表而非任务总表；浅/深主题滚动每日事项后铃铛 rect 不变，不与公司卡或日历相交，触控至少 48×48。

#### Scenario: 未读数量边界

- Test/check:
  - [X] pandora_actions/test/field/notifications/notification_bell_test.dart::bell count 0 preserves clickability and accessible actual count
  - [X] pandora_actions/test/field/notifications/notification_bell_test.dart::bell count 1 preserves clickability and accessible actual count
  - [X] pandora_actions/test/field/notifications/notification_bell_test.dart::bell count 99 preserves clickability and accessible actual count
  - [X] pandora_actions/test/field/notifications/notification_bell_test.dart::bell count 100 preserves clickability and accessible actual count
  - [X] pandora_actions/test/field/notifications/notification_bell_test.dart::bell count 128 preserves clickability and accessible actual count
- Assertion scope: 0 不显示数字；1/99 显示原数；100/128 显示 99+；各计数语义仍报告真实未读数，铃铛可点击且触控 ≥48。

#### Scenario: 全部已读仍可查看历史

- Test/check:
  - [X] pandora_actions/test/field/notifications/notification_bell_test.dart::bell count 0 preserves clickability and accessible actual count
  - [X] pandora_actions/test/field/home/home_review_entry_test.dart::无未读时铃铛仍可进入通知历史或真实空态
- Assertion scope: 0 未读时铃铛仍启用，点击进入通知列表并显示「暂无通知」，不打开任务总表。

## frontend--field-home-expanded

### Requirement: 两个公司板块提供全屏展开页

#### Scenario: 只剩两个公司板块

- Test/check:
  - [X] pandora_actions/test/field/home/home_expansion_test.dart::展开页只保留对应公司板块，不出现个人任务日志或新建
  - [X] pandora_actions/test/field/home/home_expansion_test.dart::两区标题始终固定，不因数据量或状态改变
  - [X] pandora_actions/test/field/home/home_expansion_test.dart::公司目标摘要展开到板块页并返回
- Assertion scope: 展开任务页只显示对应公司板块，不出现公司目标/个人任务/日志/新建/TextField；首页两区标题固定；目标摘要可进入展开页并返回。

#### Scenario: 原查询上限不变

- Test/check:
  - [X] pandora_actions/test/field/home/home_expansion_test.dart::公司重要事项超过首屏容量时摘要显示溢出提示，展开可滚动
  - [X] pandora_actions/test/field/home/home_controller_test.dart::公司任务超过十条时只取前十条，不补位
  - [X] pandora_actions/test/api_field/home_api_test.dart::公司目标与公司重要事项使用真实路径和 Bearer 头读取
- Assertion scope: 12 条任务时展开列表 t10 在、t12 不在；controller 截取前十不补位；真实 API 仅请求原有两个固定端点，完整 query 为空，无分页或放大查询上限参数，不扫描任务全量。

#### Scenario: 两板块状态独立

- Test/check:
  - [X] pandora_actions/test/field/home/home_expansion_test.dart::展开页单区失败原位重试，另一区仍可读
  - [X] pandora_actions/test/field/home/home_page_test.dart::一格失败不阻塞另一格，重试只重读失败格
- Assertion scope: 目标展开失败时原位显示说明/重试，重试成功后目标出现；返回后任务仍可读；首页一层目标失败不阻塞任务，重试只读失败区。
- Coverage note: 展开页一次只承载一个公司板块，没有同一展开页两板块同时铺开的断言；覆盖的是展开页单区失败与首页另一区可读。

### Requirement: 两个公司板块展开列表留白与信息分层

#### Scenario: 任务展开后更宽松

- Test/check:
  - [X] pandora_actions/test/field/home/home_expansion_test.dart::公司任务展开列表留白与任务信息分层
- Assertion scope: ListView padding 16，HomeTaskTile contentPadding 16，相邻卡片间距约 12，首卡左边距 ≥16。

#### Scenario: 目标只描边且完整换行

- Test/check:
  - [X] pandora_actions/test/field/home/home_expansion_test.dart::公司目标展开只描边完整换行且无编辑入口
- Assertion scope: 长目标完整换行；BoxDecoration 无填充色、有边框；无 InkWell/TextButton/IconButton/TextField。

#### Scenario: 展开任务信息分层

- Test/check:
  - [X] pandora_actions/test/field/home/home_expansion_test.dart::公司任务展开列表留白与任务信息分层
- Assertion scope: 首行状态图标在名称左侧、chevron 在名称右侧、同一行；真实状态和截止日期在名称下方；不伪造 person 图标；语义包含任务名与状态。

### Requirement: 展开页允许滚动并遵循三级返回

#### Scenario: 逐级返回

- Test/check:
  - [X] pandora_actions/test/field/home/home_expanded_navigation_test.dart::HomeSectionId.companyTasks 展开列表打开任务详情时，详情是最上层路由且返回保留列表
  - [X] pandora_actions/test/field/home/home_expansion_test.dart::公司目标摘要展开到板块页并返回
  - [X] pandora_actions/test/field/home/home_layout_smoke_test.dart::顶部公司摘要先进入展开列表而不是直接详情
- Assertion scope: 目标摘要展开/返回；任务摘要先到列表；列表滚动到 t8 后进详情，返回保留 offset 和列表，再返回首页 cell 可点。

#### Scenario: 详情始终顶层可见

- Test/check:
  - [X] pandora_actions/test/field/home/home_expanded_navigation_test.dart::HomeSectionId.companyTasks 展开列表打开任务详情时，详情是最上层路由且返回保留列表
  - [X] pandora_actions/test/field/home/home_expanded_navigation_test.dart::公司任务长标题进入详情后保留完整原文
- Assertion scope: 详情 `isCurrent` 且 `FieldTaskDetailPage` 可见，依赖重放；长任务详情显示完整原文与真实状态「进行中」。

#### Scenario: 依赖跨根路由仍可用

- Test/check:
  - [X] pandora_actions/test/field/home/home_expanded_navigation_test.dart::HomeSectionId.companyTasks 展开列表打开任务详情时，详情是最上层路由且返回保留列表
- Assertion scope: nested router 下首页位于分支 Navigator，展开页和详情位于根 Navigator；两页均取得 push 前注入的 `taskDetailRepository`，详情使用真实 Fake 数据而非 Unavailable。

#### Scenario: 权限变化或刷新失败后的返回

- Test/check:
  - [X] pandora_actions/test/field/home/home_expanded_navigation_test.dart::homeExpanded_detailReturn_removedTaskNotShown
  - [X] pandora_actions/test/field/home/home_expanded_navigation_test.dart::homeExpanded_detailReturn_deniedClearsOldItems
  - [X] pandora_actions/test/field/home/home_expanded_navigation_test.dart::homeExpanded_sessionInvalidated_detailHidden
- Assertion scope: 详情期间删除任务，返回后重新读取并移除 t8，滚动位置被夹取；403 后返回清空旧 items、显示无权限且不显示旧内容提示；会话失效时旧详情隐藏，不继续露出旧账号正文。
