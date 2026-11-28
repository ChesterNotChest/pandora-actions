# backend--user-team Test Plan

Spec: [spec.md](spec.md)

Mapping only. `[X]` 表示对应测试已核对存在；`[ ]` 表示尚无确认覆盖。勾选不代表最近一次运行结果，运行结果见测试日志与 CI。

## Current Mapping

### Requirement: 单值团队归属为唯一权威

#### Scenario: 单值字段读取

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::teamAssignments
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::teamAssignmentsSameTeamDemotes
- Assertion scope: 跨团队移动同步新部门、唯一团队及员工角色；本团队负责人落普通栈后清槽、角色员工
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：团队归属只来自 `app_user.team_id`，最多一个团队，且团队所属部门等于用户部门；不返回关系行数组或第二套团队集合；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 旧关系表不存在

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationMigrationMysqlTest.java::exportAllRowsOnceAndUnresolvedBlocks
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationMigrationMysqlTest.java::emptyBaselinePreflightAndForwardRecovery
- Assertion scope: 隔离MySQL源码断言退役后旧关系表不存在、导出幂等，部分DROP后可前向恢复
- Coverage note: A缺口：旧表全部索引/外键消失及所有运行时无旧表查询需再补结构检查；未运行MySQL，不能声明迁移已验证。

#### Scenario: 旧关系行不参与当前事实

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::teamAssignments
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::teamAssignmentsSameTeamDemotes
- Assertion scope: 跨团队移动同步新部门、唯一团队及员工角色；本团队负责人落普通栈后清槽、角色员工
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：这些行只进入迁移审计与裁决，不被运行时读取、合并或回退为当前归属；迁移完成后表被删除；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

### Requirement: 团队归属命令

#### Scenario: 分配团队到普通栈

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::teamAssignments
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::teamAssignmentsSameTeamDemotes
- Assertion scope: 跨团队移动同步新部门、唯一团队及员工角色；本团队负责人落普通栈后清槽、角色员工
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：用户 `team_id` 写入该团队、`department_id` 派生为团队所属部门、全部负责人槽释放、角色为员工，返回更新后的单值归属；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 同团队普通成员幂等

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::teamAssignmentsNoopDoesNotRepair
- Assertion scope: 完整同团队普通状态重复分配不调用C
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：返回成功，不产生写库或修正副作用，不新增关系行；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 团队负责人同组织降任

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::teamAssignmentsSameTeamDemotes
- Assertion scope: 本团队负责人落普通栈后清槽、角色员工
- Coverage note: A本地覆盖仅限上述 Assertion scope，未列明的本地断言仍待补；跨模块联合验收还需检查：这是真实降任：T 负责人槽释放、用户落 T 团队普通栈、部门为 T 的部门、角色为员工，触发组织事实修正与通知刷新。

#### Scenario: 部门负责人拖入团队普通栈

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::teamAssignments
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::teamAssignmentsSameTeamDemotes
- Assertion scope: 跨团队移动同步新部门、唯一团队及员工角色；本团队负责人落普通栈后清槽、角色员工
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：D 负责人槽释放、用户 `department_id=D`、`team_id=T`、角色为员工；一条命令完成，不允许保留部门负责人槽；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 跨部门换团队派生部门

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::teamAssignments
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::teamAssignmentsSameTeamDemotes
- Assertion scope: 跨团队移动同步新部门、唯一团队及员工角色；本团队负责人落普通栈后清槽、角色员工
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：同一事务写入 `department_id=D2` 与 `team_id=T2`，旧部门归属被替换，不保留两个部门或两个团队；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 移除团队保留部门

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::teamAssignmentsRemovalRetainsDepartment
- Assertion scope: 移除团队释放团队领导槽，保留部门并降员工
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：`team_id` 为空、部门保留；若用户是团队负责人则释放该槽并派生员工；重复清空完整目标状态仍成功且不重复修正；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 空团队时部门负责人不被误降

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::teamRemovalDoesNotDemoteDepartmentHead
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::teamRemovalRejectsEmptyFieldWithResidualLeaderSlot
- Assertion scope: 无team的合法部门负责人清团队仍保留部门归属（槽保留待直接断言）/角色，无C调用；空团队但残留团队槽时返回STATE_CONFLICT，原字段/角色/槽不变，已取得用户锁且无C调用
- Coverage note: A本地覆盖仅限上述 Assertion scope，未列明的本地断言仍待补；跨模块联合验收还需检查：返回成功且为 无变化操作：部门负责人槽、部门和部门老总角色保持不变，不触发降任或通知修正。

#### Scenario: 移除普通团队成员

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::teamAssignmentsRemovalRetainsDepartment
- Assertion scope: 移除团队释放团队领导槽，保留部门并降员工
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：只清 `team_id`、保留部门、角色仍为员工；不释放部门负责人槽（该用户没有）；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 释放旧团队负责人槽

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::teamAssignments
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::teamAssignmentsSameTeamDemotes
- Assertion scope: 跨团队移动同步新部门、唯一团队及员工角色；本团队负责人落普通栈后清槽、角色员工
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：T1 负责人槽释放，用户只保留 T2 与派生部门，角色为员工；普通团队命令不保留任何负责人槽；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 团队命令失败回滚

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelSqliteTest.java::repairFailureRollsBackAffiliationAndSlot
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelSqliteTest.java::databaseFailureRollsBackArchiveAndLeaderSlots
- Assertion scope: 真实事务中C失败后用户团队/角色和团队负责人槽回滚；数据库trigger中止团队停用时部门状态、用户team及负责人槽均回滚
- Coverage note: A本地覆盖仅限上述 Assertion scope，未列明的本地断言仍待补；跨模块联合验收还需检查：团队、部门、负责人槽、角色、任务与通知全部回滚，用户保持命令前完整状态。

#### Scenario: 根用户拒绝

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::organizationAuthorizationTopExcluded
- Assertion scope: 管理员/创始人不能分配到部门/团队、任命为负责人或离职，字段和角色不变
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：返回 `VALIDATION_FAILED(userId)`，不写入团队、部门或角色；顶层用户只能只读展示；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 归档团队拒绝

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::departmentCommandsArchiveIncludesDeparted
- Assertion scope: 部门及下属团队失效，在职和离职成员归属清空；其他部门不变，C收到已删除部门排除集合
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：无条件授权者返回 `NOT_FOUND`，目标依赖授权者返回 `FORBIDDEN`，不写入归属；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 旧端点不可用

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelHttpTest.java::retiredRoutesAre404
- Assertion scope: 旧部门/团队关系GET/POST/DELETE均404且无服务写入
- Coverage note: B/D/E契约生成与展示部分：返回 404，不读取、写入或回退到用户字段/旧关系表；OpenAPI 与生成客户端不存在这些 操作定义。

#### Scenario: 旧载荷拒绝

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelHttpTest.java::unknownAndRetiredFieldsFailBeforeServices
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelJsonTest.java::forbiddenFieldsIncludingNullAreRejected
- Assertion scope: 部门归属命令的teamId/position/role/leaderId/extra即使null也400并定位字段；部门改名leaderId仅断言400，团队改名deptId仅断言403，服务无交互，服务无交互；资料角色/归属字段及组织leader字段即使null也拒绝，团队改属字段拒绝
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：整单返回 400 `VALIDATION_FAILED` 并定位字段，不采用已知字段、不静默忽略；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 无双写

- Test/check:
  - [x] python -c "from pathlib import Path; r=Path('pandora_server/src/com/pandora/server'); forbidden=('UserDepartmentRepository','UserTeamRepository','UserDepartmentService','UserTeamService'); assert not [(str(p),x) for p in r.rglob('*.java') if 'tests' not in p.parts and p.name != 'TargetSchemaContractValidator.java' for x in forbidden if x in p.read_text(encoding='utf-8')]"
- Assertion scope: 非测试运行时Java源码不引用旧关系仓储/服务；仅静态检查旧模型退役，不检查生成客户端。
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：只写 `app_user.team_id`、必要的派生部门与负责人清理，不写任何关系表、不保留旧字段别名或双写补偿；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

### Requirement: 团队归属命令授权与错误

#### Scenario: 团队长维护本团队

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::organizationAuthorizationTeamLeadOwnAndForeign
- Assertion scope: 团队长可从池分配和移除本人团队员工，跨团队拒绝
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：在本团队范围内执行成功；写入后部门与团队一致，负责人槽不重复；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 团队长越界

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::organizationAuthorizationSourceAndTarget
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::organizationAuthorizationTeamLeadOwnAndForeign
- Assertion scope: 部门老总不能把其他部门人员移入本人部门，源状态不变且无C调用；团队长可从池分配和移除本人团队员工，跨团队拒绝
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：返回 `FORBIDDEN`，不读取或改写目标归属，不因同部门放行；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 部门老总维护本部门团队

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::organizationAuthorizationDepartmentHeadOwnScope
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::organizationAuthorizationSourceAndTarget
- Assertion scope: 本部门团队分配/任命成功，跨部门分配被拒；不能把外部门成员移入本人部门
- Coverage note: A缺口：跨部门团队目标的分配/移除命令全矩阵尚未逐项覆盖。

#### Scenario: 员工拒绝

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::teamBaseNoPermissionReadsNothing
- Assertion scope: 员工调用团队分配及移除均403，目标读取前拒绝；用户/组织仓储、门闩及C无交互
- Coverage note: A缺口：先读组织事实再写的连续调用尚未断言；同部门/同团队上下文通过基准角色拒绝，但未独立建夹具。

#### Scenario: 目标用户或团队不存在

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::organizationAuthorizationMissingTargets
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationRecordCommandsTest.java::missingWriteTargetsDistinguishGlobalAndScopedActors
- Assertion scope: 管理员遇缺失用户、部门、团队返回NOT_FOUND且不调用C；管理员改名缺目标404，部门老总缺目标403
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：返回 `NOT_FOUND`，不写入团队、部门或负责人槽；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 部门负责人经团队命令降任

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::teamAssignments
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::teamAssignmentsSameTeamDemotes
- Assertion scope: 跨团队移动同步新部门、唯一团队及员工角色；本团队负责人落普通栈后清槽、角色员工
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：同一命令释放其部门负责人槽、写目标团队与派生部门、角色为员工，不拒绝、不保留双槽；无需先调用 DELETE 负责人；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 负责人命令才可任命

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::teamAssignments
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::teamAssignmentsSameTeamDemotes
- Assertion scope: 跨团队移动同步新部门、唯一团队及员工角色；本团队负责人落普通栈后清槽、角色员工
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：该命令只落团队普通栈、角色为员工；负责人必须另行调用 `PUT /api/teams/{teamId}/leader`；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 并发冲突回滚

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelSqliteTest.java::repairFailureRollsBackAffiliationAndSlot
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelSqliteTest.java::databaseFailureRollsBackArchiveAndLeaderSlots
- Assertion scope: 真实事务中C失败后用户团队/角色和团队负责人槽回滚；数据库trigger中止团队停用时部门状态、用户team及负责人槽均回滚
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：按用户 → 部门 → 团队锁序串行；后进入者按已提交事实重判，失败者整体回滚，不留下多个负责人槽或部门/团队不一致；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 修正失败整体回滚

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelSqliteTest.java::repairFailureRollsBackAffiliationAndSlot
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelSqliteTest.java::databaseFailureRollsBackArchiveAndLeaderSlots
- Assertion scope: 真实事务中C失败后用户团队/角色和团队负责人槽回滚；数据库trigger中止团队停用时部门状态、用户team及负责人槽均回滚
- Coverage note: A本地覆盖仅限上述 Assertion scope，未列明的本地断言仍待补；跨模块联合验收还需检查：团队、部门、负责人槽、任务与通知全部回滚，不留下半写归属。

### Requirement: 团队成员当前事实查询

#### Scenario: 按团队查询当前成员

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelSqliteTest.java::realMemberQueryFiltersDepartedAndArchive
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelSqliteTest.java::effectiveFactsRequireCurrentRoleSlotAffiliationAndStatus
- Assertion scope: 按部门/team分页包含在职成员；离职后不包含，持久化部门历史仍在；真实仓储下领导事实/成员/归属有效；离职或角色/归属失配后不再授予团队负责人资格
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：返回 `team_id` 等于该团队且在职的用户分页，条目含单个团队与派生部门字段，不含关系行或第二团队；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 用户详情单值展示

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserTest/UserServiceTest.java::detailReturnsActiveAffiliationProjection
- Assertion scope: 用户详情返回单个department/team投影
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：`team` 为单个对象或 null，且团队对象含所属部门标识；不返回 `teams` 数组；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 旧查询不可用

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelHttpTest.java::retiredRoutesAre404
- Assertion scope: 旧部门/团队关系GET/POST/DELETE均404且无服务写入
- Coverage note: B/D/E契约生成与展示部分：返回 404，不回退到用户字段、旧关系表或客户端缓存。

#### Scenario: 归档团队成员不返回

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelSqliteTest.java::realMemberQueryFiltersDepartedAndArchive
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelSqliteTest.java::effectiveFactsRequireCurrentRoleSlotAffiliationAndStatus
- Assertion scope: 按部门/team分页包含在职成员；离职后不包含，持久化部门历史仍在；真实仓储下领导事实/成员/归属有效；离职或角色/归属失配后不再授予团队负责人资格
- Coverage note: A本地覆盖仅限上述 Assertion scope，未列明的本地断言仍待补；跨模块联合验收还需检查：该用户不出现在团队成员查询与用户详情有效归属中；历史任务/审计仍保留。

#### Scenario: 读取不授权写

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::teamBaseNoPermissionReadsNothing
- Assertion scope: 员工调用团队分配及移除均403，目标读取前拒绝；用户/组织仓储、门闩及C无交互
- Coverage note: A缺口：先读组织事实再写的连续调用尚未断言；同部门/同团队上下文通过基准角色拒绝，但未独立建夹具。

### Requirement: 旧团队关系模型退役与审计迁移

#### Scenario: 导出旧行到审计

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationMigrationMysqlTest.java::exportAllRowsOnceAndUnresolvedBlocks
- Assertion scope: 有效/失效旧部门和团队共4行幂等导出；未裁决阻止加列，具名裁决后回填角色/归属并退役旧表，审计仍保留
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：每行以 `business_audit_log` 记录保留用户、团队、旧 disabled 与时间，审计写入成功后才允许后续 DDL；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 多团队异常未裁决中止

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationMigrationMysqlTest.java::exportAllRowsOnceAndUnresolvedBlocks
  - [x] scripts/ci/tests/test_organization_migration.py::MigrationGate.test_inactive_organization_slots_require_explicit_decision
- Assertion scope: 纯预检中停用部门/团队残留槽均必须裁决，明确USE_TEAM后不保留原领导槽； 导出全部有效/失效旧行、未裁决时V49在加列前失败，具名裁决后成功
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：迁移在任何团队列收紧或删表前失败，报告用户与旧行，不自动择一；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 裁决后迁移成功并删表

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationMigrationMysqlTest.java::exportAllRowsOnceAndUnresolvedBlocks
- Assertion scope: 有效/失效旧部门和团队共4行幂等导出；未裁决阻止加列，具名裁决后回填角色/归属并退役旧表，审计仍保留
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：单值团队写入、旧表导出、旧表删除、旧代码引用移除在同一发布序列完成；目标 结构 无 `user_team`；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 迁移失败不开放

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/shared/OrganizationSchemaReadinessTest.java::legacyOrIncompleteSchemaFailsClosed
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationMigrationMysqlTest.java::emptyBaselinePreflightAndForwardRecovery
- Assertion scope: 旧表或未完成标记使启动检查失败；隔离库V1至48→预检→49；无V50或残留task.disabled在DROP前阻断；部分DROP恢复、重复迁移后两旧表和临时状态表不存在
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：应用启动失败或健康检查拒绝开放，不进入“旧表仍可读/新字段半写”的半模型状态；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 旧代码路径不存在

- Test/check:
  - [x] python -c "from pathlib import Path; r=Path('pandora_server/src/com/pandora/server'); forbidden=('UserDepartmentRepository','UserTeamRepository','UserDepartmentService','UserTeamService'); assert not [(str(p),x) for p in r.rglob('*.java') if 'tests' not in p.parts and p.name != 'TargetSchemaContractValidator.java' for x in forbidden if x in p.read_text(encoding='utf-8')]"
- Assertion scope: 非测试运行时Java源码不引用旧关系仓储/服务；仅静态检查旧模型退役，不检查生成客户端。
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：不存在 `UserTeam`、`user_team`、`/api/users/{userId}/teams` 或旧 操作定义 的运行时引用；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 启动检查旧表存在失败

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/shared/OrganizationSchemaReadinessTest.java::legacyOrIncompleteSchemaFailsClosed
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationMigrationMysqlTest.java::emptyBaselinePreflightAndForwardRecovery
- Assertion scope: 旧表或未完成标记使启动检查失败；隔离库V1至48→预检→49；无V50或残留task.disabled在DROP前阻断；部分DROP恢复、重复迁移后两旧表和临时状态表不存在
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：启动检查失败并给出明确 结构 错误，不提供降级读取或兼容开关；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。
