# Test Plan

本变更采用 `skip_specs: true`，无新增或修改的规格场景映射。以下为计划中的脚本及机械检查。

- Test/check:
  - [ ] performance/business-flows.jmx::task-query
- Assertion scope: 筛选结果包含夹具预期的任务，打开的详情 ID 与列表选中的任务一致。
- Coverage note: 独立工作区已有筛选采样器，整链和详情断言待接入。

- Test/check:
  - [ ] performance/business-flows.jmx::task-write
- Assertion scope: 以负责人创建并修改本轮独立任务，回读 ID 一致且目标字段等于修改值。
- Coverage note: 整链待实现。

- Test/check:
  - [ ] performance/business-flows.jmx::task-calendar-browse
  - [ ] performance/business-flows/checks.py::check_calendar_capture
- Assertion scope: 检查默认月视图、实际周日入口及详情操作的录制清单，校验采样器与实际业务请求一致，本地切换没有对应额外请求。回放返回预期夹具任务并以对应 ID 读取详情。
- Coverage note: 现有月历读取可供参考，员工端操作路径录制、整链回放及清单检查待实现。

- Test/check:
  - [ ] performance/business-flows.jmx::journal-write
  - [ ] performance/business-flows/checks.py::check_journal_keys
- Assertion scope: 创建路径实际创建本轮日志，修改和回读使用同一条记录，正文等于本轮修改值。检查预热和正式采样键池互斥、无日志键复用或耗尽、每条创建均为新记录，且各线程的启动间隔满足日志限速。
- Coverage note: 独立工作区已有创建、修改和回读，目标入口、数据隔离及整链计量待接入。

- Test/check:
  - [ ] performance/business-flows.jmx::customer-query
- Assertion scope: 获授权账号能查到匹配夹具的客户，详情 ID 与查询选中的客户一致。
- Coverage note: 整链待实现。

- Test/check:
  - [ ] performance/business-flows.jmx::task-review-and-acceptance
- Assertion scope: 同一独立任务依次进入待审核、进行中、待验收、已完成。核验每个操作使用具备阶段资格的会话，终态读回 ID 和状态一致，失败以所在步骤计入。
- Coverage note: 完整跨角色链和夹具待实现。

- Test/check:
  - [ ] performance/business-flows/checks.py::check_run_report
- Assertion scope: 每个场景有校准记录和三档独立采样结果，可核对实际线程数、采样窗口、整链及步骤响应时间与 P95、吞吐和错误率，并核对整链与步骤指标未重复累计。
- Coverage note: 执行记录校验与汇总待实现。

- Test/check:
  - [ ] performance/business-flows/checks.py::check_shared_fixture
- Assertion scope: 检查 JMeter 启动参数与统一 GUI 运行会话的后端 URL、MySQL 和 profile 一致，日志池容量满足 10／30／50 档的 110／330／550 个新增账号，预热和采样独立，日志账号实际主键及业务日期可以从 manifest 追溯。核对原 200 业务账号、创始人、探针和五个非日志场景的原基线及派生 ID 保持一致。验证运行器拒绝会话、端口、profile 或业务日期不匹配、账号池不足或重复、当天已有日志的运行。
- Coverage note: 共享环境接线和容量校验待实现。
