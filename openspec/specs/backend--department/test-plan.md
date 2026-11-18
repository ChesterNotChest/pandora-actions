# backend--department Test Plan

Spec: [spec.md](spec.md)

Mapping only. `[X]` 表示对应测试已核对存在；`[ ]` 表示尚无确认覆盖。勾选不代表最近一次运行结果，运行结果见测试日志与 CI。

## Current Mapping

### Requirement: 部门记录标识名称与负责人

#### Scenario: 部门有负责人

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/DepartmentServiceTest.java::adminCreatesDepartment
  - [X] pandora_server/src/com/pandora/server/tests/DepartmentControllerTest.java::detailCarriesLeaderName
- Assertion scope: 创建时指定负责人后，集合摘要与详情都带负责人事实，响应里能看到负责人姓名。

#### Scenario: 负责人引用有效用户

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/DepartmentServiceTest.java::createDepartmentWithUnknownLeaderIsRejected
  - [X] pandora_server/src/com/pandora/server/tests/OrganizationBusinessIntegrationTest.java::authorizationAndUnknownLeaderNeverWrite
- Assertion scope: 负责人不存在时整次创建失败且不写部门/关系行。

#### Scenario: 负责人职位不是部门老总

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/DepartmentServiceTest.java::createDepartmentRejectsNonDepartmentHeadLeaders
  - [X] pandora_server/src/com/pandora/server/tests/DepartmentServiceTest.java::updateDepartmentRejectsNonDepartmentHeadLeader
- Assertion scope: 创建与修改都把非部门老总的用户拒绝为负责人，失败零写。

#### Scenario: 未指定负责人

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/DepartmentServiceTest.java::createDepartmentWithoutLeaderIsAllowed
  - [X] pandora_server/src/com/pandora/server/tests/DepartmentServiceTest.java::detailWithoutLeaderHasNoFabricatedName
- Assertion scope: 负责人可缺省；未任命时详情不编造姓名。

#### Scenario: 负责人任命不改变职位

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserAffiliationSqliteTest.java::positionLimitUsesMemberUpperBoundAndExactLeaderFacts
- Assertion scope: 负责人事实单独投影，任命只写负责人引用，不修改用户职位。
- Coverage note: 该用例断言负责人资格与投影，未直接比较任命前后用户职位字段。

### Requirement: 创始人创立部门并任命负责人

#### Scenario: 创始人创立部门

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/DepartmentServiceTest.java::adminCreatesDepartment
  - [X] pandora_server/src/com/pandora/server/tests/DepartmentServiceTest.java::departmentHeadCannotCreateDepartment
- Assertion scope: 管理员/创始人层级可创建部门；部门老总即便有增改准则也被拒绝。

#### Scenario: 管理员指定不合法负责人也不是豁免

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/DepartmentServiceTest.java::createDepartmentRejectsNonDepartmentHeadLeaders
- Assertion scope: 高职位操作者指定不合法负责人仍按校验失败处理，不因调用者身份放行。

### Requirement: 部门老总只能修改自己负责的部门

#### Scenario: 上级委派

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/DepartmentServiceTest.java::departmentHeadCannotCreateDepartment
  - [X] pandora_server/src/com/pandora/server/tests/DepartmentServiceTest.java::departmentHeadCreateDeniedBeforeLeaderRead
- Assertion scope: 部门老总不能被委派创建部门，拒绝发生在读取负责人之前。
- Coverage note: 「上级委派」的完整链路（更高职位代为创建）没有单独用例，现有用例只覆盖拒绝分支。

#### Scenario: 老总修改本部门

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/DepartmentServiceTest.java::departmentHeadUpdatesOwnDepartment
  - [X] pandora_server/src/com/pandora/server/tests/OrganizationBusinessIntegrationTest.java::departmentHeadAndTeamAssignmentBoundaries
- Assertion scope: 部门老总修改本人负责部门被放行，边界内可改。

#### Scenario: 老总修改其他部门

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/DepartmentServiceTest.java::departmentHeadCannotUpdateOthersDepartment
- Assertion scope: 修改他人负责的部门被拒绝且不写入。

#### Scenario: 负责人为空不扩大维护范围

- Test/check:
  - [ ] 未找到直接对应的测试
- Assertion scope: 暂无。
- Coverage note: 「负责人为空时老总的维护范围」没有单独用例；`lowerLevelDepartmentLeaderDoesNotGainPermission` 只覆盖历史低职位不当扩权。

### Requirement: 部门任命先锁用户并按用户、部门、团队取锁

#### Scenario: 离职持锁时任命等待

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserDepartureCascadeSqliteTest.java::departureHoldingLockBlocksDepartmentAppointment
- Assertion scope: 离职持用户锁期间部门任命等待，离职提交后按已离职负责人拒绝。

### Requirement: 部门任命锁后使用最新用户职位

#### Scenario: 锁后职位不合格被拒

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserDepartureCascadeSqliteTest.java::positionChangeHoldingLockForcesAppointmentToSeeLatestRole
- Assertion scope: 职位变更持锁时任命等待，锁后按最新职位判定并拒绝不合格任命。

### Requirement: 部门任命基线授权与目标依赖错误不变

#### Scenario: 基线授权与目标依赖错误不变

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/DepartmentServiceTest.java::staffCannotUpdateDepartment
  - [X] pandora_server/src/com/pandora/server/tests/DepartmentServiceTest.java::departmentHeadUpdateMissingDepartmentIsForbidden
  - [X] pandora_server/src/com/pandora/server/tests/DepartmentServiceTest.java::adminUpdateMissingDepartmentIsNotFound
- Assertion scope: 基准无权先 403 且不读目标；目标不存在时按调用者权限分别返回 403/404。

### Requirement: 离职清空部门负责人并保留部门

#### Scenario: 任命先提交时离职清空负责人

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserDepartureCascadeSqliteTest.java::organizationWritesCommittedBeforeDepartureAreCleaned
  - [X] pandora_server/src/com/pandora/server/tests/UserDepartureCascadeSqliteTest.java::disableCascadesAllReferencesAndKeepsEntities
- Assertion scope: 任命先提交后离职清理负责人引用，部门/团队记录本身保留。

### Requirement: 部门删除时一并删除下属团队

#### Scenario: 删除含团队的部门

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/DepartmentServiceTest.java::deleteDepartmentCascadesToSubordinateTeams
  - [X] pandora_server/src/com/pandora/server/tests/OrganizationBusinessIntegrationTest.java::cascadeSoftDeletePreservesRelationsAndOtherDepartment
  - [X] pandora_server/src/com/pandora/server/tests/RelationLifecycleSqliteTest.java::departmentDeletionDisablesMembershipsOfItsTeams
  - [X] pandora_server/src/com/pandora/server/tests/RelationLifecycleSqliteTest.java::invalidDepartmentIdDoesNotDisableUnrelatedMembership
- Assertion scope: 删除部门级联停用下属团队，不影响其他部门。 补充真实SQLite中部门目标级联停用团队成员；负deptId返回0且无关成员关系仍有效，未模拟生产MySQL并发。


### Requirement: 部门集合读取与部门数计数

#### Scenario: 逻辑删除不计

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/OrganizationBusinessIntegrationTest.java::cascadeSoftDeletePreservesRelationsAndOtherDepartment
  - [X] pandora_server/src/com/pandora/server/tests/DepartmentServiceTest.java::readDepartmentsReturnsPagedSummaries
- Assertion scope: 软删除后的部门不进入集合读取；摘要来自仓储当前有效记录。
- Coverage note: 未单独断言计数排除已删除部门。

#### Scenario: 空集合返回零

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/DepartmentControllerTest.java::emptyCollectionIsSuccess
  - [X] pandora_server/src/com/pandora/server/tests/DepartmentServiceTest.java::countDepartmentsReturnsRealCount
- Assertion scope: 空集合是成功结果，计数为零，不伪造数据。

#### Scenario: 集合分页稳定

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/DepartmentServiceTest.java::readDepartmentsReportsLastPage
  - [X] pandora_server/src/com/pandora/server/tests/OrganizationBusinessIntegrationTest.java::paginationBoundariesAndStableTraversal
- Assertion scope: 末页明示没有下一页；分页边界遍历不重不漏。

### Requirement: 部门业务异常按统一错误族映射

#### Scenario: 部门失败按操作条件映射

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/DepartmentControllerTest.java::forbiddenCreateIsForbidden
  - [X] pandora_server/src/com/pandora/server/tests/DepartmentControllerTest.java::blankDepartmentNameIsValidationFailure
- Assertion scope: 无权 403、字段非法 400 并指明字段，响应结构统一。

#### Scenario: 创建被拦截与不存在相区分

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/DepartmentServiceTest.java::departmentHeadCannotCreateDepartment
  - [X] pandora_server/src/com/pandora/server/tests/DepartmentServiceTest.java::departmentHeadCreateDeniedBeforeLeaderRead
- Assertion scope: 基准无权在读取负责人之前就被拒，不因负责人不存在而变成 404。

#### Scenario: 负责人不存在拒绝写入

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/DepartmentServiceTest.java::createDepartmentWithUnknownLeaderIsRejected
- Assertion scope: 负责人不是有效用户时拒绝写入，部门与关系都不落库。

#### Scenario: 字段非法先于授权

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/DepartmentControllerTest.java::blankDepartmentNameIsValidationFailure
  - [X] pandora_server/src/com/pandora/server/tests/DepartmentControllerTest.java::unreadableBodyIsValidationFailure
- Assertion scope: 请求体/字段校验先于权限判定，返回 400 而非 403。

#### Scenario: 基准无权不读目标

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/DepartmentServiceTest.java::staffCannotUpdateDepartment
  - [X] pandora_server/src/com/pandora/server/tests/UserDepartmentServiceTest.java::staffAddDeniedBeforeDepartmentRead
  - [X] pandora_server/src/com/pandora/server/tests/DepartmentServiceTest.java::readDepartmentsRejectsWithoutViewBeforeQuery
  - [X] pandora_server/src/com/pandora/server/tests/DepartmentServiceTest.java::readDepartmentRejectsWithoutViewBeforeLookup
- Assertion scope: 基准无权时不读取目标部门，避免泄露存在性；集合与详情读取在 `stp:view:dept` 下均返回 FORBIDDEN/403 且部门仓储零访问。

#### Scenario: 部门老总遇不存在部门

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/DepartmentServiceTest.java::departmentHeadUpdateMissingDepartmentIsForbidden
  - [X] pandora_server/src/com/pandora/server/tests/DepartmentServiceTest.java::departmentHeadDeleteMissingDepartmentIsForbidden
- Assertion scope: 部门老总对不存在部门先返回 FORBIDDEN，不泄露 404。

#### Scenario: 管理员遇不存在部门

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/DepartmentServiceTest.java::adminUpdateMissingDepartmentIsNotFound
  - [X] pandora_server/src/com/pandora/server/tests/DepartmentControllerTest.java::missingDepartmentIsNotFound
- Assertion scope: 管理员对不存在部门返回 404，与无权限可区分。

#### Scenario: 不合法负责人按校验失败处理

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/DepartmentServiceTest.java::createDepartmentRejectsNonDepartmentHeadLeaders
- Assertion scope: 非部门老总的负责人按校验失败处理，零写。

#### Scenario: 目标不存在仍为 404

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/DepartmentServiceTest.java::readMissingDepartmentIsNotFound
  - [X] pandora_server/src/com/pandora/server/tests/DepartmentServiceTest.java::requireEnabledDepartmentRejectsUnknownId
- Assertion scope: 详情与跨模块读取对不存在部门给 NOT_FOUND。

#### Scenario: 持久化失败不改记录

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/OrganizationBusinessIntegrationTest.java::cascadeDatabaseFailureRollsBackDepartmentAndTeam
  - [X] pandora_server/src/com/pandora/server/tests/OrganizationBusinessIntegrationTest.java::externalNameFailureRollsBackCreate
- Assertion scope: 持久化失败时整次事务回滚，部门与团队记录不变。

### Requirement: 部门接口面

#### Scenario: 集合读取

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/DepartmentControllerTest.java::listReturnsUnifiedEnvelope
  - [X] pandora_server/src/com/pandora/server/tests/DepartmentServiceTest.java::readDepartmentsReturnsPagedSummaries
- Assertion scope: 集合读取返回统一信封，页码 0 起，摘要来自仓储。

#### Scenario: 按名称过滤

- Test/check:
  - [ ] 未找到按名称过滤的测试
- Assertion scope: 暂无。
- Coverage note: 创建敏感词/重名相关场景有覆盖，但「按名称过滤部门集合」未见断言。

#### Scenario: 创建与修改的端点分离

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/DepartmentServiceTest.java::adminCreatesDepartment
  - [X] pandora_server/src/com/pandora/server/tests/DepartmentServiceTest.java::departmentHeadUpdatesOwnDepartment
- Assertion scope: 创建与修改各自走独立入口，权限判据不同。
- Coverage note: 未在 HTTP 层断言两个端点路径互不复用。

#### Scenario: 删除端点

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/DepartmentControllerTest.java::deleteReturnsUnifiedEnvelope
  - [X] pandora_server/src/com/pandora/server/tests/DepartmentServiceTest.java::deleteDepartmentWithoutPermissionChangesNothing
- Assertion scope: 删除成功与失败同构；无权者不改动任何记录。

### Requirement: 部门接口错误沿用统一映射

#### Scenario: 接口错误沿用统一映射

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/DepartmentControllerTest.java::unreadableBodyIsValidationFailure
  - [X] pandora_server/src/com/pandora/server/tests/DepartmentControllerTest.java::nonNumericPathVariableIsValidationFailure
  - [X] pandora_server/src/com/pandora/server/tests/DepartmentControllerTest.java::forbiddenCreateIsForbidden
- Assertion scope: 不可解析请求体、非法路径参数与无权都按统一错误族映射，不是 500。

### Requirement: 部门摘要与详情的字段按场景取用

#### Scenario: 摘要足以识别

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/DepartmentServiceTest.java::readDepartmentsReturnsPagedSummaries
- Assertion scope: 集合摘要是仓储直接给出的最小识别字段，不额外加载详情。

#### Scenario: 详情补充姓名与状态

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/DepartmentControllerTest.java::detailCarriesLeaderName
- Assertion scope: 详情补充负责人姓名与状态。

#### Scenario: 负责人姓名为空

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/DepartmentServiceTest.java::detailWithoutLeaderHasNoFabricatedName
- Assertion scope: 未任命负责人时不编造姓名，字段保持空。

### Requirement: 部门集合读取与计数的分页判据

#### Scenario: 客户端可判断末页

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/DepartmentServiceTest.java::readDepartmentsReportsLastPage
  - [X] pandora_server/src/com/pandora/server/tests/DepartmentServiceTest.java::readDepartmentsAcceptsFivePointPageSizes
- Assertion scope: 末页明确没有下一页，客户端据此停止翻页。 补充服务层size=1、2、50、99、100，总数100时保留size/total，last仅在size=100为true；仓储为替身。


#### Scenario: 跨页不重不漏

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/OrganizationBusinessIntegrationTest.java::paginationBoundariesAndStableTraversal
- Assertion scope: 分页边界遍历稳定，不重复不遗漏。

#### Scenario: 计数与集合人数一致

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/DepartmentServiceTest.java::countDepartmentsReturnsRealCount
- Assertion scope: 计数是真实部门数，零即为零。

### Requirement: 组织接口使用共享认证和零起始分页

#### Scenario: 第一页与无效页码

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/DepartmentServiceTest.java::readDepartmentsReturnsPagedSummaries
  - [X] pandora_server/src/com/pandora/server/tests/DepartmentControllerTest.java::nonNumericPathVariableIsValidationFailure
- Assertion scope: 页码对外从 0 开始，非法页码按 400 并指明参数。
- Coverage note: 共享认证边界由 `OrganizationBusinessIntegrationTest::authorizationAndUnknownLeaderNeverWrite` 覆盖未认证拒绝。
