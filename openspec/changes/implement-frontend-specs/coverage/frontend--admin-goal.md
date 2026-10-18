# Coverage — frontend--admin-goal

> 当前状态（2026-10-18 闭环修复）：目标池、公司十大目标配置、新建/编辑/归档已接入现有 `/api/goals`、`/api/goals/home`、`/api/goals/{id}/archive` 端点；真实 `BackendAdminGoalRepository` 请求/响应测试、页面全流程 Widget 测试与 1493×722 亮/暗渲染审计均在本文件记录。未做真实部署环境联调，不以测试替身冒充线上证据。
>
> 本次只修前端闭环与目标页文字，未改后端 API/表/字段，未改管理端组织、人员、任务、首页、归档页、员工端、core 或生产入口文件。

Owner: `frontend--admin-goal` DSH（官方 provider=deepseek-official，model=deepseek-flash）
交付文件见文末「文件清单」。证据分级：代码 / 单元测试 / 控件测试 / 真实适配器请求响应 / 真实渲染截图。

主规格：`openspec/specs/frontend--admin-goal/spec.md`（8 Requirement / 23 Scenario）。

---

## 本轮闭环修复（实际缺陷与修复）

| 实际缺陷 | 修复 | 证据 |
|---|---|---|
| 目标池分页用本地过滤后的 `_pool.length` 作为 offset；上游混入已归档记录时会重复读取同一批服务端记录，候选可能永远翻不到后页 | 单独记录服务端已消费的 `_poolNextOffset`，按服务端实际返回条数推进；加载更多复用单个在途请求 | `goal_controller_test.dart` ▸「按服务端已消费条数翻页…」；真实适配器测试 ▸「页内偏移按服务端已返回条数跳过」 |
| 选择器只拿到首屏 20 条候选；确认整批名单时，位于后续分页的已选目标会被静默丢掉 | 打开选择器前读完余下分页（同一 `loadMorePool` 协调）；候选不完整时不打开选择器并提示失败；已选目标在候选中保持选中 | `admin_goal_page_test.dart` ▸「候选超过一页时选择器读取余下分页…」；`goal_controller_test.dart` ▸「选择器读取完全部分页…」；真实适配器 Widget 全流程（第二页选择并保存） |
| 保存版本冲突后 revision 仍是旧值，直接再点保存只会继续冲突，页面没有恢复入口 | 冲突时保留草稿并标记 `configRecoveryNeeded`；页脚给出「重新读取配置」，重新读取取得新 revision 后可再次保存 | `goal_controller_test.dart` ▸「版本冲突后重新读取配置可恢复…」；`admin_goal_page_test.dart` ▸「版本冲突后重新读取配置…」；真实适配器测试 ▸「保存冲突后重新读取配置取得新 revision…」 |
| 归档成功时用服务端权威配置 `resetDraft: true`，会丢弃用户尚未保存的展示草稿 | 归档时若草稿未保存，只更新已保存名单、剔除被归档目标并保留其余草稿；没有草稿时才按服务端结果收敛 | `goal_controller_test.dart` ▸「归档成功时保留未保存草稿…」；`admin_goal_page_test.dart` ▸「归档时未保存草稿不被丢弃…」 |
| 保存请求在途时仍可拖动/移出，成功回包会把请求发出后的新改动一起覆盖 | 写入期间冻结草稿编辑与刷新；控制器同时做本地拒绝，避免只靠控件禁用 | `goal_controller_test.dart` ▸「保存期间不允许再改草稿…」；保存期间选择器/把手/叉号均不可用 |
| 写入成功后再读用户目录失败，适配器把整次写入抛成失败，页面谎称“没保存” | 创建者显示名改为 best-effort；目录失败回退真实创建者 id，不影响目标列表、创建、编辑、保存配置、归档的成功结论 | 真实适配器测试 ▸「创建者目录读取失败不把目标列表或写入改判为失败」「写入成功但创建者目录读取失败：四种写入都不误报失败」 |
| 归档/保存推进世代号后，在途刷新直接 `return`，`正在刷新` 标记永久不消失 | 刷新记录自己的世代号，失效返回时只收掉本世代的标记 | `goal_controller_test.dart` ▸「刷新被写入作废时收掉刷新标记」「刷新被目标池写入作废时…」 |
| 归档成功但目标池重读失败时，没有统一的如实提示路径 | 保留本地已确认的归档结果与展示配置移除，同时记录 `poolReconcileFailure`；页面显示「修改已保存，但列表暂时无法刷新」 | `goal_controller_test.dart` ▸「归档成功但目标池重读失败…」；`admin_goal_page_test.dart` ▸「新建成功但列表重读失败…」 |
| 常驻解释文字过多：配置列副标题、只读权限长段、创建者记录说明、选择器范围说明、移出配置长提示 | 直接删除副标题/权限长段/表单说明/选择器范围说明，只保留字段、数量、危险确认、上限与失败恢复文字；无权限时以控件缺席与数据可读表达 | `admin_goal_page_test.dart` ▸「常驻解释文字已移除」「新建表单不再常驻说明」；1493×722 亮/暗截图 |

---

## 1. Requirement: 页面提供展示配置与未结束池两个列区

| Scenario | 实现位置 | 验证证据 |
|---|---|---|
| 两个列区可见 | `lib/admin/pages/admin_goal_page.dart` 两栏装配；`goal_display_config_column.dart` 标题「公司十大目标」；`goal_pool_column.dart` 标题恰为「目标池」 | `admin_goal_page_test.dart` ▸「展示配置列区与标题为『目标池』的表格列区同时存在」 |
| 未结束池不含已归档 | `goal_controller.dart` `_loadPool` / `_reconcilePool` 过滤非进行中；归档成功本地同步移除 | `goal_controller_test.dart` ▸「目标池不呈现已归档目标（即使上游混入）」；`admin_goal_page_test.dart` ▸「已归档目标不出现在目标池」 |
| 字段与状态范围 | `goal_table.dart`：目标原文/创建者/最近编辑时间/状态（+操作）；窄列使用带字段前缀的紧凑行，字段不消失；`GoalStatusLabel` 只显示两态 | `admin_goal_page_test.dart` ▸「目标池表格只呈现已确认字段与两态状态」「窄窗口下行内动作换行…」 |

## 2. Requirement: 十大目标与目标池两栏等高对齐

| Scenario | 实现位置 | 验证证据 |
|---|---|---|
| 两栏数据量不同 | `goal_two_column_layout.dart` 固定高度 Row + stretch；内容区各自滚动 | `admin_goal_page_test.dart` ▸「条目数明显不同时两栏仍上下对齐、等高」 |
| 一栏为空或尚未读取成功 | 空/加载/失败只改变 `AsyncRegion` 内容区，外框高度不变 | 同文件 ▸ 四种等高状态用例；1493×722 亮/暗审计测得两栏 590.5×674 且顶底一致 |

## 3. Requirement: 页面文字只保留操作所需信息

| Scenario | 实现位置 | 验证证据 |
|---|---|---|
| 只读用户 | 无写权限时不渲染新建/编辑/归档/选择/保存/拖动/X；删除列尾权限长段，不以另一句短解释替代 | `admin_goal_page_test.dart` ▸「部门老总只读…」（断言控件缺席、数据仍可读、无「仅可查看」长段） |
| 新建或选择表单 | `goal_edit_dialog.dart` 只留字段、错误与确认；`goal_picker_dialog.dart` 只留「已选 X/10」、候选、上限与失败；危险归档确认保留后果说明 | `admin_goal_page_test.dart` ▸「新建表单不再常驻说明」「常驻解释文字已移除」 |

## 4. Requirement: 展示配置从进行中目标中显式选取并排序

| Scenario | 实现位置 | 验证证据 |
|---|---|---|
| 选取与排序 | `applyConfigSelection` / `addToConfig` / `moveConfigEntry`；选择器确认后只改草稿，保存以服务端顺序收敛 | `goal_controller_test.dart` ▸「显式选取去重…」「拖动与键盘重排只改草稿顺序」；`admin_goal_page_test.dart` ▸「选择器列出进行中目标…」「目标池行的加入按钮…」 |
| 候选跨多页 | `ensurePoolComplete` + `_poolNextOffset`；候选未读完不打开选择器 | `admin_goal_page_test.dart` ▸「候选超过一页时选择器读取余下分页，已选目标不被静默丢弃」；真实适配器 Widget 全流程 |
| 超过十条 | `GoalDisplayConfigPolicy.maxEntries=10`；控制器与选择器双重拒绝并给文字 | `goal_controller_test.dart` ▸「超过十条不被接受…」「已达十条时…」；`admin_goal_page_test.dart` ▸「尝试选择第十一条…」 |
| 归档不自动补位 | `without` 紧凑前移；归档结果来自服务端事务，不自动补选 | `goal_models_test.dart` ▸ 紧凑前移/不补位；`goal_controller_test.dart` ▸「归档把状态变更与配置变更放在同一次提交…」 |

## 5. Requirement: 十大目标编辑采用拖动把手与圆形叉号

| Scenario | 实现位置 | 验证证据 |
|---|---|---|
| 管理员拖动展示顺序 | `ReorderableListView` + 左侧 `GoalDragHandle`；无上移/下移文字；释放只改草稿 | `admin_goal_page_test.dart` ▸「已入选行左侧有三横线把手…」「按住把手拖动…」「把手支持键盘…」 |
| 圆形叉号只移出配置 | `GoalRemoveButton` 圆形 X；只改草稿，不归档、不删除 | `admin_goal_page_test.dart` ▸「圆形叉号只把目标移出配置…」 |
| 无配置修改权限 | `GoalPermissionPolicy.effective` 按职位裁剪；控件缺席 | `goal_models_test.dart` ▸「部门老总即使被上游误报…」；`admin_goal_page_test.dart` ▸「部门老总只读…」 |

## 6. Requirement: 展示配置草稿保全与版本冲突恢复

| Scenario | 实现位置 | 验证证据 |
|---|---|---|
| 保存期间冻结草稿 | `configWriteBusy` / `canMutateConfigDraft`；保存或归档在途时把手、叉号、选择、保存与刷新不可改草稿 | `goal_controller_test.dart` ▸「保存期间不允许再改草稿…」；`admin_goal_page_test.dart` ▸ 保存失败与冲突用例 |
| 归档或刷新失败时保留草稿 | 归档按当前草稿决定是否 reset；只剔除被归档目标；刷新不覆盖草稿 | `goal_controller_test.dart` ▸「归档成功时保留未保存草稿…」「刷新不覆盖未保存草稿…」；`admin_goal_page_test.dart` ▸「归档时未保存草稿不被丢弃…」 |
| 版本冲突恢复 | 冲突标记 `configRecoveryNeeded`；页脚「重新读取配置」；读取后 revision 更新，可再次保存 | `goal_controller_test.dart` ▸「版本冲突后重新读取配置可恢复…」；`admin_goal_page_test.dart` ▸「版本冲突后重新读取配置…」；真实适配器测试与 Widget 全流程 |

## 7. Requirement: 目标的创建编辑与归档动作可验收

| Scenario | 实现位置 | 验证证据 |
|---|---|---|
| 管理员完成三个动作 | `createGoal` / `updateGoalText` / `archiveGoal`；表单失败保留输入；危险确认 | `admin_goal_page_test.dart` ▸ 新建/编辑/归档三条主流程；真实适配器 Widget 全流程 |
| 老总被拦截 | 页面不渲染入口；控制器本地拒绝，不发写请求 | `admin_goal_page_test.dart` ▸「部门老总只读…」；`goal_controller_test.dart` ▸「部门老总不发任何写请求…」 |
| 不引入审批 | 目标状态只有进行中/已归档；归档只有一个确认框 | `goal_models_test.dart` ▸「只有进行中与已归档两个取值…」；`admin_goal_page_test.dart` ▸「目标池表格只呈现已确认字段与两态状态」 |
| 写入成功但重读失败 | 控制器保留本地已确认结果，记录 `poolReconcileFailure`，不把重读失败改判为写失败；适配器用户目录读取 best-effort | `admin_goal_page_test.dart` ▸「新建成功但列表重读失败…」；`goal_controller_test.dart` ▸ 新建/归档重读失败；真实适配器测试 ▸ 目录失败四种写入 |

## 8. Requirement: 归档目标页只读可达且与编辑分离

| Scenario | 实现位置 | 验证证据 |
|---|---|---|
| 进入归档页 | 目标池「查看归档目标」→ 外壳 `onOpenArchive`（生产 `context.push`）→ 归档页 | `admin_goal_page_test.dart` ▸ 入口回调；`admin_goal_archive_page_test.dart` ▸ 真实导航；真实适配器 Widget 全流程进入并读取归档目标 |
| 归档页无编辑与恢复 | 归档页本体由 `frontend--admin-goal-archive` owner 交付；本页不内联归档列表或恢复动作 | 交叉引用 `test/admin/goal_archive/**` 与 `coverage/frontend--admin-goal-archive.md`；本页测试断言无归档行键 |
| 返回保留来源状态 | 生产用 `push/pop`；目标页控制器不因返回重建 | `admin_goal_archive_page_test.dart` ▸「进入归档页再返回：目标页未保存草稿保留」；真实适配器 Widget 全流程返回 |

---

## 附：全量状态与边界

| 状态/边界 | 实现 | 证据 |
|---|---|---|
| 加载中 | 两栏各自 `AsyncRegion(loading)`，不互相顶替 | `admin_goal_page_test.dart` ▸「一栏加载中…」 |
| 读取失败 + 重试 | 每栏失败文字 + `重新读取`；同一加载协调 | ▸「未接入数据源…」「重试会真实重新读取目标池」 |
| 权限不足 | 两栏 denied；不发数据请求 | ▸「无查看权限…」 |
| 空结果 | 空态是成功，不显示假数据/假重试 | ▸「空目标池也保持等高并呈现空态」；`goal_controller_test.dart` ▸「一栏为空是成功的空…」 |
| 分页与末页 | `hasMore` 显式；按服务端消费条数推进；失败保留已加载内容 | `goal_controller_test.dart` ▸ 分页三例；真实适配器测试 ▸ 页内偏移 |
| 过期响应 / 页面离开 | 两栏世代号；dispose 后不通知；失效刷新收标记 | `goal_controller_test.dart` ▸ 过期响应、dispose、刷新标记三例 |
| 刷新保留草稿 | 刷新不覆盖未保存草稿；服务端配置变化时如实提示 | `goal_controller_test.dart` ▸ 两条刷新草稿用例 |
| 提交中 / 重复提交 | 表单/选择器确认在提交中禁用；控制器守卫 creating/busy/configSaving/archiving | 代码 + Widget 用例；表单确认按钮提交中禁用 |
| 长文本 | 复用 `AdminOverflowText`，放不下才出现全文浮层，Escape 关闭 | `admin_goal_page_test.dart` ▸ 三条长文本用例 |
| 两主题与 1493×722 | 真实外壳 + 真实字体渲染；两栏等高、动作可命中、无溢出 | `admin_goal_visual_audit_test.dart` ▸ 亮/暗两图；`.cache/ui-audit/admin-goal-closure/` |
| 窄屏 | 两栏并排，内容区滚动；目标池窄列转紧凑行 | ▸ 1024 宽用例；现有 1024/1366 审计通过 |

---

## 验证记录（本轮实际执行）

```bash
# 工作目录：pandora_actions
dart format lib/admin/features/goal lib/admin/pages/admin_goal_page.dart test/admin/goal test/api_admin/goal
flutter analyze --no-pub lib/admin/features/goal lib/admin/pages/admin_goal_page.dart test/admin/goal test/api_admin/goal
flutter test --no-pub --concurrency=1 test/admin/goal test/api_admin/goal
flutter test --no-pub --concurrency=1 test/admin/ui_audit/web_final_audit_render_test.dart
flutter test --no-pub --concurrency=1 test/admin/shell/admin_page_dependencies_wiring_test.dart test/admin/shell/admin_routes_test.dart test/admin/shell/admin_admission_test.dart
```

结果：

| 检查 | 结果 |
|---|---|
| analyze | No issues found |
| `test/admin/goal` + `test/api_admin/goal` | 119 个用例全部通过 |
| 既有最终 UI 审计 | 36 个用例全部通过（目标页 1024/1366、1.0/1.3 与选择浮层） |
| 管理端外壳相关 | 23 个用例全部通过 |
| 1493×722 亮/暗截图 | `goal-1493x722-light.png`、`goal-1493x722-dark.png`；两栏均 590.5×674、顶底对齐、动作在视口内 |

真实适配器证据：`test/api_admin/goal/backend_goal_repository_test.dart` 通过共享 `BackendApi` 与生成客户端发出真实 HTTP 请求（仅替换 HTTP 客户端），覆盖 0 基分页、页内偏移、用户目录失败、revision 保存、归档事务查询、冲突后重新读取版本、四种写入成功但目录读取失败。
Widget 全流程证据：`test/admin/goal/admin_goal_backend_flow_test.dart` 使用真实 `BackendAdminGoalRepository`/`BackendGoalArchiveRepository` 与有状态 HTTP 服务端，完成读取→新建→编辑→第二页候选选择→保存→版本冲突恢复→归档→归档页读取→返回。

## 未完成 / 外部依赖（不得当作已完成）

1. **真实部署环境联调未做**：本轮用真实适配器 + HTTP 替身验证请求/响应与页面闭环；未连接部署后端、未用真实账号/MySQL 复验，不冒充线上联调。
2. **真实浏览器手势未做**：拖动落点、边缘滚动只在 Flutter Widget 测试验证；未在 Chrome/Edge 中做人工拖动录像。
3. **目标原文长度上限与目标池默认排序键**仍由后端契约决定；前端只做非空校验，不自行发明长度限制。
4. **归档页本体**归 `frontend--admin-goal-archive` owner；本页只负责入口、`push/pop` 与返回后状态保留，未修改归档页文件。

## Pending decisions（留给父裁决）

1. 真实部署环境的权限拒绝、目标池大数据量与并发冲突仍需线上复验。
2. 目标池默认排序键未在规格中定义；前端按服务端顺序呈现，不做本地重排。
3. 归档页 owner 的契约文档与实际生产 `push/pop` 已一致；若后续外壳改为 `go`，需重新验证返回时草稿保留。

## 文件清单（本 owner 本轮只写这些）

实现：
- `lib/admin/pages/admin_goal_page.dart`
- `lib/admin/features/goal/goal_controller.dart`
- `lib/admin/features/goal/goal_models.dart`
- `lib/admin/features/goal/goal_repository.dart`
- `lib/admin/features/goal/goal_navigation.dart`
- `lib/admin/features/goal/api/backend_goal_repository.dart`
- `lib/admin/features/goal/widgets/`：`goal_two_column_layout.dart`、`goal_column_frame.dart`、`goal_async_phase.dart`、`goal_table.dart`、`goal_drag_handle.dart`、`goal_remove_button.dart`、`goal_edit_dialog.dart`、`goal_picker_dialog.dart`、`goal_display_config_column.dart`、`goal_pool_column.dart`

测试：
- `test/admin/goal/admin_goal_page_test.dart`
- `test/admin/goal/admin_goal_archive_page_test.dart`
- `test/admin/goal/admin_goal_backend_flow_test.dart`
- `test/admin/goal/admin_goal_visual_audit_test.dart`
- `test/admin/goal/goal_controller_test.dart`
- `test/admin/goal/goal_models_test.dart`
- `test/admin/goal/fake_goal_repository.dart`
- `test/api_admin/goal/backend_goal_repository_test.dart`

记录：
- 本文件
- `.cache/ui-audit/admin-goal-closure/REPORT.md`
- 截图 `.cache/ui-audit/admin-goal-closure/goal-1493x722-light.png`、`goal-1493x722-dark.png`

未修改：归档页/`features/goal_archive/**`、组织、人员、任务、首页、员工端、`core/**`、`backend/generated/**`、根 `tasks.md`/`verification.md`、`front_change_summary.md`、`QUESTIONS.md`、archives、Git。
