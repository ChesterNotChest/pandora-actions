### 环境与复测说明

- 本机隔离 MySQL 9.3 测试库，每档重建空库执行正式迁移基线、组织预检与启动迁移；应用单实例
  监听 127.0.0.1，Tomcat 最大 200 线程，Hikari 2～10 连接、获取超时 10 秒，JDK 17。
- JMeter 5.6.3 执行 `performance/auth-tasks.jmx`，JSR223 Groovy 流程使用 Java HttpClient，
  每线程独立会话令牌与 ETag，超时 30 秒，禁用重定向。所有账号、任务、通知、日志为合成数据。
- `samples.csv` 每行记录窗口、登录批次、UTC 毫秒、耗时、标签、账号序号、角色、查询名、页码、
  模式、HTTP 状态、错误类别与 ETag（仅头部值）。`windows.csv` 记录每次 JMeter 阶段的实际
  起止、时长、退出码及 task 表行读取增量。
- 登录批次以同步定时器同时起跑；`auth-me-probe` 单独标签并独立计时。任务三标签按线程独占
  账号、固定角色和分页；`task-pace` 为每标签请求间隔。P95 取升序原始样本第 ceil(0.95×n) 项。
- 基线、预期有序 ID 清单与运行时参数由 `fixture.py` 生成；口令只在进程环境变量中传递，
  不写入清单、样本或日志。证据目录只保留合成数据与脱敏统计。

### 正式证据与采集说明

- 校准沿用 `20261215t145919z`（2 VU，60s 预热 + 60s 采样，生成于设施采样接入之前，设施列在总报告中为 N/A）；正式运行 `20261215t153059z` 为 10/30/50 VU，独立预热 60s、采样窗口约 600s，覆盖登录 5 批、任务默认/筛选/深页、条件读取、月视图变化与索引缺失重放。
- 正式运行使用 `dev,loadtest` profile 启动隔离应用，每档独立 MySQL 测试库；每个 JMeter 阶段前后采集 `performance_schema.events_statements_summary_by_digest` 差值与 `SHOW GLOBAL STATUS`，运行中每 5 秒读取本地 `/__loadtest/metrics` 的 JVM/GC/Hikari/Tomcat MBean 快照，保存为 `mysql-digests.csv` 与 `facility-samples.jsonl`。
- 本机采集缺口：Hikari acquire 毫秒/timeout 计数器 MBean 未暴露；Windows 无 `ss` 的 Recv-Q/accept backlog；RSS、主机磁盘 I/O、GC 单次最长暂停；SQL 窗口 P95（digest 累计值无法得出），均在 `performance/report.md` 标 N/A 并记录原因。
- 正式三档全部标签断言通过：登录 5 批 JTL 起始时间同步（最大偏差 ≤116ms）；任务标签样本按角色断言有序 ID；稳定窗口 task 表读取增量 0；索引缺失重放 >0、紧随对照 0；未出现业务或客户端错误。

