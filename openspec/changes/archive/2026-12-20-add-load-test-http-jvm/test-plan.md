# Test Plan

## 设施 B机械检查

skip_specs: true，无规格场景映射。以下为机械检查；执行结果记录在运行报告中。

说明（非执行检查）：`performance/runtime.md::http` 与 `performance/runtime.md::jvm` 是交付文档章节，不作为运行检查；实际机械检查为下方 `performance/runtime.sh` 命令。

- Test/check:
  - [X] bash performance/runtime.sh runtime-preflight
- Assertion scope: 预检隔离应用的 PID、实例路由、CPU 核数/内存、堆限额、Tomcat 最大线程和部署参数。测试实例启用 server.tomcat.mbeanregistry.enabled=true，经本地 Attach/JMX 读取 Catalina:type=ThreadPool,name=* 的 currentThreadsBusy/currentThreadCount/maxThreads；读取 GlobalRequestProcessor 的 requestCount/errorCount 增量。Linux 以 ss -lnt 对监听端口记录 Recv-Q，作为 accept backlog 观测，与 JMeter 在途请求和超时分类配对。JMX 读取 java.lang:type=Memory 的 HeapMemoryUsage、java.lang:type=OperatingSystem 的 ProcessCpuTime、java.lang:type=GarbageCollector,name=* 的 CollectionCount/CollectionTime；pidstat -rud -p PID 5 记录进程 CPU/RSS，vmstat 5 记录主机 CPU。测试启动时启用 -Xlog:gc* 获取实际 GC 暂停事件。短登录批次记录批次前后 ProcessCpuTime 差值。核查以上通道实际可读，缺失项标 N/A 和原因，不填零。

- Test/check:
  - [X] bash performance/runtime.sh http
- Assertion scope: 按实例对照在途请求、线程忙闲、排队、超时与接口 P95，比较低档基线、高档和回低档末分钟的积压及延迟。同 run ID/实例/标签/角色/查询/并发档对齐线程、内存、CPU、GC 与 JMeter P95，按首读 200、条件 304 与带新正文的 200 分组；304 仅记录为条件 304，实际路径未分类，不声称提前命中或完整重算；冷启动首轮与稳定窗分开，高档混合降至低档后记 3 分钟及末分钟与低档基线对比。

- Test/check:
  - [X] bash performance/runtime.sh jvm
- Assertion scope: 比较登录与混合窗口的进程及主机 CPU、堆使用、进程内存、GC 次数和暂停增量，标出暂停与延迟重叠区间及降载趋势。GC 单次暂停取日志事件时间戳，JMX 仅用于次数及累计时间。短登录批次补采批次前后 ProcessCpuTime 差值。

- Coverage note: 上述检查已实现。使用 Bash 巡检脚本采集每 5 秒一行，稳态 10 分钟预期约 120 点，按 10、30、50、100、200 VU 逐档输出，先用 1～5 VU 校准端口、PID、JVM 指标及 UTC 时间。performance/runtime.md 每窗记录实际点数、采样失败、指标来源/单位、复测字段、GC 日志起止及原始文件引用，交模块 B。

## 统一与 200 人扩档检查

- Test/check:
  - [X] bash performance/load.sh run
- Assertion scope: 命令行与 GUI 使用同一总计划，setUp/tearDown 调用同一外部脚本，复用一套后端容器和 MySQL 容器；保留既有 mysql compose overlay、runtime compose、dev/prod profile、prod 池 30 与 dev 池 10 配置及现有采集，不合并/删除 overlay、不改池配置；无外网/ECS/Jenkins/云调用。

- Test/check:
  - [X] performance/runtime/load.py::shared-request-driver
- Assertion scope: runtime/load.py 原小 Locust 驱动迁为共用 JMeter 驱动，mysql/traffic.py 复用同驱动并保留 Boundary 锚定采样；既有 auth-tasks.jmx/office.jmx 的请求语义和断言复用；少新增结构。

- Test/check:
  - [X] bash performance/runtime.sh http
  - [X] bash performance/runtime.sh jvm
- Assertion scope: 200 独立用户基线与 manifest 实际人数，仅用于登录/浏览/混合办公等按用户量统计场景，推送队列/SQL/pool 按自身单位；既有 10/30/50 证据原样保留，可扩展新增 100/200；默认完整 10/30/50/100/200 档（warmup 预热保留；calibrate 保留为历史可选能力，不作本轮门槛）（60 s 预热/600 s 采样），200 后降 10 人恢复 180 s；office 多并行 ThreadGroup 实际线程为各组 VU 之和，区分独立账号人数与并行请求 worker，不把每个 worker 组等同独立用户数或强行大改；条件读取只按实际计算键数（runtime 5×200=1000、auth prime 2×200=400），实际超容量才最小必要分组，不改生产容量；通知条件组保持现有 200/304 分类，带新正文的 200 记 recomputed，304 仅表示条件 304、实际路径未分类，不声称提前命中或完整重算；短批 RPS 用最早 start 到最晚 end（`utc_ms` 为完成时间，start=`utc_ms-elapsed`，不把 `utc_ms` 当 start），错误率按真实失败计数，失败保留报告后验证非零。

- Test/check:
  - [X] performance/runtime/report.py render
- Assertion scope: 以 JMeter 原生界面/聚合/HTML 与 JTL 逐请求真实 elapsed/label/success 及现有 Markdown 查看指标；不建设自定义四指标仪表盘/复杂转换器/录制平台，不专项做回放；原始 CSV/JTL 不可改。

- Coverage note: 以上统一与 200 扩档检查已按实现和归档证据核对；既有 runtime-preflight/http/jvm 三项检查保留不变。

## 原生总计划与容器生命周期检查

- Test/check:
  - [X] performance/load.cmd / performance/load.ps1
- Assertion scope: 打开同一份完整原生 JMeter 总计划，包含登录与任务、通知与日志、HTTP/JVM、MySQL/Hikari 全部既有场景和观测。打开阶段完成计划装载，点击 Start 后开始容器准备、就绪请求和数据种入；开始菜单快捷方式启动普通中文 JMeter。

- Test/check:
  - [X] performance/gui/*.jmx::准备测试环境 / 清理测试环境
  - [X] performance/gui/env_control.py
- Assertion scope: 原生 setUp 调外部脚本启动一个后端容器与一个 MySQL 容器，完成容器就绪与建库迁移，各场景负责合成业务基线、会话和采集；各场景共用同一套容器，按 profile 顺序切换后端。tearDown 保存本轮结果、结束采集并停止两个容器；正常结束、用户停止和准备失败均能执行相应清理。

- Test/check:
  - [X] performance/gui/*.jmx::分档与原生报告
- Assertion scope: 原生线程组默认启用 10/30/50/100/200 档并顺序执行，可逐组启停；持续场景预热 60 s、采样 600 s，200 后 10 人恢复 180 s，登录每档 5 批。GUI 与 CLI 共用测试、断言及参数；原生聚合报告按逐请求 JTL 展示耗时、吞吐及真实错误，历史结果通过原生监听器载入。

- 原生总计划执行类型/阶段备忘：每档准备数据使用前置单线程 `准备 · <线程组>` ThreadGroup + 共享 `performance/gui/prepare-tier.bsh`（原生 `BeanShellSampler` 实现 `Interruptible` 与 `interrupt()`，停止时终止 `prepare-tier` 子进程树；已核实 JMeter 5.6.3 OS Process Sampler/`SystemSampler` 未实现 `Interruptible`），准备成功仍 `SampleResult.setIgnore()`，准备失败/停止不执行后续业务。持续负载每档 10/30/50/100/200 人：预热 60 s、正式 600 s；登录固定 5 批；固定次数功能/预检/校准/对账/索引重启/失效重算/停止采样保持固定次数或单次；恢复观察 180 s（通知 200 档与 runtime/mysql 50、200 档）。阶段与执行类型由原生控制器、线程组和监听器 scope 区分：子树 `ResultCollector(SimpleDataWriter)` 分别写 `auth|office|runtime|mysql-<tier>-warmup.jtl`、`...-formal.jtl`、`...-recovery.jtl` 与固定路径 `...-login.jtl`/`...-fixed.jtl`/`...-checks.jtl`/`...-reconcile.jtl`/`...-journal-create.jtl`/`...-journal-probe.jtl`/`...-invalidation.jtl`/`...-stop.jtl` 等；动作 sampler 标签不变，flow 的 switch label 分派保持正确。根 `全阶段聚合` 写 `results.jtl` 仅供排查；正式阶段用原生 JMeter 打开对应 `*-formal.jtl` 或 `jmeter -g <phase>.jtl -o <dir>`，不把预热/固定路径/恢复与正式阶段混计；采集频率（1/2/10 s）保持不变。

## 归档核对（2026-12-20）

- 已核对统一原生入口、五档配置、夹具与会话隔离、分阶段样本及报告计算；核对依据为实现、既有定向测试记录与三次实际运行归档。
- 原始运行：`performance/archive/20261217t172453Z/`、`performance/archive/20261218t044833Z/`、`performance/archive/20261219t165226Z/`；最终合并记录为第三份归档的 `merge.json`。
- [最终报告](../2026-12-20-add-load-test-business-flows/performance-report.md)：正式样本 310568 条、失败 387 条；全部阶段 375501 条。勾选表示对应检查及断言已核对，实测失败和采集缺项按报告保留。
