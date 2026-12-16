# Test Plan

## 设施 B机械检查

skip_specs: true，无规格场景映射。以下为机械检查；执行结果记录在运行报告中。

说明（非执行检查）：`performance/runtime.md::http` 与 `performance/runtime.md::jvm` 是交付文档章节，不作为运行检查；实际机械检查为下方 `performance/runtime.sh` 命令。

- Test/check:
  - [X] bash performance/runtime.sh runtime-preflight
- Assertion scope: 预检隔离应用的 PID、实例路由、CPU 核数/内存、堆限额、Tomcat 最大线程和部署参数。测试实例启用 server.tomcat.mbeanregistry.enabled=true，经本地 Attach/JMX 读取 Catalina:type=ThreadPool,name=* 的 currentThreadsBusy/currentThreadCount/maxThreads；读取 GlobalRequestProcessor 的 requestCount/errorCount 增量。Linux 以 ss -lnt 对监听端口记录 Recv-Q，作为 accept backlog 观测，与 JMeter 在途请求和超时分类配对。JMX 读取 java.lang:type=Memory 的 HeapMemoryUsage、java.lang:type=OperatingSystem 的 ProcessCpuTime、java.lang:type=GarbageCollector,name=* 的 CollectionCount/CollectionTime；pidstat -rud -p PID 5 记录进程 CPU/RSS，vmstat 5 记录主机 CPU。测试启动时启用 -Xlog:gc* 获取实际 GC 暂停事件。短登录批次记录批次前后 ProcessCpuTime 差值。核查以上通道实际可读，缺失项标 N/A 和原因，不填零。

- Test/check:
  - [X] bash performance/runtime.sh http
- Assertion scope: 按实例对照在途请求、线程忙闲、排队、超时与接口 P95，比较低档基线、高档和回低档末分钟的积压及延迟。同 run ID/实例/标签/角色/查询/并发档对齐线程、内存、CPU、GC 与 JMeter P95，按首读、稳定提前 304 和失效重算分组；冷启动首轮与稳定窗分开，高档混合降至低档后记 3 分钟及末分钟与低档基线对比。

- Test/check:
  - [X] bash performance/runtime.sh jvm
- Assertion scope: 比较登录与混合窗口的进程及主机 CPU、堆使用、进程内存、GC 次数和暂停增量，标出暂停与延迟重叠区间及降载趋势。GC 单次暂停取日志事件时间戳，JMX 仅用于次数及累计时间。短登录批次补采批次前后 ProcessCpuTime 差值。

- Coverage note: 上述检查已实现。使用 Bash 巡检脚本采集每 5 秒一行，稳态 10 分钟预期约 120 点，按 10、30、50 VU 逐档输出，先用 1～5 VU 校准端口、PID、JVM 指标及 UTC 时间。performance/runtime.md 每窗记录实际点数、采样失败、指标来源/单位、复测字段、GC 日志起止及原始文件引用，交模块 B。

## 统一与 200 人扩档检查（未实现，未勾选）

- Test/check:
  - [ ] bash performance/load.sh up
- Assertion scope: 一键入口顺序调用各场景/脚本，不同时并开四套后端；保留既有 mysql compose overlay、runtime compose、dev/prod profile、prod 池 30 与 dev 池 10 配置及现有采集，不合并/删除 overlay、不改池配置；无外网/ECS/Jenkins/云调用。

- Test/check:
  - [ ] performance/runtime/load.py::shared-request-driver
- Assertion scope: runtime/load.py 原小 Locust 驱动迁为共用 JMeter 驱动，mysql/traffic.py 复用同驱动并保留 Boundary 锚定采样；既有 auth-tasks.jmx/office.jmx 不重写；少新增结构。

- Test/check:
  - [ ] bash performance/runtime.sh http
  - [ ] bash performance/runtime.sh jvm
- Assertion scope: 200 独立用户基线与 manifest 实际人数，仅用于登录/浏览/混合办公等按用户量统计场景，推送队列/SQL/pool 按自身单位；既有 10/30/50 证据原样保留，可扩展新增 100/200；本轮新增 2 人校准 + 200 人正式（60 s 预热/600 s 采样），200 后降 10 人恢复 180 s；office 多并行 ThreadGroup 实际线程为各组 VU 之和，区分独立账号人数与并行请求 worker，不把每个 worker 组等同独立用户数或强行大改；条件读取只按实际计算键数（runtime 5×200=1000、auth prime 2×200=400），实际超容量才最小必要分组，不改生产容量；短批 RPS 用最早 start 到最晚 end（`utc_ms` 为完成时间，start=`utc_ms-elapsed`，不把 `utc_ms` 当 start），错误率按真实失败计数，失败保留报告后验证非零。

- Test/check:
  - [ ] performance/runtime/report.py render
- Assertion scope: 以 JMeter 原生界面/聚合/HTML 与 JTL 逐请求真实 elapsed/label/success 及现有 Markdown 查看指标；不建设自定义四指标仪表盘/复杂转换器/录制平台，不专项做回放；原始 CSV/JTL 不可改。

- Coverage note: 以上为统一与 200 扩档新增项，尚未实现/未运行，全部未勾选；既有 runtime-preflight/http/jvm 三项检查保留不变。
