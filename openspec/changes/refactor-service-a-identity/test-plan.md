# Test Plan

本change依据同步后的dev主规格做目录和职责归位，不新增业务Scenario；搬迁已实施（分支 feat-refactor-service-a-identity）。已有测试类名、方法和输入保留，只适配实际包、构造器和接线，业务断言不弱化。

## 本领域构建与回归

工作目录：`pandora_server`。

- Test/check:
  - [x] `.\mvnw.cmd -B -DskipTests test-compile`
  - [x] `.\mvnw.cmd -B "-Dtest=AuthServiceTest,AuthSessionServiceTest,UserServiceTest,AvatarServiceTest,AvatarHttpTest,BootstrapAdminRunnerTest,UserIdCardMysqlTest,AuthSessionRefreshMysqlTest" test`
- Assertion scope: 用户资料、认证/会话、头像、空库初始化、密码及离职后拒绝；特别保持安全撤销先提交再返回401。
- Coverage note: 以上测试类均来自现有仓库。MySQL套件按现有配置使用 `PANDORA_MYSQL_TEST=true` 及独立测试库；主审已在 Jenkins 隔离库实跑本领域与跨域回归共 397 项（含 AuthSessionRefreshMysqlTest 3 项、RefreshTransactionMysqlTest 3 项）全部通过，日志见 review.md；本轮修正后在本地复验 116 项全绿。已执行的单测子集（同断言范围）：
  - [x] `-Dtest=UserServiceTest,BootstrapAdminRunnerTest,EmploymentDurationTest,UserActiveCountTest,UserControllerTest,UserSearchSqliteTest`：101 项全绿（含引导管理员配置/幂等、在岗天数、在岗计数、控制器与检索合同）。
  - [x] `-Dtest=AuthServiceTest,AuthSessionServiceTest,AuthControllerTest,AuthenticationPermissionAuditBoundaryTest,SessionBoundaryContractTest,GoalFirstLoginAuthorizationTest`：69 项全绿（含刷新提交后拒绝、家族撤销、防护在凭据之前、管理端通道不按职位拦截）。
  - [ ] 全量 `mvnw test -DforkCount=0`：主审 Jenkins 397 项定向回归全绿（见 review.md）；本地全量 1803 tests、0 Failures、9 Errors（主审已核实的本地 MySQL 环境错误）；AvatarServiceTest/AvatarHttpTest/AuthMetricsApiTest/AuthMetricsQueryTest/PasswordContractTest/LoginAttemptGuardTest/CredentialAccessLogTest/UserRequestJsonContractTest/UserTaskActorFactsTest 等套件随全量执行并通过。整套回归在有库环境复跑后勾选。

## 跨领域业务保持

- Test/check:
  - [x] `.\mvnw.cmd -B "-Dtest=OrganizationTaskNotificationSqliteTest,TaskPersonnelBusinessPathsMysqlTest,TaskMutationAtomicityMysqlTest,TaskArchiveWriteSerializationMysqlTest" test`
- Assertion scope: 沿既有离职/跨部门调动/同部门换组路径核对负责人、当前审核人与开放请求关系；核对失败原子回滚、一次版本及归档/写入串行隔离。
- Coverage note: 主审已在 Jenkins 隔离库实跑上述四个跨域套件（TaskPersonnelBusinessPathsMysqlTest 25 项、TaskMutationAtomicityMysqlTest 8 项、TaskArchiveWriteSerializationMysqlTest 3 项等）全部通过；本轮修正后本地 `OrganizationTaskNotificationSqliteTest` 等 116 项复验全绿。其他分工仅在改动触及相应跨域边界时运行相关套件；不增加针对SPEC文本、文件命名或新架构扫描的测试。

## 同步dev后须保留的回归定位

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::restorePreservesPasswordAndClearsHistoryAffiliation
  - [x] pandora_server/src/com/pandora/server/tests/UserTest/UserServiceTest.java::changeOwnPasswordRevokesAllSessions
- Assertion scope: 复职保留原密码并清空归属，本人改密撤销全部会话；UserOperations 与人事实现接线保持各自原事务及失败结果。
- Coverage note: 定位已按design.md逐文件目标更新（UserServiceTest 迁入 tests/UserTest/）；两用例随全量回归执行通过。跨分工用例保留原唯一文件归属，不复制或拆分。

## Agent 完成检查

实施Agent逐项打开真实文件与调用点执行，完成后勾选；本轮不提前勾选。

- [x] 逐行核对 design.md 的26个源文件，目标位于 UserModule/、原Service、controller或指定仓储；没有遗漏源文件和旧包副本。
- [x] 核对 UserService/AuthService/AuthSessionService 门面与 UserModule 内三个实际实现的调用，原公开方法和重载均保留；AvatarService 未机械拆分。
- [x] 核对 AuthSessionService.executeRefresh 经代理执行原隔离/传播，拒绝决策在提交后抛；未新增刷新Service文件；AuthSessionOperations 是唯一 SessionRevocation 实现，未产生循环或重复Bean。
- [x] 核对 BootstrapAdminRunner 只经 UserService 初始化事务，ClientAddress 在controller解析，findFresh仍使用原标量当前读和锁顺序。
- [ ] 核对全部指定业务回归的实际执行结果；未执行、环境缺项或尚未完成的迁移/接线保持未勾选，不以空锁、空权限或减弱断言替代。
  - 本地环境缺 MySQL（见上），MySQL 套件保持未勾选；单测子集与全量回归已执行并全绿。

- [ ] 按design.md第4节逐行核对仓储和测试最终位置、唯一backend--归属、shared/integration例外及旧路径移除；不创建仓储/测试门面。
  - 待修：ScalarRecord 尚未按设计收回 UserRepository 内嵌投影；UserNamesAdapter 的类级自动只读事务尚未删除。修正后重新核对最终落点。
- [x] 核对跨包辅助可见性、Spring/反射/启动器引用和主源码排除配置；原测试仍被发现、原SQL/锁/事务及全部输入/断言保持，现有回归按原方法运行。
  - 注：`TaskSchemaContractTest` 仓储清单断言按 `repositories/UserRepository/` 子包路径同步（既有检查的写死旧路径更新，未新增检查器）；迁移测试补「无新列」断言不在本变更范围。

## 独立复核执行（2026-11-26）

本机 Jenkins 容器以 fbd978ad 源快照，在既有隔离 MySQL 的 pandora_test_verify 库中执行 Maven clean test。UserTest 全部32个测试类及9个既有边界/跨域类共397项，0失败、0错误、0跳过。本领域指定命令与四个跨域套件的测试均已执行通过。原“本地缺少 MySQL”的说明仅是实施方当时的执行记录，当前复核结果以上述实际运行结果为准。B 依赖接线仍未完成，Agent 总完成检查保持未勾选。详细用例及日志定位见 review.md。
