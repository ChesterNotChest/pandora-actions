# Plan Review

## Review Record

- Change: align-task-department-b-task-permissions
- Reviewer: 独立 DSH 全新上下文审查；未参与实现，未创建或调用子代理，未调用 GPT/Codex
- Access: read-only；仅写本 `review.md`
- Reviewed plan: `proposal.md`、全部 7 份 `specs/**/spec.md`、`design.md`、当前 `test-plan.md`；源码只读，仅核对 locator 与断言。
- Verification: 7 capability / 50 Requirement / 279 Scenario；279 个标题、顺序和 Assertion scope 与基线一致；578 rows / 550 `[X]` / 28 `[ ]`；35 条 Coverage note。当前变更的两行为 `test-plan.md:168`（改为 `OrganizationReadOnlyNoRepairMysqlTest.java::readOnlyNoRepair` `[X]`）与 `170`（新的真实 focused MySQL 说明），其余 approved mapping、checkbox、notes 与 scope 保持不变。
- Source mapping: `OrganizationReadOnlyNoRepairMysqlTest.java::readOnlyNoRepair`（49-143）确实构造有效/离职/跨部门 owner，并调用真实 `TaskPermission` 的 view/edit/review/currentReviewer、viewScope 与 `TaskService.list`；`snapshot`（240-257）对 task/task_user/notification/notification_user/app_user/department/team/business_audit_log/task_version/role_permission 十张表执行 `select *` 前后快照，`assertEquals(before, snapshot(jdbc))` 验证无持久写入，且无效跨部门 owner 被安全拒绝。`test-plan.md:170` 已如实界定通知服务仍为 C 边界 mock、非完整 A/C app 链；未宣称大 E2E 或未发生的行为。
- Invalidation scope: any semantic change to a requirement, scenario, design decision, scenario mapping, test/check locator, Assertion scope, or Coverage note. Recomputing a checkbox after checking unchanged assertions, or external run/log changes alone, does not invalidate this review.
- Scope limit: planning only。每个 row 不必独自覆盖全部 THEN；联合 rows 允许，未覆盖 THEN 已由 Coverage note 准确说明。不评审实现完成、tasks/test 运行结果或 archive readiness。

## Findings

### Blocking

- None.

### Non-blocking

- None.

## Verdict

VERDICT: APPROVE
