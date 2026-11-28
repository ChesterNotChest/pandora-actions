# Test Plan

本change依据同步后的dev主规格做目录和职责归位，不新增业务Scenario；测试文件已按设计表移动；以下检查及回归须在迁移和接线完成后执行。已有测试类名、方法和输入保留，只适配实际包、构造器和接线，业务断言不弱化。

## 本领域构建与回归

工作目录：`pandora_server`。

- Test/check:
  - [ ] `.\mvnw.cmd -B -DskipTests test-compile`
  - [ ] `.\mvnw.cmd -B "-Dtest=TaskServiceTest,TaskUserServiceTest,TaskHistoryMysqlTest,TaskClosedLifecycleSqliteTest,TaskDepartmentEligibilitySqliteTest,TaskReviewPolicyPartitionTest,TaskVersionCodecTest,TagServiceTest,OrganizationJournalTagBoundaryTest,TaskPermissionTest" test`
- Assertion scope: 固定部门/负责人、动态权限和审核、自审、已完成/归档冻结、版本恢复原子性及日志标签24小时边界。
- Coverage note: 以上测试类均来自现有仓库。MySQL套件按现有配置使用 `PANDORA_MYSQL_TEST=true` 及独立测试库；执行时核对实际运行数量，未完成的检查不勾选。

## 跨领域业务保持

- Test/check:
  - [ ] `.\mvnw.cmd -B "-Dtest=OrganizationTaskNotificationSqliteTest,TaskPersonnelBusinessPathsMysqlTest,TaskMutationAtomicityMysqlTest,TaskArchiveWriteSerializationMysqlTest" test`
- Assertion scope: 沿既有离职/跨部门调动/同部门换组路径核对负责人、当前审核人与开放请求关系；核对失败原子回滚、一次版本及归档/写入串行隔离。
- Coverage note: E在A–D集成后统一运行；其他分工仅在改动触及相应跨域边界时运行相关套件。新增测试只补真实业务输入，不增加针对SPEC文本、文件命名或新架构扫描的测试。

## 同步dev后须保留的回归定位

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskTest/TaskApiTest.java::rootCreateAndDispatchRejectMissingOrNullDepartment
  - [ ] pandora_server/src/com/pandora/server/tests/TaskTest/TaskApiTest.java::creatorAndResponsibleFiltersIntersectVisibleScope
  - [ ] pandora_server/src/com/pandora/server/tests/TaskTest/TaskApiTest.java::identityFiltersDoNotGrantVisibility
  - [ ] pandora_server/src/com/pandora/server/tests/TaskTest/TaskSearchSqliteTest.java::allDaySpanningWholeQuerySharesFilterCountAndPagination
  - [ ] pandora_server/src/com/pandora/server/tests/TaskTest/TaskServiceTest.java::forbiddenIsDistinctFromMissingAndLeaksNothing
- Assertion scope: 根用户创建及派发必须选择部门，创建人/负责人筛选与可见范围取交集，全天任务跨查询窗口仍正确计数分页；多个无权任务返回一致且无名称泄露的错误。
- Coverage note: 此处使用按 design.md 迁移后的实际源路径；原方法及其新补输入一并搬移。跨分工用例保留原唯一文件归属，不复制或拆分。

## Agent 完成检查

实施Agent逐项打开真实文件与调用点执行，完成后勾选；本轮不提前勾选。

- [ ] 逐行核对22个源文件，各任务规则、事实、版本和标签helper都进入指定领域包；三个大实现分别位于各包内的Operations，不存在根部汇总Module类。
- [ ] 核对Task/TaskUser/TaskHistory门面及原公开重载；恢复直接调用实际TaskOperations/TaskUserOperations，Tag/Pin/日历/顺延保持原简单Service实现。
- [ ] 核对SQL/JPQL和持久化上下文操作进入指定既有仓储；TaskVersionRecorder保留组装/摘要，恢复两次全端点读取、锁序、clear/flush、CAS及一次版本/审核保持。
- [ ] 核对普通/归档getter隔离、完成冻结、当前负责人和审核人、个人十大清理以及24小时标签窗口；没有新增删除、转交或管理员旁路。
- [ ] 核对全部指定业务回归的实际执行结果；未执行、环境缺项或尚未完成的迁移/接线保持未勾选，不以空锁、空权限或减弱断言替代。

- [ ] 按design.md第4节逐行核对仓储和测试最终位置、唯一backend--归属、shared/integration例外及旧路径移除；不创建仓储/测试门面。
- [ ] 核对跨包辅助可见性、Spring/反射/启动器引用和主源码排除配置；原测试仍被发现、原SQL/锁/事务及全部输入/断言保持，现有回归按原方法运行。
