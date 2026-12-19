# Tasks

## 1. MySQL/Hikari 准备及实现

- [x] 1.1 确认 MySQL 只读采集权限、池上限和实例标识，准备起止快照与采样记录模板。
- [x] 1.2 在 performance/database.sh 中实现 mysql 采集；performance/database.md 仅作输出报告。按 SQL 摘要计算窗口差值，分析耗时查询的执行计划与锁等待。按实例窗口记录死锁和磁盘 I/O，核对日志写入事务计时来源，已有范围不变。
- [x] 1.3 在 performance/database.sh 中实现 pool 采集；performance/database.md 仅作输出报告。将等待时段、超时与数据库事务及接口延迟对齐，已有范围不变。

## 2. 验证与交付

- [x] 2.1 以 1～5 人试跑核对 test-plan.md 的检查点、时间窗和采集缺口。
- [x] 2.2 同步采集两组模块的 10、30、50 人负载，记录各档样本量、响应时间、吞吐量和错误率。
- [x] 2.3 按运行编号整理脱敏证据、异常及复测记录。交付模块 B 汇总。

## 原任务的复审补充

1.1 按修订设计恢复数据，核查采集通道、部署基线和路由。1.2、1.3 落实独立标签及断言。2.1 试跑核对冷首轮、预热、稳定和失效组。2.2、2.3 按修订窗口采样，保存原始记录并按同 run ID 交由模块 B 汇总。

## 3. 统一 JMeter、容器生命周期与 200 人扩档

- [X] 3.1 `performance/mysql/traffic.py` 复用 `runtime/load.py` 迁出的共用 JMeter 驱动替换 Locust，保留 Boundary 锚定采样；保留 `performance/mysql/compose.yaml` overlay 与 runtime compose、dev/prod profile、prod 池 30/dev 池 10 与既有采集，不合并/删除 overlay、不改池配置；复用既有 auth-tasks.jmx/office.jmx 的请求语义和断言。
- [X] 3.2 将 database.sh 分项复核与共用总计划及容器接线，复用 Boundary 和原有采集；保留按实际数字档位发现的 100/200 报告及旧证据。
- [X] 3.3 既有 10/30/50 证据与档位保留，支持 100/200；默认完整 10/30/50/100/200 档（warmup 预热保留；calibrate 保留为历史可选能力，不作本轮门槛）（60 s 预热/600 s 采样），200 后降 10 人恢复观察 180 s；200 用户基线与 manifest 实际人数主要用于登录/浏览/混合办公等按用户量场景，SQL/锁、连接池、触发量/队列按自身单位；按实际计算 distinct 键（runtime 5×200=1000、auth prime 2×200=400），仅实际超容量时最小必要分组，绝不调整生产容量。统一计划五档已运行并归档。
- [X] 3.4 以 JMeter 原生界面/聚合/HTML 与 JTL 逐请求真实 elapsed/label/success 及现有 Markdown 查看指标并保留 MySQL/SQL、Hikari 观测；不建设自定义四指标仪表盘/复杂转换器/录制平台，不专项做回放；短批 RPS 用最早 start 到最晚 end（`utc_ms` 为完成时间，start=`utc_ms-elapsed`，不把 `utc_ms` 当 start）；错误率按真实失败计数，失败保留报告后验证返回非零；原始 CSV/JTL 不可改；保留全部采集/校验与 N/A 缺口。旧 `20261213` 证据保留；统一计划五档正式运行已完成并归档。
- [X] 3.7 将四部分完整测试装入同一原生 JMeter 总计划，节点按业务/观测内容及档位命名；复用全部业务动作、标签、断言与采样参数，提供原生启停、聚合报告及 JTL 载入。移除旧自制 GUI、历史扫描树及整轮黑盒入口。
- [X] 3.8 对齐加载与运行边界：load.cmd/load.ps1 打开总计划；JMeter setUp 调外部脚本启动同一套后端/MySQL 容器并等待容器就绪；各场景准备本档业务数据、会话和采集；tearDown 结束采集及停止两容器，接通停止/失败清理；GUI 与 CLI 复用生命周期；统一 CLI 运行后复用 `checks.py unified-run` 校验结果完整性。
- [X] 3.9 将现有 MySQL/Hikari 采集接到总计划的相应请求窗口，保留 Boundary 标记和漂移复核、SQL P95/digest/锁/死锁/事务、池指标及缺口记录；核对 dev 池 10/prod 池 30 顺序切换同一后端容器、run ID 和窗口对齐；统一 JMX 的 mixed-calendar/mixed-journal/founder-observer 使用 N 业务用户 + 1 独立观察者分支在同一正式窗口执行，独立 runner 保留。

- 原生总计划执行类型/阶段备忘：每档准备数据使用前置单线程 `准备 · <线程组>` ThreadGroup + 共享 `performance/gui/prepare-tier.bsh`（原生 `BeanShellSampler` 实现 `Interruptible` 与 `interrupt()`，停止时终止 `prepare-tier` 子进程树；已核实 JMeter 5.6.3 OS Process Sampler/`SystemSampler` 未实现 `Interruptible`），准备成功仍 `SampleResult.setIgnore()`，准备失败/停止不执行后续业务。持续负载每档 10/30/50/100/200 人：预热 60 s、正式 600 s；登录固定 5 批；固定次数功能/预检/校准/对账/索引重启/失效重算/停止采样保持固定次数或单次；恢复观察 180 s（通知 200 档与 runtime/mysql 50、200 档）。阶段与执行类型由原生控制器、线程组和监听器 scope 区分：子树 `ResultCollector(SimpleDataWriter)` 分别写 `auth|office|runtime|mysql-<tier>-warmup.jtl`、`...-formal.jtl`、`...-recovery.jtl` 与固定路径 `...-login.jtl`/`...-fixed.jtl`/`...-checks.jtl`/`...-reconcile.jtl`/`...-journal-create.jtl`/`...-journal-probe.jtl`/`...-invalidation.jtl`/`...-stop.jtl` 等；动作 sampler 标签不变，flow 的 switch label 分派保持正确。根 `全阶段聚合` 写 `results.jtl` 仅供排查；正式阶段用原生 JMeter 打开对应 `*-formal.jtl` 或 `jmeter -g <phase>.jtl -o <dir>`，不把预热/固定路径/恢复与正式阶段混计；采集频率（1/2/10 s）保持不变。
