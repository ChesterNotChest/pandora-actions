# Plan Review

## Review Record

- Change: add-load-test-mysql-hikari
- Reviewer: Independent fresh-context Anvil reviewer (mysql_recheck)
- Access: read-only; this file is the only write
- Reviewed plan: proposal.md, design.md, test-plan.md (skip_specs: true, no delta specs). Baseline: Pandora后端压力测试方案.md 必需项。
- Invalidation scope: any semantic change to a requirement, scenario, design decision, scenario mapping, test/check locator, Assertion scope, or Coverage note. Recomputing a checkbox after checking unchanged assertions, or external run/log changes alone, does not invalidate this review.
- Scope limit: planning only. Implementation, task completion, test execution, and archive readiness are out of scope.

## Findings

### Blocking

- None.

### Non-blocking

- None.

## Verdict

VERDICT: APPROVE

---

# Plan Review — 2026-12-12 独立复审

## Review Record

- Change: add-load-test-mysql-hikari
- Reviewer: 独立、全新上下文的 Anvil 审查者，未参与本计划编写。
- Access: 只读走审，本文件为审查产物；审查期间未实施压测或修改环境配置。
- Reviewed plan: proposal.md、design.md、test-plan.md、.openspec.yaml，并核对 tasks.md 的范围与对应关系。基线为 `Pandora后端压力测试方案.md`。可执行性依据包括 application.yml、application-test.yml、application-prod.yml、application-dev.yml、pom.xml、deploy/init-ecs.sh、scripts/ci/runner_mysql_preflight.sh 和相关仓储查询。
- Historical review: 原记录为 APPROVE，阻塞与非阻塞项均为空；本次独立复查发现以下缺口。原记录保留，当前结论为 REVISE。
- Workspace precondition: 协调会话已成功执行直接连接的 `git -c http.proxy= fetch --all --prune`；初审快照为 `63b0a4f57a2fe4d685bb8396d7d657c8e9f7a61f`，当时 dev 为 `bb6ae1ca8e816a495be443405fc31d8603062f20`。最新同步影响见后文。
- Invalidation scope: 需求、场景、设计决策、映射、检查定位、Assertion scope 或 Coverage note 发生语义变化后需复审；核对未变断言后重新计算勾选，以及外部运行记录变化，保持原审查范围。
- Scope limit: 计划审查，实施完成情况另按实际产物核对。

## Findings

### Blocking

1. **MySQL 采集源尚未落实，当前部署关闭了 Performance Schema。**
   - `design.md:13` 依赖 Performance Schema 起止快照和 5 秒采样；`test-plan.md:9` 要求 SQL digest、锁等待、死锁、主机磁盘 I/O 和日志事务耗时。`tasks.md:5` 未核查开关、consumers 或 history 表。
   - `deploy/init-ecs.sh:138` 以 `--performance-schema=OFF` 启动 MySQL 8.4，`:41` 说明了 640 MB 容器约束；`scripts/ci/runner_mysql_preflight.sh:77-83` 核查 data_lock_waits/data_locks，尚未核查摘要和事务历史表。
   - history_long 是环形缓冲，5 秒采样间隔内可能覆盖历史；当前缺少容量、消费和溢出判定。事务历史表没有提供死锁计数，文件 I/O 与主机磁盘 I/O 也需分别确定来源。
   - 修正：在 tasks 1.1 核查 `@@performance_schema`、setup_consumers/setup_instruments、具体 SELECT 权限、语句/事务 history_long 容量和 `@@max_connections`。在独立测试环境明确开启方案及内存/重启影响，或明确慢日志、应用计时等替代来源与缺失项。事务耗时应选用能覆盖窗口的缓冲/消费频率或聚合源，并定义覆盖丢失的识别方式；死锁明确采用 `Innodb_deadlocks`/`SHOW ENGINE INNODB STATUS` 等实际来源，主机磁盘 I/O 明确采用系统采集来源。

2. **HikariCP 指标通道未接线。**
   - `design.md:13` 称“现有连接池监控”，`test-plan.md:13` 要求 active、idle、pending、获取耗时与超时；`tasks.md:7` 尚未安排采集通道。
   - application.yml:82-90 暴露 health/info；test、prod 配置只设置池参数，未启用 metrics 暴露、register-mbeans 或 HikariPoolMXBean 读取。pom.xml 存在 Actuator 依赖，仍需落实指标访问配置。
   - 修正：在独立性能测试配置中选择受控的 metrics 或 Hikari JMX，列出 `hikaricp.connections.active/idle/pending/acquire/timeout/max` 等实际名称、读取命令、间隔和访问控制，并在正式运行前验证样本。若选择其他来源，同样给出精确定位与样本。保留生产配置现状。

3. **数据基线和目标连接配置未定义。**
   - `design.md:5,14,19` 提到共用与恢复数据基线，但未定义数据内容、准备/恢复/验证步骤；tasks 2.1 也未安排基线核对。总方案:20,22,37 要求统一运行编号、合成账号/角色、员工与组织分布、任务/通知/日志量、部署配置和机器规格。
   - application-test 池上限 5、min 1；prod 上限 30、min 5、timeout 5000 ms；dev 上限 10、min 2、timeout 10000 ms。ECS 初始化还设置 MySQL max_connections=50。应明确本轮目标配置，并在每档记录实际值。
   - 修正：增加基线清单，包含 commit、profile、数据库实例/版本/配置、max_connections、Hikari max/min/timeout/pool name、机器规格、账号/角色/组织、三类数据数量与夹具标识、重置/验证步骤；四份计划引用同一基线。选定测试配置，在独立测试环境覆盖所需参数，并在报告标明所测配置。

4. **执行阶段到 SQL 的映射及异常判据缺失。**
   - 总方案:22,60 要求依次执行任务筛选、通知、日志写入，再执行混合负载；当前 `design.md:14` 和 `test-plan.md:9` 未引用输入脚本/线程组和阶段边界，混合窗口内无法归因 SQL 摘要。
   - 应显式对接 `add-load-test-auth-tasks/test-plan.md` 的 task-list 与 `add-load-test-notifications-journals/test-plan.md` 的 notifications/journal/mixed；当前“接近上限”“持续等待”等还缺持续时间与输出判据。EXPLAIN 也需要可执行语句及参数，digest 占位文本不足以直接执行。
   - 修正：按 run ID 定义阶段、档位、脚本/线程组、起止时间及 digest 到场景的映射，写明快照和差值 SQL、语句参数来源。定义参考判据及连续窗口，例如耗时前 N 摘要、每次扫描行、锁等待增量、死锁增量、active/max 比例、pending 持续时间和 timeout 增量，并交付查询成本/写入竞争/存储延迟的定位结论。待定阈值标明参考性质，部分覆盖写入 Coverage note。

5. **时钟关联、样本和百分位口径缺失。**
   - `design.md:5` 与 `test-plan.md:9,13` 未给出时钟源、时区、对时偏移以及 Performance Schema TIMER_START/TIMER_END 到墙上时间的映射；总方案:65 要求关联压测工具、应用和数据库采样时间，并标记分档、预热结束和降载。
   - `design.md:15,19` 未定义有效样本、P95 算法、预热/夹具剔除、缺失样本和按实例聚合；总方案:23 要求整体 P95 从原始样本计算。
   - 修正：定义时区/对时/偏移、数据库快照时刻和相对计时锚点、JMeter/应用时间戳及阶段边界。按场景/档位报告请求数、有效样本数、平均、原始样本 P95 与整体合并口径；DB/pool 记录预期采样数量（10 分钟、每 5 秒约 120 次）、缺失处理和实例聚合。

6. **分档 SQL/pool 结果表、责任及检查步骤未落实。**
   - proposal.md:9 承诺分档结果表，design.md:9 指定 performance/database.md；tasks 2.2 主要记录接口指标，2.3 未列设施 A 的表字段、单位、缺失标记和异常/正常范围结论。
   - test-plan 的 performance/database.md::mysql/pool 仍指向待创建的文档章节，需补具体核对步骤/SQL或脚本定位，并注明待创建状态。
   - 修正：在 tasks 安排结果模板与交付，明确 run ID、档位、场景/检查、阶段/窗口、样本数、digest/语句、次数、总/平均/P95 耗时及单位、扫描/返回行、锁等待/死锁/文件 I/O、pool 各指标/上限、基线/阈值、状态、缺失原因和结论。将实际 SQL/脚本或精确核对步骤映射到 test-plan，并把同 run ID 的证据交付模块 B。

### Non-blocking

- design.md:15 复制了登录 2 s、任务 1 s、通知 300 ms、日志 1 s 和错误率目标。总方案:23 由模块 B 汇总接口报告；设施 A 应把这些作为同窗口关联输入，验收集中于 SQL/pool 数据及定位依据。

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

1. **SQL/连接池采集需要识别提前 304 及修订元数据的读写。**
   - 依据：`ConditionalReadGate.vector`、`ConditionalReadRevisions.snapshot`、`ConditionalReadRevisions.Pending.beforeCommit` 和 `NotificationConditionalGetFilter.doFilterInternal`。稳定命中先完成认证/必要权限并读取 `conditional_read_revision`，随后跳过任务或通知的完整列表查询；实际业务写入在同事务内推进相关 scope，同事务同 scope 合并递增。
   - 修改 `design.md` 的来源与关联表、`test-plan.md` 的 mysql/pool 断言，以及 `tasks.md` 1.2/1.3：对接 A/B 的普通 200、稳定 304 和失效后重算标签，分别统计完整列表/关联 SQL、认证/权限 SQL、修订 SELECT/UPDATE 及连接获取/等待。稳定命中组应能直接核对列表查询次数下降；事务耗时包含修订更新。报告同时记录接口请求数和各类 SQL 数量。
   - 当前修订 scope 为共享的 tasks、notifications、authorization。其他资源上的同 scope 提交也可能触发完整重算；返回表示相同时响应仍可为 304。纯无变化组保持相关写入冻结，混合组记录实际提交及窗口，分开分析稳定命中和失效重算，并观察修订行的锁等待/事务耗时。

2. **缓存预热与数据注入步骤需要对齐最新实现。**
   - 依据：`ConditionalRepresentationIndex` 为单实例 1024 项有界索引；索引缺失、重启、淘汰或修订失效时重新走完整表示计算。HTTP 304 既可能来自提前命中，也可能来自完整计算后的相同正文。
   - 在 `design.md`、`tasks.md` 1.1/2.1 和对接清单中记录实例数、访问路由、账号/查询/分页集合、预热结束及冷/热状态；将首次建立、稳定命中、失效后重算与 DB 采样关联。
   - 基线 seed/reset 在采样窗外完成，随后重新建立服务端表示和客户端 ETag；采样窗内通知注入、任务/人员/权限及读态变化通过既有业务路径触发对应修订。使用现有 V67 迁移后的测试库，预检确认 `conditional_read_revision` 三个 scope 存在。沿用原定独立环境与数据规模。

## 任务状态核对

- 本 change 的 tasks 1.1～1.3、2.1～2.3 共 6 项仍待实施。当前已交付计划文档；performance/ 对应脚本、采集文档、试跑及分档证据尚未产生，保留现有未勾选状态。
- 主线 `optimize-app-polling-conditional-get` 已归档，12 项完成标记随本次同步保留；`task-tags-handover-notification-timing` 的 Android 真机复验 3.3 保持待办。
- test-plan 的勾选按具体检查与断言映射核对；本 change 尚待创建的 performance/ 检查保留未勾选。

## Verdict

VERDICT: REVISE

---

# 修订计划独立复审 — 2026-12-12

## Review Record

- Change: add-load-test-mysql-hikari
- Reviewer: 独立 Anvil 评审，未参与方案修订。
- Access: 只读，唯一写入为本评审记录。
- Reviewed plan: proposal.md、design.md、test-plan.md，交叉核对 tasks.md 和历次 review；无 delta specs。基线 origin/dev b4f32bfe。
- Invalidation scope: 需求、场景、设计、映射、检查定位、断言范围或 Coverage note 的语义变动使结论失效。仅重新核对未变动的勾选或外部运行结果不影响本结论。
- Scope limit: 仅评审计划。实现、任务完成标记、测试执行和归档就绪均在范围之外。

## Findings

### Blocking

- `design.md:25–31`、`test-plan.md:17–25` 虽新增原始语句 P95 来源，但预检仅启用 digest 和事务 history，未启用/验证 `events_statements_history_long` 消费者、语句计时及缓冲容纳能力，也无 P_S 相对计时映射到 UTC 采样窗的方法。将语句/事务消费配置及两者容量预检、窗口采集边界与丢失识别写入机械检查，并在 Assertion scope 绑定指标与判定。

### Non-blocking

- Hikari 指标输入、active/max、超时和获取耗时增量，以及 SQL 分类已明确。

## Verdict

VERDICT: REVISE


---

# 阻塞项修订后的独立复审 — 2026-12-12

## Review Record

- Change: add-load-test-mysql-hikari
- Reviewer: 独立 Anvil 评审，未参与方案修订。
- Access: 只读，唯一写入为本评审记录。
- Reviewed plan: proposal.md、design.md、test-plan.md，交叉核对 tasks.md 与前一轮阻塞项；无 delta specs。基线 origin/dev b4f32bfe。
- Invalidation scope: 需求、场景、设计、映射、检查定位、断言范围或 Coverage note 的语义变动使结论失效。
- Scope limit: 仅评审计划。实现、任务状态、测试执行和归档就绪均在范围之外。
- Resolved: `design.md:25–31` 与 `test-plan.md:21–25` 补齐语句和事务消费者及计时配置、历史容量预检、UTC 边界标记与缺失处理，明确用窗口内原始语句计算 P95。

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

- Change: add-load-test-mysql-hikari
- Reviewer: 当前会话的独立 Anvil 评审（fresh context；未参与该计划编写或修订；历史结论不作为本轮结论）
- Access: 只读；本文件是唯一写入。未改 proposal/design/test-plan/tasks/基线，未实现脚本，未运行负载，未改生产配置。
- Reviewed plan: proposal.md、design.md、test-plan.md；交叉核对 tasks.md；`.openspec.yaml` 为 `skip_specs: true`，无 delta specs。
- Snapshot: HEAD `937a7e6d324ef0f35e24f3388ece259f8c0408df`（LinSui-dev，2026-12-12）；`origin/test/backend-performance-plans` 同点；`origin/dev` 为 `03737f5caafb7126c0e087cfc0d0c7e779f4b601`。直接 `git -c http.proxy= fetch --all --prune` 成功。
- Baseline: `Pandora后端压力测试方案.md`。只读核对源码/配置：`V67__conditional_read_revisions.sql`、`application.yml`、`application-prod.yml`、`application-test.yml`、`deploy/init-ecs.sh`、`TaskRepository.java`、`TaskConditionalGetMysqlTest.java`。
- Prior review disposition: 上轮的 Performance Schema 开关/消费者、statement 与 transaction history 容量、相对计时锚定、SQL 窗口 P95、Hikari 指标和 active/max 口径已落到 `design.md:25-31` 与 `test-plan.md:21-25`，本轮不重复旧意见。`V67__conditional_read_revisions.sql` 确有三个 scope；`deploy/init-ecs.sh:138` 的 `--performance-schema=OFF` 是既有部署，计划已明确另设测试 MySQL 以 `ON` 启动；`application-prod.yml:19-23` 的池上限 30 和 `application-test.yml:17-20` 的 5 均作为实际配置记录，不把生产配置改名。历史末尾的 `VERDICT: APPROVE` 不是本轮结论。
- Invalidation scope: 需求、场景、设计决策、映射、检查定位、Assertion scope 或 Coverage note 的语义变动使结论失效；仅重算未变断言或外部运行结果变化不影响本结论。
- Scope limit: 仅计划审查；实现、任务完成、测试执行和归档就绪不在范围。

## Findings

### Blocking

- None.

### Non-blocking

- `design.md:27` 只写“从仅环回开放的测试 Actuator metrics 读取”，当前 `application.yml:82-90` 实际只暴露 `health,info`。建议在测试启动参数/采集脚本中写明 `management.endpoints.web.exposure.include` 的测试值、`/actuator/metrics/hikaricp.connections.*` 的精确路径和回环访问方式，并保留 `pool` 标签与 `acquire` 的 SUM/COUNT 单位；这是指标来源的可执行性补充，非阻塞。
- `design.md:27-31` 的 `events_statements_summary_by_digest` 会混入 `performance_schema`、健康检查和测试夹具 SQL；建议按 `OBJECT_SCHEMA`（及必要的 digest 白/黑名单）限定测试库，并在计算窗口 SQL P95 时排除唯一标记、preflight 和采集自身语句。当前“按隔离的单项标签窗口匹配”仍可执行，故列为非阻塞。
- `design.md:27` 已把 `data_lock_waits` 与 `Innodb_deadlocks` 分开，但前者是当前等待表、后者是累计计数；建议在报告中分别标注“持续等待点/窗口增量”的采集时刻和丢失条件，避免把一次采样当成整个窗口，非阻塞。

## Verdict

VERDICT: APPROVE

---

# DSH 复核及小修 — 2026-12-13（a97fbd9b）

## Review Record

- Change: add-load-test-mysql-hikari
- Reviewer: DSH 复核及小修（非独立 fresh-context；历史独立评审保留在上文；主代理另行复核签结论）
- 主代理验收：Codex 已逐份复核本轮计划、DSH 修正差异及相关接口/条件读取/任务重审源码；接受本轮修正，计划结论为 LGTM。四份 strict validate 和 git diff --check 通过；后续实施任务保持未勾选。
- Access: 只读核对计划与 dev 源码；仅修正小型文档遗漏并追加本段，未实现脚本、未执行压测/部署/CI、未改主规格。
- Reviewed plan: proposal.md、design.md、test-plan.md、tasks.md、.openspec.yaml（`skip_specs: true`，无 delta specs）。
- Snapshot: HEAD `a97fbd9b1e0d60c5a4fc53f67c6d00a9fc06b62e`；`origin/test/backend-performance-plans` 同点；`origin/dev` 为 `03737f5c`；`git -c http.proxy= -c https.proxy= fetch --all --prune` 成功。
- Baseline: `Pandora后端压力测试方案.md`。只读核对源码/配置：`V67__conditional_read_revisions.sql`、`application.yml`、`application-prod.yml`、`application-test.yml`、`deploy/init-ecs.sh`、`TaskRepository.java`、`TaskConditionalGetMysqlTest.java`。
- Prior review disposition: 上轮 APPROVE；本轮补齐 Hikari `max` 到采集源与报告列，SQL 输出改为 digest/类型、窗口 P95、锁等待采样、死锁窗口增量，与模块 B 的 `performance/report.md` 表对齐；把 `performance/database.md::mysql/pool` 明确为交付文档章节，实际机械检查分别保留 `bash performance/database.sh` 的 preflight/mysql/pool 三项。
- Invalidation scope: 需求、场景、设计决策、映射、检查定位、Assertion scope 或 Coverage note 的语义变动使结论失效；仅重算未变断言或外部运行结果变化不影响本结论。
- Scope limit: 仅计划审查；实现、任务完成、测试执行和归档就绪不在范围。

## Findings

### Blocking

- None.

### Non-blocking

- `management.server.port` 的具体值留给运行清单；测试启动参数、精确 metrics 路径与回环绑定已写明。
- `data_lock_waits` 采样点与死锁窗口增量已分列；执行时记录漏采和 N/A 条件。

## Verdict

VERDICT: APPROVE

---

# 实施与实测记录 — 2026-12-14（DSH）

## 交付

- 采集入口：`performance/database.sh build|calibrate|measure|mysql-preflight|mysql|pool|publish|render`。
- 采集与后处理：`performance/mysql/`，报告 `performance/database.md`，原始证据 `performance/evidence/database/`。
- 代码冻结提交（正式采集）：`606d2596bb4b9454992e2514a4c8ac25cebaeb97`；2 人校准采集工具提交：`5df3a14a8d3634e975f9bd5b63bec3dd88cf7fca`。两 run 的 `version.txt` 保留各自真实工具提交，未互相改写。
- 被测服务：`server-1.0.0.jar` SHA256 `d39e2d57eb88d2d6d62aa2e4bebf317c7a8cab84b312aa3cb6881808f28b2d04`，服务源码 tree `28dfdfc6c8867ad1de9cb4a362a223b59559aec8`；校准与正式一致，已写入两 run 的 `service.txt`，`publish`/`render` 校验该两项而非工具 commit。

## 真实运行

- 校准：`20261213t181547z`（2 人）。
- 正式：`20261213t191126z`（10/30/50 人，每档预热 60 s、mixed 600 s；仅 50 档 recovery 180 s）。
- MySQL 8.4.10，`performance_schema=ON`，语句/事务 history_long 容量 200000/50000；五个 consumer 在最终 mysqld 启动参数中启用。
- probe 镜像：Ubuntu 22.04 + OpenJDK 17.0.21.1 + sysstat 12.5.2；load 镜像：Python 3.12 + locust 2.37.14/pymysql 1.1.2。未伪造官方 maven tag。

## 机械检查

- `bash performance/database.sh mysql-preflight`、`mysql`、`pool` 在 2/10/30/50 四档均返回 0；正式三档各 120 个 5 s pool 点。
- 正式业务窗口峰值（不把 seed/migration/probe 计入）：10 档 5383 条/s、148 事务/s；30 档 10037、238；50 档 18871、347。200000 容量在 50 档需 188710，通过并留余量。
- 正式 50 档：warm 300 请求、P95 65.6 ms；mixed 3050 请求、P95 107.5 ms、错误 0%、RPS 5.08、SQL 96488 次；pool active 峰值 1、pending 0、timeout 0、死锁增量 0。10/30 档同口径错误率均为 0%。
- 报告已按 `window + label + role + page + mode` 列出请求数、均值、P95、RPS、错误率；SQL 仍按窗口关联，未把共享 SQL 强归给单个标签。
- “执行计划”改为只按 `cold/stable/mixed/mutation/invalidated` 窗口差值排序，并过滤 COMMIT/SET；seed/probe/warm 的 fixture INSERT 不再进入 top 5。

## 修复记录

- MySQL 8.4 无 `Innodb_deadlocks`，改用 `information_schema.INNODB_METRICS.lock_deadlocks`；history_long 使用 `CURRENT_SCHEMA`。
- 消费者改为 mysqld 启动参数，避免 entrypoint 临时实例重启丢失。
- iostat 按真实 `-t` 的 `MM/DD/YY HH:MM:SS` 独立行 + Device 表头解析；不再使用手造“时间戳与设备同行”格式。
- Actuator 计数 `0.0/30.0` 统一 `int(float(...))`；active/max 取同一 tick。
- 事务按 `EVENT_ID..END_EVENT_ID` 区间关联，嵌套事件仅回退；关联缺失标 N/A。
- publish 直接返回，render 直接读已发布 runs；network 基线只比较 server/management 端口监听。
- sample 收到 stop 后再读一次 history，补最后 5 s。
- 调试 run `20261213t180726z`（消费者未持久）和 `20261213t184130z`（50000 容量/尾部缺样）保留本机，不发布。

## 结论

实现与实测均完成，6 项 tasks 与 test-plan 三条机械检查按实测勾选；主代理已完成交付核对，PR 待审。

# 主代理交付核对 — 2026-12-14

- 已逐项核对采集、窗口归属、SQL/事务关联、Hikari 指标、iostat 解析及报告来源；修复后的四档证据通过 mysql-preflight、mysql、pool。
- 本次独立复跑 31 项单元测试全部通过；整理前后全部原始采集证据逐文件一致。
- 四个能力提交已基于当前 dev，作者与选取的原提交时刻保留，业务代码与线上配置保持原有范围。
- 交付 PR #142 待审；本 change 保留 active，后续与其他性能测试计划一起处置。

---

# Plan Review — 2026-12-16 统一 JMeter 与 200 人按用户量扩档修订

## Review Record

- Change: add-load-test-mysql-hikari
- Reviewer: 独立 fresh-context Anvil reviewer（接续前 reviewer；仅审阅并追加本文件，未实现）。
- Access: 只读核对四份最新计划、总方案、performance/README.md 与现有 `mysql`/`runtime`/`auth-tasks`/`office` 实现及 `application-{dev,prod}.yml`；仅写入本 review.md。`git fetch --all --prune` 成功；分支 `test/backend-performance-200`（聚合 PR #142/#143），未改 `dev`。
- Reviewed plan: 最新 proposal.md、design.md、test-plan.md、tasks.md（作者 2026-12-16 21:27 收窄修订后）。
- Prior review disposition: 既有实现与实测事实保留；本轮修订按最新方向收窄：`mysql/traffic.py` 复用 `runtime/load.py` 迁出的共用 JMeter 驱动替换 Locust，保留 `Boundary` 锚定与 drift 复核；保留既有 `mysql/compose.yaml` overlay、runtime compose、dev/prod profile、prod 池 30/dev 池 10、performance_schema/consumers/history_long、management 端点与既有采集及 N/A 缺口，不合并删除 overlay、不改池配置；既有 10/30/50 证据保留，本轮新增 2 校准 + 200 正式（60/600），200 后降 10 人恢复观察 180 s；200 用户仅用于按用户量场景，SQL/锁/连接池/触发量按自身单位不机械套 200；条件读取按实际键数（runtime 5×200=1000、auth prime 2×200=400）仅超容量才最小分组，不改生产容量；不建自定义四指标面板/转换器/录制回放平台，采用 JMeter 原生聚合/HTML 与现有 Markdown 保留 MySQL/SQL 与 Hikari 观测；短批 RPS 按 `utc_ms` 完成时间还原 start，错误率按真实失败计数，失败保留报告后返回非零；旧 `20261213` 证据与原始 CSV/JTL 不可改，新增项未跑不勾选。
- Invalidation scope: 需求、设计决策、档位/基线/计量口径、检查定位或 Assertion scope 的语义变化使本结论失效；纯运行结果变化不影响计划结论。
- Scope limit: 仅计划审查；未实现、未执行压测、未改主规格。

## Findings

### Blocking

- None.

### Non-blocking

- None（实施时沿用现有采集校验与 N/A 原因，原证据只读即可）。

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
