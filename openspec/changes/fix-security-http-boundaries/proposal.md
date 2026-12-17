# Proposal

## Why

安全测试 SQL-12、SQL-13 暴露了可被普通认证请求触发的 HTTP 500：超大可表示范围的分页偏移被直接传入 JPA 整型分页接口，错误 `Content-Type` 未被统一异常处理映射为结构化客户端错误。需要在发起分页查询前和统一异常边界内把这类非法请求稳定转换为 `VALIDATION_FAILED`，并修正既有短路分页路径在超大总数下仍可能 `Math.toIntExact` 溢出的问题，不得返回 500 或泄露内部信息。

## What Changes

- 为分页偏移增加共享校验：对使用 JPA `PageRequest` 或等价整型偏移接口的端点，在发起分页查询前校验长整型偏移；当 `(long) page * size` 超出 `Integer.MAX_VALUE` 时返回 HTTP 400 `VALIDATION_FAILED`（`fields.page`），不改变既有已用长整型短路返回 200 空分页端点的成功行为。
- 接入所有未保护的整型分页入口：任务列表/归档、个人候选任务、管理员任务历史列表与归档列表、部门/团队列表、人员表格列表、劳动合同列表、组织归档部门/团队列表等，统一复用共享校验。
- 修正既有短路分页路径：对以 `offset >= total` 返回空分页后再调用 `Math.toIntExact(offset)` 或 `PageRequest.of(page, size)` 的服务（评论、日志、标签、审计日志、客户、客户任务、客户用户、目标、通知、客户对接等），同时以 `offset > Integer.MAX_VALUE` 短路为空分页，避免超大总数下溢出 500；不改变既有正常总数下的 200 空分页响应。
- 全局异常处理增加不支持请求媒体类型的处理：返回 HTTP 400 统一失败响应（`VALIDATION_FAILED`、`fields.contentType`、`data=null`），与既有统一错误族表一致，不返回 500、堆栈、异常类名或 SQL 信息。
- 增加/调整对应回归测试，使安全测试 SQL-12、SQL-13 通过。

## Capabilities

### New Capabilities

- 无

### Modified Capabilities

- `standard--backend-api-contract`: 新增分页偏移溢出不得导致 500 的边界要求，明确既有长整型短路空分页端点在偏移超界时保持成功响应。
- `standard--backend-server-foundation`: 新增不支持的请求媒体类型按统一 `VALIDATION_FAILED` 400 拒绝的要求。

## Impact

- 共享分页校验：`Paging`。
- 接入整型分页拒绝校验的服务：`TaskOperations`、`TaskUserOperations`、`TaskHistoryOperations`、`DepartmentService`、`TeamService`、`UserOperations`、`EmployeeContractOperations`、`OrganizationArchiveReadService`。
- 接入短路偏移上限保护的服务：`CommentService`、`JournalReader`、`TagService`、`AuditLogService`、`CustomerLiaisonService`、`CustomerOperations`、`CustomerTaskOperations`、`CustomerUserService`、`GoalService`、`NotificationOperations`。
- 全局异常处理：`GlobalExceptionHandler`。
- 测试：`SecuritySqlInjectionTest`、`GlobalExceptionHandlerTest`、`CoreInputPartitionTest` 及相关领域控制器/服务测试。
- 不改动对外端点路径、请求/响应模型、权限矩阵、数据库结构或既有 OpenAPI 字段；不涉及外部依赖和真实数据。
