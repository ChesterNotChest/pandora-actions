# Plan Review

## Review Record

- Change: align-task-department-b-task-permissions
- Reviewer: 独立 DSH 全新上下文审查；未参与实现，未创建或调用子代理，未调用 GPT/Codex
- Access: read-only；仅写本 `review.md`
- Reviewed plan: `proposal.md`、全部 7 份 `specs/**/spec.md`、`design.md`、`test-plan.md`，只读核对相应源码断言；未以运行结果代替计划审查。
- Verification: spec 282 Scenario / plan 282 Scenario；50 个当前 Requirement 与全部当前 Scenario 标题精确对应，4 条 REMOVED Requirement 不进入当前 plan。586 rows / 558 `[X]` / 28 `[ ]` / 45 Coverage note；279 个原 Scenario 保留，新增三个 exact `归档清空个人顺序`、`归档清空并释放个人顺序`、`归档清序仅限部门归档且失败回滚`。
- Assertion mapping: 旧的 9 个 `TaskClosedLifecycleSqliteTest::archivedTaskPreservesExistingRelationsAndRejectsWrites` 和 4 个 `TaskArchiveWriteSerializationMysqlTest::departmentArchiveSerializesTaskWrites` occurrence 均为 `[X]`，源码已改为真实 `DepartmentService` 归档路径并断言 `display_order` 清空，同时保留关系行/disabled/任务/版本/只读/并发断言；不是旧保序声明。新 SQLite/MySQL 清序与 rollback locator、`TaskUserServiceTest::archiveCleanupKeepsRowsAndReleasesUniqueSlots`、`completionTeamDisableLeaveAndReadDoNotClearDisplayOrders` 均有实际方法。
- Partial boundary: `DepartmentServiceTest::archiveClearsDepartmentTaskDisplayOrdersInSameTransaction` 仅验证 lock→cleaner→save，不声称真实事务；真实事务由 SQLite/MySQL `DepartmentService` 路径覆盖。`TaskUserServiceTest::completionTeamDisableLeaveAndReadDoNotClearDisplayOrders` 只改组织 facts 后调用 B 读取，不冒充完整 A 离职/团队写入口；`OrganizationBusinessIntegrationTest::archiveClearsDisplayOrdersAndKeepsRelations` 仍为 planned `[ ]`。相应 Coverage note（test-plan 1195、1215、1685、1692）已如实写入。
- Manual-contract check: B `design.md:34,50`、`specs/backend--task/spec.md:617`、`specs/backend--task-user/spec.md:46,54,89,126`、`test-plan.md:1684,1690` 已将清序限定为部门归档生命周期路径，并明确既有手工名单替换/显式解除关联正常清 order 不受影响。A 只保留既有部门归档事务/锁内 B 窄清理接缝，未扩大 A 人事实现。
- Invalidation scope: any semantic change to a requirement, scenario, design decision, scenario mapping, test/check locator, Assertion scope, or Coverage note. Recomputing a checkbox after checking unchanged assertions, or external run/log changes alone, does not invalidate this review.
- Scope limit: planning only。每个 row 不必独自覆盖全部 THEN；联合定位和 partial note 允许，未实现 A 全链/strict fullApp locator 保持 `[ ]`。

## Findings

### Blocking

- None.

### Non-blocking

- None.

## Verdict

VERDICT: APPROVE

## A/B/C 契约整合验证（2026-11-23）

- 正式 `scripts/ci/check_contract.py --refresh` 与不带 `--refresh` 的漂移校验均通过。真实应用通过目标 schema 和旧 bean/路由校验后启动；两份契约与正式导出一致，生成目录无漂移，没有使用测试启动接缝或手改 JSON。
- 清除临时测试导出混入的六个 `/test/*` 探针和 `ProbeBody`，重新生成客户端；任务 DELETE、旧多对多归属接口和旧任务归属数组均未恢复。
- 父代理独立执行相关 Dart 测试 140 项全部通过，`flutter analyze --no-pub` 无问题；正式导出后的当前生成物复跑相同 140 项也全部通过；父代理独立执行 TaskOpenApiContractTest 与 DailyItemOpenApiContractTest 共 12 项全部通过。完整 Flutter 回归由 DSH 执行，3408 项通过、3 项失败，分别为证书传输测试 setup/teardown 与缺少 `add-cheerful-field-style/page-inventory.md` 的页面清单用例；这些失败未被记为通过。

## 2026-11-23 A/B/C 集成验收

本轮主代理核对、实际测试范围、结果和覆盖说明见 [归档核对](archive-review.md)；前文保留为各提交对应的历史记录。
