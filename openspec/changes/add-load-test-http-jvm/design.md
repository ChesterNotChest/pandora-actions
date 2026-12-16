# Design

## Context

设施 B 使用统一运行编号、版本、数据基线、并发档和采样起止时间关联四组记录。

## Goals / Non-Goals

提供 HTTP 线程、JVM 和主机资源采集步骤，形成与各接口时间对齐的观测表。 范围限定为核心接口负载和同步观测，排除扩展专项及生产调优。

## Decisions

- 主要交付 performance/runtime.md。通过测试环境现有容器指标、JMX 和系统监控每 5 秒采样。记录实例、核数、线程上限及堆配置。高档混合流量结束后回到低档观察 3 分钟。
- 模块 A 提供账号和会话约定，两组设施同步采集模块 A、B 的流量。先以 1～5 人校验，再按 10、30、50 人分档。持续场景预热 1 分钟、采样 10 分钟，集中登录及单次写入记录实际批次窗口。
- 每档记录并发人数、样本数、平均耗时、P95、请求数每秒和错误率。HTTP 或业务断言失败按请求去重，合法 304 计成功。登录、任务组合查询、通知、日志 P95 暂参考 2 s、1 s、300 ms、1 s，非预期错误率参考低于 0.1%。

## Risks / Trade-offs

缺失指标标明来源与影响，禁止以零代替。各档恢复数据基线，分离预热及夹具请求。记录批次样本量，避免把单次写入的峰值外推为持续吞吐。

## 复审修订口径

本节优先于前述采样与采集约定。

预检隔离应用的 PID、实例路由、CPU 核数/内存、堆限额、Tomcat 最大线程和部署参数。测试实例启用 server.tomcat.mbeanregistry.enabled=true，经本地 Attach/JMX 读取 Catalina:type=ThreadPool,name=* 的 currentThreadsBusy/currentThreadCount/maxThreads；读取 GlobalRequestProcessor 的 requestCount/errorCount 增量。Linux 以 ss -lnt 对监听端口记录 Recv-Q，作为 accept backlog 观测，与 JMeter 在途请求和超时分类配对。JMX 读取 java.lang:type=Memory 的 HeapMemoryUsage、java.lang:type=OperatingSystem 的 ProcessCpuTime，java.lang:type=GarbageCollector,name=* 的 CollectionCount/CollectionTime，pidstat -rud -p PID 5 记录进程 CPU/RSS，vmstat 5 记录主机 CPU。测试启动时启用 -Xlog:gc* 获取实际 GC 暂停事件。短登录批次记录批次前后 ProcessCpuTime 差值。核查以上通道实际可读，缺失项标 N/A 和原因，不填零。

同 run ID/实例/标签/角色/查询/并发档对齐线程、内存、CPU、GC 与 JMeter P95，按首读、稳定提前 304 和失效重算分组。冷启动首轮与稳定窗分开，高档混合降至低档后记 3 分钟及末分钟与低档基线对比。performance/runtime.md 输出时间序列、样本数、200/304 状态、有效时长、错误类别、CPU/堆/GC 字段单位、N/A 原因和原始样本引用，交模块 B。

按 UTC/NTP 对齐 run ID、标签、角色、查询页、实际 VU、冷暖缓存与实例、预热/采样/降载和批次时间。首读及主动刷新普通 GET，轮询复用同查询 ETag。独立统计普通 200、稳定提前 304、失效后完整重算（可能仍为 304）。稳定组冻结相关写入，变化以业务路径提交并记录时间。每档恢复快照、清会话并预热单实例 1024 项 LRU，记录实际路由与键集。报告保存脱敏 JTL/CSV、JMX/参数、版本、角色与数据基线及机器/部署/池配置。以有效窗口剔除预热和探测，记录时长、样本量、均值、P95（原始样本排序 ceil(0.95×n)）、吞吐和 HTTP/业务错误率（失败请求去重除以有效请求），缺失标 N/A。

复审补充细则。使用 Bash 巡检脚本采集每 5 秒一行，稳态 10 分钟预期约 120 点，按 10、30、50 VU 逐档输出，先用 1～5 VU 校准端口、PID、JVM 指标及 UTC 时间。

预检本地 Attach/jcmd、pidstat、vmstat、ss 及目标 PID。runtime.md 写每窗实际点数、采样失败、指标来源/单位、复测字段、GC 日志起止及原始文件。GC 单次暂停取日志事件，JMX 仅用于次数及累计时间。

## 统一化与 200 人扩档修订（计划）

### 一键入口与既有配置

- `performance/load.sh`（新，一键入口）：顺序调用构建、启动现有本机隔离栈、执行各场景/档位、清理；一次只运行一套后端，不并开四套。build 复用现有构建入口。
- 保留既有 `performance/mysql/compose.yaml` overlay 与 `performance/runtime/compose.yaml`，不合并/删除 overlay；保留现有 `dev`/`prod` profile 与连接池配置（设施 prod 池 30、dev 池 10 均不改）；保留 MySQL performance_schema/consumers/history_long、management 端点与现有采集。
- 全部本机隔离、本地推送替身、无外网/ECS/Jenkins/云调用。

### 共用 JMeter 请求驱动（替换 Locust 流量）

- 既有业务 JMeter 继续：`performance/auth-tasks.jmx`+`flow.groovy`、`performance/office.jmx`+`flow.groovy`，不重写业务动作与断言。
- `performance/runtime/load.py` 的原小 Locust 请求混合迁为共用 JMeter 驱动，并保留其窗口/采样驱动职责；由 `performance/mysql/traffic.py` 复用同一驱动（保留 `Boundary` 锚定采样）。少新增结构，不另起整套设施压测体系。
- `performance/mysql/database.py` 的采集（digest 快照、pool、iostat）与 `facility.py`（MySQL digest/global status/app metrics）复用不变。

### 分档、回落与 200 用户

- 既有 10/30/50 证据与档位原样保留；档位表可扩展新增 100/200。本轮新增运行：2 人校准 + 200 人正式（按用户量场景；预热 60 s、采样 600 s）；200 采样后降 10 人恢复观察 180 s；`runtime/load.py` 的 recovery 按档位驱动而非写死 vu==50。
- 200 独立用户基线来自模块 A 的 `fixture.py`（见 `add-load-test-auth-tasks`）；设施窗口复用同一基线与 manifest 实际人数，不再按 50 账号/写死 VU。200 主要适用于登录、浏览与混合办公等按用户量统计场景；推送队列/触发量、SQL/pool 等按自身单位报告，不机械套 200。
- office 现有多个并行 ThreadGroup 各带 VU，实际线程数为各组 VU 之和（VU×组数）。需区分独立账号人数与并行请求 worker；不把每个 worker 组等同独立用户数或强行大改，按原业务节奏调度总用户会话。
- 条件读取容量不预设 1024 分窗：按实际计算 distinct 键（runtime 5 键×200=1000、auth prime 2 键×200=400），仅实际超容量时做最小必要分组并记录实际键数，绝不调整生产容量。

### 计量修正与报告

- 短批 RPS 用最早 start 到最晚 end：现有样本 `utc_ms` 为完成时间，start=`utc_ms-elapsed_ms`、end=`utc_ms`，不把 `utc_ms` 当 start；修正顶层 `report.py` 的起始跨度，原始 CSV 不改。错误率按真实失败计数，不写死 0；有失败仍保留报告再使验证返回非零。
- 重点是以 JMeter 原生界面/聚合/HTML 完整查看指标：JTL 逐请求真实 elapsed/label/success 等可见；配合现有 Markdown（`performance/runtime.md`、`performance/report.md` 等）。不建设自定义四指标仪表盘、复杂转换器或录制平台，也不专项做回放（现有 JMX 可重跑、JTL 可打开报告）；原始 CSV/JTL 不可改。
- 保留既有 `runtime.sh` 的 `runtime-preflight/http/jvm` 复核入口与旧 `evidence/runtime/**` 不变。
