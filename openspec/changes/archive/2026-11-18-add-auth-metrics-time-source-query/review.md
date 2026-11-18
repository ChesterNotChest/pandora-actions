# Plan Review

## Review Record

- Change: add-auth-metrics-time-source-query
- Reviewer: fresh-context 独立审查者；基于主工作区 `HEAD fc6023ac` 复核，未参与 proposal、design、test-plan 的编写
- Access: read-only；本次只写 review.md
- Reviewed plan: proposal.md、design.md、test-plan.md。`skip_specs: true`，没有 delta spec；主规格 `openspec/specs/backend--user/spec.md:679-688` 与主 sidecar `openspec/specs/backend--user/test-plan.md:1025-1060` 只作对照。实际测试（`AuthMetricsQueryTest.java`、`AuthMetricsApiTest.java`、`UserServiceTest.java`、`AuditSnapshotResponseTest.java`）以及控制器、响应 DTO、`application.yml`、契约脚本仅用于核对 locator 和实际断言。
- 上一轮三项 blocking 复核: (1) `test-plan.md:34-35`、`:46` 已无实际执行/通过结论，运行结果明确不写入本计划；(2) `test-plan.md:34` 的最终指标已改为“命中样本数=容量、全量快照=总写入数、dropped=总写入数-容量”，对应 `AuthMetricsQueryTest.java:531-537`；(3) `AuthMetricsApiTest.java:80-90` 已断言 `data` 7 字段、`counts` 9 键及来源键/账号/密码/散列/令牌等字段缺失，计划 `test-plan.md:34` 与实际断言一致。三项均已解决。
- Invalidation scope: 任何 requirement、scenario、design decision、scenario mapping、test/check locator、Assertion scope 或 Coverage note 的语义变更都会使本 verdict 失效；在断言未变时仅重算 checkbox，或仅外部 run/log 变化，不使本 verdict 失效。
- Scope limit: 仅计划审查。实现、任务完成、测试执行、归档就绪性不在本审查范围；本审查未运行测试，不把 `[X]` 当作执行通过证据。HTTP access-log/请求 URL 仍是未验证范围，见 Non-blocking。

## Findings

### Blocking

- None.

### Non-blocking

- HTTP 访问日志/请求 URL 仍未验证：`test-plan.md:34` 明确写“HTTP 访问日志/请求 URL 未做断言”，主 sidecar `openspec/specs/backend--user/test-plan.md:1058` 仍保留 `[ ]` 覆盖缺口；主规格 `openspec/specs/backend--user/spec.md:686-688` 的“指标不含凭据”包含请求 URL。`application.yml` 未配置 `server.tomcat.accesslog`，`AdminWebConfig.java:188` 只读取 `requestURI` 用于静态资源路由且不写日志，因此响应/应用日志断言不能替代 access-log/URL 验证。该限制已显式保留，不作为 blocking；但不能把本 APPROVE 解读为该 THEN 已覆盖。若交付要求关闭该缺口，需增加测试专用的 access-log/URL 捕获配置，或显式记录残余风险。
- 既有非阻断精度提示仍成立，但不升级为 blocking：`AuthMetricsApiTest.java:207` 仍用 `.isEmpty()` 而非严格 `nullValue()` 断言 `oldestRetainedAt=null`；`AuthMetricsQueryTest.java:271-324` 的“账号日志限长”和 `sourceDisplay` 恰好 128 字符没有直接断言；日志 `sourceKey` 的 SHA-256 语义主要由 `AuthMetricsApiTest.java:225-229` 的 SHA-256 查询参数间接覆盖；`design.md:50` 的 Spring Clock/容量注入仍无装配测试。这些属于后续测试强化项，不影响上一轮三项 blocking 的解决。

## Verdict

VERDICT: APPROVE
