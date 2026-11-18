# backend--user-department Test Plan

Spec: [spec.md](spec.md)

Mapping only. `[X]` 表示对应测试已核对存在；`[ ]` 表示尚无确认覆盖。勾选不代表最近一次运行结果，运行结果见测试日志与 CI。

## Current Mapping

### Requirement: 用户部门关系独立持久化

#### Scenario: 归属的两端

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserDepartmentServiceTest.java::readByUser
  - [X] pandora_server/src/com/pandora/server/tests/UserDepartmentServiceTest.java::readByDepartment
- Assertion scope: 关系以用户与部门两端独立持久化，按任一端都能读到同一批归属。

### Requirement: 用户与部门的归属为多对多

#### Scenario: 用户归属多个部门

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserDepartmentServiceTest.java::readByUser
- Assertion scope: 同一用户可同时归属多个部门。

#### Scenario: 部门包含多名用户

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserDepartmentServiceTest.java::readByDepartment
- Assertion scope: 同一部门可包含多名用户。

### Requirement: 用户部门关系键与查询

#### Scenario: 重复关联

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserDepartmentServiceTest.java::addIsIdempotent
- Assertion scope: 重复提交同一对用户与部门仍走同一条 upsert，保持成功且不产生第二条关系。

#### Scenario: 并发重复关联

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/OrganizationBusinessIntegrationTest.java::idempotentRelationsAndTeamConsistency
- Assertion scope: 并发重复提交按幂等关系处理，团队一致性不受影响。

#### Scenario: 关联端不存在

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserDepartmentServiceTest.java::addRejectsUnknownUser
  - [X] pandora_server/src/com/pandora/server/tests/UserDepartmentControllerTest.java::addWithUnknownEndIsNotFound
- Assertion scope: 用户端或部门端不存在时返回 NOT_FOUND，不新增关系。

#### Scenario: 双向查询一致

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserDepartmentServiceTest.java::readByUser
  - [X] pandora_server/src/com/pandora/server/tests/OrganizationBusinessIntegrationTest.java::memberFactBlocksRemovalAndRelationsAreBidirectional
- Assertion scope: 按用户与按部门查询得到同一批关系，方向不改变归属事实。

#### Scenario: 五职位可读且读取不授权写

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserDepartmentServiceTest.java::readWorksForAllFiveRoles
  - [X] pandora_server/src/com/pandora/server/tests/UserDepartmentServiceTest.java::readDoesNotGrantWrite
- Assertion scope: 五个职位在 dept:view 放行后都可读；读取资格不外推为维护资格。

#### Scenario: 停用部门不进入有效关系

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserDepartmentServiceTest.java::userBelongsToDepartmentOnlyCountsEnabledRelations
  - [X] pandora_server/src/com/pandora/server/tests/UserAffiliationSqliteTest.java::projectsOnlyActiveMemberAffiliations
- Assertion scope: 停用部门/停用关系不进入有效归属投影。

#### Scenario: 未认证或离职不可读

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserDepartmentServiceTest.java::readRejectsUnauthenticatedActor
- Assertion scope: 未认证或已离职操作者由共享认证边界拒绝。

### Requirement: 部门成员受职位上限约束

#### Scenario: 管理员或创始人不能加入部门

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserDepartmentServiceTest.java::departmentMemberPositionCeiling
- Assertion scope: 目标职位高于部门老总（含管理员/创始人）时返回 400 且零写。

#### Scenario: 管理员全局不是豁免

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserDepartmentServiceTest.java::departmentMemberPositionCeiling
- Assertion scope: 调用者是管理员也不放宽成员职位上限。

#### Scenario: 目标不存在仍为 404

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserDepartmentServiceTest.java::addRejectsUnknownUser
  - [X] pandora_server/src/com/pandora/server/tests/UserDepartmentServiceTest.java::adminAddMissingDepartmentIsNotFound
- Assertion scope: 目标用户或部门不存在时返回 404，不被职位校验掩盖。

### Requirement: 用户部门关系按部门增改权限与本人负责部门范围维护

#### Scenario: 管理员或创始人维护任意部门成员

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserDepartmentServiceTest.java::departmentMemberPositionCeiling
  - [X] pandora_server/src/com/pandora/server/tests/UserDepartmentServiceTest.java::addIsIdempotent
- Assertion scope: 管理员/创始人在职位上限内可维护任意部门成员。

#### Scenario: 管理员指定高位成员被拒绝

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserDepartmentServiceTest.java::departmentMemberPositionCeiling
- Assertion scope: 高位目标按 400 拒绝，管理员身份不放宽。

#### Scenario: 部门老总维护本人负责部门

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserDepartmentServiceTest.java::departmentHeadMaintainsOrdinaryMemberInOwnDepartment
- Assertion scope: 部门老总可维护本人负责部门的普通成员。

#### Scenario: 团队长和员工不能维护部门成员

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserDepartmentServiceTest.java::staffCannotMaintainRelation
- Assertion scope: 团队长/员工被拒绝，不因与目标用户的关系而放行。

### Requirement: 移除用户部门关系按逻辑键与目标部门存在性

#### Scenario: 重复移除保持幂等

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserDepartmentServiceTest.java::removeMissingRelationSucceeds
  - [X] pandora_server/src/com/pandora/server/tests/UserDepartmentServiceTest.java::removeAlreadyDisabledSucceeds
- Assertion scope: 关系不存在或已停用时重复移除仍成功，且不改动记录。

#### Scenario: 无条件授权者移除不存在部门

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserDepartmentServiceTest.java::removeRejectsMissingDepartment
- Assertion scope: 目标部门不存在时返回 NOT_FOUND，不按幂等成功处理。

#### Scenario: 部门老总移除不存在部门

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserDepartmentServiceTest.java::departmentHeadRemoveMissingDepartmentIsForbidden
- Assertion scope: 部门老总先被基准授权拒绝，不泄露目标是否存在。

### Requirement: 部门关系维护不得破坏团队归属一致性

#### Scenario: 移除团队负责人或成员的必要部门归属

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserDepartmentServiceTest.java::removeBlockedWhenTeamConsistencyBreaks
  - [X] pandora_server/src/com/pandora/server/tests/UserDepartmentControllerTest.java::removeBlockedByTeamConsistency
- Assertion scope: 移除会破坏团队归属一致性时拒绝，已有关系不变。

#### Scenario: 移除与团队创建并发交错

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/OrganizationBusinessIntegrationTest.java::idempotentRelationsAndTeamConsistency
  - [X] pandora_server/src/com/pandora/server/tests/OrganizationConcurrencyMysqlTest.java::removalSeesDependencyCommittedWhileItWaitsForDepartment
- Assertion scope: 并发新增与一致性检查下关系保持幂等，团队归属不被破坏。 真实 MySQL 交错：移除先触发部门锁等待，另一事务持锁提交团队创建/改任/加成员依赖后，移除取得锁并按当前读返回 VALIDATION_FAILED，原部门关系保持 ENABLED；覆盖三种依赖而非生产压测。
- Coverage note: 未做生产 MySQL 高并发压测；确定性交错已由上述真实事务用例覆盖。

### Requirement: 新增部门成员先锁用户再锁部门

#### Scenario: 离职持锁时新增部门成员等待

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserDepartureCascadeSqliteTest.java::departureHoldingLockBlocksDepartmentMemberAdd
- Assertion scope: 离职持用户锁期间新增部门成员等待，离职提交后按已离职用户拒绝。

### Requirement: 新增部门成员锁后校验职位与存在性

#### Scenario: 锁后职位与状态为最新

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserDepartmentServiceTest.java::addLocksTargetUserBeforeDepartment
  - [X] pandora_server/src/com/pandora/server/tests/UserDepartureCascadeSqliteTest.java::positionChangeHoldingLockForcesAppointmentToSeeLatestRole
- Assertion scope: 先锁目标用户再锁部门并读取用户事实；锁后按最新职位判定。
- Coverage note: 第二条用例针对部门/团队负责人任命；成员新增的锁后职位变化未单独构造。

### Requirement: 离职停用部门成员关系并保留关系行

#### Scenario: 新增先提交时离职停用关系

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserDepartureCascadeSqliteTest.java::organizationWritesCommittedBeforeDepartureAreCleaned
- Assertion scope: 新增先提交后离职清理，部门成员关系被停用，关系行保留。

#### Scenario: 既有移除语义不变

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserDepartmentServiceTest.java::removeDisablesRelation
  - [X] pandora_server/src/com/pandora/server/tests/UserDepartmentServiceTest.java::removeHighLevelHistoricalRelationIsNotBlocked
- Assertion scope: 移除仍是逻辑停用而非物理删除；历史高位关系不被新资格堵住。 用例显式把目标用户事实设为 ADMIN，仍只按既有关系状态置 DISABLED，证明移除不复用新增职位上限。

### Requirement: 用户部门关系业务异常按统一错误族映射

#### Scenario: 用户部门关系失败按操作条件映射

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserDepartmentServiceTest.java::staffAddDeniedBeforeDepartmentRead
  - [X] pandora_server/src/com/pandora/server/tests/UserDepartmentControllerTest.java::addWithUnknownEndIsNotFound
- Assertion scope: 无权 403、目标不存在 404，失败不写关系。

#### Scenario: 重复关联保持成功幂等

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserDepartmentServiceTest.java::addIsIdempotent
  - [X] pandora_server/src/com/pandora/server/tests/UserDepartmentControllerTest.java::addIsIdempotentOnTheWire
- Assertion scope: 服务层与 HTTP 层的重复新增都保持成功，不报唯一冲突。

#### Scenario: 关联端不存在

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserDepartmentServiceTest.java::addRejectsUnknownUser
  - [X] pandora_server/src/com/pandora/server/tests/UserDepartmentControllerTest.java::addWithUnknownEndIsNotFound
- Assertion scope: 任一端不存在返回 404，并指明缺失端。

#### Scenario: 基准无权不读不存在部门

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserDepartmentServiceTest.java::staffAddDeniedBeforeDepartmentRead
- Assertion scope: 基准无权时先 403，不读取部门、不泄露存在性。

#### Scenario: 部门老总遇不存在部门

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserDepartmentServiceTest.java::departmentHeadAddMissingDepartmentIsForbidden
  - [X] pandora_server/src/com/pandora/server/tests/UserDepartmentServiceTest.java::departmentHeadRemoveMissingDepartmentIsForbidden
- Assertion scope: 部门老总对不存在部门先 FORBIDDEN。

#### Scenario: 管理员遇不存在部门

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserDepartmentServiceTest.java::adminAddMissingDepartmentIsNotFound
- Assertion scope: 管理员对不存在部门返回 404。

#### Scenario: 高位成员按校验失败处理

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserDepartmentServiceTest.java::departmentMemberPositionCeiling
- Assertion scope: 高位成员按 400 校验失败处理，零写。

#### Scenario: 失败不改已有关系

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserDepartmentServiceTest.java::removeBlockedWhenTeamConsistencyBreaks
  - [X] pandora_server/src/com/pandora/server/tests/OrganizationBusinessIntegrationTest.java::membershipFailureNeverDeletesRelation
- Assertion scope: 失败路径不改动既有关系行。

### Requirement: 用户—部门关系接口面

#### Scenario: 按用户端查询

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserDepartmentControllerTest.java::readByUserReturnsRelations
  - [X] pandora_server/src/com/pandora/server/tests/UserDepartmentServiceTest.java::readByUser
- Assertion scope: 按用户端查询返回该用户的全部部门归属。

#### Scenario: 按部门端查询

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserDepartmentServiceTest.java::readByDepartment
- Assertion scope: 按部门端返回该部门的全部成员归属。

#### Scenario: 查询端点必须给出恰好一端

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserDepartmentServiceTest.java::readRequiresOneEnd
  - [X] pandora_server/src/com/pandora/server/tests/UserDepartmentServiceTest.java::readRejectsBothEnds
  - [X] pandora_server/src/com/pandora/server/tests/UserDepartmentControllerTest.java::readWithoutAnyEndIsValidationFailure
- Assertion scope: 两端都不给或都给都拒绝，并指明冲突字段。

### Requirement: 关系维护在接口层的幂等语义

#### Scenario: 重复新增

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserDepartmentControllerTest.java::addIsIdempotentOnTheWire
- Assertion scope: HTTP 层重复新增保持成功。

#### Scenario: 并发新增

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/OrganizationBusinessIntegrationTest.java::idempotentRelationsAndTeamConsistency
- Assertion scope: 并发新增不产生重复关系或团队不一致。

#### Scenario: 重复移除

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserDepartmentControllerTest.java::removeReturnsUnifiedEnvelope
  - [X] pandora_server/src/com/pandora/server/tests/UserDepartmentServiceTest.java::removeAlreadyDisabledSucceeds
- Assertion scope: 重复移除保持成功，响应结构统一。

#### Scenario: 移除部门存在但关系不存在

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserDepartmentServiceTest.java::removeMissingRelationSucceeds
- Assertion scope: 部门存在但关系不存在时按幂等成功处理。

#### Scenario: 移除时部门不存在

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserDepartmentServiceTest.java::removeRejectsMissingDepartment
  - [X] pandora_server/src/com/pandora/server/tests/UserDepartmentControllerTest.java::addWithUnknownEndIsNotFound
- Assertion scope: 部门不存在返回 404，不按幂等成功处理。

### Requirement: 关系写入失败与一致性冲突在接口层的表达

#### Scenario: 关联端不存在

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserDepartmentControllerTest.java::addWithUnknownEndIsNotFound
  - [X] pandora_server/src/com/pandora/server/tests/OrganizationBusinessIntegrationTest.java::specRequiresUnknownUserOnRemoveToReturnNotFound
- Assertion scope: 新增/移除遇到不存在的关联端返回 404。

#### Scenario: 缺少标识

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserDepartmentServiceTest.java::addRequiresBothEnds
  - [X] pandora_server/src/com/pandora/server/tests/UserDepartmentControllerTest.java::readWithoutAnyEndIsValidationFailure
- Assertion scope: 缺少标识时按 400 校验失败并指明字段，不写入。

#### Scenario: 移除破坏团队一致性

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserDepartmentControllerTest.java::removeBlockedByTeamConsistency
  - [X] pandora_server/src/com/pandora/server/tests/UserDepartmentServiceTest.java::removeBlockedWhenTeamConsistencyBreaks
- Assertion scope: 一致性冲突按 400 并指明字段，关系保持不变。 服务层以团队成员事实替身返回true，直接断言BusinessException/VALIDATION_FAILED及deptId字段，关系仓储不保存；不据此声明真实跨模块并发已验证。


#### Scenario: 越权维护被拒绝

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserDepartmentServiceTest.java::staffCannotMaintainRelation
  - [X] pandora_server/src/com/pandora/server/tests/UserDepartmentServiceTest.java::departmentHeadCannotMaintainOtherDepartment
- Assertion scope: 员工与他人部门负责人越权维护被拒绝。

### Requirement: 关系校验通过所属模块取得外部事实

#### Scenario: 团队成员事实未接入

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserDepartmentServiceTest.java::unavailableTeamMemberFactsFailsWithoutRemovingOwnership
- Assertion scope: 团队成员事实端口抛出不可用异常时，移除路径原样传播异常，不按“无成员”继续，已有部门关系保持 ENABLED 且不保存。生产装配对 TeamMemberFacts 采用构造器强制注入，缺失适配器在 Spring 启动期失败；未添加业务降级分支。
- Coverage note: 真实外部服务不可达/网络超时未做联调，只验证应用层失败语义与不变性。
