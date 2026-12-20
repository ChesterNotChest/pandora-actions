# 性能测试资产索引

本目录包含本轮五个 OpenSpec 性能测试 Change 相关的脚本、证据与报告。所有运行均为本机隔离基线：
JMeter、应用、MySQL、本机推送替身与设施采样同机运行，不报告真实设备/云端送达率。

## 最终交付与归档

- 原始采集 CSV/JTL/日志及 `raw.zip` 保留在运行机器，并已加入忽略规则；Git 维护测试脚本、Markdown 报告、统计图及归档清单。下文原始证据路径用于本机查阅和复算。
- 新建工作副本可使用 `git clone --depth=1 --branch dev https://github.com/ChesterNotChest/pandora-actions.git` 获取当前版本；完整 Git 历史仍包含此前提交过的原始证据。
- 五份计划已归档到 `openspec/changes/archive/2026-12-20-add-load-test-*/`。
- [最终压测报告](../openspec/changes/archive/2026-12-20-add-load-test-business-flows/performance-report.md)：包含登录与任务、通知与日志、HTTP/JVM、MySQL/Hikari、六条业务链混合的五档结果及原生 HTML 入口。
- 正式样本 310568 条、失败 387 条；全部阶段 375501 条。原始运行与合并记录位于 `performance/archive/20261217t172453Z/`、`20261218t044833Z/`、`20261219t165226Z/`。

## 既有实测记录

| Change | 状态 | 交付物与证据 |
|---|---|---|
| `add-load-test-auth-tasks` | 已完成（正式 10/30/50 档与 2 人校准） | `auth-tasks.jmx`、`auth-tasks/`、`auth-tasks.sh`、`auth-tasks.md`、`evidence/auth-tasks/`（校准 `20261215t145919z`、正式 `20261215t153059z`） |
| `add-load-test-notifications-journals` | 已完成（既有日志证据复用；通知与 mixed 2 人校准 + 10/30/50 档） | `office.jmx`、`office/`、`office.sh`、`office.md`、`evidence/office/`（日志 `20261215t150328z`/`20261215t150429z` 保留；新校准 `20261215t162739z`、正式 `20261215t163912z`） |
| `add-load-test-http-jvm` | 已完成（dev 既有设施 B 证据） | `runtime.sh`、`runtime.md`、`runtime/`、`evidence/runtime/`（既有证据） |
| `add-load-test-mysql-hikari` | 已有 10/30/50 档采集证据 | `database.sh`、`database.md`、`mysql/`、`evidence/database/` |

## 汇总报告

- `performance/report.md`：同一 run ID、UTC 窗口、场景标签的模块 A/B 业务样本与设施采样关联表，
  包含 SQL digest 明细、MySQL 全局状态、Hikari MBean、JVM/CPU/GC、Tomcat 线程及 N/A 原因说明。
- `performance/auth-tasks.md`：模块 A 登录/任务列表/条件读取/索引缺失分档结果。
- `performance/office.md`：模块 B 日志（既有）、通知触发/推送预检与校准/列表/未读数/详情/标读、mixed、
  推送对账、排空与观测时差。

## 常用复核命令

```bash
# 离线复核（读取已发布证据，不启动应用）
python performance/auth-tasks/report.py render
for l in login-batch auth-me-probe task-default task-filter task-deep task-full \
  task-stable-early task-invalidated-recompute task-index-miss \
  task-calendar-full task-calendar-stable task-calendar-changed; do
  bash performance/auth-tasks.sh "$l"
done
for l in notification-push-preflight notifications-trigger notifications-push-calibration \
  notifications-list notification-unread-count notifications-detail notification-read \
  journal-create journal-update journal-readback mixed; do
  bash performance/office.sh "$l"
done
python performance/office/report.py render
python performance/report.py
python -m unittest discover -s performance/auth-tasks
```

## 完整原生 JMeter 计划（容器化生命周期）

开始菜单的 `Apache JMeter` 仍是普通中文 Apache JMeter，快捷方式不带任何测试计划或启动任务。双击 `performance\load.cmd` 只做一件事：打开同一个完整原生计划 `performance/gui/完整性能测试.jmx`，**此时不启动任何后端/MySQL 容器、不造数据、不预加载**；等待用户点击绿色 Start。

- **原生计划范围**：同一个 Test Plan 内四个业务/采样领域全部可见、可原生启用/禁用后批量执行：
  - `登录与任务 · 10/30/50/100/200人`（登录批次、身份探测、任务默认/筛选/深分页、热身与正式采样、完整/条件 GET、月视图、失效重算）及 `任务索引重启（受控重启）`；
  - `通知与日志 · 10/30/50/100/200人`（日志创建/更新/回读、通知触发/列表/未读数/详情、混合日历条件读取）、`推送预检与校准（1用户）`、`通知标记已读（独立未读探针）`、每档 `通知推送对账`；
  - `HTTP/JVM 混合负载 · 10/30/50/100/200人` 与 `条件读取失效（HTTP）`；
  - `MySQL/Hikari 同窗负载 · 10/30/50/100/200人` 及对应 `停止 MySQL/Hikari 采样`。
  持续窗口由原生 `RunTime` 控制器按秒执行（60 s 预热、600 s 采样；200 档及运行时 50/200 档保留 10 用户 180 s 恢复观察），登录保持每档 5 批；未出现模块 A/B、设施 A/B、历史 JTL 树、自制入口控制或整轮黑盒 sampler；聚合报告启用 `useGroupName=true`。
- **原生 setUp/tearDown 生命周期**：点击 Start 后，原生 setUp `准备测试环境` 调用 `performance/gui/env_control.py setup`，只启动**一个后端容器 + 一个 MySQL 容器**（复用 `runtime/compose.yaml` 与 `mysql/compose.yaml`，增加 `gui/compose.yaml` 主机端口覆盖），完成容器健康检查与建库迁移；随后各档自行准备 200 用户、12,000 任务及 office 夹具、会话和采集器，再执行实际业务 sampler。MySQL/Hikari 档切到 `prod` profile 并重启**同一个** app 容器（prod 池 30、management 9280、Performance Schema consumers/collector），其余档使用 `dev,loadtest`（dev 池 10、本机推送替身）。SQL/池/JVM 采集与业务在同一个窗口内运行。正常结束或可处理的失败/停止后，原生 tearDown `清理测试环境` 调用同一脚本关闭容器并保留 `outputs/load-test/gui/<run>/` 的 JTL、日志、采集与 manifest。
- **准备阶段中断**：每档的业务数据准备从主线程组移到前置的单线程 `准备 · <线程组>` ThreadGroup，使用共享原生 `BeanShellSampler`（`performance/gui/prepare-tier.bsh`，实现 JMeter `Interruptible` 并提供脚本 `interrupt()` 终止 `env_control.py prepare-tier` 子进程树；Windows 用 `taskkill /PID <pid> /T /F`，其他平台用 `destroyForcibly`）并传入 `domain tier`。核实 JMeter 5.6.3 的 OS Process Sampler 类为 `org.apache.jmeter.protocol.system.SystemSampler`，其未实现 `Interruptible`（属性含 `SystemSampler.command/arguments/timeout` 等），故不单独用它做可停止的准备。准备成功仍 `SampleResult.setIgnore()` 排除环境样本；`env_control.py prepare-tier` 同步写 `env.properties` 供下一步加载。点击原生 Stop/StopTestNow 时准备线程及其子进程立即退出，主业务线程组不会执行。
- **原生阶段/执行类型报告**：总计划根保留 `全阶段聚合` 写 `guiJtl`（默认 `results.jtl`，含全部阶段，不能当作正式阶段统计）。每个预热/正式/恢复 `RunTime`、固定次数路径 `GenericController` 或固定线程组内放置子树 `ResultCollector(SimpleDataWriter)`，按监听器 scope 分别写独立 JTL：持续阶段 `auth|office|runtime|mysql-<tier>-warmup.jtl`（60 s）与 `...-formal.jtl`（600 s），恢复 `*-200-recovery.jtl`（auth/office）与 `*-50-recovery.jtl`/`*-200-recovery.jtl`（runtime/mysql，180 s），固定次数路径写 `auth-<tier>-login.jtl`（5 批）、`auth-<tier>-checks.jtl`、`auth-<tier>-invalidation.jtl`、`office-<tier>-fixed.jtl`、`office-<tier>-reconcile.jtl`、`runtime|mysql-<tier>-fixed.jtl`、`...-journal-create.jtl`、`...-journal-probe.jtl`、`mysql-<tier>-stop.jtl` 等。动作 sampler 标签保持不变，`auth-tasks/flow.groovy`、`office/flow.groovy`、`runtime/load.groovy` 的 switch 分派无需改写；查看正式阶段请用原生 JMeter 打开对应 `*-formal.jtl` 或 `jmeter -g <phase>.jtl -o <dir>`，不要把预热、固定路径与正式阶段混读。采集频率（1/2/10 s）与各档位、登录 5 批、固定校验次数保持不变。
- **CLI 同计划**：`bash performance/load.sh run` 现在直接以非 GUI 方式运行同一个 `performance/gui/完整性能测试.jmx`，按本次 run 目录写入三行独立的 `session.properties`（`guiRepo`/`guiRunDir`/`guiJtl`）并以 `-q` 传入，调用 `jmeter.bat` 前清除 `JMETER_BIN` 环境变量冲突；结果写入 `outputs/load-test/cli/<run>/`。`run` 不启动四套栈，生命周期完全由计划原生 setUp/tearDown 管理同一对容器。与 GUI 共用同一套用例、配置和容器生命周期；源计划默认所有 10/30/50/100/200 档全部启用并使用正式轮次/采样规模，不做探索裁剪。JMeter 退出后 CLI 调用 `performance/business-flows/checks.py unified-run` 校验五个业务域 × 五档的正式 JTL 均存在且有样本、无 `prepared-*.failed` 准备失败标记且 JTL 无失败样本；异常时返回非零并保留本 run 目录原始证据。
- 旧结果用 JMeter 原生监听器打开 JTL；旧 `NativeJtlGui`、自制历史扫描树、实时聚合注入和探索型四份单业务计划均已删除。`outputs/load-test/gui/` 为忽略区，仅保留本次运行产物与验证截图/日志。

## 复现说明与环境变量

两个模块运行器都需要：`DB_HOST`、`DB_PORT`、`DB_ADMIN_USER`、`DB_ADMIN_PASSWORD`、`DB_USER`、
`DB_PASSWORD`、`JAVA_HOME`（JDK 17，JMeter Groovy 引擎需要）、`JMETER_BIN`（Apache JMeter 5.6.3）、
`APP_PORT`。应用以 `dev,loadtest` profile 启动：`loadtest` 仅装配本机记录型 `@Primary
NotificationPushPort`、`/__loadtest/push/*` 控制端点与 `/__loadtest/metrics` MBean 快照端点，
不启用真实 EMAS 配置；正式环境不激活该 profile。

## 采集缺口（均已写入报告）

- Hikari acquire 毫秒、timeout 计数器 MBean 未暴露，N/A；max 值 `10(config)` 来自
  `application-dev.yml`，非运行时观测值。
- Windows 无 `ss`：Recv-Q/accept backlog 为 N/A；RSS、主机磁盘 I/O、GC 单次最长暂停未采集。
- SQL 窗口 P95 仅保留 performance_schema digest 累计值，N/A；扫描行、锁时间、锁等待/死锁增量可取。
- 旧日志证据与旧 2 人校准（`20261215t145919z`）产生于设施采样接入前，设施列 N/A，未与其它窗口关联。

## 统一方案与 200 人扩档（实现与使用）

- 统一走 JMeter：`performance/runtime/load.py` 已改为共用 JMeter 驱动（`load.jmx`+`load.groovy`），`performance/mysql/traffic.py` 复用同一驱动并保留 `Boundary` 锚定；既有 `auth-tasks.jmx`/`office.jmx` 业务脚本继续，不重写业务动作与断言。
- 统一 CLI 入口 `performance/load.sh`：`build|run|render`。`build` 沿用 `performance/runtime.sh build`；`run` 复用完整原生计划 `performance/gui/完整性能测试.jmx` 和相同 setUp/tearDown 两容器（一后端 + 一 MySQL）生命周期，默认全部 10/30/50/100/200 档与正式规模，不再走 host JVM 混合编排，也不手工启停旧数据库容器；`render` 保留原报告渲染。既有 `performance/mysql/compose.yaml` overlay、`runtime/compose.yaml`、`dev`/`prod` profile、prod 池 30/dev 池 10 与性能模式采集语义均保留。原分项脚本 `auth-tasks.sh`、`office.sh`、`runtime.sh`、`database.sh` 保留用于针对性复核/构建，但统一 CLI/GUI 以完整计划为准，`calibrate` 仅为历史可选能力，不作门槛。
- 基线扩到 200 个独立用户（20 部门/40 团队/12000 任务/权限/历史通知完整，每用户独占账号）；office 扩展为 200 客户授权、创始人 201、未读探针 202（ID 由用户数派生，旧 50/51/52 证据仍可校验）。200 只适用于登录、浏览与混合办公等按用户量统计场景，推送队列/触发量、SQL/锁/pool 按本来指标单位，不机械套 200；office 多并行 ThreadGroup 实际线程为各组 VU 之和，区分独立账号人数与并行请求 worker，不把每个 worker 组等同独立用户数。
- 档位保留既有 10/30/50 证据原样，默认完整 10/30/50/100/200 档；正式 runner 每档 60 s 预热/600 s 采样，200 后降 10 人恢复观察 180 s；实测项未跑不得勾选。各脚本支持显式档位，例如 `bash performance/runtime.sh measure 200`、`bash performance/auth-tasks.sh measure 200`；不带档位即完整五档。目录 `<run>/<vu>` 为既有产物布局，旧 10/30/50 原始证据原样保留。
- 条件读取不预设 1024 分窗：按实际计算 distinct 键（runtime 5 键×200=1000、auth prime 2 键×200=400），仅实际超容量时最小必要分组，绝不调整生产容量。
- 计量与查看：auth/office 样本 `utc_ms` 为完成时间，报告用真实起止（start=`utc_ms-elapsed`，end=`utc_ms`）计算 RPS，不再用 max(completion)-min(completion) 高估短批；runtime 样本 `utc_ms` 为请求开始时间。错误率按真实失败计数；失败保留报告后验证返回非零；原始 CSV/JTL 不改。JTL 逐请求记录真实 HTTP 的 label/elapsed/success/threadName（`session-setup` 等无 HTTP 复用准备已忽略，不伪造流量）。
- 原生 JMeter 查看：各 phase 的 JTL 独立保存（如 auth/office 的 `warmup.jtl`、`tasks.jtl` 与 runtime/mysql 的 `jtl/<window>.jtl`），请按 phase 单独用 JMeter 打开或用原生 `jmeter -g <phase>.jtl -o <dir>` 生成 HTML，不要把预热和正式同名 label 混在一个报告里。核心接口看人数/响应时间/吞吐/错误率四项指标；不建设自定义仪表盘/转换器/录制平台，不测 Web/录制、不做安全加固或业务 SQL 优化。旧 GUI/自制 `NativeJtlGui`、历史 JTL 扫描树与实时聚合注入已删除，历史结果统一用原生监听器载入 JTL。
- 全部本机隔离、本地替身，无真实设备/ECS/Jenkins/云；`当前状态` 表中既有实测事实与原证据文件保持不变。
- 统一计划索引 `task-index-miss` 的 prime/replay/control 通过 `env_control.py task-fetch` 读取 collector 只读权限下的 `performance_schema.table_io_waits_summary_by_table` 并写入 `index/1/windows.csv`，`flow.groovy` 断言 replay `task_fetch>0`、control `task_fetch=0`；200 档混合会话准备阶段使用共享登录并发门限（32）避免窗口前压满共享后端连接池，窗口内业务负载与 60/600 秒计时不变。
- 审查补测归档位于 `performance/archive/20261218t044833Z/` 与 `performance/archive/20261219t165226Z/`，各含脱敏 `raw.zip`、`manifest.json`、`samples-summary.csv` 与合并记录；`python performance/archive/recompute_merge.py --merge <merge.json>` 可从归档 raw 独立重算样本数、失败数与整体指标。
