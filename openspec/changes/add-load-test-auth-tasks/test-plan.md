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

## 统一与 200 人扩档检查（未实现，未勾选）

- Test/check:
  - [ ] performance/auth-tasks/fixture.py::200-independent-users
- Assertion scope: 200 个独立用户（20 部门/40 团队/20 负责人 + 180 员工、12000 任务、30 PERFMATCH、24 月视图），每用户/线程独占账号，组织/任务/task_user 授权/通知历史（20/100/500、未读 5/20/100）完整且按 manifest 实际计数匹配；校验用 manifest 真实人数，不用写死常数。200 主要用于登录/浏览/混合办公等按用户量统计场景，其他指标按自身单位。

- Test/check:
  - [ ] performance/auth-tasks/run.py::tier-set-and-fallback
- Assertion scope: 既有 10/30/50 证据原样保留，档位表可扩展新增 100/200；本轮新增 2 人校准 + 200 人正式（预热 60 s、采样 600 s），200 采样后降 10 人恢复观察 180 s。

- Test/check:
  - [ ] performance/auth-tasks/run.py::cache-keys-actual
- Assertion scope: 不预设 1024 分窗设计；按实际计算 distinct 条件读取键（runtime 5 键×200=1000、auth prime 2 键×200=400），仅实际超容量时做最小必要分组并记录实际键数，绝不调整生产容量。

- Test/check:
  - [ ] performance/auth-tasks/report.py::rps-and-error-rate
- Assertion scope: 短批 RPS 用最早 start 到最晚 end；现有样本 `utc_ms` 为完成时间，start=`utc_ms-elapsed`，不把 `utc_ms` 当 start；原始 CSV 不改。错误率按真实失败请求计数（非写死 0）；登录批 span 同口径；有失败仍保留报告，随后使验证返回非零。

- Test/check:
  - [ ] performance/auth-tasks/report.py::native-jmeter-and-markdown
- Assertion scope: 以 JMeter 原生界面/聚合/HTML 与 JTL 逐请求真实 elapsed/label/success 及现有 Markdown 查看指标；不建设自定义四指标仪表盘/转换器/录制平台，不专项做回放；原始 CSV/JTL 不可改。

- Coverage note: 以上为 200 扩档新增项，尚未实现/未运行，全部未勾选。既有 12 项检查与断言保留不变；旧 10/30/50 证据保留。
