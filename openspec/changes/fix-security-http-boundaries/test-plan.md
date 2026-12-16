# Test Plan

## standard--backend-api-contract

### Requirement: 分页偏移溢出不得导致服务端错误

#### Scenario: 任务列表超大页码被拒绝

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/SecurityTest/SecuritySqlInjectionTest.java::sql12PaginationNumberAndDate
  - [ ] pandora_server/src/com/pandora/server/tests/SecurityTest/SecuritySqlInjectionTest.java::sql12OversizedTaskPageRejected
  - [ ] pandora_server/src/com/pandora/server/tests/shared/CoreInputPartitionTest.java::pagingOffsetOverflowRejected
- Assertion scope: 现有 SQL-12 循环已向 `GET /api/tasks?page=2147483647`（默认 size=20）发送请求，断言状态在 200–499、调用 `assertNoSqlDetails`（响应不含 `sqlexception`/`select `/` from `/`exception`/`stacktrace` 等 SQL、异常或堆栈痕迹）且最终任务/客户/日志行数不变；规划中的 `sql12OversizedTaskPageRejected` 将精确断言 `GET /api/tasks?page=2147483647&size=20` 返回 HTTP 400、`success=false`、`data=null`、`error.code=VALIDATION_FAILED`、`error.fields.page` 非空、响应无堆栈/SQL 细节且任务表行数与既有任务字段不变；规划中的 `pagingOffsetOverflowRejected` 将断言共享偏移校验对 `(long) page * size > Integer.MAX_VALUE` 抛出 `VALIDATION_FAILED`（字段 page）并放行合法边界。
- Coverage note: 现有 SQL-12 已覆盖无 SQL/异常/堆栈细节，但未精确断言状态 400、`success=false`、`data=null`、错误码/字段定位和任务字段不变；这些 HTTP/数据断言仅由规划中的 `sql12OversizedTaskPageRejected` 覆盖（尚未创建，未勾选），共享 helper 边界由 `pagingOffsetOverflowRejected` 覆盖（尚未创建，未勾选）。管理员/列表入口在分页校验前按既有顺序做权限/组织事实检查，校验点位于发起分页查询前；该 HTTP 测试无法直接观测仓储是否被调用，内部调用时序未由该测试单独断言。

#### Scenario: 页码与页大小乘积溢出被拒绝

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/SecurityTest/SecuritySqlInjectionTest.java::sql12PaginationNumberAndDate
  - [ ] pandora_server/src/com/pandora/server/tests/SecurityTest/SecuritySqlInjectionTest.java::sql12OversizedTaskPageRejected
- Assertion scope: 现有 SQL-12 对 `page=2147483647&size=2147483647` 断言状态在 200/400、响应文本长度小于 20000 且任务/客户/日志行数不变；规划中的 `sql12OversizedTaskPageRejected` 将断言同一请求返回 HTTP 400、`success=false`、`data=null`、`error.code=VALIDATION_FAILED`、`error.fields.page` 非空、响应无堆栈/SQL 细节且任务数据不变。
- Coverage note: 现有 SQL-12 对 `hugePage` 未调用 `assertNoSqlDetails`，也未断言精确 400、`success=false`、`data=null`、字段定位或任务字段不变；这些由规划中的 `sql12OversizedTaskPageRejected` 补齐，该方法尚未创建，保持未勾选。该 HTTP 测试无法直接观测内部仓储调用时序，时序要求未由该测试单独断言。

#### Scenario: 其余整型分页入口拒绝溢出偏移

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/DepartmentTest/DepartmentServiceTest.java::readDepartmentsRejectsOverflowingOffsetBeforeQuery
  - [ ] pandora_server/src/com/pandora/server/tests/TeamTest/TeamServiceTest.java::readTeamsRejectsOverflowingOffsetBeforeQuery
  - [ ] pandora_server/src/com/pandora/server/tests/TaskUserTest/TaskUserServiceTest.java::candidateTasksRejectsOverflowingOffsetBeforeQuery
  - [ ] pandora_server/src/com/pandora/server/tests/DepartmentTest/OrganizationArchiveReadServiceTest.java::oversizedPageRejected
  - [ ] pandora_server/src/com/pandora/server/tests/UserTest/UserControllerTest.java::oversizedPageRejected
  - [ ] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractHttpTest.java::oversizedPageRejected
  - [ ] pandora_server/src/com/pandora/server/tests/TaskTest/TaskClosedLifecycleSqliteTest.java::oversizedArchivedPageRejected
  - [ ] pandora_server/src/com/pandora/server/tests/TaskHistoryTest/TaskHistoryMysqlTest.java::oversizedTaskHistoryPageRejected
- Assertion scope: 规划测试分别覆盖：`DepartmentServiceTest` 对 `readDepartments(null, 2147483647, 20)` 断言抛出 `VALIDATION_FAILED` 且 `fields.page` 存在、`verifyNoInteractions(departmentRepository)`；`TeamServiceTest` 对 `readTeams(null, 2147483647, 20)` 断言抛出 `VALIDATION_FAILED` 且 `fields.page` 存在、`verifyNoInteractions(teamRepository)`；`TaskUserServiceTest` 对 `candidateTasks(员工, 2147483647, 20)` 断言抛出 `VALIDATION_FAILED` 且 `fields.page` 存在，并通过候选分页仓储的 spy/调用计数替身断言分页查询未被调用；`OrganizationArchiveReadServiceTest` 对管理员调用 `departments/teams` 溢出分页断言抛出 `VALIDATION_FAILED` 且 `fields.page` 存在、`verifyNoInteractions` 两仓储；`UserControllerTest` 通过生产 `UserOperations` + 内存存储断言 `GET /api/users?page=2147483647&size=20` 返回 HTTP 400、`error.code=VALIDATION_FAILED`、`error.fields.page` 存在、响应不含 `Exception`/`stacktrace`/SQL 细节且原用户数据不变；`EmployeeContractHttpTest` 断言合同列表溢出分页返回 HTTP 400、`error.code=VALIDATION_FAILED`、`error.fields.page` 存在、响应不含异常类名/堆栈/SQL 细节且合同行不变；`TaskClosedLifecycleSqliteTest` 断言归档任务列表溢出分页抛出 `VALIDATION_FAILED`/`fields.page` 且归档任务数据不变；`TaskHistoryMysqlTest` 对 `tasks/archivedTasks` 溢出分页断言抛出 `VALIDATION_FAILED`/`fields.page` 且任务/归档数据不变。
- Coverage note: 全部 8 个方法均为规划中新增、尚未创建或核对，保持未勾选。未调用分页仓储的时序由 Department/Team/TaskUser/OrganizationArchive 的 mock/替身服务测试直接断言；UserController、EmployeeContract、TaskClosedLifecycle、TaskHistory 等真实/集成测试直接断言返回失败与数据不变，内部调用顺序不直接可观测，时序覆盖依赖前述服务测试与实现中共享 helper 的接入。无堆栈/SQL 细节仅能由 UserControllerTest 与 EmployeeContractHttpTest 的 HTTP 响应断言覆盖，Department/Team/TaskUser/OrganizationArchive/TaskClosedLifecycle/TaskHistory 等服务层测试仅断言异常 code/fields 与数据不变，不涉及 HTTP 响应；`Department`/`Team` 的 `@WebMvcTest` 控制器切片测试不作为偏移校验覆盖证据（其服务为 mock）。

#### Scenario: 既有越界空分页端点保持成功响应

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/CustomerLiaisonTest/CustomerLiaisonHttpTest.java::emptyAndBeyondLastPage
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/TaskNotificationInboxContractTest.java::pageWithMaxIntPageUsesLongOffsetAndKeepsLastTrue
- Assertion scope: `emptyAndBeyondLastPage` 断言客户对接 `/api/customers/{id}/liaisons` 在 `page=Integer.MAX_VALUE&size=20` 时返回 HTTP 200、原 `total=3`、空 `items`、回显 page/size 且 `last=true`；`pageWithMaxIntPageUsesLongOffsetAndKeepsLastTrue` 直接调用通知服务 `service.page(2L, Integer.MAX_VALUE, 100)`，断言 `total=1`、`items` 为空且 `last=true`（该用例为服务层测试，不经 HTTP 参数解析）。
- Coverage note: 日志、目标等其他既有短路路径由既有主测试持续覆盖；本变更不修改这些端点的拒绝校验语义，只在其短路条件中新增 `offset > Integer.MAX_VALUE` 安全分支，不改变正常总数下的响应。

#### Scenario: 短路分页端点在超大总数下仍安全空分页

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/AdminAuditLogTest/AuditLogPagingBoundaryTest.java::overflowingOffsetWithHugeTotalSkipsQuery
  - [ ] pandora_server/src/com/pandora/server/tests/JournalTest/JournalReaderBoundaryTest.java::overflowingOffsetWithHugeTotalSkipsQuery
  - [ ] pandora_server/src/com/pandora/server/tests/TagTest/TagServiceTest.java::overflowingOffsetWithHugeTotalSkipsQuery
  - [ ] pandora_server/src/com/pandora/server/tests/CommentTest/CommentPagingOverflowTest.java::overflowingOffsetWithHugeTotalSkipsQuery
- Assertion scope: 规划测试分别 mock 仓储返回 `total > (long)(page + 1) * size` 且 `total > Integer.MAX_VALUE` 的值（例如 `page=30_000_000,size=100,total=4_000_000_000L`，确保常规 `(page+1)*size >= total` 会得到 `last=false`），调用相应分页方法（审计日志 `page=30_000_000,size=100`、日志 `page/recent/subordinates`、标签、评论），断言返回成功空 `PageResult`（`items` 为空且显式 `last=true`）、`total` 保持模拟值、不抛出 `ArithmeticException`/500，且仓储的整型偏移分页方法（`page`/`pageSubordinates`/`tags.page`/`comments.page` 等）从未被调用。
- Coverage note: 上述 4 个方法均为规划中新增、尚未创建或核对，保持未勾选。其余短路服务 `CustomerLiaisonService`、`CustomerOperations`、`CustomerTaskOperations`、`CustomerUserService`、`GoalService`、`NotificationOperations` 也接入同一 `offset > Integer.MAX_VALUE` 短路判断，但本计划未逐服务为它们构造 `total` 超过 2.1e9 的 mock 测试，这是明确保留的边界测试缺口；它们既有正常总数与越界空分页测试保持并通过，实现阶段须完成共享判断接线。

## standard--backend-server-foundation

### Requirement: 不支持的请求媒体类型返回统一失败

#### Scenario: 非 JSON 请求体在评论接口被拒绝

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/SecurityTest/SecuritySqlInjectionTest.java::sql13MalformedRequests
  - [ ] pandora_server/src/com/pandora/server/tests/SecurityTest/SecuritySqlInjectionTest.java::sql13WrongContentTypeStructured400
- Assertion scope: 现有 SQL-13 用例的畸形 JSON 循环断言状态 400/415 且无 SQL 细节；`text/plain` 请求只断言状态在 400/415（未断言无 SQL/堆栈细节、`data=null` 或 `fields.contentType`）；未知字段断言状态 200/400 且无 SQL 细节并清理临时评论；重复键断言 200/400；201 字符任务名返回 400；70000 字符评论断言状态 200/400/413 并清理临时评论；最后断言 task/comment/customer 行数恢复基线。规划中的 `sql13WrongContentTypeStructured400` 将精确断言真实 `POST /api/comments` 的 `text/plain` 请求返回 HTTP 400、`success=false`、`data=null`、`error.code=VALIDATION_FAILED`、`error.fields.contentType` 存在，响应不含异常类名、堆栈或 SQL 细节，评论行数不变。
- Coverage note: 现有 SQL-13 的 `wrongType` 未断言 `data=null`、`fields.contentType`、无堆栈/SQL 细节；这些由规划中的 `sql13WrongContentTypeStructured400` 覆盖，尚未创建，保持未勾选。70000 字符长评论走既有 `LONGTEXT` 存储（已有 `AnnotationMysqlTest::commentContentAcceptsFivePointLengths` 覆盖 500000/999999/1000000 长度写入读回），本变更不修改数据库列。

#### Scenario: 全局媒体类型异常处理器返回统一结构

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/shared/GlobalExceptionHandlerTest.java::unsupportedMediaTypeReturnsStructured400
- Assertion scope: 规划中的 Web 切片测试对 `ExceptionProbeController` 的 `POST /test/body` 提交 `Content-Type: text/plain`，断言 HTTP 400、`success=false`、`data` 为 null、`error.code=VALIDATION_FAILED`、`error.fields.contentType` 存在，且响应文本不包含 `HttpMediaTypeNotSupportedException`、`java.lang.`、`Exception` 堆栈痕迹、`SQL` 或 `ExceptionProbeController.INTERNAL_SECRET`（探针敏感常量）。
- Coverage note: 该测试方法尚未创建，保持未勾选；`ExceptionProbeController` 与 `GlobalExceptionHandlerTest` 已存在，规划测试复用相同 `@WebMvcTest` 探针。
