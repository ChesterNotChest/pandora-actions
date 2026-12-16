# 性能测试资产索引

本目录包含本轮四个 OpenSpec 性能测试 Change 相关的脚本、证据与报告。所有运行均为本机隔离基线：
JMeter、应用、MySQL、本机推送替身与设施采样同机运行，不报告真实设备/云端送达率。

## 当前状态

| Change | 状态 | 交付物与证据 |
|---|---|---|
| `add-load-test-auth-tasks` | 已完成（正式 10/30/50 档与 2 人校准） | `auth-tasks.jmx`、`auth-tasks/`、`auth-tasks.sh`、`auth-tasks.md`、`evidence/auth-tasks/`（校准 `20261215t145919z`、正式 `20261215t153059z`） |
| `add-load-test-notifications-journals` | 已完成（既有日志证据复用；通知与 mixed 2 人校准 + 10/30/50 档） | `office.jmx`、`office/`、`office.sh`、`office.md`、`evidence/office/`（日志 `20261215t150328z`/`20261215t150429z` 保留；新校准 `20261215t162739z`、正式 `20261215t163912z`） |
| `add-load-test-http-jvm` | 已完成（dev 既有设施 B 证据） | `runtime.sh`、`runtime.md`、`runtime/`、`evidence/runtime/`（既有证据） |
| `add-load-test-mysql-hikari` | 未完成（由其他负责人处理；本工作区无 `database.sh`/`database.md`，tasks 0/6、test-plan 0/3） | 本轮 `performance/report.md` 中已提供同窗口 MySQL/Hikari 本机采样与 N/A 缺口说明，不替代该 Change 的独立交付 |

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
- 一键入口 `performance/load.sh`：`build|up|run|down|render`。`run` 按 `auth -> office -> runtime -> database` 顺序调用，不同时并开四套后端；`trap` 在失败时也清理本轮本地 MySQL 容器。保留既有 `performance/mysql/compose.yaml` overlay、运行时 compose、`dev`/`prod` profile、prod 池 30/dev 池 10 配置及现有采集，不合并/删除 overlay、不改池配置。
- 基线扩到 200 个独立用户（20 部门/40 团队/12000 任务/权限/历史通知完整，每用户独占账号）；office 扩展为 200 客户授权、创始人 201、未读探针 202（ID 由用户数派生，旧 50/51/52 证据仍可校验）。200 主要用于登录、浏览与混合办公等按用户量统计场景，推送队列/触发量、SQL/pool 按自身单位，不机械套 200；office 多并行 ThreadGroup 实际线程为各组 VU 之和，区分独立账号人数与并行请求 worker，不把每个 worker 组等同独立用户数。
- 档位保留既有 10/30/50 证据原样，代码可扩展运行 100/200；本轮新增 2 人校准 + 200 人正式（用户量场景；60 s 预热/600 s 采样），200 后降 10 人恢复观察 180 s。各脚本支持显式档位，例如 `bash performance/runtime.sh measure 200`、`bash performance/auth-tasks.sh measure 200`。
- 条件读取不预设 1024 分窗：按实际计算 distinct 键（runtime 5 键×200=1000、auth prime 2 键×200=400），仅实际超容量时最小必要分组，绝不调整生产容量。
- 计量与查看：auth/office 样本 `utc_ms` 为完成时间，报告用真实起止（start=`utc_ms-elapsed`，end=`utc_ms`）计算 RPS，不再用 max(completion)-min(completion) 高估短批；runtime 样本 `utc_ms` 为请求开始时间。错误率按真实失败计数；失败保留报告后验证返回非零；原始 CSV/JTL 不改。JTL 逐请求记录真实 HTTP 的 label/elapsed/success/threadName（`session-setup` 等无 HTTP 复用准备已忽略，不伪造流量）。
- 原生 JMeter 查看：各 phase 的 JTL 独立保存（如 auth/office 的 `warmup.jtl`、`tasks.jtl` 与 runtime/mysql 的 `jtl/<window>.jtl`），请按 phase 单独用 JMeter 打开或用原生 `jmeter -g <phase>.jtl -o <dir>` 生成 HTML，不要把预热和正式同名 label 混在一个报告里。不建设自定义仪表盘/转换器/录制平台。
- 全部本机隔离、本地替身，无真实设备/ECS/Jenkins/云；`当前状态` 表中既有实测事实与原证据文件保持不变。
