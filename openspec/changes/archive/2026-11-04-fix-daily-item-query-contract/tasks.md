# Tasks

## 1. 查询参数契约

- [x] 1.1 为两项范围参数声明 OpenAPI 必填，同时保持认证先于校验；运行 `DailyItemApiTest`，覆盖 `backend--daily-item / 时间范围读取 / 认证先于范围参数校验` 与缺参边界场景。
- [x] 1.2 从真实 Springdoc 导出两份快照并生成客户端，保持字符串参数；运行 `DailyItemOpenApiContractTest` 和 Flutter 静态分析，覆盖 `backend--daily-item / 时间范围读取 / 契约声明边界必填且保持字符串`。
- [x] 1.3 精简归属事实中未使用的字段并标明锁顺序，保持 SQL 和授权行为；运行 `DailyItemServiceTest` 验证归属检查。

## Workflow follow-up

- 验证后同步主规格和 Anvil 测试映射，再归档。
