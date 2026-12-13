# Test Plan

## 设施 B机械检查

skip_specs: true，无规格场景映射。以下为待实现的机械检查；执行结果记录在运行报告中。

说明（非执行检查）：`performance/runtime.md::http` 与 `performance/runtime.md::jvm` 是交付文档章节，不作为运行检查；实际机械检查为下方 `performance/runtime.sh` 命令。

- Test/check:
  - [ ] bash performance/runtime.sh runtime-preflight
- Assertion scope: 预检隔离应用的 PID、实例路由、CPU 核数/内存、堆限额、Tomcat 最大线程和部署参数。测试实例启用 server.tomcat.mbeanregistry.enabled=true，经本地 Attach/JMX 读取 Catalina:type=ThreadPool,name=* 的 currentThreadsBusy/currentThreadCount/maxThreads；读取 GlobalRequestProcessor 的 requestCount/errorCount 增量。Linux 以 ss -lnt 对监听端口记录 Recv-Q，作为 accept backlog 观测，与 JMeter 在途请求和超时分类配对。JMX 读取 java.lang:type=Memory 的 HeapMemoryUsage、java.lang:type=OperatingSystem 的 ProcessCpuTime、java.lang:type=GarbageCollector,name=* 的 CollectionCount/CollectionTime；pidstat -rud -p PID 5 记录进程 CPU/RSS，vmstat 5 记录主机 CPU。测试启动时启用 -Xlog:gc* 获取实际 GC 暂停事件。短登录批次记录批次前后 ProcessCpuTime 差值。核查以上通道实际可读，缺失项标 N/A 和原因，不填零。

- Test/check:
  - [ ] bash performance/runtime.sh http
- Assertion scope: 按实例对照在途请求、线程忙闲、排队、超时与接口 P95，比较低档基线、高档和回低档末分钟的积压及延迟。同 run ID/实例/标签/角色/查询/并发档对齐线程、内存、CPU、GC 与 JMeter P95，按首读、稳定提前 304 和失效重算分组；冷启动首轮与稳定窗分开，高档混合降至低档后记 3 分钟及末分钟与低档基线对比。

- Test/check:
  - [ ] bash performance/runtime.sh jvm
- Assertion scope: 比较登录与混合窗口的进程及主机 CPU、堆使用、进程内存、GC 次数和暂停增量，标出暂停与延迟重叠区间及降载趋势。GC 单次暂停取日志事件时间戳，JMX 仅用于次数及累计时间。短登录批次补采批次前后 ProcessCpuTime 差值。

- Coverage note: 上述检查待实现。使用 Bash 巡检脚本采集每 5 秒一行，稳态 10 分钟预期约 120 点，按 10、30、50 VU 逐档输出，先用 1～5 VU 校准端口、PID、JVM 指标及 UTC 时间。performance/runtime.md 每窗记录实际点数、采样失败、指标来源/单位、复测字段、GC 日志起止及原始文件引用，交模块 B。
