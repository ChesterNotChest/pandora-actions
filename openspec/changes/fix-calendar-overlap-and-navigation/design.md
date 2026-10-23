## Context

当前员工端有三处相互关联、但职责不同的导航/呈现路径：

1. 首页四宫格通过 `Navigator.of(context, rootNavigator: true).push(MaterialPageRoute(HomeExpandedPage))` 打开展开列表；任务详情原先又经 `FieldPageActions.openTaskDetail` 的 `GoRouter.context.push` 打开。展开页在根 Navigator 的 imperative 路由上，详情却是声明式 GoRoute；两者混用时详情会被插到展开页下方。现有生产修复已让展开页内的任务详情继续使用根 Navigator imperative push，但规格尚未把“同一根栈、详情顶层可见、返回恢复滚动”固定下来。
2. 周视图由 `calendar_week_time_layout.dart` 的纯布局计算任务片段，再以 first-fit 横向 lane 并排。当前任务块缩窄后名称过窄，且最小命中矩形参与并排分组；这与“按实际重叠显示 `+n`”的新决策冲突。
3. 首页待审核铃铛只读取外壳注入的 `openTaskReviews`，而 `FieldShell` 当前没有注入，所以生产上永久禁用。既有 `TaskOverviewPage` 已经使用服务端授权的 `GET /api/tasks` 并支持状态并集筛选，但没有“从某个入口带初始筛选打开”的参数。

本周/月日期格的选中态仍在月视图日期圆与周日期轴上画 `colors.ink` 细边框，和黄色“今天”提示同时出现。日历小时高度仍为 `84`，泳道与全天文字沿用 `14sp` dense 档。

本轮规划只改规格、设计、测试计划与任务；实现由后续生产代理按 tasks 执行，规划阶段不写 Dart、不运行“已通过”的测试结论。

## Goals / Non-Goals

**Goals:**

- 首页展开列表与任务详情处于同一根 Navigator 栈；详情始终位于最上层，返回严格为详情 → 展开列表原滚动位置 → 四宫格。
- 周视图按每个日期内真实任务边界分段；同一段 2 条及以上任务显示全宽 `+n`，`n` 是该段确切任务数；完全不重叠的普通条保留，传递连通区间不被整体吞并。
- `+n` 块与相邻任务条连续贴合、有可辨认的标签色适配；点击打开锚定浮窗，列出该段确切任务，关闭或从详情返回都不丢泳道滚动。
- 周视图小时跨度从 `84` 降到设计值 `72`；泳道任务名与全天横条名使用 `12sp` 基线并保留 `textScaler` 与完整语义；全天固定两行和 `+N` 溢出合同不动。
- 月/周日期格移除黑色选中圈/框，保留黄色今天提示、日期点击与日视图行为。
- 首页待审核铃铛只在服务端授权范围内存在待审核任务时可点；点击复用既有任务总表并预选待审核，不新增页面、不显示数量、不授予审核权限。
- 主 spec、change delta 与 test-plan 使用同一组场景名和决策；未运行项明确标“待运行”。

**Non-Goals:**

- 不新增审核队列页面、审核数量徽标、一键同意/驳回、自动轮询或推送。
- 不修改后端接口、权限矩阵、任务数据合同或数据库；待审核资格只使用既有 `GET /api/tasks` 的授权集合与 `total`。
- 不改变全天固定两行、全天 `+N` 计数、全天点击进入日视图、月格最多三个任务行/省略号、日视图内容、年月选择面板。
- 不改变日期点击进入周/日、周/日任务详情入口、翻周/翻月手势与减少动画合同。
- 不引入日历任务文字自动滚动、横向拖动文字阅读或新的时间筛选。
- 不处理历史 archive；不 commit、不 push、不跑实现测试。

## Decisions

### D1. 首页展开页与详情统一使用根 Navigator imperative 栈

`FieldHomePage._expand` 仍以 `Navigator.of(context, rootNavigator: true).push(MaterialPageRoute(HomeExpandedPage))` 打开展开页。**依赖作用域必须随 push 重新提供**：`FieldPageDependenciesScope` 位于 `MaterialApp.home` 内、GoRouter 的根 Navigator 之下；从页面取 `rootNavigator: true` push 会到达外层 Navigator，路由内容落在原 Scope 之外。若展开页在该路由上再 `FieldPageDependencies.of(context)`，只会得到 `FieldPageDependencies.none`，详情虽然 `isCurrent` 却显示不可用占位。

因此 `_expand` SHALL 在 push 前捕获 `final deps = FieldPageDependencies.of(context)`，并将 push 出的路由内容包在 `FieldPageDependenciesScope(dependencies: deps, child: HomeExpandedPage(...))` 中（或把同一 deps 快照显式传给展开页并用于构造真实详情）；两种方式都必须在路由外重新建立同一依赖快照。展开页内的任务点击不再接收外壳的 `FieldPageActions.openTaskDetail`（该动作走 GoRouter 声明式根路由），而是使用该快照中的 `taskDetailRepository/assigneeDirectory`，以同一根 Navigator 的 `push(MaterialPageRoute(FieldTaskDetailPage))` 打开详情；`onBack` 只 `pop` 当前详情。展开页自身保持在详情下方，`ListView` 的 `ScrollController` 与 `PageStorageKey` 保留偏移；详情 `pop` 后页面不重建，滚动位置自然保留。测试必须注入真实 `FieldPageDependenciesScope` 和可用仓储，断言详情显示真实任务内容，而不是只断言 `ModalRoute.isCurrent`。

备选方案：

- 把展开页改成 GoRoute 子路由，让详情继续用 GoRouter：会新增公开路由/深链语义，且要与外壳 branches、返回层级、日志面同步，超出本次修复；拒绝。
- 在 branch 内 Navigator push 详情：详情会留在外壳和底部导航内部，不再是顶层覆盖，且返回会先回 branch 根；拒绝。
- 自定义 `Navigator` 嵌套：重复 go_router 已有的分支导航，状态与测试成本更高；拒绝。

该决策把“同一根栈”写成规格不变量，而不是依赖调用顺序。测试使用生产同构的 `MaterialApp(home: Router)` 与真实外壳路由，断言详情 `ModalRoute.isCurrent`、可命中，返回后展开页滚动偏移不变，再回四格。

### D2. 首页待审核资格用轻量授权总数探针，而不是 top10 或客户端过滤

新增窄端口（建议命名 `PendingReviewProbe`，放在 home feature 内）：

```text
Future<int> pendingReviewTotal()
```

生产实现由 `FieldApi` 调用既有生成客户端的任务集合接口：

```text
GET /api/tasks?status=PENDING_REVIEW&page=0&size=1
```

只解析响应 `total`，不解析/展示列表项，不逐条读详情。请求不传 `associatedOnly`、`rangeStart/rangeEnd`、`keyword`、创建人或下属条件；服务端继续按当前用户的任务查看权限（创建者 ∪ 有效关联人，受权限矩阵收窄）返回集合与 `total`。这样与任务总表使用同一授权条件，又不会因为首页右上/左下只取前十条而漏掉待审核任务。

`FieldDataSources.fromApi` 构造该探针，`FieldPageDependencies` 暴露只读 getter，`FieldHomePage` 在 `didChangeDependencies` 中读取探针与 `FieldPageActions`。`FieldShell` 无条件注入 `openTaskReviews`：

```text
openTaskReviews: () async {
  await context.push(FieldRoutes.taskOverviewPendingReview);
}
```

`FieldHomePage` 的铃铛状态为 `loading / empty / failed / available`：

- `loading`：禁用，tooltip/语义“正在检查待审核任务”。
- `failed`：禁用，tooltip/语义“待审核任务检查失败，可下拉刷新重试”；不显示“暂无”，不把失败当空。
- `empty`（`total == 0`）：禁用，语义“暂无待审核任务”。
- `available`（`total > 0`）：可点，语义“打开待审核任务”。

每个页面实例持有请求代数（generation）。下拉刷新、从总表返回、页面重新可见、探针/会话依赖变化时递增代数并重新读取；只有最新代数的结果可改状态。`FieldApp` 在 token 或用户身份变化时重建 router 与数据源，页面 dispose 旧探针；代数检查是第二道防线。资格不写入仓库缓存或静态变量。铃铛不显示数量/加载动画；加载与失败只通过 tooltip 与无障碍提示区分，避免违反既有“入口不展示加载状态”要求。

刷新时机：

- 首页 `onRefresh` 同时刷新四格与资格；资格请求失败不改变四格状态。
- `_openTaskReviews` `await` 导航动作返回后重新读取资格；总表返回首页时动作完成，覆盖详情审核后返回总表的路径。
- 页面重新可见、探针实例变化时重新读取。
- 不做定时轮询。

备选方案：

- 复用首页右上/左下前十条：会漏掉不在前十条的待审核任务；拒绝。
- 读取所有可见任务后客户端过滤：请求过重，且会把“可见”误当“可审核”；拒绝。
- 新增后端待审核计数端点：本次明确不扩后端合同；拒绝。
- 铃铛只在 `total > 0` 时显示、否则隐藏：用户会误以为入口消失而非暂无；保持可见但禁用；拒绝隐藏。

### D3. 任务总表用路由查询参数接受初始状态，不复制页面

`FieldRoutes` 增加一个由既有总表路径与查询参数组成的常量/构造器，例如：

```text
taskOverviewPendingReview = '/calendar/tasks?status=PENDING_REVIEW'
```

`FieldApp` 的任务总表 GoRoute 仍只有 `/calendar/tasks`，builder 从 `state.uri.queryParametersAll['status']` 解析初始状态集合，传给 `TaskOverviewPage(initialStatuses: ...)`。未带参数（视图页眉入口）默认为 `TaskStatus.values` 全选；带 `PENDING_REVIEW` 时初始集合只含待审核。解析不认识的取值时回退到默认全选或忽略，不扩大权限。

`TaskOverviewPage`：

- 把 `_selected` 从字段初始化改为 `initState` 按 `initialStatuses` 初始化；状态标签渲染反映当前选择。
- `initState` 的首次 `_refresh` 使用该选择，首次请求只带 `status=PENDING_REVIEW`；分页/搜索/刷新/详情返回都复用当前选择。
- 用户切换标签后仍按并集读取；不把“初始待审核”写成不可更改的过滤器。
- 既有加载、空态、失败、重试与 `_generation` 防迟到逻辑保持不变；状态在详情中被改变后返回重新读取，空集合走既有空态，不把失败当空。
- 返回仍由 `PageHeader.onBack` `context.pop()`，回到首页或日历来源。

备选方案：

- 首页先打开全选总表，再自动点亮待审核：会先发一次不限状态请求，出现闪烁并可能读取多余页；拒绝。
- 给页面加 `pendingOnly` 布尔：无法表达用户后续并集切换，也不能复用状态标签合同；拒绝。
- 单独复制一个待审核列表页：违反“复用既有总表”和本机不新增页面；拒绝。

### D4. 周视图以真实边界扫描分段，不用传递连通组或最终矩形

纯布局层把“每任务每日片段”和“渲染块”分开：

- 继续生成 `WeekTimeSegment` 作为源片段：每任务每业务日最多一条正时长片段，保留真实 `startMinute/endMinute`、裁剪、续接、零时长标记与查询顺序；移除旧的 `lane/laneCount` 语义或固定为单列。
- 新增渲染块类型 `WeekTaskBlock` / `WeekOverlapBlock`（或以 sealed/union 表达）：
  - `WeekTaskBlock`：单个活动任务、段起止、源片段引用、是否该任务在该日的首/末可见块。
  - `WeekOverlapBlock`：段起止、按查询顺序排列的活动任务列表、`count = tasks.length`。
- 对每个日期列：
  1. 取所有正时长源片段，收集真实 `startMinute` 与 `endMinute` 边界，加入 `0` 与 `1440`，排序去重。
  2. 对每对相邻边界 `[a,b)`，活动任务 = `start < b && end > a` 的源片段；零时长不参与。
  3. 相邻区间活动任务集合完全相同才合并；集合变化即新块。
  4. `|active| == 1` 生成 `WeekTaskBlock`；`|active| >= 2` 生成 `WeekOverlapBlock`，`n = |active|`。
  5. 普通块按日期、开始分钟、查询顺序稳定排序；聚合块同列全宽，不缩窄。
- 初始滚动仍取**源片段**的最早真实顶部（包括整段被 `+n` 覆盖的任务），而不是渲染块顶部，避免早期任务被聚合后初始定位丢失。
- 全天片段仍由既有 `_packAllDay` 处理，不进入上述扫描；零时长仍由源片段单独渲染标记，不进入边界集合。

关键例子：

- A `09:00–14:00`、B `10:00–11:00`、C `12:00–13:00`：边界为 09/10/11/12/13/14；活动集合分别为 {A}、{A,B}、{A}、{A,C}、{A}；生成 A 普通块（09–10）、`+2`（10–11）、A 普通块（11–12）、`+2`（12–13）、A 普通块（13–14）。两个 `+2` 独立，中间 `11–12` 仍是 A。
- A `09:00–14:00`、B `10:00–12:00`、C `11:00–13:00`：活动集合产生 `+2`（10–11）、`+3`（11–12）、`+2`（12–13）、A（13–14），计数随真实边界变化。
- A `09:00–10:00`、B `10:00–11:00`：半开区间在 10:00 切换，活动集合从不含 B 到不含 A，没有同段 2 条，因此两个普通块、无 `+2`。
- 两个完全重叠任务：整个交集活动集合恒为 {A,B}，只生成一个 `+2`。

备选方案：

- 按传递相交的连通组整体外包：A 的长任务会把 11–12 的 A-only 也吞进聚合，违反“中间仍 A”；拒绝。
- 先按任务两两相交求并集再减隐藏数：会把部分重叠误算成隐藏任务数，且无法表达精确区间；拒绝。
- 继续并排、只缩字号：用户已明确改为 `+n`；拒绝。
- 用最小视觉矩形参与分组：会伪造时间冲突；拒绝。

### D5. `+n` 与相邻条连续适配，浮窗承载确切名单和详情入口

聚合块与同列普通块使用相同内缩/宽度，上下边界直接贴合，不画圆角卡片或额外间隙。聚合块内部：

- 中央静态显示 `+n` 与段起止（或至少起止在语义中）；不显示任一任务名。
- 左侧/边缘以每条活动任务的首个有效标签色画窄色标（约 2dp 宽/高的色条或色块），顺序与查询顺序一致；A 贯穿多个块时其色标在相邻块连续，B/C 只在进入/离开的边界出现。色标不是唯一信息，读屏仍读任务数与名单入口。
- 不把 2 条以上任务重新横向切成窄列；色标是图例，不是并排任务块。

点击 `+n` 使用 `showGeneralDialog` + 自定义 `SingleChildLayoutDelegate`（或等价轻量模态）在根 Overlay 中打开 `WeekOverlapPopover`，目标矩形取所点块的 `RenderBox` 全局坐标：

- 先尝试目标上方，空间不足放下方，再按安全区夹取；弹窗宽度 `min(360, 屏宽 - 24)`，高度 `min(内容高, 视口高 - 安全区 - 24)`，内容超出时内部 `ListView` 滚动。
- 360/390 宽、`textScale 1.3` 下不水平溢出；极窄/极矮时退化为贴底模态，但保持同一内容与关闭/滚动语义。
- 内容：标题（时间段 + `n` 项）、逐项完整标题（可换行）、业务墙钟 `HH:mm–HH:mm`、首个有效标签色与标签名/语义；顺序与查询顺序一致。
- 关闭：遮罩、系统返回、关闭按钮；只 pop 浮窗，不重建周页。
- 点击项：先 pop 浮窗，再复用当前页面已有的 `FieldPageActions.openTaskDetail`（外壳注入的同一详情导航动作）打开详情，不新建另一套路由。详情使用当前 `FieldPageDependencies` 快照中的真实任务仓储/人员端口，测试必须断言真实标题/起止内容，不能只断言路由存在。详情返回周页原 `ScrollController.offset`；浮窗打开前不会滚动页面，关闭后偏移不变。
- 浮窗任务清单按既有查询顺序去重；每行显示该任务**真实完整起止**而非聚合段起止。跨多个聚合段的长任务在每个浮窗中显示同一份完整起止；长标题换行，段外任务不混入。
- a11y：`+n` 块是按钮，语义含“`HH:mm–HH:mm`，n 条任务，打开列表”；浮窗使用模态语义/焦点陷阱、初始焦点在关闭或首项、每行至少 48dp 命中区、关闭后焦点回到原 `+n` 块；文本不自动滚动。`+n` 块自身命中区覆盖其整列可用宽度；极短段/窄屏下允许按最小可操作矩形扩展，并以读屏与键盘等价激活补足。七列布局下栏宽可能小于 48dp，因此不把统一 48dp 作为 `+n` 块的硬性尺寸；浮窗行仍为 48dp。
- 浮窗内容直接来自当前 `WeekTimeLayout` 的该聚合块任务列表，不额外请求、不重新按客户端规则筛选。

备选方案：

- 使用 `Tooltip`/`showMenu`：无法承载完整标题、起止、标签色与可滚动长列表；拒绝。
- 浮窗内就地展开时间轴：会改变几何和滚动；拒绝。
- 把浮窗做成新页面/路由：会丢锚定关系并改变返回层级；拒绝。
- 点击 `+n` 直接打开第一条详情：无法选择确切任务；拒绝。

### D6. 短段操作、最小矩形与零时长

- 正常短任务仍按真实开始位置绘制；可见高度可扩到 `CalendarMetrics.weekMinBlockHeight`（当前 30dp，随 textScaler），但不移动开始分钟，不把扩大后的矩形用于重叠统计。
- 日终短任务以 `24:00` 为底边向上扩展，留在当日列；不进入次日。
- 最小命中区相交的短任务/零时长标记不生成 `+n`、不横向并排，也不新增短任务列表或其它未要求控件。每个标记保留真实片段、稳定 Key 与可聚焦语义；指针命中区重叠时按真实起止与查询顺序确定最上层，另一个仍通过读屏/焦点逐项到达。这样既遵守“最小矩形不伪造统计”，也不引入额外产品交互。
- 同一时刻的多个零时长任务各自保留独立标记与“零时长”语义；指针重叠时按稳定顺序取最上层，其余由无障碍焦点到达，不渲染为全天、不虚构一小时。
- 聚合分段只用真实半开区间；真实端点相接不计同段重叠，是纯布局测试的硬断言。

### D7. 密度、字号与日期标记

- `CalendarMetrics.weekHourHeight` 从 `84` 改为 `72`。这是**本轮设计选择**，不是用户指定的业务常量；用户只要求“稍微压矮”。规格只约束“低于 84、高于 56、随 textScaler 可读”，具体 72 放在设计/实现常量，测试按设计值断言。24h 画布高度随之从 2016 降到 1728。
- 周任务块名称与全天横条名称使用 `12sp` 基线；这也是**本轮设计选择**，不是用户指定数值。通过 `TextStyle(fontSize: 12)` + 系统 `MediaQuery.textScalerOf` 缩放，不设置 `TextScaler.noScaling`。小时刻度保留两位小时与可读 dense 字号，不因缩小泳道而改成固定像素。全天行高 26、固定两行、`+N` 计数行与既有公式不变。
- 名称换行/省略仍按块内可用宽高计算；`+n` 块不显示任务名；完整标题、状态、起止保留在语义与详情。
- 月视图日期格：今天仍用 `colors.butter` 圆形填充；选中日期移除 `border: Border.all(color: colors.ink)`，保留 `fontWeight` 与 `Semantics.selected`。周视图日期轴移除 `foregroundDecoration` 的 ink 描边，今天仍用 butter 背景；选中日期保留 `selected` 语义与文字层级。今天与选中同日时不叠加轮廓。
- 日期点击、月格省略号、进入周/日、日视图内容、年月选择面板均不改；不把“选中”做成新的浮层或勾选控件。

### D8. 测试与证据策略（规划阶段不运行）

- 纯布局：`calendar_week_time_layout_test.dart` 新增边界扫描、完全/部分重叠、长任务多 `+n`、计数变化、端点相接、最小矩形/零时长排除、全天排除、初始滚动源片段。
- 周视图组件：`calendar_week_grid_test.dart` 断言块宽/贴合/时间几何、`+n` 键与语义、普通块点击详情；新 `calendar_overlap_popover_test.dart` 断言锚定、名单、关闭/详情返回滚动、窄屏 1.3、焦点与 48dp。
- 日期标记：`calendar_visual_test.dart` 或新 `calendar_date_marker_test.dart` 断言今天 butter、选中无 ink 边框、语义 selected、点击不变、月/周窄屏不溢出。
- 首页：`home_page_test.dart` 或新 `home_review_entry_test.dart` 用可控 `PendingReviewProbe` 断言 loading/empty/failed/available、刷新/返回/会话重读、迟到响应；`home_api_test.dart` 或新 `home_pending_review_probe_test.dart` 断言 `status=PENDING_REVIEW&page=0&size=1` 且无额外限制。
- 总表：`task_overview_page_test.dart` 断言初始只有待审核、首次请求只带待审核、切换并集、空态/失败/重试、日历入口全选；API 测试断言参数与分页。
- 导航：扩展已有 `home_expanded_navigation_test.dart`，使用生产同构嵌套路由覆盖公司/个人任务两格、详情 current/可命中、滚动保留、逐级返回。
- 当前所有新增/变化场景在 change `test-plan.md` 标 `🔴 red（待运行）`；主 spec 旁 test-plan 标“待运行”。只有实现并实际运行后才可翻绿，规划报告不得写测试通过。

## Risks / Trade-offs

- [拆分普通块会让同一任务在一天内出现多个短条，标题可读空间变小] → 使用全宽列、12sp、按块高换行；完整标题在语义、浮窗与详情中；必要时块高不足只保留色块与语义。
- [`+n` 色标在窄屏可能过多] → 色标只取首标签色、细条，不并排任务块；浮窗名单与语义补足；360/1.3 专门测试。
- [锚定浮窗在靠近日终/屏幕边缘时被裁切] → 上下翻转 + 安全区夹取 + 最大高度内部滚动 + 窄屏贴底退化；组件测试覆盖 360/390/1.3。
- [浮窗作为模态路由可能改变滚动或返回层级] → 只 pop 浮窗，不重建周页；点项先关浮窗再 push 详情；滚动偏移显式断言。
- [资格探针与总表列表存在竞态] → 资格与列表都使用服务端授权集合；`total>0` 后列表为空按真实空态显示；返回/刷新重读；迟到响应按 generation 丢弃。
- [额外资格请求增加首页读取] → `size=1` 只取 total，可见时读取、刷新/返回重读，不轮询、不读详情。
- [只可见不等于可审核] → 铃铛与总表只做导航/筛选，不新增审核控件；详情按既有后端资格显示合法动作；规格与测试显式覆盖。
- [移除选中黑框可能降低可发现性] → 保留 `selected` 语义、文字层级与黄色今天；日期点击不变；不做额外颜色编码。
- [72dp/12sp 可能对低视力用户偏小] → 仍随系统 `textScaler` 放大，完整语义与详情可读；不改全局字号档，仅周视图局部基线。
- [主 spec 手动同步后 archive 可能重复应用 delta] → 本轮只同步主 spec/test-plan，不 archive；父侧归档时按已同步状态处理，必要时跳过重复 delta 并复核。

## Migration Plan

1. 规划门禁：specs 校验通过 → 独立 DSH 审查 APPROVE（或 APPROVE_WITH_CHANGES 且 CHANGES_APPLIED: yes）→ test-plan/tasks 生成。
2. 实现顺序：先纯布局分段与测试，再周视图渲染/浮窗/密度/日期标记；随后首页导航、资格探针、总表初始筛选；每步先红后绿。
3. 数据/接口：无迁移、无新端点、无数据库变更。`GET /api/tasks` 既有参数与授权不变。
4. 主 spec 同步：按最终 delta 手动合并到四个主 spec，并按场景增量更新主 test-plan；未运行项标“待运行”。历史 archive 不动。主 calendar 的 Purpose 与 CodeArts 表中“同日重叠并排”描述必须在实现收尾同步时一并替换为“按真实边界分段聚合 + `+n`”，并删除“同一任务一天一条连续块”的旧表述；父侧已明确本轮规划阶段可延后该收尾，但 archive 前必须完成。
5. 回滚：纯前端展示与导航改动，可按文件回滚；不涉及持久化数据或服务端回滚。
6. 归档前由父侧按 anvil 要求执行 verify、真实测试证据与主 spec 一致性复核；本轮规划报告不声称实现或测试完成。

## Open Questions

无。本轮决策已由用户答复固定：重叠段计数、部分重叠普通条、长任务多 `+n`、浮窗交互、72dp/12sp 方向、日期标记、待审核铃铛授权范围与总表复用均已明确；不向用户追加机制问题。

## PR #37 后续设计修正（2026-10-23）
用户后续确认每小时 36dp，取代上述历史 72dp 决策。最小高度仅在空闲空间内扩展；正时长块的绘制与命中区域截止于下一正时长块起点或日终，不改变真实时间、全宽布局或 +n 统计。零时长标记保留既有可聚焦语义。
