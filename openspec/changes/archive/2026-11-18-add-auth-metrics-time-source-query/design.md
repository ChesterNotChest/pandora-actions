# Design

## Context

`backend--user` 已要求认证/防护计数可按时间与来源过滤；现有 `AuthMetrics` 只有进程内全量计数器，日志虽有 `source`/`at` 字段但没有结构化查询入口。代码中也没有 Micrometer、指标查询端点或可复用的认证事件查询仓库。

## Goals / Non-Goals

**Goals:**

- 在现有认证指标组件内提供按 `[from, to)` 时间和精确 `source` 过滤的计数查询。
- 查询入口只读、仅管理员，复用现有 `PermissionOperation.view` + `PermissionResource.audt` 审计查看权限。
- 内存有界、并发安全、保留既有全量计数与现有日志脱敏行为。
- 用真实服务/控制器测试覆盖正常、边界、拒绝、并发和容量溢出。

**Non-Goals:**

- 不引入数据库表、日志采集系统、外部监控依赖或新的凭据输出。
- 不改变登录、频控、会话、审计日志的既有语义。
- 不承诺进程重启后的历史保留；容量溢出后的旧事件不再可查，但会显式报告。

## Decisions

1. **有界环形事件缓冲，而不是无界 map 或时间桶。**
   - 每条认证事件保存 `(occurredAt, source, event)`，固定容量默认 `50000`，硬上限 `100000`，通过 `pandora.auth.metrics.capacity` 可调小。
   - 覆盖样本时递增 `droppedSinceStartup`，并在锁内记录被覆盖样本的最早/最晚时刻；查询只统计仍在缓冲中的样本，并返回 `droppedSinceStartup`、`oldestRetainedAt` 与 `truncated`。
   - `truncated` 按被覆盖样本的时刻范围与半开窗口是否相交判断：无来源过滤时用全局 `earliestDroppedAt < to && latestDroppedAt >= from`；指定来源时用该来源的覆盖范围；该来源无覆盖记录则不报告截断。不能只用 `from < oldestRetainedAt`：同一毫秒内覆盖时 `from == oldestRetainedAt` 仍可能有被覆盖事件落在窗口内；并发取时或时钟回拨也可能让被覆盖样本的时刻晚于仍保留的最旧样本。
   - 时间戳在写锁内获取，保证覆盖记录与仍保留记录使用同一临界区时刻；按来源查询另存被覆盖来源的时间范围（最多 256 个来源）。范围只保留 min/max，窗口落在两个被覆盖时刻之间时可能保守报告 `truncated=true`；来源范围被淘汰后所有来源过滤回退到全局范围，同样宁可多报也不漏报。它表示“可能不完整”，不承诺恢复被覆盖样本的精确计数。
   - 来源值按传输安全规格只要求首尾空白去除，不校验是否为合法 IP；实际来源可能是任意长、含控制字符的 XFF 首段。保存/原始来源筛选统一使用 `h:` + 精确 trim 后来源的 SHA-256（66 字符，不含原文），稳定跨重启且不易碰撞。
   - 日志同时输出 `sourceKey`（同一稳定键，可直接用于查询）、`sourceDisplay`（限长 128、ISO 控制字符转义为 `\uXXXX`）、`sourceTruncated` 与 `sourceEscaped`。`sourceDisplay` 只供人读，可能被截断或转义，不可当作完整原始值或筛选值；`sourceKey` 不含敏感原文。账号展示同样限长并转义控制字符。
   - 选择理由：计数与精确来源过滤可以同时成立；内存上界由数组容量和来源范围上限决定；实现比多级时间桶小。
   - 未选时间桶：需要额外决定桶粒度、保留窗口和来源基数上限，契约歧义更大。
   - 未选日志扫描：日志是文本、无结构化查询入口，无法稳定满足“按来源与时间过滤”。

2. **查询语义固定为半开区间 `[from, to)`。**
   - `from`、`to` 必填，必须能解析为带偏移的 ISO 瞬时；`from < to`，否则 `VALIDATION_FAILED`。
   - `source` 可选；空白表示不筛选，非空按 trim 后的原始来源精确匹配。`sourceKey` 可选，取值为日志中的 `h:` + 64 位小写十六进制 SHA-256，与 `source` 互斥；同时提供或格式非法返回 `VALIDATION_FAILED`。记录时空白来源归一为 `"-"`。
   - 响应包含全部事件类型的计数（缺失为 0）、命中样本数、启动以来被覆盖数和 `truncated` 标志。空缓冲时 `oldestRetainedAt` 为 null，OpenAPI 以 OAS 3.1 兼容的 `type: ["string", "null"]` 显式表达。

3. **查询入口挂在既有管理员审计只读控制器下。**
   - `GET /api/audit-logs/auth-metrics?from=...&to=...&source=...` 或 `...&sourceKey=h:...`。
   - 先执行 `permissions.currentActor` 和 `audt:view` 权限检查，再解析时间参数，避免无权限者借字段错误探测。`from`/`to` 的 Spring 绑定设为可选、OpenAPI 仍由 `@Parameter(required = true)` 标记必填，使“缺参”也不会抢在权限检查之前返回 400；权限通过后才由 `BusinessTime.parseApiInstant` 给出字段级 `VALIDATION_FAILED`。
   - 复用 `ApiResponse`、`GlobalExceptionHandler` 和 `BusinessTime.parseApiInstant`；权限按 `PermissionOperation.view` + `PermissionResource.audt`（对应矩阵实体 `mng:view:audt`/`stp:view:audt`）判定，不新增独立鉴权机制。
   - 响应只含计数、采样元数据与时间，不含来源原值、来源键、账号、密码、散列、令牌或一次性交付值。
   - `AuditLogController` 构造器增加 `AuthMetrics` 依赖；同步更新直接构造它的 `AuditSnapshotResponseTest`。

4. **并发、内存与测试接缝。**
   - 环形缓冲使用单锁保护写入与查询快照，事件时刻也在锁内获取；认证事件量低，查询为管理员操作，锁持有时间受固定容量与 256 个来源范围上限约束。
   - 既有 `snapshot()` 全量 `LongAdder` 保持不变；新查询不改变其语义；容量测试同时断言“查询只统计保留样本、全量快照仍统计全部事件”。
   - `AuthMetrics` 注入现有 `Clock`，并提供 `AuthMetrics(Clock, int capacity)` 测试接缝；容量必须为 `1..100000`，默认 `50000`。无参构造器保留给既有直接构造测试。

5. **契约链路同步。**
   - 新端点会改变导出 OpenAPI；实现后必须用仓库既有契约脚本刷新 `pandora_server/openapi.json` 与 `pandora_actions/openapi/openapi.json`，重新生成 Dart 客户端并执行契约漂移检查。
   - 不手工编辑生成客户端；生成器与契约脚本是唯一入口。

## Risks / Trade-offs

- 容量溢出后旧事件不可查；通过 `droppedSinceStartup` 和 `truncated` 明示，不静默返回完整结论。`truncated` 用被覆盖样本时间范围相交判断，来源范围淘汰后会保守回退到全局范围，因此可能偏保守，但不会漏报；它不承诺恢复已覆盖样本的精确计数。
- 单锁查询会短暂阻塞写入；容量上限和低频管理员查询使该代价有界。
- 新端点改变 OpenAPI 面；只读、仅管理员、无敏感字段，且不改变既有接口。
- 进程重启丢失认证指标；与当前内存计数器一致，未引入持久化。
