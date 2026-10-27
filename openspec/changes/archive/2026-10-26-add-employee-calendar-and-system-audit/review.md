# Plan Review

## Review Record

- Change: `add-employee-calendar-and-system-audit`；repo-local planning root 为 `E:\AI\pandora-actions`，schema 为 `anvil`。
- Reviewer: fresh-context independent plan reviewer；本轮只做 test-plan factual-cleanup 的最终有界复核；上一轮 REVISE 由本次结果取代，不重开整体实现/设计审查。
- Access: read-only；唯一写入为本文件；未修改 source/test/tasks/refs/其他 plan；未运行测试/Maven/Flutter/CI，未派其他 agent。
- Reviewed: 实际 `git diff HEAD -- test-plan.md`、当前 test-plan、以及 changed locator 的只读源码核对。未重审既有 backend/Web 设计。
- Additional cleanup this round: 已核对并记录两段过期 intro blockquote 的删除——audit log 段的 `AuditTrailMysqlTest`/`AuditLogApiTest`/`AuditRedactionTest` 旧合同说明，以及 admin operation audit 段的 `admin_audit_*` 旧合同说明；当前 277 条映射与源码已完成，这两段陈述已过期。删除文本不含 locator、Scenario、Assertion scope 或 Coverage note。
- Closure check:
  - API：`test-plan.md:967` 已改为 `targetTasksUseAssociatedUserIdAndPropagate403`（无 s），row 为 `[X]`；实际 `calendar_api_test.dart:617` 的测试断言 `associatedUserId=77`、`status=IN_PROGRESS/CLOSED`、不发送 `associatedOnly`，并在 403 时映射为 `CalendarFailureKind.denied`，与 Assertion scope 一致。
  - 单卡：`horizontalContactCompletionCardMatchesApprovedGeometryAt390And360Text130` 与截图 row 均为 `[X]`；几何测试断言 390 下 358×112、360×800/1.3 下约 328/最小 112、工具提示全文及实际布局，截图测试使用批准 fixture（林知远/13800002026/zhiyuan.lin@pandora.example/21-24=88%）。姓名 fixture 不同不构成业务缺口。
  - 全量映射：277 条 Test/check 均为 `[X]`；仍保留 9 条真实 partial Coverage notes（详情白名单、标签 ACL 边界、Web-only 入口、新记录月历、日期格返回、历史深链、单行日期、PageHeader 固定、跨组织展示），全 X 不等同所有 THEN 已完备。
  - Diff 未降低任何 Assertion scope，未改 Scenario/业务语义；仅修正 API locator、更新 checkbox、删除已由现有测试覆盖的历史 notes 与两段过期 audit 介绍 blockquote。删除的 notes 是过期历史，9 条 partial notes 未被删除。
- Invalidation scope: any semantic change to a requirement, scenario, design decision, scenario mapping, test/check locator, Assertion scope, or Coverage note. Recomputing a checkbox after unchanged assertions, or external run/log changes alone, does not invalidate this review.
- Scope limit: planning only. Implementation, task completion, test execution/results, CI, and archive readiness are out of scope. Checkbox 是映射状态，不是 test pass；本 review 不写执行结果。

## Findings

### Blocking

- None.

### Non-blocking

- None.

## Verdict

VERDICT: APPROVE
