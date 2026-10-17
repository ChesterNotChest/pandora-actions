# Coverage — frontend--admin-organization

> 同步 dev 后的状态（2026-10-17）：目标、日志契约与生成客户端已随上游入库。下文 owner 阶段的“空契约／无生成客户端”描述是实施期历史，不能代表当前仓库；页面 API 绑定、真实联调及已登录最终镜像测量仍按 Q-96 后置。

> 主代理集成记录：本文件保留 owner 的分阶段观察；涉及“待父执行”、早期失败、构建及浏览器限制的旧结论，以 [verification.md](../verification.md) 中后续实际验证为准。真实 API 绑定、业务联调及依赖真实登录态的最终镜像性能测量按 Q-96 后置，不计作已通过。

Owner: `frontend--admin-organization` DSH（官方 provider=deepseek-official / model=deepseek-flash）。
主规格：`openspec/specs/frontend--admin-organization/spec.md`（2 Requirements / 7 Scenarios）。
根任务：`openspec/changes/implement-frontend-specs/tasks.md` 第 4 节（4.1、4.2）。

## 交付文件

| 文件 | 作用 |
|---|---|
| `pandora_actions/lib/admin/pages/admin_organization_page.dart` | 页面主类 `AdminOrganizationPage`（默认可 `const` 构造，`repository` 可选注入） |
| `pandora_actions/lib/admin/features/organization/organization_models.dart` | 应用层视图模型（部门/团队/成员/身份/选择） |
| `pandora_actions/lib/admin/features/organization/organization_drafts.dart` | 维护动作草稿（不是请求 DTO，不序列化） |
| `pandora_actions/lib/admin/features/organization/organization_failure.dart` | 与共享失败类型 `AppFailure`/`FailureKind` 的对齐（未连接失败 + 供适配器的稳定码映射） |
| `pandora_actions/lib/admin/features/organization/organization_messages.dart` | 校验/成功/逻辑删除规则文案 |
| `pandora_actions/lib/admin/features/organization/organization_repository.dart` | 应用层端口 + 未连接默认实现（真实失败） |
| `pandora_actions/lib/admin/features/organization/organization_policy.dart` | 维护资格矩阵（事实 + 职位） |
| `pandora_actions/lib/admin/features/organization/organization_controller.dart` | 可测试控制器（状态/刷新/选择/筛选/校验/动作） |
| `pandora_actions/lib/admin/features/organization/widgets/organization_common.dart` | 共享角色组合的小块 + 稳定测试 Key |
| `pandora_actions/lib/admin/features/organization/widgets/organization_workspace.dart` | 工作区、身份范围说明、反馈横幅、主从布局 |
| `pandora_actions/lib/admin/features/organization/widgets/organization_tree_panel.dart` | 组织树（部门→团队→负责人/成员摘要、筛选、重新读取） |
| `pandora_actions/lib/admin/features/organization/widgets/organization_detail_panel.dart` | 所选节点详情 + 资格说明 + 授权动作 |
| `pandora_actions/lib/admin/features/organization/widgets/organization_dialogs.dart` | 表单/确认承载区（对话框） |
| `pandora_actions/test/admin/organization/organization_test_support.dart` | 测试替身与夹具（仅测试） |
| `pandora_actions/test/admin/organization/organization_long_text_test.dart` | 管理端长文本：键盘焦点/悬停完整阅读、未溢出不给提示 |
| `pandora_actions/test/admin/organization/organization_policy_test.dart` | 资格矩阵单元测试 |
| `pandora_actions/test/admin/organization/organization_controller_test.dart` | 控制器状态/校验/动作测试 |
| `pandora_actions/test/admin/organization/organization_repository_test.dart` | 未连接端口与错误族映射测试 |
| `pandora_actions/test/admin/organization/admin_organization_page_test.dart` | 页面实际交互控件测试 |
| `.cache/frontend-implementation/contracts/frontend--admin-organization.md` | 对外契约（页面构造、端口、策略、控制器、Key） |

未修改：其他页面、`admin_app.dart`、`field_app.dart`、`lib/core/**`、`pubspec.yaml`、根 `tasks.md`、`QUESTIONS.md`、Git。

---

## Requirement 1 — 组织架构以树形结构呈现

实现位置：
`organization_tree_panel.dart`（部门→团队→负责人/成员摘要、展开/收起、筛选、重新读取）、
`organization_detail_panel.dart`（团队归属部门不可变更、成员列表、一致性说明）、
`organization_policy.dart`（维护范围与查看范围分开）、
`organization_controller.dart`（一致性校验：`createTeam`/`assignTeamLeader`/`addTeamMember` 在
`membershipIn(...) == false` 时直接拒绝并给出“不自动补建部门关系”的字段错误；`null`（未知）时提交并由后端判定）、
`organization_repository.dart`（读取返回显式部门归属 `OrgTeam.departmentId`、负责人 `leader`、
独立成员关系 `members`、用户自身部门关系 `OrgPerson.departmentIds`，不从负责人多部门关系推导团队归属）。

| Scenario | 实现 | 验证证据（测试名） |
|---|---|---|
| 部门下展示团队 | 树按 `department.teams` 渲染；团队行显示真实负责人与成员人数，展开显示成员姓名 | `组织树与主从布局 › 部门下展示团队、负责人与成员关系`；`… › 展开团队后给出负责人与成员摘要` |
| 部门老总维护下属团队长 | `canCreateTeamIn`/`canAssignTeamLeader` 仅本人负责部门（负责人事实），`canManageMembers` 对部门老总恒为 false；UI 不显示成员维护入口并写明原因 | `维护入口按资格提供 › 部门老总：只维护本人部门下的团队与负责人，不维护普通成员`；`… › 部门老总：其他部门节点仍可见但没有维护入口`；`organization_policy_test.dart › 部门老总 › 只维护本人负责部门下的团队与负责人 / 不维护其他部门的团队 / 不直接维护普通成员，即使团队在本人负责部门下` |
| 团队长维护本团队成员 | `canManageMembers` 仅本人负责团队；成员新增/移除表单与确认流程；无创建团队/任命负责人入口 | `维护入口按资格提供 › 团队长：只维护本人负责团队成员，不创建团队/不任命负责人`；`… › 团队长：其他团队（含同部门）没有成员维护入口`；`维护表单与确认流程 › 添加成员成功：调用仓库并在重新读取后显示新成员`；`… › 移除成员：确认对话框写明用户与团队后调用仓库` |
| 前端不能绕过后端资格 | 页面动作按资格提供但**不是**唯一控制：仓库返回 `FORBIDDEN` 时显示“服务端拒绝了该组织维护操作”且不显示成功；适配器把稳定错误码映射为共享 `FailureKind.forbidden`，控制器不重试写入 | `维护表单与确认流程 › 后端拒绝维护时如实显示失败，不显示成功`；`organization_controller_test.dart › 维护动作执行 › 后端拒绝时如实保留失败，不写成成功`；`organization_controller_test.dart › 后端字段级校验失败定位到字段`；`organization_repository_test.dart › 组织模块错误码与共享失败类型的对齐` |

边界（规格正文）：
- 部门逻辑删除后其下团队一并逻辑删除、组织树不再展示 → 页面在部门详情固定显示逻辑删除规则，确认对话框按真实团队逐一列出；重新读取后消失的所选节点会回落到第一个可见部门并如实提示。
  证据：`维护表单与确认流程 › 删除部门：显示逻辑删除规则并确认后调用仓库`；`组织树与主从布局 › 所选节点消失后回落并如实提示`；`organization_controller_test.dart › 维护动作执行 › 删除部门成功后节点消失且选择回落`。
- 已有无部门团队不纳入本次迁移与兼容展示：页面只呈现读取返回的真实归属，不猜测、不补默认部门（`OrganizationSnapshot` 无“默认部门”字段；部门未知即拒绝维护）。

## Requirement 2 — 组织树与当前节点操作采用清晰主从布局

实现位置：
`organization_workspace.dart`（`sideBySideMinWidth = 820` 与 `stackedTextScale = 1.3` 决定并排/堆叠；
只有两栏：组织树 + 一个连贯的详情承载区；无界高度时退化为按视口计算的固定高度，保证区内滚动边界）、
`organization_detail_panel.dart`（详情、资格说明、规则与动作在同一承载区；内容超长在区内滚动，
动作固定在底部 `Wrap`，窄屏自动换行不裁切）、
`organization_dialogs.dart`（表单与确认在独立承载区内滚动，提交/取消始终可访问）。

| Scenario | 实现 | 验证证据（测试名） |
|---|---|---|
| 选择团队并任命负责人 | 选中团队 → 详情写明“团队「A 组」（部门：研发部）”、当前负责人与一致性规则；表单字段、校验文字、确认/取消都在同一对话框内 | `维护表单与确认流程 › 任命负责人：部门一致性不满足时前端拒绝且不调用仓库`（含目标上下文与字段错误断言）；`维护入口按资格提供 › 管理员：部门与团队的维护入口齐备` |
| 工作区变窄或文字放大 | `LayoutBuilder` + `MediaQuery.textScalerOf` 切换为上下堆叠；树与详情仍在，所选节点与浏览位置保留（选择状态在控制器内，不因布局重建丢失） | `组织树与主从布局 › 窄屏改为上下堆叠且不出现溢出`；`… › 文字放大后改为上下堆叠且不裁切控件`；`… › 宽屏并排：组织树保持固定栏宽，详情在同一行` |
| 查看范围大于维护范围 | 树渲染读取返回的全部可见部门；维护入口仅按资格；范围说明区分查看与维护 | `维护入口按资格提供 › 部门老总：其他部门节点仍可见但没有维护入口`；`员工身份没有任何维护入口`；`organization_policy_test.dart › 范围说明` |

布局约束证据：窄屏/放大测试同时断言 `tester.takeException() == null`（无溢出/无裁切）与两栏几何关系；
并排测试断言树栏宽度等于 `OrganizationWorkspace.treePaneWidth`、两栏顶边同高。

---

## 状态、业务动作与边界清单（不是代表状态）

| 状态/动作 | 实现 | 证据 |
|---|---|---|
| 加载中 | `AsyncPhase.loading` + `AsyncRegion(loadingLabel: '正在读取组织架构')` | 页面测试（未连接仓库用例的首帧即 loading → failed） |
| 就绪 | `AsyncPhase.ready` | 多个页面测试 |
| 空（成功空集合） | `AsyncPhase.empty` + 空态动作（管理员/创始人可新建部门） | `读取状态 › 空结果显示空态：管理员有空态新建入口，团队长没有` |
| 失败 | `AsyncPhase.failed` + `errorMessage`（`AppFailure.userMessage`）+ 数据区重试 | `读取状态 › 未注入仓库时真实报未连接…`、`… › 读取失败后可由数据区重试恢复` |
| 权限拒绝 | `AsyncPhase.denied`（`forbidden` / `admissionDenied`，与失败区分） | `读取状态 › 权限拒绝如实呈现，不当作空结果`；`organization_controller_test.dart › 权限拒绝进入 denied 而不是 failed / 管理端准入被拒同样按无权限呈现` |
| 会话层失败上报 | 凭据失效与管理端准入被拒经 `RuntimeScope.maybeOf(context)?.session.handleFailure(...)` 上报；普通 `FORBIDDEN` 不上报 | `organization_repository_test.dart › 只有凭据失效与管理端准入被拒需要会话层处理`（隔离测试无 `RuntimeScope` → 无操作，控件测试全部通过） |
| 提交中 | `isSubmitting` 禁用按钮 + 控制器忽略重复提交 | `organization_controller_test.dart › 提交中忽略重复提交，只发起一次请求` |
| 刷新（有旧数据） | `isRefreshing` 保留内容；失败保留旧内容 + 横幅 | `读取状态 › 已有内容时刷新失败：保留内容并给出失败提示`；`organization_controller_test.dart › 已有内容时刷新失败…` |
| 并发读取去重 | `_inFlightRead` 合并同一数据源 | `organization_controller_test.dart › 同一数据源不重复并发读取` |
| 部分数据 | `OrganizationSnapshot.isPartial/partialReason` 横幅 | `读取状态 › 只取到部分组织数据时如实提示` |
| 长文本（单行） | 单行放不下统一用 shell 的 `AdminOverflowText`：省略号 + **悬停或键盘焦点**展示完整原文浮层；未溢出不给提示 | `organization_long_text_test.dart`（键盘焦点读到完整原文 / 悬停等价入口 / 未溢出无提示）；组织树与详情中的节点名、负责人与成员行 |
| 长文本（多行） | 详情段落、字段值、逻辑删除规则与维护范围说明用 shell 的 `AdminScrollableText`（不截断，超长区内滚动）；短标签/提示/标题用换行 `Text` | `删除部门：显示逻辑删除规则并确认后调用仓库`、`组织树与主从布局`、`读取状态` 中的长文案断言 |
| 取消 | 对话框取消不写入任何数据 | `维护表单与确认流程 › 取消对话框不产生任何写入` |
| 表单校验 | 必填 + 候选存在 + 部门一致性；字段级错误定位 | `新建团队：必填校验拦住空名称且不调用仓库`；`任命负责人：部门一致性不满足时前端拒绝且不调用仓库`；`organization_controller_test.dart › 维护动作校验` |
| 逻辑删除规则 | 部门详情固定显示 + 确认对话框按真实团队列出 | `删除部门：显示逻辑删除规则并确认后调用仓库` |
| 筛选（浏览辅助） | 客户端仅对已读取可见节点筛选，并写明“不代表系统中不存在” | `组织树与主从布局 › 筛选只影响呈现，清除后恢复`；`organization_controller_test.dart › 筛选只影响呈现并可清除` |

## 联调与外部依赖（真实未完成项，未以假成功代替）

1. **业务 OpenAPI 为空**（技术原因，只记在这里与 `developerDetail`／`dependencyNote`，不进界面文案）：
   `pandora_actions/lib/core/api/generated/` 无 paths/schemas。
   页面默认端口 `UnconnectedOrganizationRepository` 的每个方法都抛共享失败
   `OrganizationFailures.backendUnavailable`（`FailureKind.backendUnavailable`），不返回空组织树、
   不返回假负责人/成员；给用户的说明是「组织数据暂时不可用，请稍后重试。」，
   真实原因写在 `AppFailure.developerDetail`。
   证据：`organization_repository_test.dart`（全方法真实失败 + 产品文案不含实现细节 + 诊断字段保留原因）、
   `读取状态 › 未注入仓库时真实报未连接，不显示任何假数据`（界面只出现普通说法，且 8 个实现状态词全部不出现）。
   **真实读取/写入适配与端到端联调未完成**，需服务端派生契约生成客户端后由适配层映射到
   `OrganizationRepository`（稳定错误码 → `AppFailure` 用 `OrganizationFailures.fromBackendCode`）。
2. **管理端路由接线**：`/org` 与 `AdminPageBindings.production` 归 `frontend--admin-shell` owner
   （其契约 §6 已登记本页类名与文件）；本页提供 `const AdminOrganizationPage()`。接线前页面在真实
   入口中**尚不可达**（本页自身已完成并通过控件测试）。
3. **工作区边距**：本页不自带外边距，依赖 `AdminWorkArea` 的 `EdgeInsets.all(24)`
   （admin-shell 契约 §4）。若外壳改为无内边距，需要在外壳侧调整，页面不重复叠加。
4. **会话身份与失败上报**：`core/auth`（entrypoints）已发布 `SessionUser`/`AuthSession`/`AuthRepository`
   与共享失败类型 `AppFailure`。适配器把 `SessionUser.positionName` 映射为 `OrgPosition`；
   本页经 `OrganizationOverview.viewer` 使用它，不定义第二套鉴权、不读会话存储。
   凭据失效与管理端准入被拒经 `RuntimeScope.maybeOf(context)?.session.handleFailure(...)` 上报
   （无 `RuntimeScope` 的独立控件测试中为无操作）；业务 403 不触发登出。
5. **共享视觉组件**：`core/ui/paper_ui.dart`、`core/theme/app_theme.dart` 已发布；本页按**真实签名**
   对齐（`AsyncRegion.onRetry` 为 `VoidCallback?`、`onRefreshSemanticsAction` 提供辅助技术刷新入口、
   `PaperDropdownField.onChanged` 为 `ValueChanged<T?>`），只引用共享组件与色板/字级/档位，
   未自建配色、字号或圆角常量。
6. **管理端长文本阅读**：`frontend--admin-shell` 的 `AdminOverflowText` / `AdminScrollableText`
   已落地并**已接入**（其契约 §5）：单行放不下时鼠标悬停**或键盘焦点**都能读到同一份完整原文，
   未溢出时不给提示；详情段落与字段值用多行阅读组件，不截断、超长区内滚动。
   证据：`organization_long_text_test.dart`（3 条）：`AdminFullTextOverlay` 在聚焦后出现、
   悬停为等价入口、未溢出时不出现。
7. **用户—部门关系维护入口**：本页只维护团队、团队负责人与团队成员关系；用户—部门关系
   （含普通成员）的维护界面属于规格未要求范围，见下方待决事项 D2。

## 真实执行证据（本 owner 在授权 shell 下自行运行）

命令（工作目录 `E:\AI\pandora-actions`，官方 self-check helper，Flutter worker ≤2、测试 concurrency=1）：

```powershell
python .cache/frontend-implementation/self_check.py frontend--admin-organization
```

`self_check` 实际执行的两条命令与结果（`.cache/frontend-implementation/self-check/frontend--admin-organization/result.json`）：

| 检查 | 命令 | 退出码 | 结果 | 日志 |
|---|---|---|---|---|
| 静态分析 | `flutter analyze --no-pub lib/admin/features/organization lib/admin/pages/admin_organization_page.dart test/admin/organization` | **0** | `No issues found!`（3 个分析项，含测试目录） | `…/self-check/frontend--admin-organization/analyze.log` |
| 本能力测试 | `flutter test --no-pub --concurrency=1 --timeout=30s test/admin/organization` | **0** | **`+88: All tests passed!`**（无失败、无跳过；5 个测试文件；用时 13s） | `…/self-check/frontend--admin-organization/test.log` |

用例分布：页面交互 30 / 控制器 30 / 资格策略 15 / 端口与失败映射 10 / 长文本 3 = **88**。
`result.json` 的 `source_hashes_before` 与 `source_hashes_after` 完全一致 → 运行期间源码未被改动，
结果对应当前交付版本。首次运行前的自查（`dart analyze` 我的三个路径）也返回 `No issues found!`。

本能力共跑过三轮 self-check，均绿（第 2、3 轮为产品文案泄漏修复后的复验）：

| 轮次 | analyze | test | 说明 |
|---|---|---|---|
| 1（修复 hint/error 撞词 + 有限等待后） | 退出码 0 | 退出码 0，`+88 All tests passed` | `新建团队：必填校验…` 在 `00:06 +22` 通过 |
| 2（产品文案泄漏修复后） | 退出码 0，`No issues found! (ran in 2.4s)` | 退出码 0，`+88 All tests passed`（`00:11 +80` 通过「失败说明是普通用户说法…」） | 界面/文案不再出现实现细节 |
| 3（校验文案去内部标识后，最终） | 退出码 0 | 退出码 0，`+88 All tests passed` | 7 个受影响文件的 SHA-256 与 `result.json` 的 `source_hashes_after` 全部一致 |

此前观察到的失败（`runtime-failures/frontend--admin-organization.log`：`新建团队：必填校验拦住空名称且不调用仓库`
在 `admin_organization_page_test.dart:359` 期望 1 个「请输入团队名称」却命中 2 个）已修复并按上表复验。

## 第五轮（集成审查）产品文案泄漏修复

| 现象 | 修复 |
|---|---|
| `OrganizationFailures.backendUnavailableMessage` 把「业务接口契约（OpenAPI）当前为空」与「请接入生成客户端」当成**产品错误提示** | 改为普通用户说法：**`组织数据暂时不可用，请稍后重试。`**；真实原因移到 `AppFailure.developerDetail`（新常量 `backendUnavailableDeveloperDetail`），界面只展示 `userMessage` |
| 其它可能被误当产品说明的实现细节 | `UnconnectedOrganizationRepository.dependencyNote` 增加注释约束「仅供诊断与 coverage，不得进入任何界面文案」；全库自查后，本能力 lib 中仅剩这两处**开发者常量**含实现术语，无任何用户可见字符串含 `OpenAPI/契约/接口/端点/适配器/客户端/DTO/Mock/Exception/paths/schemas/尚未接入/接入` |
| 需要防回归 | 新增共享清单 `kImplementationTerms`（`organization_test_support.dart`）并在两处断言：① 仓库层：`failure.userMessage`/`failure.message` 不含任一实现术语，且 `developerDetail` 保留原因；② 页面层：失败态界面出现「组织数据暂时不可用／稍后重试」，且 13 个实现术语全部 `findsNothing`。失败仍明确：`phase == failed`、`snapshot == null`、无组织树、无占位数据，重试可用 |
| 同类问题：校验文案回显内部标识 | `departmentNotVisible` / `teamNotVisible` 不再输出 `目标部门（d-missing）` 这类内部 id，改为 `该部门已不在当前可见范围内，请重新读取组织架构后再试。`／`该团队…`；目标标识移入 `AppFailure.developerDetail`（`departmentId=…` / `teamId=…`），控制器测试断言 `userMessage` 不含该 id 且 `developerDetail` 保留它 |
| D1（部门记录编辑资格） | 父登记 QUESTIONS；本页保持 frontend 更窄范围（部门名称/负责人/删除仅管理员与创始人），**未改任何权限判定** |

**用户可见文案终稿**（本能力）：

- 未连接/不可用：`组织数据暂时不可用，请稍后重试。`
- 目标节点已不可见：`该部门已不在当前可见范围内，请重新读取组织架构后再试。`（团队版同）
- 诊断字段（**不显示**）：`AppFailure.developerDetail = '业务 OpenAPI 当前为空（paths/schemas 均无）；组织架构的真实读写适配尚未接入。'`
- 全库自查结果：本能力 `lib/` 中仅剩两处**开发者常量**含实现术语
  （`OrganizationFailures.backendUnavailableDeveloperDetail`、
  `UnconnectedOrganizationRepository.dependencyNote`，均带注释禁止进入界面），
  其余用户可见字符串不含 `OpenAPI/契约/接口/端点/适配器/客户端/DTO/Mock/Exception/paths/schemas/尚未接入/接入`。

**第三轮 self-check（本轮最终）**：analyze 退出码 0、test 退出码 0、`+88 All tests passed!`；
`source_hashes_after` 与交付文件逐一比对一致（7 个受影响文件全部 OK）。

## 第四轮（`runtime-failures/frontend--admin-organization.log`）失败与测试接线修复

| 现象 | 根因 | 修复 |
|---|---|---|
| `新建团队：必填校验…` 断言 `find.text('请输入团队名称')` 命中 2 个 Text | 同一字符串同时是**输入提示**（hint）与**必填错误**（errorText），二者在字段空且校验失败时同时渲染 | 提示改为示例/中性文案（`例如：研发部`、`例如：后端组`、`从用户目录中选择`、`从用户目录中选择（已排除现有成员）`），错误文案仍是 `请输入…`。断言保持 `findsOneWidget`（未放宽），且现在真正校验的是字段级错误 |
| 长时间等待仍可能被持续动画拖住（光标闪烁、自动滚动） | 部分等待以「界面完全静止」为条件 | 新增有限等待：`pumpUntil` / `pumpUntilDialogSubmittable` / `pumpUntilDialogClosed` / `pumpUntilText` / `pumpUntilKey`（`organization_test_support.dart`），对话框打开、提交、取消、下拉选择、筛选、刷新失败、重试等全部改为**等待明确状态**（提交按钮可交互 / 对话框关闭 / 字段错误或横幅出现 / 控件出现）。等待后仍照常断言原行为；超时直接以 `TestFailure` 失败（不掩盖、不延长、不放宽） |
| 下拉候选可能点到为测量而构建的隐藏项 | `find.text(label).last` 不区分可见菜单项与内部测量项 | `selectPersonOption` 改为 `find.text(label).hitTestable()`：等待**可点中**的候选出现并点它，随后等提交按钮重新可交互（菜单遮罩消失） |

回归护栏保留：`打开维护对话框不使底层按钮停留在提交中（无无限进度动画）` 断言对话框打开期间
`find.byType(CircularProgressIndicator) == findsNothing`，钉住第三轮修掉的“按钮永远提交中”。

**Q-97 边界照办**：本页只做「明确必填（名称非空、负责人/成员必选）」与「部门一致性（团队所属部门）」
这类规格已确定的检查；**不**自行添加长度上限、字符格式或密码强度限制（本页无密码字段），
未规定的字段规则不升级为业务规则；服务端字段拒绝经 `AppFailure.fieldErrors` 如实回显。

## 第二轮诊断（`.cache/frontend-implementation/diagnostics/frontend--admin-organization.log`）修复记录

| 诊断 | 处理 |
|---|---|
| `prefer_initializing_formals`（`organization_controller.dart:20`） | 改为 `AdminOrganizationController({required this.repository})` + 公开只读字段 `repository`（命名参数不能是私有名，故保留命名参数、字段公开） |
| `prefer_initializing_formals` ×2（`organization_models.dart:337/341`） | `OrgSelection.department(this.id)` / `OrgSelection.team(this.id)` |
| `use_null_aware_elements` ×3（`organization_common.dart`） | `if (trailing != null) trailing!` → `?trailing`（`OrganizationNoticeBlock` / `OrganizationSectionTitle` / `OrganizationPersonRow`） |
| `argument_type_not_assignable`（`organization_workspace.dart:237`） | `math.max(320, …)` → `math.max(320.0, …)`，返回 `double` |
| `argument_type_not_assignable` ×4（`admin_organization_page_test.dart:348/374/397/461`） | `selectPersonOption` 形参是 `Key`，调用处改为传 `OrganizationKeys.formField(...)`（不再传 `find.byKey(...)`） |
| 长文本要求（父第二轮指令） | 单行统一改用 shell `AdminOverflowText`（键盘焦点 + 悬停完整读），详情段落/字段值改用 `AdminScrollableText`；新增 `organization_long_text_test.dart` 验证键盘焦点路径 |

### 第三轮（`.cache/frontend-implementation/org-test-02.log`：80 通过 / 7 失败，全部维护对话框 `pumpAndSettle timed out`）

**根因（本页代码，不是 core）**：打开维护对话框的动作把 `showDialog` 的 Future 交给了
`PaperButton.onPressed`。`PaperButton` 的契约是「`onPressed` 返回 Future → 显示进度并忽略重复提交」，
而 `showDialog` 的 Future 要到对话框**关闭**才完成——于是对话框打开期间底层按钮一直处于提交中，
渲染不确定 `CircularProgressIndicator`，进度动画永不结束，界面永不静止（`pumpAndSettle` 超时），
生产环境同样表现为按钮假“正在提交”。

判别证据：7 个失败点全部是 `PaperButton` 打开对话框的那一行
（`admin_organization_page_test.dart` 324/340/369/392/432/458/483）；唯一通过的对话框用例
`移除成员` 用的是 `PaperIconButton`（回调类型 `VoidCallback`，不进入提交中）——与机制完全吻合。
排除另外两种猜测：本页不用员工端自动滚动 `OverflowText`（`AdminOverflowText` 只在悬停/聚焦且真溢出时动作，
不会持续排帧）；光标闪烁在测试里是 500ms 定时器 + 100ms 步进，属有界行为，且无输入框的确认对话框也失败。

**修复**：所有「打开对话框」的动作改为不返回该 Future（`onPressed: () => unawaited(show…Dialog(...))`），
涉及新建部门（工作区空态 + 身份栏）、新建团队、修改部门、删除部门、任命负责人、添加成员、移除成员确认。
对话框自身的提交/确认按钮仍返回 Future（真实提交中状态，随提交结束而结束）。

**新增回归测试**：`维护表单与确认流程 › 打开维护对话框不使底层按钮停留在提交中（无无限进度动画）`
——对话框打开期间断言 `find.byType(CircularProgressIndicator) == findsNothing`，取消后可再次打开同一表单。
既有 80 条行为未改（只新增该条 + 生产侧时序修正），未删除任何场景、未放宽任何成功断言。
该修复已由本轮 self-check 实跑确认：`flutter test --no-pub --concurrency=1 --timeout=30s test/admin/organization`
退出码 0、`+88: All tests passed!`。

## 决策记录（已按规格与共享契约确定，非歧义）

- **就绪阶段不由 `AsyncRegion` 包裹**：`AsyncRegion` 的刷新中分支把内容放进无界 `Column`
  （`case AsyncPhase.ready: if (isRefreshing) Column([bar, child])`），与本页“两栏各自区内滚动”
  的有界主从布局冲突。本页在就绪阶段自行给出同一语义的轻量刷新中提示（不遮旧内容、不把旧数据
  标为已更新），加载/空/失败/权限四种状态与数据区重试仍由 `AsyncRegion` 承担。
- **页面不自带外边距**：工作区边距由 `AdminWorkArea`（24）提供，避免 48 的双重边距。
- **失败类型不自建**：统一用 `AppFailure`/`FailureKind`；字段级错误放在应用层结果
  `OrgActionResult.fieldErrors`（共享类型只有一个 `fieldName`）。
- **长文本统一走 shell 组件**：单行只读文本一律经 `OrganizationEllipsisText` → `AdminOverflowText`
  （悬停或键盘焦点完整读），不再保留 Tooltip-only 的第二套实现；详情段落/字段值/规则与范围说明
  用 `AdminScrollableText`；短标签、提示条文字与标题用换行 `Text`（不截断、不额外套滚动区）。
  这与 `frontend--admin-shell` §5 一致，也与 personnel / goal / goal-archive 各页的用法一致。
- **控制器端口字段公开**：`AdminOrganizationController({required this.repository})` + 只读字段
  `repository`——Dart 不允许私有命名参数，公开只读字段既消除 `prefer_initializing_formals`，
  也不改变注入方式（调用处仍写 `repository: ...`）。

## Pending decisions（决策歧义，报父，不擅自改需求）

- **D1 部门记录本身的维护入口只给管理员/创始人**：`backend--department` 允许部门老总修改本人
  负责的部门（`crt:edit:dept`），但本规格的 Requirement 写的是部门老总“仅维护本人负责部门下的
  团队及负责人”。本页按更窄范围实现（部门名称/负责人/删除仅管理员与创始人），并在页面写明
  “部门名称与部门负责人由管理员或创始人维护”。前端更窄不越权；若需求方希望部门老总也能改本部门，
  需要放开 `OrganizationPolicy.canManageDepartmentRecords` 与对应表单（一处改动 + 测试调整）。
- **D2 用户—部门关系（含普通成员）无本页入口**：`backend--user-department` 规定部门老总只能维护
  本人部门下团队负责人的部门关系。本规格未要求该维护界面，本页因此不提供，只在任命/加入做一致性
  校验并明确“不自动补建部门关系”。若需要入口，应作为独立页面/规格补充，不在本页扩权。
- **D3 团队删除无入口**：`backend--team` 有团队逻辑删除与计数语义，但本规格未要求团队删除；
  本页不提供（避免超出资格范围）。若需要，应补充“部门老总删除本部门团队”的明确口径。
- **D4 负责人任命候选来自读取返回的用户目录**：真实接口的候选范围（是否需要按部门过滤、是否分页）
  未在规格中确定。当前实现按“目录 - 现有成员”给候选，一致性由字段级校验与后端判定；
  契约到位后如需按部门过滤候选，仅调整适配器的 `directory` 映射。
