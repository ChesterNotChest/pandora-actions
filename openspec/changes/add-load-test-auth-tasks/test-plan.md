# Test Plan

## 模块 A机械检查

skip_specs: true，无规格场景映射。以下定位为计划交付，勾选仅表示检查和断言映射已核实。

- Test/check:
  - [ ] performance/auth-tasks.jmx::login-batch
- Assertion scope: 检查业务成功、令牌非空且可用于本人会话，按批次记录成功数、耗时和吞吐，排除会话探测耗时。

- Test/check:
  - [ ] performance/auth-tasks.jmx::task-list
- Assertion scope: 按角色分别请求默认页、组合筛选和深页，固定排序和页大小，对照预期 ID 集合、总数与分页边界，记录各组 P95。
