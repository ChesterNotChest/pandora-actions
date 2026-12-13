# Test Plan

skip_specs: true。以下为待实现的机械检查。

- Test/check:
  - [ ] performance/auth-tasks.jmx::login-batch
- Assertion scope: 独立记录登录批次和成功返回。

- Test/check:
  - [ ] performance/auth-tasks.jmx::auth-me-probe
- Assertion scope: 核对本人 userId 和 username，排除探测耗时。

- Test/check:
  - [ ] performance/auth-tasks.jmx::task-default
- Assertion scope: 按 design 的 default 矩阵逐角色断言 total、有序 ID 和 last，独立计量。

- Test/check:
  - [ ] performance/auth-tasks.jmx::task-filter
- Assertion scope: 按 design 的 filter 矩阵逐角色断言 total、有序 ID 和 last，独立计量。

- Test/check:
  - [ ] performance/auth-tasks.jmx::task-deep
- Assertion scope: 按 design 的 deep 矩阵逐角色断言 total、有序 ID 和 last，独立计量。

- Test/check:
  - [ ] performance/auth-tasks.jmx::task-full
- Assertion scope: 普通 GET 返回完整授权正文与 ETag。

- Test/check:
  - [ ] performance/auth-tasks.jmx::task-stable-early
- Assertion scope: 同键返回 304、同 ETag、空正文，列表 SQL = 0。

- Test/check:
  - [ ] performance/auth-tasks.jmx::task-invalidated-recompute
- Assertion scope: 可见内容变更后重算并返回新正文和 ETag。

- Test/check:
  - [ ] performance/auth-tasks.jmx::task-index-miss
- Assertion scope: 固定单实例路由，先 GET 建立指定账号、查询和页码的 ETag，冻结相关写入，受控重启仅清除进程表示索引，等待健康后在其他流量进入前带原 ETag 重放。断言 304、原 ETag、空正文，窗口内完整列表 SQL > 0；紧接同键重放对照提前 304 的完整列表 SQL = 0。

- Test/check:
  - [ ] performance/auth-tasks.jmx::task-calendar-full
- Assertion scope: 按月视图契约断言 200、24 条有序 ID、total、last 及 ETag。

- Test/check:
  - [ ] performance/auth-tasks.jmx::task-calendar-stable
- Assertion scope: 带原 ETag 主动定时轮询，304、同 ETag、空正文。

- Test/check:
  - [ ] performance/auth-tasks.jmx::task-calendar-changed
- Assertion scope: 更新匹配项标题后轮询，200、新标题及新 ETag。
