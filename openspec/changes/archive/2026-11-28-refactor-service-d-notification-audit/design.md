# Design

## Context

D：通知、修正编排、评论与审计。本设计落实现有 Service 门面与领域目录的分层要求；`XxxModule/` 是目录/Java 包，领域对应关系见下文，不创建同名 `XxxModule.java` 汇总实现类。

## Goals / Non-Goals

**Goals:** 将散落实现和辅助类归入其领域包；原文件优先整块搬入，只提取必要门面；明确本分工每一个现有文件的最终路径。

**Non-Goals:** 修改业务规则、接口载荷、权限矩阵、状态机、数据库和迁移，新增 CI 流程或规则；不按方法/动作增加文件，不增加接口套接口、基类、工厂或转发层。本轮只交付计划，review 按用户要求暂缓，任务及执行检查均未勾选。

## Decisions

### 1. 逐文件最终去向

路径均相对 `pandora_server/src/com/pandora/server/`。相同源/目标表示保留原文件；源/目标不同表示删除旧路径并在目标落位，不留兼容副本。公开嵌套类型随其原属类搬移；只有被提取门面的原公开嵌套类型留在门面，实施细节见后文。

| 现有文件 | 最终文件 | 处理范围 |
| --- | --- | --- |
| `services/AdminAuditRecorder.java` | `services/AdminAuditLogModule/AdminAuditRecorder.java` | 整文件搬入；只更新 package/import，不继续拆分 |
| `services/AuditAppender.java` | `services/AdminAuditLogModule/AuditAppender.java` | 整文件搬入；只更新 package/import，不继续拆分 |
| `services/AuditEvent.java` | `services/AdminAuditLogModule/AuditEvent.java` | 整文件搬入；只更新 package/import，不继续拆分 |
| `services/AuditFailureWriter.java` | `services/AuditFailureService.java` | 整文件改名以保留原公开 Service 事务阶段；不增加实现层 |
| `services/AuditLogService.java` | `services/AuditLogService.java` | 保留现有 Service 门面及实现；只适配已搬移类型的引用，不另拆实现类 |
| `services/AuditSnapshot.java` | `services/AdminAuditLogModule/AuditSnapshot.java` | 整文件搬入；只更新 package/import，不继续拆分 |
| `services/AuditSnapshotCodec.java` | `services/AdminAuditLogModule/AuditSnapshotCodec.java` | 整文件搬入；只更新 package/import，不继续拆分 |
| `services/AuditSnapshots.java` | `services/AdminAuditLogModule/AuditSnapshots.java` | 整文件搬入；只更新 package/import，不继续拆分 |
| `services/CommentService.java` | `services/CommentService.java` | 保留现有 Service 门面及实现；只适配已搬移类型的引用，不另拆实现类 |
| `services/JpaAdminAuditRecorder.java` | `services/AdminAuditLogModule/JpaAdminAuditRecorder.java` | 整文件归位；保留已有事务前置条件与回滚后回调，失败写入改用 AuditFailureService |
| `services/NotificationDeliveryCorrectionService.java` | `services/NotificationDeliveryCorrectionService.java` | 保留现有 Service 门面及实现；只适配已搬移类型的引用，不另拆实现类 |
| `services/NotificationDeliveryRules.java` | `services/NotificationModule/NotificationDeliveryRules.java` | 整文件搬入；只更新 package/import，不继续拆分 |
| `services/OrganizationFactCorrectionService.java` | `services/OrganizationFactCorrectionService.java` | 保留现有 Service 门面及实现；只适配已搬移类型的引用，不另拆实现类 |
| `services/TaskNotificationService.java` | `services/NotificationModule/NotificationOperations.java` | 原实现整块搬入并改类/构造器名为 NotificationOperations；services/TaskNotificationService.java 留公开门面和事务 |
| `ports/AuditActorFactsPort.java` | `services/AdminAuditLogModule/AuditActorFactsPort.java` | 接口及嵌套类型整体搬入领域包；签名语义不变，不合并接口 |
| `ports/OrganizationFactCorrection.java` | `services/NotificationModule/OrganizationFactCorrection.java` | 接口及嵌套类型整体搬入领域包；签名语义不变，不合并接口 |
| `ports/OrganizationResourceRepairPort.java` | `services/NotificationModule/OrganizationResourceRepairPort.java` | 接口及嵌套类型整体搬入领域包；签名语义不变，不合并接口 |
| `adapters/AuditActorFactsAdapter.java` | `repositories/AdminAuditLogRepository/AuditActorFactsAdapter.java` | 整文件搬入指定层；原查询、过滤、锁及异常行为保持 |

### 2. 固定执行方式

- 每个 `XxxModule/`、`XxxRepository/`、`XxxTest/` 只对应一份 `backend--*`，同一 SPEC 使用同一 Xxx 前缀；完整对应表以 `standard--code-style/spec.md` 的“后端领域目录与业务规格一一对应”为准。不要求每份 SPEC 都创建三种目录。公共类型使用 `shared/`，跨领域完整测试使用 `tests/integration/`，均不使用上述三个后缀。节假日统一使用 `HolidayCalendarModule/`。
- Java package 精确跟随表中目录，例如 `com.pandora.server.services.UserModule`。不得将这些目录再替换成同名 `.java` 汇总类，也不得另加一个集中转发全部能力的对象。
- 整文件搬入保留原字段、常量、方法、算法、校验次序、锁序、审计、异常及回调。表中明确整块改名为 Operations 的大类，只做类名/构造器/自身类型引用同步，原辅助方法一起搬，不拆成逐方法、逐动作的处理器。
- Operations 改名只用于区分门面与原实现，一个原大类只对应一个实现文件，按新类名注册唯一 Bean，不在其内再设计新层次。
- 原 Service 门面保留原业务公开方法及全部重载、HTTP 使用的类型和有效事务属性。实现类原 `@Service` 改 `@Component`，不再持开启事务的注解；门面经注入的实际实现对象执行业务。原类级事务逐方法落到门面。原公开嵌套 record/enum 留在门面，实现显式引用；内部 record 留在实现内，不额外拆 DTO 文件。
- controller 仍只进入 Service；跨域调用注入表中领域包内实际提供方法的类。领域目录本身不作为 Bean 注入。原未拆分的简单 Service 兼作实现，调用它不再增加转发层。
- 每个搬移项同步其全仓 Java 引用：package/import、全限定类型、构造器、方法引用、显式 Bean/Mock 注册、Qualifier 和 Javadoc。现有脚本/构建文件中的确切源路径常量也只替换为本表目标，不扩展检查规则。原简单类型名未变的 Bean 保持原名称；改名的实现只有一个新生产 Bean，消费者按具体类型更新，不添加旧名别名或兼容副本。
- 提供方负责本表文件及其机械引用迁移；消费者负责自己领域的调用对象/事务接线，同批核对并形成可编译提交。修改到其他分工文件时只做已列出的包路径、类型或构造器适配，不改其业务逻辑；禁止多人同时修改同一文件。
- 跨包后只提升确实被其他领域使用的既有类型/方法的 Java 可见性，不复制方法解决访问错误，不新开 HTTP 入口。当前公开业务签名、权限、错误优先级及持久化效果保持；构造器与 package/import 随接线调整。
- 本轮不编写实现，不勾选任何实施/执行检查，不伪造 review。实施时使用现有编译和业务测试，不增加 SPEC 校验器、架构扫描器、新 CI 或仅断言命名/文档的测试。

### 3. D 的门面、事务与额外文件

| 原内容 | 最终落点 | 精确处理 |
| --- | --- | --- |
| TaskNotificationService 实现 | `services/NotificationModule/NotificationOperations.java` | 发布/重放、评论/关联事件、审核请求/处理、page 两重载、detail/unread/read/markUnread/delete 与全部辅助整块搬入；原事务留根部 TaskNotificationService，不拆 Publisher/Inbox/Handler 文件。 |
| 原 MANDATORY 发布入口 | 门面保留原注解，NotificationOperations 保留事务前置条件 | publishTaskEvent/commentCreated/assigned/approveImmediately/completeImmediately/request/resolve 无事务时仍拒绝，实际实现不新开事务；原写事务中的跨域调用不穿通知门面。 |
| AuditFailureWriter | 整文件改名 `services/AuditFailureService.java` | 原 write(AuditEvent)、REQUIRES_NEW 与 appender 调用保持，不加其他审计实现类。 |
| 原成功审计/失败回调 | `services/AdminAuditLogModule/JpaAdminAuditRecorder.java`、`AuditAppender.java` | 除包引用及 AuditFailureService 类型外整体保留；成功追加参与原事务，失败 afterCompletion 经代理独立写，审计故障不覆盖业务错误。 |

- NotificationController → TaskNotificationService → NotificationModule.NotificationOperations；CommentController/AuditLogController 仍进入自己的 Service。
- C 负责将其任务写入和 TaskReviewReopener 的调用改为 NotificationOperations；D 负责 CommentService 的对应调用，只提供相同方法签名，不替 C 改业务。
- OrganizationFactCorrectionService、NotificationDeliveryCorrectionService 保留原位实现及公开 MANDATORY 事务入口，不再拆“修正模块类”；窄接口/规则归 NotificationModule/。
- 统一编排仍按 TaskResponsibleSuccession → 当前 TaskReviewerResolver（原规则只读解析）→ 开放请求关系补齐；真实 actor 原样传递，不从上下文猜测。
- 只有开放审核/验收请求可补齐关系，历史结果/评论/关联不重建；请求式读取先资源权限后事件细筛，查询无修正写入；个人删除仍幂等，归档不进入自动处理。
- AuditActorFactsAdapter 进仓储后只提供原操作者姓名/职位事实，仍不过滤离职状态；删除原类级自动只读事务，使用成功业务事务/失败审计事务。AdminAuditLogModule/JpaAdminAuditRecorder.record 去掉原 MANDATORY 注解，保留等价的已有事务前置条件；它不另开事务，也不增加审计阶段文件。


### 4. 仓储与测试逐文件迁移

路径相对 `pandora_server/src/com/pandora/server/`，本表为唯一文件归属；不按目录名猜测或另行拆文件。

#### 仓储

| 现有文件 | 最终文件 | 唯一业务规格或公共职责 |
| --- | --- | --- |
| `repositories/BusinessAuditLogRepository.java` | `repositories/AdminAuditLogRepository/BusinessAuditLogRepository.java` | backend--admin-audit-log |
| `repositories/CommentRepository.java` | `repositories/CommentRepository/CommentRepository.java` | backend--comment |
| `repositories/NotificationRepository.java` | `repositories/NotificationRepository/NotificationRepository.java` | backend--notification |
| `repositories/NotificationUserRepository.java` | `repositories/NotificationRepository/NotificationUserRepository.java` | backend--notification |

#### 测试与测试辅助

| 现有文件 | 最终文件 | 唯一主归属或公共职责 |
| --- | --- | --- |
| `tests/AuditAtomicityMysqlTest.java` | `tests/AdminAuditLogTest/AuditAtomicityMysqlTest.java` | backend--admin-audit-log |
| `tests/AuditFailureMysqlTest.java` | `tests/AdminAuditLogTest/AuditFailureMysqlTest.java` | backend--admin-audit-log |
| `tests/AuditLogApiTest.java` | `tests/AdminAuditLogTest/AuditLogApiTest.java` | backend--admin-audit-log |
| `tests/AuditLogPagingBoundaryTest.java` | `tests/AdminAuditLogTest/AuditLogPagingBoundaryTest.java` | backend--admin-audit-log |
| `tests/AuditRedactionTest.java` | `tests/AdminAuditLogTest/AuditRedactionTest.java` | backend--admin-audit-log |
| `tests/AuditSnapshotMigrationMysqlTest.java` | `tests/AdminAuditLogTest/AuditSnapshotMigrationMysqlTest.java` | backend--admin-audit-log |
| `tests/AuditSnapshotResponseTest.java` | `tests/AdminAuditLogTest/AuditSnapshotResponseTest.java` | backend--admin-audit-log |
| `tests/AuditSnapshotTest.java` | `tests/AdminAuditLogTest/AuditSnapshotTest.java` | backend--admin-audit-log |
| `tests/AuditStatsApiTest.java` | `tests/AdminAuditLogTest/AuditStatsApiTest.java` | backend--admin-audit-log |
| `tests/AuditStatsMysqlTest.java` | `tests/AdminAuditLogTest/AuditStatsMysqlTest.java` | backend--admin-audit-log |
| `tests/AuditTrailMysqlTest.java` | `tests/AdminAuditLogTest/AuditTrailMysqlTest.java` | backend--admin-audit-log |
| `tests/CommentAppendOnlyContractTest.java` | `tests/CommentTest/CommentAppendOnlyContractTest.java` | backend--comment |
| `tests/InformationalNotificationTest.java` | `tests/NotificationTest/InformationalNotificationTest.java` | backend--notification |
| `tests/NoEligibleProcessorNotificationMysqlTest.java` | `tests/NotificationTest/NoEligibleProcessorNotificationMysqlTest.java` | backend--notification |
| `tests/NotificationApiMysqlTest.java` | `tests/NotificationTest/NotificationApiMysqlTest.java` | backend--notification |
| `tests/NotificationCorrectionServiceTest.java` | `tests/NotificationTest/NotificationCorrectionServiceTest.java` | backend--notification |
| `tests/NotificationDeliveryMysqlTest.java` | `tests/NotificationTest/NotificationDeliveryMysqlTest.java` | backend--notification |
| `tests/NotificationDeliveryRulesTest.java` | `tests/NotificationTest/NotificationDeliveryRulesTest.java` | backend--notification |
| `tests/NotificationJournalMaskingMysqlTest.java` | `tests/NotificationTest/NotificationJournalMaskingMysqlTest.java` | backend--notification |
| `tests/NotificationMigrationMysqlTest.java` | `tests/NotificationTest/NotificationMigrationMysqlTest.java` | backend--notification |
| `tests/NotificationMysqlTest.java` | `tests/NotificationTest/NotificationMysqlTest.java` | backend--notification |
| `tests/OrganizationAuditActorTest.java` | `tests/AdminAuditLogTest/OrganizationAuditActorTest.java` | backend--admin-audit-log |
| `tests/TaskAutomaticApprovalNotificationTest.java` | `tests/NotificationTest/TaskAutomaticApprovalNotificationTest.java` | backend--notification |
| `tests/TaskNotificationInboxContractTest.java` | `tests/NotificationTest/TaskNotificationInboxContractTest.java` | backend--notification |
| `tests/TaskNotificationServiceTest.java` | `tests/NotificationTest/TaskNotificationServiceTest.java` | backend--notification |
| `tests/TaskReviewNotificationMergeTest.java` | `tests/NotificationTest/TaskReviewNotificationMergeTest.java` | backend--notification |

- 每行只搬原文件并更新 package/import、构造器及全限定引用；原类名、测试方法、参数化输入、事务、SQL、断言和业务预期保持。仓储不提取门面，不合并实体表仓储；测试不提取入口或调度层。
- 业务目录只按本表的唯一主规格归属；整份测试涉及其他规格时保留原跨规格映射，不拆测试方法、不复制用例。`tests/integration/` 收纳表中明确指定的跨领域整套用例；`tests/shared/` 只收纳明确列出的公共设施或标准规格用例。
- 生产代码只能依赖生产类；测试辅助、Fake、Fixture、内存仓储留在 tests。跨新包共享的现有辅助类及被调用成员只提升必要 Java 可见性，并显式导入，不复制辅助实现，也不把 JUnit 测试方法改为公开 API。
- Spring 扫描、实体/仓储配置、@Import、@MockBean、@ContextConfiguration、反射类名及测试启动器全限定名随原类型同步。继承 LogicalRepository 的导入随 shared 包更新，数据访问及 Bean 条件不改变。
- 现有 Maven 主源码排除 `com/pandora/server/tests/**` 与 testSourceDirectory 保持，所有新测试子包仍位于该根下；现有 `-Dtest=简单类名` 选择及默认测试发现保持。只更新确实写死旧路径/包名的既有配置、脚本和 Test/check 定位，不新增检查器、CI 或仅断言目录的测试。
- 原业务 Scenario→测试方法映射保持，实施时由 E 统一把主规格 sidecar 和现有文档中的测试文件路径替换为本表路径；不改 Scenario、勾选语义或断言范围。搬迁完成前仍引用实际现有路径。
- 提供方承担自己表内文件及其机械引用，跨包消费者同步适配；B 独占共享仓储设施，E 独占 tests/shared、tests/integration、测试启动器发现和最终映射路径收尾。所有分工按可编译批次交接，不并发编辑同一文件。

## Risks / Trade-offs

- 本方案以整文件归位和少量必要门面替代扁平布局；每一个源文件都在去向表中，不根据文件大小再次临时设计拆分。
- 构造器与 Spring 引用必须随每批搬移一起适配。原名保留的辅助类无需重新命名；真正改名的实现类只保留一个 Bean，不做兼容转发。
- 每批在现有构建/业务测试中验证权限、锁与提交效果；检查项供 Agent 实际执行并勾选，不作为本轮已执行结果。未完成的 review 和任务保持未完成。
