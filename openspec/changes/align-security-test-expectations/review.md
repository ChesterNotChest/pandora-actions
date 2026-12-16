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
