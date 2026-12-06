# backend--department Test Plan

Spec: [spec.md](spec.md)

Mapping only. `[X]` 表示对应测试已核对存在；`[ ]` 表示尚无确认覆盖。勾选不代表最近一次运行结果，运行结果见测试日志与 CI。

## Current Mapping

### Requirement: 创始人创立部门并任命负责人

#### Scenario: 创始人创立部门

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationRecordCommandsTest.java::founderCreatesDepartmentWithoutAppointment
- Assertion scope: 创始人按名称创建部门，trim名称、负责人为空，无隐式任命
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：该部门存在，被任命者成为该部门负责人并取得部门老总角色；创建请求未携带负责人；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 管理员指定不合法负责人也不是豁免

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::organizationAuthorizationTopExcluded
- Assertion scope: 管理员/创始人不能分配到部门/团队、任命为负责人或离职，字段和角色不变
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：返回 `VALIDATION_FAILED(userId)`，不因全局能力放行；合法在职普通人或现任负责人可调任并释放原槽位；已离职/不存在用户按 `NOT_FOUND` 处理；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

### Requirement: 部门老总只能修改自己负责的部门

#### Scenario: 上级委派

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/DepartmentTest/DepartmentServiceTest.java::departmentHeadCannotCreateDepartment
  - [X] pandora_server/src/com/pandora/server/tests/DepartmentTest/DepartmentServiceTest.java::departmentHeadCreateDeniedBeforeLeaderRead
- Assertion scope: 部门老总不能被委派创建部门，拒绝发生在读取负责人之前。
- Coverage note: 「上级委派」的完整链路（更高职位代为创建）没有单独用例，现有用例只覆盖拒绝分支。

#### Scenario: 老总修改本部门

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/DepartmentTest/DepartmentServiceTest.java::departmentHeadUpdatesOwnDepartment
  - [X] pandora_server/src/com/pandora/server/tests/OrganizationBusinessIntegrationTest.java::departmentHeadAndTeamAssignmentBoundaries
- Assertion scope: 部门老总修改本人负责部门被放行，边界内可改。

#### Scenario: 老总修改其他部门

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/DepartmentTest/DepartmentServiceTest.java::departmentHeadCannotUpdateOthersDepartment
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

### Requirement: 部门任命锁后使用最新用户与槽位事实

#### Scenario: 锁后职位不合格被拒

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelSqliteTest.java::writeGuardSerializesTwoAssignments
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::organizationAuthorizationLocksBeforeChanges
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::organizationAuthorizationUsesCurrentActor
- Assertion scope: 两个真实事务分配串行，后者最终部门生效且各调用C一次；门闩→用户→部门→团队锁先于用户保存，flush/clear后才调用C；操作者已降员工时不能用旧管理员快照写入
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：已离职返回 `NOT_FOUND`，管理员/创始人返回 `VALIDATION_FAILED(userId)`；若只是已有其他负责人槽，则释放原槽后完成合法调任，不保存半写；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

### Requirement: 部门任命基线授权与目标依赖错误不变

#### Scenario: 基线授权与目标依赖错误不变

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/DepartmentTest/DepartmentServiceTest.java::staffCannotUpdateDepartment
  - [X] pandora_server/src/com/pandora/server/tests/DepartmentTest/DepartmentServiceTest.java::departmentHeadUpdateMissingDepartmentIsForbidden
  - [X] pandora_server/src/com/pandora/server/tests/DepartmentTest/DepartmentServiceTest.java::adminUpdateMissingDepartmentIsNotFound
- Assertion scope: 基准无权先 403 且不读目标；目标不存在时按调用者权限分别返回 403/404。

### Requirement: 离职清空部门负责人并保留部门

#### Scenario: 任命先提交时离职清空负责人

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::userLifecycle
- Assertion scope: 离职保留部门/team、清团队槽并失效；复职两个字段为空、角色员工，两个动作均撤销会话
- Coverage note: A本地覆盖仅限上述 Assertion scope，未列明的本地断言仍待补；跨模块联合验收还需检查：离职看到该负责人引用并将其置空，部门记录与离职用户归属字段保留；受影响任务按规则顺延。

### Requirement: 部门逻辑删除即归档并保留任务

#### Scenario: 删除含团队的部门

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::departmentCommandsArchiveIncludesDeparted
  - [x] pandora_server/src/com/pandora/server/tests/TaskTest/TaskClosedLifecycleSqliteTest.java::archivedTaskClearsDisplayOrdersButKeepsRelations
  - [x] pandora_server/src/com/pandora/server/tests/TaskTest/TaskClosedLifecycleSqliteTest.java::archivedTaskClearsDisplayOrdersButKeepsRelationsRollback
- Assertion scope: 部门及下属团队失效，在职和离职成员归属清空；其他部门不变，C收到已删除部门排除集合；归档事务仅清空本部门任务的个人十大顺序，任务字段、关联行及 disabled 保留，清序失败整体回滚。
- Coverage note: A本地覆盖仅限上述 Assertion scope，未列明的本地断言仍待补；跨模块联合验收还需检查：部门及下属团队一并被标记为归档，不再计入有效部门数与团队数；全部成员（含离职人员）归属与槽位清空，任务保留原部门与状态，管理员从归档区只读。

### Requirement: 部门集合读取与部门数计数

#### Scenario: 逻辑删除不计

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/DepartmentTest/DepartmentServiceTest.java::归档部门不计入部门集合与提示`
  - [X] `pandora_server/src/com/pandora/server/tests/integration/OrganizationSummaryQueryTest.java::departmentSummariesSelectSummaryColumnsAndOrderByKeys`
- Assertion scope: 服务层用例断言集合仅含部门 1、`restrictedBusiness=false`、`total=1`、计数 1；`findSummaries`/`countByStatus` 均以 `ENABLED` 调用，快照只取一次；快照仍含归档部门 9 及其成员 600，但不进入结果。集成用例在真实 MySQL 断言归档部门不进入集合内容与总数。

#### Scenario: 空集合返回零

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/DepartmentTest/DepartmentControllerTest.java::emptyCollectionIsSuccess`
  - [X] `pandora_server/src/com/pandora/server/tests/DepartmentTest/DepartmentServiceTest.java::countDepartmentsReturnsRealCount`
  - [X] `pandora_server/src/com/pandora/server/tests/DepartmentTest/DepartmentControllerTest.java::countReturnsCount`
- Assertion scope: 空集合返回 HTTP 200、`success=true`、`items` 为空、`total=0`；服务计数为 0；计数端点返回 `data.count=0`，不是错误或占位数据。

#### Scenario: 集合分页稳定

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/DepartmentTest/DepartmentServiceTest.java::readDepartmentsAcceptsFivePointPageSizes`
  - [X] `pandora_server/src/com/pandora/server/tests/DepartmentTest/DepartmentServiceTest.java::readDepartmentsReportsLastPage`
  - [X] `pandora_server/src/com/pandora/server/tests/DepartmentTest/DepartmentServiceTest.java::readDepartmentsReturnsPagedSummaries`
  - [X] `pandora_server/src/com/pandora/server/tests/DepartmentTest/DepartmentServiceTest.java::readDepartmentsTrimsNameAndUsesDefaultPaging`
  - [X] `pandora_server/src/com/pandora/server/tests/integration/OrganizationSummaryQueryTest.java::departmentSummariesArePagedByDatabase`
  - [X] `pandora_server/src/com/pandora/server/tests/integration/OrganizationSummaryQueryTest.java::departmentSummariesSelectSummaryColumnsAndOrderByKeys`
  - [X] `pandora_actions/test/api_admin/organization/backend_organization_repository_test.dart::restrictedBusiness=true 不改变管理端组织投影`
  - [X] `pandora_actions/test/api_admin/organization/backend_organization_repository_test.dart::loadsSingleAffiliationAndCallsCommands`
- Assertion scope: 页大小 1/2/50/99/100 原样传给仓储，名称 trim，总数与 `last` 符合预期；默认页码/页大小 0/20；第 2 页第 1 条 `last=true` 且请求未带 sort。真实 MySQL 断言首末页内容、总数与 `dept_name, dept_id` 排序；归档部门不进入集合。管理端 true/false 夹具均按新集合 DTO 解析，组织投影仍只读 id/name/leader/members 与既有命令。

### Requirement: 部门业务异常按统一错误族映射

#### Scenario: 部门失败按操作条件映射

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationRecordCommandsTest.java::namesAndMissingDepartmentValidateBeforePermissionOrLookup
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationRecordCommandsTest.java::missingWriteTargetsDistinguishGlobalAndScopedActors
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::baseNoPermissionReadsNothing
- Assertion scope: 空名称/缺部门先于授权报字段校验；管理员缺目标404、部门老总缺目标403；部门命令基准无权不读目标
- Coverage note: A缺口：仍需补齐部门创建/任免/删除各操作的完整稳定code、HTTP状态和失败无写入矩阵；上述定位仅覆盖列明部分。

#### Scenario: 创建被拦截与不存在相区分

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationRecordCommandsTest.java::unauthorizedCreationDoesNotReadTargets
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::baseNoPermissionReadsNothing
- Assertion scope: 员工创建部门/团队被拒且无组织仓储/命令交互；团队长/员工调用部门命令返回拒绝，用户/组织仓储及门闩均无交互
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：前者返回 `NOT_FOUND`，后者返回 `FORBIDDEN`，两者 code 不同，且不透露部门负责人信息；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 负责人不存在拒绝写入

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::organizationAuthorizationMissingTargets
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationRecordCommandsTest.java::missingWriteTargetsDistinguishGlobalAndScopedActors
- Assertion scope: 管理员遇缺失用户、部门、团队返回NOT_FOUND且不调用C；管理员改名缺目标404，部门老总缺目标403
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：返回 `NOT_FOUND`，不写入部门负责人，已有部门记录不被修改；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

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
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：先返回 `FORBIDDEN`，不读取部门或负责人；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 部门老总遇不存在部门

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::organizationAuthorizationMissingTargets
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationRecordCommandsTest.java::missingWriteTargetsDistinguishGlobalAndScopedActors
- Assertion scope: 管理员遇缺失用户、部门、团队返回NOT_FOUND且不调用C；管理员改名缺目标404，部门老总缺目标403
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：返回 `FORBIDDEN`，不以 `NOT_FOUND` 泄露部门是否存在；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 管理员遇不存在部门

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::organizationAuthorizationMissingTargets
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationRecordCommandsTest.java::missingWriteTargetsDistinguishGlobalAndScopedActors
- Assertion scope: 管理员遇缺失用户、部门、团队返回NOT_FOUND且不调用C；管理员改名缺目标404，部门老总缺目标403
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：返回 `NOT_FOUND`，不写入或归档任何部门；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 不合法负责人按校验失败处理

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::organizationAuthorizationTopExcluded
- Assertion scope: 管理员/创始人不能分配到部门/团队、任命为负责人或离职，字段和角色不变
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：返回 `VALIDATION_FAILED(400, userId)`，不写入部门负责人；合法在职普通人或现任负责人可调任；离职/不存在用户按 `NOT_FOUND` 处理；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 目标不存在仍为 404

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::organizationAuthorizationMissingTargets
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationRecordCommandsTest.java::missingWriteTargetsDistinguishGlobalAndScopedActors
- Assertion scope: 管理员遇缺失用户、部门、团队返回NOT_FOUND且不调用C；管理员改名缺目标404，部门老总缺目标403
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：仍返回 `NOT_FOUND`，不因负责人层级校验改为 400；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 持久化失败不改记录

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelSqliteTest.java::archiveFailureRollsBackRecursiveChanges
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelSqliteTest.java::databaseFailureRollsBackArchiveAndLeaderSlots
- Assertion scope: C失败时部门、团队状态及用户团队字段整体回滚；数据库trigger中止团队停用时部门状态、用户team及负责人槽均回滚
- Coverage note: A本地覆盖仅限上述 Assertion scope，未列明的本地断言仍待补；跨模块联合验收还需检查：返回 `INTERNAL_ERROR` 且不含堆栈，名称、负责人、成员归属与受影响任务保持原值。

#### Scenario: 历史脏槽位阻断而非自动修复

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::dirtyCandidateAndOldLeaderBlockReplacementWithoutMutation
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::organizationAuthorizationDirtySlotRejectedWithoutRepair
- Assertion scope: 脏旧负责人阻止替换；脏候选不能移动，候选/旧槽均保留且无C调用；操作者负责人槽与归属不一致时拒绝，不调用C
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：返回 `STATE_CONFLICT` 并报告不变量，不静默清槽、不择一保留；读取同样不偷偷修复；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

### Requirement: 部门接口面

#### Scenario: 集合读取

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/DepartmentTest/DepartmentControllerTest.java::listReturnsUnifiedEnvelope
- Assertion scope: 部门列表HTTP成功封装、items中deptId/name和last字段
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：返回统一结构，数据字段为分页的未归档部门摘要集合；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 按名称过滤

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/DepartmentTest/DepartmentServiceTest.java::readDepartmentsTrimsNameAndUsesDefaultPaging
- Assertion scope: 查询trim后的名称和默认分页传给仓储
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：只返回未归档且部门名包含该片段的部门；无匹配时返回成功的空集合；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 创建与修改的端点分离

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationRecordCommandsTest.java::founderCreatesDepartmentWithoutAppointment
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationRecordCommandsTest.java::nameOnlyRenamePreservesAppointmentsAndDoesNotCorrectResources
- Assertion scope: 创建无负责人，名称修改保留槽位/归属且不触发C
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：前者返回 `FORBIDDEN`，后者在其负责该部门时放行；两者均不写负责人；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 删除端点

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/DepartmentTest/DepartmentControllerTest.java::deleteReturnsUnifiedEnvelope
- Assertion scope: DELETE返回success=true、data/error为空
- Coverage note: A本地覆盖仅限上述 Assertion scope，未列明的本地断言仍待补；跨模块联合验收还需检查：执行逻辑删除/归档，部门与团队失效、成员与槽清空、任务及原关联行和 disabled 保持不变，仅清空个人十大顺序，由部门删除派生归档，管理员只用独立只读查询访问；不物理删除任何记录。

### Requirement: 部门接口错误沿用统一映射

#### Scenario: 接口错误沿用统一映射

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/DepartmentTest/DepartmentControllerTest.java::unreadableBodyIsValidationFailure
  - [X] pandora_server/src/com/pandora/server/tests/DepartmentTest/DepartmentControllerTest.java::nonNumericPathVariableIsValidationFailure
  - [X] pandora_server/src/com/pandora/server/tests/DepartmentTest/DepartmentControllerTest.java::forbiddenCreateIsForbidden
- Assertion scope: 不可解析请求体、非法路径参数与无权都按统一错误族映射，不是 500。

### Requirement: 部门摘要与详情的字段按场景取用

#### Scenario: 摘要足以识别

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/DepartmentTest/DepartmentServiceTest.java::readDepartmentsReturnsPagedSummaries
- Assertion scope: 集合摘要是仓储直接给出的最小识别字段，不额外加载详情。

#### Scenario: 详情补充姓名与状态

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/DepartmentTest/DepartmentControllerTest.java::detailCarriesLeaderName
- Assertion scope: 详情补充负责人姓名与状态。

#### Scenario: 负责人姓名为空

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/DepartmentTest/DepartmentServiceTest.java::detailWithoutLeaderHasNoFabricatedName
- Assertion scope: 未任命负责人时不编造姓名，字段保持空。

### Requirement: 部门集合读取与计数的分页判据

#### Scenario: 客户端可判断末页

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/DepartmentTest/DepartmentServiceTest.java::readDepartmentsReportsLastPage
  - [X] pandora_server/src/com/pandora/server/tests/DepartmentTest/DepartmentServiceTest.java::readDepartmentsAcceptsFivePointPageSizes
- Assertion scope: 末页明确没有下一页，客户端据此停止翻页。 补充服务层size=1、2、50、99、100，总数100时保留size/total，last仅在size=100为true；仓储为替身。

#### Scenario: 跨页不重不漏

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/OrganizationBusinessIntegrationTest.java::paginationBoundariesAndStableTraversal
- Assertion scope: 分页边界遍历稳定，不重复不遗漏。

#### Scenario: 计数与集合人数一致

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/DepartmentTest/DepartmentServiceTest.java::countDepartmentsReturnsRealCount
- Assertion scope: 计数是真实部门数，零即为零。

### Requirement: 组织接口使用共享认证和零起始分页

#### Scenario: 第一页与无效页码

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/DepartmentTest/DepartmentServiceTest.java::readDepartmentsReturnsPagedSummaries
  - [X] pandora_server/src/com/pandora/server/tests/DepartmentTest/DepartmentControllerTest.java::nonNumericPathVariableIsValidationFailure
- Assertion scope: 页码对外从 0 开始，非法页码按 400 并指明参数。
- Coverage note: 共享认证边界由 `OrganizationBusinessIntegrationTest::authorizationAndUnknownLeaderNeverWrite` 覆盖未认证拒绝。

### Requirement: 部门负责人命令接口

#### Scenario: 任命部门负责人

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::departmentCommands
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::departmentCommandsReplacement
- Assertion scope: 团队负责人调任另一部门负责人后旧团队槽为空，新部门/角色正确，团队为空；替换部门负责人，新人部门/角色正确，旧人留原部门且降员工
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：目标部门负责人写入该用户，用户部门为本部门、团队为空、角色为部门老总，原槽位释放；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 改任部门负责人

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::departmentCommandsReplacement
- Assertion scope: 替换部门负责人，新人部门/角色正确，旧人留原部门且降员工
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：甲的负责人槽清空并派生员工，乙取得唯一负责人槽；部门始终只有一个负责人；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 清空部门负责人

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::departmentCommandsClearAndNoop
- Assertion scope: 解除部门负责人后角色员工、成员归属保留，重复解除不调用修正
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：负责人槽清空，原负责人保留本部门归属、团队为空、角色为员工；重复清空幂等成功；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 创建与修改不写负责人

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelJsonTest.java::forbiddenFieldsIncludingNullAreRejected
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationRecordCommandsTest.java::nameOnlyRenamePreservesAppointmentsAndDoesNotCorrectResources
- Assertion scope: 组织创建/改名的leaderId即使null也被拒绝；名称修改保留原负责人和部门，不调用C
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：整单返回 400 `VALIDATION_FAILED(leaderId)`，不创建/修改部门，不静默忽略；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 负责人命令授权

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::organizationAuthorizationDepartmentHeadOwnScope
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::organizationAuthorizationTeamLeadCannotAppoint
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::departmentHeadCannotTransferForeignLeaderOrMember
- Assertion scope: 部门老总可任命本部门团队负责人；团队长任命被拒；部门老总不能调入外部门人员/负责人
- Coverage note: A缺口：部门任免仅全局角色、团队任免源/目标所有组合及完整错误字段矩阵；不能用分配操作证明全部任命授权。

#### Scenario: 负责人命令失败整体回滚

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelSqliteTest.java::archiveFailureRollsBackRecursiveChanges
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelSqliteTest.java::databaseFailureRollsBackArchiveAndLeaderSlots
- Assertion scope: C失败时部门、团队状态及用户团队字段整体回滚；数据库trigger中止团队停用时部门状态、用户team及负责人槽均回滚
- Coverage note: A本地覆盖仅限上述 Assertion scope，未列明的本地断言仍待补；跨模块联合验收还需检查：部门负责人、用户归属、角色、任务与通知全部回滚，不留下半写负责人。

### Requirement: 部门归档保留任务与历史

#### Scenario: 归档保留任务

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::departmentCommandsArchiveIncludesDeparted
- Assertion scope: 部门及下属团队失效，在职和离职成员归属清空；其他部门不变，C收到已删除部门排除集合
- Coverage note: A本地覆盖仅限上述 Assertion scope，未列明的本地断言仍待补；跨模块联合验收还需检查：其任务仍存在且保留原状态、完成时间、创建人、历史负责人、关联与历史，不被删除或挂到其他部门；不改写任务或关联，不增加任务归档字段。

#### Scenario: 归档清空在职与离职成员归属

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::departmentCommandsArchiveIncludesDeparted
- Assertion scope: 部门及下属团队失效，在职和离职成员归属清空；其他部门不变，C收到已删除部门排除集合
- Coverage note: A本地覆盖仅限上述 Assertion scope，未列明的本地断言仍待补；跨模块联合验收还需检查：全部人员的部门/团队字段被清空、负责人槽被清空，包括离职人员；用户、任务与历史记录保留。

#### Scenario: 归档只读且免普通顺延

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::departmentCommandsArchiveIncludesDeparted
- Assertion scope: 部门及下属团队失效，在职和离职成员归属清空；其他部门不变，C收到已删除部门排除集合
- Coverage note: A本地覆盖仅限上述 Assertion scope，未列明的本地断言仍待补；跨模块联合验收还需检查：管理员只读任务；系统不补入部门负责人/创始人作为普通负责人、不重审、不补投历史通知；管理员只用独立归档 查询入口 读取，不依赖任何管理员关联。

#### Scenario: 归档幂等

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::archivedTargetsAreNotAssignableAndNoopDeletionDoesNotDispatch
- Assertion scope: 重复团队/部门删除不调用C，已停用/归档组织不能再分配
- Coverage note: A本地覆盖仅限上述 Assertion scope，未列明的本地断言仍待补；跨模块联合验收还需检查：部门只进入归档状态一次，团队和用户字段清理幂等，任务及关联行和 disabled 不被归档改写，个人十大顺序清空幂等；已归档任务历史负责人保持原值。

### Requirement: 部门负责人槽与成员归属一致性

#### Scenario: 负责人必须属于本部门且无团队

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::departmentCommands
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::departmentCommandsReplacement
- Assertion scope: 团队负责人调任另一部门负责人后旧团队槽为空，新部门/角色正确，团队为空；替换部门负责人，新人部门/角色正确，旧人留原部门且降员工
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：该用户在职、部门 D、团队为空；若任一项不成立，则该槽位为非法状态并阻断迁移/写入；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 部门老总调任团队长释放部门槽

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::teamCommands
- Assertion scope: 部门负责人调任团队长后原部门槽为空，用户部门/team/团队长角色正确
- Coverage note: A缺口：目标团队leaderId和全局唯一槽数量尚缺直接断言。

#### Scenario: 移除部门负责人清槽

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::departmentAssignmentsSameDepartmentDemotes
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::departmentAssignmentsPoolAndNoop
- Assertion scope: 负责人转本部门普通栈清部门槽降员工；部门成员回池清部门/team，重复回池不调用C
- Coverage note: A缺口：负责人直接回池、移动到其他部门时原槽清理与目标归属的联合断言待补。

#### Scenario: 读取不修复历史槽位

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::dirtyCandidateAndOldLeaderBlockReplacementWithoutMutation
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::organizationAuthorizationDirtySlotRejectedWithoutRepair
- Assertion scope: 脏旧负责人阻止替换；脏候选不能移动，候选/旧槽均保留且无C调用；操作者负责人槽与归属不一致时拒绝，不调用C
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：只返回真实事实或明确异常，不自动改用户部门、团队或负责人字段；显式修正/迁移后才恢复合法；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

### Requirement: 部门记录与负责人任命

#### Scenario: 部门有负责人

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::departmentCommands
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::departmentCommandsReplacement
- Assertion scope: 团队负责人调任另一部门负责人后旧团队槽为空，新部门/角色正确，团队为空；替换部门负责人，新人部门/角色正确，旧人留原部门且降员工
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：该部门记录包含其标识、名称与负责人，负责人有效归属本部门且无团队；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 负责人引用有效用户

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::organizationAuthorizationMissingTargets
- Assertion scope: 全局操作者遇不存在用户返回NOT_FOUND且无C调用
- Coverage note: A缺口：明确断言已有部门负责人及记录全部不变仍待补。

#### Scenario: 负责人职位不是部门老总

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::departmentCommands
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::departmentCommandsReplacement
- Assertion scope: 团队负责人调任另一部门负责人后旧团队槽为空，新部门/角色正确，团队为空；替换部门负责人，新人部门/角色正确，旧人留原部门且降员工
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：返回 `VALIDATION_FAILED(userId)`，不写入部门负责人；合法在职普通人或现任其他负责人可经任命调任并派生部门老总角色；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 未指定负责人

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationRecordCommandsTest.java::founderCreatesDepartmentWithoutAppointment
- Assertion scope: 创始人按名称创建部门，trim名称、负责人为空，无隐式任命
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：操作成功，部门负责人为空；不使任何非管理员或创始人自动获得该部门维护范围；创建/修改请求携带 `leaderId` 按非法字段拒绝；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 负责人任命派生部门老总

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::departmentCommands
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::departmentCommandsReplacement
- Assertion scope: 团队负责人调任另一部门负责人后旧团队槽为空，新部门/角色正确，团队为空；替换部门负责人，新人部门/角色正确，旧人留原部门且降员工
- Coverage note: B/D/E契约生成与展示部分：其角色按任命变为部门老总、团队清空，原负责人槽位被释放；不存在“任命不改职位”的独立资料写入口，也不存在部门 PUT 携带 leaderId 的旁路。

### Requirement: 部门业务可见性提示批量计算

#### Scenario: 部门负责人与普通成员看到不同提示

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/DepartmentTest/DepartmentServiceTest.java::leaderSeesSubordinateWithoutRestriction`
  - [X] `pandora_server/src/com/pandora/server/tests/DepartmentTest/DepartmentServiceTest.java::subordinateAndCrossDepartmentRestricted`
- Assertion scope: 负责人读取部门 1 得到 `restrictedBusiness=false`；同一组织事实与同一部门页下，普通成员读取部门 1 得到 `true`，两次返回的 `deptId/deptName/leaderId` 保持不变。下属/跨部门用例中部门 1、2 均为 `true`，并按输入顺序保留 id、名称、负责人与结果。BiPredicate 方向由负责人用例锁定。

#### Scenario: 空部门与批量边界

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/DepartmentTest/DepartmentServiceTest.java::emptyAndMixedDepartments`
  - [X] `pandora_server/src/com/pandora/server/tests/DepartmentTest/DepartmentServiceTest.java::emptyPageSkipsSnapshot`
- Assertion scope: 混合部门为 `true`、空部门为 `false`，并保留 id/name/leader 顺序；一次请求只调用一次 `snapshot`、一次分页查询和一次日志权限准则；空页返回空集合且不取快照。

#### Scenario: 提示为 true 不扩大业务权限

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/RolePermissionTest/PermissionEvaluatorTest.java::hieSlfSemantics`
  - [X] `pandora_actions/test/shared/people_lookup_api_repository_test.dart::Business access empty success, forbidden, revocation and errors`
  - [X] `pandora_actions/test/shared/people_lookup_page_test.dart::deniedPeopleAreGrayAndDisabledWithoutDialog`
- Assertion scope: 既有权限用例独立锁定 `hie`/`slf` 与组织锚点判定；任务或日志明确 403 时人员得到 `canViewBusiness=false`，200 时为 true；页面无权人员 `onTap=null`、文字灰显、无锁/无“无权限”、无 Dialog、点击不触发员工视图回调。

#### Scenario: 快照失败不伪装全可见

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/DepartmentTest/DepartmentServiceTest.java::snapshotFailurePropagates`
  - [X] `pandora_server/src/com/pandora/server/tests/DepartmentTest/DepartmentServiceTest.java::readDepartmentsRejectsWithoutViewBeforeQuery`
- Assertion scope: `TaskOrganizationFacts.snapshot()` 抛错时 `readDepartments` 原样抛出异常，不返回 false/空集合；无查看准则时在仓储查询前返回 `FORBIDDEN`。

### Requirement: 部门集合提示字段契约

#### Scenario: 集合响应缺少或类型错误

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/DepartmentTest/DepartmentControllerTest.java::listReturnsUnifiedEnvelope`
  - [X] `pandora_actions/test/shared/people_lookup_api_repository_test.dart::集合缺少 restrictedBusiness 为 malformed`
  - [X] `pandora_actions/test/shared/people_lookup_api_repository_test.dart::集合 restrictedBusiness 为 null 为 malformed`
  - [X] `pandora_actions/test/shared/people_lookup_api_repository_test.dart::集合 restrictedBusiness 非 bool 为 malformed`
- Assertion scope: controller 的集合项 JSON 显式断言 `restrictedBusiness` 为 boolean 且值为 false；APP 对缺少、null、非 bool 三种集合响应均抛出 `AppFailure`，不补 false、不显示正常部门列表。APP 测试辅助只接受 `/api/departments` 与 `/api/users`，出现 tasks/journals 请求即失败。

#### Scenario: 非集合摘要不读取提示

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/UserTest/UserServiceTest.java::detailReturnsActiveAffiliationProjection`
- Assertion scope: 用户详情 `department()` 等于三字段 `DepartmentSummary(deptId, deptName, leaderId)`，`team()` 与 `userId` 正常；Jackson 序列化明确包含 deptId/deptName/leaderId 且不包含 `restrictedBusiness`，该路径不经过集合 DTO 的 required boolean 解析。
