# Proposal

## Why

员工需要在个人日历中记录只有自己可见的每日事项。现有任务模型带有截止时间、审核流、关联人和公司可见范围，直接复用会把私人计划暴露给主管或管理员，并迫使其进入与私人记录无关的任务状态机。当前没有独立的数据表和接口承载这类记录，因此需要新增仅本人可读写的每日事项能力。

## What Changes

- 新增 `daily_item` 私有数据表（迁移 V42），字段为 `id`、`owner_id`、`content`、`start_time`、`created_at`、`updated_at`、`disabled`；刻意不设 `end_time`、状态、关联人、标签或审核字段。
- 新增 `/api/daily-items` 的 GET、POST、PATCH、DELETE：时间范围读取、创建、部分更新和逻辑删除；认证沿用 `Authorization: Bearer <token>`，前端已同步。
- `owner` 只由服务端当前认证身份派生。请求体中的 owner 字段拒绝；查询参数中的 owner 不进入接口契约，携带时忽略且不改变归属；路径只接受 `{id}`，不提供 owner 段。
- 面向客户端的集合读取按当前操作者的 `owner_id` 收窄；PATCH/DELETE 按 id 加锁读取存在性与 owner 后再判定。主管、管理员、创始人均不因职位绕过。他人已存在事项返回 `FORBIDDEN`，不存在返回 `NOT_FOUND`，不返回他人内容。
- 范围读取使用 `start_time_from`、`start_time_to` 左闭右开，按 `start_time,id` 稳定升序返回该范围的完整集合，不分页；响应 `data` 为 `id`、`content`、`start_time` 的最小集合，无匹配时成功返回空数组。
- 时刻输入沿用项目带偏移的 ISO 8601 约定，输出 UTC `Z` 毫秒；服务端只按收到的瞬时存取，不按业务日取整、不重建时分秒，保留拖放或表单提交的毫秒精度。
- 重新导出并提交 `pandora_server/openapi.json`、`pandora_actions/openapi/openapi.json` 与共享生成客户端；契约由控制器派生，不手工维护第二份定义。
- 增加迁移、Web 契约、服务鉴权与真实 MySQL 范围/逻辑删除测试，覆盖越权、批量遍历、审计字段和契约漂移。

## Capabilities

### New Capabilities

- `backend--daily-item`: 仅本人可读写的每日事项数据模型、CRUD 接口、范围读取、时间与审计约束。

### Modified Capabilities

无。现有 `backend--task` 等规格不被修改；`standard--backend-api-contract` 的契约导出要求已覆盖本次更新，不新增规格级要求。

## Impact

- 新增 `pandora_server/src/resources/db/migration/V42__daily_item.sql`。
- 新增 `DailyItem` 实体、`DailyItemRepository`、`DailyItemService`、`DailyItemController`、每日事项请求/响应 DTO 与严格 JSON 配置；`ApiException` 增加每日事项不存在工厂。
- 新增测试 `DailyItemApiTest`、`DailyItemServiceTest`、`DailyItemMysqlTest`、`DailyItemMigrationMysqlTest`、`DailyItemSchemaContractTest`、`DailyItemOpenApiContractTest`。
- 更新两份 OpenAPI 快照与 `pandora_actions/lib/core/api/generated` 共享生成客户端；员工端页面、交互和前端业务代码不在本变更范围。
- 不新增权限矩阵项、通知、审核、标签、关联人或物理删除能力；不回填历史数据。
