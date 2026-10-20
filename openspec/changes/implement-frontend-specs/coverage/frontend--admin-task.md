# Coverage — frontend--admin-task（owner: frontend--admin-task DSH）

> 2026-10-18 更正：**公司十大任务管理端手选配置需求已撤销**。员工端主页右上改为自动获取本人今天/未来到期的最近任务（`frontend--field-home`），管理端不再保留该无意义编辑区。该清退已在 `openspec/changes/align-home-dashboard-content` 完成并验证：`AdminTaskPage` 已无 `AdminTaskSection`/`initialSection`/配置区，`company_top_task_config.dart`、`company_top_tasks_controller.dart`、`admin_company_top_tasks_panel.dart` 与配置模型测试已删除，导航说明与相关文案已更正；证据见 `.cache/ui-audit/home-data-final/admin-cleanup-report.md`。下方 §0/§2 及 `company_top_task_*` 实现/测试仅为清理前历史快照，不再表示当前代码存在。
>
> 当前接入状态（2026-10-18）：用户已恢复真实 API 接入，Q-96 已清退。现有 dev 接口的生产装配、逐页映射、实际联调证据及服务端缺口统一见 [api-integration.md](../api-integration.md) 和 [verification.md](../verification.md)。下方 owner 阶段关于 API 后置、空契约或待父执行的描述仅对应原快照，不代表当前状态。

规格：`openspec/specs/frontend--admin-task/spec.md`（1 Requirement / 2 Scenario；公司十大任务配置已撤销）
合同：`.cache/frontend-implementation/contracts/frontend--admin-task.md`
实现：`lib/admin/pages/admin_task_page.dart`、`lib/admin/features/task/**`
测试：`test/admin/task/**`

## 0. 交付文件

| 文件 | 内容 |
|---|---|
| `lib/admin/pages/admin_task_page.dart` | 主页面 `AdminTaskPage`（const 构造、repository/actor/onOpenTaskDetail 可选注入）；`initialSection`/`AdminTaskSection` 已由 `align-home-dashboard-content` 移除（历史快照） |
| `lib/admin/features/task/task_models.dart` | 来源派生、职位层级、`TaskPerson`(=`TaskActor`/`TaskAssignee`)、`TaskView`、`TaskKeyContent`、`TaskDraft`+校验、查询定义、审核决策、写结果 |
| `lib/admin/features/task/task_failures.dart` | 失败族映射（含 `BackendUnavailable`）与用户文字 |
| `lib/admin/features/task/task_rules.dart` | `TaskOrdering`（已确认排序口径）、`AdminTaskPolicy`（矩阵+状态约束+禁用原因）、`TaskEditNotice`（表单/动作说明唯一文案来源）、`TaskEditPlan`/`assessTaskEdit`/`assessTaskCreate` |
| `lib/admin/features/task/company_top_task_config.dart` | 公司十大任务配置（标识+顺序+显示开关）与展示解析（紧凑前移、不补位）；**已删除，历史快照** |
| `lib/admin/features/task/task_repository.dart` | 应用层端口 + 未连接默认实现（每个方法抛 `BackendUnavailable`） |
| `lib/admin/features/task/task_list_controller.dart` | 列表：过滤先于排序、分页（共用 `PagedListController`）、失败重试、查询变更作废旧响应 |
| `lib/admin/features/task/task_detail_controller.dart` | 详情：读取/审核/终止/逻辑删除、世代号作废迟到响应、提交互斥 |
| `lib/admin/features/task/task_form_controller.dart` | 表单：校验→不触达 repository、创建/一般编辑/变更重审/驳回重提、重复提交互斥、一般编辑状态冲突自检 |
| `lib/admin/features/task/company_top_tasks_controller.dart` | 十大配置：权限门、全公司候选分页、勾选确认只写草稿、保存失败保留修改、读取不覆盖未保存编辑；**已删除，历史快照** |
| `lib/admin/features/task/admin_task_widgets.dart` | `AdminFullText`（管理端列表长文本完整阅读浮层）、`AdminNotice`、`AdminFilterChip`、`AdminTaskRow`、`AdminKeyValue`、`AdminActionButton` |
| `lib/admin/features/task/admin_task_list_panel.dart` | 列表区（筛选/关键字/新建/重读/分页/行内动作与禁用原因） |
| `lib/admin/features/task/admin_task_form_panel.dart` | 完整任务表单（名称/详情/起止/关联人、校验文字、关键内容变更确认） |
| `lib/admin/features/task/admin_company_top_tasks_panel.dart` | 公司十大任务设置区（展示预览、把手拖动+X 移出、逐条显示开关、全公司候选勾选）；**已删除，历史快照** |
| `lib/admin/features/task/admin_task_detail_page.dart` | `AdminTaskDetailPage({required String taskId, ...})` 详情与审核/终止/编辑/删除动作 |
| `test/admin/task/{test_support,task_rules_test,task_controllers_test,admin_task_page_test,admin_task_detail_page_test}.dart` | 领域规则、控制器、页面与详情页交互测试；`company_top_task_config_test.dart` 已随配置模型删除（历史快照） |

## 1. Requirement 1「管理端提供任务的完整增删改查」

| Scenario | 实现位置 | 验证证据 | 未完成/外部依赖 |
|---|---|---|---|
| 管理端可完整操作任务（新增、查看、修改、删除） | 新增：`AdminTaskPage._openForm(null)`+`AdminTaskFormController.submit()`→`createTask`；查看：列表 `AdminTaskRow`+`AdminTaskDetailPage`；修改：`assessTaskEdit` 三条动作路径（一般编辑/变更重审/驳回重提）→`updateTask`/`resubmitTask`；删除：`_deleteTask`/`AdminTaskDetailController.delete`→`deleteTask`（逻辑删除，确认对话写明「标记为已删除而不是从存储中移除」） | `admin_task_page_test.dart`：新建任务（校验失败不触达 repository→填写后创建并显示服务端状态）；编辑待审核任务（`update` 且状态不变）；编辑已通过任务（确认后 `resubmit`）；删除（确认后 `delete` 且行消失、取消不删除）；`admin_task_detail_page_test.dart`：详情四项属性、详情页内编辑、详情页删除 | 真实后端调用未接入：`AdminTaskRepository` 只有未连接默认实现与测试替身；服务端派生契约（OpenAPI）为空，端点映射与端到端联调未完成（Q-96） |
| 两端创建任务无差别（来源判定相同） | `TaskSource.derive({creatorId, viewerId})` 只比较两个事实；页面/控制器从不用「哪一端创建」参与判定（`TaskView.sourceFor`、`taskSourceText`） | `task_rules_test.dart`「来源是相对当前用户的判定」三例：本人→个人、他人→公司、同一条派发任务对上级是个人/对下级是公司、管理端创建的任务对创建者是个人；`admin_task_page_test.dart` 列表分别显示「公司 · 创建者 袁员工」「个人 · 创建者 安管理」 | 员工端页面的同一派生规则由 `frontend--field-home`/`frontend--field-task-detail` owner 复用（本 owner 不写员工端）；两端的同一性只在本页与共享规则层验证 |

补充（跨规格但本页必须遵守）：
- 状态约束：待审核不能直接完成、已驳回不能终止、已关闭不再提交 —— `AdminTaskPolicy.terminateBlockReason/reviewBlockReason` + `assessTaskEdit`；证据 `task_rules_test.dart`「权限矩阵与状态约束」「保存动作判定」。
- 审核资格严格上级：`canReviewTask`（本人/同级/下级/关联人都拒绝）；证据 `task_rules_test.dart` + `admin_task_detail_page_test.dart`（同级不可审核、接受→进行中、驳回→已驳回不记完成时间）。
- 一般编辑不得改写状态：`TaskDraft` 结构上无 status 字段；`AdminTaskFormController.submit()` 对一般编辑校验返回状态是否被改写，发现即报冲突；证据 `task_controllers_test.dart`「若一般编辑返回了状态变化 → 如实报冲突」。
- 排序：`TaskOrdering` 四个已确认键（进行中先于已关闭→结束时间→创建时间→id 兜底），且比较不使用其它字段；证据 `task_rules_test.dart`（含「比较只用四个已确认键」，即无优先级比较键）。
- 进度以状态表达、不换算百分比：详情「进度以状态表达」说明 + `TaskStatusChip`；证据：详情页测试断言无 `%`、无「优先级/紧急」。

## 2. Requirement 2「管理端设置公司十大任务」（已撤销，仅历史）

| Scenario | 实现位置 | 验证证据 | 未完成/外部依赖 |
|---|---|---|---|
| 手动选择与排序（最多十条、顺序、显示开关） | `CompanyTopTaskConfig.tryAdd/remove/setVisible/move/replaceSelection`（`move` 的下标语义与 `ReorderableListView.onReorderItem` 一致：最终下标）；`CompanyTopTasksController.toggleCandidate/applySelection/moveEntry/toggleEntryVisibility/save`；UI `AdminCompanyTopTasksPanel`（候选勾选 + 左侧 `ReorderHandle` 把手拖动 + 右侧圆形叉号 + 逐条「主页显示」） | `company_top_task_config_test.dart`「手动选择与排序」（含 `move` 的最终下标与越界收敛）；`task_controllers_test.dart`「确认选择只写草稿…」「保存成功后写入配置」；`admin_task_page_test.dart`「管理员可编辑排序与显示开关，保存才持久化」「拖动把手重排顺序并保存」（保存前无 `saveConfig` 调用，保存后 `topConfig` 生效、显示开关随配置保存） | 真实保存仍未接入后端（配置端口默认显式失败）；配置的持久化形状（标识/顺序/开关）由 backend--task 后续派生的主页配置契约承载（历史；配置及该端口已随本 change 删除） |
| 超过十条 | `CompanyTopTaskConfig.maxEntries=10`、`errorOfAdd→limitReached`、`replaceSelection` 超限返回 `null`；`toggleCandidate` 拒绝并给出文字；UI 显示「已勾选 N/10」 | `company_top_task_config_test.dart`「超过十条：设置不接受该名单，原十条保持不变」；`task_controllers_test.dart`「超过十条：勾选被拒绝，名单保持十条且文字说明」；`admin_task_page_test.dart`「超过十条的勾选不被接受并给出文字」 | — |
| 关闭任务不自动退出名单 | `CompanyTopTasksView.displayedTasks` 不按状态过滤；`CompanyTopTaskEntry.visible` 独立于任务状态 | `company_top_task_config_test.dart`「已关闭任务只要显示开关开启就保留并如实展示状态」（保留 2 条、状态为已关闭、完成时间可见）；`task_controllers_test.dart`「读取配置并按顺序解析展示列表」；页面测试断言已关闭条目仍在名单 | 员工端主页最终展示由 `frontend--field-home` owner 读取同一配置呈现（本页只保证配置与解析口径） |
| 删除任务不自动补位（逻辑删除后紧凑前移） | `CompanyTopTasksView.taskOf` 把逻辑删除视为不可用 → `displayedTasks` 跳过并保持后续相对顺序（列表语义天然无空位）；`unavailableTaskIds` 如实提示；不选择替代任务 | `company_top_task_config_test.dart`「任务被逻辑删除：从主页展示消失、后续前移、不自动补入其他任务」（a,c,d 且长度 3、序号连续）；`task_controllers_test.dart`「逻辑删除的任务从展示跳过，条目整体前移且不自动补位」 | — |
| 保留原任务管理 | 本页同时提供完整增删改查与十大配置两个区（`AdminTaskSection`），互不缩减；十大配置只写配置、不改写任务记录（`TaskView` 在配置编辑后不变） | `company_top_task_config_test.dart`「配置只保存标识与显示开关：不改写任务本身」；`admin_task_page_test.dart` 两个区都可进入并各自工作 | 侧栏两个入口由 `frontend--admin-shell` owner 接线（见 §4） |

补充（权限，`backend--role-permission`）：
- 公司十大任务配置只允许管理员与创始人修改：`AdminTaskPolicy.canConfigureCompanyTopTasks`；部门老总/团队长/员工只读并给出原因。证据：`task_rules_test.dart`；`task_controllers_test.dart`「部门老总只能查看：编辑与保存都不生效并给出原因」；`admin_task_page_test.dart`「部门老总只读并说明原因」。
- 任务增改按矩阵（管理/创始完全放行、老总自己或下级、队长与员工创建者）；证据 `task_rules_test.dart`「任务增改…」「员工不能增改他人任务，删除按同一准则」。
- 管理端准入（员工被拒绝，且不发起请求）：`AdminTaskPolicy.adminEndBlockReason` + 页面 `_admissionDenied` 分支；证据 `admin_task_page_test.dart`「员工没有管理端准入：直接拒绝且不发起任何请求」（`repository.calls` 为空）。

## 3. 全量状态与交互（AGENT-INSTRUCTIONS 第 12 条要求「适用即实现」）

| 状态 | 实现 | 证据 |
|---|---|---|
| 正常 | 列表/详情/配置三处 ready 分支 | 各页面测试 |
| 空 | `AsyncPhase.empty` + 明确空态文字与动作（不填占位条目）；十大配置空名单提示 | 页面测试（空态由 `task_controllers_test.dart` 覆盖 phase；页面空态经 `AsyncRegion`） |
| 失败 | `AsyncRegion(failed)` 带文字与重试；列表分页失败保留已加载内容（`PaperListFooter`） | `task_controllers_test.dart` 首取失败/重试；`admin_task_detail_page_test.dart` 读取失败可重试 |
| 权限 | 员工管理端拒绝（不请求）；动作按矩阵禁用并给出原因（`AdminActionButton.disabledReason` → Tooltip + 语义 hint） | 页面/详情页测试逐项断言 `onPressed == null` |
| 提交中 | `PaperButton` 提交中忽略重复提交 + 控制器 `_isSubmitting`/`_isBusy` 互斥；**确认对话期间按钮不进入提交中**，而是显示「正在等待确认…」，写入期间显示「正在提交…」 | `task_controllers_test.dart` 表单/详情重复提交只产生一次调用；`admin_task_page_test.dart`/`admin_task_detail_page_test.dart` 的确认对话用例（对话打开时页面不再有常驻进行中动画） |
| 分页 | 共用 `PagedListController`/`PagedListView`：按视口加载、末页由后端显式给出、**同一偏移不重复请求** | `admin_task_page_test.dart`「分页列表按视口需要加载到末页并明确结束」（断言请求偏移集合恰为 `{0,20}` 且无重复） |
| 长文本 | 列表单行：省略号 + 悬停/键盘焦点浮层（`AdminFullText`，工作区内、可纵向滚动、Escape 关闭）；详情段落：`ReadOnlyText` 独立滚动完整可读 | `admin_task_page_test.dart`「长任务名：悬停给出完整原文浮层，Escape 关闭」；`admin_task_detail_page_test.dart`「长详情放在独立纵向滚动区域，完整可读不截断」 |
| 取消 | 表单取消（有未保存修改先确认）、放弃修改、放弃勾选、删除/驳回/终止确认对话可取消 | 页面测试（取消不删除、无修改不弹确认）；`task_controllers_test.dart`「放弃修改回到最近一次读取/保存的配置」 |
| 过期响应 | 列表用共用控制器的世代号；详情控制器自持世代号；控制器 dispose 后迟到响应不回写、不留加载态 | `task_controllers_test.dart`「在途响应在销毁后被丢弃，不产生异常也不回写」「销毁后到达的响应被忽略，不留常驻加载态」 |
| 未连接后端（默认） | `UnavailableAdminTaskRepository` 每个方法抛 `BackendUnavailable`；页面默认显示失败区（标题「任务数据暂不可用」，说明「当前版本尚未接入任务数据来源，暂时无法读取或保存任务。」），不显示假任务/假成功 | `admin_task_page_test.dart` 首例 + `admin_task_detail_page_test.dart` 首例 + 控制器「未连接默认实现：显式失败」 |
| 未接入身份 | `actor == null` → 读取照常、写操作全部停用并给出原因；来源显示「尚未取得登录身份，暂无法判定」 | `admin_task_page_test.dart`「未接入身份：读取照常，写操作全部停用」 |
| 两主题/文字缩放 | 只用 `AppTheme` 语义角色与档位，无自建配色/字级 | `admin_task_page_test.dart`「深色主题与放大文字下仍可渲染（无溢出）」 |

## 4. 真实依赖与未完成项（不得视为已完成）

1. **后端联调（阻塞级，Q-96）**：业务 OpenAPI 当前为空。本页只定义应用层端口（`AdminTaskRepository`，12 个业务意图方法）与视图数据；**没有**猜端点、**没有**请求 DTO/序列化、**没有**生产替身。默认页面真实报失败（标题「任务数据暂不可用」）。契约到位后需要：实现适配器（服务端过滤/排序/分页与状态机由服务端判定）、跑通登录+读取+写入+错误+分页+权限的真实联调，并复核 `TaskOrdering` 与服务端排序一致。
2. **`core/auth`（entrypoints owner）未发布**：`actor` 目前只能由外壳注入 `TaskActor`；未注入时页面只读并写明原因。会话到位后由 admin-shell 传入真实身份，页面构造签名不变。
3. **admin-shell 接线（历史快照；配置相关部分已清退）**：`lib/admin/shell/admin_page_bindings.dart` 已把 `/tasks` 绑到
   `AdminTaskPage(actor: TaskPerson(...))`（职位经 `taskPositionOf`），`admin_routes.dart` 提供 `/tasks`。原描述中的「任务管理」条目说明含「公司十大任务设置」与页面内区块切换，已由 `align-home-dashboard-content` 更正：导航说明改为任务增删改查/筛选/状态/权限，`AdminTaskSection`/`initialSection` 与配置区块已移除；当前状态见 `.cache/ui-audit/home-data-final/admin-cleanup-report.md`。任务详情仍由页面内 `Navigator.push` 打开（外壳未提供 `/tasks/:id`）。
   若外壳日后加入深链，只需传 `onOpenTaskDetail`，页面签名不变。
   注意：该绑定 `import '../features/task/task_models.dart' show TaskPerson, TaskPosition;` —— `TaskPerson`
   （= `TaskActor`）与 `TaskPosition` 是跨 owner 的公开名字，重命名会同时破坏外壳集成；`TaskPerson` 按值实现
   `==`/`hashCode`，因此外壳在会话刷新时重建同一身份不会触发本页重建控制器与重复读取。
4. **共享组件版本对齐**：本页只 import `core/ui/paper_ui.dart` 与 `core/theme/app_theme.dart`。若 design-language owner 后续改动这些公共签名，需要同步本页（未自建第二套配色/字级/图标/分页/刷新容器）。管理端列表的完整阅读浮层目前由本页 `AdminFullText` 提供；若该 owner 发布共享的管理端文本浮层组件，应替换实现（避免两套）。
5. **本批自验（已执行，非「父待跑」）**：见 §7。本 owner 已在本机运行 `python .cache/frontend-implementation/self_check.py frontend--admin-task`，最近一次 `analyze` 与 `test` 均为 **exit 0**，测试 **105 例全通过**（9s，远低于每套件 180s 硬超时）。

## 5. Pending decisions（决策歧义，报父；未擅自改需求）

1. **已关闭任务是否允许一般编辑**：`backend--task` 未定义任何可作用于已关闭任务的动作，且「已关闭任务 SHALL NOT 再次提交」。本页据此对已关闭任务只提供查看与逻辑删除（编辑入口禁用并写明原因），未实现「编辑已关闭任务」通道。若产品要求允许修正已关闭任务文案，需要后端明确该编辑是否触发重新判定。
2. **管理端列表默认状态范围**：管理端管理视图默认「全部」，由管理员显式选择状态收窄；`backend--task` 要求「调用场景先按自身已确认的状态边界过滤」，本页把筛选作为显式查询条件（进入查询指纹），排序不参与过滤。若后端为管理端列表规定了固定状态集合，需要以后端为准调整默认值。
3. **审核动作位置**：审核（接受/驳回）与终止放在任务详情页，列表行只提供详情/编辑/删除。规格未规定审核入口位置；若需要在列表直接审核，需要确认（本页不新增未确认入口）。
4. **列表行「删除」按钮的危险色**：按视觉标准危险操作用危险按钮与明确文字；行内删除为紧凑高度（36）。如需与详情页统一为 48 高度，需要设计统一确认。
5. **管理端页眉**：本页不渲染栏目名/类型标题；列表页的页级动作放在页内工具条（页眉刷新入口按标准禁止）。若 admin-shell 发布工作区页眉，可把「新建任务/重新读取」上移，页面逻辑不变。

## 6. 静态检查修复（`.cache/frontend-implementation/diagnostics/frontend--admin-task.log`，full-analyze-03）

按该快照逐条修复，**未删除任何需求、未屏蔽任何检查**（无 `ignore`/`analysis_options` 改动）：

| 快照条目 | 位置 | 处理 |
|---|---|---|
| error `undefined_named_parameter`（`semanticsLabel`） | `admin_company_top_tasks_panel.dart:240` | 改为 `ReorderHandle(semanticLabel: ...)`（对齐 design-language 实际签名） |
| error `undefined_identifier '_candidateQuery'` ×3 | `company_top_tasks_controller.dart:31/147/164` | 统一使用公开 getter `candidateQuery`（查询指纹与 `_candidates` 的 queryKey 同源） |
| error `argument_type_not_assignable`（测试助手参数类型） | `task_controllers_test.dart:539` | 助手参数改为应用层端口 `AdminTaskRepository`（未连接替身与内存替身都能传入） |
| info `deprecated_member_use`（`ReorderableListView.onReorder`） | `admin_company_top_tasks_panel.dart:221` | 迁移到 `onReorderItem`；`CompanyTopTaskConfig.move` 与 `CompanyTopTasksController.moveEntry` 采用其**最终下标**语义（不再自行减一），并同步测试断言 |
| info `prefer_initializing_formals` ×8 | `company_top_tasks_controller.dart:26-28`、`task_detail_controller.dart:18-19`、`task_form_controller.dart:21-22`、`task_list_controller.dart:22-23` | 改用私有命名字段形参（`required this._repository` 等）。其公开参数名去掉下划线（该语言特性由本机 `analyzer-14.4.0` 的 `duplicate_private_named_parameter_test.dart` 确证），因此 `repository:` / `actor:` / `policy:` / `query:` / `taskId:` 等调用点与契约不变 |
| info `use_super_parameters` | `task_controllers_test.dart:747` | 删除该子类替身，改为在内存替身上注入「一般编辑也返回状态变化」的违约开关（`updateReturnsStatusChange`），测试语义不变 |

同一轮另按父要求统一了**面向用户的产品提示**（不改业务能力，只改文案并同步断言）：失败标题/说明不再出现「契约 / OpenAPI / 端点 / 替身 / 适配 / 联调 / core-auth / 服务端」等实现细节，例如
`BackendUnavailable.defaultMessage = '当前版本尚未接入任务数据来源，暂时无法读取或保存任务。'`、标题「任务数据暂不可用」、未取得身份时「尚未取得当前登录身份：读取照常，创建、编辑、审核、终止与公司十大任务配置暂时停用。」、
状态提示「当前状态：待审核」。`task_rules_test.dart` 增加「产品提示不含实现细节词」的断言（OpenAPI/契约/端点/替身/适配/Mock 均不得出现），`describeTaskError` 对未识别的异常只给「操作失败，请稍后重试。」
（不再把异常类名渲染到界面）。工程口径（后端契约未接入、真实适配未完成）继续只保留在代码注释、本 coverage 与 `.cache` 契约中。

注：其他 owner 的页面（如 `admin/features/organization`、`admin/features/home`）仍有「OpenAPI / 契约 / 适配器」字样的**用户可见文案**；本 owner 不改他人文件，仅在此记录，供父统一口径。

业务能力在修复后逐项核对保留：任务增删改查（创建/查看/一般编辑/变更重审/驳回重提/逻辑删除）、四状态审核与严格上级资格、创建者终止、公司十大任务配置（全公司候选勾选、最多十条、互不重复、顺序、逐条显示开关、移出后紧凑前移且不自动补位、已关闭保留）。相关测试断言未删减，仅按新下标语义更新期望值。当前状态补充：其中“公司十大任务配置”已在 `align-home-dashboard-content` 清退，不再属于现行能力；任务增删改查、审核、终止等仍保留。

## 7. 本轮自验与行为修复（full-test-01 → 自验）

### 7.1 真实执行命令与结果（本 owner 在本机执行，非「父待跑」）

| 命令 | 退出码 | 结果 | 日志 |
|---|---|---|---|
| `python .cache/frontend-implementation/self_check.py frontend--admin-task`（基线） | 1 | analyze 1 issue（`type_init_formals`）；test **+93 −12** | `self-check/frontend--admin-task/{analyze,test}.log` 第一次写入（已被下一次覆盖，失败摘要另见 `runtime-failures/frontend--admin-task.log`） |
| 同上（修复后第一次） | 1 | analyze **0**；test **+103 −2** | 同上（第二次写入） |
| **同上（最终）** | **0** | analyze **No issues found**；test **+105 All tests passed!**（9s，未触发 180s 硬超时） | `.cache/frontend-implementation/self-check/frontend--admin-task/analyze.log`、`test.log`、`result.json` |

命令原文：`cd E:\AI\pandora-actions; python .cache/frontend-implementation/self_check.py frontend--admin-task`
（helper 内部：`flutter analyze --no-pub lib/admin/features/task lib/admin/pages/admin_task_page.dart test/admin/task`；
`flutter test --no-pub --concurrency=1 --timeout=30s test/admin/task`；每套件 180s 硬超时记失败。）

### 7.2 行为根因与修复（不删场景/断言、不屏蔽异常、不放宽超时）

| 旧失败（full-test-01） | 共同根因 | 修复 |
|---|---|---|
| 详情页 6 例（接受/驳回/终止/编辑任务/删除/审核失败） | 动作区在 800×600 测试视口之外，`tap()` 只打印 `warnIfMissed` 警告而不报错 → 对话从未打开 | 管理端按桌面工作区给测试视口（`useDesktopWorkspace`：1280×1600），并在点击前 `ensureVisible`（`tapVisible`）后再点；断言不变 |
| 删除是逻辑删除（`pumpAndSettle timed out`） | 删除按钮把「先弹确认、再写入」的 Future 包在按钮里 → 等待用户确认期间按钮一直显示进度动画 → 页面永远有帧 | **行为修复**：确认对话不再放进按钮等待的 Future（列表行用同步壳；详情页/表单用同步入口 `_openConfirm`/`_requestSubmit`），等待确认显示「正在等待确认…」、写入显示「正在提交…」，`_dialogOpen`/`_confirming` 防叠开对话；测试改用有限帧推进（`pumpFrames`） |
| 新建任务（0 个按钮） | 测试用了 `staffActor`：员工没有管理端准入，页面正确显示拒绝态 | 测试改用有准入且默认需审核的 `leadActor`（页面与替身同时换），断言不变 |
| 编辑已通过任务（找不到动作按钮） | `enterText` 之后没有推进帧，动作名称仍显示旧的「保存修改」 | 输入后 `await tester.pump()` 再查找/点击；断言从「找不到」变为**断言新标签存在**后再点击 |
| 编辑待审核任务（看不到规则说明） | 说明只在「已有修改」时出现，用户动手前看不到规则 | **行为修复**：`TaskEditNotice` 作为唯一文案来源，`AdminTaskFormController.notice` 在无修改时按任务状态回退到同一句说明 |
| 长任务名悬停（浮层找不到） | `AdminFullText.overlayKey` 从未挂到浮层上（测试键与实现脱节） | 浮层内容包 `KeyedSubtree(key: AdminFullText.overlayKey)`；悬停/`Escape` 断言不变 |
| `task_rules_test` 任务增改 1 例 | 断言用了「本人创建的」任务来验证「员工不能改他人任务」 | 测试改用**另一位**员工创建的任务，并补充「创建者本人可改」断言；策略实现未改动 |
| 超过十条的勾选 | 候选勾选控件在视口之外，点击落空（旧断言因此是**假通过**） | 先 `ensureVisible` 再点，并补断言「名单长度仍为 10」——断言变强，不再假通过 |
| 分页列表 | 桌面视口下一屏容不下 20 条，首屏即合法地取第二页（旧断言「恰好 1 次 list」与规格的按视口加载冲突） | 替身记录请求偏移；测试改为断言「请求偏移集合恰为 `{0,20}`、同一偏移不重复请求、到末页不再请求」——更贴合规格且更强 |

未使用 `pumpAndSettle` 等待持续光标/自动滚动/进行中动画的位置，一律改为**有限帧推进 + 明确状态断言**；没有提高任何超时，没有 `ignore`，没有删除场景或断言。

### 7.3 Q-97 与父约束照办

- **Q-97 校验边界**：表单只做已确认的结构检查——名称必填（去空白后非空）、截止时间不早于开始时间（`backend--task` 明确列为「起止时间非法」）、关联人须来自候选范围（选择完整性）；**未**添加任何未确认的长度上限、字符集、年龄/数值区间或口令策略，`PaperTextField` 也未设 `maxLength`。日期选择器的 2000–2100 只是选择器导航范围，不是新的校验口径。
- **无 Mock / 无 HTTP**：生产路径仍只有应用层端口 + 未连接默认实现（显式失败）；替身仅在 `test/` 内。未新增任何 HTTP 客户端或打桩。
- **未恢复已删除的 JSON**：未创建/恢复 `backend-contract-source.json` 或任何契约文件；只改自己 21 个文件（14 实现 + 6 测试 + 1 契约/1 coverage 文档）。
- **未改他人文件**：`lib/core/**`、`lib/admin/shell/**`、`lib/field/**`、其他 owner 的 features/pages/tests 均未改动。
- **格式门禁说明**：本机 `dart format --set-exit-if-changed` 对**全仓库**（含他人文件 `lib/core/ui/paper_card.dart`、`lib/admin/shell/admin_routes.dart`、`lib/admin/features/goal/goal_models.dart`）都报 Changed（该 SDK 的新排版风格与仓库现状不同），因此格式化不是本能力的验收项；本页文件与仓库现状风格一致，交由父统一决定是否全仓格式化。

## 8. 待父执行的集成命令（本 owner 已自验 analyze/test，以下为父级全量/构建）

```powershell
cd E:\AI\pandora-actions\pandora_actions
flutter analyze
flutter test test/admin/task
flutter test
flutter build web -t lib/main_admin.dart --base-href=/admins/ --no-web-resources-cdn
```
