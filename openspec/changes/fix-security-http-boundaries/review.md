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

# Plan Review — 2026-12-17（fresh-context 独立复审）

## Review Record

- Change: fix-security-http-boundaries
- Reviewer: 全新上下文独立计划复审员（未参与计划编写；基于 PR147 HEAD `fcfd6179`、基线 `origin/dev` `b127171d` 审查，并以只读 `git show origin/feat-change:<path>` 核对 PR146 资产，未 checkout）
- Access: read-only；本次仅追加本文件，未修改任何其他文件
- Reviewed plan: proposal.md、specs/standard--backend-api-contract/spec.md、specs/standard--backend-server-foundation/spec.md、design.md、test-plan.md
- Invalidation scope: 任何对需求、场景、设计决策、场景映射、test/check locator、Assertion scope 或 Coverage note 的语义修改都会使本结论失效。在断言未变化时重新计算复选框，或仅外部运行/日志变化，不使本复审失效。
- Scope limit: 仅审查计划。实现、任务完成、测试执行与归档准备不在审查范围内；`[X]` 仅表示已核对既有测试定位符与断言，`[ ]` 均为尚未创建/实施的规划项，实施进度见 tasks.md。

## Findings

### Blocking

None.

### Non-blocking

- `design.md:9`：首句把 `NotificationOperations.page` 列入“仍会把超大偏移传给 `Math.toIntExact(offset)` 或 `PageRequest.of(page, size)` 而抛 `ArithmeticException`/整型溢出”的清单，紧接下一句又正确说明其已有 `offset <= Integer.MAX_VALUE` 才调用 `PageRequest` 的保护、问题在于 `last` 计算。建议将其从“会抛异常/溢出”清单拆出，避免同段前后措辞矛盾。

- `specs/standard--backend-api-contract/spec.md:19-22` 与 `design.md:40-41`：场景以“已认证用户请求……各入口……返回 HTTP 400”表述，但设计保留既有管理员/组织事实权限判定先于分页校验的顺序，无权限用户仍会先得到 `FORBIDDEN`（403）。建议在场景或需求中限定“通过既有入口权限判定的已认证用户”，或在设计/测试计划中明确未授权请求仍维持 403，避免场景字面范围与权限顺序决策不一致。

- `design.md:30` 与 `TaskOperations.java:369-370`（只读核对）：`TaskOperations.list` 对 `viewScope` 不允许的用户存在不发查询、直接返回 200 空页的早退分支。设计未明确 `requireSafeOffset` 应放在该早退之前还是之后；若放在之前，会把“本不会发起分页查询”的该情形从既有 200 空页改为 400。建议明确插入点与意图，避免不必要的行为变化或与新需求范围不一致。

- 依赖同步核验（不阻塞）：本计划 `test-plan.md:10,19,63` 等标记为 `[X]` 的 `SecuritySqlInjectionTest::sql12PaginationNumberAndDate`、`sql13MalformedRequests` 及规划方法位于 `origin/feat-change`（PR146），当前 `origin/dev` 基线尚无该文件。PR146 合入并同步后，实施前需再次核验这些 locator、方法体与 Assertion scope 中引用的现有断言（例如 SQL-12 状态范围 200–499、SQL-13 `wrongType` 仅断言 400/415）未被 PR146 后续修复改动；如发生变化，应按 Anvil 失效规则重新发起计划复审。

## Verdict

VERDICT: APPROVE
