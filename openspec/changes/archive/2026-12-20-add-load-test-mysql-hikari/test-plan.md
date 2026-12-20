# Test Plan

## 设施 A机械检查

skip_specs: true，无规格场景映射。勾选表示对应检查及断言已核对；执行结果记录在运行报告中。

说明（非执行检查）：`performance/database.md::mysql` 与 `performance/database.md::pool` 是交付文档章节，不作为运行检查；实际机械检查为下方 `performance/database.sh` 命令。

- Test/check:
  - [x] bash performance/database.sh mysql-preflight
- Assertion scope: 测试专用 MySQL 按实际版本以 performance_schema=ON 启动，先验证 V67 的 tasks、notifications、authorization 三个 scope。根账号仅在独立测试库启用 statements_digest、events_statements_current、events_statements_history_long、events_transactions_current、events_transactions_history_long 消费者及 statement/transaction TIMED instruments，采集账号仅授予所需 Performance Schema 表的 SELECT 以及查看 InnoDB 状态所需 PROCESS。预检两个 history_long 容量均超过试跑峰值每秒事件数乘采样间隔并留一倍余量；核查 @@performance_schema、@@max_connections、Hikari maximumPoolSize/connectionTimeout 及 pool 标签可读；缺失项标 N/A 和原因。

- Test/check:
  - [x] bash performance/database.sh mysql
- Assertion scope: 每 5 秒采样 events_statements_summary_by_digest 累计差值、data_lock_waits、`information_schema.INNODB_METRICS` 的 `lock_deadlocks`（MySQL 8.4 已移除 `SHOW GLOBAL STATUS` 的 `Innodb_deadlocks`）；事务按 THREAD_ID 与 EVENT_ID..END_EVENT_ID 区间关联语句 TIMER_WAIT，嵌套事件仅作回退，关联缺口标 N/A 而非 0，从 events_statements_history_long 按 TIMER_WAIT 计算每窗口 SQL P95，缓冲丢失标 N/A。按 SQL digest 统计执行次数、窗口 P95 耗时与扫描行；按实例时间窗记录锁等待采样、死锁增量和主机磁盘 I/O（iostat -dx 5）。日志写入事务耗时取自 Performance Schema 事务历史，按线程和事件关联写入语句。对各档最耗时的查询核查执行计划，对照任务筛选、通知和日志写入窗口。输出 performance/database.md，逐 run ID/实例/档位/请求标签列请求数、SQL digest/类型及次数、窗口 P95 毫秒、扫描行、锁等待采样、死锁窗口增量、磁盘及池采集单位和来源；分开完整/关联 SQL、认证权限 SQL、修订 SELECT/UPDATE，检查稳定命中组每请求列表 SQL 降低及写入事务的修订行竞争，交模块 B。

- Test/check:
  - [x] bash performance/database.sh pool
- Assertion scope: 应用使用隔离环境 prod profile，记录实际 Hikari maximumPoolSize、connectionTimeout 与 MySQL max_connections。从仅环回开放的测试 Actuator metrics 读取 hikaricp.connections.active、idle、pending、max、acquire 和 timeout，按 pool 标签确认指标存在；获取耗时用窗口 SUM/COUNT 差值。每 5 秒采样，连续三点 pending>0 标持续等待，任何超时或新增死锁单列；检查 active/max 比值，定位连续等待时段并对照长事务与接口 P95。

- Coverage note: 上述为既有检查。预检两个 history_long 容量均超过试跑峰值每秒事件数乘采样间隔并留一倍余量。每个窗口边界执行唯一标记 SQL，同步记录 UTC，通过其 TIMER_START/TIMER_END 将 P_S 相对计时锚定到采样窗；重复标记验证漂移，标记缺失、覆盖或计时关闭则标 N/A。用事务事件区间 THREAD_ID 与 EVENT_ID/END_EVENT_ID 关联嵌套语句，从 events_statements_history_long 按 TIMER_WAIT 计算每窗口 SQL P95，缓冲丢失标 N/A。Hikari active、max 与 active/max 按同点计算，timeout 用 COUNT 增量，acquire 用 TOTAL_TIME/COUNT 增量，记录实际单位。测试启动使用 management.endpoints.web.exposure.include=health,info,metrics，独立管理端口绑定 127.0.0.1；按测试库 schema 和 digest 清单筛选，排除采集、标记、预检及健康检查。

## 统一与 200 人扩档检查

- Test/check:
  - [X] performance/mysql/traffic.py::shared-request-driver
- Assertion scope: 复用 runtime/load.py 迁出的共用 JMeter 驱动施加设施 A 窗口流量并去除 Locust；保留 Boundary 标记锚定与 drift 复核；既有 auth-tasks.jmx/office.jmx 的请求语义和断言复用。

- Test/check:
  - [X] bash performance/database.sh mysql
  - [X] bash performance/database.sh pool
  - [X] bash performance/database.sh mysql-preflight
- Assertion scope: 保留既有 mysql compose overlay、runtime compose、dev/prod profile、prod 池 30 与 dev 池 10 配置及采集，不合并/删除 overlay、不改池配置；既有 10/30/50 证据原样保留，可扩展新增 100/200；默认完整 10/30/50/100/200 档（warmup 预热保留；calibrate 保留为历史可选能力，不作本轮门槛）（60 s 预热/600 s 采样），200 后降 10 人恢复 180 s；200 独立用户基线仅用于登录/浏览/混合办公等按用户量场景，SQL/锁、连接池、触发量/队列按自身单位，不机械套 200；实际计算 distinct 键（runtime 5×200=1000、auth prime 2×200=400），仅实际超容量时最小必要分组，不改生产容量；SQL 窗口 P95/锁/死锁/池指标复用采集，不裁剪 N/A 原因；短批 RPS 用最早 start 到最晚 end（`utc_ms` 为完成时间，start=`utc_ms-elapsed`，不把 `utc_ms` 当 start），错误率按真实失败计数，失败保留报告后验证非零。

- Test/check:
  - [X] python performance/mysql/report.py render
- Assertion scope: 以 JMeter 原生界面/聚合/HTML 与 JTL 逐请求真实 elapsed/label/success 及现有 Markdown 查看指标并保留 MySQL/SQL 与 Hikari 观测；不建设自定义四指标仪表盘/复杂转换器/录制平台，不专项做回放；原始 CSV/JTL 不可改。

- Coverage note: 以上统一与 200 扩档检查已按实现和归档证据核对；既有 mysql-preflight/mysql/pool 检查保留。

## 原生总计划与容器生命周期检查

- Test/check:
  - [X] performance/load.cmd / performance/load.ps1
- Assertion scope: 打开同一份原生 JMeter 总计划，包含登录与任务、通知与日志（含 mixed-calendar/mixed-journal 与 founder-observer，观察者为独立账号）、HTTP/JVM、MySQL/Hikari 已接入场景和观测。打开阶段完成计划装载，点击 Start 后开始容器准备、就绪请求和数据种入；开始菜单快捷方式启动普通中文 JMeter。

- Test/check:
  - [X] performance/gui/*.jmx::准备测试环境 / 清理测试环境
  - [X] performance/gui/env_control.py
- Assertion scope: 原生 setUp 调外部脚本启动一个后端容器与一个 MySQL 容器，完成容器就绪与建库迁移，各场景负责合成业务基线、会话和采集；各场景共用同一套容器，按 profile 顺序切换后端。prepare、推送校验或对账失败实际阻止后续业务请求；tearDown 保存本轮结果、结束采集并停止两个容器；正常结束、用户停止和准备失败均能执行相应清理。

- Test/check:
  - [X] performance/gui/*.jmx::分档与原生报告
- Assertion scope: 原生线程组默认启用 10/30/50/100/200 档并顺序执行，可逐组启停；持续场景预热 60 s、采样 600 s，200 后 10 人恢复 180 s，登录每档 5 批。GUI 与 CLI 共用测试、断言及参数；原生聚合报告按逐请求 JTL 展示耗时、吞吐及真实错误，历史结果通过原生监听器载入。

- 原生总计划执行类型/阶段备忘：每档准备数据使用前置单线程 `准备 · <线程组>` ThreadGroup + 共享 `performance/gui/prepare-tier.bsh`（原生 `BeanShellSampler` 实现 `Interruptible` 与 `interrupt()`，停止时终止 `prepare-tier` 子进程树；已核实 JMeter 5.6.3 OS Process Sampler/`SystemSampler` 未实现 `Interruptible`），准备成功仍 `SampleResult.setIgnore()`，准备失败/停止不执行后续业务；统一 JMX 的 office 线程组采用 N 业务用户 + 1 独立观察者的原生 controller 分支，mixed-calendar/mixed-journal 与通知动作在同一正式窗口执行，独立 office runner 保留。持续负载每档 10/30/50/100/200 人：预热 60 s、正式 600 s；登录固定 5 批；固定次数功能/预检/校准/对账/索引重启/失效重算/停止采样保持固定次数或单次；恢复观察 180 s（通知 200 档与 runtime/mysql 50、200 档）。阶段与执行类型由原生控制器、线程组和监听器 scope 区分：子树 `ResultCollector(SimpleDataWriter)` 分别写 `auth|office|runtime|mysql-<tier>-warmup.jtl`、`...-formal.jtl`、`...-recovery.jtl` 与固定路径 `...-login.jtl`/`...-fixed.jtl`/`...-checks.jtl`/`...-reconcile.jtl`/`...-journal-create.jtl`/`...-journal-probe.jtl`/`...-invalidation.jtl`/`...-stop.jtl` 等；动作 sampler 标签不变，flow 的 switch label 分派保持正确。根 `全阶段聚合` 写 `results.jtl` 仅供排查；正式阶段用原生 JMeter 打开对应 `*-formal.jtl` 或 `jmeter -g <phase>.jtl -o <dir>`，不把预热/固定路径/恢复与正式阶段混计；采集频率（1/2/10 s）保持不变。

## 归档核对（2026-12-20）

- 已核对统一原生入口、五档配置、夹具与会话隔离、分阶段样本及报告计算；核对依据为实现、既有定向测试记录与三次实际运行归档。
- 原始运行：`performance/archive/20261217t172453Z/`、`performance/archive/20261218t044833Z/`、`performance/archive/20261219t165226Z/`；最终合并记录为第三份归档的 `merge.json`。
- [最终报告](../2026-12-20-add-load-test-business-flows/performance-report.md)：正式样本 310568 条、失败 387 条；全部阶段 375501 条。勾选表示对应检查及断言已核对，实测失败和采集缺项按报告保留。
