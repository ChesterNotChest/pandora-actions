# Design

## Context

本变更同时修正日志编辑窗口、补充目标员工查看入口、增加系统日志展示，并把受旧“近三天可修改”影响的主页/展开页要求纳入同一变更。

当前分支 `feat-big-brother-watching` 从最新 `origin/dev`（`b7373c18de1b1458142f91194ce3106b12816473`）开出，保持该起点，不做 rebase、重建或历史改写。并行分支 `origin/feat-find-my-man`（`52392e275454f68686df38f512ef624e1843ce79`）是 `origin/dev` 的直接子提交，只有前端和 OpenSpec 变更，`pandora_server` 零改动。它提供：视图页眉共享人员查找、本人日志首页月历、固定十二色标签弹窗。

远端事实必须作为未来合入后的基线：

- `PeopleLookupPage` 当前没有人员行点击回调；`PeopleLookupScope.allowedPersonIds` 只是客户端候选过滤，不是服务端授权。
- `JournalCalendarPage` 绑定本人 `_creatorId` 与 `editorBuilder`，是完整本人日志首页，不是目标人员统一月历。
- 远端 `frontend--field-journal` 的 `当天编辑与历史阅读分区` 已改为月历版本，包含返回保留月份/选中日期、键盘/小屏/字号适配、不新增底部入口；不能借本次改编辑窗口删除这些交互。
- 远端 `frontend--field-journal` 和当前 `frontend--field-home`、`frontend--field-home-expanded` 仍有“本人近三天可修改”的正文/THEN；本次必须用精确 delta 收回，而不是只留 Purpose 清理备注。

当前代码关键事实：

- `JournalWriter` 通过 `lockOrCreate` 和 `JournalAccess.withinEditWindow` 允许 D-1/D-2 更新；`TargetAccess` 用同一三日窗口判断日志标签编辑。
- `TaskController` 只有 `associatedOnly`（相对当前操作者），没有目标人员过滤；`TaskPermission.canView(taskId,creatorId)` 是单任务权限，不能冒充人员级范围判断。
- 管理端实际还有部门成员增删（`UserDepartmentController`）；任务、日志、标签/标签关系、评论、个人资料/密码、个人十大任务顺序等写接口都存在。系统日志必须覆盖这些实际写入口，而不是只覆盖最初设想的管理员动作。
- 没有任何业务操作审计表；运维 stdout 不能作为审计来源。

## Goals / Non-Goals

**Goals:**

- 日志：今天可新建/更新；D-1、D-2 只可补写缺失；补写成功后永久只读；创建时可选初始标签；并发、跨日、标签、引用和评论边界可验证。
- 员工视图：在目标人员 scope 下复用现有月/周/日查看与任务布局，月视图叠加日志 marker，日志数字打开既有全文并按原日期/归属资格决定编辑或只读，其他现有查看路径保留。
- 系统日志：以管理端为唯一展示端，记录系统内已提交的实际业务写操作；仅管理员按 `audt` 读取；敏感内容不入表。
- 让 home、home-expanded、journal、people-lookup 等受影响规格与本轮编辑窗口保持一致，不丢失既有交互。

**Non-Goals:**

- 不实现代码、不生成 tasks、不运行实现测试/CI/Jenkins；本阶段只修订规划。
- 不重做人员目录、日志首页月历、十二色标签弹窗、任务月/周/日布局。
- 不记录自动 AI 模型执行/重试、读取、登录、登出、失败或拒绝尝试；不记录运维 stdout；不做外部监控/SIEM/数据仓库。
- 不修改主规格、QUESTIONS、环境变量、证书、数据库实库、Jenkins 或部署；不 merge/cherry-pick 对方分支。
- 不在任务详情增加新的全局职位禁令；任务详情动作继续由原权限决定。

## Decisions

### D1. 日志写入状态机

以业务时区当前日 D 和目标日 T 判定：

| 条件 | 记录存在 | 允许行为 | 失败结果 |
|---|---|---|---|
| T = D | 否 | 新建今天日志 | — |
| T = D | 是 | 更新同一条今天的日志 | — |
| T ∈ {D-1, D-2} | 否 | 经 UI 明确确认后补写创建；可同时设置初始标签；成功后立即只读 | — |
| T ∈ {D-1, D-2} | 是 | 不允许正文、引用、初始标签或普通标签写入 | `STATE_CONFLICT` |
| T < D-2 或 T > D | 任意 | 不允许新建或更新 | `STATE_CONFLICT` |

“确认”是客户端交互，不是服务端授权输入。服务端只按日期和记录存在性判定；旧客户端对历史记录更新会得到 409。今天日志在次日自动转为历史只读，不迁移数据。

### D2. 并发首次补写

在日志写事务内先使用现有 `UserLifecycleLockPort` 锁定创建人用户行，再判断/创建该人该日日志。这样：

- 两个 D-1/D-2 首次补写被同一用户锁串行；第二个看到记录已存在，返回 409，不进入标签或正文覆盖。
- 既有 `uq_journal_creator_date (creator_id, business_date)` 保留为数据库最后防线。
- 今天的首次/再次写入也使用同一锁；可串行更新同一条，不产生第二条。
- 锁序保持“用户行 → 日志/标签关系”，与用户生命周期写入一致。

不再使用 “insert ... on duplicate key update” 判断创建与更新：它无法可靠回答本事务是否真的插入首条；第二个事务可能误把首插当成自己的成功。

### D3. 跨日复核

- 新建补写：在写入前、用户锁后、插入前和提交前复核 T 仍在 `[D-2,D]`。事务执行中业务日推进导致 T 早于新的 D-2，回滚并返回 409；若 T 仍在新窗口内（例如 D-1 变成 D-2），补写成立但立即是历史只读日志。
- 更新：只允许 T 等于当前 D；用户锁后、正文变更后和提交前都必须仍是今天。跨过业务日界则回滚、保留原文、返回 409，不把更新降级成补写。
- 前端也按业务时区复核：今天编辑器跨日应提示载入今天；历史补写页跨日超出窗口应保留草稿并拒绝。服务端是最终判据。

### D4. 前端把编辑窗口和补写窗口拆开，并收口所有受影响页面

当前 `JournalBusinessDay.isEditable`、`JournalAccess.withinEditWindow`、`TargetAccess` 共用三日窗口。实现必须拆成：

- `isToday` / `withinToday`：正文、引用、普通标签和全文修改入口。
- `canBackfill` / `withinBackfillWindow`：仅缺失日志可以创建。

受影响入口统一收口：

- 日志月历、历史列表、日志全文、补写表单；
- 首页右下“今天的日志”摘要与首页全屏展开；
- `frontend--field-home-expanded` 的日志全文。
- 评论继续只按目标查看权限开放，不因正文/标签只读而封禁。

必须保留远端的月份、选中日期、返回后刷新、键盘/小屏/字号适配、不新增底部入口等既有行为；只替换日期状态和编辑资格判定。

### D5. 创建时初始标签的最小契约

在 `PUT /api/journals/daily` 的请求体增加可选 `initialTagIds: long[]`：

- 仅在本次请求确实创建新日志时应用。今天新建、D-1/D-2 确认补写均走同一创建路径。
- 标签必须是既有、有效、已登录用户可选的标签；当前标签目录对所有已登录用户开放，没有私有标签 ACL，服务端只校验存在/启用和日志创建权限，不允许借此创建/改名/改色/删除标签，也不让 initialTagIds 绕过目标日志写权限。
- 重复 id 按首次出现去重，标签关系顺序按去重后的顺序；无效/停用标签返回 `VALIDATION_FAILED(initialTagIds)`。
- 旧客户端省略或传空数组 = 不设置初始标签；更新时不传递或传空数组 SHALL NOT 清空既有标签。
- 目标记录已存在时，请求携带非空 `initialTagIds` 返回 `STATE_CONFLICT`，正文、引用和既有标签均不变。`PUT /api/journals/{id}` 不开放该字段。
- 日志行、正文/引用、初始 `tag_target` 关系在同一事务写入；标签校验或关系写入失败整体回滚，报告只在事务成功后投递。并发后到请求在用户锁后发现记录存在，不得写入自己的标签。
- 历史补写成功后普通标签接口仍被 `isToday` 拒绝；今天新建的初始标签之后可按当天标签规则编辑。

不采用“先创建日志再调用普通标记接口”：第二次请求会让补写成功后本应只读的日志获得二次写入窗口，也破坏原子性。

### D6. 目标任务的人员级授权

在 `GET /api/tasks` 增加可选正整数 `associatedUserId`。人员级判断不能使用 `TaskPermission.canView(taskId,creatorId)`；新增面向人员的方法，例如 `TaskPermission.canViewPersonCalendar(actorId, targetUserId)`，依据当前任务查看准则与职位事实：

- 目标必须存在且在职。
- 本人目标始终允许。
- 其他目标：管理员 `mng` 全部放行；`hie` 仅在目标职位严格低于查看者时放行；其余准则或同级/更高他人拒绝。
- 人员级放行后再查询任务，并继续 AND 查看者原有 `TaskViewScope`、逻辑删除、状态、关键词、日期和目标用户的有效 `task_user` 关联；`count` 与取页同源。
- `associatedUserId` 与 `associatedOnly=true` 互斥，返回 400；无目标参数行为不变。

`associatedUserId` 只收窄目标，不扩大查看者任务范围。目标人员无任务且已授权返回空页；目标不存在/停用返回 404；除本人外的同级/更高返回 403。客户端不得把 `associatedOnly`、本人 id 或 `PeopleLookupScope.allowedPersonIds` 冒充目标过滤。

### D7. 目标员工视图复用完整现有查看路径，不做第二套任务布局

路由 `/people/:personId/calendar` 是根 Navigator 上的覆盖层，不是第六个底部入口。目标页在目标 scope 下复用员工本人视图的月/周/日：

- 任务数据通过目标 repository decorator 注入 `associatedUserId`，继续使用同一 `CalendarController`、`CalendarTaskLayout`、`CalendarMonthView`、`CalendarWeekView`、`CalendarDayView`、月份/周/日翻页与返回逻辑。不得复制第二套任务布局或目标专用排序。
- 月视图的日期格、任务条、`+n` 仍进入所在周；周点日期进入日；周/日任务进入既有任务详情。任务详情动作由原权限判定，不在本变更增加全局禁令。
- 目标页面不提供新建、编辑、删除、日志补写或标签编辑入口；这些不是查看路径。
- 目标 scope 贯穿所有任务请求；任务详情离开目标页后按原任务权限判定。

日志 marker：

- 从远端 `JournalCalendarPage` 的私有日期容器提取最小 `JournalDayMarker`（浅绿填充、今天边框、语义）供日志首页与目标月视图共用。
- `CalendarMonthView` 增加可选 `dayDecorator` 和可选日志日回调。目标页传入 decorator：有日志日期填充、今天边框；本人页不传，保留原 today butter 和原布局。这样目标页覆盖 today butter，而不是在外部叠透明层或复制网格。
- 有日志的日期数字是独立的可访问动作，点击打开该日志的既有全文页面；正文/标签写入口按原全文日期与归属资格决定：本人今天仍可按原规则编辑，历史已有或非本人只读。目标概览自身没有直接编辑动作。日期格其余区域仍进入所在周。没有真实日志回调时，不渲染可点击日期数字、no-op 回调或“查看日志”的虚假无障碍文案。日期格原有 button 语义只在真实 `onOpenWeek` 存在时保留。
- 目标月视图保留选中日期视觉；“回到本月”仅在非当前月出现，当前月不占位。
- 日志只来自已保存日期；草稿、任务或失败不产生填充。
- 本人视图不启用该 decorator/log 动作，保持原样。

目标身份：

- 只显示人员查找回调的姓名/职位摘要；深链没有摘要时用中性“员工视图”。不请求完整人员详情，不显示电话、身份证号、邮箱、生日。

### D8. 目标员工数据与权限是“全有或全无”

- 日志月份：扩展 `JournalMonthRepository` 的 creatorId 参数或增加目标月历适配方法，继续调用现有 `GET /api/journals?creatorId=target...`。服务端 `JournalReader.page` 已按查看者与目标执行 `jrnl` 授权。客户端不得回退读本人数据。
- 任务：通过 `associatedUserId` 调 `GET /api/tasks`，服务端同时校验人员级和任务级权限。
- 页面并行读取日志 marker 与任务；任一侧返回 403/401 时整页无权限并丢弃另一侧已取得的数据；任一侧其他失败显示整页失败与重试，不保留旧月份/旧人员的部分内容。重试使用当前 target/月份。
- 日志 200 + 任务 403、日志 403 + 任务 200 都必须整页无权限；数据层测试必须断言实际发送 `creatorId` 和 `associatedUserId`，不能只用 fake repository 通过。
- 会话退出/失效/换账号时关闭页面并清空缓存。目标页可深链打开，但不以身份摘要作为授权。

### D9. 系统日志数据模型和动作覆盖

管理端是系统日志的**展示端**，不是事件来源限制；来源不区分 Web/APP 或操作者职位。新增只追加表 `business_audit_log`：

| 列 | 说明 |
|---|---|
| `id` | 自增主键 |
| `occurred_at` | 服务端 UTC 毫秒时刻 |
| `actor_user_id` | 认证操作者 id |
| `actor_name` | 操作者姓名快照 |
| `actor_position` | 操作者职位快照 |
| `action_code` | 固定动作码 |
| `target_type` | USER/DEPARTMENT/TEAM/GOAL/GOAL_HOME/TASK/JOURNAL/TAG/COMMENT |
| `target_id` | 目标 id；GOAL_HOME 可为空 |
| `related_type` | 可空：USER/TAG/TASK/JOURNAL |
| `related_id` | 可空：成员用户、标签、评论所属任务/日志等 |

动作码按现有写接口固定如下：

| 动作码 | 目标 | 关联 |
|---|---|---|
| `PROFILE_UPDATE` | USER（操作者本人） | — |
| `OWN_PASSWORD_CHANGE` | USER（操作者本人） | — |
| `USER_CREATE` / `USER_UPDATE` / `USER_DISABLE` / `USER_PASSWORD_RESET` | USER | — |
| `DEPARTMENT_CREATE` / `DEPARTMENT_UPDATE` / `DEPARTMENT_DISABLE` | DEPARTMENT | — |
| `DEPARTMENT_MEMBER_ADD` / `DEPARTMENT_MEMBER_REMOVE` | DEPARTMENT | USER |
| `TEAM_CREATE` / `TEAM_UPDATE` / `TEAM_DISABLE` | TEAM | — |
| `TEAM_MEMBER_ADD` / `TEAM_MEMBER_REMOVE` | TEAM | USER |
| `GOAL_CREATE` / `GOAL_UPDATE` / `GOAL_ARCHIVE` / `GOAL_DISABLE` | GOAL | — |
| `GOAL_HOME_UPDATE` | GOAL_HOME | — |
| `TASK_CREATE` / `TASK_UPDATE` / `TASK_DISABLE` / `TASK_REVIEW` / `TASK_RESUBMIT` / `TASK_TERMINATE` / `TASK_ASSIGNEES_REPLACE` | TASK | — |
| `PERSONAL_TOP_TASKS_UPDATE` | USER（操作者本人） | — |
| `JOURNAL_CREATE` / `JOURNAL_UPDATE` / `JOURNAL_BACKFILL` | JOURNAL | — |
| `TAG_CREATE` / `TAG_UPDATE` / `TAG_DISABLE` | TAG | — |
| `TAG_TARGET_ADD` / `TAG_TARGET_REMOVE` | TASK 或 JOURNAL | TAG |
| `COMMENT_CREATE` / `COMMENT_DELETE` | COMMENT | TASK 或 JOURNAL |

明确不记录：自动 AI 报告生成/重试、登录、登出、读取、失败/拒绝尝试、系统信息读取、运维 stdout。`JOURNAL_CREATE`/`JOURNAL_BACKFILL` 的初始标签属于同一次创建，不额外拆成标签关系事件。任务关联人替换只记目标任务，不保存名单内容。评论只记评论 id 与所属资源，不保存正文。

不采用 AOP/通用请求拦截器或 JSON 元数据列：前者容易捕获请求体，后者让敏感字段有藏身之处。各业务服务在成功变更后显式调用强类型 `AdminAuditRecorder`，参数只有 actor、动作、目标、关联 id；记录器从用户事实读取姓名/职位快照。一次成功请求恰好一条；嵌套调用不重复记录。

系统日志与业务变更在同一数据库事务内提交；审计追加失败使业务回滚。审计表无编辑/删除/恢复/清空接口。

### D10. 系统日志读取

`GET /api/audit-logs`：

- 权限：`PermissionService.require(actor, view, audt, noFacts)`，仅管理员 `mng:view:audt`；其他职位 403，不返回 total。
- 过滤：可选 `start`/`end`（须成对，缺省最近七个业务日，最大 31 个业务日）、`actorKeyword`（操作者姓名快照字面不区分大小写子串）、`action`、`targetType`。
- 分页：`page` 0 起，`size` 20，1–100；`items/page/size/total/last`，按 `occurred_at DESC, id DESC`。
- 响应：D9 允许字段；目标/关联以类型 + id 表达；不查询正文或名称。时间 UTC `Z` 毫秒。
- 非法日期、未知 action/targetType 返回 `VALIDATION_FAILED`；未认证 401；非管理员 403。

### D11. 权限资源 `audt`

`PermissionResource` 增加 `audt`。种子：管理员 `mng:view:audt`；创始、部门老总、团队长、员工 `stp:view:audt`。不配置审计 edit，也无写入口。这样沿用现有三段权限矩阵，不新建权限框架，不让“管理员/创始人同级”自动扩权，也不因登录开放而放行。仅管理员可读是本轮明确设计，不留产品再确认问题。

### D12. Home、home-expanded 和主规格收口

新增两个精确 delta：

- `frontend--field-home`：今天的日志摘要、主页摘要允许详情阅读、首页内容密度三个受影响 Requirement。只改“今天/历史编辑边界”，保留四宫格、跨天刷新、返回与布局要求。
- `frontend--field-home-expanded`：四类板块展开、展开层附属操作两个受影响 Requirement。保留全屏阅读、评论/标签独立、返回路径，只把正文/普通标签收紧为今天。
- `frontend--field-journal`：以远端 52392e 主规格为 future 基线。REMOVED 的“当天编辑与历史阅读分区”由新增要求承接其月历首页、按日编辑/阅读、返回月份/选中日期、键盘/小屏/字号、不新增底部入口；不静默丢弃。
- 主规格 Purpose/Scope 中仍可能残留旧“近三天”文字；放未来 sync/archive 收尾任务，不在本 delta 伪造 Purpose 修改。

### D13. 合流与前置条件

- 保留当前分支从最新 dev 开出的起点；对方先合 dev 后，用正常 `dev -> 本分支 merge` 同步并解决冲突。不规定 rebase，不重建分支，不做历史改写。
- 对方两个 active change（`shared-hierarchical-people-lookup`、`journal-month-calendar-and-fixed-tag-palette`）由目标 owner 完成 sync/archive；之后确认 `frontend--people-lookup` 和远端 `日志首页使用本人月历` 等 MODIFIED 头存在，重跑 strict。
- 独立的后端日志/任务/审计和大部分前端测试可先行；不偷偷合入对方分支，不把对方未实现的组件当已存在。
- 当前 strict 的两条 INFO 表示未来主规格尚不存在，保留其真实含义：本 change 现在不能 sync/archive，只能用未来合流后的基线复审。
- 依赖完成记录（2026-10-25）：`origin/dev` 的 `788f035`（PR #43）已正常 merge 为 `758bf8c`；`frontend--people-lookup` 与 `日志首页使用本人月历` 的 MODIFIED 主规格头已存在。原 `日志的新增与历史查询` MODIFIED 头已迁到现存 `日志按月查看历史`，不恢复旧首页入口。以上合流前快照保留历史原意；本次只按新基线补齐遗漏场景与 #43 合同，不改合流策略。

## Risks / Trade-offs

- **破坏性日志语义**：旧客户端和旧测试假设近三天可改；服务端 409 与所有页面/首页/展开页同步收紧必须一起完成，否则会出现入口冲突。历史数据不迁移但立即只读。
- **用户锁吞吐**：按创建人串行化日志写入会降低同一人并发吞吐，但日粒度单人写入频率低，换来可靠补写唯一性；锁序需死锁测试。
- **初始标签原子性**：日志跨标签表写入，必须由日志模块在创建事务内直接写关系，不能调用普通标记接口。任何标签校验/关系失败都回滚，报告不投递。
- **目标视图复用**：给共享月视图增加 dayDecorator/日志动作会触碰本人视图；必须用本人回归测试证明 butter/布局不变，目标页只替换装饰和交互 scope。嵌套日期/日志动作的语义必须分别可访问，不能靠 no-op 回调。
- **目标人员任务授权**：人员级判断必须独立于单任务 `canView`。本人目标允许，其他同级/更高拒绝；测试要覆盖本人、同级他人、更高他人、目标不存在和单侧 403。
- **系统审计噪声**：覆盖全部业务写操作会显著增加行数和调用点，但只保存固定最小字段；导出/保留/检索增强不在本期。成功写入与审计同事务，审计故障会阻塞业务，这是为完整性付出的可用性代价。
- **审计边界**：不记录失败/拒绝、登录、AI 执行。若未来安全审计需要这些，另立安全事件能力，不把本表扩成监控平台。
- **主规格时序**：对方两个 active change 尚未 archive，未来 archive 可能覆盖本变更触及的主规格；必须由 owner 先收口、确认 header 后再 sync，不能把当前 strict 通过当作可 archive。
- **验证边界**：本阶段没有实现、迁移、生成客户端或测试运行；测试定位都是计划，未执行、未通过。

## Explicit Boundaries

- 系统日志仅管理员读取，UI 名称为“系统日志”，底层是已提交业务操作审计；不区分 Web/APP 来源，不按职位筛选事件来源。
- 不记录密码、token、身份证号、电话、日志/任务/评论/标签正文、请求体、字段差异或自由文本元数据。
- 不记录自动 AI 报告生成/重试、读取、登录、登出或失败尝试；运维 stdout 不是审计来源。
- 目标员工视图保留现有查看交互，不提供目标数据的创建/编辑/删除/补写/标签编辑；任务详情动作仍由原权限决定。
- 主规格 Purpose/Scope 的旧文字由未来 sync 收尾，不在本 change 伪造修改。
