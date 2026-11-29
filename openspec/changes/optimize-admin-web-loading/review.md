# Plan Review

## Review Record

- Change: optimize-admin-web-loading
- Reviewer: fresh-context independent reviewer（独立上下文评审者，只读；本轮未沿用既有 review 结论，非计划作者）
- Access: read-only; this file is the only write（未改代码、任务勾选、spec、test-plan、design；未提交、未 push；未启动子代理）
- Reviewed plan: proposal.md, specs/frontend--client-entrypoints/spec.md, specs/standard--self-contained-build/spec.md, specs/standard--backend-admin-web-hosting/spec.md, design.md, test-plan.md, tasks.md（tasks 仅核对映射和落点，不判断勾选状态或实现完成）
- Invalidation scope: any semantic change to a requirement, scenario, design decision, scenario mapping, test/check locator, Assertion scope, or Coverage note. Recomputing a checkbox after checking unchanged assertions, or external run/log changes alone, does not invalidate this review.
- Scope limit: planning only（仅计划）；实现完成、测试执行和归档就绪不在本次范围。未读取 accounts(1).md、outputs/ 或凭据；OSS review 与 OSS 文件未改动。
- 完整性与校验：`openspec validate optimize-admin-web-loading --strict` 通过；3 份 spec 共 25 个 Scenario，test-plan 25 个 Scenario、76 条映射，每个 Scenario 至少有一条映射，场景名未丢失。
- 本轮三项修正确认：① `test-plan.md:223` 已改为“真实浏览器业务覆盖由 `adminFontBusinessCoverage`”，并保留 `businessWidgetsKeepManifestFallbackThroughAppThemeText` 的独立真实业务 widget/theme 断言；② `design.md:85` 已加入 `preparation_concurrency / preparationDownloadConcurrency` case 与 `--scenario-case preparation_concurrency` 命令；③ `test-plan.md:26` 已补字体、静态资源、代码三阶段请求窗口“上一阶段结束不晚于下一阶段开始”的不重叠断言。`AppTheme.text(context)` 的 D1 设计、test-plan 映射和 tasks 1.3 均存在；相关源仅用于确认接口可实现，不作为实现验收。

## Findings

### Blocking

- **`design.md:99` 仍用排他的“只由 `adminFontBusinessCoverage`”描述真实业务覆盖，和新增的 `businessWidgetsKeepManifestFallbackThroughAppThemeText` 及其独立真实业务 widget/theme 断言冲突。** 该段把真实人员详情、组织查找、审计长文本、Tooltip、共享人员页及 IME 全部归给 `adminFontBusinessCoverage`，并只补了 `fourWeightAxisUsesManifestFallback` 的 textTheme 轴断言，没有给 `businessWidgets…` 的 `AppTheme.text(context)`/真实人员页/按钮/详情浮层/员工端边界留出位置；但 `design.md:28`、`test-plan.md:222-223`、`tasks.md:12` 均要求该测试独立覆盖真实业务 widget/theme。修正：把 `design.md:99` 改成“真实浏览器业务覆盖由 `adminFontBusinessCoverage`；真实业务 widget/theme 覆盖由 `businessWidgetsKeepManifestFallbackThroughAppThemeText`（经 `AppTheme.text(context)`）”，并明确员工端无 admin fallback；不要保留“只由”的排他表述。

### Non-blocking

无。

## Verdict

VERDICT: REVISE
