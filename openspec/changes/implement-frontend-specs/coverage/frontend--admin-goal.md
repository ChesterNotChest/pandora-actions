# Coverage — frontend--admin-goal

> 当前接入状态（2026-10-18）：用户已恢复真实 API 接入，Q-96 已清退。现有 dev 接口的生产装配、逐页映射、实际联调证据及服务端缺口统一见 [api-integration.md](../api-integration.md) 和 [verification.md](../verification.md)。下方 owner 阶段关于 API 后置、空契约或待父执行的描述仅对应原快照，不代表当前状态。
>
> 2026-10-18 补充：公司十大任务管理端手选配置已由 `align-home-dashboard-content` 清退（删除配置面板/模型/控制器及入口，证据见 `.cache/ui-audit/home-data-final/admin-cleanup-report.md`）。本文件记录的「公司十大目标」展示配置与目标功能不受影响。

Owner: `frontend--admin-goal` DSH（官方 provider=deepseek-official，model=deepseek-flash）
交付文件见文末「文件清单」。证据分级：代码 / 单元测试 / 控件测试 / 集成检查 / 真实联调。
**真实后端联调未完成**（业务 OpenAPI 为空），不以任何测试替身或空结果充当已联调。

主规格：`openspec/specs/frontend--admin-goal/spec.md`（6 Requirement / 16 Scenario，逐条如下）。

主代理最终修正：`GoalDragHandle` 已改为包装公共 `ReorderHandle`，只增加管理端即时拖动、方向键及语义动作；`GoalRemoveButton` 包装公共 `PaperIconButton` 的圆形叉号。下文关于两套外观或公共控件尚未发布的阶段性观察已解决。归档导航已由外壳改为 `push/pop`，保留来源状态。相关 354 条测试及 87 条真实 Chrome 场景复验通过，详见最终集成记录。

---

## 1. Requirement: 页面提供展示配置与未结束池两个列区

| Scenario | 实现位置 | 验证证据 |
|---|---|---|
| 两个列区可见 | `lib/admin/pages/admin_goal_page.dart`（两栏装配）；`widgets/goal_display_config_column.dart`（标题「公司十大目标」）；`widgets/goal_pool_column.dart`（标题**恰为**「目标池」，数量摘要放在独立文本里，不改标题文字） | `test/admin/goal/admin_goal_page_test.dart` ▸「展示配置列区与标题为『目标池』的表格列区同时存在」（同时断言 `textContaining('未结束') findsNothing`） |
| 未结束池不含已归档 | `goal_controller.dart` `_loadPool` / `_reconcilePool`：即使上游混入已归档记录也过滤；`goal_archive_controller`（归档页）相反只留已归档 | `goal_controller_test.dart` ▸「目标池不呈现已归档目标（即使上游混入）」；`admin_goal_page_test.dart` ▸「已归档目标不出现在目标池」 |
| 字段与状态范围 | `widgets/goal_table.dart`：表头 `目标原文 / 创建者 / 最近编辑时间 / 状态`（+操作）；`GoalStatusLabel` 只显示「进行中 / 已归档」文字，**不借用** `TaskStatusChip` 的任务四状态与配色；时间为 `AppDate.day`（`YYYY.MM.DD 周X`） | `admin_goal_page_test.dart` ▸「目标池表格只呈现已确认字段与两态状态」（逐字断言 `期限/紧急度/待审核/已驳回/已关闭/未结束` 均不出现，且断言 `2026.09.01 周二`） |

页面不改动右上「公司十大任务」：本 owner 未触碰导航与任务页；该配置已在 `align-home-dashboard-content` 中清退，管理端任务页与导航不再保留公司十大任务手选配置，`company_top_task_*` 文件及配置测试已删除（证据见 `.cache/ui-audit/home-data-final/admin-cleanup-report.md`）。本页负责的公司十大目标展示配置不受影响。

## 2. Requirement: 十大目标与目标池两栏等高对齐

| Scenario | 实现位置 | 验证证据 |
|---|---|---|
| 两栏数据量不同 | `widgets/goal_two_column_layout.dart`：一个固定高度的 Row + `CrossAxisAlignment.stretch`，两栏同高由构造保证，不在两栏内各自收缩 | `admin_goal_page_test.dart` ▸「条目数明显不同时两栏仍上下对齐、等高」（9 条 vs 2 条，断言高度相等、顶边相同且 > 300） |
| 一栏为空或尚未读取成功 | 同上；空/加载/失败只改变**内容区**（`AsyncRegion`），外框高度不变；不补占位目标、不拉伸行高、不缩小文字 | 同文件 ▸「一栏为空、另一栏读取失败时仍等高」「一栏加载中、另一栏已有内容时仍等高」「空目标池也保持等高并呈现空态」「深色主题下两栏同样等高且不缺失内容」 |

## 3. Requirement: 展示配置从进行中目标中显式选取并排序

| Scenario | 实现位置 | 验证证据 |
|---|---|---|
| 选取与排序 | `goal_controller.dart`：`applyConfigSelection`（整批替换草稿、去重、只接受进行中目标）/`addToConfig`/`moveConfigEntry`/`moveConfigEntryBy`；`widgets/goal_picker_dialog.dart`（勾选＋确认，只列候选，不内嵌其它实体）；`saveConfig` 以服务端返回顺序收敛 | `goal_controller_test.dart` ▸「显式选取去重且同一目标只出现一次」「拖动与键盘重排只改草稿顺序」；`admin_goal_page_test.dart` ▸「选择器列出进行中目标，确认后写入草稿」「目标池行的加入按钮把目标追加进草稿…」（断言保存请求 `['g1','g2']`） |
| 超过十条 | `GoalDisplayConfigPolicy.maxEntries = 10`；`addToConfig`/`applyConfigSelection` 本地拒绝并给文字；选择器达到上限后第 11 条不被接受 | `goal_controller_test.dart` ▸「超过十条不被接受，名单保持不变」「已达十条时不再接受新增并给出原因」；`admin_goal_page_test.dart` ▸「尝试选择第十一条时不被接受并给出上限说明」 |
| 归档不自动补位 | `GoalDisplayConfigPolicy.without`（紧凑前移）；`archiveGoal` 把「草稿剔除该目标后的紧凑名单」放进**同一次提交**；代码中不存在任何自动补选逻辑 | `goal_controller_test.dart` ▸「归档把状态变更与配置变更放在同一次提交，且不自动补位」（断言提交名单 `['g1']`、配置长度 1）；`goal_models_test.dart` ▸「移出后后续条目整体前移且不留空位」「移出后不会自动补入其它目标」 |

「独立保存目标标识和序位、不写回目标记录」由端口签名保证：`AdminGoalRepository.saveDisplayConfig(List<String> goalIds)` / `archiveGoal(displayConfigIds:)` 只传标识与顺序，`AdminGoal` 视图模型没有首页标记或顺序字段。

## 4. Requirement: 十大目标编辑采用拖动把手与圆形叉号

| Scenario | 实现位置 | 验证证据 |
|---|---|---|
| 管理员拖动展示顺序 | `widgets/goal_display_config_column.dart`：`ReorderableListView`（`buildDefaultDragHandles: false`）＋行左侧 `GoalDragHandle`；拖动中 `proxyDecorator` 用 2px 主文字色轮廓标明当前条目，列表自带落点空位与边缘滚动；**无「上移/下移」文字按钮**；释放只改本地草稿，保存时机沿用「保存配置」；保存失败保留修改并提示未保存 | `admin_goal_page_test.dart` ▸「已入选行左侧有三横线把手、右侧有圆形叉号，且没有上移/下移文字按钮」「按住把手拖动改变展示顺序（只改草稿，不立即保存）」「保存失败保留修改并明确提示未保存」；`goal_controller_test.dart` ▸「保存失败保留修改并明确提示未保存」 |
| 圆形叉号只移出配置 | `widgets/goal_remove_button.dart`：圆形轮廓 + `PaperGlyph.close`，附「只移出配置，不删除、不归档」说明；`removeFromConfig` 紧凑前移、不补位、不动目标状态 | `admin_goal_page_test.dart` ▸「圆形叉号只把目标移出配置：仍在目标池、不归档、不立即保存」（断言 `archiveCalls == 0`、`saveConfigCalls == 0`、池中仍在该行） |
| 无配置修改权限 | `GoalPermissionPolicy.effective` 按矩阵裁剪（管理/创始可写，老总/队长/员工拦截）；列区按 `canConfigure` 决定是否渲染把手/叉号/选择/保存；只读时给文字说明 | `goal_models_test.dart` ▸「部门老总即使被上游误报可增改，也不呈现写能力」；`admin_goal_page_test.dart` ▸「部门老总只读：没有增改入口，也没有拖动把手与叉号」；`goal_controller_test.dart` ▸「部门老总不发任何写请求，本地即拒绝」 |

无障碍与键盘等价能力：`GoalDragHandle` 提供准确名称（`拖动排序：<原文>`）、提示、方向键上移/下移（`SingleActivator` + `CallbackAction`）与辅助技术自定义动作（上移/下移）；`GoalRemoveButton` 有准确名称与 Tooltip；键盘焦点有 2px 焦点轮廓。证据：`admin_goal_page_test.dart` ▸「把手支持键盘与辅助技术的等价重排」。

## 5. Requirement: 目标的创建编辑与归档动作可验收

| Scenario | 实现位置 | 验证证据 |
|---|---|---|
| 管理员完成三个动作 | `goal_controller.dart` `createGoal` / `updateGoalText` / `archiveGoal`；`widgets/goal_edit_dialog.dart`（新建/编辑表单，失败**保留已填内容**）；`widgets/goal_pool_column.dart` 行内动作与 `showPaperConfirmDialog`（危险动作有明确文字） | `admin_goal_page_test.dart` ▸「新建目标：空白被本地拒绝，填写成功后出现在目标池」「编辑目标原文使用既有原文预填，保存后行内更新」「归档：确认后目标离开目标池并与展示配置一致生效」；`goal_controller_test.dart` ▸「创建成功去掉首尾空白并加入目标池」「编辑成功更新原文而标识与创建者不变」「归档成功后归档页数据源包含该目标」 |
| 老总被拦截 | 页面不渲染增改入口（`canEdit` 为假）；端口层本地拒绝，不发出写请求；服务端按 `backend--role-permission` 拦截（联调未完成） | `admin_goal_page_test.dart` ▸「部门老总只读…」；`goal_controller_test.dart` ▸「部门老总不发任何写请求，本地即拒绝」（断言 create/update/archive/save 调用次数均为 0） |
| 不引入审批 | 归档只有一个确认对话框（说明「立即生效、不进入任何审核状态」），没有待审核/已驳回状态、没有多级审批；目标状态枚举只有两态 | `goal_models_test.dart` ▸「只有进行中与已归档两个取值，且不是任务状态」；`admin_goal_page_test.dart` ▸「目标池表格只呈现已确认字段与两态状态」（`待审核/已驳回/已关闭` 均不出现） |

保存失败保留：`goal_controller_test.dart` ▸「创建失败时目标池不变并保留失败文字」「编辑失败保留既有原文与顺序」「归档失败时目标池与展示配置都不改变」；`admin_goal_page_test.dart` ▸「新建失败时对话框保留输入并显示失败文字」「编辑失败保留原内容与失败文字」「归档失败如实反馈且目标与配置都不变」。

## 6. Requirement: 归档目标页只读可达且与编辑分离

| Scenario | 实现位置 | 验证证据 |
|---|---|---|
| 进入归档页 | 本页提供「查看归档目标」入口（`widgets/goal_pool_column.dart`）→ `goal_navigation.dart`：外壳注入的 `onOpenArchive`（`admin_page_bindings.dart` 用 `go('/goals/archive')`）＞ go_router push ＞ 直接推入归档页；归档页**本体**由 `frontend--admin-goal-archive` owner 交付（`lib/admin/pages/admin_goal_archive_page.dart`、`lib/admin/features/goal_archive/**`） | `admin_goal_page_test.dart` ▸「页面上有进入独立归档目标页的入口」；`test/admin/goal/admin_goal_archive_page_test.dart` ▸「外壳未注入回调时，入口仍真实导航到归档目标页」（断言推入 `AdminGoalArchivePage` 且其自身报「尚未连接」而非假数据） |
| 归档页无编辑与恢复 | 归档页不提供编辑/删除/恢复入口、发起恢复请求被后端拒绝：由归档能力 owner 的实现与测试覆盖（`test/admin/goal_archive/**`，其 coverage 文件 `coverage/frontend--admin-goal-archive.md`）。本页**不再内联任何归档列表或动作**，只在池行保留「归档进行中目标」这一由本规格第 5 条要求的动作 | 交叉引用：`lib/admin/features/goal_archive/goal_archive_view.dart` 无写入口；本 owner 侧证据 = 本页不含归档列表（`admin_goal_page_test.dart` 全量断言中不出现归档行键） |

本轮未提供恢复动作、未新增目标详情页、未新增导航项（`AdminRoutes.businessPaths` 中归档路径为子路径，非导航项）。

---

## 附：规格未逐条列出但适用/必须的全量状态（避免只做 3–4 个代表状态）

| 状态/边界 | 实现 | 证据 |
|---|---|---|
| 加载中（首取） | 两栏各自 `AsyncRegion(loading)`，不互相顶替 | `admin_goal_page_test.dart` ▸「一栏加载中、另一栏已有内容时仍等高」 |
| 读取失败 + 重试 | 每栏各自的失败文字 + `重新读取`（复用同一加载协调，不叠加请求） | ▸「未接入数据源：两栏各自报失败并给重试，不显示任何目标」「重试会真实重新读取目标池」 |
| 权限不足 | `denied` 相位 + 文字，不显示数据、不发数据请求 | ▸「无查看权限时两栏各自呈现权限态，且不请求数据」 |
| 空结果 | 空态（不是失败），标题/说明如实 | ▸「空目标池也保持等高并呈现空态」；`goal_controller_test.dart` ▸「一栏为空是成功的空，不是失败」 |
| 分页与末页 | `hasMore` 由端口显式给出；加载更多失败保留已加载内容并给重试 | `goal_controller_test.dart` ▸「加载更多追加下一页并给出明确末页」「加载更多失败保留已加载内容且不显示为已到末尾」；`admin_goal_page_test.dart` ▸「目标池分页有明确末页并可继续加载」 |
| 过期响应 / 页面离开 | 两栏各自世代号；旧世代回包不回写；`dispose` 后不通知 | `goal_controller_test.dart` ▸「刷新作废旧世代：迟到的旧响应不回写」「dispose 后迟到的响应不写状态也不通知」 |
| 刷新保留草稿 | `refreshConfig()` 不覆盖未保存草稿，配置已在别处更新时如实提示 | ▸「刷新不覆盖未保存草稿，并如实提示配置已在别处更新」 |
| 提交中 / 不重复提交 | `PaperButton` 的提交中语义（返回 Future 即进入提交中并忽略重复触发，由 design-language owner 覆盖）＋ 控制器守卫 `creating`/`isBusy(id)`/`configSaving`/`_loadInFlight`；表单提交期间字段禁用 | 代码；**未单独做并发双击的控件测试**（见未完成项 6） |
| 长文本 | 复用外壳统一组件 `AdminOverflowText`（`lib/admin/shell/admin_long_text.dart`）：列宽放不下才出现完整阅读浮层；放得下不出现任何提示；Escape 关闭 | `admin_goal_page_test.dart` ▸「目标池长原文在键盘焦点到达时可读全文，Escape 关闭浮层」（断言 `AdminFullTextOverlay.overlayKey` 出现/消失）「鼠标悬停同样能读到完整原文，移开后浮层消失」「列宽放得下的短文本不出现任何浮层」 |
| 两主题 | 页面只用 `AppTheme` 角色取色，深色主题可用 | ▸「深色主题下两栏同样等高且不缺失内容」 |
| 窄屏 | 两栏仍并排（管理端桌面语境），各自内容区滚动；`GoalTwoColumnLayout` 在高度无界时退化为统一 `minHeight`，等高关系不变 | 代码 + 上述等高测试（无界退化路径未单独做控件测试） |

---

## 边界与依赖（规格「边界与依赖」段）

- 目标记录、两态状态、展示配置存储与归档事务：`backend--goal`（后端未实现，联调未完成）。
- 权限判定引用 `backend--role-permission` 的 `goal` 列：前端按矩阵做**展示裁剪与本地拒绝**（`GoalPermissionPolicy`），并依赖服务端最终判定。
- 管理端导航/准入/工作区：`frontend--admin-shell`（已交付 `/goals`、`/goals/archive` 绑定与 `AdminWorkArea`）。
- 归档页：`frontend--admin-goal-archive`（另一 owner，已交付）。
- 员工主页读取有效配置：`frontend--field-home`（另一 owner）。

## 未完成 / 外部依赖（不得当作已完成）

1. **真实后端适配未完成**：业务 OpenAPI 无 paths/schemas，`AdminGoalRepository` 只有测试替身与「未连接显式失败」的默认实现；未生成任何客户端、未写任何端点或请求 DTO。真实读取/写入/归档事务/权限拒绝/分页/并发冲突的联调全部未做（Q-96）。
2. **归档页联调**同上（归档能力 owner 负责，但同样缺契约）。
3. **表单字段上限未定义**：规格只定义「原文缺失」，页面因此只校验非空/非空白；长度上限等待业务确认（见 Pending decisions）。
4. **键盘/鼠标/触摸的真实浏览器手势**（拖动排序的落点、边缘滚动）未在真实浏览器验证：控件测试只覆盖 `ReorderableListView` 的落点回调与顺序变化。
5. **真实数据量下的分页与长列表性能**未验证（当前仅 25 条替身数据的单元/控件测试）。
6. **并发双击/重复提交**未单独做控件测试：依赖 `PaperButton` 的提交中语义与控制器守卫，代码已就位但缺交互证据。
7. **真实浏览器渲染**（浅/深主题像素、对比度、字体缩放、窗口缩放）未验证：只有控件测试的尺寸/文本断言。

## Pending decisions（留给父裁决，不擅自改需求）

1. **拖动把手实现重复**：`core/ui` 已发布公共 `ReorderHandle`（三横线把手、悬停/按压/焦点/禁用、手势独占），但**没有键盘重排与辅助技术自定义动作**，而本页规格明确要求「提供无障碍名称、键盘与辅助技术等价重排能力」。本页因此保留 `features/goal/widgets/goal_drag_handle.dart`：外观与手势独占与 `ReorderHandle` 保持一致（同色角色、同 hit/icon 尺寸、同 `DragHandleClaim`/`DragHandleGate`），并额外提供方向键与语义动作。建议 design-language owner 为 `ReorderHandle` 增加等价能力后由本页改为引用，避免员工端个人十大任务与管理端两套把手。
2. **圆形 X 移出控件**：`core/ui` 未发布圆形叉号控件，本页实现 `GoalRemoveButton`（圆形轮廓 + `PaperGlyph.close` + 禁用/悬停/按压/焦点）。`standard--frontend-visual-style` 要求两处名单编辑区一致，建议后续提升为公共控件。
3. **管理端长文本**：已按要求**复用外壳统一组件** `AdminOverflowText` / `AdminFullTextOverlay`
   （`lib/admin/shell/admin_long_text.dart`），页面不再自造阅读浮层；原 `widgets/goal_text_cell.dart` 已删除。
   若 design-language owner 后续把它提升到 `core/ui`，页面只需改 import。
4. **工作区边距归属冲突**：`admin-shell` 的 `AdminWorkArea` 已提供 24 边距并声明「业务页面 SHALL NOT 再加一层外层边距」，归档页遵循该契约；而首页/人员/组织/系统页各自又加了一层 24。本页按外壳契约**不加第二层**（与归档页一致），请父统一裁决并在集成时对齐其余页面。
5. **归档页归属（唯一绑定 pages 版本）**：归档页唯一实现在 `lib/admin/pages/admin_goal_archive_page.dart`（归档 owner），
   `goal_navigation.dart` 只 import 该 pages 版本。本 owner 早期留下的两个重复文件与自造长文本组件已**删除**
   （`features/goal/admin_goal_archive_page.dart`、`features/goal/goal_archive_controller.dart`、`features/goal/widgets/goal_text_cell.dart`），
   全仓无任何引用，删除后 analyze/test 仍全绿。
6. **展示配置与归档的并发冲突前端呈现**：目前按「同一次提交 + 失败整体不变 + 保留草稿」实现；若后端选择 `STATE_CONFLICT` 并要求重读，前端文案与重读时机需业务确认。
7. **目标原文长度上限**与**目标池默认排序键**未在规格中定义：页面按数据返回顺序呈现，不做本地重排；按 Q-97 只做「必填/非空白」结构校验，不自造长度上限。
8. **派单口径澄清**：本 owner 收到的指令里「task_detail 主类需 required String taskId」属于员工端任务详情规格，
   与 `frontend--admin-goal` 无关；本页按管理端页面约定实现（主类可 `const` 构造、`repository` 可选注入），
   未新增任何 `taskId` 参数。若父另有要求请指出。
9. **API 绑定暂定（用户明确）**：业务数据接入方式未定案，前端保持「接收器 + 页面逻辑」独立：
   生产路径无任何 Mock（默认接收器每次调用显式失败、页面呈现失败与重试），替身只在 `test/`；
   所有面向用户的文案为产品口径，并有测试守卫不出现契约/适配器/端点/后端等实现细节。不接 HTTP Mock、不恢复已删除的 backend-contract-source.json。

## 静态验收修复记录（full-analyze-03 → 已清零）

| 诊断 | 处理 |
|---|---|
| `deprecated_member_use`：`ReorderableListView.onReorder` | 改用 `onReorderItem`（落点已按移除 oldIndex 折算，删除手工 `-1`） |
| `non_type_as_type_argument` ×2 / `creation_with_non_type` ×2：`CustomSemanticsAction` | 补 `import 'package:flutter/semantics.dart';`（material 不再导出该类型） |
| `initializing_formal_for_non_existent_field` / `undefined_getter`：`GoalPickerDialog.title` | 补 `final String title;` 字段 |
| `use_null_aware_elements`：`if (leading != null) leading!` | 改为 null-aware 元素 `?leading` |
| `unnecessary_import` ×3（测试） | 删除被 `admin_goal_page.dart` 重导出覆盖的三个 import |
| `argument_type_not_assignable`：`find.byKey(poolRow('g1'))` | 改为 `expect(poolRow('g1'), findsOneWidget)` |

## 运行期失败修复记录（runtime-failures/frontend--admin-goal.log → 已全部修复）

共同根因有两个，其余均为其表象：

1. **`PaperButton` 把「打开对话框」当成提交中**：`onPressed` 返回了对话框的 Future，于是对话框一开，
   按钮就常驻 `CircularProgressIndicator`，`pumpAndSettle` 永不收敛（7 个用例超时）。
   **行为修复**：打开表单/选择器/确认框改用 `unawaited(...)`（按钮不进入提交中）；
   真正写入（归档/编辑/保存）的提交中改由「该行写操作在途」的内联进度 + 按钮禁用呈现，
   既不常驻转圈也不失去提交中反馈。
2. **两栏读取完成时不通知**：`_loadPool`/`_loadConfig` 只在 `load()` 的 `Future.wait` 之后统一通知，
   于是「另一栏已就绪」要等对侧读完才出现，`一栏加载中、另一栏已有内容时仍等高` 用例失败。
   **行为修复**：两栏各自在成功/失败分支结束处 `_notify()`，各栏一有结果就如实呈现自己那一栏的状态。

| 具体失败 | 处理（均为真实行为或错误接线） |
|---|---|
| `RenderFlex overflowed by 11 pixels`（`goal_pool_column.dart` 行动作区，~30 个控件用例连坐） | 动作区由 `Row` 改 `Wrap`（窄列换行不裁切）＋ `GoalTableColumns.actions` 4→5 ＋ 图标命中范围 40；新增 1024 宽回归用例 |
| 7 个用例 `pumpAndSettle timed out`（选择器/新建/新建失败/归档确认/归档取消/归档失败） | 根因 1 的 `unawaited` 修复 |
| `一栏加载中、另一栏已有内容时仍等高` 断言 2 个「正在读取」 | 根因 2 的通知修复；断言保持「恰有一栏在加载」并新增「另一栏已呈现真实空态」 |
| `把手支持键盘与辅助技术的等价重排`、`目标池长原文…Escape 关闭浮层`：`Null check operator used on a null value` | 测试接线错误：`Focus` 组件的 `focusNode` 字段可为空（组件内部自建）。改用 `Focus.of(tester.element(<焦点节点内的控件>)).requestFocus()`，不依赖该字段 |
| `尝试选择第十一条时不被接受并给出上限说明`：找不到第 11 条的 `Checkbox` | 测试接线错误：`dragUntilVisible` 的目标未限定在对话框内，被后面目标池列的同名文本抢先命中，对话框列表其实没滚动。改为对话框内的 `Scrollable` + 对话框内的文本，并加 `expect(field11, findsOneWidget)` |
| `admin_goal_archive_page_test.dart` 整文件 `Compilation failed`（`lib/core/ui/paper_hint.dart:273` `fadeExtent` 未定义） | **非本 owner 文件**：design-language owner 于 02:23 自行修复（现为 `widget.fadeExtent`）。本 owner 未改动该文件；最终运行已可编译通过。若该文件再次回归，本页归档入口用例会整文件加载失败 |

未删除任何场景/需求/断言，未屏蔽异常，未提高超时（helper 固定 `--timeout=30s`、每套件 180 秒硬超时）。

## 本 owner 自行执行的验证（真实结果，非「待父跑」）

命令（从仓库根 `E:\AI\pandora-actions` 执行，由 `self_check.py` 依次跑）：

```bash
python .cache/frontend-implementation/self_check.py frontend--admin-goal
#  等价于（helper 内部，cwd=pandora_actions）：
#  flutter analyze --no-pub lib/admin/features/goal lib/admin/pages/admin_goal_page.dart test/admin/goal
#  flutter test --no-pub --concurrency=1 --timeout=30s test/admin/goal
```

最后一次运行结果（`result.json`）：

| 检查 | 退出码 | 结果 |
|---|---|---|
| analyze | 0 | `No issues found!`（3 个路径，含全部 lint） |
| test | 0 | **91 个用例全部通过**（`All tests passed!`，13 秒） |

- 起始/结束：`2026-10-16T18:32:36Z` → `2026-10-16T18:33:04Z`（helper 记录，UTC）
- 日志：`.cache/frontend-implementation/self-check/frontend--admin-goal/analyze.log`、`.../test.log`、`.../result.json`
- 运行前后源码哈希一致（`source_hashes_before == source_hashes_after`），即上述结果对应本次交付的代码
- 中间轮次：第一次 79 通过/11 失败（含上述根因），第二次 90 通过/1 失败（仅剩测试接线），第三次 91 全通过；删除三个 obsolete 文件后复跑仍全通过

集成断言（父可复核）：
- `admin_page_bindings.dart` 的 `goals` 绑定调用 `AdminGoalPage(onOpenArchive: …)`，与本页构造签名一致；
- `AdminRoutes.goals == '/goals'`、`AdminRoutes.goalArchive == '/goals/archive'`，与 `AdminGoalRoutes` 一致（有测试断言）。

超出本 owner 范围的集成观察（不改他人文件，仅报告）：
- 归档 owner 契约期望「目标页用 `push` 进归档页、返回按栈 `pop` 保留目标页未保存状态」，
  而 admin-shell 的生产绑定用 `go('/goals/archive')`（并在归档页注入 `onBack → go('/goals')`）。
  本页本身只调用外壳注入的回调，未修改该绑定；是否需要改成 `push` 由 shell/归档 owner 决定。
- 归档 owner 的契约文档仍写「目标页 owner 另有一份同名归档实现」，该重复实现本轮已删除。

## 文件清单（本 owner 只写这些）

实现：
- `lib/admin/pages/admin_goal_page.dart`（主类 `AdminGoalPage`，可 `const` 构造，`repository` 可选注入）
- `lib/admin/features/goal/goal_models.dart`（视图模型/两态/权限裁剪/失败/校验/配置规则）
- `lib/admin/features/goal/goal_repository.dart`（应用层端口 + 未连接显式失败默认实现）
- `lib/admin/features/goal/goal_controller.dart`（两栏状态、草稿、写入、归档一致、过期响应）
- `lib/admin/features/goal/goal_navigation.dart`（归档入口接线 + 路径常量；**只绑定 pages 版本归档页**）
- 已删除的 obsolete 文件（曾为 `//removed` 占位，本轮实际删除，全仓无引用）：
  `features/goal/admin_goal_archive_page.dart`、`features/goal/goal_archive_controller.dart`、`features/goal/widgets/goal_text_cell.dart`
- `lib/admin/features/goal/widgets/`：`goal_two_column_layout.dart`、`goal_column_frame.dart`、`goal_async_phase.dart`、`goal_table.dart`（长文本复用外壳 `AdminOverflowText`）、`goal_drag_handle.dart`（键盘/辅助技术重排 + 公共 `DragHandleGate`）、`goal_remove_button.dart`、`goal_edit_dialog.dart`、`goal_picker_dialog.dart`、`goal_display_config_column.dart`、`goal_pool_column.dart`

测试（`test/admin/goal/`）：
- `goal_models_test.dart`、`goal_controller_test.dart`、`admin_goal_page_test.dart`、`admin_goal_archive_page_test.dart`（入口接线）、`fake_goal_repository.dart`（显式测试替身，仅测试）

记录：`.cache/frontend-implementation/contracts/frontend--admin-goal.md`、本文件。
未修改：其它页面、两端 app、`core/**`、`pubspec.yaml`、根 `tasks.md`、`QUESTIONS.md`、Git。
