# Test Plan

本文件只做场景到测试/检查的映射，不是执行结果台账。`[X]` 表示已从现有测试代码核对定位与断言，不代表测试已运行或通过；`[ ]` 表示测试尚未创建、或断言尚未确认，不能当作通过。复选框不表示执行、通过、覆盖率或最近运行时间；计划中的测试即使命名为正式路径，也仍是待创建项。

## frontend--field-home

### Requirement: 首页公司摘要与每日事项分区

#### Scenario: 顶部与下方比例

- Test/check:
  - [X] pandora_actions/test/field/home/home_reference_geometry_test.dart::390x844 首页问候-摘要-每日事项三段几何
- Assertion scope: 在无顶部安全区（MediaQuery padding 0）、1.0 字号下，计划断言问候区 84 高、摘要卡 Rect(16,84,358,126) 与圆角 23、卡间距 16、每日事项卡 Rect(16,226,358,602) 与圆角 25、底边 828/视口 844；同时断言无完整 `PageHeader`。真实设备的安全区位移另行验证，不计入参考坐标。
- Coverage note: 现有 `home_layout_smoke_test.dart::顶部摘要 126 高且每日事项占其余高度` 已迁移为三段绝对值断言；旧 1:6 比例不再作为证明。

#### Scenario: 其他尺寸保持三段结构

- Test/check:
  - [X] pandora_actions/test/field/home/home_narrow_layout_test.dart::360x800 / 1.3：两区与每日事项完整呈现且无溢出
  - [X] pandora_actions/test/field/home/home_reference_geometry_test.dart::360x800 与 320x640 大字三段顺序和剩余高度
- Assertion scope: 现有窄屏用例断言 360×800、1.3 字号下两区标题与每日事项存在且无 Flutter overflow；计划用例补充两种窄屏下问候/摘要/每日事项的纵向顺序，摘要 1.0→126、1.3→126×layoutScale（约 163.8），每日事项占剩余高度且不重叠。
- Coverage note: 现有窄屏用例是在旧 1:5 布局下写的，迁移后保留其“无溢出/标题可见”断言；新三段比例由计划用例承担，不能把现有用例当成新结构已覆盖。

#### Scenario: 旧板块不再出现

- Test/check:
  - [X] pandora_actions/test/field/home/home_page_test.dart::两区使用固定标题与左右位置，不出现旧四宫格标题
  - [X] pandora_actions/test/field/home/home_svg2_test.dart::新首页不再渲染旧四区，保留两区摘要和每日事项
- Assertion scope: 首页只有公司目标与公司重要事项两区；不出现「个人十大任务」「今天的日志」「公司十大任务」或旧四宫格；每日事项仍在。

### Requirement: 顶部摘要密度与每日事项文本

#### Scenario: 参考摘要内几何与双行标题

- Test/check:
  - [X] pandora_actions/test/field/home/home_reference_geometry_test.dart::390x844 摘要卡内部几何与右标题双行
  - [X] pandora_actions/test/field/notifications/notification_bell_test.dart::bell count 0 preserves clickability and accessible actual count
  - [X] pandora_actions/test/field/notifications/notification_bell_test.dart::bell count 1 preserves clickability and accessible actual count
  - [X] pandora_actions/test/field/notifications/notification_bell_test.dart::bell count 99 preserves clickability and accessible actual count
  - [X] pandora_actions/test/field/notifications/notification_bell_test.dart::bell count 100 preserves clickability and accessible actual count
  - [X] pandora_actions/test/field/notifications/notification_bell_test.dart::bell count 128 preserves clickability and accessible actual count
  - [X] pandora_actions/test/field/home/home_notification_badge_test.dart::首页light未读数128在铃铛内完整显示
  - [X] pandora_actions/test/field/home/home_notification_badge_test.dart::首页dark未读数128在铃铛内完整显示
- Assertion scope: 计划断言左标题 x32/基线 112、右标题 x205/基线 112/136、分栏线 x190/y100..194、目标框 Rect(32,148,142,33)/圆角 10、任务框 Rect(205,148,112,33)/圆角 10、目标/任务正文 left 42/228 且基线 170、铃铛中心 (348,115)；铃铛实际 `SizedBox`/语义 bounds 48×48 且右缘不越 card 374，99+/128 徽标不被裁切，不是外包 48 或 Transform；右标题仍为单个 Text 数据「公司十大重要事项」，视觉上分为「公司十大」「重要事项」两行且两框文字不重叠。
- Coverage note: 现有 `home_page_test` 只断言铃铛 ≥48/不遮挡；5 个 bell count 用例名由 count 参数化生成，本行写运行时名称，覆盖 0/1/99/100/128 和可点击；首页 48 精确 bounds、徽标裁切由 `home_notification_badge_test` 的浅/深 128 用例补足。

#### Scenario: 长内容不撑高顶部

- Test/check:
  - [X] pandora_actions/test/field/home/home_density_test.dart::长内容/加载/空/失败都不改变顶部摘要高度
  - [X] pandora_actions/test/field/home/home_density_test.dart::长公司任务标题最多两行并明确省略
  - [X] pandora_actions/test/field/home/home_reference_geometry_test.dart::长内容与加载态仍保持126高
- Assertion scope: 现有用例断言基准/长文本/空/失败/加载的摘要高度一致，长任务标题 maxLines 在 1..2 且 `TextOverflow.ellipsis`；计划用例补充新基线 126 高及长内容下标题/预览/铃铛位置不变。
- Coverage note: 现有高度不变用例基于旧 1:6 高度，迁移时只替换目标高度；它证明“不撑高”，不证明新 126 的绝对值。

#### Scenario: 溢出提示可展开

- Test/check:
  - [X] pandora_actions/test/field/home/home_density_test.dart::公司目标摘要显示准确+n并可进入对应展开页
  - [X] pandora_actions/test/field/home/home_expansion_test.dart::公司重要事项超过首屏容量时摘要显示溢出提示，展开可滚动
  - [X] pandora_actions/test/api_field/home_api_test.dart::公司目标与公司重要事项使用真实路径和 Bearer 头读取
- Assertion scope: `+n` 等于总数减实际可见目标数，显示 `home-overflow-label` 并点击进入展开页；12 条任务时展开列表只显示原查询上限内的 t10、不显示 t12；真实 API 只请求 `/api/goals/home` 与 `/api/tasks/assigned/upcoming-home`，带 Bearer，不带分页/owner。
- Coverage note: 参考图只显示一条预览，实施后摘要可见数会收敛为 1；现有用例按“实际可见数”计算，仍应成立。若迁移时改为固定 1 条，需要保留 `+n = total - 1` 的断言，不能改成硬编码。

### Requirement: 首页无完整页眉且不提供共享任务新建

#### Scenario: 问候头部不是完整页眉

- Test/check:
  - [X] pandora_actions/test/field/home/home_page_test.dart::首页无页眉，通知从安全区下开始且不遮挡两区
  - [X] pandora_actions/test/field/home/home_greeting_test.dart::安全区下问候与下拉刷新
- Assertion scope: 现有用例断言无 `PageHeader`、铃铛不遮挡两区、命中 ≥48；新增用例在顶部安全区 24 下断言问候 84 高、摘要紧随、从问候区域下拉仍触发同一刷新协调。
- Coverage note: 新增用例覆盖安全区位移、84 高问候和问候区域下拉；无完整 PageHeader 由几何用例同时证明。

#### Scenario: 共享任务加号不出现

- Test/check:
  - [X] pandora_actions/test/field/home/home_page_test.dart::首页不再提供新建任务入口
  - [X] pandora_actions/test/field/home/home_top_action_test.dart::顶部留白点击不触发新建任务
- Assertion scope: 首页无「新建任务」tooltip、无 add 图标；注入 `openTaskCreate` 后点击顶部区域不触发创建。
- Coverage note: `home_top_action_test` 点击的 (8,40) 实际在左页边距，不在头像（头像绝对 x16..62）；迁移时改到问候区域并保留“不触发新建”断言，不要声称点击点在头像上。

#### Scenario: 每日事项入口可实际使用

- Test/check:
  - [X] pandora_actions/test/field/home/home_layout_smoke_test.dart::首页点击每日事项加号打开新建
  - [X] pandora_actions/test/field/daily_plans/daily_plans_editor_test.dart::新建每日事项表单只有内容与日期并POST目标日零点
- Assertion scope: 点击每日事项 `+` 打开 `DailyPlansKeys.editor`，不出现 `HomeExpandedPage`；表单只有内容/日期，保存走每日事项 POST 并成功后关闭。
- Coverage note: 没有 spy 断言共享任务创建回调为零；本场景只证明入口进入每日事项表单并走每日事项仓储。

### Requirement: 首页问候使用真实会话与业务时段

#### Scenario: 真实姓名与头像或首字降级

- Test/check:
  - [X] pandora_actions/test/field/home/home_greeting_test.dart::问候使用会话真实姓名和头像首字且不显示用户 ID
  - [X] pandora_actions/test/shared/user_avatar_test.dart::有认证头图字节时显示真实图片，未设置时回退姓名首字
  - [X] pandora_actions/test/shared/user_avatar_test.dart::读取失败回退文字，不显示破图
  - [X] pandora_actions/test/shared/user_avatar_test.dart::fallbackBackgroundColor默认保持butter且首页可覆写
- Assertion scope: 现有/新增用例以带 `displayName` 的会话构建首页，断言问候为「顾言，早上好」、头像圆心 (39,39)/直径 46、姓名 left77/基线46/23/600、头像用该用户 id 读取、无图时为「顾」、页面不出现用户 id/假头像；`UserAvatar` 可选 `fallbackBackgroundColor` 默认仍为 butter，首页传 #FFDDA2；首页显式传 `dependencies.avatarRepository`，测试注入 fake repo 验证实际读取；现有头像用例证明真实图片、首字回退和读取失败回退。
- Coverage note: 头像用例单独测 `UserAvatar`，首页整合、显式头像端口与新增可选参数由问候用例承担；同一问候用例同时核对姓名与端口读取。

#### Scenario: 切换用户不显示上一用户头像

- Test/check:
  - [X] pandora_actions/test/field/home/home_greeting_test.dart::A到B头像pending不显示A图片或姓名
  - [X] pandora_actions/test/shared/user_avatar_test.dart::userId变化且新futurepending时不保留旧snapshot
- Assertion scope: 新增用例在同一首页先显示 A 的图片，再切换 session 到 B 并让 B 头像 future 保持 pending；断言当前帧不出现 A 的图片或姓名、B 使用回退/占位；B future 完成后只显示 B；A 的迟到结果不影响 B。共享头像用例另证 userId 变化时 FutureBuilder 不保留旧 snapshot。
- Coverage note: 旧 `user_avatar_test` 通过新 `pumpWidget`/`pumpAndSettle` 切换用户，跳过 pending 中间帧；新增用例补这个中间帧。

#### Scenario: 业务时段边界

- Test/check:
  - [X] pandora_actions/test/field/home/home_greeting_test.dart::时段在 04-59-05-00-11-00-13-00-18-00 边界切换
- Assertion scope: 使用 +08 业务时区依次断言 04:59 晚上好、05:00/10:59 早上好、11:00/12:59 中午好、13:00/17:59 下午好、18:00/23:59 晚上好；不使用设备本地时间。
- Coverage note: 用例已覆盖全部边界；现有 `DailyPlansSection` 的跨日 timer 测试只覆盖业务日期，不替代问候时段。

#### Scenario: 生命周期与时段边界刷新

- Test/check:
  - [X] pandora_actions/test/field/home/home_greeting_test.dart::跨时段边界与前台恢复更新且销毁取消定时器
- Assertion scope: 在 10:59 推进到 11:00 断言「中午好」；模拟 `AppLifecycleState.resumed` 到 13:05 断言「下午好」；dispose 后推进定时器不再回调/setState。
- Coverage note: 用例已覆盖边界、前台恢复与销毁；现有 `daily_plans_calendar_test.dart::恢复前台同步业务当天标识` 只覆盖每日事项 today，不替代问候。

#### Scenario: 无会话不伪造姓名或头像

- Test/check:
  - [X] pandora_actions/test/field/home/home_greeting_test.dart::无会话只显示你好且不渲染假头像
- Assertion scope: 在 `FieldPageDependencies.none` 或空用户下断言只显示「你好」，没有 `UserAvatar`、没有空 id 的「?」、没有硬编码示例姓名。
- Coverage note: 用例已覆盖无会话；生产路径有会话，但异常/独立 widget 测试显式不伪造。

### Requirement: 首页参考图几何、颜色与真实渲染

#### Scenario: 参考颜色与内嵌字体

- Test/check:
  - [X] pandora_actions/test/field/home/home_palette_readability_test.dart::首页标签原色保留且极端标签颜色上的标题和状态可读 Brightness.light
  - [X] pandora_actions/test/field/home/home_palette_readability_test.dart::首页标签原色保留且极端标签颜色上的标题和状态可读 Brightness.dark
  - [X] pandora_actions/test/field/home/home_reference_geometry_test.dart::390x844 参考颜色令牌与 NotoSansSC
  - [X] pandora_actions/test/field/home/home_reference_geometry_test.dart::390x844 关键文本字号字重与基线
  - [X] pandora_actions/test/field/home/home_reference_geometry_test.dart::真实标签优先且无标签首页#E6EAE6全局#E5E8E5
  - [X] pandora_actions/test/field/home/home_reference_geometry_test.dart::目标预览仅描边无填充
  - [X] pandora_actions/test/field/home/home_reference_geometry_test.dart::首页#737C7B/#89908F有界对比例外与完整语义
  - [X] pandora_actions/test/field/home/home_reference_geometry_test.dart::首页局部半径字级与52%渐变
- Assertion scope: 计划断言背景 objectBoundingBox 方向 x1=0/y1=0→x2=.35/y2=1、stop #E4F5FF/#F3FAFF(52%)/#FFFFFF；卡片 #FFFFFF/0.91、描边 #ADB5B5/1；主文字 #303A3A、次要 #737C7B、相邻日期 #89908F、分隔线 #CCD2D2、事项条 #EDF0ED/#DBE0DB 0.6、选中圆/头像降级 #FFDDA2、任务预览图标 #53605B；任务预览有标签时用首标签原色、无标签才 #E6EAE6（全局 #E5E8E5）；目标仅描边无 fill。关键文本字号/字重/基线全部显式断言：问候 23/600@46、摘要标题 17/600@112/136、目标/任务 14/400@170、每日标题 22/700@264、副文案 12/400@288、月份 23/600@332、星期 13/600@364、日期 16/400-600@404/536/668/800、事项 11.5/400、`+n` 12/600。`#737C7B`/`#89908F` 保留参考值并作为首页有界对比例外，文字完整、语义不只靠颜色，其他页面仍 4.5:1。
- Coverage note: 新测试已核对定位；参考 SVG/PNG 仅计划资产，不是运行时页面资源；对比例外按用户明确色值验收，不声称达到 4.5:1。日期基线与事项条几何另由 `daily_plans_visual_geometry_test.dart` 覆盖。

#### Scenario: 实际 Flutter 渲染对照

- Test/check:
  - [X] pandora_actions/test/field/home/home_reference_render_test.dart::390x844 实际渲染采样并输出对照截图
- Assertion scope: 计划用 `RepaintBoundary.toImage` 在 390×844、`MediaQuery` padding 0 渲染真实 Flutter 首页，采样参考 8 点：`(0,0)=(228,245,255)`、`(389,0)=(237,248,255)`、`(0,200)=(234,247,255)`、`(389,200)=(244,251,255)`、`(0,420)=(240,249,255)`、`(389,420)=(249,253,255)`、`(0,843)=(252,254,255)`、`(389,843)=(255,255,255)`，单通道容差 ±1；同时断言卡片/分隔线/日期/事项条 Rect 与参考一致。截图写到 `.cache/home-style-review/actual-home-greeting-light.png`，不提交二进制。文字区域不做逐像素比较，仅允许 NotoSansSC 字形轮廓/抗锯齿，不允许字号/字重/行高/基线/行数或盒子偏移。
- Coverage note: 测试已真实生成 390×844 截图并核对 8 点；运行结果只留在测试日志，不写入本映射。

#### Scenario: 窄屏大字与深色可用

- Test/check:
  - [X] pandora_actions/test/field/home/home_palette_readability_test.dart::深色首页相邻月日期在卡面上保持可读
  - [X] pandora_actions/test/field/home/home_density_test.dart::深色 1.3 字号仍保留两区标题和日历
  - [X] pandora_actions/test/field/home/home_narrow_layout_test.dart::360x800 / 1.3：两区与每日事项完整呈现且无溢出
  - [X] pandora_actions/test/field/home/home_reference_geometry_test.dart::360x800 1.3 深色三段无溢出且日历可滚动
- Assertion scope: 现有用例断言深色/1.3/360×800 下两区标题与每日事项存在且无 overflow；新增用例补充问候与两卡顺序、每日事项视口可滚动、深色不使用浅色卡片/文字；深色相邻月日期 #919C9B 对三种渐变底上的合成卡面对比度均不低于 4.5:1。
- Coverage note: 现有用例与新增用例都在改造后的 84+126+剩余高度结构上定位；运行结果只留在日志。

### Requirement: 视觉改造不改变首页既有业务链路

#### Scenario: 公司摘要三级阅读保留

- Test/check:
  - [X] pandora_actions/test/field/home/home_expansion_test.dart::公司目标摘要展开到板块页并返回
  - [X] pandora_actions/test/field/home/home_expansion_test.dart::首页compact任务预览条点击先进入展开页而非详情
  - [X] pandora_actions/test/field/home/home_layout_smoke_test.dart::顶部公司摘要先进入展开列表而不是直接详情
  - [X] pandora_actions/test/field/home/home_expanded_navigation_test.dart::HomeSectionId.companyTasks 展开列表打开任务详情时，详情是最上层路由且返回保留列表
  - [X] pandora_actions/test/field/home/home_expanded_navigation_test.dart::公司任务长标题进入详情后保留完整原文
  - [X] pandora_actions/test/field/home/home_layout_smoke_test.dart::首页点击每日事项打开编辑而不是公司任务详情
- Assertion scope: 目标摘要进入展开页并返回；compact 任务预览点击先进入展开页而非详情；公司任务展开列表进入详情时详情是顶层路由，返回仍保留列表位置；长任务详情显示完整原文；点击每日事项打开自己的编辑表单，不进入公司任务展开/详情。
- Coverage note: `home_expanded_navigation_test` 的用例名由 `$section` 参数化生成，本行写的是 companyTasks 运行时的具体名称；源码中仍是同一参数化测试，不是新增独立测试。

#### Scenario: 通知独立保留

- Test/check:
  - [X] pandora_actions/test/field/home/home_review_entry_test.dart::首页读取本人未读数，铃铛打开通知列表而非任务总表
  - [X] pandora_actions/test/field/home/home_page_test.dart::通知铃铛展示未读数
- Assertion scope: 铃铛读取本人未读数并显示徽标；点击进入通知列表而不是任务总表；计数来自通知统计而非任务总数。

#### Scenario: 真实 API 与独立状态保留

- Test/check:
  - [X] pandora_actions/test/api_field/home_api_test.dart::公司目标与公司重要事项使用真实路径和 Bearer 头读取
  - [X] pandora_actions/test/field/home/home_page_test.dart::一格失败不阻塞另一格，重试只重读失败格
  - [X] pandora_actions/test/field/home/home_page_test.dart::空摘要使用各自的空态说明
  - [X] pandora_actions/test/field/home/home_controller_test.dart::权限不足按权限状态呈现，与一般读取失败分开
  - [X] pandora_actions/test/api_field/daily_plans_api_test.dart::每日事项请求只带Bearer和时间范围且不带owner-page-size
  - [X] pandora_actions/test/field/daily_plans/daily_plans_calendar_test.dart::无权限状态文案使用每日事项且不出现任务
- Assertion scope: 公司目标与公司重要事项使用真实路径和 Bearer，不扫描全量；一区失败时另一区仍显示且重试只读失败区；空结果使用各自空态，不用失败或其他数据顶替；权限失败保留 `HomeSectionStatus.denied` 与 denied 文案，不伪装空态/普通失败；每日事项请求只带 Bearer 和时间范围，不带 owner/page/size，其 denied 文案仍使用「每日事项」。
- Coverage note: 每日事项的 loading/empty/failed UI 状态仍由既有日历测试覆盖；本行补 denied，避免视觉改造丢失权限语义。首页公司区没有单独的 denied widget 测试，controller denied 与页面失败/空态分开覆盖。

## frontend--field-daily-plans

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
  - [X] pandora_actions/test/field/daily_plans/daily_plans_editor_test.dart::新建每日事项表单只有内容与日期并POST目标日零点
  - [X] pandora_actions/test/field/daily_plans/daily_plans_editor_test.dart::表单编辑提交目标日零点且不保留旧14:30:45.123
  - [X] pandora_actions/test/field/daily_plans/daily_plans_editor_test.dart::删除成功后移除条目且失败时保留并显示错误
  - [X] pandora_actions/test/field/daily_plans/daily_plans_controller_test.dart::A读取在途时切换账号只显示B的数据
  - [X] pandora_actions/test/field/daily_plans/daily_plans_controller_test.dart::网络中断或坏解析不发布部分快照并保留最近完整快照
  - [X] pandora_actions/test/field/daily_plans/daily_plans_controller_test.dart::同账号刷新不取消在途PATCH且旧GET不覆盖已提交日期
- Assertion scope: 跨月真实手势不吸附；跨业务日/前台恢复同步 today；拖动只改年月日并保留 14:30:45.123，浮窗拖出源 Draggable 保持挂载、边缘滚动持续，取消/失败回滚；表单新建/删除走真实每日事项仓储；A 在途切换 B 不继承 A，坏解析保留旧快照，同账号刷新不覆盖在途 PATCH。
- Coverage note: 这些 locator 覆盖视觉改造必须保留的主路径，但不覆盖每一个失败分支；未列出的账号隔离/可见性/写入失败分支继续由现有每日事项测试套件运行，不在本行重复堆叠。

## frontend--design-language

### Requirement: 首页紧凑顶部局部例外

#### Scenario: 首页无完整页眉

- Test/check:
  - [X] pandora_actions/test/field/home/home_page_test.dart::首页无页眉，通知从安全区下开始且不遮挡两区
  - [X] pandora_actions/test/field/home/home_reference_geometry_test.dart::390x844 首页问候-摘要-每日事项三段几何
- Assertion scope: 现有用例断言首页无完整 `PageHeader`；新增用例断言安全区后出现 84 高问候头部、没有旧 24px 空白操作区、没有共享任务新建按钮。
- Coverage note: 几何用例覆盖 84 高问候与无 PageHeader；安全区位移由 `header_visual_audit_test` 覆盖。

#### Scenario: 首页刷新与安全区仍生效

- Test/check:
  - [X] pandora_actions/test/field/home/home_review_entry_test.dart::下拉刷新重新读取通知未读数
  - [X] pandora_actions/test/field/home/home_greeting_test.dart::安全区下问候与下拉刷新
- Assertion scope: 现有用例断言首页下拉刷新会重新读取通知未读数；新增用例断言问候/摘要整体从安全区 24 下开始，且在问候区域起手下拉仍触发共用刷新，不吞掉问候点击。
- Coverage note: 现有刷新用例观察通知计数副作用；新增用例补安全区位置和问候区域手势。

### Requirement: 我的概览紧凑顶部局部例外

#### Scenario: 我的概览不占用完整空页眉

- Test/check:
  - [X] pandora_actions/test/field/profile/field_profile_page_test.dart::概览不保留完整空页眉：24px 紧凑留白，无栏目名/返回/刷新
  - [X] pandora_actions/test/field/profile/field_profile_page_test.dart::概览 SafeArea 保留：紧凑留白从安全区下方开始，子页返回栏恢复
- Assertion scope: 「我的」概览保留约 24px 紧凑留白，不显示完整空页眉/栏目名/返回/刷新；留白从安全区下方开始；资料/改密子页恢复标准页眉与返回。
- Coverage note: 该场景是首页问候改造**不改变**的另一局部例外；映射用于证明「我的」仍保留 24px，而不是把首页的 84 高问候头部扩散到其他页面。

## standard--frontend-visual-style

### Requirement: 员工端页眉与纸面自然衔接并以操作图标为主

#### Scenario: 浅深主题下页眉自然融入页面

- Test/check:
  - [X] pandora_actions/test/core/ui/design_language_coverage_test.dart::Scenario 页面无额外页级动作 → 空页眉保留标准高度、无栏目名、无刷新
  - [X] pandora_actions/test/field/home/home_reference_geometry_test.dart::390x844 首页问候-摘要-每日事项三段几何
  - [X] pandora_actions/test/field/home/home_reference_geometry_test.dart::首页局部半径字级与52%渐变
- Assertion scope: 现有共享页眉用例断言标准高度、无栏目名、无刷新动作；首页用例断言问候头部使用首页背景、没有完整 `PageHeader`，且深色实际截图不出现浅色卡片块。
- Coverage note: 现有用例是共享页眉契约；首页渐变/无 PageHeader 由新增几何与色板用例覆盖，深色/窄屏实际截图另存供人工对照。

#### Scenario: 顶层入口不重复显示栏目标题

- Test/check:
  - [X] pandora_actions/test/field/home/home_page_test.dart::首页无页眉，通知从安全区下开始且不遮挡两区
  - [X] pandora_actions/test/core/ui/design_language_coverage_test.dart::Scenario 页面无额外页级动作 → 空页眉保留标准高度、无栏目名、无刷新
- Assertion scope: 首页不出现完整页眉或「主页」栏目名；共享页眉不重复栏目名、保留标准高度。
- Coverage note: 两个 locator 分别覆盖首页与共享页眉，没有一条测试遍历所有顶层页面；不声称全站已逐页验证。

#### Scenario: 首页顶部圆形新建入口

- Test/check:
  - [X] pandora_actions/test/field/home/home_page_test.dart::首页不再提供新建任务入口
  - [X] pandora_actions/test/field/home/home_top_action_test.dart::顶部留白点击不触发新建任务
- Assertion scope: 即使外壳注入 `openTaskCreate`，首页也不显示旧圆形新建按钮或「新建任务」tooltip；点击原顶部区域不触发共享任务创建。
- Coverage note: `home_top_action_test` 的点击坐标改造后会落在问候区域，仍应保持“不触发新建”；它不证明 84 高问候几何，几何由下一场景承担。

#### Scenario: 首页问候头部

- Test/check:
  - [X] pandora_actions/test/core/ui/header_visual_audit_test.dart::390x844 / 1.3 / light / 首页（无完整页眉，外壳带新建回调也不出加号）
  - [X] pandora_actions/test/field/home/home_reference_geometry_test.dart::390x844 首页问候-摘要-每日事项三段几何
- Assertion scope: 新增断言首页渲染 84 高真实问候头部、无完整 `PageHeader`、无共享任务新建、问候不覆盖公司摘要/每日事项；390×844 下问候/摘要/每日事项的 Rect 与参考一致；header audit 另在安全区 24 后断言问候 84×layoutScale 与摘要紧随其后。
- Coverage note: `header_visual_audit_test` 已从未 24px 顶部迁移为问候头部 + 安全区断言；运行结果只留在日志。

#### Scenario: 我的概览收紧而子页保留返回

- Test/check:
  - [X] pandora_actions/test/field/profile/field_profile_page_test.dart::概览不保留完整空页眉：24px 紧凑留白，无栏目名/返回/刷新
  - [X] pandora_actions/test/field/profile/field_profile_page_test.dart::概览 SafeArea 保留：紧凑留白从安全区下方开始，子页返回栏恢复
- Assertion scope: 「我的」概览保留 24px 紧凑留白、无完整空页眉/栏目名/返回/刷新；安全区后开始；资料/改密子页恢复标准页眉与返回。
- Coverage note: 该场景是本次修改的 standard 要求中未改动的另一局部例外；保留映射用于证明修改首页段没有连带改掉「我的」。

### Requirement: 首页参考图局部视觉例外

#### Scenario: 首页局部半径字级与渐变

- Test/check:
  - [X] pandora_actions/test/field/home/home_reference_geometry_test.dart::首页局部半径字级与52%渐变
  - [X] pandora_actions/test/field/home/home_reference_render_test.dart::390x844 实际渲染采样并输出对照截图
  - [X] pandora_actions/test/core/ui/gesture_and_frame_test.dart::未传backgroundGradient保持原pageGradient与paper
  - [X] pandora_actions/test/field/home/home_reference_geometry_test.dart::非首页不读取HomePalette且全局档位不变
- Assertion scope: 新增断言首页 23/25 圆角、17/22/23/13/12/11.5 字级、52% 中停渐变；渐变按 objectBoundingBox 物理向量并采样 8 点；`FieldPageFrame` 不传 `backgroundGradient` 时仍用原 `colors.pageGradient`/`colors.paper`；非首页不读取 HomePalette，全局 20 圆角/全局字级/背景不变。
- Coverage note: 这些是用户授权的首页局部例外；新增用例只证明首页取值与 frame 默认回归，不声称全局标准被替换。

#### Scenario: 真实标签优先与无标签首页例外

- Test/check:
  - [X] pandora_actions/test/field/home/home_palette_readability_test.dart::首页标签原色保留且极端标签颜色上的标题和状态可读 Brightness.light
  - [X] pandora_actions/test/field/home/home_palette_readability_test.dart::首页标签原色保留且极端标签颜色上的标题和状态可读 Brightness.dark
  - [X] pandora_actions/test/field/home/home_svg2_test.dart::App 配色保留首标签原色，无标签灰色，管理端不变
  - [X] pandora_actions/test/field/home/home_reference_geometry_test.dart::真实标签优先且无标签首页#E6EAE6全局#E5E8E5
  - [X] pandora_actions/test/field/home/home_reference_geometry_test.dart::目标预览仅描边无填充
- Assertion scope: 现有 `tagTint` 用例断言首标签原色、无标签 #E5E8E5、管理端不变；新增用例断言首页任务有标签时预览用首标签原色而非 #E6EAE6，无标签时仅首页 #E6EAE6，全局 `tagTint(null)` 仍 #E5E8E5；目标预览只有 border、无 fill。极端黑白红绿蓝标签填色不变，仅当前景对比度不足时选择可读的标题与状态图标前景，保证至少 4.5:1；原前景可读时保持原色。
- Coverage note: 现有用例只测色板函数，不测首页预览；首页优先/局部 fallback 与目标仅描边由新增用例承担。

#### Scenario: 有界对比例外与完整语义

- Test/check:
  - [X] pandora_actions/test/field/home/home_reference_geometry_test.dart::首页#737C7B/#89908F有界对比例外与完整语义
- Assertion scope: 新增断言首页 #737C7B/#89908F 保持参考色不加深，合成底实际对比度实测约 4.28/3.25（与批准约 4.25/3.23 的 ±0.1 一致），记录为首页有界例外；文字内容完整、语义不只依赖颜色；其他页面/深色/其他文字仍满足全局 4.5:1，不泛化豁免。
- Coverage note: 该例外是用户明确色值授权的有界偏差；不声称达到 4.5:1，也不允许其他页面复用。
