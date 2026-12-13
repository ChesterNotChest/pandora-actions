# Test Plan

skip_specs: true。以下为待实现的机械检查。

- Test/check:
  - [ ] performance/office.jmx::notifications-stable
- Assertion scope: 固定 GET /api/notifications?page=0&size=20&filter=ALL&category=ALL；冻结所有会推进 tasks/notifications/authorization scope 的写入，断言 304、原 ETag 及空正文。

- Test/check:
  - [ ] performance/office.jmx::notifications-changing
- Assertion scope: 同一查询键，每分钟在请求前通过业务路径注入一条可见通知并标记 UTC，断言目标页 200、正文含新通知且 ETag 更新。

- Test/check:
  - [ ] performance/office.jmx::notifications-foreground
- Assertion scope: 按设计的独立调度窗口验证 page size=20 的分页、续扫与复核进度、每轮 8 请求预算；记录 200/304 样本和跳过的 tick。

- Test/check:
  - [ ] performance/office.jmx::notifications-background
- Assertion scope: 按设计的独立调度窗口验证 page size=20 的分页、续扫与复核进度、每轮 8 请求预算；45 分钟目标每人 3 次唤醒。

- Test/check:
  - [ ] performance/office.jmx::notifications-resume
- Assertion scope: 按设计的独立调度窗口验证 page size=20 的分页、续扫与复核进度、每轮 8 请求预算；同档 VU 在 5 秒内启动一次检查。

- Test/check:
  - [ ] performance/office.jmx::notification-unread-count
- Assertion scope: 独立普通 GET 探测未读基数和增量。

- Test/check:
  - [ ] performance/office.jmx::journal-create
- Assertion scope: 独立计时，从当日无记录创建。

- Test/check:
  - [ ] performance/office.jmx::journal-update
- Assertion scope: 独立计时，更新指定 ID。

- Test/check:
  - [ ] performance/office.jmx::journal-readback
- Assertion scope: 断言唯一记录、ID、日期和正文，排除回读样本。

- Test/check:
  - [ ] performance/office.jmx::mixed
- Assertion scope: 复用模块 A 的 task-calendar-full/stable/changed，按独立标签计量。performance/report.md 的窗口关联表以 run ID、场景/样本标签、UTC 起止、实例/路由为联合键，并列有效秒数、请求数与 200/304 数、均值/P95 毫秒、RPS、错误率及 HTTP 状态/业务码/超时/断言；SQL digest、次数、窗口 P95 毫秒、扫描行、锁等待采样、死锁增量；Hikari active、max、idle、pending、acquire 毫秒、timeout 增量；CPU 百分比、堆字节、GC 暂停毫秒。记录指标来源、单位、原始文件和 N/A 原因。两组设施使用同键归档 database.md/runtime.md 及原始记录，无法按标签归属的混合数据按窗口注明共享。整体 P95 从原始有效请求耗时合并计算。
