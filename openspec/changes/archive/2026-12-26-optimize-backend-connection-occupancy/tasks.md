# Tasks

## 1. 任务写锁协调器与锁集合基础

- [x] 1.1 修改 `pandora_server/src/com/pandora/server/services/TaskModule/TaskWriteDepartmentLock.java`：移除 `OrganizationWriteGuardRepository` 注入与 `guard.lock()`；锁集合改为当前负责人、任务所属部门当前负责人及调用方附加用户（显式包含 `actorId`，按 id 升序去重），移除无条件 `founderId`；新增 `PreparedTaskWrite` 与 `requireCurrentLocked(PreparedTaskWrite, TaskAccessSnapshot/Task)`；保留 `lockDepartmentForWrite`、`tryLockTaskForWrite`、`lockTaskForWrite` 的部门共享锁。验证：该文件编译通过，且 `TaskWritePreparationTest` 可按新锁集合断言。
- [x] 1.2 更新 `pandora_server/src/com/pandora/server/tests/TaskTest/TaskWritePreparationTest.java` 的既有锁断言：无全局门闩、无无条件创始人锁、当前负责人+部门负责人+目标/关联/操作者(含审核/交接审核 actorId)按 id 升序去重；保持该方法原业务校验范围。验证：运行 `TaskWritePreparationTest` 通过，并核对 `opsx` 计划中 `backend--task` / `任务写按相关用户与部门锁并发并保持组织交接顺延一致` / `同部门不同任务并行且同一任务串行` 的锁集合期望。

## 2. TaskOperations 与交接/顺延入口迁移

- [x] 2.1 修改 `pandora_server/src/com/pandora/server/services/TaskModule/TaskOperations.java`：`edit`、`resubmit`、`terminate`、`review` 均显式传入 `actorId` 调用 `writeLock.prepareTaskWrite` 并保存 `PreparedTaskWrite`，在 `requireTaskForUpdate`/锁内读取任务后调用 `requireCurrentLocked`；`review` 的当前审核人（如团队负责人）必须纳入锁集合；`replaceAssignees` 的 `prepareTaskWrite` 准备移入 `TaskUserOperations.replaceAssignees`；`create` 保留 `organizationGuard.lock()` 与现有创建锁不变。验证：编译通过，现有 `TaskMutationAtomicityMysqlTest` 与 `TaskResubmitConcurrencyMysqlTest` 在后续测试对齐后可按锁内事实运行。
- [x] 2.2 修改 `pandora_server/src/com/pandora/server/services/TaskModule/TaskHandoverOperations.java`：`submit`/`review` 的 `lockTask` 传入 `List.of(target, actor)`（按 id 升序去重）保存 `prepareTaskWrite` 结果，锁定任务行后调用 `requireCurrentLocked`；保留当前负责人、状态、待审申请、目标资格和条件更新校验不变。验证：`TaskHandoverOperationsTest` 编译/通过，`TaskResponsibilityHandoverMysqlTest` 的交接/并发用例在后续回归中通过。
- [x] 2.3 修改 `pandora_server/src/com/pandora/server/services/TaskResponsibleSuccessionService.java`：`succeedIfInvalid` 使用 `tryPrepareTaskWrite` 返回的 `PreparedTaskWrite`，在任务行锁后调用覆盖复核再判断负责人失效与顺延；组织命令调用路径继续依赖既有门闩/用户/部门锁，任务写路径依赖入口准备；顺延触发审计 actor 不额外加入任务业务锁集合。验证：编译通过，`TaskResponsibilityHandoverMysqlTest` 的自动修正/交接覆盖/离职并发用例按原业务断言运行。

## 3. 其余任务写入口迁移与锁覆盖

- [x] 3.1 修改 `pandora_server/src/com/pandora/server/services/TaskUserModule/TaskUserOperations.java`：`replaceAssignees` 入口调用 `prepareTaskWrite(taskId, () -> 合并(actorId, usersForReplacementLock(taskId,userId)))` 并在 `findAccessSnapshotByIdForUpdate` 后调用 `requireCurrentLocked`；保留 `requireAssigneeLocksCoverCurrent` 与 `lockTaskForWrite` 共享部门锁。验证：编译通过，关联替换/并发覆盖用例运行通过。
- [x] 3.2 修改 `pandora_server/src/com/pandora/server/services/TaskHistoryModule/TaskHistoryOperations.java`：`restore` 保存带 `actor.id` 与历史/当前关联用户集合的 `prepareTaskWrite` 结果，在任务行锁后执行 `requireCurrentLocked`；嵌套编辑/关联替换复用同一事务锁重入。验证：编译通过，`TaskHistoryMysqlTest` 相关恢复用例运行通过。
- [x] 3.3 修改 `pandora_server/src/com/pandora/server/services/TaskPinService.java` 与 `pandora_server/src/com/pandora/server/services/CustomerTaskModule/CustomerTaskOperations.java`：`setPinned` 与 `writeRelationship` 使用 `prepareTaskWrite(taskId, List.of(actorId))`，锁任务行后执行覆盖复核；`bindForNewTask` 保持在创建事务内使用创建入口锁；不改变权限/状态/审计规则。验证：编译通过，对应置顶/客户任务绑定的既有测试运行通过。
- [x] 3.4 修改 `pandora_server/src/com/pandora/server/services/TagService.java` 与 `pandora_server/src/com/pandora/server/services/TagTargetModule/TargetAccess.java`：`mark`/`reorder` 保存 `prepareTaskWrite(id, List.of(actor.id()))` 结果并传入 `TargetAccess.require` 的带 Prepared 重载，在 `taskSnapshot(id, true)` 取得任务行锁后执行覆盖复核；评论等原有调用不改变语义。验证：编译通过，任务标签/评论/权限既有测试运行通过。
- [x] 3.5 核对 `TaskReviewReopener`、`TaskVersionRecorder` 的嵌套 `lockTaskForWrite` 仅使用部门共享锁重入、不调用组织门闩；核对 `OrganizationPersonnelOperations` 的全局门闩、用户→部门→团队锁序和 `lockPeopleAndOrganizations` 对受影响任务部门/负责人的覆盖未被修改；确认 `CommentService` 原路径不变。验证：源码检查与 `OrganizationPersonnelContractTest` 通过。

## 4. 任务并发测试对齐与新增覆盖

- [x] 4.1 对齐既有任务测试而不改业务断言：`TaskResubmitConcurrencyMysqlTest` 的等待事务统计纳入 `app_user` 行锁（仍断言仅一个 200、另一个 409、内容等于成功者）；更新 `TaskMutationAtomicityMysqlTest` 中过时的“组织门闩”说明/显示名但保持其锁内重判与回滚断言；核对 `TaskArchiveWriteSerializationMysqlTest`、`TaskResponsibilityHandoverMysqlTest` 的共享部门锁/归档串行/交接/顺延断言。验证：上述既有 MySQL 测试类在隔离测试库下通过。
- [x] 4.2 在既有 `TaskArchiveWriteSerializationMysqlTest` 增加/补齐 test-plan 标记的待创建覆盖：`differentDepartmentsWriteConcurrentlyWithoutGlobalGuard`、`staleResponsibleLockCoverageReturnsConflictWithoutWriting`、`organizationChangeSerializesWithTaskWriteThroughUserAndDepartmentLocks`，分别覆盖 `backend--task` / `任务写按相关用户与部门锁并发并保持组织交接顺延一致` 的三个场景。验证：运行该测试类及新增方法通过，断言实际锁等待对象/提交结果/`STATE_CONFLICT` 与无半写，不把运行结果写回 test-plan。

## 5. 用户仓储登录当前读与条件更新支持

- [x] 5.1 修改 `pandora_server/src/com/pandora/server/repositories/UserRepository/UserRepository.java`：抽出仓储唯一散列入口（例如 `encodePassword(String)`）并让 `saveWithPassword` 委托它后 `save`；新增当前读 `findFreshLoginFacts(long userId)` 返回 id/position/status/passwordHash（绕过一级缓存）；新增 `@Modifying` 条件更新 `replacePasswordHashIfCurrent(long userId, String expectedHash, String newHash, Instant updatedAt)`；不改变实体/表/接口。验证：编译通过，现有登录/改密/重置相关测试通过。
- [x] 5.2 修改 `pandora_server/src/com/pandora/server/tests/UserTest/InMemoryUserRepository.java`：实现 `replacePasswordHashIfCurrent` 的条件匹配更新语义并核对继承的默认编码方法；确保 `AuthServiceTest`、`GoalFirstLoginAuthorizationTest`、`AuthenticationPermissionAuditBoundaryTest` 等内存替身测试可编译。验证：运行这些既有测试类通过，`loginUpgradesLegacyHash` 仍验证升级后可用新散列。

## 6. 登录三段事务、当前事实复核与失败路径

- [x] 6.1 修改 `pandora_server/src/com/pandora/server/services/AuthService.java`：移除 `login` 与 `loginAdminConsole` 的 `@Transactional`，保留 `currentSession`/`currentActorId` 只读事务、`refresh` 代理事务与 `logout` 事务不变；更新类/方法说明为认证操作内短事务承担。验证：编译通过，`AuthControllerTest`、`AuthServiceTest` 登录入口行为不变。
- [x] 6.2 修改 `pandora_server/src/com/pandora/server/services/UserModule/AuthOperations.java` 的读取与事务外校验段：生产构造器注入 `PlatformTransactionManager`（构造只读/写模板），保留 5 参构造器兼容直接构造测试；实现短只读事务 `findByUsername` → 事务外 `compareUnknownPassword`/`passwordMatches`/启用与管理端初筛 → 失败走原 `fail` 且不开启写事务；确认 `refreshInTransaction`、`currentSession`、`currentActorId`、`logout` 不变。验证：编译通过，`AuthServiceTest` 与 `AuthControllerTest` 失败统一/频控/通道用例通过。
- [x] 6.3 实现 `AuthOperations.java` 同一短写事务的签发段：事务内先 `users.lockById` + `users.findFreshLoginFacts` 复核存在/启用、当前散列等于已验证散列、管理端当前职位准入（管理端不满足沿用 `adminAdmissionDenied`），不满足回滚且不写会话；通过后按需在事务外算新散列、同事务执行 `replacePasswordHashIfCurrent`（0 行则回滚 401）与 `sessions.issue`；事务提交后才 `guard.recordSuccess` 与 SUCCESS 指标，响应使用复核得到的当前职位。验证：编译通过；用 `loginUpgradesLegacyHash` 与计划中并发复核测试验证正常/升级/失败路径均正确，且升级 UPDATE 与 issue 原子。
- [x] 6.4 对齐并补齐登录测试：按 test-plan 在 `AuthSessionRefreshMysqlTest.java` 增加 `loginHashRunsOutsideDatabaseTransaction`、`loginRevalidatesCurrentHashActiveAndAdminPositionInWriteTransaction`、`failedLoginComparesUnknownAndOpensNoWriteTransaction`、`concurrentLoginRevalidatesCurrentFactsForNormalAndUpgradePaths`、`concurrentLoginsDoNotHoldPoolConnectionsDuringBcrypt`；在 `AuthServiceTest.java` 增加 `upgradeHashDoesNotOverwriteConcurrentPasswordReset`；覆盖 `backend--user` / `登录口令哈希计算不占用数据库事务连接` 三个场景，验证未知账号一次等价比对、失败无写事务/无会话、成功/升级短事务当前事实复核、并发改密/停用/降职拒绝且不 recordSuccess、连接池不被 BCrypt 占用。
- [x] 6.5 运行登录回归集合：`AuthServiceTest`、`AuthControllerTest`、`AuthSessionRefreshMysqlTest` 及上述新增方法；记录实际命令与结果到既有测试日志/聊天，不复制到 test-plan。验证：全部通过且未删除等价比对、频控、管理端准入、会话摘要或撤销断言。

## 7. 计划范围与整体校验

- [x] 7.1 核对实现 diff 只涉及 design 映射的生产/测试文件，不包含 `application-dev.yml`/`application-prod.yml`/`application-test.yml` 连接池参数修改、数据库迁移、API/DTO/OpenAPI 变化、进程内锁或缓存替代；核对未修改已审 `proposal.md`/specs/`design.md`/`test-plan.md` 语义（如发现必须调整映射，停止并先更新计划重新 review）。验证：`git diff --stat` 与 `openspec validate optimize-backend-connection-occupancy --strict` 通过。
- [x] 7.2 执行与本次可实现范围相关的最小真实脚本回归及现有相关测试集（任务 MySQL/SQLite、登录/会话测试），确认失败路径无 500、连接池等待与锁覆盖证据符合规格。验证：记录实际测试类/脚本结果，不新增预跑、保险门禁或数据库兼容回退。
