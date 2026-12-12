# Test Plan

## 设施 A机械检查

skip_specs: true，无规格场景映射。以下定位为计划交付，勾选仅表示检查和断言映射已核实。

- Test/check:
  - [ ] performance/database.md::mysql
- Assertion scope: 按 SQL 摘要统计执行次数、耗时与扫描行。按实例时间窗记录锁等待、死锁和主机磁盘 I/O。日志写入事务耗时取自 Performance Schema 事务历史的 TIMER_WAIT，按线程和事件关联写入语句，采集不足时标为缺失。对各档最耗时的查询核查执行计划，对照任务筛选、通知和日志写入窗口。

- Test/check:
  - [ ] performance/database.md::pool
- Assertion scope: 记录活跃、空闲、等待线程、获取耗时与超时次数。检查活跃数与上限，定位连续等待时段，对照长事务与接口 P95。
