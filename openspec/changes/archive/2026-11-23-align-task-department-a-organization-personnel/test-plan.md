# 测试计划

按规格场景逐项映射。未勾选仅表示当前测试/检查映射待确认；不代表运行或通过状态，本文件不记录执行结果。现有断言和完整规格预期分别列明；跨域剩余行为由B/C/D/E联合验收，禁止用A的mock宣称覆盖。

## backend--department

### Requirement: 创始人创立部门并任命负责人

#### Scenario: 创始人创立部门

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationRecordCommandsTest.java::founderCreatesDepartmentWithoutAppointment
- Assertion scope: 创始人按名称创建部门，trim名称、负责人为空，无隐式任命
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：该部门存在，被任命者成为该部门负责人并取得部门老总角色；创建请求未携带负责人；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 管理员指定不合法负责人也不是豁免

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::organizationAuthorizationTopExcluded
- Assertion scope: 管理员/创始人不能分配到部门/团队、任命为负责人或离职，字段和角色不变
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：返回 `VALIDATION_FAILED(userId)`，不因全局能力放行；合法在职普通人或现任负责人可调任并释放原槽位；已离职/不存在用户按 `NOT_FOUND` 处理；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

### Requirement: 部门任命锁后使用最新用户与槽位事实

#### Scenario: 锁后职位不合格被拒

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelSqliteTest.java::writeGuardSerializesTwoAssignments
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::organizationAuthorizationLocksBeforeChanges
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::organizationAuthorizationUsesCurrentActor
- Assertion scope: 两个真实事务分配串行，后者最终部门生效且各调用C一次；门闩→用户→部门→团队锁先于用户保存，flush/clear后才调用C；操作者已降员工时不能用旧管理员快照写入
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：已离职返回 `NOT_FOUND`，管理员/创始人返回 `VALIDATION_FAILED(userId)`；若只是已有其他负责人槽，则释放原槽后完成合法调任，不保存半写；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

### Requirement: 离职清空部门负责人并保留部门

#### Scenario: 任命先提交时离职清空负责人

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::userLifecycle
- Assertion scope: 离职保留部门/team、清团队槽并失效；复职两个字段为空、角色员工，两个动作均撤销会话
- Coverage note: A本地覆盖仅限上述 Assertion scope，未列明的本地断言仍待补；跨模块联合验收还需检查：离职看到该负责人引用并将其置空，部门记录与离职用户归属字段保留；受影响任务按规则顺延。

### Requirement: 部门逻辑删除即归档并保留任务

#### Scenario: 删除含团队的部门

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::departmentCommandsArchiveIncludesDeparted
  - [x] pandora_server/src/com/pandora/server/tests/TaskClosedLifecycleSqliteTest.java::archivedTaskClearsDisplayOrdersButKeepsRelations
  - [x] pandora_server/src/com/pandora/server/tests/TaskClosedLifecycleSqliteTest.java::archivedTaskClearsDisplayOrdersButKeepsRelationsRollback
- Assertion scope: 部门及下属团队失效，在职和离职成员归属清空；其他部门不变，C收到已删除部门排除集合；归档事务仅清空本部门任务的个人十大顺序，任务字段、关联行及 disabled 保留，清序失败整体回滚。
- Coverage note: A本地覆盖仅限上述 Assertion scope，未列明的本地断言仍待补；跨模块联合验收还需检查：部门及下属团队一并被标记为归档，不再计入有效部门数与团队数；全部成员（含离职人员）归属与槽位清空，任务保留原部门与状态，管理员从归档区只读。

### Requirement: 部门业务异常按统一错误族映射

#### Scenario: 部门失败按操作条件映射

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationRecordCommandsTest.java::namesAndMissingDepartmentValidateBeforePermissionOrLookup
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationRecordCommandsTest.java::missingWriteTargetsDistinguishGlobalAndScopedActors
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::baseNoPermissionReadsNothing
- Assertion scope: 空名称/缺部门先于授权报字段校验；管理员缺目标404、部门老总缺目标403；部门命令基准无权不读目标
- Coverage note: A缺口：仍需补齐部门创建/任免/删除各操作的完整稳定code、HTTP状态和失败无写入矩阵；上述定位仅覆盖列明部分。

#### Scenario: 创建被拦截与不存在相区分

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationRecordCommandsTest.java::unauthorizedCreationDoesNotReadTargets
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::baseNoPermissionReadsNothing
- Assertion scope: 员工创建部门/团队被拒且无组织仓储/命令交互；团队长/员工调用部门命令返回拒绝，用户/组织仓储及门闩均无交互
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：前者返回 `NOT_FOUND`，后者返回 `FORBIDDEN`，两者 code 不同，且不透露部门负责人信息；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 负责人不存在拒绝写入

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::organizationAuthorizationMissingTargets
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationRecordCommandsTest.java::missingWriteTargetsDistinguishGlobalAndScopedActors
- Assertion scope: 管理员遇缺失用户、部门、团队返回NOT_FOUND且不调用C；管理员改名缺目标404，部门老总缺目标403
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：返回 `NOT_FOUND`，不写入部门负责人，已有部门记录不被修改；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 字段非法先于授权

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationRecordCommandsTest.java::namesAndMissingDepartmentValidateBeforePermissionOrLookup
- Assertion scope: 空名称和缺部门在授权/查仓储前报字段校验，无仓储或命令交互
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：返回 `VALIDATION_FAILED` 并指明字段，不进入目标读取或权限判定；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 基准无权不读目标

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationRecordCommandsTest.java::unauthorizedCreationDoesNotReadTargets
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::baseNoPermissionReadsNothing
- Assertion scope: 员工创建部门/团队被拒且无组织仓储/命令交互；团队长/员工调用部门命令返回拒绝，用户/组织仓储及门闩均无交互
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：先返回 `FORBIDDEN`，不读取部门或负责人；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 部门老总遇不存在部门

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::organizationAuthorizationMissingTargets
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationRecordCommandsTest.java::missingWriteTargetsDistinguishGlobalAndScopedActors
- Assertion scope: 管理员遇缺失用户、部门、团队返回NOT_FOUND且不调用C；管理员改名缺目标404，部门老总缺目标403
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：返回 `FORBIDDEN`，不以 `NOT_FOUND` 泄露部门是否存在；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 管理员遇不存在部门

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::organizationAuthorizationMissingTargets
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationRecordCommandsTest.java::missingWriteTargetsDistinguishGlobalAndScopedActors
- Assertion scope: 管理员遇缺失用户、部门、团队返回NOT_FOUND且不调用C；管理员改名缺目标404，部门老总缺目标403
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：返回 `NOT_FOUND`，不写入或归档任何部门；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 不合法负责人按校验失败处理

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::organizationAuthorizationTopExcluded
- Assertion scope: 管理员/创始人不能分配到部门/团队、任命为负责人或离职，字段和角色不变
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：返回 `VALIDATION_FAILED(400, userId)`，不写入部门负责人；合法在职普通人或现任负责人可调任；离职/不存在用户按 `NOT_FOUND` 处理；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 目标不存在仍为 404

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::organizationAuthorizationMissingTargets
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationRecordCommandsTest.java::missingWriteTargetsDistinguishGlobalAndScopedActors
- Assertion scope: 管理员遇缺失用户、部门、团队返回NOT_FOUND且不调用C；管理员改名缺目标404，部门老总缺目标403
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：仍返回 `NOT_FOUND`，不因负责人层级校验改为 400；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 持久化失败不改记录

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelSqliteTest.java::archiveFailureRollsBackRecursiveChanges
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelSqliteTest.java::databaseFailureRollsBackArchiveAndLeaderSlots
- Assertion scope: C失败时部门、团队状态及用户团队字段整体回滚；数据库trigger中止团队停用时部门状态、用户team及负责人槽均回滚
- Coverage note: A本地覆盖仅限上述 Assertion scope，未列明的本地断言仍待补；跨模块联合验收还需检查：返回 `INTERNAL_ERROR` 且不含堆栈，名称、负责人、成员归属与受影响任务保持原值。

#### Scenario: 历史脏槽位阻断而非自动修复

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::dirtyCandidateAndOldLeaderBlockReplacementWithoutMutation
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::organizationAuthorizationDirtySlotRejectedWithoutRepair
- Assertion scope: 脏旧负责人阻止替换；脏候选不能移动，候选/旧槽均保留且无C调用；操作者负责人槽与归属不一致时拒绝，不调用C
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：返回 `STATE_CONFLICT` 并报告不变量，不静默清槽、不择一保留；读取同样不偷偷修复；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

### Requirement: 部门接口面

#### Scenario: 集合读取

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/DepartmentControllerTest.java::listReturnsUnifiedEnvelope
- Assertion scope: 部门列表HTTP成功封装、items中deptId/name和last字段
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：返回统一结构，数据字段为分页的未归档部门摘要集合；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 按名称过滤

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/DepartmentServiceTest.java::readDepartmentsTrimsNameAndUsesDefaultPaging
- Assertion scope: 查询trim后的名称和默认分页传给仓储
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：只返回未归档且部门名包含该片段的部门；无匹配时返回成功的空集合；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 创建与修改的端点分离

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationRecordCommandsTest.java::founderCreatesDepartmentWithoutAppointment
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationRecordCommandsTest.java::nameOnlyRenamePreservesAppointmentsAndDoesNotCorrectResources
- Assertion scope: 创建无负责人，名称修改保留槽位/归属且不触发C
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：前者返回 `FORBIDDEN`，后者在其负责该部门时放行；两者均不写负责人；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 删除端点

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/DepartmentControllerTest.java::deleteReturnsUnifiedEnvelope
- Assertion scope: DELETE返回success=true、data/error为空
- Coverage note: A本地覆盖仅限上述 Assertion scope，未列明的本地断言仍待补；跨模块联合验收还需检查：执行逻辑删除/归档，部门与团队失效、成员与槽清空、任务及原关联行和 disabled 保持不变，仅清空个人十大顺序，由部门删除派生归档，管理员只用独立只读查询访问；不物理删除任何记录。

### Requirement: 部门负责人命令接口

#### Scenario: 任命部门负责人

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::departmentCommands
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::departmentCommandsReplacement
- Assertion scope: 团队负责人调任另一部门负责人后旧团队槽为空，新部门/角色正确，团队为空；替换部门负责人，新人部门/角色正确，旧人留原部门且降员工
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：目标部门负责人写入该用户，用户部门为本部门、团队为空、角色为部门老总，原槽位释放；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 改任部门负责人

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::departmentCommandsReplacement
- Assertion scope: 替换部门负责人，新人部门/角色正确，旧人留原部门且降员工
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：甲的负责人槽清空并派生员工，乙取得唯一负责人槽；部门始终只有一个负责人；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 清空部门负责人

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::departmentCommandsClearAndNoop
- Assertion scope: 解除部门负责人后角色员工、成员归属保留，重复解除不调用修正
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：负责人槽清空，原负责人保留本部门归属、团队为空、角色为员工；重复清空幂等成功；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 创建与修改不写负责人

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelJsonTest.java::forbiddenFieldsIncludingNullAreRejected
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationRecordCommandsTest.java::nameOnlyRenamePreservesAppointmentsAndDoesNotCorrectResources
- Assertion scope: 组织创建/改名的leaderId即使null也被拒绝；名称修改保留原负责人和部门，不调用C
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：整单返回 400 `VALIDATION_FAILED(leaderId)`，不创建/修改部门，不静默忽略；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 负责人命令授权

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::organizationAuthorizationDepartmentHeadOwnScope
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::organizationAuthorizationTeamLeadCannotAppoint
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::departmentHeadCannotTransferForeignLeaderOrMember
- Assertion scope: 部门老总可任命本部门团队负责人；团队长任命被拒；部门老总不能调入外部门人员/负责人
- Coverage note: A缺口：部门任免仅全局角色、团队任免源/目标所有组合及完整错误字段矩阵；不能用分配操作证明全部任命授权。

#### Scenario: 负责人命令失败整体回滚

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelSqliteTest.java::archiveFailureRollsBackRecursiveChanges
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelSqliteTest.java::databaseFailureRollsBackArchiveAndLeaderSlots
- Assertion scope: C失败时部门、团队状态及用户团队字段整体回滚；数据库trigger中止团队停用时部门状态、用户team及负责人槽均回滚
- Coverage note: A本地覆盖仅限上述 Assertion scope，未列明的本地断言仍待补；跨模块联合验收还需检查：部门负责人、用户归属、角色、任务与通知全部回滚，不留下半写负责人。

### Requirement: 部门归档保留任务与历史

#### Scenario: 归档保留任务

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::departmentCommandsArchiveIncludesDeparted
- Assertion scope: 部门及下属团队失效，在职和离职成员归属清空；其他部门不变，C收到已删除部门排除集合
- Coverage note: A本地覆盖仅限上述 Assertion scope，未列明的本地断言仍待补；跨模块联合验收还需检查：其任务仍存在且保留原状态、完成时间、创建人、历史负责人、关联与历史，不被删除或挂到其他部门；不改写任务或关联，不增加任务归档字段。

#### Scenario: 归档清空在职与离职成员归属

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::departmentCommandsArchiveIncludesDeparted
- Assertion scope: 部门及下属团队失效，在职和离职成员归属清空；其他部门不变，C收到已删除部门排除集合
- Coverage note: A本地覆盖仅限上述 Assertion scope，未列明的本地断言仍待补；跨模块联合验收还需检查：全部人员的部门/团队字段被清空、负责人槽被清空，包括离职人员；用户、任务与历史记录保留。

#### Scenario: 归档只读且免普通顺延

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::departmentCommandsArchiveIncludesDeparted
- Assertion scope: 部门及下属团队失效，在职和离职成员归属清空；其他部门不变，C收到已删除部门排除集合
- Coverage note: A本地覆盖仅限上述 Assertion scope，未列明的本地断言仍待补；跨模块联合验收还需检查：管理员只读任务；系统不补入部门负责人/创始人作为普通负责人、不重审、不补投历史通知；管理员只用独立归档 查询入口 读取，不依赖任何管理员关联。

#### Scenario: 归档幂等

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::archivedTargetsAreNotAssignableAndNoopDeletionDoesNotDispatch
- Assertion scope: 重复团队/部门删除不调用C，已停用/归档组织不能再分配
- Coverage note: A本地覆盖仅限上述 Assertion scope，未列明的本地断言仍待补；跨模块联合验收还需检查：部门只进入归档状态一次，团队和用户字段清理幂等，任务及关联行和 disabled 不被归档改写，个人十大顺序清空幂等；已归档任务历史负责人保持原值。

### Requirement: 部门负责人槽与成员归属一致性

#### Scenario: 负责人必须属于本部门且无团队

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::departmentCommands
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::departmentCommandsReplacement
- Assertion scope: 团队负责人调任另一部门负责人后旧团队槽为空，新部门/角色正确，团队为空；替换部门负责人，新人部门/角色正确，旧人留原部门且降员工
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：该用户在职、部门 D、团队为空；若任一项不成立，则该槽位为非法状态并阻断迁移/写入；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 部门老总调任团队长释放部门槽

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::teamCommands
- Assertion scope: 部门负责人调任团队长后原部门槽为空，用户部门/team/团队长角色正确
- Coverage note: A缺口：目标团队leaderId和全局唯一槽数量尚缺直接断言。

#### Scenario: 移除部门负责人清槽

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::departmentAssignmentsSameDepartmentDemotes
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::departmentAssignmentsPoolAndNoop
- Assertion scope: 负责人转本部门普通栈清部门槽降员工；部门成员回池清部门/team，重复回池不调用C
- Coverage note: A缺口：负责人直接回池、移动到其他部门时原槽清理与目标归属的联合断言待补。

#### Scenario: 读取不修复历史槽位

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::dirtyCandidateAndOldLeaderBlockReplacementWithoutMutation
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::organizationAuthorizationDirtySlotRejectedWithoutRepair
- Assertion scope: 脏旧负责人阻止替换；脏候选不能移动，候选/旧槽均保留且无C调用；操作者负责人槽与归属不一致时拒绝，不调用C
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：只返回真实事实或明确异常，不自动改用户部门、团队或负责人字段；显式修正/迁移后才恢复合法；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

### Requirement: 部门记录与负责人任命

#### Scenario: 部门有负责人

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::departmentCommands
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::departmentCommandsReplacement
- Assertion scope: 团队负责人调任另一部门负责人后旧团队槽为空，新部门/角色正确，团队为空；替换部门负责人，新人部门/角色正确，旧人留原部门且降员工
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：该部门记录包含其标识、名称与负责人，负责人有效归属本部门且无团队；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 负责人引用有效用户

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::organizationAuthorizationMissingTargets
- Assertion scope: 全局操作者遇不存在用户返回NOT_FOUND且无C调用
- Coverage note: A缺口：明确断言已有部门负责人及记录全部不变仍待补。

#### Scenario: 负责人职位不是部门老总

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::departmentCommands
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::departmentCommandsReplacement
- Assertion scope: 团队负责人调任另一部门负责人后旧团队槽为空，新部门/角色正确，团队为空；替换部门负责人，新人部门/角色正确，旧人留原部门且降员工
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：返回 `VALIDATION_FAILED(userId)`，不写入部门负责人；合法在职普通人或现任其他负责人可经任命调任并派生部门老总角色；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 未指定负责人

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationRecordCommandsTest.java::founderCreatesDepartmentWithoutAppointment
- Assertion scope: 创始人按名称创建部门，trim名称、负责人为空，无隐式任命
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：操作成功，部门负责人为空；不使任何非管理员或创始人自动获得该部门维护范围；创建/修改请求携带 `leaderId` 按非法字段拒绝；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 负责人任命派生部门老总

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::departmentCommands
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::departmentCommandsReplacement
- Assertion scope: 团队负责人调任另一部门负责人后旧团队槽为空，新部门/角色正确，团队为空；替换部门负责人，新人部门/角色正确，旧人留原部门且降员工
- Coverage note: B/D/E契约生成与展示部分：其角色按任命变为部门老总、团队清空，原负责人槽位被释放；不存在“任命不改职位”的独立资料写入口，也不存在部门 PUT 携带 leaderId 的旁路。

## backend--role-permission

### Requirement: 组织归属不得包含高于组织层级的人员

#### Scenario: 部门老总不能成为团队成员或负责人

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::departmentCommands
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::teamCommands
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::organizationAuthorizationTopExcluded
- Assertion scope: 团队负责人调任另一部门负责人后旧团队槽为空，新部门/角色正确，团队为空；部门负责人跨部门调任团队长后旧部门槽为空，新部门、团队及角色正确；目标团队leaderId断言待补；管理员/创始人不能分配到部门/团队、任命为负责人或离职，字段和角色不变
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：同一事务先释放其部门负责人槽位与旧归属：普通成员栈派生员工，团队负责人槽派生团队长；不得保留部门负责人槽位兼任；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 创始人不能被纳入部门

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::organizationAuthorizationTopExcluded
- Assertion scope: 管理员/创始人不能分配到部门/团队、任命为负责人或离职，字段和角色不变
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：服务端拒绝写入，该用户的全局权限不构成合法归属依据；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 部门负责人职位必须对应

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::organizationAuthorizationTopExcluded
- Assertion scope: 管理员/创始人不能分配到部门/团队、任命为负责人或离职，字段和角色不变
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：返回 `VALIDATION_FAILED(userId)`，不写入部门负责人；合法在职普通人或现任负责人可经调任释放原槽位并派生部门老总；已离职/不存在用户按引用存在性拒绝；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 团队负责人职位必须对应

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::organizationAuthorizationTopExcluded
- Assertion scope: 管理员/创始人不能分配到部门/团队、任命为负责人或离职，字段和角色不变
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：返回 `VALIDATION_FAILED(userId)`，不写入团队负责人；合法在职员工、团队长或现任部门老总可经调任释放原槽位并派生团队长；已离职/不存在用户按引用存在性拒绝；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 合法层级仍须有操作权限

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::organizationAuthorizationSourceAndTarget
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::organizationAuthorizationTeamLeadOwnAndForeign
- Assertion scope: 部门老总不能把其他部门人员移入本人部门，源状态不变且无C调用；团队长可从池分配和移除本人团队员工，跨团队拒绝
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：即使目标人员符合团队层级，仍按组织范围拒绝操作；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 部门老总合法调任团队长

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::teamCommands
- Assertion scope: 部门老总经任命调任团队长，释放原部门槽并写新部门、团队及角色
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：同一事务释放部门负责人槽、清空团队后的员工归属，再写团队与部门归属并派生团队长；不按“已有槽位/部门不同”拒绝；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 普通栈写入释放原领导槽

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::departmentCommands
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::teamCommands
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::organizationAuthorizationTopExcluded
- Assertion scope: 团队负责人调任另一部门负责人后旧团队槽为空，新部门/角色正确，团队为空；部门负责人跨部门调任团队长后旧部门槽为空，新部门、团队及角色正确；目标团队leaderId断言待补；管理员/创始人不能分配到部门/团队、任命为负责人或离职，字段和角色不变
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：原负责人槽被释放、普通成员角色派生为员工，新归属符合单值与团队部门一致性；不能留下领导槽或旧角色；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

### Requirement: 任命驱动角色与单一岗位

#### Scenario: 任命部门负责人

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::departmentCommands
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::teamCommands
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::organizationAuthorizationTopExcluded
- Assertion scope: 团队负责人调任另一部门负责人后旧团队槽为空，新部门/角色正确，团队为空；部门负责人跨部门调任团队长后旧部门槽为空，新部门、团队及角色正确；目标团队leaderId断言待补；管理员/创始人不能分配到部门/团队、任命为负责人或离职，字段和角色不变
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：同一事务释放其团队负责人槽与团队归属，角色变为部门老总、部门归属为 D，权限按新角色与组织事实生效；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 任命团队负责人

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::departmentCommands
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::teamCommands
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::organizationAuthorizationTopExcluded
- Assertion scope: 团队负责人调任另一部门负责人后旧团队槽为空，新部门/角色正确，团队为空；部门负责人跨部门调任团队长后旧部门槽为空，新部门、团队及角色正确；目标团队leaderId断言待补；管理员/创始人不能分配到部门/团队、任命为负责人或离职，字段和角色不变
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：同一事务释放其部门负责人槽并清空原团队状态，角色变为团队长、部门归属 D、团队归属 T，只保留一个负责人槽；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 人员资料不能改角色

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelJsonTest.java::forbiddenFieldsIncludingNullAreRejected
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelHttpTest.java::unknownAndRetiredFieldsFailBeforeServices
- Assertion scope: 资料角色/归属字段及组织leader字段即使null也拒绝，团队改属字段拒绝；部门归属命令的teamId/position/role/leaderId/extra即使null也400并定位字段；部门改名leaderId仅断言400，团队改名deptId仅断言403，服务无交互，服务无交互
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：请求按未知或只读字段拒绝，角色只能经组织任命变化；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 离任释放角色

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::departmentCommands
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::teamCommands
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::organizationAuthorizationTopExcluded
- Assertion scope: 团队负责人调任另一部门负责人后旧团队槽为空，新部门/角色正确，团队为空；部门负责人跨部门调任团队长后旧部门槽为空，新部门、团队及角色正确；目标团队leaderId断言待补；管理员/创始人不能分配到部门/团队、任命为负责人或离职，字段和角色不变
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：清除对应负责人槽，不再按旧负责人角色取得权限；离职用户保留归属字段但无成员、hier、负责人资格；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

## backend--team

### Requirement: 团队归属一个部门

#### Scenario: 团队具有明确部门

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationRecordCommandsTest.java::namesAndMissingDepartmentValidateBeforePermissionOrLookup
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationRecordCommandsTest.java::departmentHeadCreatesOnlyInOwnDepartmentAndNoLeader
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationRecordCommandsTest.java::missingWriteTargetsDistinguishGlobalAndScopedActors
- Assertion scope: 缺部门先报字段校验；部门老总只能在本部门创建无负责人的团队；全局/范围角色缺目标改名分别404/403
- Coverage note: A缺口：尚未覆盖创建团队时不存在部门的全局404/范围403、失败不保存；改名错误定位只为相关部分，不证明创建完整错误矩阵。

#### Scenario: 团队部门为空或跨部门

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::teamCommands
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::teamCommandsReplacement
- Assertion scope: 部门负责人跨部门调任团队长后旧部门槽为空，新部门、团队及角色正确；目标团队leaderId断言待补；团队改任后旧/新负责人的部门、team及角色分别为员工/团队长；当前方法尚未断言目标leaderId及全局槽数
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：拒绝写入并报告相应字段；不允许以负责人或成员部门自动改写团队部门，也不允许团队改属其他部门；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 负责人有多个部门关系

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::teamCommands
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::teamCommandsReplacement
- Assertion scope: 部门负责人跨部门调任团队长后旧部门槽为空，新部门、团队及角色正确；目标团队leaderId断言待补；团队改任后旧/新负责人的部门、team及角色分别为员工/团队长；当前方法尚未断言目标leaderId及全局槽数
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：裁决后用户只保留一个当前部门且必须等于团队所属部门；团队仍按自身部门确定归属，不读取旧关系表；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 创建团队与移除负责人部门关系并发交错

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelSqliteTest.java::writeGuardSerializesTwoAssignments
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::organizationAuthorizationLocksBeforeChanges
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::organizationAuthorizationUsesCurrentActor
- Assertion scope: 两个真实事务分配串行，后者最终部门生效且各调用C一次；门闩→用户→部门→团队锁先于用户保存，flush/clear后才调用C；操作者已降员工时不能用旧管理员快照写入
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：两条路径按同一用户→部门→团队锁序串行；后进入者看到已提交状态，不得留下负责人不属于部门的团队；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 禁止团队改属

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelHttpTest.java::teamDepartmentChangeIsForbiddenBeforeServices
- Assertion scope: 更新团队含deptId（null或具体值）均403 FORBIDDEN，业务服务无交互
- Coverage note: A缺口：真实事务数据库记录不变待后续验证；当前HTTP无服务调用断言不替代数据库集成验收。

### Requirement: 团队负责人及成员受组织层级与任命约束

#### Scenario: 不合法负责人被拒绝

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::organizationAuthorizationTopExcluded
- Assertion scope: 管理员/创始人不能分配到部门/团队、任命为负责人或离职，字段和角色不变
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：返回 `VALIDATION_FAILED(400, userId)`，不写入团队；合法在职员工、现任部门老总或其他负责人可经调任并释放原槽；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 管理员指定不合法负责人也被拒绝

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::organizationAuthorizationTopExcluded
- Assertion scope: 管理员/创始人不能分配到部门/团队、任命为负责人或离职，字段和角色不变
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：同样返回 `VALIDATION_FAILED`，不因管理员全局能力放行；现任部门老总可先释放部门槽后调任团队长；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 负责人任命不改变职位

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::teamCommands
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::teamCommandsReplacement
- Assertion scope: 部门负责人跨部门调任团队长后旧部门槽为空，新部门、团队及角色正确；目标团队leaderId断言待补；团队改任后旧/新负责人的部门、team及角色分别为员工/团队长；当前方法尚未断言目标leaderId及全局槽数
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：其角色按任命变为团队长并取得团队维护范围；不存在“任命不改角色”的独立职位编辑路径；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 负责人为空不扩大维护范围

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::emptyLeaderDoesNotGrantMaintenance
- Assertion scope: 空负责人团队不允许其他团队长分配成员或任命负责人，均403；员工分配被拒，成员和槽不变，无C调用
- Coverage note: A缺口：空槽团队成员移除和全部角色组合仍待扩充；当前不证明所有维护入口。

#### Scenario: 目标不存在仍为 404

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::organizationAuthorizationMissingTargets
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationRecordCommandsTest.java::missingWriteTargetsDistinguishGlobalAndScopedActors
- Assertion scope: 管理员遇缺失用户、部门、团队返回NOT_FOUND且不调用C；管理员改名缺目标404，部门老总缺目标403
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：仍返回 `NOT_FOUND`，不因负责人层级校验改为 400；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 部门老总合法调任团队长

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::teamCommands
- Assertion scope: 部门老总经任命调任团队长，释放原部门槽并写新部门、团队及角色
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：同一事务清空部门负责人槽、旧团队状态与团队归属，再写 T 和 D 并派生团队长；只保留一个负责人槽；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

### Requirement: 部门负责人创建团队并任命负责人

#### Scenario: 部门老总维护下属团队长

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationRecordCommandsTest.java::departmentHeadCreatesOnlyInOwnDepartmentAndNoLeader
- Assertion scope: 部门老总可在本人部门创建无负责人的团队，其他部门创建不保存
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：允许操作；目标为合法在职成员时任命成功并派生团队长，同时释放其原负责人槽与不一致归属；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 越出本部门被拒绝

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::organizationAuthorizationSourceAndTarget
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::organizationAuthorizationTeamLeadOwnAndForeign
- Assertion scope: 部门老总不能把其他部门人员移入本人部门，源状态不变且无C调用；团队长可从池分配和移除本人团队员工，跨团队拒绝
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：返回 `FORBIDDEN`，团队及负责人保持原值；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 团队长不能自行任命或改属

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::organizationAuthorizationTeamLeadCannotAppoint
- Assertion scope: 团队长不能调用负责人任命
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：拒绝该操作，不以其为现任负责人而放行；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 团队长修改本人负责团队名称

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationRecordCommandsTest.java::teamLeadRenamesOwnTeamButCannotRenameForeignTeamOrAppoint
- Assertion scope: 团队长可改本人团队名、不能改他人团队名且名称不被覆盖
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：允许修改名称，负责人与所属部门保持原值；携带 `leaderId` 按非法字段拒绝，不再由修改端点承载任命；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

### Requirement: 团队任命锁后使用最新用户与槽位事实

#### Scenario: 锁后职位不合格被拒

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelSqliteTest.java::writeGuardSerializesTwoAssignments
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::organizationAuthorizationLocksBeforeChanges
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::organizationAuthorizationUsesCurrentActor
- Assertion scope: 两个真实事务分配串行，后者最终部门生效且各调用C一次；门闩→用户→部门→团队锁先于用户保存，flush/clear后才调用C；操作者已降员工时不能用旧管理员快照写入
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：已离职返回 `NOT_FOUND`，管理员/创始人返回 `VALIDATION_FAILED(userId)`；若只是现任部门老总或已有其他负责人槽，则释放原槽后完成团队调任，不保存半写；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

### Requirement: 离职清空团队负责人并保留团队

#### Scenario: 任命先提交时离职清空负责人

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::userLifecycle
- Assertion scope: 离职保留部门/team、清团队槽并失效；复职两个字段为空、角色员工，两个动作均撤销会话
- Coverage note: A本地覆盖仅限上述 Assertion scope，未列明的本地断言仍待补；跨模块联合验收还需检查：离职看到该负责人引用并将其置空，团队记录与用户归属字段保留，受影响任务按当前事实修正。

### Requirement: 团队模块提供组织关系事实

#### Scenario: 分别提供组织事实

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::enabledTeamFactNeedsNoAuthorization
  - [x] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::departmentTeamIdsNeedNoAuthorization
- Assertion scope: 窄团队事实包含团队/部门/leader，部门有效团队ID列表正确，内部事实读取不鉴权
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：得到显式所属部门、负责人与当前成员单值事实，不返回历史关系集合，不把负责人自身归属复制成团队归属；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

### Requirement: 团队业务异常按统一错误族映射

#### Scenario: 团队失败按操作条件映射

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::teamCommands
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::teamCommandsReplacement
- Assertion scope: 部门负责人跨部门调任团队长后旧部门槽为空，新部门、团队及角色正确；目标团队leaderId断言待补；团队改任后旧/新负责人的部门、team及角色分别为员工/团队长；当前方法尚未断言目标leaderId及全局槽数
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：返回对应稳定 code 和 HTTP 状态，并保持所列数据效果；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 员工创建被拦截

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationRecordCommandsTest.java::unauthorizedCreationDoesNotReadTargets
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::baseNoPermissionReadsNothing
- Assertion scope: 员工创建部门/团队被拒且无组织仓储/命令交互；团队长/员工调用部门命令返回拒绝，用户/组织仓储及门闩均无交互
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：返回 `FORBIDDEN`，不因其关联部门或团队而放行；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 负责人不存在拒绝写入

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::organizationAuthorizationMissingTargets
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationRecordCommandsTest.java::missingWriteTargetsDistinguishGlobalAndScopedActors
- Assertion scope: 管理员遇缺失用户、部门、团队返回NOT_FOUND且不调用C；管理员改名缺目标404，部门老总缺目标403
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：返回 `NOT_FOUND`，不写入团队负责人，已有团队记录不被修改；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 字段非法先于授权

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationRecordCommandsTest.java::namesAndMissingDepartmentValidateBeforePermissionOrLookup
- Assertion scope: 空名称和缺部门在授权/查仓储前报字段校验，无仓储或命令交互
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：返回 `VALIDATION_FAILED` 并指明字段，不进入目标读取或权限判定；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 基准无权不读目标

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationRecordCommandsTest.java::unauthorizedCreationDoesNotReadTargets
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::baseNoPermissionReadsNothing
- Assertion scope: 员工创建部门/团队被拒且无组织仓储/命令交互；团队长/员工调用部门命令返回拒绝，用户/组织仓储及门闩均无交互
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：先返回 `FORBIDDEN`，不读取部门或团队；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 部门老总遇不存在部门或团队

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::organizationAuthorizationMissingTargets
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationRecordCommandsTest.java::missingWriteTargetsDistinguishGlobalAndScopedActors
- Assertion scope: 管理员遇缺失用户、部门、团队返回NOT_FOUND且不调用C；管理员改名缺目标404，部门老总缺目标403
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：返回 `FORBIDDEN`，不泄露目标存在性；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 管理员遇不存在目标

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::organizationAuthorizationMissingTargets
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationRecordCommandsTest.java::missingWriteTargetsDistinguishGlobalAndScopedActors
- Assertion scope: 管理员遇缺失用户、部门、团队返回NOT_FOUND且不调用C；管理员改名缺目标404，部门老总缺目标403
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：返回 `NOT_FOUND`，不写入团队或负责人；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 不合法负责人按校验失败处理

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::organizationAuthorizationTopExcluded
- Assertion scope: 管理员/创始人不能分配到部门/团队、任命为负责人或离职，字段和角色不变
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：返回 `VALIDATION_FAILED(400, userId)` 或按引用不存在返回 `NOT_FOUND`；合法现任负责人可调任释放原槽；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 创建缺少部门

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationRecordCommandsTest.java::namesAndMissingDepartmentValidateBeforePermissionOrLookup
- Assertion scope: 空名称和缺部门在授权/查仓储前报字段校验，无仓储或命令交互
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：返回 `VALIDATION_FAILED`，不创建团队；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 团队负责人与归属脏数据冲突

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::dirtyCandidateAndOldLeaderBlockReplacementWithoutMutation
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::organizationAuthorizationDirtySlotRejectedWithoutRepair
- Assertion scope: 脏旧负责人阻止替换；脏候选不能移动，候选/旧槽均保留且无C调用；操作者负责人槽与归属不一致时拒绝，不调用C
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：返回 `STATE_CONFLICT` 并报告事实，不自动清槽或改归属；读取不修复；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

### Requirement: 团队负责人命令接口

#### Scenario: 任命团队负责人

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::teamCommands
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::teamCommandsReplacement
- Assertion scope: 部门负责人跨部门调任团队长后旧部门槽为空，新部门、团队及角色正确；目标团队leaderId断言待补；团队改任后旧/新负责人的部门、team及角色分别为员工/团队长；当前方法尚未断言目标leaderId及全局槽数
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：目标团队负责人写入该用户，用户部门为团队部门、团队为本团队、角色为团队长，原槽位释放；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 改任团队负责人

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::teamCommandsReplacement
- Assertion scope: 团队改任后旧/新负责人的部门、team及角色分别为员工/团队长；当前方法尚未断言目标leaderId及全局槽数
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：甲的负责人槽清空并派生员工，乙取得唯一负责人槽；团队始终只有一个负责人；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 清空团队负责人

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::teamCommandsClearAndNoop
- Assertion scope: 清团队负责人后成员归属保留、角色员工，重复解除不调用C
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：负责人槽清空，原负责人保留团队与部门归属、角色为员工；重复清空幂等成功；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 创建与修改不写负责人

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelJsonTest.java::forbiddenFieldsIncludingNullAreRejected
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationRecordCommandsTest.java::nameOnlyRenamePreservesAppointmentsAndDoesNotCorrectResources
- Assertion scope: 组织创建/改名的leaderId即使null也被拒绝；名称修改保留原负责人和部门，不调用C
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：整单返回 400 `VALIDATION_FAILED(leaderId)`，不创建/修改团队，不静默忽略；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 负责人命令授权

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::organizationAuthorizationDepartmentHeadOwnScope
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::organizationAuthorizationTeamLeadCannotAppoint
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::departmentHeadCannotTransferForeignLeaderOrMember
- Assertion scope: 部门老总可任命本部门团队负责人；团队长任命被拒；部门老总不能调入外部门人员/负责人
- Coverage note: A缺口：部门任免仅全局角色、团队任免源/目标所有组合及完整错误字段矩阵；不能用分配操作证明全部任命授权。

#### Scenario: 负责人命令失败整体回滚

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelSqliteTest.java::repairFailureRollsBackAffiliationAndSlot
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelSqliteTest.java::databaseFailureRollsBackArchiveAndLeaderSlots
- Assertion scope: 真实事务中C失败后用户团队/角色和团队负责人槽回滚；数据库trigger中止团队停用时部门状态、用户team及负责人槽均回滚
- Coverage note: A本地覆盖仅限上述 Assertion scope，未列明的本地断言仍待补；跨模块联合验收还需检查：团队负责人、用户归属、角色、任务与通知全部回滚，不留下半写负责人。

### Requirement: 团队停用不归档部门任务

#### Scenario: 停用团队只清理团队层

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::departmentCommandsArchiveIncludesDeparted
- Assertion scope: 部门及下属团队失效，在职和离职成员归属清空；其他部门不变，C收到已删除部门排除集合
- Coverage note: A本地覆盖仅限上述 Assertion scope，未列明的本地断言仍待补；跨模块联合验收还需检查：全部成员（含离职人员）失去团队字段，团队负责人槽清空，仍保留部门字段；部门与任务不变，既有通知按当前审核资格刷新且不新增事件。

#### Scenario: 部门任务不被团队停用归档

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::departmentCommandsArchiveIncludesDeparted
- Assertion scope: 部门及下属团队失效，在职和离职成员归属清空；其他部门不变，C收到已删除部门排除集合
- Coverage note: A本地覆盖仅限上述 Assertion scope，未列明的本地断言仍待补；跨模块联合验收还需检查：任务仍按正常状态与权限读取，不进入归档区，不因团队停用失去部门归属。

#### Scenario: 停用幂等且不改历史

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::archivedTargetsAreNotAssignableAndNoopDeletionDoesNotDispatch
- Assertion scope: 重复团队/部门删除不调用C，已停用/归档组织不能再分配
- Coverage note: A本地覆盖仅限上述 Assertion scope，未列明的本地断言仍待补；跨模块联合验收还需检查：只完成一次失效与清槽，历史关系、通知读态与处理结果不被重置。

### Requirement: 团队负责人单一槽位

#### Scenario: 改任清空旧槽位

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::teamCommandsReplacement
- Assertion scope: 团队改任后旧/新负责人的部门、team及角色分别为员工/团队长；当前方法尚未断言目标leaderId及全局槽数
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：甲失去 T 的负责人槽，乙取得 T 的负责人槽，团队只有一个负责人；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 跨组织任命清空原槽位

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::teamCommands
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::teamCommandsReplacement
- Assertion scope: 部门负责人跨部门调任团队长后旧部门槽为空，新部门、团队及角色正确；目标团队leaderId断言待补；团队改任后旧/新负责人的部门、team及角色分别为员工/团队长；当前方法尚未断言目标leaderId及全局槽数
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：乙原团队负责人槽被清空，乙只保留 T 的负责人槽与归属；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 普通成员栈释放领导角色

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::teamCommands
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::teamCommandsReplacement
- Assertion scope: 部门负责人跨部门调任团队长后旧部门槽为空，新部门、团队及角色正确；目标团队leaderId断言待补；团队改任后旧/新负责人的部门、team及角色分别为员工/团队长；当前方法尚未断言目标leaderId及全局槽数
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：团队负责人槽和不再匹配的旧团队归属同事务释放，角色派生员工；新归属仍满足单值与部门一致性；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 团队负责人用户归属不匹配被拒

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::dirtyCandidateAndOldLeaderBlockReplacementWithoutMutation
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::organizationAuthorizationDirtySlotRejectedWithoutRepair
- Assertion scope: 脏旧负责人阻止替换；脏候选不能移动，候选/旧槽均保留且无C调用；操作者负责人槽与归属不一致时拒绝，不调用C
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：返回 `VALIDATION_FAILED` 并定位字段，不写入团队负责人或用户归属；合法调任须在同一事务重写 团队/部门 并释放旧槽；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

### Requirement: 团队删除清团队保留部门

#### Scenario: 团队删除保部门与任务

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::teamCommandsDeleteIncludesDeparted
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::archivedTargetsAreNotAssignableAndNoopDeletionDoesNotDispatch
- Assertion scope: 团队停用清在职及离职成员team，部门字段及部门状态保留；重复团队/部门删除不调用C，已停用/归档组织不能再分配
- Coverage note: A本地覆盖仅限上述 Assertion scope，未列明的本地断言仍待补；跨模块联合验收还需检查：团队成员团队字段与负责人槽清空、部门字段保留，原部门任务不归档、不改状态，团队记录保留为历史。

#### Scenario: 团队删除后审核人重算

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::teamCommandsDeleteIncludesDeparted
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::archivedTargetsAreNotAssignableAndNoopDeletionDoesNotDispatch
- Assertion scope: 团队停用清在职及离职成员team，部门字段及部门状态保留；重复团队/部门删除不调用C，已停用/归档组织不能再分配
- Coverage note: A本地覆盖仅限上述 Assertion scope，未列明的本地断言仍待补；跨模块联合验收还需检查：当前任务负责人若仍属部门不负顺延，审核人按部门负责人/创始人重算，通知关系刷新。

#### Scenario: 团队删除幂等

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::teamCommandsDeleteIncludesDeparted
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::archivedTargetsAreNotAssignableAndNoopDeletionDoesNotDispatch
- Assertion scope: 团队停用清在职及离职成员team，部门字段及部门状态保留；重复团队/部门删除不调用C，已停用/归档组织不能再分配
- Coverage note: A本地覆盖仅限上述 Assertion scope，未列明的本地断言仍待补；跨模块联合验收还需检查：只执行一次团队层清理；若部门已归档则按部门归档优先处理，任务仍保留、无普通顺延、无历史通知补投。

### Requirement: 团队记录与负责人任命

#### Scenario: 团队记录含可空负责人

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::teamCommands
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::teamCommandsReplacement
- Assertion scope: 部门负责人跨部门调任团队长后旧部门槽为空，新部门、团队及角色正确；目标团队leaderId断言待补；团队改任后旧/新负责人的部门、team及角色分别为员工/团队长；当前方法尚未断言目标leaderId及全局槽数
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：该团队记录包含标识、名称、所属部门与可为空的负责人字段；创建请求不携带负责人；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 负责人引用有效用户

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::organizationAuthorizationMissingTargets
- Assertion scope: 全局操作者遇不存在用户返回NOT_FOUND且无C调用
- Coverage note: A缺口：明确断言已有部门负责人及记录全部不变仍待补。

#### Scenario: 负责人职位不是团队长

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::teamCommands
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::teamCommandsReplacement
- Assertion scope: 部门负责人跨部门调任团队长后旧部门槽为空，新部门、团队及角色正确；目标团队leaderId断言待补；团队改任后旧/新负责人的部门、team及角色分别为员工/团队长；当前方法尚未断言目标leaderId及全局槽数
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：返回 `VALIDATION_FAILED(userId)`，不写入团队负责人；合法在职员工、现任部门老总或其他负责人可经调任释放原槽位并派生团队长；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 部门老总不能兼任团队负责人

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::teamCommands
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::teamCommandsReplacement
- Assertion scope: 部门负责人跨部门调任团队长后旧部门槽为空，新部门、团队及角色正确；目标团队leaderId断言待补；团队改任后旧/新负责人的部门、team及角色分别为员工/团队长；当前方法尚未断言目标leaderId及全局槽数
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：请求按非法字段拒绝；经团队负责人命令显式先释放部门槽后可合法转任团队长；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 团队负责人归属必须匹配

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::dirtyCandidateAndOldLeaderBlockReplacementWithoutMutation
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::organizationAuthorizationDirtySlotRejectedWithoutRepair
- Assertion scope: 脏候选/旧负责人和操作者归属槽不一致时拒绝；候选/槽不变，无C
- Coverage note: A缺口：每个部门/team/职位失配组合及迁移预检同一不变量的联合矩阵待补。

## backend--user

### Requirement: 本人资料更新仅写三个字段

#### Scenario: 本人更新三个字段

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::blankTextClearsAndSelfUpdateKeepsBirthday
- Assertion scope: 自助只改email/phone/mbti并保持birthday
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：只写这三个字段，其余字段（含生日、角色、部门、团队与负责人槽）保持原值；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 本人资料提交不改变身份或职位

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserControllerTest.java::selfUpdateWithIdentityFieldsRejectsEntireRequest
- Assertion scope: 本人资料携带姓名/身份证等字段时整单拒绝，原资料保留
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：整单返回 HTTP 400 与 `VALIDATION_FAILED`，三个可写字段也不写入；不得忽略后继续保存；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 管理员本人资料入口同样受限

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelJsonTest.java::forbiddenFieldsIncludingNullAreRejected
- Assertion scope: 自助请求不能携带角色/归属字段，即使null也拒绝
- Coverage note: B/D/E契约生成与展示部分：同样整单拒绝；管理端人员资料入口仍可按既有权限修改姓名/身份证号，生日只能由身份证派生，角色与归属只能走组织任命/移动。

### Requirement: 人员新增与离职仅限管理员

#### Scenario: 管理员新增或办理离职

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::adminCreatesUserWithGeneratedPassword
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::userLifecycle
- Assertion scope: 管理员创建员工并一次性交付密码，读取不含密码；离职保留归属、清槽并失效；复职回池并撤销会话
- Coverage note: A本地覆盖仅限上述 Assertion scope，未列明的本地断言仍待补；跨模块联合验收还需检查：系统建立默认员工或执行离职（`DISABLED`），记录、归属字段、关联与通知历史保留，受影响任务进入修正。

#### Scenario: 非管理员新增或办理离职

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::createIsAdministratorOnly
  - [x] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::nonAdminCannotDisableOrResetPassword
- Assertion scope: 非管理员创建/离职/重置被拒；离职目标状态和原密码保持且不撤销会话
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：系统拦截该操作；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 删除即离职且无 DELETE

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::userLifecycle
- Assertion scope: 离职保留部门/team、清团队槽并失效；复职两个字段为空、角色员工，两个动作均撤销会话
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：后端不存在人员物理删除端点；顶层离职被拒绝并保持原状态；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 创建重复身份证按在岗离职提示

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::duplicateIdentityDistinguishesActiveAndDepartedWithoutCreatingUser
- Assertion scope: 相同证件创建分别409提示在岗/请办理复职，人数不增加、不创建另一登录名
- Coverage note: B/D/E契约生成与展示部分：在岗返回“已有此人（仍然在岗）”，离职返回“请为其办理复职（已离职）”并给出复职入口；不创建重复用户，不覆盖原资料。

### Requirement: 完整的人员生命周期

#### Scenario: 覆盖完整生命周期

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::adminCreatesUserWithGeneratedPassword
  - [x] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::profileUpdatesCarryNoAffiliationFields
  - [x] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::changeOwnPasswordRevokesAllSessions
  - [x] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::resetPasswordRevokesTargetSessions
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::userLifecycle
- Assertion scope: 创建初始凭据与存储散列；资料更新不写归属；本人改密撤销旧会话；管理员重置撤销目标会话；离职和复职状态/归属/角色与会话撤销
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：覆盖录入、变更、离职与复职，不只是一个添加按钮；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 离职不删除记录

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::userLifecycle
- Assertion scope: 离职保留部门/team、清团队槽并失效；复职两个字段为空、角色员工，两个动作均撤销会话
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：其记录被标记为 `DISABLED` 并保留，部门/团队字段保留但不再参与权限判断；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

### Requirement: 离职在同一事务置状态并清理组织引用

#### Scenario: 离职一次清理全部引用

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::userLifecycle
- Assertion scope: 离职保留部门/team、清团队槽并失效；复职两个字段为空、角色员工，两个动作均撤销会话
- Coverage note: A本地覆盖仅限上述 Assertion scope，未列明的本地断言仍待补；跨模块联合验收还需检查：其状态为 `DISABLED`、负责人槽全部为空、会话撤销；任务关联与通知历史保留，用户归属字段保留，受影响任务按当前事实顺延。

#### Scenario: 中途失败整体回滚

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelSqliteTest.java::repairFailureRollsBackAffiliationAndSlot
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelSqliteTest.java::databaseFailureRollsBackArchiveAndLeaderSlots
- Assertion scope: 真实事务中C失败后用户团队/角色和团队负责人槽回滚；数据库trigger中止团队停用时部门状态、用户team及负责人槽均回滚
- Coverage note: A本地覆盖仅限上述 Assertion scope，未列明的本地断言仍待补；跨模块联合验收还需检查：事务回滚，用户仍为办理前状态，负责人引用、归属字段、任务与通知全部保持办理前值。

### Requirement: 离职按关系类型清理部门与团队引用

#### Scenario: 只失效有效团队关系

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::userLifecycle
- Assertion scope: 离职保留部门/team、清团队槽并失效；复职两个字段为空、角色员工，两个动作均撤销会话
- Coverage note: A本地覆盖仅限上述 Assertion scope，未列明的本地断言仍待补；跨模块联合验收还需检查：只清空负责人槽并令其单值归属失效读取，用户归属字段与任务/通知历史保留；不读取、创建或复活旧关系行；任务负责人不以其离职状态继续有效。

### Requirement: 离职无需改派且可重复清理

#### Scenario: 无需人工改派

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::userLifecycle
- Assertion scope: 离职保留部门/team、清团队槽并失效；复职两个字段为空、角色员工，两个动作均撤销会话
- Coverage note: A本地覆盖仅限上述 Assertion scope，未列明的本地断言仍待补；跨模块联合验收还需检查：离职直接成功并清空该负责人槽，不要求先改派；受影响任务按部门负责人/创始人顺序顺延。

#### Scenario: 重复离职幂等清理遗留引用

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::userLifecycleRepeatedDisableClearsResidualSlot
- Assertion scope: 重复离职会清遗留部门槽并调用一次C
- Coverage note: A本地覆盖仅限上述 Assertion scope，未列明的本地断言仍待补；跨模块联合验收还需检查：再次清理成功且不报冲突；已失效归属不被复活，不产生重复有效关系或重复审核轮次。

### Requirement: 用户读写采用用户资源权限

#### Scenario: 非管理员修改他人资料

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::updateOthersIsForbiddenForNonAdmin
- Assertion scope: 非管理员不能改他人资料，原资料不被覆盖
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：按用户增改的“自己”准则拦截，目标用户资料保持不变；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 查看他人资料

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::anyoneCanViewAnotherProfile
- Assertion scope: 员工可读取同事的id/username
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：按用户查看的“完全放行”准则放行；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 个人信息变更不覆盖归属

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::profileUpdatesCarryNoAffiliationFields
- Assertion scope: 普通资料保存不覆盖既有归属投影或密码
- Coverage note: A本地覆盖仅限上述 Assertion scope，未列明的本地断言仍待补；跨模块联合验收还需检查：已有部门、团队归属、角色、负责人槽与任务负责人保持不变。

### Requirement: 角色只能经组织任命变化

#### Scenario: 非管理员持有普通编辑权也不能改职位

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelJsonTest.java::forbiddenFieldsIncludingNullAreRejected
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelHttpTest.java::unknownAndRetiredFieldsFailBeforeServices
- Assertion scope: 资料角色/归属字段及组织leader字段即使null也拒绝，团队改属字段拒绝；部门归属命令的teamId/position/role/leaderId/extra即使null也400并定位字段；部门改名leaderId仅断言400，团队改名deptId仅断言403，服务无交互，服务无交互
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：该变更被拒绝，角色保持原值，不因普通资料编辑权限放行；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 职位不变的普通资料保存不受影响

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::profileUpdatesCarryNoAffiliationFields
- Assertion scope: 不携带组织字段的普通资料可保存且保留归属投影/密码
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：仍按普通资料编辑权限处理，不按角色变更要求管理员资格；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 管理员改职位仍受既有校验

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelJsonTest.java::forbiddenFieldsIncludingNullAreRejected
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelHttpTest.java::unknownAndRetiredFieldsFailBeforeServices
- Assertion scope: 资料角色/归属字段及组织leader字段即使null也拒绝，团队改属字段拒绝；部门归属命令的teamId/position/role/leaderId/extra即使null也400并定位字段；部门改名leaderId仅断言400，团队改名deptId仅断言403，服务无交互，服务无交互
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：请求被拒绝；角色只能经合法组织任命产生，管理员也不能用资料编辑绕过；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 职位变更失败不留下半写

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelJsonTest.java::forbiddenFieldsIncludingNullAreRejected
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelHttpTest.java::unknownAndRetiredFieldsFailBeforeServices
- Assertion scope: 资料角色/归属字段及组织leader字段即使null也拒绝，团队改属字段拒绝；部门归属命令的teamId/position/role/leaderId/extra即使null也400并定位字段；部门改名leaderId仅断言400，团队改名deptId仅断言403，服务无交互，服务无交互
- Coverage note: A本地覆盖仅限上述 Assertion scope，未列明的本地断言仍待补；跨模块联合验收还需检查：本次事务整体回滚，角色、其它资料、组织关系与任务负责人保持提交前事实。

### Requirement: 组织任命不得产生多重归属或超限

#### Scenario: 团队成员晋升部门老总被拒

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelJsonTest.java::forbiddenFieldsIncludingNullAreRejected
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::departmentCommands
- Assertion scope: 资料不能携带职位；合法调任释放团队槽/归属并获得部门角色
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：资料改角色被拒绝；若走合法部门任命，则先清团队槽与团队归属，再写部门负责人并成功；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 团队负责人晋升部门老总被拒

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelJsonTest.java::forbiddenFieldsIncludingNullAreRejected
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::departmentCommands
- Assertion scope: 资料角色字段拒绝；任命释放旧团队槽和归属
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：直接资料变更被拒绝；通过组织任命时同一事务清空团队负责人槽与团队归属，再写部门负责人，旧槽不得保留；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 普通部门成员晋升部门老总允许

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::departmentCommandsReplacement
- Assertion scope: 任命生成部门归属/角色，旧负责人降员工
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：任命成功，角色变为部门老总，原部门归属被新部门槽替换；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 部门成员晋升管理员被拒

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelJsonTest.java::forbiddenFieldsIncludingNullAreRejected
- Assertion scope: 资料不能写position/role字段
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：拒绝资料变更；管理员、创始人角色不可经组织任命或资料编辑产生；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 无组织归属的职位变更允许

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::departmentCommands
- Assertion scope: 无归属员工可先被任命团队，再合法调任部门负责人
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：按任命写入新槽与角色，不因缺少归属额外拒绝；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 相同职位不触发兼容性检查

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::profileUpdateDoesNotRepairDirtyAffiliation
- Assertion scope: 员工本人和管理员资料保存成功，失配department/team及STAFF角色、密码不变，不调用组织命令或撤销会话
- Coverage note: A缺口：领导槽本身不变未接真实仓储断言；当前源码仅证明资料写入不调用组织命令。

#### Scenario: 拒绝不自动清理关系

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::dirtyCandidateAndOldLeaderBlockReplacementWithoutMutation
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::organizationAuthorizationDirtySlotRejectedWithoutRepair
- Assertion scope: 脏旧负责人阻止替换；脏候选不能移动，候选/旧槽均保留且无C调用；操作者负责人槽与归属不一致时拒绝，不调用C
- Coverage note: A本地覆盖仅限上述 Assertion scope，未列明的本地断言仍待补；跨模块联合验收还需检查：原角色、其它用户资料、部门/团队/负责人槽与任务负责人仍在，未被自动删除或静默降级。

#### Scenario: 失效关系不参与判定

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::assignmentRepairsDanglingSourceAndReleasesSlots
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelSqliteTest.java::candidatePoolReadsArePureAndPaged
- Assertion scope: 源码断言读取只投影有效事实且无写入；显式有权分配可覆盖空部门、悬空或停用组织引用，并释放旧槽。
- Coverage note: 两方法覆盖投影与显式分配；任命资格和迁移裁决不借此放宽，其完整矩阵仍按原场景另行验收。

### Requirement: 用户详情返回有效部门与团队归属

#### Scenario: 返回真实有效归属

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::detailReturnsActiveAffiliationProjection
- Assertion scope: 详情返回注入的真实部门/team单对象和用户ID
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：`department` 与 `team` 返回对应记录的真实标识与名称，团队条目含所属部门标识；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 不存在归属返回空数组

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::detailWithoutAffiliationsReturnsEmptyArrays
- Assertion scope: 无归属时department/team均为null（沿用旧测试名称，断言已为单值）
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：请求成功，两个归属均为 null，而不是多个空数组或失败；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 失效关系与失效组织不返回

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelSqliteTest.java::effectiveFactsRequireCurrentRoleSlotAffiliationAndStatus
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelSqliteTest.java::realMemberQueryFiltersDepartedAndArchive
- Assertion scope: 离职及角色/归属失配不授予有效领导/成员事实；离职从当前成员查询排除、历史部门仍保留
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：该归属不出现在有效详情中，也不以其它名称补造；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 用户不存在先返回 404

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::missingUserDoesNotReadAffiliations
- Assertion scope: 缺失用户返回NOT_FOUND，归属事实查询次数0
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：返回 `NOT_FOUND`，不读取或返回任何归属；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 无查看权限先返回 403

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::detailRequiresViewPermissionBeforeAffiliationRead
- Assertion scope: 缺查看权限返回FORBIDDEN，归属事实不读取
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：返回 `FORBIDDEN`，不读取或返回任何归属；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 资料编辑请求不能改归属

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::profileUpdatesCarryNoAffiliationFields
- Assertion scope: 资料形状无组织字段；更新后现有部门投影和密码不变
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：整单返回 400 `VALIDATION_FAILED`，资料、归属、角色与负责人均保持不变，不静默忽略后继续保存；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 列表摘要不携带归属明细

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::summaryCarriesNoAffiliationFields
- Assertion scope: 摘要不暴露departments/teams数组
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：摘要只携带单个 `departmentId`/`teamId` 标识（可为 null），不返回部门/团队完整对象、负责人槽或多值数组；共享人员查找据此按单值分组；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 负责人关系不自动计为成员归属

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelSqliteTest.java::effectiveFactsRequireCurrentRoleSlotAffiliationAndStatus
- Assertion scope: 真实仓储下领导事实/成员/归属有效；离职或角色/归属失配后不再授予团队负责人资格
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：详情不把负责人槽当普通成员归属；合法负责人槽应同时满足所属部门/团队不变量；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

### Requirement: 身份证号邮箱与生日的校验口径

#### Scenario: 身份证末位小写 x

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::identityAndEmailValidation
- Assertion scope: 小写x规范为X并推导生日
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：按大写 `X` 保存；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 身份证长度或字符非法

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::identityAndEmailValidation
- Assertion scope: 非法证件长度或字符返回VALIDATION_FAILED并定位idCard
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：返回 `VALIDATION_FAILED(idCard)`，不创建或变更记录；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 邮箱形状非法

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::identityAndEmailValidation
- Assertion scope: 非法邮箱形状及长度定位email
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：返回 `VALIDATION_FAILED(email)`；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 生日越界

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::idCardRequiredDateAndChecksumRules
- Assertion scope: 证件日期早于1900、未来日、无效日或校验位错误定位idCard
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：返回 `VALIDATION_FAILED(idCard)`；独立 birthday 字段按未知字段拒绝；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 容器为 UTC 时的业务当天

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::idCardBirthdayTodayUsesBusinessZone
- Assertion scope: 容器UTC时按东八区业务当天接受当天生日并拒绝未来日
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：按业务当天接受，不因 UTC 仍是前一日而拒绝；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 身份证号已被占用

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::duplicateIdentityDistinguishesActiveAndDepartedWithoutCreatingUser
- Assertion scope: 重复证件409且按在岗/离职提示，不创建重复人员
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：创建时在岗返回“已有此人（仍然在岗）”、离职返回“请为其办理复职（已离职）”；更新冲突返回 `STATE_CONFLICT`；均不创建重复用户、不静默覆盖既有记录；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 更新本人原身份证号允许

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::nonAdminIdentityChangeForbidsBeforeUniquenessCheck
- Assertion scope: 本人原号码回填不当作身份变更，非管理员变更在查重前拒绝
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：不按重复拒绝，允许保存其它资料；查重排除当前用户，不把自己的原值判为他人占用；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 多人未登记身份证号

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::unregisteredIdentityFieldsStayNullInDetail
- Assertion scope: 历史未登记证件维持null
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：唯一约束不生效，不因空值互相冲突；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

### Requirement: 组织任命锁后按最新状态与槽位校验

#### Scenario: 离职持锁时任命等待

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelSqliteTest.java::writeGuardSerializesTwoAssignments
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::organizationAuthorizationLocksBeforeChanges
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::organizationAuthorizationUsesCurrentActor
- Assertion scope: 两个真实事务分配串行，后者最终部门生效且各调用C一次；门闩→用户→部门→团队锁先于用户保存，flush/clear后才调用C；操作者已降员工时不能用旧管理员快照写入
- Coverage note: A本地覆盖仅限上述 Assertion scope，未列明的本地断言仍待补；跨模块联合验收还需检查：任命等待同一用户锁；离职提交后按已离职用户拒绝，不写入负责人；组织/任务修正不半写。

### Requirement: 用户记录职位联系信息与个人信息

#### Scenario: 用户的字段

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserControllerTest.java::detailExposesProfileFieldsWithoutAge
- Assertion scope: 详情返回人员资料合同字段，不伪造age字段
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：返回姓名、身份证号、邮箱、生日、角色、单值部门/团队归属、电话号码、MBTI 与在岗状态，不含年龄字段；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 归属通过关系表表达

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::detailReturnsActiveAffiliationProjection
  - [x] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::summaryCarriesNoAffiliationFields
- Assertion scope: 详情department/team为单对象；摘要不含departments/teams数组
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：归属以 `app_user.department_id/team_id` 当前单值字段为唯一权威，不读取、不返回 `user_department`/`user_team` 关系行，也不返回多个有效归属；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 未登记身份信息

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::unregisteredIdentityFieldsStayNullInDetail
- Assertion scope: 历史未登记证件/邮箱/生日保持null
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：详情中对应字段为空，而不是空串或占位值；画像上下文中的年龄显示「未填写」；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

### Requirement: 生命周期写入口在事务内锁定用户行

#### Scenario: 同一用户两个生命周期写串行

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserLifecycleLockSqliteTest.java::sameUserTransactionsSerializeAndSeeCommittedState
- Assertion scope: 两个真实事务串行，后者等待并读到前者提交的姓名After
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：后进入者在用户行锁上等待，取得锁后看到先提交事务的状态与槽位，不基于旧快照覆盖；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 锁必须在已有事务内

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserLifecycleLockSqliteTest.java::lockRequiresExistingTransaction
- Assertion scope: 无事务取用户锁抛IllegalTransactionStateException
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：取锁失败，不退化为进程内锁或静默空操作；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

### Requirement: 用户锁后使用数据库当前事实

#### Scenario: 锁后使用当前职位与状态

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelSqliteTest.java::writeGuardSerializesTwoAssignments
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::organizationAuthorizationLocksBeforeChanges
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::organizationAuthorizationUsesCurrentActor
- Assertion scope: 两个真实事务分配串行，后者最终部门生效且各调用C一次；门闩→用户→部门→团队锁先于用户保存，flush/clear后才调用C；操作者已降员工时不能用旧管理员快照写入
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：取得锁后按已提交的状态、部门/团队归属与负责人槽判定，不把锁前读到的旧值当作当前事实；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

### Requirement: 组织写锁序为用户、部门、团队

#### Scenario: 职位变更与任命串行

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelSqliteTest.java::writeGuardSerializesTwoAssignments
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::organizationAuthorizationLocksBeforeChanges
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::organizationAuthorizationUsesCurrentActor
- Assertion scope: 两个真实事务分配串行，后者最终部门生效且各调用C一次；门闩→用户→部门→团队锁先于用户保存，flush/clear后才调用C；操作者已降员工时不能用旧管理员快照写入
- Coverage note: A本地覆盖仅限上述 Assertion scope，未列明的本地断言仍待补；跨模块联合验收还需检查：按用户→部门→团队→任务锁序串行，后进入者按已提交的槽位、归属与状态判定；不能留下多个负责人槽或组织/任务半写。

### Requirement: 共享锁不改变授权与团队长边界

#### Scenario: 团队长边界不变

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::organizationAuthorizationTeamLeadOwnAndForeign
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::organizationAuthorizationTeamLeadCannotAppoint
- Assertion scope: 团队长只维护自己团队，其他团队拒绝；不能自行任命负责人
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：仍按 `backend--team` 返回 `FORBIDDEN`，共享用户锁不扩大其权限；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

### Requirement: 职位集合与分层

#### Scenario: 职位取值

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/PositionTest.java::adminAndFounderRemainDistinctValues
- Assertion scope: 管理员/创始人是独立枚举及角色、中文名称可解析，非法职位拒绝
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：其角色为管理员、创始人、部门老总、团队长、员工其中之一；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 层级比较

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/PositionTest.java::levelsFollowTheDeclaredHierarchy
- Assertion scope: 管理员/创始人同级且高于部门老总/团队长/员工，同级非严格更高
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：管理员与创始人同级；其余上下级只按组织树路径判定，不用职位数值额外放行；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 管理员与创始人仍是两个取值

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/PositionTest.java::adminAndFounderRemainDistinctValues
- Assertion scope: 管理员和创始人枚举及角色不同，中文名称独立
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：管理员与创始人是两个独立取值，不合并；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

### Requirement: 用户业务失败映射到稳定错误码

#### Scenario: 用户失败按操作条件映射

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::userLifecycle
- Assertion scope: 离职保留部门/team、清团队槽并失效；复职两个字段为空、角色员工，两个动作均撤销会话
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：返回对应稳定 code 和 HTTP 状态，并保持所列数据效果；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 重置失败不交付新密码

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::resetPersistenceFailureDoesNotDeliverPassword
- Assertion scope: saveWithPassword入口抛异常时无凭据响应、原密码hash不变且不撤销会话
- Coverage note: A缺口：真实事务在部分落库后故障的回滚尚待隔离数据库断言；当前故障注入发生在仓储写入口。

#### Scenario: 无权限与不存在分别处理

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::nonAdminCannotDisableOrResetPassword
  - [x] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::resetMissingUserDeliversNothing
- Assertion scope: 非管理员办理离职/重置FORBIDDEN，目标及会话不变；管理员重置不存在用户NOT_FOUND，不撤销会话
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：分别返回 `FORBIDDEN` 与 `NOT_FOUND`，文案不返回目标资料或内部查询细节；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

### Requirement: 复职清空归属池

#### Scenario: 复职回到员工池

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::restorePreservesPasswordAndClearsHistoryAffiliation
- Assertion scope: 复职保留原密码散列、清历史归属及槽位并撤销会话，调用C
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：用户状态恢复 `ENABLED`，部门/团队为空、无负责人槽、角色为员工，可由组织树重新分配；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 复职不恢复旧授权

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::restorePreservesPasswordAndClearsHistoryAffiliation
- Assertion scope: 复职保留原密码散列、清历史归属及槽位并撤销会话，调用C
- Coverage note: A本地覆盖仅限上述 Assertion scope，未列明的本地断言仍待补；跨模块联合验收还需检查：旧归属不自动生效，负责人槽不恢复，旧任务不把负责人改回复职人员；任务继续按顺延后的当前事实判断。

#### Scenario: 复职不改变密码且旧会话不复活

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::restorePreservesPasswordAndClearsHistoryAffiliation
- Assertion scope: 复职保留原密码散列、清历史归属及槽位并撤销会话，调用C
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：密码凭据不变，原会话继续失效，用户可用原密码重新登录；忘记密码走已有重置接口，不随复职新建密码或发送初始凭据；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 重复复职幂等

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::userLifecycleRepeatedRestoreDoesNotUndoAppointment
- Assertion scope: 重复复职不撤销后来任命，不再次调用C/撤销会话
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：返回成功或明确的当前状态结果，不重复清空、不创建新用户、不改写历史；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 复职与任命或移动并发

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelSqliteTest.java::writeGuardSerializesTwoAssignments
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::organizationAuthorizationLocksBeforeChanges
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::organizationAuthorizationUsesCurrentActor
- Assertion scope: 两个真实事务分配串行，后者最终部门生效且各调用C一次；门闩→用户→部门→团队锁先于用户保存，flush/clear后才调用C；操作者已降员工时不能用旧管理员快照写入
- Coverage note: A本地覆盖仅限上述 Assertion scope，未列明的本地断言仍待补；跨模块联合验收还需检查：按用户行锁串行；后进入者看到已复职、清空归属或最新任命事实，最终状态满足单值/槽位不变量，不把旧任务负责人或旧组织恢复。

### Requirement: 顶层用户只读且不可任职

#### Scenario: 顶层不能被纳入组织

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::organizationAuthorizationTopExcluded
- Assertion scope: 管理员/创始人不能分配到部门/团队、任命为负责人或离职，字段和角色不变
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：操作被拒绝，顶层节点只保留只读展示，不写入归属或槽位；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 顶层不可离职

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::organizationAuthorizationTopExcluded
- Assertion scope: 管理员/创始人不能分配到部门/团队、任命为负责人或离职，字段和角色不变
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：返回 `VALIDATION_FAILED`，账号状态与角色保持不变；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 只读区不授予额外权限

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::organizationAuthorizationTopExcluded
- Assertion scope: 顶层人员不能进入组织或担任负责人；任务权限与界面由B/D负责
- Coverage note: A本地覆盖仅限上述 Assertion scope，未列明的本地断言仍待补；跨模块联合验收还需检查：不提供角色/权限编辑或组织任命入口；任务维护与审核仍按当前负责人/当前审核人规则判定；B/D/E契约生成与展示部分：不提供角色/权限编辑或组织任命入口；任务维护与审核仍按当前负责人/当前审核人规则判定。

### Requirement: 组织事实写入统一触发修正

#### Scenario: 人员移动触发任务修正

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::organizationAuthorizationLocksBeforeChanges
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::repairFailurePropagatesForTransactionRollback
- Assertion scope: 门闩→用户→部门→团队锁先于用户保存，flush/clear后才调用C；C异常向调用方传播，不吞错（实际数据库回滚另见SQLite）
- Coverage note: A本地覆盖仅限上述 Assertion scope，未列明的本地断言仍待补；跨模块联合验收还需检查：旧领导槽与不匹配归属被释放，受影响任务的负责人有效性、审核人与通知关系按当前事实重算。

#### Scenario: 负责人任免触发任务修正

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::organizationAuthorizationLocksBeforeChanges
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::repairFailurePropagatesForTransactionRollback
- Assertion scope: 门闩→用户→部门→团队锁先于用户保存，flush/clear后才调用C；C异常向调用方传播，不吞错（实际数据库回滚另见SQLite）
- Coverage note: A本地覆盖仅限上述 Assertion scope，未列明的本地断言仍待补；跨模块联合验收还需检查：任务先检查负责人顺延，再重算当前审核人与收件资格；不改变任务状态或轮次。

#### Scenario: 离职复职触发任务修正

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::restorePreservesPasswordAndClearsHistoryAffiliation
- Assertion scope: 复职保留原密码散列、清历史归属及槽位并撤销会话，调用C
- Coverage note: A本地覆盖仅限上述 Assertion scope，未列明的本地断言仍待补；跨模块联合验收还需检查：离职立即触发负责人顺延和通知刷新，复职不恢复旧任务负责人但触发当前事实重算；重复执行幂等。

#### Scenario: 组织删除触发任务修正

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::departmentCommandsArchiveIncludesDeparted
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::teamCommandsDeleteIncludesDeparted
- Assertion scope: 部门归档清理人员并传已删除部门排除上下文；团队删除只清team并保留部门
- Coverage note: A本地覆盖仅限上述 Assertion scope，未列明的本地断言仍待补；跨模块联合验收还需检查：团队删除按普通组织变化重算且保留部门任务；部门归档只修改组织及人员事实，任务由所属部门删除派生归档并被普通 查询入口 排除，独立管理员查询只读，不执行任务自动修正。

#### Scenario: 修正失败整体回滚

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelSqliteTest.java::repairFailureRollsBackAffiliationAndSlot
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelSqliteTest.java::databaseFailureRollsBackArchiveAndLeaderSlots
- Assertion scope: 真实事务中C失败后用户团队/角色和团队负责人槽回滚；数据库trigger中止团队停用时部门状态、用户team及负责人槽均回滚
- Coverage note: A本地覆盖仅限上述 Assertion scope，未列明的本地断言仍待补；跨模块联合验收还需检查：组织事实、用户归属、任务与通知整体回滚，不留下半写或旧审核人继续处理。

#### Scenario: 读取不修复脏数据

- Test/check:
  - [x] python -c "from pathlib import Path; r=Path('pandora_server/src/com/pandora/server/controller'); assert not any('reconcileBeforeRead' in p.read_text(encoding='utf-8') or 'RelationReadGate' in p.read_text(encoding='utf-8') for p in r.glob('*.java')); assert not Path('pandora_server/src/com/pandora/server/services/RelationReadGate.java').exists()"
- Assertion scope: 所有Controller源码无旧读取前对账调用及依赖，旧RelationReadGate源文件不存在；不以此断言B的全部getter。
- Coverage note: A本地覆盖仅限上述 Assertion scope，未列明的本地断言仍待补；跨模块联合验收还需检查：只报告/安全拒绝，不自动改字段、槽位、任务或通知；修复只走显式迁移或组织事实修正。

### Requirement: 人员列表与详情只暴露单值归属

#### Scenario: 列表摘要携带单值标识

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::summaryCarriesNoAffiliationFields
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelSqliteTest.java::realMemberQueryFiltersDepartedAndArchive
- Assertion scope: 摘要无多值数组；真实分页按单值部门/team过滤在职成员
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：每行只含单个 `departmentId`/`teamId` 与既有识别字段，可直接按部门/团队分组，不需要再调用旧关系接口；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 详情单个对象

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::detailReturnsActiveAffiliationProjection
- Assertion scope: 详情department/team为单对象、team内含deptId
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：`department` 与 `team` 各为单个对象，团队对象含 `deptId`；不出现 `departments`/`teams` 数组；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 空归属成功

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::detailWithoutAffiliationsReturnsEmptyArrays
- Assertion scope: 无归属详情成功且department/team为null
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：摘要标识为 null、详情对象为 null，请求成功；不以空数组或旧关系行填充；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 归档或离职隐藏

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelSqliteTest.java::effectiveFactsRequireCurrentRoleSlotAffiliationAndStatus
- Assertion scope: 离职用户有效归属/成员/负责人资格隐藏
- Coverage note: A本地覆盖仅限上述 Assertion scope，未列明的本地断言仍待补；跨模块联合验收还需检查：有效列表与详情不返回该归属；任务、历史与审计仍保留，读取不自动修复。

#### Scenario: 不查询旧关系表

- Test/check:
  - [x] python -c "from pathlib import Path; r=Path('pandora_server/src/com/pandora/server'); forbidden=('UserDepartmentRepository','UserTeamRepository','UserDepartmentService','UserTeamService'); assert not [(str(p),x) for p in r.rglob('*.java') if 'tests' not in p.parts and p.name != 'TargetSchemaContractValidator.java' for x in forbidden if x in p.read_text(encoding='utf-8')]"
- Assertion scope: 非测试运行时Java源码不引用旧关系仓储/服务；仅静态检查旧模型退役，不检查生成客户端。
- Coverage note: B/D/E契约生成与展示部分：只查询 `app_user` 单值字段和部门/团队实体，不出现 `user_department`/`user_team` 查询、请求或响应结构 关系集合或旧客户端 操作定义。

### Requirement: 用户模块旧归属模型退役

#### Scenario: 用户资料不写归属

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::profileUpdatesCarryNoAffiliationFields
- Assertion scope: 资料请求无归属字段，普通更新保留现有投影
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：请求中的 `departmentId/teamId/departments/teams` 一律按非法字段拒绝，归属只经部门/团队命令写入；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 离职与复职只用单值字段

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::restorePreservesPasswordAndClearsHistoryAffiliation
- Assertion scope: 复职保留原密码散列、清历史归属及槽位并撤销会话，调用C
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：离职保留 `department_id/team_id` 但清负责人槽，复职清空两字段与残留槽；不读写任何旧关系行；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 启动校验旧模型

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationSchemaReadinessTest.java::legacyOrIncompleteSchemaFailsClosed
- Assertion scope: 旧表或未退役标记导致启动检查失败
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：缺少单值列或仍存在 `user_department`/`user_team` 表时拒绝启动，不进入兼容模式；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 代码与契约无旧引用

- Test/check:
  - [x] python -c "from pathlib import Path; r=Path('pandora_server/src/com/pandora/server'); forbidden=('UserDepartmentRepository','UserTeamRepository','UserDepartmentService','UserTeamService'); assert not [(str(p),x) for p in r.rglob('*.java') if 'tests' not in p.parts and p.name != 'TargetSchemaContractValidator.java' for x in forbidden if x in p.read_text(encoding='utf-8')]"
- Assertion scope: 非测试运行时Java源码不引用旧关系仓储/服务；仅静态检查旧模型退役，不检查生成客户端。
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：不存在 `UserDepartment`/`UserTeam` 类型、旧仓储/服务、旧 API 操作定义 或旧表 SQL；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

### Requirement: 组织与人员读取无修正副作用

#### Scenario: 用户与资料读取无写入

- Test/check:
  - [x] python -c "from pathlib import Path; r=Path('pandora_server/src/com/pandora/server/controller'); assert not any('reconcileBeforeRead' in p.read_text(encoding='utf-8') or 'RelationReadGate' in p.read_text(encoding='utf-8') for p in r.glob('*.java')); assert not Path('pandora_server/src/com/pandora/server/services/RelationReadGate.java').exists()"
- Assertion scope: 所有Controller源码无旧读取前对账调用及依赖，旧RelationReadGate源文件不存在；不以此断言B的全部getter。
- Coverage note: A本地覆盖仅限上述 Assertion scope，未列明的本地断言仍待补；跨模块联合验收还需检查：不写用户、部门、团队、关系、任务或通知，不触发对账/修正；重复读取结果只随已提交事实变化。

#### Scenario: 任务相关读取无写入

- Test/check:
  - [x] python -c "from pathlib import Path; r=Path('pandora_server/src/com/pandora/server/controller'); assert not any('reconcileBeforeRead' in p.read_text(encoding='utf-8') or 'RelationReadGate' in p.read_text(encoding='utf-8') for p in r.glob('*.java')); assert not Path('pandora_server/src/com/pandora/server/services/RelationReadGate.java').exists()"
- Assertion scope: 所有Controller源码无旧读取前对账调用及依赖，旧RelationReadGate源文件不存在；不以此断言B的全部getter。
- Coverage note: A本地覆盖仅限上述 Assertion scope，未列明的本地断言仍待补；跨模块联合验收还需检查：不调用 `reconcileBeforeRead`，不补写 `task_user`、通知或负责人字段；无权限/脏数据只安全拒绝或报告。

#### Scenario: 旧读前对账入口不存在

- Test/check:
  - [x] python -c "from pathlib import Path; r=Path('pandora_server/src/com/pandora/server/controller'); assert not any('reconcileBeforeRead' in p.read_text(encoding='utf-8') or 'RelationReadGate' in p.read_text(encoding='utf-8') for p in r.glob('*.java')); assert not Path('pandora_server/src/com/pandora/server/services/RelationReadGate.java').exists()"
- Assertion scope: 所有Controller源码无旧读取前对账调用及依赖，旧RelationReadGate源文件不存在；不以此断言B的全部getter。
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：不存在 `reconcileBeforeRead` 调用或写入型读前对账实现；旧 `UserTeamController` 等随旧模型删除；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 普通员工读取组织目录

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelSqliteTest.java::effectiveFactsRequireCurrentRoleSlotAffiliationAndStatus
- Assertion scope: 真实仓储下领导事实/成员/归属有效；离职或角色/归属失配后不再授予团队负责人资格
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：可读取当前有效组织与单值 `departmentId/teamId` 摘要，分页/筛选/权限与既有用户查看合同一致，不返回 `departments`/`teams` 完整数组；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 读取失败不自动修复

- Test/check:
  - [x] python -c "from pathlib import Path; r=Path('pandora_server/src/com/pandora/server/controller'); assert not any('reconcileBeforeRead' in p.read_text(encoding='utf-8') or 'RelationReadGate' in p.read_text(encoding='utf-8') for p in r.glob('*.java')); assert not Path('pandora_server/src/com/pandora/server/services/RelationReadGate.java').exists()"
- Assertion scope: 所有Controller源码无旧读取前对账调用及依赖，旧RelationReadGate源文件不存在；不以此断言B的全部getter。
- Coverage note: A本地覆盖仅限上述 Assertion scope，未列明的本地断言仍待补；跨模块联合验收还需检查：只返回真实事实或明确错误，不写库、不补关系、不触发顺延或通知修正。

### Requirement: 负责人任命派生角色且单一槽位

#### Scenario: 部门负责人改团队长被拒

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelJsonTest.java::forbiddenFieldsIncludingNullAreRejected
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::teamCommands
- Assertion scope: 直接改职位请求拒绝；合法组织调任释放部门槽并派生团队角色
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：资料变更被拒绝，角色与部门负责人关系保持不变；通过组织调任先释放部门槽后可成为团队长；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 团队负责人改员工被拒

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelJsonTest.java::forbiddenFieldsIncludingNullAreRejected
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::teamAssignmentsSameTeamDemotes
- Assertion scope: 直接改职位请求拒绝；合法普通栈命令释放领导槽并派生员工
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：拒绝资料变更，不自动移除其团队负责人身份；离任须走槽位清空/调任；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 负责人精确职位允许

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::departmentCommands
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::teamCommands
- Assertion scope: 合法任命派生部门老总且清team；合法任命派生团队长且清旧部门槽
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：角色随任命变为部门老总或团队长，对应负责人关系成立，旧槽释放；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 负责人可空且同一时刻仅一个槽位

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::departmentCommandsClearAndNoop
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::teamCommandsClearAndNoop
- Assertion scope: 解除部门任命后保留成员归属、角色员工；解除团队任命后保留成员归属、角色员工
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：空负责人允许；同一时刻至多保留一个负责人槽，新任命释放旧槽，不保留多组织负责；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 部门老总合法调任团队长

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::teamCommands
- Assertion scope: 部门老总经任命调任团队长，释放原部门槽并写新部门、团队及角色
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：部门负责人槽释放、团队与部门归属重写、角色变团队长，任命成功而非以“已有槽/部门不同”拒绝；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

### Requirement: 有效归属投影与候选池修复

#### Scenario: 悬空部门人员进入候选池

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelSqliteTest.java::candidatePoolProjectsMissingAndInactiveDepartment
- Assertion scope: 源码断言不存在及停用部门均进入全局池，投影部门/团队为空，组织筛选不包含该用户
- Coverage note: 上述定位只覆盖列明的组织事实、投影和替身修正调用；跨B/C的真实资源事务仍待联合验收，不把本地回滚测试替代联合验收。

#### Scenario: 空部门保留失效团队也可发现

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelSqliteTest.java::candidatePoolProjectsMissingAndInactiveDepartment
- Assertion scope: 源码断言部门为空且仍有团队历史值的用户进入池，投影团队为空
- Coverage note: 上述定位只覆盖列明的组织事实、投影和替身修正调用；跨B/C的真实资源事务仍待联合验收，不把本地回滚测试替代联合验收。

#### Scenario: 有效部门失效团队进入普通栈

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelSqliteTest.java::departmentStackRetainsInvalidTeamMembers
- Assertion scope: 源码断言不存在/停用/跨部门团队不隐藏有效部门用户，团队投影为空，团队筛选不纳入
- Coverage note: 上述定位只覆盖列明的组织事实、投影和替身修正调用；跨B/C的真实资源事务仍待联合验收，不把本地回滚测试替代联合验收。

#### Scenario: 池与成员投影读取无写入

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelSqliteTest.java::candidatePoolReadsArePureAndPaged
- Assertion scope: 源码断言关键词分页总数一致；读取后原始部门、团队、角色和负责人槽未改变，无资源修正调用
- Coverage note: 上述定位只覆盖列明的组织事实、投影和替身修正调用；跨B/C的真实资源事务仍待联合验收，不把本地回滚测试替代联合验收。

#### Scenario: 候选人员显式分配真实部门

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::assignmentRepairsDanglingSourceAndReleasesSlots
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelSqliteTest.java::repairFailureRollsBackStaleAffiliation
- Assertion scope: 源码断言失效/空部门显式分配成功、旧槽释放、团队空且角色员工；实际变化调用修正恰一次，重复完整目标不调用；修正失败真实事务回滚
- Coverage note: 上述定位只覆盖列明的组织事实、投影和替身修正调用；跨B/C的真实资源事务仍待联合验收，不把本地回滚测试替代联合验收。

#### Scenario: 失效团队人员显式分配真实团队

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::assignmentRepairsDanglingSourceAndReleasesSlots
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::repairStillChecksEffectiveSourceAndTarget
- Assertion scope: 源码断言失效团队显式重分配并同步部门、释放旧负责人槽、派生员工；有效部门来源不可越权，目标无效仍拒绝
- Coverage note: 上述定位只覆盖列明的组织事实、投影和替身修正调用；跨B/C的真实资源事务仍待联合验收，不把本地回滚测试替代联合验收。


## backend--user-department

### Requirement: 单值部门归属为唯一权威

#### Scenario: 单值字段读取

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::departmentAssignments
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::departmentAssignmentsSameDepartmentDemotes
- Assertion scope: 团队成员跨部门移动后仅保留新部门，团队为空且角色员工；本部门负责人落本部门普通栈时清原槽、角色员工并调用一次C
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：部门归属只来自 `app_user.department_id`，最多一个部门，不返回关系行数组或第二套部门集合；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 旧关系表不存在

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationMigrationMysqlTest.java::exportAllRowsOnceAndUnresolvedBlocks
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationMigrationMysqlTest.java::emptyBaselinePreflightAndForwardRecovery
- Assertion scope: 隔离MySQL源码断言退役后旧关系表不存在、导出幂等，部分DROP后可前向恢复
- Coverage note: A缺口：旧表全部索引/外键消失及所有运行时无旧表查询需再补结构检查；未运行MySQL，不能声明迁移已验证。

#### Scenario: 旧关系行不参与当前事实

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::departmentAssignments
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::departmentAssignmentsSameDepartmentDemotes
- Assertion scope: 团队成员跨部门移动后仅保留新部门，团队为空且角色员工；本部门负责人落本部门普通栈时清原槽、角色员工并调用一次C
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：这些行只进入迁移审计与裁决，不被运行时读取、合并或回退为当前归属；迁移完成后表被删除；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

### Requirement: 部门归属命令

#### Scenario: 分配部门到直属普通栈

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::departmentAssignments
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::departmentAssignmentsSameDepartmentDemotes
- Assertion scope: 团队成员跨部门移动后仅保留新部门，团队为空且角色员工；本部门负责人落本部门普通栈时清原槽、角色员工并调用一次C
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：用户 `department_id` 写入该部门、`team_id` 为空、全部负责人槽释放、角色为员工，返回更新后的单值归属；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 同部门普通成员幂等

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::departmentAssignmentsNoop
- Assertion scope: 完整同部门直属普通状态重复分配不调用C
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：返回成功，不产生写库或修正副作用，不新增关系行；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 部门负责人同组织降任

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::departmentAssignmentsSameDepartmentDemotes
- Assertion scope: 本部门负责人落本部门普通栈时清原槽、角色员工并调用一次C
- Coverage note: A本地覆盖仅限上述 Assertion scope，未列明的本地断言仍待补；跨模块联合验收还需检查：这是真实降任：D 负责人槽释放、用户落 D 部门直属普通栈、团队为空、角色为员工，触发组织事实修正与通知刷新。

#### Scenario: 团队成员拖到部门直属

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::departmentAssignments
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::departmentAssignmentsSameDepartmentDemotes
- Assertion scope: 团队成员跨部门移动后仅保留新部门，团队为空且角色员工；本部门负责人落本部门普通栈时清原槽、角色员工并调用一次C
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：用户 `team_id` 清空、部门仍为 D、角色为员工；若其仍是团队负责人则同时释放团队负责人槽，只经这一条命令完成；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 换部门清空不匹配团队

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::dirtyCandidateAndOldLeaderBlockReplacementWithoutMutation
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::organizationAuthorizationDirtySlotRejectedWithoutRepair
- Assertion scope: 脏旧负责人阻止替换；脏候选不能移动，候选/旧槽均保留且无C调用；操作者负责人槽与归属不一致时拒绝，不调用C
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：`department_id=D2`、`team_id` 清空，原部门/团队负责人槽如指向该用户则释放，事务内完成；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 移除部门回池

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::departmentAssignmentsPoolAndNoop
- Assertion scope: 移除部门回池后两个字段为空，重复移除不调用C
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：用户部门与团队均为空、全部负责人槽释放、角色为员工，重复清空完整目标状态仍成功且不重复修正；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 释放部门负责人槽

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::departmentAssignments
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::departmentAssignmentsSameDepartmentDemotes
- Assertion scope: 团队成员跨部门移动后仅保留新部门，团队为空且角色员工；本部门负责人落本部门普通栈时清原槽、角色员工并调用一次C
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：D1 负责人槽清空，用户只保留 D2 单值归属、团队为空，角色为员工；不允许保留两个部门或负责人槽；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 释放团队负责人槽

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::departmentAssignments
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::departmentAssignmentsSameDepartmentDemotes
- Assertion scope: 团队成员跨部门移动后仅保留新部门，团队为空且角色员工；本部门负责人落本部门普通栈时清原槽、角色员工并调用一次C
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：T1 负责人槽清空、旧团队归属清空，用户按目标部门直属普通成员保存，角色为员工；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 部门命令失败回滚

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelSqliteTest.java::repairFailureRollsBackAffiliationAndSlot
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelSqliteTest.java::databaseFailureRollsBackArchiveAndLeaderSlots
- Assertion scope: 真实事务中C失败后用户团队/角色和团队负责人槽回滚；数据库trigger中止团队停用时部门状态、用户team及负责人槽均回滚
- Coverage note: A本地覆盖仅限上述 Assertion scope，未列明的本地断言仍待补；跨模块联合验收还需检查：部门、团队、负责人槽、角色、任务与通知全部回滚，用户保持命令前完整状态。

#### Scenario: 根用户拒绝

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::organizationAuthorizationTopExcluded
- Assertion scope: 管理员/创始人不能分配到部门/团队、任命为负责人或离职，字段和角色不变
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：返回 `VALIDATION_FAILED(userId)`，不写入部门、团队或角色；顶层用户只能只读展示；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 归档部门拒绝

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::departmentCommandsArchiveIncludesDeparted
- Assertion scope: 部门及下属团队失效，在职和离职成员归属清空；其他部门不变，C收到已删除部门排除集合
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：无条件授权者返回 `NOT_FOUND`，目标依赖授权者返回 `FORBIDDEN`，不写入归属；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 旧端点不可用

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelHttpTest.java::retiredRoutesAre404
- Assertion scope: 旧部门/团队关系GET/POST/DELETE均404且无服务写入
- Coverage note: B/D/E契约生成与展示部分：返回 404，不读取、写入或回退到用户字段/旧关系表；OpenAPI 与生成客户端不存在这些 操作定义。

#### Scenario: 旧载荷拒绝

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelHttpTest.java::unknownAndRetiredFieldsFailBeforeServices
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelJsonTest.java::forbiddenFieldsIncludingNullAreRejected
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
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::departmentAssignments
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::departmentAssignmentsSameDepartmentDemotes
- Assertion scope: 团队成员跨部门移动后仅保留新部门，团队为空且角色员工；本部门负责人落本部门普通栈时清原槽、角色员工并调用一次C
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：按命令不变量执行；不因旧关系表缺失或旧矩阵判断放行，仍拒绝根用户、归档部门和非法字段；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 部门老总维护本部门

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::organizationAuthorizationDepartmentHeadOwnScope
- Assertion scope: 部门老总可维护本人部门/下属团队，跨部门请求拒绝且原状态保留
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：在本部门范围内执行成功；写入后本部门成员事实与负责人槽一致；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 部门老总越界

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::organizationAuthorizationSourceAndTarget
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::organizationAuthorizationTeamLeadOwnAndForeign
- Assertion scope: 部门老总不能把其他部门人员移入本人部门，源状态不变且无C调用；团队长可从池分配和移除本人团队员工，跨团队拒绝
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：返回 `FORBIDDEN`，不读取或改写目标归属，不泄露目标是否存在；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 团队长和员工拒绝

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::baseNoPermissionReadsNothing
- Assertion scope: 团队长和员工调用部门命令被拒，用户/组织仓储、门闩及C无交互
- Coverage note: A缺口：同部门、同团队、关联关系的逐个参数化上下文尚未覆盖；基准角色拒绝已列明。

#### Scenario: 目标用户不存在

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::organizationAuthorizationMissingTargets
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationRecordCommandsTest.java::missingWriteTargetsDistinguishGlobalAndScopedActors
- Assertion scope: 管理员遇缺失用户、部门、团队返回NOT_FOUND且不调用C；管理员改名缺目标404，部门老总缺目标403
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：返回 `NOT_FOUND`，不写入部门、团队或负责人槽；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 并发冲突回滚

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelSqliteTest.java::repairFailureRollsBackAffiliationAndSlot
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelSqliteTest.java::databaseFailureRollsBackArchiveAndLeaderSlots
- Assertion scope: 真实事务中C失败后用户团队/角色和团队负责人槽回滚；数据库trigger中止团队停用时部门状态、用户team及负责人槽均回滚
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：按用户 → 部门 → 团队锁序串行；后进入者按已提交事实重判，失败者整体回滚，不留下多个负责人槽或部门/团队不一致；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 修正失败整体回滚

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelSqliteTest.java::repairFailureRollsBackAffiliationAndSlot
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelSqliteTest.java::databaseFailureRollsBackArchiveAndLeaderSlots
- Assertion scope: 真实事务中C失败后用户团队/角色和团队负责人槽回滚；数据库trigger中止团队停用时部门状态、用户team及负责人槽均回滚
- Coverage note: A本地覆盖仅限上述 Assertion scope，未列明的本地断言仍待补；跨模块联合验收还需检查：部门、团队、负责人槽、任务与通知全部回滚，不留下半写归属。

### Requirement: 部门成员当前事实查询

#### Scenario: 按部门查询当前成员

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelSqliteTest.java::realMemberQueryFiltersDepartedAndArchive
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelSqliteTest.java::effectiveFactsRequireCurrentRoleSlotAffiliationAndStatus
- Assertion scope: 按部门/team分页包含在职成员；离职后不包含，持久化部门历史仍在；真实仓储下领导事实/成员/归属有效；离职或角色/归属失配后不再授予团队负责人资格
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：返回 `department_id` 等于该部门且在职的用户分页，条目含单个部门字段，不含关系行或第二部门；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 用户详情单值展示

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::detailReturnsActiveAffiliationProjection
- Assertion scope: 用户详情返回单个department/team投影
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：`department` 为单个对象或 null，`team` 为单个对象或 null，不返回 `departments`/`teams` 数组；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 旧查询不可用

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelHttpTest.java::retiredRoutesAre404
- Assertion scope: 旧部门/团队关系GET/POST/DELETE均404且无服务写入
- Coverage note: B/D/E契约生成与展示部分：返回 404，不回退到用户字段、旧关系表或客户端缓存。

#### Scenario: 归档部门成员不返回

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelSqliteTest.java::realMemberQueryFiltersDepartedAndArchive
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelSqliteTest.java::effectiveFactsRequireCurrentRoleSlotAffiliationAndStatus
- Assertion scope: 按部门/team分页包含在职成员；离职后不包含，持久化部门历史仍在；真实仓储下领导事实/成员/归属有效；离职或角色/归属失配后不再授予团队负责人资格
- Coverage note: A本地覆盖仅限上述 Assertion scope，未列明的本地断言仍待补；跨模块联合验收还需检查：该用户不出现在部门成员查询与用户详情有效归属中；历史任务/审计仍保留。

#### Scenario: 读取不授权写

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::baseNoPermissionReadsNothing
- Assertion scope: 团队长和员工调用部门命令被拒，用户/组织仓储、门闩及C无交互
- Coverage note: A缺口：读取组织事实之后再写的连续调用尚无显式断言；当前仅证明基准角色没有写权。


### Requirement: 旧部门关系模型退役与审计迁移

#### Scenario: 导出旧行到审计

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationMigrationMysqlTest.java::exportAllRowsOnceAndUnresolvedBlocks
- Assertion scope: 有效/失效旧部门和团队共4行幂等导出；未裁决阻止加列，具名裁决后回填角色/归属并退役旧表，审计仍保留
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：每行以 `business_audit_log` 记录保留用户、部门、旧状态与时间，审计写入成功后才允许后续 DDL；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 多部门异常未裁决中止

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationMigrationMysqlTest.java::exportAllRowsOnceAndUnresolvedBlocks
  - [x] scripts/ci/tests/test_organization_migration.py::MigrationGate.test_inactive_organization_slots_require_explicit_decision
- Assertion scope: 纯预检中停用部门/团队残留槽均必须裁决，明确USE_TEAM后不保留原领导槽； 导出全部有效/失效旧行、未裁决时V49在加列前失败，具名裁决后成功
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：迁移在任何归属列收紧或删表前失败，报告用户与旧行，不自动择一；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 裁决后迁移成功并删表

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationMigrationMysqlTest.java::exportAllRowsOnceAndUnresolvedBlocks
- Assertion scope: 有效/失效旧部门和团队共4行幂等导出；未裁决阻止加列，具名裁决后回填角色/归属并退役旧表，审计仍保留
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：单值部门写入、旧表导出、旧表删除、旧代码引用移除在同一发布序列完成；目标 结构 无 `user_department`；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 迁移失败不开放

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationSchemaReadinessTest.java::legacyOrIncompleteSchemaFailsClosed
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationMigrationMysqlTest.java::emptyBaselinePreflightAndForwardRecovery
- Assertion scope: 旧表或未完成标记使启动检查失败；隔离库V1至48→预检→49；无V50或残留task.disabled在DROP前阻断；部分DROP恢复、重复迁移后两旧表和临时状态表不存在
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：应用启动失败或健康检查拒绝开放，不进入“旧表仍可读/新字段半写”的半模型状态；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 旧代码路径不存在

- Test/check:
  - [x] python -c "from pathlib import Path; r=Path('pandora_server/src/com/pandora/server'); forbidden=('UserDepartmentRepository','UserTeamRepository','UserDepartmentService','UserTeamService'); assert not [(str(p),x) for p in r.rglob('*.java') if 'tests' not in p.parts and p.name != 'TargetSchemaContractValidator.java' for x in forbidden if x in p.read_text(encoding='utf-8')]"
- Assertion scope: 非测试运行时Java源码不引用旧关系仓储/服务；仅静态检查旧模型退役，不检查生成客户端。
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：不存在 `UserDepartment`、`user_department`、`/api/user-departments` 或旧 操作定义 的运行时引用；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 启动检查旧表存在失败

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationSchemaReadinessTest.java::legacyOrIncompleteSchemaFailsClosed
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationMigrationMysqlTest.java::emptyBaselinePreflightAndForwardRecovery
- Assertion scope: 旧表或未完成标记使启动检查失败；隔离库V1至48→预检→49；无V50或残留task.disabled在DROP前阻断；部分DROP恢复、重复迁移后两旧表和临时状态表不存在
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：启动检查失败并给出明确 结构 错误，不提供降级读取或兼容开关；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

## backend--user-team

### Requirement: 单值团队归属为唯一权威

#### Scenario: 单值字段读取

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::teamAssignments
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::teamAssignmentsSameTeamDemotes
- Assertion scope: 跨团队移动同步新部门、唯一团队及员工角色；本团队负责人落普通栈后清槽、角色员工
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：团队归属只来自 `app_user.team_id`，最多一个团队，且团队所属部门等于用户部门；不返回关系行数组或第二套团队集合；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 旧关系表不存在

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationMigrationMysqlTest.java::exportAllRowsOnceAndUnresolvedBlocks
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationMigrationMysqlTest.java::emptyBaselinePreflightAndForwardRecovery
- Assertion scope: 隔离MySQL源码断言退役后旧关系表不存在、导出幂等，部分DROP后可前向恢复
- Coverage note: A缺口：旧表全部索引/外键消失及所有运行时无旧表查询需再补结构检查；未运行MySQL，不能声明迁移已验证。

#### Scenario: 旧关系行不参与当前事实

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::teamAssignments
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::teamAssignmentsSameTeamDemotes
- Assertion scope: 跨团队移动同步新部门、唯一团队及员工角色；本团队负责人落普通栈后清槽、角色员工
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：这些行只进入迁移审计与裁决，不被运行时读取、合并或回退为当前归属；迁移完成后表被删除；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

### Requirement: 团队归属命令

#### Scenario: 分配团队到普通栈

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::teamAssignments
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::teamAssignmentsSameTeamDemotes
- Assertion scope: 跨团队移动同步新部门、唯一团队及员工角色；本团队负责人落普通栈后清槽、角色员工
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：用户 `team_id` 写入该团队、`department_id` 派生为团队所属部门、全部负责人槽释放、角色为员工，返回更新后的单值归属；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 同团队普通成员幂等

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::teamAssignmentsNoopDoesNotRepair
- Assertion scope: 完整同团队普通状态重复分配不调用C
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：返回成功，不产生写库或修正副作用，不新增关系行；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 团队负责人同组织降任

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::teamAssignmentsSameTeamDemotes
- Assertion scope: 本团队负责人落普通栈后清槽、角色员工
- Coverage note: A本地覆盖仅限上述 Assertion scope，未列明的本地断言仍待补；跨模块联合验收还需检查：这是真实降任：T 负责人槽释放、用户落 T 团队普通栈、部门为 T 的部门、角色为员工，触发组织事实修正与通知刷新。

#### Scenario: 部门负责人拖入团队普通栈

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::teamAssignments
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::teamAssignmentsSameTeamDemotes
- Assertion scope: 跨团队移动同步新部门、唯一团队及员工角色；本团队负责人落普通栈后清槽、角色员工
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：D 负责人槽释放、用户 `department_id=D`、`team_id=T`、角色为员工；一条命令完成，不允许保留部门负责人槽；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 跨部门换团队派生部门

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::teamAssignments
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::teamAssignmentsSameTeamDemotes
- Assertion scope: 跨团队移动同步新部门、唯一团队及员工角色；本团队负责人落普通栈后清槽、角色员工
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：同一事务写入 `department_id=D2` 与 `team_id=T2`，旧部门归属被替换，不保留两个部门或两个团队；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 移除团队保留部门

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::teamAssignmentsRemovalRetainsDepartment
- Assertion scope: 移除团队释放团队领导槽，保留部门并降员工
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：`team_id` 为空、部门保留；若用户是团队负责人则释放该槽并派生员工；重复清空完整目标状态仍成功且不重复修正；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 空团队时部门负责人不被误降

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::teamRemovalDoesNotDemoteDepartmentHead
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::teamRemovalRejectsEmptyFieldWithResidualLeaderSlot
- Assertion scope: 无team的合法部门负责人清团队仍保留部门归属（槽保留待直接断言）/角色，无C调用；空团队但残留团队槽时返回STATE_CONFLICT，原字段/角色/槽不变，已取得用户锁且无C调用
- Coverage note: A本地覆盖仅限上述 Assertion scope，未列明的本地断言仍待补；跨模块联合验收还需检查：返回成功且为 无变化操作：部门负责人槽、部门和部门老总角色保持不变，不触发降任或通知修正。

#### Scenario: 移除普通团队成员

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::teamAssignmentsRemovalRetainsDepartment
- Assertion scope: 移除团队释放团队领导槽，保留部门并降员工
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：只清 `team_id`、保留部门、角色仍为员工；不释放部门负责人槽（该用户没有）；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 释放旧团队负责人槽

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::teamAssignments
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::teamAssignmentsSameTeamDemotes
- Assertion scope: 跨团队移动同步新部门、唯一团队及员工角色；本团队负责人落普通栈后清槽、角色员工
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：T1 负责人槽释放，用户只保留 T2 与派生部门，角色为员工；普通团队命令不保留任何负责人槽；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 团队命令失败回滚

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelSqliteTest.java::repairFailureRollsBackAffiliationAndSlot
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelSqliteTest.java::databaseFailureRollsBackArchiveAndLeaderSlots
- Assertion scope: 真实事务中C失败后用户团队/角色和团队负责人槽回滚；数据库trigger中止团队停用时部门状态、用户team及负责人槽均回滚
- Coverage note: A本地覆盖仅限上述 Assertion scope，未列明的本地断言仍待补；跨模块联合验收还需检查：团队、部门、负责人槽、角色、任务与通知全部回滚，用户保持命令前完整状态。

#### Scenario: 根用户拒绝

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::organizationAuthorizationTopExcluded
- Assertion scope: 管理员/创始人不能分配到部门/团队、任命为负责人或离职，字段和角色不变
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：返回 `VALIDATION_FAILED(userId)`，不写入团队、部门或角色；顶层用户只能只读展示；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 归档团队拒绝

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::departmentCommandsArchiveIncludesDeparted
- Assertion scope: 部门及下属团队失效，在职和离职成员归属清空；其他部门不变，C收到已删除部门排除集合
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：无条件授权者返回 `NOT_FOUND`，目标依赖授权者返回 `FORBIDDEN`，不写入归属；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 旧端点不可用

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelHttpTest.java::retiredRoutesAre404
- Assertion scope: 旧部门/团队关系GET/POST/DELETE均404且无服务写入
- Coverage note: B/D/E契约生成与展示部分：返回 404，不读取、写入或回退到用户字段/旧关系表；OpenAPI 与生成客户端不存在这些 操作定义。

#### Scenario: 旧载荷拒绝

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelHttpTest.java::unknownAndRetiredFieldsFailBeforeServices
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelJsonTest.java::forbiddenFieldsIncludingNullAreRejected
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
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::organizationAuthorizationTeamLeadOwnAndForeign
- Assertion scope: 团队长可从池分配和移除本人团队员工，跨团队拒绝
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：在本团队范围内执行成功；写入后部门与团队一致，负责人槽不重复；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 团队长越界

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::organizationAuthorizationSourceAndTarget
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::organizationAuthorizationTeamLeadOwnAndForeign
- Assertion scope: 部门老总不能把其他部门人员移入本人部门，源状态不变且无C调用；团队长可从池分配和移除本人团队员工，跨团队拒绝
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：返回 `FORBIDDEN`，不读取或改写目标归属，不因同部门放行；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 部门老总维护本部门团队

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::organizationAuthorizationDepartmentHeadOwnScope
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::organizationAuthorizationSourceAndTarget
- Assertion scope: 本部门团队分配/任命成功，跨部门分配被拒；不能把外部门成员移入本人部门
- Coverage note: A缺口：跨部门团队目标的分配/移除命令全矩阵尚未逐项覆盖。

#### Scenario: 员工拒绝

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::teamBaseNoPermissionReadsNothing
- Assertion scope: 员工调用团队分配及移除均403，目标读取前拒绝；用户/组织仓储、门闩及C无交互
- Coverage note: A缺口：先读组织事实再写的连续调用尚未断言；同部门/同团队上下文通过基准角色拒绝，但未独立建夹具。

#### Scenario: 目标用户或团队不存在

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::organizationAuthorizationMissingTargets
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationRecordCommandsTest.java::missingWriteTargetsDistinguishGlobalAndScopedActors
- Assertion scope: 管理员遇缺失用户、部门、团队返回NOT_FOUND且不调用C；管理员改名缺目标404，部门老总缺目标403
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：返回 `NOT_FOUND`，不写入团队、部门或负责人槽；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 部门负责人经团队命令降任

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::teamAssignments
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::teamAssignmentsSameTeamDemotes
- Assertion scope: 跨团队移动同步新部门、唯一团队及员工角色；本团队负责人落普通栈后清槽、角色员工
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：同一命令释放其部门负责人槽、写目标团队与派生部门、角色为员工，不拒绝、不保留双槽；无需先调用 DELETE 负责人；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 负责人命令才可任命

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::teamAssignments
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::teamAssignmentsSameTeamDemotes
- Assertion scope: 跨团队移动同步新部门、唯一团队及员工角色；本团队负责人落普通栈后清槽、角色员工
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：该命令只落团队普通栈、角色为员工；负责人必须另行调用 `PUT /api/teams/{teamId}/leader`；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 并发冲突回滚

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelSqliteTest.java::repairFailureRollsBackAffiliationAndSlot
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelSqliteTest.java::databaseFailureRollsBackArchiveAndLeaderSlots
- Assertion scope: 真实事务中C失败后用户团队/角色和团队负责人槽回滚；数据库trigger中止团队停用时部门状态、用户team及负责人槽均回滚
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：按用户 → 部门 → 团队锁序串行；后进入者按已提交事实重判，失败者整体回滚，不留下多个负责人槽或部门/团队不一致；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 修正失败整体回滚

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelSqliteTest.java::repairFailureRollsBackAffiliationAndSlot
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelSqliteTest.java::databaseFailureRollsBackArchiveAndLeaderSlots
- Assertion scope: 真实事务中C失败后用户团队/角色和团队负责人槽回滚；数据库trigger中止团队停用时部门状态、用户team及负责人槽均回滚
- Coverage note: A本地覆盖仅限上述 Assertion scope，未列明的本地断言仍待补；跨模块联合验收还需检查：团队、部门、负责人槽、任务与通知全部回滚，不留下半写归属。

### Requirement: 团队成员当前事实查询

#### Scenario: 按团队查询当前成员

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelSqliteTest.java::realMemberQueryFiltersDepartedAndArchive
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelSqliteTest.java::effectiveFactsRequireCurrentRoleSlotAffiliationAndStatus
- Assertion scope: 按部门/team分页包含在职成员；离职后不包含，持久化部门历史仍在；真实仓储下领导事实/成员/归属有效；离职或角色/归属失配后不再授予团队负责人资格
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：返回 `team_id` 等于该团队且在职的用户分页，条目含单个团队与派生部门字段，不含关系行或第二团队；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 用户详情单值展示

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::detailReturnsActiveAffiliationProjection
- Assertion scope: 用户详情返回单个department/team投影
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：`team` 为单个对象或 null，且团队对象含所属部门标识；不返回 `teams` 数组；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 旧查询不可用

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelHttpTest.java::retiredRoutesAre404
- Assertion scope: 旧部门/团队关系GET/POST/DELETE均404且无服务写入
- Coverage note: B/D/E契约生成与展示部分：返回 404，不回退到用户字段、旧关系表或客户端缓存。

#### Scenario: 归档团队成员不返回

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelSqliteTest.java::realMemberQueryFiltersDepartedAndArchive
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelSqliteTest.java::effectiveFactsRequireCurrentRoleSlotAffiliationAndStatus
- Assertion scope: 按部门/team分页包含在职成员；离职后不包含，持久化部门历史仍在；真实仓储下领导事实/成员/归属有效；离职或角色/归属失配后不再授予团队负责人资格
- Coverage note: A本地覆盖仅限上述 Assertion scope，未列明的本地断言仍待补；跨模块联合验收还需检查：该用户不出现在团队成员查询与用户详情有效归属中；历史任务/审计仍保留。

#### Scenario: 读取不授权写

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::teamBaseNoPermissionReadsNothing
- Assertion scope: 员工调用团队分配及移除均403，目标读取前拒绝；用户/组织仓储、门闩及C无交互
- Coverage note: A缺口：先读组织事实再写的连续调用尚未断言；同部门/同团队上下文通过基准角色拒绝，但未独立建夹具。


### Requirement: 旧团队关系模型退役与审计迁移

#### Scenario: 导出旧行到审计

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationMigrationMysqlTest.java::exportAllRowsOnceAndUnresolvedBlocks
- Assertion scope: 有效/失效旧部门和团队共4行幂等导出；未裁决阻止加列，具名裁决后回填角色/归属并退役旧表，审计仍保留
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：每行以 `business_audit_log` 记录保留用户、团队、旧 disabled 与时间，审计写入成功后才允许后续 DDL；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 多团队异常未裁决中止

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationMigrationMysqlTest.java::exportAllRowsOnceAndUnresolvedBlocks
  - [x] scripts/ci/tests/test_organization_migration.py::MigrationGate.test_inactive_organization_slots_require_explicit_decision
- Assertion scope: 纯预检中停用部门/团队残留槽均必须裁决，明确USE_TEAM后不保留原领导槽； 导出全部有效/失效旧行、未裁决时V49在加列前失败，具名裁决后成功
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：迁移在任何团队列收紧或删表前失败，报告用户与旧行，不自动择一；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 裁决后迁移成功并删表

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationMigrationMysqlTest.java::exportAllRowsOnceAndUnresolvedBlocks
- Assertion scope: 有效/失效旧部门和团队共4行幂等导出；未裁决阻止加列，具名裁决后回填角色/归属并退役旧表，审计仍保留
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：单值团队写入、旧表导出、旧表删除、旧代码引用移除在同一发布序列完成；目标 结构 无 `user_team`；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 迁移失败不开放

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationSchemaReadinessTest.java::legacyOrIncompleteSchemaFailsClosed
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationMigrationMysqlTest.java::emptyBaselinePreflightAndForwardRecovery
- Assertion scope: 旧表或未完成标记使启动检查失败；隔离库V1至48→预检→49；无V50或残留task.disabled在DROP前阻断；部分DROP恢复、重复迁移后两旧表和临时状态表不存在
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：应用启动失败或健康检查拒绝开放，不进入“旧表仍可读/新字段半写”的半模型状态；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 旧代码路径不存在

- Test/check:
  - [x] python -c "from pathlib import Path; r=Path('pandora_server/src/com/pandora/server'); forbidden=('UserDepartmentRepository','UserTeamRepository','UserDepartmentService','UserTeamService'); assert not [(str(p),x) for p in r.rglob('*.java') if 'tests' not in p.parts and p.name != 'TargetSchemaContractValidator.java' for x in forbidden if x in p.read_text(encoding='utf-8')]"
- Assertion scope: 非测试运行时Java源码不引用旧关系仓储/服务；仅静态检查旧模型退役，不检查生成客户端。
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：不存在 `UserTeam`、`user_team`、`/api/users/{userId}/teams` 或旧 操作定义 的运行时引用；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 启动检查旧表存在失败

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationSchemaReadinessTest.java::legacyOrIncompleteSchemaFailsClosed
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationMigrationMysqlTest.java::emptyBaselinePreflightAndForwardRecovery
- Assertion scope: 旧表或未完成标记使启动检查失败；隔离库V1至48→预检→49；无V50或残留task.disabled在DROP前阻断；部分DROP恢复、重复迁移后两旧表和临时状态表不存在
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：启动检查失败并给出明确 结构 错误，不提供降级读取或兼容开关；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

## standard--backend-data-model-common

### Requirement: 旧归属模型一次性退役与审计导出

#### Scenario: 预检未裁决不进入正式迁移

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationMigrationMysqlTest.java::exportAllRowsOnceAndUnresolvedBlocks
  - [x] scripts/ci/tests/test_organization_migration.py::MigrationGate.test_inactive_organization_slots_require_explicit_decision
- Assertion scope: 纯预检中停用部门/团队残留槽均必须裁决，明确USE_TEAM后不保留原领导槽； 导出全部有效/失效旧行、未裁决时V49在加列前失败，具名裁决后成功
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：预检退出非零，部署脚本不执行 Flyway；补齐裁决并重跑通过后才允许迁移；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 系统迁移操作者审计可读

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationAuditActorTest.java::migrationActorIsReturnedFromSnapshotWithoutAccountLookup
- Assertion scope: 审计DTO返回0/数据迁移/SYSTEM快照，不反查真实用户
- Coverage note: A本地覆盖仅限上述 Assertion scope，未列明的本地断言仍待补；跨模块联合验收还需检查：请求或响应结构 返回 `actorUserId=0`、`actorName='数据迁移'`、`actorPosition='SYSTEM'`，审计 界面 显示该快照名称/职位且不按真实用户查询；0 只是系统迁移 actor，不是账户、不参与登录/权限/组织/任务，部门管理与职级权限不因此扩展；B/D/E契约生成与展示部分：请求或响应结构 返回 `actorUserId=0`、`actorName='数据迁移'`、`actorPosition='SYSTEM'`，审计 界面 显示该快照名称/职位且不按真实用户查询；0 只是系统迁移 actor，不是账户、不参与登录/权限/组织/任务，部门管理与职级权限不因此扩展。

#### Scenario: 导出成功后才删表

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationMigrationMysqlTest.java::exportAllRowsOnceAndUnresolvedBlocks
- Assertion scope: 有效/失效旧部门和团队共4行幂等导出；未裁决阻止加列，具名裁决后回填角色/归属并退役旧表，审计仍保留
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：才允许继续单值回填与删表；任一行导出失败则不进入 DDL；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 异常未裁决中止

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationMigrationMysqlTest.java::exportAllRowsOnceAndUnresolvedBlocks
  - [x] scripts/ci/tests/test_organization_migration.py::MigrationGate.test_inactive_organization_slots_require_explicit_decision
- Assertion scope: 纯预检中停用部门/团队残留槽均必须裁决，明确USE_TEAM后不保留原领导槽； 导出全部有效/失效旧行、未裁决时V49在加列前失败，具名裁决后成功
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：迁移在收紧约束前失败，输出可定位清单，不自动择一、不静默降级；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 裁决应用后退役

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationMigrationMysqlTest.java::exportAllRowsOnceAndUnresolvedBlocks
- Assertion scope: 有效/失效旧部门和团队共4行幂等导出；未裁决阻止加列，具名裁决后回填角色/归属并退役旧表，审计仍保留
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：单值字段写入、旧表导出、旧表删除、旧代码引用移除在同一发布序列完成；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 半模型不开放

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationSchemaReadinessTest.java::legacyOrIncompleteSchemaFailsClosed
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationMigrationMysqlTest.java::emptyBaselinePreflightAndForwardRecovery
- Assertion scope: 旧表或未完成标记使启动检查失败；隔离库V1至48→预检→49；无V50或残留task.disabled在DROP前阻断；部分DROP恢复、重复迁移后两旧表和临时状态表不存在
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：应用启动检查失败，不提供旧表读取、双写补偿或兼容开关；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 空库先建立不可变迁移基线

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationMigrationMysqlTest.java::emptyBaselinePreflightAndForwardRecovery
- Assertion scope: 隔离库V1至48→预检→49；无V50或残留task.disabled在DROP前阻断；部分DROP恢复、重复迁移后两旧表和临时状态表不存在
- Coverage note: A本地覆盖仅限上述 Assertion scope，未列明的本地断言仍待补；跨模块联合验收还需检查：部署流程在不开放应用的情况下先重放既有不可变迁移至 V48，再运行预检与 V49 至 V52；空集合导出成功且无须虚构裁决或创始人任务，最终旧表不存在、新 结构 合法，才允许启动应用。

#### Scenario: 中断后只向前恢复

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationMigrationMysqlTest.java::emptyBaselinePreflightAndForwardRecovery
- Assertion scope: 隔离库V1至48→预检→49；无V50或残留task.disabled在DROP前阻断；部分DROP恢复、重复迁移后两旧表和临时状态表不存在
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：保持应用关闭，预检按持久化导出审计、裁决与 Flyway 阶段识别已完成步骤，校验剩余事实并幂等续跑未完成的前向步骤；不要求重建已删除旧表、不重复导出审计、不恢复旧代码或双读双写，全部目标校验通过后才开放；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。
