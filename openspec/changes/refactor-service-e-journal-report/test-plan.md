# Test Plan

本change依据现有主规格做目录和职责归位，不新增业务Scenario；本轮未编写/运行实现与测试。已有测试类名保留，只适配实际包、构造器和接线，业务断言不弱化。

## 本领域构建与回归

工作目录：`pandora_server`。

- Test/check:
  - [ ] `.\mvnw.cmd -B -DskipTests test-compile`
  - [ ] `.\mvnw.cmd -B "-Dtest=JournalServiceTest,JournalReportBoundaryTest,JournalWritePolicyMysqlTest,InsightServiceTest,JournalControllerTest,JournalFacadePartitionTest,JournalReaderBoundaryTest,ReportJournalContextTest,JournalInitialTagMysqlTest,HolidayCalendarServiceTest,DailyItemServiceTest" test`
- Assertion scope: 日志原文独立提交、读取范围/24小时窗口、报告队列失败及CAS、尝试租约/令牌、既有其余业务。
- Coverage note: 以上测试类均来自现有仓库。MySQL套件按现有配置使用 `PANDORA_MYSQL_TEST=true` 及独立测试库；执行时核对实际运行数量，未完成的检查不勾选。

## 跨领域业务保持

- Test/check:
  - [ ] `.\mvnw.cmd -B "-Dtest=OrganizationTaskNotificationSqliteTest,TaskPersonnelBusinessPathsMysqlTest,TaskMutationAtomicityMysqlTest,TaskArchiveWriteSerializationMysqlTest" test`
- Assertion scope: 沿既有离职/跨部门调动/同部门换组路径核对负责人、当前审核人与开放请求关系；核对失败原子回滚、一次版本及归档/写入串行隔离。
- Coverage note: E在A–D集成后统一运行；其他分工仅在改动触及相应跨域边界时运行相关套件。新增测试只补真实业务输入，不增加针对SPEC文本、文件命名或新架构扫描的测试。

## Agent 完成检查

实施Agent逐项打开真实文件与调用点执行，完成后勾选；本轮不提前勾选。

- [ ] 逐行核对61个源文件，原JournalReader/Writer分别整文件归JournalModule，报告模型相关归AIReportModule，公共类型归shared，既有holiday包整体迁为HolidayCalendarModule，旧包不保留。
- [ ] 核对JournalController所有读写只进JournalService；原Reader方法与只读事务通过门面暴露；Writer原独立事务由唯一JournalWriteService经代理持有。
- [ ] 核对保存→原文事务提交→报告投递顺序，模型/队列失败不回滚原文；worker经InsightService生成事务调用AIReportModule内真实实现。
- [ ] 核对ReportAttemptService/CurrentJournalService只是原阶段整文件改名，租约、令牌、CAS与窄读取不扩展；Goal/DailyItem保留原文件，HolidayCalendarModule内保留整块原实现，根部仅提取HolidayCalendarService门面，刷新/查询共享同一快照实例及锁。
- [ ] 核对全部生产/测试引用及Bean接线已更新，ports/adapters为空后移除；其他分工业务代码未被顺便重写。
- [ ] 核对全部指定业务回归的实际执行结果；未执行、环境缺项或尚未完成的迁移/接线保持未勾选，不以空锁、空权限或减弱断言替代。

- [ ] 按design.md第4节逐行核对仓储和测试最终位置、唯一backend--归属、shared/integration例外及旧路径移除；不创建仓储/测试门面。
- [ ] 核对跨包辅助可见性、Spring/反射/启动器引用和主源码排除配置；原测试仍被发现、原SQL/锁/事务及全部输入/断言保持，现有回归按原方法运行。
