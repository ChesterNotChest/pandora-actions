# Plan Review

## Review Record

- Change: add-load-test-notifications-journals
- Reviewer: Independent fresh-context Anvil reviewer (review_load)
- Access: read-only; this file is the only write
- Reviewed plan: proposal.md, design.md, test-plan.md (skip_specs: true, no delta specs). Baseline: Pandora后端压力测试方案.md 必需项。
- Invalidation scope: any semantic change to a requirement, scenario, design decision, scenario mapping, test/check locator, Assertion scope, or Coverage note. Recomputing a checkbox after checking unchanged assertions, or external run/log changes alone, does not invalidate this review.
- Scope limit: planning only. Implementation, task completion, test execution, and archive readiness are out of scope.

## Findings

### Blocking

- None.

### Non-blocking

- test-plan.md:9 建议明确按 200、304 分列样本数与延迟，并在有新增组持续注入通知以覆盖多轮轮询。

## Verdict

VERDICT: APPROVE

---

## Review Record — Round 2 (2026-12-12)

- Change: add-load-test-notifications-journals
- Reviewer: Independent fresh-context Anvil reviewer (round 2; separate from the plan author; read-only)
- Access: read-only; this file is the only write. No plan/spec/test-plan/tasks changes, no implementation, no load test, no production configuration.
- Reviewed plan: proposal.md, design.md, test-plan.md (skip_specs: true, no delta specs); tasks.md was cross-checked only for whether the Round 1 finding was absorbed, not for task completion. Baseline: Pandora后端压力测试方案.md 必需项.
- Anvil contract: `openspec status --change ... --json` reports `schemaName: anvil`; the review artifact permits only `VERDICT: APPROVE` or `VERDICT: REVISE`, so this round's request-changes outcome is recorded as `REVISE`.
- Prior record: review.md:3-24 (Reviewer review_load, VERDICT: APPROVE). Its only finding at review.md:20 requested 200/304 sample counts and latency plus continuous notification injection.
- Historical disposition: partially absorbed. tasks.md:6 now requires "持续注入新增通知并按 200、304 分列样本量及延迟", but test-plan.md:9 still says only "分列列表和计数" and design.md:15 does not require the 200/304 split. The plan-level gap therefore remains and is carried into Blocking 1; this round does not rely on the Round 1 verdict.
- Repository sync: default-proxy fetch failed in this DSH session; the coordinating session then completed direct `git -c http.proxy= fetch --all --prune`. Verified `origin/test/backend-performance-plans` is `63b0a4f57a2fe4d685bb8396d7d657c8e9f7a61f`, matching reviewed HEAD `63b0a4f5`; `origin/dev` is `bb6ae1ca8e816a495be443405fc31d8603062f20`.
- Invalidation scope: any semantic change to a requirement, scenario, design decision, scenario mapping, test/check locator, Assertion scope, or Coverage note. Recomputing a checkbox after checking unchanged assertions, or external run/log changes alone, does not invalidate this review.
- Scope limit: planning only. Implementation, task completion, test execution, and archive readiness are out of scope.

## Findings — Round 2

### Blocking

- **Blocking 1 — 通知轮询节奏与 10 分钟采样窗不匹配，200/304 分列无法落地。** Pandora后端压力测试方案.md:31、52 要求按真实轮询频率分别统计 200/304；design.md:13-15 将通知定义为"按部署版本节奏"，同时把持续场景固定为预热 1 分钟、采样 10 分钟；test-plan.md:9 只要求"分列列表和计数"。当前仓库部署的后台检查约 15 分钟一次（pandora_actions/lib/field/features/notifications/background/background_notification_workmanager.dart:21；openspec/specs/frontend--field-background-notifications/spec.md:5 也接受约 15 分钟延迟），未发现每分钟前台轮询。按 50 人完美错峰估算，10 分钟内聚合仅约 33 次通知请求，单 VU 至多 1 次；不错峰则 304 样本为 0，无法计算 200/304 各自的 P95、RPS 和错误率。tasks.md:6 虽补了 200/304 分列，但没有回流到被审的 test-plan/design；"集中回前台"也没有突发人数和时间窗。修正：明确目标版本与精确节奏（15 分钟后台检查、回前台/列表加载分别定义）；把通知采样窗扩到至少 2～3 个轮询周期（如 30～45 分钟），或新增独立的轮询/突发场景；给出"集中回前台"的人数和时间窗；在 test-plan 的 Assertion scope 与报表中分别列出 200/304 的样本数、延迟、RPS、错误率，并要求 304 校验同一 ETag 且无正文、200 校验新内容和新 ETag。

- **Blocking 2 — 通知数据基线、注入与重置未定义。** Pandora后端压力测试方案.md:31、52 要求为各账号准备不同历史数量并对比接口/数据库速率；design.md:13 只写"预置不同长度通知历史"，test-plan.md:9 写"注入已知未读通知"和"未读数与预置增量一致"，tasks.md:5 也只写"预置未读增量、通知历史"。计划没有给出历史长度、账号到历史桶的映射、未读基数、注入通道或重置/清理方法。通知没有公开创建端点（NotificationController.java 只有 GET/PUT/DELETE）；直接写 notification/notification_user 还必须满足目标可见性和外键，否则 NotificationRepository.java:25-101 的收件谓词会把行过滤掉，页面 total 和未读数不会包含注入数据。design.md:19 的"各档恢复数据基线"没有恢复顺序，因此"未读数与预置增量一致"不可核对。修正：在 design 增加数据基线表（账号/角色、历史桶如 0/20/100/500、页大小 20、未读数、目标类型、每次注入量），说明 seed 与 reset 机制（SQL 脚本需列出 notification、notification_user 及目标表字段和清理顺序；或使用业务 API 生成事件），并在每档开始前用列表 total 和 unread-count 验证基线；报表按历史桶分组。

- **Blocking 3 — 日志场景的空白前置条件、各档基线与计时不可执行。** test-plan.md:11-13 只写"对当日空白记录调用 PUT /api/journals/daily，按人回读日期和内容"，没有断言调用前确实没有当日日志。JournalWriter.java:151-163 对已存在的当日日志会在 24 小时编辑窗内执行更新并返回 200，因此复用账号或未重置时测试会静默测到 update 而不是 create；D-1/D-2 已存在日志返回 409，也不会被"日期和内容"断言覆盖。10/30/50 三档若复用同一批账号，第二档起不可能再"创建一次"，与 design.md:13 的"每人错峰写一次日志"及 design.md:19 的"每档恢复数据基线"冲突。基线还要求模拟下班集中写入并记录实际批次窗口（Pandora后端压力测试方案.md:22、53），而 design 只写"错峰"，test-plan 没有批次窗口；也没有说明重复更新是否单列。修正：定义每档独立账号/可写日池或可执行的 reset/seed；PUT 前用 GET /api/journals?creatorId&start&end（或 DB）断言空白，PUT 后断言 200、new id、date/content，且同日仅一行；明确写入是集中批次（给出人数和秒数）还是混合内错峰；create-only 与 update 分开定义，update 若纳入则用 PUT /api/journals/{id} 并单列指标；回读 GET 不计入写入 P95。

- **Blocking 4 — 报表定义缺方案必需字段和交付位置。** design.md:15 只列并发人数、样本数、平均耗时、P95、RPS、错误率；基线结果表还要求"有效采样时长"和"错误类型"（Pandora后端压力测试方案.md:69-73），正文还要求记录环境/版本/数据基线及异常原因（同文件:23、37）。tasks.md:13 只说"汇总……对照报告"，没有报告路径、责任人、格式；proposal.md:23 只说报告保存脱敏统计。计划没有 200/304 分列；test-plan.md:17 虽写"合并两组设施同窗口记录"，但没有定义同窗口的时间字段、运行编号和关联键。修正：在 design/tasks 明确报告产物路径与责任人，字段至少包含场景/接口、并发、有效采样时长、样本数（含 200/304/列表/计数）、平均、P95、RPS、错误率、错误类型、环境/版本/数据基线、异常与复测；说明整体 P95 用原始样本、设施证据按同一运行编号和时间窗合并，并对照 200/304 窗口的数据库查询速率和耗时（Pandora后端压力测试方案.md:52），以及原始记录的脱敏与保留方式。

### Non-blocking

- test-plan.md:9 / design.md:15：304 仅适用于 GET /api/notifications 列表，未读数端点没有条件请求。NotificationController.java:49 的 /unread-count 没有 If-None-Match/ETag，NotificationConditionalGetFilter.java:32-42 也只包裹 /api/notifications。建议明确写成"列表 200/304 分列，未读数只统计 200"；否则 JMX 若把 If-None-Match 发给未读数会永远得到 200，报表口径错误。

- design.md:13 / test-plan.md:9："首页"和"完整查询键"未定义，ETag 断言也不完整。建议固定 page=0&size=20&filter=ALL&category=ALL（或列出要覆盖的组合），按账号+查询键保存 ETag；304 断言同一 ETag 且无正文，200 断言 ETag 与注入前不同且正文包含新通知，不要只写"新 ETag"。

- design.md:13-15 / test-plan.md:9-17：范围边界有一处含混。design.md:14 写"集中登录"，design.md:15 又列登录 P95 阈值，但模块 B 的 test-plan 只覆盖任务、通知、日志；登录按基线属于模块 A。建议说明模块 B 只消费模块 A 的登录批次时间窗，不自行施加登录负载，或删除该阈值。另 design.md:13"每人错峰写一次日志"与基线"重复更新单列"（Pandora后端压力测试方案.md:22）未对齐：若本轮只测创建，应明确 update 不在范围；若测 update，应单列。

- design.md:13 / test-plan.md:17：mixed 组的任务请求变体和比例未定义（只写每 15 秒浏览任务），test-plan 只要求"各组均有样本"。这不足以说明混合负载与单项的可比性，也无法保证通知/日志组达到可计算 P95 的样本量。建议固定 mixed 的任务查询变体（默认页/常用筛选/深页之一或轮换）、通知轮询与日志写入的实际比例和批次，并给出每组预期样本数下限；至少说明"记录实际比例"如何落到报表。

## Verdict — Round 2

VERDICT: REVISE

---

# 同步 dev 后的补充审查 — 2026-12-12

## Review Record

- 同步方向：`dev → test/backend-performance-plans`，PR #134 保持独立交付。
- 同步基线：`origin/dev` 为 `b4f32bfe16c639248119e7a26e531647734e10c5`，已包含 PR #131 与 PR #135；合并记录为 `c01692af`，原始计划提交 `63b0a4f5` 保留。
- 当前依据：`openspec/specs/standard--conditional-read/spec.md`、`openspec/specs/frontend--field-calendar/spec.md`、`openspec/specs/frontend--field-background-notifications/spec.md`，以及下列实际实现。
- 本段补充主线新增行为对计划的影响；上轮列出的数据基线、采集通道、报表和执行步骤缺口继续按原意见修订。

## Findings

### Blocking

1. **部署版本的通知节奏已经变化，应更新上轮的采样窗口判断。**
   - 依据：`background_notification_workmanager.dart` 的 `foregroundNotificationFrequency = Duration(minutes: 1)`、`backgroundNotificationFrequency = Duration(minutes: 15)`，以及 `field_app.dart` 的前台定时器与恢复检查；主规格为 `frontend--field-background-notifications`。PR #131 已加入前台每分钟检查、恢复立即检查及互斥协调。
   - 上轮 Blocking 1 中“未发现每分钟前台轮询”的快照观察由本段更新。修改 `design.md`、`test-plan.md` 与 `tasks.md` 1.2：明确前台每分钟、后台约 15 分钟、集中恢复三个独立场景及人数/错峰窗口。前台场景可沿用 10 分钟稳态窗；后台如保留，应安排覆盖多次实际后台检查的窗口并列出预期样本。采样量按各组实际请求核对，避免前后台同时施压而重复计入同一用户。
   - `GET /api/notifications` 列表分列 200/304；`GET /api/notifications/unread-count` 保持普通 200 指标。每组明确实际调用的端点和频率，集中恢复单列批次起止。

2. **混合组应复用模块 A 的任务条件轮询，通知也应覆盖提前 304 的成本变化。**
   - 依据：`standard--conditional-read / 服务端只在完整授权表示上判定条件读取` 与 `客户端只在实际轮询且有缓存时发送条件请求`；实现为 `NotificationConditionalGetFilter`、`ConditionalReadGate` 和 `ConditionalReadRevisions`。
   - 修正 `design.md` 的“每 15 秒浏览任务”和 `tasks.md` 1.3：实际周期轮询先普通 GET 建立表示，后续携带该查询的 ETag；主动浏览/刷新使用普通 GET。复用 A 的角色、查询/分页、缓存及 sample label 约定。
   - `test-plan.md` 的 notifications/mixed 分开映射首读、稳定无变化、持续有变化三个阶段；分别检查任务和通知的 200/304 正文、ETag、权限过滤与计数。读态、个人删除和人员/权限变化均可能使当前表示失效，采样窗内变更通过现有业务路径完成；数据种入与恢复安排在采样窗外，随后重新预热。
   - 通知稳定 304 会跳过完整列表读取，仍保留认证、必要权限和共享修订检查。把接口速率、列表查询次数、修订/授权 SQL、CPU/分配及 200/304 分组交付两组设施关联；登录、写入和两类列表的样本分别统计，整体 P95 用原始样本合并。

## 任务状态核对

- 本 change 的 tasks 1.1～1.3、2.1～2.3 共 6 项仍待实施。当前已交付计划文档；performance/ 对应脚本、采集文档、试跑及分档证据尚未产生，保留现有未勾选状态。
- 主线 `optimize-app-polling-conditional-get` 已归档，12 项完成标记随本次同步保留；`task-tags-handover-notification-timing` 的 Android 真机复验 3.3 保持待办。
- test-plan 的勾选按具体检查与断言映射核对；本 change 尚待创建的 performance/ 检查保留未勾选。

## Verdict

VERDICT: REVISE

---

# 修订计划独立复审 — 2026-12-12

## Review Record

- Change: add-load-test-notifications-journals
- Reviewer: 独立 Anvil 评审，未参与方案修订。
- Access: 只读，唯一写入为本评审记录。
- Reviewed plan: proposal.md、design.md、test-plan.md，交叉核对 tasks.md 和历次 review；无 delta specs。基线 origin/dev b4f32bfe。
- Invalidation scope: 需求、场景、设计、映射、检查定位、断言范围或 Coverage note 的语义变动使结论失效。仅重新核对未变动的勾选或外部运行结果不影响本结论。
- Scope limit: 仅评审计划。实现、任务完成标记、测试执行和归档就绪均在范围之外。

## Findings

### Blocking

- `design.md:25–31`、`test-plan.md:27–31` 仍把普通未读数请求归入三种真实轮询。`background_notification_poller.dart:186–316` 每次调度最多读取 8 个分页请求，依次扫描和复核，未调用独立未读数接口。若已追加真实模型，去掉相冲突的旧规则，同步明确三种真实轮询、独立未读数探测、500 条桶完成所需调度次数以及超过单实例表示索引时的区分口径。

### Non-blocking

- 三个调度节奏、日志创建前置与写后回读、报表路径已明确。

## Verdict

VERDICT: REVISE


---

# 阻塞项修订后的独立复审 — 2026-12-12

## Review Record

- Change: add-load-test-notifications-journals
- Reviewer: 独立 Anvil 评审，未参与方案修订。
- Access: 只读，唯一写入为本评审记录。
- Reviewed plan: proposal.md、design.md、test-plan.md，交叉核对 tasks.md 与前一轮阻塞项；无 delta specs。基线 origin/dev b4f32bfe。
- Invalidation scope: 需求、场景、设计、映射、检查定位、断言范围或 Coverage note 的语义变动使结论失效。
- Scope limit: 仅评审计划。实现、任务状态、测试执行和归档就绪均在范围之外。
- Resolved: `design.md:25–33` 与 `test-plan.md:29–36` 将后台三次唤醒限定为进度检查，500 条历史的完整扫描与复核在前台至少七次稳定唤醒验证；未读数作为独立探测，1024 项容量和淘汰重算单列。

## Findings

### Blocking

- None.

### Non-blocking

- None.

## Verdict

VERDICT: APPROVE

---

# 最新 HEAD 独立复审 — 2026-12-12（本轮）

## Review Record

- Change: add-load-test-notifications-journals
- Reviewer: 当前会话的独立 Anvil 评审（fresh context；未参与该计划编写或修订；历史结论不作为本轮结论）
- Access: 只读；本文件是唯一写入。未改 proposal/design/test-plan/tasks/基线，未实现脚本，未运行负载，未改生产配置。
- Reviewed plan: proposal.md、design.md、test-plan.md；交叉核对 tasks.md；`.openspec.yaml` 为 `skip_specs: true`，无 delta specs。
- Snapshot: HEAD `937a7e6d324ef0f35e24f3388ece259f8c0408df`（LinSui-dev，2026-12-12）；`origin/test/backend-performance-plans` 同点；`origin/dev` 为 `03737f5caafb7126c0e087cfc0d0c7e779f4b601`。直接 `git -c http.proxy= fetch --all --prune` 成功。
- Baseline: `Pandora后端压力测试方案.md`。只读核对源码：`NotificationController.java`、`NotificationConditionalGetFilter.java`、`ConditionalReadGate.java`、`ConditionalRepresentationIndex.java`、`background_notification_workmanager.dart`、`background_notification_poller.dart`、`field_app.dart`、`calendar_api_repository.dart`、`JournalController.java`、`JournalWriteService.java`。
- Prior review disposition: 已核对并闭合上轮的通知频率与未读数边界：`field_app.dart:151-171` 在 resume 后立即检查并以 1 分钟 timer 继续；`background_notification_workmanager.dart:22-23,868-871` 为后台 15 分钟、恢复立即；`NotificationController.java:35-49` 只有通知列表参与 ETag，`/unread-count` 是普通 200；`background_notification_poller.dart:99-100,202-233` 每轮预算 8，500 条 25 页的扫描+复核 50 次至少需 7 轮。500 条/25 页/50 次/7 轮的算术与页面大小 20 相符，前台 10 分钟窗口按该模型可覆盖扫描与复核。历史末尾的 `VERDICT: APPROVE` 不是本轮结论。
- Prior review disposition (data/journal): 历史 review 的日志创建前置、写后回读、更新单列和当天唯一性已在 `design.md:27`、`test-plan.md:30` 及 `V6__journals.sql` 的唯一键上落位，本轮不重复旧意见；但通知桶分配、seed 方式和报告关联仍有下文的缺口。
- Invalidation scope: 需求、场景、设计决策、映射、检查定位、Assertion scope 或 Coverage note 的语义变动使结论失效；仅重算未变断言或外部运行结果变化不影响本结论。
- Scope limit: 仅计划审查；实现、任务完成、测试执行和归档就绪不在范围。

## Findings

### Blocking

1. **任务月视图引用的模块 A 条件组不存在，跨模块 mixed 场景无法按计划执行。**
   - 依据：`design.md:27` 与 `test-plan.md:30` 都写“任务月视图按 15 秒周期复用模块 A 的条件组”；但 `add-load-test-auth-tasks/design.md:29-31` 和 `test-plan.md:20-26` 只定义了 `task-default`、`task-filter`、`task-deep` 以及首读/稳定/失效标签，没有月视图的 `rangeStart`、`rangeEnd`、`associatedOnly=true`、`status=IN_PROGRESS/TO_BE_CLOSED/CLOSED` 参数、预期 total/ID 或独立标签。实际 `calendar_api_repository.dart:163-216` 和 `field_calendar_page.dart:120-121` 使用上述查询并在 15 秒周期条件下读取，与 A 现有标签不是同一缓存键。
   - 修正：由 A 增加 `task-calendar` 标签并交付给 B，或在 B 明确自行定义该标签；两种做法都必须写出完整 `GET /api/tasks` 参数、角色、预期 total/ID/分页、200/304/失效三阶段和首读/预热步骤，并在 B 的 `mixed` 中按该标签关联，不能仅写“复用模块 A 的条件组”。
2. **稳定无变化组与持续变化组没有分开的样本/事务标签，200 与 304 的结果不可比较。**
   - 依据：`design.md:25-27` 要求稳定组冻结相关写入、变化组每分钟生成一条可见通知；但 `test-plan.md:22-30` 只有 `notifications-foreground`、`notifications-background`、`notifications-resume`、`notification-unread-count` 等标签，单个 `notifications-foreground` 的 Assertion scope 同时要求 304（同 ETag、空正文）和新增后的 200（新正文、新 ETag）。这样 304 与 200 的样本数、P95、吞吐和错误率会被合并在同一标签，无法按“无变化稳定命中”和“失效后重算”比较，也无法把“304 无正文”与“200 新正文”的断言明确绑定到各自路径。
   - 修正：新增独立标签（如 `notifications-stable` 与 `notifications-changing`，或 `notifications-stable-early` 与 `notifications-invalidated-recompute`）；稳定标签冻结写入，变化标签每分钟注入一条并记录业务写入时刻；分别断言 304/同 ETag/空正文和 200/新正文/新 ETag，分列样本数、P95、吞吐与错误率。后台与恢复标签继续只做预算内进度检查。
3. **`performance/report.md` 没有定义 SQL、HikariCP、JVM/CPU 的关联表和报告字段。**
   - 依据：`design.md:27-29` 只写“关联两组设施证据”“报告保存脱敏 JTL/CSV...”，`test-plan.md:30` 的 `mixed` 只写“合并两组设施同窗口记录，用原始样本计算整体 P95”；基线 `Pandora后端压力测试方案.md:52-54` 要求在接口变慢时把时间点与连接池、慢 SQL、CPU 指标对齐，`:60-63` 要求记录 SQL、锁、磁盘、线程和 GC 证据，`:69-73` 要求错误类型。当前没有关联键/列定义，A、B 两组设施即使各自产出 `database.md` 和 `runtime.md`，也无法证明最终报告按同一 run ID/标签/窗口合并，SQL/JVM 关联是悬空的。
   - 修正：在 `design.md` 和 `tasks.md:13` 明确 `performance/report.md` 的窗口关联表：run ID、场景/样本标签、UTC 起止与有效时长、实例/路由、请求数/200/304/均值/P95/RPS/错误率/错误类型、SQL digest/次数/窗口 P95/扫描行/锁等待/死锁、Hikari active/idle/pending/acquire/timeout、CPU/堆/GC 暂停、来源与单位、N/A 原因；要求设施 A/B 的原始文件使用同一 run ID、标签和 UTC 窗口，整体 P95 只用原始样本合并。没有这些列，不能把“接口变慢”归因到 SQL 或 JVM。

### Non-blocking

- `design.md:27` 的 20/100/500 条历史只写“按账号轮转”，未说明每桶账号数、每档总键数以及 50 VU 时是否实际超过单实例 1024 项；`test-plan.md:30` 的“按键集是否超过 1024 项区分稳定命中与淘汰重算”可能因实际键数不足而落空。建议在数据表中写明每桶账号数，并在预热前记录实际键数；若要测淘汰，单列构造超过 1024 个不同键，非阻塞。
- `design.md:27` 的“种入任务和日志目标各半”没有给出 seed 文件/表/事务顺序，也没有说明目标任务和日志的当前可见性如何保证。建议明确 seed 入口、目标行和恢复顺序，并用列表 total 与 unread-count 在采样前验证；这是数据可执行性的补充，不要求现在实现脚本。
- `test-plan.md:30` 的 500/25/50/7 计算依赖固定 page size=20 和 requestBudget=8；当前已与 `background_notification_poller.dart:99-100` 相符。建议在报告中记录实际页大小、预算和因 `_busy` 错过的前台 tick，避免把理论 7 轮当成实际完成轮数。

## Verdict

VERDICT: REVISE

---

# DSH 复核及小修 — 2026-12-13（a97fbd9b）

## Review Record

- Change: add-load-test-notifications-journals
- Reviewer: DSH 复核及小修（非独立 fresh-context；历史独立评审保留在上文；主代理另行复核签结论）
- 主代理验收：Codex 已逐份复核本轮计划、DSH 修正差异及相关接口/条件读取/任务重审源码；接受本轮修正，计划结论为 LGTM。四份 strict validate 和 git diff --check 通过；后续实施任务保持未勾选。
- Access: 只读核对计划与 dev 源码；仅修正小型文档遗漏并追加本段，未实现脚本、未执行压测/部署/CI、未改主规格。
- Reviewed plan: proposal.md、design.md、test-plan.md、tasks.md、.openspec.yaml（`skip_specs: true`，无 delta specs）。
- Snapshot: HEAD `a97fbd9b1e0d60c5a4fc53f67c6d00a9fc06b62e`；`origin/test/backend-performance-plans` 同点；`origin/dev` 为 `03737f5c`；`git -c http.proxy= -c https.proxy= fetch --all --prune` 成功。
- Baseline: `Pandora后端压力测试方案.md`。只读核对源码：`NotificationController.java`、`NotificationConditionalGetFilter.java`、`ConditionalReadGate.java`、`ConditionalRepresentationIndex.java`、`ConditionalReadRevisions.java`、`background_notification_workmanager.dart`、`background_notification_poller.dart`、`field_app.dart`、`calendar_api_repository.dart`、`JournalController.java`、`JournalWriteService.java`。
- Prior review disposition: 上轮三项 Blocking 已闭合：模块 A 已有 `task-calendar-full/stable/changed`；`notifications-stable` 与 `notifications-changing` 已拆成独立标签；`performance/report.md` 的 SQL/Hikari/JVM 关联列已定义。本轮补齐：stable/changing 固定 `page=0&size=20&filter=ALL&category=ALL`，stable 冻结全部 `tasks/notifications/authorization` 共享 scope 写入并与 changing 分窗；版本基线明确为运行清单记录的 dev commit（当前 dev 仍为 WorkManager 轮询，不预判 EMAS）；报告补 Hikari `max`。
- Invalidation scope: 需求、场景、设计决策、映射、检查定位、Assertion scope 或 Coverage note 的语义变动使结论失效；仅重算未变断言或外部运行结果变化不影响本结论。
- Scope limit: 仅计划审查；实现、任务完成、测试执行和归档就绪不在范围。

## Findings

### Blocking

- None.

### Non-blocking

- 20/100/500 桶与 500/25/50/7 的算术已与 `background_notification_poller.dart` 的 `pageSize=20`、`requestBudget=8` 对齐；1024 项淘汰仍不是本轮默认覆盖，执行时记录实际键数，若要测淘汰需单列构造超过 1024 个不同键。
- seed 文件/表/事务顺序仍只到“种入顺序”层面；执行时由脚本落实并用 total/unread-count 在窗外核对，不阻塞计划。

## Verdict

VERDICT: APPROVE


---

# Plan Review — 2026-12-15 EMAS 本机负载计划

## Review Record

- Change: add-load-test-notifications-journals
- Reviewer: 独立 fresh-context Anvil 子代理，未参与计划编写。
- Access: 只读审查，唯一写入为本文件的追加记录。
- Reviewed plan: proposal.md、design.md、test-plan.md，参考 Pandora后端压力测试方案.md、模块 A 计划和相关通知源代码。配置为 skip_specs，无 delta spec。仓库 planning home 由 OpenSpec 报告为 `D:/Mine/code/thirdP/demo`，来源为 nearest。已成功 fetch，dev 与 origin/dev 对齐于 `a2b3bbcd`。
- Invalidation scope: 需求、场景、设计决策、映射、检查定位、Assertion scope 或 Coverage note 的语义变化使结论失效。按原断言复核勾选、外部运行或日志变化本身不影响本结论。
- Scope limit: 仅审查计划。实现、任务完成、测试执行和归档就绪均未审查。历史批准适用于旧计划。

## Findings

### Blocking

1. **收件人基线和扇出不明确，无法核验错投或解释各档推送负荷。** `design.md:11-12`、`test-plan.md:5-7` 只约定固定目标及按实际收件人对账。源码 `NotificationOperations.java:182-199` 从评论参与者并集加任务相关方或日志创建人产生候选集。同一目标被更多虚拟用户评论时，候选集合可以在轮内和并发档间增长。只用落库收件关系作预期也会漏掉两端一致错投。请选定实际触发接口和账号/目标分配，从种子清单给出预期收件人策略及固定扇出或确定性变化规则，并逐事件将预期集合、落库集合与替身尝试集合对账。报告业务事件量及其产生的收件对数量。
2. **本地替身隔离和观测边界缺可执行预检。** `design.md:7,12,15` 要求注入替身并禁止启用云端，但 `EmasPushConfiguration.java:23-34` 在关闭开关时仍装配 no-op 端口。计划应说明专用启动入口如何让调度器确定选择记录型替身、如何禁用真实适配器和云凭据，并在 `test-plan.md` 加入装配或运行预检定位和可观察的失败条件，避免误跑到 no-op。逐尝试独立查询若落在正式窗口，会增加同机 MySQL 查询以及调度线程占用，影响被测 SQL 和队列。请将提交可见性探针放在校准窗口，正式档使用窗后对账，或明确量化并标记正式窗内探针成本，避免将探针产生的 SQL 和延迟归给业务链。
3. **慢调用和重试的断言不足以支持异步隔离结论。** `design.md:12,15`、`test-plan.md:9-11` 只有记录次数和正常响应、落库的要求。若业务同步等待慢端口或等待重试成功，现有描述仍可能通过。请明确慢替身的可控完成条件，并验证未释放慢尝试时业务响应已成功、提交已可见。失败重试按同一事件与收件人明确恰好两次尝试、第一次失败、第二次成功、无第三次，并区分失败尝试与终态失败。当前模式不覆盖终态失败时业务保持成功，若报告仍要作该项结论，需增加相应校准，否则将结论限定于已校准的模式。
4. **读态及混合场景的独立样本口径未闭合。** `design.md:13-14`、`test-plan.md:13-17,25-27` 约定独立标读，但清单只有详情定位。服务端 GET 详情是只读操作，PUT 标读更新读态并失效通知修订（`NotificationController.java:50-51`、`NotificationOperations.java:469-497`）。请列出标读独立定位和运行频率，明确选取未读记录、标读前后的同账号计数断言，以及并发新通知对计数断言的隔离或对账方式。模块 A 的稳定对照要求冻结相关写入（模块 A `design.md:33`），混合窗中的通知生成及标读会打破这一前提。请确定混合窗是否仅复用 A 的查询/ETag 行为，并给出提前 304 与失效重算的证据和样本标签。冻结写入的稳定对照应在 A 的独立窗口标示。

### Non-blocking

- `test-plan.md:3-27` 的检查均为未勾选定位。请注明 skip_specs 无场景映射，并在未创建或尚未复核的定位上补简短 Coverage note。
- `Pandora后端压力测试方案.md:73` 将符合条件的通知 304 计成功。建议注明模块 B 的普通通知请求预期 200，合法条件 304 属于仍采用条件请求的计划场景。
- `design.md:11,15` 建议给排空观察设定截止条件，并在超时时分开记录未结算的键和有明确日志的丢弃，便于复现各档报告。

## Verdict

VERDICT: REVISE


---

# Plan Review — 2026-12-15 EMAS 本机负载计划修订

## Review Record

- Change: add-load-test-notifications-journals
- Reviewer: 独立 fresh-context Anvil 子代理，未参与计划编写或修订。
- Access: 只读复审，唯一写入为本文件的追加记录。
- Reviewed plan: proposal.md、design.md、test-plan.md，参考 Pandora后端压力测试方案.md 和模块 A 计划。配置为 skip_specs，无 delta spec。OpenSpec 报告仓库 planning home 为 `D:/Mine/code/thirdP/demo`，来源为 nearest。fetch 成功，dev 与 origin/dev 对齐于 `a2b3bbcd`。
- Invalidation scope: 需求、场景、设计决策、映射、检查定位、Assertion scope 或 Coverage note 的语义变化使结论失效。按原断言复核勾选、外部运行或日志变化本身不影响本结论。
- Scope limit: 仅审查计划。实现、任务完成、测试执行和归档就绪均未审查。
- Prior review disposition: `design.md:7,11-15` 和 `test-plan.md:5-22,30-34` 已给出本机唯一 primary 替身预检、独立收件人预期、窗外提交探针及正式窗后对账、受控慢响应及恰好一次重试、独立标读账号与计数，以及 mixed 与稳定对照的采样区分。对接记录 POST 与服务端的非创始人创建待审、通知合资格创始人、提交后调度路径一致。总方案的普通通知 GET 和条件任务 304 口径已对应修订计划。

## Findings

### Blocking

None.

### Non-blocking

None.

## Verdict

VERDICT: APPROVE

---

# Plan Review — 2026-12-16 统一 JMeter 与 200 人按用户量扩档修订

## Review Record

- Change: add-load-test-notifications-journals
- Reviewer: 独立 fresh-context Anvil reviewer（接续前 reviewer；仅审阅并追加本文件，未实现）。
- Access: 只读核对四份最新计划、总方案、performance/README.md 与现有 `office`/`runtime`/`mysql`/`auth-tasks` 实现及 JMX/flow；仅写入本 review.md。`git fetch --all --prune` 成功；分支 `test/backend-performance-200`（聚合 PR #142/#143），未改 `dev`。
- Reviewed plan: 最新 proposal.md、design.md、test-plan.md、tasks.md（作者 2026-12-16 21:27 收窄修订后）。
- Prior review disposition: 前轮 APPROVE 保留；本轮修订按最新方向收窄：`office/fixture.py` 依赖模块 A 扩到 200 独立用户/200 客户授权/创始人(201)/未读探针(202)，校验据 manifest 实际人数；既有 `office.jmx`/`auth-tasks.jmx` 业务逻辑与全部触发/推送对账（liaison/notification/收件/替身三方）、慢响应与首次失败重试（校准）、提交可见性、跨账号无权拒绝、日志与 mixed 检查保留不裁剪；`office` 多并行 ThreadGroup 实际线程为各组 VU 之和，明确区分独立账号人数与并行请求 worker，不把每个 worker 组等同独立用户数、不强行大改、按原业务节奏调度；200 主要用于按用户量场景，推送队列/触发量/SQL/pool 按事件与自身单位不机械套 200；既有 10/30/50 证据保留，本轮新增 2 校准 + 200 正式（60/600），200 后降 10 人恢复 180 s；单栈 `load.sh` 顺序执行且保留既有 mysql overlay、runtime compose、dev/prod profile、prod 池 30/dev 池 10 与采集；不预设 1024 分窗，按实际键数仅超容量才最小分组且不改生产容量；不建自定义四指标仪表盘/转换器/录制回放平台，采用 JMeter 原生聚合/HTML 与现有 Markdown；短批 RPS 按 `utc_ms` 完成时间还原 start，错误率按真实失败计数，失败保留报告后返回非零；原始 CSV/JTL 与旧证据不可改，新增项未跑不勾选。
- Invalidation scope: 需求、设计决策、档位/基线/计量口径、检查定位或 Assertion scope 的语义变化使本结论失效；纯运行结果变化不影响计划结论。
- Scope limit: 仅计划审查；未实现、未执行压测、未改主规格。

## Findings

### Blocking

- None.

### Non-blocking

- None（实施时保持旧证据只读与 report 先落盘后非零返回即可）。

## Verdict

VERDICT: APPROVE

---

## 2026-12-17 总计划与容器生命周期修订

- 修订依据：用户确认四部分完整加载、JMeter Start 触发环境准备与结束清理、后端与 MySQL 容器共用、GUI 与 CLI 复用完整测试及采样参数。
- 变更范围：proposal.md、design.md、tasks.md、test-plan.md 中的入口、环境生命周期、全量覆盖及相应待办。替换原先加载时准备环境、分开打开业务计划和 GUI 探索版裁剪的描述。
- 历史记录：以上 APPROVE 对应各自注明的旧版计划和检查范围；本次语义修订后的计划状态为待复核。旧运行证据保留，新增交付核对项保持未勾选。


## 归档收尾（2026-12-20）

- PR #148 已合入 dev；本 change 的 14 项实施任务完成。
- 已依据统一 JMX、原有独立入口、最终报告及三次运行归档核对 test-plan 的检查与断言，同步勾选和过期进度说明。GUI 接线 15 项、业务链 11 项及登录任务 8 项的既有定向验证记录沿用。
- [最终报告](../2026-12-20-add-load-test-business-flows/performance-report.md) 已纳入 200 人混合业务补测，正式样本 310568 条、失败 387 条，全部阶段 375501 条；统计图及飞书报告口径已对齐。
- 正式阶段的连接池等待超时、HTTP 500/timeout 和传输失败保留在原始结果中；后续性能优化按对应优化 change 推进。
- 本次归档保留测试入口、脚本、原始证据、合并记录与报告；五份 change 均为 `skip_specs: true`。
