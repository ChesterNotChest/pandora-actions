# 交给 GPT 的后续执行提示词

请接手 Pandora 项目的 `add-load-test-business-flows` 实现分支，完成剩余正式验证工作。请始终使用简体中文进行说明、思考和汇报，命令/代码/路径/标识符保持原文。

## 工作区与基线

- 工作区：`D:/Mine/code/thirdP/demo-pr-business-flows`
- 当前本地分支：`feat/implement-load-test-business-flows`
- 规划合入基线：`c85bc368c8d8b458c4fcab3b8120aa57c3036b6f`（PR #151 已合入远程 `test/backend-performance-200`）
- 实现提交：`d2cce31e`（只有本地提交，**未经我明确要求不要 push**）
- 先阅读工作区根目录 `HANDOFF.md` 和 `openspec/changes/add-load-test-business-flows/` 下的 `design.md`、`test-plan.md`、`review.md`、`tasks.md`。
- 开始工作前按仓库规则执行 `git fetch --all --prune`，检查远端和本地改动；保护已有未提交修改。提交信息遵循仓库格式 `- NEW|AMEND|FIX 中文短句`，不要加 `Co-Authored-By` / 生成标记。

## 已经完成的内容（不要无必要重写）

已实现并本地提交：

- `performance/business-flows.jmx`：六条独立业务链线程组和 sampler（`task-query`、`task-write`、`task-calendar-browse`、`journal-write`、`customer-query`、`task-review-and-acceptance`）。
- `performance/business-flows/flow.groovy`：六条链回放、整链/步骤样本分离、独立角色会话、日志 60 秒桶与键池隔离、日历按录制清单仅回放非本地切换请求。
- `performance/business-flows/fixture.py`：在共享 GUI `env_control.py::seed_fixture` 中追加日志账号池；保留原 200 业务账号、创始人 201、探针 202、客户/任务/日历派生 ID；manifest/baseline 追加日志池与计数/检查。
- `performance/gui/env_control.py`：`seed_fixture` 支持 `journal_threads`、`journal_warmup_seconds`、`journal_sample_seconds`；`prepare-tier` 支持对应 CLI 参数；env 会话新增 dbHost/dbPort/dbName/dbUser/profile/baselineFile。
- `performance/business-flows/validate.py`、`checks.py`、`run.py`：运行前校验、四个计划检查函数、JMeter 运行与脱敏证据汇总。
- `performance/business-flows/README.md`、`calendar-recording-checklist.md`、`calendar-capture.json`（当前 `blocked`）。
- 冒烟证据：`performance/evidence/business-flows/smoke-20261217/`，是缩短窗口 1 线程冒烟，不是正式 60/600 秒及 10/30/50 档证据。

已验证：

- `performance/business-flows/test_business_flows.py` 8 项通过，`performance/gui/test_env_control.py` 12 项通过。
- 真实本地 MySQL 9.3 迁移库上实际执行 `seed_fixture(journal_threads=50)` 成功，`check_shared_fixture` 通过，10/30/50 容量 110/330/550。
- 本机原生 Java 17 + JMeter 5.6.3 + 本地 MySQL/后端上五条链冒烟通过；`journal-write` 实际数据库新日志与 `check_journal_keys` 通过。

## 尚需你完成

1. 确认环境：
   - 检查 Docker/Docker Compose 是否可用，以便按统一 GUI 的 `performance/gui/env_control.py` 生命周期准备会话；当前主机此前没有 Docker，若仍不可用要明确汇报阻塞并说明所使用的等价原生环境。
   - 检查/准备 Java 17、JMeter 5.6.3。`.cache/tools/apache-jmeter-5.6.3/bin/jmeter.bat` 和 `.cache/local-mysql/data` 是之前的本地忽略缓存；后端 jar 在 `D:/Mine/code/thirdP/demo/pandora_server/target/server-1.0.0.jar`（注意确认其与当前代码基线一致）。
   - 检查 Android 模拟器、system-image、AVD 和虚拟化状态。
2. 日历录制（若模拟器可用）：
   - 按 `performance/business-flows/calendar-recording-checklist.md` 在 Android 模拟器实际走默认月视图、进入周视图、进入日视图、打开任务详情；只记录实际发出的业务请求，本地切换标记 `local_only=true` 且 `request=null`。
   - 脱敏后更新 `performance/business-flows/calendar-capture.json`，运行 `check_calendar_capture`；若模拟器仍不可用，保留 `blocked` 状态并明确汇报，不得伪造录制结果。
3. 正式压测：
   - 使用统一入口/相同端口与 profile 准备每档会话；推荐日志池 `--journal-threads 50 --journal-warmup-seconds 60 --journal-sample-seconds 600`（满足 10/30/50 档 110/330/550 容量）。
   - 每条链先做 1～2 用户校准，再独立运行 10、30、50 并发三档；默认 60 秒预热 + 600 秒采样（不要用短窗口冒烟替代正式结果）。每场景独立串行运行，避免在同一后端混合并发却当作独立结果。
   - 日志链每次运行前必须重新准备业务日无日志的空库/夹具，运行器会拒绝当天已有日志；运行后核对数据库实际新日志与 `check_journal_keys`。
   - 保存脱敏证据到 `performance/evidence/business-flows/<scenario>/<label>/`（默认 `run.py` 证据结构），运行：
     ```bash
     python performance/business-flows/run.py aggregate --evidence performance/evidence/business-flows --out performance/evidence/business-flows/summary.json
     python performance/business-flows/checks.py run-report --report performance/evidence/business-flows/summary.json
     ```
   - 不要覆盖或把 `smoke-20261217` 冒烟证据混入正式 summary。
4. 完成后汇报：
   - 实际跑过的场景与档位、整链和分步骤 P95、吞吐量、错误率、实际采样窗口、证据路径。
   - 明确的剩余缺口和阻塞来源；未完成项不要勾选为完成。
   - 未经我明确要求，不要 push、不要合并 PR、不要改写已批准规划语义；若需要调整契约，按 Anvil 流程重新评审并记录。
   - 实现分支保留本地，等待我的推送指令。
