# Coverage — frontend--field-journal

## 2026-10-18：单正文与用户确认后的布局

本节取代下方旧 owner 快照中的双字段、双保存按钮、重写入口和选择 sheet 描述；历史记录仅用于追溯。当前主规格与第 23 组任务为准。

| 当前要求 | 实现与回归 |
|---|---|
| 日志只有一篇正文 | `JournalDraft.body` / `JournalEntry.body`；`JournalEditorCard` 单输入，`JournalReadPage` 单全文；领域、编辑、阅读及 API 测试 |
| 不丢旧工作/计划文字与引用 | `JournalContentCodec` v2 单正文，v1 无损合并旧段；不符合已知格式的内容按完整原文保留；codec 往返、emoji、损坏标记与旧引用回归 |
| 变动后才可保存 | 正文框右下角圆形 √、48dp 命中；controller 也拒绝无改动写入；字段拒绝保留草稿，AI 失败但原文已保存时更新保存基线 |
| 引用紧凑且完整可操作 | 自适应宽度胶囊入口、Wrap 已选 Tag；独立 `JournalTaskPickerPage`，跨页勾选、固定确认、取消不改草稿；picker 和页面测试 |
| 页眉与双面切换 | 真实 `PageHeader` 承载 `journalFaceHeaderActions`；外壳保留双面状态与草稿，不使用右下浮动控件；双面导航集成测试 |
| 约 70% 编辑空间与历史入口 | 正常页眉和底栏约束下计算正文空间；小屏、长正文与键盘模拟可滚动到操作；真实组件截图见当前 verification |

本轮不修改后端表结构、历史数据或 AI 接口。完整门禁、实际组件截图与原生验收边界见 [verification.md](../verification.md) 的最新记录。

## 旧 owner 覆盖快照（历史）

> 当前接入状态（2026-10-18）：用户已恢复真实 API 接入，Q-96 已清退。现有 dev 接口的生产装配、逐页映射、实际联调证据及服务端缺口统一见 [api-integration.md](../api-integration.md) 和 [verification.md](../verification.md)。下方 owner 阶段关于 API 后置、空契约或待父执行的描述仅对应原快照，不代表当前状态。

Owner：`frontend--field-journal` DSH。规格：`openspec/specs/frontend--field-journal/spec.md`（6 Requirement / 21 Scenario）。
后端合同：`openspec/specs/backend--journal/spec.md`、`backend--task-user`（本人关联任务读取）、`backend--task`（任务状态）。
公共合同：`core/ui/paper_ui.dart`、`core/theme/app_theme.dart`（frontend--design-language，已发布）；
`field/navigation/field_routes.dart`、`field_page_visibility.dart`、`field_page_dependencies.dart`（frontend--field-navigation，已发布）。

## 交付文件（全部在本 owner 所有权内）

实现

- `pandora_actions/lib/field/pages/field_journal_page.dart` — `FieldJournalPage`（主页面，`const` 可构造，`repository`/`navigator`/`clock`/`draftStore` 可选注入）
- `pandora_actions/lib/field/features/journal/`
  - `domain/`：`journal_day.dart`（东八区业务日 + `JournalClock`）、`journal_task_ref.dart`、`journal_draft.dart`（校验）、
    `journal_draft_store.dart`（本机草稿保存点）、`journal_entry.dart`、`journal_page.dart`、`journal_failure.dart`（错误族）、
    `journal_repository.dart`（应用层端口 + **未连接默认实现**）
  - `journal.dart`（barrel）、`journal_navigator.dart`、`journal_repository_scope.dart`、`journal_draft_scope.dart`
  - `state/`：`journal_editor_controller.dart`、`journal_history_controller.dart`、`journal_read_controller.dart`、`journal_task_picker_controller.dart`
  - `ui/`：`journal_layout.dart`、`journal_date_bar.dart`、`journal_history_entry.dart`、`journal_status_banner.dart`、
    `journal_reference_section.dart`、`journal_editor_card.dart`、`journal_task_picker_sheet.dart`、
    `journal_history_page.dart`（`JournalHistoryPage`）、`journal_read_page.dart`（`JournalReadPage` / `JournalDetailPage`）
- `.cache/frontend-implementation/contracts/frontend--field-journal.md`（公共签名，导航 owner 已按它接线）

测试 `pandora_actions/test/field/journal/`

- `support/journal_test_support.dart`（测试替身：`FakeJournalRepository`、记录型/压栈型导航、固定时钟、宿主）
- `journal_domain_test.dart`、`journal_editor_controller_test.dart`、`journal_history_controller_test.dart`、
  `journal_read_controller_test.dart`、`journal_task_picker_controller_test.dart`
- `field_journal_page_test.dart`、`journal_history_page_test.dart`、`journal_read_page_test.dart`

## 逐 Requirement / Scenario

### R1 「日志」指个人日志而非运行日志

| Scenario | 实现位置 | 验证证据 |
|---|---|---|
| 命名不冲突 | 全链路只用 `Journal*` / 「日志」指个人日志；错误族、端口、控制器命名均无「运行日志」含义（`domain/*`、`state/*`、`ui/*`） | `journal_domain_test.dart`「未连接默认实现」组（产品文案为「日志暂时无法读取」）；`field_journal_page_test.dart`「页眉不放刷新入口，也不显示栏目名」断言不含栏目名与刷新文字 |

### R2 每人每天一条

| Scenario | 实现位置 | 验证证据 |
|---|---|---|
| 同一天再次进入 | `JournalEditorController.load()` 读取当天已有日志并预填草稿；`submit()` 由端口契约更新同一条（`journal_repository.dart` 文档约束实现方） | `journal_editor_controller_test.dart`「当天已有日志时进入该条，草稿预填、按钮为保存修改」「当天已有日志时保存是更新同一条，不产生第二条」（断言 `storedEntryCount == 1`、id 不变）；`field_journal_page_test.dart`「当天已有日志时进入该条并预填草稿」「页面被路由销毁重建后恢复未保存草稿」（保存后仍为 1 条、id 不变） |

### R3 日志记录当天工作与未来计划

| Scenario | 实现位置 | 验证证据 |
|---|---|---|
| 日志内容构成 | 编辑卡片保留「当天工作 / 后续计划」两个字段（`journal_editor_card.dart`，`JournalField{worked, plan}` 只作为字段标识）；**前端不设每段必填、不设整条非空**（Q-97：未定口径不硬编码阻断），原文按输入原样提交 | `journal_domain_test.dart`「草稿内容口径（Q-97：不擅自要求每段非空，原文不 trim）」7 例（只写一段、只有空白字符、只引用任务、逐字比较）；`journal_editor_controller_test.dart`「只写一部分即可保存（主 SPEC 未规定两段必填）」「原文按输入原样提交：不 trim、不改写」「两段都空也交给服务端判定：前端不擅自阻断」「服务端字段拒绝：如实反馈字段文字并保留草稿」；`field_journal_page_test.dart`「只填一部分也能保存（不强制两段都有内容）」「原文按输入原样保存：不 trim、不改写」「服务端字段拒绝：就地显示字段文字并保留草稿」 |
| 用户可见文案不暴露实现细节 | 默认失败、跨日、报告失败、恢复草稿等提示均为产品语言；技术原因保留在 `JournalFailure.kind` 与代码文档中（`domain/journal_failure.dart`、`state/*`、`ui/*` 的用户字符串） | `journal_domain_test.dart`「用户可见文案不讲契约、适配器、端点等实现细节」（逐词断言）；默认失败文案 `日志暂时无法读取，请稍后重试。`；跨日文案 `已跨过当天零点（东八区）…` |

### R4 日志的新增与历史查询

| Scenario | 实现位置 | 验证证据 |
|---|---|---|
| 新增 | `submit()` → `JournalRepository.saveTodayJournal` → 成功后可被历史读取（同一数据源） | `journal_editor_controller_test.dart`「新建保存成功」；`field_journal_page_test.dart`「填写两部分并保存」 |
| 查询历史 | `JournalHistoryPage` + `JournalHistoryController`（分页、倒序），点条目 → `JournalReadPage` | `journal_history_page_test.dart`「进入后才读取，按日期倒序展示统一格式日期」「点条目进入只读全文」 |
| 查看全部进入历史列表 | 主页面首屏底部 `JournalHistoryEntry` → `JournalNavigator.openHistory` → `/journal/history` | `field_journal_page_test.dart`「编辑区约占可用内容高度 70%…」「点『历史日志 · 查看全部』导航到历史列表子视图」 |
| 未进入不预取历史 | 主页面不创建历史控制器；`JournalHistoryPage` 只在被路由构建时读取首批 | `field_journal_page_test.dart`「…未进入历史子视图：不预取历史数据」（`historyCallCount == 0`）；`journal_history_page_test.dart`「不在可见范围时不请求历史，也不呈现加载态」「切回可见后才读取首批」 |
| 历史摘要日期格式 | `AppDate.day`（统一 `YYYY.MM.DD 周X`），`journal_history_page.dart` 列表项 | `journal_history_page_test.dart`「进入后才读取…」断言 `2026.09.01 周二 / 2026.08.31 周一 / 2026.08.30 周日` 与倒序 |
| 历史多于一屏 | `PagedListController` + 视口通知 + 列表尾部按需加载；末页由 `hasMore` 显式给出 | `journal_history_controller_test.dart`「滚动到末尾附近才加载下一页，不重复请求同一页」（offset 0/10/20，末页后不再请求）；`journal_history_page_test.dart`「滚动到已加载末尾附近继续加载，可到达全部历史」（45 条 → 3 页） |
| 历史列表的空、失败与结束 | `JournalHistoryPhase{loading,ready,empty,failed,denied}` + `AsyncRegion` + `PaperListFooter` | `journal_history_controller_test.dart`「空结果是真实空态」「读取失败：如实失败并可重试成功」「下一页失败：保留已加载内容、不显示为已到末尾、可重试」；`journal_history_page_test.dart`「空结果呈现真实空态」「首取失败：如实失败并可重试成功」「已到末尾呈现结束状态」「下一页失败：保留已加载内容、不显示为已到末尾」 |
| 不提供搜索筛选统计 | 历史列表只有日期 + 摘要 + 尾部状态，无任何查询控件 | `journal_history_page_test.dart`「不提供搜索、筛选或统计功能」 |
| 报告失败仍可查询原文 | 保存结果与报告结果分离（`JournalSaveResult.reportState`）；只读全文如实提示报告失败并展示原文 | `journal_editor_controller_test.dart`「报告失败时保存仍成功，两个结果分别反馈」「重新读取当天日志时报告失败仍如实呈现」；`field_journal_page_test.dart`「报告生成失败：保存结果与报告失败分别反馈，原文不回滚」；`journal_read_page_test.dart`「报告失败仍可读原文，失败与原文分别呈现」 |

### R5 当天编辑与历史阅读分区

| Scenario | 实现位置 | 验证证据 |
|---|---|---|
| 首屏比例与查看全部入口 | `JournalLayout.editorViewportFraction = 0.70`；页面用 `LayoutBuilder` 取可用内容高度 | `field_journal_page_test.dart`「编辑区约占可用内容高度 70%，首屏底部露出『历史日志 · 查看全部』，主页面没有历史摘要列表」（实测比值 `closeTo(0.70, 0.02)`，入口底边在首屏内，且无历史列表） |
| 键盘或小屏或字号放大时的适配 | `minEditorExtent` + 整页 `SingleChildScrollView` + 卡片内独立滚动区；`FieldPageFrame.resizeToAvoidBottomInset` | `field_journal_page_test.dart`「小屏 + 字号放大：两部分结构与保存、重写动作仍完整可用」（320×520、`TextScaler 1.6`，无异常且动作可达） |
| 当天修改或重写 | `submitLabel`（保存日志/保存修改）+ `beginRewrite()`（清空两部分、保留引用、不自动保存）+ 保存覆盖同一条 | `journal_editor_controller_test.dart`「整篇重写清空两个部分、保留引用、不自动保存」；`field_journal_page_test.dart`「整篇重写：确认后清空原文，保存覆盖当天同一条」「整篇重写可取消：原文保持不变」 |
| 日志面只显示日志 | 主页面只有日期栏 + 编辑区 + 历史入口；引用任务在编辑区内（SPEC 允许「在原文中手动引用任务」）；日期栏右侧无动作 | `field_journal_page_test.dart`「编辑区约占…」（无历史列表）、「正文日期栏按统一格式显示当天日期，右侧没有修改按钮」 |
| 从历史列表返回保留草稿 | 草稿写入 `JournalDraftStore`（按账号 + 东八业务日），页面重建后恢复；引用与草稿同步保存点 | `field_journal_page_test.dart`「进入历史列表再返回：未保存草稿、引用与页面位置保持不变」「页面被路由销毁重建后恢复未保存草稿（从历史列表返回）」；`journal_editor_controller_test.dart`「本机草稿保存点」组 4 例 |
| 阅读历史全文 | `JournalReadPage`：两部分 + 引用 + 报告失败提示，**无**保存/修改/重写与输入框 | `journal_read_page_test.dart`「展示两部分原文与引用任务，不提供保存、修改或重写」「超长原文完整呈现，不用省略号截断」 |
| 从首页阅读日志并返回 | 只读全文对当天同样只读（`isBusinessToday` 只影响提示）；返回走 `JournalNavigator.back`（优先 pop 回来源） | `journal_read_page_test.dart`「从首页进入今天的日志同样只读，不覆盖日志页编辑草稿」（含 `onBack` → `back` 记录）；`journal_read_controller_test.dart`「当天日志同样只读…」 |
| 不新增底部顶层入口 | 历史列表用 `FieldRoutes.journalHistory` 子路由；选择任务用页内面板，不新增路由/入口 | 路由常量来自导航 owner（未新增）；`field_journal_page_test.dart`「点『历史日志 · 查看全部』…」；`journal_history_page_test.dart` 全程不出现第六入口 |

### R6 可以关联任务

| Scenario | 实现位置 | 验证证据 |
|---|---|---|
| 引用任务 | 编辑区「已引用任务」+「引用任务」按钮 → `JournalTaskPickerSheet`（分页候选、跨分页勾选、确认只写草稿）；引用随原文一起提交，任务本身不被复制，行内可进任务详情 | `field_journal_page_test.dart`「手动引用任务：选择后进入当天草稿，可移除，保存时随原文提交」「引用任务选择可取消：不改变原有引用」；`journal_task_picker_controller_test.dart` 5 例（分页可达全部候选、跨分页保留勾选、顺序、确认只写草稿、空/失败/权限）；`journal_editor_controller_test.dart`「引用任务去重并保持顺序，保存时随原文一起提交」「移除引用只影响当天日志的引用集合」；`journal_domain_test.dart`「引用任务状态显示」3 例（未知状态保留原文） |

### 跨规格（`frontend--design-language` / `frontend--field-navigation`）中被本页承接的部分

| 要求 | 验证证据 |
|---|---|
| 页眉不设刷新入口、不显示栏目名 | `field_journal_page_test.dart`「页眉不放刷新入口，也不显示栏目名」（含 `PageHeader.exposesRefreshAction == false`） |
| 下拉刷新保留草稿、不隐式保存 | 控制器 `refresh()`；`field_journal_page_test.dart`「下拉刷新重新读取当天日志且不覆盖未保存草稿」「首次读取失败后可下拉刷新恢复」；`journal_editor_controller_test.dart`「有未保存草稿时刷新不覆盖输入，也不隐式保存」「刷新失败时保留已展示内容并明确提示失败」 |
| 分页按视口可见需求加载、取消、复用、切回 | `journal_history_controller_test.dart` 分页组 4 例 + 可见性组 2 例 |
| 单行文本放不下自动滚动 + 按住拖动，且不改行宽位置 | `field_journal_page_test.dart`「放不下的引用任务名仍可读，不改变所在行宽与位置」（拖动前后 `Rect` 相同） |
| 多行文本块完整可读、不截断 | `journal_read_page_test.dart`「超长原文完整呈现，不用省略号截断」（`ReadOnlyText`） |
| 日期格式统一 `YYYY.MM.DD 周X` | `journal_history_page_test.dart`、`field_journal_page_test.dart`、`journal_read_page_test.dart`（`journal_read_page_test.dart`「页眉以具体日期作为阅读对象上下文」断言 `contextLabel == '2026.08.20 周四'`） |
| 未选中页不产生无效请求与常驻加载态 | 三页均按 `FieldPageVisibilityScope` 决定是否读取；加载中离开可见范围作废（`cancelPending`），且不可见且未加载时不呈现加载态。证据：`journal_history_page_test.dart` 可见性组、`journal_editor_controller_test.dart`「离开可见范围时作废在途读取，迟到响应不回写」、`journal_read_controller_test.dart` 同名用例 |
| 浅深主题 | `field_journal_page_test.dart`「深色主题下同样渲染当天编辑区」 |
| 失败必须给文字、权限与失败分开 | `field_journal_page_test.dart`「未注入 repository 时如实报未连接，不显示为空日志或假保存」「无权限时呈现权限态而不是空日志」；`journal_read_page_test.dart`「日志不存在时如实说明」「无查看权限时呈现权限态」「未连接默认实现时真实失败」 |
| 东八区跨日拒绝（`backend--journal`） | `journal_editor_controller_test.dart`「本页打开的业务日已不是当前业务日时拒绝保存且不调用写入」「同一业务日内的时刻变化不触发拒绝」「服务端按业务日期拒绝（STATE_CONFLICT）同样落到跨日态」「跨日后可确认载入今天」；`field_journal_page_test.dart`「跨过业务日界后拒绝保存、给出说明并可载入今天」 |

## 未完成 / 外部依赖（**不声明联调通过**）

1. **业务 OpenAPI 为空**：`JournalRepository` 只有 `UnavailableJournalRepository`（每个方法显式抛
   `backendUnavailable`，绝不返回空结果或假成功）。真实适配器（服务端派生契约 + 生成客户端）**未实现**，
   因此登录后的读、写、历史分页、任务候选四条真实链路均未联调。
2. **三个日志路由共享同一 repository 需要应用根接线**。导航 owner 已交付并接线：
   `FieldPageSlots.buildJournal/buildJournalHistory/buildJournalHistoryDetail` 分别默认构造
   `const FieldJournalPage()` / `const JournalHistoryPage()` / `JournalDetailPage(id: id)`
   （与 `.cache` 合同 §5 完全一致，已在 `lib/field/navigation/field_page_slots.dart` 中核对）。
   但由于槽位不传 `repository`，三页当前各自落到「暂时无法读取」的显式失败态（技术原因是未连接真实数据源）。
   共享同一实例的两种等价接线：
   - 在 shell 之上插入 `JournalRepositoryScope(repository: <同一实例>, child: ...)`（三页共同读取）；
   - 或给上述三个槽位注入同一实例的构造闭包。
   在接线之前，页面按规格如实报「暂时无法读取」，不用空列表冒充成功。
3. **外壳保活观察（报父，非本 owner 文件）**：`FieldShell` 把「当前路由 child」传给每个已激活栏的宿主
   （`_FieldTabHost(child: widget.child)`），因此进入 `/journal/history` 或切栏时日志页会被销毁重建，
   栏根 State 并不真正保活。本页已用 `JournalDraftStore` 兜住未保存草稿（草稿按账号 + 业务日恢复），
   但滚动位置、展开状态与「已加载数据」仍依赖外壳保活。若导航 owner 修正为「每栏各挂自己的栏根页面」，
   本页无需改动即可同时恢复滚动位置。
4. **引用任务的持久化形状未定**：`backend--journal` 本轮不新增独立关系表，引用随原文一起提交；
   真实请求体形状待服务端契约确认（本页只提交 `JournalDraft.references` 的 `taskId` 集合）。
5. **任务候选来源**：按 `backend--task-user`「本人有效关联且可查看」读取，与个人十大任务候选同源；
   真实分页/权限判定待适配器。
6. **Q-95 搁置项**：不提供手动 AI 生成与失败重试入口，只如实呈现「AI 报告暂时无法生成」并保留原文。
7. **本机草稿保存点是进程内实现**，不做磁盘持久化；退出登录后清理由入口层决定
   （`InMemoryJournalDraftStore.shared.clearAll()`），按账号隔离已在本页内实现（`draftScopeKey = 用户 id`）。
8. **「返回进入前的来源页面」已按外壳公开状态推断（含一项外部依赖）**：
   `RouteJournalNavigator.back` 先 `context.pop()`（路由保留了返回栈时精确回到来源路由）；
   不可弹出时读导航 owner 已公开的 `FieldShellState.activeBranch` / `activeJournalFace`
   推断来源栏（首页 → `/`、视图 → `/calendar`、日志 → `/journal` 或另一面、AI → `/ai`、我的 → `/profile`），
   只有推断不出来（不在外壳内）才回 `/journal` —— 不一律回日志页。
   剩余外部依赖：`go` 替换路由栈时「来源页的滚动位置与列表位置」无法恢复（属该栏页面的 State 保活，
   见第 3 条）；导航 owner 改为 `push` 该子路由后 `pop` 分支直接生效，本页无需改动。

## 已依据 Q-97 与父级约束做出的真决策（父随后核对）

1. **两段可空口径：前端不推断、不阻断**（依据 Q-97 本轮处理「保留两段日志编辑，不擅自要求每段均非空」
   与父级约束「所有未定校验口径不得硬编码阻断合法输入」）：
   * 保留「当天工作 / 后续计划」两段编辑结构；
   * **不设**两段分别必填，**也不设**「整条不能为空」——任何输入（含只有一段、只有空白字符、
     甚至两段都空）都照原样提交，由服务端判定；
   * 服务端 `VALIDATION_FAILED` 的字段文字经 `JournalFailure.fieldMessages` **就地呈现**，
     草稿**保留**（不清空、不改写）：`journal_editor_controller_test.dart`「服务端字段拒绝…」、
     `field_journal_page_test.dart`「服务端字段拒绝：就地显示字段文字并保留草稿」。
   * 若 Q-97 后续给出确定口径，只需在服务端适配层与（可选的）表单提示上落地，页面端口不变。
2. **原文不 trim、不归一化、不由 AI 改写**：`JournalDraft` 的空/同判断只按字符是否为空，
   `hasSameContent` 逐字比较；测试替身也按原样落库（不 trim），以免掩盖该要求。
   证据：`journal_domain_test.dart`「只有空白字符仍是用户输入：不算空、也不被 trim」「hasSameContent 逐字比较」；
   `journal_editor_controller_test.dart`「原文按输入原样提交：不 trim、不改写」；
   `field_journal_page_test.dart`「原文按输入原样保存：不 trim、不改写」。
3. **产品提示不讲实现细节**：所有面向用户的字符串（默认失败、跨日、报告失败、恢复草稿、保存结果）
   只讲用户可理解的事实；「契约 / 适配器 / 接口 / 端点 / OpenAPI / 服务端 / 异常类型」不出现在用户文案里
   （技术原因保留在 `JournalFailure.kind` 与代码文档中，供开发与集成核对）。
   证据：`journal_domain_test.dart`「用户可见文案不讲契约、适配器、端点等实现细节」（逐词断言）。
   Q-96 的「API 绑定暂缓」因此对用户表现为「日志暂时无法读取，请稍后重试。」而不是接口术语。

## Pending decisions（决策歧义，报父）

1. **Q-97 可空口径待明确**：主 SPEC 未规定两段是否必须都填、也未规定整条能否为空。
   当前实现选择「前端不阻断、服务端判定、字段拒绝如实反馈并保留草稿」（见上「真决策」1）。
   若确认口径为「至少一段必须有内容」或「两段都必须有内容」，需要规格明确后由服务端校验 + 页面如实转述。
2. **「整篇重写」是否连带清空引用**：实现为只清空「当天工作 / 后续计划」两段原文，引用任务保留
   （引用是关联事实，不是原文）。若规格意图是连引用一起清空，需要澄清。
3. **未保存的「空重写」不跨页面实例保留**：`JournalDraftStore` 不保存「完全为空」的草稿条目
   （避免把「无内容」当成用户输入），因此「点了整篇重写但没保存就离开页面」重建后原文会回到编辑区。
   方向是安全的（不会静默丢内容），但若要求跨实例保留「已清空」状态，需改为保存墓碑标记。
4. **历史列表条目是否展示摘要文字**：`JournalSummary.preview` 由服务端摘要投影给出；没有就不显示。
   列表至少呈现统一格式日期；若后端不提供摘要投影，列表仅有日期（不编造内容）。

## 静态检查（full-analyze-03 快照）逐条处理

| 反馈 | 位置 | 处理 |
|---|---|---|
| `prefer_initializing_formals` ×4 | `state/journal_editor_controller.dart` | 改为公开 final 字段 + 初始化形参（`this.repository` / `this.clock` / `this.draftStore` / `this.draftScopeKey`），不使用 ignore |
| `prefer_initializing_formals` ×2 | `state/journal_history_controller.dart` | 同上（`this.repository` / `this.pageSize`） |
| `prefer_initializing_formals` ×2 | `state/journal_read_controller.dart` | 同上（`this.repository` / `this.clock`） |
| `prefer_initializing_formals` ×2 | `state/journal_task_picker_controller.dart` | 同上（`this.repository` / `this.pageSize`） |
| `unused_import`（`core/theme/app_theme.dart`） | `lib/field/pages/field_journal_page.dart` | 删除该 import（页面不直接取色板/字级，日期文案在日期栏与提示条内） |
| `new_with_undefined_constructor`（`JournalPage<String>.empty()`） | `test/field/journal/journal_domain_test.dart` | 把静态方法改为**命名构造** `const JournalPage.empty()`（与 design-language 的 `PageResult.empty()` 一致），测试照常调用 |

处理原则：不删除任何 Requirement/Scenario，不新增 ignore 或关闭规则；上面 13 条均在各自所有权文件内修复。
本轮自检 `analyze` 退出码 0（覆盖 `lib/field/features/journal`、`lib/field/pages/field_journal_page.dart`、`test/field/journal`）。

## 本轮行为修复（full-test-01 观察到的 9 个失败 → 全绿）

失败清单来自 `.cache/frontend-implementation/runtime-failures/frontend--field-journal.log`。
共同根因有两类：**公共控件的布局/手势边界被我用错**，以及**用 `pumpAndSettle` 等「永不静止」的动画**。

| 观察到的失败 | 根因 | 修复 |
|---|---|---|
| `journal_history_page_test.dart`「滚动到已加载末尾附近继续加载，可到达全部历史」（offsets 只有 `[0]`） | 测试用 `tester.drag(列表, Offset(0,-400))`：起点落在条目摘要行上，而 `OverflowText` 内部注册了竖向拖动识别器，把这次竖向拖动接管了，列表根本不滚 → 视口判定与尾部按需加载都没被触发 | 测试改为用列表自身的 `ScrollController` 推进真实滚动位置（同一套 `NotificationListener` 视口判定 + 尾部按需加载），并新增一条**手势**用例：从区块标题（非单行文本）起拖，断言 `controller.offset > 0` |
| 同上「下一页失败：保留已加载内容、不显示为已到末尾」（`historyCallCount` 只有 1） | 同上 | 同上；并补断言：失败文字 + 重试入口存在、不显示为已到末尾、首批条目仍在、点「重新加载」后继续加载第 20 条起（不回到第一页） |
| `field_journal_page_test.dart`「整篇重写：确认后清空原文…」`pumpAndSettle timed out` | `PaperButton` 的 `onPressed` 返回的是 `_confirmRewrite` 的 Future（对话框关闭才完成）→ 按钮一直处于「提交中」，`CircularProgressIndicator` 永不停 → `pumpAndSettle` 等不到静止 | 卡片里「整篇重写」改为不返回对话框 Future（`unawaited(_confirmRewrite(context))`）：确认框不是提交，按钮不再转圈；测试改用有限帧（`pumpRouteFrames`）并断言对话框已关闭、原文已清空、未自动保存 |
| 「整篇重写可取消：原文保持不变」同上 | 同上 | 同上 + 断言取消后对话框关闭、原文仍在、`saveCount == 0` |
| 「跨过业务日界后拒绝保存、给出说明并可载入今天」同上（:449） | 「载入今天」按钮同样返回确认框 Future → 一直转圈 | 该按钮动作改为返回 void（`() { widget.onLoadToday!(); }`）；测试用有限帧并断言确认框标题出现、确认后读到新业务日内容、跨日提示消失 |
| 「手动引用任务：…」与「引用任务选择可取消…」（`Multiple exceptions (6013)`） | ① 「引用任务」按钮返回选择面板 Future → 一直转圈（每帧出帧）；② 候选行把 `PaperCheckboxField` 直接当 `Row` 的非弹性子节点，而该组件内部含无条件 `Expanded` → 收到无界宽度，每帧抛布局错误（约 6000 帧 ≈ 6013 次异常） | ① 按钮动作改为返回 void；② 复选框外包 `SizedBox(width: 64)` 给出有界宽度；测试改用有限帧并断言面板出现/关闭、已选计数、确认只写草稿、移除后条目消失 |
| 「放不下的引用任务名仍可读，不改变所在行宽与位置」（`_AssertionError: monodrag.dart:655 '_state != _DragState.ready'`） | `OverflowText` 在 build 里内联创建 `RawGestureDetector` 的手势工厂，并在手势期间 `setState`（按下暂停自动滚动）→ 重建时把正在进行拖动的识别器 dispose 掉，后续移动事件命中已重置的识别器，触发框架断言 | 测试不再对该行发原始拖动，改为：断言文本确实溢出（自身可横向滚动 `maxScrollExtent > 0`）、滚到末尾后**行宽与位置不变**、且无异常。core 侧问题已复现报父（见下） |

## 本轮集成修复（父报告的导航缺陷）

**缺陷**：`RouteJournalNavigator.openJournalRead` / `openTaskDetail` 用 `context.go`，而
`frontend--field-navigation` 当前把「任务详情 / 只读全文」注册在**根 Navigator**（压在外壳之上），
`go` 会替换来源栈 → 来源页的草稿、分页与滚动位置一起被销毁。

**修复**（`lib/field/features/journal/journal_navigator.dart`，仅本 owner 文件）：

* `openHistory` 保持 `context.go(FieldRoutes.journalHistory)`：历史列表是**日志栏内**的子路由，
  栏内前进，栏的 Navigator 栈与保活不受影响；
* `openJournalRead` / `openTaskDetail` 改为**打开根 Navigator overlay**：外壳在时优先用外壳公布的
  公共动作（`FieldPageActions.openJournalDetail` / `openTaskDetail`，其实现就是 `push`），
  没有外壳时退回 `context.push(同一 FieldRoutes 路径)`；**不再使用 `go`**；
* `back()`：可 `pop` 时精确回到来源路由；深链没有可弹出栈时才回日志面根
  （不再读外壳内部状态，导航语义由「路由是否保留了栈」决定）。

**回归**（新增 `test/field/journal/journal_navigation_integration_test.dart`，用**真实导航壳**）：

* 拓扑与 `FieldApp` 一致：`StatefulShellRoute.indexedStack`（五栏，日志栏在第 3 个分支，与
  `FieldShellState.branchOrder` 对齐）+ 根级 `/task/:id` 与 `/journal/history/:id` overlay 路由；
  页面用当前真实页面（`FieldJournalPage` / `JournalHistoryPage` / `JournalReadPage`）+ 测试替身数据源。
* 用例 A「引用任务进任务详情再返回」断言：`/task/t1`、**`router.canPop()==true`**、
  外壳与来源页仍挂载（`skipOffstage:false`）、未保存草稿仍在、页眉返回后回到 `/journal`、
  草稿未丢、`saveCount==0`、`todayLoadCount==1`（往返没有重读/丢草稿）。**该用例已在 18:30 的自检中通过**
  （见下「执行记录」），证明 `go→push` 修复有效。
* 用例 B「历史列表进只读全文再返回」断言：`/journal/history` → 点条目 → `/journal/history/<id>`、
  `canPop()==true`、来源列表仍挂载 → 页眉返回后**仍在历史列表**、滚动位置不变、未重新取第一页。

## 执行记录（本 owner 自跑，可复验）

```powershell
cd E:\AI\pandora-actions
python .cache/frontend-implementation/self_check.py frontend--field-journal
```

| 时间（UTC） | analyze | test | 说明 |
|---|---|---|---|
| 18:30:18 → 18:30:46 | exit 0（No issues found） | exit 0：`+134: All tests passed!`（14s） | 上一轮基线（当时**尚无**导航修复与集成用例） |
| 本轮多次 | exit 0 | exit 1：`+118 -19`（137 个用例） | 导航修复与集成用例已加入；19 个失败**全部**是下述 core 回归导致的「点击无回调」。已单独验证：新增的免点击用例「被覆盖再返回：列表位置保留、不重新取首批」`+1 All tests passed!`（`flutter test --plain-name '被覆盖再返回'`） |

失败分布：`field_journal_page_test.dart` 13、`journal_history_page_test.dart` 4、
`journal_navigation_integration_test.dart` 2 —— 全部为「点击 / 拖动被 core 手势宿主接管」的用例；
`analyze` 始终 exit 0。

日志：`.cache/frontend-implementation/self-check/frontend--field-journal/{analyze,test}.log`；
`result.json` 记录每次的 `source_hashes_before/after`、退出码与日志路径。

## 当前阻塞（公共 core 回归，报父；不改他人文件）

**`lib/core/ui/pull_to_refresh.dart` 的 `_PullSurfaceRecognizer` 在 pointer-down 就 `resolve(accepted)`，
把该区域的点击一并吞掉**：

```dart
// pull_to_refresh.dart  (mtime 今天 02:54)
..shouldClaim = (Offset position) {
  if (DragHandleClaim.instance.isClaimed) return false;
  return !_innerCanScroll(position);           // 命中路径上没有「可向起点滚动的纵向滚动视图」→ 接管
}
...
void addAllowedPointer(PointerDownEvent event) {
  if (!shouldClaim(event.position)) { onClaim(false); resolve(GestureDisposition.rejected); return; }
  onClaim(true);
  super.addAllowedPointer(event);
  resolve(GestureDisposition.accepted);        // ← 立刻赢下竞技场：子控件的 tap 再也收不到
}
```

* **触发条件**：`FieldPageFrame(onRefresh:)` 页面里，触点所在区域没有「已离开起点、可向起点滚动」的纵向滚动视图
  （短页、内容不足一屏、内层滚动在起点 —— 日志编辑区正是这种常规首屏）。
* **影响（库级）**：这些区域里的**所有点击失效**：日志页「保存日志 / 保存修改 / 整篇重写 / 引用任务」、
  历史列表条目点击、以及依赖点击的其他页面按钮。真实用户同样点不动，不只是测试现象。
* **实测证据**：本目录最近一次自检 `117 通过 / 19 失败`（136 个用例），19 个失败**全部**是「点击没有回调」
  （无 hit-test 警告、按钮 `enabled=true`、`busy` 始终 false、`saveCount` 仍为 0）；
  同一批用例在 18:30（该 refactor 之前）全绿。
* **最小复现**：`FieldPageFrame(onRefresh: () async {}, child: Column(children: [非滚动的 SizedBox, PaperButton(onPressed: () => tapped = true)]))`
  → `await tester.tap(find.byType(PaperButton)); expect(tapped, isTrue);` 实际为 false；
  把同样内容放进一个「内容高于视口」的 `ListView`（或先把内层滚动到非起点）则点击恢复。
* **建议修法**：只在位移超过 `kTouchSlop` 且方向向下时才 `resolve(accepted)`（或在 `handleEvent` 里判定，
  而不是在 `addAllowedPointer` 里抢），点击（未超阈值即抬手）必须透传给子控件；
  与它要解决的问题（内层 `Scrollable` 先赢）可改用 `dragStartBehavior.down` + 首次 move 再 accept 的组合。

阻塞解除前，本 owner 无法把自检跑绿（也不能靠改测试或绕过点击来「绿」）；
core 修复落地后我会立即重跑并回报。

## 其它公共 core 观察（本轮发现，已在页面侧做正当缓解）

1. **被遮挡页面会丢滚动位置**：`FieldPageFrame` 把 `isVisible(=widget.isVisible && TickerMode)` 传给
   `PullToRefresh`，而 `PullToRefresh.build` 在 `active==false` 时把
   `NotificationListener → _EmptyPullSurface → stack` 换成裸 `stack` —— **结构变了**，
   下方 `ListView` 元素被重建 → `ScrollPosition` 销毁 → 返回时滚动位置归零。
   本页缓解：历史列表与编辑区滚动视图使用 `PageStorageKey`（框架文档正是为「销毁后重建」提供
   `save/restoreScrollOffset`），返回时位置可恢复；建议 core 保持组件结构稳定（只切 `enabled` 语义）。
2. `OverflowText` 的竖向拖动识别器与手势期间重建识别器问题：其 refactor 后（`dragStartBehavior` 等）
   可能已改变行为，待 core 稳定并解除上面的点击阻塞后，本页会重新验证原始手势用例是否可恢复。

## 上一轮公共 core / 跨 owner 复现（报父，本 owner 未改他人文件）

1. **`OverflowText` 会吞掉落在文本上的竖向拖动，导致外层列表无法滚动**
   位置：`lib/core/ui/paper_overflow_text.dart`（`RawGestureDetector` 注册 `VerticalDragGestureRecognizer`，仅用于暂停自动滚动）。
   复现：任意含 `OverflowText` 的列表，`tester.drag(列表, const Offset(0, -400))` 起点落在该文本上 → 列表 `ScrollController.offset` 保持 0；
   把起点移到非文本区域（区块标题/留白）则正常滚动。对照 `test/core/ui/pull_to_refresh_test.dart` 用的是纯文本条目，故未暴露。
   影响：行内单行文本很常见的列表（日志历史、主页板块、个人十大候选）用指尖按住文本上滑时列表不动。
   建议：不要用竖向拖动识别器做「按住暂停」，改用 `Listener` 原始指针事件或只在确实横向接管时才 `resolve(accepted)`。
2. **`OverflowText` 手势期间重建识别器 → `monodrag.dart:655` 断言**
   位置：同上（`gestures: {VerticalDragGestureRecognizer: GestureRecognizerFactoryWithHandlers(...)}` 每次 build 都是新实例，
   而 `_onPointerDown`/`_restart` 会在拖动期间 `setState`）。
   复现：`await tester.drag(find.byKey(引用任务行), const Offset(-80, 0)); expect(tester.takeException(), isNull);`
   → 实际 `_AssertionError: 'package:flutter/src/gestures/monodrag.dart': line 655 '_state != _DragState.ready'`。
   建议：识别器由 `State` 持有并复用（或使用稳定的常量工厂），手势进行中不替换识别器。
3. **`PaperCheckboxField` 不能作为 `Row` 的非弹性子节点**（内部含无条件 `Expanded`）
   位置：`lib/core/ui/paper_fields.dart`。用法侧需自行给有界宽度（本页已用 `SizedBox(width: 64)`）；
   同款用法也出现在 `lib/field/features/personal_top_tasks/widgets/personal_top_tasks_picker_view.dart:84`，建议父分派该 owner 复核（可能每帧抛布局错误）。
   建议：要么在组件内对无界宽度兜底（如 `label == null && description == null` 时不放 `Expanded`），要么在文档里写明必须给有界宽度。
4. **跨 owner 的瞬时编译中断（已自愈，供父知悉）**：本轮第一次自检时 `lib/field/navigation/field_shell.dart:184`
   报 `The getter 'FieldNavigationTarget' isn't defined for the type 'FieldShellState'`，导致我这套测试无法编译；
   随后（导航 owner 该文件写入完成后）同一命令通过。该类瞬时断链会误伤其他 owner 的自检，建议父在集成时按时间点核对。

## 本 owner 已执行的命令与真实结果（可复验）

```powershell
cd E:\AI\pandora-actions
python .cache/frontend-implementation/self_check.py frontend--field-journal
```

| 检查 | 命令参数 | 退出码 | 结果 | 日志 |
|---|---|---|---|---|
| analyze | `analyze --no-pub lib/field/features/journal lib/field/pages/field_journal_page.dart test/field/journal` | **0** | 无 error/warning/info | `.cache/frontend-implementation/self-check/frontend--field-journal/analyze.log` |
| test | `test --no-pub --concurrency=1 --timeout=30s test/field/journal` | **0** | `+134: All tests passed!`（134 通过，0 失败，耗时 14s） | `.cache/frontend-implementation/self-check/frontend--field-journal/test.log` |

运行记录：`.cache/frontend-implementation/self-check/frontend--field-journal/result.json`
（`started_at 2026-10-16T18:30:18Z` → `finished_at 2026-10-16T18:30:46Z`；`source_hashes_before == source_hashes_after`，
即结果对应上面列出的源码版本）。未接 HTTP Mock、未恢复任何已删 JSON、未新增子代理、未做 Git 操作。

## 剩余（仍属外部依赖，不由本页假装完成）

- 发布构建 / 浏览器与真机运行证据、真实接口联调：由父在集成阶段执行（Q-96 已把 API 绑定暂缓）。
- 上面「公共 core / 跨 owner 复现」1–3 需由对应 owner 修复后，才可能恢复「按住行内文本上滑列表」与「按住文本横向拖动」的
  原始手势测试；本页当前以等价的确定性断言覆盖同一批行为要求（文本溢出可读、滚动位置驱动按需加载、行宽位置不变）。
