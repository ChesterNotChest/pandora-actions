# backend--user-team Test Plan

Spec: [spec.md](spec.md)

Mapping only. `[X]` 表示对应测试已核对存在；`[ ]` 表示尚无确认覆盖。勾选不代表最近一次运行结果，运行结果见测试日志与 CI。

## Current Mapping

### Requirement: 用户团队关系独立持久化

#### Scenario: 成员归属的两端

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTeamServiceTest.java::queriesFromBothEndsAgree
- Assertion scope: 关系以用户与团队两端独立持久化，按任一端都能读到同一批归属。

### Requirement: 用户与团队的归属为多对多

#### Scenario: 用户归属多个团队

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTeamServiceTest.java::queriesFromBothEndsAgree
- Assertion scope: 同一用户可同时归属多个团队。
- Coverage note: 该用例断言双向一致，未显式构造「一人多队」的组合；多队事实由两端查询同源间接保证。

#### Scenario: 团队包含多名用户

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTeamServiceTest.java::membersPagingHasExplicitEnd
- Assertion scope: 团队成员可多名返回，分页有明确结束判据。

### Requirement: 团队成员关系按组织范围与团队增改权限维护

#### Scenario: 团队长维护本团队成员

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTeamServiceTest.java::teamLeadMaintainsOwnTeam
- Assertion scope: 团队长可维护本人负责团队的成员。

#### Scenario: 团队长不能维护其他团队

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTeamServiceTest.java::teamLeadCannotMaintainAnotherTeam
- Assertion scope: 团队长维护他人负责团队被拒绝，即使同部门。

#### Scenario: 部门老总维护本人负责部门团队成员

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTeamServiceTest.java::departmentHeadMaintainsOrdinaryMembersInOwnDepartment
- Assertion scope: 部门老总可维护本人负责部门内团队的普通成员。

#### Scenario: 部门老总越出本人负责部门

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTeamServiceTest.java::departmentHeadCannotMaintainOtherDepartment
- Assertion scope: 越出负责部门被拒绝。

### Requirement: 团队成员受职位上限约束

#### Scenario: 高位用户不能加入团队

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTeamServiceTest.java::teamMemberPositionCeiling
- Assertion scope: 目标职位高于团队长时返回 400 且零写，低职位允许。

#### Scenario: 管理员全局不是豁免

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTeamServiceTest.java::teamMemberPositionCeiling
- Assertion scope: 职位上限不因调用者身份放宽。
- Coverage note: 未单独构造「管理员为目标成员」的组合。

#### Scenario: 目标不存在仍为 404

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTeamServiceTest.java::unknownUserIsNotFound
- Assertion scope: 目标用户不存在返回 NOT_FOUND，不写入关系。

#### Scenario: 兼任负责人按矩阵与实际范围判定

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTeamServiceTest.java::employeeTeamOwnerDoesNotGainTeamLeadPermission
- Assertion scope: 员工即使被标记为团队负责人，也不因此获得团队长维护权限。

#### Scenario: 负责人身份不能绕过职位上限

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTeamServiceTest.java::teamMemberPositionCeiling
- Assertion scope: 负责人身份不改变成员职位上限判定。

### Requirement: 团队成员与部门归属保持一致

#### Scenario: 用户不属于团队所在部门

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTeamServiceTest.java::memberOutsideTeamDepartmentIsRejected
  - [X] pandora_server/src/com/pandora/server/tests/UserTeamServiceTest.java::teamWithoutDepartmentIsRejected
- Assertion scope: 成员不归属团队部门时拒绝；团队无部门时无法核验一致性也不放行。

#### Scenario: 多部门成员加入团队

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTeamServiceTest.java::memberWithAnyMatchingDepartmentIsAccepted
- Assertion scope: 归属多个部门的成员只要包含团队部门即可加入。

#### Scenario: 加成员与移除部门归属并发

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/OrganizationBusinessIntegrationTest.java::idempotentRelationsAndTeamConsistency
- Assertion scope: 并发维护下团队一致性不被破坏。
- Coverage note: 未构造「移除部门归属」与「加入团队」同时提交的确定性交错。

### Requirement: 用户团队关系键与查询

#### Scenario: 重复关联

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTeamServiceTest.java::duplicateAddIsIdempotent
- Assertion scope: 重复新增保持成功，存储中仍只有一条关系。

#### Scenario: 关联端不存在

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTeamServiceTest.java::unknownUserIsNotFound
  - [X] pandora_server/src/com/pandora/server/tests/UserTeamServiceTest.java::unknownTeamIsNotFoundForAdmin
- Assertion scope: 用户或团队端不存在返回 NOT_FOUND。

#### Scenario: 双向查询一致

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTeamServiceTest.java::queriesFromBothEndsAgree
  - [X] pandora_server/src/com/pandora/server/tests/UserTeamServiceTest.java::removedMemberDisappearsFromBothDirections
  - [X] pandora_server/src/com/pandora/server/tests/UserTeamServiceTest.java::bothReadDirectionsAcceptFivePointPageSizes
  - [X] pandora_server/src/com/pandora/server/tests/UserTeamServiceTest.java::bothReadDirectionsRejectInvalidPaging
- Assertion scope: 两方向查询同源；移除后两个方向都不再列出。 补充两方向size五点1、2、50、99、100，校验items/total/last和size回显；page=-1、size=0/101均拒绝且既有关系不变，使用内存仓储。


### Requirement: 已登录在职用户可读取完整有效组织架构

#### Scenario: 五种职位均可读

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTeamServiceTest.java::allFiveRolesCanReadBothDirections
- Assertion scope: 五个职位都可双向读取有效团队关系。

#### Scenario: 读取不授权写

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTeamServiceTest.java::readDoesNotGrantWrite
- Assertion scope: 读取资格不外推为维护资格。

#### Scenario: 未登录或离职不可读

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTeamServiceTest.java::readStillRejectsWhenMatrixSaysStop
  - [X] pandora_server/src/com/pandora/server/tests/OrganizationBusinessIntegrationTest.java::defaultAuthenticationAdapterRejectsAllIdentities
- Assertion scope: 矩阵拒绝时不因已认证跳过；默认认证适配器拒绝所有身份。

#### Scenario: 停用节点不进入有效组织

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/OrganizationBusinessIntegrationTest.java::cascadeSoftDeletePreservesRelationsAndOtherDepartment
- Assertion scope: 软删除后的部门/团队不进入有效组织读取。

### Requirement: 移除成员关系按两端标识物理删除

#### Scenario: 移除有效关系

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTeamServiceTest.java::removalPhysicallyDeletesOnlyTargetRelation
  - [X] pandora_server/src/com/pandora/server/tests/UserTeamServiceTest.java::removalOfHighLevelHistoricalMemberIsNotBlocked
- Assertion scope: 只物理删除目标关系，用户、团队与其它团队归属保留。 历史高位目标显式设为 FOUNDER 后仍可物理删除既有关系，不因新增职位上限阻断清理。

#### Scenario: 重复移除

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTeamServiceTest.java::duplicateRemoveReturnsNotFound
  - [X] pandora_server/src/com/pandora/server/tests/UserTeamServiceTest.java::removingAbsentRelationIsNotFound
- Assertion scope: 重复移除同一条已删除关系或不存在关系返回 NOT_FOUND，不幂等成功。

### Requirement: 成员新增幂等与历史失效行

#### Scenario: 移除后重新添加

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTeamServiceTest.java::readdingMemberCreatesNewRelationRow
- Assertion scope: 移除后重新添加新建关系行，不复用已删除行。

#### Scenario: 历史或联动失效行

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTeamServiceTest.java::legacyDisabledRowIsTreatedAsAbsentAndRevivedByAdd
- Assertion scope: 历史 disabled 行视为不存在，新增时兼容恢复。

### Requirement: 新增团队成员先锁用户再锁部门

#### Scenario: 离职持锁时新增团队成员等待

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserDepartureCascadeSqliteTest.java::departureHoldingLockBlocksTeamMemberAdd
- Assertion scope: 离职持用户锁期间新增成员等待，提交后按已离职用户拒绝。

### Requirement: 新增团队成员锁后校验职位与部门一致性

#### Scenario: 锁后职位与部门一致性为最新

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTeamServiceTest.java::addMemberLocksTargetUserBeforeDepartment
  - [X] pandora_server/src/com/pandora/server/tests/UserDepartureCascadeSqliteTest.java::positionChangeHoldingLockForcesAppointmentToSeeLatestRole
- Assertion scope: 先锁用户再读团队并锁部门；锁后按最新职位判定。
- Coverage note: 第二条用例针对任命链路，成员新增的锁后职位变化未单独构造。

### Requirement: 离职联动失效有效团队关系

#### Scenario: 新增先提交时离职联动失效

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserDepartureCascadeSqliteTest.java::organizationWritesCommittedBeforeDepartureAreCleaned
- Assertion scope: 新增先提交后离职清理，团队成员关系被失效。

#### Scenario: 既有移除语义不变

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTeamServiceTest.java::removalPhysicallyDeletesOnlyTargetRelation
- Assertion scope: 手动移除仍是物理删除，与被离职失效区分。

### Requirement: 团队删除或查看资格丧失时关系联动失效

#### Scenario: 团队删除联动失效

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::deleteTeamDisablesIt
  - [X] pandora_server/src/com/pandora/server/tests/OrganizationBusinessIntegrationTest.java::cascadeSoftDeletePreservesRelationsAndOtherDepartment
  - [X] pandora_server/src/com/pandora/server/tests/RelationLifecycleSqliteTest.java::teamDeletionDisablesMembership
  - [X] pandora_server/src/com/pandora/server/tests/RelationLifecycleSqliteTest.java::invalidTeamIdDoesNotDisableUnrelatedMembership
- Assertion scope: 团队删除置为停用，关系随有效组织读取一起消失。 真实SQLite写事务验证联动后行保留且disabled=true；负teamId返回0且无关有效关系保持不变。该直接调用不验证Spring代理强制事务或生产MySQL并发。


#### Scenario: 用户离职联动失效

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserDepartureCascadeSqliteTest.java::disableCascadesAllReferencesAndKeepsEntities
- Assertion scope: 离职清理团队成员关系，实体与历史行保留。

#### Scenario: 外部权限矩阵直接变更

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTeamServiceTest.java::readStillRejectsWhenMatrixSaysStop
- Assertion scope: 矩阵 stp 时即使已有关系也拒绝读取，不缓存旧放行。
- Coverage note: 只覆盖读取；写入资格的矩阵变更未单独断言。

#### Scenario: 权限恢复不自动复活

- Test/check:
  - [ ] 未找到「权限恢复后旧关系不自动复活」的测试
- Assertion scope: 暂无。
- Coverage note: 现有用例覆盖矩阵变更后的拒绝，未覆盖恢复后的历史关系处理。

#### Scenario: 显式重新加入可恢复

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTeamServiceTest.java::legacyDisabledRowIsTreatedAsAbsentAndRevivedByAdd
- Assertion scope: 失效行通过显式新增恢复，不自动复活。

#### Scenario: 手动移除仍物理删除

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTeamServiceTest.java::removalPhysicallyDeletesOnlyTargetRelation
- Assertion scope: 手动移除物理删除，与环境联动失效的语义区分。

### Requirement: 用户团队关系业务异常按统一错误族映射

#### Scenario: 用户团队关系失败按操作条件映射

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTeamServiceTest.java::teamLeadCannotMaintainAnotherTeam
  - [X] pandora_server/src/com/pandora/server/tests/UserTeamServiceTest.java::unknownTeamIsForbiddenForTargetDependent
- Assertion scope: 越权 403、目标不存在对目标依赖者 403，响应结构统一。

#### Scenario: 重复关联保持成功幂等

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTeamServiceTest.java::duplicateAddIsIdempotent
- Assertion scope: 重复新增保持成功，不报唯一冲突。

#### Scenario: 关联端不存在

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTeamServiceTest.java::unknownUserIsNotFound
  - [X] pandora_server/src/com/pandora/server/tests/UserTeamServiceTest.java::unknownTeamIsNotFoundForAdmin
- Assertion scope: 用户端或团队端不存在返回 NOT_FOUND。

#### Scenario: 基准无权不读不存在团队

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTeamServiceTest.java::employeeUnknownTeamIsForbidden
- Assertion scope: 员工基准无权先 403，不读团队。

#### Scenario: 目标依赖者遇不存在团队

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTeamServiceTest.java::unknownTeamIsForbiddenForTargetDependent
- Assertion scope: 目标依赖者先 403，不泄露 404。

#### Scenario: 管理员遇不存在团队

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTeamServiceTest.java::unknownTeamIsNotFoundForAdmin
  - [X] pandora_server/src/com/pandora/server/tests/UserTeamServiceTest.java::removeUnknownTeamMapsByBaseAccess
- Assertion scope: 管理员对不存在团队返回 NOT_FOUND；移除时按基准权限分别映射。

#### Scenario: 高位成员按校验失败处理

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTeamServiceTest.java::teamMemberPositionCeiling
- Assertion scope: 高位成员按 400 校验失败处理，零写。

#### Scenario: 负责人范围拦截

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTeamServiceTest.java::teamLeadCannotMaintainAnotherTeam
  - [X] pandora_server/src/com/pandora/server/tests/UserTeamServiceTest.java::departmentHeadCannotMaintainOtherDepartment
- Assertion scope: 团队长与部门老总的维护范围按实际负责范围拦截。
