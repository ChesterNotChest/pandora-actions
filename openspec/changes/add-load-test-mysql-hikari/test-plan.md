# Test Plan

## 设施 A机械检查

skip_specs: true，无规格场景映射。以下定位为计划交付，勾选仅表示检查和断言映射已核实。

- Test/check:
  - [ ] performance/database.md::mysql
- Assertion scope: 按 SQL 摘要统计执行次数、耗时与扫描行。按实例时间窗记录锁等待、死锁和主机磁盘 I/O。日志写入事务耗时取自 Performance Schema 事务历史的 TIMER_WAIT，按线程和事件关联写入语句，采集不足时标为缺失。对各档最耗时的查询核查执行计划，对照任务筛选、通知和日志写入窗口。

- Test/check:
  - [ ] performance/database.md::pool
- Assertion scope: 记录活跃、空闲、等待线程、获取耗时与超时次数。检查活跃数与上限，定位连续等待时段，对照长事务与接口 P95。

## 复审补充检查

- Test/check:
  - [ ] bash performance/database.sh mysql-preflight
  - [ ] bash performance/database.sh mysql
  - [ ] bash performance/database.sh pool
- Assertion scope: 测试专用 MySQL 按实际版本以 performance_schema=ON 启动，先验证 V67 的 tasks、notifications、authorization 三个 scope。根账号仅在独立测试库启用 statements_digest、events_statements_current、events_statements_history_long、events_transactions_current、events_transactions_history_long 消费者及 statement/transaction TIMED instruments，采集账号仅授予所需 Performance Schema 表的 SELECT 以及查看 InnoDB 状态所需 PROCESS。每 5 秒采样 events_statements_summary_by_digest 累计差值、data_lock_waits、global_status 的 Innodb_deadlocks；事务按 THREAD_ID/EVENT_ID 去重并按语句嵌套关系关联 TIMER_WAIT，启动前按试跑峰值扩充 history_long 容量，有覆盖或关联缺口标缺失。测试库宿主机 iostat -dx 5 获取读写速率、等待和利用率。  应用使用隔离环境 prod profile，记录实际 Hikari maximumPoolSize、connectionTimeout 与 MySQL max_connections。从仅环回开放的测试 Actuator metrics 读取 hikaricp.connections.active、idle、pending、acquire 和 timeout，必要时只在测试启动参数暴露 metrics；按 pool 标签确认指标存在，获取耗时用窗口 SUM/COUNT 差值。每 5 秒采样，连续三点 pending>0 标持续等待，任何超时或新增死锁单列，锁等待报告持续点与事务。按隔离的单项标签窗口匹配 SQL digest，混跑按时间窗关联而不将共享 SQL 强归给单个请求。输出 performance/database.md，逐 run ID/实例/档位/请求标签列请求数、SQL 类型及次数、耗时毫秒、扫描行、锁等待、死锁、磁盘及池采集单位和来源。分开完整和关联 SQL、认证权限 SQL、修订 SELECT/UPDATE，检查稳定命中组每请求列表 SQL 降低及写入事务的修订行竞争，交模块 B。

按修订设计核对独立标签与交付字段。

- Coverage note: 上述检查待实现。预检两个 history_long 容量均超过试跑峰值每秒事件数乘采样间隔并留一倍余量。每个窗口边界执行唯一标记 SQL，同步记录 UTC，通过其 TIMER_START/TIMER_END 将 P_S 相对计时锚定到采样窗；重复标记验证漂移，标记缺失、覆盖或计时关闭则标 N/A。用事务事件区间 THREAD_ID 与 EVENT_ID/END_EVENT_ID 关联嵌套语句，从 events_statements_history_long 按 TIMER_WAIT 计算每窗口 SQL P95，缓冲丢失标 N/A。Hikari active/max 按同点计算，timeout 用 COUNT 增量，acquire 用 TOTAL_TIME/COUNT 增量，记录实际单位。
