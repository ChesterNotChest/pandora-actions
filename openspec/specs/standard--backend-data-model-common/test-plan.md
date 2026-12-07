# standard--backend-data-model-common Test Plan

Spec: [spec.md](spec.md)

## Current Mapping

### Requirement: 实体与关系只做逻辑删除并保留历史

#### Scenario: 删除即标记

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskSchemaContractTest.java::logicalDeleteOnlyConstraints
  - [X] pandora_server/src/com/pandora/server/tests/integration/OrganizationTaskNotificationSqliteTest.java::departureCrossDepartmentSuccessionUsesDepartmentLeader
  - [X] pandora_server/src/com/pandora/server/tests/integration/OrganizationTaskNotificationSqliteTest.java::departureRestorePoolTeamDisableAndCompletedBoundary
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskDeletionTest.java::completionPreservesTaskAndAssociations
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskClosedLifecycleTest.java::closedTaskRejectsAllLifecycleMutations
- Assertion scope: 完成操作保留负责人、关联、完成状态与完成时间；已完成任务拒绝编辑等生命周期变更；结构检查确认无独立删除能力；组织变动测试确认已完成任务不追加顺延版本。
- Coverage note: 所列方法未直接断言完成时个人顺序保持和负责人顺延拒绝的全部条件；这些既有行为继续由主规格约束，本次只增加客户当前会员关系的窄删除例外，不扩展任务实现或新建任务测试组。

#### Scenario: 数据访问层仅保留窄删除

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskSchemaContractTest.java::logicalDeleteOnlyConstraints
  - [x] pandora_server/src/com/pandora/server/tests/CustomerMembershipTest/CustomerMembershipMysqlTest.java::仓储仅暴露deleteByCustomerIdAndMembershipId且无通用delete
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserTest/TaskUserServiceTest.java::removingAssigneeClearsItsDisplayOrder
- Assertion scope: 业务实体/关系仓储不提供通用物理删除；客户当前会员关系仅暴露 `deleteByCustomerIdAndMembershipId(customerId,membershipId)`；客户授权只允许按客户+人员组合人工收回、按关系 id 和到期条件窄删除；不存在通用 `delete`/全表删除；`task_user` 显式移除仍置失效保留行。

#### Scenario: 显式手动关系行物理移除

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskSchemaContractTest.java::logicalDeleteOnlyConstraints
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserTest/TaskUserServiceTest.java::removingAssigneeClearsItsDisplayOrder
- Assertion scope: 手动移除 `task_user` 只置失效并保留行，用户与任务实体保留；不存在业务实体物理删除路径。

#### Scenario: 客户当前会员关系物理删除

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/CustomerMembershipTest/CustomerMembershipMysqlTest.java::移除关系物理删除且无停用历史
- Assertion scope: 创始人按客户+会员组合移除时 `customer_membership` 行物理不存在；不写停用、合同或历史；同客户其他会员关系、客户和会员定义不变。

#### Scenario: 自动失效不是物理删除

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskSchemaContractTest.java::logicalDeleteOnlyConstraints
  - [X] pandora_server/src/com/pandora/server/tests/integration/OrganizationTaskNotificationSqliteTest.java::departureCrossDepartmentSuccessionUsesDepartmentLeader
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserTest/TaskUserServiceTest.java::retainedAssociationRegainsEligibilityWithoutReassignment
  - [X] pandora_server/src/com/pandora/server/tests/integration/OrganizationTaskNotificationSqliteTest.java::departmentArchiveClearsOrdersWithoutNotificationRefresh
- Assertion scope: 离职、团队停用、部门归档或组织移动触发行失效时，任务关联、通知收件关系和历史行保留；任务负责人顺延不新增/删除普通关联；归档只清本部门顺序。

#### Scenario: 旧归属表退役是模型退役例外

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskSchemaContractTest.java::logicalDeleteOnlyConstraints
  - [X] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationMigrationMysqlTest.java::exportAllRowsOnceAndUnresolvedBlocks
- Assertion scope: 两张旧表允许导出审计后 `DROP`，其历史保留在 `business_audit_log`；业务实体、任务关联、通知和任务版本不被物理删除。

#### Scenario: 评论无逻辑删除回退

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskSchemaContractTest.java::logicalDeleteOnlyConstraints
  - [X] pandora_server/src/com/pandora/server/tests/CommentTest/CommentAppendOnlyContractTest.java::oldDeleteRouteDoesNotExistOrReachBusinessMethods
  - [X] pandora_server/src/com/pandora/server/tests/CommentTest/CommentAppendOnlyContractTest.java::controllerServiceRepositoryAndEntityDoNotExposeDeletionOrRestoreCapabilities
- Assertion scope: 评论接口/客户端/服务/仓储不提供删除、停用或恢复；旧 disabled 只作不可写历史过滤；本例外不新增评论删除能力。
- Coverage note: 除“客户当前会员关系物理删除”这一新例外行外，其余场景复用主 test-plan 的已存在真实定位；不新建无关测试组。

#### Scenario: 客户授权自动到期物理删除

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/CustomerUserTest/CustomerUserExpiryCleanupMysqlTest.java::expiredRowsDestroyedNarrowlyWithoutAudit
- Assertion scope: 自动到期清理按行物理删除该 customer_user；不删除客户、任务关联、通知或其它实体

#### Scenario: 客户授权人工收回物理删除

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/CustomerUserTest/CustomerUserRevokeAtMysqlTest.java::manualRevokeDeletesImmediatelyAndIsIdempotent
  - [X] pandora_server/src/com/pandora/server/tests/CustomerUserTest/CustomerUserRevokeAtMigrationMysqlTest.java::upgradeDestroysRevokedRowsAndKeepsValidOnes
- Assertion scope: 该customer_user关系物理不存在，不保留disabled_at；重复操作幂等，客户与其它关系不变；查询不写库，不触发物理清理

### Requirement: 瞬时统一以 UTC 存储并保留毫秒精度

#### Scenario: 写入与读回同一瞬时

- Test/check:
  - [X] pandora_server/src/resources/application.yml:42-47（源码人工复核，非自动化断言）：`hibernate.jdbc.time_zone: UTC`，JDBC 读写统一按 UTC 绑定
  - [X] pandora_server/src/resources/application.yml:49-51（源码人工复核，非自动化断言）：Jackson `time-zone: UTC`
  - [X] pandora_server/src/com/pandora/server/tests/shared/TimeZoneProtocolTest.java:60：`@DisplayName("API 时刻必须带偏移，小数位最多 3 位")`
  - [X] pandora_server/src/com/pandora/server/controller/ApiTimeJsonConfig.java:45-57（源码人工复核，非自动化断言）：入参按 `±HH:MM` 严格解析
  - [ ] 覆盖缺口：无以 `2026-10-01T08:00:00.123+08:00` 写入再读回断言 `00:00:00.123Z` 的针对性用例
- Assertion scope: 时区基准与精度形状被固定，未逐步锁定该具体换算。

#### Scenario: 毫秒之外不留精度

- Test/check:
  - [X] pandora_server/src/resources/db/migration/V25__utc_instant_millis.sql:17-86（源码人工复核，非自动化断言）：全部时刻列改为 `DATETIME(3)`
  - [X] pandora_server/src/com/pandora/server/tests/DailyItemTest/DailyItemApiTest.java:213-218：`@DisplayName("请求体时间缺少偏移或超过毫秒被拒绝")`
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskAllDayTest.java:166：`@DisplayName("全天任务改日期保留秒和毫秒，超出毫秒精度的输入被拒绝")`
- Assertion scope: 存储精度为 3 位，超过毫秒的输入在入口被拒。

#### Scenario: 日期字段不随时区偏移

- Test/check:
  - [X] pandora_server/src/resources/db/migration/V25__utc_instant_millis.sql:11-12（源码人工复核，非自动化断言）：明确 `journal.business_date` 等 DATE 列保留日期语义、不做时刻偏移
  - [X] pandora_server/src/com/pandora/server/tests/AIReportTest/InsightServiceTest.java:308：`@DisplayName("省略日期按东八区业务当天读取，不随机器 UTC 日期偏移")`
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskMonthBoundaryTest.java:43：`@DisplayName("不传月份取业务时区当前年月，而不是 UTC 当前月")`
- Assertion scope: 业务日/月按业务时区判定，不被 UTC 存储改写。

### Requirement: 历史东八区时刻迁移只偏移一次

#### Scenario: 旧墙钟转换为 UTC

- Test/check:
  - [X] pandora_server/src/resources/db/migration/V25__utc_instant_millis.sql:18-22（源码人工复核，非自动化断言）：`task` 等旧东八区列统一 `DATE_SUB(..., INTERVAL 8 HOUR)`
  - [X] pandora_server/src/resources/db/migration/V25__utc_instant_millis.sql:1-12（源码人工复核，非自动化断言）：注释记录各列旧写入语义的来源判定
- Assertion scope: 迁移语句把墙钟值左移 8 小时，瞬时不变。

#### Scenario: 重复执行不重复偏移

- Test/check:
  - [X] pandora_server/src/resources/db/migration/V25__utc_instant_millis.sql:14-15（源码人工复核，非自动化断言）：`已发布迁移不改写；本脚本只追加。重复启动由 Flyway 版本控制，不会重复偏移`
  - [X] pandora_server/src/resources/application.yml:53-55（源码人工复核，非自动化断言）：`spring.flyway.enabled: true`、`locations: classpath:db/migration`，同一版本脚本只执行一次
  - [ ] 覆盖缺口：无"迁移执行两次不重复偏移"的自动化用例
- Assertion scope: 幂等性由 Flyway 版本机制保证，未见测试直接验证二次执行。

#### Scenario: 日期列保持原值

- Test/check:
  - [X] pandora_server/src/resources/db/migration/V25__utc_instant_millis.sql:11-12（源码人工复核，非自动化断言）：DATE 列不参与偏移，脚本中无针对 DATE 列的 `UPDATE`
- Assertion scope: 迁移文本层面确认日期列未被触碰。

### Requirement: 服务端创建时间是共用的不可变生命周期元数据

#### Scenario: 首次持久化写入创建时间

- Test/check:
  - [X] pandora_server/src/com/pandora/server/services/TaskService.java:155-163（源码人工复核，非自动化断言）：创建时以服务端时钟 `time.now()` 传入 `Task.create`
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskServiceTest.java:49-58：`@DisplayName("普通员工创建任务：接受并保存为待审核，不因职位低而被拒")` 中 `assertNotNull(..., "创建时间由服务端写入")`
  - [X] pandora_server/src/resources/db/migration/V25__utc_instant_millis.sql:28（源码人工复核，非自动化断言）：列注释 `UTC 创建时刻：服务端时钟写入，此后不再改变`
- Assertion scope: 创建时间来自服务端时钟且非空。

#### Scenario: 编辑与状态变更不改写创建时间

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskHistoryTest/TaskHistoryMysqlTest.java:220-231：`restoresAllDayOriginalTimeOfDayAndPreservesCreator` 中多次编辑后断言 `createdTime` 与源版本相等
  - [X] pandora_server/src/com/pandora/server/tests/DailyItemTest/DailyItemServiceTest.java:134 与 :152：`@DisplayName("只改内容时保留原开始时间与创建时间")`、`@DisplayName("只改时间时保留原内容与创建时间")`
  - [X] pandora_server/src/com/pandora/server/tests/DailyItemTest/DailyItemServiceTest.java:201：`@DisplayName("逻辑删除保留创建时间并刷新更新时间")`
- Assertion scope: 编辑、改状态、归档/逻辑删除后创建时间值不变。

#### Scenario: 排序时间来源可追溯

- Test/check:
  - [X] pandora_server/src/com/pandora/server/repositories/TaskRepository.java:52-55（源码人工复核，非自动化断言）：排序键使用实体生命周期字段 `t.createdTime DESC, t.id ASC`
  - [X] pandora_server/src/com/pandora/server/schema/Task.java:213（源码人工复核，非自动化断言）：`getCreatedTime()` 为生命周期元数据读取口
- Assertion scope: 排序列即不可变创建时间字段，无独立可编辑等价列。

#### Scenario: 任务需要该时间

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskServiceTest.java:571-580：`@DisplayName("排序：同为进行中时结束时间近者先，相同则创建时间新者先")`
  - [X] pandora_server/src/com/pandora/server/requests/TaskSummaryResponse.java:60-66（源码人工复核，非自动化断言）：`source` 由 `creatorId` 与查看者关系派生，不读创建时间
- Assertion scope: 任务排序依赖创建时间，来源判定不依赖该时间。

### Requirement: 数据模型预留多公司的余地

#### Scenario: 留有位置但不启用

- Test/check:
  - [X] pandora_server/src/resources/application.yml:136-150：认证与上下文配置只有账号/来源维度与环境值，无租户参数
  - [X] pandora_server/src/com/pandora/server/ports/CurrentActorPort.java：身份经共享端口进入，未写死单公司假设
  - [ ] 覆盖缺口：`pandora_server/src` 全量搜索无 `tenant`/`租户` 命中，也未见任何检查断言"实体表无租户列、接口无租户参数"；该场景目前无可执行证据
- Assertion scope: 现状符合"无租户列/参数"，但缺自动化守卫防止回退。

### Requirement: 旧归属模型一次性退役与审计导出

#### Scenario: 预检未裁决不进入正式迁移

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationMigrationMysqlTest.java::exportAllRowsOnceAndUnresolvedBlocks
  - [x] scripts/ci/tests/test_organization_migration.py::MigrationGate.test_inactive_organization_slots_require_explicit_decision
- Assertion scope: 纯预检中停用部门/团队残留槽均必须裁决，明确USE_TEAM后不保留原领导槽； 导出全部有效/失效旧行、未裁决时V49在加列前失败，具名裁决后成功
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：预检退出非零，部署脚本不执行 Flyway；补齐裁决并重跑通过后才允许迁移；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 系统迁移操作者审计可读

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/AdminAuditLogTest/OrganizationAuditActorTest.java::migrationActorIsReturnedFromSnapshotWithoutAccountLookup
- Assertion scope: 审计DTO返回0/数据迁移/SYSTEM快照，不反查真实用户
- Coverage note: A本地覆盖仅限上述 Assertion scope，未列明的本地断言仍待补；跨模块联合验收还需检查：请求或响应结构 返回 `actorUserId=0`、`actorName='数据迁移'`、`actorPosition='SYSTEM'`，审计 界面 显示该快照名称/职位且不按真实用户查询；0 只是系统迁移 actor，不是账户、不参与登录/权限/组织/任务，部门管理与职级权限不因此扩展；B/D/E契约生成与展示部分：请求或响应结构 返回 `actorUserId=0`、`actorName='数据迁移'`、`actorPosition='SYSTEM'`，审计 界面 显示该快照名称/职位且不按真实用户查询；0 只是系统迁移 actor，不是账户、不参与登录/权限/组织/任务，部门管理与职级权限不因此扩展。

#### Scenario: 导出成功后才删表

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationMigrationMysqlTest.java::exportAllRowsOnceAndUnresolvedBlocks
- Assertion scope: 有效/失效旧部门和团队共4行幂等导出；未裁决阻止加列，具名裁决后回填角色/归属并退役旧表，审计仍保留
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：才允许继续单值回填与删表；任一行导出失败则不进入 DDL；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 异常未裁决中止

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationMigrationMysqlTest.java::exportAllRowsOnceAndUnresolvedBlocks
  - [x] scripts/ci/tests/test_organization_migration.py::MigrationGate.test_inactive_organization_slots_require_explicit_decision
- Assertion scope: 纯预检中停用部门/团队残留槽均必须裁决，明确USE_TEAM后不保留原领导槽； 导出全部有效/失效旧行、未裁决时V49在加列前失败，具名裁决后成功
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：迁移在收紧约束前失败，输出可定位清单，不自动择一、不静默降级；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 裁决应用后退役

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationMigrationMysqlTest.java::exportAllRowsOnceAndUnresolvedBlocks
- Assertion scope: 有效/失效旧部门和团队共4行幂等导出；未裁决阻止加列，具名裁决后回填角色/归属并退役旧表，审计仍保留
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：单值字段写入、旧表导出、旧表删除、旧代码引用移除在同一发布序列完成；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 半模型不开放

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/shared/OrganizationSchemaReadinessTest.java::legacyOrIncompleteSchemaFailsClosed
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationMigrationMysqlTest.java::emptyBaselinePreflightAndForwardRecovery
- Assertion scope: 旧表或未完成标记使启动检查失败；隔离库V1至48→预检→49；无V50或残留task.disabled在DROP前阻断；部分DROP恢复、重复迁移后两旧表和临时状态表不存在
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：应用启动检查失败，不提供旧表读取、双写补偿或兼容开关；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 空库先建立不可变迁移基线

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationMigrationMysqlTest.java::emptyBaselinePreflightAndForwardRecovery
- Assertion scope: 隔离库V1至48→预检→49；无V50或残留task.disabled在DROP前阻断；部分DROP恢复、重复迁移后两旧表和临时状态表不存在
- Coverage note: A本地覆盖仅限上述 Assertion scope，未列明的本地断言仍待补；跨模块联合验收还需检查：部署流程在不开放应用的情况下先重放既有不可变迁移至 V48，再运行预检与 V49 至 V52；空集合导出成功且无须虚构裁决或创始人任务，最终旧表不存在、新 结构 合法，才允许启动应用。

#### Scenario: 中断后只向前恢复

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationMigrationMysqlTest.java::emptyBaselinePreflightAndForwardRecovery
- Assertion scope: 隔离库V1至48→预检→49；无V50或残留task.disabled在DROP前阻断；部分DROP恢复、重复迁移后两旧表和临时状态表不存在
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：保持应用关闭，预检按持久化导出审计、裁决与 Flyway 阶段识别已完成步骤，校验剩余事实并幂等续跑未完成的前向步骤；不要求重建已删除旧表、不重复导出审计、不恢复旧代码或双读双写，全部目标校验通过后才开放；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

### Requirement: 目标 schema 与契约启动校验

#### Scenario: 任务删除列不属于目标 schema

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskSchemaContractTest.java::taskDisabledColumnIsRetired
- Assertion scope: 计划断言：`task.disabled` 不存在，Task 无对应字段或方法，任务删除接口未注册；其他实体与任务关联自身的失效字段不被本次退役误删

#### Scenario: 新列缺失阻止启动

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskSchemaContractTest.java::startupSchemaContractRejectsLegacyAndHalfModel
  - [X] pandora_server/src/com/pandora/server/tests/shared/TargetSchemaContractTest.java::springStartupFailsOnMissingColumn
- Assertion scope: 计划断言：启动失败并报告缺失列，不开放业务接口
- Coverage note: TaskSchemaContractTest 覆盖构造事实下的 schema/契约拒绝，TargetSchemaContractTest 补真实 MySQL 或 Spring 启动断言；不以客户端编译替代启动检查。

#### Scenario: 旧表存在阻止启动

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskSchemaContractTest.java::startupSchemaContractRejectsLegacyAndHalfModel
  - [X] pandora_server/src/com/pandora/server/tests/shared/TargetSchemaContractTest.java::legacyTablesAreRejected
- Assertion scope: 计划断言：启动失败并报告模型未退役，不注册旧路由、不读取旧表
- Coverage note: TaskSchemaContractTest 覆盖构造事实下的 schema/契约拒绝，TargetSchemaContractTest 补真实 MySQL 或 Spring 启动断言；不以客户端编译替代启动检查。

#### Scenario: 旧契约入口未注册

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskSchemaContractTest.java::startupSchemaContractRejectsLegacyAndHalfModel
  - [X] pandora_server/src/com/pandora/server/tests/shared/TargetSchemaContractTest.java::springStartupFailsOnLegacyRoute
  - [X] pandora_server/src/com/pandora/server/tests/shared/TargetSchemaContractTest.java::springStartupFailsOnTaskDeleteRoute
- Assertion scope: 计划断言：旧 `/api/user-departments`、`/api/users/{userId}/teams`、团队成员写接口及其 operation 不存在；旧客户端调用返回 404，不被别名或 fallback 接管
- Coverage note: TaskSchemaContractTest 覆盖构造事实下的 schema/契约拒绝，TargetSchemaContractTest 补真实 MySQL 或 Spring 启动断言；不以客户端编译替代启动检查。

#### Scenario: 校验只读

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskSchemaContractTest.java::startupSchemaContractRejectsLegacyAndHalfModel
  - [X] pandora_server/src/com/pandora/server/tests/shared/TargetSchemaContractTest.java::targetSchemaPassesAndValidatorDoesNotWrite
- Assertion scope: 计划断言：只报告并停止启动，不修改 schema、不回填字段、不触发任务/通知修正
- Coverage note: TaskSchemaContractTest 覆盖构造事实下的 schema/契约拒绝，TargetSchemaContractTest 补真实 MySQL 或 Spring 启动断言；不以客户端编译替代启动检查。

### Requirement: 任务归档仅由部门逻辑删除派生

#### Scenario: 归档无任务写入及独立字段

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskSchemaContractTest.java::archiveDerivedOnlyFromDepartmentDeletion
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserTest/TaskUserServiceTest.java::archiveCleanupKeepsRowsAndReleasesUniqueSlots
- Assertion scope: 计划断言：任务归档完全由 task.department_id 指向的部门删除事实派生，不增加归档列，不写任务字段/历史；task_user 仅在同一归档事务清空本部门任务 display_order，关系行/disabled保留；其他组织逻辑删除字段保留
- Coverage note: 现有 schema 断言覆盖字段/派生；清序、行/disabled 保留与唯一槽位释放由已执行 TaskUserServiceTest::archiveCleanupKeepsRowsAndReleasesUniqueSlots 覆盖。

#### Scenario: 完成与归档独立

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskHistoryTest/TaskHistoryMysqlTest.java::completedAndArchivedTasksAreSkippedAndConcurrentReplayAppendsOneVersion
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskDeletionTest.java::closedIsLifecycleStateNotDeleteState
- Assertion scope: 计划断言：前者仅已完成而未归档，后者均为归档且状态保持原值；归档不强制完成，完成也不触发归档

### Requirement: 通知收件关系保留历史且资格按当前事实派生

#### Scenario: 资格失效保留历史

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationDeliveryMysqlTest.java::roleChangeBackfillsOpenRequestAndDerivedReadingFollowsEligibility
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationMigrationMysqlTest.java::notificationEligibilityDerivationAddsNoColumnOrMigration
- Assertion scope: 其历史关系、`readAt` 与个人 `deletedAt` 不变，当前请求按资源权限或事件细筛排除该关系，不另写资格字段
- Coverage note: 复用既有业务场景；本行核对范围见 Assertion scope。

#### Scenario: 资格恢复不复活个人删除

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationCorrectionServiceTest.java::personallyDeletedRelationIsNotRevived
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationCorrectionServiceTest.java::departedUserIsSkippedEntirely
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/TaskHandoverNotificationMysqlTest.java::审核人变化沿用原交接请求
- Assertion scope: 个人 `deletedAt` 保留，该关系不重新进入当前可见集合；不得清空删除时间或另插重复关系绕过个人删除
- Coverage note: 复用既有业务场景；本行核对范围见 Assertion scope。

### Requirement: 任务单值归属及负责人合法写入

#### Scenario: 任务当前归属非空

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskSchemaContractTest.java::nonNullOwnershipAndMigrationCheck
- Assertion scope: 其 `department_id` 与 `responsible_user_id` 均非空且引用真实记录，不出现无部门或无负责人任务
- Coverage note: 复用既有业务场景；本行核对范围见 Assertion scope。

#### Scenario: 负责人只经合法责任变更写入

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskResponsibilityHandoverMysqlTest.java::编辑不能改部门或负责人
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskResponsibilityHandoverMysqlTest.java::已完成或归档禁止交接
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskResponsibilityHandoverMysqlTest.java::自动修正后旧交接不能覆盖
  - [X] pandora_server/src/com/pandora/server/tests/TaskHistoryTest/TaskHandoverHistoryMysqlTest.java::恢复旧版本不恢复旧责任
- Assertion scope: 整单返回 400 `VALIDATION_FAILED`，其它字段也不写入；负责人只在创建初始或未完成且未归档的交接审核通过/系统顺延事务中写入，已完成不可改写，任务版本不得被当作当前负责人来源
- Coverage note: 交接场景映射；本行核对范围见 Assertion scope。

#### Scenario: 历史版本不约束当前事实

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskHistoryTest/TaskHistoryMysqlTest.java::restoreOldUnknownOwnershipKeepsCurrentDepartmentAndResponsible
  - [X] pandora_server/src/com/pandora/server/tests/TaskHistoryTest/TaskHistoryMysqlTest.java::restoreRequiresAdminAndCurrentResponsibleWhileArchiveUsesDedicatedReadOnlyRoute
  - [X] pandora_server/src/com/pandora/server/tests/TaskHistoryTest/TaskHistoryMysqlTest.java::versionChainCoversCreateEditReviewAndResubmitThroughAuditRecorder
- Assertion scope: 版本中的空部门/负责人或缺字段只作历史审计，不被应用到当前任务，也不通过读取触发顺延
- Coverage note: 复用既有业务场景；本行核对范围见 Assertion scope。

### Requirement: 交接申请保存事实且不物化资格

#### Scenario: 待审事实独立于任务

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskResponsibilityHandoverMysqlTest.java::申请待审不转移责任
- Assertion scope: 保存 A、X 和申请身份，任务负责人仍为 A，任务状态与审核轮次不被申请状态替代
- Coverage note: 交接场景映射；本行核对范围见 Assertion scope。

#### Scenario: 结案保留事实但不展示待办

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskResponsibilityHandoverMysqlTest.java::审核未通过相当于没有申请
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskResponsibilityHandoverMysqlTest.java::审核通过才更换负责人
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskResponsibilityHandoverMysqlTest.java::重复申请与重复处理
- Assertion scope: 后台记录真实处理事实，任务详情不再返回该项为待审；不持久化另一份当前权限或可离职布尔值
- Coverage note: 交接场景映射；本行核对范围见 Assertion scope。

#### Scenario: 新增结构不回填业务

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskHandoverSchemaMysqlTest.java::新增结构不回填业务
- Assertion scope: 原任务、负责人、版本、通知关系及组织数据不变，新申请集合为空，不补造历史申请
- Coverage note: 交接场景映射；本行核对范围见 Assertion scope。
