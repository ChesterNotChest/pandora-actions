# Design

## Context

- 当前 `AvatarService` 直接注入 `UserModule/AvatarStorage`；后者是使用 `Files` 的本地实现。已有用户行锁、图片真实解码、随机版本 Key、事务回调和受控读取 API，可保留业务规则。
- `User.avatarPath`、`UserListRow`、用户列表 JPQL 投影和 DTO 装配使用旧引用；`AvatarPaths` 同时承担命名、版本 URL 与磁盘解析，需要去掉磁盘职责。
- 本地存储还出现在根 `Dockerfile`、`Jenkinsfile`、`deploy/init-ecs.sh`、根 `.env.example`、`application.yml`、`.gitignore`、`deploy/avatar-storage.md` 和头像/部署测试中。
- ECS 角色到普通 Bucket 内网地址的列举已验证成功；应用容器内凭证、PUT/GET/DELETE 和自动刷新尚须实施阶段验证。新接入点有独立授权配置，本计划使用普通私有 Bucket 内网入口，不依赖接入点。
- `standard--code-style` 规定没有独立业务表归属的公共能力放本层 `shared/`，业务校验与持久化引用仍归 `backend--user`；不增加没有实体表的 `OssModule/`。

## Goals / Non-Goals

**Goals:**
- 单一 OSS 存储实现，配置决定位置，显式划分共享 I/O、业务准入、事务与清理职责。
- 删除旧字段和全部现行本地存储配置/代码；旧测试头像丢弃，其他用户和任务数据不动。
- 头像现有对外 API、真实图片校验、认证、权限与版本缓存行为保持，文件类型校验由各 Service 入口履行。
- 在上传结果不明、实际提交失败、并发及应用退出后仍保护已引用对象，并能回收无引用对象。

**Non-Goals:**
- File 表、文件仓储、附件业务、文件浏览器、直传/签名 URL、公共读取入口、多云驱动、本地回退。
- 搬运旧测试文件、保留旧列/访问方法、修改历史已执行 Flyway、重写归档规格、自动修改云端策略或删除宿主目录。
- 本轮实施代码、运行迁移或部署；实施与验证作为待办交付。

## Decisions

### D1. 文件布局与逐项职责

```text
pandora_server/src/com/pandora/server/
├─ services/
│  ├─ shared/oss/
│  │  ├─ OssStorage.java
│  │  └─ OssStorageProperties.java
│  ├─ AvatarService.java
│  ├─ AvatarCleanupService.java
│  └─ UserModule/
│     ├─ AvatarImageNormalizer.java
│     ├─ AvatarObjectKeys.java
│     └─ AvatarObjectCleanup.java
├─ repositories/UserRepository/UserRepository.java
├─ schema/User.java
└─ tests/
   ├─ shared/oss/
   │  ├─ OssStorageTest.java
   │  ├─ OssStorageConfigurationTest.java
   │  └─ OssStorageLiveTest.java
   ├─ UserTest/
   │  ├─ AvatarServiceTest.java
   │  ├─ AvatarHttpTest.java
   │  ├─ AvatarObjectKeysTest.java
   │  ├─ AvatarOssMysqlTest.java
   │  └─ AvatarObjectKeyMigrationMysqlTest.java
   └─ integration/AvatarOssContainerTest.java
```

- `OssStorage` 是唯一公共存取实现，内部集中装配并复用官方客户端和凭证提供器。记录类型和存储异常作为其嵌套类型，不逐操作拆文件，不增加转发 Service、通用 Storage 接口或第二个运行时驱动。
- `OssStorageProperties` 负责配置绑定/合法性；不承载图片规则、用户查库、Spring 事务或权限矩阵。公共能力规范归 `standard--backend-object-storage`，不需要 `backend--oss` 或文件实体。
- `AvatarService.uploadOwn` 完成身份与权限校验、调用现有图片归一化辅助类、持锁替换和业务错误映射。`AvatarService.read` 校验当前查看权和 Key 归属，再调用 OSS。
- `AvatarObjectKeys` 替换 `AvatarPaths`：集中 Key 生成/归属校验、UUID 提取和 API URL 生成，删除 `Path` 与 root 解析方法；无需修改已有受控 URL 的语义。
- `AvatarCleanupService` 只提供定时枚举编排与公开的逐对象事务阶段；逐对象阶段通过 Spring 代理进入独立事务，持有已有用户生命周期锁。头像候选判断和清理实现放 `AvatarObjectCleanup`。不得依赖同类自调用使事务注解失效；可用既有事务模板在编排中逐项调用，选一种方式实现并由真实事务测试验证。
- 用户仓储沿用现有行锁及锁后 refresh，不新建 File Repo；如需投影只改现有用户仓储。公共存储没有用户字段、资源白名单或业务数据库依赖。

### D2. 公共 API 的最小边界

| 方法 | 契约 | 调用方责任 |
| --- | --- | --- |
| `put(key, content, length, contentType)` | 写入新对象；成功确认后返回，不覆盖既有 Key；出错区分冲突、明确拒绝和结果不明 | 已完成业务校验；本次 UUID 唯一；重试内容可重放 |
| `get(key)` | 明确缺失与故障分开；返回可关闭的内容流、长度、Content-Type | 用 try-with-resources 关闭；遵守本业务最大读取量 |
| `delete(key)` | 删除不存在对象也成功；失败可判别 | 已确认可删，不能用上传失败作为删除冲突对象的依据 |
| `list(prefix, cursor, limit)` | 仅受管前缀的分页 Key/LastModified/下一游标，不读取正文 | 只供维护清理；判断引用及年龄；每轮有限页数 |

Key 使用 `{OSS_KEY_PREFIX}/avatars/{userId}/{uuid}.png`，前缀规范化后为 ASCII 路径段且最多 128 字节，完整 Key 仍校验 OSS 的 1023 字节上限；头像新列 `VARCHAR(255)` 足以容纳此固定形状。前缀必须在段边界匹配，不能以 `dev` 同时命中 `development`。资源用途段、UUID 和 `image/png` 是协议/业务常量，可以在所属实现中声明；真实 Endpoint、Bucket、账号和角色名必须外置。

普通生产部署使用未开启、也未暂停过版本控制的 Bucket：应用已经通过不可变随机 Key 管理头像版本，故不叠加 OSS 版本历史。部署预检读取并验证版本控制状态；不满足时明确拒绝，不自动关闭或清理现有版本。这样禁覆盖和 DELETE 的物理回收语义固定，不需要新增版本引用字段。使用独立 Bucket/命名空间，不对已有其他应用做策略或版本设置变更。

### D3. 配置与凭证

全部绑定到 `pandora.oss.*`，样例只放占位值。优先选官方 Java OSS V1 稳定发布与官方 credentials-java，使用 V4 签名；实施时锁定验证过的依赖版本，不引用动态版本或预览 SDK，也不手写签名。

| 环境配置 | 约束/作用 |
| --- | --- |
| `OSS_BUCKET`、`OSS_REGION`、`OSS_KEY_PREFIX` | 必填，无真实环境默认值；前缀非空，环境间不得重叠 |
| `OSS_ENDPOINT` | 可空；为空时由 SDK 根据 Region 和内网选项解析，不手拼 Bucket URL；显式值须为 HTTPS 服务端点，无凭证、query、fragment 或对象路径 |
| `OSS_USE_INTERNAL_ENDPOINT` | 默认 true；显式 Endpoint 优先，配置文档说明优先关系 |
| `OSS_CREDENTIALS_MODE` | 明确选择 `ecs_ram_role` 或开发用 `sts`，不得运行时自动换模式 |
| `OSS_ROLE_NAME` | 可空；由官方角色提供器发现附加角色，填值时从环境读取；不硬编码本次角色名 |
| `OSS_ACCESS_KEY_ID`、`OSS_ACCESS_KEY_SECRET`、`OSS_SECURITY_TOKEN` | 仅显式 `sts` 模式全组三项使用，缺一失败，不支持无 token 的长期密钥；不写入代码、镜像或测试日志 |
| `OSS_CONNECT_TIMEOUT_MS`、`OSS_REQUEST_TIMEOUT_MS`、`OSS_TOTAL_TIMEOUT_MS`、`OSS_MAX_ATTEMPTS` | 默认 3000、10000、30000、2；总预算含重试/退避，超预算结束；校验均为正且预算关系合法 |
| `AVATAR_CLEANUP_INTERVAL_MS`、`AVATAR_CLEANUP_GRACE_MS`、`AVATAR_CLEANUP_BATCH_SIZE`、`AVATAR_CLEANUP_MAX_PAGES` | 默认 3600000、86400000、100、10；宽限期至少大于写入总预算，支持注入时钟；每轮不足以扫描全量时保存内存游标并循环，新进程从头安全重扫 |

ECS 使用明确角色提供器，经 IMDS 获取/刷新临时凭证；不把“获取角色名”与“枚举 Bucket 决定业务目标”混淆。Bucket 始终明确配置。元数据和 OSS 内网访问遵循无代理要求，通过容器环境正确设置 NO_PROXY；不写代理地址、手工固定 metadata token、禁用 TLS 校验或新增公开网络旁路。启动校验配置并有界获取凭证，运行时网络错误返回既有 INTERNAL_ERROR；上传的 file 校验错误仍是 VALIDATION_FAILED(file)。

`OssStorage` 异常保留 `NOT_FOUND`、`CONFLICT`、`ACCESS_DENIED`、`CREDENTIALS`、`TIMEOUT_UNKNOWN`、`UNAVAILABLE` 等内部原因和 OSS RequestId。仅 NoSuchKey 为缺失；Bucket 不存在不是头像不存在。错误响应不返回原始 SDK 错误体或签名；日志脱敏。

### D4. 类型校验的固定调用责任

头像 Service 继续负责：空输入、2 MiB、真实 PNG/JPEG、16–4096 边长、1600 万像素、等比最长边 512、重编码 PNG。非图片不得仅凭 MIME 放行，合法 JPEG 即使文件名/MIME 不准仍按内容处理。Multipart 传输层只维持通用体积保护与请求解析，控制器不增加第二套业务白名单。

公共层仅要求 Content-Type 非空且是可用的头值，校验长度与 Key 基本安全，不决定“此资源允许哪种文件”。后续文件资源的 Service 必须自行提供真实内容准入，完成授权与引用维护，再调用同一公共层。本轮不为演示这件事新增附件业务，测试使用第二种普通内容验证公共层不绑定头像。

### D5. 替换事务、未知结果与补偿

1. 图片准入在 OSS 写入前完成。写事务使用既有用户生命周期行锁并读取最新用户事实；权限仍按既有矩阵执行，不能把 OSS AccessDenied 当业务 FORBIDDEN。
2. 生成本次唯一 Key，上传全量归一化字节；只在 OSS 确认成功后改写 `avatar_object_key`。同一调用内重试复用相同 Key/相同内容；收到 Key 冲突时失败退出，不删除现有对象；网络结果不明时不承诺上传成功。
3. 数据库更新、flush、提交明确回滚后，尽力删除仅属于本次上传的新对象；删除失败单独记录，不覆盖主错误。注册清理回调前若异常，也在入口的明确失败路径补偿。PUT 响应丢失但对象存在，由后台持锁核实为无引用后清理；不得删除碰撞对象。
4. 仅实际提交成功后删除旧对象。afterCommit/afterCompletion 的清理异常必须捕获，上传仍返回已提交的新版本；不抛出“失败”诱导客户端重传。无事务的上传调用明确失败，不保留现实现的测试专用无事务提交分支。
5. STATUS_UNKNOWN、提交连接断开或数据库暂时不可查时，不把“非 COMMITTED”直接视为回滚。保留对象，待独立事务持同一用户锁并 refresh 后按最新引用判断；数据库仍不明则跳过。
6. PUT/DELETE 都受总时间预算限制。清理、补偿可有同一有限重试预算，但不得在事务回调里启动无限循环。

### D6. 崩溃后的清理，不建立文件登记表

回调负责快路径，持久恢复依据是 OSS 对象本身与用户表的当前引用。每轮只枚举本环境头像前缀，分页读取对象元信息；超过宽限期且严格解析为本环境某用户的候选，才进入逐对象事务。取用户行锁后读取最新引用，只有对象确定不等于当前引用且无其他允许的引用形态才删除；该业务只允许 Key 内 userId 与用户行一致，所以不需要扫描其他用户来猜测引用。

正在上传的事务持同一锁，清理等待后见到其实际提交结果；宽限期避免处理新对象。用户不存在、Key 无法解析、锁超时、查库/OSS 失败时跳过并记录，后续扫描重试；不得为此物理删除用户、清空引用或扩大 OSS 前缀。两个清理实例竞争也经数据库锁串行，重复删除幂等。

扫描游标是性能优化，丢失后从头重扫不影响正确性。日志不是恢复队列。新对象上传后进程立即退出、提交成功后进程退出、删除失败及响应丢失，都可由后续扫描重新发现。读头像永不触发修复、补关系或清理。

### D7. 数据库与旧实现一次清退

- 在实施分支同步最新迁移序列后分配下一版本，不预占版本号；追加迁移直接 DROP `avatar_path`、ADD nullable `avatar_object_key VARCHAR(255)`。不 UPDATE 复制旧值、不保留旧列、不重命名旧列来保留内容、不重置其他业务表。
- 更新 `User` 的字段/getter/setter、`UserListRow`、用户投影和装配、测试 fixture 的建表及插入字段；`avatarUrl` 是对外派生字段，名字不变。
- 删除 `UserModule/AvatarStorage.java`、`AvatarPaths.java` 的旧 API、只验证磁盘的 `AvatarStorageTest`；现有 Service/HTTP 测试改为显式 OSS 测试替身，真实事务覆盖移入真实 MySQL 测试。测试替身不进入生产源码。
- 删除 `application.yml` 和根 `.env.example` 中旧 root，删除根 Dockerfile 的 ENV/mkdir/chown、Jenkins 与初始化脚本的头像目录创建和 bind mount，以及仅为该功能设置的 gitignore 条目。逐项移除测试配置中的 `pandora.avatar.storage-root`，包括 `tests/shared/HealthEndpointDatabaseDownTest.java`；健康测试改为显式测试装配，不保留已失效配置键。
- `deploy/avatar-storage.md` 由 `deploy/oss-storage.md` 替代。`deploy/init-ecs.sh` 的 `AVATAR_ROOT`、`avatars-backup-*.tar.gz`、数据库与本地头像目录成对备份提示、旧文档引用全部删除，替换为 OSS 对象/数据库备份说明及新文档引用；根 `.env.example` 与当前部署文档同步清退相同旧指引。既有部署测试断言这些具体旧入口不存在，不把仍然需要的“数据库与 OSS 对象配对恢复”文案当成旧能力删除。只针对现行源码/配置/文档清退，不改历史迁移/归档文档。新部署不再使用旧宿主文件，目录实际清理由运维单独执行，不在通用发布脚本递归删除。
- 旧二进制不能配合删除旧列后的 schema 运行；不保留回退字段或兼容代码。数据库/对象备份用于恢复业务数据，不等于保留旧实现回退通道。部署说明写明只发布匹配新 schema 的二进制。

### D8. 部署与验收

部署环境外置 OSS 配置，dev/master 显式比较 Bucket+前缀的段边界，重叠时失败。部署前的候选容器沿用现有隔离验证流程，使用与应用相同 UID、容器网络、NO_PROXY 和角色提供器执行真实 PUT→GET 比对→DELETE；验证 Key 限于本次专用前缀且 finally 清理，不打印凭证。不能以宿主成功代替容器验证。

应用继续是单个后端+Web 容器，头像通过后端鉴权后代理读取，不改客户端、不开放公网 OSS、不把文件夹挂载到容器。健康检查不改成每次写测试对象；存储预检与现有 HTTP 健康检查分别履职。独立迁移流程仍在应用开放前执行，不能把 DDL 移进应用启动。

文档包含角色/内网权限、容器元数据可达性、配置注入、未启用版本控制的前提、数据库与 OSS 对象/前缀配对备份、恢复引用校验和验证命令。CI 使用测试替身验证故障；真实 MySQL 与 OSS/容器用显式隔离环境执行，缺少环境时明确记录待执行，不标为已通过。不新增规格检查器、PNG 证明图或 CI 跳过开关。

### D9. 测试落点与后续文件功能约定

测试见 `test-plan.md`：公共配置、协议、异常及流生命周期归 `tests/shared/oss/`；头像校验与 HTTP 回归归 `UserTest/`；事务、提交未知、竞争与迁移用真实 MySQL；真正的角色和容器重启清理用 `tests/integration/AvatarOssContainerTest`。所有新增测试定位均为计划，勾选不代表测试已建立或执行。

后续业务增加文件字段时，先在其对应 `backend--*` 定义合法类型、大小、权限、Key 归属、替换和删除时机，再在对应 Service 复用本公共层。不能把这些规则塞入 `shared/oss/`，不能因复用引入统一 File 表，不能复用头像清理去删除其他业务对象。

## Risks / Trade-offs

- OSS 与数据库没有共同原子事务：采用先写新对象、业务事务、提交后删旧对象及周期清理；暂存无引用对象是补偿过程中的中间状态，有界扫描使其可恢复。
- 上传期间保留用户行锁会增加同一用户的等待时间：先做图片解码，限制网络总预算，保持现有锁序；不扩大到全表锁或全局锁。
- 云端版本控制会改变禁覆盖及删除语义：本轮明确要求未启用/未暂停版本控制的 Bucket，在部署阶段验证，不在实现中隐式忽略。
- 容器 metadata 可达性与宿主不同：须在候选容器中验收，不降低认证、TLS 或权限以求通过。
- 旧测试头像直接丢失且删除旧列为破坏性变更：按用户已确认范围执行，不把其他业务资料当演示数据一并删除。
- Key 不是客户端授权凭证：认证、`user:view` 和归属校验始终在后端完成；不缓存业务授权。

## References

- [OSS Java SDK 与 ECS RAM 角色](https://www.alibabacloud.com/help/en/oss/developer-reference/oss-java-sdk/)：官方 SDK 及临时凭证来源。
- [PutObject](https://www.alibabacloud.com/help/en/oss/developer-reference/putobject)：Content-Type、禁覆盖和版本控制的行为。
- [DeleteObject](https://www.alibabacloud.com/help/en/oss/developer-reference/deleteobject)：不存在对象删除成功、版本控制下删除标记的区别。
- [Spring 事务同步](https://docs.spring.io/spring-framework/docs/current/javadoc-api/org/springframework/transaction/support/TransactionSynchronization.html)：提交后异常传播及完成状态，不将回调等同于跨系统事务。
