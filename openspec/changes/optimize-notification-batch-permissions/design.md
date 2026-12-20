# Design

## Context

当前读取链路以 `TaskNotificationService` 为事务门面，委托 `NotificationOperations`，资格规则集中在 `NotificationDeliveryRules`，共享目标访问集中在 `TargetAccess`：

- `unread`：`NotificationRepository.inboxRowsForUser` 一次取回本人全部未删除未读关系，然后逐条调用 `NotificationDeliveryRules.deliverable`。每条通知都会重查 `UserFactsPort.findFresh`、`TargetAccess.canView`（任务快照、组织事实、有效关联、日志创建人、对接所属客户及 `customer_user`）、`role_permission` 准则以及请求审核人/结果候选/评论参与者/交接申请等事件事实。
- `page`：`NotificationOperations.page` 先用 `requestTargetIdsForUser` 逐任务查 `TaskRepository.findById` 与 `currentReviewer`，再计算 `JournalAccess.scope` 和 `TaskPermission.viewScope`，然后由 `NotificationRepository.countInbox/pageInbox` 在数据库应用 `INBOX_WHERE`；取页后 `render` 仍逐条查任务、日志、对接、评论存在性、处理通知和审核人。
- `detail`：先查通知与本人关系，再走完整 `deliverable`，最后 `render` 又重查同一批目标/用户/审核人事实。
- `read`/`markUnread`：资格检查后写读态；`delete`：不执行资格检查，仅按本人关系写删除时间（存在关系则写 `deletedAt`，不存在或已删除则幂等成功），三者随后重新计算未读数。

同一请求内同一资源被多条通知反复引用时，权限事实、事件事实与渲染事实重复读取。历史性能证据（`origin/test/backend-performance-200:performance/office.md`、`performance/report.md` 的 50 人正式运行）显示未读数 196ms/P95 538ms、列表 52ms、详情 19ms、触发 22ms，单条 count SQL 约 3ms。这些数字用于确定优化优先顺序；实现前后记录同环境调用链、SQL 次数与响应耗时。计划基于当前正式代码设计，相关历史证据可从上述分支读取。

## Goals / Non-Goals

**Goals:**

- 在单次请求内按 `targetType + targetId` 聚合候选通知，同一不同资源只执行一次纯资源查看权限判断，再把结果映射回每条通知。
- 各资源模块用现有 facts/provider/evaluator 与仓储批量能力取得自身权限事实；`RolePermissionModule` 复用原有规则求值，不复制规则。
- 通知层继续独占事件类型细筛；保持“纯资源查看权限 → 事件细筛”的顺序。
- 优先把未读数改为批量路径，并让列表、详情、标读/设未读/删除复用同一读取批次与渲染事实。
- 保持现有接口、响应字段、排序、分页、total、last、未读数、读态、个人删除、归档和授权撤销语义。

**Non-Goals:**

- 不新增公开接口、DTO、OpenAPI 字段、数据库表、迁移、配置开关、兼容分支或回退。
- 不新增跨请求权限缓存、本地/分布式缓存、异步权限刷新、物化资格字段或通知专用权限旁路。
- 不把任务/日志/客户权限规则或通知事件细筛搬入公共权限模块，不新增通用权限/批量框架。
- 不把列表改成全量取回后在内存分页；`INBOX_WHERE`、`countInbox`、`pageInbox` 仍是列表 total、排序与分页的同源数据库谓词。
- 不把性能实测写成耗时门禁；只记录实现前后同环境实测。

## Decisions

### 1. 请求级只读上下文与去重键

每个读取操作（以及标读、设未读请求；删除只在删除后的未读重算阶段使用批次）在 `NotificationDeliveryRules` 中创建一个请求内 `ReadBatch`，只在方法调用栈/单次事务内存在，不放入 Spring 单例、线程静态、会话或持久化层。

- 权限去重键：`ResourceKey(TargetType targetType, long targetId)`。一个 `ReadBatch` 固定一个操作者，所以键不包含 `userId`；操作者变化或新请求必须新建批次。
- 资源权限结果缓存：`Map<ResourceKey, Boolean>`，只在当前请求内缓存；不同事件类型引用同一资源时复用。下一请求重新读取用户、组织、权限矩阵、关联、客户授权和资源状态。
- 操作者级客户管理判定：列表请求在构建 `InboxQuery` 前先建立/初始化 `ReadBatch`，通过 `CustomerOperations` 以新 `PermissionService` 重载取得并缓存一次 `cust edit=mng` 判定；同一结果同时传入列表 SQL 谓词与后续 `CUSTOMER_LIAISON_REQUESTED` 事件细筛、渲染 `canProcess`。其他读取路径在首次需要时取得并缓存同一判定。每请求 `cust edit` 准则只读取一次，不因列表谓词、对接记录或通知条数增加而重复读取。
- 事件细筛事实与渲染事实也按资源/通知标识按需批量装入同一 `ReadBatch`，但不把事件规则合并进权限键；同一资源的不同事件仍各自执行细筛。
- `ReadBatch` 内事实是一次请求的当前只读快照。请求开始后发生的并发权限变化在下一次请求生效；同一请求内不会出现异步或上一请求的陈旧权限。`read`/`markUnread` 在读态写入后仍重新查询未读关系行，但复用本请求已装入的资源权限结果与事实，保持首次读态和并发赢家结果由数据库当前提交决定。

### 2. 各资源模块拥有自身批量事实获取

复用已有 `TaskOrganizationFacts`、`TaskPermission`、`OrganizationHierarchy`、`TaskReviewerResolver`、`JournalAccess`、`CustomerOperations`、`PermissionEvaluator` 和仓储，不新建资源事实 DTO 文件。批量结果用现有类内的嵌套 record 承载：

- **任务**：`TaskPermission` 增加批量入口，使用一次 `TaskOrganizationFacts.Snapshot`、一次按任务集合的 `TaskRepository.findActiveByIdIn`、一次按任务集合的 `TaskUserRepository.findActiveByTaskIdIn`；对每个任务用与单项相同的准则与锚点逻辑求值。`TaskReviewerResolver` 增加基于同一快照的批量解析，避免请求通知逐任务查组织事实。`TaskPermission` 通过带 `TaskRepository` 的新 `@Autowired` 构造器装配，保留现有 5 参构造器供旧测试手工构造，不改变单项方法签名。
- **日志**：`JournalAccess` 增加批量入口，使用 `JournalRepository.findAllByIdIn`（与 `findForTargetAccess` 一样先拿到包括 disabled 的行）、`UserFactsAdapter.findFreshAll` 批量创建人事实、一次准则读取和同一组织快照。仍要求目标未 disabled、创建人当前在职且原单项 `PermissionEvaluator`/`hie` 规则通过。
- **客户对接**：`CustomerLiaisonRepository.findByIdIn` 批量取对接行；`CustomerOperations.canViewBatch` 使用 `CustomerRepository.findByIdIn`、`CustomerUserRepository.findActiveGrantSnapshots(userId, customerIds, now)` 和一次 `cust:view` 准则，按原 `canView` 的“客户存在 + view=mng 或本人当前有效授权”语义返回结果。对接查看结果 = 对接行存在且所属客户查看通过。`CustomerOperations` 另提供接受已解析 `cust edit` 准则的管理判定入口，供 `ReadBatch` 预取一次准则并缓存 `mng` 判定；`canManage` 复用一次准则读取的 `PermissionService.can` 重载。
- **用户事实**：`UserFactsPort` 增加 `findFreshAll` 批量当前读；默认实现仅为内存测试假件逐条退化，生产 `UserFactsAdapter` 用 `UserRepository.findFreshScalars` 标量投影批量读取，保持绕过一级缓存、只返回在职用户的语义。
- **公共权限能力**：`PermissionService` 增加接受已解析准则与锚点谓词的 `can` 重载；现有 `can(actor, operation, resource, facts)` 仍读取准则后委托该重载，`PermissionEvaluator.allows` 仍是唯一准则求值实现。资源模块批量入口只预取一次本资源类型的准则，不在请求间缓存准则或结果；客户对接管理判定由请求级 `ReadBatch` 预取一次准则，并在列表 SQL 谓词、事件细筛与渲染间复用同一判定。

`TargetAccess` 仍是共享目标访问入口：新增按 `TargetType` 分组的批量查看方法，只负责分组、调用上述资源模块并合并浅层事实，不实现任何事件细筛或权限矩阵。入口内复用现有 `canView` 的判定语义；对 `CUSTOMER_LIAISON` 先批量取对接行，再对其 `customerId` 去重调用客户批量查看。

### 3. 通知层仍执行事件细筛

`NotificationDeliveryRules` 把现有 `deliverable` 的事件部分抽成以内部 `EventFacts` 为输入的同一份规则实现：

- 单项 `deliverable(user, event)` 使用即时取数的 `EventFacts`，供发布、刷新和既有单项测试继续使用；
- `ReadBatch` 使用预先批量装入的 `BatchEventFacts`，先查 `ResourceKey` 的资源查看结果，为真后调用同一份事件细筛；
- 事件细筛仍覆盖：客户对接请求只认当前在职且 `cust edit=mng` 的创始人（管理判定取 `ReadBatch` 请求级缓存）、结果只认作者；任务请求只认当前唯一审核人并检查交接申请；评论事件检查评论可用、排除本次作者、取负责人/有效关联/历史评论者；结果取负责人/有效关联；`TASK_ASSIGNED`/`TASK_CONTENT_UPDATED` 仍以本人未删除关系作为时点凭据。
- 批量装入的事件事实仅包括：按目标批量取任务行与有效关联、按 `commentId` 批量取有效评论、按任务/日志目标批量取有效评论参与者、按任务幂等取 pending 交接申请、按 `requestNotificationId` 批量取处理通知。它们都由通知模块按需编排，权限模块不感知通知事件。

### 4. 读取路径复用方式

- **未读数（优先）**：`NotificationOperations.unread` 取 `inboxRowsForUser` 后，用 `ReadBatch.evaluate` 对候选通知批量判定，按每条通知映射结果计数。`ReadBatch` 只对未见 `ResourceKey` 追加资源批次；重复通知不增加权限判断或资源事实查询。事件细筛仍逐条执行。
- **列表**：保留 `countInbox` 与 `pageInbox` 的数据库过滤、排序、分页和 total/last 口径，不把资格过滤搬到内存。构建 `InboxQuery` 前先建立本请求 `ReadBatch`，取得操作者级 `cust edit=mng` 判定并把同一结果传入 `InboxQuery` 的客户管理谓词字段，同时保留在批次中供后续细筛与渲染复用，不再调用第二次 `customerAccess.canManage`。优化其余重复读取：`requestTargetIdsForUser` 后用批量任务/组织快照解析当前审核人；取页后用同一 `ReadBatch` 批量加载本页所需资源、事件细筛与渲染事实，供 `render` 复用。列表 SQL 谓词本身不改。
- **详情**：先按原顺序查通知与本人有效关系，再建立同一 `ReadBatch` 校验资格并用批次事实渲染；不再在 `deliverable` 与 `render` 之间重复查任务/日志/对接/用户/审核人/处理通知，对接 `canProcess` 复用批次管理判定。错误优先级（不存在 → 无关系/权限拒绝）保持。
- **标读/设未读**：在请求入口创建一个 `ReadBatch`，资格检查复用批次结果；写操作后重新查询未读关系行并用同一批次增量装入新资源、统计未读数。读态、`deletedAt`、原子更新和并发首次读时间的数据库行为不变。
- **删除**：`ReadBatch` 只用于删除后的未读重算，不新增删除前资格门禁；保持现有幂等语义——存在本人关系时写入 `deletedAt`，关系不存在或已删除时成功无操作，不建关系、不改通知事件或其他收件人关系。

### 5. 批量取数与分块

新增仓储方法均为单条集合查询，放在原表仓储文件内，不新增查询仓储或通用批处理框架：

- `TaskRepository.findActiveByIdIn`（沿用 `ACTIVE_DEPARTMENT`）
- `TaskUserRepository.findActiveByTaskIdIn`（沿用 `disabled=false` 与 id 排序）
- `JournalRepository.findAllByIdIn`（不预过滤 disabled，调用方沿用 `!disabled` 检查）
- `CustomerRepository.findByIdIn`
- `CustomerLiaisonRepository.findByIdIn`
- `CustomerUserRepository` 复用现有 `findActiveGrantSnapshots`
- `CommentRepository.findActiveByIdIn`、`CommentRepository.participantRows`
- `TaskHandoverRepository.findByTaskIdInAndStatus`
- `NotificationRepository.findAllByIdIn`
- `UserRepository.findFreshScalars`（搭配新 `UserFactsAdapter.findFreshAll`）

每个批量入口在所属类内用私有 `IN_CHUNK_SIZE = 500` 对标识集合分块，逐块执行对应集合查询；不在通知层统一拼装资源表 SQL。分块上限只是数据库参数规模保护，不参与业务判定。查询次数边界由实际批次方法决定：设某资源类型不同活动资源数为 `D`，该类每个分块查询次数为 `ceil(D / 500)`；某类批量事实有 `k` 条集合查询时贡献 `k * ceil(D / 500)`。生产请求的固定开销包括每请求一次操作者当前读、需要时每请求一次组织快照（人员/部门/团队各一条，经 `JdbcTemplate` 发出）、每个使用的“角色×资源×操作”准则至多一条（其中 `cust edit` 管理判定每请求至多一次：列表在构建 `InboxQuery` 前取得同一判定，供 SQL 谓词、事件细筛与渲染共用；其他路径在细筛/渲染间复用）、以及列表原有的 count/page 查询。以纯任务结果通知的未读数为例：1 条收件箱行查询 + 1 条操作者当前读 + 3 条组织快照查询 + 1 条任务查看准则查询 + 2 条任务批次查询（任务行、有效关联）按 `ceil(D / 500)` 计；保持事件类型集合不变增加重复通知不改变 `D` 或对应事件批量查询，跨分块才增加。既有 `SqlCaptureStatementInspector` 只捕获 Hibernate 发出的 SQL：不记录 `JdbcTemplate` 的组织快照三查询，且在 `NotificationApiMysqlTest` 的 `@Primary TestUsers` 内存替身下，操作者当前读不执行生产 `UserFactsAdapter` 标量 SQL。因此 SQL 计数测试只按检查器捕获的 Hibernate SQL 类别断言（收件箱行、权限准则、资源/事件批量查询与分块倍率），不把这两类固定成本计入检查器断言；组织快照与生产操作者当前读作为设计独立固定成本记录，并在实现前后实测中核对，不写与接口无关的固定常数。

### 6. 文件级实施清单

以下均为对现有文件的修改，不新增生产文件：

- `pandora_server/src/com/pandora/server/services/PermissionService.java`：新增 `can(UserFact, PermissionCriterion, ResourceFacts, BiPredicate<Long, Long>)`；原 `can(actor, operation, resource, facts)` 读取准则后委托；`require`、`configure` 不变。
- `pandora_server/src/com/pandora/server/services/UserModule/UserFactsPort.java`：新增默认 `findFreshAll(Collection<Long>)`。
- `pandora_server/src/com/pandora/server/services/UserModule/UserFactsAdapter.java`：覆盖 `findFreshAll`，分批调用标量当前读。
- `pandora_server/src/com/pandora/server/repositories/UserRepository/UserRepository.java`：新增 `findFreshScalars(Collection<Long>, AccountStatus)`。
- `pandora_server/src/com/pandora/server/services/TaskModule/TaskOrganizationFacts.java`：把现有 `OrganizationHierarchy` 内私有快照事实视图提升为可复用的 `SnapshotView`（实现本接口），保持 `Snapshot` 语义不变。
- `pandora_server/src/com/pandora/server/services/RolePermissionModule/OrganizationHierarchy.java`：`fromSnapshot` 改用 `SnapshotView`，组织锚点算法不变。
- `pandora_server/src/com/pandora/server/repositories/TaskRepository/TaskRepository.java`：新增 `findActiveByIdIn(Collection<Long>)`。
- `pandora_server/src/com/pandora/server/repositories/TaskUserRepository/TaskUserRepository.java`：新增 `findActiveByTaskIdIn(Collection<Long>)`。
- `pandora_server/src/com/pandora/server/services/TaskModule/TaskPermission.java`：新增带 `TaskRepository` 的 `@Autowired` 构造器与 6 参装配；保留旧构造器；新增 `TaskViewBatch`、`viewBatch(actorId, taskIds, organizationSnapshot)`、`currentReviewers(Collection<Task>, Snapshot)`、`currentReviewers(Collection<Long>)`；抽出与单项 `canView` 共用的判定私有方法。
- `pandora_server/src/com/pandora/server/services/TaskModule/TaskReviewerResolver.java`：抽出 `resolve` 共用私有方法；新增 `resolveAll(Collection<Task>, Snapshot)`，使用快照原语一次解析多任务，保持当前唯一审核人规则。
- `pandora_server/src/com/pandora/server/repositories/JournalRepository/JournalRepository.java`：新增 `findAllByIdIn(Collection<Long>)`。
- `pandora_server/src/com/pandora/server/services/JournalModule/JournalAccess.java`：新增带 `JournalRepository`、`OrganizationHierarchy` 的 `@Autowired` 构造器（保留旧构造器）；新增 `JournalViewBatch` 与 `viewBatch(actor, journalIds, snapshotOrNull)`；复用 `PermissionService` 新重载与 `findFreshAll`。
- `pandora_server/src/com/pandora/server/repositories/CustomerRepository/CustomerRepository.java`：新增 `findByIdIn(Collection<Long>)`。
- `pandora_server/src/com/pandora/server/repositories/CustomerLiaisonRepository/CustomerLiaisonRepository.java`：新增 `findByIdIn(Collection<Long>)`。
- `pandora_server/src/com/pandora/server/services/CustomerModule/CustomerOperations.java`：新增 `canViewBatch(UserFact, Collection<Long>)`；新增接受已解析 `cust edit` 准则的管理判定入口，供 `ReadBatch` 预取一次准则并缓存 `mng` 判定；`canManage` 改为复用一次准则读取的 `PermissionService.can` 重载；`canView`/`viewAll` 语义保持。
- `pandora_server/src/com/pandora/server/services/TagTargetModule/TargetAccess.java`：新增带 `TaskOrganizationFacts` 的 `@Autowired` 构造器（保留旧构造器）；新增 `TargetViewBatch` 与按 `TargetType` 分组的 `viewBatch(UserFact, Map<TargetType, Collection<Long>>)`，按任务/日志/客户对接分发到资源模块并合并批量事实，不写事件细筛。
- `pandora_server/src/com/pandora/server/repositories/CommentRepository/CommentRepository.java`：新增 `findActiveByIdIn(Collection<Long>)`、`participantRows(TargetType, Collection<Long>)`。
- `pandora_server/src/com/pandora/server/repositories/TaskRepository/TaskHandoverRepository.java`：新增 `findByTaskIdInAndStatus(Collection<Long>, Status)`。
- `pandora_server/src/com/pandora/server/repositories/NotificationRepository/NotificationRepository.java`：新增 `findAllByIdIn(Collection<Long>)`。
- `pandora_server/src/com/pandora/server/services/NotificationModule/NotificationDeliveryRules.java`：新增 `ResourceKey`、`beginRead(long)` 返回的 `ReadBatch`（含资源权限结果与操作者级 `cust edit=mng` 判定缓存）、内部 `EventFacts` 及共享事件细筛实现；保留单项 `deliverable` 行为；批量装入资源/事件事实并应用同一规则；客户对接请求细筛使用批次管理判定。
- `pandora_server/src/com/pandora/server/services/NotificationModule/NotificationOperations.java`：`unread` 改用 `ReadBatch` 批量判定计数；`page` 保留 `countInbox/pageInbox`，在构建 `InboxQuery` 前从 `ReadBatch` 取得 `cust edit=mng` 判定并把同一结果传入 SQL 谓词字段与后续细筛/渲染，同时把审核目标解析与页内渲染改成批量；`detail` 复用同一 `ReadBatch` 校验与渲染；`read`/`markUnread` 在请求内共享批次权限结果，`delete` 不新增资格检查、仅在删除后重算未读数时使用请求级批次；三者写后重新查未读关系并增量统计；`render` 改为消费批次事实（对接 `canProcess` 复用批次管理判定），不直接逐条回查资源/用户/审核人/处理通知；不新增公开方法或返回结构。

### 7. 备选方案

- 把列表改为全量收件行内存过滤后分页：会改变现有数据库分页前谓词合同并放大内存占用，拒绝。
- 给 `PermissionService` 加跨请求或二级缓存：会引入授权撤销后的陈旧权限，拒绝。
- 在通知层复制任务/日志/客户权限规则或新增通知专用只读查询：会形成第二套权限口径，拒绝。
- 只优化 `render` 而不聚合 `unread` 权限：重复权限和事件事实仍在，不能解决未读数主问题，拒绝。

## Risks / Trade-offs

- **请求内快照与并发撤销**：同一请求内共享当前事实结果，审批中途发生的并发权限变化在该请求内不混入两次判断，下一次请求立即按新事实生效；这是显式请求级一致性，不是跨请求缓存。
- **组织快照成本**：复用现有 `TaskOrganizationFacts.snapshot()` 的 3 条整表只读查询，不新造第二棵组织事实树；对组织规模增长的影响需在实现前后实测中记录，不设置耗时门禁。
- **分块与内存**：批量会把未读数候选涉及的 distinct 资源事实装入单次请求内存；分块限制 `IN` 参数规模，测试需分别覆盖重复通知不增查询和跨分块增查询，避免用固定查询总数掩盖接口变化。
- **列表 SQL 未改**：列表仍保留原有数据库谓词，收益主要来自审核目标解析和页内渲染去重；若实测显示 SQL 谓词本身的成本占主导，应按实测数据另立事项，不在本 change 中猜测或改口径。
- **测试替身适配**：既有单元测试对 `NotificationOperations`/`NotificationDeliveryRules` 的 mock 需补充批量入口桩，断言仍以原有行为为准；新增 SQL 计数测试需挂载既有 `SqlCaptureStatementInspector`，不新建检查器。该检查器只捕获 Hibernate SQL，组织快照的 `JdbcTemplate` 三查询与 `@Primary TestUsers` 内存替身下的操作者当前读不在其断言范围。
