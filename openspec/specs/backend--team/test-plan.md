# backend--team Test Plan

Spec: [spec.md](spec.md)

<!-- Mapping only. [X] = 已读测试方法体确认断言相关；[ ] = 缺口或待确认。
     本文件按 anvil 范式逐场景映射，回归执行结果见 scripts/ci/run_checks.py backend。 -->

## Current Mapping

### Requirement: 团队归属一个部门

#### Scenario: 团队具有明确部门

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationRecordCommandsTest.java::namesAndMissingDepartmentValidateBeforePermissionOrLookup
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationRecordCommandsTest.java::departmentHeadCreatesOnlyInOwnDepartmentAndNoLeader
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationRecordCommandsTest.java::missingWriteTargetsDistinguishGlobalAndScopedActors
- Assertion scope: 缺部门先报字段校验；部门老总只能在本部门创建无负责人的团队；全局/范围角色缺目标改名分别404/403
- Coverage note: A缺口：尚未覆盖创建团队时不存在部门的全局404/范围403、失败不保存；改名错误定位只为相关部分，不证明创建完整错误矩阵。

#### Scenario: 团队部门为空或跨部门

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::teamCommands
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::teamCommandsReplacement
- Assertion scope: 部门负责人跨部门调任团队长后旧部门槽为空，新部门、团队及角色正确；目标团队leaderId断言待补；团队改任后旧/新负责人的部门、team及角色分别为员工/团队长；当前方法尚未断言目标leaderId及全局槽数
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：拒绝写入并报告相应字段；不允许以负责人或成员部门自动改写团队部门，也不允许团队改属其他部门；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 负责人有多个部门关系

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::teamCommands
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::teamCommandsReplacement
- Assertion scope: 部门负责人跨部门调任团队长后旧部门槽为空，新部门、团队及角色正确；目标团队leaderId断言待补；团队改任后旧/新负责人的部门、team及角色分别为员工/团队长；当前方法尚未断言目标leaderId及全局槽数
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：裁决后用户只保留一个当前部门且必须等于团队所属部门；团队仍按自身部门确定归属，不读取旧关系表；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 创建团队与移除负责人部门关系并发交错

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelSqliteTest.java::writeGuardSerializesTwoAssignments
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::organizationAuthorizationLocksBeforeChanges
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::organizationAuthorizationUsesCurrentActor
- Assertion scope: 两个真实事务分配串行，后者最终部门生效且各调用C一次；门闩→用户→部门→团队锁先于用户保存，flush/clear后才调用C；操作者已降员工时不能用旧管理员快照写入
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：两条路径按同一用户→部门→团队锁序串行；后进入者看到已提交状态，不得留下负责人不属于部门的团队；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 禁止团队改属

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelHttpTest.java::teamDepartmentChangeIsForbiddenBeforeServices
- Assertion scope: 更新团队含deptId（null或具体值）均403 FORBIDDEN，业务服务无交互
- Coverage note: A缺口：真实事务数据库记录不变待后续验证；当前HTTP无服务调用断言不替代数据库集成验收。

### Requirement: 团队负责人及成员受组织层级与任命约束

#### Scenario: 不合法负责人被拒绝

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::organizationAuthorizationTopExcluded
- Assertion scope: 管理员/创始人不能分配到部门/团队、任命为负责人或离职，字段和角色不变
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：返回 `VALIDATION_FAILED(400, userId)`，不写入团队；合法在职员工、现任部门老总或其他负责人可经调任并释放原槽；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 管理员指定不合法负责人也被拒绝

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::organizationAuthorizationTopExcluded
- Assertion scope: 管理员/创始人不能分配到部门/团队、任命为负责人或离职，字段和角色不变
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：同样返回 `VALIDATION_FAILED`，不因管理员全局能力放行；现任部门老总可先释放部门槽后调任团队长；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 负责人任命不改变职位

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::teamCommands
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::teamCommandsReplacement
- Assertion scope: 部门负责人跨部门调任团队长后旧部门槽为空，新部门、团队及角色正确；目标团队leaderId断言待补；团队改任后旧/新负责人的部门、team及角色分别为员工/团队长；当前方法尚未断言目标leaderId及全局槽数
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：其角色按任命变为团队长并取得团队维护范围；不存在“任命不改角色”的独立职位编辑路径；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 负责人为空不扩大维护范围

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::emptyLeaderDoesNotGrantMaintenance
- Assertion scope: 空负责人团队不允许其他团队长分配成员或任命负责人，均403；员工分配被拒，成员和槽不变，无C调用
- Coverage note: A缺口：空槽团队成员移除和全部角色组合仍待扩充；当前不证明所有维护入口。

#### Scenario: 目标不存在仍为 404

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::organizationAuthorizationMissingTargets
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationRecordCommandsTest.java::missingWriteTargetsDistinguishGlobalAndScopedActors
- Assertion scope: 管理员遇缺失用户、部门、团队返回NOT_FOUND且不调用C；管理员改名缺目标404，部门老总缺目标403
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：仍返回 `NOT_FOUND`，不因负责人层级校验改为 400；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 部门老总合法调任团队长

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::teamCommands
- Assertion scope: 部门老总经任命调任团队长，释放原部门槽并写新部门、团队及角色
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：同一事务清空部门负责人槽、旧团队状态与团队归属，再写 T 和 D 并派生团队长；只保留一个负责人槽；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

### Requirement: 部门负责人创建团队并任命负责人

#### Scenario: 部门老总维护下属团队长

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationRecordCommandsTest.java::departmentHeadCreatesOnlyInOwnDepartmentAndNoLeader
- Assertion scope: 部门老总可在本人部门创建无负责人的团队，其他部门创建不保存
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：允许操作；目标为合法在职成员时任命成功并派生团队长，同时释放其原负责人槽与不一致归属；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 越出本部门被拒绝

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::organizationAuthorizationSourceAndTarget
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::organizationAuthorizationTeamLeadOwnAndForeign
- Assertion scope: 部门老总不能把其他部门人员移入本人部门，源状态不变且无C调用；团队长可从池分配和移除本人团队员工，跨团队拒绝
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：返回 `FORBIDDEN`，团队及负责人保持原值；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 团队长不能自行任命或改属

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::organizationAuthorizationTeamLeadCannotAppoint
- Assertion scope: 团队长不能调用负责人任命
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：拒绝该操作，不以其为现任负责人而放行；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 团队长修改本人负责团队名称

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationRecordCommandsTest.java::teamLeadRenamesOwnTeamButCannotRenameForeignTeamOrAppoint
- Assertion scope: 团队长可改本人团队名、不能改他人团队名且名称不被覆盖
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：允许修改名称，负责人与所属部门保持原值；携带 `leaderId` 按非法字段拒绝，不再由修改端点承载任命；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

### Requirement: 团队任命先锁用户并按用户、部门、团队取锁

#### Scenario: 离职持锁时团队任命等待

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserDepartureCascadeSqliteTest.java::离职持用户锁时团队任命等待，提交后按已离职负责人拒绝
  - [X] pandora_server/src/com/pandora/server/tests/TeamTest/TeamServiceTest.java::创建团队任命负责人：先锁被任命用户，再锁所属部门
  - [X] pandora_server/src/com/pandora/server/tests/TeamTest/TeamServiceTest.java::修改团队任命负责人：先锁被任命用户，再按团队锁部门
- Assertion scope: 团队任命按「用户→部门→团队」顺序取锁；离职持用户锁期间任命阻塞，提交后以锁后的离职事实拒绝。

### Requirement: 团队任命锁后使用最新用户与槽位事实

#### Scenario: 锁后职位不合格被拒

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelSqliteTest.java::writeGuardSerializesTwoAssignments
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::organizationAuthorizationLocksBeforeChanges
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::organizationAuthorizationUsesCurrentActor
- Assertion scope: 两个真实事务分配串行，后者最终部门生效且各调用C一次；门闩→用户→部门→团队锁先于用户保存，flush/clear后才调用C；操作者已降员工时不能用旧管理员快照写入
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：已离职返回 `NOT_FOUND`，管理员/创始人返回 `VALIDATION_FAILED(userId)`；若只是现任部门老总或已有其他负责人槽，则释放原槽后完成团队调任，不保存半写；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

### Requirement: 团队任命基线授权与目标依赖错误不变

#### Scenario: 团队长边界不变

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TeamTest/TeamServiceTest.java::创建团队：团队长基准无权时先 FORBIDDEN，不读部门
  - [X] pandora_server/src/com/pandora/server/tests/TeamTest/TeamServiceTest.java::修改团队：团队长改任负责人被拒绝，不查询目标用户
  - [X] pandora_server/src/com/pandora/server/tests/TeamTest/TeamServiceTest.java::修改团队：团队长不能修改其他团队
  - [X] pandora_server/src/com/pandora/server/tests/OrganizationInvariantConcurrencySqliteTest.java::真实 JPA：等待部门锁期间负责人变更，锁后不得用旧对象授权或覆盖
- Assertion scope: 基线授权先于目标依赖错误判定，目标错误不改变既有 FORBIDDEN 结果；锁后不得以旧对象授权。

### Requirement: 离职清空团队负责人并保留团队

#### Scenario: 任命先提交时离职清空负责人

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::userLifecycle
- Assertion scope: 离职保留部门/team、清团队槽并失效；复职两个字段为空、角色员工，两个动作均撤销会话
- Coverage note: A本地覆盖仅限上述 Assertion scope，未列明的本地断言仍待补；跨模块联合验收还需检查：离职看到该负责人引用并将其置空，团队记录与用户归属字段保留，受影响任务按当前事实修正。

### Requirement: 团队组织操作按团队权限判定

#### Scenario: 基础准则不能绕过操作边界

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TeamTest/TeamServiceTest.java::修改团队：部门老总不能修改其他部门团队
  - [X] pandora_server/src/com/pandora/server/tests/TeamTest/TeamServiceTest.java::创建团队：部门老总不能在别人负责的部门下建团队
- Assertion scope: 即使权限矩阵对 mng 完全放行，跨部门维护仍被拒绝，说明操作边界独立于准则。

#### Scenario: 负责人未变不按任命处理

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TeamTest/TeamServiceTest.java::修改团队：团队长可改本人负责团队名称，负责人未变不按任命拒绝
- Assertion scope: leaderId 未变化时按普通更新处理，不触发任命授权。

#### Scenario: 团队长改任或清空负责人被拒绝

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TeamTest/TeamServiceTest.java::修改团队：团队长改任负责人被拒绝，不查询目标用户
  - [X] pandora_server/src/com/pandora/server/tests/TeamTest/TeamServiceTest.java::修改团队：团队长清空负责人被拒绝
- Assertion scope: 团队长改任或清空负责人被 FORBIDDEN 拦截，且不查询目标用户。

#### Scenario: 团队长不能修改其他团队

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TeamTest/TeamServiceTest.java::修改团队：团队长不能修改其他团队
- Assertion scope: 团队长只能维护本人负责团队。

#### Scenario: 员工不能修改团队

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TeamTest/TeamServiceTest.java::修改团队：员工被拦截
  - [X] pandora_server/src/com/pandora/server/tests/TeamTest/TeamServiceTest.java::修改团队：员工基准无权时先 FORBIDDEN，不读团队
- Assertion scope: 员工修改团队返回 FORBIDDEN，且拒绝先于读取团队。

### Requirement: 团队模块提供组织关系事实

#### Scenario: 分别提供组织事实

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/TeamTest/TeamServiceTest.java::enabledTeamFactNeedsNoAuthorization
  - [x] pandora_server/src/com/pandora/server/tests/TeamTest/TeamServiceTest.java::departmentTeamIdsNeedNoAuthorization
- Assertion scope: 窄团队事实包含团队/部门/leader，部门有效团队ID列表正确，内部事实读取不鉴权
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：得到显式所属部门、负责人与当前成员单值事实，不返回历史关系集合，不把负责人自身归属复制成团队归属；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

### Requirement: 团队集合读取与团队数计数

#### Scenario: 成员关联不重复计数

- Test/check:
  - [ ] 覆盖缺口：无用例在真实库给同一团队挂多名成员后断言 `/api/teams/count` 仍为 1；`TeamServiceTest.java::团队数：取真实计数` 只 mock 仓储。
- Assertion scope: 无自动化断言。

#### Scenario: 逻辑删除不计

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/OrganizationBusinessIntegrationTest.java::cascadeSoftDeletePreservesRelationsAndOtherDepartment
- Assertion scope: 级联停用的团队不计入计数，其他部门团队仍计入（count=1）。

#### Scenario: 集合分页稳定

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/OrganizationBusinessIntegrationTest.java::memberFactBlocksRemovalAndRelationsAreBidirectional
  - [X] pandora_server/src/com/pandora/server/tests/OrganizationBusinessIntegrationTest.java::paginationBoundariesAndStableTraversal
- Assertion scope: 集合按显式顺序稳定翻页，成员关系变化不改变既有团队顺序。

### Requirement: 团队业务异常按统一错误族映射

#### Scenario: 团队失败按操作条件映射

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::teamCommands
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::teamCommandsReplacement
- Assertion scope: 部门负责人跨部门调任团队长后旧部门槽为空，新部门、团队及角色正确；目标团队leaderId断言待补；团队改任后旧/新负责人的部门、team及角色分别为员工/团队长；当前方法尚未断言目标leaderId及全局槽数
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：返回对应稳定 code 和 HTTP 状态，并保持所列数据效果；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 员工创建被拦截

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationRecordCommandsTest.java::unauthorizedCreationDoesNotReadTargets
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::baseNoPermissionReadsNothing
- Assertion scope: 员工创建部门/团队被拒且无组织仓储/命令交互；团队长/员工调用部门命令返回拒绝，用户/组织仓储及门闩均无交互
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：返回 `FORBIDDEN`，不因其关联部门或团队而放行；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 负责人不存在拒绝写入

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::organizationAuthorizationMissingTargets
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationRecordCommandsTest.java::missingWriteTargetsDistinguishGlobalAndScopedActors
- Assertion scope: 管理员遇缺失用户、部门、团队返回NOT_FOUND且不调用C；管理员改名缺目标404，部门老总缺目标403
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：返回 `NOT_FOUND`，不写入团队负责人，已有团队记录不被修改；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 字段非法先于授权

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationRecordCommandsTest.java::namesAndMissingDepartmentValidateBeforePermissionOrLookup
- Assertion scope: 空名称和缺部门在授权/查仓储前报字段校验，无仓储或命令交互
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：返回 `VALIDATION_FAILED` 并指明字段，不进入目标读取或权限判定；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 基准无权不读目标

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationRecordCommandsTest.java::unauthorizedCreationDoesNotReadTargets
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::baseNoPermissionReadsNothing
- Assertion scope: 员工创建部门/团队被拒且无组织仓储/命令交互；团队长/员工调用部门命令返回拒绝，用户/组织仓储及门闩均无交互
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：先返回 `FORBIDDEN`，不读取部门或团队；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 部门老总遇不存在部门或团队

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::organizationAuthorizationMissingTargets
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationRecordCommandsTest.java::missingWriteTargetsDistinguishGlobalAndScopedActors
- Assertion scope: 管理员遇缺失用户、部门、团队返回NOT_FOUND且不调用C；管理员改名缺目标404，部门老总缺目标403
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：返回 `FORBIDDEN`，不泄露目标存在性；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 管理员遇不存在目标

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::organizationAuthorizationMissingTargets
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationRecordCommandsTest.java::missingWriteTargetsDistinguishGlobalAndScopedActors
- Assertion scope: 管理员遇缺失用户、部门、团队返回NOT_FOUND且不调用C；管理员改名缺目标404，部门老总缺目标403
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：返回 `NOT_FOUND`，不写入团队或负责人；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 不合法负责人按校验失败处理

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::organizationAuthorizationTopExcluded
- Assertion scope: 管理员/创始人不能分配到部门/团队、任命为负责人或离职，字段和角色不变
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：返回 `VALIDATION_FAILED(400, userId)` 或按引用不存在返回 `NOT_FOUND`；合法现任负责人可调任释放原槽；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 创建缺少部门

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationRecordCommandsTest.java::namesAndMissingDepartmentValidateBeforePermissionOrLookup
- Assertion scope: 空名称和缺部门在授权/查仓储前报字段校验，无仓储或命令交互
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：返回 `VALIDATION_FAILED`，不创建团队；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 团队负责人与归属脏数据冲突

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::dirtyCandidateAndOldLeaderBlockReplacementWithoutMutation
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::organizationAuthorizationDirtySlotRejectedWithoutRepair
- Assertion scope: 脏旧负责人阻止替换；脏候选不能移动，候选/旧槽均保留且无C调用；操作者负责人槽与归属不一致时拒绝，不调用C
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：返回 `STATE_CONFLICT` 并报告事实，不自动清槽或改归属；读取不修复；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

### Requirement: 团队接口面

#### Scenario: 集合读取

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/OrganizationBusinessIntegrationTest.java::memberFactBlocksRemovalAndRelationsAreBidirectional
- Assertion scope: 集合读取返回 total/last/items 且数量与数据库一致。
- Coverage note: 未断言条目字段与统一响应包裹结构；`TeamControllerTest` 没有 GET 用例。

#### Scenario: 按名称过滤

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/OrganizationReadVisibilitySqliteTest.java::teamSummaryQueryFiltersByNameAndKeepsTotalInSamePredicate
- Assertion scope: 真实 SQL 中名称包含匹配；停用团队排除；`total` 与条目使用同一谓词；无匹配时 total=0。

#### Scenario: 员工创建被拦截

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TeamTest/TeamControllerTest.java::创建：无权限映射为 403
  - [X] pandora_server/src/com/pandora/server/tests/TeamTest/TeamServiceTest.java::创建团队：员工被拦截，不因其关联部门而放行
- Assertion scope: 接口层把无权限映射为 403，服务层不放行员工。

### Requirement: 团队创建与修改请求形状

#### Scenario: 创建必须给出部门

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TeamTest/TeamControllerTest.java::创建：缺少所属部门映射为 400，并指明字段
  - [X] pandora_server/src/com/pandora/server/tests/TeamTest/TeamServiceTest.java::创建团队：缺少所属部门时拒绝，并指明字段
- Assertion scope: 创建请求形状要求 deptId，缺失即 400。

#### Scenario: 创建时暂不任命负责人

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TeamTest/TeamControllerTest.java::创建：未提供负责人时允许暂不任命
  - [X] pandora_server/src/com/pandora/server/tests/TeamTest/TeamServiceTest.java::创建团队：负责人缺省或为 null 时允许暂不任命
  - [X] pandora_server/src/com/pandora/server/tests/TeamTest/TeamServiceTest.java::修改团队：暂不任命后可再指定负责人，并校验其职位与部门归属
- Assertion scope: 创建允许没有负责人；随后可通过修改接口补任命并执行职位与部门归属校验。

#### Scenario: 团队长改名复用修改接口

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TeamTest/TeamServiceTest.java::修改团队：团队长可改本人负责团队名称，负责人未变不按任命拒绝
- Assertion scope: 改名走同一修改接口，不新增专用接口。

### Requirement: 改属请求在接口层被拒绝

#### Scenario: 修改请求携带部门标识

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TeamTest/TeamControllerTest.java::修改：请求携带部门标识时按改属拒绝，返回 403
  - [X] pandora_server/src/com/pandora/server/tests/TeamTest/TeamServiceTest.java::修改团队：请求携带部门标识按改属拒绝，管理员也不例外
  - [X] pandora_server/src/com/pandora/server/tests/OrganizationBusinessIntegrationTest.java::departmentHeadAndTeamAssignmentBoundaries
  - [X] pandora_server/src/com/pandora/server/tests/OrganizationBusinessIntegrationTest.java::specRequiresRejectingExplicitNullDepartmentField
- Assertion scope: 请求体出现 deptId（含显式 null）都按改属拒绝 403，团队名称等字段不被改写。

#### Scenario: 修改请求不携带部门标识

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TeamTest/TeamControllerTest.java::修改：不带部门标识时成功，返回团队详情
  - [X] pandora_server/src/com/pandora/server/tests/OrganizationBusinessIntegrationTest.java::specRequiresRejectingExplicitNullDepartmentField
- Assertion scope: 不带 deptId 的修改正常返回团队详情；显式 null 仍被拒绝，说明判据是字段出现而非取值。

#### Scenario: 管理员也不能改属

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/OrganizationBusinessIntegrationTest.java::departmentHeadAndTeamAssignmentBoundaries
  - [X] pandora_server/src/com/pandora/server/tests/TeamTest/TeamServiceTest.java::修改团队：请求携带部门标识按改属拒绝，管理员也不例外
- Assertion scope: 以管理员 Bearer 提交改属同样 403。

### Requirement: 团队摘要与详情的字段按场景取用

#### Scenario: 摘要含显式部门

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/integration/OrganizationSummaryQueryTest.java::团队集合读取只取摘要列（含显式部门），并由数据库按名称与标识排序
- Assertion scope: 摘要查询只取摘要列（含显式 deptId），排序由数据库完成。
- Coverage note: 只到仓储投影，API 条目的 teamId/teamName/leaderId/deptId 未逐字段断言。

#### Scenario: 详情补充名称与状态

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/FrontendCredentialFlowMysqlTest.java::realSessionsConnectBusinessFlowsAndAreRevokedAfterPasswordResetAndLogout
- Assertion scope: 详情返回 leaderId/leaderName 等补充字段。
- Coverage note: deptName/status/createdAt 以及与集合条目同标识的断言缺失。

#### Scenario: 负责人多部门仍按显式归属

- Test/check:
  - [ ] 覆盖缺口：没有「负责人挂多部门 + 详情 deptId 仍取团队显式部门」的用例。
- Assertion scope: 无自动化断言。

### Requirement: 团队集合读取与计数的分页判据

#### Scenario: 客户端可判断末页

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/OrganizationBusinessIntegrationTest.java::memberFactBlocksRemovalAndRelationsAreBidirectional
  - [X] pandora_server/src/com/pandora/server/tests/OrganizationBusinessIntegrationTest.java::paginationBoundariesAndStableTraversal
  - [X] pandora_server/src/com/pandora/server/tests/TeamTest/TeamServiceTest.java::readTeamsAcceptsMaximumPageSizeAndEmptyResult
  - [X] pandora_server/src/com/pandora/server/tests/TeamTest/TeamServiceTest.java::readTeamsAcceptsFivePointPageSizes
- Assertion scope: 响应同时给出 total 与 last，客户端可判断末页；页大小 100 且无结果时 total=0、last=true。 补充服务层size=1、2、50、99、100，总数100时保留size/total，last仅在size=100为true；仓储为替身。

#### Scenario: 成员关联不重复计数

- Test/check:
  - [ ] 覆盖缺口：无真实库「一团队多成员后 count 仍为 1」的断言。
- Assertion scope: 无自动化断言。

#### Scenario: 计数与集合总数一致

- Test/check:
  - [ ] 覆盖缺口：没有同一查看范围内同时断言 `/api/teams/count` 与集合 `total` 相等的用例。
- Assertion scope: 无自动化断言。

### Requirement: 组织接口使用共享认证和零起始分页

#### Scenario: 第一页与无效页码

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/OrganizationBusinessIntegrationTest.java::paginationBoundariesAndStableTraversal
- Assertion scope: teams 的 page=-1/size=0/size=101/page=abc 都返回 400。
- Coverage note: 「省略 page 读第 0 页」只对 departments 断言。

#### Scenario: 空结果与超出末页

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/OrganizationBusinessIntegrationTest.java::paginationBoundariesAndStableTraversal
- Assertion scope: 超出末页返回空 items 且 last=true，departments 与 teams 都验证。

## 缺口汇总

- 负责人多部门与团队显式归属（`负责人有多个部门关系`、`负责人多部门仍按显式归属`）。
- 负责人任命后职位与矩阵行不变（`负责人任命不改变职位`）。
- leader=null 团队的维护范围（`负责人为空不扩大维护范围`）。
- 团队侧锁后最新职位复核（`锁后职位不合格被拒`）。
- 真实库计数：多成员不重复计数、count 与集合 total 一致（`成员关联不重复计数` ×2、`计数与集合总数一致`）。
- 团队集合 name 过滤（`按名称过滤`）。

以上缺口已在本轮补测，见随后的提交与验证记录。

### Requirement: 团队负责人命令接口

#### Scenario: 任命团队负责人

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::teamCommands
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::teamCommandsReplacement
- Assertion scope: 部门负责人跨部门调任团队长后旧部门槽为空，新部门、团队及角色正确；目标团队leaderId断言待补；团队改任后旧/新负责人的部门、team及角色分别为员工/团队长；当前方法尚未断言目标leaderId及全局槽数
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：目标团队负责人写入该用户，用户部门为团队部门、团队为本团队、角色为团队长，原槽位释放；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 改任团队负责人

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::teamCommandsReplacement
- Assertion scope: 团队改任后旧/新负责人的部门、team及角色分别为员工/团队长；当前方法尚未断言目标leaderId及全局槽数
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：甲的负责人槽清空并派生员工，乙取得唯一负责人槽；团队始终只有一个负责人；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 清空团队负责人

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::teamCommandsClearAndNoop
- Assertion scope: 清团队负责人后成员归属保留、角色员工，重复解除不调用C
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：负责人槽清空，原负责人保留团队与部门归属、角色为员工；重复清空幂等成功；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 创建与修改不写负责人

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelJsonTest.java::forbiddenFieldsIncludingNullAreRejected
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationRecordCommandsTest.java::nameOnlyRenamePreservesAppointmentsAndDoesNotCorrectResources
- Assertion scope: 组织创建/改名的leaderId即使null也被拒绝；名称修改保留原负责人和部门，不调用C
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：整单返回 400 `VALIDATION_FAILED(leaderId)`，不创建/修改团队，不静默忽略；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 负责人命令授权

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::organizationAuthorizationDepartmentHeadOwnScope
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::organizationAuthorizationTeamLeadCannotAppoint
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::departmentHeadCannotTransferForeignLeaderOrMember
- Assertion scope: 部门老总可任命本部门团队负责人；团队长任命被拒；部门老总不能调入外部门人员/负责人
- Coverage note: A缺口：部门任免仅全局角色、团队任免源/目标所有组合及完整错误字段矩阵；不能用分配操作证明全部任命授权。

#### Scenario: 负责人命令失败整体回滚

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelSqliteTest.java::repairFailureRollsBackAffiliationAndSlot
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelSqliteTest.java::databaseFailureRollsBackArchiveAndLeaderSlots
- Assertion scope: 真实事务中C失败后用户团队/角色和团队负责人槽回滚；数据库trigger中止团队停用时部门状态、用户team及负责人槽均回滚
- Coverage note: A本地覆盖仅限上述 Assertion scope，未列明的本地断言仍待补；跨模块联合验收还需检查：团队负责人、用户归属、角色、任务与通知全部回滚，不留下半写负责人。

### Requirement: 团队停用不归档部门任务

#### Scenario: 停用团队只清理团队层

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::teamCommandsDeleteIncludesDeparted
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/TaskHandoverNotificationMysqlTest.java::teamDisableRefreshesHandoverReviewer
- Assertion scope: 全部成员（含离职人员）失去团队字段，团队负责人槽清空，仍保留部门字段；部门与任务不变，既有通知按当前审核资格刷新且不新增事件
- Coverage note: 复用既有业务场景；本行核对范围见 Assertion scope。

#### Scenario: 部门任务不被团队停用归档

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::teamCommandsDeleteIncludesDeparted
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/TaskHandoverNotificationMysqlTest.java::teamDisableRefreshesHandoverReviewer
- Assertion scope: 任务仍按正常状态与权限读取，不进入归档区，不因团队停用失去部门归属
- Coverage note: 复用既有业务场景；本行核对范围见 Assertion scope。

#### Scenario: 停用幂等且不改历史

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::teamCommandsDeleteIncludesDeparted
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/TaskHandoverNotificationMysqlTest.java::teamDisableRefreshesHandoverReviewer
- Assertion scope: 只完成一次失效与清槽，历史关系、通知读态与处理结果不被重置
- Coverage note: 复用既有业务场景；本行核对范围见 Assertion scope。

### Requirement: 团队负责人单一槽位

#### Scenario: 改任清空旧槽位

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::teamCommandsReplacement
- Assertion scope: 团队改任后旧/新负责人的部门、team及角色分别为员工/团队长；当前方法尚未断言目标leaderId及全局槽数
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：甲失去 T 的负责人槽，乙取得 T 的负责人槽，团队只有一个负责人；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 跨组织任命清空原槽位

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::teamCommands
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::teamCommandsReplacement
- Assertion scope: 部门负责人跨部门调任团队长后旧部门槽为空，新部门、团队及角色正确；目标团队leaderId断言待补；团队改任后旧/新负责人的部门、team及角色分别为员工/团队长；当前方法尚未断言目标leaderId及全局槽数
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：乙原团队负责人槽被清空，乙只保留 T 的负责人槽与归属；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 普通成员栈释放领导角色

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::teamCommands
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::teamCommandsReplacement
- Assertion scope: 部门负责人跨部门调任团队长后旧部门槽为空，新部门、团队及角色正确；目标团队leaderId断言待补；团队改任后旧/新负责人的部门、team及角色分别为员工/团队长；当前方法尚未断言目标leaderId及全局槽数
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：团队负责人槽和不再匹配的旧团队归属同事务释放，角色派生员工；新归属仍满足单值与部门一致性；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 团队负责人用户归属不匹配被拒

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::dirtyCandidateAndOldLeaderBlockReplacementWithoutMutation
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::organizationAuthorizationDirtySlotRejectedWithoutRepair
- Assertion scope: 脏旧负责人阻止替换；脏候选不能移动，候选/旧槽均保留且无C调用；操作者负责人槽与归属不一致时拒绝，不调用C
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：返回 `VALIDATION_FAILED` 并定位字段，不写入团队负责人或用户归属；合法调任须在同一事务重写 团队/部门 并释放旧槽；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

### Requirement: 团队删除清团队保留部门

#### Scenario: 团队删除保部门与任务

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::teamCommandsDeleteIncludesDeparted
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::archivedTargetsAreNotAssignableAndNoopDeletionDoesNotDispatch
- Assertion scope: 团队停用清在职及离职成员team，部门字段及部门状态保留；重复团队/部门删除不调用C，已停用/归档组织不能再分配
- Coverage note: A本地覆盖仅限上述 Assertion scope，未列明的本地断言仍待补；跨模块联合验收还需检查：团队成员团队字段与负责人槽清空、部门字段保留，原部门任务不归档、不改状态，团队记录保留为历史。

#### Scenario: 团队删除后审核人重算

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::teamCommandsDeleteIncludesDeparted
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::archivedTargetsAreNotAssignableAndNoopDeletionDoesNotDispatch
- Assertion scope: 团队停用清在职及离职成员team，部门字段及部门状态保留；重复团队/部门删除不调用C，已停用/归档组织不能再分配
- Coverage note: A本地覆盖仅限上述 Assertion scope，未列明的本地断言仍待补；跨模块联合验收还需检查：当前任务负责人若仍属部门不负顺延，审核人按部门负责人/创始人重算，通知关系刷新。

#### Scenario: 团队删除幂等

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::teamCommandsDeleteIncludesDeparted
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::archivedTargetsAreNotAssignableAndNoopDeletionDoesNotDispatch
- Assertion scope: 团队停用清在职及离职成员team，部门字段及部门状态保留；重复团队/部门删除不调用C，已停用/归档组织不能再分配
- Coverage note: A本地覆盖仅限上述 Assertion scope，未列明的本地断言仍待补；跨模块联合验收还需检查：只执行一次团队层清理；若部门已归档则按部门归档优先处理，任务仍保留、无普通顺延、无历史通知补投。

### Requirement: 团队记录与负责人任命

#### Scenario: 团队记录含可空负责人

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::teamCommands
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::teamCommandsReplacement
- Assertion scope: 部门负责人跨部门调任团队长后旧部门槽为空，新部门、团队及角色正确；目标团队leaderId断言待补；团队改任后旧/新负责人的部门、team及角色分别为员工/团队长；当前方法尚未断言目标leaderId及全局槽数
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：该团队记录包含标识、名称、所属部门与可为空的负责人字段；创建请求不携带负责人；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 负责人引用有效用户

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::organizationAuthorizationMissingTargets
- Assertion scope: 全局操作者遇不存在用户返回NOT_FOUND且无C调用
- Coverage note: A缺口：明确断言已有部门负责人及记录全部不变仍待补。

#### Scenario: 负责人职位不是团队长

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::teamCommands
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::teamCommandsReplacement
- Assertion scope: 部门负责人跨部门调任团队长后旧部门槽为空，新部门、团队及角色正确；目标团队leaderId断言待补；团队改任后旧/新负责人的部门、team及角色分别为员工/团队长；当前方法尚未断言目标leaderId及全局槽数
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：返回 `VALIDATION_FAILED(userId)`，不写入团队负责人；合法在职员工、现任部门老总或其他负责人可经调任释放原槽位并派生团队长；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 部门老总不能兼任团队负责人

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::teamCommands
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::teamCommandsReplacement
- Assertion scope: 部门负责人跨部门调任团队长后旧部门槽为空，新部门、团队及角色正确；目标团队leaderId断言待补；团队改任后旧/新负责人的部门、team及角色分别为员工/团队长；当前方法尚未断言目标leaderId及全局槽数
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：请求按非法字段拒绝；经团队负责人命令显式先释放部门槽后可合法转任团队长；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 团队负责人归属必须匹配

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::dirtyCandidateAndOldLeaderBlockReplacementWithoutMutation
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::organizationAuthorizationDirtySlotRejectedWithoutRepair
- Assertion scope: 脏候选/旧负责人和操作者归属槽不一致时拒绝；候选/槽不变，无C
- Coverage note: A缺口：每个部门/team/职位失配组合及迁移预检同一不变量的联合矩阵待补。
