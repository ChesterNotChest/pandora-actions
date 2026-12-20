# Plan Review

## Review Record

- Change: add-load-test-http-jvm
- Reviewer: Independent fresh-context Anvil reviewer (review_load)
- Access: read-only; this file is the only write
- Reviewed plan: proposal.md, design.md, test-plan.md (skip_specs: true, no delta specs). Baseline: Pandora后端压力测试方案.md 必需项。
- Invalidation scope: any semantic change to a requirement, scenario, design decision, scenario mapping, test/check locator, Assertion scope, or Coverage note. Recomputing a checkbox after checking unchanged assertions, or external run/log changes alone, does not invalidate this review.
- Scope limit: planning only. Implementation, task completion, test execution, and archive readiness are out of scope.

## Findings

### Blocking

- None.

### Non-blocking

- design.md:13 登录批次可能短于 5 秒，建议补采批次前后的进程 CPU 时间差，避免漏掉登录开销。

## Verdict

VERDICT: APPROVE

---

# Plan Review — 2026-12-12 独立复审

> 本段是本轮独立审查结论；以上内容为历史记录，按原样保留。本次审查未运行负载测试、未修改生产配置、未实现或改动任何计划文件。

## Review Record

- Change: add-load-test-http-jvm
- Reviewer: Independent fresh-context Anvil reviewer（本轮复审会话；未参与该计划编写）
- Access: read-only；本文件是唯一写入。未改 proposal/design/test-plan/tasks，未实现脚本，未运行负载测试，未改生产配置。
- Reviewed plan: proposal.md、design.md、test-plan.md、.openspec.yaml（`skip_specs: true`，无 delta specs）。对照基线：`Pandora后端压力测试方案.md`；Anvil 规则：`openspec/schemas/anvil/schema.yaml`、`templates/review.md`、`templates/test-plan.md`。
- Context read: `tasks.md`（仅核对历史意见吸收与计划—任务一致性，不评判任务完成）；只读核对可执行性的源码/配置：`pandora_server/src/resources/application.yml`、`deploy/deploy-dev.sh`、`pandora_server/pom.xml`；并确认当前 worktree 无 `performance/` 目录。未运行负载测试或改生产配置。
- Workspace precondition: `git fetch --all --prune` 成功；HEAD `63b0a4f5` 与 `origin/test/backend-performance-plans` 一致，`origin/dev` 为 `bb6ae1ca`。审查基于该快照。
- Prior review disposition: 既有非阻塞建议（`design.md:13` 登录批次可能短于 5 秒，建议补采批次前后进程 CPU 时间差）已落入 `tasks.md:7` 的 1.3（“短登录批次补采前后进程 CPU 时间差”），视为已吸收到任务；但 `design.md:13` 仍只写每 5 秒采样，`test-plan.md:13` 也未写该补采口径，设计与断言范围未同步，见非阻塞项。既有 `VERDICT: APPROVE` 是历史结论，不是本轮结论。
- Invalidation scope: any semantic change to a requirement, scenario, design decision, scenario mapping, test/check locator, Assertion scope, or Coverage note. Recomputing a checkbox after checking unchanged assertions, or external run/log changes alone, does not invalidate this review.
- Scope limit: planning only. Implementation, task completion, test execution, and archive readiness are out of scope.

## Findings

### Blocking

- **`design.md:13`、`test-plan.md:8-13`、`tasks.md:5-7`：采集来源与检查定位没有落成可执行、可核对的机械检查。** `design.md:13` 只写“测试环境现有容器指标、JMX 和系统监控每 5 秒采样”，没有列出每个指标的具体 MBean/属性、容器/主机命令、实例范围、采样失败时的替代或缺失标记；`test-plan.md:8,12` 的 `performance/runtime.md::http`、`::jvm` 是计划创建 Markdown 文档的章节，不是现有测试或精确命令，且两行 `[ ]` 没有 Coverage note 说明尚未创建；这不符合 Anvil 对每行须为具体 test/check 或精确机械检查的要求（`openspec/schemas/anvil/schema.yaml:306-314`）。当前仓库的 management 只暴露 `health,info`（`pandora_server/src/resources/application.yml:82-90`），仓库内可见的部署脚本 `deploy/deploy-dev.sh:67-75` 启动应用容器时也没有 JMX 或 GC 日志参数，因此“现有 JMX/容器指标/系统监控”仍是未验证假设；尤其 5 秒轮询的 JMX 计数没有暂停事件时间戳，无法满足 `test-plan.md:13` 的“标出暂停与延迟重叠区间”，排队和超时的具体来源也未绑定；基线 `Pandora后端压力测试方案.md:16,62-63` 要求线程、CPU、堆、进程内存、GC 时序及降载后的积压/延迟对照，当前没有把这些要求绑定到具体来源。修正：在 design 增加“指标来源/属性/采样间隔/实例/缺失处理”表，明确 GC 事件时间戳采用 GC 日志、JFR 或 GC 通知并给出参数；在 test-plan 把每行改为可执行命令/脚本或写清 runtime.md 的具体核对步骤和输入，未创建时补 Coverage note；在 tasks 1.1 增加采集可用性预检和替代方案。
- **`design.md:5,14`、`test-plan.md:9,13`、`tasks.md:7,12`：缺少与 A/B 负载样本的连接键、分档和计时边界，无法把资源时序与接口延迟对齐。** `design.md:14` 对 A/B 交接只写了“模块 A 提供账号和会话约定”和“两组设施同步采集模块 A、B 的流量”，没有写模块 B 的通知/日志/混合场景脚本标签与运行窗口，也没有定义 10/30/50 与低/典型/高档的映射；`design.md:5` 只说统一运行编号、版本、数据基线、并发档和采样起止时间，没有 UTC/对时方式、采样时间戳来源，也没有标记每档开始、预热结束、降载时点和登录批次的起止；`test-plan.md:9,13` 的“接口 P95”“登录与混合窗口”因此没有可核对的事务/样本标签。基线 `Pandora后端压力测试方案.md:20-23,65` 要求四 change 共用运行编号、场景名、并发档、采样起止时间并统一压测工具/应用日志/数据库监控时间。修正：定义 A/B 交接清单（run ID、场景/事务标签、数据基线、档位时间表）和 10=低、30=典型、50=高；写明 UTC/时钟源、对时/偏移记录、每档开始/预热结束/降载/批次起止的采集方法；把这些字段加入 design、test-plan 断言范围和 tasks。
- **`design.md:5,18`、`tasks.md:5,12-13`：数据基线和运行清单未定义，分档资源证据不可复现。** 设计只说“使用...数据基线”和“各档恢复数据基线”，没有写员工/组织/任务/通知历史/日志量的目标值或分布、快照/恢复命令、每档恢复确认人；tasks 1.1 只“核查...”，2.2 只记录样本量/响应时间/吞吐/错误率，2.3 只“按运行编号整理脱敏证据”。基线 `Pandora后端压力测试方案.md:20-22,37,40` 要求模块 A 先确定目标数据量，记录代码提交、部署配置、机器规格、连接池配置、员工数、组织分布、任务量、通知历史量和日志量，并在各档之间恢复同一基线。没有这些，无法判断资源差异来自并发还是数据。修正：在 design 增加运行清单/数据基线小节，列出精确计数与分布、恢复/校验步骤、每档执行人，并记录 commit、部署配置、压测工具及配置、机器规格、实例数、堆/线程/池配置；在 tasks 1.1/2.2/2.3 增加产出和核对项。
- **`design.md:15`、`tasks.md:12-13`、`test-plan.md:9,13`：样本与报表定义不足以填写验收表。** 设计列了并发人数、样本数、平均、P95、RPS、错误率，但缺少基线 `Pandora后端压力测试方案.md:69` 的“有效采样时长”和“错误类型”，也没有 `:23` 的“整体 P95 从原始样本计算，避免平均各接口 P95”、错误率分母、样本剔除/分组合并、按实例聚合，以及原始记录保留/脱敏边界；tasks 2.3 的“异常及复测记录”没有字段。修正：定义报表模板字段（场景/接口、VU、有效采样时长（排除预热/夹具）、样本数、平均、P95 原始样本计算（分接口/整体，按实例合并）、吞吐、错误率分母、错误类型（HTTP 状态/业务码/超时/断言；合法 304 成功）、异常/复测），并明确原始记录、脱敏和归档位置；另注明登录批次按 10/30/50 个样本计算 P95 时接近最大值，不与 10 分钟稳态任务的 P95 直接横比。

### Non-blocking

- **`design.md:13`、`test-plan.md:13`：历史建议只在任务中吸收，设计与断言范围未同步。** `tasks.md:7` 已加入短登录批次前后进程 CPU 时间差，但 `design.md:13` 仍只描述每 5 秒采样，`test-plan.md:13` 只写“进程及主机 CPU”，没有写 CPU 时间差或批次前后补采。建议在 design 决策和 jvm 断言范围补一句，避免实现按 design 漏掉短批次。
- **`design.md:15`：304 成功和通知 300 ms 阈值属于模块 B 的验收口径，设施 B 只应把它们作为共享输入/参考。** 建议标注为跨 change 共享或移到模块 B 设计，避免本 change 的范围蔓延到通知业务断言。

## Verdict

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

1. **HTTP/JVM 对照需要按完整读取与提前 304 划分负载。**
   - 依据：`standard--conditional-read / 无变化提前返回且跳过完整读取`；实现为 `ConditionalReadGate` 和 `NotificationConditionalGetFilter`。任务/通知稳定命中会跳过列表查询、关联组装、排序分页及 JSON 序列化，认证、必要权限和修订检查仍占用请求处理资源。
   - 修改 `design.md` 的采样关联决策、`test-plan.md` 的 http/jvm 断言和 `tasks.md` 1.2/1.3：消费模块 A/B 的完整读取、稳定 304、变更后完整重算标签，按同一 run ID、角色、查询/分页、数据量和并发档关联 P95、线程/排队、CPU、堆/进程内存和 GC。分别列样本数和 200/304；原接口完整读取阈值继续适用，优化后的轮询指标单列实测。
   - 在参数清单记录条件请求占比、实际请求节奏、有效采样窗口及恢复触发；当前任务月视图为 15 秒轮询，通知前台每分钟、后台约 15 分钟，并有恢复立即检查。用这些实际节奏组装混合负载，保留集中登录和日志写入的独立计时。

2. **资源基线需包含服务端表示索引的冷/热状态。**
   - 依据：`ConditionalRepresentationIndex` 为单实例 1024 项有界 LRU；`NotificationConditionalGetFilter` 在完整重算后也可能因表示相同返回 304。
   - 在 `design.md`、`tasks.md` 1.1/2.1 的基线与采集清单加入访问实例、缓存查询集合及预热完成时刻。将冷启动/重启后的首轮与稳定窗口分开记录；与设施 A 对齐完整列表调用和修订 SQL，明确资源样本对应的是提前命中还是完整重算。线程和 JVM 指标继续从原计划明确的实际采集源读取。

## 任务状态核对

- 本 change 的 tasks 1.1～1.3、2.1～2.3 共 6 项仍待实施。当前已交付计划文档；performance/ 对应脚本、采集文档、试跑及分档证据尚未产生，保留现有未勾选状态。
- 主线 `optimize-app-polling-conditional-get` 已归档，12 项完成标记随本次同步保留；`task-tags-handover-notification-timing` 的 Android 真机复验 3.3 保持待办。
- test-plan 的勾选按具体检查与断言映射核对；本 change 尚待创建的 performance/ 检查保留未勾选。

## Verdict

VERDICT: REVISE

---

# 修订计划独立复审 — 2026-12-12

## Review Record

- Change: add-load-test-http-jvm
- Reviewer: 独立 Anvil 评审，未参与方案修订。
- Access: 只读，唯一写入为本评审记录。
- Reviewed plan: proposal.md、design.md、test-plan.md，交叉核对 tasks.md 和历次 review；无 delta specs。基线 origin/dev b4f32bfe。
- Invalidation scope: 需求、场景、设计、映射、检查定位、断言范围或 Coverage note 的语义变动使结论失效。仅重新核对未变动的勾选或外部运行结果不影响本结论。
- Scope limit: 仅评审计划。实现、任务完成标记、测试执行和归档就绪均在范围之外。

## Findings

### Blocking

- None.

### Non-blocking

- `design.md:25–31` 和 `test-plan.md:17–25` 补齐隔离测试采集源、短登录 CPU 差值、GC 暂停、独立机械检查与采集点数。建议把不同采样窗口的预期点数和复测字段加入 `performance/runtime.md`，便于运行时核对。

## Verdict

VERDICT: APPROVE

---

# 最新 HEAD 独立复审 — 2026-12-12（本轮）

## Review Record

- Change: add-load-test-http-jvm
- Reviewer: 当前会话的独立 Anvil 评审（fresh context；未参与该计划编写或修订；历史结论不作为本轮结论）
- Access: 只读；本文件是唯一写入。未改 proposal/design/test-plan/tasks/基线，未实现脚本，未运行负载，未改生产配置。
- Reviewed plan: proposal.md、design.md、test-plan.md；交叉核对 tasks.md；`.openspec.yaml` 为 `skip_specs: true`，无 delta specs。
- Snapshot: HEAD `937a7e6d324ef0f35e24f3388ece259f8c0408df`（LinSui-dev，2026-12-12）；`origin/test/backend-performance-plans` 同点；`origin/dev` 为 `03737f5caafb7126c0e087cfc0d0c7e779f4b601`。直接 `git -c http.proxy= fetch --all --prune` 成功。
- Baseline: `Pandora后端压力测试方案.md`。只读核对源码/配置：`pom.xml`、`application.yml`、`application-prod.yml`、`TaskConditionalGetMysqlTest.java`、`NotificationConditionalGetFilter.java`。
- Prior review disposition: 上轮的采集来源、JDK/JMX/GC 通路、A/B 对齐键、短登录 CPU 差、冷/稳/降载阶段和原始样本字段已落到 `design.md:25-31` 与 `test-plan.md:18-25`，本轮不重复旧意见；`pom.xml:17` 的 Java 17 支持 `-Xlog:gc*`。历史末尾的 `VERDICT: APPROVE` 不是本轮结论。
- Invalidation scope: 需求、场景、设计决策、映射、检查定位、Assertion scope 或 Coverage note 的语义变动使结论失效；仅重算未变断言或外部运行结果变化不影响本结论。
- Scope limit: 仅计划审查；实现、任务完成、测试执行和归档就绪不在范围。

## Findings

### Blocking

- None.

### Non-blocking

- `test-plan.md:18-21` 的 `bash performance/runtime.sh` 是计划交付，Coverage note 已注明待实现；请在同页把 `performance/runtime.md::http` 与 `performance/runtime.md::jvm` 旧文档行保留为说明而不是运行检查，避免后续把文档章节误记为已执行测试。preflight 应实际校验 `jcmd`/`jstat`（或本地 Attach）、`pidstat`、`vmstat`、`ss` 和目标 PID；缺少时按设计标 N/A。
- `design.md:27` 的 `同 run ID/实例/标签/角色/查询/并发档` 能支撑 SQL/JVM 关联的输入键；最终 `performance/report.md` 的关联列由模块 B 补齐（见 B change 的本轮意见）。本 change 的 `runtime.md` 应在每个窗口记录实际采样点数、采样失败、GC 日志起止和原始文件引用，非阻塞。
- `design.md:25` 已把 `-Xlog:gc*` 和 JMX GC 计数分开；请在报告中注明 GC 暂停取自日志事件时间戳、JMX 只作次数/累计时间，避免把 5 秒采样的 CollectionTime 当成单次暂停，非阻塞。

## Verdict

VERDICT: APPROVE

---

# DSH 复核及小修 — 2026-12-13（a97fbd9b）

## Review Record

- Change: add-load-test-http-jvm
- Reviewer: DSH 复核及小修（非独立 fresh-context；历史独立评审保留在上文；主代理另行复核签结论）
- 主代理验收：Codex 已逐份复核本轮计划、DSH 修正差异及相关接口/条件读取/任务重审源码；接受本轮修正，计划结论为 LGTM。四份 strict validate 和 git diff --check 通过；后续实施任务保持未勾选。
- Access: 只读核对计划与 dev 源码；仅修正小型文档遗漏并追加本段，未实现脚本、未执行压测/部署/CI、未改主规格。
- Reviewed plan: proposal.md、design.md、test-plan.md、tasks.md、.openspec.yaml（`skip_specs: true`，无 delta specs）。
- Snapshot: HEAD `a97fbd9b1e0d60c5a4fc53f67c6d00a9fc06b62e`；`origin/test/backend-performance-plans` 同点；`origin/dev` 为 `03737f5c`；`git -c http.proxy= -c https.proxy= fetch --all --prune` 成功。
- Baseline: `Pandora后端压力测试方案.md`。只读核对源码/配置：`pom.xml`、`application.yml`、`application-prod.yml`、`TaskConditionalGetMysqlTest.java`、`NotificationConditionalGetFilter.java`。
- Prior review disposition: 上轮 APPROVE；本轮把 `performance/runtime.md::http/jvm` 从运行检查改为说明，实际检查分别映射到 `runtime-preflight`、`http`、`jvm` 三条 `bash performance/runtime.sh`；`runtime.md` 补指标来源/单位，报告字段与模块 B 的 `performance/report.md` 表对齐。
- Invalidation scope: 需求、场景、设计决策、映射、检查定位、Assertion scope 或 Coverage note 的语义变动使结论失效；仅重算未变断言或外部运行结果变化不影响本结论。
- Scope limit: 仅计划审查；实现、任务完成、测试执行和归档就绪不在范围。

## Findings

### Blocking

- None.

### Non-blocking

- `ss`/`pidstat`/`vmstat`/`jcmd`/`jstat` 的可用性仍由 preflight 实测；缺失按 N/A 和原因记录。
- 5 秒采样的 JMX GC 只作次数/累计时间，单次暂停取 GC 日志事件时间戳，已写明。

## Verdict

VERDICT: APPROVE

---

# Plan Review — 2026-12-16 统一 JMeter 与 200 人按用户量扩档修订

## Review Record

- Change: add-load-test-http-jvm
- Reviewer: 独立 fresh-context Anvil reviewer（接续前 reviewer；仅审阅并追加本文件，未实现）。
- Access: 只读核对四份最新计划、总方案、performance/README.md 与现有 `runtime`/`mysql`/`auth-tasks`/`office` 实现；仅写入本 review.md。`git fetch --all --prune` 成功；分支 `test/backend-performance-200`（聚合 PR #142/#143），未改 `dev`。
- Reviewed plan: 最新 proposal.md、design.md、test-plan.md、tasks.md（作者 2026-12-16 21:27 收窄修订后）。
- Prior review disposition: 前轮 APPROVE 保留；本轮修订按最新方向收窄：`runtime/load.py` 原小 Locust 驱动迁为共用 JMeter 驱动并由 `mysql/traffic.py` 复用（保留 `Boundary`），既有业务 JMX 不重写；`load.sh` 单栈顺序执行，保留既有 mysql overlay 与 runtime compose、dev/prod profile、prod 池 30/dev 池 10 与既有采集；既有 10/30/50 证据保留，本轮新增 2 校准 + 200 正式（60/600），200 后降 10 人恢复 180 s；200 仅用于按用户量场景，推送队列/SQL/pool 按自身单位；明确 office 多并行 ThreadGroup 实际线程为各组 VU 之和，区分独立账号数与请求 worker，不强行大改；条件读取按实际键数（runtime 5×200=1000、auth prime 2×200=400）仅超容量才最小分组，不改生产容量；不建自定义四指标面板/转换器/录制回放平台，采用 JMeter 原生聚合/HTML 与现有 Markdown；RPS 按 `utc_ms` 完成时间还原 start，错误率真实统计，失败保留报告后返回非零；旧证据与原始 CSV/JTL 不可改，新增项未跑不勾选。
- Invalidation scope: 需求、设计决策、档位/基线/计量口径、检查定位或 Assertion scope 的语义变化使本结论失效；纯运行结果变化不影响计划结论。
- Scope limit: 仅计划审查；未实现、未执行压测、未改主规格。

## Findings

### Blocking

- None.

### Non-blocking

- None（实施时保持旧 `evidence/runtime/**` 与既有原始采集只读，迁移驱动不重写业务 JMX 即可）。

## Verdict

VERDICT: APPROVE

---

## 2026-12-17 总计划与容器生命周期修订

- 修订依据：用户确认四部分完整加载、JMeter Start 触发环境准备与结束清理、后端与 MySQL 容器共用、GUI 与 CLI 复用完整测试及采样参数。
- 变更范围：proposal.md、design.md、tasks.md、test-plan.md 中的入口、环境生命周期、全量覆盖及相应待办。替换原先加载时准备环境、分开打开业务计划和 GUI 探索版裁剪的描述。
- 历史记录：以上 APPROVE 对应各自注明的旧版计划和检查范围；本次语义修订后的计划状态为待复核。旧运行证据保留，新增交付核对项保持未勾选。


## 归档收尾（2026-12-20）

- PR #148 已合入 dev；本 change 的 13 项实施任务完成。
- 已依据统一 JMX、原有独立入口、最终报告及三次运行归档核对 test-plan 的检查与断言，同步勾选和过期进度说明。GUI 接线 15 项、业务链 11 项及登录任务 8 项的既有定向验证记录沿用。
- [最终报告](../2026-12-20-add-load-test-business-flows/performance-report.md) 已纳入 200 人混合业务补测，正式样本 310568 条、失败 387 条，全部阶段 375501 条；统计图及飞书报告口径已对齐。
- 正式阶段的连接池等待超时、HTTP 500/timeout 和传输失败保留在原始结果中；后续性能优化按对应优化 change 推进。
- 本次归档保留测试入口、脚本、原始证据、合并记录与报告；五份 change 均为 `skip_specs: true`。
