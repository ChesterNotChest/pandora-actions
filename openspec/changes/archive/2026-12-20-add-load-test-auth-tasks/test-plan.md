# Test Plan

skip_specs: true。勾选表示对应检查及断言已核对；总计划、扩档及容器接线已完成核对。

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
- Assertion scope: 固定单实例路由，先以同一账号、会话令牌、查询和页码 GET 建立 ETag，冻结相关写入，受控重启仅清除进程表示索引，等待健康后在其他流量进入前带原 ETag 重放。独立 auth-tasks runner 与统一 JMX 均依据既有 `windows.csv` 断言完整列表 SQL > 0、紧接同键重放对照提前 304 的完整列表 SQL = 0；统一 JMX 通过 `env_control.py task-fetch` 在 prime/replay/control 前后读取 collector 的 Performance Schema `table_io_waits_summary_by_table`（`task_fetch`）并写入同一列布局，`flow.groovy` 对 replay 断言 `task_fetch>0`、control 断言 `task_fetch=0`，同时保留 304、原 ETag、空正文断言。

- Test/check:
  - [X] performance/auth-tasks.jmx::task-calendar-full
- Assertion scope: GET /api/tasks 重复传 status=IN_PROGRESS、TO_BE_CLOSED、CLOSED，associatedOnly=true，page=0，size=100，rangeStart/rangeEnd 为业务显示区间首日 00:00 至末日 23:59:59.999 的 UTC ISO；断言 200、24 个有序 ID、total=24、last=true 及 ETag。

- Test/check:
  - [X] performance/auth-tasks.jmx::task-calendar-stable
- Assertion scope: 带首读原 ETag 每 15 秒轮询同一查询键；断言 304、同 ETag、空正文，独占窗口内完整列表 SQL=0。

- Test/check:
  - [X] performance/auth-tasks.jmx::task-calendar-changed
- Assertion scope: 用业务路径 PUT /api/tasks/{id} 更新一条不含 PERFMATCH 的 IN_PROGRESS 匹配任务标题，断言 PUT 200 且状态转为 PENDING_REVIEW；随后轮询断言 200、正文不再含该 ID、total=23、last=true、新 ETag。

## 统一与 200 人扩档检查

- Test/check:
  - [X] performance/auth-tasks/fixture.py::200-independent-users
- Assertion scope: 200 个独立用户（20 部门/40 团队/20 负责人 + 180 员工、12000 任务、30 PERFMATCH、24 月视图），每用户/线程独占账号，组织/任务/task_user 授权/通知历史（20/100/500、未读 5/20/100）完整且按 manifest 实际计数匹配；校验用 manifest 真实人数，不用写死常数。200 主要用于登录/浏览/混合办公等按用户量统计场景，其他指标按自身单位。

- Test/check:
  - [X] performance/auth-tasks/run.py::tier-set-and-fallback
- Assertion scope: 既有 10/30/50 证据原样保留，档位表可扩展新增 100/200；默认完整 10/30/50/100/200 档（warmup 预热保留；calibrate 保留为历史可选能力，不作本轮门槛）（预热 60 s、采样 600 s），200 采样后降 10 人恢复观察 180 s。

- Test/check:
  - [X] performance/auth-tasks/run.py::cache-keys-actual
- Assertion scope: 不预设 1024 分窗设计；按实际计算 distinct 条件读取键（runtime 5 键×200=1000、auth prime 2 键×200=400），仅实际超容量时做最小必要分组并记录实际键数，绝不调整生产容量。

- Test/check:
  - [X] performance/auth-tasks/report.py::rps-and-error-rate
- Assertion scope: 短批 RPS 用最早 start 到最晚 end；现有样本 `utc_ms` 为完成时间，start=`utc_ms-elapsed`，不把 `utc_ms` 当 start；原始 CSV 不改。错误率按真实失败请求计数（非写死 0）；登录批 span 同口径；有失败仍保留报告，随后使验证返回非零。

- Test/check:
  - [X] performance/auth-tasks/report.py::native-jmeter-and-markdown
- Assertion scope: 以 JMeter 原生界面/聚合/HTML 与 JTL 逐请求真实 elapsed/label/success 及现有 Markdown 查看指标；不建设自定义四指标仪表盘/转换器/录制平台，不专项做回放；原始 CSV/JTL 不可改。

- Coverage note: 以上 200 扩档新增项已实现并随统一总计划 10/30/50/100/200 运行归档；既有 12 项检查与断言保留不变，旧 10/30/50 证据保留。

## 原生总计划与容器生命周期检查

- Test/check:
  - [X] performance/load.cmd / performance/load.ps1
- Assertion scope: 打开同一份完整原生 JMeter 总计划，包含登录与任务、通知与日志、HTTP/JVM、MySQL/Hikari 全部既有场景和观测。打开阶段完成计划装载，点击 Start 后开始容器准备、就绪请求和数据种入；开始菜单快捷方式启动普通中文 JMeter。

- Test/check:
  - [X] performance/gui/*.jmx::准备测试环境 / 清理测试环境
  - [X] performance/gui/env_control.py
- Assertion scope: 原生 setUp 调外部脚本启动一个后端容器与一个 MySQL 容器，完成容器就绪与建库迁移，各场景负责合成业务基线、会话和采集；各场景共用同一套容器，按 profile 顺序切换后端。tearDown 保存本轮结果、结束采集并停止两个容器；正常结束、用户停止和准备失败均能执行相应清理。

- Test/check:
  - [X] performance/gui/*.jmx::分档与原生报告
- Assertion scope: 原生线程组默认启用 10/30/50/100/200 档并顺序执行，可逐组启停；持续场景预热 60 s、采样 600 s，200 后 10 人恢复 180 s，登录每档 5 批。GUI 与 CLI 共用测试、断言及参数；原生聚合报告按逐请求 JTL 展示耗时、吞吐及真实错误，历史结果通过原生监听器载入。

- 原生总计划执行类型/阶段备忘：每档准备数据使用前置单线程 `准备 · <线程组>` ThreadGroup + 共享 `performance/gui/prepare-tier.bsh`（原生 `BeanShellSampler` 实现 `Interruptible` 与 `interrupt()`，停止时终止 `prepare-tier` 子进程树；已核实 JMeter 5.6.3 OS Process Sampler/`SystemSampler` 未实现 `Interruptible`），准备成功仍 `SampleResult.setIgnore()`，准备失败/停止不执行后续业务。持续负载每档 10/30/50/100/200 人：预热 60 s、正式 600 s；登录固定 5 批；固定次数功能/预检/校准/对账/索引重启/失效重算/停止采样保持固定次数或单次；恢复观察 180 s（通知 200 档与 runtime/mysql 50、200 档）。阶段与执行类型由原生控制器、线程组和监听器 scope 区分：子树 `ResultCollector(SimpleDataWriter)` 分别写 `auth|office|runtime|mysql-<tier>-warmup.jtl`、`...-formal.jtl`、`...-recovery.jtl` 与固定路径 `...-login.jtl`/`...-fixed.jtl`/`...-checks.jtl`/`...-reconcile.jtl`/`...-journal-create.jtl`/`...-journal-probe.jtl`/`...-invalidation.jtl`/`...-stop.jtl` 等；动作 sampler 标签不变，flow 的 switch label 分派保持正确。根 `全阶段聚合` 写 `results.jtl` 仅供排查；正式阶段用原生 JMeter 打开对应 `*-formal.jtl` 或 `jmeter -g <phase>.jtl -o <dir>`，不把预热/固定路径/恢复与正式阶段混计；采集频率（1/2/10 s）保持不变。

## 归档核对（2026-12-20）

- 已核对统一原生入口、五档配置、夹具与会话隔离、分阶段样本及报告计算；核对依据为实现、既有定向测试记录与三次实际运行归档。
- 原始运行：`performance/archive/20261217t172453Z/`、`performance/archive/20261218t044833Z/`、`performance/archive/20261219t165226Z/`；最终合并记录为第三份归档的 `merge.json`。
- [最终报告](../2026-12-20-add-load-test-business-flows/performance-report.md)：正式样本 310568 条、失败 387 条；全部阶段 375501 条。勾选表示对应检查及断言已核对，实测失败和采集缺项按报告保留。
