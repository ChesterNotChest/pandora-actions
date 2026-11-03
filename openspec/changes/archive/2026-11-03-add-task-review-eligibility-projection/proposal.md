# Proposal

## Why

任务详情目前由客户端扫描部门、团队、成员和用户关系接口来预判审核资格。这违反主规格“页面 SHALL NOT 为判定审核资格扫描人员目录”的边界，还会把组织接口失败放大成详情读取失败，并且客户端缓存的职位/组织事实可能落后于服务端。审核资格应由服务端按当前查看者、任务状态和当前有效组织关系统一投影，详情只消费一个布尔结果。

## What Changes

- 在任务详情响应增加 `reviewEligible` 投影：仅待审核或待关闭、查看者不是创建者、且服务端 `canReview` 通过时为 true；本人、已关闭、进行中、已驳回及组织范围外一律 false。
- 投影每次详情读取实时计算，不缓存；它只收窄界面操作入口，不构成审核授权，审核写入仍重新校验。
- 前端删除部门/团队/成员/用户关系扫描，改为消费服务端投影；字段缺失或为 false 时不显示审核动作，但详情照常展示。
- 更新 OpenAPI/生成客户端、后端与前端测试，并同步 `backend--task` 和 `frontend--field-task-detail` 主规格。
- 修复两个受影响主规格的 Anvil `test-plan.md` 映射，明确 checkbox 只表示映射已确认，不表示测试已运行或通过。

## Capabilities

### New Capabilities

无。

### Modified Capabilities

- `backend--task`：新增任务详情审核资格投影，规定状态、本人和组织范围边界及实时性。
- `frontend--field-task-detail`：客户端改为消费服务端投影，禁止组织/人员目录扫描，缺失或无权时只收窄动作。

## Impact

- `pandora_server/src/com/pandora/server/requests/TaskDetailResponse.java`
- `pandora_server/src/com/pandora/server/services/TaskService.java`
- `pandora_server/src/com/pandora/server/services/TagProjection.java`
- `pandora_server/openapi.json`、`pandora_actions/openapi/openapi.json` 与生成客户端
- `pandora_actions/lib/field/features/task_detail/api/task_detail_api_repository.dart`
- 后端任务服务/API 测试、Flutter 任务详情 API 测试
- `openspec/specs/backend--task/test-plan.md`、`openspec/specs/frontend--field-task-detail/test-plan.md`
