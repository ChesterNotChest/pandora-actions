# Test Plan

## 设施 B机械检查

skip_specs: true，无规格场景映射。以下定位为计划交付，勾选仅表示检查和断言映射已核实。

- Test/check:
  - [ ] performance/runtime.md::http
- Assertion scope: 按实例对照在途请求、线程忙闲、排队、超时与接口 P95，比较低档基线、高档和回低档末分钟的积压及延迟。

- Test/check:
  - [ ] performance/runtime.md::jvm
- Assertion scope: 比较登录与混合窗口的进程及主机 CPU、堆使用、进程内存、GC 次数和暂停增量，标出暂停与延迟重叠区间及降载趋势。
