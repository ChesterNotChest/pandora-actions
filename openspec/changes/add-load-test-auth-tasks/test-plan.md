# Test Plan

skip_specs: true。以下为待实现的机械检查。

- Test/check:
  - [X] performance/auth-tasks.jmx::login-batch
- Assertion scope: POST /api/auth/login 断言 HTTP 200、success=true 且 data.token 非空；按 5 批×线程账号记录批次窗口、成功数和耗时，登录计时不含 auth-me-probe。

- Test/check:
  - [X] performance/auth-tasks.jmx::auth-me-probe
- Assertion scope: 用该线程登录 token 请求 GET /api/auth/me，断言 HTTP 200、data.user.userId 和 username 与线程账号一致；独立计时并排除在登录耗时外。

- Test/check:
  - [X] performance/auth-tasks.jmx::task-default
- Assertion scope: 按 design 的 default 矩阵逐角色断言 total、有序 ID 和 last，独立计量。

- Test/check:
  - [X] performance/auth-tasks.jmx::task-filter
- Assertion scope: 按 design 的 filter 矩阵逐角色断言 total、有序 ID 和 last，独立计量。

- Test/check:
  - [X] performance/auth-tasks.jmx::task-deep
- Assertion scope: 按 design 的 deep 矩阵逐角色断言 total、有序 ID 和 last，独立计量。

- Test/check:
  - [X] performance/auth-tasks.jmx::task-full
- Assertion scope: 普通 GET 返回完整授权正文与 ETag。

- Test/check:
  - [X] performance/auth-tasks.jmx::task-stable-early
- Assertion scope: 同键返回 304、同 ETag、空正文，列表 SQL = 0。

- Test/check:
  - [X] performance/auth-tasks.jmx::task-invalidated-recompute
- Assertion scope: 可见内容变更后重算并返回新正文和 ETag。

- Test/check:
  - [X] performance/auth-tasks.jmx::task-index-miss
- Assertion scope: 固定单实例路由，先以同一账号、会话令牌、查询和页码 GET 建立 ETag，冻结相关写入，受控重启仅清除进程表示索引，等待健康后在其他流量进入前带原 ETag 重放。断言 304、原 ETag、空正文，窗口内完整列表 SQL > 0；紧接同键重放对照提前 304 的完整列表 SQL = 0。

- Test/check:
  - [X] performance/auth-tasks.jmx::task-calendar-full
- Assertion scope: GET /api/tasks 重复传 status=IN_PROGRESS、TO_BE_CLOSED、CLOSED，associatedOnly=true，page=0，size=100，rangeStart/rangeEnd 为业务显示区间首日 00:00 至末日 23:59:59.999 的 UTC ISO；断言 200、24 个有序 ID、total=24、last=true 及 ETag。

- Test/check:
  - [X] performance/auth-tasks.jmx::task-calendar-stable
- Assertion scope: 带首读原 ETag 每 15 秒轮询同一查询键；断言 304、同 ETag、空正文，独占窗口内完整列表 SQL=0。

- Test/check:
  - [X] performance/auth-tasks.jmx::task-calendar-changed
- Assertion scope: 用业务路径 PUT /api/tasks/{id} 更新一条不含 PERFMATCH 的 IN_PROGRESS 匹配任务标题，断言 PUT 200 且状态转为 PENDING_REVIEW；随后轮询断言 200、正文不再含该 ID、total=23、last=true、新 ETag。
