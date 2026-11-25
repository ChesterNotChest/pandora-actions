# Design

## Context

C：任务、关联、版本和标签。本设计落实现有 Service 门面与领域目录的分层要求；`XxxModule/` 是目录/Java 包，领域对应关系见下文，不创建同名 `XxxModule.java` 汇总实现类。

## Goals / Non-Goals

**Goals:** 将散落实现和辅助类归入其领域包；原文件优先整块搬入，只提取必要门面；明确本分工每一个现有文件的最终路径。

**Non-Goals:** 修改业务规则、接口载荷、权限矩阵、状态机、数据库和迁移，新增 CI 流程或规则；不按方法/动作增加文件，不增加接口套接口、基类、工厂或转发层。本轮只交付计划，review 按用户要求暂缓，任务及执行检查均未勾选。

## Decisions

### 1. 逐文件最终去向

路径均相对 `pandora_server/src/com/pandora/server/`。相同源/目标表示保留原文件；源/目标不同表示删除旧路径并在目标落位，不留兼容副本。公开嵌套类型随其原属类搬移；只有被提取门面的原公开嵌套类型留在门面，实施细节见后文。

| 现有文件 | 最终文件 | 处理范围 |
| --- | --- | --- |
| `services/PersonCalendarService.java` | `services/PersonCalendarService.java` | 保留现有 Service 门面及实现；只适配已搬移类型的引用，不另拆实现类 |
| `services/TagProjection.java` | `services/TagModule/TagProjection.java` | 整文件搬入；只更新 package/import，不继续拆分 |
| `services/TagService.java` | `services/TagService.java` | 保留现有 Service 门面及实现；只适配已搬移类型的引用，不另拆实现类 |
| `services/TargetAccess.java` | `services/TagModule/TargetAccess.java` | 整文件归位；原日志 load/locked 交 JournalRepository，授权和窗口判断保留 |
| `services/TaskActorFacts.java` | `services/TaskModule/TaskActorFacts.java` | 整文件搬入；只更新 package/import，不继续拆分 |
| `services/TaskHistoryService.java` | `services/TaskHistoryModule/TaskHistoryOperations.java` | 原实现整块搬入并改类/构造器名为 TaskHistoryOperations；services/TaskHistoryService.java 留公开门面和事务 |
| `services/TaskKeywordMatcher.java` | `services/TaskModule/TaskKeywordMatcher.java` | 整文件搬入；只更新 package/import，不继续拆分 |
| `services/TaskOrganizationFacts.java` | `services/TaskModule/TaskOrganizationFacts.java` | 整文件搬入；只更新 package/import，不继续拆分 |
| `services/TaskPermission.java` | `services/TaskModule/TaskPermission.java` | 整文件搬入；只更新 package/import，不继续拆分 |
| `services/TaskPinService.java` | `services/TaskPinService.java` | 保留现有 Service 门面及实现；只适配已搬移类型的引用，不另拆实现类 |
| `services/TaskResponsibleSuccession.java` | `services/TaskModule/TaskResponsibleSuccession.java` | 整文件搬入；只更新 package/import，不继续拆分 |
| `services/TaskResponsibleSuccessionService.java` | `services/TaskResponsibleSuccessionService.java` | 保留现有 Service 门面及实现；只适配已搬移类型的引用，不另拆实现类 |
| `services/TaskRestoreContext.java` | `services/TaskHistoryModule/TaskRestoreContext.java` | 整文件搬入；只更新 package/import，不继续拆分 |
| `services/TaskReviewerResolver.java` | `services/TaskModule/TaskReviewerResolver.java` | 整文件搬入；只更新 package/import，不继续拆分 |
| `services/TaskReviewReopener.java` | `services/TaskModule/TaskReviewReopener.java` | 整文件搬入；只更新 package/import，不继续拆分 |
| `services/TaskService.java` | `services/TaskModule/TaskOperations.java` | 原实现整块搬入并改类/构造器名为 TaskOperations；services/TaskService.java 留公开门面和事务 |
| `services/TaskTimes.java` | `services/TaskModule/TaskTimes.java` | 整文件搬入；只更新 package/import，不继续拆分 |
| `services/TaskTopOrderCleaner.java` | `services/TaskTopOrderService.java` | 整文件改名以保留原公开 Service 事务阶段；不增加实现层 |
| `services/TaskUserService.java` | `services/TaskUserModule/TaskUserOperations.java` | 原实现整块搬入并改类/构造器名为 TaskUserOperations；services/TaskUserService.java 留公开门面和事务 |
| `services/TaskVersionRecorder.java` | `services/TaskHistoryModule/TaskVersionRecorder.java` | 整文件归位；快照取数和持久化操作移至第3节仓储，组装/摘要/版本决定保留 |
| `services/TaskWriteDepartmentLock.java` | `services/TaskModule/TaskWriteDepartmentLock.java` | 整文件搬入；只更新 package/import，不继续拆分 |
| `adapters/TaskOrganizationJdbcAdapter.java` | `repositories/TaskOrganizationJdbcAdapter.java` | 整文件搬入指定层；原查询、过滤、锁及异常行为保持 |

### 2. 固定执行方式

- `services/UserModule/`、`OrganizationModule/`、`PermissionModule/`、`TaskModule/`、`TaskUserModule/`、`TaskHistoryModule/`、`TagModule/`、`NotificationModule/`、`AuditLogModule/`、`JournalModule/`、`AIReportModule/` 是领域目录。`CommonModule/` 收纳公共基础类型。已有 `services/holiday/` 是节假日领域包，复用它，不另建同义目录。
- Java package 精确跟随表中目录，例如 `com.pandora.server.services.UserModule`。不得将这些目录再替换成同名 `.java` 汇总类，也不得另加一个集中转发全部能力的对象。
- 整文件搬入保留原字段、常量、方法、算法、校验次序、锁序、审计、异常及回调。表中明确整块改名为 Operations 的大类，只做类名/构造器/自身类型引用同步，原辅助方法一起搬，不拆成逐方法、逐动作的处理器。
- Operations 改名只用于区分门面与原实现，一个原大类只对应一个实现文件，按新类名注册唯一 Bean，不在其内再设计新层次。
- 原 Service 门面保留原业务公开方法及全部重载、HTTP 使用的类型和有效事务属性。实现类原 `@Service` 改 `@Component`，不再持开启事务的注解；门面经注入的实际实现对象执行业务。原类级事务逐方法落到门面。原公开嵌套 record/enum 留在门面，实现显式引用；内部 record 留在实现内，不额外拆 DTO 文件。
- controller 仍只进入 Service；跨域调用注入表中领域包内实际提供方法的类。领域目录本身不作为 Bean 注入。原未拆分的简单 Service 兼作实现，调用它不再增加转发层。
- 每个搬移项同步其全仓 Java 引用：package/import、全限定类型、构造器、方法引用、显式 Bean/Mock 注册、Qualifier 和 Javadoc。现有脚本/构建文件中的确切源路径常量也只替换为本表目标，不扩展检查规则。原简单类型名未变的 Bean 保持原名称；改名的实现只有一个新生产 Bean，消费者按具体类型更新，不添加旧名别名或兼容副本。
- 提供方负责本表文件及其机械引用迁移；消费者负责自己领域的调用对象/事务接线，同批核对并形成可编译提交。修改到其他分工文件时只做已列出的包路径、类型或构造器适配，不改其业务逻辑；禁止多人同时修改同一文件。
- 跨包后只提升确实被其他领域使用的既有类型/方法的 Java 可见性，不复制方法解决访问错误，不新开 HTTP 入口。当前公开业务签名、权限、错误优先级及持久化效果保持；构造器与 package/import 随接线调整。
- 本轮不编写实现，不勾选任何实施/执行检查，不伪造 review。实施时使用现有编译和业务测试，不增加 SPEC 校验器、架构扫描器、新 CI 或仅断言命名/文档的测试。

### 3. C 的门面、事务与额外文件

| 原内容 | 最终落点 | 精确处理 |
| --- | --- | --- |
| TaskService 实现 | `services/TaskModule/TaskOperations.java` | create、所有 list 重载、archived/detail/archivedDetail、replaceAssignees、两个 review、edit/resubmit/terminate/completionRate 和全部私有辅助整块搬入；原只读/READ_COMMITTED 事务留 TaskService。 |
| TaskUserService 实现 | `services/TaskUserModule/TaskUserOperations.java` | 关联/初始关联/用户锁/关联查询/首页/候选池/个人十大及排序实现一起搬；AssigneeReplacement 与已有常量可见性留原门面，不另拆数据类型。 |
| TaskHistoryService 实现 | `services/TaskHistoryModule/TaskHistoryOperations.java` | 普通/归档列表、版本/详情和 restore 一起搬；原管理员复核、CAS、审计和一次重审/版本流程保留，事务留 TaskHistoryService。 |
| TaskVersionRecorder 原快照 SQL/JPQL | 扩展既有 `repositories/TaskVersionRepository.java` | 固定新增 snapshotAssigneeIds(taskId,lock)、snapshotTagIds(taskId,lock)、snapshotPersonNames(ids)、snapshotTags(ids)，保留过滤、排序和行锁；组装、编码、摘要与差异文字留 TaskHistoryModule/TaskVersionRecorder。 |
| TaskHistoryOperations 两次全部关联端点 SQL | 复用 `TaskUserRepository.findUserIdsByTaskId` | 保留锁前收集及锁后覆盖复查两次读取，包含已失效关系，不改成有效关联集合。 |
| 历史人员有效性计数 SQL | `TaskVersionRepository.enabledHistoricalPersonExists(id)` | 原 ENABLED 条件不变；失效名单、错误信息和拒绝仍由恢复实现决定。 |
| 原 em.clear/flush | 调 B 的 PersistenceContextRepository | 保留锁前清缓存→写锁→重判状态/负责人→flush→快照/CAS 顺序；全天历史原时刻恢复后的 flush 也保留。 |
| TagModule/TargetAccess 原日志 load/locked | 扩展既有 `repositories/JournalRepository.java` | 固定新增 findForTargetAccess(id,lock)，整体搬入 em.find 或锁定→detach→再锁读；TargetAccess 保留权限、任务普通 getter 和日志 24 小时窗口。E 不并行改此仓储。 |

- Task/TaskUser/AdminTaskArchive 控制器继续进入原 TaskService/TaskUserService，TaskHistoryController 进入 TaskHistoryService；Tag/Pin/People 控制器保留未拆分 Service。
- TaskOperations 改依赖 TaskUserModule.TaskUserOperations；TaskHistoryOperations 改依赖 TaskOperations/TaskUserOperations，TagService 保持未拆分实现。
- TaskOperations、TaskUserOperations、TaskModule.TaskReviewReopener 调 D 的 NotificationModule.NotificationOperations；原写事务已存在，直接调用实现。E 的 AIReportModule.ReportJournalContext 改用 TaskOperations。
- TaskResponsibleSuccessionService 保留唯一原实现和公开事务，不新增顺延 Operations；D 通过 TaskModule.TaskResponsibleSuccession 接口使用它。TaskPinService/PersonCalendarService/TagService 均不再机械拆分。
- TaskTopOrderCleaner 仅整文件改名为根部 TaskTopOrderService；B 的调用同批更新，MANDATORY 及仅清 display_order 的行为保持。
- 普通/归档 getter 隔离、已完成冻结、固定部门、单一负责人、动态审核、自审、日志标签 24 小时、CAS、一次版本/审核及失败原子回滚全部保持。

## Risks / Trade-offs

- 本方案以整文件归位和少量必要门面替代扁平布局；每一个源文件都在去向表中，不根据文件大小再次临时设计拆分。
- 构造器与 Spring 引用必须随每批搬移一起适配。原名保留的辅助类无需重新命名；真正改名的实现类只保留一个 Bean，不做兼容转发。
- 每批在现有构建/业务测试中验证权限、锁与提交效果；检查项供 Agent 实际执行并勾选，不作为本轮已执行结果。未完成的 review 和任务保持未完成。
