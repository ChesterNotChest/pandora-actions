# Plan Review

## Review Record

- Change: `add-employee-calendar-and-system-audit`
- Reviewer: fresh-context independent plan reviewer；本轮复核 B1/B2/B3 闭环、员工视图/审计增量可实施性与受影响合同一致性，未参与作者修订，未派其他 agent。
- Access: read-only；本文件是唯一的 change 目录 review 写入；按用户要求另写内部完整结果，未修改计划、源码、refs、commit、主规格或任务。
- Reviewed plan: `proposal.md`、`design.md`、`specs/backend--task/spec.md`、`specs/backend--admin-audit-log/spec.md`、`specs/frontend--admin-operation-audit/spec.md`、`specs/frontend--field-person-calendar/spec.md`、`test-plan.md`、`tasks.md`；用现有 `ai_objective_stats.dart`、`CompletionRateResponse.java`、`backend_audit_repository.dart` 只读核对跨端边界。原 journal/backend task/人员基础业务未重审。
- Employee view verdict: **APPROVE**。目标概览已进入 `backend--task`（7 Scenario），返回允许的 userId/姓名/电话/邮箱/month 与 `completed/executable/applicable` 计数，不返回 `ratePercent`；AI/目标共用整数 `completionPercent`，1/3=33%、2/3=67%、0 分母“暂无可统计任务”，并有同夹具测试映射。月历-only、2×2、任务条/+n、共享 marker、无周/日、资料仅姓名/电话/邮箱、全有或全无授权均已对齐。
- Audit increment verdict: **APPROVE**。两个 audit delta 已补齐 `GET /api/audit-logs/stats` 7 Scenario 与 52 周热力图 11 Scenario；窗口/364 日含本周/BusinessTime 半开/按日 DB 聚合/零填/筛选隔离/失败红成功绿混合/权限错误态均有 specs 与 test-plan 映射。原 details/失败安全方案保留：成功同事务、失败回滚后独立 tx、单终态、白名单详情、稳定安全错误、`audt` 权限与脱敏边界；新 stats/wall 只输出聚合计数，不暴露明细/PII。
- Overall verdict: **APPROVE**。
- Prior review inheritance: 上一轮 REVISE 的 B1/B2/B3 已逐项闭环；原 journal/backend task/人员基础业务未变合同继承原 APPROVE，本轮不重开。
- Dependency/validation snapshot: 当前工作树 HEAD `d3f056d`；`openspec validate add-employee-calendar-and-system-audit --type change --strict --json --no-interactive` 为 `valid=true`、`issues=[]`；`git diff --check b65300e -- openspec/changes/add-employee-calendar-and-system-audit` 退出码 0。test-plan 为 203 Scenario / 239 Test/check（12 `[X]`、227 `[ ]`），全部 Scenario 有 Test/check 与 Assertion scope；`[X]` 仍仅是原 journal/people lookup 的 map，新增员工/审计测试全部 pending。未运行 Flutter/Java/build/CI/回归，未执行测试。
- Invalidation scope: any semantic change to a requirement, scenario, design decision, scenario mapping, test/check locator, Assertion scope, or Coverage note。仅在断言未变时重算 checkbox，或外部运行/日志变化，不使本审查失效。
- Scope limit: planning only；实现、tasks 完成度、测试执行、CI 和 archive readiness 不在本审查范围。未变 journal/backend task/人员基础业务不重审。

## Findings

### Blocking

None.

### Non-blocking

- `specs/backend--admin-audit-log/spec.md:28-30` 允许创建失败 `targetId=null`；现有前端解析器 `pandora_actions/lib/admin/features/audit/api/backend_audit_repository.dart:305-314` 仍把非 GOAL_HOME 的 null target 判为 malformed，且 `test-plan.md:38-42` 只有后端 null-target 测试。建议实现时补一个 `success=false, targetId=null` 的前端失败行夹具，断言只显示目标类型、不伪造 id、不报 malformed；并把后端 `failedCreateUsesNullTargetIdWithoutFabrication` 扩到“已生成 id 后回滚”的创建失败。该边界可在实现中闭合，不阻止本轮计划批准。

## Verdict

VERDICT: APPROVE
