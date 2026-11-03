# Tasks

## 1. 语义收窄

- [x] 1.1 更新 `frontend--field-task-detail` delta：场景只保证组织事实缺失/范围拒绝；数据库/查询异常明确不保证详情可用。验证：`openspec validate clarify-task-detail-failure-semantics --strict`。
- [x] 1.2 保持旧归档 review/proposal/design/test-plan 原样，不修改历史审查结论；在本 change proposal/design 记录审计结论。验证：`git diff` 不含旧归档目录。

## 2. 真实 MySQL E2E 断言

- [x] 2.1 在 `OrganizationAccessEndToEndMysqlTest.taskReadsAndReviewsUseProductionOrganizationScope` 的可见详情断言 `reviewEligible` 期望值；在 `assertReviewAllowed` 中审核前断言 true、审核后断言 false。验证：真实 MySQL 下测试通过。
- [x] 2.2 新增 `associationWithoutReviewScopeKeepsDetailButHidesReview`：同部门其他团队、其他部门关联，以及撤销团队成员关系后，详情可读且 `reviewEligible=false`。验证：真实 MySQL 下测试通过。
- [x] 2.3 运行 `OrganizationAccessEndToEndMysqlTest`，记录命令与结果。验证：`PANDORA_MYSQL_TEST=true` 下 `mvnw -Dtest=OrganizationAccessEndToEndMysqlTest test`。

## 3. 映射与归档

- [x] 3.1 实现完成后仅对已存在且断言核对过的 test-plan locator 标记 `[X]`；不写运行/通过状态。验证：逐条对照测试源码。
- [x] 3.2 运行全量 strict 与 infrastructure。验证：`openspec validate --all --strict` 与 `python scripts/ci/run_checks.py infrastructure`。
- [x] 3.3 归档本 Anvil change 并更新 `frontend--field-task-detail` 主规格 test-plan，保持历史归档原样。验证：archive 命令退出 0，主规格 sidecar 语义与本次一致。

## Workflow follow-up

- 不推送；父审计后决定远端操作。
