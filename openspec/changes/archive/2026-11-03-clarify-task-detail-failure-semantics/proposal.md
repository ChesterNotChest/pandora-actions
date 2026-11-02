# Proposal

## Why

独立复审发现主规格 `frontend--field-task-detail` 的“组织范围读取失败仍展示详情”场景写成“组织事实缺失或不可用”，而设计与代码只保证“组织事实缺失/范围拒绝”时投影为 false、详情仍可读；数据库或查询异常会让详情请求按既有服务端错误失败，并不会降级成可展示详情。该措辞把两种不同故障混在一起，需要收窄语义并在真实 MySQL 组织 E2E 中补上 `reviewEligible` 断言。

## What Changes

- 将场景收窄为“组织事实缺失或范围拒绝”，明确数据库/查询异常不保证详情可用，仍按既有服务端错误处理。
- 不改生产代码；同步主规格、Anvil delta 与 test-plan。
- 在已合入的 `OrganizationAccessEndToEndMysqlTest` 中补断言：待审核且非本人、当前组织范围内可见的任务 `reviewEligible=true`；本人、创始人/管理员免审任务等不可审核场景 `reviewEligible=false`；审核前真实详情与审核动作一致。
- 审计上一归档 change 的 delta/test-plan：旧审查结论保持历史原样，不修改 `review.md`；新 change 只修正主规格语义并记录该审计结论。

## Capabilities

### New Capabilities

无。

### Modified Capabilities

- `frontend--field-task-detail`：收窄“组织范围读取失败仍展示详情”的适用范围，并明确数据库/查询异常不保证详情可用。

## Impact

- `openspec/specs/frontend--field-task-detail/spec.md`
- `openspec/specs/frontend--field-task-detail/test-plan.md`
- `pandora_server/src/com/pandora/server/tests/OrganizationAccessEndToEndMysqlTest.java`
- 新增并归档一个 Anvil change；不修改生产代码、OpenAPI 或既有归档 review 结论。
