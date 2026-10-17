# Coverage — frontend--admin-goal-archive

> 同步 dev 后的状态（2026-10-17）：目标、日志契约与生成客户端已随上游入库。下文 owner 阶段的“空契约／无生成客户端”描述是实施期历史，不能代表当前仓库；页面 API 绑定、真实联调及已登录最终镜像测量仍按 Q-96 后置。

> 主代理集成记录：本文件保留 owner 的分阶段观察；涉及“待父执行”、早期失败、构建及浏览器限制的旧结论，以 [verification.md](../verification.md) 中后续实际验证为准。真实 API 绑定、业务联调及依赖真实登录态的最终镜像性能测量按 Q-96 后置，不计作已通过。

Owner: `frontend--admin-goal-archive` DSH（独立 SPEC、独立实现）。
规格：`openspec/specs/frontend--admin-goal-archive/spec.md`（3 Requirement / 6 Scenario）。
契约：`.cache/frontend-implementation/contracts/frontend--admin-goal-archive.md`。
任务：`openspec/changes/implement-frontend-specs/tasks.md` 第 2 节（2.1 / 2.2 / 2.3）。

## 0. 交付文件

| 文件 | 内容 |
|---|---|
| `pandora_actions/lib/admin/pages/admin_goal_archive_page.dart` | 主类 `AdminGoalArchivePage`（`const` 可构造，`repository` 可选注入，默认 `UnavailableGoalArchiveRepository` 显式失败；`onBack` / `pageSize` / `isVisible` 可选） |
| `pandora_actions/lib/admin/features/goal_archive/goal_archive_models.dart` | 视图模型：`GoalLifecycle`（两态）、`GoalCreator`、`GoalSummary`、`GoalArchiveQuery`（查询状态恒为已归档） |
| `pandora_actions/lib/admin/features/goal_archive/goal_archive_repository.dart` | 应用层只读端口 `GoalArchiveRepository`、失败分类 `GoalArchiveFailureKind`/`GoalArchiveFailure`/`GoalArchiveException`、结果 `GoalArchiveReadSuccess`/`GoalArchiveReadFailure`、默认 `UnavailableGoalArchiveRepository` |
| `pandora_actions/lib/admin/features/goal_archive/goal_archive_controller.dart` | `GoalArchiveController`（ChangeNotifier）：首屏/刷新/追加/重试/可见性/视口驱动/失败分类/过期响应 |
| `pandora_actions/lib/admin/features/goal_archive/goal_archive_view.dart` | `GoalArchiveView` + `GoalArchiveRow`（页眉、只读摘要、异步区域、分页列表与页脚、宽窄布局） |
| `pandora_actions/lib/admin/features/goal_archive/goal_archive_full_text.dart` | 转出 `frontend--admin-shell` 的公共管理端长文本阅读件（`AdminOverflowText`/`AdminFullTextOverlay`/`AdminScrollableText`），本 feature 不保留第二套浮层实现 |
| `pandora_actions/lib/admin/features/goal_archive/goal_archive_texts.dart` | 界面文字唯一来源（空/失败/权限/准入/未认证/刷新/末页等） |
| `pandora_actions/test/admin/goal_archive/goal_archive_controller_test.dart` | 状态机测试（21 例） |
| `pandora_actions/test/admin/goal_archive/admin_goal_archive_page_test.dart` | 页面交互测试（20 例） |
| `pandora_actions/test/admin/goal_archive/goal_archive_full_text_reader_test.dart` | 归档页长文本完整阅读集成测试（4 例：列布局稳定、悬停浮层与工作区边界、移开收起、键盘焦点 + Escape） |
| `pandora_actions/test/admin/goal_archive/goal_archive_test_doubles.dart` | 测试替身（`Scripted*` / `Pending*`，仅测试使用） |

未修改：其它页面、两端 app、`core/**`、主题、`pubspec.yaml`、根 `tasks.md`、`QUESTIONS.md`；未执行任何 Git 操作。

## 0.1 执行证据（本 owner 实跑，非"待父跑"）

命令（`E:\AI\pandora-actions`，由 `.cache/frontend-implementation/self_check.py` 串行执行并占 Flutter 校验槽）：

```powershell
python .cache/frontend-implementation/self_check.py frontend--admin-goal-archive
```

| 检查 | 实际命令 | 退出码 | 结果 | 日志 |
|---|---|---|---|---|
| 静态分析 | `flutter analyze --no-pub lib/admin/features/goal_archive lib/admin/pages/admin_goal_archive_page.dart test/admin/goal_archive` | **0** | `No issues found! (ran in 2.9s)`：本范围 **0 error / 0 warning / 0 lint** | `…/self-check/frontend--admin-goal-archive/analyze.log`（run 副本与 sha256 见 `result.json`） |
| 单元 + 控件测试 | `flutter test --no-pub --concurrency=1 --timeout=30s test/admin/goal_archive` | **0** | `00:04 +45: All tests passed!` → **45 通过 / 0 失败**（21 控制器 + 20 页面 + 4 长文本），用时 4 秒（远低于 180 秒硬超时） | `…/self-check/frontend--admin-goal-archive/test.log` |
| 运行记录 | — | **0** | `run_id a493587210294accba5114ad85719d56`；`started_at 2026-10-16T18:49:06Z` → `finished_at 18:49:26Z`；`source_hashes_before == source_hashes_after`（证据对应当前 11 个文件哈希） | `…/self-check/frontend--admin-goal-archive/result.json` |

因此 §1–§2 各 Scenario 的用例均为**已实跑通过**；表中遗留的「测试待跑」字样以此节为准作废。
未跑（不属本 owner 范围）：全库 `flutter test`、两端 release 构建、真实接口联调 —— 见 §3 未完成项。

本轮中途出现过一次**他人文件在写导致的编译失败**（与本页无关，已由该 owner 修复，未越权改动）：
`00:00 +0 -1 … lib/core/ui/pull_to_refresh.dart:291:26: Error: The getter '_onReleasePull' isn't defined`。
`paper_ui.dart` 会转出该文件，因此本页控件测试当时无法编译；等其修复（该文件出现 `void _onReleasePull()`）后重跑即通过（见上表）。

不会挂住：本套件不含定时器或超时等待（控制器无 `LoadCoordinator`/`Timer`），全部异步都由**立即完成**的测试替身驱动；
`pumpAndSettle` 也不等待任何持续动画（管理端无自动滚动、无文本光标；加载/提交 spinner 必然结束）。
45 例 4 秒结束，不存在全库第一轮那类「刷新超时用例挂住」的风险。

## 1. Requirement → Scenario → 实现 → 验证

### Requirement 1 归档页只展示已归档目标（tasks 2.1）

| Scenario | 实现位置 | 验证证据（已在 §0.1 实跑通过） | 状态 |
|---|---|---|---|
| 只列已归档（存在进行中与已归档目标时只列出已归档） | 查询恒为已归档：`GoalArchiveQuery.status`；本地显示保证再过滤一次 `GoalArchiveController._applyFirstPage` / `_applyNextPage`（`!goal.isArchived → continue`） | `goal_archive_controller_test.dart` ›「首屏只呈现已归档目标：进行中目标被排除，查询状态恒为已归档」；`admin_goal_archive_page_test.dart` ›「只列已归档：进行中目标与模拟数据都不出现」（仓库替身同时返回进行中与已归档，断言进行中原文 `findsNothing`） | 已实现，用例已通过（§0.1 45/45） |
| 空列表（无已归档目标时不显示进行中目标或模拟数据） | 成功空集合 → `GoalArchivePhase.empty` → `AsyncRegion(AsyncPhase.empty)`（`GoalArchiveTexts.emptyTitle/emptyMessage`）；失败与空分离 | `goal_archive_controller_test.dart` ›「成功的空集合是空态，不是失败…」；`admin_goal_archive_page_test.dart` ›「空列表：呈现空态，不填充进行中目标或占位条目」 | 已实现，用例已通过（§0.1 45/45） |
| 列表字段（目标原文、创建者、最近编辑时间） | `GoalArchiveRow`（宽屏三列 + 窄屏行内标注）；创建者缺失姓名时显示真实标识不编造（`GoalCreator.label`）；时间用 `AppDate.day()` 统一格式 | `admin_goal_archive_page_test.dart` ›「只列已归档…」断言原文、`张三`、`AppDate.day(editedAt)`（`2026.09.01 周二`）与只读摘要 | 已实现，用例已通过（§0.1 45/45） |

### Requirement 2 归档页只读且不提供恢复（tasks 2.2）

| Scenario | 实现位置 | 验证证据 | 状态 |
|---|---|---|---|
| 无编辑与恢复入口 | 端口只有 `readArchivedGoals`（无任何写/恢复方法）；页面无编辑/删除/恢复控件；`PaperButton` 仅「重新读取」「重新加载」，`PaperIconButton` 仅返回 | `admin_goal_archive_page_test.dart` ›「只读页面不存在编辑、删除或恢复入口」/「只有查看放行…」/「数据区重新读取入口真实生效且不产生写操作」（`expectNoWriteAffordance` 扫描全部文本与按钮） | 已实现，用例已通过（§0.1 45/45） |
| 不绕过两态约束（改回进行中的请求被拒绝，状态不变） | 前端不提供任何状态写入路径：本页只有读端口，页面没有任何写操作入口（结构上不存在可发起的恢复请求） | 上述「只读」用例 + 全部交互用例结束后仓库替身只收到读请求（`ScriptedGoalArchiveRepository.queries` 断言 offset/limit/status）。**服务端拒绝与状态保持属 `backend--goal`（`FORBIDDEN`/`STATE_CONFLICT`），当前业务 OpenAPI 为空，未联调、未验证** | 前端已实现；服务端行为未验证（外部依赖） |

### Requirement 3 归档查询权限与编辑权限分开（tasks 2.3）

| Scenario | 实现位置 | 验证证据 | 状态 |
|---|---|---|---|
| 只有查看权限也能查看归档（不以增改权限为前提） | 端口/控制器/页面完全不读取、不判断增改权限；没有 `canEdit` 之类前置条件；查看放行即读取 | `admin_goal_archive_page_test.dart` ›「只有查看放行：按查看准则读取，不要求增改权限」；控制器用例中不存在任何编辑权限输入 | 已实现（客户端侧），用例已通过（§0.1 45/45）；服务端按 `goal` 查看准则过滤未联调 |
| 查询失败不显示虚构数据 | **初次查询与刷新失败一律不展示上一次归档结果**：`_applyFirstPageFailure` 清空列表与旧计数（`total`/`hasMore`/`loadedPages` 归零）并进入 `failed`/`denied`；空态只在成功且确无归档目标时出现；未预期异常不回显内部文本 | `goal_archive_controller_test.dart` ›「默认未连接数据源：显式失败，不用空结果冒充成功」/「刷新失败：不展示上一次归档结果（清空 + 失败态），成功刷新后恢复」/「刷新失败后重试：重新查询成功即恢复内容」/「适配器抛出的失败按分类映射；未预期异常不泄露内部文本」；`admin_goal_archive_page_test.dart` ›「查询失败：显示失败说明，不显示过期或虚构数据」/「刷新失败：旧归档行消失、如实报失败且不冒充空态，恢复读取可再取到数据」/「权限被拒同样不展示上一次结果，并保留重新读取入口」 | 已实现，用例已通过（§0.1 45/45） |
| 权限与准入分开（页面进入仍受管理端准入约束，两项判定不合并） | `GoalArchiveFailureKind.goalViewDenied` / `adminAdmissionDenied` / `unauthenticated` 分开；`GoalArchiveTexts.deniedTitleOf/deniedMessageOf` 给出互不相同的标题与说明；控制器把三者都归为 `denied` 阶段但保留各自的 `kind` | `goal_archive_controller_test.dart` ›「权限拒绝与准入拒绝是两种可区分的失败…」/「未认证属于可识别的拒绝；普通网络失败不属于权限拒绝」；`admin_goal_archive_page_test.dart` ›「查看准则拒绝…」/「管理端准入拒绝：与查看准则拒绝给出不同文案」/「凭据失效…」 | 已实现，用例已通过（§0.1 45/45）；真实准入判定由 `frontend--admin-shell` + `frontend--client-entrypoints` + 服务端提供（未联调） |

## 2. 跨规格适用的状态与交互（AGENT-INSTRUCTIONS 12）

| 项 | 实现 | 验证证据 | 状态 |
|---|---|---|---|
| 加载 / 空 / 失败 / 权限 / 未连接 | `GoalArchivePhase` → `AsyncRegion(AsyncPhase)`；未连接默认实现 | 上表用例 + `admin_goal_archive_page_test.dart` 默认构造用例 | 已实现，用例已通过（§0.1 45/45） |
| 分页与明确末页（不以条数猜） | `hasMore` 全部来自服务端；`_nextOffset` 按原始条数推进；`PaperListFooter` 呈现加载/失败/末页 | `goal_archive_controller_test.dart` ›「末页判据来自服务端：hasMore=false 后不再请求」/「一页只有一条但服务端说还有更多…」/「服务端返回空页却仍标记还有更多…」；`admin_goal_archive_page_test.dart` ›「滚动到已加载末尾附近才请求下一页并追加」/「末页显示明确结束判据」 | 已实现，用例已通过（§0.1 45/45） |
| 视口驱动加载（不预取） | `GoalArchiveController.onViewportChanged` + `GoalArchiveView._prefetchIfNeeded`（已加载总高 = `maxScrollExtent + viewportDimension`） | 控制器用例「视口接近已加载末尾才请求下一页」；页面用例「首屏未滚动…不预取」 | 已实现，用例已通过（§0.1 45/45） |
| 取消 / 过期响应 | 世代号 `_generation`：刷新/离开可见范围/dispose 递增，迟到响应不回写不通知 | 控制器用例「离开可见范围会作废在途结果…」/「dispose 后迟到响应不回写、不再通知」/「首屏在途时触发刷新：合并为同一次读取」 | 已实现，用例已通过（§0.1 45/45） |
| 页面不可见不请求、不呈现加载态 | `AdminGoalArchivePage.isVisible` → `controller.setVisible`；视图在不可见时只渲染空内容，`setVisible(true)` 复用已加载数据 | 控制器用例「页面不可见时不请求；恢复可见后读取…」/「切回续上…」；页面用例「页面不可见时不请求、不呈现加载态；切回可见后读取」 | 已实现，用例已通过（§0.1 45/45） |
| 长文本完整阅读（键盘可达） | 行内单行只读文本复用 admin-shell 的公共件 `AdminOverflowText`（单行省略 + 悬停/焦点浮层、限制在工作区矩形内、长内容滚动、`Escape` 关闭、不覆盖焦点矩形）；本页不自建浮层 | `goal_archive_full_text_reader_test.dart`（4 例：单行列布局稳定、悬停显示同一份完整原文且不越出工作区、指针移开收起、键盘焦点遍历到达时显示 + Escape 关闭） | 已实现，用例已通过（§0.1 45/45） |
| 管理端准入拒绝上报（降级退出管理端） | 失败分类为 `adminAdmissionDenied` 时调用 `AdminSessionScope.reportAdmissionDenied(context, AdminDenialReason.downgradedToEmployee)`；`goalViewDenied` 不上报 | 代码路径存在；**该上报由 admin-shell 的会话协议承接，端到端（清登录态 → 回 `/login`）需在 admin-shell + client-entrypoints 接入后联调**；页面侧用例见「管理端准入拒绝」 | 页面侧已实现；端到端未联调 |
| 只读小屏（字段不隐藏） | `GoalArchiveRow` 宽 `< 640` 时纵向堆叠（原文 / 创建者 / 最近编辑），列头隐藏、字段行内标注 | `admin_goal_archive_page_test.dart` ›「窄工作区：同一行改为纵向堆叠且字段不隐藏」（520 宽视口，断言三个字段都在、列头不显示） | 已实现，用例已通过（§0.1 45/45） |
| 两主题 / 字体缩放 | 全部取色/字级来自 `AppTheme.colors/text`，无自建色值字号 | 未写专门用例（design-language owner 负责主题本身）；本页无自建常量 | 已实现；主题本身归 design-language，本页无自建色值/字号，未单独写用例 |

## 3. 明确的未完成 / 外部依赖（不造成功）

1. **真实后端适配未完成**：业务 OpenAPI 为空，无生成客户端。默认 `UnavailableGoalArchiveRepository` 一律返回
   `GoalArchiveFailureKind.backendUnavailable`（文案：尚未连接后端目标数据源…），页面显示失败与重试，
   不显示空态、不显示任何假数据或假成功。契约到位后只需实现同一端口。
2. **分页/权限/两态约束的联调未验证**：服务端按 `goal` 查看准则过滤、按稳定键排序、显式末页判据、
   归档后不出现于本页、恢复请求被拒 —— 均为 `backend--goal` / `backend--role-permission` 行为，未联调。
3. **本范围已自验通过**（见 §0.1）：`python .cache/frontend-implementation/self_check.py frontend--admin-goal-archive`
   → `flutter analyze` 退出码 0（No issues found）、`flutter test --concurrency=1 --timeout=30s test/admin/goal_archive`
   退出码 0（**45/45 通过**，用时 4 秒）。全库 `flutter test`、两端 release 构建与真实接口联调不属本 owner 执行范围（见 §5）。
4. **路由接线**：admin-shell 契约 §6 已把 `/goals/archive` 绑定到本页（`lib/admin/pages/admin_goal_archive_page.dart`
   → `AdminGoalArchivePage`，owner `frontend--admin-goal-archive`）；目标管理页的进入入口由 `frontend--admin-goal` 提供
   （其契约用 `push('/goals/archive')`，返回即保留目标页位置）。深链直接打开归档页时由路由 owner 注入 `onBack`。
5. **导航无独立侧栏项**：已核对其契约——6 项导航不含归档项，`/goals/archive` 仅由目标页进入并命中目标管理高亮。
6. **管理端准入/会话**：本页只如实呈现 `adminAdmissionDenied` / `unauthenticated`，并在准入拒绝时按协议上报
   `AdminSessionScope.reportAdmissionDenied`；清会话并跳登录页由 admin-shell + `frontend--client-entrypoints` 完成（未联调）。

## 4. Pending decisions（决策歧义，报父）

1. **同名重复实现（已由 admin-shell 契约部分裁定，仍需父清理）**：admin-shell 契约 §6 把
   `/goals/archive` 绑定到 `lib/admin/pages/admin_goal_archive_page.dart` 的 `AdminGoalArchivePage`
   （owner 标明 `frontend--admin-goal-archive`），即本次交付；但 `frontend--admin-goal` owner 在其契约 §4.1
   自述另在 `lib/admin/features/goal/admin_goal_archive_page.dart` 实现了同名类与 controller。
   请父在集成时**只保留路由绑定的一份**（按表格为本实现），并删除/停用另一份，避免两个归档页并存。
   本 owner 未修改对方文件。
2. **归档页「刷新」入口形态**：`frontend--design-language` 的下拉刷新适用范围是员工端触摸语境，
   管理端为鼠标键盘语境，故本页采用数据区次要按钮「重新读取」＋空态等价可访问入口，页眉不放刷新动作。
   若父要求管理端也接入 `PullToRefresh`，替换点只有 `GoalArchiveView`（一行包裹）。
3. **「最近编辑时间」的精度**：`frontend--design-language` 只定义日粒度（`YYYY.MM.DD 周X`）与月粒度格式，
   本页按日粒度呈现，不自行新增 `HH:mm` 第二套写法。若业务需要时分秒精度，应先由 design-language 扩充格式。
4. **空集合但服务端仍标记还有更多**：本页停止自动续取以免无进展的重复请求，但**不**把 `hasMore` 改写成
   false（不谎报末页），此时列表页脚不显示「没有更多了」。该组合属服务端契约违约，建议在联调阶段确认为错误。

## 5. 命令与集成检查（本范围已自验，全库与构建归父）

```powershell
# 本范围（已由本 owner 实跑通过，见 §0.1；self_check.py 串行占 Flutter 校验槽）
python .cache/frontend-implementation/self_check.py frontend--admin-goal-archive

# 全库与构建（父执行；不要与上面的自检同时并行跑 Flutter）
cd E:\AI\pandora-actions\pandora_actions
flutter test                     # 全量（含他人与公共件）
flutter build web -t lib/main_admin.dart --base-href=/admins/ --no-web-resources-cdn
```

集成检查点（父）：

1. **已对齐**：admin-shell 契约 §6 的路由绑定表与本页路径/类名一致（`/goals/archive` →
   `lib/admin/pages/admin_goal_archive_page.dart` → `AdminGoalArchivePage`）；`const` 构造满足其页面要求；
   `/goals/archive` 为顶层扁平路径，不是导航项，导航高亮命中目标管理。
2. **已复用**：管理端长文本完整阅读直接用其 `AdminOverflowText`（`lib/admin/shell/admin_long_text.dart`），
   本页不自建浮层；工作区边距由 `AdminWorkArea(padding 24)` 提供，本页不再叠加第二层边距。
3. **需父确认**：`frontend--admin-goal` 的目标管理页以 `push('/goals/archive')` 进入时，本页返回按栈 `pop`，
   目标管理页保持存活（位置、草稿不丢）；若 admin-shell 的扁平路由只支持 `go`，请注入 `onBack` 指向 `/goals`，
   并确认 `/goals` 的状态保活策略（`StatefulShellRoute` 分支或等价保活）。深链无栈时本页不显示返回死按钮。
4. **反馈给 design-language owner 的真实问题**：`AsyncRegion` 的 `ready + isRefreshing` 分支把 `child`
   放进 `Column` 的非弹性位置（`crossAxisAlignment: stretch` 时子项主轴无界），滚动子视图会抛
   `Vertical viewport was given unbounded height`。本页因此未启用 `isRefreshing`，改为列表头内联提示。
   建议其把 `child` 包在 `Expanded`（或改为 `Flexible`）后再由页面启用。
5. `flutter analyze` 若报 `paper_ui.dart` / `admin_long_text.dart` 相关符号缺失，属公共件尚未发布完成，
   不应在本页复制第二套实现。

## 6. 首轮静态验收修复记录（本轮，供复验）

诊断来源：`.cache/frontend-implementation/diagnostics/frontend--admin-goal-archive.log`（共 1 条）。

| # | 诊断 | 判定 | 处理 |
|---|---|---|---|
| 1 | `error - Undefined name 'GoalArchiveFullTextReader' - test\admin\goal_archive\admin_goal_archive_page_test.dart:493:38 - undefined_identifier` | **快照过期**：抓取时正值「页内浮层实现已换成 admin-shell 公共件、页面测试旧引用尚未删完」的中间态 | 已消除，无需再改：全书检索 `GoalArchiveFullTextReader` **无任何匹配**（页面测试该组已删除，改为 `goal_archive_full_text_reader_test.dart` 中针对 `AdminOverflowText`/`AdminFullTextOverlay` 的集成用例）。同步删除已无引用的 `GoalArchiveTexts.fullTextTitle` / `backLabel`；`goal_archive_full_text.dart` 现只转出公共件 |

本轮自查后，本 owner 文件中未再发现 error / warning / lint；因本机 shell 不可用（§3.3），
**本范围结论已由本 owner 实跑给出**：`analyze` 0 issue、`test` 45/45 通过（§0.1）。

### 6.1 公共 UI 实际签名复核（引用前逐一核对当前文件，非按旧契约文本）

| 引用符号 | 当前文件 | 实际签名要点 | 本页用法与结论 |
|---|---|---|---|
| `PageHeader` / `HeaderAction` | `lib/core/ui/page_header.dart` | `{contextLabel, showBack, onBack, actions, bottom, bottomHeight, automaticallyImplyLeading, denseWhenEmpty}`；`exposesRefreshAction == false` | 用 `contextLabel`/`showBack`/`onBack`/`actions` ✔ |
| `AsyncRegion` / `AsyncPhase` | `lib/core/ui/paper_feedback.dart` | 参数含 `emptyTitle/emptyMessage/emptyAction/errorTitle/errorMessage/onRetry/deniedTitle/deniedMessage/deniedAction/loadingLabel/minHeight/isRefreshing/refreshSemanticsLabel/**onRefreshSemanticsAction**/padding`；`AsyncPhase{loading,ready,empty,failed,denied}` | 全部按当前名使用（刷新语义入口是 `onRefreshSemanticsAction`）✔；复核其 `ready+isRefreshing` **仍**把 `child` 放进非弹性 `Column` → 继续不启用该参数 ✔ |
| `PaperListFooter` | 同上 | `{isLoading, error, hasMore, onRetry, endLabel, loadingLabel, errorLabel}`；`error` 渲染为 `'$errorLabel：$error'` | 传 `loadMoreFailure?.description` 字符串 ✔ |
| `PaperButton` / `PaperButtonVariant` / `PaperGlyph` | `lib/core/ui/paper_button.dart`、`paper_icon.dart` | `{required label, onPressed: FutureOr<void> Function()?, variant, icon, expand, height, onLongPress, autofocus, focusNode, semanticHint, controller}`；`PaperGlyph.back/refreshHint/info` 存在 | 数据区次要胶囊按钮「重新读取」（`height: 36`，刷新中 `onPressed: null` 禁用）✔ |
| `AppTheme.colors/text`、`AppDate.day`、`AppSpace`、`AppRadius.chipBorder`、`AppStroke.hair`、`AppColors.paper/surface/inkMuted/butter/danger/hairline`、`AppTextStyles.body/dense/nav` | `lib/core/theme/app_theme.dart`（导出 `app_colors.dart`/`app_tokens.dart`） | 见文件 | 取色、字级、间距、圆角、轮廓全部走公共定义，页面无自建色值/字号/圆角 ✔ |
| `AdminOverflowText` / `AdminFullTextOverlay` / `AdminScrollableText` | `lib/admin/shell/admin_long_text.dart` | `AdminOverflowText{required text, style, semanticsLabel, focusNode, overlayMargin, minOverlayWidth, focusOnTap}` + `static anchorTextKey`；`AdminFullTextOverlay{required text, style, onDismiss, onHoverChanged}` + `static overlayKey` | 目标原文与创建者单行省略 + 悬停/键盘焦点完整原文浮层（工作区约束、长内容滚动、Escape、不覆盖焦点）✔ 功能未减少（浮层仅在真的放不下时出现，与 admin-shell 规格一致） |
| `AdminWorkArea` / `AdminWorkAreaScope` | `lib/admin/shell/admin_work_area.dart` | `AdminWorkArea{required child, boundsKey, padding = EdgeInsets.all(24)}`；文档明确「业务页面 SHALL NOT 再加一层外层边距」 | 集成测试用它提供工作区矩形；页面自身不加边距 ✔ |
| `AdminSessionScope` / `AdminDenialReason` | `lib/admin/shell/admin_session.dart` | `static bool reportAdmissionDenied(BuildContext, AdminDenialReason)`；`AdminDenialReason.downgradedToEmployee` | 仅 `adminAdmissionDenied` 上报，`goalViewDenied` 不上报 ✔ |

说明：本页只按上表**当前实际签名**引用公共件，不复制第二套实现。全库现已编译通过；本目录在最新一次全库分析
（`diagnostics` 快照 `full-analyze-03.log`，无任何条目）与本次自检 `flutter analyze`（§0.1，`No issues found!`）
中均为 **0 error / 0 warning / 0 lint**。历史上他人文件曾出现的 error 已由对应 owner 修复，
本 owner 全程未越权修改他人文件。

## 7. 真实全量测试（full-test-01 快照）失败修复记录

诊断来源：`.cache/frontend-implementation/runtime-failures/frontend--admin-goal-archive.log`（2 条，均在本目录）。

### 7.1 共同根因：测试激励标定错误（产品行为正确）

| # | 失败用例 | 现象 | 根因 | 处理 |
|---|---|---|---|---|
| 1 | 归档页：分页与可见性 ›「滚动到已加载末尾附近才请求下一页并追加」 | `expect(repository.callCount, 2)` → 实际 `1`：下一页未被请求 | 用例用固定 `drag(0, -600)`；`WidgetTester.drag` 的触摸滑动阈值（约 18–20 逻辑像素）不转化为滚动位移，实际滚动约 580；首屏 30 行内容使 `maxScrollExtent ≈ 990`，于是 `remaining = maxScrollExtent - pixels ≈ 410 > 400`（`prefetchDistance`）→ 按合同**不应**请求下一页。`GoalArchiveView` 的视口判据（`loadedExtent = maxScrollExtent + viewportDimension`）与控制器用例「视口接近已加载末尾才请求下一页」均已通过，**产品无缺陷** | 改为**拖到列表末尾**（`drag(0, -1200)`，被内容末端夹住，不再依赖行高与滑动阈值），并**新增前提断言** `maxScrollExtent > 400`，让"未滚动不预取"与"接近末尾才请求"两段都建立在明确、可复现的判据上；场景、断言与末页判据均未删减 |
| 2 | 归档页：分页与可见性 ›「追加失败：保留已加载内容、给出失败与重试，不显示为已到末尾」 | 同一处：`callCount == 2` → 实际 `1` | 同上（同一处固定 `drag(-600)`） | 同样改为拖到末尾并补上同一前提断言（`maxScrollExtent > 400` → 首屏不预取）；失败后页脚变高（失败文字 + 重试按钮），**再拖一次**让重试按钮真正进入视口后再点击，保留「失败后不自动重复请求（再次滚动仍为 2 次）」「已加载内容保留」「不显示为已到末尾」「重试后追加条目出现」全部断言 |

**验证**：self-check 实跑，这两条用例均已通过（`test.log` 第 16、17 行，`+14` / `+15`），45/45 全通过（§0.1）。

未使用任何 `skip` / `timeout` / `retry` / 增大等待 / 放宽断言的手段；两个 Scenario 的断言只增不减。
未用 `pumpAndSettle` 等待任何持续动画：本页为管理端（无自动滚动、无文本光标），所有加载/提交 spinner
都由**立即完成**的测试替身驱动，必然结束（不可见态更不渲染任何加载动画，已断言 `CircularProgressIndicator` 不存在）。

### 7.2 公共 core 问题复现（报父，未越权修改）

`core/ui/paper_feedback.dart` 的 `AsyncRegion` 在 `AsyncPhase.ready && isRefreshing` 分支把 `child` 放进
**非弹性** `Column`（`crossAxisAlignment: stretch` 时子项主轴无界）：

```dart
// 现状（ready + isRefreshing）
return Column(
  crossAxisAlignment: CrossAxisAlignment.stretch,
  children: <Widget>[
    _RefreshingBar(label: refreshSemanticsLabel),
    if (child != null) child!,
  ],
);
```

最小复现（任何页面只要有滚动子视图并启用 `isRefreshing` 即触发；不需要本页代码）：

```dart
testWidgets('AsyncRegion: ready + isRefreshing 与滚动子视图', (WidgetTester tester) async {
  await tester.pumpWidget(MaterialApp(
    home: Scaffold(
      body: AsyncRegion(
        phase: AsyncPhase.ready,
        isRefreshing: true,
        child: ListView(children: const <Widget>[SizedBox(height: 400)]),
      ),
    ),
  ));
  await tester.pump();
});
// 期望：刷新条 + 列表正常渲染
// 实际：Vertical viewport was given unbounded height（RenderFlex 主轴无界）
// 建议：把 child 包进 Expanded(child: child!)（或 Flexible）后再由页面启用该参数。
```

本页因此不启用 `isRefreshing`，改为列表头内联「正在重新读取…」提示（等价、不遮挡旧内容），功能未减少。

### 7.3 其它规则遵守与当前状态

- **Q-97（表单字段口径）**：本页为只读归档列表，无输入/表单字段；不自行设置姓名、年龄、电话、MBTI
  或密码策略，不新增未确认的长度/边界限制；目标原文按原文呈现、不裁剪不改写（长文本交给公共阅读件完整显示）。
- **不接 HTTP Mock / 不恢复已删除 JSON**：端口只有应用层读取方法，无 HTTP、无 JSON、无序列化；
  测试替身仅存在于 `test/`，生产默认实现仍是显式失败（`backendUnavailable`）。
- **不动已提交批次**：本轮只改本目录（`lib/admin/features/goal_archive/**`、`lib/admin/pages/admin_goal_archive_page.dart`、
  `test/admin/goal_archive/**`）与本目录记录，未触碰鉴权、系统信息等其它批次。
- **静态检查**：`.cache/frontend-implementation/diagnostics/frontend--admin-goal-archive.log` 现为
  「Snapshot: full-analyze-03.log」且无任何条目 → 本目录当次无 error / warning / lint；本轮新增的测试代码
  （`ScrollableState` 前提断言、拖到末尾）不含未用变量/导入、不使用 `print` 或废弃 API。

### 7.4 复验结果（本 owner 实跑，最近一次 2026-10-16T18:49Z，run `a4935872…`）

```powershell
cd E:\AI\pandora-actions
python .cache/frontend-implementation/self_check.py frontend--admin-goal-archive   # 退出码 0
```

- `flutter analyze --no-pub`（本范围 3 项：feature 目录、页面文件、测试目录）→ 退出码 **0**，`No issues found! (ran in 2.9s)`
- `flutter test --no-pub --concurrency=1 --timeout=30s test/admin/goal_archive` → 退出码 **0**，`00:04 +45: All tests passed!`
  （含 §7 修好的两条分页用例与 §8 新增的失败语义回归；原 43 例全部保留）
- 运行前后文件哈希一致（`result.json`），证据对应当前代码；日志与 sha256 见 §0.1。
- 全库 `flutter test` 与两端构建仍归父；若本目录再有失败或 lint，回传诊断文件后我按当前代码继续修。

## 8. 集成审查指出的规格冲突与修正（本轮，2026-10-16T18:49Z 复验）

**审查意见**：`frontend--admin-goal-archive` Requirement 3 明确「查询失败 SHALL 可识别地反馈失败，
SHALL NOT 显示过期或虚构的归档数据」；此前实现套用了通用刷新规则（失败保留旧内容 + 标注"上次结果"），
与本页更具体的约束不符 —— 通用规则不得覆盖页面专属约束。

**修正**（只改本 owner 文件，未改规格、未减断言）：

| 项 | 修正前 | 修正后 |
|---|---|---|
| 控制器 | 刷新失败且已有内容 → `refreshFailure` 非阻断，`phase` 仍为 `ready`，列表保留 | `_applyFirstPageFailure` 统一处理初次查询与刷新失败：清空 `items`，`total`/`hasMore`/`loadedPages` 归零，进入 `failed`/`denied`；删除 `refreshFailure` 这一 API |
| 视图 | 列表头显示「刷新失败…下方仍为上次成功读取的结果」，旧行仍在 | 失败/拒绝态由 `AsyncRegion` 整体替换内容；页脚/区域给出恢复读取入口（`failed` 用 `onRetry`，`denied` 用新增的 `deniedAction`），旧行与旧计数不残留 |
| 文案 | `refreshFailedNotice`（"上次成功读取的结果"） | 删除该文案；失败态只给失败原因 + 恢复读取 |
| 空态 | 与失败态已分开 | 保持分开，并新增「非空变失败不冒充空」回归断言 |

**新增/改写的回归用例**（全部在 §0.1 实跑通过）：

- 控制器：「刷新失败：不展示上一次归档结果（清空 + 失败态），成功刷新后恢复」——断言 `items` 为空、
  `total == null`、`hasMore == false`、`loadedPages == 0`、`phase == failed` 且 `!= empty`、失败分类与文案、恢复后重新取到数据。
- 控制器：「刷新失败后重试：重新查询成功即恢复内容」——恢复读取入口真的重新查询。
- 页面：「刷新失败：旧归档行消失、如实报失败且不冒充空态，恢复读取可再取到数据」——旧行 `findsNothing`、
  无 `GoalArchiveRow`、显示失败标题与原因、空态标题/说明均不出现、点击「重新读取」后新数据出现。
- 页面：「权限被拒同样不展示上一次结果，并保留重新读取入口」——权限拒绝同样清空旧行并保留恢复入口。

**保留的例外（有意、非疏漏）**：同一轮里首批**已成功**、仅后续**分页追加**失败时，保留该轮首批内容并在页脚给出
失败与重试（不谎报末页）。此时页面展示的是本轮查询的真实结果、不是过期数据，且 `hasMore` 仍为真；
该分支由 `loadMoreFailure` 承载，与本页「查询/刷新失败」是两回事（对应 `frontend--design-language`
分页要求的「加载失败可重试、已加载内容保持」），coverage 的断言按这一区分保留。
