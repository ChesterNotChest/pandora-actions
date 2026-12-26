# Test Plan

## backend--task

### Requirement: 任务写按相关用户与部门锁并发并保持组织交接顺延一致

#### Scenario: 不同部门任务写并行不再争用全局门闩

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskArchiveWriteSerializationMysqlTest.java::departmentArchiveSerializesTaskWrites
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskArchiveWriteSerializationMysqlTest.java::differentDepartmentsWriteConcurrentlyWithoutGlobalGuard
- Assertion scope: 既有测试通过真实 MySQL 与 spy 部门锁验证同部门不同任务可同时取得共享部门锁，随后两个编辑事务都提交并写入完整内容与版本，部门归档与任务写按部门锁串行；待创建测试覆盖两个不同部门任务写只锁各自相关用户和共享部门锁后并行提交，不产生全局组织门闩等待且不因连接池排队失败。
- Coverage note: 既有测试覆盖同部门共享锁可并行与归档串行，尚缺“不同部门任务写不会在组织门闩上串行”的直接断言；待创建测试计划放在既有 TaskArchiveWriteSerializationMysqlTest 中，复用真实 MySQL 与现有事务/DataSource 设施。

#### Scenario: 同部门不同任务并行且同一任务串行

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskArchiveWriteSerializationMysqlTest.java::departmentArchiveSerializesTaskWrites
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskMutationAtomicityMysqlTest.java::contentEditAfterConcurrentApprovalReadsCurrentState
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskResubmitConcurrencyMysqlTest.java::concurrentResubmitHasExactlyOneWinner
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskArchiveWriteSerializationMysqlTest.java::staleResponsibleLockCoverageReturnsConflictWithoutWriting
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskWritePreparationTest.java::locksAllCandidatesInOrderAfterGuardAndBeforeDepartment
- Assertion scope: 既有测试验证同部门不同任务共享锁并行后均提交、并发审核与编辑按任务锁内当前状态重判（编辑在批准提交后看到进行中并保留内容）；待对齐的重提并发测试在加入 `app_user` 行锁等待统计后仍断言恰好一个 200、另一个 409、数据库内容等于成功者；待对齐的锁准备单元测试按新规则断言无全局门闩、无无条件创始人锁、当前负责人+部门负责人+目标/关联/操作者(含审核与交接审核 actorId)按 id 升序去重、且任务行后覆盖复核；待创建测试验证等待任务行期间负责人被另一写事务改变时，未覆盖新负责人的事务返回 `STATE_CONFLICT` 且不写任务/关联/版本/通知。
- Coverage note: `concurrentResubmitHasExactlyOneWinner` 的业务断言完整但当前等待统计只过滤 `task`/`organization_write_guard`；新锁序下第二个请求先等待负责人/操作者 `app_user` 行锁，需把等待对象纳入该既有测试的锁等待查询后勾选。`locksAllCandidatesInOrderAfterGuardAndBeforeDepartment` 既有断言仍检查门闩和无条件创始人锁，须按新锁集合更新（保持该方法名或同步 locator）。`staleResponsibleLockCoverageReturnsConflictWithoutWriting` 为待创建覆盖。

#### Scenario: 组织变更归档交接与顺延仍与任务写串行

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskArchiveWriteSerializationMysqlTest.java::departmentArchiveSerializesTaskWrites
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskResponsibilityHandoverMysqlTest.java::完成或归档与接受并发
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskResponsibilityHandoverMysqlTest.java::修正与接任人离职并发不遗留无效负责人
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskResponsibilityHandoverMysqlTest.java::自动修正后旧交接不能覆盖
  - [X] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::organizationAuthorizationLocksBeforeChanges
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskArchiveWriteSerializationMysqlTest.java::organizationChangeSerializesWithTaskWriteThroughUserAndDepartmentLocks
- Assertion scope: 既有测试覆盖部门归档与任务写按部门锁串行且并行编辑均提交、归档与接受交接并发按锁内顺序决定、负责人顺延修正与接任人离职并发不留下无效负责人且只追加一次版本、旧交接被修正后失效不可覆盖新负责人、组织命令按门闩→用户→部门→团队锁序在保存前取锁；待创建测试覆盖人员调岗/停用与另一部门受影响任务写仅通过重叠用户行锁和任务部门排他/共享锁串行，不依赖全局门闩且仍按锁后事实顺延/拒绝旧负责人。
- Coverage note: 既有测试覆盖归档、交接、顺延与组织命令自身锁序；跨部门“组织变更 + 任务写”在移除任务写全局门闩后的直接并发串行由待创建测试补齐。

## backend--user

### Requirement: 登录口令哈希计算不占用数据库事务连接

#### Scenario: 登录校验在事务外且会话写入为短事务

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AuthServiceTest.java::loginStoresOnlyDigest
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AuthServiceTest.java::adminSessionHasNoRefreshCredential
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AuthControllerTest.java::fieldLoginAndSessionValidation
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AuthSessionRefreshMysqlTest.java::loginHashRunsOutsideDatabaseTransaction
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AuthSessionRefreshMysqlTest.java::loginRevalidatesCurrentHashActiveAndAdminPositionInWriteTransaction
- Assertion scope: 既有测试验证登录返回令牌明文不落库、会话只存摘要并可解析、员工端签发刷新凭据、管理端不签发刷新凭据、HTTP 登录成功后当前会话与用户身份匹配；待创建测试验证正确登录（含无需升级与需升级两种路径）时账号读取在短只读事务后释放连接，BCrypt 比对与升级散列执行期间不存在活跃事务/持连接；签发前同一短写事务内锁定并当前读复核账号启用、当前散列等于已验证散列及管理端当前职位，复核通过后才提交会话（及必要升级），令牌、摘要与管理端准入不变，升级与会话原子提交且失败不 recordSuccess。
- Coverage note: 既有测试覆盖登录结果与会话摘要合同，当前没有直接断言 BCrypt 期间事务/连接占用及短写事务当前事实复核；待创建测试复用现有真实 MySQL/Hikari 测试上下文或事务管理器观测，不新增预跑或防御性 contract 检查器。

#### Scenario: 登录失败统一结果频控与事务外等价比对

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AuthServiceTest.java::credentialFailuresAreIndistinguishable
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AuthServiceTest.java::invalidOrDisabledCredentialsNeverReadPosition
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AuthServiceTest.java::accountThresholdBlocksCorrectCredentials
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AuthServiceTest.java::failedLoginThresholdAppliesToAdministratorsAndEmployees
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AuthServiceTest.java::sourceThresholdBlocksAcrossAccounts
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AuthControllerTest.java::adminLoginFailuresAreIndistinguishable
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AuthControllerTest.java::loginFailuresLogoutAndDisabledSessions
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AuthSessionRefreshMysqlTest.java::failedLoginComparesUnknownAndOpensNoWriteTransaction
- Assertion scope: 既有测试验证不存在账号/错误口令/停用账号响应统一且不读取职位、防护期内正确凭据也拒绝、账号与来源阈值分别生效、管理端失败不可区分、失败登录不写会话且停用账号相关会话被拒绝；待创建测试验证未知账号请求仍执行一次 BCrypt 等价比对且比对在数据库事务/连接之外，口令错误与停用路径失败不开启写事务、不写会话、不调用成功记录，账号/来源频控先于凭据校验（429 不进入 BCrypt）。
- Coverage note: 既有测试覆盖统一结果、频控顺序与失败不写会话；待创建 `failedLoginComparesUnknownAndOpensNoWriteTransaction` 补齐未知账号等价比对次数与失败无写事务/无会话的直接断言，复用登录事务边界测试上下文，不新增预跑或防御性 contract 检查器。

#### Scenario: 并发登录与升级散列不覆盖并发改密结果

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AuthServiceTest.java::loginUpgradesLegacyHash
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AuthServiceTest.java::disabledUserSessionIsRejected
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AuthSessionRefreshMysqlTest.java::refreshUsesDatabaseRefreshIndexAndRevokesFamily
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AuthServiceTest.java::upgradeHashDoesNotOverwriteConcurrentPasswordReset
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AuthSessionRefreshMysqlTest.java::concurrentLoginRevalidatesCurrentFactsForNormalAndUpgradePaths
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AuthSessionRefreshMysqlTest.java::concurrentLoginsDoNotHoldPoolConnectionsDuringBcrypt
- Assertion scope: 既有测试验证工作因子升级后下一次登录可用新散列且明文不落库、停用用户旧会话被拒绝、刷新只存摘要并遵守家族撤销；待创建测试验证无需升级与需升级的正常登录都在短写事务内按当前事实复核：并发改密/重置后拒绝且不覆盖新散列、并发停用后不签发会话、并发降职后管理端按当前职位拒绝，失败不 recordSuccess；升级条件更新与 issue 同事务原子回滚；并发登录数量超过连接池时 BCrypt 阶段不占用池连接、无连接获取超时且成功令牌仍可解析。
- Coverage note: 并发改密/停用/降职后的当前事实复核、升级竞争、连接池占用为待创建覆盖；共用登录事务边界测试上下文，不改变既有业务断言。
