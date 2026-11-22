# Plan Review

## Review Record

- Change: align-task-department-a-organization-personnel
- Reviewer: 独立 DSH 全新上下文审查；未参与实现，未创建或调用子代理，未调用 GPT/Codex
- Access: read-only；仅写本 `review.md`
- Reviewed plan: `proposal.md`、全部 A delta `specs/**/spec.md`、`design.md`、`test-plan.md`，只读核对相应源码断言；未以运行结果代替计划审查，未评审 A tasks 或实现完成。
- Verification: spec 273 Scenario / plan 273 Scenario；61 个当前 Requirement 与全部当前 Scenario 标题精确对应；32 条 REMOVED Requirement 不进入当前 plan。529 rows / 1 `[X]` / 528 `[ ]` / 123 Coverage note。唯一 `[X]` 为 `DepartmentServiceTest::archiveClearsDepartmentTaskDisplayOrdersInSameTransaction`，其 note 明确只验证 lock→cleaner→save、不真实事务；真实事务由 B 的 SQLite/MySQL actual `DepartmentService` 路径覆盖，A 不冒充全链。`OrganizationBusinessIntegrationTest::archiveClearsDisplayOrdersAndKeepsRelations` 仍未实现并保持 `[ ]`，note 明确 legacy HTTP fixture 无 task_user 设置。
- Contract check: `proposal.md:21`、`design.md:44`、`specs/backend--department/spec.md:45,167,171,183`、`test-plan.md:199-209` 已将范围统一为：任务字段、task_user 行/disabled、历史不改写；唯一例外是同一部门归档事务/部门锁通过 B 窄能力清空本部门任务非空 display_order，失败回滚、重复幂等；既有手工名单替换/显式解除关联不受影响，不新增历史回填/回退或字段。
- Invalidation scope: any semantic change to a requirement, scenario, design decision, scenario mapping, test/check locator, Assertion scope, or Coverage note. Recomputing a checkbox after checking unchanged assertions, or external run/log changes alone, does not invalidate this review.
- Scope limit: planning only。每个 row 不必独自覆盖全部 THEN；A 无 tasks 实现，未实现 A 全链 locator 继续保留 `[ ]`，不要求 B 承担 A fullApp。

## Findings

### Blocking

- None.

### Non-blocking

- None.

## Verdict

VERDICT: APPROVE
