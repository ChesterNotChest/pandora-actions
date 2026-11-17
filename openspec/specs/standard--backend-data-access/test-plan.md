# standard--backend-data-access Test Plan

Spec: [spec.md](spec.md)

Mapping only. `[X]` 表示对应测试已核对存在；`[ ]` 表示尚无确认覆盖。勾选不代表最近一次运行结果，运行结果见测试日志与 CI。

## Current Mapping

### Requirement: MySQL 连接

#### Scenario: 建立连接池

- Test/check:
  - [X] pandora_server/src/resources/application-test.yml（`spring.datasource.hikari`：连接池大小与名称）
- Assertion scope: 测试环境通过 Hikari 连接池访问 MySQL，池参数显式配置。
- Coverage note: 这是配置证据，不是测试断言；连接池行为由集成测试运行间接验证。

#### Scenario: 数据库不可达

- Test/check:
  - [ ] 无自动化检查
- Assertion scope: 暂无。
- Coverage note: 数据库不可达时启动失败由 Flyway/JPA 抛出，但仓库没有专门的失败路径用例。

#### Scenario: 连接参数按环境区分

- Test/check:
  - [X] pandora_server/src/resources/application-test.yml（URL 使用 `${DB_HOST}`/`${DB_PORT}`/`${DB_NAME}` 等环境变量）
- Assertion scope: 测试环境与部署环境通过环境变量注入连接参数，不硬编码。
- Coverage note: 仅核对配置，未断言多环境加载结果。

### Requirement: 数据实体与通讯形状分处两个目录

#### Scenario: 目录职责单一

- Test/check:
  - [ ] 目录约定，无自动化断言
- Assertion scope: 暂无。
- Coverage note: `schema/` 与 `requests/` 的分离靠评审保证。

#### Scenario: 实体不泄露到接口层

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/DepartmentControllerTest.java::detailCarriesLeaderName
- Assertion scope: 详情响应是 `requests` 层的 DTO，字段按场景投影，直接序列化实体不会只得到这些字段。
- Coverage note: 未用反射断言实体类型不出现在响应签名中。

#### Scenario: 通讯形状与契约同源

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskOpenApiContractTest.java::snapshotsRequireAssigneeUserIds
  - [X] pandora_server/src/com/pandora/server/tests/DailyItemOpenApiContractTest.java
- Assertion scope: 请求/响应 DTO 与导出的 OpenAPI 快照一致，契约漂移会使测试失败。

### Requirement: 一个表一个文件

#### Scenario: 一一对应

- Test/check:
  - [ ] 无自动化检查
- Assertion scope: 暂无。
- Coverage note: `schema/` 下每个实体对应一张表的约定靠评审，仓库没有结构扫描。

#### Scenario: 关联表不例外

- Test/check:
  - [ ] 无自动化检查
- Assertion scope: 暂无。
- Coverage note: `UserDepartment`、`TaskUser` 等关联表单独成文件，同样只有评审保证。

#### Scenario: 不承载单表访问的文件不是例外

- Test/check:
  - [ ] 无自动化检查
- Assertion scope: 暂无。

### Requirement: 表结构由版本化迁移脚本演进

#### Scenario: 启动时不改表

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskSchemaContractTest.java
- Assertion scope: 表结构由 Flyway 迁移建立，实体映射与迁移后的列一致；启动不改表。
- Coverage note: 该测试校验迁移契约常量与实体映射，不直接断言 `ddl-auto=none`。

#### Scenario: 实体与表结构不一致

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskSchemaContractTest.java
  - [X] pandora_server/src/com/pandora/server/tests/AnnotationMigrationMysqlTest.java::upgradeFromV26PreservesTaskAndJournal
- Assertion scope: 实体字段与迁移后的列在测试库上可读写；旧版本升级后任务与日志保留。

#### Scenario: 迁移脚本可重放

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AnnotationMigrationMysqlTest.java::existingDuplicateNamesBlockUpgradeWithoutChangingTags
- Assertion scope: 迁移在存在历史数据时可重复执行并给出明确失败，不静默改数据。

#### Scenario: 迁移脚本只增不改

- Test/check:
  - [ ] 无自动化检查
- Assertion scope: 暂无。
- Coverage note: 仓库没有对已发布迁移文件做哈希或内容比对的检查。

### Requirement: 读取按场景选择字段并分页

#### Scenario: 集合读取分页取摘要

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/DepartmentServiceTest.java::readDepartmentsReturnsPagedSummaries
- Assertion scope: 集合读取按页返回摘要字段，页码从 0 开始并给出下一页判据。

#### Scenario: 单对象读取取详情

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/DepartmentControllerTest.java::detailCarriesLeaderName
- Assertion scope: 单对象读取返回该场景的详细字段，与集合摘要区分。
