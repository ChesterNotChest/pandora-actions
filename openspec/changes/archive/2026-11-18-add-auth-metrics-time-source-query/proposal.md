# Proposal

## Why

`backend--user` 的「认证事件与防护可观测且日志与指标不含凭据」要求认证/防护计数可按时间与来源过滤。当前 `AuthMetrics` 只有进程内全量计数，日志虽含时间/来源但没有查询入口，无法满足该合同。

## What Changes

- 在现有认证指标组件中增加有界、线程安全的时间/来源查询能力，保留既有全量计数；日志提供稳定 `sourceKey` 供精确筛选，限长/转义的 `sourceDisplay` 明确只供人读，不作为筛选值。
- 在现有管理员审计只读入口下增加认证指标查询端点，复用 `PermissionOperation.view` + `PermissionResource.audt` 的既有审计查看权限，不新增独立写操作或凭据输出。
- 增加真实服务、控制器与并发/容量边界测试。

## Capabilities

### New Capabilities

无。现有 `backend--user` 已定义该行为，本变更只补实现，`skip_specs: true`。

### Modified Capabilities

无。

## Impact

- 代码：`AuthMetrics`、`AuditLogController`、请求 DTO，以及一个服务测试和一个 API 测试。
- API：新增只读 `GET /api/audit-logs/auth-metrics`，仅管理员可用，返回计数与有界采集元数据。
- 契约：同步更新 `pandora_server/openapi.json`、`pandora_actions/openapi/openapi.json` 和 `pandora_actions/lib/core/api/generated/`，并通过既有契约生成/漂移检查。
- 无数据库迁移、无外部依赖、无凭据或个人信息新增输出。
