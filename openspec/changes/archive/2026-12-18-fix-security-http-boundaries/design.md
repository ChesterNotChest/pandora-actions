# Design

## Context

安全报告中的 SQL-12、SQL-13 来自隔离测试库执行结果：`GET /api/tasks?page=2147483647` 在 Hibernate 的整型 `firstResult` 处包装为 `InvalidDataAccessApiUsageException` 并落到 500；`POST /api/comments` 携带 `text/plain` 时 `HttpMediaTypeNotSupportedException` 未被 `GlobalExceptionHandler` 处理而落到兜底 500。SQL-13 的 70000 字符长评论在现有数据库结构中已有 `V29__annotation_text_and_unique_tag_names.sql` 的 `comment.comment LONGTEXT` 与主测试计划 `AnnotationMysqlTest::commentContentAcceptsFivePointLengths` 支持，本变更不需要数据库迁移，只修复媒体类型异常映射即可让 SQL-13 继续执行。

现有 `Paging.requireValid` 只校验 `page >= 0` 与 `size` 在 1–100。以下入口直接把未校验的 `PageRequest.of(page, size)` 交给持久层，偏移超过 `Integer.MAX_VALUE` 时会触发 JPA 整型偏移溢出：`TaskOperations.list`、`TaskOperations.archived`、`TaskUserOperations.candidateTasks`、`TaskHistoryOperations.tasks`、`TaskHistoryOperations.archivedTasks`、`DepartmentService.readDepartments`、`TeamService.readTeams`、`UserOperations.listTable`、`EmployeeContractOperations.page`、`OrganizationArchiveReadService.departments` 与 `.teams`。

另外，以下既有短路分页端点虽在 `offset >= total` 时返回空分页，但若 `total > offset > Integer.MAX_VALUE`，仍会把超大偏移传给 `Math.toIntExact(offset)` 或 `PageRequest.of(page, size)` 而抛 `ArithmeticException`/整型溢出：`CommentService.page`、`JournalReader.page`/`subordinates`、`TagService.page`、`AuditLogService.page`、`CustomerLiaisonService.page`、`CustomerOperations.page`、`CustomerTaskOperations` 的分页方法、`CustomerUserService.page`、`GoalService.page`、`NotificationOperations.page`。其中 `NotificationOperations.page` 已有 `offset <= Integer.MAX_VALUE` 才调用 `PageRequest` 的保护，但其返回 `PageResult` 的 `last` 仍按 `offset + size >= total` 计算，且其他短路服务没有偏移上界判断；本变统一增加显式空页与 `last=true`。`TaskHistoryOperations.versions`/`archivedVersions` 已使用长整型 `findPage(offset)` 且有既有 `largeVersionPageOffsetsAreNotTruncatedForOrdinaryOrArchivedHistory` 覆盖，本次保持不变。

## Goals / Non-Goals

**Goals:**

- 对所有使用 JPA `PageRequest`/整型偏移入口的列表与分页入口，在发起分页查询前拦截不可表示的偏移并返回结构化 400 `VALIDATION_FAILED`。
- 对所有既有长整型短路分页路径补充 `offset > Integer.MAX_VALUE` 的空分页短路，避免超大总数导致 `Math.toIntExact`/整型偏移溢出 500，并保留正常总数下既有 200 空分页行为。
- 将不支持的请求媒体类型统一映射为 400 结构化错误，消除该 500 路径并保持统一错误族。
- 回归验证 SQL-12、SQL-13 通过，且既有越界空分页端点与常规分页行为不变。

**Non-Goals:**

- 不统一所有端点对非法 `page`/`size` 的校验/裁剪策略（既有端点已有不同的 400 或空分页行为），也不修改负页码/超界 size 的既有裁剪规则。
- 不修改评论表结构、评论正文长度上限、评论权限或既有 OpenAPI 路径/模型。
- 不新增外部依赖、不修改生产数据、不处理其他失败项（FILE/ACL/AUTH 由其他 Change 处理）。

## Decisions

1. **新增共享偏移校验并接入全部未保护的 `PageRequest` 入口，同时加固既有短路路径。**
   - 在 `Paging` 增加 `requireSafeOffset(int page, int size)`：当 `(long) page * size > Integer.MAX_VALUE` 时抛 `ApiException.validation("page", "分页偏移超出可表示范围")`，产生 HTTP 400 `VALIDATION_FAILED` 与 `error.fields.page`；另提供 `beyondIntOffset(long offset)` 或等价共享判断供短路路径复用（方法名实现时可微调）。
   - 拒绝式入口（在规范化/既有参数校验后、调用仓储分页查询前调用 `requireSafeOffset`）：
     - `TaskOperations.list`、`TaskOperations.archived`；
     - `TaskUserOperations.candidateTasks`；
     - `TaskHistoryOperations.tasks`、`TaskHistoryOperations.archivedTasks`；
     - `DepartmentService.readDepartments`（复用其 `page()`/`size()` 校验结果）；
     - `TeamService.readTeams`（复用 `DepartmentService` 的 page/size 处理）；
     - `UserOperations.listTable`（在 `Math.max(page,0)` 与 size 裁剪后校验，保留既有裁剪语义）；
     - `EmployeeContractOperations.page`（在 `safePage`/`safeSize` 后校验）；
     - `OrganizationArchiveReadService.departments` 与 `.teams`（在现有 max/min 裁剪后校验）。
   - 短路式入口不调用拒绝校验，而是将空分页条件扩展为 `offset >= total || Paging.beyondIntOffset(offset)`；命中偏移超界时必须以显式 `new PageResult<>(List.of(), page, size, total, true)` 返回空页且 `last=true`（不能用 `PageResult.of(List.of(), page, size, total)`，因为该工厂按 `(page+1L)*size >= total` 计算，在 `total > (page+1)*size` 时会得到 `last=false`）。覆盖 `CommentService.page`、`JournalReader.page`/`subordinates`、`TagService.page`、`AuditLogService.page`、`CustomerLiaisonService.page`、`CustomerOperations.page`、`CustomerTaskOperations` 三个分页方法、`CustomerUserService.page`、`GoalService.page`、`NotificationOperations.page`。正常总数且偏移未超界时结果与既有 `last` 计算保持一致；`TaskHistoryOperations.versions`/`archivedVersions` 保持长整型偏移路径不变。
   - 不把偏移校验并入 `Paging.requireValid`，因为既有 `CustomerLiaisonHttpTest`、`TaskNotificationInboxContractTest`、`JournalMysqlTest`、`GoalMysqlTest` 明确期望 `Integer.MAX_VALUE` 页码在长整型短路端点返回 200 空分页；也不改变 `TaskOperations.archived`/`TaskHistoryOperations` 既有管理员权限判定先查组织事实的顺序，本设计约束的是“发起分页查询前”而非所有持久层访问之前。
   - 部分权限判断可能先读组织事实，校验在分页查询调用前完成；校验失败不会调用分页仓储方法。`Paging.beyondIntOffset` 只用于既有短路路径，绝不把长整型偏移截断传给仓储。

2. **全局异常处理显式映射 `HttpMediaTypeNotSupportedException`。**
   - 在 `GlobalExceptionHandler` 增加处理分支：`@ExceptionHandler(HttpMediaTypeNotSupportedException.class)` 返回 HTTP 400 `Bad Request`，响应体 `ApiResponse.fail("VALIDATION_FAILED", "请求参数校验失败", Map.of("contentType", "不支持的请求媒体类型"))`。
   - 选择 HTTP 400 而非 415：`standard--backend-server-foundation` 的统一错误族表规定 `VALIDATION_FAILED` 对应 400 且同类失败保持一致，避免新增错误码或破坏客户端按 code→400 的既有映射；安全测试 SQL-13 已接受 400 或 415。
   - 日志仅记录 `warn` 级别媒体类型摘要，不记录请求正文；响应不包含异常类名、堆栈或内部路径。

3. **测试与回归路径。**
   - 保留 `SecuritySqlInjectionTest#sql12PaginationNumberAndDate`、`#sql13MalformedRequests` 作为端到端安全回归。
   - 新增精确 HTTP 测试 `SecuritySqlInjectionTest#sql12OversizedTaskPageRejected`（任务列表 `page=2147483647` 与 `page=size=2147483647` 均返回 400 `VALIDATION_FAILED`/`fields.page`、`success=false`、`data=null`、无堆栈/SQL 细节、任务行与字段不变）与 `#sql13WrongContentTypeStructured400`（真实 `/api/comments` 上 text/plain 返回结构化 400）。
   - 在 `GlobalExceptionHandlerTest` 增加无数据库 Web 切片测试验证 `/test/body` 的 text/plain 响应结构（`success=false`、`data=null`、`code=VALIDATION_FAILED`、`fields.contentType`、不含异常类名/堆栈/SQL/探针常量）。
   - 为 `Paging` 共享校验增加 `CoreInputPartitionTest#pagingOffsetOverflowRejected`。为拒绝式入口增加可执行服务/HTTP 回归：`DepartmentServiceTest`、`TeamServiceTest`、`TaskUserServiceTest`（对候选分页仓储使用 spy 或调用计数替身验证未调用）与 `OrganizationArchiveReadServiceTest` 使用 mock/替身验证抛出 `VALIDATION_FAILED`、字段 page 且分页仓储未被调用；`UserControllerTest`（真实 `UserOperations` + 内存仓储）、`EmployeeContractHttpTest`、`TaskClosedLifecycleSqliteTest`、`TaskHistoryMysqlTest` 验证返回校验失败/HTTP 400 与数据不变，HTTP 用例还断言响应无异常类名、堆栈或 SQL 细节。集成测试无法直接观测内部调用顺序时，在测试计划 Coverage note 中明确时序验证由哪些 mock 服务测试覆盖。
   - 为短路式入口增加 `offset > Integer.MAX_VALUE` 且模拟 `total > (long)(page + 1) * size` 的单元测试：`AuditLogPagingBoundaryTest`、`JournalReaderBoundaryTest`、`TagServiceTest` 与新增 `CommentPagingOverflowTest` 使用 mock 仓储（例如 `page=30_000_000,size=100,total=4_000_000_000L`）验证显式返回空分页、`last=true` 且仓储分页方法未被调用；其余短路服务（客户、客户任务、客户用户、目标、通知、客户对接）同样接入共享短路判断，测试计划在 Coverage note 明确其未逐服务构造超大总数的边界验证缺口，既有正常总数/越界空分页测试保持不变。

## Risks / Trade-offs

- 偏移校验和短路判断需接入多个分页服务；若后续新增未使用共享 helper 的入口可能重现问题。通过共享 helper、设计中的完整入口清单以及各入口的规划回归测试降低风险，不以源码核对替代入口行为测试。
- 保持既有负页码/越界 size 的裁剪语义与 200 空分页语义可能让不同端点对非法分页的表现不统一；这是 `standard--backend-api-contract` 既有边界约定（各端点沿用既有实现），本变更只消除溢出导致的 500，不做统一分页策略的大范围改造。
- 短路路径在 `offset > Integer.MAX_VALUE` 时返回空页且 `last=true`，在理论超大总数下不会继续翻页；这是避免整型偏移溢出的安全边界，实际数据库行数远小于该阈值，正常分页不受影响。
- 返回 HTTP 400 编码 `VALIDATION_FAILED` 而不是 415，需要客户端以 `error.code` 与状态 400 解析；与现有错误族表一致，避免新增错误族和客户端分支。若未来要全面改用 415，需单独修订错误族表与客户端合同。
- 修改后 SQL-13 会继续执行此前被 500 中断的用例（未知字段、重复键、长评论等）；现有 `LONGTEXT` 已支持长评论，实现阶段仍需完整运行该测试，如出现新失败项记录证据，不通过放宽断言规避。
