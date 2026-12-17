# Design

## Context

现有统一入口由 `performance/load.cmd` 经 `performance/load.ps1` 加载 `performance/gui/完整性能测试.jmx`，CLI 由 `performance/load.sh run` 运行同一原生计划。计划的 SetupThreadGroup 调用 `performance/gui/env_control.py setup` 管理一后端一 MySQL；各阶段通过 `performance/gui/prepare-tier.bsh` 调用 `env_control.py prepare-tier`，由 `prepare_database_and_app` 重建数据库/应用并执行 `seed_fixture`，最终由 PostThreadGroup 调用 `cleanup`。原六条业务链目前保存在 `performance/business-flows.jmx`、`performance/business-flows/flow.groovy`、`fixture.py`、`validate.py`、`checks.py` 和 `run.py` 中，作为独立单链及单次路径核对入口。

业务预期仍以 `frontend--field-calendar`、`backend--task`、`backend--journal` 和 `backend--customer` 主规格为准。现有任务规则允许创建动作直接产生待审核状态，并根据当前负责人解析审核资格；现有日志键池按窗口和线程独立分配合成账号。登录语义由 `AuthOperations.login`/`AuthSessionOperations.issue` 实现：每次登录新增独立会话，不吊销该用户已有会话；只有 logout/refresh 重建等显式操作才吊销相应会话，因此预登录后复用令牌不会因为同账号其他虚拟用户登录而互相失效。

## Goals / Non-Goals

**Goals:**

- 在统一原生计划 `performance/gui/完整性能测试.jmx` 中加入六条业务链的持续混合操作，档位为 10/30/50/100/200，默认 60 秒预热加 600 秒正式采样，并让 `performance/load.cmd`（GUI）与 `performance/load.sh run`（CLI）无需新增入口即可执行。
- 每个 VU 复用固定业务账号会话，审核链复用独立审核人会话；每条链保持原业务顺序与断言，每轮任务独立；日志链使用独立键池、限速和冷却跳过，不阻塞线程。
- 混合操作产出原生 JMeter 样本并进入原生 JTL/聚合链路，预热与正式采样分开、准备/会话不计入业务统计，整链与步骤分开统计且不双计吞吐；保留原 Stop/StopNow 与子进程退出行为。
- 原 native 总计划所有旧测试及旧 100 档内容全部保留；原六条独立场景继续作为单次路径核对和针对性验证保留。

**Non-Goals:**

- 不修改后端业务代码、接口契约或权限规则；不新建分支、worktree、OpenSpec change。
- 不以 6! 排列组合或六条独立压测串行替代持续混合；不把 setUp 用于预跑业务；不新增额外安全门禁、预热预检、备份或兼容 fallback；不把实现澄清或汇报写入代码、前端或 JMeter 注释。
- 不把真实运行结果写入 test-plan；单次路径核对保留为针对验证，不替代主入口持续混合。

## Decisions

- **统一计划入口与档位**：在 `performance/gui/完整性能测试.jmx` 中按既有 10/30/50/100/200 档追加业务链混合准备组和采样组，保留所有既有测试组及其内容，尤其不改写原 100 档。`performance/load.cmd`→`load.ps1` 与 `performance/load.sh run` 继续加载同一计划；`performance/business-flows.jmx` 六个独立线程组和 `performance/business-flows/run.py run` 保留，供 `--scenario` 单次路径/针对性验证使用，不把混合逻辑塞进单链入口。
- **混合操作选择**：`performance/business-flows/flow.groovy` 复用现有 `scenarios`、`pickEmployee`、`pickBusiness`、`handleTaskQuery`、`handleTaskWrite`、`handleTaskCalendar`、`handleJournal`、`handleCustomerQuery`、`handleReview`、`stepSample` 和 `writeRow`。混合模式下每个 VU 在窗口内从六条链构成的操作候选池中等权随机抽取 `java.util.Random`，完整执行选中链后再抽下一条；不生成排列组合、不固定轮转。`journal-write` 仅在“距本线程上一次日志创建启动满 60 秒、当前窗口键桶未使用且键可用、业务日未变”时可执行；冷却或键不可用时从候选池排除并继续选择其他链，不 sleep 等待冷却。日志键沿用 `manifest.journal_pool` 的 `(window, thread, iteration)` 匿名键和 `keys_per_thread = ceil(窗口秒数/60)`；混合模式给 `handleJournal` 传入的 `iteration` 必须是当前窗口内经过的 60 秒桶号 `floor((now - phaseStart)/60000)`（`phaseStart` 在预热为 `run_start`、正式为 `warmup_end`），与现有 `flow.groovy` 对键迭代号的核对一致，未用桶不随后续轮次补用或复用旧键；VU 轮次序号 `runSeq` 只用于任务命名等独立编号，不传入日志键迭代参数。预热与正式键池互斥，跨 warmup/sample 边界仍以本线程上一次日志创建启动时间计算 60 秒冷却（不足则跳过日志继续其他链），跨业务日或键耗尽按现有致命错误中止。每个 VU 的轮次序号独立递增，写任务/审核任务名称使用线程号与轮次号保证每轮独立。
- **固定会话与账号合法性**：混合模式在校验已有 manifest 后，每 VU 通过 `pickEmployee(threadIndex)` 从原 200 业务账号中固定选择合法 `employee` 账号作为主会话，并固定选择同部门 `head` 作为审核人会话；200 档按既有数组取模固定映射，不把部门负责人当普通员工主账号。主会话和审核人会话在固定会话准备阶段各登录一次，令牌保存在本线程内存变量/属性中并在预热、正式阶段复用，不按轮次重登、不 logout/refresh；同部门审核人账号可被多个 VU 各自预登录，依据现有登录语义各自持有独立有效会话。日志链继续使用其独立键池账号令牌，不复用原 200 业务账号；凭据只走 `PERF_PASSWORD` 和内存变量，不写入样本、JTL、日志或 manifest。
- **公共窗口与就绪同步**：每个混合档采样线程组在固定 `GenericController` 中先执行一次 `session-setup`，完成所有目标 VU 的主会话、审核人会话和所需日志键账号准备，该阶段不进入预热/正式 JTL。所有目标 VU 就绪后通过原生就绪同步/可中断等待放行，复用现有 `SyncTimer` 或 `flow.groovy::waitForAllThreads` 风格的共享就绪计数（等待循环检查 Stop/StopNow 中断并有明确超时错误）；不增加业务预跑、预热预检或额外安全门禁。全部目标 VU 就绪后由共享 `props` 一次性确定唯一时钟 `run_start`、`warmup_end = run_start + warmup`、`formal_end = warmup_end + sample`；不以各线程进入 `RunTime` 的自身时间开窗。预热/正式由共享 `props` 时间边界门控循环（如 `WhileController`/流程条件判断 `now` 位于对应半开区间），预热只在 `[run_start, warmup_end)` 启动轮次，正式只在 `[warmup_end, formal_end)` 启动轮次；阶段判定、日志 60 秒桶、跨 warmup 冷却和证据窗口均使用这一同源时钟。
- **原生 JMeter 样本与统计口径**：每个混合档的 `准备 · 业务链混合 · N人` 线程组只做该档环境/夹具准备，不挂业务 ResultCollector。采样线程组的预热、正式阶段分别使用独立的原生 `ResultCollector`（`SimpleDataWriter`）写 `business-N-warmup.jtl`/`business-N-formal.jtl`，两者的 `saveConfig` 均显式保留 `subresults=true` 与 `fieldNames=true`；准备/登录/会话阶段不在业务 JTL 中。阶段内的 `business-chain` JSR223 采样器每次调用只执行一轮选中的整链，立即设置并输出顶层原生 `SampleResult`（标签为 `business-chain:<scenario>`，六种操作标签可被原生 Aggregate 直接按操作查看指标；时间戳/起止/耗时/成功状态准确），每条步骤通过现有 `stepSample` 路径对当前 `SampleResult` 调用 `addSubResult`，子结果标签为 `business-step:<scenario>:<step>` 并带正确时间戳、起止时间与耗时；JTL 实际格式为含表头的 CSV（`fieldNames=true`，标准样本列包含 `timeStamp`、`elapsed`、`label`、`responseCode`、`responseMessage`、`threadName`、`success`、`failureMessage` 等，步骤子结果按标签写成额外 CSV 行）。`checks.py::check_mixed_native` 用 `csv.DictReader` 按表头解析两阶段 JTL，按 `label` 前缀区分 `business-chain:` 与 `business-step:`：整链吞吐/错误率只由整链行和正式公共窗口计算，步骤指标单独汇总，绝不把整链与步骤相加；GUI 原生 Aggregate 只用于观察六个顶层操作标签的实时数值跳变，GUI TOTAL 不直接承诺链/步骤分离或无重复吞吐。样本同时可通过现有 `writeRow` 写入带所选 `scenario` 的脱敏 CSV，便于复用 `check_journal_keys` 等检查。
- **复用一后端一 MySQL 生命周期**：SetupThreadGroup 保持现有 `env_control.py setup` 只启动容器和既有基础准备，不预跑业务；每个混合档通过 `准备 · 业务链混合 · N人` 调用现有 `prepare-tier.bsh`，新增可选参数向 `env_control.py prepare-tier` 传递 `--domain business --tier N --journal-threads N --journal-warmup-seconds 60 --journal-sample-seconds 600`，复用 `cmd_prepare_tier`→`prepare_database_and_app`→`seed_fixture`→`office/fixture.py::seed(...,200)` 与 `business-flows/fixture.py::extend_journal_pool`。每个档自行重建/清理其 tier 目录、数据库和应用会话，沿用 `prepare-tier.bsh` 的 tier 目录删除、下一次准备的 `drop_tables` 和 PostThreadGroup `cleanup`；不增加额外门禁/预热预检/备份/fallback，只复用现有 manifest、日期、日历录制、日志空键池和原业务夹具检查。
- **日志池容量与夹具更新**：复用 `business-flows/fixture.py::capacity_for`/`keys_per_thread`/`extend_journal_pool` 和 `validate.py`，把档位清单扩展为 10/30/50/100/200；60/600 默认每线程 1 个预热键加 10 个正式键，所需账号数依次为 110/330/550/1100/2200（200 档 2200）。`extend_journal_pool` 继续在原有 200 业务账号、创始人 201、探针 202、客户/任务/日历派生 ID 之后追加专用 `perfjournal-` 部门与账号，主键取数据库插入结果并按业务键回查；`checks.py::check_shared_fixture` 循环校验全部档位，`check_journal_keys` 校验键隔离、唯一创建、同键更新回读、间隔和业务日，`run.py` 的单次路径入口不改主入口职责。
- **停止与中断**：保留 `performance/gui/prepare-tier.bsh` 的 `interrupt()`/取消标志/`activeProcess` 进程树终止逻辑，扩展参数不影响停止时终止准备子进程；保留 `performance/gui/env_control.py` 中 `stop_sql_sampler` 的停止文件与 PID 终止及现有采样停止线程组。混合循环不靠长 sleep 等日志冷却，只在不执行轮次或阶段切换时做可被中断的短暂等待并检查线程/引擎停止；收到 Stop/StopNow 或 InterruptedException 时退出循环、关闭脱敏写入器，不产生额外业务请求。

## 共享环境与夹具接线

- `performance/gui/env_control.py` 继续使用 `PROJECT=pandora-performance-unified`、`DB_PORT=33306`、`APP_PORT=18080`、`MANAGEMENT_PORT=9280`、`DB_NAME=runtime_test` 与既有 profile。`cmd_prepare_tier` 已接受 `--journal-threads/--journal-warmup-seconds/--journal-sample-seconds`，`domain_dir("business")` 映射到 `business-flows`；混合档只为准备调用补充参数传递，不改变 `seed_fixture` 的原业务播种顺序、201/202 派生 ID、客户/任务/日历基线。
- `performance/business-flows/fixture.py` 的默认档位与 tier_capacity 覆盖 10/30/50/100/200；`performance/business-flows/validate.py` 的 `DEFAULT_TIERS`/`TIER_REQUIREMENTS` 同步更新为 10:110、30:330、50:550、100:1100、200:2200。`extend_journal_pool` 仍要求原 200 业务基线不变、业务日为空、命名空间独立、账号主键与部门可从 manifest 追溯，不消耗原业务池、不伪造跨业务日。
- `performance/business-flows/flow.groovy` 混合模式使用现有 manifest/day/账号/日历录制校验；`prepare-tier.bsh` 只扩展可选参数并保留原中断路径。准备阶段不挂业务 JTL；业务 JTL 仅覆盖预热与正式采样。`performance/gui/完整性能测试.jmx` 的新增分组、JTL 命名和监听位置沿用现有 runtime/office 组的分阶段结构，但阶段边界由共享 `props` 时间门控而非每线程 `RunTime` 自主计时，且不得把实现说明或本轮汇报写成 JMX 注释。

## 业务接口契约

- 任务查询从 `GET /api/tasks` 的筛选结果提取 ID，再调用 `GET /api/tasks/{id}`。写任务及审核链用固定合法普通员工调用 `POST /api/tasks`，`assigneeUserIds` 至少包含一名有效关联员工（混合模式使用该员工本人），写任务由负责人 `PUT /api/tasks/{id}` 后回读。
- 完整审核链在同一线程内维护固定负责人会话与独立审核人会话：以创建进入待审核作为提交，审核人用 `POST /api/tasks/{id}/review` 发送 `decision=ACCEPT`，负责人用 `POST /api/tasks/{id}/terminate` 申请验收，当前审核人再用同一审核接口及决策完成验收并回读已完成。审核人使用同部门合法 `head`，每轮使用独立任务并按各阶段当前事实核验资格，任一步失败标记失败步骤。
- 日志使用已登录员工自己的 `creatorId`、业务日期 `date` 和正文 `content`，用 `PUT /api/journals/daily` 写入当天新键，再用相同 creatorId 与 date 更新正文，由保存结果取得日志 ID 后调用 `GET /api/journals/{id}` 核对；混合模式下只在冷却与键可用时从候选池进入日志轮次，冷却期间继续其他链。
- 客户用固定合法业务账号调用 `GET /api/customers?keyword=...&page=0&size=20`，再用选中记录 ID 调用 `GET /api/customers/{id}`；夹具确保客户在该账号有效查看范围内。日历链继续按已录制脱敏清单回放月、周、日与详情，保持 `calendar-capture.json` 和 `check_calendar_capture` 前置检查。

## Risks / Trade-offs

- 200 档 2200 个日志账号会增加准备播种和预登录耗时；这是独立键池容量公式的必然结果，采用既有按档准备、按进程清理和会话预登录机制，不把它们计入业务统计。
- 200 档下 180 个合法员工账号与 20 个部门负责人账号会被多个 VU 固定映射复用；依赖现有登录“不吊销已有会话”的语义，并通过每线程只预登录一次、禁止 logout/refresh、令牌仅内存保存来避免互相失效，仍需在实现核对中确认后端行为保持不变。
- 简单等权随机加日志 60 秒冷却会使日志轮次占比随轮次自然下降；这是明确设计约束，不使用 6! 排列或额外等待来人为补足。
- 本机同时运行压测端、服务端与数据库，结果用于本机比较；日历录制仍依赖本机 Android 模拟器测试构建，日志正式档位要求连续采样且业务日键池为空，准备容量不足或已有日志时按现有检查失败重跑。
