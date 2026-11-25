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
- Coverage note: 这是导入级静态检查，不能证明每个控制器方法都只做请求接入与响应组装，也没有验证 `services` 与 `repositories` 的完整职责边界。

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
  - [X] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::controllerHandsTheActorToTheService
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
  - [X] pandora_server/src/com/pandora/server/tests/TaskMutationAtomicityMysqlTest.java::rejudgeFailureRollsBackContentAndAudit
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
  - [X] pandora_server/src/com/pandora/server/tests/ApiResponseTest.java::okCarriesDataAndNoError
  - [X] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::successUsesUnifiedEnvelope
  - [X] pandora_server/src/com/pandora/server/tests/DepartmentControllerTest.java::listReturnsUnifiedEnvelope
- Assertion scope: 成功响应对象 `success=true`、`data` 承载载荷、`error` 为空；代表性 HTTP 接口返回 200，数据和计数位于 `data` 字段，集合响应保留分页外壳。
- Coverage note: 抽查任务与部门接口，未遍历所有成功接口。

#### Scenario: 失败响应

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/ApiResponseTest.java::failCarriesErrorAndNoData
  - [X] pandora_server/src/com/pandora/server/tests/ApiResponseTest.java::successAndFailureAreIsomorphic
  - [X] pandora_server/src/com/pandora/server/tests/GlobalExceptionHandlerTest.java::failureResponseIsIsomorphicWithSuccess
  - [X] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::notFoundFamily
  - [X] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::forbiddenFamily
  - [X] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::stateConflictFamily
  - [X] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::validationFamily
- Assertion scope: 失败响应与成功响应同构，`data` 为 null、`error` 有值且 `fields` 非 null；404/403/409/400 的代表性 HTTP 用例同时断言状态码与错误 code。
- Coverage note: 抽查四类失败，未遍历所有接口；未断言每种失败的 HTTP 响应体都不含实现细节。

### Requirement: 全局异常处理

#### Scenario: 未预期异常

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/GlobalExceptionHandlerTest.java::unexpectedExceptionIsWrappedAndSanitized
  - [X] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::unexpectedIsInternalErrorWithoutLeaks
- Assertion scope: 未预期异常返回 500、统一失败结构和 `INTERNAL_ERROR`，响应体不含内部秘密、异常消息或 `IllegalStateException` 类名。
- Coverage note: 没有断言服务端日志确实记录了完整堆栈；测试只验证对外响应被清洗。

#### Scenario: 请求参数校验失败

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/GlobalExceptionHandlerTest.java::missingAndMalformedQueryParametersIdentifyTheirField
  - [X] pandora_server/src/com/pandora/server/tests/GlobalExceptionHandlerTest.java::malformedBodyDoesNotExposeParserDetails
- Assertion scope: 缺失/类型错误的查询参数和无法解析的请求体返回 400 `VALIDATION_FAILED`，`fields` 指向具体字段，响应不包含私有输入值。
- Coverage note: 覆盖框架参数绑定与 JSON 解析失败，不代表每个业务 DTO 的校验注解都被逐字段测试。

#### Scenario: 请求的资源不存在

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::missingTaskIsNotFound
  - [X] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::notFoundFamily
  - [X] pandora_server/src/com/pandora/server/tests/DepartmentControllerTest.java::missingDepartmentIsNotFound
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
  - [X] pandora_server/src/com/pandora/server/tests/HealthEndpointDatabaseDownTest.java::databaseFailureAfterStartupReturnsServiceUnavailableAndNamesDatabase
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
  - [X] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::validationFamily
  - [X] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::missingActorIsUnauthenticated
  - [X] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::forbiddenFamily
  - [X] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::notFoundFamily
  - [X] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::stateConflictFamily
  - [X] pandora_server/src/com/pandora/server/tests/AuthServiceTest.java::accountThresholdBlocksCorrectCredentials
  - [X] pandora_server/src/com/pandora/server/tests/InsightServiceTest.java::invalidOutputIsNotPersisted
  - [X] pandora_server/src/com/pandora/server/tests/GlobalExceptionHandlerTest.java::unexpectedExceptionIsWrappedAndSanitized
- Assertion scope: 代表性用例分别断言 `VALIDATION_FAILED`(400)、`UNAUTHENTICATED`(401)、`FORBIDDEN`(403)、`NOT_FOUND`(404)、`STATE_CONFLICT`(409)、`RATE_LIMITED`(429)、`AI_UPSTREAM_FAILED`(502) 和 `INTERNAL_ERROR`(500)，且同一失败族的 code 与 HTTP 语义一致。
- Coverage note: 每个错误族用一到两个代表接口/服务验证，未逐端点遍历；`STATE_CONFLICT` 的并发来源由其他用例覆盖，未在此重复。

#### Scenario: 不存在与无权限区分

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::missingTaskIsNotFound
  - [X] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::forbiddenIsDistinctFromMissingAndLeaksNothing
  - [X] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::notFoundFamily
  - [X] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::forbiddenFamily
- Assertion scope: 不存在的任务返回 `NOT_FOUND`；存在但无权查看的任务返回 `FORBIDDEN`，两者 code 不同，且无权限文案不含任务内容。HTTP 层分别断言 404/403。
- Coverage note: 服务层用真实 fake 仓储；HTTP 层使用 Mock 服务，只验证错误映射。

#### Scenario: 集合与详情判据一致

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::listIncludesTasksAssociatedWithSelfOrSubordinates
  - [X] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::employeeSeesTaskAssociatedByHigherCreator
- Assertion scope: 对可经关联查看的任务，详情读取成功且集合总数包含该任务；对关联给同级、详情被 `FORBIDDEN` 拒绝的任务，集合不纳入且总数收窄。
- Coverage note: 只覆盖任务列表/详情和关联可见性，未覆盖所有“集合与详情”入口。

#### Scenario: 内部 AI 错误被区分

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/InsightServiceTest.java::invalidOutputIsNotPersisted
  - [X] pandora_server/src/com/pandora/server/tests/InsightServiceTest.java::upstreamFailureIsNotDegraded
  - [X] pandora_server/src/com/pandora/server/tests/ExternalModelClientTest.java::rejectsInvalidToolCalls
- Assertion scope: 外部模型返回不合格内容或不可用时抛出 `AI_UPSTREAM_FAILED`（502），不写报告、不用旧报告顶替；无效工具调用也被归入该错误族。
- Coverage note: 只验证 AI 报告相关路径；没有验证所有可能调用外部依赖的接口。

#### Scenario: 校验失败带字段

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/ApiResponseTest.java::failCanCarryFieldErrors
  - [X] pandora_server/src/com/pandora/server/tests/GlobalExceptionHandlerTest.java::missingAndMalformedQueryParametersIdentifyTheirField
  - [X] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::validationFamily
- Assertion scope: 失败响应对象的 `fields` 携带具体字段名与说明；参数绑定失败和业务校验失败都返回 `VALIDATION_FAILED` 并定位字段。
- Coverage note: 抽查参数绑定和任务创建，未遍历所有业务 DTO 的字段级错误。

### Requirement: 请求判定按字段格式、基准资格、引用存在性排序

#### Scenario: 字段格式先于授权

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::employeeMissingDepartmentGetsValidationBeforeForbidden
  - [X] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::createTeamRequiresDepartment
- Assertion scope: 无团队创建资格的员工提交缺少 `deptId` 的请求时返回 `VALIDATION_FAILED` 并指明 `deptId`，不访问团队仓储；管理员相同请求也同样先报字段错误。
- Coverage note: 只覆盖团队创建入口，未覆盖部门、团队成员关系的所有创建/维护请求。

#### Scenario: 基准资格先于引用存在性

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::employeeCreateDeniedBeforeDepartmentRead
  - [X] pandora_server/src/com/pandora/server/tests/UserDepartmentServiceTest.java::staffAddDeniedBeforeDepartmentRead
  - [X] pandora_server/src/com/pandora/server/tests/UserTeamServiceTest.java::employeeUnknownTeamIsForbidden
- Assertion scope: 员工在读取部门/团队之前就收到 `FORBIDDEN`；测试用 `verifyNoInteractions` 证明没有读取目标，也没有把结论改成 `NOT_FOUND`。
- Coverage note: 覆盖团队创建、用户—部门新增和团队成员维护三个代表入口。

#### Scenario: 无目标依赖授权后的引用校验

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::createTeamInMissingDepartmentIsRejected
  - [X] pandora_server/src/com/pandora/server/tests/DepartmentServiceTest.java::createDepartmentWithUnknownLeaderIsRejected
  - [X] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::createTeamRejectsLeaderOutsideDepartment
  - [X] pandora_server/src/com/pandora/server/tests/UserDepartmentServiceTest.java::adminAddMissingDepartmentIsNotFound
- Assertion scope: 管理员/创始人等具备无目标依赖授权时，目标不存在返回 `NOT_FOUND`；目标存在但职位或部门归属不满足返回 `VALIDATION_FAILED`；两类失败均不写入。
- Coverage note: 抽查部门、团队和用户—部门关系；未覆盖所有负责人/成员引用组合。

### Requirement: 目标依赖授权只窄读且不借不存在放行

#### Scenario: 无基准资格不读目标

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserDepartmentServiceTest.java::staffAddDeniedBeforeDepartmentRead
  - [X] pandora_server/src/com/pandora/server/tests/UserTeamServiceTest.java::employeeUnknownTeamIsForbidden
- Assertion scope: 员工在没有基准资格时收到 `FORBIDDEN`，测试验证没有读取部门/团队或写入关系，不泄露目标是否存在。
- Coverage note: 代表两个关系入口，未遍历所有目标依赖操作。

#### Scenario: 目标依赖授权无法建立

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTeamServiceTest.java::unknownTeamIsForbiddenForTargetDependent
  - [X] pandora_server/src/com/pandora/server/tests/UserDepartmentServiceTest.java::departmentHeadAddMissingDepartmentIsForbidden
  - [X] pandora_server/src/com/pandora/server/tests/DepartmentServiceTest.java::departmentHeadUpdateMissingDepartmentIsForbidden
- Assertion scope: 已具备基准资格的部门老总/团队长在目标不存在时返回 `FORBIDDEN`，不写入；缺失的负责人事实没有被解释为授权通过。
- Coverage note: 抽查团队成员、用户—部门和部门修改；未覆盖所有目标依赖授权路径。

#### Scenario: 目标存在但负责人不符

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTeamServiceTest.java::teamLeadCannotMaintainAnotherTeam
  - [X] pandora_server/src/com/pandora/server/tests/UserDepartmentServiceTest.java::departmentHeadCannotMaintainOtherDepartment
  - [X] pandora_server/src/com/pandora/server/tests/DepartmentServiceTest.java::departmentHeadCannotUpdateOthersDepartment
- Assertion scope: 目标存在但不属于操作者负责范围时返回 `FORBIDDEN`，不改写数据，也不以 `NOT_FOUND` 替代结论。
- Coverage note: 代表团队、用户—部门和部门三个入口，未覆盖所有负责人/组织范围组合。

### Requirement: 身份校验、权限判定与事务在服务层完成

#### Scenario: 控制器不判权限

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::controllerHandsTheActorToTheService
  - [ ] openspec/changes/refactor-service-c-task/test-plan.md#Agent 完成检查
  - [X] scripts/ci/tests/test_backend_structure.py::BackendStructureTest.test_controllers_do_not_import_repositories
- Assertion scope: 任务控制器把共享认证边界解析出的操作者原样交给服务层，不自行决定资源权限；控制器不导入仓储或领域 Module。
- Coverage note: 控制器仍通过 `PermissionService.currentActor` 解析身份，服务层只接收 actorId；这与“身份校验在服务层完成”的规格措辞不完全一致。测试断言的是 actor 转发和导入边界，不是所有权限分支都位于服务层。

#### Scenario: 事务在门面

- Test/check:
  - [X] scripts/ci/tests/test_backend_structure.py::BackendStructureTest.test_transactions_are_not_declared_in_controllers
  - [X] pandora_server/src/com/pandora/server/tests/TaskMutationAtomicityMysqlTest.java::rejudgeFailureRollsBackContentAndAudit
- Assertion scope: 控制器不声明事务；任务内容更新与失败审计在服务方法事务内整体回滚或独立提交，验证事务边界确实落在服务层。
- Coverage note: 结构检查不逐个公开方法断言注解位置；行为测试只覆盖任务变更，且需要 MySQL。

#### Scenario: 服务层不重复散列

- Test/check:
  - [X] scripts/ci/tests/test_backend_structure.py::BackendStructureTest.test_password_hashing_has_a_single_repository_entry
  - [X] pandora_server/src/com/pandora/server/tests/PasswordContractTest.java::rewritingDoesNotDoubleHash
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::changeOwnPasswordRevokesAllSessions
- Assertion scope: 主源码中只有 `repositories/UserRepository.java` 使用 BCrypt；重写口令后仍只有一个散列层，新口令可校验、旧口令失效；本人改密走服务层入口并撤销会话。
- Coverage note: 静态检查限制散列入口，契约用例使用内存仓储；未在真实 MySQL 上验证所有改密/重置路径。
