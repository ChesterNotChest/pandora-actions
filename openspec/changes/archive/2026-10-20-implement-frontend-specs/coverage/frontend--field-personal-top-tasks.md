# Coverage — frontend--field-personal-top-tasks

## 2026-10-18：页眉切换与名单排版修正

当前实现以主规格和第 23 组任务为准；下方 owner 快照中旧的添加入口位置与行内并排状态不再构成现行要求。

- `journal_face_header.dart` 在正常页眉提供带目标面说明的切换动作，`FieldShell` 不再叠加右下角浮动控件。
- `PersonalTopTaskRow` 把主要宽度留给真实任务名，状态另起次行；不额外生成无意义序号或内部 ID，保留详情跳转、三横线把手、圆形叉号及无障碍重排。
- `PersonalTopTasksAddTile` 是已选名单同一滚动区的虚线加号 footer，不属于排序项、不计数；空名单可添加，十条满额时仍可进入原勾选确认流程进行替换。
- 通过个人十大任务、选择、拖动及双面导航回归核对上述行为；实际生产组件截图和全量门禁见 [verification.md](../verification.md) 最新记录。

## 旧 owner 覆盖快照（历史）

> 当前接入状态（2026-10-18）：用户已恢复真实 API 接入，Q-96 已清退。现有 dev 接口的生产装配、逐页映射、实际联调证据及服务端缺口统一见 [api-integration.md](../api-integration.md) 和 [verification.md](../verification.md)。下方 owner 阶段关于 API 后置、空契约或待父执行的描述仅对应原快照，不代表当前状态。

Owner：`frontend--field-personal-top-tasks` DSH。规格：`openspec/specs/frontend--field-personal-top-tasks/spec.md`
（15 Requirement / 36 Scenario，已逐条核对）。契约：`.cache/frontend-implementation/contracts/frontend--field-personal-top-tasks.md`。

交付文件（只写这些）：

```
lib/field/pages/field_personal_top_tasks_page.dart
lib/field/features/personal_top_tasks/personal_top_tasks_models.dart
lib/field/features/personal_top_tasks/personal_top_tasks_repository.dart
lib/field/features/personal_top_tasks/personal_top_tasks_selection_rules.dart
lib/field/features/personal_top_tasks/personal_top_tasks_controller.dart
lib/field/features/personal_top_tasks/personal_top_tasks_picker_controller.dart
lib/field/features/personal_top_tasks/widgets/personal_top_task_row.dart
lib/field/features/personal_top_tasks/widgets/personal_top_tasks_drag_handle.dart
lib/field/features/personal_top_tasks/widgets/personal_top_tasks_list.dart
lib/field/features/personal_top_tasks/widgets/personal_top_tasks_picker_view.dart
test/field/personal_top_tasks/fake_personal_top_tasks_repository.dart
test/field/personal_top_tasks/page_test_harness.dart
test/field/personal_top_tasks/personal_top_tasks_controller_test.dart
test/field/personal_top_tasks/personal_top_tasks_picker_controller_test.dart
test/field/personal_top_tasks/personal_top_tasks_page_test.dart
test/field/personal_top_tasks/personal_top_tasks_picker_page_test.dart
test/field/personal_top_tasks/personal_top_tasks_drag_test.dart
```

入口（已与 navigation owner 对齐并接线，见 `field_page_slots.dart` 第 47/110 行）：
`const FieldPersonalTopTasksPage({Key? key, PersonalTopTasksRepository? repository, ValueChanged<String>? openTaskDetail})`，
路由 `/journal/personal-top-tasks`，翻转控件归 `frontend--field-navigation`。

## 逐 Requirement / Scenario

证据等级：`UT`=单元测试（控制器/规则）、`WT`=控件交互测试、`INT`=集成点（依赖公共契约/其他 owner）。

### R1 日志入口另一面为个人十大任务

| Scenario | 实现位置 | 验证证据 |
|---|---|---|
| 翻转进入 | 页面只实现「名单 + 选择 + 详情」；无全任务列表/筛选/创建控件；flip 由外壳负责 | WT：`page_test.dart`「不提供任务创建与全任务筛选入口」；INT：`field_page_slots.dart` 的 `buildPersonalTopTasks` |

### R2 从本人有效关联任务中选择

| Scenario | 实现位置 | 验证证据 |
|---|---|---|
| 非关联任务不可选 | 选择结果只能由候选读取或进入时基线构成：`PersonalTopTaskPickerController.buildConfirmedSelection` 只解析 `_order` 中能在候选/基线里找到的条目；模型无创建者字段 | UT：`picker_controller_test.dart`「候选未加载到某个存续条目时，确认结果仍保留它」；WT：`picker_page_test.dart`「候选范围不扩大」 |
| 无查看权限不入候选 | 资格与权限由服务端判定，端口只转述；`denied` 映射为 `AsyncPhase.denied`，不落成空名单 | UT：`controller_test.dart`「无查看权限映射为无权限状态，而不是空名单」；WT：`page_test.dart`「无查看权限呈现无权限状态，不显示空名单」 |
| 候选超过十条 | 候选读取分页、`hasMore` 显式；页面不以 10 截断候选 | UT：`picker_controller_test.dart`「分页可达全部候选」（15 条 2 页，offsets `[0,10]`）；WT：`picker_page_test.dart`（22 条跨页 + 第 11 条被拒后列表仍可达第 12 条） |
| 普通员工无编辑权可选 | 端口与控制器没有任何「任务编辑/审核权限」入参；选择 → 保存只有 `saveMyTopTasks` 一条写路径 | UT：`controller_test.dart`「保存提交当前草稿顺序…」「允许保存十条…」；`grep creator|permission|editable` 在本 feature 内无命中 |

### R3 名单最多十条

| Scenario | 实现位置 | 验证证据 |
|---|---|---|
| 允许十条 | `kPersonalTopTasksMaxCount = 10`；`PersonalTopTasksSelectionRules.validate` | UT：`controller_test.dart`「允许保存十条，并按服务端已持久化顺序再次读到同一份名单」 |
| 拒绝第十一条 | 勾选时拒绝（明确文字 + 计数不变）→ 确认时整体校验 → 保存前再次整体校验 | UT：`picker_controller_test.dart`「第 11 条勾选被拒绝…」；`controller_test.dart`「确认选择超过十条…整体拒绝」「超过十条的提交被整体拒绝，且不发出写入请求」；WT：`page_test.dart`「超过十条的提交被整体拒绝，不发出写入请求」+ `picker_page_test.dart` 第 11 条拒绝 |

### R4 名单与顺序持久保存

| Scenario | 实现位置 | 验证证据 |
|---|---|---|
| 退出再进 | `save` 成功后采用服务端回显并写回基线；再次读取即得同一份 | UT：`controller_test.dart`「允许保存十条，并按服务端已持久化顺序再次读到同一份名单」（新控制器重读一致） |
| 更换设备 | 顺序完全来自服务端（无本地持久化缓存参与展示） | UT：同上 + 「没有未保存修改时刷新采用服务端名单与顺序（换设备一致）」 |

### R5 展示顺序由本人指定

| Scenario | 实现位置 | 验证证据 |
|---|---|---|
| 按选择顺序 | `_order`：存续保序、新增按勾选先后追加 | UT：`picker_controller_test.dart`「存续条目保持相对顺序，新增按本次勾选顺序追加」；WT：`picker_page_test.dart`「跨分页勾选保留，确认后存续保序、新增按勾选顺序追加」 |
| 显式重排 | `applyReorder`（`onReorderItem` 落点取序）、`moveBy`（键盘/AT）、`save` 持久化 | WT：`drag_test.dart`「长按把手拖到别的落点后松手…保存才持久化」（向下）「长按把末项向上拖到首位：顺序上移，保存持久化该顺序」（向上 + 保存）「聚焦把手后用上下方向键重排」 |

### R6 编辑名单通过左侧把手拖动排序并以圆形叉号移出

| Scenario | 实现位置 | 验证证据 |
|---|---|---|
| 通过把手调整顺序 | 行左侧 `ReorderableDelayedDragStartListener` + 公共 `ReorderHandle`（三横线；按下即用 `DragHandleClaim` 独占本次手势）；无上移/下移按钮；普通内容拖动只滚动 | WT：`drag_test.dart`「长按把手拖到别的落点后松手…」（拖动期间 706→706 高度不变；松手后顺序按落点更新）「长按把末项向上拖到首位…」（向上重排到首位 + 保存顺序正确）「从行内容发起的拖动只滚动，不重排也不进入详情」（起点就在行内标题文本上）「在行内文本上起的纵向拖动不重排、不跳详情」 |
| 通过圆形叉号移出 | 行右侧 `PaperIconButton(glyph: PaperGlyph.remove)`（`remove` 即圆形 X），语义名称写明「只取消本人展示，不删除任务与关联」；只改草稿 | WT：`page_test.dart`「圆形叉号只改草稿：不调用服务端，保存后才持久化」（移出后任务仍在候选、可重选）；UT：`controller_test.dart`「移出只改草稿：不写服务端、不改服务端基线」 |
| 拖动取消或保存失败 | 拖动只在松手时取序；取消手势走框架 `_dragReset` 不改序；保存失败保留草稿 + 明确文字 + 播报「保存失败」 | WT：`drag_test.dart`「拖动取消恢复拖动前顺序，不触发详情与保存」；`page_test.dart`「保存失败保留本地顺序并明确提示未保存，不宣称已保存」；UT：同名控制器用例 |

### R7 编辑模式以已选名单为主要区域

| Scenario | 实现位置 | 验证证据 |
|---|---|---|
| 进入编辑模式 | 编辑态主区 = `PersonalTopTasksList`（已选名单）；候选只在选择列表模式整屏出现；入口「添加任务」→ 选择列表 | WT：`page_test.dart`「进入编辑后显示把手与叉号，候选不并列铺开」 |
| 小屏或大字下查看全部条目 | 已选名单是唯一纵向滚动区（`Expanded` + `ListView`/`ReorderableListView`），行高不压缩、不缩字 | WT：`page_test.dart`「小屏加大字：不压缩行高，靠单一纵向滚动区到达全部条目」（360×560 + textScaler 1.6×，滚动到第 10 条） |
| 拖动期间区域高度不变 | 名单区在 `Expanded` 内；拖动状态文字走**零高度** live region | WT：`drag_test.dart`「拖动期间已选名单区域高度不变」 |
| 取消编辑后的未保存顺序 | `exitEdit()` 保留草稿并继续标「有未保存的顺序」；读取结果不覆盖草稿（`reconcile`） | WT：`page_test.dart`「未修改时保存不写入；编辑模式可取消但不丢弃未保存顺序」；UT：`controller_test.dart`「编辑模式先完成布局才接受拖动，退出编辑保留未保存顺序」「刷新保留未保存的顺序，不被读取结果覆盖」 |

### R8 任务选择列表展示本人全部有效关联且可查看的任务

| Scenario | 实现位置 | 验证证据 |
|---|---|---|
| 已入选条目仍在列表中 | 候选是独立数据源；勾选态按 id 判断，不按「是否已入选」过滤 | WT：`picker_page_test.dart`「已入选条目预先勾选、显示已选数量、不被过滤掉」；UT：`picker_controller_test.dart`「候选包含已入选条目，不被『已入选』过滤」 |
| 范围不扩大 | 只渲染 `readCandidates` 结果；无全公司查询入口、无放宽权限开关 | WT：`picker_page_test.dart`「候选范围不扩大：只呈现本人有效关联且可查看的条目」 |
| 分页可达全部 | 公共 `PagedListView` + `PagedListController`（视口需求、失败重试、末尾/加载/空各自呈现） | UT：`picker_controller_test.dart`「分页可达全部候选」「下一页失败保留已加载内容，重试后补齐」「离开选择列表后再次进入复用已加载分页」；WT：`picker_page_test.dart`「跨分页勾选保留…」（真实滚动触发第二页） |

### R9 勾选选择结果经确认回写个人名单草稿

| Scenario | 实现位置 | 验证证据 |
|---|---|---|
| 预先勾选与已选数量 | `beginSession` 以当前草稿预勾选；勾选态 = 复选框勾形 + 重点轮廓 + 计数「已选 N/10」（非仅颜色） | WT：`picker_page_test.dart`「已入选条目预先勾选、显示已选数量、不被过滤掉」；UT：`picker_controller_test.dart`「进入时当前名单全部预勾选并显示已选数量」 |
| 跨分页勾选保留 | 勾选态（`_order`）与分页状态（`PagedListController`）分离，翻页不重置 | WT/UT：见 R8 第三行同名用例 |
| 确认与取消 | `_confirmPicker` → `applySelection`（只改草稿）；`_cancelPicker` 丢弃本次勾选并播报未改变 | WT：`picker_page_test.dart`「取消返回不改变进入选择前的名单与顺序」；UT：`picker_controller_test.dart`「取消会话不改动已确认结果…」 |
| 确认不等于已保存 | 确认只调 `applySelection`；保存仍需「保存名单」；界面显示未保存提示 | WT：`picker_page_test.dart`「跨分页勾选保留…」（`saveCalls` 为空 + 未保存提示）与「确认不等于已保存：保存后才写入服务端」 |

### R10 拖动落点明确并跨可视范围自动滚动

| Scenario | 实现位置 | 验证证据 |
|---|---|---|
| 落点可辨识 | 被抓起行 = 框架浮层 + `2` 像素主文字色轮廓 + 阴影（形状差异，不只颜色）；落点 = 框架插入缝隙 | WT：`drag_test.dart`「拖动中被抓起行以浮层与重点轮廓标出，松手后撤销」（浮层存在 + `Border.top.width == AppStroke.strong` + 松手撤销） |
| 拖到可视范围之外 | 框架 `SliverReorderableList` 的 `EdgeDraggingAutoScroller`：拖到名单下边缘自动滚动，落点随滚动同步 | WT：`drag_test.dart`「拖到可视范围之外时边缘自动滚动，松手按当前落点取序」（`scrollController.offset > 0`） |
| 松手按当前落点取序 | `onReorderItem`（框架已按移除后位置调整下标）→ `applyReorder` | WT：同上（自动滚动后保存，被抓起行落在最后一位）+ `drag_test.dart` 第一条用例 |

### R11 不足十条与空状态

| Scenario | 实现位置 | 验证证据 |
|---|---|---|
| 只有三条 | 直接展示草稿条目，无补位逻辑 | WT：`drag_test.dart` 三条名单用例；UT：`controller_test.dart`「已关闭任务照常展示，不自动替换也不自动补位」 |
| 空名单 | `AsyncPhase.empty` + 空状态文案；不渲染占位条目 | WT：`page_test.dart`「空名单：空状态且不伪造条目」；UT：`controller_test.dart`「空名单是成功结果而非失败」 |

### R12 关联移除后不再展示

| Scenario | 实现位置 | 验证证据 |
|---|---|---|
| 关联被移除 | 读取只含有效关联；`PersonalTopTasksSelectionRules.reconcile` 在有草稿时也移除已消失条目，不留顺序空位 | UT：`controller_test.dart`「关联被移除的条目刷新后不再展示，也不残留顺序占位」（3 条 → 服务端仅剩 1 条） |
| 仅取消展示 | 移出只改草稿；端口不提供删除任务或关联的调用 | WT：`page_test.dart`「圆形叉号只改草稿…」；UT：`controller_test.dart`「移出只改草稿…」 |

### R13 已关闭任务不自动替换

| Scenario | 实现位置 | 验证证据 |
|---|---|---|
| 任务关闭 | 代码中不存在按状态筛选/隐藏/补位分支；状态只用于显示（`TaskStatusChip` 或原文） | UT：`controller_test.dart`「已关闭任务照常展示，不自动替换也不自动补位」；WT：`page_test.dart`「已关闭任务照常展示、不自动替换；状态未识别按原文显示」 |

### R14 标题可进入既有详情页

| Scenario | 实现位置 | 验证证据 |
|---|---|---|
| 点击标题 | 标题 `OverflowText(onTap:)`（语义名称含「进入完整详情」）→ `_openTaskDetail`：**优先外壳动作** `FieldPageActions.openTaskDetail`（内部 `push` 打开根 Navigator 上的 overlay 路由，保住来源页与未保存草稿）→ 其次嵌入方注入的 `openTaskDetail` → 再次 `GoRouter.maybeOf(context) != null` 时 `context.push(FieldRoutes.taskDetailPath(id))` → 都没有时如实提示入口不可用。**绝不 `go`**（`go` 会把整棵路由换成只剩详情页，外壳与五栏 Navigator 全销毁、名单草稿丢失） | WT：`page_test.dart`「经外壳动作 push 打开详情并返回：未保存的草稿名单与顺序保持」（含 `find.byType(FieldPersonalTopTasksPage, skipOffstage: false)` 断言来源页仍在栈里 —— `go` 会使其消失）+「无外壳动作时用 push 打开详情：来源页与草稿同样保持」+「注入回调时把任务 id 交给外壳」+「默认实现按 `FieldRoutes.taskDetailPath` 跳到 `/task/:id`」；INT：`field_page_actions.dart` / `field_shell.dart` 的 `openTaskDetail`（push） |
| 不承接创建与过滤 | 页面动作只有：查看、编辑、添加任务、保存、取消、确认、进入详情 | WT：`page_test.dart`「不提供任务创建与全任务筛选入口」+「进入编辑后显示把手与叉号，候选不并列铺开」 |

### R15 复用既有列表呈现

| Scenario | 实现位置 | 验证证据 |
|---|---|---|
| 列表呈现 | 行复用 `PaperCard` + `TaskStatusChip` + `OverflowText`（单行自动滚动，不截断）；区块标题复用 `PaperSectionTitle`；编辑区只增加公共三横线把手与圆形 X；只读不显示编辑控件 | WT：`page_test.dart`「读取成功：按服务端顺序展示、显示计数、只读不显示编辑控件」+「进入编辑后显示把手与叉号…」 |

## 状态与边界覆盖（design-language / AGENT-INSTRUCTIONS 第 12 条）

| 情形 | 实现 | 证据 |
|---|---|---|
| 加载 | `AsyncRegion(phase: loading)`（名单区/候选区各自） | WT：`page_test.dart`、`picker_page_test.dart` 各用例 |
| 空 | `AsyncPhase.empty`（空名单 / 无候选），文案写清范围 | WT：空名单、无候选两条用例 |
| 失败 | `AsyncPhase.failed` + 明确文字；有内容时改为可重试提示（保留旧内容与草稿） | WT：`page_test.dart`「首取失败可从数据区重试…」；UT：「已有内容时刷新失败保留旧内容与草稿…」 |
| 权限 | `AsyncPhase.denied` | UT/WT：见 R2 第二行 |
| 提交中 | `save()` 的 `_isSaving` 守卫 + `PaperButton` 的 Future 提交态；重复提交被忽略 | UT：`controller_test.dart`「同一次保存动作不重复提交」 |
| 分页 | 公共 `PagedListController` + `PagedListView`（视口需求、失败重试、末页显式、再进复用） | UT/WT：见 R8 第三行 |
| 长文本 | `OverflowText`（单行自动滚动，不截断、不改容器尺寸） | WT：行标题渲染；组件自身行为归 design-language owner 的测试 |
| 取消 | 拖动取消恢复原序；选择取消不改草稿；取消编辑保留草稿并标未保存 | WT/UT：见 R6 第三行、R9 第三行、R7 第四行 |
| 过期响应 | 可见性世代号（`setVisible(false)` 递增并 `cancel`）+ `LoadCoordinator` 世代：迟到响应不回写、不留常驻加载态 | UT：`controller_test.dart`「页面不可见时不请求；加载中离开可见范围则作废迟到响应」「销毁后迟到响应不回写，也不抛错」；WT：`page_test.dart`「页面不可见时不请求，切回可见后读取」 |
| 超时 | `LoadTimeout` → 失败 + 可重试文字（毫秒/秒按量级显示） | UT：`controller_test.dart`「读取达到共用请求层超时按失败处理…」 |
| 刷新 | 数据区重试与下拉刷新共用页面框架的刷新协调（`FieldPageFrameState.retry()` → 同一 `onRefresh`） | WT：`page_test.dart`「数据区重试与下拉刷新复用同一协调：重新读取当前名单且不隐式写入」 |
| 页眉无刷新 | `PageHeader()` 无上下文、无动作、无刷新 | 结构 + INT：`page_header.dart` 契约 |
| 只读无编辑控件 | 只读分支不渲染把手/X（`editing: false`） | WT：见 R15 |
| 编辑拖动与刷新互不触发 | 公共 `ReorderHandle` 按下即 `DragHandleClaim.claim()`，`PullToRefresh` 的识别器在 `isClaimed` 时让位；页面不自建第二套手势仲裁 | INT：`gesture_arbitration.dart` + `pull_to_refresh.dart`（第 385 行）；WT：`drag_test.dart` 全程无刷新请求（`saveCalls`/`readCount` 断言） |

## 公共依赖与集成状态

1. **design-language（已落地并逐项核对）**：`FieldPageFrame(+State)`、`PageHeader`、`PaperSectionTitle`、
   `AsyncRegion/AsyncPhase`、`PaperCard`、`PaperButton(+Variant)`、`PaperIconButton/PaperGlyph`、
   `TaskStatusChip`、`OverflowText`、`PagedListController/PagedListView/PageResult`、
   `LoadCoordinator/LoadRequest/LoadPhase/LoadResult/LoadTimeout`、`ReorderHandle/DragHandleClaim`、
   `AppTheme.colors/text`、`AppSpace/AppRadius/AppStroke`。
   已按真实签名校正的三处：`AsyncRegion` 用 `onRefreshSemanticsAction`（无 `onRefresh`）；
   `PaperCheckboxField.onChanged` 是 `ValueChanged<bool?>`；`PagedListController` 无 `coordinator` 参数。
   两条**运行期使用约束**（本轮实测踩到，已写入契约）：`PaperCheckboxField` 内部含 `Expanded`，必须放进有界宽度
   （`SizedBox(width: 64)`）；公共 `ReorderHandle` **不能**外包 `Tooltip`，否则 `Tooltip` 默认的长按触发会抢走
   「长按把手开始拖动」的手势。
   按 design-language 的既有告警**不使用** `AsyncRegion.isRefreshing`（会把滚动 child 放进无 `Expanded`
   的 Column，导致「Vertical viewport was given unbounded height」），刷新反馈由页面框架的公共指示提供。
2. **field-navigation（路由 owner，已接线）**：`field_page_slots.dart` 默认槽位即
   `const FieldPersonalTopTasksPage()`，并已按其签名文档对齐；`FieldRoutes.personalTopTaskPicker`
   无需登记（选择列表是页内模式）；`/task/:id` 由 `FieldPageRouter.resolve` 解析。
3. **entrypoints（鉴权 owner）**：本页不做会话判断；未接入时沿用外壳的可见性 scope（无 scope 视为可见）。
4. **不 dispose 共享协调器**：`dispose` 只 `cancel` 本轮读取 —— 在途读取的收尾会通知协调器，
   dispose 之后触发框架断言；与 `calendar_controller` 的既有做法一致，结果由 `_isDisposed` 丢弃。

## 集体验收后续修复：详情跳转不再丢草稿（本轮）

集成验收指出：`FieldPersonalTopTasksPage._openTaskDetail` 默认仍是 `context.go`，而 `/task/:id` 是**根 Navigator 上的 overlay 路由**；
`go` 会把整个匹配列表换成只剩详情页 → 外壳与五栏 Navigator 全部销毁 → 本面未保存的名单草稿与排序丢失
（`frontend--field-navigation` 契约「overlay 路由必须用 push（不是 go）」，并已把本文件列为待改点）。

**修复**（`lib/field/pages/field_personal_top_tasks_page.dart`，只改本页）：

```dart
_fieldOpenTaskDetail(String taskId) {
  final FieldPageActions? actions = FieldPageActions.maybeOf(context);
  if (actions != null) { actions.openTaskDetail(taskId); return; }   // 1) 外壳动作（push，推荐）
  final ValueChanged<String>? injected = widget.openTaskDetail;
  if (injected != null) { injected(taskId); return; }                 // 2) 嵌入方注入（测试/自定义外壳）
  if (GoRouter.maybeOf(context) != null) {                            // 3) 仍在路由环境：push 保来源
    context.push(FieldRoutes.taskDetailPath(taskId)); return;
  }
  // 4) 既无外壳也无路由：如实提示入口不可用，不静默失败、不伪造跳转
  ScaffoldMessenger.maybeOf(context)?.showSnackBar(
    const SnackBar(content: Text('任务详情入口未接入导航，暂时无法打开任务详情')));
}
```

**新增回归**（`test/field/personal_top_tasks/personal_top_tasks_page_test.dart`，真实 GoRouter + 真实 push/pop）：

1. 「经外壳动作 push 打开详情并返回：未保存的草稿名单与顺序保持」——
   先移出 t1 并把 t3 拖到最前（草稿名单 + 顺序都不同），点标题经 `FieldPageActions.openTaskDetail` 进入详情；
   断言详情页可见、**`find.byType(FieldPersonalTopTasksPage, skipOffstage: false)` 仍能找到来源页**（这正是 `go` 会破坏的：路由被换掉后来源页元素直接销毁）、
   返回后仍是编辑模式、顺序仍为 `[t3, t2]`、仍显示「有未保存的顺序」、且没有任何写入请求。
2. 「无外壳动作时用 push 打开详情：来源页与草稿同样保持」——同一场景走 `context.push` 兜底路径。

> 未改导航壳、未改公共组件、未改其它 owner 的文件；只把本页的跳转方式与契约对齐并补回归。

## 本轮修复（真实运行暴露的行为失败 → 根因 → 处理）

第一轮全库运行时本能力 12 例失败；按 `.cache/frontend-implementation/runtime-failures/frontend--field-personal-top-tasks.log`
逐条定位后，真实根因只有 3 个（全部已修，未删场景/需求/断言，未屏蔽异常，未提高超时）：

| 观察到的失败 | 真实根因 | 处理 |
|---|---|---|
| `drag_test.dart`：长按把手后**完全不重排**、拖动中找不到浮层、边缘不自动滚动（4 例） | 我把公共 `ReorderHandle` 包进了 `Tooltip`：`Tooltip` 默认 `TooltipTriggerMode.longPress`，其 `LongPressGestureRecognizer`（`widgets/raw_tooltip.dart` 第 644 行注册）在长按超时那一刻赢下竞技场，`ReorderableDelayedDragStartListener` 的延迟拖动识别器永远拿不到手势 | 去掉 `Tooltip`；把手的可发现性由公共 `ReorderHandle` 自带的语义名称 + 提示 + 悬停指针 + 按压/焦点态提供，与管理端公司十大目标编辑区一致 |
| `picker_page_test.dart` 7 例 + `page_test.dart`「圆形叉号…」1 例：每帧抛 `RenderFlex children have non-zero flex but incoming width constraints are unbounded`（累计 15–16 次异常） | 公共 `PaperCheckboxField` 内部是 `Row` + `Expanded`（标签位），**需要先有有界宽度**；我把它直接放进候选行的 `Row` 非 flex 位置，收到无界宽度约束 | 候选行用它时套 `SizedBox(width: 64)`（与管理端 `SizedBox(width: 168)` 的既有用法同源）；已把该约束写进契约供其它 owner 参考 |
| `page_test.dart`「超过十条…」：找不到「最多 10 项」提示 | 该用例先拖动改变顺序再保存；拖动不生效（上面第 1 条）→ 草稿不脏 → 保存按钮禁用 → 十条校验根本没执行 | 随第 1 条一并修复（拖动生效 → 草稿脏 → 保存可用 → 整体拒绝 + 明确文字） |
| `controller_test.dart`「页面不可见时不请求…」：期望 `['t1']` 实得 `[]` | 测试接线错误：离开可见范围作废本轮后，我**没有把页面改回可见**就再次 `loadInitialIfNeeded()`，而该方法在不可见时按设计直接返回 | 先 `setVisible(true)` 再读取，并改回确定性 `await`（不再用有界等待） |
| `drag_test.dart`「拖动中被抓起行以浮层…」：期望 2 个条目实得 1 个 | 断言越界：我用「浮层里也有一份带同一 key 的条目」当证据，而框架浮层用的是 `_ReorderableItemGlobalKey`，并不复制我的条目 key | 删掉该框架细节断言，保留真正的证据：拖动中浮层存在 + 该浮层带 `2` 像素主文字色轮廓（非颜色线索）+ 松手后撤销 |
| `drag_test.dart`「拖动期间…高度不变」：706 → 685（21 像素） | 断言时机错误：**拖动期间高度本来就不变（实测 706 → 706 ✅）**；21 像素出现在**松手之后**，是草稿变脏后如实出现的「有未保存的顺序」提示占了一行密集文字 | 断言改为：拖动中高度严格不变；松手后高度差**恰好等于该提示自身高度**（既不掩盖提示，也不把状态变化当成拖动折叠） |
| `drag_test.dart` 无障碍用例：`A SemanticsHandle was active at the end of the test` | 框架在 teardown **之前**校验句柄已释放，`addTearDown(dispose)` 来不及 | 在用例体内 `try/finally` 释放 `SemanticsHandle` |
| `drag_test.dart:246` 编译错误 `getBoundingBox isn't defined` | 我写错 API | 改用 `tester.getRect(...).bottomCenter` |
| 「跨分页勾选保留」`ensureVisible` "No element" | 当时的公共缺陷：滚动起点落在行内单行文本上，被 `OverflowText` 的纵向识别器接管 → 视口没滚到底 → 第 22 项未构建（不是列表本身不可滚） | 滚动起点改为列表右侧（真实手势，仍然验证「能滚到底 + 第二页可达」）。**该公共缺陷已由父修复**，本条保留为记录；本能力的「行内容拖动」用例现已改为从标题文本起手并通过 ✅ |
| 7 条 lint（`prefer_initializing_formals`×3、`unnecessary_import`×1、`unused_element_parameter`×2、`unnecessary_non_null_assertion`×1） | 命名参数无法用私有字段的 initializing formal；`paper_ui` 已导出 `TaskStatus`；私有控件的 `super.key` 从未被传；`DecoratedBox.decoration` 非空 | 控制器改为「公开 factory（命名参数）→ 私有定位构造（`this._x`）」（与 `ai_analysis_controller` 同一写法）；删多余 import 与未用 key 参数；去掉多余的 `!` |

## 曾报父、现已修复的公共组件缺陷（保留记录）

**`OverflowText` 吞掉父级列表的纵向滚动**（`core/ui/paper_overflow_text.dart`，design-language owner）——**已由父修复，当前不再是阻塞**：

- 当时的现象：任何**在单行文本上起手**的纵向拖动都不会滚动父级列表（主页任务名、日历任务条、日志引用任务、本能力行内容拖动等）。
- 当时的根因：该文件在 `RawGestureDetector` 里注册了 `VerticalDragGestureRecognizer`（`onStart: _onDragStart`），
  它是命中路径上最内层的纵向识别器，超过滑动阈值那一刻先 `resolve(accepted)`，于是父级 `Scrollable` 的纵向识别器被挤出竞技场
  （与 `frontend--design-language`「纵向占优交给纵向滚动」不符；该识别器原本只想「按住暂停自动滚动」，
  而这已由同文件的 `Listener(onPointerDown/onPointerUp)` 记账完成）。
- 当时的最小复现：`OverflowText` 放进 `ListView`，`tester.drag(find.byType(OverflowText), const Offset(0, -200))` 后
  `expect(scrollController.offset, greaterThan(0))` → 实测 `0.0`。
- **现状（父修复后）**：本能力「从行内容发起的拖动只滚动，不重排也不进入详情」已改为从**行内单行标题文本**起手，
  断言列表滚动 `offset > 0` 且顺序不变、无写入、无详情跳转 —— 通过 ✅（core 212 例亦全绿）。

**另一条使用约束（已写入契约，仍有效）**：`PaperCheckboxField` 内部含 `Expanded`，必须放在**有界宽度**里（例如 `SizedBox(width: 64)`），
放进 `Row` 的非 flex 位置会在布局期抛 `RenderFlex children have non-zero flex but incoming width constraints are unbounded`。

## 真实执行结果（本 owner 亲自运行）

### 最终结果（2026-10-17 04:49:34→04:50:09 UTC，公共 `PullToRefresh` 已由父修好）：**全绿**

| 命令（工作目录 `E:\AI\pandora-actions`） | 退出码 | 结果 | 日志 |
|---|---|---|---|
| `python .cache/frontend-implementation/self_check.py frontend--field-personal-top-tasks` | **0** | 两步都通过；运行前后源码哈希一致（`hash_equal=True`） | `.cache/frontend-implementation/self-check/frontend--field-personal-top-tasks/result.json` |
| ↳ `flutter analyze --no-pub lib/field/features/personal_top_tasks lib/field/pages/field_personal_top_tasks_page.dart test/field/personal_top_tasks` | **0** | `No issues found! (ran in 1.9s)` | `.../self-check/frontend--field-personal-top-tasks/analyze.log` |
| ↳ `flutter test --no-pub --concurrency=1 --timeout=30s test/field/personal_top_tasks` | **0** | **+73: All tests passed!**（约 23 秒；含「向下拖到末尾」「末项向上拖到首位+保存」「详情 push/pop 保草稿」等真实回归） | `.../self-check/frontend--field-personal-top-tasks/test.log` |

### 追加：真实「向上重排」回归（用户要求上下拖都可用，不能只证明向下）

新增用例（`drag_test.dart`「长按把末项向上拖到首位：顺序上移，保存持久化该顺序」）：
可见把手 `handle-t3` → 长按 700ms 起拖 → `moveBy(-12)` → `moveBy(-40)` → `moveTo(首项中心 x, 首项顶边 − 40)` →
两次 `pump` → 松手 → `settleDrop`；断言草稿顺序 `[t3,t1,t2]`、松手时零写入、保存后提交与持久化均为 `[t3,t1,t2]`、未保存提示消失。

**先前判断的更正（重要）**：此前把「上拖不生效」归因为「SDK/坐标系」是不充分的。用同一页面的真实手势做落点扫描
（临时探针，跑完即删）后得到确切事实 —— **向上重排本身是好的**，只是我先前给的落点太浅：

| 指针落点（相对首项顶边） | 松手后顺序 | 保存提交 | 结论 |
|---|---|---|---|
| 首项顶边 −10（几乎贴住） | `[t1,t3,t2]` | `[t1,t3,t2]` | 上移一位生效，但没到「首项之前」 |
| 首项顶边 +10（仍在首项内） | `[t1,t3,t2]` | `[t1,t3,t2]` | 同上 |
| **首项顶边 −40** | **`[t3,t1,t2]`** | **`[t3,t1,t2]`** | 到首位 ✅ |
| 首项顶边 −70 / −100 | `[t3,t1,t2]` | `[t3,t1,t2]` | 到首位 ✅（超出即稳定） |

原因：浮动代理的顶边 = 指针 − 把手抓取偏移（约 29px），落点必须让**浮层整体**越过首项起点才会被判为「首项之前」；
指针刚好贴住首项顶边时，浮层仍覆盖首项上半段 → 落点被判为「首项之后」。这不是框架缺陷，也不是页面集成缺陷，
而是测试手势的落点幅度不足。现回归用例已用 40px 明确余量、分步 `move/pump`，并同时断言保存顺序。

### 更正：`OverflowText` 文本上纵向拖动（已由父修复，不再列为当前阻塞）

父已修好 `core/ui/paper_overflow_text.dart` 的纵向手势（core 212 例全绿）。本能力据此**加强了用例**：
「从行内容发起的拖动只滚动，不重排也不进入详情」现在直接从**行内单行标题文本**起手（不再绕到非文本区），
断言列表滚动 `offset > 0`、顺序不变、无写入、无详情跳转 —— 已通过 ✅。

### 最后一例失败（`page_test.dart:320`）的根因与修法（未绕过）

现象：新加的「经外壳动作 push 打开详情并返回」用例在导航前断言 `[t3,t2]` 实得 `[t2,t3]` —— 草稿重排没生效。
定位（临时探针，用完即删）：拖动本身成功（长按后浮层出现），但**上拖落点太浅**（首项顶边 +4），
按上表规律落点被判为「首项之后」→ 插入下标未变 → 无重排。修法：该用例的「顺序变化」改用**向下**拖到末尾
（与已绿用例同一时序），再点圆形 X 移出另一项；**没有**直接调用 `onReorderItem`，**没有**删除或放宽任何拖动断言。
向上重排由新增的专门用例（上一节）覆盖。

### 历史记录：公共组件回归期间的阻断（已由父修复，保留以备追溯）

在 2026-10-17 03:47 的一次复验中，本能力为 **+45 -27**：27 例全部是「需要真实轻点/拖动落到页面里」的控件用例。
用**只含公共组件、不含本页代码**的最小复现证明原因在当时的 `PullToRefresh`（现已修复）：

```dart
// 当时的最小复现：PullToRefresh + ListView + 内层可点控件
PullToRefresh(onRefresh: () async {}, child: ListView(children: <Widget>[
  SizedBox(height: 80, child: OverflowText('任务 t1', onTap: () => textTaps++)),
  PaperButton(label: '按钮', onPressed: () => buttonTaps++),
  const SizedBox(height: 2000),
]));
// tester.tap(OverflowText) → textTaps=0；tester.tap(find.text('按钮')) → buttonTaps=0
```

当时的根因：`_PullSurfaceRecognizer.shouldClaim` 依赖 `hasLiveScrollableInPath`（判据 `entry.target is ScrollableState`），
该判据在本 SDK 恒为 `false`，于是按下瞬间就 `resolve(accepted)`，把内层轻点/拖动挤出竞技场。
父修好后（`core` 212 例全绿、全库 analyze 0），本能力随即恢复，并在本文件上一节给出最终 `+72` 证据。

### 其它已跑证据（修复前、同一能力）

| 命令 | 退出码 | 结果 | 日志 |
|---|---|---|---|
| self_check（2026-10-16 18:33 UTC，公共组件旧实现） | **0** | **+70: All tests passed!** | `.../self-check/frontend--field-personal-top-tasks/archive-green-2026-10-16T1833Z/{analyze.log,test.log,result.json}` |
| `flutter test --no-pub --concurrency=1 --plain-name "日志入口两个面" test/field/navigation/field_shell_integration_test.dart`（只读运行 navigation owner 的用例） | **0** | `+2: All tests passed!`（翻转进入会构建本页、两侧 State 都不重建） | 控制台输出（该文件属 navigation owner，未修改） |

## 未完成 / 真实剩余（不隐藏）

1. **真实后端适配未完成**：业务 OpenAPI 为空（Q-96 搁置）→ 仓库只有 `UnconnectedPersonalTopTasksRepository`，
   默认页面**真实报失败**（`kPersonalTopTasksUnconnectedMessage`），不返回空结果、不造数据、不接 Mock、不假装成功。
   真实 `readMyTopTasks/readCandidates/saveMyTopTasks` 需服务端派生契约生成客户端后新增适配器（页面与控制器不改）。
2. **`dart format` 未由本 owner 运行**：本能力的 analyze 已 0 问题；格式化由父在全库统一执行。
3. **真机/浏览器走查未做**：两主题、真实触摸长按拖动、鼠标按住拖动、向上/向下重排的手感、边缘自动滚动、
   屏幕阅读器播报、系统返回（`PopScope`）需在发布产物上走查（属父级集成验收）。
4. **公共组件约束（非缺陷）**：`PaperCheckboxField` 需有界宽度；`ReorderHandle` 不应外包 `Tooltip`（长按互斥）——
   已写入本能力契约，供其它页面 owner 参考。
5. **历史公共缺陷均已修复**：`PullToRefresh` 轻点吞并回归、`OverflowText` 文本上纵向拖动 —— 由父修复，core 212 例全绿；
   本能力用例相应加强（行内容拖动现从标题文本起手）并通过。
6. **性能**：候选列表懒构建；未做上万条候选的压测。

## 待父执行命令（全库级；本能力级已通过）

```bash
cd pandora_actions

# 全库静态检查（含其它 owner 与公共组件）
flutter analyze

# 全库测试
flutter test

# 本能力单独复验（当前为最终复验入口，已全绿）
python ../.cache/frontend-implementation/self_check.py frontend--field-personal-top-tasks
```

> 复验判据：`analyze exit=0`（`No issues found!`）且 `test exit=0`、`+73: All tests passed!` ——
> 2026-10-17 04:49:34→04:50:09 UTC 已同时满足（见上方「最终结果」表；`hash_equal=True`）。

## Pending decisions（决策歧义，报父）

1. **刷新时「有未保存草稿 + 服务端出现新条目」的对齐规则**：本实现取
   `PersonalTopTasksSelectionRules.reconcile`：无草稿 → 全量采用服务端；有草稿 → 保留本地顺序、
   移除服务端已不返回的条目（关联失效），**不并入**服务端新增条目（不擅自改动本人正在编辑的顺序）。
   规格只要求「未保存编辑不被读取结果覆盖」与「关联移除不再展示」，未定义并发新增的合并方式。
2. **退出编辑是否保留未保存顺序**：本实现**保留**草稿并持续显示「有未保存的顺序」。
   若期望「取消编辑即放弃本次修改」，需同步修改该 Scenario 的解读。
3. **任务选择列表内不跳详情**：规格只要求名单条目标题可进详情；选择列表整行点击 = 勾选切换
   （避免选择时误跳）。若需在选择时查看详情，需新增动作与返回语义。
4. **超时文案量级**：共用请求层超时不足 1 秒时按毫秒显示（例：`读取超时（30 毫秒）`），
   以免出现「0 秒」；如统一要求秒级，请给出格式口径。

## 边界声明（本轮遵守）

- **只改自己的文件**：`lib/field/pages/field_personal_top_tasks_page.dart`、`lib/field/features/personal_top_tasks/**`、
  `test/field/personal_top_tasks/**`、本 coverage 与自己的契约文件。未改公共 `core/**`、未改其它 owner 的页面与测试
  （`test/field/navigation/**` 仅**只读运行**用于验证接入）、未动 Git、未新增子代理、未跑全库 Flutter/构建。
- **API 暂定 / 无 Mock（Q-96）**：端口默认未连接即真实失败；测试替身仅在 `test/` 内显式注入，未接入生产入口，
  未恢复已删除的 `backend-contract-source.json`，未新增 HTTP Mock。
- **Q-97 字段规则**：本能力没有自由文本表单字段（只有勾选、排序、保存与只读展示），因此不涉及姓名/年龄/电话/MBTI/密码的
  可空与长度口径；任务 id/标题/状态全部来自端口，未自行新增长度或必填限制。
