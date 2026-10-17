# Coverage — frontend--field-profile（owner：frontend--field-profile DSH）

> 同步 dev 后的状态（2026-10-17）：目标、日志契约与生成客户端已随上游入库。下文 owner 阶段的“空契约／无生成客户端”描述是实施期历史，不能代表当前仓库；页面 API 绑定、真实联调及已登录最终镜像测量仍按 Q-96 后置。

> 主代理集成记录：本文件保留 owner 的分阶段观察；涉及“待父执行”、早期失败、构建及浏览器限制的旧结论，以 [verification.md](../verification.md) 中后续实际验证为准。真实 API 绑定、业务联调及依赖真实登录态的最终镜像性能测量按 Q-96 后置，不计作已通过。

> Integration acceptance (2026-10-17): the full Flutter suite passed 1699 tests after the shared gesture fixes (verification.md). Earlier shared-component failures below are historical and superseded. Concrete API binding and live API integration remain explicitly deferred by Q-96; no production mock is connected.

规格：`openspec/specs/frontend--field-profile/spec.md`（8 Requirement / 15 Scenario，sha256 `cb9f0f808eec828ab3412206c5fcb17bd73e0af2bd2f13678e02bdeee77a262b`）
变更：`openspec/changes/implement-frontend-specs/`（tasks 17.1–17.8）
对外契约：`.cache/frontend-implementation/contracts/frontend--field-profile.md`

## 0. 交付文件（仅本 owner 所有权范围内）

实现：

| 文件 | 内容 |
|---|---|
| `pandora_actions/lib/field/pages/field_profile_page.dart` | 主类 `FieldProfilePage`（可 `const` 构造；`repository`/`session`/`clock`/`section`/`onSignedOut` 注入）、页眉（概览无页眉 / 子页返回 + 本人上下文）、可见性门控、`FieldPageFrame` 下拉刷新、退出确认（`showPaperConfirmDialog`）与跳转 |
| `.../features/profile/profile_models.dart` | `ProfileClock`/`ProfileMonth`（东八区自然月）、`ProfileUser`/`ProfileDraft`、`ProfileMbti`（16 型）、`ProfilePasswordDraft`、`ProfileMonthlyStats`（二值活跃度 + 去重工作量）、`ProfileFailure`/`BackendUnavailable`/`describeProfileError` |
| `.../profile_repository.dart` | 应用层端口 `ProfileRepository`、`ProfilePasswordChange`、`ProfileSessionPort` 及未连接默认实现（显式失败） |
| `.../profile_controller.dart` | `FieldProfileController`：读取/刷新/世代作废/跨月/草稿/保存/改密/退出状态机；`sessionPort`（显式注入 > 运行时解析 > 显式失败） |
| `.../profile_section.dart` | `ProfileSection`、`FieldProfileRoutes`（转引 `FieldRoutes.profile/profileEdit/profilePassword`） |
| `.../profile_widgets.dart` | 页面级组合件（信息行 `ProfileInfoRow`、入口行 `ProfileActionRow`、只读标记、提示条 `ProfileNotice`），全部落在公共 `PaperCard`/`PaperButton`/`PaperIcon`/`ReadOnlyText` 之上 |
| `.../profile_activity_heatmap.dart` | 当月「是否保存过日志」二值热图（周一起始、语义标签、`PaperGlyph.check` 形状冗余） |
| `.../profile_overview.dart` | 概览：身份卡 + 只读边界 + 入口 + `AsyncRegion` 活跃度/工作量 + 底部退出登录 |
| `.../profile_edit_section.dart` | 修改个人信息子页（4 个 `PaperTextField` + 只读 id/职位 + 校验/失败/成功/放弃草稿） |
| `.../profile_password_section.dart` | 修改本人密码子页（3 个 `obscureText` 字段、无账号选择、成功清空不回显） |

公共组件：`lib/core/ui/paper_ui.dart` 已由 frontend--design-language owner 发布并被本页采用
（`FieldPageFrame`/`PullToRefresh`/`PageHeader`/`PaperCard`/`PaperButton`/`PaperIcon`/`AsyncRegion`/
`PaperTextField`/`ReadOnlyText`/`OverflowText`/`PaperSectionTitle`/`showPaperConfirmDialog`）。
本页不再自建刷新容器、卡片、按钮或图标库。

测试（`pandora_actions/test/field/profile/`）：`profile_test_doubles.dart`（显式测试替身）、
`profile_models_test.dart`（25 例）、`profile_controller_test.dart`（36 例）、
`field_profile_page_test.dart`（38 例 widget/交互）——合计 99 例。

未触碰：`lib/core/**`、`lib/field/navigation/**`、其它 `lib/field/pages/**`、`lib/admin/**`、
`pubspec.yaml`、根 `tasks.md`、`QUESTIONS.md`、Git。

本批（父约束补充）三件事：① 表单校验按 **Q-97** 只保留已确认结构检查（姓名必填、年龄整数、
**真实 16 型 MBTI**、密码必填且两次一致），未规定的长度/年龄边界/电话格式/口令强度一律不在前端阻断；
② `ProfileSessionPort` 默认接到**运行时会话**（`FieldPageDependencies.profileSession`，真实外壳为
`AuthSessionProfilePort` → 服务端撤销；撤销确认后才清本端凭据，失败保留会话），不再「永远未配置」；
③ 静态诊断 4 项（1 warning / 1 error / 2 info）全部修复（见 §5）。

## 1. 逐 Requirement / Scenario

### R1 陈列个人信息（Scenario：进入我的）

- 实现：`profile_overview.dart::_identityCard`（`CircleAvatar` 内姓名首字 `ProfileUser.avatarInitial`；
  `ProfileInfoRow` 陈列 用户标识/职位/姓名/年龄/电话号码/MBTI，值用 `ReadOnlyText` 完整可读）；
  `ProfileUser.positionLabel` 缺失时显示「职位未记录」。
- 证据：
  - widget「呈现头像标识与本人字段，用户标识与职位为只读且无职称字段」（头像字、id、年龄、电话、
    MBTI、只读标记 2 个、无 职称/晋升通道/入职时间 标签）。
  - widget「姓名缺失时如实显示未填写，不伪造」（3 处「未填写」）。
  - 单元：`ProfileUser` 头像字素（含空白姓名 → `?`）、`positionLabel` 兜底、`toDraft` 映射。
- 头像来源说明（真实缺口，不伪造素材）：`backend--user` 无头像列，页面用姓名首个字素做确定性标识，
  不引入外部图片；若需真实头像需后端加字段（见 §3 决策 2）。

### R2 修改个人信息（Scenario：修改入口存在）

- 实现：`profile_overview.dart::_actionsCard` 的「修改个人信息」入口（`PaperCard(onTap:)` 的
  `ProfileActionRow`）→ 页内切到 `ProfileEditSection`：姓名/年龄/电话号码/MBTI 四个 `PaperTextField`；
  用户 id 与职位为只读行 + 文字「只读」标记（Q-94 临时边界）。
- 证据：
  - widget「入口进入表单：四个可写字段 + id/职位只读 + 子页页眉为本人上下文」
    （`fieldLabels == ['姓名','年龄','电话号码','MBTI']` 结构性排除废除字段、初值来自服务端、
    只读 2 个、`PageHeader.showBack == true` 且 `contextLabel == '张三'`、`actions` 为空）。
  - widget「保存成功：服务端确认后提示已保存，概览同步更新」；「校验失败不发请求，并聚焦枚举顺序里
    第一个出错字段」；「必填姓名缺失时给出文字且不影响其它字段输入」；「Q-97：未确认的长度/范围/格式
    不在前端阻断（保存请求照发）」；「MBTI 非 16 型：给出文字且不发请求」；「服务端失败：显示字段错误、
    保留输入、不伪装成功」；「提交中忽略重复点击，只提交一次」；「放弃修改清掉草稿并回到概览」；
    「返回键回到概览而不是弹出页面」；「section 参数可直达子页（供 /profile/edit 等路由接线）」。
  - 单元：`ProfileDraft.validate` 只做已确认的结构检查（姓名必填、年龄整数、MBTI 16 型；
    Q-97：长度/范围/电话格式不阻断）；控制器保存成功/校验失败不发请求/服务端字段错误回填/
    重复提交忽略/无基线不发请求。

### R3 提供修改本人密码入口（Scenario：入口存在 / 修改需核验当前密码 / 成功后旧密码失效）

- 实现：`profile_overview.dart` 的「修改密码」入口 → `ProfilePasswordSection`（当前密码/新密码/
  确认新密码三个 `PaperTextField(obscureText: true)`，无账号选择控件）；
  `ProfileRepository.changeOwnPassword(ProfilePasswordChange)` 只携带当前密码与新密码；
  密码内容不进入控制器字段、不跨子页保留。
- 证据：
  - widget「入口存在：三个遮蔽字段、无账号选择、显示当前账号」（`fieldLabels` 恰为三个密码字段、
    无 `DropdownButton/DropdownButtonFormField/DropdownMenu`、每个 `PaperTextField.obscureText == true`、
    只读「当前账号」行）。
  - widget「校验失败不发请求；两次输入不一致有文字」；「成功后提示已修改、请求带当前密码核验、
    界面不回显并清空输入」（替身记录 `currentPassword/newPassword`、`Text` 中不出现明文、输入框清空）；
    「当前密码核验失败：如实失败、原密码未变更、可修正重试」。
  - unit：`ProfilePasswordDraft.validate` 只做必要结构检查（当前/新密码必填、两次一致；Q-97：
    长度/强度/是否与当前相同不阻断）；改密成功/核验失败/重复提交忽略/`resetPasswordResult`；
    `ProfilePasswordChange.toString()` 与草稿 `toString()` 掩码不含密码。
- **成功后旧密码失效**属服务端合同（`backend--user`「本人改密 … 后续登录接受新密码，不再接受旧密码」）：
  本页只负责提交当前密码核验、如实反馈并声明「请使用新密码登录」，不宣称已完成服务端口令轮换；
  该 Scenario 的端到端证据需要真实接口联调（§4 未完成项 1）。

### R4 页面底部提供红色退出登录按钮（Scenario：查看退出入口）

- 实现：`profile_overview.dart::_logoutArea` 位于内容最后（活跃度/工作量卡片之后），
  `PaperButton(label: '退出登录', variant: PaperButtonVariant.danger, icon: PaperGlyph.logout, expand: true)`
  —— 危险色实心胶囊由公共组件按主题统一着色，文案固定「退出登录」。
- 证据：widget「底部危险按钮文案明确，位置在内容底部」（`variant == danger`、`label == '退出登录'`、
  按钮顶部 y 大于工作量数值 y）。
- 不依赖颜色单独表意：按钮有明确动作文字 + `Icons`/图标形状（widget 断言 label/variant）。

### R5 退出前确认（Scenario：取消退出 / 确认退出）

- 实现：`FieldProfilePage._requestLogout` 先 `showPaperConfirmDialog(danger: true)`
  （标题「退出登录？」，动作「取消」/「确认退出」）；`confirmed == false` 直接返回，
  不触碰控制器与任何端口。
- 证据：
  - widget「点击后弹确认；取消不动凭据、仍保持登录」（弹出前 `session.calls` 为空；取消后仍为空且资料仍在）。
  - widget「确认退出：先服务端撤销、后本机清理、返回登录页，返回导航不回到已登出页面」
    （确认后 `session.calls == ['revoke','clear']`、界面切到 `/login`、`router.canPop() == false`）。
  - 单元「未确认时不产生任何会话调用，也不进入退出完成」。

### R6 退出后不能恢复原登录状态（Scenario：服务端凭据失效 / 撤销未成功 / 清理并返回登录 / 返回或重新打开 / 业务数据保留）

- 实现：`FieldProfileController.confirmLogout()` 两阶段（`revokeCurrentSession()` → 服务端确认后才
  `clearLocalSession()`），成功后 `_clearLocalState()`（清空 user/统计/草稿并递增世代作废在途响应）
  → `logoutPhase = signedOut` → 页面 `_goToLogin()`（`GoRouter.maybeOf(context)?.go(FieldRoutes.login)`
  或注入的 `onSignedOut`）。
- 证据：
  - 单元「成功：先服务端撤销、后本机清理，并清空上一用户的资料/统计/草稿」（调用顺序 `['revoke','clear']`、
    `isSignedOut`、`user/activity == null`、草稿清空）。
  - 单元「撤销失败：如实失败、保留当前状态、可重试」（`clearCalls == 0`、`isSignedOut == false`、
    资料与草稿保留、重试后 `['revoke','revoke','clear']`）；widget「撤销失败：如实提示、保留登录状态、
    可重试且重试后完成」（文案「退出未完成」「退出没有完成…」+ `重试退出` 按钮 + 重试后「已退出登录」
    且不再显示上一用户姓名）。
  - 单元「服务端已失效但本机清理失败：不进入退出完成，重试不重复撤销」（`sessionRevoked == true` 但
    `isSignedOut == false`；重试仅补清理：`['revoke','clear','clear']`）。
  - 单元「退出后迟到响应不回写上一用户数据；已退出后不再读取」；「重复确认退出不重复撤销」。
  - widget「退出提交中按钮进入提交态并忽略重复点击」（`isLoggingOut` 时按钮 `onPressed == null`、
    文案「正在退出」、`revokeCalls == 1`）。
  - **运行时会话接线**：widget「运行时会话：未注入 session 时从外壳依赖解析并完成退出」
    （`FieldPageDependenciesScope(FieldPageDependencies(profileSession: …))` → 未注入 `session:` 时
    退出走该端口，`calls == ['revoke','clear']`）；「显式注入的 session 优先于运行时依赖」；
    单元「未注入时用运行时解析结果完成撤销与本端清理」「显式注入的端口优先于运行时解析」
    「既未注入也无运行时解析：显式失败，保留会话与资料」。
    真实适配器 `AuthSessionProfilePort`（navigation owner，`AuthSessionController.logout()` →
    服务端撤销；撤销确认后清本端凭据）即放在该依赖槽位，由 `field_page_scope_test` 断言。
  - 服务端凭据失效（用原凭据请求被拒）与「业务数据保留」（退出不删除账号/任务/日志）是 `backend--user`
    的服务端合同，本页不做也无法伪造：客户端证据是**只在服务端确认失效后才进入退出完成**，
    且退出流程除会话端口外没有任何写操作（无删除业务数据的调用）。
  - **返回或重新打开**：`/login` 用 `go` 替换（widget 断言 `canPop() == false`）；
    「重新打开应用不恢复已登录状态」依赖 entrypoints owner 的会话持久化清理
    （本页通过 `clearLocalSession()` 触发，见 §3 决策 3 与 §4 未完成项 2）。

### R7 展示活跃度与工作量（Scenario：展示活跃度和工作量）

- 实现：控制器读取 `readMonthlyStats(东八区当前月)`；`ProfileMonthlyStats.of` 收敛数据
  （越界日期丢弃、任务 id 去重、空白丢弃）；`ProfileActivityHeatmap` 逐日 0/1 呈现
  （柔和黄底 + `PaperGlyph.check` + 语义标签 `YYYY.MM.DD 周X 已保存日志|未保存日志`），
  工作量显示去重后的不同任务数。
- 证据：
  - 单元：`ProfileMonthlyStats` 的二值/去重/越界丢弃/真实零值；`ProfileClock` 东八区边界
    （UTC 15:59:59 与 16:00 分属两个月）、`businessDateOf`、`nowProvider` 跨月；
    `ProfileMonth.daysInMonth`（28/29/30/31）与 `containsDay`。
  - widget「活跃度按日二值（越界与重复被收敛），工作量按去重任务数」（✓ 形状 2 个、工作量 `2`、
    `本月已保存 2 天（共 28 天）`、语义标签 `2026.02.03 周二 已保存日志` / `2026.02.04 周三 未保存日志`）。
  - widget「真实零值显示 0 并说明不是读取失败」；「统计读取失败时不显示任何数字（失败与零值可区分）」。
  - 未使用任务完成率、日志字数或颜色深浅替代（热图为二值 + 形状 + 文字；模型无字数/强度输入）。

### R8 统计随数据变化（Scenario：统计数据更新）

- 实现：每次可见性恢复、下拉刷新、跨月都重新读取；`refresh` 递增世代号丢弃过期响应；
  返回其它月份的结果被丢弃并给出「读取结果不属于当前月份，已丢弃；请重试」；读取失败时不保留旧数值。
- 证据：
  - widget「数据变化后刷新呈现当前值，不保留过期数值」（1 → 3 天、工作量 1 → 3）；
    「下拉手势与刷新入口：手势未触发时不留加载态，刷新入口仍可用」（多步小位移真实拖动
    `kPullToRefreshThreshold + 60` 越过 72px 阈值并释放；因阻断项 D1，本用例当前断言页面侧
    不变量并在容器修复后收紧为 `readProfileCalls == 2`，见 §2/§3）。
  - 单元「跨月自动切换窗口，并重新读取新月份的统计」；「返回其它月份的统计被视为过期结果并丢弃」；
    「刷新作废旧轮次：迟到的旧响应不回写」；「同一区域在途请求合并为一次」；
    「离开可见范围作废在途读取、收回加载态，回来重新读取」；「dispose 后迟到的响应不写状态、不抛异常」。
  - widget「页面不可见时不发请求，重新可见后读取」（`FieldPageVisibilityScope` 集成：0 → 1 次读取）。

### 跨规格交互/视觉（design-language、visual-style、navigation）

| 项 | 实现 | 证据 |
|---|---|---|
| 页眉不放刷新入口、刷新走下 | 概览 `header: null`；刷新由 `FieldPageFrame`/`PullToRefresh` 接入；改密页无服务端可重读数据故不接手势 | widget「概览不设页眉（无栏目名、无刷新入口），刷新由公共容器提供」（无 `PageHeader`/`AppBar`/「我的」，一个 `PullToRefresh`，`PageHeader.exposesRefreshAction == false`）；「改密页不接刷新手势，返回回到概览」 |
| 刷新保留未保存编辑 | 草稿存于控制器，读取结果不覆盖（`_hasDraft` 为真时不重置）；页面实例不因切分区而重建 | widget「刷新保留未保存草稿，返回后再进入仍是草稿」；单元「beginEdit 以服务端资料为基线，刷新不覆盖未保存草稿」「资料未读到时用户已输入：迟到的资料不覆盖草稿」 |
| 日期格式统一 | 热图语义标签与提示使用 `AppDate.day`（`YYYY.MM.DD 周X`）；月份用 `AppDate.month` 同形 `YYYY.MM` | widget 语义标签断言；单元 `ProfileMonth.label` |
| 不靠颜色单独表意 | 热图 ✓ 形状 + 语义标签 + 图例；只读字段用文字「只读」；失败用文字 + 重试按钮 | widget 断言（✓ 数量、语义标签、`只读`、失败文案与「重新读取」） |
| 任务着色统一低饱和半透明 | 本页不展示任务状态色（无任务列表），未自建任务色；统计底色只用 `AppColors.butter/surface/hairline` | 代码检查（无颜色常量、无第二套任务色） |
| 两主题 / 字号 / 小屏 | 颜色与字级全部来自 `AppTheme.colors/text`（无字面色值）；图标为 `PaperIcon` | widget「深色主题 + 1.3 字号仍完整呈现真实数据，无溢出异常」；「360x720 小屏：内容不溢出，滚动后退出入口仍可达」 |
| 不新增底部顶层入口 | 子页是页内分区（`/profile/edit`、`/profile/password` 由导航 owner 解析为 `section` 参数），底部入口仍为五个 | widget「返回键回到概览而不是弹出页面」「section 参数可直达子页」 |
| 校验口径不得越权（Q-97） | 只保留已确认的结构检查：姓名必填、年龄整数、MBTI 16 型、密码必填且两次一致；长度/范围/电话格式/口令强度不在前端阻断 | 单元 4 例 + widget「Q-97：未确认的长度/范围/格式不在前端阻断（保存请求照发）」「MBTI 非 16 型：给出文字且不发请求」 |
| 无职称等废除字段 | 模型字段闭集 + 表单标签断言 | 单元「字段闭集不含职称（本轮废除字段）」；widget 标签断言 |
| 公共组件唯一实现 | 卡片/按钮/图标/异步区域/表单/文本/刷新/页眉/确认对话框全部取自 `core/ui/paper_ui.dart` | 代码检查（本页无自绘按钮、无 `RefreshIndicator`、无 Material 图标、无颜色常量） |

## 2. 执行状态（本 DSH 会话，已实跑）

授权恢复（danger-full-access）后本会话自行执行，以下为**真实结果**（按时间顺序）：

### 2.1 最近一次（文案清理批次）

```powershell
cd E:\AI\pandora-actions\pandora_actions
E:\flutter\bin\dart.bat format --output=none --set-exit-if-changed lib/field/features/profile lib/field/pages/field_profile_page.dart test/field/profile
# → exit=0（14 files, 0 changed）
cd E:\AI\pandora-actions
python .cache/frontend-implementation/self_check.py frontend--field-profile
# → analyze exit=0；test exit=1（+78 -27，105 例）；整体退出码 1
```

| 检查 | 退出码 | 结果 | 日志 |
|---|---|---|---|
| analyze | **0** | `No issues found!`（3 items） | `.../self-check/frontend--field-profile/analyze.log` |
| test | **1** | `+78 -27: Some tests failed.`（105 例中 78 通过） | `.../self-check/frontend--field-profile/test.log` |

**这 27 条失败全部由公共容器的批次外回归造成（阻断项 D3，见 §3）**，不是本页逻辑错误：

* 12 条 `Bad state: No element`（`enterText` 找不到输入框：点击入口没切到编辑分区）；
* 8 条 `TestFailure` 找不到 `PaperTextField`/`profile-logout-button` 等（点击与滚动都没生效）；
* 其余为同一根因的连带断言（子页页眉、保存提示、小屏滚动露出退出入口）。
* 直接调用页面回调（`ProfileOverviewSection.onOpenEdit()`）**分区切换正常**（探针：`edit=1`），
  公共容器修复后本范围应恢复全绿。

### 2.2 上一次（格式化后的完整绿）

```powershell
cd E:\AI\pandora-actions
python .cache/frontend-implementation/self_check.py frontend--field-profile
# → analyze exit=0；test exit=0（+99: All tests passed!）；整体退出码 0
cd E:\AI\pandora-actions\pandora_actions
E:\flutter\bin\dart.bat format --output=none --set-exit-if-changed lib/field/features/profile lib/field/pages/field_profile_page.dart test/field/profile
# → exit=0（14 files, 0 changed）
```

| 检查 | 命令（helper 内部） | 退出码 | 结果 | 日志 |
|---|---|---|---|---|
| analyze | `flutter analyze --no-pub lib/field/features/profile lib/field/pages/field_profile_page.dart test/field/profile` | **0** | `No issues found! (ran in 2.9s)`（3 items） | `.cache/frontend-implementation/self-check/frontend--field-profile/analyze.log` |
| test | `flutter test --no-pub --concurrency=1 --timeout=30s test/field/profile` | **0** | `+99: All tests passed!`（99/99） | `.cache/frontend-implementation/self-check/frontend--field-profile/test.log` |
| 记录 | — | — | 14 个文件哈希在运行前后完全一致（`changed_during_run=0`）；`started_at 2026-10-16T18:36:46Z` → `finished_at 18:37:22Z` | `.../self-check/frontend--field-profile/result.json` |
| 格式 | `dart format --set-exit-if-changed`（本范围 14 文件） | **0** | 格式化后复核 `0 changed` | — |

定位过程中另跑的定向命令（同一会话，用于定位父看到的失败与 D1/D3；探针文件均已删除）：

```powershell
cd E:\AI\pandora-actions\pandora_actions
# 1) 复现父观察到的下拉手势失败（当时 1 条失败）
flutter test --no-pub --concurrency=1 --timeout=60s test/field/profile/field_profile_page_test.dart --plain-name "下拉手势触发重新读取"   # exit 1：Expected <2> Actual <1>
# 2) 探针：公共容器在「有/无内层 Scrollable」时能否收到下拉手势 → D1 证据
flutter test ... test/field/profile/zz_scratch_pull_probe_test.dart   # A/B/C calls=0、D calls=1（且指示器 RenderFlex 溢出 → D2）
# 3) 探针：D1 修复后公共容器下「点击」是否还生效 → D3 证据
flutter test ... test/field/profile/zz_scratch_entry_probe_test.dart  # [A] Column 子内容 taps=0、[B] ListView 子内容 taps=0、[C] 无容器 taps=1
```

父快照 `runtime-failures/frontend--field-profile.log` 中的两条失败均已处理：

1. `下拉手势触发重新读取（阈值来自公共容器）`：**根因在公共容器**（阻断项 D1，非本页代码），
   已按父要求报父、未自建第二套刷新容器绕过。D1 已由 design-language owner 修复：
   本页用例已**按原目标收紧**为「越阈值下拉 → `readProfileCalls/readStatsCalls == 2`，
   再次走可访问刷新入口 → 3」，该用例在最近一次运行中通过。
2. `返回键回到概览而不是弹出页面`：**本页测试接线错误** —— 返回概览后概览的入口行文案同样叫
   「修改个人信息」，`find.text('修改个人信息') findsNothing` 不可能成立。改为用
   `PaperTextField`/`PageHeader` 判定（编辑表单与子页页眉消失、概览入口仍在）。

控件测试窗口：默认 900×1600（表单与底部按钮同时在视口内）；小屏/字号用例 360×720 +
`TextScaler 1.3`；刷新手势用例 800×600 + 多步小位移拖动（`kPullToRefreshThreshold + 60`）；
其余刷新用例走公共容器的 `onRefresh`（等价可访问入口），避免把手势阈值当断言。

`dart format --set-exit-if-changed` 已在本范围实跑通过（14 文件 0 changed）。

## 3. 决策与待父确认（Pending decisions）

1. **Q-97 表单口径（已按「本轮处理」执行）**：只保留明确必填、整数类型、16 型 MBTI、
   确认密码一致等必要结构检查。已移除的未确认限制：姓名 50 字上限、年龄 1–150、
   电话字符集与 3–32、新密码至少 8 位、新密码不得与当前密码相同；姓名/电话长度、
   年龄边界与口令策略的最终口径待答复，届时应更新主规格与接口契约，而不是由页面各自推断。
   MBTI 按已确认取值集合收紧为真实 16 型（拒绝 `IIII`）；字段可空沿用当前已确认字段要求
   （`backend--user` 未要求年龄/电话/MBTI 必填）。
2. **头像**：`backend--user` 无头像列。当前用姓名首个字素做确定性标识（不引入外部素材、
   不伪造图片）。若需求要求真实头像，需要后端新增字段与素材来源。
3. **会话端口接线（已闭环）**：`core/auth` 已发布，navigation owner 已用
   `AuthSessionProfilePort` 在会话控制器上提供 `ProfileSessionPort`，并经
   `FieldPageDependencies.profileSession` 下发；本页按「显式注入 > 运行时解析 > 显式失败」解析，
   真实外壳里退出即走服务端撤销（失败保留会话与本端凭据，撤销确认后才清本端凭据）。
   剩余待办：适配器抛出的 `ProfileSessionRevokeFailure.message` 未被我方呈现（类型在
   navigation 层，页面不反向依赖），建议适配器改抛本端口的 `ProfileFailure(message:)`，
   或把该失败类型下沉到共享层（需父裁决）。
4. **子页入口的 URL 行为（请父/导航 owner 确认）**：页面内的「修改个人信息 / 修改密码」入口采用
   **页内分区切换**（同一页面实例，URL 保持 `/profile`），因此未保存草稿与已读数据不会因重建而丢失；
   深链 `/profile/edit`、`/profile/password` 仍由导航 owner 的 `ProfileSectionResolver` →
   `FieldProfilePage(section: ...)` 正常工作（`didUpdateWidget` 同步分区）。若要求点击入口也改变 URL，
   需接受「页面实例随路由重建」带来的草稿丢失，请明确取舍后再改。
5. **读取失败时清空旧值**：资料/统计读取失败即清空该区域的旧数据显示失败（统计按「不得呈现过期数值」
   严格执行）。若产品希望保留旧值并标注「可能是旧数据」，需明确后再改呈现。
6. **活跃度与工作量共用一次读取**：二者同属「当月读数」端口方法，失败时同一区域一起呈现失败与重试；
   若后端拆成两个接口，可拆成两个区域而无需改视图模型。
7. **公共 API 缺口（待 design-language owner 处理，已按现状实现）**：
   - `PaperFormState`（含 `submit()` 与表单级错误摘要）**未随 `paper_ui.dart` 的 show 列表导出**，
     页面在只 import barrel 的前提下无法驱动「校验并提交」。本页因此用控制器单点校验 +
     `PaperTextField.errorText` 给出字段文字 + 失败聚焦首个出错字段（行为等价，未复制其校验实现）。
   - `PaperTextField` 未暴露 `enableSuggestions` / `autocorrect`，改密字段只能依赖 `obscureText`
     遮蔽（界面不回显 ✓；键盘联想建议无法在页面层关闭，需公共字段透传）。
8. **阻断项 D1（公共依赖：`PullToRefresh` 收不到嵌套可滚动内容的下拉手势）— 已由 owner 修复**：
   - 现象（当时）：页面（`FieldPageFrame` → `PullToRefresh` → `ListView`）在起点向下拖动越过 72px
     阈值并释放，不触发刷新；父快照的 `下拉手势触发重新读取` 即此现象。
   - 隔离证据（探针已删除）：`PullToRefresh(child: ListView(...))` → `calls=0`；
     `FieldPageFrame(onRefresh:, child: ListView(...))` → `calls=0`；
     `PullToRefresh(controller:, isVisible: true, child: ListView(...))` → `calls=0`（`attached=true`）；
     `PullToRefresh(child: SizedBox(height: 2000, ...))`（无内层 Scrollable）→ `calls=1`。
   - 当时根因：`_OriginPullGestureRecognizer` 的让位判定只认命中路径里的 `ScrollableState`
     （实际是 `RenderObject`），外层先 `_accept` 后在手势竞技场输给更深的内层 `Scrollable`。
   - **现状**：design-language owner 已重写为 `_PullSurfaceRecognizer`（`pull_to_refresh.dart:424`），
     起点下拉可触发刷新 —— 本页用例已按原目标收紧并通过：
     「下拉手势触发重新读取，且与刷新入口复用同一协调」断言 `readProfileCalls == 2`（手势）
     与 `== 3`（随后可访问入口），`readStatsCalls` 同步。
9. **阻断项 D2（公共依赖：默认刷新指示器在手机宽度溢出）— 已报父**：拉出指示器时
   `DefaultRefreshIndicator` 的 `Row`（`pull_to_refresh.dart`）在 420px 宽下
   `RenderFlex overflowed by 47 pixels`（约束 `0..48.8`），即窄屏刷新会抛渲染错误；
   本页测试默认宽度 800/900 未触发，但真机 360–430px 会命中。修复属 frontend--design-language。
10. **阻断项 D3（公共依赖回归，P0：修复 D1 后页面内所有点击与滚动失效）— 已报父**：
    - 现象：`FieldPageFrame` / `PullToRefresh` 之下的页面里，卡片与按钮点击全部无效
      （退出按钮点不开确认框、「修改个人信息」「修改密码」入口点不进子页），内层列表也无法滚动；
      本页最近一次运行 `+78 -27`，27 条失败全部由此造成（`Bad state: No element` 12 条 +
      找不到 `PaperTextField`/`profile-logout-button` 等 8 条 + 连带断言），**本页逻辑本身正常**：
      直接调用回调 `ProfileOverviewSection.onOpenEdit()` 能正确切到编辑分区（探针 `edit=1`）。
    - 隔离证据（探针已删除，纯公共组件、与本页无关）：
      `PullToRefresh(onRefresh:, child: Column([PaperButton, ...]))` + 点击 → **taps=0**；
      `PullToRefresh(onRefresh:, child: ListView([PaperButton, ...]))` + 点击 → **taps=0**；
      同样的 `PaperButton` 不套容器 → **taps=1**（对照通过）。
    - 代码定位：`_PullSurfaceRecognizer.addAllowedPointer`（`pull_to_refresh.dart:432-441`）在
      `shouldClaim` 为真时 **`resolve(GestureDisposition.accepted)`（指针按下即接受）**，
      于是点击/滚动识别器全部输掉竞技场；而 `shouldClaim = !_innerHasScrollable(position)`，
      `_innerHasScrollable` 走 `hasLiveScrollableInPath`（同一条「只认 `ScrollableState`」的判定，
      `pull_to_refresh.dart:386`）在**有 `ListView` 的页面上也返回 false**，因此每一页都会按下即抢占。
    - 本页侧无可绕过手段（不得自建第二套刷新容器、不得改 `lib/core/ui/**`）；修复属
      frontend--design-language。修复后本范围应立即恢复全绿（无需改本页代码）。

## 4. 未完成 / 外部依赖（不得视为已完成）

1. **业务数据端口未适配**：按 Q-96（本轮不绑定 API），生产只有 `UnavailableProfileRepository`
   （显式 `BackendUnavailable`）：读取本人资料、保存、改密的端到端联调未完成；
   不接 HTTP、Mock、运行时假数据，测试替身只在 `test/` 内。
2. **会话侧服务端行为的最终判定**：`R6 服务端凭据失效`（用原凭据请求被拒）与「业务数据保留」
   由 `backend--user` 与其测试判定；本页已接上运行时会话适配器（服务端撤销 → 清本端凭据），
   但真实后端联调同样待 Q-96 之后。
3. **设备/浏览器验收**：真机手势、两主题、系统文字缩放、小屏实机表现与浏览器深浅色缓存验收
   未执行（本机仅代码 + 控件测试证据）。其中**真机刷新与页面交互当前被阻断项 D2/D3 挡住**
   （见 §3 决策 9/10，属 frontend--design-language）：默认指示器在手机宽度溢出，
   且修复 D1 后引入的按下即抢占手势使页面点击与滚动失效 —— 修复前不在真机上宣称可用。
4. **服务端侧 Scenario**：`R3 成功后旧密码失效` 的最终判定依赖 `backend--user` 实现与其测试，
   本页不宣称已通过。
5. **Q-97 待答复口径**：姓名/电话长度、年龄边界、口令策略、各字段可空性一旦确认，
   需回写主规格与接口契约，并同步本页校验（当前不为未确认口径设置前端阻断）。

## 5. 静态检查（本批修正）

依据 `.cache/frontend-implementation/diagnostics/frontend--field-profile.log`（full-analyze-03）
修完本范围内全部 error/warning/info，并在本会话实跑复核：
`flutter analyze --no-pub lib/field/features/profile lib/field/pages/field_profile_page.dart test/field/profile`
→ **exit 0，`No issues found!`**（日志 `.../self-check/frontend--field-profile/analyze.log`）：

| 诊断 | 位置 | 处理 |
|---|---|---|
| warning `unused_element_parameter`（`key` 参数从未传入） | `profile_activity_heatmap.dart` | 日格 widget 构造时传入稳定 `cellKey(day)`，参数被真实使用（语义/测试锚点仍在 `dayKey(day)`） |
| error `not_initialized_non_nullable_instance_field`（`_month`） | `profile_controller.dart` | 改为在初始化列表用 `(clock ?? _defaultClock).currentMonth()` 赋值 |
| info `prefer_initializing_formals`（`_clock = clock`） | `profile_controller.dart` | 参数改为可空 + `?? _defaultClock`（与 `_repository`/`_injectedSession` 一致，也顺带支持运行时解析） |
| info `prefer_initializing_formals`（`_stats = stats`） | `test/field/profile/profile_test_doubles.dart` | 字段更名 `_monthlyStats`，不再与参数同名 |

另按父要求把 `ProfileSessionPort` 接到运行时会话（见 §1 R6 证据、§3 决策 3），
并把 Q-97 未确认口径从校验中移除、MBTI 收紧为 16 型（见 §1 R2/R3 证据、§3 决策 1）。

过程记录：定位 D1 时曾遇到 `lib/core/ui/paper_hint.dart` 被 design-language owner **正在编辑**
导致的瞬时编译失败（`kMaxBothSidesFadeFraction` 重复声明等），数秒后其修复即消失；
该瞬时状态不属于本范围，未做任何改动。
