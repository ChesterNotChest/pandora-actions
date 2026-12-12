# Test Plan

## 模块 B机械检查

skip_specs: true，无规格场景映射。以下定位为计划交付，勾选仅表示检查和断言映射已核实。

- Test/check:
  - [ ] performance/office.jmx::notifications
- Assertion scope: 分组测错峰轮询与集中回前台。无变更时有效条件请求返回 304，注入已知未读通知后首页返回 200、新内容和新 ETag，未读数与预置增量一致。分列列表和计数。

- Test/check:
  - [ ] performance/office.jmx::journal
- Assertion scope: 对当日空白记录调用 PUT /api/journals/daily，按人回读日期和内容。每轮恢复基线，校验请求独立计时。

- Test/check:
  - [ ] performance/office.jmx::mixed
- Assertion scope: 比较单项和混合的任务、通知、日志指标，检查各组均有样本。合并两组设施同窗口记录，用原始样本计算整体 P95。

## 复审补充检查

- Test/check:
  - [ ] performance/office.jmx::notifications-foreground
  - [ ] performance/office.jmx::notifications-background
  - [ ] performance/office.jmx::notifications-resume
  - [ ] performance/office.jmx::notification-unread-count
  - [ ] performance/office.jmx::journal-create
  - [ ] performance/office.jmx::journal-update
  - [ ] performance/office.jmx::journal-readback
  - [ ] performance/office.jmx::mixed
- Assertion scope: 前台、后台、恢复使用互斥账号组，每组分别运行 10/30/50 VU。前台错峰 0～59 秒，每 60 秒一次，稳态采样 10 分钟；后台错峰 0～14 分钟，每 15 分钟一次，采样 45 分钟，目标每人 3 次唤醒，仅断言预算内续扫与进度。500 条共 25 页，扫描与复核合计 50 次，至少需 7 次稳定唤醒；在前台验证完整收敛，并按键集是否超过 1024 项区分稳定命中与淘汰重算；恢复组同档 VU 在 5 秒内开始一次检查，单列批次。按部署版本核对实际调用，通知列表与普通 200 未读数分别记录，不把两个端点强行算为一次请求。列表分别记录 200/304 样本数、平均值、P95、吞吐量及错误率，304 保留 ETag 且无正文，新增可见通知令 200 正文包含新增项且 ETag 更新。  复用模块 A 的角色，按账号轮转配置 20/100/500 条通知历史，未读基数分别为 5/20/100，种入任务和日志目标各半。每档恢复快照，核对列表 total 和 unread-count，重新预热。变化组每分钟通过现有业务路径向目标账号产生 1 条可见通知，标记写入与同 scope 变更时间；读态、个人删除和权限变化另标事件。日志创建批次在 5 秒内启动同档账号，每账号当日无记录且仅写一次 PUT /api/journals/daily，独立回读断言新 ID、日期、正文和当日唯一。更新单列 PUT /api/journals/{id}，回读与预检剔除。混合组日志在 10 分钟内错峰写一次，任务月视图按 15 秒周期复用模块 A 的条件组，主动浏览用普通 GET。模块 B 汇总到 performance/report.md，关联两组设施证据，原始 JTL/CSV 按 run ID 保存。

按修订设计核对独立标签与交付字段。

- Coverage note: 上述检查待实现。轮询测 GET /api/notifications。GET /api/notifications/unread-count 以独立页面探测的普通 GET 采样。混合按 15 秒任务及 60 秒通知配置，每轮每人最多一次日志，报告实际样本占比。

通知调度模型以唤醒次数计，每 45 分钟预期每账号 3 次后台唤醒。应用的共享 poller 每页 20 条、每次最多 8 个列表请求，跨轮保留扫描和复核游标，变化时按 poller 规则重启。用各历史桶对照实际复核及续扫轨迹，按页使用对应 ETag，逐轮校验预算、分页和实际请求量。未读数是单列页面探测样本，不附加到每次后台唤醒。首页条件读取是独立探测，其结果不外推为一次完整轮询。
