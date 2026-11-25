# Design

## Context

B：组织人事与通用权限。本设计落实现有 Service 门面与领域目录的分层要求；`XxxModule/` 是目录/Java 包，领域对应关系见下文，不创建同名 `XxxModule.java` 汇总实现类。

## Goals / Non-Goals

**Goals:** 将散落实现和辅助类归入其领域包；原文件优先整块搬入，只提取必要门面；明确本分工每一个现有文件的最终路径。

**Non-Goals:** 修改业务规则、接口载荷、权限矩阵、状态机、数据库和迁移，新增 CI 流程或规则；不按方法/动作增加文件，不增加接口套接口、基类、工厂或转发层。本轮只交付计划，review 按用户要求暂缓，任务及执行检查均未勾选。

## Decisions

### 1. 逐文件最终去向

路径均相对 `pandora_server/src/com/pandora/server/`。相同源/目标表示保留原文件；源/目标不同表示删除旧路径并在目标落位，不留兼容副本。公开嵌套类型随其原属类搬移；只有被提取门面的原公开嵌套类型留在门面，实施细节见后文。

| 现有文件 | 最终文件 | 处理范围 |
| --- | --- | --- |
| `services/AuthenticatedCurrentOperatorProvider.java` | `services/OrganizationModule/AuthenticatedCurrentOperatorProvider.java` | 整文件搬入；只更新 package/import，不继续拆分 |
| `services/CurrentOperatorProvider.java` | `services/OrganizationModule/CurrentOperatorProvider.java` | 整文件搬入；只更新 package/import，不继续拆分 |
| `services/DepartmentService.java` | `services/DepartmentService.java` | 保留现有 Service 门面及实现；只适配已搬移类型的引用，不另拆实现类 |
| `services/OrganizationAffiliationFacts.java` | `services/OrganizationModule/OrganizationAffiliationFacts.java` | 整文件归位；原类级只读事务由 UserService 入口覆盖，事实规则保留 |
| `services/OrganizationArchiveReadService.java` | `services/OrganizationArchiveReadService.java` | 保留现有 Service 门面及实现；只适配已搬移类型的引用，不另拆实现类 |
| `services/OrganizationCommandPermission.java` | `services/OrganizationModule/OrganizationCommandPermission.java` | 整文件搬入；只更新 package/import，不继续拆分 |
| `services/OrganizationFacts.java` | `services/OrganizationModule/OrganizationFacts.java` | 整文件搬入；只更新 package/import，不继续拆分 |
| `services/OrganizationHierarchy.java` | `services/OrganizationModule/OrganizationHierarchy.java` | 整文件搬入；只更新 package/import，不继续拆分 |
| `services/OrganizationModuleFacts.java` | `services/OrganizationModule/OrganizationModuleFacts.java` | 整文件归位；原类级只读事务由 TaskUserService 入口覆盖，事实规则保留 |
| `services/OrganizationPersonnelService.java` | `services/OrganizationModule/OrganizationPersonnelOperations.java` | 原实现整块搬入并改类/构造器名为 OrganizationPersonnelOperations；services/OrganizationPersonnelService.java 留公开门面和事务 |
| `services/OrganizationPositionLimits.java` | `services/OrganizationModule/OrganizationPositionLimits.java` | 整文件搬入；只更新 package/import，不继续拆分 |
| `services/OrganizationSchemaReadiness.java` | `services/OrganizationModule/OrganizationSchemaReadiness.java` | 整文件归位；原四段 SQL 交 SchemaFactsRepository，启动时机和判定保留 |
| `services/PermissionCriteria.java` | `services/PermissionModule/PermissionCriteria.java` | 整文件搬入；只更新 package/import，不继续拆分 |
| `services/PermissionEvaluator.java` | `services/PermissionModule/PermissionEvaluator.java` | 整文件搬入；只更新 package/import，不继续拆分 |
| `services/PermissionRule.java` | `services/PermissionModule/PermissionRule.java` | 整文件搬入；只更新 package/import，不继续拆分 |
| `services/PermissionService.java` | `services/PermissionService.java` | 保留现有 Service 门面及实现；只适配已搬移类型的引用，不另拆实现类 |
| `services/ServicePermissionCriteria.java` | `services/PermissionModule/ServicePermissionCriteria.java` | 整文件搬入；只更新 package/import，不继续拆分 |
| `services/TargetSchemaContractValidator.java` | `services/CommonModule/TargetSchemaContractValidator.java` | 整文件归位；原 JDBC/MVC 取数移至第3节指定仓储及 controller，内嵌窄类型和判定保留 |
| `services/TeamMemberFacts.java` | `services/OrganizationModule/TeamMemberFacts.java` | 整文件搬入；只更新 package/import，不继续拆分 |
| `services/TeamMemberFactsModule.java` | `services/OrganizationModule/TeamMemberFactsAdapter.java` | 整文件搬入并改名 TeamMemberFactsAdapter，保留原窄事实实现 |
| `services/TeamService.java` | `services/TeamService.java` | 保留现有 Service 门面及实现；只适配已搬移类型的引用，不另拆实现类 |
| `ports/TeamMembershipPort.java` | `services/OrganizationModule/TeamMembershipPort.java` | 接口及嵌套类型整体搬入领域包；签名语义不变，不合并接口 |
| `ports/UserAffiliationFacts.java` | `services/OrganizationModule/UserAffiliationFacts.java` | 接口及嵌套类型整体搬入领域包；签名语义不变，不合并接口 |
| `adapters/OrganizationUserFacts.java` | `services/OrganizationModule/OrganizationUserFacts.java` | 整文件搬入指定层；原查询、过滤、锁及异常行为保持 |
| `adapters/UserTeamMembershipAdapter.java` | `repositories/UserTeamMembershipAdapter.java` | 整文件搬入指定层；原查询、过滤、锁及异常行为保持 |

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

### 3. B 的门面、事务与额外文件

| 原内容 | 最终落点 | 精确处理 |
| --- | --- | --- |
| OrganizationPersonnelService 实现 | `services/OrganizationModule/OrganizationPersonnelOperations.java` | 分配/回池/任免/离职/复职/部门归档/团队删除和全部授权、锁、角色及清理辅助一起搬；公开 Affiliation 留门面，原 READ_COMMITTED 逐写方法留 OrganizationPersonnelService。 |
| begin 两重载、refreshLocked、organizationChanged | 只留 OrganizationPersonnelOperations 内部实现入口 | DepartmentService/TeamService 改调此对象，原方法不得再穿 OrganizationPersonnelService 转手。 |
| 原 EntityManager contains/refresh/flush/clear | 新增 `repositories/PersistenceContextRepository.java` | 只有 refreshIfManaged(Object)、flush()、clear() 三个已有操作；不启动事务。原 changed 位置仍 flush→clear→repair，不能合并重排；C 复用同一仓储，B 独占文件。 |
| TargetSchemaContractValidator 内嵌 JdbcSchemaFacts | 新增 `repositories/SchemaFactsRepository.java` | 原 SQL、连接只读提示、错误包装全部搬入，并承接 OrganizationSchemaReadiness 四段计数 SQL；不增加检查项、不运行迁移。实现 CommonModule.TargetSchemaContractValidator.SchemaFacts。 |
| 同类内嵌 SpringContractFacts | 新增 `controller/RuntimeContractFacts.java` | 原 beanNames/beanTypeNames/routes 全部搬入，保留 MVC/Bean 探测语义，实现原 ContractFacts。 |
| TargetSchemaContractValidator 其余内容 | `services/CommonModule/TargetSchemaContractValidator.java` | 保留内嵌 SchemaFacts/ContractFacts、ColumnFact/Route、inspect 和启动生命周期；构造器改注入上述实现，移除直接 SQL、DataSource/MVC 取数依赖。 |

- DepartmentService、TeamService、PermissionService、OrganizationArchiveReadService 原位兼作简单门面和实现，不新增对应 Operations 类。Team 读取未拆分 DepartmentService 的事实方法仍保持。
- `OrganizationPersonnelController → OrganizationPersonnelService → OrganizationModule.OrganizationPersonnelOperations`；Department/Team Service、A 的 UserOperations 调实际组织实现，不绕门面。
- OrganizationAffiliationFacts 去掉原类级 readOnly，由 UserService 原方法事务覆盖；OrganizationModuleFacts 去掉原类级 readOnly，由 TaskUserService 原方法事务覆盖。TeamMemberFactsAdapter 只是旧 TeamMemberFactsModule 整文件搬移改名，不加事务和规则。
- 原门闩→用户→部门→团队→任务锁序、锁后重读及错误优先级保留；UserTeamMembershipAdapter 不自开新的写事务，使用原 Service 事务。
- 原 changed 在事务末位调用 D 的 NotificationModule.OrganizationResourceRepairPort，真实 actor 显式传递。归档只执行原清槽/归属/个人十大清理，不修归档任务。
- 个人十大清理依赖改为 C 的根 Service TaskTopOrderService（原类整文件改名）；只调用 clearArchivedDepartment，仍为 MANDATORY。
- A 独占 UserRepository 的新身份投影；B 不改同一文件。两个启动触发时机、失败消息、计数阈值和 Bean/路由清单完全保留。

## Risks / Trade-offs

- 本方案以整文件归位和少量必要门面替代扁平布局；每一个源文件都在去向表中，不根据文件大小再次临时设计拆分。
- 构造器与 Spring 引用必须随每批搬移一起适配。原名保留的辅助类无需重新命名；真正改名的实现类只保留一个 Bean，不做兼容转发。
- 每批在现有构建/业务测试中验证权限、锁与提交效果；检查项供 Agent 实际执行并勾选，不作为本轮已执行结果。未完成的 review 和任务保持未完成。
