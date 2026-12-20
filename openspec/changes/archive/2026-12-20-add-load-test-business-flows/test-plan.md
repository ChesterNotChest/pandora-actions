# Test Plan

本变更采用 `skip_specs: true`，无新增或修改的规格场景映射。以下为计划中的脚本、原生 JMeter 计划及机械检查；六条独立场景继续保留用于单次路径核对，主入口 `performance/load.cmd`/`performance/load.sh` 通过 `performance/gui/完整性能测试.jmx` 执行持续混合档。

- Test/check:
  - [X] performance/business-flows.jmx::task-query
- Assertion scope: 筛选结果包含夹具预期的任务，打开的详情 ID 与列表选中的任务一致；单次路径核对保留。

- Test/check:
  - [X] performance/business-flows.jmx::task-write
- Assertion scope: 以固定合法员工创建并修改本轮独立任务，回读 ID 一致且目标字段等于修改值；每轮任务独立。

- Test/check:
  - [X] performance/business-flows.jmx::task-calendar-browse
  - [X] performance/business-flows/checks.py::check_calendar_capture
- Assertion scope: 检查默认月视图、实际周日入口及详情操作的录制清单，校验采样器与实际业务请求一致，本地切换没有对应额外请求；回放返回预期夹具任务并以对应 ID 读取详情。

- Test/check:
  - [X] performance/business-flows.jmx::journal-write
  - [X] performance/business-flows/checks.py::check_journal_keys
- Assertion scope: 创建路径实际创建本轮日志，修改和回读使用同一条记录，正文等于本轮修改值；检查预热和正式键池互斥、无日志键复用或耗尽、每条创建均为新记录，业务日一致且各线程启动间隔满足 60 秒限速；混合模式下检查实际使用的键迭代号等于该窗口内经过的 60 秒桶号、未用桶不被后续轮次补用、跨 warmup/sample 边界首个正式日志创建仍满足距上次预热门日志创建启动满 60 秒（不足则跳过日志而不阻塞其他链）；容量公式覆盖 10/30/50/100/200 档的 110/330/550/1100/2200 个账号，不消耗原 200 业务账号池。

- Test/check:
  - [X] performance/business-flows.jmx::customer-query
- Assertion scope: 固定合法业务账号能查到匹配夹具的客户，详情 ID 与查询选中的客户一致。

- Test/check:
  - [X] performance/business-flows.jmx::task-review-and-acceptance
- Assertion scope: 同一独立任务依次进入待审核、进行中、待验收、已完成；审核人使用同部门合法负责人账号的独立会话，负责人与审核人会话固定复用且不在轮次间重登/登出，终态读回 ID 和状态一致，失败以所在步骤计入。

- Test/check:
  - [X] performance/gui/完整性能测试.jmx::业务链混合 · 10/30/50/100/200
  - [X] performance/business-flows/checks.py::check_mixed_native
- Assertion scope: 统一原生计划保留全部旧测试及旧 100 档内容，新增 10/30/50/100/200 混合档；所有目标 VU 在共享窗口开始前完成主会话、审核会话和所需日志键账号准备并有就绪同步/可中断等待，不使用业务预跑或额外安全门禁；所有线程共用 `props` 的 `run_start`/`warmup_end`/`formal_end` 同源时钟，预热/正式 JTL 样本起始时间分别不早于对应公共窗口，顶层整链样本起始时间落在对应阶段窗口内（步骤子结果可随所属整链跨越阶段边界），200 档不存在部分线程已热身/采样而其他线程仍在初始化的现象。每线程在 60 秒预热与 600 秒正式窗口内从六条可执行链等权随机选一条并整链执行后再选下一条，不按 6! 排列也不以六条独立压测串行替代；日志冷却期间从候选跳过并继续其他操作、不阻塞线程；日志键迭代号按窗口 60 秒桶且跨 warmup 冷却仍生效。每轮输出顶层原生整链 `SampleResult`（`business-chain:<scenario>` 六种操作标签供原生 Aggregate 查看操作指标）及 `subresults=true` 的步骤子结果（`business-step:<scenario>:<step>`）；两阶段 JTL 为 `fieldNames=true` 的含表头 CSV，`check_mixed_native` 按标签前缀解析并只按整链行计算吞吐与错误率、步骤单独汇总不双计；GUI 原生 Aggregate 仅用于观察顶层样本数值跳变，不以 GUI TOTAL 直接作为链/步骤去重口径；准备和会话样本不计入业务统计；原 Stop/StopNow 可停止，准备/采样子进程退出，日志冷却不卡死。

- Test/check:
  - [X] performance/business-flows/checks.py::check_shared_fixture
- Assertion scope: 检查统一入口会话、端口、profile、业务日期与 manifest/baseline 一致；日志池按 60/600 公式在 10/30/50/100/200 档分别需 110/330/550/1100/2200 个独立账号，200 档 2200 个；原 200 业务账号、创始人、探针、客户/任务/日历派生 ID 与基线保持不变，专用 `perfjournal-` 部门不混入原数组。检查复用一后端一 MySQL 生命周期，setUp 不预跑业务，各混合档通过 `prepare-tier.bsh`/`env_control.py prepare-tier` 自行准备夹具与会话并按现有做法清理；不增加额外安全门禁、预热预检、备份或兼容 fallback；合法员工/审核人分配和登录会话复用满足现有鉴权语义。

- Test/check:
  - [X] python performance/business-flows/run.py run --scenario task-query --threads 1 --warmup-seconds 0 --sample-seconds 30 --iterations 1 --label path-check --evidence-dir performance/evidence/business-flows/path-check
  - [X] performance/business-flows/test_business_flows.py::MixedNativePlanTests::test_mixed_shared_window_and_jtl_metrics
  - [X] performance/gui/test_env_control.py::UnifiedPlanTests::test_business_mixed_groups_and_prepare_args
- Assertion scope: 单次路径核对入口保留，用 `--scenario` 与 `--iterations 1` 验证单链；计划接线测试验证新增混合档参数传递、共享时间边界、旧测试完整保留、原生 JTL 分阶段输出与检查逻辑；准备阶段 200 并发会话登录使用共享登录并发门限（32）避免压满共享后端连接池，窗口内业务负载与 60/600 秒计时不变；真实运行结果不写入本计划。
- Coverage note: 两个新增测试函数名为计划中的具体 locator，已实现并随真实验证确认。

- Test/check:
  - [X] performance/business-flows/checks.py::check_unified_run
  - [X] performance/business-flows/test_business_flows.py::UnifiedRunCheckTests
- Assertion scope: 统一 CLI 在 JMeter 退出后校验五个业务域 × 10/30/50/100/200 档正式 JTL 齐全且有样本、无 `prepared-*.failed` 准备失败标记、JTL 无失败样本（含业务断言失败）；异常时返回非零并保留本轮原始证据目录，不清理已产生的 JTL/日志。

## 归档核对（2026-12-20）

- 已核对统一原生入口、五档配置、夹具与会话隔离、分阶段样本及报告计算；核对依据为实现、既有定向测试记录与三次实际运行归档。
- 原始运行：`performance/archive/20261217t172453Z/`、`performance/archive/20261218t044833Z/`、`performance/archive/20261219t165226Z/`；最终合并记录为第三份归档的 `merge.json`。
- [最终报告](../2026-12-20-add-load-test-business-flows/performance-report.md)：正式样本 310568 条、失败 387 条；全部阶段 375501 条。勾选表示对应检查及断言已核对，实测失败和采集缺项按报告保留。
