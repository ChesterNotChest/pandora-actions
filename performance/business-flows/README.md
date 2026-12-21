# 业务链独立与混合压测

本目录实现 `openspec/changes/archive/2026-12-20-add-load-test-business-flows`：在统一 GUI 压测会话提供的同一套后端与 MySQL 上，提供六条独立业务链入口（单次路径核对）以及统一原生计划中的持续混合档。

## 文件

- `performance/gui/完整性能测试.jmx`：主入口使用的统一原生计划，新增 `准备 · 业务链混合 · 10/30/50/100/200人` 与 `业务链混合 · 10/30/50/100/200人`，原有 71 个线程组保留。混合档默认 60 秒预热 + 600 秒正式采样，使用共享 `run_start/warmup_end/formal_end` 时钟、分阶段原生 JTL 与共享窗口门控。
- `performance/business-flows.jmx`：六个独立线程组（`task-query`、`task-write`、`task-calendar-browse`、`journal-write`、`customer-query`、`task-review-and-acceptance`），仅当前场景线程数属性非零；保留用于单次路径核对/针对性验证。
- `performance/business-flows/flow.groovy`：JSR223 回放逻辑、固定主/审核会话、等权随机候选链选择、日志冷却跳过、混合原生整链/步骤样本输出及单链 CSV 输出；令牌与口令不落盘。
- `performance/business-flows/fixture.py`：共享 `seed_fixture` 调用的日志账号池追加逻辑。
- `performance/business-flows/validate.py`：会话、端口、profile、日期、容量、账号与已有日志的运行前校验。
- `performance/business-flows/checks.py`：`check_shared_fixture`、`check_calendar_capture`、`check_journal_keys`、`check_run_report`、`check_mixed_native`。
- `performance/business-flows/run.py`：独立场景运行器与报告汇总；保留单次路径入口。
- `performance/business-flows/calendar-recording-checklist.md`：Android 模拟器录制步骤；当前环境状态见 `calendar-capture.json`。

## 共享 GUI 接线

`performance/load.cmd` 经 `load.ps1` 加载 `performance/gui/完整性能测试.jmx`；`performance/load.sh run` 以非 GUI 运行同一计划。两者复用 `performance/gui/env_control.py` 的一后端一 MySQL 生命周期，端口 `33306/18080/9280` 与 profile `dev,loadtest`（或 `prod`）不变。

`seed_fixture` 支持可选日志账号参数：

- `journal_threads`（默认 0，不追加日志账号）
- `journal_warmup_seconds`（默认 60）
- `journal_sample_seconds`（默认 600）

日志账号按 `线程数 × ceil(窗口秒数 / 60)` 计算，默认 60/600 下 10/30/50/100/200 档分别需要 110/330/550/1100/2200 个账号。混合档通过 `prepare-tier.bsh` 将 `business <tier> <tier> <warmup> <sample>` 传入现有 `env_control.py prepare-tier`，默认仍为 60+600；每个档自行准备/清理其夹具与专用 `perfjournal-` 部门，原 200 业务账号、创始人（201）、探针（202）及客户/任务/日历派生 ID 保持。

## 混合档行为

- 六条现有链作为操作候选池，每个 VU 在窗口内等权随机选择当前可执行链，整链执行完再选下一条；不做 6! 排列，不以六条独立串行替代混合。
- 每 VU 固定合法员工主会话，审核链固定同部门合法负责人独立会话；仅初始化阶段登录一次，令牌在预热/正式阶段复用，不重登/登出。日志链使用独立键池账号。
- 日志每线程每 60 秒至多一轮，键迭代号按阶段内经过的 60 秒桶计算，与 VU 轮次序号分离；冷却期间跳过日志并继续其他链，不阻塞线程；跨 warmup/sample 边界仍遵守 60 秒创建间隔。
- 所有目标 VU 完成会话和日志键准备后通过就绪同步进入共享窗口；预热只在 `[run_start, warmup_end)`、正式只在 `[warmup_end, formal_end)` 启动轮次。
- 每轮输出一个顶层原生 `SampleResult`，标签 `business-chain:<scenario>`（六种操作标签可在原生 Aggregate 查看操作指标）；步骤以 `subresults=true` 的子结果写入，标签 `business-step:<scenario>:<step>`，分阶段 JTL 为 `business-<tier>-warmup.jtl` / `business-<tier>-formal.jtl`（含表头 CSV）。`checks.py mixed-native` 按标签前缀分开统计，吞吐只按整链行计算；GUI TOTAL 不作为链/步骤去重口径。准备/登录/会话阶段不进入业务 JTL。
- Stop/StopNow 可中断等待与会话准备；准备子进程沿用 `prepare-tier.bsh` 的中断终止逻辑；进行中轮次在收到中断后不再发起新 HTTP 请求，日志冷却不 sleep 等待。

## 独立场景与单次路径核对

前置：统一 GUI 会话已准备（`<gui-run-dir>/env.json`、`state.json`、`manifest.json`、`baseline.json` 存在），本机可用 JMeter 5.6.3 与 Java 17。独立运行器先校验会话/URL/MySQL/端口/profile/日期/容量/账号/空日志，再启动 JMeter；默认窗口为 60 秒预热 + 600 秒正式采样。

```bash
python performance/business-flows/run.py run --run <gui-run-dir> \
  --scenario task-query --threads 1 --label calibration
python performance/business-flows/run.py run --run <gui-run-dir> \
  --scenario task-query --threads 10 --label 10
```

单次路径核对保留，选择一个场景、一个虚拟用户执行一遍整链：

```bash
python performance/business-flows/run.py run --run <gui-run-dir> \
  --scenario task-query --threads 1 --warmup-seconds 0 --sample-seconds 30 \
  --iterations 1 --label path-check --evidence-dir performance/evidence/business-flows/path-check
```

旧路径证据保留在 `performance/evidence/business-flows/path-check`，不作为默认 60+600 五档正式结果。

## 检查与证据

独立场景证据写入 `performance/evidence/business-flows/<scenario>/<label>/`；检查命令：

```bash
python performance/business-flows/run.py aggregate --evidence performance/evidence/business-flows --out performance/evidence/business-flows/summary.json
python performance/business-flows/checks.py run-report --report performance/evidence/business-flows/summary.json
python performance/business-flows/checks.py journal-keys --samples <samples.csv> --manifest <manifest.json>
python performance/business-flows/checks.py mixed-native --evidence <gui-run-dir> --tiers 10
```

混合档短窗验证证据保存在 `outputs/reviews/mixed-business/`，实际时长以窗口元数据及 JTL 时间戳为准；未执行默认 660 秒完整档位时不得标记正式采样完成。
