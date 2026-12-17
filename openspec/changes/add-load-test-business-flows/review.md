# Plan Review

## Review Record

- Change: add-load-test-business-flows
- Reviewer: Independent fresh-context Anvil reviewer (pr151_plan_review)
- Access: read-only. This file is the only write.
- Reviewed plan: proposal.md, design.md, test-plan.md, and .openspec.yaml (`skip_specs: true`, no delta specs). Read the relevant task, journal, and customer backend contracts for feasibility. The shared GUI source is a documented integration prerequisite, with its source SHA pending from the integrator.
- Invalidation scope: any semantic change to a requirement, scenario, design decision, scenario mapping, test/check locator, Assertion scope, or Coverage note. Recomputing a checkbox after checking unchanged assertions, or external run/log changes alone, does not invalidate this review.
- Scope limit: planning only. Implementation, task completion, test execution, and archive readiness are out of scope.

## Findings

### Blocking

- None.

### Non-blocking

- None.

## Verdict

VERDICT: APPROVE

# 计划复审 — 2026-12-17

## Review Record

- Change: `add-load-test-business-flows`
- 被审提交：`c48df353d877b7701c7dce86c12a4f07cea60410`
- 审查者：独立 DSH 审阅者；父代理复核了现有夹具入口和任务请求合同。
- 审查范围：六份计划文件、当前测试环境接线、相关业务接口与正式规格。本分支已吸收该计划以统一管理，实施仍待本轮修改关闭。

## Findings

### Blocking

1. **日志账号容量与共用环境的接线方案尚未落实。** `design.md` 要求 50 线程默认使用 550 个日志账号，现有 `performance/gui/env_control.py::seed_fixture` 则固定种入 200 个业务用户，另有创始人和读取探针。请明确独立 `business-flows.jmx` 如何复用既有一后端、一 MySQL 的容器生命周期与端口/profile，以及日志账号如何追加或参数化、如何更新 manifest/baseline 和派生 ID、如何保持其他四类场景的账号及数据含义。可保留独立场景入口；设计需给出具体复用入口、文件/方法和容量计算接线，避免执行时再临时设计第二套环境。

### Non-blocking

1. **关键接口和必需输入需要写实。** 在设计和任务中明确 `POST /api/tasks` 的 `assigneeUserIds` 至少一个、普通员工的有效部门前提；任务修改为 `PUT /api/tasks/{id}`，审核/验收通过走 `POST /api/tasks/{id}/review` 的 `ACCEPT`，申请验收走 `POST /api/tasks/{id}/terminate`。日志链明确 `PUT /api/journals/daily` 的当天新键、同键修改和按 ID 回读；客户链明确列表与详情接口及有效授权。保留人工审核夹具和每轮独立任务，按现有接口编排。

## Verdict

VERDICT: REVISE

## PR #153 实施走审（2026-12-17）

- 被审实现：`031551d4`、`cd26f3ce`；合入目标为 `test/backend-performance-200`。
- 独立 DSH 已核对运行器、JMX、六条业务链、日志专用账号池、共享环境接线、日历实际录制及整链/步骤指标；父代理复核了关键调用链和提交差异。
- 原计划复审的共享夹具与接口接线意见已落实：日志池接入 `seed_fixture`，默认 10/30/50 档容量为 110/330/550；任务、日志、客户接口及审核验收流转均沿用现行业务合同。
- 已清理两份过时根目录交接便条；实际执行入口与操作说明保留在 `performance/business-flows/README.md`。提交钩子的规范引用统一为 `AGENTS.md`，原实现提交的作者、作者时间及提交时间保持原样。
- DSH 与父代理实际运行现有 `test_business_flows.py` 8 项、`test_env_control.py` 12 项，全部通过；已核对仓库内六条链的单次路径证据及日历录制清单。
- 正式 10/30/50 分档采样由任务 3.1 继续推进，本 change 保持 active。
- 实施结论：LGTM。
