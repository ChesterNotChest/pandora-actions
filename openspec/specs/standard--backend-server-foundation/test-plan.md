# standard--backend-server-foundation Test Plan

Spec: [spec.md](spec.md)

## Current Mapping

### Requirement: 分层目录结构

#### Scenario: 目录层级符合约定

- Test/check:
  - [X] scripts/ci/tests/test_backend_structure.py::BackendStructureTest.test_six_layers_are_siblings_without_default_maven_layout
- Assertion scope: `controller`、`services`、`repositories`、`schema`、`requests`、`tests` 六个目录都位于 `pandora_server/src/com/pandora/server/` 下；同时断言没有默认 Maven 的 `src/main/java`、`src/test/java`，并检查 `pom.xml` 显式声明源码根与测试源码根。

#### Scenario: 构建工具能定位源码

- Test/check:
  - [X] `python scripts/ci/run_checks.py backend`
- Assertion scope: 后端 CI 入口运行 `scripts/ci/check_backend.py`，后者执行 `mvn clean verify`，编译主源码与测试源码并运行全部测试；编译失败或测试未被发现时任务失败。
- Coverage note: 完整 backend CI 作业需要 MySQL 测试库和完整依赖；映射只确认命令与断言范围，不记录运行结果。

#### Scenario: 分层职责清晰

- Test/check:
  - [X] scripts/ci/tests/test_backend_structure.py::BackendStructureTest.test_controllers_do_not_import_repositories
- Assertion scope: 现有导入检查核对控制器不导入仓储层；领域实现的调用边界由五份分工中的 Agent 完成检查沿实际调用链核对。
- Coverage note: 现有静态检查仅覆盖控制器导入；逐方法职责、services和repositories边界由五份分工的Agent检查逐项落实。

#### Scenario: 领域目录与业务规格对应

- Test/check:
  - [ ] openspec/changes/refactor-service-b-organization/test-plan.md#Agent 完成检查
  - [ ] openspec/changes/refactor-service-e-journal-report/test-plan.md#Agent 完成检查
- Assertion scope: 按standard--code-style的唯一对应表检查实际目录与五份逐文件表，公共内容不冒充backend业务模块。
- Coverage note: 按逐文件设计在实施阶段执行检查和现有编译/回归，当前保持未勾选。

#### Scenario: 仓储与测试没有门面层

- Test/check:
  - [ ] openspec/changes/refactor-service-b-organization/test-plan.md#Agent 完成检查
  - [ ] openspec/changes/refactor-service-e-journal-report/test-plan.md#Agent 完成检查
- Assertion scope: 仓储和测试直接归位，原数据访问、测试方法、发现及业务断言保持，不新增门面。
- Coverage note: 按逐文件设计在实施阶段执行检查和现有编译/回归，当前保持未勾选。

### Requirement: 服务层分为门面与模块

#### Scenario: 门面是 controller 的唯一入口

- Test/check:
  - [X] scripts/ci/tests/test_backend_structure.py::BackendStructureTest.test_controllers_do_not_import_repositories
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskApiTest.java::controllerHandsTheActorToTheService
  - [ ] openspec/changes/refactor-service-c-task/test-plan.md#Agent 完成检查
- Assertion scope: 导入检查核对控制器不直接依赖仓储；任务业务用例核对操作者原样传给 TaskService。实施时按分工检查控制器只调用 Service，不调用领域目录内的实际实现方法。
- Coverage note: 原有映射保留其实际断言范围；逐控制器的实际调用由实施 Agent 按分工检查并勾选。PermissionService.currentActor 的身份接入保持原合同。

#### Scenario: 拆分后对外行为不变

- Test/check:
  - [ ] openspec/changes/refactor-service-a-identity/test-plan.md#Agent 完成检查
  - [ ] openspec/changes/refactor-service-c-task/test-plan.md#Agent 完成检查
  - [ ] openspec/changes/refactor-service-e-journal-report/test-plan.md#Agent 完成检查
- Assertion scope: 实施时逐项对照原 Service 的业务公开方法、重载、HTTP 载荷及实际消费者；实现整文件归入领域目录后，门面继续提供原入口。
- Coverage note: 上述 Agent 检查均已明确文件路径和调用链；随对应实施执行后勾选。

#### Scenario: 事务边界在门面

- Test/check:
  - [X] scripts/ci/tests/test_backend_structure.py::BackendStructureTest.test_transactions_are_not_declared_in_controllers
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskMutationAtomicityMysqlTest.java::rejudgeFailureRollsBackContentAndAudit
  - [ ] openspec/changes/refactor-service-a-identity/test-plan.md#Agent 完成检查
  - [ ] openspec/changes/refactor-service-d-notification-audit/test-plan.md#Agent 完成检查
  - [ ] openspec/changes/refactor-service-e-journal-report/test-plan.md#Agent 完成检查
- Assertion scope: 现有结构检查核对 controller 无事务注解及根部 Service 存在事务入口；业务测试核对任务失败回滚与独立失败审计。实施 Agent 沿指定调用链核对目录内实际实现不自行开启事务，以及刷新、日志写入、失败审计和报告尝试的代理阶段。
- Coverage note: 业务事务测试使用现有 MySQL 测试环境；目录搬移及代理调用检查随实施执行。

### Requirement: 跨领域调用走实现层

#### Scenario: 调用已拆分的领域

- Test/check:
  - [ ] openspec/changes/refactor-service-b-organization/test-plan.md#Agent 完成检查
  - [ ] openspec/changes/refactor-service-c-task/test-plan.md#Agent 完成检查
  - [ ] openspec/changes/refactor-service-d-notification-audit/test-plan.md#Agent 完成检查
- Assertion scope: 实施时沿 UserOperations→UserDepartmentModule.OrganizationPersonnelOperations、任务/评论→NotificationModule.NotificationOperations 及历史恢复→任务/关联实际实现检查调用；XxxModule 是领域目录，不作为单个 Bean 注入。
- Coverage note: 对应检查项均在五份分工计划中保持未勾选，完成真实接线后逐项核对。

#### Scenario: 调用未拆分的领域

- Test/check:
  - [ ] openspec/changes/refactor-service-b-organization/test-plan.md#Agent 完成检查
  - [ ] openspec/changes/refactor-service-c-task/test-plan.md#Agent 完成检查
- Assertion scope: 实施时核对 TeamService→DepartmentService、历史恢复→未拆分 TagService，以及修正→唯一 TaskResponsibleSuccessionService 的实际调用；这些简单 Service 保持原实现，不增加纯转发层。
- Coverage note: 使用对应分工已列的组织、任务、标签及顺延业务回归检查原效果。

### Requirement: 统一响应体

#### Scenario: 成功响应

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/shared/ApiResponseTest.java::okCarriesDataAndNoError
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskApiTest.java::successUsesUnifiedEnvelope
  - [X] pandora_server/src/com/pandora/server/tests/DepartmentTest/DepartmentControllerTest.java::listReturnsUnifiedEnvelope
- Assertion scope: 成功响应对象 `success=true`、`data` 承载载荷、`error` 为空；代表性 HTTP 接口返回 200，数据和计数位于 `data` 字段，集合响应保留分页外壳。
- Coverage note: 抽查任务与部门接口，未遍历所有成功接口。

#### Scenario: 失败响应

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/shared/ApiResponseTest.java::failCarriesErrorAndNoData
  - [X] pandora_server/src/com/pandora/server/tests/shared/ApiResponseTest.java::successAndFailureAreIsomorphic
  - [X] pandora_server/src/com/pandora/server/tests/shared/GlobalExceptionHandlerTest.java::failureResponseIsIsomorphicWithSuccess
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskApiTest.java::notFoundFamily
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskApiTest.java::forbiddenFamily
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskApiTest.java::stateConflictFamily
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskApiTest.java::validationFamily
- Assertion scope: 失败响应与成功响应同构，`data` 为 null、`error` 有值且 `fields` 非 null；404/403/409/400 的代表性 HTTP 用例同时断言状态码与错误 code。
- Coverage note: 抽查四类失败，未遍历所有接口；未断言每种失败的 HTTP 响应体都不含实现细节。

### Requirement: 全局异常处理

#### Scenario: 未预期异常

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/shared/GlobalExceptionHandlerTest.java::unexpectedExceptionIsWrappedAndSanitized
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskApiTest.java::unexpectedIsInternalErrorWithoutLeaks
- Assertion scope: 未预期异常返回 500、统一失败结构和 `INTERNAL_ERROR`，响应体不含内部秘密、异常消息或 `IllegalStateException` 类名。
- Coverage note: 没有断言服务端日志确实记录了完整堆栈；测试只验证对外响应被清洗。

#### Scenario: 请求参数校验失败

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/shared/GlobalExceptionHandlerTest.java::missingAndMalformedQueryParametersIdentifyTheirField
  - [X] pandora_server/src/com/pandora/server/tests/shared/GlobalExceptionHandlerTest.java::malformedBodyDoesNotExposeParserDetails
- Assertion scope: 缺失/类型错误的查询参数和无法解析的请求体返回 400 `VALIDATION_FAILED`，`fields` 指向具体字段，响应不包含私有输入值。
- Coverage note: 覆盖框架参数绑定与 JSON 解析失败，不代表每个业务 DTO 的校验注解都被逐字段测试。

#### Scenario: 请求的资源不存在

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskServiceTest.java::missingTaskIsNotFound
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskApiTest.java::notFoundFamily
  - [X] pandora_server/src/com/pandora/server/tests/DepartmentTest/DepartmentControllerTest.java::missingDepartmentIsNotFound
- Assertion scope: 服务层对不存在对象返回 `NOT_FOUND` 而不是空对象；HTTP 层返回 404，响应使用统一失败结构，且与无权限可区分。
- Coverage note: 未断言 404 响应体不含内部路径或查询细节。

### Requirement: 健康检查端点

#### Scenario: 服务与依赖均正常

- Test/check:
  - [X] `python scripts/ci/run_checks.py contract`
- Assertion scope: 契约检查在导出前启动服务端并轮询 `/actuator/health`，只有 `status=UP` 才继续导出；健康检查失败会终止任务。
- Coverage note: 这是契约作业的启动就绪检查，不是专门断言健康端点响应内容的测试；需要 MySQL，映射不记录运行结果。没有测试断言响应中的依赖明细。

#### Scenario: 数据库不可用

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/shared/HealthEndpointDatabaseDownTest.java::databaseFailureAfterStartupReturnsServiceUnavailableAndNamesDatabase
- Assertion scope: 服务正常启动后模拟数据库连接失败，请求健康端点，断言 HTTP 503、整体 DOWN 且 components.db 为 DOWN。启动前数据库不可达时的行为未在该场景中规定，未由此测试证明。
- Coverage note: 本测试使用隔离测试库完成启动，再用可切换数据源模拟断连；启动时数据库不可达曾导致应用初始化失败，尚不能断言此时端点可用。

### Requirement: 分环境配置

#### Scenario: 切换环境

- Test/check:
  - [X] scripts/ci/tests/test_backend_structure.py::BackendStructureTest.test_environment_profiles_are_separate_and_default_to_dev
- Assertion scope: 公共配置默认 profile 为 `dev`，`application-dev.yml`、`application-test.yml`、`application-prod.yml` 均存在；dev/test 使用不同的默认库名，prod 的数据库地址、用户和口令来自环境变量。
- Coverage note: 这是配置文件的静态检查；没有在不同环境标识下实际启动并断言公共配置与覆盖配置合并结果。

#### Scenario: 敏感信息不落版本库

- Test/check:
  - [X] scripts/ci/tests/test_backend_structure.py::BackendStructureTest.test_configuration_files_keep_credentials_in_environment
- Assertion scope: `application*.yml` 中 `password`、`key-store-password`、`api-key` 的取值全部是 `${ENV_NAME...}` 形式，没有明文凭据。
- Coverage note: 只扫描 YAML 配置文件的这些键，不扫描全部版本库文件、其他格式的凭据或 Git 历史。

### Requirement: 业务失败按统一错误族映射

#### Scenario: 稳定错误码按错误族统一

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskApiTest.java::validationFamily
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskApiTest.java::missingActorIsUnauthenticated
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskApiTest.java::forbiddenFamily
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskApiTest.java::notFoundFamily
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskApiTest.java::stateConflictFamily
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AuthServiceTest.java::accountThresholdBlocksCorrectCredentials
  - [X] pandora_server/src/com/pandora/server/tests/AIReportTest/InsightServiceTest.java::invalidOutputIsNotPersisted
  - [X] pandora_server/src/com/pandora/server/tests/shared/GlobalExceptionHandlerTest.java::unexpectedExceptionIsWrappedAndSanitized
- Assertion scope: 代表性用例分别断言 `VALIDATION_FAILED`(400)、`UNAUTHENTICATED`(401)、`FORBIDDEN`(403)、`NOT_FOUND`(404)、`STATE_CONFLICT`(409)、`RATE_LIMITED`(429)、`AI_UPSTREAM_FAILED`(502) 和 `INTERNAL_ERROR`(500)，且同一失败族的 code 与 HTTP 语义一致。
- Coverage note: 每个错误族用一到两个代表接口/服务验证，未逐端点遍历；`STATE_CONFLICT` 的并发来源由其他用例覆盖，未在此重复。

#### Scenario: 不存在与无权限区分

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskServiceTest.java::missingTaskIsNotFound
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskServiceTest.java::forbiddenIsDistinctFromMissingAndLeaksNothing
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskApiTest.java::notFoundFamily
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskApiTest.java::forbiddenFamily
- Assertion scope: 不存在的任务返回 `NOT_FOUND`；存在但无权查看的任务返回 `FORBIDDEN`，两者 code 不同，且无权限文案不含任务内容。HTTP 层分别断言 404/403。
- Coverage note: 服务层用真实 fake 仓储；HTTP 层使用 Mock 服务，只验证错误映射。

#### Scenario: 集合与详情判据一致

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskServiceTest.java::listIncludesTasksAssociatedWithSelfOrSubordinates
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskServiceTest.java::employeeSeesTaskAssociatedByHigherCreator
- Assertion scope: 对可经关联查看的任务，详情读取成功且集合总数包含该任务；对关联给同级、详情被 `FORBIDDEN` 拒绝的任务，集合不纳入且总数收窄。
- Coverage note: 只覆盖任务列表/详情和关联可见性，未覆盖所有“集合与详情”入口。

#### Scenario: 内部 AI 错误被区分

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AIReportTest/InsightServiceTest.java::invalidOutputIsNotPersisted
  - [X] pandora_server/src/com/pandora/server/tests/AIReportTest/InsightServiceTest.java::upstreamFailureIsNotDegraded
  - [X] pandora_server/src/com/pandora/server/tests/AIReportTest/ExternalModelClientTest.java::rejectsInvalidToolCalls
- Assertion scope: 外部模型返回不合格内容或不可用时抛出 `AI_UPSTREAM_FAILED`（502），不写报告、不用旧报告顶替；无效工具调用也被归入该错误族。
- Coverage note: 只验证 AI 报告相关路径；没有验证所有可能调用外部依赖的接口。

#### Scenario: 校验失败带字段

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/shared/ApiResponseTest.java::failCanCarryFieldErrors
  - [X] pandora_server/src/com/pandora/server/tests/shared/GlobalExceptionHandlerTest.java::missingAndMalformedQueryParametersIdentifyTheirField
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskApiTest.java::validationFamily
- Assertion scope: 失败响应对象的 `fields` 携带具体字段名与说明；参数绑定失败和业务校验失败都返回 `VALIDATION_FAILED` 并定位字段。
- Coverage note: 抽查参数绑定和任务创建，未遍历所有业务 DTO 的字段级错误。

### Requirement: 请求判定按字段格式、基准资格、引用存在性排序

#### Scenario: 字段格式先于授权

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationRecordCommandsTest.java::namesAndMissingDepartmentValidateBeforePermissionOrLookup
- Assertion scope: 无创建资格的员工提交空部门名或缺所属部门的团队请求，先返回VALIDATION_FAILED，组织仓储和人事命令零交互。


#### Scenario: 基准资格先于引用存在性

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::baseNoPermissionReadsNothing
  - [X] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::teamBaseNoPermissionReadsNothing
- Assertion scope: 员工或团队长无部门分配资格、员工无团队分配/移除资格时拒绝；用户、部门、团队、门闩及修正端口均零交互。
- Coverage note: 上述输入使用已存在目标，验证资格拒绝发生在读取之前；不存在目标的相同请求未单列。


#### Scenario: 无目标依赖授权后的引用校验

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::organizationAuthorizationMissingTargets
- Assertion scope: 管理员引用不存在用户、部门或团队时返回NOT_FOUND，人员原归属保持且不调用修正。
- Coverage note: 目标存在但职位/归属不符的组合另由各组织命令用例覆盖，此处只映射引用缺失。


### Requirement: 目标依赖授权只窄读且不借不存在放行

#### Scenario: 无基准资格不读目标

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::teamBaseNoPermissionReadsNothing
- Assertion scope: 员工分配或移除团队成员时返回403，用户、部门、团队、门闩及修正均零交互。
- Coverage note: 输入使用已存在目标；不存在目标的相同请求未单列。


#### Scenario: 目标依赖授权无法建立

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationRecordCommandsTest.java::missingWriteTargetsDistinguishGlobalAndScopedActors
- Assertion scope: 管理员修改不存在部门得到NOT_FOUND；改为依赖部门范围的部门老总则为FORBIDDEN。


#### Scenario: 目标存在但负责人不符

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::organizationAuthorizationDepartmentHeadOwnScope
  - [X] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::organizationAuthorizationTeamLeadOwnAndForeign
  - [X] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationRecordCommandsTest.java::teamLeadRenamesOwnTeamButCannotRenameForeignTeamOrAppoint
- Assertion scope: 部门老总分配到外部部门、团队长分配到外部团队或修改他人负责团队均拒绝，原人员归属与团队名保持。


### Requirement: 身份校验、权限判定与事务在服务层完成

#### Scenario: 控制器不判权限

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskApiTest.java::controllerHandsTheActorToTheService
  - [ ] openspec/changes/refactor-service-c-task/test-plan.md#Agent 完成检查
  - [X] scripts/ci/tests/test_backend_structure.py::BackendStructureTest.test_controllers_do_not_import_repositories
- Assertion scope: 任务控制器把共享认证边界解析出的操作者原样交给服务层，不自行决定资源权限；现有静态检查禁止控制器导入仓储，领域实现调用边界在搬迁时逐项核对。
- Coverage note: 控制器调用PermissionService.currentActor完成共享服务身份接入，任务服务接收UserFact；原用例核对操作者转发。各控制器权限分支按C分工的Agent检查逐项核对。

#### Scenario: 事务在门面

- Test/check:
  - [X] scripts/ci/tests/test_backend_structure.py::BackendStructureTest.test_transactions_are_not_declared_in_controllers
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskMutationAtomicityMysqlTest.java::rejudgeFailureRollsBackContentAndAudit
- Assertion scope: 控制器不声明事务；任务内容更新与失败审计在服务方法事务内整体回滚或独立提交，验证事务边界确实落在服务层。
- Coverage note: 结构检查不逐个公开方法断言注解位置；行为测试只覆盖任务变更，且需要 MySQL。

#### Scenario: 服务层不重复散列

- Test/check:
  - [X] scripts/ci/tests/test_backend_structure.py::BackendStructureTest.test_password_hashing_has_a_single_repository_entry
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/PasswordContractTest.java::rewritingDoesNotDoubleHash
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/UserServiceTest.java::changeOwnPasswordRevokesAllSessions
- Assertion scope: 主源码中只有 `repositories/UserRepository.java` 使用 BCrypt；重写口令后仍只有一个散列层，新口令可校验、旧口令失效；本人改密走服务层入口并撤销会话。
- Coverage note: 静态检查限制散列入口，契约用例使用内存仓储；未在真实 MySQL 上验证所有改密/重置路径。

### Requirement: 不支持的请求媒体类型返回统一失败

#### Scenario: 非 JSON 请求体在评论接口被拒绝

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/SecurityTest/SecuritySqlInjectionTest.java::sql13MalformedRequests
  - [X] pandora_server/src/com/pandora/server/tests/SecurityTest/SecuritySqlInjectionTest.java::sql13WrongContentTypeStructured400
- Assertion scope: 现有 SQL-13 用例的畸形 JSON 循环断言状态 400/415 且无 SQL 细节；`text/plain` 请求只断言状态在 400/415（未断言无 SQL/堆栈细节、`data=null` 或 `fields.contentType`）；未知字段断言状态 200/400 且无 SQL 细节并清理临时评论；重复键断言 200/400；201 字符任务名返回 400；70000 字符评论断言状态 200/400/413 并清理临时评论；最后断言 task/comment/customer 行数恢复基线。规划中的 `sql13WrongContentTypeStructured400` 将精确断言真实 `POST /api/comments` 的 `text/plain` 请求返回 HTTP 400、`success=false`、`data=null`、`error.code=VALIDATION_FAILED`、`error.fields.contentType` 存在，响应不含异常类名、堆栈或 SQL 细节，评论行数不变。
- Coverage note: `sql13WrongContentTypeStructured400` 已实现并核对精确 400、`success=false`、`data=null`、`fields.contentType`、无异常/堆栈/SQL 细节及评论行数不变断言。70000 字符长评论走既有 `LONGTEXT` 存储（已有 `AnnotationMysqlTest::commentContentAcceptsFivePointLengths` 覆盖 500000/999999/1000000 长度写入读回），本变更不修改数据库列。

#### Scenario: 全局媒体类型异常处理器返回统一结构

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/shared/GlobalExceptionHandlerTest.java::unsupportedMediaTypeReturnsStructured400
- Assertion scope: 规划中的 Web 切片测试对 `ExceptionProbeController` 的 `POST /test/body` 提交 `Content-Type: text/plain`，断言 HTTP 400、`success=false`、`data` 为 null、`error.code=VALIDATION_FAILED`、`error.fields.contentType` 存在，且响应文本不包含 `HttpMediaTypeNotSupportedException`、`java.lang.`、`Exception` 堆栈痕迹、`SQL` 或 `ExceptionProbeController.INTERNAL_SECRET`（探针敏感常量）。
- Coverage note: 该测试方法已实现并核对实际断言与勾选；`ExceptionProbeController` 与 `GlobalExceptionHandlerTest` 复用相同 `@WebMvcTest` 探针。
