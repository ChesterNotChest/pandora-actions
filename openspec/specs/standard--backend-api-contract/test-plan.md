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
  - [ ] `manual spec review: spec.md keeps shared conventions/examples, not an endpoint or field inventory`
- Assertion scope: 人工核对规格正文只保留路径与分页的共同约定及示例，具体端点、参数和字段以 OpenAPI 为准。
- Coverage note: 没有自动化检查；这是文档职责边界，不能用代码测试代替。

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
  - [X] pandora_server/src/com/pandora/server/tests/DepartmentControllerTest.java::emptyCollectionIsSuccess
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserApiTest.java::candidatesCarryPagingContract
- Assertion scope: 实际响应含 `items`、`page`、`total`、`last`，并遍历三页检查不重不漏；契约中全部 `PageResult*` schema 恰有 `items/page/size/total/last` 五个字段；空集合返回成功的空 `items`；候选任务响应验证 `last` 与 `total`。
- Coverage note: 没有对每个分页端点逐一断言五个字段；空 `items` 只在 departments 控制器用例中断言。

#### Scenario: 非分页读取不新增分页

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/DailyItemOpenApiContractTest.java::snapshotsContainDailyItemEndpoints
- Assertion scope: 每日事项集合读取的 OpenAPI 参数不含 `page`/`size`，且凭据与范围参数保持既有形状。
- Coverage note: 只以每日事项作为非分页读取的代表；未穷举 top10、单对象、汇总和完整关系集合。

### Requirement: 时刻使用显式偏移输入与 UTC Z 毫秒输出

#### Scenario: 带偏移输入归一为 UTC

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TimeZoneProtocolTest.java::apiInstantRequiresOffsetAndMillis
  - [X] pandora_server/src/com/pandora/server/tests/DailyItemApiTest.java::createAcceptsAndReturnsEndTime
- Assertion scope: `+08:00` 输入被解析为同一 UTC 瞬时；每日事项 HTTP 创建接收 `+08:00` 输入并在响应中输出 `2026-11-05T09:45:00.000Z`。
- Coverage note: HTTP 用例只覆盖每日事项创建，其他写接口未逐一验证偏移归一。

#### Scenario: 缺少偏移被拒绝

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TimeZoneProtocolTest.java::apiInstantRequiresOffsetAndMillis
  - [X] pandora_server/src/com/pandora/server/tests/DailyItemApiTest.java::createRejectsTimeWithoutOffsetOrExcessPrecision
  - [X] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::offsetlessBodyTimeIsRejected
- Assertion scope: 无偏移的 ISO 本地时间返回 `VALIDATION_FAILED` 并定位字段；单元测试还覆盖偏移超出允许范围、无冒号偏移等格式。
- Coverage note: 字段定位在 HTTP 用例中为请求体级 `body`，未逐一验证每个具体时刻字段名。

#### Scenario: 响应统一为 UTC 毫秒

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TimeZoneProtocolTest.java::outputHasFixedMillis
  - [X] pandora_server/src/com/pandora/server/tests/DailyItemApiTest.java::createReturnsMinimalShape
  - [X] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::successUsesUnifiedEnvelope
- Assertion scope: 格式化函数固定输出 `Z` 和 3 位小数；每日事项响应输出 `.123Z`；任务创建响应输出 `.000Z`。
- Coverage note: 只抽查两个业务接口和一个格式化入口，未遍历所有绝对时刻响应字段。

#### Scenario: 日期字段不转时刻

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/JournalControllerTest.java::subordinateListCarriesAuthorFacts
  - [X] pandora_server/src/com/pandora/server/tests/HolidayCalendarApiTest.java::rangeIsLeftClosedRightOpenAndCarriesKnownKinds
- Assertion scope: 日志日期输出为 `2026-10-20`，节假日日期输出为 `2026-09-30` 等纯 `YYYY-MM-DD` 字符串，没有附加时间或偏移。
- Coverage note: 只覆盖日志列表和节假日两个响应，未检查所有日期字段。

#### Scenario: 超过毫秒精度被拒绝

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TimeZoneProtocolTest.java::apiInstantRequiresOffsetAndMillis
  - [X] pandora_server/src/com/pandora/server/tests/DailyItemApiTest.java::createRejectsTimeWithoutOffsetOrExcessPrecision
  - [X] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::bodyNanosTextIsRejected
- Assertion scope: `.1234`、`.123000` 等超过 3 位小数秒的输入返回 `VALIDATION_FAILED`，没有被静默截断。
- Coverage note: 覆盖请求体路径；查询参数路径由 `TaskApiTest.queryNanosTextIsRejected` 另行覆盖，但未列出为独立行。

### Requirement: 两端由契约生成 API 客户端

#### Scenario: 生成客户端

- Test/check:
  - [X] `python scripts/ci/run_checks.py contract`
  - [X] pandora_server/src/com/pandora/server/tests/DailyItemOpenApiContractTest.java::generatedDailyItemRangeUsesRequiredStrings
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
  - [ ] `manual check: delete pandora_actions/lib/core/api/generated/**, rerun scripts/generate-clients.sh, and compare the generated output`
- Assertion scope: 计划删除生成目录后重跑生成脚本，确认重新得到与契约一致的生成物，且没有只能手工维护的部分。
- Coverage note: 现有 `check_contract.py` 会重新生成并 diff，但不会先删除生成目录；删除后重建尚未自动化，也未执行。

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
  - [ ] `manual/ historical check: a server with only health endpoints still exports a valid contract and generates a client`
- Assertion scope: 计划在仅有健康检查端点的服务端上运行契约导出与客户端生成，确认链路不因端点稀少而跳过或降级。
- Coverage note: 当前仓库已不是骨架期，没有 health-only 服务端 fixture；历史骨架构建不能作为当前自动化测试证据。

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
