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
- 当前审计实现（`AdminAuditRecorder`、`business_audit_log`、`AuditLogApiTest`/`AuditRedactionTest`）仍只记录成功的最小字段，并明确断言失败不落库、页面不展开详情；这是旧合同，必须按 D9-D10 改写，不能宣称已完成。用户明确要求采用统一操作记录抽象扩充记录内容与失败，但保留本项目的成功同事务、失败独立事务和白名单详情边界。外部调研只用于内部对照，不进入本项目的规格、测试定位或提交内容。

## Goals / Non-Goals

**Goals:**

- 日志：今天可新建/更新；D-1、D-2 只可补写缺失；补写成功后永久只读；创建时可选初始标签；并发、跨日、标签、引用和评论边界可验证。
- 员工视图：目标人员页按图稿组织为身份头 + 单张横向电话/邮箱/锚点月完成率卡 + 358×396 日历卡 + 下方本月日志列表；日/周/月可切换，月任务月历+日志 marker、周任务泳道+日志日轴、日紧凑任务行；卡内滚动，不铺满整页/长周小时画布；复用任务数据/权限/导航，完成率与 AI 分析同口径、由服务端目标月计数提供。
- 系统日志：以 Web 管理端为唯一展示端，记录成功与已识别的失败业务写操作，保存安全的结构化操作详情、结果与失败原因；成功同事务、失败回滚后独立事务；仅管理员按 `audt` 读取；敏感内容不入表；提供最近 52 周按业务日聚合的操作结果热力图与总量，服务端统计、总量与分日同源。
- 让 home、home-expanded、journal、people-lookup 等受影响规格与本轮编辑窗口保持一致，不丢失既有交互。

**Non-Goals:**

- 不实现代码、不生成 tasks、不运行实现测试/CI/Jenkins；本阶段只修订规划。
- 不重做人员目录、日志首页月历、十二色标签弹窗、本人任务月/周/日布局；目标员工页复用本人月/周/日任务布局，不新建员工专用任务布局或第二套周日视图，不读取/显示身份证号、生日、MBTI。
- 不记录自动 AI 模型执行/重试、读取、登录/登出、未认证请求；不记录运维 stdout；不做外部监控/SIEM/数据仓库。
- 不保存 before/after、字段差异、原始请求/响应、堆栈、密码/token/证件/电话、邮箱或完整日志/评论正文；不做全量报表平台、固定三项操作柱状图、目标名称 N+1 富化或新权限框架。
- 不新增 APP 审计页面/入口；热力图只做 Web 管理端，不靠前端遍历明细或临时数字画墙。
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

### D7. 目标员工视图的图稿布局与日/周/月切换

路由 `/people/:personId/calendar` 是根 Navigator 上的覆盖层，不是第六个底部入口。按已批准 SVG（390×844 页面、358×396 日历）组织：

- 页眉 0–64：返回 + 头像 + 姓名 + 可选 `LookupPerson.position`（员工/团队长等已授权摘要）；不再重复姓名卡。
- 单张横向资料卡 72–184：390×844/1.0 基线内容宽 358、高 112；360×800/1.3 内容宽约 328、最小高 112，可自然增高不裁字；日历卡高度仍 396 有界。左侧电话/邮箱，右侧 `YYYY年M月 · 完成率`、`completed/executable` 计数与共享规则进度线（图稿 21/24、88%、80×4）。卡内无姓名项、无四格拼卡；缺值 `—`；长邮箱可折行/省略并提供可读全文语义；不请求完整 person，不显示账号/身份证号/生日/MBTI。
- 工作日历卡 196–592：390 下 358×396、360 下可用宽（约 328）×396；标题、月/周/日切换、前后翻页都在卡内；切换不改变上方资料卡/下方日志列表屏幕位置。
- 下方 selectedDay 所属月日志列表 604–828：只消费已授权 `JournalSummary` 缓存，标题固定 `YYYY年M月 · 日志`，显示日期/星期/摘要与 `N 天`（N=已保存日志业务日期去重数，不是自然日数）；周跨月从已装两个月缓存中选 selectedDay 所属月（与周完成率周一统计月可以不同）；点击进既有全文；空列表真实空态；不新增 API、不编辑/补写；三源初始一致性不变。
- 页面整体滚动；资料卡/日志列表始终可达。日历卡内部滚动，不按整页比例拉伸。

人员详情 compact metrics（不是照搬本人全屏尺寸；正常本人任务页 metrics/外观不变）：

- 月：3 lane、任务字约 11px、周行约 88px；日期/星期字号约 9–11；默认内滚至 selectedDay 附近，390×844/1.0 至少 3 个完整周日期+任务可见；6 周月（2026-08 证明）只改滚动位置，不缩字/不减 lane。
- 周：7 日日期轴 + 全天跨天条 + 真实时轴（图稿约 09:00–13:00 紧凑窗）、3 lane；重叠沿既有算法用聚合/`+n`，不引入新算法、不横向挤压；卡内滚动。
- 日：顶部日志摘要卡约 96 高（“当日日志/已记录/查看全文”或真实未记录）；下方紧凑任务行，常规 fixture 至少 3 项可见；更大字号卡内滚动；状态只显示进行中/已关闭。
- 字号随 textScale；禁止 FittedBox 全页缩放、强制 textScale=1、缩小字体或改 3 lane 来塞下。月/周/日复用任务数据/权限/导航，可使用 compact 变体，不硬套原全屏卡尺寸。

- 单一 `selectedDay` 锚点：首次默认 businessToday；月显示 selectedDay 所在月、周包含 selectedDay、日显示 selectedDay；切换模式不改 selectedDay。翻月保持同日并夹到月底；翻周 ±7 天、翻日 ±1 天。周完成率仍按周一所属月并显示月份标签。
- 月视图：复用 `CalendarMonthView`/`CalendarTaskLayout`/月数据与目标 `associatedUserId`；保留任务条颜色、跨天切分、三行上限、排序和 `+n`；日期数字用共享日志 marker，任务条进既有详情，`+n` 进该日简单任务列表；日期格点击只更新 selectedDay，不自动切视图。
- 周视图：复用本人周任务数据/权限/导航，但不渲染整页长周小时画布；卡内显示 7 日轴+全天+紧凑时轴+3 lane。周日期轴使用共享日志 marker 的浅绿填充与今天边框；点击有日志的日号先更新 selectedDay 并优先打开对应全文，空日号或日期轴其余区域更新 selectedDay 并进入该日视图。
- 日视图：卡内顶部显示 selectedDay（首次默认 businessToday）的已保存日志摘要与全文入口；没有已保存日志显示真实“未记录”，不把草稿/失败当已记录。下方紧凑任务行复用原日任务数据/权限/导航、点击与分页，至少 3 项常规 fixture 可读；不新建员工专用任务语义。
- 目标页不提供新建、编辑、删除、日志补写或标签编辑入口；任务详情离开目标页后按原任务权限判定。

日志 marker：

- `JournalDayMarker` 是日志首页与目标日/周/月视图共用的唯一视觉：有日志日号浅绿填充、业务今天描边，二者可同时显示。
- SHALL 去掉 marker 的选中内环、`innerInset` 缩放和第二圈；选中状态由日期格/日期轴/读屏语义表达，避免截字/双圈。日志首页已有外框选中不依赖 marker 内环；目标页也不得另加内环。
- 月/周视图的日期装饰、日视图日号都指向同一 marker；正常本人任务页不启用目标装饰，保留原 today butter 和原布局。日志只来自已保存日期；草稿、任务或失败不产生填充。
- 有日志的日号存在真实全文回调时是独立可访问动作，打开既有全文；正文/标签写入口按原全文日期与归属资格决定：本人今天仍可按原规则编辑，历史已有或非本人只读。无真实回调不渲染伪点击/no-op/虚假无障碍文案。

正常本人任务页（`/calendar`）保持原月/周/日、today butter、无目标资料卡/日志 marker；自己的人员详情（`/people/:selfId/calendar`）仍按目标详情显示身份/横向资料卡/358×396 日历/本月日志列表，不因 personId 是本人而隐藏。

旧场景处理：本 capability 是 ADDED；用户已反转原“仅月历、不进入周/日”的决定。旧同名 scenario `不进入周日视图` 与新要求直接矛盾，不能保留为同名真陈述。官方 1.14.1 无 scenario-level rename/delete 操作；本轮在新增 capability 的 ADDED 块内整体修订，显式以 `日周月切换`、`周任务泳道与日志日轴`、`日视图今日日志区`、`日视图任务列表` 替代，并在最终报告记录。其余未冲突 scenario 名称保留，不伪称未变。

### D8. 目标资料、日周月数据与权限

- 现有人员详情接口可能对更多认证用户可见，不能作为目标页授权。新增最小目标概览端口 `GET /api/people/{personId}/calendar-overview?month=YYYY-MM`，以 `TaskPermission.canViewPersonCalendar(actor, target)` 为唯一人员级门禁；目标不存在/停用 404，无权 403。
- 概览只返回 `userId/name/phone/email/month/completed/executable/applicable`；不返回身份证号、生日、MBTI、`ratePercent` 或其他资料。不得把概览成功或人员资料可见当作日志/任务已授权。
- 任务：月/周/日分别复用现有 `CalendarController`/`CalendarWeekTimeLayout`/`CalendarDayView` 的窗口与 `associatedUserId` 查询；服务端同时校验人员级和任务级权限。不得复制第二套任务布局。
- 日志：新增按业务月 keyed 的日志 marker/摘要缓存。月视图装载 selectedDay 所在月；周视图装载包含 selectedDay 的周所覆盖的一个或两个自然月；日视图装载 selectedDay 所在月。只请求缺失月份，不逐日请求；跨月周必须同时装载两个月，切回已缓存月份不重复请求。下方日志列表只读 selectedDay 所属月已授权 `JournalSummary` 缓存并显示月份标签；周跨月从已装两月选 selectedDay 所属月，与周完成率周一统计月可不同；不新增 API、不编辑/补写；空/摘要缺失不编造。
- 概览统计月份：月视图 selectedDay 所在月、周视图包含 selectedDay 的周的周一所属月、日视图 selectedDay 所在月。资料卡显示该月份标签；切换/导航按该月请求计数，旧响应不覆盖。
- 错误/授权：首次进入/切换目标/切换窗口时，日志/任务/概览任一源 401/403 或其他失败 SHALL 整页无权限/失败并丢弃全部目标数据，不渲染部分未授权数据；当前窗口三源全部成功后才渲染日/周/月。同窗口任务分页非授权失败按既有 `CalendarController` 保留已加载已授权任务并显式重试，不清空日志/概览或其他已授权数据；同窗口刷新非授权失败可保留已验数据，但不得冒充空/成功。401/403 始终全页清空。目标不存在/停用按概览 404 处理；不做三源独立错误面板。
- 数据层测试必须断言实际发送 `creatorId`、`associatedUserId`、日/周/月窗口与 `month`；日志跨月周断言两个月份请求；不能只用 fake repository 通过。
- 概览资料字段为 null 时：姓名缺失只让身份头姓名位显示 `—`；电话/邮箱缺失只让资料卡对应项显示 `—`，卡内仍无姓名项。身份职位只取 LookupPerson.position，没有摘要不请求完整 person、不显示账号/身份证号/生日/MBTI。会话退出/失效/换账号时关闭页面并清空目标资料、日志月缓存、任务、完成率、selectedDay 与视图状态。目标页可深链打开，但不以身份摘要或概览资料作为授权。

### D8.1 目标月计数概览与 AI 完成率同源

- 现有 AI 分析页的完成率来自个人任务统计：分页读取 `GET /api/tasks/assigned/candidates` 全部有效关联任务，再由 `AiTaskMonthStats` 按截止时间归属自然月、已关闭为分子、进行中+已关闭为分母，待审核/已驳回排除，分母为零为不适用。当前没有目标人员统计 API。
- 公司 `GET /api/tasks/completion-rate` 是未按人员收窄的全公司聚合，不得用于目标员工页。目标页也不得在前端遍历分页任务自行计算。
- 最小目标端口只返回计数/适用性：`calendar-overview` 返回 `month/completed/executable/applicable`，不返回 `ratePercent`，不做一位小数或任何服务端百分比舍入。计数使用 `TaskStatus.enteredExecution`、`BusinessTime` 月边界，并同时 AND 查看者任务范围与目标人员有效关联、AND 目标人员授权。
- `completed` 为截止日在该月且已关闭的目标关联任务数；`executable` 为截止日在该月且已进入执行阶段（进行中+已关闭）的目标关联任务数；`applicable=executable>0`。目标人员无任务返回 0/0，不伪造。
- 前端显示复用 AI 的整数完成率规则：抽共享纯函数 `completionPercent(completed, executable)`（或目标页构造 `AiTaskMonthStats` 后复用 getter），`AiTaskMonthStats.completionPercent` 与目标页都调用它；AI 页面业务/数据来源不变。1/3 显示 33%，2/3 显示 67%，0 分母显示“暂无可统计任务”；不使用 `CompletionRateResponse.of` 的一位小数。
- 统计月份锚点：月视图 selectedDay 所在月、周视图包含 selectedDay 的周的周一所属月、日视图 selectedDay 所在月；资料卡显示该月份标签。跨月周按周一月份、日视图跨月按 selectedDay 月份，不混用另一月计数；切换视图/导航按锚点月请求并丢弃旧响应。
- 该端口只做目标月计数概览，不扩展四状态计数、最近截止或全量报表；AI 页现有本地实现保持不变，目标页只消费服务端计数并在本地用共享整数规则显示。测试用同一 1/3、2/3、0 夹具比较两端显示值，防止口径/舍入漂移。

### D9. 系统日志数据模型、动作覆盖与详情

系统日志只在 Web 管理端向管理员展示，不是事件来源限制；来源不区分 Web/APP 或操作者职位。APP 不新增审计页面/入口，员工端日志补写与员工日历保持独立。成功与已识别的失败业务写入都进入同一张只追加表 `business_audit_log`：

| 列 | 说明 |
|---|---|
| `id` | 自增主键；API 稳定记录 id，供单行展开与前端分页 key |
| `occurred_at` | 服务端 UTC 毫秒时刻 |
| `actor_user_id` | 认证操作者 id |
| `actor_name` | 操作者姓名快照 |
| `actor_position` | 操作者职位快照 |
| `action_code` | 固定动作码；成功/失败共用 |
| `target_type` | USER/DEPARTMENT/TEAM/GOAL/GOAL_HOME/TASK/JOURNAL/TAG/COMMENT |
| `target_id` | 目标 id；GOAL_HOME、创建失败尚无 id 时可为空；不写 0/负数 |
| `related_type` | 可空：USER/TAG/TASK/JOURNAL |
| `related_id` | 可空：成员用户、标签、评论所属任务/日志等 |
| `success` | 成功/失败布尔 |
| `error_code` | 失败稳定安全码；成功为空 |
| `error_reason` | 失败可读安全原因；成功为空 |
| `details` | 结构化详情 JSON：有序 `{key,value,truncated}` 列表，不是自由请求载荷 |
| `details_truncated` | 详情是否发生截断 |

动作码按现有写接口固定如下；成功与失败共用同一动作码。一次请求只允许一个终态，任务/日志等复合写入只记一个主事件。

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

明确不记录：自动 AI 报告生成/重试、登录、登出、读取、未认证请求、系统信息读取、运维 stdout。失败只覆盖已认证且已识别的业务写失败；未认证或无操作者时不得伪造系统用户。`JOURNAL_CREATE`/`JOURNAL_BACKFILL` 的初始标签属于同一次创建，不额外拆成标签关系事件。

### D9.1 成功同事务、失败回滚后独立事务

- 成功：业务服务在业务事务内调用 `AdminAuditRecorder.success(event)`；审计追加失败使业务回滚并返回统一内部失败，不允许“业务已成功但没有审计”。
- 失败：业务服务/控制器在业务事务确认回滚后调用 `AdminAuditRecorder.failure(event)`；实现使用 `REQUIRES_NEW` 独立事务。失败记录不得写在即将回滚的同一事务里，也不得在尚未回滚的 catch 内直接落库。可用现有 service hook、事务完成回调或控制器边界接入，不做 AOP/通用请求拦截器。
- 失败审计自身失败只写服务端诊断日志，不覆盖原 400/403/409/500，不把已回滚业务记为成功；一次请求只有一个终态，嵌套/复合写入不重复写成功与失败。
- 创建失败时 `target_id` 为空，成功创建必须带真实新 id；GOAL_HOME 可空；任何路径都不写 0/负数。
- 错误码使用稳定安全族：`FORBIDDEN`、`VALIDATION_FAILED`、`CONFLICT`、`INTERNAL_ERROR` 及领域稳定码；`error_reason` 来自安全文案表。禁止直接保存 `exception.getMessage()`、SQL、堆栈、凭据或内部类名。

### D9.2 结构化详情白名单、截断与敏感字段

- 详情由统一 `AuditDetails`/逐动作 builder 构造；`AdminAuditRecorder` 只接受强类型 `AuditEvent`，不接受 controller 的 Map、JSON 字符串或请求体。禁止各服务散落手拼 payload，也不做通用对象序列化。
- `details` 是有序 entry `{key, value, truncated}`；value 只允许短字符串、数字、布尔；不嵌套任意对象。每动作声明可解释白名单；只使用写入路径已加载的值，不为补齐详情额外查询目标名称/PII。
- 上限：最多 12 条 entry，key ≤40 字符，单值 ≤120 字符，序列化 ≤4KB；超限必须置 `truncated`/`detailsTruncated` 并保留明确提示，不静默丢弃。
- 不保存 before/after、字段前后差异、原始请求/响应、堆栈或任意自由文本元数据。永不保存密码、初始密码、密码散列、token、会话凭据、身份证号、电话号码、邮箱、日志/评论完整正文；日志/评论使用 ≤80 字内容摘要。任务标题、标签名、部门/团队/目标名称等短业务字段可按动作白名单有界保存。
- 每个动作至少声明一个详情键；纯关系动作以目标/关联类型+id 作为内容，不能把全部业务字段屏蔽成空壳。

逐动作族 allowlist（示例；实际实现用同一张集中表校验）：

| 动作族 | 允许详情（均受上限） | 禁止/不额外读取 |
|---|---|---|
| `PROFILE_UPDATE` / `USER_*` | `changedFields`（displayName/position/status 等）、`username`、`credentialReset` 布尔 | 密码、邮箱、电话、证件、token、完整用户载荷 |
| `OWN_PASSWORD_CHANGE` / `USER_PASSWORD_RESET` | `credentialReset=true` | 任何密码/散列/凭据 |
| `DEPARTMENT_*` / `TEAM_*` | `name`、`status`、`memberRole`；成员动作的 related user id | 成员 PII、完整成员名单 |
| `GOAL_*` / `GOAL_HOME_UPDATE` | `title`、`status`；首页配置 `sectionKeys`/`itemCount` | 完整配置 JSON、长描述 |
| `TASK_*` | `title`、`status`、`dueDate`、`assigneeCount`/`addedCount`/`removedCount` | 完整关联人名单、任务正文 |
| `JOURNAL_*` | `businessDate`、`contentSummary`（≤80）、`referenceCount`、`initialTagCount` | 完整正文、引用正文 |
| `TAG_*` | `name`、`color`、`status` | 使用范围/长描述 |
| `TAG_TARGET_*` | 目标/关联 id；仅在写入路径已加载时带 `tagName` | 额外标签查询 |
| `COMMENT_*` | `contentSummary`（≤80）、`commentId`、所属资源 id | 完整评论正文 |
| `PERSONAL_TOP_TASKS_UPDATE` | `taskCount`、`changedOrder` | 完整任务标题/名单 |

中心化 `SensitiveAuditGuard` 按 key/value 黑名单、长度和体积做最终校验；成功路径校验失败使业务回滚，失败路径校验失败只保留安全的最小记录或诊断，不得回显敏感值。

### D10. 系统日志读取

`GET /api/audit-logs`：

- 权限：`PermissionService.require(actor, view, audt, noFacts)`，仅管理员 `mng:view:audt`；其他职位 403，不返回 total。
- 过滤：可选 `start`/`end`（须成对，缺省最近七个业务日，最大 31 个业务日）、`actorKeyword`（操作者姓名快照字面不区分大小写子串）、`action`、`targetType`、`success`（可选布尔；缺省全部，不增加重复的 `onlyFailed`）。
- 分页：`page` 0 起，`size` 20，1–100；`items/page/size/total/last`，按 `occurred_at DESC, id DESC`。
- 响应：稳定 `id`、发生时刻、操作者快照、动作、目标/关联类型+id、`success`、失败时 `errorCode`/`errorReason`、结构化 `details` 与 `detailsTruncated`；目标/关联不额外查询名称或 PII。时间 UTC `Z` 毫秒。
- 非法日期、未知 action/targetType、非法 `success` 值返回 `VALIDATION_FAILED`；未认证 401；非管理员 403。

### D10.1 最近 52 周操作结果统计

`GET /api/audit-logs/stats`，仅管理员 `mng:view:audt`；其他职位 403 且不返回任何统计。

- 窗口固定为当前业务日 `asOf` 所在周的周一往前 51 周的周一，至本周末周日，共 364 个业务日，含本周。例如 `asOf=2026-10-28` 时窗口为 `2025-11-03..2026-11-01`。
- 统计 SHALL NOT 接受列表的 `start/end/actorKeyword/action/targetType/success/page/size`；列表筛选、页码和页大小不改变热力图。热力图总量是最近 52 周总量，列表总数是当前筛选/日期范围总量，响应与页面分别标注，不混时段。
- 响应：`windowStart`、`windowEnd`、`asOf`、`total`、`succeeded`、`failed`、`days`。`days` 按日期升序 364 条，每条 `date/success/failed/total/future`；空日归零；`future = date > asOf`；窗口外不计。`total/succeeded/failed` 由 `days` 求和，同源，不另做总数查询。
- 服务端一次 SQL 按业务日聚合：以 `BusinessTime` 固定偏移把 UTC `occurred_at` 转业务日，`SUM(CASE WHEN success THEN 1 ELSE 0 END)`/失败计数 `GROUP BY` 业务日；UTC 半开区间由 `BusinessTime.startOfDay(windowStart)` 与 `startOfDay(windowEnd.plusDays(1))` 计算。不得前端遍历全部明细，不得逐行在应用层重算日期。
- 无记录返回 200 全零窗口，不返回错误；查询失败返回稳定内部失败，不伪装全零；不读 stdout；不新增后端依赖、统计平台或消息队列。

### D10.2 最近 52 周操作结果热力图

Web 管理端在筛选/列表上方显示热力图与最近 52 周汇总；APP 不新增页面/入口。

- 网格固定 52 列×7 行，周一开始，含本周；未来日期不渲染。月份标签在每个跨月首列，星期标签只标一/三/五；格子 11×11px、圆角 2px、间距 3px，星期列 16px、月份行 14px。
- 颜色精确取自参考交互的四级语义：成功绿 `#b7eb8f/#73d13d/#389e0d/#237804`；失败红 `#ffccc7/#ff7875/#f5222d/#a8071a`；空日 `#f0f0f0`；同日成功+失败用 `linear-gradient(135deg, red 0..49%, green 51..100%)` 斜线。等级按 `count / max(1, maxDayCount)` 的 `<=0.25/<=0.5/<=0.75/>0.75` 分四级，成功/失败各自取最大值。
- 图例文字为“无操作/成功/失败/好坏参半”；tooltip 与读屏说明业务日期、成功数、失败数、总数和状态。不得把绿/红解释为服务器存活、健康或运行状态；颜色不是唯一语义，文字/读屏必须存在。
- 宽屏墙在左、52 周汇总在右；窄 Web 横向滚动，不压缩/换行格子。汇总只显示最近 52 周总操作数/成功/失败，并与列表当前筛选总数分开标注；不显示固定三项操作柱状图。
- 统计加载显示中性骨架/占位，不显示绿色墙；窗口全零显示全灰墙与 0 汇总；统计失败显示可重试错误且不显示墙；统计 403 与列表 403 一致进入无权限态并清空旧墙/旧总数；列表与统计请求状态相互独立但 403 统一拒绝。
- 日格不点击、不导航、不改列表筛选/页码（参考页实际只有 tooltip，没有日格联动）；不新增报表路由或 APP 入口。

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
- **目标日周月切换**：目标页新增日/周/月切换后，月任务条/跨天/`+n`、周泳道/日志日轴、日日志区/日任务列表都必须复用本人布局与导航；不能复制第二套任务布局，也不能因加视图丢掉月历交互。本人视图的月/周/日必须保持原样。
- **日志跨月与查询窗口**：周跨月必须装载覆盖的两个月日志 marker 并缓存；日/月按所属月装载，不逐日请求。日/周/月任务窗口必须各自正确，旧窗口响应不得覆盖当前视图。
- **三源完整性/all-or-nothing**：首次/切换目标/切换窗口的初始装载任一源 401/403 或其他失败都整页拒绝/失败并清空全部，不渲染部分未授权数据；不改成三源独立错误面板。同窗口任务分页非授权失败按既有 `CalendarController` 保留已授权部分并显式重试，不清空其他已授权数据；同窗口刷新失败可保留已验数据但不冒充空/成功；401/403 始终全页清空。
- **marker 共享与内环**：目标页与日志首页共用 `JournalDayMarker`；必须移除标记内选中内环/inset，避免截字/双圈，同时保留浅绿填充、今天描边、选中语义和日志全文动作。不能为目标页另造一套 marker。
- **目标资料与授权**：姓名/电话/邮箱与 LookupPerson.position 摘要允许显示，但资料接口可见性不能替代目标授权；目标概览必须走 `canViewPersonCalendar`，日志/任务/概览任一 403 整页拒绝；概览资料字段为 null 时姓名只影响身份头姓名位、电话/邮箱只影响资料卡对应项，概览请求失败则整页失败。不得请求完整人员详情，不显示账号/身份证号/生日/MBTI。
- **完成率同源**：目标完成率必须与 AI 分析本人任务统计同一月/截止日/状态口径，由服务端目标月统计返回；禁止前端分页任务自算或使用公司全局 `completion-rate`。分母为零必须显示“暂无可统计任务”，不能显示 0%。
- **目标人员任务授权**：人员级判断必须独立于单任务 `canView`。本人目标允许，其他同级/更高拒绝；测试要覆盖本人、同级他人、更高他人、目标不存在和单侧 403。
- **系统审计噪声**：成功与失败都记录会显著增加行数、详情体积和调用点；用逐动作白名单、12 条/120 字符/4KB 上限和截断标记控制，而不是只存动作+ID，也不扩成监控平台。
- **审计失败隔离**：成功审计失败必须回滚业务；失败审计必须在原事务回滚后独立写入，若自身失败只能诊断，不能覆盖原 400/403/409/500。顺序错误或嵌套重复会产生双终态/假成功，需专门测试。
- **详情泄漏**：详情是新的攻击面；必须由统一 builder/guard 生成，禁止 controller Map、原始请求体、异常原文和全量正文。过长/敏感字段要截断或拒绝，不能以“安全”为由把详情做成空壳。
- **审计边界**：记录已认证且已识别的失败业务写，不记录读取/登录登出/未认证/AI。若未来需要安全事件或统计报表，另立能力。
- **主规格时序**：对方两个 active change 尚未 archive，未来 archive 可能覆盖本变更触及的主规格；必须由 owner 先收口、确认 header 后再 sync，不能把当前 strict 通过当作可 archive。
- **验证边界**：本阶段没有实现、迁移、生成客户端或测试运行；测试定位都是计划，未执行、未通过。

## Explicit Boundaries

- 系统日志仅 Web 管理端管理员读取，UI 名称为“系统日志”，底层是成功与已识别失败的业务写操作审计；不区分来源，不按职位筛选事件来源。APP 不新增审计页面/入口，员工端原日历与日志补写不受影响。
- 不保存密码、token、证件、电话、邮箱、原始请求/响应、before/after、字段差异、堆栈或完整日志/评论正文；结构化详情按逐动作白名单保存短业务字段/内容摘要，并受长度/体积上限与截断提示约束。
- 记录已认证且已识别的失败业务写；不记录自动 AI 报告生成/重试、读取、登录/登出、未认证请求；运维 stdout 不是审计来源。
- 目标员工视图按图稿：身份姓名/可选 LookupPerson.position + 单张横向电话/邮箱/锚点月完成率卡 + 358×396 日历 + 下方本月日志列表；日历日/周/月可切换、不铺满整页/长周小时画布，任务卡内滚动。月视图任务条/跨天/+n、周视图 7 日轴/全天/真实时轴/3 lane、日视图摘要+紧凑任务行均复用任务数据/权限/导航，不新建员工专用任务语义。允许姓名/电话/邮箱/职位摘要，不请求完整人员详情、不显示账号/身份证号/生日/MBTI。任务条/日任务/周泳道直接进既有详情，`+n` 用简单任务列表；任务详情动作仍由原权限决定。本月日志列表只用已授权 JournalSummary 缓存，无新 API/编辑。首次/切换目标/切换窗口初始三源任一失败整页清空；同窗口分页非授权失败保留已授权部分并重试，刷新失败不冒充空/成功；401/403 始终全页清空。
- 主规格 Purpose/Scope 的旧文字由未来 sync 收尾，不在本 change 伪造修改。
