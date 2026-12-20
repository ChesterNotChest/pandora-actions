# Tasks

## 1. 本机环境与实现

- [X] 1.1 接入模块 A 的会话、任务标签和隔离数据。复核已发布的 office 日志证据。
- [X] 1.2 接入仅供本机使用的推送替身，保留真实调度链，覆盖成功及校准的慢响应和首次失败重试。
- [X] 1.3 实现并单列业务触发、通知列表、未读数、打开详情和标读。组装 mixed。

## 2. 实测与交付

- [X] 2.1 以 2 VU 校准业务断言、推送对账、采集来源和安全边界。
- [X] 2.2 完成通知和 mixed 的 10/30/50 VU 正式运行，记录窗口、排空、JTL 和推送证据。
- [X] 2.3 汇总单项和混合结果并关联设施证据，记录缺失项与是否通过。

## 3. 统一 JMeter、容器生命周期与 200 人扩档

- [X] 3.1 `performance/office/fixture.py` 扩到 200 独立用户/客户/创始人(201)/读针(202)（依赖模块 A 200 基线，20 部门/40 团队/12000 任务/权限/通知历史完整），校验据 manifest 实际人数；200 主要用于登录/浏览/混合办公等按用户量场景，推送队列/触发量按自身单位。unit 覆盖派生 ID 与 200 基线。
- [X] 3.2 `performance/office/run.py` 保留既有 10/30/50 证据与档位，支持 100/200；默认完整 10/30/50/100/200 档（warmup 预热保留；calibrate 保留为历史可选能力，不作本轮门槛）（60 s 预热/600 s 采样），200 后降 10 人恢复观察 180 s；推送对账规模按 manifest 实际 VU/事件与场景自身节奏；office 多并行 ThreadGroup 实际线程为各组 VU 之和，区分独立账号人数与并行请求 worker，不把每个 worker 组等同独立用户数或强行大改，复用业务 JMX 的请求语义和断言。统一计划五档已运行并归档。
- [X] 3.3 通知列表条件读取不预设 1024 分窗；按实际计算 distinct 键（runtime 5×200=1000、auth prime 2×200=400），仅实际超容量时最小必要分组并记录实际键数，绝不调整生产容量。
- [X] 3.4 短批 RPS 用最早 start 到最晚 end（现有样本 `utc_ms` 为完成时间，start=`utc_ms-elapsed`，不把 `utc_ms` 当 start），原始 CSV 不改；错误率按真实失败计数，失败保留报告后验证返回非零；以 JMeter 原生界面/聚合/HTML 与 JTL 逐请求真实 elapsed/label/success 及现有 Markdown 查看指标；不建设自定义四指标仪表盘/复杂转换器/录制平台，不专项做回放；原始 CSV/JTL 不可改。真实 HTTP stub 单测已核对业务 flow JTL/CSV 计时。
- [X] 3.5 保留全部推送对账/重试/提交可见性/无权拒绝/访问权限/304/失效/日志检查，统一 JMX 与独立 runner 的 mixed 检查均保留；统一 JMX 的 founder-observer 使用独立观察者账号且不扩增业务用户。统一计划五档已运行归档（含 `20261217t172453Z` 正式运行与 `20261218t044833Z` 预热补测），旧 `20261215` 证据保留。
- [X] 3.7 将四部分完整测试装入同一原生 JMeter 总计划，节点按业务/观测内容及档位命名；复用全部业务动作、标签、断言与采样参数，提供原生启停、聚合报告及 JTL 载入。移除旧自制 GUI、历史扫描树及整轮黑盒入口。
- [X] 3.8 对齐加载与运行边界：load.cmd/load.ps1 打开总计划；JMeter setUp 调外部脚本启动同一套后端/MySQL 容器并等待容器就绪；各场景准备本档业务数据、会话和采集；tearDown 结束采集及停止两容器，接通停止/失败清理；GUI 与 CLI 复用生命周期；统一 CLI 运行后复用 `checks.py unified-run` 校验结果完整性。
- [X] 3.9 核对总计划保留通知触发/列表/未读/详情/标读、日志创建/更新/回读、mixed-calendar、mixed-journal、founder-observer、事务提交可见性、慢响应门闩、首次失败重试和推送三方对账；统一 JMX 业务用户保持 N 个独立账号并另设 1 个独立观察者，mixed 在同一正式窗口执行，独立 runner 保留；GUI 与 CLI 使用相同节奏、采样、排空和断言。

- 原生总计划执行类型/阶段备忘：每档准备数据使用前置单线程 `准备 · <线程组>` ThreadGroup + 共享 `performance/gui/prepare-tier.bsh`（原生 `BeanShellSampler` 实现 `Interruptible` 与 `interrupt()`，停止时终止 `prepare-tier` 子进程树；已核实 JMeter 5.6.3 OS Process Sampler/`SystemSampler` 未实现 `Interruptible`），准备成功仍 `SampleResult.setIgnore()`，准备失败/停止不执行后续业务。持续负载每档 10/30/50/100/200 人：预热 60 s、正式 600 s；登录固定 5 批；固定次数功能/预检/校准/对账/索引重启/失效重算/停止采样保持固定次数或单次；恢复观察 180 s（通知 200 档与 runtime/mysql 50、200 档）。阶段与执行类型由原生控制器、线程组和监听器 scope 区分：子树 `ResultCollector(SimpleDataWriter)` 分别写 `auth|office|runtime|mysql-<tier>-warmup.jtl`、`...-formal.jtl`、`...-recovery.jtl` 与固定路径 `...-login.jtl`/`...-fixed.jtl`/`...-checks.jtl`/`...-reconcile.jtl`/`...-journal-create.jtl`/`...-journal-probe.jtl`/`...-invalidation.jtl`/`...-stop.jtl` 等；动作 sampler 标签不变，flow 的 switch label 分派保持正确。根 `全阶段聚合` 写 `results.jtl` 仅供排查；正式阶段用原生 JMeter 打开对应 `*-formal.jtl` 或 `jmeter -g <phase>.jtl -o <dir>`，不把预热/固定路径/恢复与正式阶段混计；采集频率（1/2/10 s）保持不变。
