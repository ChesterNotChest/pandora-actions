# Proposal

## Why

PR #59 审阅发现 `GET /api/daily-items` 的 `start_time_from` 与 `start_time_to` 虽在 `backend--daily-item` 的「时间范围读取」中已是必填，OpenAPI 与共享生成客户端却把两者标为可选，调用方只能等运行时 400 才发现漏参。需要让契约反映既有行为，同时不得把字符串边界改成日期时间对象，也不得破坏未认证时的 401 优先级。

## What Changes

- 只修正 GET 范围参数的外部契约：`start_time_from`、`start_time_to` 在两个 OpenAPI 快照中都是 `required: true` 的 `string` 查询参数，且不声明 `date-time` format；运行时继续使用 `String` 与手工毫秒级文本解析。
- **BREAKING（生成客户端调用方）**：重新生成两份 OpenAPI 快照与共享 Dart 客户端，`apiDailyItemsGet` 的范围参数变为调用方必须显式传入的字符串参数；仓内未发现既有业务调用点，前端页面不在本变更范围。
- 保持认证优先：不把 `@RequestParam(required = false)` 改为运行时强制必填；缺少边界且没有有效 Bearer 时仍先返回 `UNAUTHENTICATED`，认证通过后才由手工解析返回字段级 `VALIDATION_FAILED`。
- 保留并补齐契约回归：断言两份快照的边界必填、类型为 `string`、无 `date-time` format；覆盖缺参时的认证优先级与字段定位。
- 不改变范围读取语义、分页方式、跨度上限、owner 归属、Service/Repository/数据库结构或前端业务代码。

## Capabilities

### New Capabilities

无。

### Modified Capabilities

- `backend--daily-item`: 「时间范围读取」补充 OpenAPI 必填字符串契约与认证先于边界校验的顺序；既有左闭右开、稳定排序、空数组和归属过滤不变。

## Impact

- 修改 `DailyItemController` 的 GET 参数 OpenAPI 注解，不改变路由、响应体、Service 调用或运行时校验路径。
- 更新 `pandora_server/openapi.json`、`pandora_actions/openapi/openapi.json` 与 `pandora_actions/lib/core/api/generated` 共享客户端。
- 影响 `DailyItemOpenApiContractTest` 与 `DailyItemApiTest`；不新增数据库、权限、DTO 字段或前端页面。
