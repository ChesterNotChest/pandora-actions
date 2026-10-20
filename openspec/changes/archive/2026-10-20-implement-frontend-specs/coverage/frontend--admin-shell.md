# Coverage — frontend--admin-shell

> 2026-10-18 更正：公司十大任务手选配置需求已撤销，管理端导航不再保留其专属业务入口；任务管理入口仍保留，但不再承载该配置。该清退已在 `openspec/changes/align-home-dashboard-content` 完成并验证：导航说明改为“任务增删改查、筛选、状态与权限”，任务页的 `AdminTaskSection`/`initialSection`/配置面板已移除，证据见 `.cache/ui-audit/home-data-final/admin-cleanup-report.md`。下方涉及「公司十大任务入口保留」的记录仅为历史快照，不再代表当前代码。
>
> 当前接入状态（2026-10-18）：用户已恢复真实 API 接入，Q-96 已清退。现有 dev 接口的生产装配、逐页映射、实际联调证据及服务端缺口统一见 [api-integration.md](../api-integration.md) 和 [verification.md](../verification.md)。下方 owner 阶段关于 API 后置、空契约或待父执行的描述仅对应原快照，不代表当前状态。

Owner: `frontend--admin-shell` DSH（官方 provider=deepseek-official，model=deepseek-flash）。
主规格：`openspec/specs/frontend--admin-shell/spec.md`（sha256 `51a995ce0f0f3d69b7f646ed614fc25c05e88b4ab0a6d6f138b84266600c317c`）。
契约：`.cache/frontend-implementation/contracts/frontend--admin-shell.md`。
本文件只记录本 owner 的实现、证据与真实剩余问题；不修改根 `tasks.md` / `QUESTIONS.md`，不做 Git 提交。

## 0. 本 owner 实际执行结果（self_check，danger-full-access 已授权）

命令（工作目录 `E:\AI\pandora-actions`）：

```powershell
python .cache/frontend-implementation/self_check.py frontend--admin-shell
```

| 项 | 结果 | 证据 |
|---|---|---|
| analyze | `exit=0`，`Analyzing 3 items... No issues found! (ran in 2.5s)` | `.cache/frontend-implementation/self-check/frontend--admin-shell/analyze.log` |
| test | `exit=0`，`00:15 +90: All tests passed!`（90 例全部通过，0 失败；含 3 条目标页↔归档页导航用例） | `.cache/frontend-implementation/self-check/frontend--admin-shell/test.log` |

上述数字为集成审查后（第四轮：产品视图去交付细节 + 归档返回上下文）的最终一次运行；更早两轮分别为 87 例通过。

复现说明：本 owner 沙箱已由父切换为 danger-full-access，上述命令由本 DSH 亲自执行（helper 先输出
`Waiting for a Flutter validation slot...` 再串行跑 analyze/test，未与全库 Flutter 或发布构建并行）。
以下各节状态列中的「已通过」均指该次运行（analyze 范围正是本 owner 的三处路径：
`lib/admin/shell`、`lib/admin/admin_app.dart`、`test/admin/shell`）。

## 1. 交付文件

| 文件 | 内容 |
|---|---|
| `pandora_actions/lib/admin/admin_app.dart` | 应用根（const 可测试；解析 RuntimeScope → 共享会话；不导入 field） |
| `pandora_actions/lib/admin/shell/admin_session.dart` | 会话/准入端口、快照、职位、准入守卫、会话 scope |
| `pandora_actions/lib/admin/shell/admin_auth_adapter.dart` | `AuthSessionController` → 外壳准入端口适配（对接 client-entrypoints 契约） |
| `pandora_actions/lib/admin/shell/admin_routes.dart` | 路径常量 + `GoRouter` 工厂（准入重定向、`/login` 等待恢复） |
| `pandora_actions/lib/admin/shell/admin_nav.dart` | 闭环分组与 6 个导航条目注册表 |
| `pandora_actions/lib/admin/shell/admin_nav_rail.dart` | 左侧导航栏、条目控件、会话页脚 |
| `pandora_actions/lib/admin/shell/admin_shell.dart` | 左导航 + 右工作区外壳；未准入占位（fail-closed） |
| `pandora_actions/lib/admin/shell/admin_work_area.dart` | 工作区与工作区矩形 scope（浮层限位） |
| `pandora_actions/lib/admin/shell/admin_page_bindings.dart` | 7 条业务路由 → 真实页面类绑定；未接入说明视图；会话→页面职位事实注入 |
| `pandora_actions/lib/admin/shell/admin_login_gate.dart` | 无 RuntimeScope 时的登录路由兜底视图（如实说明未接入/不可用） |
| `pandora_actions/lib/admin/shell/admin_long_text.dart` | 管理端只读长文本：悬停/键盘浮层、工作区限位、Escape、纵向滚动到末尾 |
| `pandora_actions/test/admin/shell/**` | 8 个测试文件 + 测试替身（`support/admin_shell_test_support.dart`） |

## 2. Requirement / Scenario → 实现 → 证据

证据分级：`单测/控件测试（已由本 DSH 执行通过，见 §0）`、`代码审查`、`已通过（self_check 见 §0）`。
本 owner 的 analyze 与 90 例测试均已在本机实际运行通过；个别需要浏览器/真机或真实后端的证据仍按第 5 节标注为未完成。

### Requirement: 管理端采用左侧导航加右侧工作区

| Scenario | 实现 | 证据 | 状态 |
|---|---|---|---|
| 布局 | `AdminShell`（`Scaffold(Row[AdminNavRail(240/窄屏 200), Expanded(AdminWorkArea(padding 24))])`）；`AdminWorkArea` 公布工作区矩形 | `test/admin/shell/admin_shell_layout_test.dart`：左导航在左、工作区在右、二者不重叠同高；7 条路由都在同一外壳内；窄屏 720px 与文字放大 1.6 倍仍保留文字标签且无溢出异常；工作区 24 边距与 `AdminWorkAreaScope.boundsOf` 一致 | 已通过（self_check 见 §0） |

### Requirement: 导航按业务闭环组织

| Scenario | 实现 | 证据 | 状态 |
|---|---|---|---|
| 导航按闭环分组 | `AdminNavGroup{overview 概览, organization 组织与人事, operation 目标与任务, system 系统与运行时}` + `AdminNav.groupedItems`（6 项：首页 / 人员管理 / 组织架构 / 目标管理 / 任务管理 / 系统信息）；`AdminNavRail` 按分组渲染；分组名与条目名保证不同名 | `admin_nav_test.dart`：分组顺序与映射逐项断言、分组覆盖全部条目且不重叠、分组名≠条目名；导航高亮（`selectedFor`）与站点根精确匹配 | 已通过（self_check 见 §0） |

分组取值属实现决定（规格：「按闭环来组织即可」），见第 4 节 Pending decision 1。

### Requirement: 管理端导航提供目标管理入口

| Scenario | 实现 | 证据 | 状态 |
|---|---|---|---|
| 目标管理入口可达 | `AdminNav.goals`（`/goals`）→ `AdminGoalPage`（`AdminPageBindings.production`） | `admin_nav_test.dart`：点击 `admin-nav-goals` 后渲染目标页、选中态正确；`admin_page_bindings_test.dart`：production 覆盖全部 7 条路径 | 已通过（self_check 见 §0） |
| 公司十大任务入口已清退（当前） | `AdminNav.tasks` 仅承载任务增删改查；说明不再含公司十大任务配置；`AdminTaskPage` 已移除 `AdminTaskSection`/`initialSection` 与配置面板 | `admin_nav_test.dart` 断言任务入口说明含“任务增删改查”且不含“公司十大任务”；`admin_task_page_test.dart` 负向回归断言无配置入口且任务管理仍可用 | 已完成（`align-home-dashboard-content`，详见 admin-cleanup-report） |
| 公司十大任务入口保留（历史快照） | `AdminNav.tasks`（`/tasks`，说明含「公司十大任务设置」）→ `AdminTaskPage`（页内含 `AdminTaskSection.companyTopTasks`）；未新增/替换/删除导航项 | `admin_nav_test.dart`：任务条目存在、路径 `/tasks`、说明含「公司十大任务」、点击进入任务页；目标条目与任务条目是两个独立条目 | 已被当前清退取代，仅历史证据 |
| 不扩大操作权限 | 外壳不提供任何业务动作、不做客户端授权；导航可见性对四个已准入职位一致；页面动作仍按 `backend--role-permission` 由服务端判定；职位事实注入仅用于页面呈现入口（`personnelPositionOf` / `taskPositionOf`，注释明确不替代授权） | `admin_nav_test.dart`：四种职位下 6 项均可见；外壳内无「新建/编辑/删除/归档/重置密码/保存」文本；`admin_admission_test.dart`：获准入的老总/队长页面上无业务写动作文本；`admin_auth_adapter_test.dart`：准入只取服务端 `AdminAdmission`，职位名只做展示映射（别名/变体一律 null，不猜） | 已通过（self_check 见 §0） |

### Requirement: 管理端登录须具备职位准入资格

| Scenario | 实现 | 证据 | 状态 |
|---|---|---|---|
| 允许的职位 | 准入结论只取后端：`AuthSessionControllerAdminPort`/`mapAdminSessionState` 读 `AdminAdmission.granted` + `endpoint.isAdmin`；`AdminAccessGuard.allowsWorkspace` 放行；`AdminRoutes` 重定向 | `admin_auth_adapter_test.dart`：`granted` 映射为 admitted 并进入工作区（真实 `AuthSessionController` + `InMemorySessionStore`）；「准入只取服务端事实」组：四个允许职位名经真实适配器逐一进入工作区；**不按职位名自行判定**（职位名「员工」+ 服务端 `granted` 仍以服务端结论为准进入工作区；职位名「管理员」+ 服务端 `denied` 不进入）；`admin_admission_test.dart`：四个允许职位进入工作区 | 已通过（self_check 见 §0） |
| 拒绝员工 | 员工端会话 → `unavailable`；管理端 `AdminAdmission.denied` → `deniedNotEligible` + 提示「没有管理端登录资格」；`AdminLoginGate`/`adminLoginStatusMessage` 展示原因；工作区由 `AdminShell` fail-closed 占位 | `admin_admission_test.dart`：员工凭正确凭据不进工作区、无导航、无业务数据，提示文案存在；深层地址仍停在登录页；`admin_routes_test.dart` 同断言；`admin_auth_adapter_test.dart`：真实控制器恢复出 `denied` 会话（控制器会清除记录并给出准入失败）时停在登录页并显示准入失败文案 | 已通过（self_check 见 §0） |
| 准入不扩大业务权限 | 准入只控制「能否显示工作区」；外壳与页面均无按职位放行的业务动作；职位仅作界面提示 | 同「不扩大操作权限」证据；另 `admin_admission_test.dart`：普通业务权限不足（FORBIDDEN）**不**触发退出管理端，`reportAdmissionDenied` 未被调用；`admin_auth_adapter_test.dart`「准入只取服务端事实」组：职位名「管理员」+ 服务端 `denied` 不进入工作区、职位名「员工」+ 服务端 `granted` 以服务端结论为准（前端不按职位名裁决） | 已通过（self_check 见 §0） |
| 降级后退出管理端 | 请求层上报 → `AdminSessionPort.reportAdmissionDenied` → `AdminAccessGuard`：记录提示、调用 `clearAdminSession()`（每拒绝事件一次）、`allowsWorkspace=false`；`AuthSessionControllerAdminPort` 经 `handleFailure(AppFailure.admissionDenied)` 清**管理端**本机会话键；路由回 `/login`；员工端路由/会话不参与 | `admin_admission_test.dart`：降级后工作区消失、登录页显示「管理端登录态已清除」、`clearAdminSessionCalls == 1`、`fieldSessionActive` 仍为 true；`admin_auth_adapter_test.dart`：真实共享控制器下 `store.contains(admin)==false` 且 `store.contains(field)==true`；`admin_session_guard_test.dart`：守卫单元行为（含释放后不再响应） | 已通过（self_check 见 §0） |
| （规格新增段）恢复期间不误判 | `AdminRoutes` 对 `checking` 不重定向；`AdminShell` 渲染无动画占位 | `admin_admission_test.dart`：恢复中不显示工作区、不跳登录页、提示「正在确认管理端准入…」；结论到达后按结论进入工作区 | 已通过（self_check 见 §0） |

### Requirement: 管理端只读长文本可通过鼠标与键盘完整阅读

| Scenario | 实现 | 证据 | 状态 |
|---|---|---|---|
| 表格中的长姓名或电话号码 | `AdminOverflowText`：单行 + 省略号保持列布局；`MouseRegion` 悬停**或** `Focus` 键盘焦点到达即显示 `AdminFullTextOverlay`；浮层内容与锚点同一字符串；无输入控件、不写剪贴板 | `admin_long_text_test.dart`：未溢出时不显示；溢出时列宽与相邻列位置在悬停前后不变、锚点 `maxLines==1` 且 `ellipsis`；悬停显示完整原文；Tab 键与可注入 `FocusNode` 两种键盘路径；电话号码 `010-0001234` 逐字符一致（保留区号与前导零）；组件内只有 readOnly 的可编辑文本、无 `TextField`/`TextFormField` | 已通过（self_check 见 §0） |
| 完整阅读浮层的长内容 | 浮层用 `OverlayPortal` 定位，矩形与工作区矩形求交后限位（无 scope 时退回浮层范围）、长内容 `SingleChildScrollView` 滚动、`Escape` 关闭、位置在锚点上下方且不与该矩形重叠 | `admin_long_text_test.dart`：浮层矩形完全落在 `AdminWorkArea` 内且与锚点矩形不重叠；长原文可 `jumpTo(maxScrollExtent)` 读到末尾且全文完整；Escape 关闭；指针移出收起；`AdminScrollableText` 段落无 `maxLines` 限制并可滚到末尾、无溢出时不强制可滚动 | 已通过（self_check 见 §0） |

### 边界与依赖（规格「边界与依赖」段）

| 要求 | 实现 | 证据 | 状态 |
|---|---|---|---|
| 目标页/归档页行为归各自规格，本规格只管入口 | 仅注册 `/goals` 与 `/goals/archive` 路由并绑定 owner 页面；归档入口由目标页 `onOpenArchive` → `openGoalArchive`（`push`，保留目标页位置与未保存编辑），归档页 `onBack` → `returnFromGoalArchive`（有栈则 `pop`，深链无栈则 `go('/goals')`）；导航无归档项 | `admin_nav_test.dart`：导航与外壳均无归档入口/控件；`/goals/archive` 是 `/goals` 子路径；`AdminNav.selectedFor('/goals/archive')` 命中的是目标管理；`admin_goal_archive_navigation_test.dart`：进入归档页后目标页 `initState` 计数仍为 1、State 实例不变，返回后仍不变（不重建）；深链直达归档页时返回回到目标页；导航栏无归档入口 | 已通过（self_check 见 §0） |
| 员工端登录与导航不受本规格约束 | 管理端产物不导入 `lib/field/**`；员工端路径不在管理端路由表；降级只清管理端会话键 | `admin_routes_test.dart`：管理端路由不含 `/calendar`、`/journal`、`/personal-top-tasks`、`/ai`、`/profile`；`admin_auth_adapter_test.dart`：员工端会话键在降级后仍存在 | 已通过（self_check 见 §0） |
| 视觉遵循 `standard--frontend-visual-style` | 外壳/浮层/登录兜底只用 `Theme.of(context).colorScheme` 语义角色与 Material 原语；图标统一 Material outlined 系列；圆角 12/20、工作区间距 24；未硬编码色值、未新建配色或字体常量 | 代码审查（`admin_shell.dart`、`admin_nav_rail.dart`、`admin_work_area.dart`、`admin_long_text.dart`、`admin_login_gate.dart`）；纸面色板由 design-language owner 的 `core/theme/app_colors.dart`/`app_tokens.dart`/`app_theme.dart` 提供 | 代码完成，主题联动待父验收 |
| 应用内路径不重复 `/admins` 前缀 | 全部路径常量以 `/` 开头，`AdminRoutes.deploymentBaseHref` 仅供文档/断言；前缀由 `--base-href=/admins/` 处理 | `admin_nav_test.dart`：断言无路径包含 `/admins` | 已通过（self_check 见 §0） |

## 3. 其他 Requirement 级证据（跨 owner 集成）

| 内容 | 实现 | 证据 | 状态 |
|---|---|---|---|
| 7 条正式路由接入真实页面（不以占位替代） | `AdminPageBindings.production` 绑定 `AdminHomePage`、`AdminPersonnelPage`、`AdminOrganizationPage`、`AdminGoalPage`、`AdminGoalArchivePage`、`AdminTaskPage`、`AdminSystemPage`；未绑定时只呈现通用不可用状态 `AdminUnavailablePage`（无业务内容、无成功提示，也不含 capability/文件位置/接入方式等交付细节） | `admin_page_bindings_test.dart`：`production.unboundPaths` 为空、每条路径都有构建器；`unbound` 绑定下逐路径渲染 `AdminUnavailablePage.viewKey`；断言界面不含 `frontend--`、`capability`、`lib/admin`、`AdminPageBindings`、`尚未接入`、`接入方式`、`路由 ` 等交付字样 | 已通过（self_check 见 §0） |
| 会话职位事实交给需要它的页面 | `AdminSessionConsumer` + `personnelPositionOf`/`taskPositionOf` 注入人员页 `viewer`、任务页 `actor` | `admin_page_bindings_test.dart`：映射覆盖 5 个职位取值且未知为 null；`admin_auth_adapter_test.dart`：工作区内页面读到「职位：管理员」 | 已通过（self_check 见 §0） |
| 共用登录界面（唯一实现） | 有 `RuntimeScope` 时 `AdminApp` 用 `SharedLoginPage(variant: LoginVariant.admin)`；无运行时注入时才用 `AdminLoginGate` 兜底 | `admin_auth_adapter_test.dart`：`SharedLoginPage` 渲染且 `AdminLoginGate` 不存在，账号/密码/提交键存在，未连接后端时不进入工作区 | 已通过（self_check 见 §0） |
| `AdminApp` const 可测试、不导入 field | `const AdminApp()`；`session`/`bindings`/`loginBuilder`/`router`/`initialLocation` 全可注入 | `admin_page_bindings_test.dart`：`const AdminApp()` 构造与默认绑定断言、无准入不进入工作区；`admin_routes_test.dart`：默认（未连接）端口报告不可用 | 已通过（self_check 见 §0） |

## 4. Pending decisions（实现决定，需父/需求方确认）

1. **闭环分组取值**：规格把分组留给实现，当前取「概览（首页）/ 组织与人事（人员管理、组织架构）/ 目标与任务（目标管理、任务管理）/ 系统信息（系统信息）」。若需求方另有闭环划分，只需改 `AdminNav.groups`/`groupedItems`。
2. **「公司十大任务」入口的承载方式（已解决，历史决策）**：原记录为保留为「任务管理」条目（`/tasks`，页内含公司十大任务设置区），未单列第二个导航项，也未改名为目标；归档目标**不是**导航项：只由目标管理页 `openGoalArchive`（`push`）进入，`returnFromGoalArchive` 返回（有栈回退以保留目标页状态，深链回 `/goals`）。`align-home-dashboard-content` 已清退该配置：任务管理入口只承载任务增删改查、筛选、状态与权限，不再有配置设置区；此条仅保留历史决策。
3. **窄屏策略**：只把导航栏从 240 收窄到 200，保留文字标签；不改底部导航/抽屉（管理端保持左导航右工作区，不套用员工端触摸形态）。
4. **长文本浮层交互**：无关闭按钮（Escape / 指针移出 / 失焦关闭）、不写剪贴板、不提供自动滚动；组件为管理端专用，未复用员工端 `core/ui` 的自动滚动/拖动控件（规格明确要求管理端 SHALL NOT 套用）。
5. **职位事实与授权的边界（第二轮按父指示收紧）**：
   - 管理端准入**只**取服务端事实 `AdminAdmission`（`granted` 才放行），职位名不参与准入，也不参与任何外壳级授权；
   - `AdminPosition.tryParse` 只接受既有取值（枚举名或规格中文职位名，仅容忍首尾空白），**别名/大小写/分隔符变体/模糊值一律返回 null**，不猜测、不落到默认职位；
   - `personnelPositionOf` / `taskPositionOf` 把职位事实交给页面，仅用于「是否呈现写入口」的取舍，页面与服务端仍各自独立授权；无法识别时传 null，页面按身份未知处理（不提供写入口）。
6. **登录兜底视图**：无 `RuntimeScope`（例如测试或未接入运行时）时 `/login` 显示 `AdminLoginGate` 的现状说明，**不**提供第二套登录表单、绝不自动进入工作区。

## 5. 未完成 / 外部依赖（不得视为已完成）

### 第四轮（最新）：集成审查修复

   - **产品视图泄露交付细节**：原 `AdminUnboundPage` 把 capability 名、`lib/admin/...` 文件位置与
     「如何绑定」写进界面。已改为通用不可用状态 `AdminUnavailablePage`（`const` 无参 + `viewKey`）：
     只说明「该页面暂时不可用」，不含 capability / 文件路径 / 路由字符串 / 接入方式 / 「尚未接入」等字样，
     也不显示业务内容或成功提示；绑定完整性仍由 `AdminPageBindings.unboundPaths` 在集成与测试层核对
     （`production.unboundPaths` 为空 + `unbound` 绑定下逐路径渲染该状态，并断言界面不含上述交付字样）。
     `AdminRoutes.capabilities` 保留为集成元数据（不在产品视图呈现）。
   - **归档返回上下文**：原实现用 `go` 进入 `/goals/archive`，会替换路由并重建目标页，丢失其位置与未保存编辑。
     现改为 public 导航策略 `openGoalArchive`（`push`）与 `returnFromGoalArchive`（`canPop → pop`，
     深链无栈 → `go('/goals')`），由 `AdminGoalPage.onOpenArchive` / `AdminGoalArchivePage.onBack` 注入；
     新增 `admin_goal_archive_navigation_test.dart` 用探针页证明：进入归档页后目标页 `initState` 计数仍为 1、
     State 实例不变，返回后仍不变（返回只做导航、不重建），深链直达时返回回到目标页，导航栏无归档入口。
   - 过程中的**非本 owner** 瞬时阻塞（不改他人文件，仅记录并复跑）：某次复跑时
     `lib/core/ui/pull_to_refresh.dart` 正被 design-language owner 改写（`_EmptyPullSurfaceState` 的 `_dragging`
     尚未声明），导致测试套件编译失败；该字段随后已在该文件第 357 行声明，立即复跑即 `exit=0 / 90 通过`。
     （同一现象的更早一例是 `lib/admin/pages/admin_personnel_page.dart` 的 `_openingDetail`，见第三轮记录。）

### 第三轮：真实测试暴露的行为失败与修复（已全部通过，见 §0）

   - 运行环境：`.cache/frontend-implementation/runtime-failures/frontend--admin-shell.log`（快照 `full-test-01`，当时全库仍在跑）列出本 owner 4 条失败：
     ① `admin_auth_adapter_test.dart` 的「准入结论未取得」用例断言了旧文案；
     ②④ `admin_nav_test.dart` / `admin_shell_layout_test.dart` 用 `find.text('系统信息')` 命中 2 个控件；
     ③ `admin_nav_test.dart` 的 `find.bySemanticsLabel('目标管理')` 找不到语义节点。
   - ①②④ 共同根因之一（文案）：公共 `AppFailure.adminAdmissionUnavailable().userMessage` 现在是
     「暂时无法确认管理端登录资格，请稍后重试。」，测试硬编码了旧措辞。
     **修复**：测试改为断言失败类型自身的 `userMessage`（`snapshot.message == failure.userMessage`，界面断言
     `find.text(adapter.snapshot.value.message!)`），不再复制 core 文案；行为断言未削弱（仍要求「如实呈现原因且不进入工作区」）。
   - ②④ 共同根因之二（同名干扰）：导航分组名 `系统信息` 与条目名 `系统信息` 同名，`find.text` 命中 2 个 `Text`。
     **修复**：分组名改为「系统与运行时」（分组是闭环名、条目才是页面名，并新增断言保证二者不同名）；
     条目标签断言改为按条目 key 定位（`admin-nav-<id>` 下的 `find.text`），不改行为断言。
   - ③ 根因：该用例依赖 `find.bySemanticsLabel` 经 `RenderObject.debugSemantics` 查找节点；
     **修复**：改为断言条目自身声明的无障碍信息（`Semantics.properties.label/hint/button/selected/onTap`，
     引擎据此生成语义节点），并补充「选中态随地址变化」断言；未降低要求（仍要求名称、说明、按钮语义与选中态）。
   - **顺带修复（真实失败暴露的失败关闭表面问题）**：`AdminShell` 未准入时的工作区占位原先显示自定义文案，
     与登录页文案不一致，导致「原因是否如实呈现」依赖渲染顺序。现在占位与登录页共用同一份
     `adminLoginStatusMessage(...)` 文案，并在非 `checking` 状态下以 post-frame 兜底 `go('/login')`
     （正常路径仍由路由重定向完成），保证「清除登录态后不展示受保护内容并返回登录页」在任何渲染顺序下成立。
   - 过程中两个**非本 owner** 的瞬时阻塞（不改他人文件，仅记录）：
     (a) 首次 self_check 的 test 因 `lib/admin/pages/admin_personnel_page.dart:162` 的 `_openingDetail` 未声明而
     8 个套件全部 load 失败；该文件随后由 personnel owner 补齐（该字段现已在第 61 行声明），复跑即通过；
     (b) 第二次 self_check 的 analyze 因并发 Flutter worker 占用 `E:\flutter\bin\cache\engine.realm`
     报 `Unable to determine engine version...`（工具链瞬时错误，非代码问题），再次运行即 `exit=0 / No issues found!`。
1. **真实业务 OpenAPI 为空**：各业务页默认端口显式失败（`BackendUnavailable`/`unavailable`），管理端真实读写联调**未完成**（Q-96 范围）——本 owner 未猜端点、未手写 DTO、未使用任何 Mock 或假数据。
2. **真实鉴权适配器未接入**：`core/api/adapters/auth_repository_adapter.dart` 当前恒返回 `UnavailableAuthRepository`，因此管理端登录-准入-降级的**端到端联调未完成**；本次只完成了与共享 `AuthSessionController` 的适配与本地行为验证（真实控制器 + `InMemorySessionStore`，不含任何 API Mock）。
   观察（不属本 owner、未改动 core）：共享控制器 `restore()` 对「管理端记录但准入不是 granted」一律清除并按
   `AppFailure.admissionDenied()` 收尾，因此「准入结论未取得」在**恢复路径**上显示为登录资格失败文案；
   本外壳只如实展示控制器给出的 `userMessage`，请求层 `handleFailure(adminAdmissionUnavailable)` 路径映射为
   `unavailable` 并如实呈现该失败类型自身的说明（已有单测与控件测试覆盖，且不再硬编码 core 文案）。
3. **本 owner 已自行执行 self_check（见 §0）**：analyze 与 90 例测试均通过。剩余需要**真实后端/浏览器**的证据见下面第 7、9 条；全库其余套件由父统一执行。
4. **`test/entrypoints_test.dart` 已由 client-entrypoints owner 更新**：现版本断言 `main_admin.main()` 渲染 `RuntimeScope` + `AdminApp`（不再断言旧占位文案与「前往二级路由」按钮），与本实现一致；本 owner 未修改该文件。另注：该 owner 另有 `core/auth/session_gate.dart`（包装式闸门 `SessionGate`），与本外壳的「路由重定向 + `AdminAccessGuard`」是在同一共享 `AuthSessionController` 上的等价判定（都已覆盖未登录/恢复中/准入不足/降级）；本规格按该 owner 契约 §8 推荐的路由方式实现，未叠加第二个闸门。
5. **同名重复类型**：`lib/admin/pages/admin_goal_archive_page.dart` 与 `lib/admin/features/goal/admin_goal_archive_page.dart` 都声明 `AdminGoalArchivePage`。本 owner 的路由绑定的是 `pages/` 下由 `frontend--admin-goal-archive` 交付的页面（AGENT-INSTRUCTIONS 第 6 条的页面路径约定），并已用 `show` 消歧；建议父确认唯一实现。
6. **视觉最终外观待验收**：外壳只消费 `Theme` 语义角色，纸面色板/字级由 design-language owner 落地；主题样例验收（两主题并排、对比度）属该 owner 与本规格视觉验收的共同项。
7. **浏览器/真机运行证据未采集**：窄屏、文字放大、鼠标悬停、键盘 Tab/Escape 的实机表现需按第 5 节构建后在浏览器复核（本 owner 已提供控件级行为测试）。
8. **管理端任务详情未新增路由**：`AdminTaskPage.onOpenTaskDetail` 未注入（页面自带详情呈现），因为既定管理端路由清单只有 `/`、`/personnel`、`/org`、`/goals`、`/goals/archive`、`/tasks`、`/system`；若需求方要求 `/tasks/:id` 深链，需先更新路由清单。
9. **已知限制（待实机复核）**：长文本浮层在锚点因**滚动**而移动时不会跟随（浮层只在溢出状态变化、悬停/焦点事件或会话变化时重算位置）。鼠标移出即收起，故影响有限；若浏览器复核发现明显错位，需改为跟随式定位（`CompositedTransformFollower` 或滚动监听）。
10. **浮层与工作区限位依赖 `AdminWorkAreaScope`**：工作区外的只读长文本（例如导航页脚）没有工作区约束，此时浮层以浮层自身范围为界；这符合「浮层限制在工作区内」只针对工作区内容的语义。

## 6. 验证命令（本 owner 已执行 §0 的两条；其余为父/端到端阶段）

```powershell
cd E:\AI\pandora-actions
python .cache/frontend-implementation/self_check.py frontend--admin-shell   # 已执行：analyze exit=0；test exit=0（90 通过）

cd E:\AI\pandora-actions\pandora_actions
flutter build web -t lib/main_admin.dart --release --base-href=/admins/ --no-web-resources-cdn   # 父：发布构建
```

本 owner 的 analyze 与测试证据见 §0 的日志路径；浏览器/真机与真实后端联调见第 5 节第 7 条。
