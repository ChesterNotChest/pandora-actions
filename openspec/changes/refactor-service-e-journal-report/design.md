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
| `services/ApiErrors.java` | `services/shared/ApiErrors.java` | 整文件搬入；只更新 package/import，不继续拆分 |
| `services/ApiException.java` | `services/shared/ApiException.java` | 整文件搬入；只更新 package/import，不继续拆分 |
| `services/AsyncReportGenerationService.java` | `services/AsyncReportGenerationService.java` | 保留现有 Service 门面及实现；只适配已搬移类型的引用，不另拆实现类 |
| `services/BusinessDate.java` | `services/shared/BusinessDate.java` | 整文件搬入；只更新 package/import，不继续拆分 |
| `services/BusinessException.java` | `services/shared/BusinessException.java` | 整文件搬入；只更新 package/import，不继续拆分 |
| `services/BusinessTime.java` | `services/shared/BusinessTime.java` | 整文件搬入；只更新 package/import，不继续拆分 |
| `services/CurrentJournalReader.java` | `services/CurrentJournalService.java` | 整文件改名以保留原公开 Service 事务阶段；不增加实现层 |
| `services/DailyItemService.java` | `services/DailyItemService.java` | 保留现有 Service 门面及实现；只适配已搬移类型的引用，不另拆实现类 |
| `services/ErrorCode.java` | `services/shared/ErrorCode.java` | 整文件搬入；只更新 package/import，不继续拆分 |
| `services/ExternalModelClient.java` | `services/AIReportModule/ExternalModelClient.java` | 整文件搬入；只更新 package/import，不继续拆分 |
| `services/GoalService.java` | `services/GoalService.java` | 保留现有 Service 门面及实现；只适配已搬移类型的引用，不另拆实现类 |
| `services/holiday/HolidayCalendarCoverage.java` | `services/HolidayCalendarModule/HolidayCalendarCoverage.java` | 整文件迁入 HolidayCalendarModule，更新 package/import，不拆分 |
| `services/holiday/HolidayCalendarDataException.java` | `services/HolidayCalendarModule/HolidayCalendarDataException.java` | 整文件迁入 HolidayCalendarModule，更新 package/import，不拆分 |
| `services/holiday/HolidayCalendarDay.java` | `services/HolidayCalendarModule/HolidayCalendarDay.java` | 整文件迁入 HolidayCalendarModule，更新 package/import，不拆分 |
| `services/holiday/HolidayCalendarDayType.java` | `services/HolidayCalendarModule/HolidayCalendarDayType.java` | 整文件迁入 HolidayCalendarModule，更新 package/import，不拆分 |
| `services/holiday/HolidayCalendarDegradation.java` | `services/HolidayCalendarModule/HolidayCalendarDegradation.java` | 整文件迁入 HolidayCalendarModule，更新 package/import，不拆分 |
| `services/holiday/HolidayCalendarDegradationRange.java` | `services/HolidayCalendarModule/HolidayCalendarDegradationRange.java` | 整文件迁入 HolidayCalendarModule，更新 package/import，不拆分 |
| `services/holiday/HolidayCalendarDegradationReason.java` | `services/HolidayCalendarModule/HolidayCalendarDegradationReason.java` | 整文件迁入 HolidayCalendarModule，更新 package/import，不拆分 |
| `services/holiday/HolidayCalendarEntry.java` | `services/HolidayCalendarModule/HolidayCalendarEntry.java` | 整文件迁入 HolidayCalendarModule，更新 package/import，不拆分 |
| `services/holiday/HolidayCalendarError.java` | `services/HolidayCalendarModule/HolidayCalendarError.java` | 整文件迁入 HolidayCalendarModule，更新 package/import，不拆分 |
| `services/holiday/HolidayCalendarErrorReason.java` | `services/HolidayCalendarModule/HolidayCalendarErrorReason.java` | 整文件迁入 HolidayCalendarModule，更新 package/import，不拆分 |
| `services/holiday/HolidayCalendarLookup.java` | `services/HolidayCalendarModule/HolidayCalendarLookup.java` | 整文件迁入 HolidayCalendarModule，更新 package/import，不拆分 |
| `services/holiday/HolidayCalendarMetadata.java` | `services/HolidayCalendarModule/HolidayCalendarMetadata.java` | 整文件迁入 HolidayCalendarModule，更新 package/import，不拆分 |
| `services/holiday/HolidayCalendarRangeResult.java` | `services/HolidayCalendarModule/HolidayCalendarRangeResult.java` | 整文件迁入 HolidayCalendarModule，更新 package/import，不拆分 |
| `services/holiday/HolidayCalendarRemoteSource.java` | `services/HolidayCalendarModule/HolidayCalendarRemoteSource.java` | 整文件迁入 HolidayCalendarModule，更新 package/import，不拆分 |
| `services/holiday/HolidayCalendarService.java` | `services/HolidayCalendarModule/HolidayCalendarOperations.java` | 原实现整文件改名迁入 HolidayCalendarModule；services/HolidayCalendarService.java 提供公开门面，见第3节 |
| `services/holiday/HolidayCalendarSnapshot.java` | `services/HolidayCalendarModule/HolidayCalendarSnapshot.java` | 整文件迁入 HolidayCalendarModule，更新 package/import，不拆分 |
| `services/holiday/HolidayCalendarSource.java` | `services/HolidayCalendarModule/HolidayCalendarSource.java` | 整文件迁入 HolidayCalendarModule，更新 package/import，不拆分 |
| `services/holiday/HolidayCalendarSourceData.java` | `services/HolidayCalendarModule/HolidayCalendarSourceData.java` | 整文件迁入 HolidayCalendarModule，更新 package/import，不拆分 |
| `services/holiday/HolidayCalendarSourceException.java` | `services/HolidayCalendarModule/HolidayCalendarSourceException.java` | 整文件迁入 HolidayCalendarModule，更新 package/import，不拆分 |
| `services/holiday/HolidayCalendarSourcePlan.java` | `services/HolidayCalendarModule/HolidayCalendarSourcePlan.java` | 整文件迁入 HolidayCalendarModule，更新 package/import，不拆分 |
| `services/holiday/HolidayCalendarStalenessPolicy.java` | `services/HolidayCalendarModule/HolidayCalendarStalenessPolicy.java` | 整文件迁入 HolidayCalendarModule，更新 package/import，不拆分 |
| `services/holiday/HolidayCalendarUnknownReason.java` | `services/HolidayCalendarModule/HolidayCalendarUnknownReason.java` | 整文件迁入 HolidayCalendarModule，更新 package/import，不拆分 |
| `services/holiday/HolidayCalendarValidationStatus.java` | `services/HolidayCalendarModule/HolidayCalendarValidationStatus.java` | 整文件迁入 HolidayCalendarModule，更新 package/import，不拆分 |
| `services/holiday/HolidayCnRemoteSource.java` | `services/HolidayCalendarModule/HolidayCnRemoteSource.java` | 整文件迁入 HolidayCalendarModule，更新 package/import，不拆分 |
| `services/holiday/HolidayHttpTransport.java` | `services/HolidayCalendarModule/HolidayHttpTransport.java` | 整文件迁入 HolidayCalendarModule，更新 package/import，不拆分 |
| `services/holiday/HolidaySourceSupport.java` | `services/HolidayCalendarModule/HolidaySourceSupport.java` | 整文件迁入 HolidayCalendarModule，更新 package/import，不拆分 |
| `services/holiday/HolidaySourceYears.java` | `services/HolidayCalendarModule/HolidaySourceYears.java` | 整文件迁入 HolidayCalendarModule，更新 package/import，不拆分 |
| `services/holiday/JdkHolidayHttpTransport.java` | `services/HolidayCalendarModule/JdkHolidayHttpTransport.java` | 整文件迁入 HolidayCalendarModule，更新 package/import，不拆分 |
| `services/holiday/LocalHolidaySnapshotSource.java` | `services/HolidayCalendarModule/LocalHolidaySnapshotSource.java` | 整文件迁入 HolidayCalendarModule，更新 package/import，不拆分 |
| `services/holiday/package-info.java` | `services/HolidayCalendarModule/package-info.java` | 整文件迁入 HolidayCalendarModule，更新 package/import，不拆分 |
| `services/HolidayCalendarConfig.java` | `services/HolidayCalendarModule/HolidayCalendarConfig.java` | 整文件搬入 HolidayCalendarModule，保留原 Bean 和配置，不拆分 |
| `services/HolidayCalendarFallbackConfig.java` | `services/HolidayCalendarModule/HolidayCalendarFallbackConfig.java` | 整文件搬入 HolidayCalendarModule，保留原 Bean 和配置，不拆分 |
| `services/HolidayCalendarRefreshJob.java` | `services/HolidayCalendarModule/HolidayCalendarRefreshJob.java` | 整文件搬入 HolidayCalendarModule，保留原 Bean 和配置，不拆分 |
| `services/HolidayRemoteSourceConfig.java` | `services/HolidayCalendarModule/HolidayRemoteSourceConfig.java` | 整文件搬入 HolidayCalendarModule，保留原 Bean 和配置，不拆分 |
| `services/HolidaySnapshotSourceConfig.java` | `services/HolidayCalendarModule/HolidaySnapshotSourceConfig.java` | 整文件搬入 HolidayCalendarModule，保留原 Bean 和配置，不拆分 |
| `services/InsightRetryService.java` | `services/InsightRetryService.java` | 保留现有 Service 门面及实现；只适配已搬移类型的引用，不另拆实现类 |
| `services/InsightService.java` | `services/AIReportModule/InsightOperations.java` | 原实现整块搬入并改类/构造器名为 InsightOperations；services/InsightService.java 留公开门面和事务 |
| `services/JournalAccess.java` | `services/JournalModule/JournalAccess.java` | 整文件搬入；只更新 package/import，不继续拆分 |
| `services/JournalReader.java` | `services/JournalModule/JournalReader.java` | 整文件搬入；只更新 package/import，不继续拆分；公开事务迁至下文指定门面 |
| `services/JournalService.java` | `services/JournalService.java` | 保留现有 Service 门面及实现；只适配已搬移类型的引用，不另拆实现类 |
| `services/JournalWriter.java` | `services/JournalModule/JournalWriter.java` | 整文件搬入；只更新 package/import，不继续拆分；公开事务迁至下文指定门面 |
| `services/package-info.java` | `services/package-info.java` | 保留根包说明；E 最后更新其中领域包路径 |
| `services/Paging.java` | `services/shared/Paging.java` | 整文件搬入；只更新 package/import，不继续拆分 |
| `services/ReportAttemptLog.java` | `services/ReportAttemptService.java` | 整文件改名以保留原公开 Service 事务阶段；不增加实现层 |
| `services/ReportGenerationExecutorConfig.java` | `services/AIReportModule/ReportGenerationExecutorConfig.java` | 整文件搬入；只更新 package/import，不继续拆分 |
| `services/ReportJournalContext.java` | `services/AIReportModule/ReportJournalContext.java` | 整文件搬入；只更新 package/import，不继续拆分 |
| `services/ServerClock.java` | `services/shared/ServerClock.java` | 整文件搬入；只更新 package/import，不继续拆分 |
| `ports/JournalReportPort.java` | `services/AIReportModule/JournalReportPort.java` | 接口及嵌套类型整体搬入领域包；签名语义不变，不合并接口 |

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

### 3. E 的门面、事务与额外文件

| 原内容 | 最终落点 | 精确处理 |
| --- | --- | --- |
| JournalReader、JournalWriter | 两个原文件分别整体搬到 `services/JournalModule/` | 保留既有读/写分工，不合并、不新增 JournalOperations 或逐步骤类；Reader 改普通 Component，原只读事务由 JournalService 的对应方法持有，Writer 原独立写事务移下行入口。 |
| JournalController 直接读取 | `services/JournalService.java` 公开读取方法 | 增加与原 Reader 一致的 get/page/recent/greenWall/subordinates 两重载和 readOnly，直接调用 JournalModule.JournalReader；controller 移除 Reader 注入，只进 JournalService。 |
| JournalWriter 原三个公开写事务 | 新增 `services/JournalWriteService.java` | 只有 save 两重载、rewrite 三个入口，原 REQUIRES_NEW/READ_COMMITTED 不变，代理调用 JournalModule.JournalWriter；controller 不直接使用它。 |
| InsightService 实现 | `services/AIReportModule/InsightOperations.java` | 两个 generate、read、提示词/模型校验、报告写入与回调整块搬入，原 generate 事务留 InsightService；read 仍不包持连接的大外层事务。 |
| ReportAttemptLog | 整文件改名 `services/ReportAttemptService.java` | 所有构造配置、租约计算、begin/beginRetry/record/canRetry/last、内嵌 Ticket 和 REQUIRES_NEW 原样保留，不新增 Attempt 实现类。 |
| CurrentJournalReader | 整文件改名 `services/CurrentJournalService.java` | current(creatorId,date) 与只读事务保持；只用于原重试/canRetry 窄读取，CAS 仍调用原 AIReportRepository.writeIfSourceCurrent，不扩展通用读取。 |
| holiday/HolidayCalendarService | 实现整体改名迁入 `services/HolidayCalendarModule/HolidayCalendarOperations.java`，根部新增 `services/HolidayCalendarService.java` 门面 | 原快照字段、刷新同步锁、构造时基线加载、查询及诊断算法全部保留在同一个实现文件；门面提供原 refresh 两重载、lookup 两重载、range 两重载、rangeWithDiagnostics 两重载、metadata、lastError，DEFAULT_MAX_AGE 引用同一常量，不新增事务。 |

- `JournalService.save/rewrite → 代理 JournalWriteService → JournalModule.JournalWriter → 原文提交 → AIReportModule.JournalReportPort.submit`。JournalService 保存后投递编排不包一个大写事务；队列/模型失败不能回滚原文。
- AIReportController → InsightService → AIReportModule.InsightOperations；AsyncReportGenerationService 的 worker 仍进入 InsightService.generate 这个实际生成事务入口，不在无事务 worker 直接调用实现。
- InsightRetryService 改用 InsightOperations.read，ReportAttemptService/Ticket 及 CurrentJournalService 的引用同时更新；它们的独立提交和连接使用方式保持。
- AIReportModule.ReportJournalContext 的 TaskService 依赖改 TaskModule.TaskOperations；任务上下文的权限、普通 getter 范围及证据规则不改。shared 中公共类型整文件归位，不增加工具抽象层。
- GoalService/DailyItemService 原位保留简单实现。既有 holiday 包整体迁为 HolidayCalendarModule，散落根部的 Holiday 配置/刷新类也搬进该包。统一使用 com.pandora.server.services.HolidayCalendarModule，所有生产、测试及配置引用同步更新，旧 holiday 包清空后删除；不按动作继续拆文件。HolidayCalendarConfig 原 Bean 工厂只改为构建 HolidayCalendarOperations，仍按原 plan/source 优先级与全部原构造重载完成初始化，Bean 名改为 holidayCalendarOperations；根部 HolidayCalendarService 作为唯一同名门面 Bean 注入它。HolidayCalendarController 改调根部门面，包内 RefreshJob 直接调用同一 Operations 实例；刷新与查询共享原快照及锁，不生成第二份状态。原配置属性和其他 Bean 保留。
- A–D 完成各自文件与必要引用迁移后，E 串行处理全仓残余 import、构造器、Bean、Mock、Qualifier、Javadoc 与根 package-info；只接线，不重写他人业务。
- 仓储所有权：A 独占 UserRepository；B 独占 PersistenceContextRepository/SchemaFactsRepository；C 独占 TaskVersionRepository、TaskUserRepository 和 JournalRepository 本次窄增量；E 只消费已确定的签名。
- ports/adapters 的全部 Java 文件已分别分配，E 最后移除空旧目录，不留旧包别名或默认空实现。既有结构检查中把 Module 当单个类的读取方式随本次含义澄清修正，不增加新检查器或新规则。


### 4. 仓储与测试逐文件迁移

路径相对 `pandora_server/src/com/pandora/server/`，本表为唯一文件归属；不按目录名猜测或另行拆文件。

#### 仓储

| 现有文件 | 最终文件 | 唯一业务规格或公共职责 |
| --- | --- | --- |
| `repositories/AIReportAttemptRepository.java` | `repositories/AIReportRepository/AIReportAttemptRepository.java` | backend--ai-report |
| `repositories/AIReportRepository.java` | `repositories/AIReportRepository/AIReportRepository.java` | backend--ai-report |
| `repositories/DailyItemRepository.java` | `repositories/DailyItemRepository/DailyItemRepository.java` | backend--daily-item |
| `repositories/GoalHomeRepository.java` | `repositories/GoalRepository/GoalHomeRepository.java` | backend--goal |
| `repositories/GoalHomeSlotRepository.java` | `repositories/GoalRepository/GoalHomeSlotRepository.java` | backend--goal |
| `repositories/GoalRepository.java` | `repositories/GoalRepository/GoalRepository.java` | backend--goal |
| `repositories/package-info.java` | `repositories/package-info.java` | 包说明，保留原位 |

#### 测试与测试辅助

| 现有文件 | 最终文件 | 唯一主归属或公共职责 |
| --- | --- | --- |
| `tests/AdminWebConfigTest.java` | `tests/shared/AdminWebConfigTest.java` | 公共测试设施或标准规格 |
| `tests/AiConfigurationHealthIndicatorTest.java` | `tests/AIReportTest/AiConfigurationHealthIndicatorTest.java` | backend--ai-report |
| `tests/AIReportControllerTest.java` | `tests/AIReportTest/AIReportControllerTest.java` | backend--ai-report |
| `tests/AiSchemasTest.java` | `tests/AIReportTest/AiSchemasTest.java` | backend--ai-report |
| `tests/AnnotationMigrationMysqlTest.java` | `tests/integration/AnnotationMigrationMysqlTest.java` | 跨领域完整业务链 |
| `tests/AnnotationMysqlTest.java` | `tests/integration/AnnotationMysqlTest.java` | 跨领域完整业务链 |
| `tests/ApiResponseTest.java` | `tests/shared/ApiResponseTest.java` | 公共测试设施或标准规格 |
| `tests/AsyncReportGenerationServiceTest.java` | `tests/AIReportTest/AsyncReportGenerationServiceTest.java` | backend--ai-report |
| `tests/AuthenticationPermissionAuditBoundaryTest.java` | `tests/integration/AuthenticationPermissionAuditBoundaryTest.java` | 跨领域完整业务链 |
| `tests/BusinessTimePartitionTest.java` | `tests/shared/BusinessTimePartitionTest.java` | 公共测试设施或标准规格 |
| `tests/CoreInputPartitionTest.java` | `tests/shared/CoreInputPartitionTest.java` | 公共测试设施或标准规格 |
| `tests/DailyItemApiTest.java` | `tests/DailyItemTest/DailyItemApiTest.java` | backend--daily-item |
| `tests/DailyItemMigrationMysqlTest.java` | `tests/DailyItemTest/DailyItemMigrationMysqlTest.java` | backend--daily-item |
| `tests/DailyItemMysqlTest.java` | `tests/DailyItemTest/DailyItemMysqlTest.java` | backend--daily-item |
| `tests/DailyItemOpenApiContractTest.java` | `tests/DailyItemTest/DailyItemOpenApiContractTest.java` | backend--daily-item |
| `tests/DailyItemRangeSqliteTest.java` | `tests/DailyItemTest/DailyItemRangeSqliteTest.java` | backend--daily-item |
| `tests/DailyItemSchemaContractTest.java` | `tests/DailyItemTest/DailyItemSchemaContractTest.java` | backend--daily-item |
| `tests/DailyItemServiceTest.java` | `tests/DailyItemTest/DailyItemServiceTest.java` | backend--daily-item |
| `tests/EntityIds.java` | `tests/shared/EntityIds.java` | 公共测试设施或标准规格 |
| `tests/ExceptionProbeController.java` | `tests/shared/ExceptionProbeController.java` | 公共测试设施或标准规格 |
| `tests/ExternalModelClientTest.java` | `tests/AIReportTest/ExternalModelClientTest.java` | backend--ai-report |
| `tests/ExternalModelClientTraceTest.java` | `tests/AIReportTest/ExternalModelClientTraceTest.java` | backend--ai-report |
| `tests/FakeOrganizationFacts.java` | `tests/shared/FakeOrganizationFacts.java` | 公共测试设施或标准规格 |
| `tests/GlobalExceptionHandlerTest.java` | `tests/shared/GlobalExceptionHandlerTest.java` | 公共测试设施或标准规格 |
| `tests/GoalFirstLoginAuthorizationTest.java` | `tests/GoalTest/GoalFirstLoginAuthorizationTest.java` | backend--goal |
| `tests/GoalHomeConcurrencyMysqlTest.java` | `tests/GoalTest/GoalHomeConcurrencyMysqlTest.java` | backend--goal |
| `tests/GoalMysqlTest.java` | `tests/GoalTest/GoalMysqlTest.java` | backend--goal |
| `tests/GoalServiceBoundaryTest.java` | `tests/GoalTest/GoalServiceBoundaryTest.java` | backend--goal |
| `tests/GoalServiceUnitTest.java` | `tests/GoalTest/GoalServiceUnitTest.java` | backend--goal |
| `tests/HealthEndpointDatabaseDownTest.java` | `tests/shared/HealthEndpointDatabaseDownTest.java` | 公共测试设施或标准规格 |
| `tests/HolidayCalendarApiTest.java` | `tests/HolidayCalendarTest/HolidayCalendarApiTest.java` | backend--holiday-calendar |
| `tests/HolidayCalendarBoundaryContractTest.java` | `tests/HolidayCalendarTest/HolidayCalendarBoundaryContractTest.java` | backend--holiday-calendar |
| `tests/HolidayCalendarConcurrencyTest.java` | `tests/HolidayCalendarTest/HolidayCalendarConcurrencyTest.java` | backend--holiday-calendar |
| `tests/HolidayCalendarConfigTest.java` | `tests/HolidayCalendarTest/HolidayCalendarConfigTest.java` | backend--holiday-calendar |
| `tests/HolidayCalendarDataValidationTest.java` | `tests/HolidayCalendarTest/HolidayCalendarDataValidationTest.java` | backend--holiday-calendar |
| `tests/HolidayCalendarDegradationApiTest.java` | `tests/HolidayCalendarTest/HolidayCalendarDegradationApiTest.java` | backend--holiday-calendar |
| `tests/HolidayCalendarFallbackConcurrencyTest.java` | `tests/HolidayCalendarTest/HolidayCalendarFallbackConcurrencyTest.java` | backend--holiday-calendar |
| `tests/HolidayCalendarFallbackServiceTest.java` | `tests/HolidayCalendarTest/HolidayCalendarFallbackServiceTest.java` | backend--holiday-calendar |
| `tests/HolidayCalendarFallbackSnapshotTest.java` | `tests/HolidayCalendarTest/HolidayCalendarFallbackSnapshotTest.java` | backend--holiday-calendar |
| `tests/HolidayCalendarFallbackWiringTest.java` | `tests/HolidayCalendarTest/HolidayCalendarFallbackWiringTest.java` | backend--holiday-calendar |
| `tests/HolidayCalendarFixtureTest.java` | `tests/HolidayCalendarTest/HolidayCalendarFixtureTest.java` | backend--holiday-calendar |
| `tests/HolidayCalendarRemoteSourceTest.java` | `tests/HolidayCalendarTest/HolidayCalendarRemoteSourceTest.java` | backend--holiday-calendar |
| `tests/HolidayCalendarServiceTest.java` | `tests/HolidayCalendarTest/HolidayCalendarServiceTest.java` | backend--holiday-calendar |
| `tests/HolidayCnRemoteSourceTest.java` | `tests/HolidayCalendarTest/HolidayCnRemoteSourceTest.java` | backend--holiday-calendar |
| `tests/HolidayHttpStub.java` | `tests/HolidayCalendarTest/HolidayHttpStub.java` | backend--holiday-calendar |
| `tests/HolidayRemoteRefreshTest.java` | `tests/HolidayCalendarTest/HolidayRemoteRefreshTest.java` | backend--holiday-calendar |
| `tests/HolidayRemoteWiringTest.java` | `tests/HolidayCalendarTest/HolidayRemoteWiringTest.java` | backend--holiday-calendar |
| `tests/HolidaySnapshotWiringTest.java` | `tests/HolidayCalendarTest/HolidaySnapshotWiringTest.java` | backend--holiday-calendar |
| `tests/HolidaySourceTestData.java` | `tests/HolidayCalendarTest/HolidaySourceTestData.java` | backend--holiday-calendar |
| `tests/HolidaySourceYearsTest.java` | `tests/HolidayCalendarTest/HolidaySourceYearsTest.java` | backend--holiday-calendar |
| `tests/InMemoryAIReportAttemptRepository.java` | `tests/AIReportTest/InMemoryAIReportAttemptRepository.java` | backend--ai-report |
| `tests/InMemoryAIReportRepository.java` | `tests/AIReportTest/InMemoryAIReportRepository.java` | backend--ai-report |
| `tests/InsightServiceTest.java` | `tests/AIReportTest/InsightServiceTest.java` | backend--ai-report |
| `tests/JournalControllerTest.java` | `tests/JournalTest/JournalControllerTest.java` | backend--journal |
| `tests/JournalCrossDayPolicyTest.java` | `tests/JournalTest/JournalCrossDayPolicyTest.java` | backend--journal |
| `tests/JournalErrorMappingApiTest.java` | `tests/JournalTest/JournalErrorMappingApiTest.java` | backend--journal |
| `tests/JournalFacadePartitionTest.java` | `tests/JournalTest/JournalFacadePartitionTest.java` | backend--journal |
| `tests/JournalInitialTagMysqlTest.java` | `tests/JournalTest/JournalInitialTagMysqlTest.java` | backend--journal |
| `tests/JournalMysqlTest.java` | `tests/JournalTest/JournalMysqlTest.java` | backend--journal |
| `tests/JournalReaderBoundaryTest.java` | `tests/JournalTest/JournalReaderBoundaryTest.java` | backend--journal |
| `tests/JournalRecentEditTest.java` | `tests/JournalTest/JournalRecentEditTest.java` | backend--journal |
| `tests/JournalReportBoundaryTest.java` | `tests/JournalTest/JournalReportBoundaryTest.java` | backend--journal |
| `tests/JournalRewriteAuditTest.java` | `tests/JournalTest/JournalRewriteAuditTest.java` | backend--journal |
| `tests/JournalServiceTest.java` | `tests/JournalTest/JournalServiceTest.java` | backend--journal |
| `tests/JournalUserDisableConcurrencyMysqlTest.java` | `tests/JournalTest/JournalUserDisableConcurrencyMysqlTest.java` | backend--journal |
| `tests/JournalWriteConcurrencyMysqlTest.java` | `tests/JournalTest/JournalWriteConcurrencyMysqlTest.java` | backend--journal |
| `tests/JournalWritePolicyMysqlTest.java` | `tests/JournalTest/JournalWritePolicyMysqlTest.java` | backend--journal |
| `tests/LiteralKeywordMysqlTest.java` | `tests/integration/LiteralKeywordMysqlTest.java` | 跨领域完整业务链 |
| `tests/LocalHolidaySnapshotSourceTest.java` | `tests/HolidayCalendarTest/LocalHolidaySnapshotSourceTest.java` | backend--holiday-calendar |
| `tests/ModuleTestConfiguration.java` | `tests/shared/ModuleTestConfiguration.java` | 公共测试设施或标准规格 |
| `tests/MutableClock.java` | `tests/shared/MutableClock.java` | 公共测试设施或标准规格 |
| `tests/OrganizationAccessEndToEndMysqlTest.java` | `tests/integration/OrganizationAccessEndToEndMysqlTest.java` | 跨领域完整业务链 |
| `tests/OrganizationFixtures.java` | `tests/shared/OrganizationFixtures.java` | 公共测试设施或标准规格 |
| `tests/OrganizationJournalTagBoundaryTest.java` | `tests/integration/OrganizationJournalTagBoundaryTest.java` | 跨领域完整业务链 |
| `tests/OrganizationSchemaReadinessTest.java` | `tests/shared/OrganizationSchemaReadinessTest.java` | 公共测试设施或标准规格 |
| `tests/OrganizationSummaryQueryTest.java` | `tests/integration/OrganizationSummaryQueryTest.java` | 跨领域完整业务链 |
| `tests/OrganizationTaskNotificationSqliteTest.java` | `tests/integration/OrganizationTaskNotificationSqliteTest.java` | 跨领域完整业务链 |
| `tests/ReportAttemptLogTest.java` | `tests/AIReportTest/ReportAttemptLogTest.java` | backend--ai-report |
| `tests/ReportJournalContextTest.java` | `tests/AIReportTest/ReportJournalContextTest.java` | backend--ai-report |
| `tests/ReportReadRecoveryMysqlTest.java` | `tests/AIReportTest/ReportReadRecoveryMysqlTest.java` | backend--ai-report |
| `tests/ReportRevisionRealModelTest.java` | `tests/AIReportTest/ReportRevisionRealModelTest.java` | backend--ai-report |
| `tests/ReportWriteMysqlTest.java` | `tests/AIReportTest/ReportWriteMysqlTest.java` | backend--ai-report |
| `tests/SqlCaptureStatementInspector.java` | `tests/shared/SqlCaptureStatementInspector.java` | 公共测试设施或标准规格 |
| `tests/TargetSchemaContractTest.java` | `tests/shared/TargetSchemaContractTest.java` | 公共测试设施或标准规格 |
| `tests/TaskMergeCompositionMysqlTest.java` | `tests/integration/TaskMergeCompositionMysqlTest.java` | 跨领域完整业务链 |
| `tests/TaskPersonnelBusinessPathsMysqlTest.java` | `tests/integration/TaskPersonnelBusinessPathsMysqlTest.java` | 跨领域完整业务链 |
| `tests/TestBusinessDate.java` | `tests/shared/TestBusinessDate.java` | 公共测试设施或标准规格 |
| `tests/TestDatabaseFixtures.java` | `tests/shared/TestDatabaseFixtures.java` | 公共测试设施或标准规格 |
| `tests/TestDatabaseFixturesMigrationNameTest.java` | `tests/shared/TestDatabaseFixturesMigrationNameTest.java` | 公共测试设施或标准规格 |
| `tests/TimeMigrationMysqlTest.java` | `tests/shared/TimeMigrationMysqlTest.java` | 公共测试设施或标准规格 |
| `tests/TimeStorageMysqlTest.java` | `tests/shared/TimeStorageMysqlTest.java` | 公共测试设施或标准规格 |
| `tests/TimeZoneProtocolTest.java` | `tests/shared/TimeZoneProtocolTest.java` | 公共测试设施或标准规格 |
| `tests/UnavailableDependenciesTest.java` | `tests/shared/UnavailableDependenciesTest.java` | 公共测试设施或标准规格 |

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
