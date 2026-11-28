# Test Plan

本change依据同步后的dev主规格做目录和职责归位，不新增业务Scenario；搬迁尚未实施，以下检查及回归须在搬迁后执行。已有测试类名、方法和输入保留，只适配实际包、构造器和接线，业务断言不弱化。

## 本领域构建与回归

工作目录：`pandora_server`。

- Test/check:
  - [ ] `.\mvnw.cmd -B -DskipTests test-compile`
  - [ ] `.\mvnw.cmd -B "-Dtest=NotificationCorrectionServiceTest,NotificationDeliveryRulesTest,TaskNotificationServiceTest,AuditFailureMysqlTest,AuditAtomicityMysqlTest,AuthenticationPermissionAuditBoundaryTest,AuditLogApiTest" test`
- Assertion scope: 请求式通知权限后细筛、仅开放请求补齐、幂等个人删除、同事务修正与独立失败审计。
- Coverage note: 以上测试类均来自现有仓库。MySQL套件按现有配置使用 `PANDORA_MYSQL_TEST=true` 及独立测试库；执行时核对实际运行数量，未完成的检查不勾选。

## 跨领域业务保持

- Test/check:
  - [ ] `.\mvnw.cmd -B "-Dtest=OrganizationTaskNotificationSqliteTest,TaskPersonnelBusinessPathsMysqlTest,TaskMutationAtomicityMysqlTest,TaskArchiveWriteSerializationMysqlTest" test`
- Assertion scope: 沿既有离职/跨部门调动/同部门换组路径核对负责人、当前审核人与开放请求关系；核对失败原子回滚、一次版本及归档/写入串行隔离。
- Coverage note: E在A–D集成后统一运行；其他分工仅在改动触及相应跨域边界时运行相关套件。新增测试只补真实业务输入，不增加针对SPEC文本、文件命名或新架构扫描的测试。

## 同步dev后须保留的回归定位

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationCorrectionServiceTest.java::taskLevelRefreshRebuildsOnlyOpenRequestRelations
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationCorrectionServiceTest.java::resultAndHistoryEventsAreNeverRebuiltForUsers
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationCorrectionServiceTest.java::archivedTaskIsSkippedByTaskLevelRefresh
- Assertion scope: 仅开放审核/验收请求补齐关系，结果及评论历史不重建，归档不进入修正；保持请求式读取、权限先行与个人删除幂等。
- Coverage note: 此处使用当前实际源路径；实施后按design.md的逐文件目标更新定位并执行，原方法及其新补输入一并搬移。跨分工用例保留原唯一文件归属，不复制或拆分。

## Agent 完成检查

实施Agent逐项打开真实文件与调用点执行，完成后勾选；本轮不提前勾选。

- [ ] 逐行核对18个源文件，通知与审计规则/窄接口/快照/追加分别归两个领域包；没有单个NotificationModule汇总类或新增Publisher/Inbox/Handler层。
- [ ] 核对NotificationController只调用原Service，任务/评论直接调用包内NotificationOperations；原无事务拒绝仍保持，实现不自开事务。
- [ ] 核对两个修正Service未再拆分，仍按真实actor、顺延→审核资格→开放请求关系补齐编排；查询不修关系，归档不进入自动工作。
- [ ] 核对AuditFailureService只改原文件名且经代理独立提交；成功审计仍在原事务，失败回调仍在回滚后触发，审计自身失败不覆盖业务错误。
- [ ] 核对全部指定业务回归的实际执行结果；未执行、环境缺项或尚未完成的迁移/接线保持未勾选，不以空锁、空权限或减弱断言替代。

- [ ] 按design.md第4节逐行核对仓储和测试最终位置、唯一backend--归属、shared/integration例外及旧路径移除；不创建仓储/测试门面。
- [ ] 核对跨包辅助可见性、Spring/反射/启动器引用和主源码排除配置；原测试仍被发现、原SQL/锁/事务及全部输入/断言保持，现有回归按原方法运行。
