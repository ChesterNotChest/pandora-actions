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

# Plan Review — 2026-12-17（fresh-context 独立复审）

## Review Record

- Change: fix-security-file-boundaries
- Reviewer: 全新上下文独立计划复审员（未参与计划编写；基于 PR147 HEAD `fcfd6179`、基线 `origin/dev` `b127171d` 审查，并以只读 `git show origin/feat-change:<path>` 核对 PR146 资产，未 checkout）
- Access: read-only；本次仅追加本文件，未修改任何其他文件
- Reviewed plan: proposal.md、specs/backend--user/spec.md、specs/backend--employee-contract/spec.md、design.md、test-plan.md
- Invalidation scope: 任何对需求、场景、设计决策、场景映射、test/check locator、Assertion scope 或 Coverage note 的语义修改都会使本结论失效。在断言未变化时重新计算复选框，或仅外部运行/日志变化，不使本复审失效。
- Scope limit: 仅审查计划。实现、任务完成、测试执行与归档准备不在审查范围内；`[X]` 仅表示已核对既有测试定位符与断言，`[ ]` 均为尚未创建/实施的规划项，实施进度见 tasks.md。

## Findings

### Blocking

None.

### Non-blocking

- `test-plan.md:20`：规划头像重复/多余文件部分用例的 Assertion scope 写“旧头像 Key 不变、OSS/DB 无新增”，而场景 THEN（`specs/backend--user/spec.md:17`）为“原头像引用与用户记录不变”；“DB 无新增”仅检查无新增行，不等同于既有用户记录字段不变。建议统一为“原头像 Key 与用户记录不变”，与 `test-plan.md:12` 的措辞对齐。

- `design.md:38`：设计概括两个上传入口的规划 MockMvc 用例均覆盖“无 OSS/数据库/审计写入”，但头像侧 spec 与 test-plan（`test-plan.md:12,20`）未包含审计断言，头像上传也没有对应成功审计语义。建议将审计写入断言限定为合同上传入口，使设计与两边 test-plan 范围一致。

- `test-plan.md:29,40`：关于“认证、权限与不存在语义保持不变”的既有负向用例引用放在 Scenario「合法单文件上传保持成功」的 Coverage note 中，而该规范性声明位于 Requirement「头像响应禁止 MIME 嗅探」（`specs/backend--user/spec.md:26`）；其中 `colleagueWithViewPermissionReadsTargetAvatar` 仅覆盖有查看权的跨用户正向读取，未覆盖无查看权拒绝。建议补充引用既有拒绝用例 `AvatarServiceTest::deniedViewNeverReadsOss`（`pandora_server/src/com/pandora/server/tests/UserTest/AvatarServiceTest.java:270`），并在头像 nosniff 场景 Coverage note 中说明权限/不存在语义保持不变的既有覆盖来源。

- `test-plan.md:81`：Coverage note 将 `SecurityFileTest::file05AttachmentNoPermission` 描述为“非管理员/员工 403 且不泄露”，实际该测试对员工（非合同管理员）访问断言状态为 403 或 404，仅员工本人请求固定 403，且正文不泄露断言针对 outsider 响应。建议改为“非管理员访问被拒（403 或 404）且正文不泄露、员工本人请求 403”，与现有断言精确对应。

- 依赖同步核验（不阻塞）：`SecurityFileTest`、`EmployeeContractHttpTest`（PR146 版本）及本计划引用的既有安全测试资产位于 `origin/feat-change`（PR146），当前 `origin/dev` 基线尚无 `SecurityFileTest`。PR146 合入并同步后，实施前需再次核验 `file09SizeAndMultipartBoundaries`、`file11DownloadHeadersAndDisguisedContent` 与 `AvatarHttpTest`/`EmployeeContractHttpTest` 现有方法名及断言未被 PR146 后续修复改动；如发生变化，应按 Anvil 失效规则重新发起计划复审。

## Verdict

VERDICT: APPROVE

## 实现复审（2026-12-18，基于 `384aab11`）

**LGTM。** DSH 已完成只读复审，父代理复核了实际 multipart 校验、两个上传入口、下载响应头和前次阻断项。

前次要求的 dev 同步及端到端回归已闭合：当前分支包含 `db32476b`；任务 2.2 记录的 SecurityFileTest 11、EmployeeContractHttpTest 7、EmployeeContractHttpUploadTest 1、AvatarHttpTest 13，共 32 条通过，包含 FILE-09/FILE-11。头像测试已使用真正无效的 Bearer 令牌。上传保留既有认证顺序，唯一 `file` 文件部分校验和头像 200/304、合同附件 nosniff 响应头符合 SPEC。

两处非阻断记录可顺手对齐：test-plan.md:80-81 与 design.md:39 更新为合同下载用例已断言 nosniff；tasks.md:13 将同步基线更新为实际提交。当前实现无合并前阻断项。

本轮核对源码及已有执行记录；当前 dev 的 Jenkins 验证另行进行。
