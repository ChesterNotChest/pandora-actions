# Design

## Context

E：日志、报告、公共支持与最终接线。本设计落实现有 Service 门面与领域目录的分层要求；`XxxModule/` 是目录/Java 包，领域对应关系见下文，不创建同名 `XxxModule.java` 汇总实现类。

## Goals / Non-Goals

**Goals:** 将散落实现和辅助类归入其领域包；原文件优先整块搬入，只提取必要门面；明确本分工每一个现有文件的最终路径。

**Non-Goals:** 修改业务规则、接口载荷、权限矩阵、状态机、数据库和迁移，新增 CI 流程或规则；不按方法/动作增加文件，不增加接口套接口、基类、工厂或转发层。本轮只交付计划，review 按用户要求暂缓，任务及执行检查均未勾选。

## Decisions

### 1. 逐文件最终去向

路径均相对 `pandora_server/src/com/pandora/server/`。相同源/目标表示保留原文件；源/目标不同表示删除旧路径并在目标落位，不留兼容副本。公开嵌套类型随其原属类搬移；只有被提取门面的原公开嵌套类型留在门面，实施细节见后文。

| 现有文件 | 最终文件 | 处理范围 |
| --- | --- | --- |
| `services/AiConfigurationHealthIndicator.java` | `services/AIReportModule/AiConfigurationHealthIndicator.java` | 整文件搬入；只更新 package/import，不继续拆分 |
| `services/AiSchemas.java` | `services/AIReportModule/AiSchemas.java` | 整文件搬入；只更新 package/import，不继续拆分 |
| `services/ApiErrors.java` | `services/CommonModule/ApiErrors.java` | 整文件搬入；只更新 package/import，不继续拆分 |
| `services/ApiException.java` | `services/CommonModule/ApiException.java` | 整文件搬入；只更新 package/import，不继续拆分 |
| `services/AsyncReportGenerationService.java` | `services/AsyncReportGenerationService.java` | 保留现有 Service 门面及实现；只适配已搬移类型的引用，不另拆实现类 |
| `services/BusinessDate.java` | `services/CommonModule/BusinessDate.java` | 整文件搬入；只更新 package/import，不继续拆分 |
| `services/BusinessException.java` | `services/CommonModule/BusinessException.java` | 整文件搬入；只更新 package/import，不继续拆分 |
| `services/BusinessTime.java` | `services/CommonModule/BusinessTime.java` | 整文件搬入；只更新 package/import，不继续拆分 |
| `services/CurrentJournalReader.java` | `services/CurrentJournalService.java` | 整文件改名以保留原公开 Service 事务阶段；不增加实现层 |
| `services/DailyItemService.java` | `services/DailyItemService.java` | 保留现有 Service 门面及实现；只适配已搬移类型的引用，不另拆实现类 |
| `services/ErrorCode.java` | `services/CommonModule/ErrorCode.java` | 整文件搬入；只更新 package/import，不继续拆分 |
| `services/ExternalModelClient.java` | `services/AIReportModule/ExternalModelClient.java` | 整文件搬入；只更新 package/import，不继续拆分 |
| `services/GoalService.java` | `services/GoalService.java` | 保留现有 Service 门面及实现；只适配已搬移类型的引用，不另拆实现类 |
| `services/holiday/HolidayCalendarCoverage.java` | `services/holiday/HolidayCalendarCoverage.java` | 保留现有领域子包/配置，不拆分 |
| `services/holiday/HolidayCalendarDataException.java` | `services/holiday/HolidayCalendarDataException.java` | 保留现有领域子包/配置，不拆分 |
| `services/holiday/HolidayCalendarDay.java` | `services/holiday/HolidayCalendarDay.java` | 保留现有领域子包/配置，不拆分 |
| `services/holiday/HolidayCalendarDayType.java` | `services/holiday/HolidayCalendarDayType.java` | 保留现有领域子包/配置，不拆分 |
| `services/holiday/HolidayCalendarDegradation.java` | `services/holiday/HolidayCalendarDegradation.java` | 保留现有领域子包/配置，不拆分 |
| `services/holiday/HolidayCalendarDegradationRange.java` | `services/holiday/HolidayCalendarDegradationRange.java` | 保留现有领域子包/配置，不拆分 |
| `services/holiday/HolidayCalendarDegradationReason.java` | `services/holiday/HolidayCalendarDegradationReason.java` | 保留现有领域子包/配置，不拆分 |
| `services/holiday/HolidayCalendarEntry.java` | `services/holiday/HolidayCalendarEntry.java` | 保留现有领域子包/配置，不拆分 |
| `services/holiday/HolidayCalendarError.java` | `services/holiday/HolidayCalendarError.java` | 保留现有领域子包/配置，不拆分 |
| `services/holiday/HolidayCalendarErrorReason.java` | `services/holiday/HolidayCalendarErrorReason.java` | 保留现有领域子包/配置，不拆分 |
| `services/holiday/HolidayCalendarLookup.java` | `services/holiday/HolidayCalendarLookup.java` | 保留现有领域子包/配置，不拆分 |
| `services/holiday/HolidayCalendarMetadata.java` | `services/holiday/HolidayCalendarMetadata.java` | 保留现有领域子包/配置，不拆分 |
| `services/holiday/HolidayCalendarRangeResult.java` | `services/holiday/HolidayCalendarRangeResult.java` | 保留现有领域子包/配置，不拆分 |
| `services/holiday/HolidayCalendarRemoteSource.java` | `services/holiday/HolidayCalendarRemoteSource.java` | 保留现有领域子包/配置，不拆分 |
| `services/holiday/HolidayCalendarService.java` | `services/holiday/HolidayCalendarOperations.java` | 原实现整文件改名留在既有领域包；services/HolidayCalendarService.java 提供公开门面，见第3节 |
| `services/holiday/HolidayCalendarSnapshot.java` | `services/holiday/HolidayCalendarSnapshot.java` | 保留现有领域子包/配置，不拆分 |
| `services/holiday/HolidayCalendarSource.java` | `services/holiday/HolidayCalendarSource.java` | 保留现有领域子包/配置，不拆分 |
| `services/holiday/HolidayCalendarSourceData.java` | `services/holiday/HolidayCalendarSourceData.java` | 保留现有领域子包/配置，不拆分 |
| `services/holiday/HolidayCalendarSourceException.java` | `services/holiday/HolidayCalendarSourceException.java` | 保留现有领域子包/配置，不拆分 |
| `services/holiday/HolidayCalendarSourcePlan.java` | `services/holiday/HolidayCalendarSourcePlan.java` | 保留现有领域子包/配置，不拆分 |
| `services/holiday/HolidayCalendarStalenessPolicy.java` | `services/holiday/HolidayCalendarStalenessPolicy.java` | 保留现有领域子包/配置，不拆分 |
| `services/holiday/HolidayCalendarUnknownReason.java` | `services/holiday/HolidayCalendarUnknownReason.java` | 保留现有领域子包/配置，不拆分 |
| `services/holiday/HolidayCalendarValidationStatus.java` | `services/holiday/HolidayCalendarValidationStatus.java` | 保留现有领域子包/配置，不拆分 |
| `services/holiday/HolidayCnRemoteSource.java` | `services/holiday/HolidayCnRemoteSource.java` | 保留现有领域子包/配置，不拆分 |
| `services/holiday/HolidayHttpTransport.java` | `services/holiday/HolidayHttpTransport.java` | 保留现有领域子包/配置，不拆分 |
| `services/holiday/HolidaySourceSupport.java` | `services/holiday/HolidaySourceSupport.java` | 保留现有领域子包/配置，不拆分 |
| `services/holiday/HolidaySourceYears.java` | `services/holiday/HolidaySourceYears.java` | 保留现有领域子包/配置，不拆分 |
| `services/holiday/JdkHolidayHttpTransport.java` | `services/holiday/JdkHolidayHttpTransport.java` | 保留现有领域子包/配置，不拆分 |
| `services/holiday/LocalHolidaySnapshotSource.java` | `services/holiday/LocalHolidaySnapshotSource.java` | 保留现有领域子包/配置，不拆分 |
| `services/holiday/package-info.java` | `services/holiday/package-info.java` | 保留现有领域子包/配置，不拆分 |
| `services/HolidayCalendarConfig.java` | `services/holiday/HolidayCalendarConfig.java` | 整文件搬入既有节假日领域包，保留原 Bean 和配置，不拆分 |
| `services/HolidayCalendarFallbackConfig.java` | `services/holiday/HolidayCalendarFallbackConfig.java` | 整文件搬入既有节假日领域包，保留原 Bean 和配置，不拆分 |
| `services/HolidayCalendarRefreshJob.java` | `services/holiday/HolidayCalendarRefreshJob.java` | 整文件搬入既有节假日领域包，保留原 Bean 和配置，不拆分 |
| `services/HolidayRemoteSourceConfig.java` | `services/holiday/HolidayRemoteSourceConfig.java` | 整文件搬入既有节假日领域包，保留原 Bean 和配置，不拆分 |
| `services/HolidaySnapshotSourceConfig.java` | `services/holiday/HolidaySnapshotSourceConfig.java` | 整文件搬入既有节假日领域包，保留原 Bean 和配置，不拆分 |
| `services/InsightRetryService.java` | `services/InsightRetryService.java` | 保留现有 Service 门面及实现；只适配已搬移类型的引用，不另拆实现类 |
| `services/InsightService.java` | `services/AIReportModule/InsightOperations.java` | 原实现整块搬入并改类/构造器名为 InsightOperations；services/InsightService.java 留公开门面和事务 |
| `services/JournalAccess.java` | `services/JournalModule/JournalAccess.java` | 整文件搬入；只更新 package/import，不继续拆分 |
| `services/JournalReader.java` | `services/JournalModule/JournalReader.java` | 整文件搬入；只更新 package/import，不继续拆分；公开事务迁至下文指定门面 |
| `services/JournalService.java` | `services/JournalService.java` | 保留现有 Service 门面及实现；只适配已搬移类型的引用，不另拆实现类 |
| `services/JournalWriter.java` | `services/JournalModule/JournalWriter.java` | 整文件搬入；只更新 package/import，不继续拆分；公开事务迁至下文指定门面 |
| `services/package-info.java` | `services/package-info.java` | 保留根包说明；E 最后更新其中领域包路径 |
| `services/Paging.java` | `services/CommonModule/Paging.java` | 整文件搬入；只更新 package/import，不继续拆分 |
| `services/ReportAttemptLog.java` | `services/ReportAttemptService.java` | 整文件改名以保留原公开 Service 事务阶段；不增加实现层 |
| `services/ReportGenerationExecutorConfig.java` | `services/AIReportModule/ReportGenerationExecutorConfig.java` | 整文件搬入；只更新 package/import，不继续拆分 |
| `services/ReportJournalContext.java` | `services/AIReportModule/ReportJournalContext.java` | 整文件搬入；只更新 package/import，不继续拆分 |
| `services/ServerClock.java` | `services/CommonModule/ServerClock.java` | 整文件搬入；只更新 package/import，不继续拆分 |
| `ports/JournalReportPort.java` | `services/AIReportModule/JournalReportPort.java` | 接口及嵌套类型整体搬入领域包；签名语义不变，不合并接口 |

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

### 3. E 的门面、事务与额外文件

| 原内容 | 最终落点 | 精确处理 |
| --- | --- | --- |
| JournalReader、JournalWriter | 两个原文件分别整体搬到 `services/JournalModule/` | 保留既有读/写分工，不合并、不新增 JournalOperations 或逐步骤类；Reader 改普通 Component，原只读事务由 JournalService 的对应方法持有，Writer 原独立写事务移下行入口。 |
| JournalController 直接读取 | `services/JournalService.java` 公开读取方法 | 增加与原 Reader 一致的 get/page/recent/greenWall/subordinates 两重载和 readOnly，直接调用 JournalModule.JournalReader；controller 移除 Reader 注入，只进 JournalService。 |
| JournalWriter 原三个公开写事务 | 新增 `services/JournalWriteService.java` | 只有 save 两重载、rewrite 三个入口，原 REQUIRES_NEW/READ_COMMITTED 不变，代理调用 JournalModule.JournalWriter；controller 不直接使用它。 |
| InsightService 实现 | `services/AIReportModule/InsightOperations.java` | 两个 generate、read、提示词/模型校验、报告写入与回调整块搬入，原 generate 事务留 InsightService；read 仍不包持连接的大外层事务。 |
| ReportAttemptLog | 整文件改名 `services/ReportAttemptService.java` | 所有构造配置、租约计算、begin/beginRetry/record/canRetry/last、内嵌 Ticket 和 REQUIRES_NEW 原样保留，不新增 Attempt 实现类。 |
| CurrentJournalReader | 整文件改名 `services/CurrentJournalService.java` | current(creatorId,date) 与只读事务保持；只用于原重试/canRetry 窄读取，CAS 仍调用原 AIReportRepository.writeIfSourceCurrent，不扩展通用读取。 |
| holiday/HolidayCalendarService | 实现整体改名 `services/holiday/HolidayCalendarOperations.java`，根部新增 `services/HolidayCalendarService.java` 门面 | 原快照字段、刷新同步锁、构造时基线加载、查询及诊断算法全部保留在同一个实现文件；门面提供原 refresh 两重载、lookup 两重载、range 两重载、rangeWithDiagnostics 两重载、metadata、lastError，DEFAULT_MAX_AGE 引用同一常量，不新增事务。 |

- `JournalService.save/rewrite → 代理 JournalWriteService → JournalModule.JournalWriter → 原文提交 → AIReportModule.JournalReportPort.submit`。JournalService 保存后投递编排不包一个大写事务；队列/模型失败不能回滚原文。
- AIReportController → InsightService → AIReportModule.InsightOperations；AsyncReportGenerationService 的 worker 仍进入 InsightService.generate 这个实际生成事务入口，不在无事务 worker 直接调用实现。
- InsightRetryService 改用 InsightOperations.read，ReportAttemptService/Ticket 及 CurrentJournalService 的引用同时更新；它们的独立提交和连接使用方式保持。
- AIReportModule.ReportJournalContext 的 TaskService 依赖改 TaskModule.TaskOperations；任务上下文的权限、普通 getter 范围及证据规则不改。CommonModule 中公共类型整文件归位，不增加工具抽象层。
- GoalService/DailyItemService 原位保留简单实现。已有 holiday 领域包不再按动作拆分，散落根部的 Holiday 配置/刷新类直接搬进该包。HolidayCalendarConfig 原 Bean 工厂只改为构建 HolidayCalendarOperations，仍按原 plan/source 优先级与全部原构造重载完成初始化，Bean 名改为 holidayCalendarOperations；根部 HolidayCalendarService 作为唯一同名门面 Bean 注入它。HolidayCalendarController 改调根部门面，包内 RefreshJob 直接调用同一 Operations 实例；刷新与查询共享原快照及锁，不生成第二份状态。原配置属性和其他 Bean 保留。
- A–D 完成各自文件与必要引用迁移后，E 串行处理全仓残余 import、构造器、Bean、Mock、Qualifier、Javadoc 与根 package-info；只接线，不重写他人业务。
- 仓储所有权：A 独占 UserRepository；B 独占 PersistenceContextRepository/SchemaFactsRepository；C 独占 TaskVersionRepository、TaskUserRepository 和 JournalRepository 本次窄增量；E 只消费已确定的签名。
- ports/adapters 的全部 Java 文件已分别分配，E 最后移除空旧目录，不留旧包别名或默认空实现。既有结构检查中把 Module 当单个类的读取方式随本次含义澄清修正，不增加新检查器或新规则。

## Risks / Trade-offs

- 本方案以整文件归位和少量必要门面替代扁平布局；每一个源文件都在去向表中，不根据文件大小再次临时设计拆分。
- 构造器与 Spring 引用必须随每批搬移一起适配。原名保留的辅助类无需重新命名；真正改名的实现类只保留一个 Bean，不做兼容转发。
- 每批在现有构建/业务测试中验证权限、锁与提交效果；检查项供 Agent 实际执行并勾选，不作为本轮已执行结果。未完成的 review 和任务保持未完成。
