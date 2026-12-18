# standard--backend-api-contract Test Plan

Spec: [spec.md](spec.md)

## Current Mapping

### Requirement: 契约导出

#### Scenario: 导出契约

- Test/check:
  - [X] `python scripts/ci/run_checks.py contract`
  - [X] scripts/ci/tests/test_contract.py::ContractTest.test_integrated_contract_keeps_tag_and_avatar_surfaces
  - [X] scripts/ci/tests/test_contract.py::ContractTest.test_invalid_contract
- Assertion scope: CI 入口构建服务端、在独立测试库上启动实例、拉取 `/v3/api-docs`，校验文档为 OpenAPI 3 且有 `paths`，再比较两份已提交快照；快照相等且代表性接口与字段存在；非法文档形状被拒绝。
- Coverage note: 完整导出依赖 MySQL；映射只确认命令存在与断言范围，不记录运行结果。没有逐端点断言“全部已实现接口都出现在文档中”，只能由 springdoc 从全部控制器派生来保证。

#### Scenario: 契约变更可见

- Test/check:
  - [X] scripts/ci/tests/test_contract.py::ContractTest.test_real_contract_drift_rejected
  - [X] scripts/ci/tests/test_contract.py::ContractTest.test_contract_snapshots_are_tracked
- Assertion scope: 契约比较对新增路径报 `Contract drift`；两份快照都由 Git 跟踪，接口变更会落在可评审的文件差异里。
- Coverage note: 漂移用例使用内存文档，不是实际 Git diff；无法证明所有接口变更都会被开发者提交到快照。

#### Scenario: 契约与服务端实现同源

- Test/check:
  - [X] `python scripts/ci/run_checks.py contract`
  - [X] scripts/ci/tests/test_contract.py::ContractTest.test_integrated_contract_keeps_tag_and_avatar_surfaces
- Assertion scope: 导出命令从运行中的服务端读取 springdoc 文档，再与提交快照比较；服务端与客户端两份快照逐字段相等，客户端输入来自服务端导出而非手写第二份定义。
- Coverage note: 快照相等只证明两份文件一致；没有测试断言 springdoc 覆盖了所有控制器映射。

#### Scenario: 端点与字段细节不重复维护

- Test/check:
  - [X] `manual spec review: spec.md keeps shared conventions/examples, not an endpoint or field inventory`
- Assertion scope: `spec.md` 正文与 Scenario 只保留资源路径、分页、时刻等共同约定及示例，未列端点清单、请求参数表或响应字段表；CodeArts 关联表只列覆盖范围，不构成端点/字段清单。具体端点、参数和字段以提交的 OpenAPI 为准。
- Coverage note: 这是人工文档职责边界检查，不能替代代码测试；不验证 OpenAPI 是否覆盖全部实现，后者由契约导出/漂移用例负责。

### Requirement: 对外集合资源路径使用英文复数

#### Scenario: 集合资源使用复数

- Test/check:
  - [X] scripts/ci/tests/test_contract.py::ContractTest.test_collection_and_non_collection_paths_keep_their_names
- Assertion scope: 快照中存在 `/api/tasks`、`/api/teams`、`/api/teams/{teamId}/members`、`/api/users`、`/api/departments`、`/api/tags`、`/api/comments`、`/api/notifications` 等代表性集合路径。
- Coverage note: 只检查代表性路径，未对所有集合端点做通用复数解析；新端点仍可能漏检。

#### Scenario: 非集合端点不套复数

- Test/check:
  - [X] scripts/ci/tests/test_contract.py::ContractTest.test_collection_and_non_collection_paths_keep_their_names
- Assertion scope: 快照中 `/api/departments/count`、`/api/goals/count`、`/api/teams/count`、`/api/users/active-count`、`/api/tasks/completion-rate`、`/api/notifications/unread-count` 等动作/计数/派生路径保持现有形状。
- Coverage note: 代表性清单，不证明所有非集合端点都未被改名。

#### Scenario: 既有路径不批量重命名

- Test/check:
  - [X] scripts/ci/tests/test_contract.py::ContractTest.test_collection_and_non_collection_paths_keep_their_names
- Assertion scope: 上述既有代表性路径仍出现在当前快照中，可作为后续批量重命名的回归拦截。
- Coverage note: 只锁定当前快照中的代表路径，不能回看历史是否发生过批量重命名，也不覆盖未列入清单的路径。

### Requirement: 分页读取使用统一参数与结果

#### Scenario: 省略分页参数

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/OrganizationBusinessIntegrationTest.java::paginationBoundariesAndStableTraversal
  - [X] scripts/ci/tests/test_contract.py::ContractTest.test_paginated_operations_use_shared_defaults_and_result_shape
- Assertion scope: 实际 HTTP 读取 `/api/departments` 未带分页参数时返回 `page=0`、`size=20`；快照中全部 17 个带 `page`/`size` 的操作都声明默认 0/20。
- Coverage note: HTTP 用例只覆盖 departments；契约用例只验证声明，不验证每个端点运行时的默认值。集成测试需要 MySQL。

#### Scenario: 合法页大小边界

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/OrganizationBusinessIntegrationTest.java::paginationBoundariesAndStableTraversal
- Assertion scope: `/api/departments` 与 `/api/teams` 使用 `size=1` 和 `size=100` 时成功，并在同一用例中验证 `size=0`、`size=101`、`page=-1` 被拒绝。
- Coverage note: 只覆盖 departments/teams 两个端点；其他分页端点未逐一跑到边界值。

#### Scenario: 分页结果字段

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/OrganizationBusinessIntegrationTest.java::paginationBoundariesAndStableTraversal
  - [X] scripts/ci/tests/test_contract.py::ContractTest.test_paginated_operations_use_shared_defaults_and_result_shape
  - [X] pandora_server/src/com/pandora/server/tests/DepartmentTest/DepartmentControllerTest.java::emptyCollectionIsSuccess
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserTest/TaskUserApiTest.java::candidatesCarryPagingContract
- Assertion scope: 实际响应含 `items`、`page`、`total`、`last`，并遍历三页检查不重不漏；契约中全部 `PageResult*` schema 恰有 `items/page/size/total/last` 五个字段；空集合返回成功的空 `items`；候选任务响应验证 `last` 与 `total`。
- Coverage note: 没有对每个分页端点逐一断言五个字段；空 `items` 只在 departments 控制器用例中断言。

#### Scenario: 非分页读取不新增分页

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/DailyItemTest/DailyItemOpenApiContractTest.java::snapshotsContainDailyItemEndpoints
- Assertion scope: 每日事项集合读取的 OpenAPI 参数不含 `page`/`size`，且凭据与范围参数保持既有形状。
- Coverage note: 只以每日事项作为非分页读取的代表；未穷举 top10、单对象、汇总和完整关系集合。

### Requirement: 时刻使用显式偏移输入与 UTC Z 毫秒输出

#### Scenario: 带偏移输入归一为 UTC

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/shared/TimeZoneProtocolTest.java::apiInstantRequiresOffsetAndMillis
  - [X] pandora_server/src/com/pandora/server/tests/DailyItemTest/DailyItemApiTest.java::createAcceptsAndReturnsEndTime
- Assertion scope: `+08:00` 输入被解析为同一 UTC 瞬时；每日事项 HTTP 创建接收 `+08:00` 输入并在响应中输出 `2026-11-05T09:45:00.000Z`。
- Coverage note: HTTP 用例只覆盖每日事项创建，其他写接口未逐一验证偏移归一。

#### Scenario: 缺少偏移被拒绝

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/shared/TimeZoneProtocolTest.java::apiInstantRequiresOffsetAndMillis
  - [X] pandora_server/src/com/pandora/server/tests/DailyItemTest/DailyItemApiTest.java::createRejectsTimeWithoutOffsetOrExcessPrecision
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskApiTest.java::offsetlessBodyTimeIsRejected
- Assertion scope: 无偏移的 ISO 本地时间返回 `VALIDATION_FAILED` 并定位字段；单元测试还覆盖偏移超出允许范围、无冒号偏移等格式。
- Coverage note: 字段定位在 HTTP 用例中为请求体级 `body`，未逐一验证每个具体时刻字段名。

#### Scenario: 响应统一为 UTC 毫秒

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/shared/TimeZoneProtocolTest.java::outputHasFixedMillis
  - [X] pandora_server/src/com/pandora/server/tests/DailyItemTest/DailyItemApiTest.java::createReturnsMinimalShape
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskApiTest.java::successUsesUnifiedEnvelope
- Assertion scope: 格式化函数固定输出 `Z` 和 3 位小数；每日事项响应输出 `.123Z`；任务创建响应输出 `.000Z`。
- Coverage note: 只抽查两个业务接口和一个格式化入口，未遍历所有绝对时刻响应字段。

#### Scenario: 日期字段不转时刻

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/JournalTest/JournalControllerTest.java::subordinateListCarriesAuthorFacts
  - [X] pandora_server/src/com/pandora/server/tests/HolidayCalendarTest/HolidayCalendarApiTest.java::rangeIsLeftClosedRightOpenAndCarriesKnownKinds
- Assertion scope: 日志日期输出为 `2026-10-20`，节假日日期输出为 `2026-09-30` 等纯 `YYYY-MM-DD` 字符串，没有附加时间或偏移。
- Coverage note: 只覆盖日志列表和节假日两个响应，未检查所有日期字段。

#### Scenario: 超过毫秒精度被拒绝

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/shared/TimeZoneProtocolTest.java::apiInstantRequiresOffsetAndMillis
  - [X] pandora_server/src/com/pandora/server/tests/DailyItemTest/DailyItemApiTest.java::createRejectsTimeWithoutOffsetOrExcessPrecision
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskApiTest.java::bodyNanosTextIsRejected
- Assertion scope: `.1234`、`.123000` 等超过 3 位小数秒的输入返回 `VALIDATION_FAILED`，没有被静默截断。
- Coverage note: 覆盖请求体路径；查询参数路径由 `TaskApiTest.queryNanosTextIsRejected` 另行覆盖，但未列出为独立行。

### Requirement: 两端由契约生成 API 客户端

#### Scenario: 生成客户端

- Test/check:
  - [X] `python scripts/ci/run_checks.py contract`
  - [X] pandora_server/src/com/pandora/server/tests/DailyItemTest/DailyItemOpenApiContractTest.java::generatedDailyItemRangeUsesRequiredStrings
  - [X] scripts/ci/tests/test_contract.py::ContractTest.test_both_entrypoints_use_the_shared_generated_boundary
- Assertion scope: 契约检查运行 `scripts/generate-clients.sh`，确认生成目录至少有一个 Dart 文件并执行 `flutter analyze`；生成的每日事项范围方法保留必填字符串参数；员工端与管理端适配层都引用同一个共享 `BackendApi` 和生成的 `Openapi` 类型。
- Coverage note: 只做了静态引用与生成物存在性检查，没有逐个验证两端所有调用都来自生成客户端。

#### Scenario: 契约更新后未重新生成

- Test/check:
  - [X] `python scripts/ci/run_checks.py contract`
- Assertion scope: 契约检查在生成后执行 `git diff --exit-code -- pandora_actions/lib/core/api/generated`，并拒绝未跟踪的生成文件；过期或缺失的生成物会使任务失败。
- Coverage note: 没有单元测试构造“契约更新但未重新生成”的仓库差异；该结论来自检查命令的实现与 CI 接线。

#### Scenario: 生成产物可重新生成

- Test/check:
  - [X] `manual check: delete pandora_actions/lib/core/api/generated/**, rerun scripts/generate-clients.sh, and compare the generated output`
  - [X] scripts/ci/tests/test_generate_clients.py::GenerateClientsTest.test_copies_generated_analysis_options_into_empty_output_dir
  - [X] scripts/ci/tests/test_generate_clients.py::GenerateClientsTest.test_missing_generated_analysis_options_template_fails_without_side_effects
  - [X] scripts/ci/tests/test_generate_clients.py::GenerateClientsTest.test_analysis_options_copy_failure_is_not_success
  - [X] scripts/ci/tests/test_generate_clients.py::GeneratedAnalysisOptionsTemplateTest.test_template_matches_checked_in_generated_analysis_options
  - [X] scripts/ci/tests/test_generate_clients.py::GeneratedAnalysisOptionsTemplateTest.test_template_keeps_expected_analysis_rules
  - [X] scripts/ci/tests/test_client_artifact.py::ClientArtifactTest.test_generated_analysis_options_template_is_a_recorded_input
- Assertion scope: `scripts/generate-clients.sh` 从 `pandora_actions/tool/templates/generated_analysis_options.yaml` 复制分析配置，因此删除 `pandora_actions/lib/core/api/generated/**` 的全部 8 个已跟踪文件后重新运行标准生成，可重建 7 个 Dart 文件与 `analysis_options.yaml`；8 个文件按 Git blob 与 HEAD 一致，未跟踪生成文件为 0。模板缺失时脚本在调用 Flutter/Dart 和同步契约前以非零码退出；复制后目标不是普通文件时脚本同样非零退出。模板保留 `unused_import: ignore` 与工程级 include，且已纳入 `client_artifact.py` 的生成输入指纹。
- Coverage note: 本次实测环境为 Windows 11 + Flutter 3.47.5 + Dart 3.13.4；本机未开启 Developer Mode，按脚本提示临时关闭 Windows/Linux 桌面支持以绕过插件 symlink，生成后恢复。已在隔离工作树实际删除/重建并用 Git blob 排除 CRLF/LF 差异；未在 Linux CI 重跑完整重建，也未遍历其他 Flutter/生成器版本。

### Requirement: 契约链路纳入持续集成

#### Scenario: 链路失败阻断构建

- Test/check:
  - [X] scripts/ci/tests/test_contract.py::ContractTest.test_invalid_contract
  - [X] scripts/ci/tests/test_generate_clients.py::GenerateClientsTest.test_pub_get_failure_stops_before_dart_build
  - [X] `.github/workflows/ci.yml` contract job + quality-gate
- Assertion scope: 非法 OpenAPI 文档被拒绝；依赖解析失败时生成脚本在调用 Dart 生成器前非零退出；CI 的 `contract` 作业运行 `run_checks.py contract`，`quality-gate` 要求该作业成功。
- Coverage note: 单元用例验证失败路径，工作流文件说明阻断关系；没有在 CI 上实际触发一次失败运行。

#### Scenario: 骨架期链路完整

- Test/check:
  - [X] `python scripts/ci/run_checks.py contract-skeleton`
  - [X] scripts/ci/tests/test_contract_skeleton.py::HealthOnlyContractFixtureTest.test_fixture_tracks_server_toolchain
  - [X] scripts/ci/tests/test_contract_skeleton.py::HealthOnlyContractFixtureTest.test_fixture_has_no_business_controllers
  - [X] scripts/ci/tests/test_contract_skeleton.py::HealthOnlyContractFixtureTest.test_fixture_is_wired_into_ci
  - [X] scripts/ci/tests/test_contract_skeleton.py::SkeletonContractTest.test_rejects_business_paths
- Assertion scope: `contract-skeleton` 用真实 Spring Boot fixture 启动仅有 actuator health 的服务端，经与 `contract` 检查相同的 `check_contract.export` HTTP 路径拉取 `/v3/api-docs`，确认 OpenAPI 3、`info.title` 为 `Pandora Actions API` 且 `paths` 为空；把该契约写入临时仓库根后原样执行 `scripts/generate-clients.sh`（真实 Flutter/Dart、生产 `pubspec`/`build.yaml`、仓库已提交的生成目录分析配置），生成 `openapi.swagger.dart`（含 `Openapi` Chopper 服务）、`openapi.swagger.chopper.dart`、`client_index.dart`、`client_mapping.dart`、`openapi.metadata.swagger.dart` 五个 Dart 文件，`flutter analyze --no-pub` 通过，且临时客户端 `openapi/openapi.json` 与导出契约内容一致。静态用例还锁定 fixture 的 Spring Boot/springdoc 版本与主服务端 pom 一致、fixture 无业务控制器、服务端配置只暴露 health、命令与 CI 作业/quality-gate 已接线。
- Coverage note: fixture 只保留 actuator health，OpenAPI 故意没有业务 path，与历史骨架的 `paths: {}` 一致；它验证空/骨架契约下导出与生成不跳过、不降级。完整端点契约、快照漂移和生产生成物仍由 `python scripts/ci/run_checks.py contract` 覆盖；本检查不启动 MySQL、不比较生产契约快照，也不替代两端全部调用点的静态引用检查。

#### Scenario: 契约漂移被检出

- Test/check:
  - [X] scripts/ci/tests/test_contract.py::ContractTest.test_real_contract_drift_rejected
  - [X] `python scripts/ci/run_checks.py contract`
- Assertion scope: 新增路径使快照比较报 `Contract drift`；CI 入口对实际导出的完整文档执行同一比较，漂移时非零退出。
- Coverage note: 漂移用例是内存文档；实际导出依赖 MySQL，该用例不覆盖真实导出运行。

### Requirement: 生成工具链保持 SDK 一致

#### Scenario: PATH 中有另一份 Dart

- Test/check:
  - [X] scripts/ci/tests/test_generate_clients.py::GenerateClientsTest.test_uses_same_sdk_dart_and_ignores_path_decoy
  - [X] scripts/ci/tests/test_generate_clients.py::GenerateClientsTest.test_sdk_path_with_spaces
  - [X] scripts/ci/tests/test_generate_clients.py::GenerateClientsTest.test_symlinked_flutter_path_uses_real_sdk_dart
- Assertion scope: 隔离 SDK 替身中，脚本只调用所选 Flutter SDK 的 Dart，忽略 PATH 中的诱饵；SDK 路径含空格或经目录链接进入时仍解析到同一 SDK，并以 `--enforce-lockfile` 解析依赖。
- Coverage note: 使用替身 SDK 验证脚本决策，不是实际 Flutter 安装；未验证所有 Windows shim 组合。

#### Scenario: 缺少配对 Dart

- Test/check:
  - [X] scripts/ci/tests/test_generate_clients.py::GenerateClientsTest.test_missing_paired_dart_fails_without_path_fallback
- Assertion scope: 所选 Flutter SDK 中没有可运行 Dart 时脚本非零退出，错误信息包含 Dart 与 PATH，且不调用生成工具、不复制契约到客户端工程。

### Requirement: 分页偏移溢出不得导致服务端错误

#### Scenario: 任务列表超大页码被拒绝

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/SecurityTest/SecuritySqlInjectionTest.java::sql12PaginationNumberAndDate
  - [X] pandora_server/src/com/pandora/server/tests/SecurityTest/SecuritySqlInjectionTest.java::sql12OversizedTaskPageRejected
  - [X] pandora_server/src/com/pandora/server/tests/shared/CoreInputPartitionTest.java::pagingOffsetOverflowRejected
- Assertion scope: 现有 SQL-12 循环已向 `GET /api/tasks?page=2147483647`（默认 size=20）发送请求，断言状态在 200–499、调用 `assertNoSqlDetails`（响应不含 `sqlexception`/`select `/` from `/`exception`/`stacktrace` 等 SQL、异常或堆栈痕迹）且最终任务/客户/日志行数不变；规划中的 `sql12OversizedTaskPageRejected` 将精确断言 `GET /api/tasks?page=2147483647&size=20` 返回 HTTP 400、`success=false`、`data=null`、`error.code=VALIDATION_FAILED`、`error.fields.page` 非空、响应无堆栈/SQL 细节且任务表行数与既有任务字段不变；规划中的 `pagingOffsetOverflowRejected` 将断言共享偏移校验对 `(long) page * size > Integer.MAX_VALUE` 抛出 `VALIDATION_FAILED`（字段 page）并放行合法边界。
- Coverage note: 上述 3 个方法均已实现并核对实际断言与勾选：`sql12OversizedTaskPageRejected` 已按 scope 断言精确 400、错误码、`fields.page`、无堆栈/SQL 细节且任务行数与既有任务字段不变；`pagingOffsetOverflowRejected` 覆盖共享偏移校验及边界。管理员/列表入口在分页校验前按既有顺序做权限/组织事实检查，校验点位于发起分页查询前；该 HTTP 测试无法直接观测仓储是否被调用，内部调用时序未由该测试单独断言。

#### Scenario: 页码与页大小乘积溢出被拒绝

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/SecurityTest/SecuritySqlInjectionTest.java::sql12PaginationNumberAndDate
  - [X] pandora_server/src/com/pandora/server/tests/SecurityTest/SecuritySqlInjectionTest.java::sql12OversizedTaskPageRejected
- Assertion scope: 现有 SQL-12 对 `page=2147483647&size=2147483647` 断言状态在 200/400、响应文本长度小于 20000 且任务/客户/日志行数不变；规划中的 `sql12OversizedTaskPageRejected` 将断言同一请求返回 HTTP 400、`success=false`、`data=null`、`error.code=VALIDATION_FAILED`、`error.fields.page` 非空、响应无堆栈/SQL 细节且任务数据不变。
- Coverage note: `sql12OversizedTaskPageRejected` 已实现并核对精确 400、`success=false`、`data=null`、`fields.page`、`assertNoSqlDetails` 与任务字段不变断言；该 HTTP 测试无法直接观测内部仓储调用时序，时序要求未由该测试单独断言。

#### Scenario: 其余整型分页入口拒绝溢出偏移

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/DepartmentTest/DepartmentServiceTest.java::readDepartmentsRejectsOverflowingOffsetBeforeQuery
  - [X] pandora_server/src/com/pandora/server/tests/TeamTest/TeamServiceTest.java::readTeamsRejectsOverflowingOffsetBeforeQuery
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserTest/TaskUserServiceTest.java::candidateTasksRejectsOverflowingOffsetBeforeQuery
  - [X] pandora_server/src/com/pandora/server/tests/DepartmentTest/OrganizationArchiveReadServiceTest.java::oversizedPageRejected
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/UserControllerTest.java::oversizedPageRejected
  - [X] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractHttpTest.java::oversizedPageRejected
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskClosedLifecycleSqliteTest.java::oversizedArchivedPageRejected
  - [X] pandora_server/src/com/pandora/server/tests/TaskHistoryTest/TaskHistoryMysqlTest.java::oversizedTaskHistoryPageRejected
- Assertion scope: 规划测试分别覆盖：`DepartmentServiceTest` 对 `readDepartments(null, 2147483647, 20)` 断言抛出 `VALIDATION_FAILED` 且 `fields.page` 存在、`verifyNoInteractions(departmentRepository)`；`TeamServiceTest` 对 `readTeams(null, 2147483647, 20)` 断言抛出 `VALIDATION_FAILED` 且 `fields.page` 存在、`verifyNoInteractions(teamRepository)`；`TaskUserServiceTest` 对 `candidateTasks(员工, 2147483647, 20)` 断言抛出 `VALIDATION_FAILED` 且 `fields.page` 存在，并通过候选分页仓储的 spy/调用计数替身断言分页查询未被调用；`OrganizationArchiveReadServiceTest` 对管理员调用 `departments/teams` 溢出分页断言抛出 `VALIDATION_FAILED` 且 `fields.page` 存在、`verifyNoInteractions` 两仓储；`UserControllerTest` 通过生产 `UserOperations` + 内存存储断言 `GET /api/users?page=2147483647&size=20` 返回 HTTP 400、`error.code=VALIDATION_FAILED`、`error.fields.page` 存在、响应不含 `Exception`/`stacktrace`/SQL 细节且原用户数据不变；`EmployeeContractHttpTest` 断言合同列表溢出分页返回 HTTP 400、`error.code=VALIDATION_FAILED`、`error.fields.page` 存在、响应不含异常类名/堆栈/SQL 细节且合同行不变；`TaskClosedLifecycleSqliteTest` 断言归档任务列表溢出分页抛出 `VALIDATION_FAILED`/`fields.page` 且归档任务数据不变；`TaskHistoryMysqlTest` 对 `tasks/archivedTasks` 溢出分页断言抛出 `VALIDATION_FAILED`/`fields.page` 且任务/归档数据不变。
- Coverage note: 全部 8 个方法均已实现并核对实际断言与勾选。未调用分页仓储的时序由 Department/Team/TaskUser/OrganizationArchive 的 mock/调用计数替身服务测试直接断言；UserController、EmployeeContract、TaskClosedLifecycle、TaskHistory 等真实/集成测试直接断言返回失败与数据不变，内部调用顺序不直接可观测，时序覆盖依赖前述服务测试与实现中共享 helper 的接入。无堆栈/SQL 细节仅能由 UserControllerTest 与 EmployeeContractHttpTest 的 HTTP 响应断言覆盖，Department/Team/TaskUser/OrganizationArchive/TaskClosedLifecycle/TaskHistory 等服务层测试仅断言异常 code/fields 与数据不变，不涉及 HTTP 响应；`Department`/`Team` 的 `@WebMvcTest` 控制器切片测试不作为偏移校验覆盖证据（其服务为 mock）。

#### Scenario: 既有越界空分页端点保持成功响应

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/CustomerLiaisonTest/CustomerLiaisonHttpTest.java::emptyAndBeyondLastPage
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/TaskNotificationInboxContractTest.java::pageWithMaxIntPageUsesLongOffsetAndKeepsLastTrue
- Assertion scope: `emptyAndBeyondLastPage` 断言客户对接 `/api/customers/{id}/liaisons` 在 `page=Integer.MAX_VALUE&size=20` 时返回 HTTP 200、原 `total=3`、空 `items`、回显 page/size 且 `last=true`；`pageWithMaxIntPageUsesLongOffsetAndKeepsLastTrue` 直接调用通知服务 `service.page(2L, Integer.MAX_VALUE, 100)`，断言 `total=1`、`items` 为空且 `last=true`（该用例为服务层测试，不经 HTTP 参数解析）。
- Coverage note: 日志、目标等其他既有短路路径由既有主测试持续覆盖；本变更不修改这些端点的拒绝校验语义，只在其短路条件中新增 `offset > Integer.MAX_VALUE` 安全分支，不改变正常总数下的响应。

#### Scenario: 短路分页端点在超大总数下仍安全空分页

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AdminAuditLogTest/AuditLogPagingBoundaryTest.java::overflowingOffsetWithHugeTotalSkipsQuery
  - [X] pandora_server/src/com/pandora/server/tests/JournalTest/JournalReaderBoundaryTest.java::overflowingOffsetWithHugeTotalSkipsQuery
  - [X] pandora_server/src/com/pandora/server/tests/TagTest/TagServiceTest.java::overflowingOffsetWithHugeTotalSkipsQuery
  - [X] pandora_server/src/com/pandora/server/tests/CommentTest/CommentPagingOverflowTest.java::overflowingOffsetWithHugeTotalSkipsQuery
- Assertion scope: 规划测试分别 mock 仓储返回 `total > (long)(page + 1) * size` 且 `total > Integer.MAX_VALUE` 的值（例如 `page=30_000_000,size=100,total=4_000_000_000L`，确保常规 `(page+1)*size >= total` 会得到 `last=false`），调用相应分页方法（审计日志 `page=30_000_000,size=100`、日志 `page/recent/subordinates`、标签、评论），断言返回成功空 `PageResult`（`items` 为空且显式 `last=true`）、`total` 保持模拟值、不抛出 `ArithmeticException`/500，且仓储的整型偏移分页方法（`page`/`pageSubordinates`/`tags.page`/`comments.page` 等）从未被调用。
- Coverage note: 上述 4 个方法均已实现并核对实际断言与勾选。其余短路服务 `CustomerLiaisonService`、`CustomerOperations`、`CustomerTaskOperations`、`CustomerUserService`、`GoalService`、`NotificationOperations` 也接入同一 `offset > Integer.MAX_VALUE` 短路判断，但本计划未逐服务为它们构造 `total` 超过 2.1e9 的 mock 测试，这是明确保留的边界测试缺口；它们既有正常总数与越界空分页测试保持并通过（复用 Jenkins #158 成功结果），共享判断接线已核对。

## standard--backend-server-foundation
