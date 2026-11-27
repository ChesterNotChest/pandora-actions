# backend--user-department Test Plan

Spec: [spec.md](spec.md)

Mapping only. `[X]` 表示对应测试已核对存在；`[ ]` 表示尚无确认覆盖。勾选不代表最近一次运行结果，运行结果见测试日志与 CI。

## Current Mapping

### Requirement: 单值部门归属为唯一权威

#### Scenario: 单值字段读取

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::departmentAssignments
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::departmentAssignmentsSameDepartmentDemotes
- Assertion scope: 团队成员跨部门移动后仅保留新部门，团队为空且角色员工；本部门负责人落本部门普通栈时清原槽、角色员工并调用一次C
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：部门归属只来自 `app_user.department_id`，最多一个部门，不返回关系行数组或第二套部门集合；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 旧关系表不存在

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationMigrationMysqlTest.java::exportAllRowsOnceAndUnresolvedBlocks
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationMigrationMysqlTest.java::emptyBaselinePreflightAndForwardRecovery
- Assertion scope: 隔离MySQL源码断言退役后旧关系表不存在、导出幂等，部分DROP后可前向恢复
- Coverage note: A缺口：旧表全部索引/外键消失及所有运行时无旧表查询需再补结构检查；未运行MySQL，不能声明迁移已验证。

#### Scenario: 旧关系行不参与当前事实

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::departmentAssignments
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::departmentAssignmentsSameDepartmentDemotes
- Assertion scope: 团队成员跨部门移动后仅保留新部门，团队为空且角色员工；本部门负责人落本部门普通栈时清原槽、角色员工并调用一次C
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：这些行只进入迁移审计与裁决，不被运行时读取、合并或回退为当前归属；迁移完成后表被删除；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

### Requirement: 部门归属命令

#### Scenario: 分配部门到直属普通栈

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::departmentAssignments
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::departmentAssignmentsSameDepartmentDemotes
- Assertion scope: 团队成员跨部门移动后仅保留新部门，团队为空且角色员工；本部门负责人落本部门普通栈时清原槽、角色员工并调用一次C
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：用户 `department_id` 写入该部门、`team_id` 为空、全部负责人槽释放、角色为员工，返回更新后的单值归属；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 同部门普通成员幂等

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::departmentAssignmentsNoop
- Assertion scope: 完整同部门直属普通状态重复分配不调用C
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：返回成功，不产生写库或修正副作用，不新增关系行；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 部门负责人同组织降任

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::departmentAssignmentsSameDepartmentDemotes
- Assertion scope: 本部门负责人落本部门普通栈时清原槽、角色员工并调用一次C
- Coverage note: A本地覆盖仅限上述 Assertion scope，未列明的本地断言仍待补；跨模块联合验收还需检查：这是真实降任：D 负责人槽释放、用户落 D 部门直属普通栈、团队为空、角色为员工，触发组织事实修正与通知刷新。

#### Scenario: 团队成员拖到部门直属

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::departmentAssignments
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::departmentAssignmentsSameDepartmentDemotes
- Assertion scope: 团队成员跨部门移动后仅保留新部门，团队为空且角色员工；本部门负责人落本部门普通栈时清原槽、角色员工并调用一次C
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：用户 `team_id` 清空、部门仍为 D、角色为员工；若其仍是团队负责人则同时释放团队负责人槽，只经这一条命令完成；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 换部门清空不匹配团队

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::dirtyCandidateAndOldLeaderBlockReplacementWithoutMutation
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::organizationAuthorizationDirtySlotRejectedWithoutRepair
- Assertion scope: 脏旧负责人阻止替换；脏候选不能移动，候选/旧槽均保留且无C调用；操作者负责人槽与归属不一致时拒绝，不调用C
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：`department_id=D2`、`team_id` 清空，原部门/团队负责人槽如指向该用户则释放，事务内完成；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 移除部门回池

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::departmentAssignmentsPoolAndNoop
- Assertion scope: 移除部门回池后两个字段为空，重复移除不调用C
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：用户部门与团队均为空、全部负责人槽释放、角色为员工，重复清空完整目标状态仍成功且不重复修正；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 释放部门负责人槽

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::departmentAssignments
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::departmentAssignmentsSameDepartmentDemotes
- Assertion scope: 团队成员跨部门移动后仅保留新部门，团队为空且角色员工；本部门负责人落本部门普通栈时清原槽、角色员工并调用一次C
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：D1 负责人槽清空，用户只保留 D2 单值归属、团队为空，角色为员工；不允许保留两个部门或负责人槽；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 释放团队负责人槽

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::departmentAssignments
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::departmentAssignmentsSameDepartmentDemotes
- Assertion scope: 团队成员跨部门移动后仅保留新部门，团队为空且角色员工；本部门负责人落本部门普通栈时清原槽、角色员工并调用一次C
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：T1 负责人槽清空、旧团队归属清空，用户按目标部门直属普通成员保存，角色为员工；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 部门命令失败回滚

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelSqliteTest.java::repairFailureRollsBackAffiliationAndSlot
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelSqliteTest.java::databaseFailureRollsBackArchiveAndLeaderSlots
- Assertion scope: 真实事务中C失败后用户团队/角色和团队负责人槽回滚；数据库trigger中止团队停用时部门状态、用户team及负责人槽均回滚
- Coverage note: A本地覆盖仅限上述 Assertion scope，未列明的本地断言仍待补；跨模块联合验收还需检查：部门、团队、负责人槽、角色、任务与通知全部回滚，用户保持命令前完整状态。

#### Scenario: 根用户拒绝

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::organizationAuthorizationTopExcluded
- Assertion scope: 管理员/创始人不能分配到部门/团队、任命为负责人或离职，字段和角色不变
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：返回 `VALIDATION_FAILED(userId)`，不写入部门、团队或角色；顶层用户只能只读展示；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 归档部门拒绝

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
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：只写 `app_user.department_id`、`team_id=NULL` 与必要的负责人清理，不写任何关系表、不保留旧字段别名或双写补偿；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

### Requirement: 部门归属命令授权与错误

#### Scenario: 管理员全局维护

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::departmentAssignments
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::departmentAssignmentsSameDepartmentDemotes
- Assertion scope: 团队成员跨部门移动后仅保留新部门，团队为空且角色员工；本部门负责人落本部门普通栈时清原槽、角色员工并调用一次C
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：按命令不变量执行；不因旧关系表缺失或旧矩阵判断放行，仍拒绝根用户、归档部门和非法字段；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 部门老总维护本部门

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::organizationAuthorizationDepartmentHeadOwnScope
- Assertion scope: 部门老总可维护本人部门/下属团队，跨部门请求拒绝且原状态保留
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：在本部门范围内执行成功；写入后本部门成员事实与负责人槽一致；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 部门老总越界

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::organizationAuthorizationSourceAndTarget
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::organizationAuthorizationTeamLeadOwnAndForeign
- Assertion scope: 部门老总不能把其他部门人员移入本人部门，源状态不变且无C调用；团队长可从池分配和移除本人团队员工，跨团队拒绝
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：返回 `FORBIDDEN`，不读取或改写目标归属，不泄露目标是否存在；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 团队长和员工拒绝

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::baseNoPermissionReadsNothing
- Assertion scope: 团队长和员工调用部门命令被拒，用户/组织仓储、门闩及C无交互
- Coverage note: A缺口：同部门、同团队、关联关系的逐个参数化上下文尚未覆盖；基准角色拒绝已列明。

#### Scenario: 目标用户不存在

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::organizationAuthorizationMissingTargets
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationRecordCommandsTest.java::missingWriteTargetsDistinguishGlobalAndScopedActors
- Assertion scope: 管理员遇缺失用户、部门、团队返回NOT_FOUND且不调用C；管理员改名缺目标404，部门老总缺目标403
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：返回 `NOT_FOUND`，不写入部门、团队或负责人槽；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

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
- Coverage note: A本地覆盖仅限上述 Assertion scope，未列明的本地断言仍待补；跨模块联合验收还需检查：部门、团队、负责人槽、任务与通知全部回滚，不留下半写归属。

### Requirement: 部门成员当前事实查询

#### Scenario: 按部门查询当前成员

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelSqliteTest.java::realMemberQueryFiltersDepartedAndArchive
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelSqliteTest.java::effectiveFactsRequireCurrentRoleSlotAffiliationAndStatus
- Assertion scope: 按部门/team分页包含在职成员；离职后不包含，持久化部门历史仍在；真实仓储下领导事实/成员/归属有效；离职或角色/归属失配后不再授予团队负责人资格
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：返回 `department_id` 等于该部门且在职的用户分页，条目含单个部门字段，不含关系行或第二部门；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 用户详情单值展示

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserTest/UserServiceTest.java::detailReturnsActiveAffiliationProjection
- Assertion scope: 用户详情返回单个department/team投影
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：`department` 为单个对象或 null，`team` 为单个对象或 null，不返回 `departments`/`teams` 数组；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 旧查询不可用

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelHttpTest.java::retiredRoutesAre404
- Assertion scope: 旧部门/团队关系GET/POST/DELETE均404且无服务写入
- Coverage note: B/D/E契约生成与展示部分：返回 404，不回退到用户字段、旧关系表或客户端缓存。

#### Scenario: 归档部门成员不返回

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelSqliteTest.java::realMemberQueryFiltersDepartedAndArchive
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelSqliteTest.java::effectiveFactsRequireCurrentRoleSlotAffiliationAndStatus
- Assertion scope: 按部门/team分页包含在职成员；离职后不包含，持久化部门历史仍在；真实仓储下领导事实/成员/归属有效；离职或角色/归属失配后不再授予团队负责人资格
- Coverage note: A本地覆盖仅限上述 Assertion scope，未列明的本地断言仍待补；跨模块联合验收还需检查：该用户不出现在部门成员查询与用户详情有效归属中；历史任务/审计仍保留。

#### Scenario: 读取不授权写

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::baseNoPermissionReadsNothing
- Assertion scope: 团队长和员工调用部门命令被拒，用户/组织仓储、门闩及C无交互
- Coverage note: A缺口：读取组织事实之后再写的连续调用尚无显式断言；当前仅证明基准角色没有写权。

### Requirement: 旧部门关系模型退役与审计迁移

#### Scenario: 导出旧行到审计

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationMigrationMysqlTest.java::exportAllRowsOnceAndUnresolvedBlocks
- Assertion scope: 有效/失效旧部门和团队共4行幂等导出；未裁决阻止加列，具名裁决后回填角色/归属并退役旧表，审计仍保留
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：每行以 `business_audit_log` 记录保留用户、部门、旧状态与时间，审计写入成功后才允许后续 DDL；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 多部门异常未裁决中止

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationMigrationMysqlTest.java::exportAllRowsOnceAndUnresolvedBlocks
  - [x] scripts/ci/tests/test_organization_migration.py::MigrationGate.test_inactive_organization_slots_require_explicit_decision
- Assertion scope: 纯预检中停用部门/团队残留槽均必须裁决，明确USE_TEAM后不保留原领导槽； 导出全部有效/失效旧行、未裁决时V49在加列前失败，具名裁决后成功
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：迁移在任何归属列收紧或删表前失败，报告用户与旧行，不自动择一；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 裁决后迁移成功并删表

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationMigrationMysqlTest.java::exportAllRowsOnceAndUnresolvedBlocks
- Assertion scope: 有效/失效旧部门和团队共4行幂等导出；未裁决阻止加列，具名裁决后回填角色/归属并退役旧表，审计仍保留
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：单值部门写入、旧表导出、旧表删除、旧代码引用移除在同一发布序列完成；目标 结构 无 `user_department`；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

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
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：不存在 `UserDepartment`、`user_department`、`/api/user-departments` 或旧 操作定义 的运行时引用；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 启动检查旧表存在失败

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/shared/OrganizationSchemaReadinessTest.java::legacyOrIncompleteSchemaFailsClosed
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationMigrationMysqlTest.java::emptyBaselinePreflightAndForwardRecovery
- Assertion scope: 旧表或未完成标记使启动检查失败；隔离库V1至48→预检→49；无V50或残留task.disabled在DROP前阻断；部分DROP恢复、重复迁移后两旧表和临时状态表不存在
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：启动检查失败并给出明确 结构 错误，不提供降级读取或兼容开关；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。
