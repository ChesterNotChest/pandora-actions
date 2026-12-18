# Plan Review

## Review Record

- Change: align-security-test-expectations
- Reviewer: 独立 fresh-context 复审子代理（未参与计划编写，使用全新上下文）
- Access: read-only; this file is the only write
- Reviewed plan: proposal.md、design.md、test-plan.md、.openspec.yaml（`skip_specs: true`，无 delta specs）；只读参考了 `openspec/specs/backend--user/spec.md`、`openspec/specs/backend--notification/spec.md`、`openspec/changes/add-security-tests/test-plan.md`、`openspec/changes/add-security-tests/{design.md,review.md}`、`SecurityAuthTest.java`、`SecurityAccessTest.java`、`SyntheticSecuritySupport.java`、`AuthSessionOperations.java`、`NotificationOperations.java`、`AuthSessionRefreshMysqlTest.java`、`RefreshTransactionMysqlTest.java`、`security/report.py`、`security/run-security.sh`、`security/security-report.md`、`security/security-issues.md`、`security/evidence/sqlmap/summary.json`
- Invalidation scope: any semantic change to a requirement, scenario, design decision, scenario mapping, test/check locator, Assertion scope, or Coverage note. Recomputing a checkbox after checking unchanged assertions, or external run/log changes alone, does not invalidate this review.
- Scope limit: planning only. Implementation, task completion, test execution, and archive readiness are out of scope.

## Findings

### Blocking

- None.

### Non-blocking

- `test-plan.md:16` 的 ACL-14 Assertion scope 末尾要求 `GET /api/notifications/unread-count` 的 `data.unreadCount`“等于删除前快照值”，但前半句列出的删除前快照仅包含通知事件行与全部 `notification_user` 行，未明确把删除前未读数查询列入快照步骤；`design.md:40` 也只写“与删除前值一致”。建议在 Assertion scope 中显式写明在发送 B 的请求前调用 `GET /api/notifications/unread-count` 记录 `data.unreadCount` 基线，使该断言来源可机械落实。

- `design.md:52` 的并发风险缓解写“使用 H2/MockMvc 同步执行时若并发调度存在不确定性”，但 `SecurityAuthTest` 实际通过 `@DynamicPropertySource` 连接隔离 MySQL 测试库并使用 MockMvc（`SecurityAuthTest.java:53-77`），并未使用 H2。建议改为“MySQL/MockMvc”或删除 H2，以免实现阶段误判测试夹具；确定性的双线程屏障方案本身与现有夹具兼容。

- `design.md:30-31` 与 `test-plan.md:9` 的细节未完全一一对应：设计中刷新后受保护接口写为“`/api/notifications` 或 `/api/auth/me`”，并单独描述“同一 `refreshToken` 可再次刷新”；test-plan 已将接口固定为 `GET /api/auth/me` 并断言 `data.user.userId`，但“串行刷新”未写明是否要求连续两次串行刷新。建议将设计的接口表述收敛为 `/api/auth/me`，并在 test-plan 的 Assertion scope 中明确串行刷新次数/顺序，避免实现与任务验收口径不一致。

## Verdict

VERDICT: APPROVE

# Plan Review — 2026-12-17（fresh-context 独立复审）

## Review Record

- Change: align-security-test-expectations
- Reviewer: 全新上下文独立计划复审员（未参与计划编写；基于 PR147 HEAD `fcfd6179`、基线 `origin/dev` `b127171d` 审查，并以只读 `git show origin/feat-change:<path>` 核对 PR146 资产，未 checkout）
- Access: read-only；本次仅追加本文件，未修改任何其他文件
- Reviewed plan: proposal.md、design.md、test-plan.md、.openspec.yaml（`skip_specs: true`，无 delta specs）；只读核对了主规格 `backend--user`、`backend--notification`、现有生产实现与 `origin/feat-change` 上的安全测试/脚本/报告资产
- Invalidation scope: 任何对需求、场景、设计决策、场景映射、test/check locator、Assertion scope 或 Coverage note 的语义修改都会使本结论失效。在断言未变化时重新计算复选框，或仅外部运行/日志变化，不使本复审失效。
- Scope limit: 仅审查计划。实现、任务完成、测试执行与归档准备不在审查范围内；所有 `[ ]` 均为尚未实施/核对的规划项，实施进度见 tasks.md。

## Findings

### Blocking

None.

### Non-blocking

- `test-plan.md:16`：ACL-14 Assertion scope 要求 `GET /api/notifications/unread-count` 的 `data.unreadCount` 等于“删除前快照值”，但前半句列出的删除前快照只明确包含通知事件行与全部 `notification_user` 行，未明确把删除前未读数查询列入快照步骤（`design.md:40` 也只写“删除前值”）。建议显式写明在发送 B 的请求前调用 `GET /api/notifications/unread-count` 记录基线，使断言来源可机械落实。

- `design.md:52`：并发刷新风险缓解写“使用 H2/MockMvc 同步执行时若并发调度存在不确定性”，但 `SecurityAuthTest` 在 `origin/feat-change` 中通过 `@DynamicPropertySource` 连接隔离 MySQL 测试库并使用 MockMvc，并未使用 H2。建议改为“MySQL/MockMvc”或删除 H2，以免实现阶段误判测试夹具。

- `design.md:30-31` 与 `test-plan.md:9`：设计写刷新后可访问“`/api/notifications` 或 `/api/auth/me`”，并单独描述“验证同一 `refreshToken` 可再次刷新”；test-plan 已将受保护接口固定为 `GET /api/auth/me` 且断言 `data.user.userId`，但“串行刷新”未明确是单次还是连续两次串行刷新（并发刷新部分另行验证同一 refreshToken 可重复使用）。建议将设计接口表述收敛为 `/api/auth/me`，并明确串行刷新次数/顺序，避免实现与任务验收口径不一致。

- 依赖同步核验（不阻塞）：`SecurityAuthTest`、`SecurityAccessTest`、`security/run-security.sh`、`security/report.py`、`security/security-issues.md`、`security/security-report.md` 与 `openspec/changes/add-security-tests/test-plan.md` 均位于 `origin/feat-change`（PR146），当前 `origin/dev` 基线尚不存在。PR146 合入并同步后、以及后续 PR146 实现修复落库时，实施前需核验这些接口/定位符与 `report.py` 解析格式（`- [ ] <路径>::<方法>`、`Assertion scope: AUTH-10/ACL-14` 前缀）仍兼容，核验 `add-security-tests/test-plan.md` 可按任务 1.1 修订并复审；本计划按已明确的 PR146 接口准备，不因 PR146 未合入而阻塞。

- 顺序说明（非阻塞）：`test-plan.md:24` 与 `tasks.md:11` 的“suite 退出码 1、55 条 51 通过/4 失败、report 56 条 52 通过/4 失败”是假设 `fix-security-http-boundaries`、`fix-security-file-boundaries` 尚未实施时的基线结果。若 align 变更在两项修复之后实施，实际条数/失败项会变化；届时如需调整 Assertion scope 或 Coverage note，应按 Anvil 失效规则重新发起独立复审，不得静默放宽或改写既有断言。

## Verdict

VERDICT: APPROVE
