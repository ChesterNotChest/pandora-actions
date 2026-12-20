# 业务链单次路径核对结果（2026-12-17）

本目录记录六条复杂业务操作链的 1 线程单次路径核对结果：每条链只执行一轮完整业务操作，操作完成后即停止（`--iterations 1`，实际窗口记录为预热 0、最长启动窗口 30 秒）。本阶段不要求 600 秒连续采样，也不代表 10／30／50 并发正式压测结果。

## 结果汇总

| 链 | 完成轮次 | 整链耗时 P95(ms) | 错误率 | 步骤与耗时 P95(ms) | 检查 |
| --- | ---: | ---: | ---: | --- | --- |
| `task-query` | 1 | 3054 | 0.0 | task-list 2972，task-detail 61 | 通过 |
| `task-write` | 1 | 827 | 0.0 | task-create 480，task-update 290，task-readback 36 | 通过 |
| `task-calendar-browse` | 1 | 610 | 0.0 | calendar-month 151（实际 6 次月网格请求）、calendar-week 46、calendar-day 60、task-detail 40 | `calendar_capture` 通过 |
| `journal-write` | 1 | 810 | 0.0 | journal-create 542，journal-update 137，journal-readback 110 | `journal_keys` 通过 |
| `customer-query` | 1 | 793 | 0.0 | customer-list 723，customer-detail 35 | 通过 |
| `task-review-and-acceptance` | 1 | 1598 | 0.0 | review-task-create 841，review-eligibility 43，review-accept 219，acceptance-request 212，acceptance-eligibility 42，acceptance-review 175，final-readback 35 | 通过 |

## 说明

- 各链证据位于本目录对应 `<scenario>/path-check/`，包含 `samples.csv`、`run.json`、`metrics.json`、`checks.json`，日志链另含 `journal-db.json`。
- 日历链录制清单位于 `performance/business-flows/calendar-capture.json`，来源于本机 Android 模拟器实际操作；录制步骤说明见 `performance/business-flows/calendar-recording-checklist.md`。
- 本次运行使用本机原生 Java 17 + JMeter 5.6.3 + 本地 MySQL 9.3（`127.0.0.1:33306/runtime_test`）+ 后端 `dev,loadtest`（`127.0.0.1:18080`）；夹具由共享 GUI 的 `env_control.py::seed_fixture` 在迁移后的真实数据库播种。
- 所有运行均以业务操作成功完成为结束条件，未等待固定采样时长。
