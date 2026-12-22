# Plan Review

## Review Record

- Change: add-textbelt-smtp-delivery
- Reviewer: 独立 fresh-context 审查者（只读）
- Access: read-only; this file is the only write
- Reviewed plan: proposal.md, specs/standard--backend-message-delivery/spec.md, design.md, test-plan.md
- Invalidation scope: any semantic change to a requirement, scenario, design decision, scenario mapping, test/check locator, Assertion scope, or Coverage note. Recomputing a checkbox after checking unchanged assertions, or external run/log changes alone, does not invalidate this review.
- Scope limit: planning only. Implementation, task completion, test execution, and archive readiness are out of scope.

## Findings

### Blocking

None.

### Non-blocking

None.

## Verdict

VERDICT: APPROVE

## PR #158 审查意见修复记录（非独立复审结论，待父代理/审查者复核）

- 对应审查：PR #158 最新审查（基线 `ee7f9ae63`），两项修改意见：
  1. Textbelt 超时需覆盖完整响应正文读取。
  2. 开启 STARTTLS 后要求升级成功，保留显式关闭 TLS 时普通 SMTP。
- 修复实现：
  - `pandora_server/src/com/pandora/server/services/shared/messaging/MessageDelivery.java`：Textbelt 发送改为按单次请求截止时间等待 `HttpClient.sendAsync` 完成，响应头先到但正文迟到时在剩余时限到达后取消并返回 `FAILED`（`request timed out`）。
  - `pandora_server/src/resources/application.yml`：新增 `mail.smtp.starttls.required: ${SMTP_STARTTLS_ENABLED:false}`，与 `mail.smtp.starttls.enable` 同源绑定；显式关闭时二者为 `false`，普通 SMTP 行为不变。
- 回归测试：
  - `TextbeltSmsDeliveryTest.headersFirstThenDelayedBodyStillTimesOutBounded`：本机接收器先返回响应头再延迟正文 1500ms，请求时限 500ms 下返回 `FAILED`/`request timed out` 且耗时小于 1200ms、请求次数为 1；`LocalTextbeltServer` 新增正文延迟能力，原超时用例同步断言详情与有界耗时。
  - `SmtpEmailDeliveryTest.startTlsRequiredFailsWithoutAuthOrMessageWhenUpgradeUnavailable`：本机 SMTP 声明 `AUTH PLAIN` 但不声明 STARTTLS，客户端开启 `starttls.enable`/`starttls.required` 后返回 `FAILED`，认证尝试为 0，未收到 `MAIL FROM`/`RCPT TO`/正文。
  - `SmtpEmailDeliveryTest.plainSmtpWithTlsExplicitlyDisabledStillAuthenticatesAndSends`：显式关闭 STARTTLS/SSL 时仍完成 AUTH 与邮件提交并返回 `ACCEPTED`。
  - `MessageDeliveryConfigurationTest`：校验 587 开启时 `starttls.enable` 与 `starttls.required` 均为 `true`，465/25 关闭时均为 `false`，并校验 `application.yml` 的两个键均绑定 `${SMTP_STARTTLS_ENABLED:false}`。
- 验证证据：在 `outputs/worktrees/pr158/pandora_server` 运行 `.\mvnw.cmd "-Dtest=MessageDeliveryConfigurationTest,TextbeltSmsDeliveryTest,SmtpEmailDeliveryTest" test`，15 项全部通过（配置 4、SMTP 6、Textbelt 5），退出码 0；未执行真实短信/邮件外发、未运行全量测试。当前修复未自行批准，等待父代理复核后推送。

## 归档收尾记录（2026-12-22）

- PR #158 当前审批为 APPROVED，正文迟到超时与 STARTTLS 两项修复已纳入分支。
- 核对 12 项任务全部完成，三个现有 Surefire 报告合计 15 项通过，失败、错误和跳过均为 0。
- 主规格 `standard--backend-message-delivery/spec.md` 已同步全部五项需求及场景，保留原 Purpose；对应 `test-plan.md` 已按实际测试定位器同步。
- `openspec validate --specs` 为 79 项通过，变更 strict 校验通过；随后归档至本目录，保留全部规划与审查记录。
