# Plan Review

## Review Record

- Change: fix-security-http-boundaries
- Reviewer: 全新上下文独立计划复审员（只读；未参与计划编写）
- Access: 只读；本次唯一写入文件为 `openspec/changes/fix-security-http-boundaries/review.md`
- Reviewed plan: proposal.md, specs/**/spec.md, design.md, test-plan.md
- Invalidation scope: 任何对需求、场景、设计决策、场景映射、test/check locator、Assertion scope 或 Coverage note 的语义修改都会使本结论失效。在断言未变化时重新计算复选框，或仅外部运行/日志变化，不使本复审失效。
- Scope limit: 仅审查计划。实现、任务完成、测试执行与归档准备不在审查范围内。

## Findings

### Blocking

None.

### Non-blocking

- `design.md:9`：该段首句把 `NotificationOperations.page` 列入“若 `total > offset > Integer.MAX_VALUE`，仍会把超大偏移传给 `Math.toIntExact(offset)` 或 `PageRequest.of(page, size)` 而抛 `ArithmeticException`/整型溢出”的服务清单，但紧接的下一句已正确说明它现有 `offset < total && offset <= Integer.MAX_VALUE` 保护、实际问题只是 `last` 仍按 `offset + size >= total` 计算。建议将 `NotificationOperations.page` 从“会抛异常/溢出”的清单中拆出，单独表述其现状，避免同一段落前后措辞不一致。

- `specs/standard--backend-api-contract/spec.md:21-22` 与 `design.md:40-41`：场景以“已认证用户请求……各入口……返回 HTTP 400”表述，而设计保留既有权限/管理员判定先于分页校验的顺序，因此无管理员权限的用户请求归档/历史等入口时仍会先得到 `FORBIDDEN`（403）。建议在场景或需求中限定为“通过既有入口权限判定的已认证用户”，或在设计/测试计划中明确未授权请求维持 403，避免场景字面范围与权限顺序决策不一致。

## Verdict

VERDICT: APPROVE
