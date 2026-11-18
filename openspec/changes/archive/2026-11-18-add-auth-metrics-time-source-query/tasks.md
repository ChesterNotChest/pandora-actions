# Tasks

## 1. AuthMetrics bounded query

- [x] 1.1 在 `AuthMetrics` 中增加注入时钟、默认 50000/上限 100000 的有界环形事件缓冲、`query(from,to,source,sourceKey)`，按被覆盖样本时间范围判断 `truncated`；来源保存/筛选统一使用 `h:` + SHA-256，日志输出稳定 `sourceKey` 与仅供人读的限长/转义 `sourceDisplay`；运行 `AuthMetricsQueryTest`，覆盖四类必需事件、零缺失类型、半开边界、来源过滤、非法区间、容量覆盖、同毫秒覆盖、并发覆盖、来源范围淘汰、超长来源/控制字符、稳定键筛选、同时写入查询、全量快照保留与并发一致性。
- [x] 1.2 保持 `snapshot()` 与既有日志脱敏不变，确认 `AuthServiceTest` 仍通过。

## 2. Admin query API

- [x] 2.1 新增认证指标响应 DTO（空缓冲 `oldestRetainedAt` 显式 OAS 3.1 nullable），并在 `AuditLogController` 增加只读 `GET /api/audit-logs/auth-metrics`；先执行 `PermissionOperation.view` + `PermissionResource.audt` 鉴权，再解析 `from`/`to`，支持互斥的原始 `source` 与日志稳定 `sourceKey`，返回计数、采样元数据与时间，不回显来源原值或键。
- [x] 2.2 更新 `AuditSnapshotResponseTest` 的控制器构造依赖；新增 `AuthMetricsApiTest`，使用真实 `PermissionService`/矩阵替身验证 ADMIN 放行、EMPLOYEE 403（含缺参/畸形时间参数仍 403）、缺参/非法区间/非法来源键/来源与键并用 400、空缓冲 null 元数据、稳定键筛选，并断言响应字段白名单不含来源原值、来源键、账号、密码、散列、令牌或访问凭据。

## 3. Contract chain

- [x] 3.1 从真实导出刷新 `pandora_server/openapi.json`、`pandora_actions/openapi/openapi.json`，重新生成 Dart 客户端并运行 `flutter analyze`/漂移检查；不手工编辑生成物。两份快照由真实 `/v3/api-docs` 导出刷新并 MATCH；`oldestRetainedAt` 显式 `type: ["string","null"]`，查询端点包含可选 `sourceKey`，客户端生成与 `flutter analyze --no-pub` 通过。实际 `--refresh` 未在本次脚本运行中使用（快照已刷新且比较通过），未伪称执行。
- [x] 3.2 运行 `python scripts/ci/check_contract.py` 确认契约无漂移。实际执行退出码 0，输出 `Contract export, client generation and drift check passed.`；使用完整环境启动隔离服务导出、比较两份快照、运行客户端生成与 `flutter analyze`/`git diff --exit-code` 漂移检查，未手工编辑生成物。

## 4. Regression and verification

- [x] 4.1 运行 `mvn -B -ntp -f pandora_server/pom.xml -Dtest=AuthMetricsQueryTest,AuthMetricsApiTest,AuditSnapshotResponseTest,AuthControllerTest,AuthServiceTest test`，确认新增与受影响测试通过（51 项，0 失败）。
- [x] 4.2 在 `PANDORA_MYSQL_TEST=true` 和隔离 `pandora_ci_auth_metrics` 库上运行 `RolePermissionMysqlTest`，确认真实 `audt` 矩阵仍只允许 ADMIN（5 项，0 失败）。
- [x] 4.3 运行 `openspec validate add-auth-metrics-time-source-query --strict` 并按官方 apply/verify 流程核查：严格校验通过；独立计划复审为 APPROVE；当前工作区认证查询与 API 定向 26 项、认证查询与用户服务定向 82 项均通过。HTTP 访问日志及请求 URL 的凭据断言仍是主规格 sidecar 明示的覆盖缺口。
- [x] 4.4 运行 `UserServiceTest#oneTimePasswordIsNotLoggedOnCreateOrReset`，确认建立/重置的一次性口令不进入日志（1 项，0 失败）。

## Workflow follow-up

- 实现审查后修正了截断、来源稳定键、空缓冲与并发查询；计划变更经独立复审获得 APPROVE，参见 review.md。
- 上一轮独立复审的 REVISE 意见已修正并经同一独立审查者复审通过；此前的 REVISE 记录保留于版本历史。
- 归档与主 spec 同步按官方流程执行；本变更 `skip_specs: true`，不写 delta spec。未推送远端。
