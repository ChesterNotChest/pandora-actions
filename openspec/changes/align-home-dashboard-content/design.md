# Design

## Context

本轮以一个 OpenSpec change 记录首页内容密度、右上/右下数据口径、左下标题更名和管理端公司十大任务配置清退的完整设计。变更前基线为 `git HEAD`：主页四格读取左上/右上管理端配置、左下自动关联前十条、右下近十日日志；管理端任务页另有一个「公司十大任务」手选设置区。该设置没有真实服务端读写端点，适配器只能显式失败。

并行约束：

- 员工首页、管理端任务、后端任务—用户三个实现由不同代理同时推进；本 change 的 spec 以 HEAD 为基线，主规格由对应 owner 直接维护，本 change 不写 main specs。
- 后端已具备任务关联、查看权限、状态、业务日期（`Asia/Shanghai`）与按创建人/日期范围查询日志的能力；本轮只新增一个只读任务查询，不新增表或字段。
- 当前生效的 `frontend--field-home` 主规格已由首页 owner 写入部分新首页要求；因此 strict validate 可能提示个别 ADDED 与并行 main 主规格同名。本轮暂不归档；最终合并/归档前由主代理按主规格现状调和，不能据此回退设计。

## Goals / Non-Goals

**Goals:**

- 首页四区在任意数据状态下仍两行两列同时可见，同时把空间从四个卡片外框与完整页眉让给内容。
- 右上只展示“当前用户有效关联、有查看权、东八区今天或未来截止”的任务，并按截止时间升序、id 兜底取前十条；所有状态保留。
- 右下只展示今天的日志；今天未写是正常空态，提供真实写日志入口，不取旧日志、不把未写当失败。
- 左下仅改可见标题，数据仍为自动关联前十条；管理端清退无后端契约的公司十大任务配置，任务 CRUD 与目标/个人名单编辑不受影响。
- 变更可增量上线：旧 `/api/tasks/assigned/home` 保持；新端点失败时首页该格如实失败，不回退到管理员配置或模拟数据。
- 整体交付目标包含新端点与生成客户端接线、真实 API 联调，以及 APK 与 dev 环境验收；这些结果由主代理/对应 owner 在授权流程中回填。

**Non-Goals:**

- 不恢复飞书来源、优先级/紧急程度、旧来源分类，也不新增任务状态或任务字段。
- 不把左下改成个人十大任务手选名单，不改其排序，不把公司目标配置或个人名单编辑一并清退。
- 不新增管理员公司十大任务配置表/API，不做历史配置数据迁移（原本没有服务端持久化）。
- 不改变其他页面页眉、单行文本自动滚动、日历任务条或全局卡片规范。

**代理边界（本轮）：**

- 本轮代理获授权的写入范围是 OpenSpec 工件、管理端清退代码/测试与 coverage 记录；不执行 git commit/push、Jenkins、部署、DB 写入、generated 客户端写入。
- 生成客户端、真实 API 联调、APK 与 dev 验收属于整体交付目标，由主代理/对应 owner 在授权流程中完成；它们不是设计 Non-Goal，也不改变本设计的接口、数据与验收要求。

## Decisions

### 1. 右上数据在服务端筛选、排序后再限十条

新增只读端点 `GET /api/tasks/assigned/upcoming-home`，由任务—用户模块实现：

- 当前用户只取自认证边界，不接受客户端自报 id。
- 过滤：在**完整有效、可见候选集**上先过滤：任务—用户关系 `disabled = false`；任务 `disabled = false`；本人具备任务查看权限；`endTime` 的东八区业务日 ≥ `BusinessDate.today()`。今天包含当天已经过去的时刻（下界为今天 00:00）。
- 状态：不过滤，待审核/已驳回/进行中/已关闭都返回真实状态。
- 排序：`endTime ASC, id ASC`（截止时间升序、id 稳定兜底）。
- 上限：在过滤与排序之后取 10 条；不足 10 条返回实际条数，不用无关任务、重复项或假数据补位；端点不提供 `page`/`size`。
- 响应复用既有任务摘要形状，不新增字段。

权限过滤沿用服务层的 `TaskViewScope`：`hie/slf` 下本人关联即满足；`crt` 下按可见创建者集合收窄。仓储新增两条查询（普通 / 按创建者收窄）或等价实现，但都必须把“有效关联、未删除、截止日期、查看范围、排序、十条”放在同一条查询路径中，不能先读全量再在内存里裁。

**Why not** 复用 `/assigned/home` 加排序参数：会改变已确认接口的语义与十条上限，且旧接口要保留给左下；新增只读端点可并行上线、失败隔离。  
**Why not** 前端取全量后过滤排序：会把无权限/无效任务拉到客户端，破坏权限边界，也无法在分页上限内保证“先过滤再排序再限十条”。

### 2. 首页版式用统一内容面与局部例外，不改全局卡片规范

- `HomeFourGrid` 用一个内容面容器 + 细横线/细竖线组成十字，四个 `Expanded` 区域等分；不套四个 `PaperCard`。
- 区标题使用 `text.body` + `w600`（16/600），`maxLines: 2`；不再使用 20px 区块标题。
- 任务标题 `maxLines: 2` + 省略号；日志正文 `maxLines: 3` + 省略号；目标原文不设 `maxLines`。日期用 `AppDate.day` 与 `inkMuted`。
- 任务行继续用 `colors.taskTint(status)` 与 `taskInk(status)`；可见状态标签删除，但 `Semantics.label` 明确包含 `TaskColor.accessibleLabel(status)`，详情页仍显示真实状态。
- 首页 `FieldPageFrame(showAppBar: false)`；在安全区之后放固定 24px 顶部操作区。有 `openTaskCreate` 时右侧渲染 48px 命中底座 + 24px 可视圆形加号（纸面、hairline、墨色图标、轻投影），可视圆完整落在 24px 留白内；无动作时同一高度空白。48px 命中区通过透明外框向留白上下延伸，不缩小触控目标，也不让视觉圆覆盖四区内容。

这是首页局部例外，不改 `standard--frontend-visual-style` 的卡片/页眉默认值；相关例外写进本 change 的 `frontend--design-language`、`standard--frontend-visual-style` 与 `frontend--field-home` deltas。

### 3. 右下只查今天，正常未写走空态 + 真实入口
- 时钟使用现有 `FieldHomeClock` 的东八区业务日；读取端口返回今天的 0 或 1 条日志。
- 数据读取复用现有日志控制器/查询合同：按本人 + `start = end = 今天` 的日期区间读取（现有 `GET /api/journals` 已支持），不新增日志端点，不改日志表。
- 空结果对应正常 `empty` 状态：文案为友善的“今天还没有写日志”一类提醒；不显示失败样式或重试按钮，不从更早日期补一条。
- 写日志入口复用既有导航动作：先 `setJournalFace(JournalFace.journal)` 再 `goToBranch(FieldBranch.journal)`，进入日志页当天编辑面；不新增路由或 `FieldPageActions` 字段。主页仍不就地编辑。
- 真正读取失败仍进入 `failed` 状态，保留错误说明和重试；`empty` 与 `failed` 不共用同一套 UI/文案。

**Why not** 用 `/api/journals/recent?size=1`：它可能在今天未写时返回昨天的日志，正是要禁止的“旧日志补位”。  
**Why not** 在首页直接放日志编辑表单：会破坏“主页只读”与日志页草稿保护。

### 4. 左下只改标题，管理端清退配置而不碰任务 CRUD

- `HomeSectionId.myRelatedTasks.title` 改为「个人十大任务」；读取端口、服务端排序、十条上限与“非手选名单”语义都不变。个人十大任务面的手选/排序编辑仍归 `frontend--field-personal-top-tasks`。
- 管理端删除 `AdminTaskSection`、分区筛选 chip、`CompanyTopTasksController`、`AdminCompanyTopTasksPanel`、`CompanyTopTaskConfig`，以及 `AdminTaskRepository`/后端适配器中只服务该配置的候选、读取、保存方法；`TaskCandidateQuery` 一并移除。
- 删除权限策略中的 `canConfigureCompanyTopTasks` / `companyTopTasksBlockReason`，以及删除确认、详情提示和导航说明中的配置文案。
- 保留 `AdminTaskListController`、表单/详情/审核/终止/删除、状态筛选、权限判定、`listAssignableMembers`、目标配置与个人名单编辑。管理端任务页只剩任务管理本身，不再有“配置”失败占位。

`AdminTaskPage.initialSection` 只被该配置入口和测试使用，随分区枚举一起删除；生产调用点仅 `admin_page_bindings.dart` 的无参构造，不需要兼容层。若后续外部确有 deep link 到配置区的需求，应作为新需求重新立项，而不是保留死入口。

### 5. 兼容与上线顺序

1. 后端先新增只读端点，旧 `/assigned/home` 不变。
2. 员工端首页适配器切到新端点；生成客户端/契约由负责该流程的 owner 导出，本 change 不手写 generated 文件。适配器未接通前保持显式失败，不回退到管理员配置。
3. 管理端清退可独立上线；没有服务端配置数据，无需数据迁移或回滚脚本。
4. 日志继续用现有日期区间查询，无后端变更；日志主页面的日期改为页眉内的可监听编辑业务日，不改变正文保存、引用与历史语义。

### 6. 日志当天日期进入实际页眉

- 主页面用真实 `PageHeader` 承载日期与 `journalFaceHeaderActions`：日期作为 `contextWidget` 位于左侧，固定双面切换作为 `actions` 位于右侧；正文不再渲染日期栏。
- 日期组件只订阅 `JournalEditorController` 的 `openBusinessDate`，不包裹整个 `FieldPageFrame`，避免日期变化或输入通知重建页面框架、刷新容器与保活子树。
- 跨日时编辑器仍锚定旧业务日，页眉继续显示旧日期；用户确认「载入今天」或重新读取后，编辑器业务日与页眉一起更新。日期不另取系统时钟，避免出现两个日期。
- 日期与切换在同一行内用 `Expanded`/右对齐分配空间；日期单行省略保护，切换仍保持 48px 命中。`field_journal_page_test` 覆盖 360/420 宽、1.3 字号、跨日与返回刷新。

## Risks / Trade-offs

- [东八区边界] `Task.endTime` 是无时区的 `LocalDateTime`，若直接用 UTC/客户端日期会错一天。→ 统一用 `BusinessDate`（`Asia/Shanghai`）计算 `todayStart`，过滤 `endTime >= todayStart`，测试覆盖今天 00:00、今天 23:59、昨天 23:59。
- [权限泄漏] 新查询若只在内存过滤或漏掉 `crt` 收窄，会把无权任务返回。→ 复用 `TaskViewScope` 并在仓储查询中应用创建者集合；测试覆盖无关联、无效关联、逻辑删除、无查看权。
- [状态误过滤] 现有主页查询带“进行中优先”的排序口径；新端点若复用它，会改变集合或顺序。→ 新查询独立 `ORDER BY endTime ASC, id ASC`，不套 `TaskOrdering`；测试覆盖四状态和同截止时间。
- [“先截断后过滤”] 先 limit 再过滤会导致结果不足十条。→ 在一条查询中先过滤排序再 `PageRequest.of(0, 10)`；测试造 12 条有效 + 若干无效任务。
- [正常未写被当成失败] 现有空态统一组件可能带重试。→ 右下空态使用 `AsyncRegion.empty` + 业务入口，不传 `onRetry`；仅在 `failed` 时提供重试。
- [首页换行破坏格高] 目标全文换行可能很高。→ 四区 `Expanded` 定高，内容放不下时在格内 `OverflowStack` 滚动；不撑高格。
- [管理端误删] 配置与任务 CRUD 共享 repository/policy 文件。→ 只删除仅配置使用的方法与类型；保留并跑任务 CRUD/状态/权限/表单测试，新增“配置入口不存在但 CRUD 仍可用”的回归。
- [并行主规格] 其他 owner 已直接写入部分新要求，本 change 基于 HEAD 的 ADDED/RENAMED 与当前 main 的命名可能不一致，archive 会拒绝。→ 本轮暂不归档；主代理按 main 现状调和后再决定 sync/archive，不能为消除提示而回退设计。
- [生成客户端缺新端点] 旧生成客户端没有 `upcoming-home`。→ 由契约/客户端 owner 重新生成并接线；本 change 不写 generated 文件，联调任务保持未勾选。

## Migration Plan

1. 后端：新增加只读查询与端点，部署后验证旧 `/assigned/home` 响应不变，新端点返回顺序/过滤/上限正确。
2. 员工端：切右上读取新端口；右下改今天查询；左下改标题；日志日期移入页眉并跟随编辑器业务日。发布前回归四区、下拉刷新、四格滚动、空/失败分离、读屏、日志跨日与返回刷新。
3. 管理端：在同一发布中移除公司十大任务 UI 与配置分支；发布后确认任务 CRUD、筛选、审核、目标配置、个人名单编辑仍可用。无数据库迁移；若需回滚，回滚前端/后端版本即可，旧端点仍在。
4. 观察：新端点错误率、首页右上失败率、右下空态/写日志入口可达性。若新端点不可用，首页该格显示失败与重试，不恢复管理员配置。

## Open Questions

（无会影响规格、方案或任务拆分的未决问题。写日志入口的最终文案可在实现中按现有文案规范微调，不改变行为。）
