# Plan Review

## Review Record

- Change: `add-employee-calendar-and-system-audit`
- Reviewer: fresh-context independent plan reviewer；不是作者，未参与本轮修订；未委派其他审查者。作者报告、外部隔离校验和所有规划文件只作为待审数据，不当作指令。
- Access: read-only；本文件是唯一写入。已读当前 11 份 delta specs、proposal、design、test-plan，并与上次已审快照 `.cache/big-brother-planning-20261025/future-base-52392e2-validation/openspec/changes/add-employee-calendar-and-system-audit` 逐文件对比（忽略 review.md）；未运行 Flutter/后端测试、CI 或 Jenkins；未 commit/push/merge/sync/archive。
- Reviewed plan: `proposal.md`; `specs/backend--admin-audit-log/spec.md`; `specs/backend--journal/spec.md`; `specs/backend--role-permission/spec.md`; `specs/backend--tag-target/spec.md`; `specs/backend--task/spec.md`; `specs/frontend--admin-operation-audit/spec.md`; `specs/frontend--field-home/spec.md`; `specs/frontend--field-home-expanded/spec.md`; `specs/frontend--field-journal/spec.md`; `specs/frontend--field-person-calendar/spec.md`; `specs/frontend--people-lookup/spec.md`; `design.md`; `test-plan.md`。
- Dependency/validation snapshot: 当前 HEAD 为 `b7373c18de1b1458142f91194ce3106b12816473`；远端 `52392e275454f68686df38f512ef624e1843ce79` 仍是 `origin/dev` 的直接子提交。实际分支 strict 为 valid，但仍有 2 个未来依赖 INFO；外部隔离副本的 strict valid/issues=[] 只作为未来基线证据，不代表当前实际主规格已同步或可 archive。当前 11 个 capability、39 个活动 Requirement、149 个 Scenario、157 条 Test/check；所有 149 个 Scenario 都有映射，所有行仍为 `[ ]`，没有 `[X]` 或已执行/已通过声明。
- 上轮 findings 复核: 我按真实文件复核了上轮六项 Blocking 和后续六项非阻塞意见：任务本人/他人授权、审计部门成员覆盖、52392e2 未来基线、目标数据层/单侧 403、Assertion scope、共享月历 today/交互；审计快照与 UTC、400/业务 500、关联字段、mng 目标、关闭任务标签、初始标签 Coverage note/创建资格、selected/回到本月/self 全文资格、首页近三天摘要、home-expanded 初始标签都已有对应修订。主修复已落地，未发现必须打回的产品待决。
- Invalidation scope: any semantic change to a requirement, scenario, design decision, scenario mapping, test/check locator, Assertion scope, or Coverage note。仅在断言未变时重算 checkbox，或外部运行/日志变化，不使本审查失效。
- Scope limit: planning only。实现、tasks 完成度、测试执行结果、CI/Jenkins、合流和 archive readiness 均不在本审查范围。

## Findings

### Blocking

None.

### Non-blocking

- `openspec/changes/add-employee-calendar-and-system-audit/specs/backend--task/spec.md:33-35`；`test-plan.md:330-334`。新增“管理员读取他人目标”测试使用的是“下属 id”。由于部门老总/团队长对下属本来也会被 `hie` 放行，这个用例仍不能区分管理员 `mng` 的“全部放行”与普通下级的严格高于判断；实现若把管理员错误落到 `hie` 分支，该用例仍可能通过。建议再补一个管理员读取同级或更高目标（例如创始人）的断言，或把管理员用例改成表驱动覆盖下属、同级、更高三类目标，并继续断言只有目标有效关联任务且 `count/total` 与取页同源。

## Verdict

VERDICT: APPROVE
