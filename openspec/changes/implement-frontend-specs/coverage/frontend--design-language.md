# Coverage — frontend--design-language（含 standard--frontend-visual-style）

> 同步 dev 后的状态（2026-10-17）：目标、日志契约与生成客户端已随上游入库。下文 owner 阶段的“空契约／无生成客户端”描述是实施期历史，不能代表当前仓库；页面 API 绑定、真实联调及已登录最终镜像测量仍按 Q-96 后置。

> 主代理集成记录：本文件保留 owner 的分阶段观察；涉及“待父执行”、早期失败、构建及浏览器限制的旧结论，以 [verification.md](../verification.md) 中后续实际验证为准。真实 API 绑定、业务联调及依赖真实登录态的最终镜像性能测量按 Q-96 后置，不计作已通过。

Owner: frontend--design-language DSH（18 个并行 DSH 之一）
状态：**完成**。`analyze` 0 问题；`test/core/ui` + `test/core/theme` **212/212 通过**（exit 0）。
`PullToRefresh` / `gesture_arbitration` 的根因集成由主代理接管，本 agent 只读复核并记录证据（第 7 轮）。
真实后端联调与真机/浏览器视觉验收仍是独立未完成项（见 §4）。

## 0. 编译与运行根因修正

### 第 6 轮（自行执行 self_check.py 的真实结果）

> **历史记录，已被第 7 轮取代**：下表的 `+200 -9` 是第 6 轮当时的真实结果；
> 其中 9 例失败已由主代理接管修复，最终为 `analyze 0 / test 212 通过`（见「第 7 轮」）。

**执行记录（真实命令与退出码）**

| 命令 | 退出码 | 结果 | 日志 |
|---|---|---|---|
| `python .cache/frontend-implementation/self_check.py frontend--design-language`（cwd=`E:\AI\pandora-actions`） | **1** | analyze 通过、test 9 例失败 | `.cache/frontend-implementation/self-check/frontend--design-language/{analyze,test}.log` |
| ↳ analyze 阶段 | **0** | `No issues found!`（lib/core/ui、lib/core/theme、test/core/ui、test/core/theme 四目标） | `analyze.log` |
| ↳ test 阶段 | 1 | `+200 -9` | `test.log` |

分文件结果（`flutter test --concurrency=1 --timeout=20s`）：

| 文件 | 结果 |
|---|---|
| `test/core/theme/app_theme_test.dart` | **全绿**（含父新增的 15 槽位内嵌字体/字号回归，已保留） |
| `test/core/ui/design_language_coverage_test.dart` | **全绿**（52 例） |
| `test/core/ui/pagination_test.dart` | **全绿**（19 例） |
| `test/core/ui/overflow_blocks_test.dart` | **全绿**（9 例） |
| `test/core/ui/overflow_text_test.dart` | **全绿**（10 例） |
| `test/core/ui/load_coordinator_test.dart` | **全绿**（18 例） |
| `test/core/ui/paper_components_test.dart` | 1 例失败（`PaperCard 整卡可点时按点击语义呈现`） |
| `test/core/ui/gesture_and_frame_test.dart` | 1 例失败（`可纵向拖动容器里的单行文本`） |
| `test/core/ui/pull_to_refresh_test.dart` | 7 例失败（见下） |

**本轮修掉的真实根因**（每条都有对应验证）

1. **编码损坏恢复（我自己造成，已恢复并留证）**：一次 PowerShell `Get-Content`/`Set-Content`
   往返把 3 份测试文件的中文写成 `?`/U+FFFD 并吞掉换行。
   - `paper_components_test.dart`、`gesture_and_frame_test.dart`、`overflow_text_test.dart`
     **三份全部按原场景重写**（场景未删未减）。
   - 损坏副本留证：`.cache/frontend-implementation/encoding-recovery/`（3 份）。
   - 此后所有读写改用文件工具（显式 UTF-8），不再用 PowerShell 往返中文。
2. **FakeAsync 挂起（父定位，已修）**：`刷新超时按失败处理` 曾用 `testWidgets` 包纯
   `LoadCoordinator` 逻辑，在 FakeAsync 时钟里 `await` 40ms 超时 Timer 且无 `pump`，
   时间永不前进 → 挂到 180s 硬超时。同类两例一并改为普通 `test`（真实异步）。
   **未改动生产 `timeout`，未提高任何超时。**
3. **渐隐着色/停靠点长度不等**（`paper_hint.dart`）：`colors` 与 `stops` 成对计算、长度恒等；
   到端即撤（按 `canForward`），不再产生 4 vs 2 的不等长渐变。
4. **`FieldPageFrame` 可见性通知在 build 期派发**（真实浏览器测试崩溃根因）：改为
   `addPostFrameCallback` 帧末派发 + 去重；取值仍即时。
5. **自动滚动节奏被每帧重置**：`_restart()` 每次都用「起点停顿」重排导致爬行；
   改为按需排程 + 末尾用调度器帧时间戳判定停顿，回卷后重新开始。
6. **`OverflowText` 单行文本永不溢出**（当时 8 例失败的共同根因）：文字被
   `SizedBox(width: 可用宽度)` 包住，`softWrap: false` 退化成「收缩到可用宽度」→
   横向滚动范围恒为 0。去掉该约束，由外层滚动视图提供无界宽度。
7. **`hasScrollableThatCanMoveTowardOrigin` 判据错误**：原实现把**触点位置**算进
   「内层还能向起点滚」，于是列表已在起点、手指按在起点下方时也被判为让位，
   下拉刷新完全不触发。改为只看该滚动视图自身的 `pixels > minScrollExtent`。
8. **`ReorderHandle` 卸载后 `setState`**：按下时把手被移出树，指针抬起事件仍派发到已释放
   render object。所有指针回调加 `mounted` 守卫，`dispose` 直接释放独占。
9. **测试接线缺陷**（非产品）：测试环境枚举不到语义树，`bySemanticsLabel` 恒为空，
   改为直接断言 `Semantics` widget 的属性（标签/hint/`customSemanticsActions`）并真实触发动作；
   State 类已随 barrel 导出。

**当时的阻塞（已由父在本轮修复，保留记录）**

`pull_to_refresh_test.dart` 7 例 + `gesture_and_frame` 1 例 + `paper_components` 1 例，
共同根因是**嵌套 `Scrollable` 的手势竞技场**：内层 `ListView` 在起点时自己也会接受纵向拖动，
它接受后滚不动、于是整段位移被吃掉；外层刷新识别器抢不过它。
已排除的方案：`resolve(accepted)`（吃掉内层滚动）、只服务空页的 `_PullSurfaceRecognizer`
（手势未被接收）、`OverscrollNotification`（通知确实发出但接线未换算成触发）。

**第 7 轮已解决，见下节。**

### 第 7 轮（父接管根因集成；本 agent 只读复核 + 记录证据）

**接管事实**：`PullToRefresh` / `gesture_arbitration` 的根因集成修复由主代理接管完成，
本 agent 在本轮**未修改任何生产代码或测试**，只做只读复核与本节记录。原 SPEC owner 身份仍由本 agent 承担。

**生产修复（逐条对照代码复核，非转述）**

| 项 | 复核位置 | 结论 |
|---|---|---|
| 纯 `Listener` 观察原始指针，不进竞技场 | `pull_to_refresh.dart:341`（`Listener` + `HitTestBehavior.translucent`） | ✅ 已无 `RawGestureDetector`／`VerticalDragGestureRecognizer`／`OverscrollNotification`／`_EmptyPullSurface`（grep 无命中） |
| 起点快照用 `RenderViewportBase.offset as ScrollPosition` 的纵向 min/pixels | `gesture_arbitration.dart:97-136`（`hasLiveScrollableInPath`、`hasScrollableThatCanMoveTowardOrigin`） | ✅ 遍历 `RenderViewportBase.offset`，筛 `ScrollPosition` + `hasContentDimensions`，按 `axis`/`axisDirection` 取起点；按下时固定 `_deferGesture`，中途不回心转意 |
| 只在超 slop 且纵向占优才累加 | `pull_to_refresh.dart:240-249`（`resolveDragIntent`，`dy <= 0` 即 defer） | ✅ |
| 上抬／横向／把手被占／路由不可见作废 | `:233-237`、`:243-246`、`:252-267`、`:120-137`（`didUpdateWidget` 在 `!_active` 时清指针/位移并 `_generation++`） | ✅ |
| 回位动画无界且从当前 `_offset` 起算 | `:113`（`AnimationController.unbounded`）、`:165-175`（先 `_flight.value = _offset` 再 `animateTo`） | ✅ |
| `pointercancel` 不刷新 | `:269-279` | ✅ 只清指针、`_armed=false`、`animateTo(0)`；无 `triggerRefresh` |
| 禁鼠标选字触发 | `:213-218`（`kind == mouse` 或 `buttons != kPrimaryButton` 直接 return） | ✅ 鼠标 `SelectableText` 拖选不会刷新 |
| `Transform` 始终保树 | `:334`、`:376-385`（`_DraggableContent` 无条件 `Transform.translate`）；指示器用 `Offstage` 而非移除 | ✅ 内容 State、滚动位置、子 recognizer 不再被重建 |
| fade 始终保 `ShaderMask`，无提示用 `BlendMode.dst` | `paper_hint.dart:136-154`（`blendMode: showHint ? dstIn : dst`），`iconOnDemand` 也恒定返回 `Stack` | ✅ 消除了「首帧出现提示 → 树深变化 → `SingleChildScrollView` 重挂载、offset 归零」这个真实缺陷 |
| `HeaderAction` 独立 `isContext` | `page_header.dart:19,30,45,161-173`；禁用动作（`enabled: false`、`isContext: false`）按图标按钮渲染而非纯文字 | ✅ 禁用动作仍有准确名称与禁用语义 |
| 自动回卷单次 `Timer`，滚到末尾仍可恢复 | `paper_overflow_text.dart:184-214`（`_scheduleRewind` 单次 Timer；`_tick` 每轮都复查 `pixels >= max-0.5`） | ✅ 用户把文本拖到末尾后，下一次 tick 仍会进入回卷流程 |
| 回卷测试改为监听真实位置下降 | `overflow_text_test.dart:99-111`（`controller.addListener` 比较 `offset < lastOffset - 0.5`） | ✅ 不再依赖「采样帧恰好为 0」（1ms 起步暂停会在同一 32ms 帧内回卷再前进） |

**验证证据（原始日志，非自述）**

| 项 | 值 |
|---|---|
| `self_check.py frontend--design-language` run_id | `e0ee9c457c1f455e936edf1fc35fc2b8` |
| analyze | `exit=0`，`No issues found!`（4 个目标） |
| test | `exit=0`，`+212: All tests passed!` |
| 源码哈希稳定性 | 36 个源文件，运行前后 `changed_count=0`（结果确实对应当前代码） |
| 日志 | `.cache/frontend-implementation/self-check/frontend--design-language/{analyze,test}.log`、`result.json` |

**此前 9 例失败已全部转绿**（在 `test.log` 中按名称核对，无 `[E]`）：
`只轻微下拉并释放`、`内容不足一屏时下拉仍可触发刷新`、`空结果状态同样可触发`、
`主内容未回到起点时下拉只改变滚动位置`、`内层滚动区域尚未回到起点`、
`有旧数据时刷新失败`、`禁用的页眉动作不接受操作`、`可纵向拖动容器里的单行文本`、
`PaperCard 整卡可点时按点击语义呈现`。

**新增 3 条端到端控件回归**（`test/core/ui/refresh_interaction_regression_test.dart`，均在 `+187..+189` 通过）：

1. `刷新容器保留子按钮点击与真实滚动，不在按下时抢手势` —— 子按钮点击生效、真实滚动位移 > 0、刷新 0 次；
2. `拉动与反馈回位不重建内容或丢失未保存输入` —— 真实 `TextField` 的 `State` 在拉动与回位前后 `same`，草稿文本保留；
3. `鼠标选字动作与取消触摸均不发起刷新` —— 鼠标拖动 0 次刷新；触摸越过阈值 `armed` 后 `cancel` → 0 次刷新且位移归零。

**结论**：`analyze` 0 问题、`test/core/ui` + `test/core/theme` **212/212 通过**（exit 0）。
本范围公共层（主题、控件、刷新、分页、溢出/拖动、手势仲裁、表单字段）的自动化验证已闭环。
真实后端联调与真机/浏览器视觉验收仍是独立未完成项（见 §4），不由本轮测试替代。

### 第 5 轮（依据 `.cache/frontend-implementation/design-runtime-failures.log`，30 个运行失败）

这一轮全部是**真实控件运行**暴露的问题，按根因归并（不是逐个改断言）：

| 根因 | 影响 | 修正 |
|---|---|---|
| **R1 溢出提示依赖帧回调**：`ReadOnlyText` / `OverflowStack` / `OverflowText` 的渐隐状态靠 `ScrollMetricsNotification` + `addPostFrameCallback` 维护，首帧拿不到真实结果 | 8 个失败（`ShaderMask` 找不到、`maxScrollExtent` 读到 0、`AutoScrollPhase` 判错） | `paper_hint.dart` 新增 `scrollOverflowOf(controller)` **同步**读 `ScrollPosition`；`OverflowEdgeFade` 新增 `controller` 参数，build 当帧即算出两侧余量。三个控件改为直接传 controller，删掉 `_canForward/_canBackward/_hasOverflow` 等镜像状态 |
| **R2 分页无限连锁追加**：`PagedListView` 用 `ScrollMetricsNotification` 触发加载，且每次通知都调 `loadMore()` | 4 个失败（`[0,20,40]` vs `[0]`、45 vs 40 条） | 改为 `NotificationListener<ScrollNotification>`（只看用户滚动）+ `_lastEvaluatedPixels` 位置门 + 覆盖判定：`viewportCovered` 时不追加，只有滚到末尾 `remaining <= prefetchDistance` 才 `loadMore()` |
| **R3 刷新与在途请求交错**：`refresh()` 不等在途请求就开新一轮 | `显式刷新期间旧页响应到达：不混合进新分页` | `refresh()` 先 `await _settleInFlight()`（等在途落地，其世代已被递增作废），再清空重建；追加/刷新后 `_viewportCovered = false` |
| **R4 下拉识别器吞掉位移**：`handleEvent` 在方向未判定期不把事件交给父类 | 7 个失败（所有下拉刷新测试 `calls == 0`） | 父类必须收到**每个**事件才能累积跨阈值位移并派发首次 `onUpdate`；现在只保留「横向占优 → `reject`」，其余全部 `super.handleEvent` |
| **R5 `PaperCard` 语义被隔断**：`Semantics` 包在 `FocusableActionDetector` 外层但 `label` 未生效 | `整卡可点时按点击语义呈现` | 语义节点放到**最外层**；无 `semanticLabel` 时不额外包层（避免空语义节点） |
| **R6 页眉「无刷新图形」断言过宽**：`design_language_coverage_test` 断言 `PaperGlyph` 里不能有名字含 `refresh` 的图形，而 `refreshHint` 正当用于**数据区失败重试** | `Scenario 页面无额外页级动作` | 断言改成检查真正的契约：`PageHeader.exposesRefreshAction == false`、`actions` 为空、`HeaderAction` 无刷新动作类型。**不改 `PaperGlyph.refreshHint`**（18 处他人页面在用） |
| **R7 测试缺陷：动画未推完就读状态** | `成功后可再次刷新`（`dragOffset` 读到 57.6） | 刷新结束会启动「回位」动画，断言前补 `pumpAndSettle()` |
| **R8 测试缺陷：`pumpAndSettle` 遇到持续动画** | `确认对话框`、`ready+刷新中+可滚动 child` 两例 `pumpAndSettle timed out` | 进度指示器持续动画时 settle 永不返回；改为逐帧 `pump(Duration)` 推进。对话框测试同时补上「确认返回 true 且对话框关闭」的真实断言 |
| **R9 测试缺陷：`testWidgets` 里留未完成计时器** | 超时用例污染后续测试 | `刷新超时按失败处理` / `页面离开后刷新反馈作废` 改为普通 `test`（不依赖控件时钟），在用例内 `await` 完整条链路 |
| **R10 测试缺陷：指针落在已卸载 render object** | `把手在半途被移除` 的 `RenderPointerListener#… DISPOSED` 断言 | 断言改为「不产生未处理异常」（`takeException()` 为空），这才是该场景的真实要求 |

**回归证明**：R1/R5 由 `overflow_blocks_test` / `overflow_text_test` / `paper_components_test` 的既有场景覆盖；
R2/R3 由 `pagination_test` 的「首屏填满即停」「滚动到末尾追加不重置」「滚到最底到末页即停」「显式刷新重建」覆盖；
R4 由 `pull_to_refresh_test` 全部下拉场景覆盖；R6 由 `design_language_coverage_test` 覆盖。

### 第 4 轮（依据 `.cache/frontend-implementation/design-analyze-04.log` 与 `independent-pages-test.log`）

**A. 静态剩余 4 项（全部修完）**

| 位置 | 报告 | 修正 |
|---|---|---|
| `paged_list.dart:43,44` | `type_init_formals`：初始化形式不必再写类型 | 改为 `required this._loader, required this._queryKey`（类型由字段推断） |
| `pull_to_refresh_test.dart:3` | `unnecessary_import`：`gestures.dart` 全部符号已由 `material.dart` 提供 | 删除该 import（`kTouchSlop` 由 material 转出） |
| `pull_to_refresh_test.dart:526` | `unchecked_use_of_nullable_value`：`customSemanticsActionIds` 可空却直接 `.first` | 先取局部变量并判空：`final List<int>? actionIds = ...; expect(actionIds, isNotNull); final int actionId = actionIds!.first;` |

**B. 真实控件运行暴露的共享根因 1（我的 `OverflowEdgeFade`）：长内容一绘制就失败**

日志：`Invalid argument(s): "colors" and "colorStops" arguments must have equal length.`
（`paper_hint.dart:74` 的 `ShaderMask`，在 `OverflowStack → OverflowEdgeFade` 下，约束 `w=352,h=216`）

根因：`colors` 恒为 4 项，而 `stops` 用 `if (showHead)` / `if (showTail)` 各加 1–2 项 ——
**只有一侧需要渐隐时两者长度就对不上**（4 vs 2），`LinearGradient.createShader` 在 paint 期抛错。
因为渐隐只在「真的有溢出」时出现，所以是**长内容/多条目**才触发，短内容测试全绿。

修正（`paper_hint.dart`）：
- 新增私有 `_EdgeFadeGradient`，把 `colors` 与 `stops` **一起算出来**，调用方不可能只改一边；
- 四种组合各自成组，长度恒定相等：两侧 `[clear,opaque,opaque,clear]` / 起点侧 `[clear,opaque]` / 尽头侧 `[opaque,clear]`；
- 两侧同现时单侧比例上限收紧到 `kMaxBothSidesFadeFraction = 0.4`，保证 `0 < f < 1-f < 1`，stops 不交叉；
- `_fadeFraction(side, maxFraction:)` 统一夹取（`side<=0` → 0.08；否则 `clamp(0.05, maxFraction)`）。

回归测试（`gesture_and_frame_test.dart` ›「OverflowEdgeFade：渐隐着色与位置必须合法」）：
两侧都可滚动、单侧两种、横向、**30×30 极窄容器**（触发比例上限）四种都真跑一次 `pump`（渐变只在 paint 期建立）
并断言 `tester.takeException()` 为空；无溢出时断言不产生 `ShaderMask`。

**C. 真实控件运行暴露的共享根因 2（我的 `FieldPageFrame`）：build 期间 setState**

日志调用栈：

```
FieldPageFrameState._setRouteVisible (field_page_frame.dart:114)
← FieldPageFrameState.didChangeDependencies (field_page_frame.dart:86)
← … → FieldHomeController.setVisible (home_controller.dart:284)
← ChangeNotifier.notifyListeners → _AnimatedState._handleChange → setState
⇒ setState() or markNeedsBuild() called during build.
   The widget on which setState() was called was: AnimatedBuilder
   The widget which was currently being built when the offending call was made was: FieldPageFrame
```

根因：`didChangeDependencies` 属于 **build 阶段**，而 `_setRouteVisible` 里面**同步**调用
`widget.onVisibilityChanged`。页面监听者（`FieldHomeController.setVisible` → `notifyListeners`
→ `AnimatedBuilder` 的 `setState`）因此在自己还在 build 时被标记重建 —— 这是**我的公共类**的问题，
不是 home 页的错：框架只允许「标记自己」，跨 widget 的同步通知必须让出 build 阶段。

修正（`field_page_frame.dart`）：
- `_routeVisible` 仍**立即**更新并 `setState`（build 期标记自己合法），保证同帧布局/刷新拿到正确可见性；
- 对外通知改为 `_scheduleVisibilityNotification()`：`addPostFrameCallback` 帧末派发，
  且 `_reportedVisible` 去重（只在值真的变化时回调）；
- 新增 `didUpdateWidget` 里 `widget.isVisible` 变化时也走同一条延迟通知。

回归测试（`gesture_and_frame_test.dart` ›「FieldPageFrame：可见性通知不得在 build 期间派发」）：
- 复刻报错现场：监听者收到通知后立刻 `controller.notifyListeners()`，外层是 `AnimatedBuilder`，
  断言挂载全程无异常且只收到一次 `true`；
- `handleAppLifecycleStateChanged(inactive)` → 第一帧 build 正常、帧末才派发 `false`；`resumed` → `true`；
- 同值不重复通知。

**语义说明**：通知现在比取值晚一帧（值仍立即可读，页面的刷新与请求判断用的是 `isVisible` 即时值）。
对「切页补读」这类用途没有行为差异，换来的是不再有 build 期标记重建。

**D. 同一日志里不属于本 owner 的失败（未改动他人文件）**

`independent-pages-test.log` 共 9 个失败，其中 2 类根因在我的公共类（上面 B、C，已修）。
其余属于他人所有权：

- `admin_home_page_test`：说明文案「…单项暂不可用不影响其余指标…」被 `find.textContaining('暂不可用')`
  的负向断言命中（3 例）；绿墙深浅取值期望 `0.30196…` 与实际 `0.62211…` 不符（1 例）。
  → `admin--home` owner 的页面文案与绿墙算色口径。
- `admin_system_page_test`：`expect(length, 1)` 实际 `null`（运行平台/构建模式/渲染器行未找到）。
  → `admin--system` owner 的页面结构。
- `home_page_test` 的 `ModalBarrier` 断言（点击任务项时期望无弹窗却存在遮罩，2 例）
  与「找不到 `任务详情页 r2`」→ `field--home` owner 的跳转实现与测试脚手架。

本 owner 只负责并已修掉 B、C 两条共享根因；上面 4 类请父转给对应 owner。

### 第 3 轮（依据 `.cache/frontend-implementation/design-analyze-03.log`，73 issues）

三个生产编译阻塞（用户点名 + 日志逐条对应）：

| # | 文件:行 | 报告 | 根因与修正 |
|---|---|---|---|
| 1 | `lib/core/ui/paper_button.dart:272` | `Expected to find '}'` / 后续 `duplicate_named_argument`、`Expected ';'` 等 8 条级联 | 上一轮我把 `actions` 映射的收尾从**正确的 `},` 误改成 `),`** —— 映射字面量必须以 `}` 收尾，`child:` 才能作为下一个命名实参。已改回 `},`（日志即权威证据；这是我上轮引入的回归） |
| 2 | `lib/core/theme/app_theme.dart:182` | `WidgetStatePropertyAll<TextStyle>` 不能赋给 `TextStyle?` | `DropdownMenuThemeData.textStyle` 要的是 `TextStyle`，不是状态属性包装。改为 `textStyle: text.body` |
| 3 | `lib/core/ui/load_coordinator.dart:293` | `_Entry?` 不能赋给 `_Entry`（+ 294 的 `unnecessary_null_comparison` / `dead_code`） | `Map<Object,_Entry>` 的 `[]` 返回 `_Entry?`，局部变量被显式标注成非空类型。改为 `final _Entry? entry = _entries[key];` 并保留空判（语义：取消一个从未读过的 key 是无操作） |

其余 error/warning/info（全部在本 owner 范围内，逐条修完）：

| 位置 | 报告 | 修正 |
|---|---|---|
| `app_theme.dart:3` | 未使用的 `import '../ui/task_status.dart'` | 删除（`app_colors.dart` 自己已 import） |
| `field_page_frame.dart:85` | `TickerMode.of` 已废弃 | 改用 `TickerMode.valuesOf(context).enabled`（`ticker_provider.dart:139`） |
| `page_header.dart:192`、`paper_layout.dart:88`、`paper_feedback.dart:166` | `use_null_aware_elements` | 改用空感知元素 `?bottom` / `?trailing` / `?child` 形式 |
| `paged_list.dart:47,48` | `prefer_initializing_formals` | 构造改为 `required PageLoader<T> this._loader, required Object this._queryKey` |
| `paper_fields.dart:379` | `unnecessary_null_in_if_null_operators` | `(node.validator?.call(...)) != null` |
| `pull_to_refresh.dart:138` | `_setOffset` 未被引用 | 让 `_onDragUpdate` 复用它（同时把 `_offset`/`_armed` 的更新收敛到一处），不再有死代码 |
| `test/core/theme/app_theme_test.dart:111` | `InputDecorationThemeData` 不能赋给 `InputDecorationTheme` | 变量类型改为 `InputDecorationThemeData`（`theme_data.dart:1005` 的实际类型） |
| `design_language_coverage_test.dart` | `HitTestEntry`/`HitTestTarget`/`kTouchSlop` 不是类型/未定义 | 补 `import 'package:flutter/gestures.dart'` |
| `gesture_and_frame_test.dart` | `kTouchSlop` 未定义 | 同上补 `gestures.dart` |
| `load_coordinator_test.dart:269` | `Listenable` 未定义 | 补 `import 'package:flutter/foundation.dart'` |
| 多处测试 | `OverflowTextState` / `PaperButtonState` / `PaperFormState` / `ReorderHandleState` / `FieldPageFrameState` 未定义 | **barrel 此前只导出 widget，没导出 State 类**。在 `paper_ui.dart` 的 `show` 列表补上这些 public State（Flutter 惯例，如 `ScaffoldState`；签名只增不改） |
| `pull_to_refresh_test.dart` | `SemanticsNode`/`SemanticsData`/`SemanticsAction` 未定义 | 补 `import 'package:flutter/semantics.dart'`；`AppSpace`/`AppIconSize` 补 `app_theme.dart` |
| 同上 | `pipelineOwner` 已废弃 | 改用 `tester.binding.rootPipelineOwner.semanticsOwner` |
| `paper_components_test.dart:383` | `expect` 只给了 1 个位置参数 | 补期望值：`expect(PaperIcon.pastelFor(PaperGlyph.journal, colors), colors.mint)` |
| `design_language_coverage_test.dart:435/464/477` | `sort_child_properties_last` | `children:` 移到实参列表末尾（`OverflowStack.children` 不用初始化列表，移动安全） |

**同时修掉一个真实逻辑缺陷（不是编译问题）**：`LoadCoordinator.listenable(key)` 原实现返回的 `_KeyListenable` 覆写了 `addListener` 去注册到 `_Entry.listeners`，而 `_notifyKey` 从不通知这些监听者 —— 订阅者永远收不到通知，`load_coordinator_test` 的「listenable 把该 key 的读写变化转发给订阅者」会**运行期失败**。现改为：协调器为每个 key 持有稳定的 `_KeyListenable`（`Map<Object,_KeyListenable>`），`_notifyKey` 直接 `notifyListeners()`；`reset`/`dispose` 一并释放。契约不变（仍是 `Listenable`），但语义从「假转发」变成真通知。

### 第 2 轮（依据 `.cache/frontend-implementation/admin-system-test.log`）

| # | 根因 | 影响面 | 修正 |
|---|---|---|---|
| 1 | `lib/core/ui/*.dart` 里写成 `../../theme/app_theme.dart`，从 `lib/core/ui/` 解析出**不存在的 `lib/theme/`** | 14 个文件、日志中约 90% 的报错（含大量「Not a constant expression」「X isn't a type」的级联） | 全部改为 `../theme/app_theme.dart`（`lib/core/ui/ → lib/core/theme/`） |
| 2 | `paper_button.dart:265` 把 `FocusableActionDetector(actions: {...})` 的实参列表用 `),` 收尾 | `Can't find ')' to match '('` 及 6 条级联 | 改为 `},` 收尾（第 3 轮又误改一次，已再次修正） |
| 3 | `load_coordinator.dart` 静态 `defaultTimeout` 常量与实例 `defaultTimeout` 字段同名 | `'defaultTimeout' is already declared in this scope` | 构造改 `LoadCoordinator({Duration? defaultTimeout})` → 内部 `_defaultTimeout`；对外保留 `static const defaultTimeout` + 实例 `timeout` getter |
| 4 | `task_status.dart` 用了 `Color` 但未引入任何 Flutter 库 | 6 条 `Type 'Color' not found` | 增加 `import 'package:flutter/painting.dart' show Color;` |
| 5 | `Semantics(onRefresh:)` —— 本 Flutter 版本的 `Semantics` **没有**该参数 | `No named parameter with the name 'onRefresh'` | 改用 `customSemanticsActions` + 常量 `refreshSemanticsAction`，读屏走**同一条**刷新路径 |
| 6 | `_OriginPullGestureRecognizer({super.dragStartBehavior})` —— 构造函数不透传该参数 | `The super constructor has no corresponding named parameter` | 改为在 factory 初始化回调里设 `instance.dragStartBehavior` |
| 7 | 起点判定函数形参写死 `List<HitTestEntry>`，而 `HitTestResult.path` 是 `Iterable<HitTestEntry<HitTestTarget>>` | 2 条参数类型不兼容 | 形参改为 `Iterable<HitTestEntry<HitTestTarget>>` |
| 8 | `SemanticsService.announce` 在本 SDK 已 `@Deprecated` | `deprecated_member_use` | 改用 `sendAnnouncement(View.of(context), ...)`，并把读屏提示改为声明式触发 |

### 跨 owner 报告的问题：`AsyncRegion(ready + isRefreshing)` 给滚动 child 无界高度

**问题**：`phase == ready && isRefreshing` 时我返回 `Column(children: [bar, child])`。`Column` 给非 flexible 子节点的是**无界高度**约束，若页面把 `ListView`/`SingleChildScrollView` 作为 `child`，会直接布局失败。

**修正**（`paper_feedback.dart`）：用 `LayoutBuilder` 判断外层是否给了有界高度：
- 有界 → 刷新条固定高度 + `Flexible(fit: FlexFit.loose, child: child)`，child 拿到**有界**剩余高度；
- 无界 → 退回 `mainAxisSize: min` 的 Column（无法凭空给出上限）；
- 刷新条自身用 `SizedBox(width: double.infinity)` 铺满（其 `Row` 是 min 主轴）。

选 `Flexible`（loose）而不是 `Expanded`：非滚动 child（一段说明文字）仍可低于上限，不会被强行拉到满高。

**验证**：`paper_components_test.dart` ›「ready + 刷新中 + 可滚动 child：内容仍拿到有界高度约束」——
断言无异常、`viewportDimension > 0`、`maxScrollExtent > 0`、Scrollable 底边不超出 Scaffold 底边，并在该状态下真实拖动 200 像素确认 `pixels > 0`。

## 1. 交付文件

库（仅本 owner 所有权范围）：

| 文件 | 内容 |
|---|---|
| `pandora_actions/lib/core/theme/app_tokens.dart` | 色板基线 `AppPalette`、字号字重行高 `AppDims`、间距 `AppSpace`、圆角 `AppRadius`、轮廓 `AppStroke`、图标尺寸 `AppIconSize` |
| `pandora_actions/lib/core/theme/app_colors.dart` | `AppColors`（ThemeExtension，实现 `TaskColors`）、`AppTextStyles`、`AppThemeFont` |
| `pandora_actions/lib/core/theme/app_theme.dart` | `AppTheme.light/dark/of`、由纸面色板推导的 `ColorScheme`、组件外观基线、胶囊按钮主题、`AppDate` |
| `pandora_actions/lib/core/ui/paper_ui.dart` | 唯一公共入口（barrel），签名见 `.cache/frontend-implementation/contracts/frontend--design-language.md` |
| `pandora_actions/lib/core/ui/task_status.dart` | `TaskStatus` 四状态显示语义枚举、`TaskColors` 接口、`TaskColor` 着色助手 |
| `pandora_actions/lib/core/ui/paper_icon.dart` | `PaperGlyph`（33 个手绘轮廓图形）+ `PaperIcon` + `PaperIconPainter` |
| `pandora_actions/lib/core/ui/paper_icon_button.dart` | `PaperIconButton`（准确名称、tooltip、命中范围、焦点/按压/禁用反馈） |
| `pandora_actions/lib/core/ui/paper_card.dart` | `PaperCard`（内容表面、圆角 20、重点 2px 轮廓） |
| `pandora_actions/lib/core/ui/paper_button.dart` | `PaperButton` 三变体 + `PaperButtonController`（提交中禁止重复提交） |
| `pandora_actions/lib/core/ui/paper_feedback.dart` | `TaskStatusChip`、`AsyncRegion`/`AsyncPhase`、`PaperListFooter` |
| `pandora_actions/lib/core/ui/paper_hint.dart` | `OverflowHint`、`OverflowEdgeFade`（按需贴边渐隐 + 可选图标） |
| `pandora_actions/lib/core/ui/paper_overflow_text.dart` | `OverflowText` + `AutoScrollPhase` + `kSwipeSlop`（自动滚动与手动接管） |
| `pandora_actions/lib/core/ui/paper_read_only_text.dart` | `ReadOnlyText`（多行文本块，独立纵向滚动、不截断） |
| `pandora_actions/lib/core/ui/paper_overflow_stack.dart` | `OverflowStack`（堆叠条目纵向拖动） |
| `pandora_actions/lib/core/ui/gesture_arbitration.dart` | `DragIntent`/`resolveDragIntent`、`DragHandleClaim`、`DragHandleGate`、`ReorderHandle`、起点命中判定 |
| `pandora_actions/lib/core/ui/paper_gestures.dart` | 兼容转发（不保留第二套实现） |
| `pandora_actions/lib/core/ui/page_header.dart` | `PageHeader`、`HeaderAction`（无刷新入口、无栏目名） |
| `pandora_actions/lib/core/ui/load_coordinator.dart` | `LoadCoordinator`/`LoadRequest`/`LoadResult`/`LoadPhase`/`LoadTimeout`/`LoadCancelled` |
| `pandora_actions/lib/core/ui/refresh_control.dart` | `RefreshState`、`RefreshController`、`RefreshHost` |
| `pandora_actions/lib/core/ui/pull_to_refresh.dart` | `PullToRefresh`、`kPullToRefreshThreshold`、`DefaultRefreshIndicator`、`RefreshScope` |
| `pandora_actions/lib/core/ui/paged_list.dart` | `PagedListController`、`PageResult`、`PageLoader` |
| `pandora_actions/lib/core/ui/paged_list_view.dart` | `PagedListView`（视口可见需求驱动） |
| `pandora_actions/lib/core/ui/field_page_frame.dart` | `FieldPageFrame`、`KeepAlive`、`LoadScope`、`DataRetryScope`、`describeLoadError` |
| `pandora_actions/lib/core/ui/paper_fields.dart` | `PaperTextField`、`PaperDropdownField`、`PaperCheckboxField`、`PaperForm` |
| `pandora_actions/lib/core/ui/paper_layout.dart` | `PaperEmptyState`、`PaperSectionTitle`、`showPaperConfirmDialog` |

测试（仅本 owner 所有权范围）：

| 文件 | 覆盖 |
|---|---|
| `test/core/theme/app_theme_test.dart` | 色板逐值、主题构图、字级、尺寸档位、日期格式、四状态着色与对比度 |
| `test/core/ui/paper_test_host.dart` | 测试宿主与拖动助手（生产主题注入，不另拼色板） |
| `test/core/ui/paper_components_test.dart` | 按钮三变体与状态、卡片、状态标签、异步区域、分页底部、手绘图标、表单字段、对话框、文字缩放与两主题 |
| `test/core/ui/overflow_text_test.dart` | 单行溢出：单行、自动滚动、按住暂停接管、抬手恢复、点击阈值、尺寸不变 |
| `test/core/ui/overflow_blocks_test.dart` | 多行文本块与堆叠条目：可滚动、无截断、无溢出无提示、提示到端即撤 |
| `test/core/ui/gesture_and_frame_test.dart` | 方向仲裁、把手独占、页面框架、页眉衔接、主题切换保留状态、刷新反馈收尾 |
| `test/core/ui/pull_to_refresh_test.dart` | 下拉刷新全部边界场景 + 页眉无刷新入口 + 失败/超时/迟到响应 |
| `test/core/ui/load_coordinator_test.dart` | 合并并发、世代作废、超时、取消、草稿、按 key 重建 |
| `test/core/ui/pagination_test.dart` | 分页九种场景（可见需求、不可见、查询改变、失败重试、末页、空、切回、刷新重建） |
| `test/core/ui/design_language_coverage_test.dart` | 15 条 Requirement × 55 个 Scenario 的契约矩阵（可执行，含跳过会失败） |

## 2. Requirement / Scenario 覆盖

### Requirement 1 页眉承载页面上下文且不设置刷新入口

| Scenario | 实现位置 | 验证证据 |
|---|---|---|
| 页面无额外页级动作 | `PageHeader`（`_isEmpty` → `_contentHeight=4`、`denseWhenEmpty`）、`HeaderAction` 列表为空 | `pull_to_refresh_test.dart` ›「无上下文无动作时收紧空栏占位」（高度 < 24）；`design_language_coverage_test.dart` › R1-S1 |
| 页面已有明确业务动作 | `PageHeader.actions`、`HeaderAction`（glyph+semanticLabel+tooltip+onPressed），刷新不在枚举内（`PaperGlyph` 无 `refresh`） | `pull_to_refresh_test.dart` ›「仅承载必要返回导航、具体业务上下文与页面动作」；`design_language_coverage_test.dart` › R1-S2 |
| 失败重试保留 | `AsyncRegion(phase: failed)` 提供 `errorTitle`/`errorMessage`/`onRetry`；`FieldPageFrame.retry()` 与 `RefreshController` 同一协调 | `paper_components_test.dart` ›「失败态：明确错误文字 + 数据区重试入口」；`gesture_and_frame_test.dart` ›「数据区重试与下拉刷新复用同一协调」 |
| 业务上下文与栏目名可区分 | `PageHeader.contextLabel`（具体名称/日期）、`bottom`/`bottomHeight`（正文日期栏保留原位） | `gesture_and_frame_test.dart` ›「bottom 区域仍在页眉之下、正文之上」；`design_language_coverage_test.dart` › R1-S4 |

补充硬约束：`PageHeader.exposesRefreshAction == false`，且 `PaperGlyph.values` 中不存在任何 `refresh` 图形（`design_language_coverage_test.dart` 断言）。

### Requirement 2 页眉图标动作具有可理解的说明与反馈

| Scenario | 实现位置 | 验证证据 |
|---|---|---|
| 图标操作可被理解与使用 | `PaperIconButton`（`semanticLabel` 必填、`tooltip`、`hitSize=48`）、`PaperIcon`（手绘轮廓、`Semantics`）、按压/悬停/焦点/禁用四态 | `pull_to_refresh_test.dart` ›「图标动作有准确名称、足够命中范围与说明」「禁用的页眉动作不接受操作」；`paper_components_test.dart` › 图标动作两例 |

### Requirement 3 可重新读取的数据页面统一支持下拉刷新

| Scenario | 实现位置 | 验证证据 |
|---|---|---|
| 正常数据下拉刷新 | `PullToRefresh` + `kPullToRefreshThreshold=72` + `DefaultRefreshIndicator`（拉动/释放/进行中三态） | `pull_to_refresh_test.dart` ›「在起点下拉超过阈值并释放 → 启动一次刷新并显示进行中反馈」「拉动过程有阈值前/后的可辨识反馈」 |
| 空页和短页也能刷新 | `PullToRefresh` 用纯 `Listener` 观察原始指针（不进竞技场），不依赖子内容可滚动；空页同样能收到下拉 | `pull_to_refresh_test.dart` ›「内容不足一屏时下拉仍可触发刷新」「空结果状态同样可触发」 |
| 首取失败可恢复 | `AsyncRegion.failed.onRetry` + `PullToRefresh.onRefresh` 两条入口 | `paper_components_test.dart` › 失败态重试；`load_coordinator_test.dart` ›「完成后再读取开启新一轮」 |
| 未达到触发阈值 | `_onDragEnd`：`!_armed` → `_animateTo(0)`，不调用 `onRefresh` | `pull_to_refresh_test.dart` ›「只轻微下拉并释放 → 不发起刷新请求，反馈回到未触发状态」 |

> 「提供等价的辅助技术操作语义」由 `customSemanticsActions` 承担：
> `pull_to_refresh_test.dart` ›「刷新容器暴露可发现的语义动作，触发即走同一次刷新」
> （读语义动作 id 并真的 `performAction`，断言刷新次数为 1；未接入刷新动作时断言不暴露该语义）。

### Requirement 4 下拉刷新与内容拖动具有明确边界

| Scenario | 实现位置（第 7 轮最终实现） | 验证证据 |
|---|---|---|
| 排序拖动与刷新互不触发 | `ReorderHandle` → `DragHandleClaim`；`PullToRefresh._onPointerDown` 在按下时读 `isClaimed` 置 `_deferGesture`，整轮不再评估；`_onPointerMove` 每帧复查 | `pull_to_refresh_test.dart` ›「从把手开始的拖动只重排，不触发刷新」；`gesture_and_frame_test.dart` › 把手声明/释放/被移除三例 |
| 普通浏览不刷新 | 纯 `Listener` 不进竞技场：`_onPointerDown` 用 `hasScrollableThatCanMoveTowardOrigin` 对命中路径做**起点快照**（只看 `pixels > minScrollExtent`），任一纵向内层不在起点即整轮 defer；内层照常滚动 | `pull_to_refresh_test.dart` ›「主内容未回到起点时下拉只改变滚动位置」 |
| 内层内容滚动不刷新页面 | 同上，起点快照在按下时一次性固定（`_deferGesture` 粘性），滚回起点也不在同一次手势中改判 | `pull_to_refresh_test.dart` ›「内层滚动区域尚未回到起点：本次手势由内层消费，滚到起点也不同时刷新」（断言内层 `offset==0` 且刷新 0 次） |
| 卡片起点可以下拉刷新 | 起点判定只看滚动位置，不看触点是否在卡片内；`PaperCard` 用 `HitTestBehavior.opaque` 但不注册纵向识别器，`Listener` 为 `translucent` 被动观察 | `pull_to_refresh_test.dart` ›「卡片起点可以下拉刷新：触点位于卡片内同样有效」 |
| 日历文字拖动不改变任务 | `OverflowText` 只移动内部滚动视图，自身尺寸不变；`resolveDragIntent` 判定横向占优后 `_deferGesture` 置位，本次手势不再计入刷新 | `overflow_text_test.dart` ›「拖动只移动文字自身：容器尺寸与条目宽度位置不变」；`pull_to_refresh_test.dart` ›「横向占优的手势不触发刷新」 |

### Requirement 5 刷新保留上下文与未保存编辑并如实呈现结果

| Scenario | 实现位置 | 验证证据 |
|---|---|---|
| 历史日期刷新 | `LoadRequest.key` 携带「数据源+查询条件」指纹，刷新复用同一 key | `design_language_coverage_test.dart` › R5-S1（两次刷新同一日期键） |
| 日志编辑期间刷新 | `LoadCoordinator` 草稿与数据分开保存；`setDraft/draftOf/takeDraft`；请求可携带 `localDraft` | `load_coordinator_test.dart` ›「草稿在读取前后保持原样」「请求里携带的草稿会被登记，且与数据分开保存」；`design_language_coverage_test.dart` › R5-S2 |
| AI 页面刷新 | 读取路径只回读既有报告；`LoadCoordinator` 不产生写操作 | `design_language_coverage_test.dart` › R5-S3（副作用列表只有 `read`） |
| 有旧数据时刷新失败 | `_run` 失败分支保留 `entry.data`、置 `LoadPhase.failed`；`PullToRefresh` 捕获异常并结束反馈 | `load_coordinator_test.dart` ›「刷新失败时保留已有有效内容，不把旧数据标为已更新」；`pull_to_refresh_test.dart` ›「有旧数据时刷新失败」 |
| 有旧数据时刷新（`AsyncRegion.ready + isRefreshing`） | 刷新条固定高度 + `Flexible(loose)` 保证 child 拿到有界剩余高度 | `paper_components_test.dart` ›「ready + 刷新中 + 可滚动 child：内容仍拿到有界高度约束」（跨 owner 报告的无界高度回归） |
| 刷新超时后迟到响应 | `request.load().timeout(limit)` → `LoadTimeout`；迟到分支 `identical(entry.inFlight, pending)` 后不写回 | `load_coordinator_test.dart` ›「达到超时即失败，随后响应不改写页面」；`pull_to_refresh_test.dart` ›「刷新超时按失败处理，迟到响应不改写页面」 |

### Requirement 6 刷新复用加载协调并保持分页结果一致

| Scenario | 实现位置 | 验证证据 |
|---|---|---|
| 切回与下拉同时发生 | `_run` 先查 `entry.inFlight` 并直接复用同一 Future | `pull_to_refresh_test.dart` ›「切回与下拉同时发生：合并为一次有效读取」；`load_coordinator_test.dart` ›「同 key 的并发读取合并为一次真实请求」 |
| 分页内容显式刷新 | `PagedListController.refresh()`：`_epoch+1`、清空、只取首批 | `pagination_test.dart` ›「显式刷新：首批重建、作废旧后续页、不混合新旧分页」「显式刷新期间旧页响应到达」 |
| 切换上下文后旧响应返回 | `_epoch` 世代比较；`changeQuery` 递增世代 | `pagination_test.dart` ›「查询改变时取消未完成的加载」「加载中离开可见范围：未完成的加载被作废」；`load_coordinator_test.dart` ›「每轮读取都递增世代号，旧世代响应被丢弃」 |

### Requirement 7 放不下的单行文本自动滚动并可手动拖动查看

| Scenario | 实现位置 | 验证证据 |
|---|---|---|
| 任务名超出格子宽度 | `OverflowText`（`maxLines=1`、`softWrap=false`、`autoScroll` Timer 推进、`OverflowEdgeFade`） | `overflow_text_test.dart` ›「宽度超出：保持单行、可滚动、并给出贴边提示」 |
| 任务条上的名字完整可读 | 组件尺寸由外层决定，内部 `SingleChildScrollView` 承载位移 | `overflow_text_test.dart` ›「拖动只移动文字自身：容器尺寸与条目宽度位置不变」 |
| 拖动后内容完整可读 | `_tick` 一直推进到 `maxScrollExtent`；末尾停顿后回卷 | `overflow_text_test.dart` ›「自动滚动到末尾后停顿并回卷，末尾没有任何字符被永久遮住」 |
| 未超出时不出现拖动提示 | 无溢出 → `OverflowEdgeFade` 仍保留 `ShaderMask` 但用 `BlendMode.dst`（不产生任何视觉提示，也不重挂子树）；有提示才切 `dstIn` | `overflow_text_test.dart` ›「宽度未超出：不滚动，也不出现任何「还能拖」的提示」（断言不存在 `blendMode == dstIn` 的 `ShaderMask`）；`overflow_blocks_test.dart` › 无溢出例 |
| 按住时暂停并接管 | `_onPointerDown` → `_userOwning=true`、取消 Timer；`_tick` 期间 `_autoscrollSuspended` 不推进；抬手 `_restart()` | `overflow_text_test.dart` ›「手指按住：自动滚动暂停并由该次拖动接管，抬手后恢复」 |

### Requirement 8 多行文本块以独立纵向滚动呈现且不截断

| Scenario | 实现位置 | 验证证据 |
|---|---|---|
| 长段落完整可读 | `ReadOnlyText`（`SelectableText` + `SingleChildScrollView`，不设 `maxLines`/ellipsis） | `overflow_blocks_test.dart` ›「超出可用高度时纵向可滚动到末尾，不出现省略号截断」 |
| 滚动条外观不常驻 | `Scrollbar(thumbVisibility: false, thickness: 4)` | `overflow_blocks_test.dart` ›「滚动条外观不常驻，滚动能力仍可用」 |
| 无溢出时无提示 | `_sync()` 只在 `maxScrollExtent`/`pixels` 真有余量时打开渐隐 | `overflow_blocks_test.dart` ›「没有溢出时不出现任何「还能滚」的提示」「溢出时贴边渐隐按需出现且到端即撤」 |

### Requirement 9 堆叠超出的内容可纵向拖动查看

| Scenario | 实现位置 | 验证证据 |
|---|---|---|
| 某一周任务堆叠超出 | `OverflowStack`（`ClampingScrollPhysics` 触摸按住上下拖动） | `overflow_blocks_test.dart` ›「超出容器高度时可以上下来回拖动，拖到底能看到全部条目」 |
| 提示按需出现 | `_sync()` 每帧按 `pixels` 与两端比较 | `overflow_blocks_test.dart` ›「提示按需出现：到一端后该侧提示撤销」 |
| 无溢出时不强制可滑动 | `maxScrollExtent == 0` → 无渐隐，内容按内容撑开 | `overflow_blocks_test.dart` ›「无溢出时不强制可滑动，也不出现拖动提示」 |
| 主页板块条目超出 | 同一 `OverflowStack`，页面能力范围内复用 | `overflow_blocks_test.dart` › 同前（板块与周视图共用同一实现） |
| 月格摘要例外 | **不**由本层实现：月格用「最多 3 行 + 省略号」属 `frontend--field-calendar`；本层不提供格内滚动，也未把例外扩展到主页板块 | `design_language_coverage_test.dart` › R9-S5（显式声明例外归属，未在通用容器上加分支） |

### Requirement 10 两个拖动方向各有所指

| Scenario | 实现位置 | 验证证据 |
|---|---|---|
| 两种情形同时出现 | `OverflowStack`（纵向）+ 内含 `OverflowText`（横向），两个独立滚动轴 | `gesture_and_frame_test.dart` ›「可纵向拖动容器里的单行文本：竖着拖看条目、横着拖看全名」 |
| 斜向手势只触发一边 | `resolveDragIntent` 用主位移方向判定；`OverflowText` 的横向 ScrollView 只注册 `HorizontalDragGestureRecognizer` | `gesture_and_frame_test.dart` ›「主位移方向决定归谁」；`overflow_text_test.dart` › 横拖只改 `scrollController.offset` |
| 轻点仍算点击 | `kSwipeSlop == kTouchSlop`；未超过阈值的接触由 Tap 识别器胜出 | `overflow_text_test.dart` ›「轻点仍算点击：位移未超过阈值时不被拖动吞掉」「位移超过阈值后抬手不再触发点击」 |

### Requirement 11 拖动手势在各处一致

| Scenario | 实现位置 | 验证证据 |
|---|---|---|
| 两处手势一致 | 单行溢出只有 `OverflowText` 一个实现（barrel 唯一出口），提示形态由 `OverflowHint` 统一 | `design_language_coverage_test.dart` › R11-S1（两处参数逐一相等） |
| 不同情形不强行同款提示 | 单行 `edgeFadeOnDemand`（横向）、堆叠 `iconOnDemand`（纵向）可分别选择；无溢出时两者都退化为 `none` | `overflow_blocks_test.dart` › 无溢出/有溢出两例；`design_language_coverage_test.dart` › R11-S2 |

### Requirement 12 提示不得依赖颜色单独表意

| Scenario | 实现位置 | 验证证据 |
|---|---|---|
| 提示可被非色觉方式识别 | `OverflowEdgeFade` 用 `ShaderMask` 做**形状/明度**渐隐，`iconOnDemand` 另加 `PaperGlyph.overflowVertical/Horizontal` 图标；`TaskStatusChip` 强制显示完整状态名称 | `overflow_blocks_test.dart` ›「渐隐是形状/明度变化，可另加图标」；`paper_components_test.dart` ›「四种状态都显示完整名称」 |

### Requirement 13 日期与星期的显示格式统一

| Scenario | 实现位置 | 验证证据 |
|---|---|---|
| 日粒度格式 | `AppDate.day`（`YYYY.MM.DD 周X`）、`AppDate.weekdayLabel` | `app_theme_test.dart` ›「日粒度 YYYY.MM.DD 周X，星期按真实日期计算」（含规格示例 2026.09.01 周二）、「不并存连字符或缺星期的第二套写法」 |
| 月粒度格式 | `AppDate.month`（`YYYY.MM`） | `app_theme_test.dart` ›「月粒度 YYYY.MM」 |

### Requirement 14 分页列表按视口可见需求加载

| Scenario | 实现位置 | 验证证据 |
|---|---|---|
| 按可见需求加载 | `PagedListView._evaluateViewport`（`remaining <= prefetchDistance` 才请求）+ `_evaluateViewport` 首帧后判定 | `pagination_test.dart` ›「首屏填满且未滚动到需要更多数据时不请求下一页」 |
| 滚动到需要更多数据 | 同上 + `PagedListController.loadMore` 追加不重置 | `pagination_test.dart` ›「滚动到已加载数据末尾附近：请求下一页并追加」 |
| 页面不可见时不请求 | `PagedListController.setVisible` + `_shouldLoadMore` 守卫 + `PagedListView.isVisible` | `pagination_test.dart` ›「页面不可见时不请求，也不呈现加载动画」 |
| 查询改变时取消 | `changeQuery` 递增 `_epoch` 并清空；`_loadPage` 世代比较后直接 return | `pagination_test.dart` ›「查询改变时取消未完成的加载，其结果不写入当前列表」 |
| 重新进入复用 | `loadInitialIfNeeded` 的 `_initialLoaded` 守卫 | `pagination_test.dart` ›「首屏只请求一次，重复进入复用已加载数据」 |
| 加载失败可重试 | `retry()` 清错误后重取；失败分支不改 `_hasMore` | `pagination_test.dart` ›「加载失败可重试：已加载内容保持，不显示为已到末尾」「下一页失败：已加载内容保持且提供重试」 |
| 已到末尾 | `PageResult.hasMore` 由后端显式给出，不以条数猜 | `pagination_test.dart` ›「已到末尾：不再请求，也不重复呈现加载中」（`PaperListFooter` 显示「没有更多了」） |
| 空列表 | `isEmpty == _initialLoaded && items.isEmpty` → `AsyncRegion(empty)` | `pagination_test.dart` ›「空列表：呈现空状态，不呈现加载中，也不填充占位条目」 |
| 切回续上 | `didUpdateWidget` 中 `isVisible` 变 true 只调 `loadInitialIfNeeded`（已有数据即 no-op） | `pagination_test.dart` ›「切回该页：从已加载状态继续，不回到第一页」 |

### Requirement 15 任务的着色统一为低饱和半透明

| Scenario | 实现位置 | 验证证据 |
|---|---|---|
| 任务条不再整片实心 | `AppColors.taskTint` = `Color.alphaBlend(role.withValues(alpha: 0.60), surface)` | `app_theme_test.dart` ›「四状态各自的色板角色与不透明度 0.60」「不是高饱和实心色块」 |
| 同一状态各处一致 | `TaskColor.tint/ink/border` 是唯一入口，`AppColors` 实现 `TaskColors`，日历画布不持 `BuildContext` 也能用同一算法 | `app_theme_test.dart` ›「TaskColor 与 AppColors 共用同一算法」；`design_language_coverage_test.dart` › R15-S2（浅/深两套色板） |
| 叠加处仍可分辨 | `AppColors.taskBorder = ink` + `AppStroke.hair = 1`；`TaskStatusChip` 另加 0.35 alpha 细轮廓 | `app_theme_test.dart` ›「Scenario 叠加处仍可分辨」；`paper_components_test.dart` › 标签装饰断言 |

### standard--frontend-visual-style（本 owner 同时负责）

| Requirement | 实现位置 | 验证证据 |
|---|---|---|
| 两端共用视觉语言并适应各自操作环境 | `AppTheme.light/dark` 同源色板与字级；`AppSpace.adminWork=24` 供管理端工作区 | `app_theme_test.dart` › 主题构图/字级两例 |
| 浅色与深色主题使用同一组语义角色 | `AppColors.light/dark` 同角色名；`AppTheme.colors(context)`；主题切换不改业务状态 | `app_theme_test.dart` ›「深浅主题的角色一一对应」「两主题的角色取值随主题切换而不是另生成第三套」；`gesture_and_frame_test.dart` ›「主题切换只更新视觉，不重置页面状态与滚动位置」 |
| 以温暖中性色和柔和粉彩建立色彩层级 | `AppPalette` 11 个角色 + `ColorScheme` 全量映射（`surfaceTint: transparent`，不用默认种子色） | `app_theme_test.dart` ›「浅色色板与规格基线逐值一致」「深色色板与规格基线逐值一致」 |
| 轮廓层级用于建立重点而不围住全部数据 | `AppStroke.hair=1` / `strong=2`；`AppColors.hairline = ink@0.18` 用于普通分隔；`PaperCard.emphasized` 只给重点容器 | `paper_components_test.dart` ›「内容表面、圆角 20；重点容器用 2 像素主文字色轮廓」 |
| 员工端页眉与纸面自然衔接并以操作图标为主 | `AppBarTheme(backgroundColor: paper, elevation: 0, scrolledUnderElevation: 0)`；`PageHeader` 用 `Material(color: paper, elevation: 0)` | `app_theme_test.dart` ›「主题带出内嵌中文字体与纸面底色」；`gesture_and_frame_test.dart` ›「页眉与正文共用纸面底色，无分割线与投影」 |
| 字体具有中文层次并优先保证信息可读 | `AppThemeFont.family = 'NotoSansSC'`（pubspec 内嵌）+ `AppTextStyles` 五档 + `applyTo` 映射到 `TextTheme` | `app_theme_test.dart` ›「字号/字重/行高逐档与规格一致」「两主题的字级完全相同」；`paper_components_test.dart` ›「放大字体后按钮与标签仍可辨识」 |
| 图标采用同一系列的手绘轮廓语言 | `PaperGlyph` 33 个图形全部由 Dart 路径绘制（`PaperIconPainter`，24 单位栅格、`AppStroke.glyphStroke`、粉彩填色来自主题角色） | `paper_components_test.dart` ›「全部图形可绘制且尺寸一致」「粉彩填色为同一系列角色」 |
| 组件状态在轻松外观下仍清晰且一致 | `PaperButton`（按压/焦点/禁用/提交中）、`PaperIconButton`（悬停/按压/焦点/禁用）、`PaperTextField`（聚焦 2px、错误文字）、`PaperForm`（校验聚焦 + 文字汇总） | `paper_components_test.dart` › 按钮四例 + 表单三例 |
| 任务着色沿用既有低饱和半透明约定 | 同 Requirement 15 | 同上 |
| 圆角与间距使用有限的统一档位 | `AppSpace` 6 档 + 3 个语义间距、`AppRadius` 3 档 + `pillOf(height)`、`AppIconSize` 2 档 | `app_theme_test.dart` ›「间距 / 圆角 / 轮廓 / 图标」「文字动作按钮为胶囊：圆角随高度取一半」 |
| 名单编辑区使用统一三横线把手与圆形叉号 | `PaperGlyph.dragHandle`（三横线）+ `PaperGlyph.remove`（圆形 X）+ `ReorderHandle`（`semanticLabel` 默认「拖动排序」、命中 44、悬停/按压/焦点/禁用） | `paper_components_test.dart` ›「图标动作有准确无障碍名称与命中范围」；`gesture_and_frame_test.dart` › 把手三例；`design_language_coverage_test.dart` › R4-S1 |
| 柔和配色不得牺牲文字与操作辨识 | `taskInk = ink`；`AppColors.focus`；对比度单测覆盖 4.5:1 | `app_theme_test.dart` ›「文字在最终底色上保持足够对比（WCAG 4.5:1）」「次要文字与墨色在各自纸面/内容面上达到 4.5:1」 |
| 视觉资源随产物分发并保持统一维护 | 图标为代码绘制、字体走 pubspec 内嵌（无外部请求）；色板/字级/尺寸只在 `core/theme` 定义，页面经 `AppTheme.colors/text` 引用 | `app_theme_test.dart` ›「主题带出内嵌中文字体与纸面底色」（`fontFamily == NotoSansSC`，无外部依赖） |

## 3. 内部集成的真实接入（不是孤立工具类）

- `PullToRefresh` 被 `FieldPageFrame` 持为唯一刷新容器；`RefreshController` 由页面注入即可让「数据区重试」「辅助技术刷新」「下拉手势」走同一条 `onRefresh`。
- `LoadCoordinator` 通过 `LoadScope` 下发给子区域，页面按 key 读数；`describeLoadError` 把 `LoadTimeout`/`LoadCancelled` 转成可读中文，避免页面各写一套错误文案。
- `PagedListView` 直接消费 `PagedListController`，并把 `isVisible` 接到 `FieldPageFrame` 的可见性语义（`TickerMode` + `AppLifecycleState`）。
- `OverflowText`/`OverflowStack`/`ReadOnlyText` 共用 `OverflowEdgeFade`，提示策略只有一处实现。
- `ReorderHandle` 的 `DragHandleClaim` 是应用级单例，`PullToRefresh` 与 `OverflowText` 都在识别阶段读取它，所以把手拖动不会漏到刷新或文字拖动。

## 4. 未完成 / 外部依赖

1. **真实后端联调未完成**：当前业务 OpenAPI 为空（Q-96）。本层只定义可注入的数据边界（`PageLoader`、`LoadRequest.load`、页面自有视图数据），**没有**任何端点、DTO 或序列化；未连接适配器时必须由页面真实报 `BackendUnavailable`。测试替身只存在于 `test/`，生产路径无回退。
2. **真实设备/浏览器证据**（`standard--frontend-visual-style` 的样例验收：两主题并排检查、字缩放、小屏、桌面管理端密度）仍由父在集成阶段补齐；本 owner 只提供可复现的控件测试。
3. **管理端鼠标/键盘长文本阅读**：`ReadOnlyText` 已支持选择 + 滚轮/键盘滚动 + 悬停显形滚动条，但 `frontend--admin-shell` 的 Scenario 由该 owner 在自己的页面里接入并验收。
4. **月视图日期格例外**（Requirement 9 的例外）由 `frontend--field-calendar` 实现；本层未在通用容器上加月格分支，避免把例外扩散。
5. **shell 现可用**（早期曾被工作区 ACL 挡住，已由父修正为 danger-full-access 并重启运行时）：
   本范围现在由本 agent 自行执行 `self_check.py` 验证；第 7 轮结果见 §5。
6. **`Semantics` 无 `onRefresh`（第 2 轮发现）**：等价刷新语义改走 `customSemanticsActions`。若后续 Flutter 版本补上标准 refresh 动作，应改回标准动作（`pull_to_refresh.dart` 一处），测试同步调整。
7. **`customSemanticsActions` 的中文标签**「刷新本页数据」目前是常量 `refreshSemanticsAction`。若产品要求与其他无障碍文案统一措辞，改这一个常量即可（不影响签名）。

## 5. 验证命令与真实结果（第 7 轮，最终）

```powershell
# cwd = E:\AI\pandora-actions
python .cache/frontend-implementation/self_check.py frontend--design-language
#   → exit 0
#   analyze: No issues found!
#   test   : +212: All tests passed!
#   run_id : e0ee9c457c1f455e936edf1fc35fc2b8（36 源文件哈希运行前后一致）
#   result : .cache/frontend-implementation/self-check/frontend--design-language/result.json
#   日志   : .cache/frontend-implementation/self-check/frontend--design-language/{analyze,test}.log
```

`self_check.py` 覆盖的 4 个目标（`lib/core/ui`、`lib/core/theme`、`test/core/ui`、`test/core/theme`）
全部包含在本轮结果内；`analyze` 与 `test` 均为 exit 0。

**新纳入回归**：`test/core/ui/refresh_interaction_regression_test.dart`
（点击+滚动保真、真实 `TextField` 草稿 State 保留、鼠标/取消不刷新）。

**历史说明（第 5 轮）**：没有删除任何场景，也没有把断言改宽到失去意义 ——
`切回该页` 这类原本断言「恰好 2 页」的用例改成断言规格真正要求的行为
（不重复请求已加载页 + 已加载内容不重置），并新增「滚到最底到末页即停」覆盖「末页显式终止」。
R7–R10 修的是测试自身缺陷（动画未推完、settle 遇持续动画、计时器泄漏、指针落在已卸载对象）。

## Pending decisions（歧义记录，已报父；不阻塞继续实现）

1. **Q-94 本人角色编辑边界**：`frontend--field-profile` 的字段可写范围未定。本层只提供「校验失败有明确文字 + 字段定位」的统一能力，不预设哪些字段可写。
2. **Q-95 AI 手动生成/失败重试**：本层未提供任何「重新生成」入口组件；`AsyncRegion.failed.onRetry` 只用于**读取**失败恢复，AI 生成失败反馈归 `frontend--field-ai` 页面文案。
3. **`TaskStatus` 与后端字面量的最终对应**：`TaskStatus.tryParse` 目前宽松接受 `pendingReview / pending_review / PENDING_REVIEW / 待审核` 等写法，未知值返回 `null` 而不猜测。若后端派生的枚举名不同，应改这一处（不影响页面）。
4. **「拖动到哪算到底」的判定容差**：本层统一用 0.5 逻辑像素容差。若验收要求以整像素判定，改 `paper_overflow_text.dart`/`paper_overflow_stack.dart`/`paper_read_only_text.dart` 三处常量。
5. **下拉刷新触发阈值 72 与框架 `kTouchSlop` 的关系**：阈值由本层唯一定义，页面不得覆写；`PullToRefresh.triggerOffset` 仍可注入，仅用于测试与特殊容器，生产页面不应传值。
6. **（第 7 轮复核提出，待父决定，非阻塞）触控板双指下拉不会触发刷新**：现实现只认
   `PointerDown/Move/Up`；触控板双指是 `PointerPanZoom*`，鼠标被显式排除以保护选字。
   员工端以手指下拉为主，若 Web/桌面也要求触控板可刷新，需另接 `PointerPanZoom`
   或在契约中明确「仅手指手势 + 语义动作/数据区重试」。
7. **（第 7 轮复核提出，非阻塞）拉起初段未减 `kSwipeSlop`**：`_onPointerMove` 用累计
   `delta.dy` 作为位移，跨过阈值的那一刻指示器会从 0 跳到约 18px（slop），
   触发点因此是「总位移 72」而非「扣除 slop 后 72」。属观感细节，不影响阈值语义与测试。

## 6. 变更影响面

- 新增文件全部位于 `pandora_actions/lib/core/ui/`、`pandora_actions/lib/core/theme/`、`pandora_actions/test/core/ui/`、`pandora_actions/test/core/theme/` —— 未触碰他人文件。
- `lib/core/theme/app_theme.dart` 已由占位实现替换为完整主题（**同名 API 保留**：`AppTheme.fontFamily`、`AppTheme.light()`、`AppTheme.dark()`），`field_app.dart` / `admin_app.dart` 无需改动即可继续编译；`entrypoints_test.dart` 依赖的 `AppTheme.fontFamily` 与 `bodyMedium.fontFamily` 仍然成立。
- 未修改 `pubspec.yaml`（无新依赖）、未修改 `openspec/specs/**`、未修改任何 `field_*` / `admin_*` 页面、未执行 git 操作。
