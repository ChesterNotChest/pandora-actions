# Test Plan

## 设施 A机械检查

skip_specs: true，无规格场景映射。以下为待实现的机械检查；执行结果记录在运行报告中。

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

- Coverage note: 上述检查待实现。预检两个 history_long 容量均超过试跑峰值每秒事件数乘采样间隔并留一倍余量。每个窗口边界执行唯一标记 SQL，同步记录 UTC，通过其 TIMER_START/TIMER_END 将 P_S 相对计时锚定到采样窗；重复标记验证漂移，标记缺失、覆盖或计时关闭则标 N/A。用事务事件区间 THREAD_ID 与 EVENT_ID/END_EVENT_ID 关联嵌套语句，从 events_statements_history_long 按 TIMER_WAIT 计算每窗口 SQL P95，缓冲丢失标 N/A。Hikari active、max 与 active/max 按同点计算，timeout 用 COUNT 增量，acquire 用 TOTAL_TIME/COUNT 增量，记录实际单位。测试启动使用 management.endpoints.web.exposure.include=health,info,metrics，独立管理端口绑定 127.0.0.1；按测试库 schema 和 digest 清单筛选，排除采集、标记、预检及健康检查。
