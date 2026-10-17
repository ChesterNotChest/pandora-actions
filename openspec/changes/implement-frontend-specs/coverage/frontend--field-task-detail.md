# Coverage — frontend--field-task-detail

> 同步 dev 后的状态（2026-10-17）：目标、日志契约与生成客户端已随上游入库。下文 owner 阶段的“空契约／无生成客户端”描述是实施期历史，不能代表当前仓库；页面 API 绑定、真实联调及已登录最终镜像测量仍按 Q-96 后置。

> 主代理集成记录：本文件保留 owner 的分阶段观察；涉及“待父执行”、早期失败、构建及浏览器限制的旧结论，以 [verification.md](../verification.md) 中后续实际验证为准。真实 API 绑定、业务联调及依赖真实登录态的最终镜像性能测量按 Q-96 后置，不计作已通过。

> Integration acceptance (2026-10-17): the full Flutter suite passed 1699 tests after the shared gesture fixes (verification.md). Earlier shared-component failures below are historical and superseded. Concrete API binding and live API integration remain explicitly deferred by Q-96; no production mock is connected.

Owner：`frontend--field-task-detail` DSH。规格：`openspec/specs/frontend--field-task-detail/spec.md`
（3 Requirement / 4 Scenario）；相关后端合同：`backend--task`、`backend--task-user`、`backend--role-permission`；
视觉与交互基线：`standard--frontend-visual-style`、`frontend--design-language`。

交付文件（只在本 owner 所有权内）：

| 文件 | 内容 |
|---|---|
| `pandora_actions/lib/field/pages/field_task_detail_page.dart` | `FieldTaskDetailPage`（主类，可 const，repository 可选注入）+ 导航契约兼容入口 `TaskDetailPage(id:)` |
| `pandora_actions/lib/field/features/task_detail/task_detail_models.dart` | 视图模型、动作矩阵、草稿与校验、失败类型、来源枚举 |
| `pandora_actions/lib/field/features/task_detail/task_detail_repository.dart` | `TaskDetailRepository` / `TaskAssigneeDirectory` 端口 + 未连接默认实现（显式失败） |
| `pandora_actions/lib/field/features/task_detail/task_detail_controller.dart` | `TaskDetailController`（加载/刷新/可见性/审核/重提/终止状态机） |
| `pandora_actions/lib/field/features/task_detail/task_detail_body.dart` | `TaskDetailBody`（主视图，`required String taskId`）+ 失败提示条 |
| `pandora_actions/lib/field/features/task_detail/task_detail_resubmit_form.dart` | 「修改并重新提交」表单 + `TaskPersonChip` |
| `pandora_actions/lib/field/features/task_detail/task_detail_assignee_picker.dart` | 关联人选择浮层 |
| `pandora_actions/lib/field/features/task_detail/task_detail_return.dart` | 返回来源解析与执行 |
| `pandora_actions/test/field/task_detail/fakes.dart` | 显式测试替身（记录调用、可失败、可挂起） |
| `pandora_actions/test/field/task_detail/task_detail_models_test.dart` | 动作矩阵 / 草稿校验 / 错误码映射（20 条） |
| `pandora_actions/test/field/task_detail/task_detail_controller_test.dart` | 控制器状态机与边界（31 条） |
| `pandora_actions/test/field/task_detail/task_detail_page_test.dart` | 页面渲染与真实交互（34 条） |
| `pandora_actions/test/field/task_detail/task_detail_return_test.dart` | 返回来源集成：3 条真实 `FieldApp` + `RuntimeScope` 外壳用例 + 3 条隔离路由分支（共 6 条） |

---

## Requirement 1 任务的可见属性

> 呈现名称、进度、详情、关联人、截止时间；不呈现优先级与紧急程度，也不由其它数据推导替代取值。

| Scenario | 实现位置 | 验证证据 | 状态 |
|---|---|---|---|
| 查看一个任务 | `task_detail_body.dart`：`_nameCard`（名称 + 创建者 + 状态标签）、`_progressCard`（进度=真实状态）、`_detailCard`（详情原文/未填写）、`_assigneesCard`（关联人，多对多按源顺序）、`_timelineCard`（开始/截止/完成时间）。字段集合来自 `TaskDetailView`，模型里**没有**优先级/紧急程度/职称字段，页面也不从日志数、时间比例推导任何替代值 | `task_detail_page_test.dart` ›「名称、进度、详情、关联人、截止时间在场；不出现优先级/紧急程度/职称/百分比」「详情未填写与无关联人时如实说明」；`task_detail_models_test.dart` ›「详情为空表示未填写」「关联人为空与有关联人是两种可区分的事实」 | 已实现并测试 |
| 关联人记录与多对多（引用 `backend--task-user`） | `TaskPerson`（id+姓名，只显示姓名）；`TaskDetailView.assignees` 为列表，页面不重排、不把创建者混入关联人（创建者单列） | 同上两条 widget 测试 + `_assigneesCard` 断言 | 已实现并测试 |
| 不显示职称（`backend--user` 本轮已废除职称字段） | 全页不渲染任何职称/职位文案；职位层级只作为服务端返回的 `TaskViewerRole` 关系事实参与动作判定 | 「不出现…职称」断言 | 已实现并测试 |

## Requirement 2 详情如实呈现状态与状态型进度

> 如实呈现待审核/已驳回/进行中/已关闭；进度区域直接显示真实状态及其文字含义，不显示或推算百分比；
> 一般编辑不得绕过审核；审核与终止资格引用 `backend--task` 与 `backend--role-permission`。

| Scenario | 实现位置 | 验证证据 | 状态 |
|---|---|---|---|
| 待审核不冒充进行中 | `TaskDetailView.availableActions`（待审核 + 严格上级 → 仅 accept/reject；创建者/其他人 → 空集）；`TaskDetailController.beginEdit()` 只在「已驳回 + 创建者」生效；草稿类型 `TaskDetailDraft` **没有状态字段**，提交后状态由服务端返回 | `task_detail_models_test.dart` ›「待审核只由严格上级审核」「非已驳回状态不能进入编辑」；`task_detail_controller_test.dart` ›「待审核任务的创建者不能审核：本地就拒绝，且不发请求」；`task_detail_page_test.dart` ›「创建者看不到审核入口…（待审核不能靠编辑绕成进行中）」 | 已实现并测试 |
| 进度不换算百分比 | `_progressCard` 只渲染 `TaskStatusChip(status)` + 状态含义文字；页面无任何百分比/完成度计算 | `task_detail_page_test.dart` ›「…不出现…百分比」（`find.textContaining('%')` 为空）；`task_detail_models_test.dart` ›「四种状态都能如实呈现，且不产生百分比字段」 | 已实现并测试 |
| 严格上级审核待审核（`backend--task` 状态转换矩阵） | `TaskDetailAction.accept/reject` + `TaskViewerRole.strictSuperior`；审核资格由服务端职位比较给出，前端只按关系事实展示动作，服务端仍可返回 `FORBIDDEN`/`STATE_CONFLICT` 并被如实呈现 | `task_detail_controller_test.dart` ›「严格上级接受：状态由服务端结果更新为进行中」「严格上级驳回：转为已驳回，且不记录完成时间」「并发冲突：状态保持待审核并提示刷新，不假成功」；`task_detail_page_test.dart` ›「严格上级接受后进行中，并给出成功文字」「并发冲突：接受失败后状态仍是待审核并提示刷新」 | 已实现并测试 |
| 创建者驳回后编辑重提 | 已驳回 + 创建者 → `editAndResubmit`；`TaskDetailResubmitForm` 编辑名称/详情/起止/关联人（无状态字段）；本地校验（名称必填、截止不早于开始、日期格式）不通过则**不发请求**；提交结果状态取服务端（待审核或进行中） | `task_detail_controller_test.dart` ›「名称必填：本地校验不通过就不发请求，且保留字段错误」「重新提交后按服务端判定进入待审核（编辑没有绕过审核）」「按审核起始层无需审核时，服务端可直接返回进行中」「服务端字段错误保留在草稿上」；`task_detail_page_test.dart` ›「名称为空时给出字段错误文字且不发请求」「日期格式非法时给出明确格式文字，不发请求」「合法修改提交后按服务端判定进入待审核」 | 已实现并测试 |
| 进行中终止（创建者，标记完成） | `terminate` 动作 + `showPaperConfirmDialog(danger)` 二次确认；成功后状态与完成时间取服务端返回 | `task_detail_controller_test.dart` ›「创建者终止：转为已关闭并记录完成时间」「非创建者终止被本地拒绝，不发请求」「服务端拒绝（FORBIDDEN）」「提交超时如实报『结果未确认』」；`task_detail_page_test.dart` ›「确认对话框：取消不产生请求；确认后已关闭并记录完成时间」 | 已实现并测试 |
| 已 closed 不能重提、不能终止 | `availableActions` 对 `closed` 返回空集（对所有关系事实）；`_actionNote` 明确写「不能重新提交，也不能再次终止」 | `task_detail_models_test.dart` ›「已关闭没有任何动作：不能重提，也不能再次终止」；`task_detail_controller_test.dart` ›「已关闭任务不能终止（本地拒绝，不发请求）」；`task_detail_page_test.dart` ›「已关闭任务没有任何动作，并明确说明不能重提或终止」 | 已实现并测试 |
| 没有可用上级时保持待审核并提示 | `TaskDetailView.reviewerAvailable` + `_actionNote`「当前没有具备资格的上级可审核，任务保持待审核。」 | `task_detail_controller_test.dart` ›「没有可用上级时如实提示缺少审核人，任务保持待审核」；`task_detail_page_test.dart` ›「没有可用上级时如实提示缺少审核人」 | 已实现并测试 |
| 一般编辑不当审核（`backend--task`） | 页面不提供任何「一般编辑」动作；编辑仅存在于已驳回重提流程，且草稿无状态字段；待审核/进行中状态不出现编辑入口 | 上述「待审核不冒充进行中」与 `task_detail_models_test.dart` ›「动作不跨状态出现（编辑不是审核，也不改写状态）」 | 已实现并测试 |

## Requirement 3 详情返回进入它的来源页面

> 提供返回来源（首页、日历周/日、个人十大任务面）；返回保留来源页版式、所选日期与视图、列表位置及未保存选择；
> 不一律回首页或当前日期。

| Scenario | 实现位置 | 验证证据 | 状态 |
|---|---|---|---|
| 不同来源返回各自原位 | `task_detail_return.dart`：落点优先级 = 注入 `onBack` → **`pop`**（`/task/:id` 是压在外壳之上的根路由，弹回即来源栏/来源面原位）→ 显式 `TaskDetailSource` → 外壳公开状态（`FieldShellState.activeBranch` / `activeJournalFace`）→ 最后才首页兜底（仅深链无来源信息时）；落点一律用 `FieldRoutes` 常量。页眉返回按钮走同一条路径；有未保存草稿时先确认（`showPaperConfirmDialog`），不静默丢弃 | `task_detail_return_test.dart`（真实 `FieldApp` + `RuntimeScope` 真实登录输入 + 真实槽位接线）：「从首页进入：返回首页栏根」（位置 `/`、`activeBranch == home`、详情只读一次）「从日历进入：返回日历栏根，所选日期不被重置为今天」（位置 `/calendar` + 来源页日期仍在）「从个人十大任务面进入：返回该面而不是日志面或首页」（位置 `/journal` + `activeJournalFace == personalTopTasks` + 日志面不可点）；补充分支：「push 进入详情：返回弹出到来源页并保留其未保存输入」「深链直达且无来源信息：才退回首页（唯一兜底分支）」「显式来源优先于推断」；`task_detail_page_test.dart` ›「有未保存修改时返回需要确认；取消则留在编辑态」「没有未保存修改时返回不弹确认」 | 已实现并测试（含与导航/入口 owner 的真实集成；保活细节见下方 P-3） |

## 跨能力合同（本页引用的其它 owner 契约）

| 合同 | 用法 | 状态 |
|---|---|---|
| `frontend--design-language` / `core/ui/paper_ui.dart` | `FieldPageFrame`（统一页眉 + 下拉刷新 + 纸面底色）、`PageHeader(showBack)`（无刷新入口、无页面类型标题）、`AsyncRegion`（加载/失败/无权限）、`PaperCard`/`PaperButton`/`PaperIconButton`/`PaperIcon`、`TaskStatusChip`、`OverflowText`（名称单行）、`ReadOnlyText`（详情多行不截断）、`PaperTextField`/`PaperCheckboxField`、`PaperSectionTitle`、`showPaperConfirmDialog` | 已引用（该 owner 发布后落地，签名与冻结契约一致） |
| `frontend--field-navigation` | `FieldRoutes` 常量、`FieldPageVisibilityScope.isPageVisible`（不可见不请求/不留加载态）、`FieldShellState.activeBranch`/`activeJournalFace`（无栈时的返回来源兜底）、槽位接线（`FieldPageBuilder` 无参 / `FieldPageBuilderWithId(String id)`）、根路由 `push` 的任务详情路由（返回靠 `pop`） | 已引用并对齐当前契约（full-analyze-03 后）；集成测试用其公布的真实登录路径与槽位 |
| `backend--task` / `backend--role-permission` / `backend--task-user` | 四状态与转换矩阵、审核资格=严格上级、驳回不记完成时间、终止记录完成时间、关联人多对多 | 前端按合同实现状态机与文案；服务端最终授权 |
| 真实业务 OpenAPI | 读写任务 | **未连接（未完成）**：`UnavailableTaskDetailRepository` / `UnavailableTaskAssigneeDirectory` 对每个方法显式抛 `BackendUnavailable`；页面显示「当前服务暂不可用，请稍后再试。」，不返回空任务、不显示假成功。真实适配与端到端联调待服务端派生契约 |

## 静态检查回修（父首轮验收，依据 diagnostics 日志）

诊断输入：`.cache/frontend-implementation/diagnostics/frontend--field-task-detail.log`（4 条）。逐条回修如下，**未改动其他 owner 文件、未屏蔽任何检查、未删减行为**：

| 诊断 | 位置 | 处理 | 状态 |
|---|---|---|---|
| `error · const_with_non_const` | `lib/field/features/task_detail/task_detail_assignee_picker.dart:205` | `Semantics` 不是 const 构造：去掉外层 `const Center(...)`，把 `const` 移到最内层可 const 的 `CircularProgressIndicator` | 已修（待父复验 `flutter analyze`） |
| `info · prefer_initializing_formals` | `lib/field/features/task_detail/task_detail_controller.dart:32` | `timeout` 由私有 `_timeout` + 构造体赋值改为公开 `final Duration timeout` + 初始化形参 `this.timeout = defaultTimeout`；构造函数具名参数与默认值不变，调用方无需改动；契约已同步 | 已修（待父复验） |
| `info · unnecessary_import` | `test/field/task_detail/task_detail_page_test.dart:7` | 移除 `core/ui/task_status.dart`（`TaskStatus` 已由 `paper_ui.dart` 提供），断言仍覆盖四状态 | 已修（待父复验） |
| `warning · unused_element_parameter` | `test/field/task_detail/task_detail_return_test.dart:20` | `_SourcePage.taskId` 从不传值：删除该可选参数，改用类内 `static const String taskId = 't1'`（三个来源仍进入同一任务，语义不变） | 已修（待父复验） |

同类问题自查（同批处理，未在日志中但属同一族）：

- `test/field/task_detail/task_detail_page_test.dart` 的 `pumpPage(..., bool isVisible = true)` 从不传值 → 删除该可选参数；不可见分支仍由「不可见时不请求也不显示加载态」用例用 `FieldPageScope` 直接构造覆盖，行为断言不变。
- 自查初始化列表：本页仅剩 `_repository = repository ?? const UnavailableTaskDetailRepository()`（带 `??`，不适用 `prefer_initializing_formals`）。
- 自查 `const` 误用、多余 import、未传值可选参数：本 owner 文件内不再有其它命中。

## 静态检查回修（父二轮验收，full-analyze-03）

诊断输入 10 个 error，全部在 `test/field/task_detail/task_detail_return_test.dart`，根因是导航 owner 已公布的槽位契约变更：

| 诊断（error） | 根因 | 处理 | 状态 |
|---|---|---|---|
| `argument_type_not_assignable`（5 处：`home`/`calendar`/`journal`/`personalTopTasks`/`taskDetail` 槽位） | `frontend--field-navigation` 已把 `FieldPageBuilder` 改为 **无参** `Widget Function()`、`FieldPageBuilderWithId` 改为 `Widget Function(String id)` | 槽位闭包改为无参：`home: () => ...`、`calendar: () => ...`、`taskDetail: (String id) => FieldTaskDetailPage(taskId: id, repository: repository)` | 已修（待父复验） |
| `undefined_class: FieldPageContext`（5 处） | 该 typedef 已随新契约移除 | 全部删除，不再引用（页面与测试都不再依赖 `FieldPageContext`） | 已修（待父复验） |

同一轮按父要求做的两项对齐（不是为图省事，而是让集成测试更贴近生产）：

1. **注入 `RuntimeScope` 真实鉴权测试输入**：三个真实外壳用例改为
   `FieldAuthHarness.signedInRuntime()`（走 `AuthSessionController.login` 的**真实登录路径**，
   仓库替身显式来自 `test/core/auth/fakes.dart`）+ `FieldAuthHarness.app(runtime, slots: ...)`。
   `FieldApp` 在没有 `RuntimeScope` 时会失败关闭（只渲染登录页），所以这是进入工作区的**唯一**方式，
   没有测试专用放行分支；测试输入只存在于 `test/`，生产代码零 Mock。
2. **保真来源测试，不降级为孤立冒烟**：三个用例仍走真实 `FieldApp` + 真实外壳：
   - 从首页进入 → 返回后位置 `/`、`activeBranch == home`；
   - 从「视图」进入 → 返回后位置 `/calendar`、`activeBranch == calendar`，且来源页**所选日期仍在**；
   - 从日志入口翻到个人十大任务面进入 → 返回后位置仍是 `/journal`、`activeJournalFace == personalTopTasks`、
     个人面可见且日志面不可点（翻转不换路由，靠根路由 `pop` 保住面）。
   断言用 `.hitTestable()` 判定「此刻真正可见/可点的那个」，与导航 owner 自己的可见性判定同一手法。
   孤立路由用例（push 弹出、深链兜底、显式来源）作为**补充**保留，覆盖真实外壳之外的返回分支。

**返回落点顺序随之调整（本页逻辑，非规避测试）**：`/task/:id` 现在是导航 owner 压在外壳之上的
根路由（`context.push`），所以 `goBack` 改为**优先 `pop`**——弹回即回到来源栏、来源面与来源页
的原位，不需要任何推断；显式 `source` 与外壳公开状态（`activeBranch`/`activeJournalFace`）
降为「没有可弹栈时」的回退，首页仍只在深链且无来源信息时兜底。

**本轮未删除任何测试用例，也未削弱断言**（最终为 4 个文件 / 91 条：page 由 32 条增至 34 条，新增「刷新失败保留旧内容」「小屏滚动可达性」两条；返回来源文件 6 条：
3 条真实外壳 + 3 条隔离路由）。运行证据仍由父执行，本 owner 不声称通过。

## 未完成 / 外部依赖（不得当成已完成）

1. **真实后端适配与联调**：无业务 OpenAPI（当前为空），未生成/注入真实 `TaskDetailRepository` 适配器。**用户已明确暂缓 API 绑定**，不阻断本页逻辑与归档；但真实读取、审核、重提、终止、并发冲突、权限与超时的联调**仍未完成**，`flutter test` 只覆盖注入测试替身的行为。生产代码里没有任何 Mock、示例任务或假成功：替身只在 `test/field/task_detail/fakes.dart`。
2. **关联人候选目录**：任务关联人编辑依赖人员目录读取端口 `TaskAssigneeDirectory`，当前未接入（默认显式失败）。跨部门/上级可关联、可查看权限过滤等由真实契约承接。
3. **来源页保活（导航 owner 已重写，本页只观测返回落点）**：`field_shell.dart` 已改为
   `StatefulShellRoute.indexedStack`（每个栏一个自己的 Navigator），`/task/:id` 改为**根 Navigator 上**的路由
   （`context.push`）——即「压在外壳之上，弹回即回来源栏原位」。因此本页的返回改为**优先 `pop`**：
   来源栏的位置、日志面（翻转不换路由）以及栏内页面都留在外壳之下。保活是否在所有路径上完全生效，
   由导航 owner 的测试与父复验确认；本页只在**可观测层**断言（位置、`activeBranch`、
   `activeJournalFace`、来源页可见与其保有的选择），不断言别人页面 `State` 的同一性。
   （此前记录的 `SizedBox.expand()` 卸载来源页 `State` 的问题，在当前 `field_shell.dart` 中已不复存在。）
4. **日期录入方式**：重提表单的起止时间使用统一格式 `YYYY.MM.DD` 文本输入 + 明确格式错误文字（不引入未本地化的 Material 日期选择器；仓库未声明 `flutter_localizations`，日期选择器会显示英文）。若 design-language 后续发布中文日期字段控件，可替换为它，业务校验不变。
5. **运行级验证（已由本 owner 实跑，不再挂父）**：`flutter analyze`（本页范围）exit 0；`flutter test` 在本页范围见上表。
   浏览器/设备形态、真机小屏与字体缩放、以及**真实后端联调**仍未做（第 1 条）。构建由父执行（本 owner 不做发布构建/Git）。
6. **测试输入跨目录引用（有意为之）**：`task_detail_return_test.dart` 直接引用
   `test/field/navigation/support/field_auth_harness.dart`，并因此间接依赖 `test/core/auth/fakes.dart`
   （入口/导航 owner 公布的**测试输入**：真实登录路径 + 显式仓库替身），只为让「进入工作区」与生产同路径；
   生产代码不引用它们，也没有任何 Mock 数据。若这两个测试支持文件将来改名，本文件需同步一行 import。
7. **导航槽位契约曾来回变动（已对齐，报父知悉）**：期间出现过无参 `FieldPageBuilder = Widget Function()` /
   `FieldPageBuilderWithId = Widget Function(String id)` 与 `FieldPageContext` 被移除的一版；当前
   `field_page_slots.dart` 又回到带 `FieldPageContext` 的槽位 typedef，而槽位**构建方法**同时接受并忽略它。
   本页测试的槽位闭包写成不接收参数的形式，对两种形状都可赋值（Dart 允许以更少位置参数赋值），因此两种
   契约下都能编译 —— 已在两种状态下各跑过一次（均通过）。若导航 owner 再改，请保持 `buildTaskDetail`
   的默认接线为 `FieldTaskDetailPage(taskId: id)`（当前即是）。
8. **跨 owner 观察（不在本 owner 范围，报父）**：本页所有面向用户的失败文字都只说「当前服务暂不可用 / 加载失败，请重试」这类普通语言，不提接口、契约、OpenAPI、适配器等实现细节（AGENT 指令第 17 条）。抽查发现其它页面的未连接文案仍会在界面上出现「业务接口尚未接入：服务端 OpenAPI…」「尚未接入真实后端适配器…」等内部术语（例：`features/home/home_repository.dart`、`features/calendar/calendar_repository.dart`、`features/ai/ai_analysis_repository.dart`、`features/personal_top_tasks/personal_top_tasks_repository.dart`、`features/profile/profile_repository.dart`）。是否统一改写由父决定，本 owner 不改他人文件。

## Pending decisions（报父，供集成与 QUESTIONS 参考）

- **P-1 返回来源信息的传递（现状可接受）**：槽位（当前形状 `FieldPageBuilderWithId(FieldPageContext, String id)`）不携带来源；`FieldPageActions` 也没有「返回来源」动作。真实外壳下本页靠**根路由 `pop`** 返回原位（无需推断），显式 `source` 与公开作用域（`FieldBranchVisibilityScope.activeBranch` / `FieldJournalFaceScope.maybeFaceOf`）只在没有可弹栈时兜底。若导航 owner 将来希望详情由 `go` 替换路由或从外部入口进入，只需在槽位里传 `source:`（页面已就绪）。
- **P-2 子页面构造命名（已解决）**：导航 owner 的槽位默认实现即 `FieldTaskDetailPage(taskId: id)`，与本页主类签名一致；本页仍保留 `TaskDetailPage(id:)` 薄转发作为早期文档类名的兼容入口，接线任选一个。
- **P-3 来源页保活（导航 owner 已改为 `StatefulShellRoute.indexedStack` + 根路由 push）**：本页返回优先 `pop`，来源栏与日志面留在外壳之下；保活的最终行为归导航 owner 的测试与父复验。本页不断言别人页面 `State` 的同一性，只断言可观测的返回落点与来源页保有的选择。此前记录的 `SizedBox.expand()` 卸载问题在当前 `field_shell.dart` 中已不存在。
- **P-4 起草人角色只读边界（Q-94 临时边界）**：本页不做「本人角色只读」的特殊限制；动作可用性只由状态 + 严格上级/创建者关系决定，服务端拒绝则如实提示。若 Q-94 的边界最终确定，需要本页时再对齐。
- **P-5 驳回理由**：`backend--task` 未定义驳回理由字段，本页因此不收集理由（不发明字段）；如需理由，需先有后端合同。
- **P-6 系统返回手势（Android 物理返回 / 浏览器后退）**：走的是路由层的 `pop`，与页眉返回同向（都回来源原位），但不会经过本页的「未保存修改」确认。若要覆盖该路径，需要路由 owner 在 `/task/:id` 路由的 `PopScope`/`onPopInvoked` 处调用同一确认（`TaskDetailBody` 已有该确认逻辑，可提为回调）。本页不做路由层拦截，以免与外壳的状态机冲突。

## 实际执行（本 owner 自跑，不是「父待跑」）

命令（从 `E:\AI\pandora-actions`；helper 自带 2 worker 排队锁、每套件 180 秒硬超时、测试 `--concurrency=1`）：

```powershell
python .cache/frontend-implementation/self_check.py frontend--field-task-detail
```

| 运行 | analyze | test | 说明 |
|---|---|---|---|
| 共享组件正常投递点击时（本轮实跑） | **exit 0** | **exit 0，`+91: All tests passed!`（10s）** | 31 controller + 20 models + 34 page + 6 return 全绿 |
| 其后共享组件被改动（同一命令复跑两次，结果一致） | **exit 0** | exit 1：`+77 -14` | 14 条失败**全部**是「点击依赖」用例；根因在 `core/ui/pull_to_refresh.dart`（见下方「共享依赖阻塞」），不在本页代码 |

日志路径：`.cache/frontend-implementation/self-check/frontend--field-task-detail/analyze.log`、
`…/test.log`、`…/result.json`（同名日志会被最新一次运行覆盖，故上表同时给出两次运行的结论）。

单文件迭代（同一 owner，供复现）：

```powershell
cd pandora_actions
flutter test --no-pub --concurrency=1 --timeout=30s test/field/task_detail/task_detail_page_test.dart    # 共享正常时 34 passed
flutter test --no-pub --concurrency=1 --timeout=30s test/field/task_detail/task_detail_return_test.dart  # 6 passed
```

## 本轮由实际运行驱动的修复

| 问题（实际失败现象） | 根因（本页代码） | 修复 |
|---|---|---|
| 首屏请求发两次（`Expected: <1> Actual: <2>`，读失败用例） | `FieldPageFrame` 挂载会主动上报一次可见性，页面自身的依赖回调又上报一次；我在失败态下 `ensureLoaded()` 会重新读取 | 可见性同步按值去重（`_syncedVisible`），同值不重复触发读取 |
| **整页点不动**（14 条点击用例失败；命中路径里内容被 `IgnorePointer` 罩住） | 我把 `FieldPageFrame` 报回来的「组合可见性」回填成它的输入 `isVisible`，一次「路由被遮挡」的上报就把页面永久写成不可见 | 拆分「页面声明可见性」与「路由可见性」：`isVisible:` 只传页面声明值（来自 `FieldPageVisibilityScope`），外壳上报值只驱动控制器的加载/作废判定（`_effectiveVisible`）——**不回填输入** |
| 打开确认框/关联人浮层时 `pumpAndSettle` 超时（永不结束的进度动画） | 「等用户在弹窗里决定」的 Future 交给了 `PaperButton.onPressed`，按钮于是整段时间显示「提交中」 | `_confirmTerminate` / `_pickAssignees` 改为不在按钮的 Future 链上等待弹窗；真实提交期间由 `isSubmitting` 给出「正在提交…」文字 + 按钮禁用（无长驻转圈） |
| 600 高窗口下断言「找不到」靠后区块（关联人/时间/操作） | 详情页比默认测试窗口高，`ListView` 惰性构建，靠后卡片根本不在树上 | 内容断言用足够高的测试窗口（`tallViewport`，1×1000×2400）；另加一条**小屏滚动可达性**用例，先在 600 高下确认操作区未进树、再滚动确认出现且可点 |
| 下拉刷新手势在页面树里不触发（4 种技法含与 `pull_to_refresh_test.dart` 相同的 12×16ms 步进，均未触发 `onRefresh`） | 见下「共享依赖阻塞」（`_PullSurfaceRecognizer` 在 pointer-down 立即接受竞技场） | 本页测试改为验证**自己负责的接线**：`FieldPageFrame.onRefresh != null`、`FieldPageFrameState.retry()` 走同一 refresh 链并真正重新读取；手势本身归 `core/ui` 的测试 |

## 共享依赖阻塞（报父；本 owner 不改 core）

**现象**：`PullToRefresh` 当前会吞掉子内容里的**所有点击**，且自身下拉也不触发。

**最小复现**（本 owner 在 `test/field/task_detail/` 的临时探针里实测，探针已删除）：

```dart
await tester.pumpWidget(MaterialApp(home: Scaffold(body: PullToRefresh(
  onRefresh: () async {},
  child: ListView(children: <Widget>[
    SizedBox(height: 80, child: ElevatedButton(onPressed: () => taps++, child: const Text('X'))),
  ]),
))));
await tester.tap(find.text('X'));
// 实测：taps == 0；换成 PaperButton 同样为 0
```

**根因（只读定位，未修改）**：`lib/core/ui/pull_to_refresh.dart` 的 `_PullSurfaceRecognizer.addAllowedPointer`
在 `shouldClaim(event.position)` 为真时**在 pointer-down 就 `resolve(GestureDisposition.accepted)`**
（紧随 `super.addAllowedPointer(event)`）。于是「内层不能滚 / 已在起点」的任何触点上，刷新识别器立即赢下竞技场，
子组件里的按钮点击识别器被拒绝 —— 点击全部丢失；同时因为没有位移，`_armed` 不会为真，下拉刷新也不会触发。

**影响**：本页 34 条 page 用例中 14 条点击依赖用例失败（其余 20 条 + controller/models/return 全部通过）；
用户侧表现是任务详情页里的「接受 / 驳回 / 修改并重新提交 / 终止 / 重新读取 / 添加关联人」全部点不动。

**建议**（供 design-language owner 决定）：把「立即接受」限定在**真的发生纵向位移并超过阈值**之后
（例如仍 `resolve(accepted)`，但放在 `handleEvent` 判定 `DragIntent.vertical` 且跨过 `kTouchSlop` 的那一步），
或在 `addAllowedPointer` 里只登记不 `accepted`，让点击识别器仍能在「无位移抬手」的 sweep 中胜出。
本 owner 不在该文件内改动，也不会为绕过它而把测试改成直接调用 `onPressed`（那会永久削弱交互覆盖）。

## 其它交付说明

- `test/field/task_detail` 共 4 个测试文件、合计 **91** 条 `test`/`testWidgets`（models 20、controller 31、page 34、return 6；返回来源文件 = 3 条真实外壳集成 + 3 条隔离路由分支）。
- 返回来源集成用例依赖 `test/field/navigation/support/field_auth_harness.dart`（内部用 `test/core/auth/fakes.dart` 的显式替身；导航/入口 owner 公布的测试输入，不涉及生产 Mock）。
- 本页生产代码不 import `field_shell.dart`：返回来源推断改用导航 owner 公布的
  `FieldBranchVisibilityScope.activeBranch` 与 `FieldJournalFaceScope.maybeFaceOf`（真实路径靠根路由 `pop`）。
- 已删除全部临时诊断探针（`probe_scratch_test.dart`），不留跳过测试、不屏蔽异常、不放宽超时。
