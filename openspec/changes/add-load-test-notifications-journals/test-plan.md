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
