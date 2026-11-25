# Design

## Context

A：身份、人员与头像。本设计落实现有 Service 门面与领域目录的分层要求；`XxxModule/` 是目录/Java 包，领域对应关系见下文，不创建同名 `XxxModule.java` 汇总实现类。

## Goals / Non-Goals

**Goals:** 将散落实现和辅助类归入其领域包；原文件优先整块搬入，只提取必要门面；明确本分工每一个现有文件的最终路径。

**Non-Goals:** 修改业务规则、接口载荷、权限矩阵、状态机、数据库和迁移，新增 CI 流程或规则；不按方法/动作增加文件，不增加接口套接口、基类、工厂或转发层。本轮只交付计划，review 按用户要求暂缓，任务及执行检查均未勾选。

## Decisions

### 1. 逐文件最终去向

路径均相对 `pandora_server/src/com/pandora/server/`。相同源/目标表示保留原文件；源/目标不同表示删除旧路径并在目标落位，不留兼容副本。公开嵌套类型随其原属类搬移；只有被提取门面的原公开嵌套类型留在门面，实施细节见后文。

| 现有文件 | 最终文件 | 处理范围 |
| --- | --- | --- |
| `services/AuthMetrics.java` | `services/UserModule/AuthMetrics.java` | 整文件搬入；只更新 package/import，不继续拆分 |
| `services/AuthService.java` | `services/UserModule/AuthOperations.java` | 原实现整块搬入并改类/构造器名为 AuthOperations；services/AuthService.java 留公开门面和事务 |
| `services/AuthSessionService.java` | `services/UserModule/AuthSessionOperations.java` | 原实现整块搬入并改类/构造器名为 AuthSessionOperations；services/AuthSessionService.java 留公开门面和事务 |
| `services/AvatarImageNormalizer.java` | `services/UserModule/AvatarImageNormalizer.java` | 整文件搬入；只更新 package/import，不继续拆分 |
| `services/AvatarPaths.java` | `services/UserModule/AvatarPaths.java` | 整文件搬入；只更新 package/import，不继续拆分 |
| `services/AvatarService.java` | `services/AvatarService.java` | 保留现有 Service 门面及实现；只适配已搬移类型的引用，不另拆实现类 |
| `services/AvatarStorage.java` | `services/UserModule/AvatarStorage.java` | 整文件搬入；只更新 package/import，不继续拆分 |
| `services/AvatarValidationException.java` | `services/UserModule/AvatarValidationException.java` | 整文件搬入；只更新 package/import，不继续拆分 |
| `services/BootstrapAdminRunner.java` | `services/UserModule/BootstrapAdminRunner.java` | 整文件归位；原写入移至 UserService/UserOperations，Runner 只保留配置和启动编排，见第3节 |
| `services/ClientAddress.java` | `controller/ClientAddress.java` | 整文件搬移；可信代理算法、配置和 source 值不变 |
| `services/EmploymentDuration.java` | `services/UserModule/EmploymentDuration.java` | 整文件搬入；只更新 package/import，不继续拆分 |
| `services/LoginAttemptGuard.java` | `services/UserModule/LoginAttemptGuard.java` | 整文件搬入；只更新 package/import，不继续拆分 |
| `services/PasswordPolicy.java` | `services/UserModule/PasswordPolicy.java` | 整文件搬入；只更新 package/import，不继续拆分 |
| `services/SessionRevocation.java` | `services/UserModule/SessionRevocation.java` | 整文件搬入；只更新 package/import，不继续拆分 |
| `services/UserFacts.java` | `services/UserModule/UserFacts.java` | 整文件搬入；只更新 package/import，不继续拆分 |
| `services/UserService.java` | `services/UserModule/UserOperations.java` | 原实现整块搬入并改类/构造器名为 UserOperations；services/UserService.java 留公开门面和事务 |
| `services/UserTaskActorFacts.java` | `services/UserModule/UserTaskActorFacts.java` | 整文件搬入；只更新 package/import，不继续拆分 |
| `ports/CurrentActorPort.java` | `services/UserModule/CurrentActorPort.java` | 接口及嵌套类型整体搬入领域包；签名语义不变，不合并接口 |
| `ports/UserFactsPort.java` | `services/UserModule/UserFactsPort.java` | 接口及嵌套类型整体搬入领域包；签名语义不变，不合并接口 |
| `ports/UserLifecycleLockPort.java` | `services/UserModule/UserLifecycleLockPort.java` | 接口及嵌套类型整体搬入领域包；签名语义不变，不合并接口 |
| `ports/UserNamesPort.java` | `services/UserModule/UserNamesPort.java` | 接口及嵌套类型整体搬入领域包；签名语义不变，不合并接口 |
| `adapters/SessionCurrentActor.java` | `services/UserModule/SessionCurrentActor.java` | 整文件归位；原 AuthService 依赖改实际 AuthOperations，认证结论不变 |
| `adapters/UnavailableCurrentActor.java` | `services/UserModule/UnavailableCurrentActor.java` | 整文件搬入指定层；原查询、过滤、锁及异常行为保持 |
| `adapters/UserFactsAdapter.java` | `services/UserModule/UserFactsAdapter.java` | 整文件归位；findFresh 标量取数交 UserRepository，角色/hier 解释保留 |
| `adapters/UserLifecycleLockAdapter.java` | `repositories/UserLifecycleLockAdapter.java` | 整文件搬入指定层；原查询、过滤、锁及异常行为保持 |
| `adapters/UserNamesAdapter.java` | `repositories/UserNamesAdapter.java` | 整文件搬入指定层；原查询、过滤、锁及异常行为保持 |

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

### 3. A 的门面、事务与额外文件

| 原内容 | 最终落点 | 精确处理 |
| --- | --- | --- |
| UserService 的业务实现 | `services/UserModule/UserOperations.java` | list 两重载、listOrganizationMembers/detail/create/update/updateSelf/disable/activeCount/changeOwnPassword/resetPassword 和全部私有辅助整块搬入；UserService 仅保留原入口和事务。静态 employmentDays 签名保留在门面，复用同一算法。 |
| AuthService 的业务实现 | `services/UserModule/AuthOperations.java` | authenticate、currentSession/currentActorId/logout、refreshInTransaction 及凭据/响应辅助整块搬入；原登录及会话事务仍在 AuthService。 |
| AuthSessionService 的业务实现 | `services/UserModule/AuthSessionOperations.java` | issue/resolve/refresh/revoke/revokeAllOf 与令牌/家族实现一起搬；IssuedSession 及原静态 digest/rawToken 签名留 AuthSessionService，引用同一实现。 |
| AuthService 私有 TransactionTemplate 阶段 | 复用 `services/AuthSessionService.java`，增加 executeRefresh(authorization) | 原 REQUIRED、READ_COMMITTED；调用 AuthOperations.refreshInTransaction，返回其内嵌公开 RefreshOutcome。AuthService.refresh 等代理事务返回并提交后才抛原拒绝异常。删除原私有 TransactionTemplate，不新增刷新 Service 或执行器文件。 |
| BootstrapAdminRunner 的写逻辑 | `UserOperations.bootstrapAdmin`，由 `UserService.bootstrapAdmin` 公共事务入口调用 | Runner 在 UserModule 包内仅保留配置绑定/标准化和 run 编排；原 configured/count/password-policy/saveWithPassword/日志顺序一起搬到实现，启动幂等和失败效果不变，不增加 HTTP 接口。 |
| UserFactsAdapter 的 findFresh 标量 JPQL | 扩展既有 `repositories/UserRepository.java` | 固定新增 findFreshIdentity(id)，按原 ENABLED 条件返回 id/position 内嵌投影，仍绕过一级缓存；角色解释、UserFact 构造和 hier 留 UserModule/UserFactsAdapter。 |

- AuthController/UserController/ProfileController/AvatarController 保留各自 Service 入口，只改搬移类型和构造器引用；ClientAddress 直接在 controller 包解析 Servlet，AuthService 收到的仍是原 source 字符串。
- `AuthService.refresh → AuthSessionService.executeRefresh（代理事务）→ UserModule.AuthOperations.refreshInTransaction → UserModule.AuthSessionOperations.refresh`；拒绝决策提交后才由外层抛 401，不能同类自调用代替代理。AuthService 门面注入 AuthSessionService 和 AuthOperations，AuthSessionService 门面注入 AuthOperations 和 AuthSessionOperations；两个 Operations 都不依赖门面，避免形成依赖环。
- AuthOperations 直接依赖 AuthSessionOperations；把 SessionRevocation 的生产实现从 AuthSessionService 移给 AuthSessionOperations，门面不再实现该接口，避免两个候选 Bean。SessionCurrentActor 改依赖 AuthOperations.currentActorId。
- UserOperations 原 OrganizationPersonnelService 依赖改成 B 的 OrganizationModule.OrganizationPersonnelOperations；离职等仍在原 UserService 事务内调用，不增加角色/组织编辑能力。
- UserLifecycleLockAdapter 的原 MANDATORY、no-op UPDATE→find→refresh 保留；UserNamesAdapter 删除原类级自动只读事务，由既有 Service 读取入口覆盖，不增加权限判断；UnavailableCurrentActor 的原条件选择和拒绝结果保留。
- AvatarService 的原 uploadOwn/read 保留，不提取 AvatarOperations，不把图像处理按步骤再拆文件。

## Risks / Trade-offs

- 本方案以整文件归位和少量必要门面替代扁平布局；每一个源文件都在去向表中，不根据文件大小再次临时设计拆分。
- 构造器与 Spring 引用必须随每批搬移一起适配。原名保留的辅助类无需重新命名；真正改名的实现类只保留一个 Bean，不做兼容转发。
- 每批在现有构建/业务测试中验证权限、锁与提交效果；检查项供 Agent 实际执行并勾选，不作为本轮已执行结果。未完成的 review 和任务保持未完成。
