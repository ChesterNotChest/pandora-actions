# Design

## Context

本轮证据来自 `outputs/load-test/gui/20261217t075053Z` 与当前代码，不把旧容器未留存的原始服务端日志推定为已实证异常：

- `results.jtl` 中 `任务-calendar-changed` 200 人分组共 200 个样本：`200` 45 个、`500` 155 个；500 样本耗时 10583–14534ms，均值 13207ms。50/100/200 人档失败数分别为 2/54/155。
- `auth-200-login.jtl` 共 1000 个 `login-batch`（5 批×200）：第一批 200 个中 188 成功、12 个记录 `responseCode=0,responseMessage=http-500`，`IdleTime` 10536–10612ms；后四批 200 个均 200。
- `application-dev.yml`：`maximum-pool-size: 10`、`connection-timeout: 10000`。`auth/200/out/jmx.csv` 的 `auth-200` 窗口 active 峰值 10、pending 峰值 190，首批登录第一个采样点 active=10/pending=111；`office/200/out/jmx.csv` active 峰值 10、pending 峰值 191。
- 代码路径：`TaskService.edit` 的 `@Transactional(READ_COMMITTED)` 进入 `TaskOperations.edit`，首个锁协调 `TaskWriteDepartmentLock.prepareTaskWrite` 执行 `organization_write_guard` 单行 no-op UPDATE，再由 `requireTaskForUpdate` 取部门共享锁和任务行锁；`OrganizationPersonnelOperations.begin` 的所有组织命令也取同一行锁。等待该行锁期间事务已持有 Hikari 连接。
- 登录路径：`AuthService.login/loginAdminConsole` 的 `@Transactional` 包住 `AuthOperations.authenticate`：`findByUsername` 后在同一事务内执行 `passwordMatches`（BCrypt work factor 12）、可能的 `saveWithPassword` 升级散列和 `sessions.issue` 写 `auth_session`；失败路径也在事务内做 BCrypt 比对。`LoginAttemptGuard`、`AuthMetrics` 均为内存状态，不写库。

旧容器原始日志未留存，因此不把 12/155 个 500 的具体异常栈写成已实证；上述代码路径、配置和采样共同指向连接被等待锁和 BCrypt 占用，修复后以真实回归和采样再验证。

## Goals / Non-Goals

**Goals:**

- 消除任务普通写事务在全局组织写门闩上的跨部门串行等待，同时保持组织变更、归档、交接、负责人顺延和同一任务写的串行与锁后事实语义。
- 消除登录事务持有连接执行 BCrypt 的情况，只保留短只读用户读取和短写会话/条件口令更新事务。
- 复用现有 DB 行锁与仓储入口，不新增表、迁移、接口、DTO、配置开关、缓存或兼容回退。
- 用既有 MySQL/SQLite/单元测试映射覆盖，并明确需要调整的既有锁测试断言（只改锁对象/顺序期望，不改业务结果断言）。

**Non-Goals:**

- 不调整 `application-dev.yml`（10/10s）、`application-prod.yml`（30/5s）、`application-test.yml`（5）连接池参数；不以加大池掩盖已证明的锁/事务占用问题。
- 不弱化鉴权：不删除等价比对、不减少 BCrypt、不放宽管理端准入、不改变统一失败、频控、会话摘要与撤销。
- 不改任务权限规则、状态机、归档、交接资格、负责人顺延、通知/版本/审计一致性；不改部门/团队/用户组织模型。
- 不改 `CommentService` 等原本就不取得全局组织写门闩的写入路径，不新增评论/日志锁改造。
- 不把登录/任务写改成进程内锁或跨请求缓存。

## Decisions

### 1. 任务写：保留组织命令全局门闩，任务普通写改用相关用户锁 + 部门共享锁

结论：**可按部门细化，但必须以“相关用户行锁 + 部门共享/排他锁冲突 + 任务行后覆盖复核”成立为前提；全局 `organization_write_guard` 只保留给组织人事写命令和任务创建。**

- `OrganizationPersonnelOperations.begin()` 继续取 `organization_write_guard`，所有组织人事命令仍按“门闩 → 用户行（id 升序）→ 部门行（id 升序）→ 团队行（id 升序）→ 任务行”执行，`lockPeopleAndOrganizations` 继续先收集受影响用户/其未结任务部门负责人/创始人再按序锁用户、部门、团队。
- `TaskOperations.create` 继续保留其现有 `organizationGuard.lock()`、创建者/关联人/部门负责人/创始人锁和 `lockDepartmentForWrite`，不改变创建语义。
- `TaskWriteDepartmentLock`：`tryPrepareTaskWrite` **不再调用 `guard.lock()`**；锁集合只包含本次任务的当前负责人、任务所属部门当前负责人（`hierarchy.activeDepartment(...).leaderId()`）和调用方传入的附加用户（交接目标、关联替换相关用户，以及需要以当前事实判定的操作者 actorId：审核/交接审核等操作者不保证等于当前负责人或部门负责人，所有任务写入口均显式传入 actorId 并与其余用户按 `TreeSet` 升序去重后调用用户生命周期锁）。**不再无条件加入 `facts.founderId()`**：现有组织命令与资料写入均拒绝把 ADMIN/FOUNDER 作为分配、任免、停用、复职或部门变动的目标（`OrganizationPersonnelOperations.ordinary`、`departmentService` 的顶层排除、`UserOperations.update` 不接受职位/状态字段），且没有独立职位编辑入口，因此创始人行的用于审核/顺延的事实不会在这些写入路径中被改变；若创始人本身就是负责人/部门负责人/附加用户，仍会按身份进入锁集合。若未来新增可改变创始人组织事实的入口，必须重新评估本决策。
- `lockTaskForWrite/tryLockTaskForWrite/lockDepartmentForWrite` 继续使用 `DepartmentRepository.lockByDeptIdAndStatusForShare` 的部门共享锁（不改为排他锁），保持同一部门不同任务可并行、部门归档/负责人任免/团队变更在 `lockByDeptId`/`lockByDeptIdAndStatus` 上的排他锁与之互斥。
- `tryPrepareTaskWrite` 返回 `PreparedTaskWrite(taskId, departmentId, responsibleUserId, lockedUserIds)`（保留现有 void/boolean 入口供内部过渡），新增 `requireCurrentLocked(PreparedTaskWrite, TaskAccessSnapshot)`：在取得部门共享锁并 `findAccessSnapshotByIdForUpdate/findByIdForUpdate` 后，若锁内当前负责人不在 `lockedUserIds`（或部门变化，虽然任务部门不可变仍复核）则抛 `STATE_CONFLICT`（“任务负责人已变化，请刷新后重试”），不继续写入。原因：去掉全局门闩后，同一任务的两个写事务都持有部门共享锁，只在任务行串行；后进入者可能基于旧负责人准备锁，而前一个交接/顺延已更换负责人，必须在任务行锁后拒绝而不是写库。

锁顺序与安全性：

1. 普通任务写：相关用户行升序 → 任务所属部门共享行锁 → 任务行；现有 `TaskUserOperations` 对“锁后出现未覆盖关联用户返回 STATE_CONFLICT”的规则保留。
2. 组织命令：全局门闩 → 用户行 → 部门行（排他）→ 团队行 → 任务行；任务创建保留同样的“门闩 → 用户 → 部门共享锁 → 任务”顺序。普通任务写不取门闩，任何线程在等待门闩前都尚未持有用户/部门锁（组织命令与创建均先用门闩），而普通任务写永不请求门闩，所以不存在“任务写持用户锁等创建、创建/组织命令持门闩等用户锁”的反向环；组织命令等待任务写持有的用户/部门锁时任务写可继续提交，反之任务写按 user→dept→task 等待排他锁，顺序一致。若未来普通任务写需要获取门闩，或创建/组织命令在用户锁之后才获取门闩，该无环前提即失效，必须重新评审。
3. 不同部门并发：只要不共用负责人/部门负责人/附加用户，部门共享锁兼容，任务行不同，可并行，不再争用全局行锁；连接占用从“每请求一连接等全局门闩”变为仅实际执行锁获取的事务占连接。
4. 同部门安全：不同任务可并行；若部门负责人存在则共享同一部门负责人用户锁而自然串行；同一任务的负责人/状态/审核/交接/顺延由任务行锁串行，且 `requireCurrentLocked` 防止旧负责人写入。部门归档/负责人任免/团队变更持有部门排他锁，与任务写共享锁互斥，无法穿插。
5. 跨部门牵连：组织变更影响人员时，`lockPeopleAndOrganizations` 已通过 `openResponsibilityDepartments(ids)` 收集其未结任务部门并锁定这些部门的负责人（从而锁到对应部门行）；若任务部门无负责人，则受影响任务写会锁当前负责人，而组织变更也锁该人员行；任务写因负责人变化需要新负责人时由覆盖复核拒绝重试。交接目标、关联人、部门负责人、部门归档/团队停用均有对应重叠用户锁或部门锁，不依赖全局门闩。

因此不采用“保留全局门闩只缩事务”或“直接调大连接池”：前者仍让所有任务的吞吐等于单个事务串行，且等待期间继续占连接；后者只把等待从 Hikari 队列搬到 MySQL 行锁/更深队列，不能提高串行化吞吐，反而增加数据库连接与锁等待。

### 2. 任务写入口与精确文件映射

以下均为现有文件修改，不新增生产文件：

- `pandora_server/src/com/pandora/server/services/TaskModule/TaskWriteDepartmentLock.java`：移除 `guard` 注入及 `guard.lock()`；锁集合改为负责人 + 部门负责人 + 附加用户（无无条件创始人）；新增 `PreparedTaskWrite` 与 `requireCurrentLocked`；保留 `lockDepartmentForWrite`、`tryLockTaskForWrite`、`lockTaskForWrite` 的部门共享锁。
- `pandora_server/src/com/pandora/server/services/TaskModule/TaskOperations.java`：`edit`、`resubmit`、`terminate`、`review` 的 `writeLock.prepareTaskWrite` 均显式传入 actorId（`review` 操作者可能是团队负责人等，必须锁定；其余入口同样显式去重）并保存返回的 `PreparedTaskWrite`；`requireTaskForUpdate`/锁内读取任务后调用 `requireCurrentLocked`。`replaceAssignees` 的协调准备移入 `TaskUserOperations.replaceAssignees`（或传递 Prepared 并复核），避免重复/漏覆盖。`create` 保留 `organizationGuard.lock()` 与现有创建锁。
- `pandora_server/src/com/pandora/server/services/TaskModule/TaskHandoverOperations.java`：`submit`/`review` 的 `lockTask` 改为接收并保存 `prepareTaskWrite(id, List.of(target, actor))` 结果（`submit` 传申请操作者，`review` 传审核操作者；两者均按 id 升序去重），锁任务行后以锁内任务/快照调用 `requireCurrentLocked`，然后保留当前负责人、状态、待审申请、目标资格复核及条件更新。
- `pandora_server/src/com/pandora/server/services/TaskResponsibleSuccessionService.java`：`succeedIfInvalid` 使用 `tryPrepareTaskWrite` 返回的 Prepared，在取得任务行后复核覆盖再判断负责人失效与顺延；组织命令调用路径已持有门闩/用户/部门锁，任务写 `afterTaskWrite` 调用路径已由入口准备并锁定其操作者；顺延的触发审计 actor 不追加为任务业务锁对象，保持组织命令既有锁集合。
- `pandora_server/src/com/pandora/server/services/TaskUserModule/TaskUserOperations.java`：`replaceAssignees` 入口调用 `prepareTaskWrite(taskId, () -> 合并(actorId, usersForReplacementLock(taskId,userId)))` 并在 `findAccessSnapshotByIdForUpdate` 后调用 `requireCurrentLocked`；保留原有 `requireAssigneeLocksCoverCurrent` 和 `lockTaskForWrite` 共享部门锁。
- `pandora_server/src/com/pandora/server/services/TaskHistoryModule/TaskHistoryOperations.java`：`restore` 保存 `prepareTaskWrite` 结果（附加集合含 actor.id 与历史/当前关联用户）并在任务行锁后复核覆盖；嵌套 `taskService.edit/replaceAssignees` 继续复用同一事务锁重入。
- `pandora_server/src/com/pandora/server/services/TaskPinService.java`：`setPinned` 以 `prepareTaskWrite(taskId, List.of(actorId))` 替代裸 `users.lock(actorId)`，锁任务行后复核覆盖再判查看与写置顶。
- `pandora_server/src/com/pandora/server/services/CustomerTaskModule/CustomerTaskOperations.java`：`writeRelationship` 以 `prepareTaskWrite(taskId, List.of(actorId))` 建立相关用户锁并在锁后复核；`bindForNewTask` 留在创建事务内使用创建入口已取得的用户/部门锁。
- `pandora_server/src/com/pandora/server/services/TagService.java` 与 `pandora_server/src/com/pandora/server/services/TagTargetModule/TargetAccess.java`：`mark`/`reorder` 保存 `prepareTaskWrite(id, List.of(actor.id()))` 结果；`TargetAccess.require` 增加带 `PreparedTaskWrite` 的重载，在 `taskSnapshot(id, true)` 取得任务行锁后复核覆盖；评论等原有调用不改语义。
- `pandora_server/src/com/pandora/server/services/TaskModule/TaskReviewReopener.java`、`TaskHistoryModule/TaskVersionRecorder.java`：保留嵌套 `lockTaskForWrite`（部门共享锁重入），不再调用门闩；不新增公共方法。
- `pandora_server/src/com/pandora/server/services/UserDepartmentModule/OrganizationPersonnelOperations.java`：保持门闩、用户→部门→团队锁序与 `lockPeopleAndOrganizations` 不变；实现后核对受影响任务部门/负责人覆盖，不为任务写新增门闩调用。
- 需要对齐的既有测试（只对齐锁集合/等待对象，不改变业务断言）：`TaskTest/TaskWritePreparationTest.java`（期望不再有门闩与无条件创始人锁，锁集按新规则升序）；`TaskTest/TaskResubmitConcurrencyMysqlTest.java`（等待事务计数需覆盖 `app_user` 行锁，仍断言仅一个 200、另一个 409、内容等于成功者）；`TaskTest/TaskMutationAtomicityMysqlTest.java`（仅更新“门闩”注释/显示名，行为断言不变）；`TaskArchiveWriteSerializationMysqlTest`、`TaskResponsibilityHandoverMysqlTest` 既有并发/交接断言继续保留。

### 3. 登录：短只读读取、事务外哈希、同一短写事务内当前事实复核与签发

结论：**登录事务拆分，口令比对/升级散列不持有数据库连接；同一短写事务内先锁定并当前读复核账号/散列/管理端职位，再完成必要的条件升级与会话写入；失败不 recordSuccess、不写会话。**

- `pandora_server/src/com/pandora/server/services/AuthService.java`：移除 `login` 与 `loginAdminConsole` 上的 `@Transactional`；保留 `currentSession`/`currentActorId` 只读事务、`refresh` 代理事务、`logout` 事务不变。同步更新类/方法说明为“事务由认证操作内短事务承担”。
- `pandora_server/src/com/pandora/server/services/UserModule/AuthOperations.java`：
  - 生产构造器注入 `PlatformTransactionManager`（构造只读/写 `TransactionTemplate`）；保留既有 5 参构造器供直接构造测试使用（事务管理器为空时直接顺序执行，内存仓储测试保持可用）。
  - `authenticate` 顺序：规范化账号 → 频控检查/记录尝试（内存） → 短只读事务执行 `users.findByUsername`，事务结束释放连接并得到分离的账号快照 → 不存在时在事务外 `compareUnknownPassword` 并走统一失败；存在时在事务外执行 `users.passwordMatches`（BCrypt）与 `user.isActive()` 检查，管理端再以快照职位做初筛 `requireWebAdmission`（最终以短写事务当前事实为准）；失败走原 `fail`（内存频控/指标）并返回统一 401，不开启写事务。
  - 成功后**无论是否需要升级散列**都进入同一个短写事务：先调用 `users.lockById(user.id)` 取得该用户生命周期行锁，再调用新增的当前读 `users.findFreshLoginFacts(user.id)`（标量投影，绕过一级缓存，绕过分离快照）读取当前账号是否存在/启用、当前职位与当前 `passwordHash`；校验 `status == ENABLED` 且 `passwordHash` 等于本次 BCrypt 已验证的旧散列；管理端登录还必须按当前职位满足 `PermissionEvaluator.canEnterAdmin(position.role())`（不满足沿用 `BusinessException.adminAdmissionDenied("仅管理员可以登录管理端")`）。任一校验不满足则回滚事务，不写会话、不更新散列、不调用 `guard.recordSuccess`，按原合同返回统一 401 或管理端准入拒绝。
  - 同一短写事务内：若 `users.passwordNeedsUpgrade(已验证散列)` 为真，使用事务外算好的新散列调用 `replacePasswordHashIfCurrent(user.id, 已验证散列, 新散列, now)`；因已持有用户行锁且位置已复核，正常应影响 1 行，若为 0 行则抛统一 401 回滚，不写会话；随后调用 `sessions.issue(user.id, channel)` 写 `auth_session`。升级更新与会话写入**必须处于同一短写事务**，任何一步失败整体回滚，不得拆成两个写事务或出现“更新了散列但会话未签发/已提交”的分支。
  - 只有短写事务提交成功后才调用 `guard.recordSuccess(account)` 与 `metrics.record(SUCCESS)`；失败路径按原分支调用 `fail`（记录 FAILURE/频控）或管理端准入异常，绝不 recordSuccess。响应 `toAuthUser` 使用短读快照的 username/realName 与短写事务复核得到的当前职位（`Position`），会话令牌/刷新摘要来自同一 `IssuedSession`。
  - 必要的当前事实复核是签发前的正确性要求，不被“避免重复查询”约束；除这一次短写事务内的行锁 + 标量当前读外不额外增加重复用户事实查询。`refreshInTransaction`、`currentSession`、`currentActorId`、`logout` 逻辑与事务边界保持不变。
- `pandora_server/src/com/pandora/server/repositories/UserRepository/UserRepository.java`：
  - 抽出并新增仓储唯一散列入口方法（例如 `default String encodePassword(String rawPassword)`），`saveWithPassword` 改为调用它后 `save`，保持人员建立/引导创建/本人改密/管理员重置四条路径仍走 `saveWithPassword`。登录升级使用同一 `encodePassword` 在事务外计算新散列，服务层不直接持有/调用编码器。
  - 新增当前读方法 `findFreshLoginFacts(long userId)`（JPQL 标量/内嵌投影返回 id、position、status、passwordHash，不先加载一级缓存实体），供短写事务在 `lockById` 后复核当前事实。
  - 新增 `@Modifying` 条件更新方法 `replacePasswordHashIfCurrent(long userId, String expectedHash, String newHash, Instant updatedAt)`，只改 `passwordHash` 与 `updatedAt` 且要求当前存储值等于本次已验证散列；避免分离实体 merge 覆盖并发资料或并发新口令。
- `AuthSessionOperations.issue` 与 `AuthSessionService` 不新增事务注解；写事务由 `AuthOperations` 的短 `TransactionTemplate` 提供，避免嵌套到登录旧外层事务。`currentSession` 既有“会话解析 + 家庭撤销 + 当前用户”查询保持原样。

精确文件映射与测试替身：`AuthService.java`（去登录外层事务）、`AuthOperations.java`（读/校验/同事务复核+升级+签发、可选事务管理器）、`UserRepository.java`（公共散列转换、`findFreshLoginFacts`、`replacePasswordHashIfCurrent`）；同时更新 `pandora_server/src/com/pandora/server/tests/UserTest/InMemoryUserRepository.java` 实现新增的 `replacePasswordHashIfCurrent`（保持“仅当前散列匹配才更新”的条件语义）并核对继承的默认编码方法，确保 `AuthServiceTest` 等既有测试替身可编译且 `loginUpgradesLegacyHash` 仍有效。不新增生产文件、不改实体/表/接口。

### 4. 连接池配置决策

- 不改 `application-dev.yml`(10/10s)、`application-prod.yml`(30/5s)、`application-test.yml`(5)：证据中 10 连接上限放大的是“持连接等锁/做 BCrypt”的时间，任务侧经按部门锁后可并行使用现有连接，登录侧哈希移出事务后单次连接占用仅为短 SQL；单纯增大池不会提高全局锁串行吞吐，且生产 30 已有独立容量约束。
- 如未来压测在同一修复后仍出现 Hikari active 持续等于池上限且 `data_lock_waits` 无对应行锁等待，应另立配置变更并以数据库连接上限/主机余量为证据，不在本 change 中猜测调整。

## Risks / Trade-offs

- **任务锁细化后的组织并发**：移除任务写门闩后，正确性依赖“所有任务写入口都经过相关用户锁 + 部门共享锁 + 锁后覆盖复核”和“组织命令继续锁受影响用户/部门”。若遗漏某个任务写入口或组织命令未锁到受影响任务部门，可能出现旧事实写；实现必须逐入口核对并保留现有组织/归档/交接/顺延回归。好处是跨部门并发不再争用单行锁。
- **任务部门无负责人/同部门并行**：无部门负责人时同部门不同任务可在共享部门锁下并行；它们只共享任务无关的 founder 只读事实与独立通知/版本/审计行。若实测发现同部门通知插入争用，应另立验证，不恢复全局门闩。
- **创始人锁省略的前提**：依赖现有入口禁止 ADMIN/FOUNDER 参与组织分配/任免/停用/复职/职位修改；若未来新增可改创始人组织事实的入口必须恢复相应锁并重审本设计。
- **登录当前事实复核**：签发前短写事务以用户行锁 + 标量当前读复核启用/散列/管理端职位，这是并发正确性要求；因此会较原实现多一次短事务内查询，但查询不包含 BCrypt 且与用户生命周期锁串行，避免并发改密/停用/降职后按旧快照签发会话。
- **登录升级与会话原子性**：口令升级改为同一短写事务内的条件 UPDATE 与会话写入，失败整体回滚且不 recordSuccess；若登录等待/校验后发生并发改密/重置/停用/降职，按当前事实返回原失败合同，不覆盖新口令。
- **分离实体与 JPA 会话**：登录读取的 User 仅作为 BCrypt 前的账号快照；短写事务只做列级当前读/条件 UPDATE/会话插入，不 save 整个 User，避免覆盖并发资料字段；会话写入仍只写摘要字段且生成逻辑不变。
- **测试对齐**：既有锁结构测试需更新期望锁对象（不再断言门闩/无条件创始人锁），并发测试等待统计需覆盖新的 `app_user` 等待；业务断言（200/409、内容/版本/通知/审计、登录统一失败与会话摘要）保持不变。
