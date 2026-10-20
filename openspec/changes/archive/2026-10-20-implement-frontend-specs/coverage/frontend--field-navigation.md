# coverage: frontend--field-navigation

## 2026-10-18：切换动作移入真实页眉

两面根页面通过 `journalFaceHeaderActions` 各自提供页眉切换动作。外壳保留同一个 `JournalFaceController`、`JournalFacesHost` 懒加载和 `IndexedStack`，切换不重建两面的草稿或滚动状态；`FieldShell` 删除旧右下浮动覆盖层。动作图标表示目标面，tooltip 与语义明确“切换到日志”或“切换到个人十大任务”。

当前主规格、第 23 组任务和最新 [verification.md](../verification.md) 为准；下方关于右下角浮动翻转控件的内容仅是旧 owner 快照。

## 旧 owner 覆盖快照（历史）

> 当前接入状态（2026-10-18）：用户已恢复真实 API 接入，Q-96 已清退。现有 dev 接口的生产装配、逐页映射、实际联调证据及服务端缺口统一见 [api-integration.md](../api-integration.md) 和 [verification.md](../verification.md)。下方 owner 阶段关于 API 后置、空契约或待父执行的描述仅对应原快照，不代表当前状态。

规格：`openspec/specs/frontend--field-navigation/spec.md`（4 Requirement / 11 Scenario）
Plan 任务：`openspec/changes/implement-frontend-specs/tasks.md` 第 12 节（12.1–12.4）
Owner：frontend--field-navigation（员工端五顶层入口、外壳、日志双面翻转、可见性与生命周期、路由表 + 会话门接线）

## 本轮修复（集成审查：消除未实现占位 + 核对跨 owner 依赖）

### 1. `FieldPageActions.openProfileSection` 的 `UnimplementedError` 占位已消除

**审查结论**：该动作**没有任何调用方**（全库 grep：仅定义处与外壳接线处，
无页面调用）。它只是我为「我的」页分区预留的间接层，默认值却是一调用就抛
`UnimplementedError` —— 看起来有路可走，实际一按就崩。

**选定契约（明确且完整）**：**删除**该动作与 `FieldShell.onOpenProfileSection`，
而不是改成必填。理由：

* 「我的」的修改信息 / 修改密码是 `frontend--field-profile` 页面**内部**的分区
  （该 owner 的 `profile_section.dart` 明确「由页内在同一外壳内切换呈现」），
  同时已是可深链的**真实路由** `/profile/edit`、`/profile/password`
  → `FieldProfilePage(section:)`（由 `ProfileSectionResolver` + 页面槽位解析）。
  路由本身就是完整接线，不需要再套一层动作；
* 改成必填会**破坏 3 处他人测试**的构造调用（下面列出），而它们语义上并不需要它；
* 动作类现在只放「已真实接线且有调用方」的动作，构造参数全部必填，
  不再存在任何「默认值即未实现」的成员。

被删成员的 3 处他人构造点（核对时存在，均未传该参数，因此删除后**照常编译**）：

| 文件 | 行 | 现状 |
|---|---|---|
| `test/field/calendar/calendar_test_support.dart` | 110 | `FieldPageActions(openTaskDetail:…, openJournalDetail:…, setJournalFace:…, goToBranch:…)` → 无需改动 |
| `test/field/home/home_page_test.dart` | 659 | 同上 → 无需改动 |
| `test/field/home/home_page_test.dart` | 693 | 同上 → 无需改动 |

本范围同步改动：`field_page_actions.dart`（删成员与 `_unwiredProfileSection`、删
`profile_section` import）、`field_shell.dart`（删 `onOpenProfileSection` 参数与接线、
删 import）、`field_app.dart`（删接线与 `_profileSectionLocation`、删 import）、
`test/field/navigation/support/field_navigation_harness.dart`（删接线与 import）。
`/profile/edit`、`/profile/password` 的路由与解析**未动**，对应断言仍在
（`field_page_router_test`：分区命中同一页面且 `section` 正确、注入槽位生效）。
其它公开签名（`FieldPageActions` 的四个动作、`FieldShell` 的
`navigationShell`/`location`/`tabs`、`FieldPageSlots`、`FieldPageDependencies` 等）保持不变。

### 2. 跨 owner `go`→`push` 依赖：核对后仅 2 处仍存在

对当前工作树逐行核对（**只算可执行调用，注释不计**）：

| 文件 | 行 | 代码 | 是否仍需改 |
|---|---|---|---|
| `lib/field/features/journal/journal_navigator.dart` | **46** | `context.go(FieldRoutes.journalDetailPath(journalId));` | **需要** → `push`（根级 overlay） |
| `lib/field/features/journal/journal_navigator.dart` | **51** | `context.go(FieldRoutes.taskDetailPath(taskId));` | **需要** → `push`（根级 overlay） |
| `lib/field/features/journal/journal_navigator.dart` | 41 | `context.go(FieldRoutes.journalHistory);` | 不需要（栏内子路由） |
| `lib/field/pages/field_personal_top_tasks_page.dart` | 91（**文档注释**） | 注释说明「必须用 push」；可执行代码（95 行起）优先 `FieldPageActions.maybeOf(context)?.openTaskDetail` | **已被该 owner 修好**，无需改动 |
| `lib/field/navigation/field_shell.dart`（本 owner） | 247 / 249 | `context.push(...)`（任务详情 / 日志只读全文） | 已正确 |

### 3. 上一轮已修复的行为缺陷（保持）

| 问题 | 根因 | 修复 |
|---|---|---|
| **翻转后控件文案与面不一致** | 翻转只改面的共享控制器，而翻转控件画在 `FieldShell` 里、外壳**没有监听**该控制器 → 控件不重建 | 外壳监听 `JournalFaceController` 并 `setState`；把「当前面」随 `FieldJournalFaceScope` 下发，两个面宿主据此重建 |
| **从详情返回后日志面被重置回日志面** | 「按位置定面」把「同一面根的重建」也当成换面（外壳每次重建都以 `state.uri == /journal` 重新定面） | 只在**面根真的换了**时定面 |
| **同栏换路由时对已 deactivate 的宿主 `setState`** | 宿主在 `didChangeDependencies` 里写共享控制器，同帧触发祖先 `setState` | 宿主改为**只读**面状态 |

### 4. 上一轮修复的结构缺陷与测试接线（保持）

* 保活：`StatefulShellRoute.indexedStack` + 五个 `StatefulShellBranch`（每栏独立
  Navigator，页面只挂一次）；详情/只读全文是根级路由、用 `push` 打开。
* 测试接线：替身补 `session.restore()`（与生产启动一致）；有限 `pumpFrames`
  替代 `pumpAndSettle`（页面会**故意**持续呈现加载态）；探测页假加载改
  `Completer` 驱动（无定时器）；加载指示 Key 按路径区分；保活断言用
  `skipOffstage: false`。

## 交付文件

| 文件 | 作用 |
|---|---|
| `lib/field/navigation/field_routes.dart` | 全部员工端路由字符串（唯一权威） |
| `lib/field/navigation/field_branch.dart` / `field_tab.dart` / `field_tabs.dart` | 五个栏、栏目描述与栏目表（手绘轮廓图形） |
| `lib/field/navigation/field_branch_visibility.dart` | **新增**：每栏可见性作用域 + 栏页面包装 |
| `lib/field/navigation/journal_faces_host.dart` | **新增**：日志两面同入口宿主 |
| `lib/field/navigation/journal_face.dart` | 两面状态与翻转文案 |
| `lib/field/navigation/field_page_visibility.dart` | 可见性控制器与作用域 |
| `lib/field/navigation/field_page_dependencies.dart` | 页面依赖包（真实 `core/auth` 类型） |
| `lib/field/navigation/auth_session_profile_port.dart` | 真实会话 → 「我的」页退出端口适配 |
| `lib/field/navigation/field_page_actions.dart` | 页面导航动作（含页内分区、overlay 用 push） |
| `lib/field/navigation/field_page_slots.dart` | 页面接线点（默认全部真实页面） |
| `lib/field/navigation/field_page_router.dart` | 位置 → 页面解析（纯函数，可测） |
| `lib/field/navigation/field_shell.dart` | 外壳：五入口导航 + 栏可见性 + 翻转控件 |
| `lib/field/field_app.dart` | 路由表（`StatefulShellRoute`）+ 会话守卫/会话门装配 |

测试：`test/field/navigation/`（7 个测试文件 + 2 个支撑）。

## Requirement → 实现 → 验证

| Requirement / Scenario | 实现位置 | 验证证据 | 状态 |
|---|---|---|---|
| **R1 员工端底部导航** | `field_tabs.dart`（恰 5 项）、`field_shell.dart`（`NavigationBar`） | `field_tabs_test`「恰好五个入口…」「导航外观取自共用主题」；`field_page_router_test`「已登录时渲染五个入口与主页四宫格」 | 已实现 |
| R1.S1 导航入口构成 | 标签 主页/视图/日志/AI 分析/我的；`branchOrder` 与栏目表一致（断言） | 同上 + `field_page_router_test`「外壳的 branch 顺序与底部导航一致」 | 通过 |
| **R2 无导航不可达的顶层页面** | `topLevel`/`shellRoots`/`branchOf` + 五个 branch | `field_tabs_test`「栏根清单…」「遍历全部顶层页面…」；`field_shell_integration_test`「五个栏根逐个可达」 | 已实现 |
| R2.S1 遍历顶层页面 | 每栏一个栏根；分区与选择列表不是入口 | `field_page_router_test`「『我的』的页内分区复用同一页面，不是新的顶层入口」 | 通过 |
| **R3 日志页与个人十大任务面互为两面，可翻转切换** | `JournalFacesHost`、`FieldShellState.activeJournalFace`、`JournalFlipButton` | `field_journal_flip_test` 8 条 + `field_shell_integration_test` 2 条 | 已实现 |
| R3.S1 两个面 | 同一入口两个面根（`/journal`、`/journal/personal-top-tasks`） | 「从底部导航进入日志入口时呈现两个面其中之一」 | 通过 |
| R3.S2 翻转 | 翻转只改共享 `JournalFaceController`，**不换路由** | 「点击右下角翻转控件在两面之间切换」「翻转不换路由：另一面的页面留在树里」「通过 FieldPageActions 翻转与直接点控件等价」「从个人十大任务面进任务详情再返回，仍在同一面」「翻到另一面后切走再切回，仍停在那一面」 | 通过 |
| R3.S3 翻转控件有文字说明 | `JournalFaceTooltip` + Tooltip + Semantics | 「翻转控件有文字说明，指出切换后到达的面，且两面文案不同」 | 通过 |
| R3.S4 不恢复全任务列表 | 两面各由真实页面承载；无任务浏览/过滤/创建路由 | 「日志入口的两个面不出现全任务列表、全任务过滤或创建入口」+ `topLevel.length == 5` | 通过（结构层） |
| R3.S5 选择子流程不是全任务浏览 | 选择列表是 `FieldPersonalTopTasksPage` 的页内子流程 | `field_page_router_test`「未知位置不猜页面」（picker 路径返回 `null`） | 通过（路由层） |
| **R4 未选中页不产生常驻加载态与无效请求** | go_router 分支惰性构建 + 外壳每栏可见性控制器 + `TickerMode` | `field_shell_visibility_test` 11 条 + `field_shell_integration_test`「未访问过的栏不构建页面」 | 已实现 |
| R4.S1 未选中页没有常驻加载动画 | 非激活栏 `Offstage` + `isVisible=false` + `TickerMode(false)` | 「未选中页不呈现加载动画」 | 通过 |
| R4.S2 未选中页不发无效请求 | 未访问栏不构建；已访问栏离开时 `markHidden()` | 「未选中页不发无效请求，切回后只加载一次」「整个会话中其它栏从未被构建过」 | 通过 |
| R4.S3 切回只加载一次 | 切栏复用同一 State；`generation` 只在真实切换时递增 | 同上 + `field_shell_integration_test`「切走再切回，栏内页面仍是同一个 State」 | 通过 |
| R4.S4 加载随可见性结束 | `invalidate('hidden')` 递增代数，页面据此结束「进行中」 | 「加载过程中离开可见范围：不再呈现进行中，切回按当前数据决定」（断言 `loadCancelled == true` 且 spinner 消失） | 通过（外壳侧） |

## 保活正确性（本轮新增的关键回归测试）

| 断言 | 测试 |
|---|---|
| 切栏不把当前页克隆到其它栏（每页恰好一份） | `field_shell_integration_test`「切栏不会把当前页克隆到其它栏」 |
| 切走再切回是**同一个 State** | 同上「切走再切回，栏内页面仍是同一个 State（真保活）」 |
| 未访问过的栏不构建 | 同上「未访问过的栏不构建页面」 |
| 详情压在外壳之上，外壳与来源栏保留 | 同上「任务详情压在外壳之上，返回后来源栏与日志面原样保留」 |
| 详情返回后来源页是同一个 State | 同上「任务详情返回后，来源栏页面仍是同一个 State」 |
| 翻转两面各自保活、未翻到的一面不构建 | 同上「翻转不换路由，另一面首次翻到才构建」「反复翻转后两面的 State 都不重建」 |
| **结构守卫**：不得回归到「同一 child 挂多份」 | `field_entry_boundary_test`「路由表用 StatefulShellRoute.indexedStack」「外壳不再接收/复制路由 child，只把分支容器挂一次」（源码断言） |

## 会话门（不得绕过）

| 断言 | 测试 |
|---|---|
| 未登录停在登录页，工作区不构建 | `field_page_router_test`「未登录时停在登录页，工作区不构建」；`field_shell_integration_test`「未登录启动停在登录页」 |
| 未登录深链受保护位置被重定向回登录页 | `field_shell_integration_test`「未登录直接深链受保护位置被重定向回登录页」 |
| 登录成功才进工作区，退出回登录页 | 同上「登录成功后才进入工作区，退出后回到登录页」 |
| 缺 `RuntimeScope`：只渲染登录页，提交如实报不可用 | `field_page_router_test`「没有 RuntimeScope：只渲染登录页…」「提交登录会如实报不可用，绝不进入工作区」 |
| 依赖包携带真实会话类型 | `field_page_router_test`「页面依赖包携带真实会话」；`field_page_scope_test`「scope 存在时读到注入的真实会话」 |

## `FieldPageBuilder` 最终形式（公开契约，已定）

```dart
typedef FieldPageContext = FieldPageDependencies;      // = 路由交给页面的依赖包
typedef FieldPageBuilder = Widget Function(FieldPageContext context);
typedef FieldPageBuilderWithId = Widget Function(FieldPageContext context, String id);
```

**决定**：恢复为**带 `FieldPageContext` 参数**的形状（即首次发布的形状）。
理由：① 这是已经发布并被消费者按此编写的契约，上一轮改成无参是破坏性改动；
② 页面另有更可靠的读取方式 `FieldPageDependencies.of(context)`，两者一致，不冲突；
③ 恢复后**没有任何消费者需要改签名**。

消费者现状（已核对）：

| 消费者 | 用法 | 是否需要改 |
|---|---|---|
| `test/field/task_detail/task_detail_return_test.dart` | `FieldPageSlots(home: (FieldPageContext context) => …, taskDetail: (FieldPageContext context, String id) => …)` | **不需要**（恢复后正好匹配） |
| 本规格的 `test/field/navigation/*` | 同上形状 | 不需要 |
| `lib/field/pages/field_task_detail_page.dart:19` | 文档注释里仍写着「当前契约为 `Widget Function(String id)`」（无参时代的残留） | 仅注释措辞，建议该 owner 顺手改为 `Widget Function(FieldPageContext, String id)`；代码无需改 |

## 需父/其它 owner 配合的改动（本 owner 不越权改他人文件）

| 文件 | 位置 | 需要的改动 | 原因 |
|---|---|---|---|
| `lib/field/features/journal/journal_navigator.dart` | `openJournalRead`、`openTaskDetail` | `context.go(...)` → `context.push(...)` | `/task/:id` 与 `/journal/history/:id` 是**根 Navigator 上的 overlay**；用 `go` 会把外壳与五个栏的 Navigator 整个换掉，日志草稿、历史分页、日历所选日期全部丢失 |
| `lib/field/pages/field_personal_top_tasks_page.dart` | 约 87 行 | 同上，或改调 `FieldPageActions.openTaskDetail`（推荐） | 从该面点标题进详情再返回时，名单未保存的选择必须保留 |
| `test/field/task_detail/task_detail_return_test.dart` | `FieldPageSlots` 用法 | **无需改动**（`FieldPageBuilder` 已恢复 `(FieldPageContext)` 形状） | 契约恢复兼容 |
| `lib/field/pages/field_task_detail_page.dart` | 第 19 行文档注释 | 仅注释措辞（无参时代残留），代码无需改 | 与最终契约一致 |
| `test/entrypoints_test.dart` | `const FieldApp()` 冒烟断言 | 需适配「默认停在登录页」 | 会话门生效后不再直接进工作区 |

`openHistory`（`go('/journal/history')`）**不必改**：栏内子路由，`go` 保持在同一栏内。

## 本代理实际执行的验证（已通过，可复跑）

helper：`python .cache/frontend-implementation/self_check.py frontend--field-navigation`
（从 `E:\AI\pandora-actions` 运行；helper 自己排队 Flutter 槽位，测试 `--concurrency=1 --timeout=30s`）

| 检查 | 实际命令（helper 记录于 `result.json`） | 退出码 | 结果 | 日志 |
|---|---|---|---|---|
| analyze | `flutter analyze --no-pub lib/field/navigation lib/field/field_app.dart test/field/navigation` | **0** | `No issues found!`（4.9s） | `.cache/frontend-implementation/self-check/frontend--field-navigation/analyze.log` |
| test | `flutter test --no-pub --concurrency=1 --timeout=30s test/field/navigation` | **0** | **All tests passed!  85 passed / 0 failed**（38s） | `.cache/frontend-implementation/self-check/frontend--field-navigation/test.log` |

`result.json`（同一目录）记录了本次运行的 `source_hashes_before/after`（两者一致，
运行期间无源码漂移）、命令与退出码。
覆盖的 7 个测试文件：`field_entry_boundary_test`、`field_journal_flip_test`、
`field_page_router_test`、`field_page_scope_test`、`field_shell_integration_test`、
`field_shell_visibility_test`、`field_tabs_test`。

迭代过程（同一 helper，同一运行目录）：
1. 首次：analyze 1 error（`FieldNavigationTarget` 未导入）+ 2 warning；test 因编译失败 6 个文件未跑。
2. 第二次：analyze 0；test 77 passed / 8 failed（3 个 `pumpAndSettle` 超时 + 5 个行为/接线断言）。
3. 第三次：analyze 0；test 83 passed / 2 failed（加载指示 Key 串页）。
4. 第四次：analyze 0；test **85 passed / 0 failed**。
5. 第五次（删除无引用的 `field_nav_palette.dart` 后复跑）：analyze 0；test **85 passed / 0 failed**，无源码漂移。
6. 第六次（消除 `openProfileSection` 未实现占位后复跑）：analyze 0；test **85 passed / 0 failed**，无源码漂移。
   用例数始终 85，无删除场景、无 `skip:`。

## 未完成 / 外部依赖（不声称已完成）

1. **真实后端联调未完成**：业务 OpenAPI 仍为空（Q-96）；真实鉴权适配器仍为
   `UnavailableAuthRepository`（登录如实失败，不伪登录）。本规格**不接 HTTP Mock、
   不手写端点/DTO、不恢复已删除的 JSON 契约副本**；Q-97 的字段规则（长度/可空/校验边界）
   属于 profile/journal 页面 owner 的范围，本规格不定义也不推断任何字段规则。
2. **`go` 语义风险（需 `frontend--field-journal` owner 配合，本 owner 不越权改）**：
   `lib/field/features/journal/journal_navigator.dart` 第 **46**、**51** 行仍用
   `context.go(...)` 打开根级 overlay 路由（日志只读全文、任务详情），应改 `push`；
   在此之前，从日志页进任务详情/只读全文会重置分支状态。
   该文件第 41 行 `go('/journal/history')` 属栏内子路由，**不需要**改。
   `lib/field/pages/field_personal_top_tasks_page.dart` 的相关入口**该 owner 已修好**
   （第 91 行起是文档注释，可执行代码走 `FieldPageActions.openTaskDetail`）。
3. **无引用文件已删除**：`lib/field/navigation/field_nav_palette.dart`
   （迁移说明文件、无任何 import）已删除，删除后复跑 analyze/test 仍全绿。

## 报父的公共问题（非本 owner 目录，附复现线索）

**全库第一轮 1447 通过 / 162 失败后在刷新超时用例挂住**：从
`.cache/frontend-implementation/runtime-failures/*.log` 的进度行可见，长时间停在
`test/core/ui/pull_to_refresh_test.dart` 的
`刷新超时按失败处理，迟到响应不改写页面`（该文件第 356 行起，是一个纯 `test(...)`）。
本规格范围内 85 条用例 19–38 秒跑完、无挂起，因此挂起与本规格无关。
线索：该文件大量使用 `tester.pumpAndSettle()`（第 84/119/140/158/173/180/213/222/252/279/317/343/500/536/562 行等）；
若被测刷新组件在场时存在**持续动画或未结算的定时器**，`pumpAndSettle` 会一直等到
默认 10 分钟超时——与本规格本轮踩到的同一类问题（见上文「测试接线」）。
建议该 owner 用有限 `pump` 替代并断言明确状态；具体复现命令：
`cd pandora_actions && flutter test --no-pub --concurrency=1 --timeout=30s test/core/ui/pull_to_refresh_test.dart`。

## Pending decisions（需父裁决，不阻塞本规格独立实现）

1. **`/login` 之外的深链回跳**：登录成功后统一 `context.go('/')`，不记忆被守卫拦下的原始目标。
   若要求「登录后回到原深链」，由 entrypoints owner 决定是否在守卫里带 `redirect` 参数。
2. **`/journal/personal-top-tasks` 的 URL 与面状态**：翻转不换路由（保草稿），因此从该 URL
   翻回日志面后地址栏仍是 `/journal/personal-top-tasks`。深链进入该 URL 会先呈现个人十大任务面。
   若要求地址栏与面严格同步，需要牺牲两面保活，建议保持现状。
3. **`/profile/edit`、`/profile/password` 是否保留为真实路由**：当前为页内分区路由（复用同一页面）。
   若该 owner 改为不需要，删除两条 `GoRoute` 与两个常量即可，分区行为不变。
