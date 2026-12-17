# 业务链独立压测

本目录实现 `openspec/changes/add-load-test-business-flows`：在统一 GUI 压测会话提供的同一套后端与 MySQL 上，按场景独立回放六条业务链。

## 文件

- `performance/business-flows.jmx`：六个独立线程组（`task-query`、`task-write`、`task-calendar-browse`、`journal-write`、`customer-query`、`task-review-and-acceptance`），仅当前场景线程数属性非零。
- `performance/business-flows/flow.groovy`：JSR223 回放逻辑、整链/分步骤样本输出，令牌与口令不落盘。
- `performance/business-flows/fixture.py`：共享 `seed_fixture` 调用的日志账号池追加逻辑。
- `performance/business-flows/validate.py`：会话、端口、profile、日期、容量、账号与已有日志的运行前校验。
- `performance/business-flows/checks.py`：四个计划检查 `check_shared_fixture`、`check_calendar_capture`、`check_journal_keys`、`check_run_report`。
- `performance/business-flows/run.py`：运行器与报告汇总。
- `performance/business-flows/calendar-recording-checklist.md`：Android 模拟器录制步骤；当前环境缺口与状态见 `calendar-capture.json`。

## 共享 GUI 接线

`performance/gui/env_control.py` 沿用 `PROJECT=pandora-performance-unified`、`DB_PORT=33306`、`APP_PORT=18080`、`MANAGEMENT_PORT=9280`、`DB_NAME=runtime_test`、profile `dev,loadtest`（或 `prod`）。`seed_fixture` 新增可选参数：

- `journal_threads`（默认 0，不追加日志账号）
- `journal_warmup_seconds`（默认 60）
- `journal_sample_seconds`（默认 600）

统一入口可执行：

```bash
python performance/gui/env_control.py prepare-tier --run <gui-run-dir> \
  --domain business --tier 10 \
  --journal-threads 50 --journal-warmup-seconds 60 --journal-sample-seconds 600
```

日志账号按 `线程数 × ceil(窗口秒数 / 60)` 计算：10/30/50 线程默认分别需要 110/330/550 个账号。使用一次 `--journal-threads 50` 的 550 账号池可分别支持 10/30/50 档；每次独立运行仍应通过统一入口重置夹具。追加逻辑保留原 200 个业务账号、创始人（201）、探针（202）、客户与任务/日历派生 ID，专用部门与 `perfjournal-` 命名空间独立；主键由数据库自增插入结果取得并以用户名业务键回查。

## 单场景运行

前置：统一 GUI 会话已准备（`<gui-run-dir>/env.json`、`state.json`、`manifest.json`、`baseline.json` 存在），本机可用 JMeter 5.6.3。运行器先校验会话/URL/MySQL/端口/profile/日期/容量/账号/空日志，再启动 JMeter；实际采样窗口为 60 秒预热 + 600 秒正式采样（可用参数调整，校准建议 1～2 线程）。

```bash
python performance/business-flows/run.py run --run <gui-run-dir> \
  --scenario task-query --threads 1 --label calibration
python performance/business-flows/run.py run --run <gui-run-dir> \
  --scenario task-query --threads 10 --label 10
```

`--jmeter` 或 `JMETER_HOME` 指定 JMeter（5.6.3 的 Groovy 3 需使用 Java 17 等兼容 JDK；可设置 `JAVA_HOME`，运行器会将其 `bin` 置于子进程 `PATH` 前）。日志链正式采样前会核对数据库业务日为空及日志账号主键/部门与 manifest 一致；采样后核对数据库实际新日志。日历链要求先完成 Android 模拟器录制，否则运行器与流脚本都会明确拒绝（`--calendar-capture` 可指定录制文件路径，但同样必须通过录制与脱敏检查）。

## 证据与指标

每次运行在 `performance/evidence/business-flows/<scenario>/<label>/` 写入脱敏证据：

- `samples.csv`：整链（`sample_type=chain`）与分步骤（`sample_type=step`）样本；每条包含 `window`、`scenario`、`step`、`thread`、`iteration`、匿名 `key`、`user_id`、`business_date`、`operation`、`code`、`success`、`elapsed_ms`、`started_ms`、`ended_ms`、`error`、`record_id`、`content`。
- `run.json` / `metrics.json`：实际线程数、采样窗口、整链与每条步骤的 `count`、`p95_ms`、`throughput_per_s`、`error_rate`，以及 `aggregation` 声明整链与步骤分开统计。
- `journal-db.json`：日志链数据库实际创建记录（实际主键、账号、业务日期、最终正文）。
- `checks.json` 对应检查结果写入 `run.json.checks` 或单独文件；日志链运行后执行 `check_journal_keys`。
- `results.jtl` / `jmeter.log`：JMeter 原始结果（不含凭据）。

汇总与校验：

```bash
python performance/business-flows/run.py aggregate \
  --evidence performance/evidence/business-flows --out performance/evidence/business-flows/summary.json
python performance/business-flows/checks.py run-report \
  --report performance/evidence/business-flows/summary.json
```

空日志键池与限速：`journal-write` 每线程每 60 秒至多启动一轮，预热池与采样池互斥；键池耗尽、键复用、跨业务日或发现业务日已有日志时中止并报错。报告单独注明日志限速，不将整链和步骤样本重复计入同一吞吐指标。

## 单次业务路径核对

选择一个场景，用一个虚拟用户执行一遍整链。将证据目录与正式分档结果分开。这里的采样窗口作为最长启动窗口，整链完成后立即退出。路径验收看步骤、业务断言和整链成功状态。

```bash
python performance/business-flows/run.py run --run <gui-run-dir> \
  --scenario task-query --threads 1 --warmup-seconds 0 --sample-seconds 30 \
  --iterations 1 --label path-check --evidence-dir performance/evidence/business-flows/path-check
```

核对日志路径前，使用同一窗口配置准备当天的空日志键。日历路径仍需本机 Android 模拟器的实际录制。各次结果以对应目录的 `samples.csv`、`run.json` 和 `checks.json` 为准。