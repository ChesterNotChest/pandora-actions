# Tasks

## 1. 混合档夹具、入口与原生窗口

- [x] 1.1 扩展 `performance/business-flows/fixture.py`、`validate.py` 与 `checks.py::check_shared_fixture` 的档位清单为 10/30/50/100/200，默认容量为 110/330/550/1100/2200（200 档 2200）；扩展 `performance/gui/prepare-tier.bsh` 将可选日志参数传入现有 `env_control.py prepare-tier`，保持原 200 业务账号、201/202、专用 `perfjournal-` 部门与基线不变。运行 `test_business_flows.py::FixtureCapacityTests::test_default_tier_capacity`、`SharedFixtureTests` 与 `test_env_control.py` 对应检查。
- [x] 1.2 在 `performance/business-flows/flow.groovy` 实现混合模式：每 VU 固定主/审核会话与日志键令牌复用、就绪同步后可中断等待、共享 `run_start/warmup_end/formal_end` 时钟、六链等权随机、日志跨阶段 60 秒冷却与窗口桶迭代（与 VU 轮次分离）、每轮顶层整链原生 `SampleResult` 与 `subresults` 步骤、中断后不再发请求。运行现有单链测试与新增混合行为测试。
- [x] 1.3 在 `performance/gui/完整性能测试.jmx` 仅追加 10/30/50/100/200 混合准备/采样组，保留原 71 个线程组内容；采样阶段以共享 props 时间边界门控，分阶段原生 JTL 显式 `subresults=true`/`fieldNames=true`，标签为 `business-chain:<scenario>` 与 `business-step:<scenario>:<step>`。运行 `performance/gui/test_env_control.py::UnifiedPlanTests::test_business_mixed_groups_and_prepare_args` 与既有计划测试。

## 2. 混合原生检查与真实短窗口验证

- [x] 2.1 在 `performance/business-flows/checks.py` 实现 `check_mixed_native`（解析分阶段原生 JTL、就绪与共享窗口边界、六操作标签、链/步骤分开吞吐、日志桶/跨阶段冷却）并复用 `check_journal_keys`；补充 `test_business_flows.py::MixedNativePlanTests::test_mixed_shared_window_and_jtl_metrics` 等行为测试，运行 `performance/business-flows/test_business_flows.py` 与 `performance/gui/test_env_control.py` 全部相关测试。
- [x] 2.2 使用本机 JMeter 5.6.3 与真实统一 Docker 容器执行 10 档 2+15 秒短窗口验证（证据实际仅覆盖每线程每阶段单轮业务链调用、0 错误与原生 JTL/日志桶解析）；并用本机原生 JMeter 最小控制器脚本验证共享窗口 WhileController 在 2 线程预热 2 秒/正式 3 秒内连续执行 16/22 轮且 `createTestSample` 步骤子结果无 ERROR；200 档 2200 容量与接线由静态/单位检查覆盖，额外停止压力与 200 真实 seed 本轮不跑。运行后已清理自有容器。
- [x] 2.3 精确更新 `performance/business-flows/README.md` 的混合入口、10/30/50/100/200 默认档位/容量、原生 JTL 标签与解析、停止行为说明；保留既有单次路径入口与历史证据，不改历史 raw 证据。
- [x] 2.4 修复共享窗口 props 键为 Groovy GString 导致 JMX `__groovy` 条件按 String 读取不到 `businessMixedWarmupEnd_<tier>/businessMixedFormalEnd_<tier>` 的根因：`flow.groovy` 中 `stateKey/runStartKey/warmupEndKey/formalEndKey/readyKey/failedKey/abortedKey` 显式转 `String`；通过本地无容器原生 JMeter 接线探针确认循环在共享窗口内连续执行（`outputs/reviews/mixed-business/wiring-probe/`）。未启动容器、未跑真实业务补测。

## 3. 默认完整压测

- [x] 3.1 按默认 60 秒预热 + 600 秒正式采样执行 10/30/50/100/200 完整混合档并保存脱敏证据：10/30/50/100 由补测运行 `20261218t044833Z` 完成，200 档由补测运行 `20261219t165226Z` 完成并合并归档到 `performance/archive/20261218t044833Z/`、`performance/archive/20261219t165226Z/`；最终正式样本 310568、失败 387，其中 200 档业务链混合正式失败 386 条（HTTP 500/timeout，共享 dev 池 10 高并发实测），预热失败 120 条，全部按原始证据记录，未改指标。
- [x] 3.2 已对目标环境选择性补测 `完整性能测试.jmx` 中 `业务链混合 · 10/30/50/100/200人`（预热与正式 JTL `business-{10,30,50,100,200}-{warmup,formal}.jtl`），没有重复其它已成功档位；200 档补测仅修复准备阶段会话登录并发门限 32，保留 60/600 秒窗口与业务负载，不降级。

## 4. 2026-12-19 审查闭环修正

- [x] 4.1 定位 20261218 补测 200 档会话准备 HTTP 500：200 线程同时以 2600 次初始登录压满共享 dev 连接池/Tomcat，observer 记录 37 次 5xx、active=10/pending≈185；在 `performance/business-flows/flow.groovy` 准备阶段增加共享登录并发门限 32（`businessMixedLoginGate`/`gatedLogin`），不新增重试、备份、前置 seed 或预跑；运行 `20261219t165226Z` 验证 200/200 就绪并保留 60+600 秒采样，原始证据归档 `performance/archive/20261219t165226Z/`。
- [x] 4.2 接通统一计划索引 SQL 对照：`performance/gui/env_control.py` 新增 `task-fetch` 前后快照，复用 collector 只读的 `performance_schema.table_io_waits_summary_by_table`（`performance/mysql/init.sh` 增加授权），写入既有列布局 `index/1/windows.csv`；`performance/auth-tasks/flow.groovy` 断言 replay `task_fetch>0`、control `task_fetch=0`；`20261219t165226Z` 实测 prime=1200/replay=1200/control=0。
- [x] 4.3 补齐补测归档与合并来源：`performance/archive/20261218t044833Z/`（正式 68594 增量、合并到 286663）、`performance/archive/20261219t165226Z/`（200 档正式 23905/预热 2972、最终合并 310568/375501）；新增 `performance/archive/recompute_merge.py` 从脱敏 `raw.zip` 独立重算样本数、失败数与整体指标，`merge.json` 记录来源哈希与替换关系。
- [x] 4.4 统一 CLI 完整性检查：`performance/load.sh run` 在 JMeter 退出后调用 `performance/business-flows/checks.py unified-run`，校验五域×五档正式 JTL 存在且非零、无 `prepared-*.failed` 准备失败标记、JTL 无失败样本；异常返回非零并保留原始运行目录，已用 JMeter 退出 0 但无 JTL 的模拟验证失败退出且保留证据。
