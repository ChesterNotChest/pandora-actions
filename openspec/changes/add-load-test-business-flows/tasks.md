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

- [ ] 3.1 按默认 60 秒预热 + 600 秒正式采样执行 10/30/50/100/200 完整混合档并保存脱敏证据；本轮未执行完整 660 秒/五档压测，保持未完成。
- [ ] 3.2 待用户/父代理选择补测：修复后在目标环境选择性补测 `完整性能测试.jmx` 中 `业务链混合 · 10/30/50/100/200人`（预热与正式 JTL `business-{10,30,50,100,200}-{warmup,formal}.jtl`）；本轮按指示未启动容器、未发起任何正式或短窗业务补测。
