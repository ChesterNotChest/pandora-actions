# Design

## Context

当前首页由 `FieldHomePage` 使用 `FieldPageFrame(showAppBar: false)` 承载：`LayoutBuilder` 把内容按约 1:5 分成公司摘要与每日事项两段，`HomeSummaryStrip` 为左右两格加独立通知列，`DailyPlansSection` 自行绘制标题、月份和新增入口，并复用 `CalendarContinuousMonthView` 的连续周序列。现有实现已经具备真实 API、两区独立状态、展开列表/详情、通知、无限月历、两条可见与 `+n`、创建/编辑/删除、长按拖放、失败回滚、账号隔离和跨日同步。

视觉上与已确认的 390×844 参考图存在结构性差距：首页没有问候头部；摘要卡和每日事项卡没有独立卡面；摘要内标题/预览/铃铛位置不固定；每日事项周行高、日期基线、选中日期圆、两条事项和 `+n` 的比例与参考图不同。当前 `CalendarMetrics.monthWeekHeight` 在 390×844 的每日事项区域约 96，日期圆为 28，参考图要求周行 132、选中圆直径 32、日期字号 16，并且不再按“五周铺满”压缩周行。

参考资产已固定在本 change：

- `assets/home-greeting-light.svg`：权威几何/颜色/字级来源；其中人物、姓名「顾言」、日期和示例事项只作示意，不是业务数据。
- `assets/home-greeting-light.png`：390×844 视觉基线，用于人工对照。
- `assets/home-greeting-hidden-items.svg`：`+n` 浮窗的样式参考；浮窗行为仍以主规格为准。

现有首页业务与每日事项行为以归档变更 `openspec/changes/archive/2026-11-04-add-home-personal-plans-calendar/` 为基线；本 change 只做视觉/问候，不重开其数据、权限、缓存和写入决策。

约束：

- 真实姓名和头像来自现有 `FieldPageDependencies.user`（`SessionUser`）与 `AvatarRepositoryScope` / `UserAvatar`；不新增头像端点，不显示用户 ID，不硬编码示例人物。
- 文字实际使用产物内嵌 `NotoSansSC`，参考 SVG 的 `Microsoft YaHei` 只影响字形栅格，不作为运行时字体。
- 任务/人员月历是共享日历的默认调用方，未显式启用每日事项几何时不得改变周高、日期圆、任务条、状态层、滚动和点击。
- 业务行为、API 合同、权限、数据模型和账号隔离不在本次范围内改变。

## Goals / Non-Goals

**Goals:**

- 在 390×844、1.0 字号、浅色主题下，以真实 Flutter 控件和真实数据复现参考图的问候、摘要卡、每日事项卡、周行和条目几何/颜色，允许字体栅格差异，不允许盒子几何偏差。
- 问候使用真实会话姓名/头像，按业务时区显示四个时段，并在时段边界、前台恢复和会话变化时更新。
- 保留现有全部业务交互和共享日历默认行为；视觉改造不通过静态 SVG、截图或假数据实现。
- 窄屏、大字和深色主题下仍可读、可滚动、可操作；不把 390 基线硬编码成不可适配的唯一尺寸。
- 为实际 Flutter 渲染对照建立可执行测试和可复核截图，而不是只对照 SVG 文案。

**Non-Goals:**

- 不新增/修改后端 API、OpenAPI、数据库、权限、头像上传或账号模型。
- 不新建第二套无限滚动、月历或拖放实现。
- 不改变每日事项的领域语义、表单字段、提交时刻规则、错误分类和缓存/世代协调。
- 不重做任务月历、人员月历、展开页内容、通知列表、任务详情或每日事项编辑器。
- 不把参考图的人物、示例姓名、示例日期/事项、浮窗内容或系统 YaHei 字体当成产品数据/运行时字体。
- 不追求与参考 PNG 的逐像素文字一致；只对盒子、分隔线、日期、条目的几何和色值负责。

## Decisions

### D1 390×844 设计坐标与自适应边界

首页在 `FieldPageFrame` 的安全区之后建立自己的逻辑坐标，页面左右边距 16、底部 16、顶部 0：

- 问候区：y0..84。
- 公司摘要卡：x16、y84、358×126、圆角 23。
- 卡间距：16。
- 每日事项卡：x16、y226、358×602、圆角 25，底边 828。
- 每日事项卡内部：标题/副文案/新增/月份占 112，星期表头 40，首周顶线 y378，日历视口到卡片底边 827/828。

在 390 宽时，卡片内部横向坐标与参考图一致：标题 x32（卡内 16），目标框 x32..174，分栏线 x190，右标题 x205，任务框 x205..317，铃铛中心 x348，每日事项的星期/日期网格为 x32..358（列宽 326/7≈46.57），事项条左右各内缩 1。

响应式规则：

- 左右页边距固定 16；摘要卡和每日事项卡宽度始终为 `viewportWidth - 32`。
- 摘要分栏线按 `cardWidth * 174 / 358` 定位；左标题、目标框距卡左 16；右标题距分栏线 15；目标框宽 `divider - 32`；任务框宽 `bellTouchLeft - 7 - rightTitleX`，其中 `bellTouchLeft = cardWidth - 50`；铃铛 48×48 距卡右 2、距卡顶 7。这样在 390 得到参考值，在 360/320 自动收窄而不是重叠。
- 垂直方向以 `layoutScale = MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 1.3)` 放大问候/摘要/卡片内部高度；390×844、1.0 字号时严格等于参考值。每日事项卡占剩余高度，内部日历继续独立滚动，不引入外层滚动与第二套下拉刷新。
- 字号不手工乘 `layoutScale`：文本仍由 Flutter `TextScaler` 放大，只放大承载它的盒子/基线，避免双重放大。`layoutScale` 作用于问候/摘要/每日事项头部高度、文字基线、头像直径、铃铛/加号中心与可视尺寸；横向页边距、卡片宽度和 48 最小命中不缩小。盒子允许内容在极端字号下省略/换行，不改变 1.0 基准尺寸。

**Alternatives considered:** 用固定像素硬编码整个页面会在 360/320 宽或 1.3 字号下重叠；把整页做成可滚动会让每日事项的无限滚动与下拉刷新竞争；按宽度整体缩放会让字体和触控目标变小，不符合大字可用。

### D2 首页视觉令牌：精确浅色值 + 可用的深色映射

新增仅供首页使用的 `HomePalette` 语义令牌（建议作为 `ThemeExtension` 注册到主题，页面通过 `HomePalette.of(context)` 取用；不修改 `AppColors` 的任务标签规则，也不改变共享日历默认色）：

| 角色 | 浅色参考值 | 用途 |
|---|---|---|
| backgroundStart / mid / end | #E4F5FF / #F3FAFF / #FFFFFF | 页面低对比环境渐变 |
| card | #FFFFFF, 0.91 alpha | 摘要卡/每日事项卡 |
| cardBorder | #ADB5B5, 1px | 卡片描边 |
| ink | #303A3A | 标题、姓名、日期、正文 |
| inkMuted | #737C7B | 副文案、星期、次要文字 |
| inkFaint | #89908F | 相邻月日期 |
| rule | #CCD2D2, 1px | 分栏线、周分隔线 |
| itemFill / itemBorder | #EDF0ED / #DBE0DB, 0.6px | 每日事项条 |
| accent | #FFDDA2 | 选中日期圆、头像首字底 |
| taskPreviewNoTag | #E6EAE6 | 仅无标签时首页任务预览局部；有标签仍用首标签原色 |
| taskPreviewInk | #53605B | 公司任务预览图标描边 |
| taskPreviewBorder | #B5BCBC, 0.9px | 公司目标预览框 |
| plusPill | #F5E7CC | `+n` 胶囊 |

深色映射由现有暖炭主题派生，保持同一语义角色，例如：背景 #1E2528→#242A2B→#2A2F2F；卡片 #2C3131/0.94；描边 #6A7474；主文字 #ECF2F1；次要 #AEB8B7；淡文字 #919C9B；分隔线 #46504F；事项条 #343B3A / 边框 #4C5654；强调 #7A6334；任务预览 #3A4443。深色淡文字对合成卡面保持至少 4.5:1。深色下不直接复用浅色卡片/文字值，选中日期圆上的日期仍使用与强调底对比可读的主文字色。有效标签填色不变；仅在标题或状态图标原前景对比度不足时选择黑或白前景，保证至少 4.5:1，原前景可读时不改变。

浅色 `#737C7B`/`#89908F` 与全局 4.5:1 对比规则冲突，按用户明确色值保留，并已在 `standard--frontend-visual-style` 的首页局部例外登记：在 0.91 卡片合成底约 4.25:1/3.23:1，不擅自加深使参考图走样；仅首页、仅这些角色，其他页面/深色/其他文字仍遵守全局对比度。任务预览底色以 `AppColors.tagTint(task.tagColorHex)` 的首标签原色优先；`#E6EAE6` 仅作为无标签时的首页局部 fallback，全局无标签默认仍为 `#E5E8E5`。目标预览只描边、无填充，白色由卡片背景透出。

首页摘要卡/每日事项卡的 23/25 圆角、17/22/23/13/12/11.5 字级、52% 渐变和 HomePalette 已在 `standard--frontend-visual-style` 的首页局部例外登记；不改变默认信息卡圆角 20、全局字级/色板或共享卡片组件。页面背景通过给 `FieldPageFrame` 增加可选的 `backgroundGradient`（默认 null，保持现有 `colors.pageGradient`）实现；提供自定义渐变时 `Scaffold.backgroundColor` 必须为透明，否则不透明的 `colors.paper` 会盖住渐变。

渐变必须按 SVG objectBoundingBox 计算，而不是简单垂直渐变。归一化投影为 `t=(0.35*x/w+y/h)/1.1225`，直接把物理终点设为 `(0.35*w,h)` 不等价。正确等价向量为：`kx=0.35/(1.1225*w)`、`ky=1/(1.1225*h)`、`q=kx*kx+ky*ky`，物理向量取 `(kx/q,ky/q)`；390×844 时约为 `(455.98464,602.01087)`。实现可将此向量平移至实际矩形左上角后构建 `ui.Gradient.linear`，或对单位坐标 shader 施加矩形缩放变换；颜色与 stops 为 `[#E4F5FF,#F3FAFF,#FFFFFF]`、`[0,.52,1]`，使用 `TileMode.clamp`。参考 PNG 的 8 个背景采样为：`(0,0)=(228,245,255)`、`(389,0)=(237,248,255)`、`(0,200)=(234,247,255)`、`(389,200)=(244,251,255)`、`(0,420)=(240,249,255)`、`(389,420)=(249,253,255)`、`(0,843)=(252,254,255)`、`(389,843)=(255,255,255)`。测试必须从真实 Flutter 渲染采样这些点，单通道容差 ±1，不能只断言 color list。首页卡面使用 `Container`/`DecoratedBox` 的 0.91 白底、1px 描边和 `clipBehavior: Clip.antiAlias`，避免子内容越过圆角。

**Alternatives considered:** 把新色值塞进 `AppColors` 会改变全站语义色并可能影响任务标签；直接用 `Colors.white` 和字面色值会违反“页面经语义角色取色”的约束；深色不另映射会在 0.91 白底上出现刺眼浅色块。

### D3 问候头部：真实会话 + 业务时段 + 生命周期

新增 `HomeGreetingHeader`，由 `FieldHomePage` 在内容顶部构建：

- 数据：`FieldPageDependencies.of(context).user`；显示名优先 `displayName`，为空退回 `username`；两者都为空时只显示「你好」。头像 `UserAvatar(key: ValueKey(user.id), userId: user.id, name: displayName, radius: 23, repository: dependencies.avatarRepository, fallbackBackgroundColor: HomePalette.accent)`；显式传 `dependencies.avatarRepository` 确保真实认证 avatar scope 接线，`key: ValueKey(user.id)` 强制 A→B 时重建头像状态，B 读取未返回前不能保留 A 的 `FutureBuilder` 旧图。未设置/读取失败回退首字。
- `UserAvatar` 新增可选 `fallbackBackgroundColor`（默认保持当前 `colors.butter`），首页传 `HomePalette.accent`；其他调用方不传时视觉不变。`shared/avatar/user_avatar.dart` 加入 Impact，并测试其他调用方默认不变。
- 不显示 `user.id`；`UserAvatar` 不设置 `onTap`（首页问候不是资料入口）；不新增头像请求或公开 URL。
- 文案：`Text.rich` 显示「{name}，{greeting}」，单行、尾部省略，`Semantics` 提供完整「姓名，时段问候」；无会话时仅「你好」，不渲染 `UserAvatar`，避免空 ID 的「?」假头像。
- 时段枚举：`05:00–10:59 morning（早上好）`、`11:00–12:59 noon（中午好）`、`13:00–17:59 afternoon（下午好）`、其余 `evening（晚上好）`。小时来自 `businessTime.nowWall(clock.now())`，不使用设备本地时间。
- 更新：计算下一个边界（05/11/13/18 的下一个业务墙钟小时，跨日取次日 05:00），用 `businessTime.toInstant` 转 UTC 后与 `clock.now()` 求差，`Timer` 到点 `setState` 并重排下一次；`AppLifecycleState.resumed` 立即重算；`didUpdateWidget` 的 clock/businessTime/可见性变化时取消并重排；`dispose` 取消。页面从不可见恢复时按当前时刻立即重算。
- 布局：问候区高 84（按 D1 缩放）；页内本地坐标头像 left 0（绝对 x16）、top 16、直径 46；姓名基线 46、left 61（绝对 x77）、字体 23/600、颜色 `HomePalette.ink`。用 `Baseline` 固定字母基线，避免 NotoSansSC 与 YaHei 的 ascent 差异把文本上下移动。

A→B 测试必须不经过 `pumpAndSettle` 跳过中间帧：先显示 A 的图片，再在同一页面切换 session 到 B，并让 B 的头像 future 保持 pending，断言当前帧没有 A 的 `Image`/姓名；B future 完成后只显示 B。仅依赖 `UserAvatar.didUpdateWidget` 不够，因为 `FutureBuilder` 在 B pending 时仍可能保留 A 的 snapshot，必须由 key/显式 reset 隔离。

**Alternatives considered:** 用 `DateTime.now().hour` 会在业务时区与设备时区不同时错段；每分钟 `Timer` 浪费且跨边界仍可能延迟；在 build 中直接计算并每次 setState 会产生定时器泄漏；用 `NetworkImage` 会绕开认证头像端口；显示 ID 或示例姓名/头像违反需求；只改 `userId` 不重置 `FutureBuilder` 会在 B pending 时短暂显示 A。

### D4 公司摘要卡：固定坐标 + 单条预览 + 准确溢出

`HomeSummaryStrip` 继续作为两个公司槽位的公共入口，但内部改为固定 126 高的卡片 `Stack`。保留 `HomeSummaryStrip` 的对外构造、`HomeSectionCard` 类型与 `HomeSectionCard.keyFor` Key；只替换卡片内部布局和预览样式，避免展开/测试定位失去锚点。

- 卡面：`HomePalette.card`、`cardBorder` 1、radius 23、裁剪。
- 分栏线：x=`cardWidth * 174/358`，y16..110（卡内），`HomePalette.rule` 1px。
- 左标题：基线 28（绝对 112）、17/600；右标题：基线 28/52（绝对 112/136）。右标题保持单个 `Text` 原文「公司十大重要事项」，用约 4 个 17px 字宽（`68 * layoutScale`）的宽度 + `maxLines:2` 强制「公司十大」/「重要事项」两行，行高设为 24/17（每行 24px），并把首行基线固定在 28；不要拆成两个 `Text` 或改可见标题数据，否则会破坏现有按 `find.text('公司十大重要事项')` 的测试和语义。
- 左预览：top 64（绝对 148）、高 33、宽 `divider-32`，仅 `taskPreviewBorder` 0.9、radius10，**无填充**；白色由卡片背景透出，保持原「仅描边不新增填充」语义。只放第一条目标，单行省略，正文 14/400、基线 86（绝对 y170），文字 left10（绝对 x42）。右侧预览：top 64、高 33、宽 `bellTouchLeft-7-rightTitleX`、无描边、radius10；底色优先 `colors.tagTint(task.tagColorHex)`（真实首标签原色），无有效标签时才用 `HomePalette.taskPreviewNoTag #E6EAE6`（全局无标签默认仍 #E5E8E5）；图标 12 位于 left10（绝对 x215）、描边 `taskPreviewInk` #53605B，任务名单行 14/400、基线 86、left23（绝对 x228）。预览继续复用 `HomeGoalTile`/`HomeTaskTile`（新增 summary/compact 样式参数），不新建同义 tile；这样现有按类型计数、按文本定位的测试仍有效。
- 溢出：若目标/任务条数 >1，在预览区下方（top 102、高 18）显示右对齐的「+n」小标签，`n = total - 1`；n 来自当前已取集合，不猜测未读取数据。保留现有 `home-overflow-label` Key，确保既有准确计数测试仍能定位。点击整格仍进入全屏展开列表；展开页继续显示全部（查询上限内）条目。
- 通知：`NotificationBell` 增加可选 `size`（默认 56，首页传 48），实际 `SizedBox`/`IconButton`/语义 bounds 为 48×48，放在 `Positioned(right: 2, top: 7, width: 48, height: 48)`，中心 (348,115)；徽标在同 48 盒内收，99+/128 不能越出卡片右缘 374/下缘。禁止仅用 `SizedBox(width:48)` 包住 56 内容、用 `Transform.scale` 缩触摸区或让徽标溢出。`field/features/notifications/notification_bell.dart` 加入 Impact；映射 0/1/99/100/128 与浅/深主题。
- 状态：loading/empty/failed/denied 在预览区同一 64..120 范围内用紧凑文案/重试呈现，保持 126 高；不改变卡面尺寸、标题位置或另一格状态。
- 交互与语义：左右两格分别 `InkWell` + `Semantics(label: 展开{title})`；铃铛在 Stack 顶层，命中优先；任务预览本身不打开详情，先进入展开列表，保持现有三级阅读。

**Alternatives considered:** 保留 `HomePreview` 的测量式多行预览会在 33 高参考框内显示不出内容或把 `+n` 挤到卡外；把整卡做成一个点击区会让铃铛点击被卡片抢走；为 +n 新开浮窗会与每日事项 +n 混淆，且主规格要求进入展开列表。

### D5 每日事项卡：固定头部 + 自定义星期表头 + 共享周行

`DailyPlansSection` 改为卡内布局：

- 卡面：radius 25、`HomePalette.card`/`cardBorder`、裁剪；左右不额外加 16（日历内部仍用 `CalendarMetrics.monthPagePadding=16`，因此网格自然落在 x32..358）。
- 头部 `SizedBox(height:112)` + 内边距 16：标题基线 38（绝对 264）、22/700；副文案基线 62（绝对 288）、12/400 `inkMuted`；月份基线 106（绝对 332）、23/600；新建按钮 48×48，中心 (346,262)，视觉为 14×14、2px 的「+」，用自定义 `HomePlusButton` 或手绘图标，语义「新建每日事项」；不使用共享任务新建。
- 星期表头：`CalendarContinuousMonthView` 增加可选 `weekdayHeader`（默认仍用 `CalendarWeekdayHeader`）。每日事项传入高 40 的自定义表头：7 个等宽单元格、字体 13/600、颜色 `inkMuted`、基线 26（绝对 364）、左右 16；表头下方不留第二根线。
- 首周顶线：由 `CalendarMonthWeekRow` 的 `Border.top` 绘制，y=378，颜色 `rule`，x32..358。
- 日历视口：首条分隔线 y378，滚动视口从 378 到卡片底边（390×844 为 828，1px 边框内缘约 827），使用共享 `CustomScrollView` 的连续周序列；不新增 ScrollController、月份吸附、固定日期范围或第二套跨月逻辑。SVG 的 clip 379..827 是 1px 边框内缘；Flutter 允许把首周顶线画在视口顶边，日期/事项/分隔线坐标不变，裁剪边缘只允许 1px 边框抗锯齿差。
- 状态层：继续使用 `DailyPlansSection` 现有的 status overlay，文案只含「每日事项」；加载/刷新/失败/空态不改变头部几何。
- Key 兼容：保留 `DailyPlansKeys.calendar/header/monthLabel/addButton/status` 与 `bar/hiddenHint/dayTarget` 等现有 Key；卡面改造不得让既有交互测试失去定位。

**Alternatives considered:** 在 `DailyPlansSection` 内自建月历会复制无限滚动；把星期表头做成页面普通 Row 会与共享视口的横向内边距/列宽对不齐；把月份放进共享视图会与任务/人员月历耦合。

### D6 共享日历的可选几何/样式覆盖

为保持任务/人员月历默认行为，同时让每日事项精确命中参考图，给 `CalendarContinuousMonthView` 和 `CalendarMonthWeekRow` 增加可选覆盖（默认 null）：

```
CalendarWeekGeometry {
  weekHeight: 132,
  topPadding: 2,
  dateRowHeight: 36,
  markerDiameter: 32,
  dateFontSize: 16,
  dateColor: #303A3A,
  adjacentDateColor: #89908F,
  selectedFill: #FFDDA2,
  ruleColor: #CCD2D2,
}
```

- `CalendarContinuousMonthView` 新增 `weekGeometry`（或等价参数）。非空时 `_weekHeight = geometry.weekHeight`，不再走 `max(minWeekHeight, viewport/5)`；`weekHeightOverride` 直接作为 `itemExtent`。空时完全保留现有计算。
- `CalendarMonthWeekRow` 新增可选 `weekGeometry`；非空时日期行/日期圆/颜色取覆盖值，空时使用 `CalendarMetrics`。日期格仍保留日期点击、语义、`+n` 和任务条绘制；每日事项的 `bands` 为空，因此任务条路径不触发。
- `CalendarContinuousMonthView` 新增可选 `weekdayHeader`；空时使用 `CalendarWeekdayHeader`。每日事项自定义表头高 40，不改变任务/人员默认表头。
- 日期圆：`topPadding=2`、`dateRowHeight=36`、`markerDiameter=32`。日期格外层高 38（2+36）；实现时必须先留 2，再在 36 高区域内居中 32 圆，得到顶边 y4、圆心 y20、底边 y36、基线 26；不能把 32 圆直接居中到 38 总高（那会得到 top3/center19）。日期数字用固定字母基线 26 的 `Baseline` 定位，不依赖 Text 行盒居中，确保 16px NotoSansSC 的日期基线仍在 404/536/668/800。这样与参考 `circle(195,530,r16)`、日期基线 536 对齐，同时首条事项从 y38 开始。
- 周行、日期行和提示行均按 `layoutScale` 缩放；`weekGeometry.weekHeight` 已由调用方按 `layoutScale` 计算，共享视图不重复缩放。
- 新增 `CalendarMonthWeekRow` 的周行 Key 已存在；为每日事项的日期/选中圆/事项条增加稳定 Key，便于几何测试；不把 Key 用作业务数据。

**Alternatives considered:** 直接改 `CalendarMetrics.monthWeekHeight` 会让任务/人员月历也变成 132 高；复制 `CalendarMonthWeekRow` 会形成第四套日期绘制；在 overlay 中自己画日期会绕过共享日期点击/语义/跨月周序列；给共享视图加“每日事项模式”布尔值会把业务 feature 反向依赖到日历。

### D7 每日事项覆盖层：132 周行内的两条与 +n

`DailyPlansSection._buildWeekOverlay` 改为读取 `DailyPlanCalendarMetrics`（以 `layoutScale` 计算）：

- 行高 132；首条 top 38、高 34；第二条 top 76、高 34；`+n` top 110、高 18。
- 列宽 `constraints.maxWidth/7`；条宽 `columnWidth - 2`（左右各缩 1），在 390 为 44.57；圆角 9。
- 条目：`HomePalette.itemFill`、`itemBorder` 0.6、radius9；正文 11.5、行高 13/11.5、居中、最多两行、按字符自然换行、超出省略；只显示正文，不显示时刻/任务状态/负责人/标签；空内容不渲染假文本。
- 第二条只在存在时渲染；第三条起只在底部 `+n`。`+n`：`HomePalette.plusPill`、radius9、高18、字体12/600、`ink`，宽度 `max(28.57*scale, textWidth + 12*scale)` 且不超过列宽-2；语义仍为「还有 n 条每日事项未显示」。
- 选中日期圆由共享日期行绘制；每日事项覆盖层不重复画圆、日期或分隔线，避免两层几何。
- 保留现有 `LongPressDraggable`、`DragTarget`、边缘 timer、`scrollBy`、`suspendUserScroll`、浮窗生命周期、失败回滚和会话隔离。条的点击、长按、语义 Key 继续使用原 `DailyPlansKeys`；仅调整承载尺寸和颜色。
- 浮窗继续使用现有 Overlay/锚定逻辑；视觉可改用 `HomePalette.card`、18 圆角、`rule` 分隔（参考 hidden SVG 的 246 宽/18 圆角/15 字号），但不得改变只列隐藏条目、点击编辑、长按拖出、外部/返回/滚动关闭和位置保持行为。

**Alternatives considered:** 用固定 44.57 宽会让非 390 宽度的列错位；把两条改成 `Expanded` 会随周高变化而拉伸；在共享行内画事项条会让任务月历和每日事项共用业务模型；把 `+n` 做成与日期无关的浮层会破坏锚定与拖放。

### D8 字体、栅格与基线

- 页面不设置 `Microsoft YaHei`/`PingFang`；所有文字继承主题的 `NotoSansSC`，测试加载 `assets/fonts/NotoSansSC-VF.ttf`。
- 基线关键文本（问候姓名、两区标题、每日事项标题/副文案/月份、星期、日期）使用 `Baseline` 或固定高度的 `Align`/`Positioned`，不以 `Column` 的内部行高决定绝对位置。这样 NotoSansSC 与 YaHei 的字形只影响字形栅格，不改变盒子/基线/行数。
- 允许差异仅限产物内嵌 NotoSansSC 的字形轮廓、抗锯齿；不得改变字号、字重、行高、基线、行盒、卡片/事项条几何或目标行数。右标题固定 4/4 两行；6 字事项示例必须两行完整显示（参考为 3/3），不能变成 1 行、不能省略；字体差异不能作为盒子偏移或字号变化的解释。
- 必须显式断言：问候 23/600、摘要标题 17/600、目标/任务 14/400、每日标题 22/700、副文案 12/400、月份 23/600、星期 13/600、日期 16/400（相邻月）/16/600（本月/选中）、事项 11.5/400、`+n` 12/600，以及对应基线 46/112/136/170/264/288/332/364/404 等。
- 长文本：摘要标题最多 2 行；目标/任务预览单行省略；问候单行省略但语义完整；每日事项条固定最多 2 行完整示例、不缩小字号去塞内容。

**Alternatives considered:** 只依赖默认字体度量会让 17/23/12 等文本的实际基线随字体变化；用图片/SVG 文字会失去选择、缩放、无障碍和真实数据；把字体换成 YaHei 会违反产物自包含要求。

### D9 真实渲染验证与测试边界

- 纯函数/控制器测试：时段枚举、边界计算、下一个边界、时钟/时区；不启动 UI。
- Widget 几何测试：390×844、1.0 字号、浅色，断言卡片/分隔线/标题基线/目标框/任务框/铃铛/每日事项头部/星期/首周/日期基线/选中圆/事项条/`+n` 的 `Rect` 与文本样式；容差 ≤0.5 逻辑像素。测试脚手架需能从 `FieldPageDependenciesScope` 注入 `AuthSession`/`SessionUser` 与 `AvatarRepositoryScope`；现有只传 `sessionKey` 的 `pumpHome` 需扩展，不能为了截图硬编码姓名或头像。
- 文本断言：所有关键文本显式断言字号/字重/字体族/基线；右标题 4/4 两行，6 字事项示例两行完整显示不省略；不得只断言 `fontFamily`。
- 标签与目标：有标签任务断言预览底色为首标签原色而非 #E6EAE6；无标签断言首页 #E6EAE6 且全局 `tagTint(null)` 仍 #E5E8E5；目标预览断言只有描边、无 fill。
- 通知：首页铃铛实际 bounds 48×48、右/下缘在 card 内；0/1/99/100/128 与浅/深主题徽标不裁切；禁止 Transform/外包 48。
- 会话头像：A 图片已显示后切 B 且 B future pending，断言不显示 A 图片/姓名；B 完成后只显示 B；`UserAvatar.fallbackBackgroundColor` 默认不变，其他调用方回归。
- 帧默认：`FieldPageFrame` 不传 `backgroundGradient` 时仍使用原 `colors.pageGradient`/`colors.paper`；仅首页传自定义渐变；`AppColors`/其他页面不读取 HomePalette。
- 独立状态：公司目标/任务/每日事项的 loading/empty/failed/denied 各自呈现，权限失败映射 `HomeSectionStatus.denied`，不被空态或另一区顶替。
- 渲染采样：用 `RepaintBoundary.toImage` 在 390×844、`MediaQuery` padding 0 生成实际 Flutter PNG（保存到 `.cache/home-style-review/actual-home-greeting-light.png`，不提交二进制），采样参考 8 点：`(0,0)=(228,245,255)`、`(389,0)=(237,248,255)`、`(0,200)=(234,247,255)`、`(389,200)=(244,251,255)`、`(0,420)=(240,249,255)`、`(389,420)=(249,253,255)`、`(0,843)=(252,254,255)`、`(389,843)=(255,255,255)`；对文字区域不做逐像素比较。
- 字体测试：断言主题 `fontFamily == 'NotoSansSC'`、关键 `Text` 样式字号/字重，且页面不存在 `SvgPicture`/整页图片；参考 SVG/PNG 只作为 change 资产，不进运行时 asset bundle。
- 共享回归：任务月历默认 3 lane/最小周高 120/日期圆 28（视口更大时沿原 max 规则），人员紧凑月历周高 88/日期圆 22，任务条、`+n`、状态层、点击不变；每日事项几何覆盖只影响每日事项。`FieldPageFrame` 自定义渐变默认回归并入帧测试。
- 业务回归：现有每日事项控制器/编辑器/拖放/API 测试、首页展开/详情/通知测试全部保留并在迁移后运行；不删除旧断言，只更新 1:5/六分之一等过期断言。
- 截图对照：人工查看实际 Flutter PNG 与参考 PNG；文字字形差异记录为允许项，几何/颜色差异必须修正。测试复选框只表示映射已核对，不表示已运行通过。

**Alternatives considered:** 只做 golden 会把实现自己生成的基线当目标；只对照 SVG 文本无法发现真实 Flutter 布局差异；把参考 PNG 做整页像素 diff 会因字体和抗锯齿必然失败，掩盖真正的几何偏差。

### D10 业务保留清单

视觉改造必须保持以下行为，测试计划逐项映射：

- 公司两区真实 API、独立加载/空/失败/denied 状态（不互相顶替）、`+n`、展开列表、任务详情、返回位置；通知独立 48 触控和未读数。
- 每日事项真实 API、月缓存、无限无卡扣滚动、跨月/跨年、可见范围预取；loading/empty/failed/denied 各自呈现，只显示两条和准确 `+n`。
- 隐藏事项浮窗只列隐藏项；点击编辑；长按拖出时源 Draggable 保持挂载。
- 新建/编辑/删除；表单只含内容/日期；表单提交业务日零点；拖动保留原时分秒毫秒；取消/失败回滚。
- 同账号刷新不取消在途写入；账号切换/会话失效/页面销毁丢弃迟到结果；离开可见停止读取/自动滚动但同会话写入继续；跨日同步。
- 任务/人员月历默认行为不变；深色、窄屏、大字可操作；下拉刷新、安全区、可见性和生命周期仍由 `FieldPageFrame` 承担，不传自定义渐变时保持原 `pageGradient`/`paper`。
- 会话切换时姓名/头像按 userId 隔离，A→B pending 不显示 A；其他页面不读取 HomePalette。

## Risks / Trade-offs

- **字体度量差异**：NotoSansSC 与参考 YaHei 的字形轮廓/抗锯齿可能让字略显不同。缓解：固定盒子和 `Baseline`；字号/字重/行高/基线/行数固定；右标题 4/4、6 字示例两行完整；只允许字形栅格/微差，不用字体解释盒子偏移。
- **对比度有界例外**：`#737C7B`/`#89908F` 在首页合成底约 4.25/3.23，低于全局 4.5；按用户明确色值保留，standard delta 登记为仅首页例外，不加深、不泛化；文字完整且语义不只靠颜色。
- **渐变投影**：SVG objectBoundingBox 在非方形画布上的投影不能靠垂直渐变、猜测 Alignment 或直接使用 `(0.35w,h)` 物理向量；遵循 D2 的归一化投影公式或等价 shader 变换，并用 8 点实际渲染采样验收。
- **132 周高只显示约 3.4 周**：参考图本来就不是五周铺满；如果沿用当前 `viewport/5` 会自动压到 96。缓解：每日事项显式覆盖 132，连续滚动承载其余周；短屏仍可滚动，不改成按月吸附。
- **共享日历 API 改动波及任务/人员**：新增参数必须默认 null，任务默认 3 lane/周高 120/日期圆 28，人员紧凑周高 88/日期圆 22；用默认回归守住，不能把每日事项 96/132/32 泄漏过去。
- **大字/窄屏的垂直空间**：84+126+16 会挤压每日事项；缓解：按 `layoutScale` 放大上段、每日事项占剩余高度、内部滚动；390×844/1.0 是严格基线，360×800/1.3 只要求可用无溢出。
- **摘要只显示一条预览**：参考图只有一条，但当前实现可能显示多条；`+n` 必须准确（total-1），展开页仍完整。若产品要求多行预览，需要重新确认，不静默改变参考几何。
- **铃铛从 56 改 48**：必须让 `NotificationBell` 自身 size/spacing/badge 适配 48，而不是仅外包或 Transform；测试实际 bounds 48、徽标 0/1/99/100/128 不越 card，浅/深主题都覆盖。
- **问候定时器/生命周期泄漏**：边界 timer 在 dispose/不可见/时钟变化时必须取消；测试覆盖 10:59→11:00、前台恢复、dispose 后无回调。
- **会话头像串图**：A→B 且 B pending 时，`FutureBuilder` 可能保留 A 的 snapshot；用 `ValueKey(user.id)` 重建并测中间帧，显式 `dependencies.avatarRepository`，不新增公开 URL。
- **深色新色值对比不足**：0.91 浅色卡面不能带入深色；用深色映射与对比度/无浅色块断言；不改变现有主题整体色板。
- **参考图示例人物/姓名被误用**：资产只作几何/颜色参考；测试断言不出现「顾言」、不出现示例头像、不显示用户 ID。
- **现有测试大面积迁移**：1:6/1:5、96 周高、28 日期圆等断言会过期；迁移为 132/32/390×844 新断言，不删除业务断言；新增测试以 `[ ]` 计划项进入 test-plan，不把映射当运行通过。
- **规范冲突**：`frontend--design-language` 和 `standard--frontend-visual-style` 旧首页 24px 空白/共享新建例外由本 change 的 delta 更新；新增 standard 首页局部例外明确 23/25、17/22/23/13/12/11.5、52% 渐变、HomePalette、无标签 #E6EAE6 和 #737C7B/#89908F 对比例外，且不改变其他页面；`standard` 中旧场景名「首页顶部圆形新建入口」为归档兼容保留，内容已改为“不再显示该按钮”。
