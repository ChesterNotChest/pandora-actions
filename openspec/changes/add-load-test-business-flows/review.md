# Plan Review

## Review Record

- Change: add-load-test-business-flows
- Reviewer: Independent fresh-context Anvil reviewer (pr151_plan_review)
- Access: read-only. This file is the only write.
- Reviewed plan: proposal.md, design.md, test-plan.md, and .openspec.yaml (`skip_specs: true`, no delta specs). Read the relevant task, journal, and customer backend contracts for feasibility. The shared GUI source is a documented integration prerequisite, with its source SHA pending from the integrator.
- Invalidation scope: any semantic change to a requirement, scenario, design decision, scenario mapping, test/check locator, Assertion scope, or Coverage note. Recomputing a checkbox after checking unchanged assertions, or external run/log changes alone, does not invalidate this review.
- Scope limit: planning only. Implementation, task completion, test execution, and archive readiness are out of scope.

## Findings

### Blocking

- None.

### Non-blocking

- None.

## Verdict

VERDICT: APPROVE

# 计划复审 — 2026-12-17

## Review Record

- Change: `add-load-test-business-flows`
- 被审提交：`c48df353d877b7701c7dce86c12a4f07cea60410`
- 审查者：独立 DSH 审阅者；父代理复核了现有夹具入口和任务请求合同。
- 审查范围：六份计划文件、当前测试环境接线、相关业务接口与正式规格。本分支已吸收该计划以统一管理，实施仍待本轮修改关闭。

## Findings

### Blocking

1. **日志账号容量与共用环境的接线方案尚未落实。** `design.md` 要求 50 线程默认使用 550 个日志账号，现有 `performance/gui/env_control.py::seed_fixture` 则固定种入 200 个业务用户，另有创始人和读取探针。请明确独立 `business-flows.jmx` 如何复用既有一后端、一 MySQL 的容器生命周期与端口/profile，以及日志账号如何追加或参数化、如何更新 manifest/baseline 和派生 ID、如何保持其他四类场景的账号及数据含义。可保留独立场景入口；设计需给出具体复用入口、文件/方法和容量计算接线，避免执行时再临时设计第二套环境。

### Non-blocking

1. **关键接口和必需输入需要写实。** 在设计和任务中明确 `POST /api/tasks` 的 `assigneeUserIds` 至少一个、普通员工的有效部门前提；任务修改为 `PUT /api/tasks/{id}`，审核/验收通过走 `POST /api/tasks/{id}/review` 的 `ACCEPT`，申请验收走 `POST /api/tasks/{id}/terminate`。日志链明确 `PUT /api/journals/daily` 的当天新键、同键修改和按 ID 回读；客户链明确列表与详情接口及有效授权。保留人工审核夹具和每轮独立任务，按现有接口编排。

## Verdict

VERDICT: REVISE

## PR #153 实施走审（2026-12-17）

- 被审实现：`031551d4`、`cd26f3ce`；合入目标为 `test/backend-performance-200`。
- 独立 DSH 已核对运行器、JMX、六条业务链、日志专用账号池、共享环境接线、日历实际录制及整链/步骤指标；父代理复核了关键调用链和提交差异。
- 原计划复审的共享夹具与接口接线意见已落实：日志池接入 `seed_fixture`，默认 10/30/50 档容量为 110/330/550；任务、日志、客户接口及审核验收流转均沿用现行业务合同。
- 已清理两份过时根目录交接便条；实际执行入口与操作说明保留在 `performance/business-flows/README.md`。提交钩子的规范引用统一为 `AGENTS.md`，原实现提交的作者、作者时间及提交时间保持原样。
- DSH 与父代理实际运行现有 `test_business_flows.py` 8 项、`test_env_control.py` 12 项，全部通过；已核对仓库内六条链的单次路径证据及日历录制清单。
- 正式 10/30/50 分档采样由任务 3.1 继续推进，本 change 保持 active。
- 实施结论：LGTM。

# 本轮计划复审（fresh-context，当前工作区 plan diff）

## Review Record

- Change: add-load-test-business-flows
- Reviewer: Independent fresh-context DSH reviewer（本轮仅审计划）
- Access: read-only；仅追加写入本 `review.md`。
- Reviewed plan: 当前工作区的 `proposal.md`、`design.md`、`test-plan.md`，以及 `.openspec.yaml`（`skip_specs: true`，无 delta specs）。未评审实现、任务完成度、测试执行结果或归档就绪度。
- Read-only context checked: `performance/gui/完整性能测试.jmx`、`performance/gui/prepare-tier.bsh`、`performance/gui/env_control.py`、`performance/business-flows/flow.groovy`、`fixture.py`、`checks.py`、`validate.py`、`run.py`，以及 `AuthSessionOperations.issue` 的会话语义。未执行 5×660 秒真实压测，未修改代码、任务或脚本。
- 已核对事实: 现有 runtime/通知组 JTL 配置含 `<subresults>true</subresults>`；现有 `flow.groovy` 已有 `waitForAllThreads` 和共享 `run_start` 语义；`AuthSessionOperations.issue` 每次新增独立会话，不吊销同用户旧会话；原夹具为 20 个部门、20 个 `head`、180 个 `employee`，200 档按模映射存在复用；日志键按窗口 60 秒桶计数，60/600 窗口在 60 秒创建间隔下可相容，但计划未把跨窗口冷却和桶映射纳入混合检查。
- Invalidation scope: any semantic change to a requirement, scenario, design decision, scenario mapping, test/check locator, Assertion scope, or Coverage note. Recomputing a checkbox after checking unchanged assertions, or external run/log changes alone, does not invalidate this review.
- Scope limit: planning only. Implementation, task completion, test execution, and archive readiness are out of scope.

## Findings

### Blocking

1. **缺少“所有目标 VU 就绪后共同窗口”的混合模式约束。** `design.md:29` 只写明先由 `GenericController` 执行一次 `session-setup`，再分别进入 60 秒和 600 秒两个 `RunTime` 控制器；`proposal.md:9,13`、`test-plan.md:34` 也未要求公共屏障或共享窗口起点。JMeter 的 `RunTime` 是在各线程进入控制器时独立计时的，不会等待同组其他线程完成初始化。200 档下每个 VU 还要在主/审核会话之外准备日志键账号（全档最多 2200 个独立日志账号），各线程登录和准备耗时差异会使早完成的线程先进入预热甚至正式采样，而晚完成的线程仍在 `session-setup`；日志跨 warmup/sample 的 60 秒冷却、桶归属和 JTL 窗口分类也会随之错位。这直接违反本轮“会话阶段在 RunTime 外且所有目标 VU 就绪后共同窗口”的要求。
   - Required correction: 在设计中明确要求 `session-setup` 完成所有目标 VU 的主会话、审核会话和所需日志键账号准备后，通过公共屏障/共享就绪计数放行，再进入预热 `RunTime`；由 `props` 共享统一的 `run_start`/`warmup_end`（而不是各线程各自进入 `RunTime` 的时间）作为两个阶段和日志 60 秒桶、跨窗口冷却及证据窗口的唯一时钟。并在 `test-plan.md:34` 的 `check_mixed_native` 断言中增加机械校验：所有目标线程在共享窗口开始前完成准备，预热/正式 JTL 的样本时间不早于对应公共窗口，200 档不存在部分线程热身/采样而其他线程仍在初始化的现象。

### Non-blocking

1. **原生子结果/聚合口径需要写实。** `design.md:29` 承诺 `stepSample` 路径把步骤作为本轮整链样本的子结果，并称 GUI 原生监听/聚合会实时跳变且 JTL 保存子结果。JMeter 只有在 JSR223 采样器内对当前 `SampleResult` 调用 `addSubResult` 且新 JTL 的 `saveConfig.subresults=true` 时才会把步骤子结果写入 JTL；GUI 的 Summary/Aggregate 监听器不能直接当作“整链与步骤分开、互不双计”的独立统计来源。当前计划依赖“沿用 runtime 组的分阶段 JTL 结构”隐含该配置，且未明确 GUI 原生聚合与 `checks.py` 解析 JTL 的职责边界。
   - Suggested correction: 在 `design.md:29` 明确两个新增阶段 JTL 都必须保留 `subresults=true`，步骤子结果需设置正确标签、时间戳和起止时间；明确整链/步骤分开吞吐与错误率只由 `check_mixed_native` 按 JTL 标签前缀计算，GUI 原生聚合只用于观察顶层整链样本跳变，不能把原生聚合总数直接当作无重复吞吐。

2. **日志键桶与跨 warmup 冷却缺少计划级机械断言。** `design.md:27` 的“(window, thread, iteration) 按 60 秒桶取键”与 60 秒创建间隔本身相容，但 `test-plan.md:21,34` 只断言了限速、键隔离和容量，未断言实际使用的键迭代号对应该窗口内经过的 60 秒桶、跳过桶后不复用旧键，以及 warmup 末尾创建到 sample 首个创建仍满足 60 秒冷却。另需在设计中写清：混合模式调用现有 `handleJournal` 时传入的 `iteration` 必须是窗口桶号而不是 VU 轮次序号（现有 `flow.groovy:575` 会核对键迭代号与入参一致），VU 轮次序号仅用于任务命名等独立编号。
   - Suggested correction: 在 `test-plan.md:34` 或 `checks.py::check_journal_keys` 的混合断言中补充键迭代号与窗口经过时间桶一致、跨 warmup/sample 冷却和未用桶不被后续误用的机械检查；在 `design.md:27` 明确 `handleJournal` 的键迭代参数与 VU 轮次参数分离。

3. **部分 test-plan locator 仍不是具体测试名。** `test-plan.md:42` 以 `performance/business-flows/test_business_flows.py` 文件整体作为 Test/check 行，未列出具体测试函数名或精确机械命令；同行的 `run_single` 和 `test_env_control.py` 也不够具体。
   - Suggested correction: 将这三项替换为现有/计划中的具体测试函数名或精确 CLI 检查命令，避免执行阶段无法逐项映射。

## Verdict

VERDICT: REVISE

## 混合候选操作计划复核（2026-12-18，父代理）

- 本轮复核当前 `proposal.md`、`design.md`、`test-plan.md` 及既有原生 JMeter 入口、业务回放与夹具实现。
- 全部目标 VU 完成会话准备后使用同一组 `run_start/warmup_end/formal_end`，已关闭线程初始化错位导致的窗口问题；等待支持中断。
- 每轮输出一个顶层业务链样本，步骤以子结果保留。已对照本机 JMeter 5.6.3 的 `CSVSaveService` 实现核对 CSV 子结果保存路径；分阶段 JTL 按标签前缀区分整链与步骤，统计分别汇总。
- 日志键按阶段内 60 秒桶取用，跨阶段继续遵守创建间隔，冷却期间执行其他候选操作。10/30/50/100/200 档位、2200 键容量、既有总计划内容保留和具体测试定位均已有实施位置。
- 后续由 DSH 实现，父代理走审代码及运行结果。

VERDICT: APPROVE

## 混合压测实施走审（2026-12-18，父代理）

- 核对六条操作候选链、固定员工与审核会话、日志键池、共享阶段时钟、五档统一入口、分阶段原生 JTL 与整链/步骤统计。
- 与本轮修改前 HEAD 逐组规范化比对：原 71 个线程组及其子树全部保持一致，新加 10 个混合准备/负载组；默认仍为 60 秒预热、600 秒正式采样。
- 走审发现并修复了混合 CSV 逐轮覆盖及写入器未关闭、步骤子结果标签被重命名、阶段循环提前结束、步骤计时 API 调用顺序错误。最终循环直接读取共享 props 截止时刻，步骤使用本机 JMeter 5.6.3 的 createTestSample，顶层采样交由 JMeter 计时。
- 父代理执行业务链测试 9 项、统一入口测试 13 项，合计 22 项通过；200 档日志键默认容量 2200 已通过容量测试。
- 实际容器短窗为 10 人、2 秒预热及 15 秒正式：10/10 会话在共享起点前就绪，预热 10 条整链及 42 条步骤、正式 10 条整链及 34 条步骤，业务请求错误为 0；该轮发生在阶段循环和计时修正之前，运行日志中的 76 条计时 ERROR 及单轮现象已记录。
- 修正后的本机原生 JMeter 控制器验证为 2 线程、2 秒预热及 3 秒正式，分别产生 16/22 轮整链与对应步骤子结果，日志 ERROR 为 0，步骤耗时与实际执行一致。容器业务证据和原生控制器证据分别保存在 outputs/reviews/mixed-business/ 下。
- 默认五档完整压测、200 档真实日志池播种、额外 Stop/StopNow 压力执行保留待执行状态；本轮测试容器已清理。
- 实施结论：LGTM，提交到现有 test/backend-performance-200；change 保持 active，完整压测由任务 3.1 跟踪。


## 五档混合漏测修复走审（2026-12-18，父代理）

- 复核实际运行 20261217t172453Z：五档会话和窗口元数据已经写出，但全部混合阶段 JTL 只有表头。
- 根因是 flow.groovy 用 Groovy GString 作为共享 Properties 键，而 JMX 条件用 Java String 读取，读不到截止时刻后立即结束阶段。
- 将七个混合共享键转为 String；未改写用户 GUI 保存的 JMX，文件 SHA-256 仍为 206a7a2f7ae4b80854ff82b98b39d54a8bef9f3f025e7de565f9ee897d444354。
- 本机原生 JMeter 接线验证使用占位 HTTP 服务：10 线程在 2 秒预热和 4 秒正式窗口产生 455/2302 轮及对应步骤子结果，十个用户 CSV 均写出。占位响应的业务断言失败按原样保留；该次验证范围为窗口、循环和采样接线。
- 现有业务链与统一入口 22 项测试通过；真实业务选择性补测列入 tasks.md 3.2，按用户要求留待触发。
- 修复结论：LGTM，原始运行与归档记录保持原样。
