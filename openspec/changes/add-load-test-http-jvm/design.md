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
