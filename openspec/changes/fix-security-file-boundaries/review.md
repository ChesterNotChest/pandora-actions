# Plan Review

## Review Record

- Change: fix-security-file-boundaries
- Reviewer: 独立计划复审员（全新上下文，未参与计划编写）
- Access: read-only；本文件是唯一写入
- Reviewed plan: proposal.md, specs/backend--user/spec.md, specs/backend--employee-contract/spec.md, design.md, test-plan.md
- Invalidation scope: any semantic change to a requirement, scenario, design decision, scenario mapping, test/check locator, Assertion scope, or Coverage note. Recomputing a checkbox after checking unchanged assertions, or external run/log changes alone, does not invalidate this review.
- Scope limit: planning only. Implementation, task completion, test execution, and archive readiness are out of scope.

## Findings

### Blocking

- None.

### Non-blocking

- `openspec/changes/fix-security-file-boundaries/test-plan.md:29`：头像「认证、权限与不存在语义保持不变」的既有负向用例引用被放在 Scenario「合法单文件上传保持成功」的 Coverage note 中，而该规范性声明位于 Requirement「头像响应禁止 MIME 嗅探」（`specs/backend--user/spec.md:26`），其场景 Coverage note（`test-plan.md:40`）未提及；其中 `colleagueWithViewPermissionReadsTargetAvatar` 仅覆盖有查看权的跨用户正向读取，未覆盖无查看权拒绝。建议把该句移至 `test-plan.md:40` 的 Coverage note，并补充引用既有拒绝用例 `AvatarServiceTest::deniedViewNeverReadsOss`（`pandora_server/src/com/pandora/server/tests/UserTest/AvatarServiceTest.java:269-279`）。

- `openspec/changes/fix-security-file-boundaries/test-plan.md:20`：规划头像畸形请求的 Assertion scope 写「旧头像 Key 不变、OSS/DB 无新增」，而 Scenario THEN（`specs/backend--user/spec.md:17`）为「原头像引用与用户记录不变」；「DB 无新增」只检查无新增行，不等同于既有用户记录不变。建议统一改为「原头像 Key 与用户记录不变」，与 `test-plan.md:12` 的措辞及 THEN 精确对齐。

- `openspec/changes/fix-security-file-boundaries/test-plan.md:81`：Coverage note 称 `SecurityFileTest::file05AttachmentNoPermission` 为「非管理员/员工 403 且不泄露」，实际该测试对员工访问断言状态为 403 或 404（`pandora_server/src/com/pandora/server/tests/SecurityTest/SecurityFileTest.java:235`），仅员工本人请求固定 403（`:238`），且正文不泄露断言只针对前者的响应（`:236`）。建议改为「非管理员访问被拒（403 或 404）且正文不泄露、员工本人请求 403」。

- `openspec/changes/fix-security-file-boundaries/design.md:38`：design 概括两个上传入口的规划 MockMvc 用例均覆盖「无 OSS/数据库/审计写入」，但头像的 spec 与 test-plan（`test-plan.md:12,20`）未包含审计断言，头像侧也未定义审计语义。建议将「审计写入」限定为合同上传入口，使 design 与两边 test-plan 的范围一致。

## Verdict

VERDICT: APPROVE
