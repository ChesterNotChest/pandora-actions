# Test Plan

本change依据同步后的dev主规格做目录和职责归位，不新增业务Scenario；搬迁尚未实施，以下检查及回归须在搬迁后执行。已有测试类名、方法和输入保留，只适配实际包、构造器和接线，业务断言不弱化。

## 本领域构建与回归

工作目录：`pandora_server`。

- Test/check:
  - [ ] `.\mvnw.cmd -B -DskipTests test-compile`
  - [ ] `.\mvnw.cmd -B "-Dtest=AuthServiceTest,AuthSessionServiceTest,UserServiceTest,AvatarServiceTest,AvatarHttpTest,BootstrapAdminRunnerTest,UserIdCardMysqlTest,AuthSessionRefreshMysqlTest" test`
- Assertion scope: 用户资料、认证/会话、头像、空库初始化、密码及离职后拒绝；特别保持安全撤销先提交再返回401。
- Coverage note: 以上测试类均来自现有仓库。MySQL套件按现有配置使用 `PANDORA_MYSQL_TEST=true` 及独立测试库；执行时核对实际运行数量，未完成的检查不勾选。

## 跨领域业务保持

- Test/check:
  - [ ] `.\mvnw.cmd -B "-Dtest=OrganizationTaskNotificationSqliteTest,TaskPersonnelBusinessPathsMysqlTest,TaskMutationAtomicityMysqlTest,TaskArchiveWriteSerializationMysqlTest" test`
- Assertion scope: 沿既有离职/跨部门调动/同部门换组路径核对负责人、当前审核人与开放请求关系；核对失败原子回滚、一次版本及归档/写入串行隔离。
- Coverage note: E在A–D集成后统一运行；其他分工仅在改动触及相应跨域边界时运行相关套件。新增测试只补真实业务输入，不增加针对SPEC文本、文件命名或新架构扫描的测试。

## 同步dev后须保留的回归定位

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationPersonnelContractTest.java::restorePreservesPasswordAndClearsHistoryAffiliation
  - [ ] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::changeOwnPasswordRevokesAllSessions
- Assertion scope: 复职保留原密码并清空归属，本人改密撤销全部会话；UserOperations 与人事实现接线保持各自原事务及失败结果。
- Coverage note: 此处使用当前实际源路径；实施后按design.md的逐文件目标更新定位并执行，原方法及其新补输入一并搬移。跨分工用例保留原唯一文件归属，不复制或拆分。

## Agent 完成检查

实施Agent逐项打开真实文件与调用点执行，完成后勾选；本轮不提前勾选。

- [ ] 逐行核对 design.md 的26个源文件，目标位于 UserModule/、原Service、controller或指定仓储；没有遗漏源文件和旧包副本。
- [ ] 核对 UserService/AuthService/AuthSessionService 门面与 UserModule 内三个实际实现的调用，原公开方法和重载均保留；AvatarService 未机械拆分。
- [ ] 核对 AuthSessionService.executeRefresh 经代理执行原隔离/传播，拒绝决策在提交后抛；未新增刷新Service文件；AuthSessionOperations 是唯一 SessionRevocation 实现，未产生循环或重复Bean。
- [ ] 核对 BootstrapAdminRunner 只经 UserService 初始化事务，ClientAddress 在controller解析，findFresh仍使用原标量当前读和锁顺序。
- [ ] 核对全部指定业务回归的实际执行结果；未执行、环境缺项或尚未完成的迁移/接线保持未勾选，不以空锁、空权限或减弱断言替代。

- [ ] 按design.md第4节逐行核对仓储和测试最终位置、唯一backend--归属、shared/integration例外及旧路径移除；不创建仓储/测试门面。
- [ ] 核对跨包辅助可见性、Spring/反射/启动器引用和主源码排除配置；原测试仍被发现、原SQL/锁/事务及全部输入/断言保持，现有回归按原方法运行。
