# Design

## Context

设施 A 使用统一运行编号、版本、数据基线、并发档和采样起止时间关联四组记录。

## Goals / Non-Goals

提供 MySQL 与 HikariCP 只读采集步骤、分档结果表和定位记录。 范围限定为核心接口负载和同步观测，排除扩展专项及生产调优。

## Decisions

- 主要交付 performance/database.md。通过 MySQL Performance Schema 及现有连接池监控获取起止快照和每 5 秒采样，记录实际池上限。累计计数按窗口取差值，重启或计数回退时分段。
- 模块 A 提供账号和会话约定，两组设施同步采集模块 A、B 的流量。先以 1～5 人校验，再按 10、30、50 人分档。持续场景预热 1 分钟、采样 10 分钟，集中登录及单次写入记录实际批次窗口。
- 每档记录并发人数、样本数、平均耗时、P95、请求数每秒和错误率。HTTP 或业务断言失败按请求去重，合法 304 计成功。登录、任务组合查询、通知、日志 P95 暂参考 2 s、1 s、300 ms、1 s，非预期错误率参考低于 0.1%。

## Risks / Trade-offs

缺失指标标明来源与影响，禁止以零代替。各档恢复数据基线，分离预热及夹具请求。记录批次样本量，避免把单次写入的峰值外推为持续吞吐。

## 复审修订口径

本节优先于前述采样与采集约定。

测试专用 MySQL 按实际版本以 performance_schema=ON 启动，先验证 V67 的 tasks、notifications、authorization 三个 scope。根账号仅在独立测试库启用 statements_digest、events_statements_current、events_statements_history_long、events_transactions_current、events_transactions_history_long 消费者及 statement/transaction TIMED instruments，采集账号仅授予所需 Performance Schema 表的 SELECT 以及查看 InnoDB 状态所需 PROCESS。每 5 秒采样 events_statements_summary_by_digest 累计差值、data_lock_waits、`information_schema.INNODB_METRICS` 的 `lock_deadlocks`（MySQL 8.4 已移除 `SHOW GLOBAL STATUS` 的 `Innodb_deadlocks`）；事务按 THREAD_ID 与 EVENT_ID..END_EVENT_ID 区间关联语句 TIMER_WAIT，嵌套事件仅作回退，启动前按试跑峰值扩充 history_long 容量，有覆盖或关联缺口标缺失。测试库宿主机 iostat -dx 5 获取读写速率、等待和利用率。

应用使用隔离环境 prod profile，记录实际 Hikari maximumPoolSize、connectionTimeout 与 MySQL max_connections。从仅环回开放的测试 Actuator metrics 读取 hikaricp.connections.active、idle、pending、max、acquire 和 timeout，必要时只在测试启动参数暴露 metrics；按 pool 标签确认指标存在，获取耗时用窗口 SUM/COUNT 差值。每 5 秒采样，连续三点 pending>0 标持续等待，任何超时或新增死锁单列，锁等待报告持续点与事务。按隔离的单项标签窗口匹配 SQL digest，混跑按时间窗关联而不将共享 SQL 强归给单个请求。输出 performance/database.md，逐 run ID/实例/档位/请求标签列请求数、SQL digest/类型及次数、窗口 P95 毫秒、扫描行、锁等待采样、死锁窗口增量、磁盘及池采集单位和来源。分开完整和关联 SQL、认证权限 SQL、修订 SELECT/UPDATE，检查稳定命中组每请求列表 SQL 降低及写入事务的修订行竞争，交模块 B。

按 UTC/NTP 对齐 run ID、标签、角色、查询页、实际 VU、冷暖缓存与实例、预热/采样/降载和批次时间。首读及主动刷新普通 GET，轮询复用同查询 ETag。独立统计普通 200、稳定提前 304、失效后完整重算（可能仍为 304）。稳定组冻结相关写入，变化以业务路径提交并记录时间。每档恢复快照、清会话并预热单实例 1024 项 LRU，记录实际路由与键集。报告保存脱敏 JTL/CSV、JMX/参数、版本、角色与数据基线及机器/部署/池配置。以有效窗口剔除预热和探测，记录时长、样本量、均值、P95（原始样本排序 ceil(0.95×n)）、吞吐和 HTTP/业务错误率（失败请求去重除以有效请求），缺失标 N/A。

复审补充细则。预检两个 history_long 容量均超过试跑峰值每秒事件数乘采样间隔并留一倍余量。每个窗口边界执行唯一标记 SQL，同步记录 UTC，通过其 TIMER_START/TIMER_END 将 P_S 相对计时锚定到采样窗；重复标记验证漂移，标记缺失、覆盖或计时关闭则标 N/A。用事务事件区间 THREAD_ID 与 EVENT_ID/END_EVENT_ID 关联嵌套语句，从 events_statements_history_long 按 TIMER_WAIT 计算每窗口 SQL P95，缓冲丢失标 N/A。Hikari active、max 与 active/max 按同点计算，timeout 用 COUNT 增量，acquire 用 TOTAL_TIME/COUNT 增量，记录实际单位。

测试启动使用 management.endpoints.web.exposure.include=health,info,metrics，独立管理端口绑定 127.0.0.1；访问 /actuator/metrics/hikaricp.connections.{active,idle,pending,max,acquire,timeout} 并带 pool 标签。按测试库 schema 和 digest 清单筛选，排除采集、标记、预检及健康检查。data_lock_waits 为采样点快照，死锁为窗口增量，漏采单列。
