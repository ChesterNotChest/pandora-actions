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

## 实现复审（2026-12-18，基于 `2f60f96d`）

**REQUEST_CHANGES。** DSH 完成全 PR 调用链复审后，父代理核对了以下代码和测试；请按现有 SPEC 与任务清单整体收尾。

1. **归档任务列表漏接偏移校验。** `pandora_server/src/com/pandora/server/services/TaskModule/TaskOperations.java:420-456` 的 `archived` 在既有权限和筛选校验后直接使用 `PageRequest.of(page,size)`。管理员传入 `page=2147483647&size=20` 时仍会进入分页仓储。依照 `fix-security-http-boundaries/specs/standard--backend-api-contract/spec.md` 的 Scenario「其余整型分页入口拒绝溢出偏移」及 design/tasks 1.2，在分页查询前接入 `Paging.requireSafeOffset(page,size)`，返回 400、`VALIDATION_FAILED` 和 `fields.page`。补齐归档入口的精确回归断言。

2. **补齐已规划的入口回归并据实勾选。** `fix-security-http-boundaries` 的 test-plan/tasks 中，候选任务、人员列表、员工合同、归档任务、任务历史的溢出分页回归仍缺失。DepartmentServiceTest、TeamServiceTest、OrganizationArchiveReadServiceTest 的现有溢出用例还需按各自 Assertion scope 断言 `VALIDATION_FAILED` 与 `fields.page`。`sql12OversizedTaskPageRejected` 还需按计划核对原任务字段保持不变。请沿 tasks 1.2、1.3、2.2、2.3 核对调用入口与实际断言，同步完成情况；不新增计划外规则。

3. **更新修复后的安全执行记录。** `security/security-report.md` 仍以 `64fe6bbc` 记录 SQL-12、SQL-13 失败；`align-security-test-expectations` 的 2.1/2.2 与 fix change 的收尾任务尚未关闭。按原计划在隔离库运行受影响回归及安全 suite/report，更新实际结果、问题清单和任务勾选，保留仍未解决项。

前次的共享校验顺序问题已修复，`fields.page` 路径及相应 Core 测试已接通；媒体类型统一 400、长偏移空页 `last=true`、AUTH-10/ACL-14 的主规格对齐也已核对通过。前次冲突已解除，当前复审集中于上面三项。

本轮核对源码及现有记录，未重跑该 PR 的测试。

## 实现收尾记录（2026-12-18，基于 `17a4b320` 工作树）

- 归档入口：`TaskOperations.archived` 在既有管理员与筛选校验后、分页仓储调用前接入 `Paging.requireSafeOffset(page, size)`。
- 已规划回归与精确断言：补齐 `TaskUserServiceTest#candidateTasksRejectsOverflowingOffsetBeforeQuery`（仓储调用计数为 0）、`UserControllerTest#oversizedPageRejected`、`EmployeeContractHttpTest#oversizedPageRejected`、`TaskClosedLifecycleSqliteTest#oversizedArchivedPageRejected`、`TaskHistoryMysqlTest#oversizedTaskHistoryPageRejected`；Department/Team/OrganizationArchive 溢出用例补齐 `VALIDATION_FAILED` 与 `fields.page` 断言；`sql12OversizedTaskPageRejected` 补齐任务字段前后不变断言；同步勾选 fix change 的 test-plan/tasks（1.2、1.3、2.2、2.3、2.1 既有项）。
- 定向验证（隔离库 `pandora_test_pr150_cleanup`，从持有 61 条成功迁移历史的隔离库克隆，验证后清理）：`mvn -o -f pandora_server/pom.xml -DskipTests test-compile` 成功；上述 6 个非 MySQL/切片/SQLite 用例（Department、Team、TaskUser、OrganizationArchive、UserController、TaskClosedLifecycle）全部通过；MySQL 用例 `EmployeeContractHttpTest#oversizedPageRejected`、`TaskHistoryMysqlTest#oversizedTaskHistoryPageRejected` 通过；`SecuritySqlInjectionTest` 受影响方法 `sql10StoredFieldSecondOrder`、`sql12PaginationNumberAndDate`、`sql12OversizedTaskPageRejected`、`sql13MalformedRequests`、`sql13WrongContentTypeStructured400` 全部通过。既有成功且未受影响用例未重跑，复用 Jenkins #158 结果。
- 安全记录：复用 Jenkins #158 未受影响的 `SecurityAuthTest`/`SecurityAccessTest`/`SecurityFileTest` Surefire 结果，结合本次 SQL 受影响方法定向复测，使用既有 `security/report.py` 生成 `security/security-report.md`（56 条：54 通过、2 失败、0 阻塞，仅保留 FILE-09、FILE-11 失败）并同步 `security/security-issues.md`；证据来源已在报告头部明确标注，未将未复测的旧失败改写为通过。
- 以上为实施收尾记录，最终复审结论由父代理复核后追加。


## 接管补齐最终复核（2026-12-18）

父代理复核归档分页入口、所有新增边界断言、SQL-10逐页查找及定向执行记录；原三个阻断项已闭合，LGTM。合作者 f869f0ce 与接管提交均保留在合并历史，重叠断言等价合并。主规格与测试映射已同步，变更归档。
