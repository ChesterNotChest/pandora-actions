# Tasks

## 1. HTTP/JVM 准备及实现

- [X] 1.1 核查容器指标、JMX 与主机采集来源，记录线程上限、核数和堆配置。
- [X] 1.2 在 performance/runtime.sh 中实现 http 采集；performance/runtime.md 仅作输出报告。对比高档混合与降回低档后三分钟内的线程、队列和请求耗时，已有范围不变。
- [X] 1.3 在 performance/runtime.sh 中实现 jvm 采集；performance/runtime.md 仅作输出报告。按实例关联 CPU、进程内存、堆使用和 GC 暂停。短登录批次补采前后进程 CPU 时间差，已有范围不变。

## 2. 验证与交付

- [X] 2.1 以 1～5 人试跑核对 test-plan.md 的检查点、时间窗和采集缺口。
- [X] 2.2 同步采集两组模块的 10、30、50 人负载，记录各档样本量、响应时间、吞吐量和错误率。
- [X] 2.3 按运行编号整理脱敏证据、异常及复测记录。交付模块 B 汇总。

## 原任务的复审补充

1.1 按修订设计恢复数据，核查采集通道、部署基线和路由。1.2、1.3 落实独立标签及断言。2.1 试跑核对冷首轮、预热、稳定和失效组。2.2、2.3 按修订窗口采样，保存原始记录并按同 run ID 交由模块 B 汇总。

## 3. 统一 JMeter、容器生命周期与 200 人扩档

- [X] 3.1 对齐 performance/load.sh 与原生总计划，GUI/CLI 共用一个后端容器和一个 MySQL 容器；启动由 setUp、结束由 tearDown 调用外部脚本完成。复用 mysql overlay、runtime compose、dev/prod profile、池 10/30 和现有采集。
- [X] 3.2 `performance/runtime/load.py` 原小 Locust 驱动迁为共用 JMeter 驱动，`mysql/traffic.py` 复用同驱动并保留 `Boundary` 采样；既有 `auth-tasks.jmx`/`office.jmx` 的请求语义和断言复用；少新增结构。真实 HTTP stub 单测已核对 JTL/CSV 计时、label、success。
- [X] 3.3 `runtime/load.py` recovery 按档位驱动；既有 10/30/50 证据保留，支持 100/200；默认完整 10/30/50/100/200 档（warmup 预热保留；calibrate 保留为历史可选能力，不作本轮门槛）（60 s 预热/600 s 采样），200 后降 10 人恢复 180 s；200 独立用户与 manifest 实际人数仅用于登录/浏览/混合办公等按用户量场景，推送队列/SQL/pool 按自身单位；office 多并行 ThreadGroup 实际线程为各组 VU 之和，区分独立账号与并行请求 worker，不把每个 worker 组等同独立用户数或强行大改；条件读取按实际计算键数（runtime 5×200=1000、auth prime 2×200=400），仅实际超容量时最小必要分组，绝不调整生产容量。统一计划五档已运行并归档。
- [X] 3.4 以 JMeter 原生界面/聚合/HTML 与 JTL 逐请求真实 elapsed/label/success 及现有 Markdown 查看指标；不建设自定义四指标仪表盘/复杂转换器/录制平台，不专项做回放；短批 RPS 用最早 start 到最晚 end（`utc_ms` 为完成时间，start=`utc_ms-elapsed`，不把 `utc_ms` 当 start），错误率按真实失败计数，失败保留报告后验证返回非零；原始 CSV/JTL 不可改。旧 `20261213` 证据保留；统一计划五档正式运行已完成并归档。
- [X] 3.7 将四部分完整测试装入同一原生 JMeter 总计划，节点按业务/观测内容及档位命名；复用全部业务动作、标签、断言与采样参数，提供原生启停、聚合报告及 JTL 载入。移除旧自制 GUI、历史扫描树及整轮黑盒入口。
- [X] 3.8 对齐加载与运行边界：load.cmd/load.ps1 打开总计划；JMeter setUp 调外部脚本启动同一套后端/MySQL 容器并等待容器就绪；各场景准备本档业务数据、会话和采集；tearDown 结束采集及停止两容器，接通停止/失败清理；GUI 与 CLI 复用生命周期；统一 CLI 运行后复用 `checks.py unified-run` 校验结果完整性。
- [X] 3.9 将现有 HTTP/JVM 采集接到总计划的相应请求窗口，保留每 5 s 采样、短登录批次 CPU 差值、冷暖/304 分组、GC 事件及高档后恢复观测；通知条件组保持现有 200/304 分类，带新正文的 200 记 recomputed，304 仅记录为条件 304、实际路径未分类，不声称提前命中或完整重算，不新增计数器/CPU/IO 跟踪，也不在 HTTP/JVM 域新增混合/观察线程；索引 SQL 对照由 auth 域独立采集窗口完成；核对容器实例、run ID 和有效窗口对齐。

- 原生总计划执行类型/阶段备忘：每档准备数据使用前置单线程 `准备 · <线程组>` ThreadGroup + 共享 `performance/gui/prepare-tier.bsh`（原生 `BeanShellSampler` 实现 `Interruptible` 与 `interrupt()`，停止时终止 `prepare-tier` 子进程树；已核实 JMeter 5.6.3 OS Process Sampler/`SystemSampler` 未实现 `Interruptible`），准备成功仍 `SampleResult.setIgnore()`，准备失败/停止不执行后续业务。持续负载每档 10/30/50/100/200 人：预热 60 s、正式 600 s；登录固定 5 批；固定次数功能/预检/校准/对账/索引重启/失效重算/停止采样保持固定次数或单次；恢复观察 180 s（通知 200 档与 runtime/mysql 50、200 档）。阶段与执行类型由原生控制器、线程组和监听器 scope 区分：子树 `ResultCollector(SimpleDataWriter)` 分别写 `auth|office|runtime|mysql-<tier>-warmup.jtl`、`...-formal.jtl`、`...-recovery.jtl` 与固定路径 `...-login.jtl`/`...-fixed.jtl`/`...-checks.jtl`/`...-reconcile.jtl`/`...-journal-create.jtl`/`...-journal-probe.jtl`/`...-invalidation.jtl`/`...-stop.jtl` 等；动作 sampler 标签不变，flow 的 switch label 分派保持正确。根 `全阶段聚合` 写 `results.jtl` 仅供排查；正式阶段用原生 JMeter 打开对应 `*-formal.jtl` 或 `jmeter -g <phase>.jtl -o <dir>`，不把预热/固定路径/恢复与正式阶段混计；采集频率（1/2/10 s）保持不变。
