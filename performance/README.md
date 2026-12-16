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
